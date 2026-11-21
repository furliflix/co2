import 'dart:ui' as ui;

/// 一个图层。背景层是虚拟的白色底，不参与绘制、不可擦除。
class PaintLayer {
  PaintLayer({
    required this.id,
    required this.name,
    this.visible = true,
    this.opacity = 1.0,
    this.isBackground = false,
  });

  final String id;
  String name;
  bool visible;
  double opacity;
  final bool isBackground;

  /// 已提交内容的栅格结果。null 表示空图层。
  ui.Image? content;

  /// 图层蒙版：alpha 通道即可见度（1 显示 / 0 隐藏）。null 表示没有蒙版。
  ui.Image? mask;

  bool get canDraw => !isBackground;
}
