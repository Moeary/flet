import 'package:flet_video/src/utils/gestures.dart';
import 'package:flet_video/src/utils/video.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:media_kit/media_kit.dart';
import 'package:media_kit_video/media_kit_video.dart';
import 'package:screen_brightness_platform_interface/screen_brightness_platform_interface.dart';

class _Player extends Fake implements Player {
  final volumes = <double>[];

  @override
  Future<void> setVolume(double volume) async => volumes.add(volume);
}

class _Screen extends ScreenBrightnessPlatform {
  double? brightness;
  final settings = <double?>[];

  @override
  Future<bool> get hasApplicationScreenBrightnessChanged async =>
      brightness != null;

  @override
  Future<double> get application async => brightness!;

  @override
  Future<void> setApplicationScreenBrightness(double value) async {
    settings.add(brightness = value);
  }

  @override
  Future<void> resetApplicationScreenBrightness() async {
    settings.add(brightness = null);
  }
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late _Player player;
  late _Screen screen;
  late VideoGestures gestures;
  final original = ScreenBrightnessPlatform.instance;

  setUp(() {
    debugDefaultTargetPlatformOverride = TargetPlatform.android;
    ScreenBrightnessPlatform.instance = screen = _Screen();
    gestures = VideoGestures(player = _Player());
  });

  tearDown(() async {
    await gestures.dispose();
    ScreenBrightnessPlatform.instance = original;
    debugDefaultTargetPlatformOverride = null;
  });

  MaterialVideoControlsTheme controls(Map<String, dynamic> value) =>
      wrapVideoControlsTheme(const SizedBox(), value, ThemeData(), gestures)
          as MaterialVideoControlsTheme;

  test('volume drags set player volume and leave brightness alone', () async {
    final theme = controls(
        {'_type': 'material', 'volume_gesture': true, 'initial_volume': 0.3});
    expect(theme.normal.initialVolume, 0.3);
    expect(theme.normal.onBrightnessChanged, isNull);
    theme.normal.onVolumeChanged!(0.375);
    theme.fullscreen.onVolumeChanged!(0);
    await gestures.dispose();
    theme.normal.onVolumeChanged!(1);
    expect(player.volumes, [37.5, 0]);
    expect(screen.settings, isEmpty);
  });

  test('fullscreen brightness drags are scoped to the player lifetime',
      () async {
    debugDefaultTargetPlatformOverride = TargetPlatform.iOS;
    final theme = controls({
      'fullscreen': {
        '_type': 'adaptive',
        'material': {'brightness_gesture': true},
      }
    });
    expect(theme.normal.onBrightnessChanged, isNull);
    expect(theme.fullscreen.onVolumeChanged, isNull);
    theme.fullscreen.onBrightnessChanged!(0);
    theme.fullscreen.onBrightnessChanged!(0.75);
    await pumpEventQueue();
    expect(screen.settings, [0.05, 0.75]);
    await gestures.dispose();
    theme.fullscreen.onBrightnessChanged!(0.9);
    await pumpEventQueue();
    expect(screen.settings, [0.05, 0.75, null]);
  });

  test('only the latest player restores the previous app brightness', () async {
    screen.brightness = 0.6;
    final theme = controls({
      '_type': 'adaptive',
      'material': {'brightness_gesture': true}
    });
    final other = VideoGestures(_Player());
    theme.normal.onBrightnessChanged!(0.2);
    other.bind(theme.normal).onBrightnessChanged!(0.8);
    await pumpEventQueue();
    await gestures.dispose();
    expect(screen.settings, [0.2, 0.8]);
    await other.dispose();
    expect(screen.settings, [0.2, 0.8, 0.6]);
  });

  test('desktop leaves both mobile callbacks unset', () {
    debugDefaultTargetPlatformOverride = TargetPlatform.windows;
    final theme = controls({
      '_type': 'material',
      'brightness_gesture': true,
      'volume_gesture': true
    });
    expect(theme.normal.onBrightnessChanged, isNull);
    expect(theme.normal.onVolumeChanged, isNull);
  });
}
