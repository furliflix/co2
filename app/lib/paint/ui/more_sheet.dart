import 'package:co2/i18n/i18n.dart';
import 'package:co2/ui_kit.dart';

import '../../design/co2_colors.dart';
import '../../design/co2_metrics.dart';
import '../../design/co2_type.dart';
import '../engine/paint_controller.dart';
import 'press_scale.dart';
import 'sheet_title_bar.dart';

Future<void> showMoreSheet(
  BuildContext context,
  PaintController controller, {
  VoidCallback? onSave,
  VoidCallback? onSaveAs,
  VoidCallback? onOpen,
  VoidCallback? onExport,
  VoidCallback? onRecord,
  bool recording = false,
  VoidCallback? onTransform,
  VoidCallback? onEffects,
  VoidCallback? onAdjust,
  VoidCallback? onLayerFilters,
  VoidCallback? onImmersive,
}) {
  return showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    useSafeArea: true,
    builder: (_) => _MoreSheet(
      controller: controller,
      onSave: onSave,
      onSaveAs: onSaveAs,
      onOpen: onOpen,
      onExport: onExport,
      onRecord: onRecord,
      recording: recording,
      onImmersive: onImmersive,
    ),
  );
}

class _MoreSheet extends StatelessWidget {
  const _MoreSheet({
    required this.controller,
    this.onSave,
    this.onSaveAs,
    this.onOpen,
    this.onExport,
    this.onRecord,
    this.recording = false,
    this.onImmersive,
  });

  final PaintController controller;
  final VoidCallback? onSave;
  final VoidCallback? onSaveAs;
  final VoidCallback? onOpen;
  final VoidCallback? onExport;
  final VoidCallback? onRecord;
  final bool recording;
  final VoidCallback? onImmersive;

  @override
  Widget build(BuildContext context) {
    final size = controller.canvasSize;
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          const SheetTitleBar(title: '更多'),
          const SizedBox(height: M.sm),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
            decoration: BoxDecoration(
              color: C.field,
              borderRadius: BorderRadius.circular(M.rMd),
            ),
            child: Row(
              children: [
                Expanded(
                  child: Text(
                    '${size.width.round()} × ${size.height.round()}',
                    style: T.value,
                  ),
                ),
                Text(
                  '${controller.layers.length} ${t('图层')}',
                  style: T.caption,
                ),
              ],
            ),
          ),
          const SizedBox(height: M.sm),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              if (onSave != null)
                _Tile(icon: Icons.save_outlined, label: t('保存'), onTap: onSave!),
              if (onSaveAs != null)
                _Tile(
                  icon: Icons.save_as_outlined,
                  label: t('另存为'),
                  onTap: onSaveAs!,
                ),
              if (onExport != null)
                _Tile(
                  icon: Icons.ios_share,
                  label: t('导出'),
                  onTap: onExport!,
                ),
              if (onOpen != null)
                _Tile(icon: Icons.folder_open, label: t('打开'), onTap: onOpen!),
              if (onRecord != null)
                _Tile(
                  icon: recording
                      ? Icons.stop_circle_outlined
                      : Icons.fiber_manual_record,
                  label: recording ? t('停止录屏') : t('录屏'),
                  onTap: onRecord!,
                  danger: recording,
                ),
              if (onImmersive != null)
                _Tile(
                  icon: Icons.fullscreen,
                  label: t('沉浸'),
                  onTap: onImmersive!,
                ),
              _Tile(
                icon: Icons.layers_clear,
                label: t('清空图层'),
                onTap: () {
                  controller.clearLayer();
                  Navigator.pop(context);
                },
              ),
              _Tile(
                icon: Icons.delete_sweep,
                label: t('清空画布'),
                danger: true,
                onTap: () => _confirmClear(context),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Future<void> _confirmClear(BuildContext context) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: Text(t('清空画布'), style: T.title),
        content: Text(t('所有图层都会被清空，且不能撤销。'), style: T.body),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext, false),
            child: Text(t('取消'), style: T.label.copyWith(color: C.ink)),
          ),
          TextButton(
            onPressed: () => Navigator.pop(dialogContext, true),
            child: Text(
              t('清空'),
              style: T.label.copyWith(color: C.danger),
            ),
          ),
        ],
      ),
    );
    if (confirmed == true) {
      controller.clearCanvas();
      if (context.mounted) Navigator.pop(context);
    }
  }
}

class _Tile extends StatelessWidget {
  const _Tile({
    required this.icon,
    required this.label,
    required this.onTap,
    this.danger = false,
  });

  final IconData icon;
  final String label;
  final VoidCallback onTap;
  final bool danger;

  @override
  Widget build(BuildContext context) {
    final width = (MediaQuery.sizeOf(context).width - 48) / 2;
    return SizedBox(
      width: width,
      height: 52,
      child: PressScale(
        onTap: onTap,
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 12),
          decoration: BoxDecoration(
            color: C.field,
            borderRadius: BorderRadius.circular(M.rSm),
            border: Border.all(color: C.hairlineSoft, width: 1),
          ),
          child: Row(
            children: [
              Icon(icon, size: 18, color: danger ? C.danger : C.accent),
              const SizedBox(width: 8),
              Text(label, style: T.label),
            ],
          ),
        ),
      ),
    );
  }
}
