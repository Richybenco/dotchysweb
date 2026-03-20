import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter/foundation.dart'; 
import 'package:flutter/services.dart'; 
import 'package:google_mobile_ads/google_mobile_ads.dart';
import 'package:url_launcher/url_launcher.dart'; 
import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:in_app_update/in_app_update.dart';
import 'package:google_sign_in/google_sign_in.dart';

// Importación condicional para evitar errores en Web con Platform
import 'dart:io' show Platform;

// --- IMPORTACIÓN DE OPCIONES DE FIREBASE WEB ---
import 'firebase_options.dart'; 

// --- IMPORTACIONES DE UI Y SERVICIOS ---
import 'ui/level_selector_screen.dart'; 
import 'ui/game_screen.dart';
import 'ui/loading_screen.dart'; 
import 'ui/leaderboard_screen.dart';
import 'ui/registration_dialog.dart';
import 'ui/shop_screen.dart'; 
import 'services/data_service.dart';
import 'services/audio_service.dart';
import 'services/skin_service.dart';
import 'services/ad_service.dart'; 
import 'services/coin_packet_service.dart'; 
import 'services/seeder_service.dart' as seeder; 

// Notificadores globales
final ValueNotifier<ThemeMode> themeNotifier = ValueNotifier(ThemeMode.light);
final ValueNotifier<bool> musicNotifier = ValueNotifier(true);
final ValueNotifier<bool> soundsNotifier = ValueNotifier(true);

void main() async {
  WidgetsFlutterBinding.ensureInitialized();
  
  // Bloqueo de orientación solo en móvil nativo
  if (!kIsWeb) {
    await SystemChrome.setPreferredOrientations([
      DeviceOrientation.portraitUp,
      DeviceOrientation.portraitDown,
    ]);
  }

  try {
    // INICIALIZACIÓN HÍBRIDA: Usa opciones solo si es Web
    await Firebase.initializeApp(
      options: kIsWeb ? DefaultFirebaseOptions.currentPlatform : null,
    );

    // Aseguramos usuario anónimo antes de arrancar si no hay uno
    if (FirebaseAuth.instance.currentUser == null) {
      await FirebaseAuth.instance.signInAnonymously();
    }
  } catch (e) {
    debugPrint("❌ Error inicio Firebase: $e");
  }

  runApp(const DotchysApp());
}

class DotchysApp extends StatelessWidget {
  const DotchysApp({super.key});

  Future<void> _initAppResources() async {
    // Inicializar anuncios (Solo móvil nativo)
    if (!kIsWeb) {
      AdService.init();
      CoinPacketService.initPurchaseListener(() {
        debugPrint("💰 Compra procesada con éxito");
      });
      unawaited(MobileAds.instance.initialize());
    }

    await SkinService.init();
    
    // Cargar preferencias del usuario
    bool isDark = await DataService.getTheme();
    themeNotifier.value = isDark ? ThemeMode.dark : ThemeMode.light;

    bool musicOn = await DataService.getMusicEnabled();
    bool sfxOn = await DataService.getSfxEnabled();
    soundsNotifier.value = sfxOn;
    
    AudioService.setVolumes(musicOn ? 0.4 : 0, sfxOn ? 1.0 : 0);

    // Sincronización de nube
    if (FirebaseAuth.instance.currentUser != null) {
      await DataService.syncCloudToLocal();
    }

    await AudioService.startBackgroundAmbience();
    await Future.delayed(const Duration(milliseconds: 2000));
  }

  @override
  Widget build(BuildContext context) {
    return ValueListenableBuilder<ThemeMode>(
      valueListenable: themeNotifier,
      builder: (_, currentMode, __) {
        return MaterialApp(
          title: 'Dotchys',
          debugShowCheckedModeBanner: false,
          themeMode: currentMode,
          theme: ThemeData(
            brightness: Brightness.light,
            fontFamily: 'Orbitron',
            scaffoldBackgroundColor: Colors.white,
            useMaterial3: true,
            colorSchemeSeed: Colors.blueAccent,
          ),
          darkTheme: ThemeData(
            brightness: Brightness.dark,
            fontFamily: 'Orbitron',
            scaffoldBackgroundColor: const Color(0xFF121212),
            useMaterial3: true,
            colorSchemeSeed: Colors.blueAccent,
          ),
          home: FutureBuilder(
            future: _initAppResources(),
            builder: (context, snapshot) {
              if (snapshot.connectionState == ConnectionState.done) {
                return const MainMenu();
              }
              return const GameLoadingScreen(); 
            },
          ),
        );
      },
    );
  }
}

class MainMenu extends StatefulWidget {
  const MainMenu({super.key});
  @override
  State<MainMenu> createState() => _MainMenuState();
}

class _MainMenuState extends State<MainMenu> {
  
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _checkUpdatesByPlatform();
      _checkRewards(); 
    });
  }

  Future<void> _checkUpdatesByPlatform() async {
    if (kIsWeb) return;
    try {
      if (Platform.isAndroid) {
        final info = await InAppUpdate.checkForUpdate();
        if (info.updateAvailability == UpdateAvailability.updateAvailable) {
          if (info.immediateUpdateAllowed) await InAppUpdate.performImmediateUpdate();
        }
      }
    } catch (e) { 
      debugPrint("Update check skipped: $e"); 
    }
  }

  void _checkRewards() async {
    final reward = await DataService.autoDistributeAndClaim();
    if (reward != null && mounted) _showRewardDialog(reward);
  }

  void _runAdminSeeder() async {
    bool confirm = await showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text("MODO ADMIN", style: TextStyle(fontSize: 14)),
        content: const Text("¿Cargar niveles y skins a Firebase?"),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text("NO")),
          TextButton(onPressed: () => Navigator.pop(ctx, true), child: const Text("SÍ, CARGAR")),
        ],
      )
    ) ?? false;

    if (confirm) {
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text("Cargando datos...")));
      await seeder.seedAll();
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text("✅ Datos cargados con éxito")));
    }
  }

  Future<void> _linkGoogleAccount(StateSetter setDialogState) async {
    try {
      final GoogleSignIn googleSignIn = GoogleSignIn();
      final GoogleSignInAccount? googleUser = await googleSignIn.signIn();
      if (googleUser == null) return;

      final GoogleSignInAuthentication googleAuth = await googleUser.authentication;
      final AuthCredential credential = GoogleAuthProvider.credential(
        accessToken: googleAuth.accessToken,
        idToken: googleAuth.idToken,
      );

      await FirebaseAuth.instance.currentUser?.linkWithCredential(credential);
      if (mounted) {
        setDialogState(() {}); 
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text("¡Cuenta vinculada y segura! 🛡️"))
        );
      }
    } catch (e) {
      debugPrint("Error vinculando cuenta: $e");
    }
  }

  void _showSettingsDialog() async {
    bool music = await DataService.getMusicEnabled();
    bool sfx = await DataService.getSfxEnabled();
    String name = await DataService.getPlayerName() ?? "";
    final TextEditingController nameCtrl = TextEditingController(text: name);

    if (!mounted) return;

    showDialog(
      context: context,
      builder: (context) => StatefulBuilder(
        builder: (context, setDialogState) {
          final user = FirebaseAuth.instance.currentUser;
          bool isLinked = user?.providerData.any((p) => p.providerId == 'google.com') ?? false;

          return AlertDialog(
            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
            title: const Text("AJUSTES", style: TextStyle(fontFamily: 'Orbitron', fontSize: 16)),
            content: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  TextField(
                    controller: nameCtrl,
                    decoration: const InputDecoration(labelText: "ID JUGADOR", labelStyle: TextStyle(fontSize: 10)),
                    style: const TextStyle(fontFamily: 'Orbitron', fontSize: 14),
                    maxLength: 12,
                  ),
                  SwitchListTile(
                    title: const Text("MÚSICA", style: TextStyle(fontSize: 12)),
                    value: music,
                    onChanged: (val) {
                      setDialogState(() => music = val);
                      DataService.saveMusicEnabled(val);
                      AudioService.setVolumes(val ? 0.4 : 0, sfx ? 1.0 : 0);
                    },
                  ),
                  SwitchListTile(
                    title: const Text("SONIDOS", style: TextStyle(fontSize: 12)),
                    value: sfx,
                    onChanged: (val) {
                      setDialogState(() => sfx = val);
                      soundsNotifier.value = val;
                      DataService.saveSfxEnabled(val);
                      AudioService.setVolumes(music ? 0.4 : 0, val ? 1.0 : 0);
                    },
                  ),
                  const Divider(),
                  if (!isLinked) ...[
                    const Text("Respalda tu progreso ahora", 
                      style: TextStyle(fontSize: 9, color: Colors.orangeAccent), textAlign: TextAlign.center),
                    const SizedBox(height: 8),
                    ElevatedButton.icon(
                      onPressed: () => _linkGoogleAccount(setDialogState),
                      icon: const Icon(Icons.security, size: 18),
                      label: const Text("VINCULAR GOOGLE", style: TextStyle(fontSize: 10)),
                      style: ElevatedButton.styleFrom(
                        backgroundColor: Colors.redAccent,
                        foregroundColor: Colors.white,
                      ),
                    ),   
                  ] else ...[
                    const Row(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        Icon(Icons.check_circle, color: Colors.green, size: 16),
                        SizedBox(width: 5),
                        Text("CUENTA PROTEGIDA", style: TextStyle(fontSize: 10, color: Colors.green, fontWeight: FontWeight.bold)),
                      ],
                    ),
                  ],
                ],
              ),
            ),
            actions: [
              TextButton(
                onPressed: () async {
                  if (nameCtrl.text.trim().isNotEmpty) {
                    await DataService.savePlayerName(nameCtrl.text.trim());
                  }
                  if (context.mounted) Navigator.pop(context);
                },
                child: const Text("GUARDAR"),
              )
            ],
          );
        },
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    bool isDark = Theme.of(context).brightness == Brightness.dark;

    return Scaffold(
      body: Container(
        width: double.infinity,
        decoration: BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: isDark 
              ? [const Color(0xFF1A1A2E), const Color(0xFF0F0F1E)] 
              : [Colors.white, const Color(0xFFF0F2F5)],
          ),
        ),
        child: SafeArea(
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 30, vertical: 20),
            child: Column(
              mainAxisAlignment: MainAxisAlignment.spaceEvenly,
              children: [
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    IconButton(
                      icon: const Icon(Icons.settings, color: Colors.blueAccent),
                      onPressed: _showSettingsDialog,
                    ),
                    IconButton(
                      icon: Icon(isDark ? Icons.light_mode : Icons.dark_mode, color: Colors.blueAccent),
                      onPressed: () {
                        AudioService.playPop();
                        bool nextVal = !isDark;
                        themeNotifier.value = nextVal ? ThemeMode.dark : ThemeMode.light;
                        DataService.saveTheme(nextVal);
                      },
                    ),
                  ],
                ),

                GestureDetector(
                  onLongPress: _runAdminSeeder, 
                  child: Column(
                    children: [
                      Container(
                        decoration: BoxDecoration(
                          shape: BoxShape.circle,
                          border: Border.all(color: Colors.blueAccent.withOpacity(0.2), width: 2),
                          boxShadow: [
                            BoxShadow(
                              color: Colors.blueAccent.withOpacity(0.1),
                              blurRadius: 10,
                              spreadRadius: 2,
                            )
                          ],
                        ),
                        child: ClipOval(
                          child: Image.asset(
                            'assets/icons/icon2.png', 
                            width: 100, 
                            height: 100,
                            fit: BoxFit.cover,
                            errorBuilder: (_, __, ___) => const Icon(Icons.gamepad, size: 80, color: Colors.blueAccent),
                          ),
                        ),
                      ),
                      const SizedBox(height: 15),
                      const Text("DOTCHYS", style: TextStyle(fontSize: 42, fontWeight: FontWeight.w900, letterSpacing: 5)),
                      const Text("CONECTA LOS COLORES", style: TextStyle(color: Colors.grey, fontSize: 10, letterSpacing: 2)),
                    ],
                  ),
                ),

                Column(
                  children: [
                    _menuBtn("JUGAR", Icons.play_arrow_rounded, Colors.blueAccent, true, () async {
                      AudioService.playClick();
                      String? name = await DataService.getPlayerName();
                      if (mounted) {
                        if (name == null || name.isEmpty) {
                          showDialog(context: context, builder: (_) => const RegistrationDialog());
                        } else {
                          int level = await DataService.getUnlockedLevel();
                          Navigator.push(
                            context, 
                            MaterialPageRoute(builder: (_) => GameScreen(initialLevel: level))
                          ).then((_) => setState(() {})); 
                        }
                      }
                    }),
                    const SizedBox(height: 12),
                    _menuBtn("NIVELES", Icons.grid_view_rounded, isDark ? Colors.white10 : Colors.black12, false, () {
                      AudioService.playClick();
                      Navigator.push(
                        context, 
                        MaterialPageRoute(builder: (_) => const LevelSelectorScreen())
                      ).then((_) => setState(() {}));
                    }),
                    const SizedBox(height: 12),
                    _menuBtn("TIENDA", Icons.shopping_cart_rounded, Colors.purpleAccent, false, () {
                      AudioService.playClick();
                      Navigator.push(context, MaterialPageRoute(builder: (_) => const ShopScreen()));
                    }),
                  ],
                ),

                _buildQuickStats(context),

                Column(
                  children: [
                    TextButton.icon(
                      onPressed: () => launchUrl(Uri.parse('https://play.google.com/store/apps/developer?id=FabChys+Games')),
                      icon: const Icon(Icons.apps, size: 14, color: Colors.grey),
                      label: const Text("MÁS JUEGOS", style: TextStyle(fontSize: 9, color: Colors.grey)),
                    ),
                    Text("v1.21.0 - #DotchysByFabchys", style: TextStyle(color: Colors.grey.withOpacity(0.5), fontSize: 8)),
                  ],
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildQuickStats(BuildContext context) {
    bool isDark = Theme.of(context).brightness == Brightness.dark;
    String? uid = FirebaseAuth.instance.currentUser?.uid;

    return Container(
      padding: const EdgeInsets.symmetric(vertical: 12),
      decoration: BoxDecoration(
        color: isDark ? Colors.white.withOpacity(0.03) : Colors.black.withOpacity(0.03),
        borderRadius: BorderRadius.circular(15),
      ),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceEvenly,
        children: [
          StreamBuilder<DocumentSnapshot>(
            stream: uid != null 
              ? FirebaseFirestore.instance.collection('users').doc(uid).snapshots()
              : const Stream.empty(),
            builder: (context, snapshot) {
              String levelVal = "1";
              if (snapshot.hasData && snapshot.data!.exists) {
                final data = snapshot.data!.data() as Map<String, dynamic>;
                levelVal = (data['level'] ?? 1).toString();
              }
              return _statIcon("NIVEL", levelVal, Icons.star_rounded);
            },
          ),
          _statIcon("RANKING", "VER", Icons.leaderboard_rounded, onTap: () {
            AudioService.playClick();
            Navigator.push(context, MaterialPageRoute(builder: (_) => const LeaderboardScreen()));
          }),
        ],
      ),
    );
  }

  Widget _statIcon(String label, String val, IconData icon, {VoidCallback? onTap}) {
    return InkWell(
      onTap: onTap,
      child: Column(
        children: [
          Icon(icon, color: Colors.blueAccent, size: 20),
          Text(val, style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 14)),
          Text(label, style: const TextStyle(fontSize: 8, color: Colors.grey)),
        ],
      ),
    );
  }

  Widget _menuBtn(String label, IconData icon, Color color, bool primary, VoidCallback tap) {
    return SizedBox(
      width: double.infinity,
      height: 55,
      child: ElevatedButton.icon(
        icon: Icon(icon, color: primary ? Colors.white : color),
        label: Text(label, style: TextStyle(color: primary ? Colors.white : (themeNotifier.value == ThemeMode.dark ? Colors.white : Colors.black87))),
        onPressed: tap,
        style: ElevatedButton.styleFrom(
          backgroundColor: primary ? color : Colors.transparent,
          elevation: primary ? 5 : 0,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(15), 
            side: primary ? BorderSide.none : BorderSide(color: color.withOpacity(0.3))
          ),
        ),
      ),
    );
  }

  void _showRewardDialog(Map<String, dynamic> reward) {
    showDialog(
      context: context,
      barrierDismissible: false,
      builder: (context) => AlertDialog(
        backgroundColor: const Color(0xFF1A1A2E),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(25)),
        title: const Text("¡TEMPORADA FINALIZADA!", textAlign: TextAlign.center, style: TextStyle(color: Colors.amber, fontSize: 14)),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Icon(Icons.emoji_events, size: 60, color: Colors.amber),
            const SizedBox(height: 10),
            Text("+${reward['amount']} MONEDAS", style: const TextStyle(fontSize: 22, color: Colors.white, fontWeight: FontWeight.bold)),
            Text("${reward['message']}", textAlign: TextAlign.center, style: const TextStyle(color: Colors.grey, fontSize: 10)),
          ],
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(context), child: const Text("¡GENIAL!"))
        ],
      ),
    );
  }
}