import 'package:material_ui/material_ui.dart';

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

  static const List<(SymmetryMode, String)> _symmetryModes = [
    (SymmetryMode.none, '关'),
    (SymmetryMode.vertical, '左右'),
    (SymmetryMode.horizontal, '上下'),
    (SymmetryMode.quad, '四向'),
    (SymmetryMode.radial, '径向'),
  ];

  static const List<(PerspectiveMode, String)> _perspectiveModes = [
    (PerspectiveMode.none, '关'),
    (PerspectiveMode.onePoint, '一点'),
    (PerspectiveMode.twoPoint, '两点'),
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
              const Text('辅助', style: T.title),
              const SizedBox(height: M.sm),
              const Text('对称', style: T.label),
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
                      child: Text('份数', style: T.caption),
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
              const Text('透视', style: T.label),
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
                '透视吸附把每一笔约束成朝向最近消失点的直线；辅助线只显示，不参与导出。',
                style: T.caption.copyWith(color: C.muted),
              ),
            ],
          ),
        );
      },
    );
  }
}
