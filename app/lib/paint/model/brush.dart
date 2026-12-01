import 'dart:ui';
import 'package:co2/i18n/i18n.dart';

import '../../design/co2_colors.dart';
import 'brush_settings.dart';

/// 笔尖种类。custom 表示从 .abr 导入的位图笔尖。
enum BrushType {
  pen,
  pencil,
  calligraphy,
  brush,
  marker,
  watercolor,
  airbrush,
  chalk,
  willow,
  thick,
  liner,
  bristle,
  splatter,
  ink,
  spray,
  gouache,
  nature,
  impasto,
  custom,
}

extension BrushTypeLabel on BrushType {
  String get label => switch (this) {
        BrushType.pen => t('钢笔'),
        BrushType.pencil => t('铅笔'),
        BrushType.calligraphy => t('书法笔'),
        BrushType.brush => t('刷子'),
        BrushType.marker => t('马克笔'),
        BrushType.watercolor => t('水彩'),
        BrushType.airbrush => t('喷枪'),
        BrushType.chalk => t('粉笔'),
        BrushType.willow => t('柳叶笔'),
        BrushType.thick => t('厚涂'),
        BrushType.liner => t('针管笔'),
        BrushType.bristle => t('油画笔'),
        BrushType.splatter => t('喷溅'),
        BrushType.ink => t('喷墨'),
        BrushType.spray => t('喷漆'),
        BrushType.gouache => t('水粉'),
        BrushType.nature => t('自然纹理'),
        BrushType.impasto => t('高级厚涂'),
        BrushType.custom => t('导入笔尖'),
      };

  /// 一句话说明这支笔的视觉特征，放在笔刷库里当副标题。
  String get hint => switch (this) {
        BrushType.pen => t('硬边、等宽'),
        BrushType.pencil => t('颗粒、偏浅'),
        BrushType.calligraphy => t('45° 平头'),
        BrushType.brush => t('软边、压感宽'),
        BrushType.marker => t('重叠加深'),
        BrushType.watercolor => t('半透明积色'),
        BrushType.airbrush => t('柔和喷雾、逐渐加深'),
        BrushType.chalk => t('粗糙颗粒、边缘碎'),
        BrushType.willow => t('叶形笔画、两端尖'),
        BrushType.thick => t('堆叠颜料、有厚度感'),
        BrushType.liner => t('细而均匀、收锋克制'),
        BrushType.bristle => t('鬃毛并排、有纹理'),
        BrushType.splatter => t('随机飞溅、颗粒散开'),
        BrushType.ink => t('墨点聚集、湿边'),
        BrushType.spray => t('细雾颗粒、边缘飞散'),
        BrushType.gouache => t('粉质覆盖、边缘柔和'),
        BrushType.nature => t('岩石、树皮、沙土等自然纹理'),
        BrushType.impasto => t('堆叠颜料、鬃毛脊线和高光'),
        BrushType.custom => t('位图笔尖'),
      };
}

/// .abr 导入的位图笔尖。
///
/// [image] 是白色 + alpha 蒙版，绘制时用 srcIn 染成当前笔色。
class BrushTip {
  const BrushTip({
    required this.id,
    required this.name,
    required this.image,
    required this.sourceSize,
    this.spacing = 0.12,
  });

  final String id;
  final String name;
  final Image image;

  /// 原图直径（像素）。笔刷大小换算成缩放比时用。
  final double sourceSize;

  /// 印章间距，相对直径。
  final double spacing;
}

class Brush {
  const Brush({
    this.type = BrushType.pen,
    this.color = C.inkDefault,
    this.size = 24,
    this.opacity = 1.0,
    this.erase = false,
    this.tip,
    this.settings = const BrushSettings(),
  });

  final BrushType type;
  final Color color;

  /// 笔宽，文档像素。
  final double size;
  final double opacity;

  /// 橡皮不是另一种笔尖，而是同一个渲染器换合成方式。
  final bool erase;

  /// 仅 [BrushType.custom] 使用。
  final BrushTip? tip;

  /// 手感参数：间距、硬度、流量、收笔强度。
  final BrushSettings settings;

  /// 显示名：导入笔尖用笔尖名，其余用类型名。
  String get displayName =>
      type == BrushType.custom ? (tip?.name ?? t('导入笔尖')) : type.label;

  /// 同一笔里相邻印章会叠加变深——马克笔和水彩要的就是这个，
  /// 其余笔尖反过来要被整笔透明度保护住。
  bool get buildsUp =>
      type == BrushType.marker ||
      type == BrushType.watercolor ||
      type == BrushType.airbrush ||
      type == BrushType.thick ||
      type == BrushType.impasto ||
      type == BrushType.splatter ||
      type == BrushType.ink ||
      type == BrushType.spray;

  Brush copyWith({
    BrushType? type,
    Color? color,
    double? size,
    double? opacity,
    bool? erase,
    BrushTip? tip,
    BrushSettings? settings,
  }) {
    return Brush(
      type: type ?? this.type,
      color: color ?? this.color,
      size: size ?? this.size,
      opacity: opacity ?? this.opacity,
      erase: erase ?? this.erase,
      tip: tip ?? this.tip,
      settings: settings ?? this.settings,
    );
  }
}
