import 'dart:async';
import 'dart:js' as js; // Importante para la comunicación con la web
import 'package:flutter/material.dart';
import 'package:google_mobile_ads/google_mobile_ads.dart';
import 'package:flame/game.dart';
import 'package:flutter/foundation.dart';
import 'package:cloud_firestore/cloud_firestore.dart'; 
import 'package:firebase_auth/firebase_auth.dart';

import '../game/dotchys_game.dart';
import 'loading_screen.dart';
import 'win_screen.dart'; 
import '../services/ad_service.dart';
import '../services/data_service.dart';
import '../main.dart'; 

class GameScreen extends StatefulWidget {
  final int initialLevel;
  const GameScreen({super.key, required this.initialLevel});

  @override
  State<GameScreen> createState() => _GameScreenState();
}

class _GameScreenState extends State<GameScreen> with WidgetsBindingObserver {
  BannerAd? _bannerAd;
  late DotchysGame _game;
  
  bool _isProcessingReward = false;
  
  final ValueNotifier<int> _hintsNotifier = ValueNotifier<int>(0);
  final ValueNotifier<int> _undosNotifier = ValueNotifier<int>(0);

  Stream<DocumentSnapshot>? _userStream;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this); 
    
    _initUserStream(); 
    _loadPowerUps();
    _initGame(widget.initialLevel);

    if (!kIsWeb) {
      _loadBanner();
      AdService.loadRewarded();
      AdService.loadInterstitial();
    }
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.paused) {
      _game.pauseEngine();
    } else if (state == AppLifecycleState.resumed) {
      _game.resumeEngine();
    }
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _bannerAd?.dispose();
    _hintsNotifier.dispose();
    _undosNotifier.dispose();
    super.dispose();
  }

  // --- LÓGICA DE NAVEGACIÓN ---

  void _initGame(int level) {
    setState(() {
      _game = DotchysGame(
        level: level, 
        onLevelWin: () {
          if (mounted) _showWinScreen();
        },
        onLevelLose: () { if (mounted) setState(() {}); },
      );
    });
  }

  void _nextLevel() => _initGame(_game.level + 1);
  void _resetLevel() => _initGame(_game.level);

  void _showWinScreen() {
    final double percentage = _game.fillPercentage;
    final int currentLevel = _game.level;

    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (context) => WinScreen(
          level: currentLevel,
          fillPercentage: percentage, 
          onRetry: _resetLevel,
          onContinue: _nextLevel,
          game: _game,
        ),
      ),
    ).then((_) => _loadPowerUps()); 
  }

  // --- LÓGICA DE POWER UPS ---

  Future<void> _loadPowerUps() async {
    final uid = FirebaseAuth.instance.currentUser?.uid;
    if (uid == null) return;

    final userDoc = await FirebaseFirestore.instance.collection('users').doc(uid).get();
    
    if (userDoc.exists && mounted) {
      final data = userDoc.data() as Map<String, dynamic>;
      final inventory = data['inventory'] as Map<String, dynamic>?;
      
      if (inventory != null) {
        _hintsNotifier.value = (inventory['hint'] ?? 0).toInt();
        _undosNotifier.value = (inventory['undo'] ?? 0).toInt();
      }
    }
  }

  void _usePowerUp(String type) async {
    if (_isProcessingReward) return;

    int currentAmount = (type == "hint") ? _hintsNotifier.value : _undosNotifier.value;
    
    if (currentAmount > 0) {
      if (type == "hint") {
        _game.useHint();
        _hintsNotifier.value--; 
      } else if (type == "undo") {
        _game.useUndo();
        _undosNotifier.value--; 
      }

      try {
        await DataService.consumePowerUp(type);
      } catch (e) {
        debugPrint("Error al consumir $type: $e");
      }
    } else {
      _showAdRewardDialog(type);
    }
  }

  void _showAdRewardDialog(String type) {
    bool isDark = themeNotifier.value == ThemeMode.dark;
    String name = type == "hint" ? "PISTA" : "DESHACER";

    showDialog(
      context: context,
      barrierDismissible: false,
      builder: (context) => AlertDialog(
        backgroundColor: isDark ? const Color(0xFF1E1E1E) : Colors.white,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(24)),
        title: Text("¿NECESITAS UNA $name?", textAlign: TextAlign.center, style: const TextStyle(fontFamily: 'Orbitron', fontSize: 16)),
        content: const Text("Mira un video corto y recibe una recompensa gratuita.", textAlign: TextAlign.center),
        actionsAlignment: MainAxisAlignment.center,
        actions: [
          TextButton(onPressed: () => Navigator.pop(context), child: const Text("LUEGO", style: TextStyle(color: Colors.grey))),
          ElevatedButton(
            style: ElevatedButton.styleFrom(backgroundColor: Colors.blueAccent, shape: const StadiumBorder()),
            onPressed: () { Navigator.pop(context); _handleRewardedPowerUp(type); },
            child: const Text("VER ANUNCIO", style: TextStyle(color: Colors.white)),
          ),
        ],
      ),
    );
  }

  // --- ANUNCIOS HÍBRIDOS ---

  void _initUserStream() {
    final uid = FirebaseAuth.instance.currentUser?.uid;
    if (uid != null) {
      _userStream = FirebaseFirestore.instance.collection('users').doc(uid).snapshots();
    }
  }

  void _handleRestartWithAd() {
    if (kIsWeb) {
      js.context.callMethod('showWebAd', ['next']);
      _resetLevel();
    } else {
      AdService.showInterstitialWithCounter(() {
        if (mounted) _resetLevel();
      });
    }
  }

  void _handleRewardedPowerUp(String type) {
    if (_isProcessingReward) return;
    setState(() => _isProcessingReward = true);

    if (kIsWeb) {
      js.context.callMethod('showWebAd', ['reward']);
      _grantReward(type);
    } else {
      if (AdService.isRewardedReady()) {
        _showVideoReward(type);
      } else {
        AdService.loadRewarded();
        Future.delayed(const Duration(seconds: 2), () {
          if (mounted) {
            setState(() => _isProcessingReward = false);
            if (AdService.isRewardedReady()) _showVideoReward(type);
          }
        });
      }
    }
  }

  void _showVideoReward(String type) {
    AdService.showRewarded(
      onRewardEarned: () => _grantReward(type),
      onAdClosed: () { 
        if (mounted) setState(() => _isProcessingReward = false); 
        AdService.loadRewarded(); 
      },
    );
  }

  void _grantReward(String type) async {
    await DataService.addPowerUpStock(type, 1);
    await _loadPowerUps();
    if (mounted) {
      setState(() => _isProcessingReward = false);
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text("¡Has ganado 1 ${type == 'hint' ? 'pista' : 'deshacer'}!"))
      );
    }
  }

  void _loadBanner() {
    _bannerAd = BannerAd(
      adUnitId: AdService.bannerId,
      size: AdSize.banner,
      request: const AdRequest(),
      listener: BannerAdListener(
        onAdLoaded: (ad) { if (mounted) setState(() {}); },
        onAdFailedToLoad: (ad, error) => ad.dispose(),
      ),
    )..load(); 
  }

  // --- UI BUILDERS ---

  @override
  Widget build(BuildContext context) {
    return ValueListenableBuilder<ThemeMode>(
      valueListenable: themeNotifier,
      builder: (_, mode, __) {
        bool isDark = mode == ThemeMode.dark;
        return Scaffold(
          backgroundColor: isDark ? const Color(0xFF121212) : const Color(0xFFF8F9FB),
          body: SafeArea(
            child: Stack(
              children: [
                Column(
                  children: [
                    _buildTopBar(isDark), 
                    _buildStarProgressBar(isDark),
                    _buildStarCountRow(), 
                    Expanded(
                      child: Container(
                        margin: const EdgeInsets.fromLTRB(15, 5, 15, 10),
                        decoration: BoxDecoration(
                          color: isDark ? const Color(0xFF1E1E1E) : Colors.white,
                          borderRadius: BorderRadius.circular(32),
                          boxShadow: [BoxShadow(color: Colors.black.withOpacity(0.05), blurRadius: 10, offset: const Offset(0, 4))]
                        ),
                        child: ClipRRect(
                          borderRadius: BorderRadius.circular(32),
                          child: GameWidget<DotchysGame>(
                            game: _game,
                            loadingBuilder: (context) => const GameLoadingScreen(),
                          ),
                        ),
                      ),
                    ),
                    _buildPowerUpsBar(isDark),
                    if (!kIsWeb && _bannerAd != null)
                      SizedBox(
                        width: _bannerAd!.size.width.toDouble(),
                        height: _bannerAd!.size.height.toDouble(),
                        child: AdWidget(ad: _bannerAd!),
                      ),
                  ],
                ),
                if (_isProcessingReward) 
                  Container(
                    color: Colors.black45,
                    child: const Center(child: CircularProgressIndicator(color: Colors.amber)),
                  ),
              ],
            ),
          ),
        );
      }
    );
  }

  Widget _buildTopBar(bool isDark) {
    final textColor = isDark ? Colors.white : const Color(0xFF1A1A2E);
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          IconButton(
            onPressed: () => Navigator.pop(context),
            icon: Icon(Icons.home_rounded, color: textColor.withOpacity(0.7), size: 30),
          ),
          Column(
            children: [
              Text("NIVEL ${_game.level}", style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w900, fontFamily: 'Orbitron')),
              StreamBuilder<DocumentSnapshot>(
                stream: _userStream,
                builder: (context, snapshot) {
                  int coins = 0;
                  int cloudScore = 0;
                  if (snapshot.hasData && snapshot.data!.exists) {
                    final data = snapshot.data!.data() as Map<String, dynamic>;
                    coins = data['coins'] ?? 0;
                    cloudScore = data['score'] ?? 0;
                  }
                  return Row(
                    children: [
                      Text("$cloudScore PTS", style: const TextStyle(color: Colors.blueAccent, fontSize: 11, fontFamily: 'Orbitron')),
                      const SizedBox(width: 12),
                      const Icon(Icons.monetization_on, color: Colors.amber, size: 14),
                      const SizedBox(width: 4),
                      Text("$coins", style: TextStyle(color: textColor.withOpacity(0.9), fontSize: 11, fontFamily: 'Orbitron')),
                    ],
                  );
                },
              ),
            ],
          ),
          IconButton(
            onPressed: () { _game.pauseEngine(); _showPauseDialog(isDark); },
            icon: const Icon(Icons.pause_circle_filled_rounded, color: Colors.blueAccent, size: 35),
          ),
        ],
      ),
    );
  }

  Widget _buildStarProgressBar(bool isDark) {
    return ListenableBuilder(
      listenable: _game,
      builder: (context, _) {
        double progress = _game.fillPercentage.clamp(0.0, 1.0);
        return Container(
          width: 250, height: 14,
          margin: const EdgeInsets.symmetric(vertical: 8),
          child: Stack(
            alignment: Alignment.centerLeft,
            children: [
              Container(decoration: BoxDecoration(color: isDark ? Colors.white10 : Colors.black12, borderRadius: BorderRadius.circular(10))),
              FractionallySizedBox(
                widthFactor: progress,
                child: Container(decoration: BoxDecoration(
                  gradient: const LinearGradient(colors: [Colors.blueAccent, Colors.cyanAccent]),
                  borderRadius: BorderRadius.circular(10),
                )),
              ),
              _buildStarMilestone(0.15, progress >= 0.15),
              _buildStarMilestone(0.50, progress >= 0.50),
              _buildStarMilestone(0.75, progress >= 0.75),
            ],
          ),
        );
      },
    );
  }

  Widget _buildStarMilestone(double position, bool achieved) {
    return Positioned(left: 250 * position - 7, child: Icon(Icons.star_rounded, size: 16, color: achieved ? Colors.amber : Colors.grey.withOpacity(0.5)));
  }

  Widget _buildStarCountRow() {
    return ListenableBuilder(
      listenable: _game,
      builder: (context, _) {
        int stars = 0;
        if (_game.fillPercentage >= 0.75) stars = 3;
        else if (_game.fillPercentage >= 0.50) stars = 2;
        else if (_game.fillPercentage >= 0.15) stars = 1;
        return Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: List.generate(3, (i) => Icon(i < stars ? Icons.star_rounded : Icons.star_outline_rounded, color: i < stars ? Colors.amber : Colors.grey.withOpacity(0.3))),
        );
      },
    );
  }

  Widget _buildPowerUpsBar(bool isDark) {
    return Container(
      padding: const EdgeInsets.symmetric(vertical: 12, horizontal: 20),
      decoration: BoxDecoration(color: isDark ? const Color(0xFF1E1E1E) : Colors.white, borderRadius: const BorderRadius.vertical(top: Radius.circular(30))),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceAround,
        children: [
          _powerUpItem(Icons.lightbulb_rounded, "Pista", _hintsNotifier, isDark, () => _usePowerUp("hint")),
          _powerUpItem(Icons.refresh_rounded, "Reiniciar", null, isDark, _handleRestartWithAd),
          _powerUpItem(Icons.undo_rounded, "Deshacer", _undosNotifier, isDark, () => _usePowerUp("undo")),
        ],
      ),
    );
  }

  Widget _powerUpItem(IconData icon, String label, ValueNotifier<int>? notifier, bool isDark, VoidCallback onTap) {
    final accentColor = isDark ? Colors.blueAccent : const Color(0xFF1A1A2E);
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(20),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Stack(
            alignment: Alignment.center,
            clipBehavior: Clip.none, 
            children: [
              Container(padding: const EdgeInsets.all(10), decoration: BoxDecoration(color: isDark ? Colors.white.withOpacity(0.05) : const Color(0xFFF0F2F5), shape: BoxShape.circle), child: Icon(icon, color: accentColor, size: 26)),
              if (notifier != null)
                Positioned(
                  right: -5, top: -5,
                  child: ValueListenableBuilder<int>(
                    valueListenable: notifier,
                    builder: (context, count, _) => Container(
                      padding: const EdgeInsets.all(4),
                      decoration: const BoxDecoration(color: Colors.redAccent, shape: BoxShape.circle),
                      constraints: const BoxConstraints(minWidth: 18, minHeight: 18),
                      child: Text(count > 0 ? "$count" : "+", textAlign: TextAlign.center, style: const TextStyle(color: Colors.white, fontSize: 9, fontWeight: FontWeight.bold)),
                    ),
                  ),
                ),
            ],
          ),
          const SizedBox(height: 4),
          Text(label, style: TextStyle(color: isDark ? Colors.white60 : Colors.black54, fontSize: 10, fontWeight: FontWeight.bold)),
        ],
      ),
    );
  }

  void _showPauseDialog(bool isDark) {
    showDialog(
      context: context,
      barrierDismissible: false,
      builder: (context) => AlertDialog(
        backgroundColor: isDark ? const Color(0xFF1E1E1E) : Colors.white,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
        title: const Text("PAUSA", textAlign: TextAlign.center, style: TextStyle(fontFamily: 'Orbitron')),
        actionsAlignment: MainAxisAlignment.center,
        actions: [
          ElevatedButton(
            style: ElevatedButton.styleFrom(backgroundColor: Colors.blueAccent, shape: const StadiumBorder()),
            onPressed: () { _game.resumeEngine(); Navigator.pop(context); }, 
            child: const Text("CONTINUAR", style: TextStyle(color: Colors.white, fontWeight: FontWeight.bold))
          )
        ],
      ),
    );
  }
}