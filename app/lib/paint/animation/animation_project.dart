import 'dart:ui';

import 'package:flutter/foundation.dart';

import '../document/document_codec.dart';
import '../engine/paint_controller.dart';

/// 一帧 = 一套完整的图层栈，直接复用绘画控制器。
enum PlayMode { loop, once, pingPong }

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
  final List<Image> _referenceImages = [];
  int _active = 0;
  PlayMode playMode = PlayMode.loop;
  int onionBefore = 1;
  int onionAfter = 1;
  double onionOpacity = 0.22;
  Color backgroundColor = const Color(0xFFFFFFFF);
  final List<int> _holds = [];
  Uint8List? _audioBytes;
  String? _audioName;

  Uint8List? get audioBytes => _audioBytes;
  String? get audioName => _audioName;
  bool get hasAudio => _audioBytes != null;

  final List<double> markers = [];

  void addMarker(double seconds) {
    final snapped = (seconds * fps).round() / fps;
    if (markers.any((m) => (m - snapped).abs() < 0.5 / fps)) return;
    markers
      ..add(snapped)
      ..sort();
    notifyListeners();
  }

  void removeMarkerNear(double seconds) {
    if (markers.isEmpty) return;
    var best = 0;
    var bestDistance = (markers[0] - seconds).abs();
    for (var i = 1; i < markers.length; i++) {
      final d = (markers[i] - seconds).abs();
      if (d < bestDistance) {
        best = i;
        bestDistance = d;
      }
    }
    if (bestDistance <= 1) {
      markers.removeAt(best);
      notifyListeners();
    }
  }

  void setAudio(Uint8List? bytes, String? name) {
    _audioBytes = bytes;
    _audioName = name;
    notifyListeners();
  }

  List<Image> get referenceImages => List.unmodifiable(_referenceImages);
  Image? get activeReference =>
      _active < _referenceImages.length ? _referenceImages[_active] : null;

  void setReferenceImages(List<Image> images) {
    for (final image in _referenceImages) {
      image.dispose();
    }
    _referenceImages
      ..clear()
      ..addAll(images);
    notifyListeners();
  }

  /// 按参考序列长度补帧，已有内容保留。
  void fitFramesToReference() {
    while (_frames.length < _referenceImages.length) {
      _frames.add(PaintController(canvasSize: canvasSize));
    }
    notifyListeners();
  }

  List<PaintController> get frames => List.unmodifiable(_frames);
  int get frameCount => _frames.length;
  int get activeIndex => _active;
  PaintController get controller => _frames[_active];

  void selectFrame(int index) {
    if (index < 0 || index >= _frames.length || index == _active) return;
    _active = index;
    notifyListeners();
  }

  int holdFor(int index) =>
      index >= 0 && index < _holds.length ? _holds[index] : 1;

  void setHold(int index, int hold) {
    while (_holds.length <= index) {
      _holds.add(1);
    }
    _holds[index] = hold.clamp(1, 20);
    notifyListeners();
  }

  void _ensureHolds() {
    while (_holds.length < _frames.length) {
      _holds.add(1);
    }
  }

  void addFrame() {
    _frames.insert(_active + 1, PaintController(canvasSize: canvasSize));
    _ensureHolds();
    _holds.insert(_active + 1, 1);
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
    _ensureHolds();
    _holds.insert(_active + 1, 1);
    _active += 1;
    notifyListeners();
  }

  void deleteFrame() {
    if (_frames.length <= 1) return;
    final removed = _frames.removeAt(_active);
    if (_active < _holds.length) _holds.removeAt(_active);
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
    for (final image in _referenceImages) {
      image.dispose();
    }
    super.dispose();
  }
}
