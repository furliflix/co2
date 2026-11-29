import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter/foundation.dart';

/// Impeller-only 的分色光照 shader；不可用时由画布回退到高度浮雕。
class LightingShader {
  const LightingShader._();

  static ui.Image? _empty;

  static ui.Image _emptyHeight() {
    final cached = _empty;
    if (cached != null) return cached;
    final recorder = ui.PictureRecorder();
    final canvas = ui.Canvas(recorder);
    canvas.drawRect(
      const ui.Rect.fromLTWH(0, 0, 1, 1),
      ui.Paint()..color = const ui.Color(0x00000000),
    );
    final picture = recorder.endRecording();
    final image = picture.toImageSync(1, 1);
    picture.dispose();
    _empty = image;
    return image;
  }

  static ui.FragmentProgram? _program;
  static ui.FragmentShader? _shader;
  static bool _failed = false;

  static bool get available => !_failed && _shader != null;

  static Future<void> load() async {
    try {
      if (!ui.ImageFilter.isShaderFilterSupported) return;
      _program ??= await ui.FragmentProgram.fromAsset('shaders/lighting.frag');
      _shader ??= _program!.fragmentShader();
    } catch (_) {
      _shader = null;
      _failed = true;
    }
  }

  static ui.ImageFilter? filter({
    required ui.Size size,
    required double angle,
    required int bands,
    required double relief,
    required ui.Color color,
    required double intensity,
    required double shadow,
    required double ambient,
    required double rim,
    ui.Image? height,
  }) {
    final shader = _shader;
    if (shader == null || size.isEmpty) return null;
    try {
      final radians = angle * math.pi / 180;
      shader
        ..setFloat(0, size.width)
        ..setFloat(1, size.height)
        ..setFloat(2, math.sin(radians))
        ..setFloat(3, math.cos(radians))
        ..setFloat(4, bands.toDouble())
        ..setFloat(5, relief.clamp(0.0, 1.0))
        ..setFloat(6, color.r)
        ..setFloat(7, color.g)
        ..setFloat(8, color.b)
        ..setFloat(9, intensity.clamp(0.0, 1.0))
        ..setFloat(10, shadow.clamp(0.0, 1.0))
        ..setFloat(11, ambient.clamp(0.0, 1.0))
        ..setFloat(12, rim.clamp(0.0, 1.0))
        ..setImageSampler(1, height ?? _emptyHeight());
      return ui.ImageFilter.shader(
        shader,
        filterQuality: ui.FilterQuality.low,
      );
    } catch (error) {
      // 某些 GPU/驱动接受 shader 创建但拒绝 uniform；本进程永久回退 2D 光影。
      debugPrint('CO2 lighting shader disabled: $error');
      _failed = true;
      _shader = null;
      return null;
    }
  }
}
