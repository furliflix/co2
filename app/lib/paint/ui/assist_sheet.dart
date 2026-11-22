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

Future<void> showAssistSheet(BuildContext context, PaintController controller) {
  return showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    useSafeArea: true,
    builder: (_) => _AssistSheet(controller: controller),
  );
}

class _AssistSheet extends StatelessWidget {
  const _AssistSheet({required this.controller});

  final PaintController controller;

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
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(t('辅助'), style: T.title),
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
                      onTap: () =>
                          controller.setSymmetry(symmetry.copyWith(mode: mode)),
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
                      onTap: () => controller
                          .setPerspective(perspective.copyWith(mode: mode)),
                    ),
                ],
              ),
              const SizedBox(height: M.md),
              Text(
                t('透视吸附把每一笔约束成朝向最近消失点的直线；辅助线只显示，不参与导出。'),
                style: T.caption.copyWith(color: C.muted),
              ),
            ],
          ),
        );
      },
    );
  }
}
