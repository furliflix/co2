import 'dart:async';

import 'package:co2/ui_kit.dart';
import 'package:co2/i18n/i18n.dart';
import 'package:flutter/scheduler.dart';

import '../../design/co2_colors.dart';
import '../../design/co2_metrics.dart';
import '../../design/co2_type.dart';
import '../engine/canvas_viewport.dart';
import '../engine/paint_controller.dart';

/// 画布上的轻量诊断读数：帧率、单帧耗时、缩放和可见图层。
///
/// 真机上的笔触跟手程度只能靠数据判断，这个面板不参与合成，
/// 只读取 Flutter 的 FrameTiming，关掉后没有任何开销。
class PaintStatsHud extends StatefulWidget {
  const PaintStatsHud({
    super.key,
    required this.controller,
    required this.viewport,
  });

  final PaintController controller;
  final CanvasViewport viewport;

  @override
  State<PaintStatsHud> createState() => _PaintStatsHudState();
}

class _PaintStatsHudState extends State<PaintStatsHud> {
  final List<FrameTiming> _timings = [];
  Timer? _timer;
  double _fps = 0;
  double _averageMs = 0;
  double _worstMs = 0;
  DateTime _windowStart = DateTime.now();
  int _frames = 0;

  @override
  void initState() {
    super.initState();
    SchedulerBinding.instance.addTimingsCallback(_onTimings);
    _timer = Timer.periodic(const Duration(milliseconds: 600), (_) => _tick());
  }

  void _onTimings(List<FrameTiming> timings) {
    _frames += timings.length;
    _timings.addAll(timings);
    if (_timings.length > 120) {
      _timings.removeRange(0, _timings.length - 120);
    }
  }

  void _tick() {
    if (!mounted) return;
    final now = DateTime.now();
    final seconds = now.difference(_windowStart).inMilliseconds / 1000;
    final fps = seconds > 0 ? _frames / seconds : 0.0;
    var total = 0.0;
    var worst = 0.0;
    for (final timing in _timings) {
      final ms = timing.totalSpan.inMicroseconds / 1000;
      total += ms;
      if (ms > worst) worst = ms;
    }
    setState(() {
      _fps = fps;
      _averageMs = _timings.isEmpty ? 0 : total / _timings.length;
      _worstMs = worst;
    });
    _timings.clear();
    _frames = 0;
    _windowStart = now;
  }

  @override
  void dispose() {
    _timer?.cancel();
    SchedulerBinding.instance.removeTimingsCallback(_onTimings);
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final layers = widget.controller.layers;
    final visible = layers
        .where((layer) => layer.visible && !layer.isBackground)
        .length;
    return IgnorePointer(
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 6),
        decoration: BoxDecoration(
          color: C.panel.withValues(alpha: 0.88),
          borderRadius: BorderRadius.circular(M.rSm),
          border: Border.all(color: C.hairlineSoft, width: 1),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(
              '${_fps.round()} fps · ${_averageMs.toStringAsFixed(1)} ms',
              style: T.micro.copyWith(color: C.ink),
            ),
            Text(
              '${t('最慢')} ${_worstMs.toStringAsFixed(1)} ms',
              style: T.micro,
            ),
            Text(
              '${t('缩放')} ${(widget.viewport.scale * 100).round()}% · '
              '${t('图层')} $visible/${layers.length}',
              style: T.micro,
            ),
          ],
        ),
      ),
    );
  }
}
