import 'package:co2/ui_kit.dart';
import 'package:co2/i18n/i18n.dart';

import '../../design/co2_colors.dart';
import '../../design/co2_metrics.dart';
import '../../design/co2_type.dart';
import '../engine/paint_controller.dart';
import '../model/brush_settings.dart';
import 'co2_slider.dart';
import 'press_scale.dart';
import 'sheet_title_bar.dart';

Future<void> showBrushSettingsSheet(
  BuildContext context,
  PaintController controller,
) {
  return showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    useSafeArea: true,
    builder: (_) => _BrushSettingsSheet(controller: controller),
  );
}

class _BrushSettingsSheet extends StatelessWidget {
  const _BrushSettingsSheet({required this.controller});

  final PaintController controller;

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: controller,
      builder: (context, _) {
        final brush = controller.brush;
        final s = brush.settings;
        void update(BrushSettings next) => controller.setSettings(next);

        return Padding(
          padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
          child: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                SheetTitleBar(
                  title: t('笔刷设置'),
                  trailing: Text(
                    brush.erase ? t('橡皮') : brush.displayName,
                    style: T.caption,
                  ),
                ),

                const SizedBox(height: M.xs),
                _Row(
                  label: t('大小'),
                  value: brush.size < 2
                      ? brush.size.toStringAsFixed(1)
                      : '${brush.size.round()}',
                  child: Co2Slider(
                    value: brush.size.clamp(0.2, 400),
                    min: 0.2,
                    max: 400,
                    onChanged: controller.setSize,
                  ),
                ),
                _Row(
                  label: t('不透明度'),
                  value: '${(brush.opacity * 100).round()}%',
                  child: Co2Slider(
                    value: brush.opacity,
                    min: 0.02,
                    max: 1,
                    onChanged: controller.setOpacity,
                  ),
                ),
                _Row(
                  label: t('间距'),
                  value: '${s.spacing.toStringAsFixed(2)}×',
                  child: Co2Slider(
                    value: s.spacing,
                    min: 0.5,
                    max: 2.5,
                    onChanged: (v) => update(s.copyWith(spacing: v)),
                  ),
                ),
                _Row(
                  label: t('硬度'),
                  value: '${(s.hardness * 100).round()}%',
                  child: Co2Slider(
                    value: s.hardness,
                    onChanged: (v) => update(s.copyWith(hardness: v)),
                  ),
                ),
                _Row(
                  label: t('流量'),
                  value: '${(s.flow * 100).round()}%',
                  child: Co2Slider(
                    value: s.flow,
                    min: 0.15,
                    max: 1,
                    onChanged: (v) => update(s.copyWith(flow: v)),
                  ),
                ),
                _Row(
                  label: t('压感透明度'),
                  value: '${(s.pressureOpacity * 100).round()}%',
                  child: Co2Slider(
                    value: s.pressureOpacity,
                    max: 1,
                    onChanged: (v) => update(s.copyWith(pressureOpacity: v)),
                  ),
                ),
                _Row(
                  label: t('收笔'),
                  value: '${(s.taper * 100).round()}%',
                  child: Co2Slider(
                    value: s.taper,
                    onChanged: (v) => update(s.copyWith(taper: v)),
                  ),
                ),
                const SizedBox(height: M.xs),
                Text(
                  t('压感透明度让轻按更透、重按更实；流量只对叠加型笔尖有效；收笔是起笔/收尾的变细强度。'),
                  style: T.caption,
                ),
                const SizedBox(height: M.sm),
                PressScale(
                  onTap: () => controller.setSettings(
                    BrushSettings.defaultsFor(brush.type),
                  ),
                  child: Container(
                    height: 40,
                    alignment: Alignment.center,
                    decoration: BoxDecoration(
                      borderRadius: BorderRadius.circular(M.rMd),
                      border: Border.all(color: C.hairline, width: 1),
                    ),
                    child: Text(
                      t('恢复 {brush} 的默认手感', {'brush': brush.displayName}),
                      style: T.caption,
                    ),
                  ),
                ),
              ],
            ),
          ),
        );
      },
    );
  }
}

class _Row extends StatelessWidget {
  const _Row({required this.label, required this.value, required this.child});

  final String label;
  final String value;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        SizedBox(width: 52, child: Text(label, style: T.caption)),
        Expanded(child: child),
        SizedBox(
          width: 52,
          child: Text(value, style: T.value, textAlign: TextAlign.right),
        ),
      ],
    );
  }
}
