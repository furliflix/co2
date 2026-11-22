import 'dart:async';
import 'package:co2/i18n/i18n.dart';
import 'dart:math' as math;
import 'dart:typed_data';
import 'dart:ui' as ui;

import '../model/brush.dart';
import 'abr_parser.dart';

/// 把 .abr 里的灰度蒙版转成可以画的笔尖。
///
/// 过大的图按比例降采样到 [maxSize] 以内：Photoshop 笔刷动辄 2000px，
/// 原样解码一支就要 16MB，导入一组会直接把手机内存打满。
Future<List<BrushTip>> importAbr(
  Uint8List bytes, {
  int maxSize = 512,
  int limit = 24,
}) async {
  final parsed = AbrParser.parse(bytes);
  if (parsed.isEmpty) {
    throw AbrException(t('文件里没有可用的采样笔尖（可能全是程序化笔刷）'));
  }

  final tips = <BrushTip>[];
  for (var i = 0; i < parsed.length && tips.length < limit; i++) {
    final source = parsed[i];
    final longest = math.max(source.width, source.height);
    final scale = math.min(1.0, maxSize / longest);
    final width = math.max(1, (source.width * scale).round());
    final height = math.max(1, (source.height * scale).round());

    final pixels = _maskToPixels(source, width, height);
    final image = await _decodeImage(pixels, width, height);

    tips.add(BrushTip(
      id: 'abr-${DateTime.now().microsecondsSinceEpoch}-$i',
      name: source.name.isEmpty ? t('笔尖 {n}', {'n': '${tips.length + 1}'}) : source.name,
      image: image,
      sourceSize: width.toDouble(),
    ));
  }
  return tips;
}

/// 灰度蒙版 → 预乘 alpha 的白色 RGBA。绘制时用 srcIn 染色。
Uint8List _maskToPixels(AbrTip source, int width, int height) {
  final pixels = Uint8List(width * height * 4);
  final scaleX = source.width / width;
  final scaleY = source.height / height;

  for (var y = 0; y < height; y++) {
    final sy = (y * scaleY).floor().clamp(0, source.height - 1);
    for (var x = 0; x < width; x++) {
      final sx = (x * scaleX).floor().clamp(0, source.width - 1);
      final alpha = source.alpha[sy * source.width + sx];
      final o = (y * width + x) * 4;
      pixels[o] = alpha;
      pixels[o + 1] = alpha;
      pixels[o + 2] = alpha;
      pixels[o + 3] = alpha;
    }
  }
  return pixels;
}

Future<ui.Image> _decodeImage(Uint8List pixels, int width, int height) {
  final completer = Completer<ui.Image>();
  ui.decodeImageFromPixels(
    pixels,
    width,
    height,
    ui.PixelFormat.rgba8888,
    completer.complete,
  );
  return completer.future;
}
