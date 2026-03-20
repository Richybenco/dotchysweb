import 'package:audioplayers/audioplayers.dart';

class AudioService {
  // Usamos instancias separadas para música y efectos
  static final AudioPlayer _sfxPlayer = AudioPlayer();
  static final AudioPlayer _bgPlayer = AudioPlayer();

  // Estados en memoria
  static bool musicEnabled = true;
  static bool sfxEnabled = true;

  // Volúmenes actuales
  static double _musicVol = 0.4;
  static double _sfxVol = 1.0;

  // --- NUEVA FUNCIÓN: REQUERIDA POR MAIN.DART ---
  static void setVolumes(double music, double sfx) {
    _musicVol = music;
    _sfxVol = sfx;
    
    // Aplicar volumen a la música si está sonando
    _bgPlayer.setVolume(_musicVol);
    
    // Actualizar estados booleanos basados en el volumen (0 = desactivado)
    musicEnabled = music > 0;
    sfxEnabled = sfx > 0;

    if (!musicEnabled) {
      _bgPlayer.stop();
    }
  }

  // --- CONFIGURACIÓN ---
  
  static void updateSettings(bool music, bool sfx) {
    musicEnabled = music;
    sfxEnabled = sfx;
    
    // Ajustar volúmenes base
    setVolumes(music ? 0.4 : 0, sfx ? 1.0 : 0);

    if (musicEnabled) {
      startBackgroundAmbience();
    } else {
      _bgPlayer.stop();
    }
  }

  // --- EFECTOS DE SONIDO (SFX) ---

  // Función genérica interna para evitar repetición
  static Future<void> _playSfx(String path, double vol) async {
    if (!sfxEnabled) return;
    // Usamos un player dedicado para que el sonido sea inmediato
    await _sfxPlayer.play(AssetSource(path), volume: vol * _sfxVol);
  }

  static Future<void> playClick() => _playSfx('sounds/click.mp3', 0.5);
  static Future<void> playPop() => _playSfx('sounds/pop.mp3', 0.6);
  static Future<void> playLocked() => _playSfx('sounds/locked.mp3', 0.3);
  static Future<void> playStar() => _playSfx('sounds/star.mp3', 0.7);
  static Future<void> playWin() => _playSfx('sounds/win_jingle.mp3', 0.5);

  // --- MÚSICA / AMBIENTE DE FONDO ---

  static Future<void> startBackgroundAmbience() async {
    if (!musicEnabled) return;
    try {
      await _bgPlayer.setReleaseMode(ReleaseMode.loop);
      await _bgPlayer.setVolume(_musicVol);
      await _bgPlayer.play(AssetSource('sounds/white_noise.mp3'));
    } catch (e) {
      print("Error iniciando música: $e");
    }
  }

  static Future<void> stopBackgroundAmbience() async {
    await _bgPlayer.stop();
  }
}