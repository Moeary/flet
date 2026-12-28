import 'package:flutter/foundation.dart';
import 'package:media_kit/media_kit.dart';
import 'package:media_kit_video/media_kit_video.dart';
import 'package:screen_brightness_platform_interface/screen_brightness_platform_interface.dart';

/// Connects the mobile controls to their player and the app window.
class VideoGestures {
  VideoGestures(this._player);

  final Player _player;
  bool _disposed = false;

  // Brightness belongs to the window. Serialize drags and teardown so that
  // removing an older player cannot undo another player's adjustment.
  static Future<void> _pending = Future.value();
  static VideoGestures? _owner;
  static double? _previous;

  MaterialVideoControlsThemeData bind(MaterialVideoControlsThemeData theme) {
    if (kIsWeb ||
        (defaultTargetPlatform != TargetPlatform.android &&
            defaultTargetPlatform != TargetPlatform.iOS)) {
      return theme;
    }
    return theme.copyWith(
      onVolumeChanged: theme.volumeGesture ? _setVolume : null,
      onBrightnessChanged: theme.brightnessGesture ? _setBrightness : null,
    );
  }

  Future<void> _setVolume(double value) async {
    if (_disposed) return;
    try {
      await _player.setVolume(value.clamp(0.0, 1.0) * 100);
    } catch (error) {
      debugPrint('Changing video volume failed: $error');
    }
  }

  void _setBrightness(double value) {
    if (_disposed) return;
    _pending = _pending.then((_) async {
      if (_disposed) return;
      final screen = ScreenBrightnessPlatform.instance;
      try {
        if (_owner == null) {
          _previous = await screen.hasApplicationScreenBrightnessChanged
              ? await screen.application
              : null;
        }
        await screen.setApplicationScreenBrightness(value.clamp(0.05, 1.0));
        _owner = this;
      } catch (error) {
        debugPrint('Changing video brightness failed: $error');
      }
    });
  }

  Future<void> dispose() {
    _disposed = true;
    return _pending = _pending.then((_) async {
      if (_owner != this) return;
      _owner = null;
      final screen = ScreenBrightnessPlatform.instance;
      try {
        if (_previous == null) {
          await screen.resetApplicationScreenBrightness();
        } else {
          await screen.setApplicationScreenBrightness(_previous!);
        }
      } catch (error) {
        debugPrint('Restoring video brightness failed: $error');
      }
    });
  }
}
