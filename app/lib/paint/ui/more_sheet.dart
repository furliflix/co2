import 'package:co2/ui_kit.dart';
import 'package:co2/i18n/i18n.dart';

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
      onTransform: onTransform,
      onEffects: onEffects,
      onAdjust: onAdjust,
      onLayerFilters: onLayerFilters,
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
    this.onTransform,
    this.onEffects,
    this.onAdjust,
    this.onLayerFilters,
    this.onImmersive,
  });

  final PaintController controller;
  final VoidCallback? onSave;
  final VoidCallback? onSaveAs;
  final VoidCallback? onOpen;
  final VoidCallback? onExport;
  final VoidCallback? onRecord;
  final bool recording;
  final VoidCallback? onTransform;
  final VoidCallback? onEffects;
  final VoidCallback? onAdjust;
  final VoidCallback? onLayerFilters;
  final VoidCallback? onImmersive;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(8, 0, 8, 16),
      child: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(8, 0, 8, 8),
              child: SheetTitleBar(title: t('更多')),
            ),
            _SheetSection(t('文件')),
            if (onSave != null)
              _ActionRow(
                icon: Icons.save_outlined,
                title: t('保存作品'),
                onTap: () {
                  Navigator.pop(context);
                  onSave!();
                },
              ),
            if (onSaveAs != null)
              _ActionRow(
                icon: Icons.save_as_outlined,
                title: t('另存为'),
                onTap: () {
                  Navigator.pop(context);
                  onSaveAs!();
                },
              ),
            if (onOpen != null)
              _ActionRow(
                icon: Icons.folder_open,
                title: t('打开 .co2'),
                onTap: () {
                  Navigator.pop(context);
                  onOpen!();
                },
              ),
            _SheetSection(t('编辑')),
            if (onTransform != null)
              _ActionRow(
                icon: Icons.open_with,
                title: t('自由变换'),
                onTap: () {
                  Navigator.pop(context);
                  onTransform!();
                },
              ),
            _SheetSection(t('效果')),
            if (onEffects != null)
              _ActionRow(
                icon: Icons.tune,
                title: t('滤镜与光影'),
                onTap: () {
                  Navigator.pop(context);
                  onEffects!();
                },
              ),
            if (onAdjust != null)
              _ActionRow(
                icon: Icons.gradient,
                title: t('图像调整'),
                onTap: () {
                  Navigator.pop(context);
                  onAdjust!();
                },
              ),
            if (onLayerFilters != null)
              _ActionRow(
                icon: Icons.auto_fix_high,
                title: t('图层滤镜'),
                onTap: () {
                  Navigator.pop(context);
                  onLayerFilters!();
                },
              ),
            _ActionRow(
              icon: Icons.water_drop_outlined,
              title: t('液化'),
              onTap: () {
                Navigator.pop(context);
                controller.enterLiquify();
              },
            ),
            _SheetSection(t('视图')),
            if (onImmersive != null)
              _ActionRow(
                icon: Icons.fullscreen,
                title: t('沉浸模式'),
                onTap: () {
                  Navigator.pop(context);
                  onImmersive!();
                },
              ),
            _SheetSection(t('画布')),
            if (onRecord != null)
              _ActionRow(
                icon: recording
                    ? Icons.stop_circle_outlined
                    : Icons.fiber_manual_record,
                title: recording ? t('停止录屏') : t('录屏画布'),
                danger: recording,
                onTap: () {
                  Navigator.pop(context);
                  onRecord!();
                },
              ),
            _ActionRow(
              icon: Icons.layers_clear,
              title: t('清空当前图层'),
              onTap: () {
                controller.clearLayer();
                Navigator.pop(context);
              },
            ),
            _ActionRow(
              icon: Icons.delete_sweep,
              title: t('清空画布'),
              danger: true,
              onTap: () => _confirmClear(context),
            ),
          ],
        ),
      ),
    );
  }

  Future<void> _confirmClear(BuildContext context) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: Text(t('清空画布？'), style: T.title),
        content: Text(t('所有图层的笔迹和蒙版都会被移除，且不能撤销。'), style: T.body),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext, false),
            child: Text(t('取消'), style: T.label.copyWith(color: C.ink)),
          ),
          TextButton(
            onPressed: () => Navigator.pop(dialogContext, true),
            child: Text(t('清空'), style: T.label.copyWith(color: C.danger)),
          ),
        ],
      ),
    );
    if (confirmed != true) return;
    controller.clearCanvas();
    if (context.mounted) Navigator.pop(context);
  }
}

class _SheetSection extends StatelessWidget {
  const _SheetSection(this.title);

  final String title;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(12, 8, 12, 2),
      child: Text(title, style: T.micro.copyWith(color: C.disabled)),
    );
  }
}

class _ActionRow extends StatelessWidget {
  const _ActionRow({
    required this.icon,
    required this.title,
    required this.onTap,
    this.danger = false,
  });

  final IconData icon;
  final String title;
  final VoidCallback onTap;
  final bool danger;

  @override
  Widget build(BuildContext context) {
    final tint = danger ? C.danger : C.ink;
    return PressScale(
      onTap: onTap,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
        child: Container(
          height: 56,
          padding: const EdgeInsets.symmetric(horizontal: 12),
          decoration: BoxDecoration(borderRadius: BorderRadius.circular(M.rMd)),
          child: Row(
            children: [
              Icon(icon, size: 22, color: tint),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [Text(title, style: T.label.copyWith(color: tint))],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
