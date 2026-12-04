import 'dart:convert';
import 'package:co2/i18n/i18n.dart';
import 'dart:typed_data';
import 'dart:ui';

import 'package:archive/archive.dart';

import '../engine/paint_controller.dart';
import '../model/brush.dart';
import '../model/brush_settings.dart';
import '../model/document_effects.dart';
import '../model/layer.dart';
import '../model/layer_adjustment.dart';
import '../model/layer_style.dart';
import '../model/layer_group.dart';
import '../model/layer_op.dart';
import '../model/selection.dart';
import '../model/stroke.dart';
import '../model/text_op.dart';
import '../model/symmetry.dart';

/// 从 .co2 解出来的文档，用来构造 PaintController。
class DecodedDocument {
  const DecodedDocument({
    required this.canvasSize,
    required this.layers,
    required this.activeLayerId,
    required this.name,
    required this.tips,
    this.groups = const [],
    this.effects = DocumentEffects.none,
  });

  final Size canvasSize;
  final List<PaintLayer> layers;
  final String activeLayerId;
  final String name;
  final List<BrushTip> tips;
  final List<LayerGroup> groups;
  final DocumentEffects effects;
}

/// .co2 文档格式：一个 zip，里面是 document.json + 若干 PNG 资源。
///
/// 笔迹是纯数据（点 + 笔刷参数 + 对称设置），序列化成 JSON；
/// 蒙版、填充结果、导入的笔尖这类本质上是像素的内容存成 PNG。
class DocumentCodec {
  const DocumentCodec._();

  static const int version = 1;

  static Future<Uint8List> encode(
    PaintController controller, {
    required String name,
  }) async {
    final archive = Archive();
    var assetIndex = 0;

    Future<String> addImage(Image image) async {
      final data = await image.toByteData(format: ImageByteFormat.png);
      final assetName = 'img-${assetIndex++}.png';
      if (data != null) {
        // PNG 已经是压缩格式，再 deflate 一遍纯属浪费 CPU。
        // 大画布上这一步能把保存从「卡几秒」降到几十毫秒。
        archive.addFile(
          ArchiveFile.bytes(assetName, data.buffer.asUint8List())
            ..compression = CompressionType.none,
        );
      }
      return assetName;
    }

    final layers = <Map<String, Object?>>[];
    for (final layer in controller.layers) {
      final ops = <Map<String, Object?>>[];
      for (final op in layer.ops) {
        switch (op) {
          case StrokeOp():
            ops.add({
              'type': 'stroke',
              'brush': _brushJson(op.stroke.brush),
              'symmetry': {
                'mode': op.symmetry.mode.name,
                'segments': op.symmetry.segments,
              },
              'points': _pointsJson(op.stroke.points),
              if (op.locked) 'locked': true,
              if (op.clip != null) 'clip': op.clip!.toJson(),
            });
          case EraseRegionOp():
            ops.add({
              'type': 'eraseRegion',
              'region': op.region.toJson(),
            });
          case FillRegionOp():
            ops.add({
              'type': 'fillRegion',
              'region': op.region.toJson(),
              'color': op.color.toARGB32(),
              if (op.locked) 'locked': true,
            });
          case GradientOp():
            ops.add({
              'type': 'gradient',
              'sx': op.start.dx,
              'sy': op.start.dy,
              'ex': op.end.dx,
              'ey': op.end.dy,
              'color': op.color.toARGB32(),
              'radial': op.radial,
              if (op.clip != null) 'clip': op.clip!.toJson(),
            });
          case TextOp():
            ops.add({
              'type': 'text',
              'id': op.id,
              'text': op.text,
              'x': op.position.dx,
              'y': op.position.dy,
              'width': op.width,
              'fontSize': op.fontSize,
              'color': op.color.toARGB32(),
              'family': op.family.name,
              'bold': op.bold,
              'italic': op.italic,
              'align': op.align.name,
              'letterSpacing': op.letterSpacing,
              'lineHeight': op.lineHeight,
              'rotation': op.rotation,
              'opacity': op.opacity,
              'effect': op.effect.name,
            });
          case ImageOp():
            ops.add({'type': 'image', 'asset': await addImage(op.image)});
        }
      }

      layers.add({
        'id': layer.id,
        'name': layer.name,
        'visible': layer.visible,
        'opacity': layer.opacity,
        'isBackground': layer.isBackground,
        'alphaLock': layer.alphaLock,
        'clipping': layer.clipping,
        'reference': layer.reference,
        'blend': layer.blend.name,
        'multiply': layer.multiply,
        'z': layer.z,
        if (layer.groupId != null) 'group': layer.groupId,
        'mask': layer.mask == null ? null : await addImage(layer.mask!),
        'vectorMask': layer.vectorMask?.toJson(),
        'adjustment': layer.adjustment?.toJson(),
        'style': layer.style?.toJson(),
        'ops': ops,
      });
    }

    final tips = <Map<String, Object?>>[];
    for (final tip in controller.tips) {
      tips.add({
        'id': tip.id,
        'name': tip.name,
        'asset': await addImage(tip.image),
        'sourceSize': tip.sourceSize,
        'spacing': tip.spacing,
      });
    }

    final effects = controller.effects;
    final document = {
      'version': version,
      'name': name,
      'effects': {
        'brightness': effects.brightness,
        'contrast': effects.contrast,
        'saturation': effects.saturation,
        'hue': effects.hue,
        'blur': effects.blur,
        'invert': effects.invert,
        'glow': effects.glow,
        'grain': effects.grain,
        'lightOn': effects.lightOn,
        'lightShape': effects.lightShape.name,
        'lightAngle': effects.lightAngle,
        'lightIntensity': effects.lightIntensity,
        'temperature': effects.temperature,
        'lightBlend': effects.lightBlend.name,
        'lightBands': effects.lightBands,
        'lightColor': effects.lightColor?.toARGB32(),
        'relief': effects.relief,
        'shadowStrength': effects.shadowStrength,
        'ambient': effects.ambient,
        'rimStrength': effects.rimStrength,
      },
      'width': controller.canvasSize.width,
      'height': controller.canvasSize.height,
      'activeLayer': controller.activeLayer?.id,
      'layers': layers,
      'tips': tips,
      'groups': [
        for (final group in controller.groups)
          {
            'id': group.id,
            'name': group.name,
            'visible': group.visible,
            'opacity': group.opacity,
            'collapsed': group.collapsed,
          },
      ],
    };

    archive.addFile(
      ArchiveFile.bytes('document.json', utf8.encode(jsonEncode(document))),
    );
    return Uint8List.fromList(ZipEncoder().encode(archive));
  }

  static Future<DecodedDocument> decode(Uint8List bytes) async {
    final archive = ZipDecoder().decodeBytes(bytes);
    final docFile = archive.files.firstWhere(
      (file) => file.name == 'document.json',
    );
    final map = jsonDecode(utf8.decode(docFile.content)) as Map<String, dynamic>;

    final images = <String, Image>{};
    Future<Image> image(String name) async {
      final cached = images[name];
      if (cached != null) return cached;
      final file = archive.files.firstWhere((f) => f.name == name);
      final codec = await instantiateImageCodec(file.content);
      final frame = await codec.getNextFrame();
      images[name] = frame.image;
      return frame.image;
    }

    final tips = <BrushTip>[];
    for (final raw in (map['tips'] as List? ?? const [])
        .cast<Map<String, dynamic>>()) {
      tips.add(BrushTip(
        id: raw['id'] as String,
        name: raw['name'] as String,
        image: await image(raw['asset'] as String),
        sourceSize: (raw['sourceSize'] as num).toDouble(),
        spacing: (raw['spacing'] as num).toDouble(),
      ));
    }
    final tipsById = {for (final tip in tips) tip.id: tip};

    final layers = <PaintLayer>[];
    for (final raw in (map['layers'] as List).cast<Map<String, dynamic>>()) {
      final layer = PaintLayer(
        id: raw['id'] as String,
        name: raw['name'] as String,
        visible: raw['visible'] as bool,
        opacity: (raw['opacity'] as num).toDouble(),
        isBackground: raw['isBackground'] as bool,
      )
        ..alphaLock = raw['alphaLock'] as bool? ?? false
        ..clipping = raw['clipping'] as bool? ?? false
        ..reference = raw['reference'] as bool? ?? false
        ..blend = LayerBlend.values.byName(
          raw['blend'] as String? ??
              ((raw['multiply'] as bool? ?? false)
                  ? LayerBlend.multiply.name
                  : LayerBlend.normal.name),
        )
        ..z = (raw['z'] as num?)?.toDouble() ?? 0
        ..groupId = raw['group'] as String?
        ..vectorMask = SelectionRegion.fromJson(
          (raw['vectorMask'] as Map?)?.cast<String, dynamic>(),
        )
        ..adjustment = raw['adjustment'] == null
            ? null
            : LayerAdjustment.fromJson(
                (raw['adjustment'] as Map).cast<String, dynamic>(),
              )
        ..style = LayerStyle.fromJson(
          (raw['style'] as Map?)?.cast<String, dynamic>(),
        );

      final maskAsset = raw['mask'] as String?;
      if (maskAsset != null) layer.mask = await image(maskAsset);

      for (final opRaw in (raw['ops'] as List).cast<Map<String, dynamic>>()) {
        if (opRaw['type'] == 'text') {
          layer.addOp(TextOp(
            id: opRaw['id'] as String? ?? 'text-${layer.ops.length}',
            text: opRaw['text'] as String? ?? '',
            position: Offset(
              (opRaw['x'] as num?)?.toDouble() ?? 0,
              (opRaw['y'] as num?)?.toDouble() ?? 0,
            ),
            width: (opRaw['width'] as num?)?.toDouble() ?? 0,
            fontSize: (opRaw['fontSize'] as num?)?.toDouble() ?? 64,
            color: Color((opRaw['color'] as num?)?.toInt() ?? 0xFF000000),
            family: TextFamily.values.byName(
              opRaw['family'] as String? ?? TextFamily.sans.name,
            ),
            bold: opRaw['bold'] as bool? ?? false,
            italic: opRaw['italic'] as bool? ?? false,
            align: TextAlign.values.byName(
              opRaw['align'] as String? ?? TextAlign.left.name,
            ),
            letterSpacing:
                (opRaw['letterSpacing'] as num?)?.toDouble() ?? 0,
            lineHeight: (opRaw['lineHeight'] as num?)?.toDouble() ?? 1.2,
            rotation: (opRaw['rotation'] as num?)?.toDouble() ?? 0,
            opacity: (opRaw['opacity'] as num?)?.toDouble() ?? 1,
            effect: TextEffect.values.byName(
              opRaw['effect'] as String? ?? TextEffect.solid.name,
            ),
          ));
          continue;
        }
        if (opRaw['type'] == 'image') {
          layer.addOp(ImageOp(await image(opRaw['asset'] as String)));
          continue;
        }
        if (opRaw['type'] == 'gradient') {
          layer.addOp(GradientOp(
            start: Offset(
              (opRaw['sx'] as num).toDouble(),
              (opRaw['sy'] as num).toDouble(),
            ),
            end: Offset(
              (opRaw['ex'] as num).toDouble(),
              (opRaw['ey'] as num).toDouble(),
            ),
            color: Color((opRaw['color'] as num).toInt()),
            radial: opRaw['radial'] as bool? ?? false,
            clip: SelectionRegion.fromJson(
              (opRaw['clip'] as Map?)?.cast<String, dynamic>(),
            ),
          ));
          continue;
        }
        if (opRaw['type'] == 'eraseRegion') {
          layer.addOp(EraseRegionOp(
            SelectionRegion.fromJson(
              (opRaw['region'] as Map).cast<String, dynamic>(),
            )!,
          ));
          continue;
        }
        if (opRaw['type'] == 'fillRegion') {
          layer.addOp(FillRegionOp(
            region: SelectionRegion.fromJson(
              (opRaw['region'] as Map).cast<String, dynamic>(),
            )!,
            color: Color((opRaw['color'] as num).toInt()),
            locked: opRaw['locked'] as bool? ?? false,
          ));
          continue;
        }
        final symmetryRaw = opRaw['symmetry'] as Map<String, dynamic>?;
        layer.addOp(StrokeOp(
          stroke: Stroke.fromPoints(
            brush: _decodeBrush(opRaw['brush'] as Map<String, dynamic>, tipsById),
            points: _decodePoints(opRaw['points'] as List),
          ),
          symmetry: symmetryRaw == null
              ? const Symmetry()
              : Symmetry(
                  mode: SymmetryMode.values.byName(symmetryRaw['mode'] as String),
                  segments: (symmetryRaw['segments'] as num).toInt(),
                ),
          locked: opRaw['locked'] as bool? ?? false,
          clip: SelectionRegion.fromJson(
            (opRaw['clip'] as Map?)?.cast<String, dynamic>(),
          ),
        ));
      }

      layers.add(layer);
    }

    final groups = <LayerGroup>[];
    for (final raw in (map['groups'] as List? ?? const []).cast<Map<String, dynamic>>()) {
      groups.add(LayerGroup(
        id: raw['id'] as String,
        name: raw['name'] as String,
        visible: raw['visible'] as bool? ?? true,
        opacity: (raw['opacity'] as num?)?.toDouble() ?? 1,
        collapsed: raw['collapsed'] as bool? ?? false,
      ));
    }
    if (layers.isEmpty) throw FormatException(t('文档里没有图层'));

    final effectsRaw = map['effects'] as Map<String, dynamic>?;
    final effects = effectsRaw == null
        ? DocumentEffects.none
        : DocumentEffects(
            brightness: (effectsRaw['brightness'] as num?)?.toDouble() ?? 0,
            contrast: (effectsRaw['contrast'] as num?)?.toDouble() ?? 0,
            saturation: (effectsRaw['saturation'] as num?)?.toDouble() ?? 0,
            hue: (effectsRaw['hue'] as num?)?.toDouble() ?? 0,
            blur: (effectsRaw['blur'] as num?)?.toDouble() ?? 0,
            invert: effectsRaw['invert'] as bool? ?? false,
            glow: (effectsRaw['glow'] as num?)?.toDouble() ?? 0,
            grain: (effectsRaw['grain'] as num?)?.toDouble() ?? 0,
            lightOn: effectsRaw['lightOn'] as bool? ?? false,
            lightShape: LightShape.values.byName(
              effectsRaw['lightShape'] as String? ?? LightShape.linear.name,
            ),
            lightAngle: (effectsRaw['lightAngle'] as num?)?.toDouble() ?? 135,
            lightIntensity:
                (effectsRaw['lightIntensity'] as num?)?.toDouble() ?? 0.4,
            temperature:
                (effectsRaw['temperature'] as num?)?.toDouble() ?? 0,
            lightBlend: LightBlend.values.byName(
              effectsRaw['lightBlend'] as String? ?? LightBlend.softLight.name,
            ),
            lightBands: (effectsRaw['lightBands'] as num?)?.toInt() ?? 0,
            lightColor: effectsRaw['lightColor'] == null
                ? null
                : Color((effectsRaw['lightColor'] as num).toInt()),
            relief: (effectsRaw['relief'] as num?)?.toDouble() ?? 0.6,
            shadowStrength:
                (effectsRaw['shadowStrength'] as num?)?.toDouble() ?? 0.4,
            ambient: (effectsRaw['ambient'] as num?)?.toDouble() ?? 0.7,
            rimStrength: (effectsRaw['rimStrength'] as num?)?.toDouble() ?? 0.35,
          );

    return DecodedDocument(
      canvasSize: Size(
        (map['width'] as num).toDouble(),
        (map['height'] as num).toDouble(),
      ),
      layers: layers,
      activeLayerId: (map['activeLayer'] as String?) ?? layers.last.id,
      name: (map['name'] as String?) ?? t('未命名作品'),
      tips: tips,
      groups: groups,
      effects: effects,
    );
  }

  static Map<String, Object?> _brushJson(Brush brush) => {
        'type': brush.type.name,
        'color': brush.color.toARGB32(),
        'size': brush.size,
        'opacity': brush.opacity,
        'erase': brush.erase,
        if (brush.tip != null) 'tip': brush.tip!.id,
        'settings': brush.settings.toJson(),
      };

  static Brush _decodeBrush(
    Map<String, dynamic> raw,
    Map<String, BrushTip> tips,
  ) {
    final tipId = raw['tip'] as String?;
    return Brush(
      type: BrushType.values.byName(raw['type'] as String),
      color: Color((raw['color'] as num).toInt()),
      size: (raw['size'] as num).toDouble(),
      opacity: (raw['opacity'] as num).toDouble(),
      erase: raw['erase'] as bool? ?? false,
      tip: tipId == null ? null : tips[tipId],
      settings: BrushSettings.fromJson(raw['settings'] as Map<String, dynamic>?),
    );
  }

  static List<double> _pointsJson(List<StrokePoint> points) {
    final out = <double>[];
    for (final point in points) {
      out
        ..add(point.position.dx)
        ..add(point.position.dy)
        ..add(point.pressure);
    }
    return out;
  }

  static List<StrokePoint> _decodePoints(List<dynamic> raw) {
    final points = <StrokePoint>[];
    for (var i = 0; i + 2 < raw.length; i += 3) {
      points.add(StrokePoint(
        Offset(
          (raw[i] as num).toDouble(),
          (raw[i + 1] as num).toDouble(),
        ),
        (raw[i + 2] as num).toDouble(),
      ));
    }
    return points;
  }
}
