import 'package:audioplayers/audioplayers.dart';
import 'package:flutter/services.dart';

enum BaithakSound {
  woodTap('wood_tap.wav'),
  chessMove('chess_move.wav'),
  chessCapture('chess_capture.wav'),
  chessCheck('chess_check.wav'),
  diceRoll('dice_roll.wav'),
  carromFlick('carrom_flick.wav'),
  carromClack('carrom_clack.wav'),
  carromPocket('carrom_pocket.wav'),
  ladderUp('ladder_up.wav'),
  snakeDown('snake_down.wav'),
  victory('victory.wav');

  const BaithakSound(this.file);
  final String file;
}

/// Offline audio and haptic feedback service respecting user preferences.
class AudioService {
  AudioService._();
  static final AudioService instance = AudioService._();

  bool soundEnabled = true;
  bool hapticsEnabled = true;

  final List<AudioPlayer> _pool = [];
  int _nextIdx = 0;
  bool _initialized = false;

  void init() {
    if (_initialized) return;
    _initialized = true;
    try {
      for (var i = 0; i < 4; i++) {
        final p = AudioPlayer();
        p.setReleaseMode(ReleaseMode.stop);
        _pool.add(p);
      }
    } catch (_) {
      // Safe fallback in headless tests or restricted audio environments.
    }
  }

  Future<void> play(BaithakSound sound, {double volume = 0.72}) async {
    if (!soundEnabled) return;
    try {
      if (!_initialized) init();
      if (_pool.isEmpty) return;
      final player = _pool[_nextIdx % _pool.length];
      _nextIdx++;
      await player.stop();
      await player.play(
        AssetSource('audio/${sound.file}'),
        volume: volume.clamp(0.0, 1.0),
      );
    } catch (_) {
      // Silently ignore audio errors so gameplay is never interrupted.
    }
  }

  void hapticLight() {
    if (!hapticsEnabled) return;
    try {
      HapticFeedback.lightImpact();
    } catch (_) {}
  }

  void hapticMedium() {
    if (!hapticsEnabled) return;
    try {
      HapticFeedback.mediumImpact();
    } catch (_) {}
  }

  void hapticSelection() {
    if (!hapticsEnabled) return;
    try {
      HapticFeedback.selectionClick();
    } catch (_) {}
  }
}
