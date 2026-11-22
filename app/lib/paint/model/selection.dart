import 'dart:ui';

/// 矩形选区。inverted = 反选（文档去掉矩形）。
class SelectionRegion {
  const SelectionRegion(this.rect, {this.inverted = false});

  final Rect rect;
  final bool inverted;

  bool get isActive => rect.width > 0.5 && rect.height > 0.5;

  bool contains(Offset point) =>
      inverted ? !rect.contains(point) : rect.contains(point);

  Path toPath(Size document) {
    final path = Path()..addRect(rect);
    if (inverted) {
      path
        ..fillType = PathFillType.evenOdd
        ..addRect(Offset.zero & document);
    }
    return path;
  }

  Map<String, Object?> toJson() => {
        'l': rect.left,
        't': rect.top,
        'r': rect.right,
        'b': rect.bottom,
        if (inverted) 'inverted': true,
      };

  static SelectionRegion? fromJson(Map<String, dynamic>? raw) {
    if (raw == null) return null;
    final region = SelectionRegion(
      Rect.fromLTRB(
        (raw['l'] as num).toDouble(),
        (raw['t'] as num).toDouble(),
        (raw['r'] as num).toDouble(),
        (raw['b'] as num).toDouble(),
      ),
      inverted: raw['inverted'] as bool? ?? false,
    );
    return region.isActive ? region : null;
  }
}
