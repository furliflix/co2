import 'package:co2/i18n/i18n.dart';
import 'package:co2/ui_kit.dart';

import '../../design/co2_colors.dart';
import '../../design/co2_metrics.dart';
import '../../design/co2_type.dart';
import '../engine/paint_controller.dart';
import '../model/layer_style.dart';
import 'co2_chip.dart';
import 'co2_slider.dart';
import 'sheet_title_bar.dart';

Future<void> showLayerStyleSheet(
  BuildContext context,
  PaintController controller,
  String layerId,
) {
  return showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    useSafeArea: true,
    builder: (_) => _LayerStyleSheet(controller: controller, layerId: layerId),
  );
}

class _LayerStyleSheet extends StatelessWidget {
  const _LayerStyleSheet({required this.controller, required this.layerId});

  final PaintController controller;
  final String layerId;

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: controller,
      builder: (context, _) {
        final layer = controller.layerById(layerId);
        final style = layer?.style ?? const LayerStyle();
        void update(LayerStyle next) =>
            controller.setLayerStyle(layerId, next);

        return Padding(
          padding: const EdgeInsets.fromLTRB(16, 0, 16, 20),
          child: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                SheetTitleBar(title: t('图层样式')),
                const SizedBox(height: M.sm),
                _Effect(
                  label: t('描边'),
                  enabled: style.stroke,
                  onToggle: () =>
                      update(style.copyWith(stroke: !style.stroke)),
                  slider: style.stroke
                      ? _row(
                          t('宽度'),
                          '${style.strokeWidth.round()}',
                          style.strokeWidth,
                          0,
                          40,
                          (v) => update(style.copyWith(strokeWidth: v)),
                        )
                      : null,
                ),
                _Effect(
                  label: t('投影'),
                  enabled: style.shadow,
                  onToggle: () =>
                      update(style.copyWith(shadow: !style.shadow)),
                  slider: style.shadow
                      ? _row(
                          t('模糊'),
                          '${style.shadowBlur.round()}',
                          style.shadowBlur,
                          0,
                          48,
                          (v) => update(style.copyWith(shadowBlur: v)),
                        )
                      : null,
                ),
                _Effect(
                  label: t('发光'),
                  enabled: style.glow,
                  onToggle: () => update(style.copyWith(glow: !style.glow)),
                  slider: style.glow
                      ? _row(
                          t('扩散'),
                          '${style.glowBlur.round()}',
                          style.glowBlur,
                          2,
                          60,
                          (v) => update(style.copyWith(glowBlur: v)),
                        )
                      : null,
                ),
                const SizedBox(height: M.sm),
                Text(
                  t('样式画在图层内容外圈，随图层蒙版和剪贴蒙版一起裁切。'),
                  style: T.caption.copyWith(color: C.disabled),
                ),
              ],
            ),
          ),
        );
      },
    );
  }

  Widget _row(
    String label,
    String value,
    double current,
    double min,
    double max,
    ValueChanged<double> onChanged,
  ) {
    return Row(
      children: [
        SizedBox(width: 52, child: Text(label, style: T.caption)),
        Expanded(
          child: Co2Slider(
            value: current,
            min: min,
            max: max,
            height: 32,
            onChanged: onChanged,
          ),
        ),
        SizedBox(
          width: 44,
          child: Text(value, style: T.value, textAlign: TextAlign.right),
        ),
      ],
    );
  }
}

class _Effect extends StatelessWidget {
  const _Effect({
    required this.label,
    required this.enabled,
    required this.onToggle,
    this.slider,
  });

  final String label;
  final bool enabled;
  final VoidCallback onToggle;
  final Widget? slider;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          children: [
            Expanded(child: Text(label, style: T.label)),
            Co2Chip(
              label: enabled ? t('开') : t('关'),
              active: enabled,
              onTap: onToggle,
            ),
          ],
        ),
        if (slider != null) ...[
          const SizedBox(height: 4),
          slider!,
        ],
        const SizedBox(height: M.sm),
      ],
    );
  }
}
