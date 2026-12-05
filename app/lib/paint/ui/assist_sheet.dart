import 'package:co2/ui_kit.dart';
import 'package:co2/i18n/i18n.dart';

import '../../design/co2_colors.dart';
import '../../design/co2_metrics.dart';
import '../../design/co2_type.dart';
import '../../design/layout_prefs.dart';
import '../engine/canvas_viewport.dart';
import '../engine/paint_controller.dart';
import '../model/perspective.dart';
import '../model/symmetry.dart';
import 'co2_chip.dart';
import 'co2_slider.dart';
import 'press_scale.dart';
import 'sheet_title_bar.dart';

/// 「工具」面板：低频但常用的绘制/变换/辅助功能都收在这里。
Future<void> showToolSheet(
  BuildContext context,
  PaintController controller, {
  VoidCallback? onSelection,
  VoidCallback? onLiquify,
  VoidCallback? onSmudge,
  VoidCallback? onText,
  VoidCallback? onTransform,
  VoidCallback? onEffects,
  VoidCallback? onAdjust,
  VoidCallback? onLayerFilters,
  CanvasViewport? viewport,
}) {
  return showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    useSafeArea: true,
    builder: (_) => _ToolSheet(
      controller: controller,
      onSelection: onSelection,
      onLiquify: onLiquify,
      onSmudge: onSmudge,
      onText: onText,
      onTransform: onTransform,
      onEffects: onEffects,
      onAdjust: onAdjust,
      onLayerFilters: onLayerFilters,
      viewport: viewport,
    ),
  );
}

class _ToolSheet extends StatelessWidget {
  const _ToolSheet({
    required this.controller,
    this.onSelection,
    this.onLiquify,
    this.onSmudge,
    this.onText,
    this.onTransform,
    this.onEffects,
    this.onAdjust,
    this.onLayerFilters,
    this.viewport,
  });

  final PaintController controller;
  final VoidCallback? onSelection;
  final VoidCallback? onLiquify;
  final VoidCallback? onSmudge;
  final VoidCallback? onText;
  final VoidCallback? onTransform;
  final VoidCallback? onEffects;
  final VoidCallback? onAdjust;
  final VoidCallback? onLayerFilters;
  final CanvasViewport? viewport;

  static final List<(SymmetryMode, String)> _symmetryModes = [
    (SymmetryMode.none, t('关')),
    (SymmetryMode.vertical, t('左右')),
    (SymmetryMode.horizontal, t('上下')),
    (SymmetryMode.quad, t('四向')),
    (SymmetryMode.radial, t('径向')),
  ];

  static final List<(PerspectiveMode, String)> _perspectiveModes = [
    (PerspectiveMode.none, t('关')),
    (PerspectiveMode.onePoint, t('一点')),
    (PerspectiveMode.twoPoint, t('两点')),
  ];

  void _run(BuildContext context, VoidCallback? action) {
    if (action == null) return;
    Navigator.pop(context);
    action();
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: Listenable.merge([
        controller,
        LayoutPrefs.quickTools,
        LayoutPrefs.gridMode,
      ]),
      builder: (context, _) {
        final symmetry = controller.symmetry;
        final perspective = controller.perspective;
        return Padding(
          padding: const EdgeInsets.fromLTRB(16, 0, 16, 20),
          child: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                SheetTitleBar(title: t('工具')),
                const SizedBox(height: M.sm),
                Text(t('快捷栏'), style: T.micro.copyWith(color: C.disabled)),
                const SizedBox(height: M.xs),
                Wrap(
                  spacing: 6,
                  runSpacing: 6,
                  children: [
                    for (final (id, label) in [
                      ('fill', t('填充')),
                      ('select', t('选区')),
                      ('text', t('文字')),
                      ('smudge', t('涂抹')),
                      ('liquify', t('液化')),
                    ])
                      Co2Chip(
                        label: label,
                        active: LayoutPrefs.quickTools.value.contains(id),
                        onTap: () => LayoutPrefs.toggleQuickTool(id),
                      ),
                  ],
                ),
                const SizedBox(height: M.md),
                Text(t('绘制'), style: T.micro.copyWith(color: C.disabled)),
                const SizedBox(height: M.xs),
                if (onText != null)
                  _ToolAction(
                    icon: Icons.text_fields,
                    title: t('文字'),
                    hint: t('字号、描边、投影与旋转'),
                    onTap: () => _run(context, onText),
                  ),
                if (onSmudge != null)
                  _ToolAction(
                    icon: Icons.water_drop_outlined,
                    title: t('涂抹'),
                    hint: t('把已有颜色顺着笔迹拖开'),
                    onTap: () => _run(context, onSmudge),
                  ),
                if (onLiquify != null)
                  _ToolAction(
                    icon: Icons.blur_on,
                    title: t('液化'),
                    hint: t('推挤、旋转、膨胀、收缩、扭曲'),
                    onTap: () => _run(context, onLiquify),
                  ),
                if (onTransform != null ||
                    onEffects != null ||
                    onAdjust != null ||
                    onLayerFilters != null) ...[
                  const SizedBox(height: M.md),
                  Text(t('编辑'), style: T.micro.copyWith(color: C.disabled)),
                  const SizedBox(height: M.xs),
                  if (onTransform != null)
                    _ToolAction(
                      icon: Icons.open_with,
                      title: t('自由变换'),
                      hint: t('移动、缩放、旋转当前图层'),
                      onTap: () => _run(context, onTransform),
                    ),
                  if (onEffects != null)
                    _ToolAction(
                      icon: Icons.tune,
                      title: t('滤镜与光影'),
                      onTap: () => _run(context, onEffects),
                    ),
                  if (onAdjust != null)
                    _ToolAction(
                      icon: Icons.gradient,
                      title: t('图像调整'),
                      onTap: () => _run(context, onAdjust),
                    ),
                  if (onLayerFilters != null)
                    _ToolAction(
                      icon: Icons.auto_fix_high,
                      title: t('图层滤镜'),
                      onTap: () => _run(context, onLayerFilters),
                    ),
                ],
                const SizedBox(height: M.md),
                Text(t('对称'), style: T.label),
                const SizedBox(height: M.xs),
                Wrap(
                  spacing: 6,
                  runSpacing: 6,
                  children: [
                    for (final (mode, label) in _symmetryModes)
                      Co2Chip(
                        label: label,
                        active: symmetry.mode == mode,
                        onTap: () => controller.setSymmetry(
                          symmetry.copyWith(mode: mode),
                        ),
                      ),
                  ],
                ),
                if (symmetry.mode == SymmetryMode.radial) ...[
                  const SizedBox(height: M.xs),
                  Row(
                    children: [
                      SizedBox(
                        width: 56,
                        child: Text(t('份数'), style: T.caption),
                      ),
                      Expanded(
                        child: Co2Slider(
                          value: symmetry.segments.toDouble(),
                          min: 2,
                          max: 12,
                          onChanged: (value) => controller.setSymmetry(
                            symmetry.copyWith(segments: value.round()),
                          ),
                        ),
                      ),
                      SizedBox(
                        width: 40,
                        child: Text(
                          '${symmetry.segments}',
                          style: T.value,
                          textAlign: TextAlign.right,
                        ),
                      ),
                    ],
                  ),
                ],
                const SizedBox(height: M.md),
                Text(t('透视'), style: T.label),
                const SizedBox(height: M.xs),
                Wrap(
                  spacing: 6,
                  runSpacing: 6,
                  children: [
                    for (final (mode, label) in _perspectiveModes)
                      Co2Chip(
                        label: label,
                        active: perspective.mode == mode,
                        onTap: () => controller.setPerspective(
                          perspective.copyWith(mode: mode),
                        ),
                      ),
                  ],
                ),
                const SizedBox(height: M.md),
                Text(t('通道'), style: T.label),
                const SizedBox(height: M.xs),
                Wrap(
                  spacing: 6,
                  runSpacing: 6,
                  children: [
                    for (final (view, label) in [
                      (ChannelView.all, t('RGB')),
                      (ChannelView.red, 'R'),
                      (ChannelView.green, 'G'),
                      (ChannelView.blue, 'B'),
                      (ChannelView.alpha, 'A'),
                    ])
                      Co2Chip(
                        label: label,
                        active: controller.channelView == view,
                        onTap: () => controller.setChannelView(view),
                      ),
                  ],
                ),
                if (viewport != null) ...[
                  const SizedBox(height: M.md),
                  Text(t('视图'), style: T.label),
                  const SizedBox(height: M.xs),
                  Wrap(
                    spacing: 6,
                    runSpacing: 6,
                    children: [
                      Co2Chip(
                        label: t('水平翻转'),
                        active: viewport!.flipX,
                        onTap: viewport!.toggleFlipX,
                      ),
                      Co2Chip(
                        label: t('垂直翻转'),
                        active: viewport!.flipY,
                        onTap: viewport!.toggleFlipY,
                      ),
                      Co2Chip(
                        label: t('网格'),
                        active: LayoutPrefs.gridMode.value == GridMode.square,
                        onTap: LayoutPrefs.toggleGrid,
                      ),
                      Co2Chip(
                        label: t('等距'),
                        active:
                            LayoutPrefs.gridMode.value == GridMode.isometric,
                        onTap: LayoutPrefs.toggleIsoGrid,
                      ),
                    ],
                  ),
                ],
                if (onSelection != null) ...[
                  const SizedBox(height: M.lg),
                  Text(t('选区'), style: T.micro.copyWith(color: C.disabled)),
                  const SizedBox(height: M.xs),
                  PressScale(
                    onTap: () => _run(context, onSelection),
                    child: Container(
                      height: 48,
                      padding: const EdgeInsets.symmetric(horizontal: 12),
                      decoration: BoxDecoration(
                        color: C.field,
                        borderRadius: BorderRadius.circular(M.rMd),
                        border: Border.all(color: C.hairlineSoft, width: 1),
                      ),
                      child: Row(
                        children: [
                          Icon(Icons.crop_free, size: 20, color: C.accent),
                          const SizedBox(width: 10),
                          Expanded(child: Text(t('手绘选区'), style: T.label)),
                          Icon(Icons.chevron_right, size: 18, color: C.muted),
                        ],
                      ),
                    ),
                  ),
                ],
              ],
            ),
          ),
        );
      },
    );
  }
}

class _ToolAction extends StatelessWidget {
  const _ToolAction({
    required this.icon,
    required this.title,
    this.hint,
    required this.onTap,
  });

  final IconData icon;
  final String title;
  final String? hint;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return PressScale(
      onTap: onTap,
      child: Container(
        height: 52,
        margin: const EdgeInsets.only(bottom: 6),
        padding: const EdgeInsets.symmetric(horizontal: 12),
        decoration: BoxDecoration(
          color: C.field,
          borderRadius: BorderRadius.circular(M.rMd),
          border: Border.all(color: C.hairlineSoft, width: 1),
        ),
        child: Row(
          children: [
            Icon(icon, size: 20, color: C.accent),
            const SizedBox(width: 10),
            Expanded(
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(title, style: T.label),
                  if (hint != null)
                    Text(
                      hint!,
                      style: T.caption,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                ],
              ),
            ),
            Icon(Icons.chevron_right, size: 18, color: C.muted),
          ],
        ),
      ),
    );
  }
}
