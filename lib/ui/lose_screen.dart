import 'dart:math';
import 'package:flutter/material.dart';
import 'package:flutter/foundation.dart';
import 'package:share_plus/share_plus.dart';
import '../services/audio_service.dart';
import '../services/data_service.dart';
import '../services/ad_service.dart'; // Importamos el servicio centralizado
import '../game/dotchys_game.dart'; 
import '../main.dart'; 

class LoseScreen extends StatefulWidget {
  final int level;
  final int score;
  final VoidCallback onRetry;
  final DotchysGame game; 

  const LoseScreen({
    super.key,
    required this.level,
    required this.score,
    required this.onRetry,
    required this.game, 
  });

  @override
  State<LoseScreen> createState() => _LoseScreenState();
}

class _LoseScreenState extends State<LoseScreen> with SingleTickerProviderStateMixin {
  late AnimationController _controller;
  bool _isLoadingAd = false;

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(
      duration: const Duration(milliseconds: 600),
      vsync: this,
    )..forward();

    // Precargamos anuncios para que estén listos al presionar botones
    if (!kIsWeb) {
      AdService.loadInterstitial();
      AdService.loadRewarded();
    }
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  // --- MANEJO DE REINTENTO CON INTERSTITIAL ---
  void _handleRetry() {
    AudioService.playClick();
    
    void performRetry() {
      if (mounted) {
        Navigator.of(context).pop();
        widget.onRetry();
      }
    }

    // Mostramos Interstitial solo cada cierto número de intentos o niveles si lo prefieres
    // Aquí lo lanzamos si está listo para monetizar el fallo
    if (!kIsWeb && AdService.isInterstitialReady()) {
      AdService.showInterstitial(performRetry);
    } else {
      performRetry();
    }
  }

  // --- MANEJO DE RECOMPENSA (REWARDED) ---
  void _showRewarded(BuildContext context) {
    if (_isLoadingAd) return;
    AudioService.playPop();

    if (kIsWeb) {
      _giveSuperRewardAndRetry();
      return;
    }

    if (AdService.isRewardedReady()) {
      setState(() => _isLoadingAd = true);
      
      AdService.showRewarded(
        onRewardEarned: () {
          _giveSuperRewardAndRetry();
        },
        onAdClosed: () {
          if (mounted) setState(() => _isLoadingAd = false);
        },
      );
    } else {
      AdService.loadRewarded();
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text("Buscando tu ventaja... intenta de nuevo"))
      );
    }
  }

  void _giveSuperRewardAndRetry() async {
    if (!mounted) return;
    
    final random = Random();
    final isHint = random.nextBool();
    
    // Actualizamos el estado del juego
    setState(() {
      if (isHint) {
        widget.game.hints++;
      } else {
        widget.game.undos++;
      }
    });

    // Guardamos en persistencia local
    await DataService.syncPowerUps(widget.game.hints, widget.game.undos);

    if (mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          backgroundColor: Colors.blueAccent, 
          behavior: SnackBarBehavior.floating,
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
          content: Text("🚀 ¡${isHint ? 'PISTA' : 'DESHACER'} obtenido! Reiniciando...")
        ),
      );
      Navigator.of(context).pop();
      widget.onRetry();
    }
  }

  @override
  Widget build(BuildContext context) {
    final isDark = themeNotifier.value == ThemeMode.dark;
    final size = MediaQuery.of(context).size;
    final textColor = isDark ? Colors.white : const Color(0xFF2D0A0A);

    return Scaffold(
      backgroundColor: isDark ? const Color(0xFF1E1E1E) : const Color(0xFFF8F9FA),
      body: Stack(
        children: [
          if (!isDark) _buildLightBackground(),

          SafeArea(
            child: Center(
              child: SingleChildScrollView(
                padding: const EdgeInsets.symmetric(vertical: 20),
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    _buildIconHeader(),
                    const SizedBox(height: 25),
                    Text(
                      "¡VUELVE A INTENTARLO!",
                      textAlign: TextAlign.center,
                      style: TextStyle(color: textColor, fontSize: 24, fontWeight: FontWeight.w900, letterSpacing: 1.2),
                    ),
                    Text(
                      "Nivel ${widget.level} - No te rindas",
                      style: TextStyle(color: isDark ? Colors.white38 : Colors.grey.shade500, fontSize: 16, fontWeight: FontWeight.w500),
                    ),
                    const SizedBox(height: 35),
                    _buildScoreCard(isDark, size, textColor),
                    const SizedBox(height: 45),
                    _loseButton(
                      label: "REINTENTAR",
                      icon: Icons.replay_rounded,
                      bgColor: Colors.redAccent,
                      textColor: Colors.white,
                      onPressed: _handleRetry,
                      isDark: isDark,
                    ),
                    const SizedBox(height: 12),
                    _loseButton(
                      label: _isLoadingAd ? "PREPARANDO..." : "VENTAJA SORPRESA",
                      icon: Icons.card_giftcard_rounded,
                      bgColor: isDark ? Colors.blueAccent.withOpacity(0.1) : Colors.white,
                      textColor: Colors.blueAccent,
                      onPressed: () => _showRewarded(context),
                      isDark: isDark,
                    ),
                    const SizedBox(height: 40),
                    _buildFooterButtons(isDark),
                  ],
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  // --- UI COMPONENTS ---

  Widget _buildLightBackground() {
    return Container(
      decoration: const BoxDecoration(
        gradient: RadialGradient(
          center: Alignment(0, -0.3),
          radius: 1.2,
          colors: [Colors.white, Color(0xFFFFEBEE)],
        ),
      ),
    );
  }

  Widget _buildIconHeader() {
    return ScaleTransition(
      scale: CurvedAnimation(parent: _controller, curve: Curves.elasticOut),
      child: Container(
        padding: const EdgeInsets.all(20),
        decoration: BoxDecoration(
          color: Colors.redAccent.withOpacity(0.1),
          shape: BoxShape.circle,
        ),
        child: const Icon(Icons.sentiment_dissatisfied_rounded, color: Colors.redAccent, size: 80),
      ),
    );
  }

  Widget _buildScoreCard(bool isDark, Size size, Color textColor) {
    return Container(
      width: size.width * 0.7,
      padding: const EdgeInsets.symmetric(vertical: 25, horizontal: 20),
      decoration: BoxDecoration(
        color: isDark ? const Color(0xFF2C2C2C) : Colors.white,
        borderRadius: BorderRadius.circular(30),
        boxShadow: [
          BoxShadow(
            color: isDark ? Colors.black26 : Colors.redAccent.withOpacity(0.1), 
            blurRadius: 30, 
            offset: const Offset(0, 10)
          )
        ],
      ),
      child: Column(
        children: [
          Text("PUNTUACIÓN", style: TextStyle(color: isDark ? Colors.white24 : Colors.grey.shade400, fontSize: 12, fontWeight: FontWeight.bold, letterSpacing: 2)),
          Text("${widget.score}", style: TextStyle(color: textColor, fontSize: 40, fontWeight: FontWeight.w900)),
        ],
      ),
    );
  }

  Widget _loseButton({
    required String label,
    required IconData icon,
    required Color bgColor,
    required Color textColor,
    required VoidCallback onPressed,
    required bool isDark,
  }) {
    return SizedBox(
      width: 260,
      height: 55,
      child: ElevatedButton.icon(
        style: ElevatedButton.styleFrom(
          backgroundColor: bgColor,
          foregroundColor: textColor,
          elevation: isDark ? 0 : 3,
          side: (bgColor != Colors.redAccent) ? const BorderSide(color: Colors.blueAccent, width: 1.5) : null,
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(18)),
        ),
        onPressed: onPressed,
        icon: Icon(icon, size: 20),
        label: Text(label, style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 15, letterSpacing: 0.5)),
      ),
    );
  }

  Widget _buildFooterButtons(bool isDark) {
    return Row(
      mainAxisAlignment: MainAxisAlignment.center,
      children: [
        _miniButton(Icons.share_rounded, () {
          AudioService.playClick();
          Share.share("¡He conseguido ${widget.score} puntos en Dotchys! ¿Puedes superarme? 🎮🔥");
        }, isDark),
        const SizedBox(width: 30),
        _miniButton(Icons.home_filled, () {
          AudioService.playClick();
          Navigator.of(context).popUntil((route) => route.isFirst);
        }, isDark),
      ],
    );
  }

  Widget _miniButton(IconData icon, VoidCallback onTap, bool isDark) {
    return Material(
      color: isDark ? const Color(0xFF2C2C2C) : Colors.white,
      shape: const CircleBorder(),
      elevation: isDark ? 0 : 2,
      child: InkWell(
        onTap: onTap,
        customBorder: const CircleBorder(),
        child: Container(
          padding: const EdgeInsets.all(15),
          child: Icon(icon, color: isDark ? Colors.white70 : Colors.grey.shade700, size: 26),
        ),
      ),
    );
  }
}