import 'dart:convert';
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:path_provider/path_provider.dart';

import '../web_prefs_stub.dart'
    if (dart.library.html) '../web_prefs.dart' as web;
import 'model/custom_brush.dart';

/// 自定义笔刷库。原生平台存 `.co2p` 文件，网页端存 localStorage。
class BrushStore {
  const BrushStore._();

  static final ValueNotifier<List<CustomBrush>> brushes =
      ValueNotifier(const []);
  static final Map<String, String> _webData = {};
  static bool _loaded = false;

  static Future<void> load() async {
    if (_loaded) return;
    _loaded = true;
    final out = <CustomBrush>[];
    try {
      if (kIsWeb) {
        final raw = web.readPref('co2.customBrushes');
        if (raw != null && raw.isNotEmpty) {
          final list = jsonDecode(raw) as List;
          for (final item in list) {
            final encoded = item as String;
            final bytes = base64Decode(encoded);
            final brush = await CustomBrushCodec.decode(bytes);
            out.add(brush);
            _webData[brush.id] = encoded;
          }
        }
      } else {
        final dir = await _directory();
        await for (final entity in dir.list()) {
          if (entity is! File || !entity.path.endsWith('.co2p')) continue;
          try {
            out.add(await CustomBrushCodec.decode(await entity.readAsBytes()));
          } catch (_) {
            // 单个损坏文件不影响其它笔刷。
          }
        }
      }
    } catch (_) {
      // 没有笔刷库也能正常作画。
    }
    out.sort((a, b) => a.name.compareTo(b.name));
    brushes.value = out;
  }

  /// 保存/覆盖一支笔刷，返回最终条目（可能带新 id）。
  static Future<CustomBrush> save(CustomBrush brush) async {
    final bytes = await CustomBrushCodec.encode(brush);
    if (kIsWeb) {
      _webData[brush.id] = base64Encode(bytes);
      await _writeWeb();
    } else {
      final dir = await _directory();
      final temp = File('${dir.path}/${brush.id}.co2p.tmp');
      await temp.writeAsBytes(bytes, flush: true);
      await temp.rename('${dir.path}/${brush.id}.co2p');
    }
    final next = [...brushes.value];
    final index = next.indexWhere((item) => item.id == brush.id);
    if (index >= 0) {
      next[index] = brush;
    } else {
      next.add(brush);
    }
    next.sort((a, b) => a.name.compareTo(b.name));
    brushes.value = List.unmodifiable(next);
    return brush;
  }

  static Future<CustomBrush> importBytes(Uint8List bytes) async {
    final decoded = await CustomBrushCodec.decode(bytes);
    // 导入时换一个本地 id，避免和已有笔刷撞。
    final brush = CustomBrush(
      id: 'brush-${DateTime.now().microsecondsSinceEpoch}',
      name: decoded.name,
      type: decoded.tip == null ? decoded.type : decoded.type,
      settings: decoded.settings,
      size: decoded.size,
      opacity: decoded.opacity,
      tip: decoded.tip,
    );
    return save(brush);
  }

  static Future<Uint8List> exportBytes(CustomBrush brush) =>
      CustomBrushCodec.encode(brush);

  static Future<void> delete(CustomBrush brush) async {
    if (kIsWeb) {
      _webData.remove(brush.id);
      await _writeWeb();
    } else {
      final dir = await _directory();
      final file = File('${dir.path}/${brush.id}.co2p');
      if (await file.exists()) await file.delete();
    }
    final next = [...brushes.value]..removeWhere((item) => item.id == brush.id);
    brushes.value = List.unmodifiable(next);
  }

  static Future<void> _writeWeb() async {
    web.writePref('co2.customBrushes', jsonEncode(_webData.values.toList()));
  }

  static Future<Directory> _directory() async {
    final base = await getApplicationDocumentsDirectory();
    final dir = Directory('${base.path}/canvas_of_our_own/brushes');
    if (!await dir.exists()) await dir.create(recursive: true);
    return dir;
  }
}
