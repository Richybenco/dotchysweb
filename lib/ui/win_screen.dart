import 'dart:io';
import 'dart:js' as js; 
import 'package:flutter/material.dart';
import 'package:flutter/foundation.dart';
import 'package:confetti/confetti.dart';
import 'package:share_plus/share_plus.dart';
import 'package:screenshot/screenshot.dart';
import 'package:flutter/services.dart';
import 'package:path_provider/path_provider.dart';
import 'dart:math' as math;

import '../services/audio_service.dart';
import '../services/data_service.dart';
import '../services/ad_service.dart'; 
import '../game/dotchys_game.dart'; 
import '../main.dart'; 

class WinScreen extends StatefulWidget {
  final int level;
  final double fillPercentage; 
  final VoidCallback onRetry;
  final VoidCallback onContinue;
  final DotchysGame game; 

  const WinScreen({
    super.key,
    required this.level,
    required this.fillPercentage, 
    required this.onRetry,
    required this.onContinue,
    required this.game, 
  });

  @override
  State<WinScreen> createState() => _WinScreenState();
}

class _WinScreenState extends State<WinScreen> with TickerProviderStateMixin {
  final ScreenshotController _screenshotController = ScreenshotController();
  
  late ConfettiController _confettiController;
  late AnimationController _starsController; 
  
  bool _isProcessingAd = false;
  bool _isNavigating = false; 
  bool _coinsDoubled = false;
  
  int _earnedCoins = 25; 
  int _finalStars = 1;
  int _calculatedScore = 0;
  int _starsPlayed = 0;

  String _rewardType = ""; 
  IconData _rewardIcon = Icons.help_outline;

  @override
  void initState() {
    super.initState();
    _finalStars = _calculateStarsValue(widget.fillPercentage);
    _calculatedScore = _finalStars * 100; 

    _confettiController = ConfettiController(duration: const Duration(seconds: 4));
    _starsController = AnimationController(duration: const Duration(milliseconds: 1500), vsync: this);

    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      if (soundsNotifier.value) AudioService.playWin();
      _confettiController.play();
      _starsController.forward();
    });

    _starsController.addListener(_handleStarEffects);
  }

  void _handleStarEffects() {
    if (!mounted) return;
    double t = _starsController.value;
    if (t >= 0.2 && _starsPlayed == 0 && _finalStars >= 1) _playStarEffect(1);
    else if (t >= 0.4 && _starsPlayed == 1 && _finalStars >= 2) _playStarEffect(2);
    else if (t >= 0.6 && _starsPlayed == 2 && _finalStars >= 3) _playStarEffect(3);
  }

  void _playStarEffect(int starNumber) {
    _starsPlayed = starNumber;
    if (soundsNotifier.value) AudioService.playStar(); 
    HapticFeedback.mediumImpact();
  }

  int _calculateStarsValue(double percentage) {
    if (percentage >= 0.75) return 3; 
    if (percentage >= 0.50) return 2;
    return 1;
  }

  @override
  void dispose() {
    _confettiController.dispose();
    _starsController.dispose();
    super.dispose();
  }

  // --- LÓGICA DE NEGOCIO ---

  Future<void> _saveProgress() async {
    try {
      await DataService.saveLevelProgress(
        widget.level, 
        _finalStars, 
        _calculatedScore, 
        coinsToEarn: _earnedCoins
      );
    } catch (e) {
      debugPrint("Error al guardar: $e");
    }
  }

  void _handleContinue() async {
    if (_isNavigating) return;
    setState(() => _isNavigating = true);
    if (soundsNotifier.value) AudioService.playClick();
    
    await _saveProgress();

    if (kIsWeb) {
      // Intenta llamar al anuncio web si existe la función en el index.html
      try { js.context.callMethod('showWebAd', ['next']); } catch(e){}
      _executeNavigation();
    } else {
      AdService.showInterstitialWithCounter(() => _executeNavigation());
    }
  }

  void _executeNavigation() {
    if (mounted) {
      Navigator.of(context).pop(); 
      widget.onContinue();                 
    }
  }

  void _handleDoubleCoins() {
    if (_isProcessingAd || _isNavigating || _coinsDoubled) return;
    if (soundsNotifier.value) AudioService.playClick();
    setState(() => _isProcessingAd = true);

    if (kIsWeb) {
      try { js.context.callMethod('showWebAd', ['reward']); } catch(e){}
      _grantDoubleCoins();
    } else if (AdService.isRewardedReady()) {
      AdService.showRewarded(
        onRewardEarned: _grantDoubleCoins,
        onAdClosed: () => setState(() => _isProcessingAd = false),
      );
    } else {
      setState(() => _isProcessingAd = false);
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text("Video no disponible en este momento"))
      );
    }
  }

  void _grantDoubleCoins() {
    if (mounted) {
      setState(() {
        _earnedCoins *= 2; 
        _coinsDoubled = true;
        _isProcessingAd = false;
      });
      if (soundsNotifier.value) AudioService.playPop();
    }
  }

  void _showPowerUpRewardAd() {
    if (_isProcessingAd || _isNavigating) return;
    if (soundsNotifier.value) AudioService.playClick();
    
    setState(() => _isProcessingAd = true);

    if (kIsWeb) {
      try { js.context.callMethod('showWebAd', ['reward']); } catch(e){}
      _processPowerUpGift();
    } else if (AdService.isRewardedReady()) {
      AdService.showRewarded(
        onRewardEarned: _processPowerUpGift, 
        onAdClosed: () => setState(() => _isProcessingAd = false),
      );
    } else {
      AdService.loadRewarded();
      setState(() => _isProcessingAd = false);
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text("Buscando regalo... reintenta en un momento"))
      );
    }
  }

  void _processPowerUpGift() async {
    final random = math.Random();
    String type = random.nextBool() ? 'hint' : 'undo';
    await DataService.addPowerUpStock(type, 1); 
    
    _rewardType = type == 'hint' ? "+1 PISTA 💡" : "+1 DESHACER ↩️";
    _rewardIcon = type == 'hint' ? Icons.lightbulb_outline_rounded : Icons.history_rounded;

    if (mounted) {
      setState(() => _isProcessingAd = false);
      _showSuccessRewardDialog();
    }
  }

  void _showSuccessRewardDialog() {
    final isDark = themeNotifier.value == ThemeMode.dark;
    showDialog(
      context: context,
      barrierDismissible: false,
      builder: (context) => AlertDialog(
        backgroundColor: isDark ? const Color(0xFF2C2C2C) : Colors.white,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(30)),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(_rewardIcon, color: Colors.orangeAccent, size: 60),
            const SizedBox(height: 15),
            const Text("¡SORPRESA!", style: TextStyle(fontWeight: FontWeight.w900, fontSize: 18, fontFamily: 'Orbitron')),
            const SizedBox(height: 15),
            Text("Has recibido:\n$_rewardType", textAlign: TextAlign.center, style: const TextStyle(height: 1.5, fontWeight: FontWeight.bold)),
            const SizedBox(height: 30),
            _actionButton("GENIAL", Icons.check_circle_outline, Colors.orangeAccent, Colors.white, () => Navigator.pop(context), isDark),
          ],
        ),
      ),
    );
  }

  Future<void> _shareProgress() async {
    try {
      final bytes = await _screenshotController.capture();
      // CORRECCIÓN: Quitamos 'const' porque el mensaje usa interpolación de variables
      final String message = "¡Superé el nivel ${widget.level} con $_calculatedScore puntos en Dotchys! 🏆✨";
      
      if (bytes != null && !kIsWeb) {
        final directory = await getTemporaryDirectory();
        final imagePath = '${directory.path}/win.png';
        final file = File(imagePath);
        await file.writeAsBytes(bytes);
        await Share.shareXFiles([XFile(imagePath)], text: message);
      } else {
        await Share.share(message);
      }
    } catch (e) {
      debugPrint("Error al compartir: $e");
    }
  }

  // --- UI BUILDERS ---

  @override
  Widget build(BuildContext context) {
    final isDark = themeNotifier.value == ThemeMode.dark;
    final textColor = isDark ? Colors.white : const Color(0xFF1A1A2E);

    return Screenshot(
      controller: _screenshotController,
      child: Scaffold(
        backgroundColor: isDark ? const Color(0xFF1E1E1E) : const Color(0xFFF8F9FA),
        body: Stack(
          alignment: Alignment.center,
          children: [
            _buildBackground(isDark),
            SafeArea(
              child: SingleChildScrollView(
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    const SizedBox(height: 20),
                    _buildAnimatedTrophy(),
                    Text("¡NIVEL COMPLETADO!", 
                      style: TextStyle(color: textColor, fontSize: 22, fontWeight: FontWeight.w900, fontFamily: 'Orbitron')),
                    const SizedBox(height: 25),
                    _buildResultsCard(_finalStars, isDark),
                    const SizedBox(height: 30),
                    
                    if (!_coinsDoubled) ...[
                      _actionButton(_isProcessingAd ? "CARGANDO..." : "x2 MONEDAS 📺", Icons.double_arrow_rounded, Colors.green, Colors.white, _handleDoubleCoins, isDark),
                      const SizedBox(height: 12),
                    ],

                    _actionButton("SIGUIENTE", Icons.play_arrow_rounded, Colors.blueAccent, Colors.white, _handleContinue, isDark),
                    const SizedBox(height: 12),
                    _actionButton("¡REGALO SORPRESA!", Icons.card_giftcard_rounded, Colors.orangeAccent, Colors.white, _showPowerUpRewardAd, isDark),
                    const SizedBox(height: 12),
                    _actionButton("REINTENTAR", Icons.replay_rounded, isDark ? Colors.white10 : const Color(0xFFF1F3F5), isDark ? Colors.white : const Color(0xFF495057), () { Navigator.pop(context); widget.onRetry(); }, isDark),
                    const SizedBox(height: 30),
                    _buildFooterButtons(isDark),
                  ],
                ),
              ),
            ),
            IgnorePointer(child: _buildConfetti()),
          ],
        ),
      ),
    );
  }

  Widget _buildResultsCard(int stars, bool isDark) {
    return Container(
      margin: const EdgeInsets.symmetric(horizontal: 40),
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        color: isDark ? Colors.white.withOpacity(0.05) : Colors.white,
        borderRadius: BorderRadius.circular(25),
        boxShadow: [BoxShadow(color: Colors.black.withOpacity(0.05), blurRadius: 20)],
      ),
      child: Column(
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: List.generate(3, (index) => Icon(
              Icons.star_rounded, size: 45, 
              color: index < stars ? Colors.amber : Colors.grey.withOpacity(0.3)
            )),
          ),
          const SizedBox(height: 15),
          Text("PUNTOS: $_calculatedScore", style: const TextStyle(fontSize: 18, fontWeight: FontWeight.bold, fontFamily: 'Orbitron')),
          const SizedBox(height: 10),
          Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              const Icon(Icons.monetization_on_rounded, color: Colors.orangeAccent, size: 28),
              const SizedBox(width: 8),
              Text("+$_earnedCoins", style: TextStyle(fontSize: 26, fontWeight: FontWeight.w900, color: _coinsDoubled ? Colors.greenAccent : Colors.orangeAccent, fontFamily: 'Orbitron')),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildBackground(bool isDark) {
    return Container(
      decoration: BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topCenter, end: Alignment.bottomCenter,
          colors: isDark ? [const Color(0xFF1E1E1E), const Color(0xFF121212)] : [const Color(0xFFF8F9FA), const Color(0xFFE9ECEF)],
        ),
      ),
    );
  }

  Widget _buildAnimatedTrophy() {
    return TweenAnimationBuilder(
      tween: Tween<double>(begin: 0, end: 1),
      duration: const Duration(seconds: 1),
      curve: Curves.elasticOut,
      builder: (context, double value, child) => Transform.scale(scale: value, child: const Icon(Icons.emoji_events_rounded, color: Colors.amber, size: 80)),
    );
  }

  Widget _actionButton(String label, IconData icon, Color color, Color textColor, VoidCallback? onPressed, bool isDark) {
    return SizedBox(
      width: 260, height: 55,
      child: ElevatedButton.icon(
        onPressed: _isNavigating ? null : onPressed,
        icon: Icon(icon, color: textColor),
        label: Text(label, style: TextStyle(color: textColor, fontWeight: FontWeight.bold, fontFamily: 'Orbitron')),
        style: ElevatedButton.styleFrom(backgroundColor: color, shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(15)), elevation: 5),
      ),
    );
  }

  Widget _buildFooterButtons(bool isDark) {
    return Row(
      mainAxisAlignment: MainAxisAlignment.center,
      children: [
        IconButton(onPressed: _shareProgress, icon: Icon(Icons.share_rounded, color: isDark ? Colors.white70 : Colors.black54)),
        const SizedBox(width: 20),
        IconButton(onPressed: () => Navigator.of(context).popUntil((route) => route.isFirst), icon: Icon(Icons.home_rounded, color: isDark ? Colors.white70 : Colors.black54)),
      ],
    );
  }

  Widget _buildConfetti() {
    return ConfettiWidget(
      confettiController: _confettiController,
      blastDirectionality: BlastDirectionality.explosive,
      colors: const [Colors.green, Colors.blue, Colors.pink, Colors.orange, Colors.purple],
    );
  }
}