import 'dart:async';
import 'dart:math' as math;
import 'dart:ui';

import 'package:flutter/foundation.dart';
import 'package:image/image.dart' as img;

import '../engine/paint_controller.dart';

/// 一段画布录屏：间隔采样的 PNG 帧。
class TimelapseRecording {
  const TimelapseRecording({
    required this.frames,
    required this.size,
    required this.fps,
  });

  final List<Uint8List> frames;
  final Size size;
  final int fps;

  Duration get duration => Duration(
        milliseconds: (frames.length * 1000 / fps).round(),
      );

  Future<Uint8List?> toGif() async {
    if (frames.isEmpty) return null;
    final encoder = img.GifEncoder(
      delay: (1000 / fps).round(),
      repeat: 0,
    );
    for (final png in frames) {
      final frame = img.decodePng(png);
      if (frame == null) continue;
      encoder.addFrame(frame);
    }
    final bytes = encoder.finish();
    return bytes == null ? null : Uint8List.fromList(bytes);
  }
}

/// 画布过程录制：控制器有变化时按间隔抓一张缩小后的合成图。
///
/// 不记录 UI，只记录画布本身；帧数达到上限后隔帧丢弃并拉长采样间隔，
/// 长时间绘制也不会把内存吃穿。
class TimelapseRecorder extends ChangeNotifier {
  TimelapseRecorder(
    this.controller, {
    this.maxWidth = 540,
    this.maxFrames = 300,
    this.initialInterval = const Duration(milliseconds: 1200),
  });

  final PaintController controller;
  final int maxWidth;
  final int maxFrames;
  final Duration initialInterval;

  final List<Uint8List> _frames = [];
  Timer? _timer;
  DateTime? _started;
  Duration _interval = const Duration(milliseconds: 1200);
  bool _recording = false;
  bool _capturing = false;
  bool _dirty = false;

  bool get recording => _recording;
  int get frameCount => _frames.length;

  Duration get elapsed =>
      _started == null ? Duration.zero : DateTime.now().difference(_started!);

  Size get captureSize {
    final scale = (maxWidth / controller.canvasSize.width).clamp(0.02, 1.0);
    return Size(
      (controller.canvasSize.width * scale).roundToDouble(),
      (controller.canvasSize.height * scale).roundToDouble(),
    );
  }

  Future<void> start() async {
    if (_recording) return;
    _frames.clear();
    _recording = true;
    _started = DateTime.now();
    _interval = initialInterval;
    controller.addListener(_markDirty);
    await _capture(force: true);
    _timer = Timer.periodic(_interval, (_) {
      if (_dirty) {
        _capture();
      } else {
        notifyListeners();
      }
    });
    notifyListeners();
  }

  void _markDirty() {
    _dirty = true;
  }

  Future<void> _capture({bool force = false}) async {
    if (_capturing || !_recording) return;
    if (!force && !_dirty) return;
    _capturing = true;
    _dirty = false;
    try {
      final png = await controller.thumbnailPng(maxWidth: maxWidth);
      if (png != null) {
        _frames.add(png);
        _thin();
        notifyListeners();
      }
    } finally {
      _capturing = false;
    }
  }

  void _thin() {
    if (_frames.length < maxFrames) return;
    // 丢掉一半旧帧，再把采样间隔翻倍；时间跨度保留，帧数封顶。
    final kept = <Uint8List>[
      for (var i = 0; i < _frames.length; i += 2) _frames[i],
    ];
    _frames
      ..clear()
      ..addAll(kept);
    _interval = Duration(
      milliseconds: math.min(10000, (_interval.inMilliseconds * 2)),
    );
    _timer?.cancel();
    _timer = Timer.periodic(_interval, (_) {
      if (_dirty) {
        _capture();
      } else {
        notifyListeners();
      }
    });
  }

  /// 立即抓一帧（停止录制时也会走到这里）。
  Future<void> captureNow() => _capture(force: true);

  Future<TimelapseRecording> stop() async {
    if (_dirty) await _capture();
    _timer?.cancel();
    _timer = null;
    _recording = false;
    controller.removeListener(_markDirty);
    notifyListeners();
    return TimelapseRecording(
      frames: List<Uint8List>.of(_frames),
      size: captureSize,
      fps: 10,
    );
  }

  @override
  void dispose() {
    _timer?.cancel();
    _timer = null;
    controller.removeListener(_markDirty);
    _recording = false;
    _frames.clear();
    super.dispose();
  }
}
