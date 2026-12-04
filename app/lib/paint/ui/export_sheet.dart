import 'package:co2/ui_kit.dart';
import 'package:co2/i18n/i18n.dart';
import 'package:share_plus/share_plus.dart';

import '../../design/co2_colors.dart';
import '../../design/co2_metrics.dart';
import '../../design/co2_type.dart';
import '../../platform_files.dart';
import '../engine/paint_controller.dart';
import '../model/export_format.dart';
import 'co2_chip.dart';
import 'co2_slider.dart';
import 'press_scale.dart';
import 'sheet_title_bar.dart';

Future<void> showExportSheet(BuildContext context, PaintController controller) {
  return showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    useSafeArea: true,
    builder: (_) => _ExportSheet(controller: controller),
  );
}

class _ExportSheet extends StatefulWidget {
  const _ExportSheet({required this.controller});

  final PaintController controller;

  @override
  State<_ExportSheet> createState() => _ExportSheetState();
}

class _ExportSheetState extends State<_ExportSheet> {
  ExportFormat _format = ExportFormat.png;
  double _quality = 0.92;
  int _slices = 1;
  double _scale = 1;
  double _bleed = 0;
  bool _cropMarks = false;
  bool _busy = false;

  Future<void> _export() async {
    if (_busy) return;
    setState(() => _busy = true);
    try {
      final now = DateTime.now();
      String two(int value) => value.toString().padLeft(2, '0');
      final stamp = '${now.year}${two(now.month)}${two(now.day)}'
          '-${two(now.hour)}${two(now.minute)}';

      if (_slices > 1) {
        final slices = await widget.controller.exportSlices(
          rows: _slices,
          cols: _slices,
          format: _format == ExportFormat.jpeg
              ? ExportFormat.jpeg
              : ExportFormat.png,
          quality: (_quality * 100).round(),
        );
        if (slices == null) {
          _toast(t('导出失败'));
          return;
        }
        if (isHarmony) {
          for (final slice in slices) {
            await PlatformFiles.saveBytes(
              slice.bytes,
              'co2-$stamp-${slice.name}',
            );
          }
          if (mounted) Navigator.of(context).pop();
          return;
        }
        await SharePlus.instance.share(
          ShareParams(
            files: [
              for (final slice in slices)
                XFile.fromData(
                  slice.bytes,
                  mimeType: slice.mime,
                  name: 'co2-$stamp-${slice.name}',
                ),
            ],
            text: 'Canvas of Our Own',
          ),
        );
      } else {
        final bytes = await widget.controller.exportBytes(
          _format,
          quality: (_quality * 100).round(),
          scale: _scale,
          bleedPx: _bleed,
          cropMarks: _cropMarks,
        );
        if (bytes == null) {
          _toast(t('导出失败'));
          return;
        }
        final name = 'co2-$stamp.${_format.extension}';
        if (isHarmony) {
          await PlatformFiles.saveBytes(bytes, name);
          if (mounted) Navigator.of(context).pop();
          return;
        }
        await SharePlus.instance.share(
          ShareParams(
            files: [
              XFile.fromData(bytes, mimeType: _format.mimeType, name: name),
            ],
            text: 'Canvas of Our Own',
          ),
        );
      }
      if (mounted) Navigator.of(context).pop();
    } catch (error) {
      _toast(t('导出失败：{error}', {'error': '$error'}));
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  void _toast(String message) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text(message, style: T.body)),
    );
  }

  @override
  Widget build(BuildContext context) {
    final size = widget.controller.canvasSize;
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          SheetTitleBar(
            title: t('导出'),
            trailing: Text(
              '${size.width.round()} × ${size.height.round()}',
              style: T.caption,
            ),
          ),
          const SizedBox(height: M.sm),
          Text(t('预设'), style: T.micro.copyWith(color: C.disabled)),
          const SizedBox(height: M.xs),
          Wrap(
            spacing: 6,
            runSpacing: 6,
            children: [
              Co2Chip(
                label: t('屏幕 PNG'),
                active: _format == ExportFormat.png && _slices == 1,
                onTap: () => setState(() {
                  _format = ExportFormat.png;
                  _slices = 1;
                }),
              ),
              Co2Chip(
                label: t('分享 JPEG 90%'),
                active: _format == ExportFormat.jpeg &&
                    (_quality - 0.9).abs() < 0.01,
                onTap: () => setState(() {
                  _format = ExportFormat.jpeg;
                  _quality = 0.9;
                  _slices = 1;
                }),
              ),
              Co2Chip(
                label: t('印刷 TIFF'),
                active: _format == ExportFormat.tiff,
                onTap: () => setState(() {
                  _format = ExportFormat.tiff;
                  _slices = 1;
                }),
              ),
            ],
          ),
          const SizedBox(height: M.sm),
          Wrap(
            spacing: 6,
            runSpacing: 6,
            children: [
              for (final format in ExportFormat.values)
                Co2Chip(
                  label: format.label,
                  active: _format == format,
                  onTap: () => setState(() => _format = format),
                ),
            ],
          ),
          const SizedBox(height: M.xs),
          Text(_format.hint, style: T.caption),
          const SizedBox(height: M.xs),
          Text(t('切片'), style: T.micro.copyWith(color: C.disabled)),
          const SizedBox(height: M.xs),
          Wrap(
            spacing: 6,
            runSpacing: 6,
            children: [
              for (final n in const [1, 2, 3, 4])
                Co2Chip(
                  label: n == 1 ? t('关') : '$n×$n',
                  active: _slices == n,
                  onTap: () => setState(() {
                    _slices = n;
                    if (n > 1 &&
                        _format != ExportFormat.png &&
                        _format != ExportFormat.jpeg) {
                      _format = ExportFormat.png;
                    }
                  }),
                ),
            ],
          ),
          const SizedBox(height: M.sm),
          Text(t('尺寸'), style: T.micro.copyWith(color: C.disabled)),
          const SizedBox(height: M.xs),
          Wrap(
            spacing: 6,
            runSpacing: 6,
            children: [
              for (final scale in const [0.5, 1.0, 2.0])
                Co2Chip(
                  label: '${scale}x',
                  active: (_scale - scale).abs() < 0.01,
                  onTap: () => setState(() => _scale = scale),
                ),
            ],
          ),
          if (_slices == 1) ...[
            const SizedBox(height: M.xs),
            Row(
              children: [
                SizedBox(width: 48, child: Text(t('出血'), style: T.caption)),
                Expanded(
                  child: Co2Slider(
                    value: _bleed,
                    min: 0,
                    max: 80,
                    height: 32,
                    onChanged: (v) => setState(() => _bleed = v.roundToDouble()),
                  ),
                ),
                SizedBox(
                  width: 48,
                  child: Text('${_bleed.round()}', style: T.value, textAlign: TextAlign.right),
                ),
                const SizedBox(width: 6),
                Co2Chip(
                  label: t('裁切线'),
                  active: _cropMarks,
                  onTap: () => setState(() => _cropMarks = !_cropMarks),
                ),
              ],
            ),
          ],
          if (_slices > 1) ...[
            const SizedBox(height: M.xs),
            Text(
              t('切片只支持 PNG / JPEG，会导出 {n} 个文件。', {'n': '${_slices * _slices}'}),
              style: T.caption,
            ),
          ],
          if (_format == ExportFormat.jpeg) ...[
            const SizedBox(height: M.xs),
            Row(
              children: [
                SizedBox(
                  width: 56,
                  child: Text(t('质量'), style: T.caption),
                ),
                Expanded(
                  child: Co2Slider(
                    value: _quality,
                    min: 0.5,
                    max: 1,
                    onChanged: (value) => setState(() => _quality = value),
                  ),
                ),
                SizedBox(
                  width: 44,
                  child: Text(
                    '${(_quality * 100).round()}%',
                    style: T.value,
                    textAlign: TextAlign.right,
                  ),
                ),
              ],
            ),
          ],
          const SizedBox(height: M.md),
          PressScale(
            onTap: _busy ? null : _export,
            child: Container(
              height: 48,
              alignment: Alignment.center,
              decoration: BoxDecoration(
                color: _busy ? C.field : C.accent,
                borderRadius: BorderRadius.circular(M.rPill),
              ),
              child: Text(
                _busy ? t('导出中…') : t('导出并分享'),
                style: T.button.copyWith(color: C.onAccent),
              ),
            ),
          ),
        ],
      ),
    );
  }
}
