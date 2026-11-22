import 'dart:async';
import 'dart:math' as math;
import 'dart:typed_data';
import 'dart:ui';

/// 颗粒滤镜用的噪点纹理，启动时生成一次。
///
/// 中间调噪声 + overlay 混合：亮部提亮、暗部压暗，接近胶片颗粒的观感。
class GrainTexture {
  const GrainTexture._();

  static Image? image;

  static Future<void> ensure() async {
    if (image != null) return;
    const size = 160;
    final pixels = Uint8List(size * size * 4);
    final random = math.Random(7);
    for (var i = 0; i < size * size; i++) {
      final value = 80 + random.nextInt(96);
      final offset = i * 4;
      pixels[offset] = value;
      pixels[offset + 1] = value;
      pixels[offset + 2] = value;
      pixels[offset + 3] = 255;
    }
    final completer = Completer<Image>();
    decodeImageFromPixels(
      pixels,
      size,
      size,
      PixelFormat.rgba8888,
      completer.complete,
    );
    image = await completer.future;
  }
}
