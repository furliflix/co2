import 'dart:io';
import 'dart:typed_data';

import 'package:path_provider/path_provider.dart';

class SavedFile {
  const SavedFile({
    required this.path,
    required this.name,
    required this.updated,
    required this.size,
    this.thumb,
  });

  final String path;
  final String name;
  final DateTime updated;
  final int size;
  final Uint8List? thumb;
}

/// .co2 文件存在应用私有目录里。
///
/// 缩略图写成 `<文档>.thumb.png` 旁边的独立文件，主界面列「最近」时
/// 不用为了缩略图去解压每个文档。
class DocumentStore {
  const DocumentStore._();

  static Future<Directory> _directory() async {
    final base = await getApplicationDocumentsDirectory();
    final dir = Directory('${base.path}/canvas_of_our_own');
    if (!await dir.exists()) await dir.create(recursive: true);
    return dir;
  }

  static Future<String> newPath(String title) async {
    final dir = await _directory();
    final now = DateTime.now();
    String two(int value) => value.toString().padLeft(2, '0');
    final stamp = '${now.year}${two(now.month)}${two(now.day)}'
        '-${two(now.hour)}${two(now.minute)}${two(now.second)}';
    final safe = title.replaceAll(RegExp(r'[^\w\u4e00-\u9fa5-]'), '_');
    return '${dir.path}/$safe-$stamp.co2';
  }

  /// 先写临时文件再改名：后台化时进程随时可能被杀，
  /// 直接覆盖原文件会留下半截损坏的文档。
  static Future<void> write(String path, Uint8List bytes) async {
    final temp = File('$path.tmp');
    await temp.writeAsBytes(bytes, flush: true);
    await temp.rename(path);
  }

  static Future<void> writeThumb(String path, Uint8List bytes) async {
    final temp = File('$path.thumb.png.tmp');
    await temp.writeAsBytes(bytes, flush: true);
    await temp.rename('$path.thumb.png');
  }

  static Future<Uint8List> read(String path) => File(path).readAsBytes();

  static Future<void> delete(String path) async {
    final file = File(path);
    if (await file.exists()) await file.delete();
    final thumb = File('$path.thumb.png');
    if (await thumb.exists()) await thumb.delete();
  }

  static Future<List<SavedFile>> list({int limit = 12}) async {
    final dir = await _directory();
    final files = <SavedFile>[];
    await for (final entity in dir.list()) {
      if (entity is! File || !entity.path.endsWith('.co2')) continue;
      if (entity.path.contains('.co2.tmp')) continue;
      final stat = await entity.stat();
      Uint8List? thumb;
      final thumbFile = File('${entity.path}.thumb.png');
      if (await thumbFile.exists()) {
        thumb = await thumbFile.readAsBytes();
      }
      final name = entity.uri.pathSegments.last
          .replaceAll('.co2', '')
          .replaceAll('.thumb', '');
      files.add(SavedFile(
        path: entity.path,
        name: name,
        updated: stat.modified,
        size: stat.size,
        thumb: thumb,
      ));
    }
    files.sort((a, b) => b.updated.compareTo(a.updated));
    return files.take(limit).toList();
  }
}
