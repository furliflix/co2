import 'dart:typed_data';

import 'package:archive/archive.dart';
import 'dart:convert';
import 'dart:ui' as ui;

import '../../i18n/i18n.dart';
import 'brush.dart';
import 'brush_presets.dart';
import 'brush_settings.dart';

/// 用户自己制作的笔刷。可以带一张从选区提取的位图笔尖，也可以只保存手感。
class CustomBrush {
  const CustomBrush({
    required this.id,
    required this.name,
    required this.type,
    required this.settings,
    required this.size,
    required this.opacity,
    this.tip,
  });

  final String id;
  final String name;
  final BrushType type;
  final BrushSettings settings;
  final double size;
  final double opacity;
  final BrushTip? tip;

  bool get hasTip => tip != null;

  BrushPreset toPreset() => BrushPreset(
        name: name,
        type: hasTip ? BrushType.custom : type,
        settings: settings,
        size: size,
        opacity: opacity,
        category: BrushCategory.special,
        hint: hasTip ? t('位图笔尖') : null,
      );

  void dispose() {
    tip?.image.dispose();
  }
}

/// 离线笔刷格式 `.co2p`：brush.json + 可选 tip.png。
class CustomBrushCodec {
  const CustomBrushCodec._();

  static Future<Uint8List> encode(CustomBrush brush) async {
    final archive = Archive();
    final json = {
      'version': 1,
      'id': brush.id,
      'name': brush.name,
      'type': brush.type.name,
      'settings': brush.settings.toJson(),
      'size': brush.size,
      'opacity': brush.opacity,
      'tipSourceSize': brush.tip?.sourceSize,
      'tipSpacing': brush.tip?.spacing,
    };
    archive.addFile(
      ArchiveFile.bytes('brush.json', utf8.encode(jsonEncode(json))),
    );
    final tip = brush.tip;
    if (tip != null) {
      final png = await tip.image.toByteData(format: ui.ImageByteFormat.png);
      if (png != null) {
        archive.addFile(
          ArchiveFile.bytes('tip.png', png.buffer.asUint8List())
            ..compression = CompressionType.none,
        );
      }
    }
    return Uint8List.fromList(ZipEncoder().encode(archive));
  }

  static Future<CustomBrush> decode(Uint8List bytes) async {
    final archive = ZipDecoder().decodeBytes(bytes);
    final metaFile = archive.files.firstWhere((f) => f.name == 'brush.json');
    final json = jsonDecode(utf8.decode(metaFile.content)) as Map<String, dynamic>;
    final id = json['id'] as String? ??
        'brush-${DateTime.now().microsecondsSinceEpoch}';
    final name = json['name'] as String? ?? 'Custom brush';
    final type = BrushType.values
        .where((value) => value.name == json['type'])
        .firstOrNull ??
        BrushType.custom;
    final settings =
        BrushSettings.fromJson((json['settings'] as Map?)?.cast<String, dynamic>());
    final size = (json['size'] as num?)?.toDouble() ?? 24;
    final opacity = (json['opacity'] as num?)?.toDouble() ?? 1;

    BrushTip? tip;
    final tipFile = archive.files
        .where((f) => f.name == 'tip.png')
        .firstOrNull;
    if (tipFile != null && tipFile.content.isNotEmpty) {
      final codec = await ui.instantiateImageCodec(
        Uint8List.fromList(tipFile.content),
      );
      final frame = await codec.getNextFrame();
      tip = BrushTip(
        id: 'custom-$id',
        name: name,
        image: frame.image,
        sourceSize: (json['tipSourceSize'] as num?)?.toDouble() ??
            frame.image.width.toDouble(),
        spacing: (json['tipSpacing'] as num?)?.toDouble() ?? 0.12,
      );
    }

    return CustomBrush(
      id: id,
      name: name,
      type: tip == null ? type : BrushType.custom,
      settings: settings,
      size: size,
      opacity: opacity,
      tip: tip,
    );
  }
}
