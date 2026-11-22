import 'package:co2/ui_kit.dart';
import 'package:co2/i18n/i18n.dart';

import '../../design/co2_colors.dart';
import '../../design/co2_metrics.dart';
import '../../design/co2_type.dart';
import '../engine/paint_controller.dart';
import 'press_scale.dart';

Future<void> showMoreSheet(
  BuildContext context,
  PaintController controller, {
  VoidCallback? onSave,
  VoidCallback? onSaveAs,
  VoidCallback? onOpen,
  VoidCallback? onEffects,
  VoidCallback? onLayerFilters,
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
      onEffects: onEffects,
      onLayerFilters: onLayerFilters,
    ),
  );
}

class _MoreSheet extends StatelessWidget {
  const _MoreSheet({
    required this.controller,
    this.onSave,
    this.onSaveAs,
    this.onOpen,
    this.onEffects,
    this.onLayerFilters,
  });

  final PaintController controller;
  final VoidCallback? onSave;
  final VoidCallback? onSaveAs;
  final VoidCallback? onOpen;
  final VoidCallback? onEffects;
  final VoidCallback? onLayerFilters;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(8, 0, 8, 16),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Padding(
            padding: EdgeInsets.fromLTRB(8, 0, 8, 8),
            child: Text(t('更多'), style: T.title),
          ),
          if (onSave != null)
            _ActionRow(
              icon: Icons.save_outlined,
              title: t('保存作品'),
              subtitle: t('存成 .co2 文档，回主界面也能打开'),
              onTap: () {
                Navigator.pop(context);
                onSave!();
              },
            ),
          if (onSaveAs != null)
            _ActionRow(
              icon: Icons.save_as_outlined,
              title: t('另存为'),
              subtitle: t('保存成一份新作品，原作品不变'),
              onTap: () {
                Navigator.pop(context);
                onSaveAs!();
              },
            ),
          if (onOpen != null)
            _ActionRow(
              icon: Icons.folder_open,
              title: t('打开 .co2'),
              subtitle: t('从「文件」里选一个作品继续画'),
              onTap: () {
                Navigator.pop(context);
                onOpen!();
              },
            ),
          if (onEffects != null)
            _ActionRow(
              icon: Icons.tune,
              title: t('滤镜与光影'),
              subtitle: t('调色、模糊、方向光，非破坏性'),
              onTap: () {
                Navigator.pop(context);
                onEffects!();
              },
            ),
          if (onLayerFilters != null)
            _ActionRow(
              icon: Icons.auto_fix_high,
              title: t('图层滤镜'),
              subtitle: t('动感模糊、锐化、马赛克、色散、色彩曲线'),
              onTap: () {
                Navigator.pop(context);
                onLayerFilters!();
              },
            ),
          _ActionRow(
            icon: Icons.water_drop_outlined,
            title: t('液化'),
            subtitle: t('局部推挤、旋转、膨胀，作用于当前图层'),
            onTap: () {
              Navigator.pop(context);
              controller.enterLiquify();
            },
          ),
          _ActionRow(
            icon: Icons.layers_clear,
            title: t('清空当前图层'),
            subtitle: t('只清这一层，可以撤销'),
            onTap: () {
              controller.clearLayer();
              Navigator.pop(context);
            },
          ),
          _ActionRow(
            icon: Icons.delete_sweep,
            title: t('清空画布'),
            subtitle: t('所有图层和蒙版，不可撤销'),
            danger: true,
            onTap: () => _confirmClear(context),
          ),
        ],
      ),
    );
  }

  Future<void> _confirmClear(BuildContext context) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: Text(t('清空画布？'), style: T.title),
        content: Text(
          t('所有图层的笔迹和蒙版都会被移除，且不能撤销。'),
          style: T.body,
        ),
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

class _ActionRow extends StatelessWidget {
  const _ActionRow({
    required this.icon,
    required this.title,
    required this.subtitle,
    required this.onTap,
    this.danger = false,
  });

  final IconData icon;
  final String title;
  final String subtitle;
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
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(M.rMd),
          ),
          child: Row(
            children: [
              Icon(icon, size: 22, color: tint),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(title, style: T.label.copyWith(color: tint)),
                    Text(subtitle, style: T.micro),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
