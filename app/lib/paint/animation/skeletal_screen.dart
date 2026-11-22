import 'dart:async';
import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:co2/i18n/i18n.dart';
import 'package:co2/ui_kit.dart';
import 'dart:io';

import 'package:file_picker/file_picker.dart';
import 'package:flutter/foundation.dart';
import 'package:path_provider/path_provider.dart';
import 'package:share_plus/share_plus.dart';

import '../../design/co2_colors.dart';
import '../../design/co2_metrics.dart';
import '../../design/co2_type.dart';
import '../../design/performance_prefs.dart';
import '../../ui_scope.dart';
import '../ui/press_scale.dart';
import 'skeletal.dart';
import 'skeletal_io.dart';
import 'skeletal_render.dart';
import 'video_export.dart';

/// M3 骨骼编辑器（第一版）：导入部件生成骨骼链，拖骨骼旋转，在播放头打关键帧。
class SkeletalScreen extends StatefulWidget {
  const SkeletalScreen({super.key, required this.project});

  final SkeletalProject project;

  @override
  State<SkeletalScreen> createState() => _SkeletalScreenState();
}

class _SkeletalScreenState extends State<SkeletalScreen> {
  final Map<String, ui.Image> _images = {};
  final Map<String, double> _dragRotation = {};
  final Set<String> _dragging = {};
  String? _selectedBone;
  double _time = 0;
  Timer? _timer;
  bool get _playing => _timer != null;

  late SkeletalProject _project = widget.project;

  @override
  void dispose() {
    _timer?.cancel();
    for (final image in _images.values) {
      image.dispose();
    }
    super.dispose();
  }

  Future<void> _importParts() async {
    final files = await FilePicker.pickFiles(type: FileType.image);
    if (files.isEmpty) return;
    final sorted = files.toList()..sort((a, b) => a.name.compareTo(b.name));
    var index = 0;
    for (final file in sorted) {
      final bytes = await file.readAsBytes();
      final codec = await ui.instantiateImageCodec(bytes);
      final frame = await codec.getNextFrame();
      final id = 'p${_project.parts.length + 1}';
      _project.addPart(SkeletalPart(
        id: id,
        name: file.name,
        png: bytes,
      ));
      _images[id] = frame.image;
      final boneId = 'b${_project.bones.length + 1}';
      final parent = _project.bones.isEmpty ? null : _project.bones.keys.last;
      _project.addBone(Bone(
        id: boneId,
        parentId: parent,
        restX: parent == null ? 0 : 120,
        restY: parent == null ? 0 : 30,
        length: 100,
      ));
      _project.bind(boneId, id);
      index++;
    }
    if (mounted) setState(() {});
    if (index > 0 && mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(t('已导入 {n} 个部件', {'n': '$index'}), style: T.body)),
      );
    }
  }

  void _togglePlay() {
    if (_playing) {
      _timer?.cancel();
      _timer = null;
      setState(() {});
      return;
    }
    final duration = _project.duration;
    if (duration <= 0) return;
    _timer = Timer.periodic(
      Duration(
        milliseconds: PerformancePrefs.generalLevel.value.playbackIntervalMs,
      ),
      (_) {
      setState(() {
        _time += 0.033;
        if (_time >= duration) _time = 0;
      });
    });
    setState(() {});
  }

  void _setKey() {
    final bone = _selectedBone;
    if (bone == null) return;
    final rotation = _dragRotation[bone] ?? 0;
    _project.setKey(bone, BoneKey(time: _time, rotation: rotation));
    _dragRotation.remove(bone);
    setState(() {});
  }

  Future<void> _openMore(BuildContext context) async {
    final action = await showModalBottomSheet<String>(
      context: context,
      builder: (sheetContext) => SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            ListTile(
              leading: const Icon(Icons.save_outlined),
              title: Text(t('保存工程'), style: T.body),
              onTap: () => Navigator.pop(sheetContext, 'save'),
            ),
            ListTile(
              leading: const Icon(Icons.folder_open),
              title: Text(t('打开工程'), style: T.body),
              onTap: () => Navigator.pop(sheetContext, 'open'),
            ),
            ListTile(
              leading: const Icon(Icons.photo_library_outlined),
              title: Text(t('导出序列帧'), style: T.body),
              onTap: () => Navigator.pop(sheetContext, 'zip'),
            ),
            ListTile(
              leading: const Icon(Icons.gif_box_outlined),
              title: Text(t('导出 GIF'), style: T.body),
              onTap: () => Navigator.pop(sheetContext, 'gif'),
            ),
            ListTile(
              leading: const Icon(Icons.movie_outlined),
              title: Text(t('导出视频'), style: T.body),
              onTap: () => Navigator.pop(sheetContext, 'mp4'),
            ),
          ],
        ),
      ),
    );
    if (!mounted || action == null) return;
    switch (action) {
      case 'save':
        await _save();
      case 'open':
        await _open();
      case 'zip':
        final bytes = await skeletalFrameZip(_project, _images);
        await SharePlus.instance.share(ShareParams(files: [
          XFile.fromData(bytes, name: 'frames.zip', mimeType: 'application/zip'),
        ]));
      case 'mp4':
        if (!VideoExport.supported) {
          if (context.mounted) {
            ScaffoldMessenger.of(context).showSnackBar(
              SnackBar(content: Text(t('网页端暂不支持视频导出'), style: T.body)),
            );
          }
          return;
        }
        final count = math.max(1, (_project.duration * _project.fps).ceil());
        final path = await VideoExport.export(
          count: count,
          fps: _project.fps,
          size: _project.size,
          framePng: (i) => renderSkeletalPng(_project, _images, i / _project.fps),
        );
        if (path == null || !mounted) return;
        await SharePlus.instance.share(
          ShareParams(files: [XFile(path, mimeType: 'video/mp4')]),
        );
      case 'gif':
        final bytes = await skeletalGif(_project, _images);
        if (bytes == null) return;
        await SharePlus.instance.share(ShareParams(files: [
          XFile.fromData(bytes, name: 'animation.gif', mimeType: 'image/gif'),
        ]));
    }
  }

  Future<void> _save() async {
    final bytes = SkeletalCodec.encode(_project);
    if (kIsWeb) {
      await SharePlus.instance.share(ShareParams(files: [
        XFile.fromData(bytes, name: 'skeletal.co2m', mimeType: 'application/zip'),
      ]));
      return;
    }
    final dir = await getApplicationDocumentsDirectory();
    final file = File('${dir.path}/skeletal.co2m');
    await file.writeAsBytes(bytes, flush: true);
    if (mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(t('已保存：{path}', {'path': file.path}), style: T.body)),
      );
    }
  }

  Future<void> _open() async {
    try {
      final files = await FilePicker.pickFiles(
        type: FileType.custom,
        allowedExtensions: const ['co2m'],
      );
      if (files.isEmpty) return;
      final bytes = await files.first.readAsBytes();
      final project = SkeletalCodec.decode(bytes);
      final images = <String, ui.Image>{};
      for (final part in project.parts) {
        final codec = await ui.instantiateImageCodec(part.png);
        final frame = await codec.getNextFrame();
        images[part.id] = frame.image;
      }
      for (final image in _images.values) {
        image.dispose();
      }
      setState(() {
        _project = project;
        _images
          ..clear()
          ..addAll(images);
        _selectedBone = null;
        _time = 0;
      });
    } catch (error) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(t('打开失败：{error}', {'error': '$error'}), style: T.body)),
        );
      }
    }
  }

  String? _hitBone(Offset documentPoint) {
    final poses = _project.poseAt(_time);
    for (final entry in poses.entries) {
      final pose = entry.value;
      final tip = pose.position +
          Offset(
            math.cos(pose.rotation) * (_project.bones[entry.key]?.length ?? 0),
            math.sin(pose.rotation) * (_project.bones[entry.key]?.length ?? 0),
          );
      if ((tip - documentPoint).distance < 40) return entry.key;
    }
    return null;
  }

  @override
  Widget build(BuildContext context) => ScreenScope(builder: _build);

  Widget _build(BuildContext context) {
    final duration = _project.duration;
    return Scaffold(
      backgroundColor: C.ground,
      body: SafeArea(
        child: Column(
          children: [
            Container(
              height: M.topBar,
              padding: const EdgeInsets.only(right: 6),
              decoration: BoxDecoration(
                color: C.panel,
                border: Border(bottom: BorderSide(color: C.hairline, width: 1)),
              ),
              child: Row(
                children: [
                  SizedBox(
                    width: M.minTouch,
                    height: M.minTouch,
                    child: PressScale(
                      onTap: () => Navigator.of(context).maybePop(),
                      child: Center(
                        child: Icon(Icons.arrow_back, size: 22, color: C.ink),
                      ),
                    ),
                  ),
                  Text('${t('骨骼动画')} · ${_project.fps} fps', style: T.label),
                  const Spacer(),
                  PressScale(
                    onTap: _importParts,
                    child: Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 10),
                      child: Icon(Icons.add_photo_alternate_outlined,
                          size: 21, color: C.muted),
                    ),
                  ),
                  PressScale(
                    onTap: _togglePlay,
                    child: Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 10),
                      child: Icon(
                        _playing ? Icons.pause : Icons.play_arrow,
                        size: 22,
                        color: C.accent,
                      ),
                    ),
                  ),
                  PressScale(
                    onTap: () => _openMore(context),
                    child: Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 10),
                      child: Icon(Icons.more_vert, size: 22, color: C.muted),
                    ),
                  ),
                ],
              ),
            ),
            Expanded(
              child: GestureDetector(
                behavior: HitTestBehavior.opaque,
                onPanStart: (details) {
                  final box = context.findRenderObject() as RenderBox?;
                  if (box == null) return;
                  final size = MediaQuery.sizeOf(context);
                  final scale =
                      math.min(size.width / _project.size.width,
                          size.height / _project.size.height) *
                          0.9;
                  final offset = Offset(
                    (size.width - _project.size.width * scale) / 2,
                    (size.height - _project.size.height * scale) / 2,
                  );
                  final local = details.localPosition;
                  final doc = (local - offset) / scale;
                  _selectedBone = _hitBone(doc);
                  if (_selectedBone != null) {
                    _dragging.add(_selectedBone!);
                  }
                  setState(() {});
                },
                onPanUpdate: (details) {
                  final bone = _selectedBone;
                  if (bone == null || _playing) return;
                  setState(() {
                    _dragRotation[bone] =
                        (_dragRotation[bone] ?? 0) + details.delta.dx * 0.01;
                  });
                },
                onPanEnd: (_) => _dragging.clear(),
                child: CustomPaint(
                  painter: _SkeletalPainter(
                    project: _project,
                    images: _images,
                    time: _time,
                    dragRotation: _dragRotation,
                    selectedForPaint: _selectedBone,
                  ),
                  size: Size.infinite,
                ),
              ),
            ),
            Container(
              padding: const EdgeInsets.fromLTRB(12, 8, 12, 10),
              decoration: BoxDecoration(
                color: C.panel,
                border: Border(top: BorderSide(color: C.hairline, width: 1)),
              ),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Row(
                    children: [
                      Text(
                        _selectedBone == null ? t('点骨骼端点选中') : '${t('骨骼')} $_selectedBone',
                        style: T.caption,
                      ),
                      const Spacer(),
                      PressScale(
                        onTap: _selectedBone == null ? null : _setKey,
                        child: Container(
                          padding: const EdgeInsets.symmetric(
                              horizontal: 14, vertical: 8),
                          decoration: BoxDecoration(
                            color: C.accent,
                            borderRadius: BorderRadius.circular(M.rPill),
                          ),
                          child: Text(
                            t('打关键帧'),
                            style: T.caption.copyWith(
                                color: const Color(0xFFFFFFFF)),
                          ),
                        ),
                      ),
                    ],
                  ),
                  Slider(
                    value: _time.clamp(0, duration),
                    max: duration,
                    activeColor: C.accent,
                    onChanged: (v) => setState(() => _time = v),
                  ),
                  Text(
                    '${_time.toStringAsFixed(2)} / ${duration.toStringAsFixed(2)} s',
                    style: T.micro,
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _SkeletalPainter extends CustomPainter {
  _SkeletalPainter({
    required this.project,
    required this.images,
    required this.time,
    required this.dragRotation,
    this.selectedForPaint,
  });

  final SkeletalProject project;
  final Map<String, ui.Image> images;
  final double time;
  final Map<String, double> dragRotation;
  final String? selectedForPaint;
  String? get _selectedForPaint => selectedForPaint;

  @override
  void paint(Canvas canvas, Size size) {
    final scale = math.min(
          size.width / project.size.width,
          size.height / project.size.height,
        ) *
        0.9;
    final offset = Offset(
      (size.width - project.size.width * scale) / 2,
      (size.height - project.size.height * scale) / 2,
    );
    canvas.save();
    canvas.translate(offset.dx, offset.dy);
    canvas.scale(scale);

    paintSkeletal(
      canvas,
      project,
      images,
      time,
      bones: true,
      selected: _selectedForPaint,
      extraRotation: dragRotation,
    );
    canvas.restore();
  }

  @override
  bool shouldRepaint(_SkeletalPainter old) => true;
}
