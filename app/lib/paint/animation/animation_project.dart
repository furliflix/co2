import 'dart:ui';

import 'package:flutter/foundation.dart';

import '../document/document_codec.dart';
import '../engine/paint_controller.dart';

/// 一帧 = 一套完整的图层栈，直接复用绘画控制器。
class AnimationProject extends ChangeNotifier {
  AnimationProject({
    required this.canvasSize,
    required this.fps,
    List<PaintController>? frames,
  }) : _frames = frames ?? [PaintController(canvasSize: canvasSize)] {
    _active = 0;
  }

  final Size canvasSize;
  int fps;
  final List<PaintController> _frames;
  int _active = 0;

  List<PaintController> get frames => List.unmodifiable(_frames);
  int get frameCount => _frames.length;
  int get activeIndex => _active;
  PaintController get controller => _frames[_active];

  void selectFrame(int index) {
    if (index < 0 || index >= _frames.length || index == _active) return;
    _active = index;
    notifyListeners();
  }

  void addFrame() {
    _frames.insert(_active + 1, PaintController(canvasSize: canvasSize));
    _active += 1;
    notifyListeners();
  }

  void addEmptyFrame() => addFrame();

  /// 复制当前帧的完整图层内容（异步，走一次文档编解码）。
  Future<void> duplicateFrame() async {
    final bytes = await DocumentCodec.encode(controller, name: 'frame');
    final document = await DocumentCodec.decode(bytes);
    final copy = PaintController.fromDecoded(document);
    _frames.insert(_active + 1, copy);
    _active += 1;
    notifyListeners();
  }

  void deleteFrame() {
    if (_frames.length <= 1) return;
    final removed = _frames.removeAt(_active);
    removed.dispose();
    if (_active >= _frames.length) _active = _frames.length - 1;
    notifyListeners();
  }

  void nextFrame({bool loop = true}) {
    if (_frames.isEmpty) return;
    var next = _active + 1;
    if (next >= _frames.length) {
      if (!loop) return;
      next = 0;
    }
    _active = next;
    notifyListeners();
  }

  @override
  void dispose() {
    for (final frame in _frames) {
      frame.dispose();
    }
    super.dispose();
  }
}
