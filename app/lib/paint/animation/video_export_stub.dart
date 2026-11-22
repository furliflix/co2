import 'dart:typed_data';
import 'dart:ui';

class VideoExport {
  const VideoExport._();

  static bool get supported => false;

  static Future<String?> export({
    required int count,
    required int fps,
    required Size size,
    required Future<Uint8List?> Function(int index) framePng,
  }) async =>
      null;
}
