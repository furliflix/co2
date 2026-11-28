import 'package:co2/ui_kit.dart';
import 'package:co2/i18n/i18n.dart';

import '../../design/co2_colors.dart';
import '../../design/co2_metrics.dart';
import '../../design/co2_type.dart';
import '../engine/paint_controller.dart';
import '../model/perspective.dart';
import '../model/symmetry.dart';
import 'co2_chip.dart';
import 'co2_slider.dart';
import 'press_scale.dart';
import 'sheet_title_bar.dart';

Future<void> showAssistSheet(
  BuildContext context,
  PaintController controller, {
  VoidCallback? onSelection,
}) {
  return showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    useSafeArea: true,
    builder: (_) =>
        _AssistSheet(controller: controller, onSelection: onSelection),
  );
}

class _AssistSheet extends StatelessWidget {
  const _AssistSheet({required this.controller, this.onSelection});

  final PaintController controller;
  final VoidCallback? onSelection;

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

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: controller,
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
                SheetTitleBar(title: t('辅助')),
                const SizedBox(height: M.sm),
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
                if (onSelection != null) ...[
                  const SizedBox(height: M.lg),
                  Text(t('选区'), style: T.micro.copyWith(color: C.disabled)),
                  const SizedBox(height: M.xs),
                  PressScale(
                    onTap: () {
                      Navigator.pop(context);
                      onSelection!();
                    },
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
