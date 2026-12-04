import 'dart:io';

import 'package:path_provider/path_provider.dart';

/// 统一的存储目录。
///
/// HarmonyOS 上 path_provider 没有注册时会抛 MissingPluginException，
/// 这里退回系统临时目录，保证文档、笔刷、偏好至少能落盘。
Future<Directory> appStorageDir([String? sub]) async {
  Directory base;
  try {
    base = await getApplicationDocumentsDirectory();
  } catch (_) {
    base = Directory.systemTemp;
  }
  final path = sub == null
      ? '${base.path}/canvas_of_our_own'
      : '${base.path}/canvas_of_our_own/$sub';
  final dir = Directory(path);
  if (!await dir.exists()) await dir.create(recursive: true);
  return dir;
}
