import 'package:co2/ui_kit.dart';
import 'package:co2/i18n/i18n.dart';
import 'package:share_plus/share_plus.dart';

import '../../design/co2_colors.dart';
import '../../design/co2_metrics.dart';
import '../../design/co2_type.dart';
import '../engine/paint_controller.dart';
import '../model/export_format.dart';
import 'co2_chip.dart';
import 'co2_slider.dart';
import 'press_scale.dart';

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
  bool _busy = false;

  Future<void> _export() async {
    if (_busy) return;
    setState(() => _busy = true);
    try {
      final bytes = await widget.controller.exportBytes(
        _format,
        quality: (_quality * 100).round(),
      );
      if (bytes == null) {
        _toast(t('导出失败'));
        return;
      }

      final now = DateTime.now();
      String two(int value) => value.toString().padLeft(2, '0');
      final name = 'co2-${now.year}${two(now.month)}${two(now.day)}'
          '-${two(now.hour)}${two(now.minute)}.${_format.extension}';

      await SharePlus.instance.share(
        ShareParams(
          files: [
            XFile.fromData(bytes, mimeType: _format.mimeType, name: name),
          ],
          text: 'Canvas of Our Own',
        ),
      );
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
          Row(
            children: [
              Text(t('导出'), style: T.title),
              const Spacer(),
              Text(
                '${size.width.round()} × ${size.height.round()}',
                style: T.caption,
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
                style: T.label.copyWith(color: const Color(0xFFFFFFFF)),
              ),
            ),
          ),
        ],
      ),
    );
  }
}
