import 'package:co2/i18n/i18n.dart';

import 'brush.dart';
import 'brush_settings.dart';

enum BrushCategory { sketch, ink, paint, pro, texture, nature, special }

extension BrushCategoryInfo on BrushCategory {
  String get label => switch (this) {
        BrushCategory.sketch => t('素描'),
        BrushCategory.ink => t('勾线'),
        BrushCategory.paint => t('上色'),
        BrushCategory.texture => t('纹理'),
        BrushCategory.special => t('特殊'),
        BrushCategory.nature => t('自然纹理'),
        BrushCategory.pro => t('高级笔刷'),
      };
}

/// 一支命名预设：类型 + 完整手感 + 默认尺寸。
class BrushPreset {
  const BrushPreset({
    required this.name,
    required this.type,
    required this.settings,
    required this.size,
    this.opacity = 1.0,
    required this.category,
    this.hint,
    this.group,
  });

  final String name;
  final BrushType type;
  final BrushSettings settings;
  final double size;
  final double opacity;
  final BrushCategory category;
  final String? hint;

  /// 二级分组（自然纹理按岩石/树皮/沙土等再分一层）。
  final String? group;

  Brush apply(Brush brush) => brush.copyWith(
        type: type,
        settings: settings,
        size: size,
        opacity: opacity,
      );
}

/// 内置预设。命名尽量贴近 Photoshop 的习惯叫法。
final List<BrushPreset> _builtInPresets = [
  // 素描
  BrushPreset(
    name: t('2B 铅笔'),
    type: BrushType.pencil,
    settings: const BrushSettings(
        hardness: 0.85, flow: 1.0, taper: 0.45, height: 0.1),
    size: 6,
    category: BrushCategory.sketch,
  ),
  BrushPreset(
    name: t('软炭'),
    type: BrushType.pencil,
    settings: const BrushSettings(
        spacing: 0.8, hardness: 0.7, flow: 0.9, taper: 0.6, height: 0.2),
    size: 22,
    category: BrushCategory.sketch,
  ),
  BrushPreset(
    name: t('0.5px 勾线'),
    type: BrushType.liner,
    settings: const BrushSettings(hardness: 1.0, taper: 0.1, height: 0.02),
    size: 0.5,
    category: BrushCategory.ink,
  ),
  BrushPreset(
    name: t('发丝'),
    type: BrushType.liner,
    settings: const BrushSettings(hardness: 1.0, taper: 0.15, height: 0.05),
    size: 0.8,
    category: BrushCategory.ink,
  ),
  BrushPreset(
    name: t('针管勾线'),
    type: BrushType.liner,
    settings: const BrushSettings(hardness: 1.0, taper: 0.2, height: 0.05),
    size: 4,
    category: BrushCategory.ink,
  ),
  BrushPreset(
    name: t('钢笔'),
    type: BrushType.pen,
    settings: const BrushSettings(hardness: 1.0, taper: 0.7),
    size: 8,
    category: BrushCategory.ink,
  ),
  BrushPreset(
    name: t('书法'),
    type: BrushType.calligraphy,
    settings: const BrushSettings(hardness: 1.0, taper: 0.5, height: 0.2),
    size: 34,
    category: BrushCategory.ink,
  ),
  // 上色
  BrushPreset(
    name: t('圆头刷'),
    type: BrushType.brush,
    settings: const BrushSettings(
        hardness: 0.45, flow: 0.9, taper: 0.8, height: 0.5),
    size: 40,
    category: BrushCategory.paint,
  ),
  BrushPreset(
    name: t('宽笔'),
    type: BrushType.brush,
    settings: const BrushSettings(
        hardness: 0.3, flow: 0.85, taper: 0.8, height: 0.6),
    size: 110,
    category: BrushCategory.paint,
  ),
  BrushPreset(
    name: t('马克笔'),
    type: BrushType.marker,
    settings: const BrushSettings(
        hardness: 0.85, flow: 0.8, taper: 0.45, height: 0.2),
    size: 28,
    category: BrushCategory.paint,
  ),
  BrushPreset(
    name: t('淡彩'),
    type: BrushType.watercolor,
    settings: const BrushSettings(
        hardness: 0.12, flow: 0.55, taper: 0.5, height: 0.1),
    size: 70,
    opacity: 0.8,
    category: BrushCategory.paint,
  ),
  BrushPreset(
    name: t('水粉'),
    type: BrushType.gouache,
    settings: const BrushSettings(
        hardness: 0.55, flow: 0.9, taper: 0.5, height: 0.5),
    size: 50,
    category: BrushCategory.paint,
  ),
  // 纹理
  BrushPreset(
    name: t('干刷'),
    type: BrushType.bristle,
    settings: const BrushSettings(
        spacing: 0.5, hardness: 0.9, flow: 0.9, taper: 0.4, height: 0.7),
    size: 46,
    category: BrushCategory.texture,
  ),
  BrushPreset(
    name: t('粉笔'),
    type: BrushType.chalk,
    settings: const BrushSettings(
        spacing: 1.1, hardness: 0.95, flow: 0.9, taper: 0.35, height: 0.6),
    size: 34,
    category: BrushCategory.texture,
  ),
  BrushPreset(
    name: t('喷墨'),
    type: BrushType.ink,
    settings: const BrushSettings(
        spacing: 0.9, hardness: 0.9, flow: 0.85, taper: 0.2, height: 0.3),
    size: 48,
    category: BrushCategory.texture,
  ),
  BrushPreset(
    name: t('喷漆'),
    type: BrushType.spray,
    settings: const BrushSettings(
        spacing: 0.5, hardness: 1.0, flow: 0.7, taper: 0.1, height: 0.1),
    size: 96,
    category: BrushCategory.special,
  ),
  BrushPreset(
    name: t('喷溅'),
    type: BrushType.splatter,
    settings: const BrushSettings(
        spacing: 1.4, hardness: 1.0, flow: 0.8, taper: 0.1, height: 0.2),
    size: 70,
    category: BrushCategory.texture,
  ),
  // 特殊
  BrushPreset(
    name: t('厚涂'),
    type: BrushType.thick,
    settings: const BrushSettings(
        spacing: 0.5, hardness: 0.8, flow: 0.85, taper: 0.4, height: 1.0),
    size: 60,
    category: BrushCategory.special,
  ),
  BrushPreset(
    name: t('柳叶'),
    type: BrushType.willow,
    settings: const BrushSettings(
        spacing: 0.8, hardness: 1.0, taper: 0.85, height: 0.4),
    size: 40,
    category: BrushCategory.special,
  ),
  BrushPreset(
    name: t('喷枪'),
    type: BrushType.airbrush,
    settings: const BrushSettings(
        spacing: 0.7, hardness: 0.05, flow: 0.5, taper: 0.6),
    size: 90,
    category: BrushCategory.special,
  ),
];

/// 自然纹理和高级厚涂用同一套渲染器，通过颗粒、结块、方向和种子生成不同手感。
class _Archetype {
  const _Archetype(
    this.name,
    this.size, {
    this.hardness = 0.8,
    this.spacing = 1.0,
    this.flow = 0.9,
    this.height = 0.55,
    this.grain = 0.5,
    this.clump = 0.3,
    this.angle = 0,
  });

  final String name;
  final double size;
  final double hardness;
  final double spacing;
  final double flow;
  final double height;
  final double grain;
  final double clump;
  final double angle;
}

const List<_Archetype> _natureBases = [
  _Archetype('砂岩', 38, hardness: 0.86, grain: 0.7, clump: 0.5, angle: 12),
  _Archetype('花岗岩', 44, hardness: 0.95, grain: 0.8, clump: 0.65, angle: -18),
  _Archetype('玄武岩', 46, hardness: 0.98, grain: 0.75, clump: 0.6, angle: 28),
  _Archetype('卵石', 52, hardness: 0.9, grain: 0.45, clump: 0.35, angle: 0),
  _Archetype('树皮', 40, hardness: 0.82, grain: 0.6, clump: 0.25, angle: 90),
  _Archetype('干裂土', 46, hardness: 0.88, grain: 0.7, clump: 0.5, angle: 35),
  _Archetype('粗砂', 34, hardness: 0.85, spacing: 1.3, flow: 0.8, grain: 0.9, clump: 0.15),
  _Archetype('苔藓', 40, hardness: 0.45, spacing: 0.9, flow: 0.7, height: 0.3, grain: 0.5, clump: 0.55),
  _Archetype('枯叶', 38, hardness: 0.72, grain: 0.55, clump: 0.3, angle: 55),
  _Archetype('云雾', 64, hardness: 0.12, spacing: 0.7, flow: 0.55, height: 0.15, grain: 0.2, clump: 0.6),
  _Archetype('水渍', 56, hardness: 0.25, spacing: 0.8, flow: 0.55, height: 0.1, grain: 0.35, clump: 0.45),
  _Archetype('铁锈', 42, hardness: 0.9, grain: 0.75, clump: 0.5, angle: 20),
  _Archetype('旧墙', 50, hardness: 0.82, grain: 0.65, clump: 0.4, angle: -8),
  _Archetype('木纹', 42, hardness: 0.86, grain: 0.45, clump: 0.25, angle: 0),
  _Archetype('麻布', 40, hardness: 0.9, spacing: 1.1, grain: 0.6, clump: 0.2, angle: 45),
  _Archetype('报纸', 44, hardness: 0.75, spacing: 1.2, grain: 0.5, clump: 0.15, angle: 0),
  _Archetype('炭渣', 34, hardness: 0.8, spacing: 0.85, grain: 0.8, clump: 0.55),
  _Archetype('雪地', 58, hardness: 0.2, spacing: 0.75, flow: 0.5, height: 0.25, grain: 0.3, clump: 0.5),
];

const List<_Archetype> _proBases = [
  _Archetype('高级厚涂', 82, hardness: 0.82, spacing: 0.65, flow: 0.95, height: 1.0, grain: 0.5, clump: 0.2),
  _Archetype('刮刀厚涂', 96, hardness: 0.92, spacing: 0.55, flow: 1.0, height: 1.0, grain: 0.35, clump: 0.15, angle: 45),
  _Archetype('鬃毛厚涂', 74, hardness: 0.88, spacing: 0.5, flow: 0.95, height: 0.95, grain: 0.45, clump: 0.1),
  _Archetype('湿边厚涂', 78, hardness: 0.6, spacing: 0.7, flow: 0.85, height: 0.85, grain: 0.3, clump: 0.3),
  _Archetype('油画堆叠', 88, hardness: 0.78, spacing: 0.6, flow: 1.0, height: 1.0, grain: 0.55, clump: 0.25),
  _Archetype('岩彩', 64, hardness: 0.9, spacing: 0.75, flow: 0.9, height: 0.8, grain: 0.7, clump: 0.35),
  _Archetype('石膏', 70, hardness: 0.7, spacing: 0.8, flow: 0.85, height: 0.9, grain: 0.5, clump: 0.2),
  _Archetype('泥塑', 66, hardness: 0.75, spacing: 0.7, flow: 0.9, height: 1.0, grain: 0.6, clump: 0.3),
];

List<BrushPreset> _makeSeries({
  required List<_Archetype> bases,
  required BrushType type,
  required BrushCategory category,
  required int variants,
  required int seedBase,
  List<String>? groups,
}) {
  final out = <BrushPreset>[];
  for (var b = 0; b < bases.length; b++) {
    final base = bases[b];
    for (var v = 0; v < variants; v++) {
      final k = variants == 1 ? 0.5 : v / (variants - 1);
      final size = base.size * (0.55 + 0.9 * k);
      final grain = (base.grain * (0.65 + 0.55 * k)).clamp(0.0, 1.0);
      final clump = (base.clump * (0.7 + 0.55 * k)).clamp(0.0, 1.0);
      final settings = BrushSettings(
        spacing: (base.spacing * (0.7 + 0.6 * k)).clamp(0.35, 2.5),
        hardness: (base.hardness * (0.82 + 0.28 * k)).clamp(0.02, 1.0),
        flow: (base.flow * (0.85 + 0.2 * k)).clamp(0.15, 1.0),
        taper: (0.15 + 0.5 * (1 - k)).clamp(0.0, 1.0),
        height: (base.height * (0.75 + 0.45 * k)).clamp(0.0, 1.0),
        pressureOpacity: (0.3 + 0.4 * (1 - k)).clamp(0.0, 1.0),
        grain: grain,
        grainScale: 0.5 + 1.8 * k,
        clump: clump,
        textureAngle: base.angle + (k - 0.5) * 70,
        seed: seedBase + b * 17 + v * 3,
      );
      out.add(BrushPreset(
        name: '${t(base.name)} ${(v + 1).toString().padLeft(2, '0')}',
        type: type,
        settings: settings,
        size: size,
        opacity: type == BrushType.nature ? 0.92 + 0.08 * k : 1.0,
        category: category,
        hint: '${size.round()} px · ${t('颗粒')} ${(grain * 100).round()}%',
        group: groups == null ? null : t(groups[b]),
      ));
    }
  }
  return out;
}

final List<BrushPreset> brushPresets = [
  ..._builtInPresets,
  ..._makeSeries(
    bases: _natureBases,
    type: BrushType.nature,
    category: BrushCategory.nature,
    variants: 8,
    seedBase: 1000,
    groups: const [
      '岩石', '岩石', '岩石', '岩石',
      '树皮与木纹', '沙土', '沙土', '植物',
      '植物', '天气与水', '天气与水', '金属与墙面',
      '金属与墙面', '树皮与木纹', '织物与纸张', '织物与纸张',
      '炭与雪', '天气与水',
    ],
  ),
  ..._makeSeries(
    bases: _proBases,
    type: BrushType.impasto,
    category: BrushCategory.pro,
    variants: 7,
    seedBase: 9000,
    groups: const [
      '堆叠', '刀法', '刀法', '堆叠', '堆叠', '材质', '材质', '材质',
    ],
  ),
];
