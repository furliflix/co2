import 'dart:async';
import 'dart:math' as math;
import 'dart:ui' show ImageFilter, ImageShader;
import 'dart:ui' as ui show Gradient, Image, Shader;

import 'package:flutter/gestures.dart';
import 'package:flutter/widgets.dart';

import '../../design/co2_colors.dart';
import '../../design/layout_prefs.dart';
import '../../design/performance_prefs.dart';
import '../engine/paint_controller.dart';
import '../engine/canvas_viewport.dart';
import '../model/brush.dart';
import '../model/layer.dart';
import '../model/document_effects.dart';
import '../model/fill_mode.dart';
import '../model/paint_tool.dart';
import 'dart:typed_data';

import '../grain_texture.dart';
import '../lighting_shader.dart';
import '../model/selection.dart';
import '../model/stroke.dart';
import '../model/stroke_smoothing.dart';
import '../model/layer_style.dart';
import '../model/text_op.dart';

/// 画布与手势层。
///
/// 单指画、双指缩放平移、笔优先于手指（落笔时忽略手掌）。
/// 油漆桶等一次点击就执行的动作放在抬指时触发，这样双指缩放不会误填充。
class CanvasView extends StatefulWidget {
  const CanvasView({
    super.key,
    required this.controller,
    required this.viewport,
    required this.tool,
    this.fitBottomInset = 0,
    this.onion = const [],
    this.referenceImage,
    this.suppressEffects = false,
    this.onionOpacity = 0.22,
    this.paperColor,
    this.onToggleImmersive,
    this.selectionShape = SelectionShape.lasso,
    this.onTextCreate,
    this.onTextEdit,
  });

  final PaintController controller;
  final CanvasViewport viewport;
  final PaintTool tool;

  /// 洋葱皮：在当前内容下方以低透明度画出的相邻帧。
  final List<({PaintController controller, Color tint})> onion;
  /// 描改参考：画在当前帧内容下方的半透明底图。
  final ui.Image? referenceImage;

  final double onionOpacity;
  final Color? paperColor;

  /// 四指轻点：切换全屏，和 Procreate 的四指轻点一致。
  final VoidCallback? onToggleImmersive;

  /// 选区工具的手势形状。
  final SelectionShape selectionShape;
  /// 动画播放等场景可以临时跳过文档级效果。
  final bool suppressEffects;

  /// 浮动参数条占掉的高度，居中时要从视口里扣掉。
  final double fitBottomInset;

  /// 文字工具：点空白画布新建，点已有文字编辑。
  final void Function(Offset position)? onTextCreate;
  final void Function(TextOp op)? onTextEdit;

  @override
  State<CanvasView> createState() => _CanvasViewState();
}

class _PointerSample {
  _PointerSample(this.position, this.pressure, this.stylus);

  Offset position;
  double pressure;
  final bool stylus;
}

class _CanvasViewState extends State<CanvasView> {
  final Map<int, _PointerSample> _pointers = {};
  List<int> _transformIds = const [];
  Offset _lastA = Offset.zero;
  Offset _lastB = Offset.zero;
  int? _drawPointer;
  Size? _lastViewportSize;

  int? _fillPointer;
  Offset? _pendingFill;
  int? _panPointer;
  int? _liquifyPointer;
  int? _selectPointer;
  Offset? _selectStart;
  int _peakPointers = 0;
  Offset? _layerLast;
  double _layerLastDistance = 0;
  double _layerLastAngle = 0;
  Offset? _layerLastCenter;
  bool _gestureMoved = false;
  DateTime? _gestureStart;
  int? _holdPointer;
  Offset? _holdPosition;
  Timer? _holdTimer;
  bool _holdPicked = false;
  final List<Offset> _selectPoints = [];
  int? _gradientPointer;
  Offset? _gradientStart;
  Offset _lastPan = Offset.zero;
  Offset? _strokeStart;
  Offset? _snapDir;
  Offset? _lastScreenPoint;
  Offset? _stablePoint;
  Offset? _lastRawPoint;
  double _lastRawPressure = 1;
  int? _pickPointer;
  Offset _lastPick = Offset.zero;
  int? _textPointer;
  TextOp? _textStartOp;
  Offset? _textCreateAt;
  Offset _textGrab = Offset.zero;
  bool _textMoved = false;

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) {
        final size = constraints.biggest;
        if (size != _lastViewportSize) {
          // 首次布局，以及旋转/分屏导致的尺寸变化，都重新把画布放进视口。
          _lastViewportSize = size;
          widget.viewport.fit(
            size,
            widget.controller.canvasSize,
            padding: EdgeInsets.only(bottom: widget.fitBottomInset),
            notify: false,
          );
        }
        return Listener(
          behavior: HitTestBehavior.opaque,
          onPointerDown: _onPointerDown,
          onPointerMove: _onPointerMove,
          onPointerUp: _onPointerUp,
          onPointerCancel: _onPointerUp,
          onPointerSignal: (event) {
            // 滚轮直接以指针为中心缩放。
            //
            // 之前做成「滚轮平移、Ctrl+滚轮缩放」，但 web 上画布没有键盘焦点时
            // HardwareKeyboard 收不到 Ctrl，等于把缩放藏起来了一个不可达的组合键后面。
            if (event is! PointerScrollEvent ||
                widget.viewport.live != null) {
              return;
            }
            widget.viewport.transform(
              event.localPosition,
              math.exp(-event.scrollDelta.dy / 500),
              Offset.zero,
            );
          },
          child: RepaintBoundary(
            child: CustomPaint(
              isComplex: true,
              willChange: false,
              size: Size.infinite,
              painter: _DocumentPainter(
                controller: widget.controller,
                viewport: widget.viewport,
                onion: widget.onion,
                referenceImage: widget.referenceImage,
                suppressEffects: widget.suppressEffects,
                onionOpacity: widget.onionOpacity,
                paperColor: widget.paperColor,
              ),
            ),
          ),
        );
      },
    );
  }

  // ------------------------------------------------------------ 手势

  void _onPointerDown(PointerDownEvent event) {
    final stylus = event.kind == PointerDeviceKind.stylus ||
        event.kind == PointerDeviceKind.invertedStylus;

    // 鼠标中键拖动 = 平移画布。
    if (event.kind == PointerDeviceKind.mouse &&
        event.buttons == kMiddleMouseButton) {
      _pointers[event.pointer] = _PointerSample(event.localPosition, 1, false);
      _beginTransform();
      return;
    }

    if (stylus) {
      // 笔落下：把先落下的手指（多半是手掌）全部移出。
      // 否则手掌会抢在笔前面成为双指手势的输入，笔一动画布就缩放，
      // 这一笔还会被当成手势丢掉。
      if (_pointers.isNotEmpty) {
        _cancelToolAction();
        _transformIds = const [];
        _pointers.clear();
      }
    } else if (_pointers.values.any((p) => p.stylus)) {
      // 笔在画的时候，手指落下当作手掌，直接忽略。
      return;
    }

    _pointers[event.pointer] = _PointerSample(
      event.localPosition,
      _pressure(event, stylus),
      stylus,
    );
    if (_peakPointers == 0) {
      _gestureStart = DateTime.now();
      _gestureMoved = false;
    }
    _peakPointers = math.max(_peakPointers, _pointers.length);
    if (widget.controller.transformActive) {
      _syncLayerGesture();
      return;
    }
    if (_pointers.length >= 2) _cancelHold();
    if (_pointers.length == 1 &&
        !stylus &&
        (widget.tool == PaintTool.brush || widget.tool == PaintTool.eraser)) {
      _holdPointer = event.pointer;
      _holdPosition = event.localPosition;
      _holdPicked = false;
      _holdTimer = Timer(const Duration(milliseconds: 550), () {
        if (_holdPointer == event.pointer && _drawPointer == event.pointer) {
          _discardStroke();
          _holdPicked = true;
          _pick(_holdPosition!);
        }
      });
    }

    if (_pointers.length >= 2) {
      // 第二根手指落下 = 缩放平移，当前这一笔作废。
      // 只取最先按下的两根，多余的手指（手掌）不参与，否则手势会卡死。
      _beginTransform();
      return;
    }

    if (_pointers.length == 1 && widget.controller.liquifyActive) {
      _liquifyPointer = event.pointer;
      widget.controller.beginLiquify(
        widget.viewport.toDocument(event.localPosition),
      );
      return;
    }

    if (_pointers.length == 1) {
      switch (widget.tool) {
        case PaintTool.brush:
        case PaintTool.eraser:
          _beginStroke(
            event.pointer,
            event.localPosition,
            _pointers[event.pointer]!.pressure,
          );
        case PaintTool.fill:
          if (widget.controller.fillMode != FillMode.solid) {
            _gradientPointer = event.pointer;
            final start =
                widget.viewport.toDocument(event.localPosition);
            _gradientStart = start;
            widget.viewport.showGradient(
              start,
              start,
              radial: widget.controller.fillMode == FillMode.radial,
            );
          } else {
            _fillPointer = event.pointer;
            _pendingFill = event.localPosition;
          }
        case PaintTool.eyedropper:
          _pickPointer = event.pointer;
          _lastPick = event.localPosition;
          _pick(event.localPosition);
        case PaintTool.pan:
          _panPointer = event.pointer;
          _lastPan = event.localPosition;
        case PaintTool.select:
          _selectPointer = event.pointer;
          _selectStart = widget.viewport.toDocument(event.localPosition);
          if (widget.selectionShape == SelectionShape.wand ||
              widget.selectionShape == SelectionShape.colorRange) {
            _selectPoints.clear();
          } else {
            _selectPoints
              ..clear()
              ..add(_selectStart!);
          }
        case PaintTool.text:
          final point = widget.viewport.toDocument(event.localPosition);
          final hit = widget.controller.textAt(point);
          _textPointer = event.pointer;
          _textMoved = false;
          _textCreateAt = hit == null ? point : null;
          _textStartOp = hit;
          if (hit != null) {
            _textGrab = point - hit.position;
            widget.controller.selectText(hit);
          } else {
            widget.controller.selectText(null);
          }
      }
    }
  }

  /// 开始双指手势：固定最早按下的两根手指，其余忽略。
  void _beginTransform() {
    if (_pointers.length < 2) return;
    _cancelToolAction();
    _transformIds = _pointers.keys.take(2).toList();
    _lastA = _pointers[_transformIds[0]]!.position;
    _lastB = _pointers[_transformIds[1]]!.position;
  }

  void _cancelHold() {
    _holdTimer?.cancel();
    _holdTimer = null;
    _holdPointer = null;
    _holdPosition = null;
  }

  void _cancelToolAction() {
    _cancelHold();
    _discardStroke();
    _selectPointer = null;
    _selectStart = null;
    _selectPoints.clear();
    _gradientPointer = null;
    _gradientStart = null;
    widget.viewport.clearGradient();
    if (_liquifyPointer != null) {
      _liquifyPointer = null;
      widget.controller.cancelLiquify();
    }
    _pendingFill = null;
    _fillPointer = null;
    _pickPointer = null;
    _panPointer = null;
    if (_textPointer != null) {
      final start = _textStartOp;
      final current = widget.controller.selectedText;
      if (start != null && current != null && !identical(current, start)) {
        widget.controller.previewText(current, start);
      }
      _textPointer = null;
      _textStartOp = null;
      _textCreateAt = null;
      _textMoved = false;
    }
  }


  void _syncLayerGesture() {
    final points = _pointers.values.toList();
    if (points.length >= 2) {
      final a = points[0].position;
      final b = points[1].position;
      _layerLastDistance = (a - b).distance;
      _layerLastAngle = math.atan2(b.dy - a.dy, b.dx - a.dx);
      _layerLastCenter = (a + b) / 2;
      _layerLast = null;
    } else if (points.length == 1) {
      _layerLast = points.first.position;
      _layerLastDistance = 0;
      _layerLastCenter = null;
    } else {
      _layerLast = null;
      _layerLastDistance = 0;
      _layerLastCenter = null;
    }
  }

  void _applyLayerTransform() {
    final points = _pointers.values.toList();
    if (points.length >= 2) {
      final a = points[0].position;
      final b = points[1].position;
      final distance = (a - b).distance;
      final angle = math.atan2(b.dy - a.dy, b.dx - a.dx);
      final center = (a + b) / 2;
      final lastCenter = _layerLastCenter;
      if (_layerLastDistance > 1 && lastCenter != null) {
        var delta = angle - _layerLastAngle;
        while (delta > math.pi) {
          delta -= math.pi * 2;
        }
        while (delta < -math.pi) {
          delta += math.pi * 2;
        }
        widget.controller.transformBy(
          translate: (center - lastCenter) / widget.viewport.scale,
          scaleFactor: distance / _layerLastDistance,
          rotation: delta,
        );
      }
      _layerLastDistance = distance;
      _layerLastAngle = angle;
      _layerLastCenter = center;
      return;
    }
    if (points.length == 1) {
      final position = points.first.position;
      final last = _layerLast;
      if (last != null) {
        final delta = (position - last) / widget.viewport.scale;
        if (delta != Offset.zero) {
          widget.controller.transformBy(translate: delta);
        }
      }
      _layerLast = position;
    }
  }

  void _onPointerMove(PointerMoveEvent event) {
    final sample = _pointers[event.pointer];
    if (sample == null) return;
    if (_holdPointer == event.pointer &&
        _holdPosition != null &&
        (event.localPosition - _holdPosition!).distance > 7) {
      _cancelHold();
    }
    sample.position = event.localPosition;
    sample.pressure = _pressure(event, sample.stylus);

    if (widget.controller.transformActive) {
      _applyLayerTransform();
      return;
    }
    if (_transformIds.isNotEmpty) {
      _applyTransform();
      return;
    }
    if (_selectPointer == event.pointer &&
        (widget.selectionShape == SelectionShape.wand ||
            widget.selectionShape == SelectionShape.colorRange)) {
      final start = _selectStart;
      final range =
          widget.selectionShape == SelectionShape.colorRange;
      _selectPointer = null;
      _selectStart = null;
      _selectPoints.clear();
      if (start != null) {
        if (range) {
          widget.controller.colorRangeAt(
            start,
            tolerance: widget.controller.fillTolerance,
          );
        } else {
          widget.controller.magicWandAt(
            start,
            tolerance: widget.controller.fillTolerance,
          );
        }
      }
      return;
    }
    if (_selectPointer == event.pointer) {
      final point = widget.viewport.toDocument(event.localPosition);
      if (widget.selectionShape != SelectionShape.lasso) {
        final start = _selectStart;
        if (start != null) {
          widget.controller.setSelection(Rect.fromPoints(start, point));
        }
        return;
      }
      if (_selectPoints.isEmpty ||
          (point - _selectPoints.last).distance > 2 / widget.viewport.scale) {
        _selectPoints.add(point);
        widget.controller.setSelectionPoints(List.of(_selectPoints));
      }
      return;
    }
    if (_gradientPointer == event.pointer) {
      final start = _gradientStart;
      if (start != null) {
        widget.viewport.showGradient(
          start,
          widget.viewport.toDocument(event.localPosition),
          radial: widget.controller.fillMode == FillMode.radial,
        );
      }
      return;
    }
    if (_liquifyPointer == event.pointer) {
      widget.controller.liquifyTo(
        widget.viewport.toDocument(event.localPosition),
      );
      return;
    }
    if (_textPointer == event.pointer) {
      final start = _textStartOp;
      if (start == null) return;
      final point = widget.viewport.toDocument(event.localPosition);
      if (!_textMoved && (point - (start.position + _textGrab)).distance > 2) {
        _textMoved = true;
      }
      if (_textMoved) {
        final before = widget.controller.selectedText ?? start;
        widget.controller.previewText(
          before,
          (widget.controller.selectedText ?? start)
              .copyWith(position: point - _textGrab),
        );
      }
      return;
    }
    if (_pickPointer == event.pointer) {
      if ((event.localPosition - _lastPick).distance > 10) {
        _lastPick = event.localPosition;
        _pick(event.localPosition);
      }
      return;
    }
    if (_panPointer == event.pointer) {
      final delta = event.localPosition - _lastPan;
      _lastPan = event.localPosition;
      widget.viewport.transform(Offset.zero, 1.0, delta);
      return;
    }
    if (_drawPointer != event.pointer) return;

    // 只拦「物理上不可能」的单事件跳变（超过 1.5 倍屏宽）。
    // 阈值不能定小：采样稀疏的输入设备一次移动就可能上百像素，
    // 拦得太紧会把正常的一笔截成几个点。
    final last = _lastScreenPoint;
    if (last != null &&
        (event.localPosition - last).distance >
            MediaQuery.sizeOf(context).width * 1.5) {
      return;
    }
    _lastScreenPoint = event.localPosition;

    _addPoint(widget.viewport.toDocument(event.localPosition), sample.pressure);
  }

  void _onPointerUp(PointerEvent event) {
    if (widget.controller.transformActive) {
      _pointers.remove(event.pointer);
      _syncLayerGesture();
      if (_pointers.isEmpty) {
        _peakPointers = 0;
        _gestureStart = null;
        _gestureMoved = false;
      }
      return;
    }
    final transforming = _transformIds.isNotEmpty;
    if (_holdPointer == event.pointer) _cancelHold();
    _pointers.remove(event.pointer);
    if (_pointers.isEmpty) {
      final elapsed = _gestureStart == null
          ? const Duration(days: 1)
          : DateTime.now().difference(_gestureStart!);
      if (!_gestureMoved && elapsed < const Duration(milliseconds: 380)) {
        if (_peakPointers == 2) {
          widget.controller.undo();
        } else if (_peakPointers == 3) {
          widget.controller.redo();
        } else if (_peakPointers == 4) {
          widget.onToggleImmersive?.call();
        }
      }
      _peakPointers = 0;
      _gestureMoved = false;
      _gestureStart = null;
    }

    if (_holdPicked) {
      _holdPicked = false;
      _holdPointer = null;
      _holdPosition = null;
      _pickPointer = null;
      _fillPointer = null;
      _panPointer = null;
      return;
    }

    if (transforming) {
      // 手势里抬起任何手指，手势结束；剩下的手指不要接着画。
      if (_transformIds.contains(event.pointer)) _transformIds = const [];
      return;
    }

    if (_gradientPointer == event.pointer) {
      final start = _gradientStart;
      _gradientPointer = null;
      _gradientStart = null;
      widget.viewport.clearGradient();
      if (start != null) {
        widget.controller.addGradient(
          start,
          widget.viewport.toDocument(event.localPosition),
        );
      }
    }
    if (_selectPointer == event.pointer) {
      if (widget.selectionShape != SelectionShape.lasso &&
          _selectStart != null) {
        final rect = Rect.fromPoints(
          _selectStart!,
          widget.viewport.toDocument(event.localPosition),
        );
        if (widget.selectionShape == SelectionShape.ellipse) {
          widget.controller.setSelectionPoints(
            ellipseSelectionPoints(rect),
          );
        } else {
          widget.controller.setSelection(rect);
        }
      }
      _selectPointer = null;
      final region = widget.controller.selection;
      final tooSmall = widget.selectionShape != SelectionShape.lasso
          ? (region == null ||
              (region.rect.width < 4 && region.rect.height < 4))
          : (_selectPoints.length < 3 ||
              region == null ||
              (region.rect.width < 4 && region.rect.height < 4));
      if (tooSmall) widget.controller.clearSelection();
      _selectStart = null;
      _selectPoints.clear();
    }
    if (_liquifyPointer == event.pointer) {
      _liquifyPointer = null;
      widget.controller.endLiquify();
    }
    if (_textPointer == event.pointer) {
      final start = _textStartOp;
      final createAt = _textCreateAt;
      final current = widget.controller.selectedText;
      _textPointer = null;
      _textStartOp = null;
      _textCreateAt = null;
      if (start != null) {
        if (_textMoved && current != null && !identical(current, start)) {
          widget.controller.commitTextEdit(start, current);
        } else if (!_textMoved) {
          widget.onTextEdit?.call(start);
        }
      } else if (createAt != null) {
        widget.onTextCreate?.call(createAt);
      }
      _textMoved = false;
    }
    if (_drawPointer == event.pointer) {
      _endStroke();
    }
    if (_fillPointer == event.pointer) {
      final target = _pendingFill;
      _pendingFill = null;
      _fillPointer = null;
      if (target != null) _fill(target);
    }
    if (_selectPointer == event.pointer) {
      final point = widget.viewport.toDocument(event.localPosition);
      if (_selectPoints.isEmpty ||
          (point - _selectPoints.last).distance > 2 / widget.viewport.scale) {
        _selectPoints.add(point);
        widget.controller.setSelectionPoints(List.of(_selectPoints));
      }
      return;
    }
    if (_gradientPointer == event.pointer) {
      final start = _gradientStart;
      if (start != null) {
        widget.viewport.showGradient(
          start,
          widget.viewport.toDocument(event.localPosition),
          radial: widget.controller.fillMode == FillMode.radial,
        );
      }
      return;
    }
    if (_liquifyPointer == event.pointer) {
      widget.controller.liquifyTo(
        widget.viewport.toDocument(event.localPosition),
      );
      return;
    }
    if (_pickPointer == event.pointer) {
      _pickPointer = null;
    }
    if (_panPointer == event.pointer) {
      _panPointer = null;
    }
    if (_pointers.length < 2) _transformIds = const [];
  }

  // ------------------------------------------------------------ 笔迹

  void _beginStroke(int pointer, Offset position, double pressure) {
    final controller = widget.controller;
    final layer = controller.activeLayer;
    if (layer == null || !layer.canDraw || !layer.visible) return;

    final documentPoint = widget.viewport.toDocument(position);
    final stroke = Stroke(brush: controller.brush);
    stroke.add(documentPoint, pressure);

    _stablePoint = documentPoint;
    _lastRawPoint = documentPoint;
    _lastRawPressure = pressure;
    _strokeStart = documentPoint;
    _snapDir = null;
    _lastScreenPoint = position;

    final viewport = widget.viewport;
    viewport.live = stroke;
    viewport.liveLayerId = layer.id;
    viewport.notify();
    _drawPointer = pointer;
  }

  /// 采样一个点。开了透视尺规时，每个点都投影到「起点→消失点」这条轴上，
  /// 一笔就被约束成一条精确的透视线。
  void _addPoint(Offset documentPoint, double pressure) {
    final live = widget.viewport.live;
    final start = _strokeStart;
    if (live == null || start == null) return;

    var point = documentPoint;
    _lastRawPoint = documentPoint;
    _lastRawPressure = pressure;
    final amount = PerformancePrefs.stabilize.value.amount;
    final stable = _stablePoint;
    if (amount > 0 && stable != null) {
      point = smoothStrokePoint(stable, documentPoint, amount);
      _stablePoint = point;
    } else {
      _stablePoint = documentPoint;
    }
    final guide = widget.controller.perspective;
    if (guide.active) {
      if (_snapDir == null && (point - start).distance > 4) {
        _snapDir = guide.directionFor(
          start,
          point,
          widget.controller.canvasSize,
        );
      }
      final direction = _snapDir;
      if (direction != null) {
        point = guide.project(start, direction, point);
      }
    }
    live.add(point, pressure);
    widget.viewport.notify();
  }

  void _endStroke() {
    final viewport = widget.viewport;
    final live = viewport.live;
    final layerId = viewport.liveLayerId;
    viewport.live = null;
    viewport.liveLayerId = null;
    _drawPointer = null;
    _strokeStart = null;
    _snapDir = null;
    _lastScreenPoint = null;
    _stablePoint = null;
    final raw = _lastRawPoint;
    if (live != null &&
        raw != null &&
        PerformancePrefs.stabilize.value != StabilizeLevel.off &&
        live.points.isNotEmpty &&
        (live.points.last.position - raw).distance > 0.5) {
      live.add(raw, _lastRawPressure);
    }
    _lastRawPoint = null;
    if (live != null && layerId != null) {
      widget.controller.applyStroke(live, layerId: layerId);
    }
    viewport.notify();
  }

  void _discardStroke() {
    final viewport = widget.viewport;
    if (viewport.live == null) return;
    viewport.live = null;
    viewport.liveLayerId = null;
    _drawPointer = null;
    _strokeStart = null;
    _snapDir = null;
    _lastScreenPoint = null;
    _stablePoint = null;
    _lastRawPoint = null;
    viewport.notify();
  }

  // ------------------------------------------------------------ 填充与取样

  void _fill(Offset screen) {
    widget.controller.fillAt(
      widget.viewport.toDocument(screen),
      color: widget.controller.brush.color,
      tolerance: widget.controller.fillTolerance,
    );
  }

  Future<void> _pick(Offset screen) async {
    final color =
        await widget.controller.sampleAt(widget.viewport.toDocument(screen));
    if (color != null) widget.controller.setColor(color);
  }

  // ------------------------------------------------------------ 变换

  void _applyTransform() {
    if (_transformIds.length < 2) return;
    final a = _pointers[_transformIds[0]]?.position;
    final b = _pointers[_transformIds[1]]?.position;
    if (a == null || b == null) return;

    final previousMid = (_lastA + _lastB) / 2;
    final currentMid = (a + b) / 2;
    final previousDistance = (_lastA - _lastB).distance;
    final currentDistance = (a - b).distance;

    if ((currentMid - previousMid).distance > 3 ||
        (currentDistance - previousDistance).abs() > 3) {
      _gestureMoved = true;
    }
    final factor = previousDistance > 1 ? currentDistance / previousDistance : 1.0;
    widget.viewport.transform(
      previousMid,
      factor,
      currentMid - previousMid,
    );

    _lastA = a;
    _lastB = b;
  }

  double _pressure(PointerEvent event, bool stylus) {
    // 手指没有真实压感，用满压；笔用设备上报的归一化值。
    if (!stylus) return 1.0;
    final span = event.pressureMax - event.pressureMin;
    if (!span.isFinite || span <= 0) return 1.0;
    return ((event.pressure - event.pressureMin) / span).clamp(0.06, 1.0);
  }
}

class _DocumentPainter extends CustomPainter {
  _DocumentPainter({
    required this.controller,
    required this.viewport,
    this.onion = const [],
    this.referenceImage,
    this.suppressEffects = false,
    this.onionOpacity = 0.22,
    this.paperColor,
  }) : super(repaint: Listenable.merge([controller, viewport]));

  final PaintController controller;
  final CanvasViewport viewport;
  final List<({PaintController controller, Color tint})> onion;

  /// 描改参考：画在当前帧内容下方的半透明底图。
  final ui.Image? referenceImage;

  final double onionOpacity;
  final Color? paperColor;

  /// 动画播放等场景可以临时跳过文档级效果。
  final bool suppressEffects;

  @override
  void paint(Canvas canvas, Size size) {
    canvas.drawRect(Offset.zero & size, Paint()..color = C.ground);

    final document = controller.canvasSize;
    final rect = Rect.fromLTWH(
      viewport.offset.dx,
      viewport.offset.dy,
      document.width * viewport.scale,
      document.height * viewport.scale,
    );

    // NVIDIA 体系不用阴影：用一条发丝线把纸面从工作台里框出来。
    canvas.drawRect(
      rect,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1
        ..color = C.hairline,
    );

    canvas.save();
    canvas.clipRect(rect);
    canvas.translate(viewport.offset.dx, viewport.offset.dy);
    canvas.scale(viewport.scale);
    if (viewport.flipX || viewport.flipY) {
      canvas.translate(
        viewport.flipX ? document.width : 0,
        viewport.flipY ? document.height : 0,
      );
      canvas.scale(
        viewport.flipX ? -1 : 1,
        viewport.flipY ? -1 : 1,
      );
    }

    // 通道查看：只影响预览，导出仍走完整颜色。
    final channelMatrix = controller.channelView.matrix;
    if (channelMatrix != null) {
      canvas.saveLayer(
        Offset.zero & document,
        Paint()..colorFilter = ColorFilter.matrix(channelMatrix),
      );
    }

    // 反转色是整幅作品（含白纸）的负片；开启时纸面进反转组里再画。
    final paperPaint = Paint()..color = paperColor ?? C.paper;
    if (!controller.effects.hasInvert) {
      canvas.drawRect(Offset.zero & document, paperPaint);
    }

    for (final ghost in onion) {
      canvas.saveLayer(
        Offset.zero & document,
        Paint()
          ..color = Color.fromRGBO(255, 255, 255, onionOpacity)
          ..colorFilter = ColorFilter.mode(ghost.tint, BlendMode.srcATop),
      );
      for (final layer in ghost.controller.layers) {
        if (!layer.visible || layer.isBackground || layer.isEmpty) continue;
        canvas.drawPicture(layer.picture(document));
      }
      canvas.restore();
    }

    final reference = referenceImage;
    if (reference != null) {
      canvas.saveLayer(
        Offset.zero & document,
        Paint()..color = Color.fromRGBO(255, 255, 255, 0.38),
      );
      final src = Rect.fromLTWH(
        0,
        0,
        reference.width.toDouble(),
        reference.height.toDouble(),
      );
      canvas.drawImageRect(
        reference,
        src,
        Offset.zero & document,
        Paint()..filterQuality = FilterQuality.medium,
      );
      canvas.restore();
    }

    final live = viewport.live;
    final symmetry = controller.symmetry;
    final maskEditing = controller.maskEditing;
    final documentRect = Offset.zero & document;
    final skipEffects = suppressEffects ||
        (PerformancePrefs.pauseEffectsWhileDrawing.value && live != null);
    final effects = skipEffects ? DocumentEffects.none : controller.effects;

    if (!effects.isNeutral) {
      canvas.saveLayer(
        documentRect,
        Paint()
          ..colorFilter = effects.colorFilter
          ..imageFilter = effects.imageFilter,
      );
    }

    if (effects.hasInvert) {
      canvas.saveLayer(
        documentRect,
        Paint()
          ..colorFilter = const ColorFilter.matrix(<double>[
            -1, 0, 0, 0, 255,
            0, -1, 0, 0, 255,
            0, 0, -1, 0, 255,
            0, 0, 0, 1, 0,
          ]),
      );
      canvas.drawRect(documentRect, paperPaint);
    }

    final visible = Rect.fromLTWH(
      -viewport.offset.dx / viewport.scale,
      -viewport.offset.dy / viewport.scale,
      size.width / viewport.scale,
      size.height / viewport.scale,
    );

    PaintLayer? clipBaseFor(PaintLayer layer) {
      final layers = controller.layers;
      final index = layers.indexOf(layer);
      if (index <= 0) return null;
      for (var i = index - 1; i >= 0; i--) {
        final candidate = layers[i];
        if (candidate.groupId != layer.groupId) continue;
        if (candidate.isBackground) return null;
        return candidate;
      }
      return null;
    }

    bool layerRenders(PaintLayer layer) {
      if (!layer.visible || layer.isBackground) return false;
      final group = controller.groupById(layer.groupId);
      return group == null || group.visible;
    }

    void paintLayers(Canvas target) {
      // 调整图层从下往上影响所有已画内容：按从上到下的顺序先开嵌套
      // saveLayer，再在遇到调整层时逐层 restore 把颜色矩阵加上去。
      final adjustments = controller.layers
          .where((layer) => layer.isAdjustment && layerRenders(layer))
          .toList();
      for (final adjustment in adjustments.reversed) {
        target.saveLayer(
          documentRect,
          Paint()
            ..colorFilter =
                ColorFilter.matrix(adjustment.adjustment!.matrix),
        );
      }
      for (final layer in controller.layers) {
        if (layer.isAdjustment) {
          if (layerRenders(layer)) target.restore();
          continue;
        }
        if (!layer.visible || layer.isBackground) continue;
        final group = controller.groupById(layer.groupId);
        if (group != null && !group.visible) continue;
        final layerOpacity = layer.opacity * (group?.opacity ?? 1);

        final clipBase = layer.clipping ? clipBaseFor(layer) : null;
        if (layer.clipping && clipBase != null &&
            (!clipBase.visible || clipBase.isEmpty)) {
          continue;
        }
        final transforming = controller.transformActive &&
            controller.transformLayerId == layer.id;
        if (layer.isEmpty && !transforming) continue;
        // 2D 视口剔除：完全在屏幕外的图层不重放操作。
        // 变换中的图层可能被拖回视口，不能按原包围盒剔掉。
        if (!transforming &&
            !layer.documentBounds(document).overlaps(visible)) {
          continue;
        }
        final mask = layer.mask;
        // 蒙版编辑时实时笔迹不进图层，走到下面的提示层。
        final liveHere =
            live != null && viewport.liveLayerId == layer.id && !maskEditing;
        final tilt = controller.tiltPreview && layer.z.abs() > 0.01;
        final preview = controller.liquifyPreviewLayerId == layer.id
            ? controller.liquifyPreview
            : null;

        if (transforming) {
          final source = controller.transformSource;
          if (source == null) continue;
          if (tilt) {
            target.save();
            target.translate(layer.z * 14, layer.z * 8);
            target.scale(1 + layer.z * 0.04);
          }
          target.saveLayer(
            documentRect,
            Paint()
              ..color = Color.fromRGBO(0, 0, 0, layerOpacity)
              ..blendMode = layer.blend.mode,
          );
          target.save();
          final center = Offset(
            document.width / 2,
            document.height / 2,
          );
          target.translate(
            center.dx + controller.transformOffset.dx,
            center.dy + controller.transformOffset.dy,
          );
          target.rotate(controller.transformRotation);
          target.scale(controller.transformScale);
          target.translate(-center.dx, -center.dy);
          target.drawImage(
            source,
            Offset.zero,
            Paint()..filterQuality = FilterQuality.medium,
          );
          target.restore();
          if (clipBase != null) {
            target.saveLayer(
              documentRect,
              Paint()..blendMode = BlendMode.dstIn,
            );
            target.drawPicture(clipBase.picture(document));
            target.restore();
          }
          target.restore();
          if (tilt) target.restore();
          continue;
        }

        final needsGroup = mask != null ||
            layerOpacity < 0.999 ||
            liveHere ||
            preview != null ||
            layer.clipping ||
            layer.vectorMask != null ||
            layer.blend != LayerBlend.normal;

        if (!needsGroup) {
          if (tilt) {
            target.save();
            target.translate(layer.z * 14, layer.z * 8);
            target.scale(1 + layer.z * 0.04);
          }
          target.drawPicture(layer.picture(document));
          if (tilt) target.restore();
          continue;
        }

        // 一个组里完成：内容 → 蒙版裁切 → 实时笔迹（擦除也是 dstOut，
        // 但只作用于这个组，不会穿透到下面的图层和白纸）。
        if (tilt) {
          target.save();
          target.translate(layer.z * 14, layer.z * 8);
          target.scale(1 + layer.z * 0.04);
        }
        target.saveLayer(
          documentRect,
          Paint()
            ..color = Color.fromRGBO(0, 0, 0, layerOpacity)
            ..blendMode = layer.blend.mode,
        );
        final vectorMask = layer.vectorMask;
        if (vectorMask != null) {
          target.clipPath(vectorMask.toPath(document), doAntiAlias: true);
        }
        final style = layer.style;
        if (preview == null && style != null && style.enabled) {
          paintLayerStyle(
            target,
            layer.picture(document),
            documentRect,
            style,
          );
        }
        if (preview != null) {
          target.drawImage(
            preview,
            Offset.zero,
            Paint()..filterQuality = FilterQuality.medium,
          );
        } else {
          target.drawPicture(layer.picture(document));
        }
        // 液化/涂抹预览已经把形变烘进像素；这里再叠旧高度图会出重影。
        final heightMap = preview == null ? layer.height : null;
        if (heightMap != null && controller.effects.hasLight) {
          final radians = controller.effects.lightAngle * math.pi / 180;
          final relief = controller.effects.relief.clamp(0.0, 1.0);
          final dx = math.sin(radians) * (1 + relief * 3);
          final dy = math.cos(radians) * (1 + relief * 3);
          final shadowAlpha = (relief * 0.42 * 255).round();
          final lightAlpha = (relief * 0.38 * 255).round();
          target.drawImage(
            heightMap,
            Offset(dx, dy),
            Paint()
              ..colorFilter = ColorFilter.mode(
                Color.fromARGB(shadowAlpha, 0, 0, 0),
                BlendMode.srcIn,
              )
              ..blendMode = BlendMode.multiply,
          );
          target.drawImage(
            heightMap,
            Offset(-dx, -dy),
            Paint()
              ..colorFilter = ColorFilter.mode(
                Color.fromARGB(lightAlpha, 255, 255, 255),
                BlendMode.srcIn,
              )
              ..blendMode = BlendMode.screen,
          );
        }
        if (mask != null) {
          target.drawImage(
            mask,
            Offset.zero,
            Paint()..blendMode = BlendMode.dstIn,
          );
        }
        if (liveHere) {
          final region = controller.selection;
          if (region != null) {
            target.save();
            target.clipPath(region.toPath(document), doAntiAlias: true);
          }
          live.paint(
            target,
            symmetry: symmetry,
            documentSize: document,
            blendMode: layer.alphaLock && !live.brush.erase
                ? BlendMode.srcATop
                : null,
          );
          if (region != null) target.restore();
        }
        if (clipBase != null) {
          // drawPicture 不接受 Paint；用 dstIn 的 saveLayer 把本层
          // 按下方图层的 alpha 收窄。
          target.saveLayer(
            documentRect,
            Paint()..blendMode = BlendMode.dstIn,
          );
          target.drawPicture(clipBase.picture(document));
          target.restore();
        }
        target.restore();
        if (tilt) target.restore();
      }

      // 目标图层已被删除时也不能让笔迹凭空消失。
      if (live != null && controller.layerById(viewport.liveLayerId) == null) {
        live.paint(target, symmetry: symmetry, documentSize: document);
      }
    }

    var shaderFilter = effects.hasLight &&
            !PerformancePrefs.cpuLighting.value &&
            LightingShader.available
        ? LightingShader.filter(
            size: document,
            angle: effects.lightAngle,
            bands: effects.lightBands,
            relief: effects.relief,
            shadow: effects.shadowStrength,
            ambient: effects.ambient,
            rim: effects.rimStrength,
            color: effects.lightColor ?? const Color(0xFFFFE7C2),
            intensity: effects.lightIntensity,
            height: controller.documentHeightMap(),
          )
        : null;
    if (shaderFilter != null) {
      try {
        canvas.saveLayer(
          documentRect,
          Paint()..imageFilter = shaderFilter,
        );
      } catch (error) {
        // 即使驱动在 saveLayer 才拒绝 shader，也只丢掉光影，不打断这一帧。
        debugPrint('CO2 lighting layer disabled: $error');
        shaderFilter = null;
      }
    }

    paintLayers(canvas);

    // 发光：同一份内容再画一遍，模糊后加色叠上去。
    if (effects.hasGlow) {
      canvas.saveLayer(
        documentRect,
        Paint()
          ..imageFilter = ImageFilter.blur(
            sigmaX: 4 + 20 * effects.glow,
            sigmaY: 4 + 20 * effects.glow,
          )
          ..blendMode = BlendMode.plus
          ..color = Color.fromRGBO(255, 255, 255, 0.28 + 0.32 * effects.glow),
      );
      paintLayers(canvas);
      canvas.restore();
    }

    if (shaderFilter != null) canvas.restore();

    if (effects.hasInvert) canvas.restore();

    if (!effects.isNeutral) {
      if (shaderFilter == null) effects.paintLight(canvas, documentRect);
      canvas.restore();
    }

    final grain = GrainTexture.image;
    if (effects.hasGrain && grain != null) {
      const identity = <double>[
        1, 0, 0, 0,
        0, 1, 0, 0,
        0, 0, 1, 0,
        0, 0, 0, 1,
      ];
      final shader = ImageShader(
        grain,
        TileMode.repeated,
        TileMode.repeated,
        Float64List.fromList(identity),
      );
      canvas.drawRect(
        documentRect,
        Paint()
          ..shader = shader
          ..blendMode = BlendMode.overlay
          ..color = Color.fromRGBO(255, 255, 255, effects.grain * 0.55),
      );
    }

    if (channelMatrix != null) canvas.restore();

    final grid = LayoutPrefs.gridMode.value;
    if (grid != GridMode.off) {
      var step = 100.0;
      while (step * viewport.scale < 36) {
        step *= 2;
      }
      while (step * viewport.scale > 160) {
        step /= 2;
      }
      final paint = Paint()
        ..color = C.accent.withValues(alpha: 0.16)
        ..strokeWidth = (1 / viewport.scale).clamp(0.3, 2.0);
      if (grid == GridMode.square) {
        for (var x = step; x < document.width; x += step) {
          canvas.drawLine(Offset(x, 0), Offset(x, document.height), paint);
        }
        for (var y = step; y < document.height; y += step) {
          canvas.drawLine(Offset(0, y), Offset(document.width, y), paint);
        }
      } else {
        const slope = 0.577350269;
        for (var x = step; x < document.width; x += step) {
          canvas.drawLine(Offset(x, 0), Offset(x, document.height), paint);
        }
        for (var c = -document.height * slope; c < document.width; c += step) {
          canvas.drawLine(
            Offset(c, 0),
            Offset(c + document.height / slope, document.height),
            paint,
          );
          canvas.drawLine(
            Offset(c, 0),
            Offset(c - document.height / slope, document.height),
            paint,
          );
        }
      }
    }

    // 蒙版编辑中：笔迹不落在画面上，用半透明强调色标出作用范围。
    if (live != null && maskEditing) {
      live.paint(
        canvas,
        brushOverride: live.brush.copyWith(
          type: BrushType.pen,
          color: C.accent,
          opacity: 0.4,
          erase: false,
        ),
        symmetry: symmetry,
        documentSize: document,
      );
    }

    final gradientStart = viewport.gradientStart;
    final gradientEnd = viewport.gradientEnd;
    if (gradientStart != null && gradientEnd != null) {
      final radius = (gradientEnd - gradientStart).distance;
      if (radius > 0.5) {
        final color = controller.brush.color;
        final ui.Shader shader = viewport.gradientRadial
            ? ui.Gradient.radial(
                gradientStart,
                radius,
                [color, color.withValues(alpha: 0)],
              )
            : ui.Gradient.linear(
                gradientStart,
                gradientEnd,
                [color, color.withValues(alpha: 0)],
              );
        final selection = controller.selection;
        if (selection != null) {
          canvas.save();
          canvas.clipPath(selection.toPath(document), doAntiAlias: true);
        }
        canvas.drawRect(documentRect, Paint()..shader = shader);
        if (selection != null) canvas.restore();
      }
    }

    final selection = controller.selection;
    if (selection != null) {
      _paintSelection(canvas, selection, documentRect);
    }

    _paintGuides(canvas, document);
    canvas.restore();
  }

  /// 选区边框：白底 + 强调色，深浅背景下都能看见。
  void _paintSelection(Canvas canvas, SelectionRegion region, Rect documentRect) {
    final width = 1.4 / viewport.scale;
    final dash = 7 / viewport.scale;
    final gap = 5 / viewport.scale;
    final path = region.toPath(documentRect.size);
    final under = Paint()
      ..color = const Color(0xE6FFFFFF)
      ..style = PaintingStyle.stroke
      ..strokeWidth = width * 2.2;
    final line = Paint()
      ..color = C.accent
      ..style = PaintingStyle.stroke
      ..strokeWidth = width;
    _dashed(canvas, path, under, dash, gap);
    _dashed(canvas, path, line, dash, gap);
    if (region.inverted) {
      _dashed(canvas, Path()..addRect(documentRect), under, dash, gap);
      _dashed(canvas, Path()..addRect(documentRect), line, dash, gap);
    }
  }

  void _dashed(Canvas canvas, Path path, Paint paint, double dash, double gap) {
    for (final metric in path.computeMetrics()) {
      var distance = 0.0;
      while (distance < metric.length) {
        final end = math.min(distance + dash, metric.length);
        canvas.drawPath(metric.extractPath(distance, end), paint);
        distance = end + gap;
      }
    }
  }

  /// 辅助线只作提示，压得很淡；它们不属于作品，导出时不会被画进去。
  void _paintGuides(Canvas canvas, Size document) {
    final guide = controller.perspective;
    if (!guide.active) return;

    final strokeWidth = 1 / viewport.scale;
    final line = Paint()
      ..color = C.accent.withValues(alpha: 0.28)
      ..strokeWidth = strokeWidth
      ..isAntiAlias = false;

    final targets = [
      Offset.zero,
      Offset(document.width, 0),
      Offset(0, document.height),
      Offset(document.width, document.height),
      Offset(document.width / 2, 0),
      Offset(document.width / 2, document.height),
      Offset(0, document.height / 2),
      Offset(document.width, document.height / 2),
    ];

    for (final vp in guide.vanishingPoints(document)) {
      for (final target in targets) {
        canvas.drawLine(vp, target, line);
      }
      canvas.drawCircle(
        vp,
        3 / viewport.scale,
        Paint()..color = C.accent.withValues(alpha: 0.7),
      );
    }
  }

  @override
  bool shouldRepaint(covariant _DocumentPainter oldDelegate) {
    if (oldDelegate.controller != controller ||
        oldDelegate.viewport != viewport ||
        oldDelegate.onion.length != onion.length ||
        oldDelegate.referenceImage != referenceImage) {
      return true;
    }
    for (var i = 0; i < onion.length; i++) {
      if (oldDelegate.onion[i].controller != onion[i].controller ||
          oldDelegate.onion[i].tint != onion[i].tint) {
        return true;
      }
    }
    return false;
  }
}
