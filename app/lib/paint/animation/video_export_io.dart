import 'dart:io';

import 'package:flutter/services.dart';
import 'package:path_provider/path_provider.dart';

/// Android 原生 H.264 编码；其它平台回退到序列帧/GIF。
class VideoExport {
  const VideoExport._();

  static const _channel = MethodChannel('co2/video');

  static bool get supported => Platform.isAndroid;

  static Future<String?> export({
    required int count,
    required int fps,
    required Size size,
    required Future<Uint8List?> Function(int index) framePng,
  }) async {
    if (!supported || count <= 0) return null;
    final dir = await getTemporaryDirectory();
    final root = Directory(
      '${dir.path}/co2_video_${DateTime.now().millisecondsSinceEpoch}',
    );
    await root.create(recursive: true);
    final paths = <String>[];
    for (var i = 0; i < count; i++) {
      final bytes = await framePng(i);
      if (bytes == null) continue;
      final file = File('${root.path}/frame_${i.toString().padLeft(4, '0')}.png');
      await file.writeAsBytes(bytes, flush: true);
      paths.add(file.path);
    }
    if (paths.isEmpty) return null;
    final output = '${root.path}/animation.mp4';
    final path = await _channel.invokeMethod<String>('encodeVideo', {
      'paths': paths,
      'fps': fps,
      'width': size.width.round(),
      'height': size.height.round(),
      'output': output,
    });
    for (final file in paths) {
      try {
        File(file).deleteSync();
      } catch (_) {}
    }
    return path;
  }
}
