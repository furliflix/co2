import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:path_provider/path_provider.dart';

/// 崩溃/未捕获异常落盘。不上传、不弹窗，只在本地留一份可查的日志。
class CrashLog {
  const CrashLog._();

  static Future<void> record(Object error, StackTrace? stack) async {
    if (kIsWeb) return;
    try {
      final base = await getApplicationDocumentsDirectory();
      final dir = Directory('${base.path}/canvas_of_our_own/logs');
      if (!await dir.exists()) await dir.create(recursive: true);
      final file = File('${dir.path}/crash.log');
      final now = DateTime.now().toIso8601String();
      final text = '\n[$now] $error\n${stack ?? ''}\n';
      await file.writeAsString(text, mode: FileMode.append, flush: true);
      // 日志无限增长会吃存储；超过 256KB 就只保留最后一段。
      if (await file.length() > 256 * 1024) {
        final bytes = await file.readAsBytes();
        await file.writeAsBytes(
          bytes.sublist(bytes.length - 128 * 1024),
          flush: true,
        );
      }
    } catch (_) {
      // 日志本身失败不能影响主流程。
    }
  }
}
