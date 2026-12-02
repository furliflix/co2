import 'dart:math' as math;

import 'package:flutter/foundation.dart';
import 'package:flutter/painting.dart';

import '../model/stroke.dart';

/// 画布的视口状态：缩放、平移，以及正在画的那一笔。
///
/// 单独抽出来是为了让「手指动」只触发画布重绘，
/// 不重建顶栏、工具栏这些不相关的组件。
class CanvasViewport extends ChangeNotifier {
  double scale = 1.0;
  Offset offset = Offset.zero;

  /// 视图水平/垂直翻转：只改显示和输入映射，不动文档内容。
  bool flipX = false;
  bool flipY = false;
  Size _documentSize = Size.zero;

  Offset _flip(Offset local) => Offset(
        flipX ? _documentSize.width - local.dx : local.dx,
        flipY ? _documentSize.height - local.dy : local.dy,
      );

  void toggleFlipX() {
    flipX = !flipX;
    notifyListeners();
  }

  void toggleFlipY() {
    flipY = !flipY;
    notifyListeners();
  }

  Stroke? live;
  String? liveLayerId;

  Offset? gradientStart;
  Offset? gradientEnd;
  bool gradientRadial = false;

  void showGradient(Offset start, Offset end, {required bool radial}) {
    gradientStart = start;
    gradientEnd = end;
    gradientRadial = radial;
    notify();
  }

  void clearGradient() {
    if (gradientStart == null) return;
    gradientStart = null;
    gradientEnd = null;
    notify();
  }

  bool _fitted = false;
  bool get fitted => _fitted;

  Offset toDocument(Offset screen) => _flip((screen - offset) / scale);

  void fit(
    Size viewportSize,
    Size documentSize, {
    EdgeInsets padding = EdgeInsets.zero,
    bool notify = true,
  }) {
    if (viewportSize.isEmpty) return;
    _documentSize = documentSize;
    // 浮动参数条会盖住画布底部，居中要按扣掉它之后的区域算。
    final available = Size(
      math.max(1, viewportSize.width - padding.horizontal),
      math.max(1, viewportSize.height - padding.vertical),
    );
    final target = math.min(
      available.width / documentSize.width,
      available.height / documentSize.height,
    );
    scale = (target * 0.96).clamp(0.05, 8.0);
    offset = Offset(
      padding.left + (available.width - documentSize.width * scale) / 2,
      padding.top + (available.height - documentSize.height * scale) / 2,
    );
    _fitted = true;
    if (notify) notifyListeners();
  }

  /// 双指手势：以 [focal] 为锚点缩放，再整体平移。
  ///
  /// 两步合成一次通知，避免同一帧里重绘两遍。
  void transform(Offset focal, double scaleFactor, Offset translation) {
    if (scaleFactor.isFinite && (scaleFactor - 1.0).abs() > 1e-6) {
      final doc = toDocument(focal);
      scale = (scale * scaleFactor).clamp(0.2, 8.0);
      offset = focal - _flip(doc) * scale;
    }
    offset += translation;
    notifyListeners();
  }

  void notify() => notifyListeners();
}
