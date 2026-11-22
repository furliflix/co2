/// 图层组（单层）：组不嵌套，成员图层用 groupId 关联。
class LayerGroup {
  LayerGroup({
    required this.id,
    required this.name,
    this.visible = true,
    this.opacity = 1.0,
    this.collapsed = false,
  });

  final String id;
  String name;
  bool visible;
  double opacity;
  bool collapsed;
}
