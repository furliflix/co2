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
import 'pill_switch.dart';
import 'press_scale.dart';

/// 浮在画布上的笔刷条：当前笔刷与入口。
///
/// 大小/不透明度改由画布左右边缘的滑杆调节（拖动时会在顶部显示读数），这里只留入口，
/// 免得一条参数栏把本来就紧张的画布高度再吃掉一截。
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
          padding: EdgeInsets.fromLTRB(
            showBrushButton ? 6 : 12,
            4,
            4,
            4,
          ),
          decoration: BoxDecoration(
            color: C.raised,
            borderRadius: BorderRadius.circular(M.rLg),
            border: Border.all(color: C.hairline, width: 1),
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              if (showBrushButton)
                PressScale(
                  onTap: onOpenLibrary,
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Container(
                        width: 46,
                        height: 30,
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
                            size: 21,
                            strokes:
                                brush.type == BrushType.watercolor ? 2 : 1,
                          ),
                        ),
                      ),
                      const SizedBox(width: 9),
                      ConstrainedBox(
                        constraints: const BoxConstraints(maxWidth: 150),
                        child: Text(
                          brush.erase ? t('橡皮') : brush.displayName,
                          style: T.label,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                      ),
                      const SizedBox(width: 4),
                    ],
                  ),
                )
              else
                Padding(
                  padding: const EdgeInsets.only(left: 4, right: 8),
                  child: ConstrainedBox(
                    constraints: const BoxConstraints(maxWidth: 150),
                    child: Text(
                      brush.erase ? t('橡皮') : brush.displayName,
                      style: T.label,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ),
                ),
              if (showBrushButton)
                SizedBox(
                  width: 32,
                  height: 34,
                  child: PressScale(
                    onTap: onOpenLibrary,
                    child: Center(
                      child: Tooltip(
                        message: t('笔刷库'),
                        child: Icon(
                          Icons.grid_view,
                          size: 16,
                          color: C.muted,
                        ),
                      ),
                    ),
                  ),
                ),
              SizedBox(
                width: 32,
                height: 34,
                child: PressScale(
                  onTap: onOpenSettings,
                  child: Center(
                    child: Tooltip(
                      message: t('笔刷设置'),
                      child: Icon(Icons.tune, size: 16, color: C.muted),
                    ),
                  ),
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
          border: Border.all(color: C.hairline, width: 1),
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
            if (!controller.fillMode.isGradient) ...[
              _ParameterRow(
                label: t('容差'),
                value: '${(controller.fillTolerance * 100).round()}%',
                child: Co2Slider(
                  value: controller.fillTolerance,
                  onChanged: controller.setFillTolerance,
                ),
              ),
              Row(
                children: [
                  Expanded(
                    child: Text(t('缝隙检测'), style: T.caption),
                  ),
                  PillSwitch(
                    value: controller.fillGapDetection,
                    onChanged: controller.setFillGapDetection,
                  ),
                ],
              ),
            ],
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
