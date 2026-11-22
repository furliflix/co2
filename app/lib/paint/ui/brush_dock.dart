import 'package:co2/ui_kit.dart';
import 'package:co2/i18n/i18n.dart';

import '../../design/co2_colors.dart';
import '../../design/co2_metrics.dart';
import '../../design/co2_type.dart';
import '../engine/paint_controller.dart';
import '../model/brush.dart';
import '../model/fill_mode.dart';
import 'brush_preview.dart';
import 'co2_chip.dart';
import 'co2_slider.dart';
import 'press_scale.dart';

/// 浮在画布上的笔刷参数条：当前笔刷、大小、不透明度。
///
/// 笔刷本身放在笔刷库里选——笔刷会一直增加（尤其导入 .abr 之后），
/// 横向胶囊条撑不住，也没法给出笔迹预览。
class BrushDock extends StatelessWidget {
  const BrushDock({
    super.key,
    required this.controller,
    required this.onOpenLibrary,
    required this.onOpenSettings,
    this.showBrushButton = true,
  });

  final PaintController controller;
  final VoidCallback onOpenLibrary;
  final VoidCallback onOpenSettings;

  /// 橡皮没有笔尖可选，隐藏笔刷库入口。
  final bool showBrushButton;

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: controller,
      builder: (context, _) {
        final brush = controller.brush;
        return Container(
          padding: const EdgeInsets.fromLTRB(12, 6, 12, 6),
          decoration: BoxDecoration(
            color: C.raised,
            borderRadius: BorderRadius.circular(M.rLg),
            boxShadow: M.floatShadow,
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              if (showBrushButton) ...[
                PressScale(
                  onTap: onOpenLibrary,
                  child: SizedBox(
                    height: 36,
                    child: Row(
                      children: [
                        Container(
                          width: 48,
                          height: 28,
                          decoration: BoxDecoration(
                            color: C.paper,
                            borderRadius: BorderRadius.circular(M.rXs),
                            border: Border.all(
                              color: C.hairlineSoft,
                              width: 1,
                            ),
                          ),
                          child: Center(
                            child: BrushPreview(
                              brush: brush,
                              size: 20,
                              strokes:
                                  brush.type == BrushType.watercolor ? 2 : 1,
                            ),
                          ),
                        ),
                        const SizedBox(width: 10),
                        Expanded(
                          child: Text(
                            brush.displayName,
                            style: T.label,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                          ),
                        ),
                        SizedBox(
                          width: 36,
                          height: 36,
                          child: PressScale(
                            onTap: onOpenSettings,
                            child: Center(
                              child: Icon(Icons.tune, size: 16, color: C.muted),
                            ),
                          ),
                        ),
                        SizedBox(
                          width: 36,
                          height: 36,
                          child: PressScale(
                            onTap: onOpenLibrary,
                            child: Center(
                              child:
                                  Icon(Icons.grid_view, size: 16, color: C.muted),
                            ),
                          ),
                        ),
                        const SizedBox(width: 2),
                      ],
                    ),
                  ),
                ),
                const SizedBox(height: 2),
              ],
              _ParameterRow(
                label: t('大小'),
                value: '${brush.size.round()} px',
                child: Co2Slider(
                  value: brush.size,
                  min: 1,
                  max: 200,
                  onChanged: controller.setSize,
                ),
              ),
              _ParameterRow(
                label: t('不透明度'),
                value: '${(brush.opacity * 100).round()}%',
                child: Co2Slider(
                  value: brush.opacity,
                  min: 0.02,
                  max: 1,
                  onChanged: controller.setOpacity,
                ),
              ),
            ],
          ),
        );
      },
    );
  }
}

/// 油漆桶的参数条：只有容差。
class FillDock extends StatelessWidget {
  const FillDock({super.key, required this.controller});

  final PaintController controller;

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: controller,
      builder: (context, _) => Container(
        padding: const EdgeInsets.fromLTRB(14, 4, 14, 4),
        decoration: BoxDecoration(
          color: C.raised,
          borderRadius: BorderRadius.circular(M.rLg),
          boxShadow: M.floatShadow,
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Wrap(
              spacing: 6,
              runSpacing: 6,
              children: [
                for (final mode in FillMode.values)
                  Co2Chip(
                    label: mode.label,
                    active: controller.fillMode == mode,
                    onTap: () => controller.setFillMode(mode),
                  ),
              ],
            ),
            if (!controller.fillMode.isGradient)
              _ParameterRow(
                label: t('容差'),
                value: '${(controller.fillTolerance * 100).round()}%',
                child: Co2Slider(
                  value: controller.fillTolerance,
                  onChanged: controller.setFillTolerance,
                ),
              ),
          ],
        ),
      ),
    );
  }
}

class _ParameterRow extends StatelessWidget {
  const _ParameterRow({
    required this.label,
    required this.value,
    required this.child,
  });

  final String label;
  final String value;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        SizedBox(
          width: 56,
          child: Text(label, style: T.caption),
        ),
        Expanded(child: child),
        SizedBox(
          width: 52,
          child: Text(
            value,
            style: T.value,
            textAlign: TextAlign.right,
          ),
        ),
      ],
    );
  }
}
