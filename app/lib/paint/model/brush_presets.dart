import 'package:co2/i18n/i18n.dart';

import 'brush.dart';
import 'brush_settings.dart';

enum BrushCategory { sketch, ink, paint, texture, special }

extension BrushCategoryInfo on BrushCategory {
  String get label => switch (this) {
        BrushCategory.sketch => t('素描'),
        BrushCategory.ink => t('勾线'),
        BrushCategory.paint => t('上色'),
        BrushCategory.texture => t('纹理'),
        BrushCategory.special => t('特殊'),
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
  });

  final String name;
  final BrushType type;
  final BrushSettings settings;
  final double size;
  final double opacity;
  final BrushCategory category;

  Brush apply(Brush brush) => brush.copyWith(
        type: type,
        settings: settings,
        size: size,
        opacity: opacity,
      );
}

/// 内置预设。命名尽量贴近 Photoshop 的习惯叫法。
final List<BrushPreset> brushPresets = [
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
