import 'package:co2/ui_kit.dart';
import 'package:co2/i18n/i18n.dart';

import '../../design/co2_colors.dart';
import '../../design/co2_metrics.dart';
import '../../design/co2_type.dart';
import '../engine/paint_controller.dart';
import '../model/layer_filters.dart';
import 'co2_chip.dart';
import 'co2_slider.dart';
import 'press_scale.dart';

Future<void> showLayerFiltersSheet(
  BuildContext context,
  PaintController controller,
) {
  return showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    useSafeArea: true,
    builder: (_) => _LayerFiltersSheet(controller: controller),
  );
}

class _LayerFiltersSheet extends StatefulWidget {
  const _LayerFiltersSheet({required this.controller});

  final PaintController controller;

  @override
  State<_LayerFiltersSheet> createState() => _LayerFiltersSheetState();
}

class _LayerFiltersSheetState extends State<_LayerFiltersSheet> {
  LayerFilterKind _kind = LayerFilterKind.motionBlur;
  double _amount = 0.5;
  double _angle = 45;
  int _block = 12;
  CurvePreset _curve = CurvePreset.sCurve;
  bool _applying = false;

  Future<void> _apply() async {
    if (_applying) return;
    setState(() => _applying = true);
    final messenger = ScaffoldMessenger.of(context);
    Navigator.of(context).pop();
    messenger.showSnackBar(
      SnackBar(
        content: Text(t('应用中…'), style: T.body),
        duration: const Duration(seconds: 20),
      ),
    );
    try {
      await widget.controller.applyLayerFilter(
        kind: _kind,
        amount: _amount,
        angle: _angle,
        block: _block,
        curve: _curve,
      );
      messenger.hideCurrentSnackBar();
      messenger.showSnackBar(
        SnackBar(
          content: Text(t('已应用到当前图层'), style: T.body),
          duration: const Duration(seconds: 2),
        ),
      );
    } catch (error) {
      messenger.hideCurrentSnackBar();
      messenger.showSnackBar(
        SnackBar(
          content: Text(t('滤镜失败：{error}', {'error': '$error'}), style: T.body),
        ),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Padding(
            padding: const EdgeInsets.only(top: 10),
            child: Text(t('图层滤镜'), style: T.title),
          ),
          const SizedBox(height: M.xs),
          Wrap(
            spacing: 6,
            runSpacing: 6,
            children: [
              for (final kind in LayerFilterKind.values)
                Co2Chip(
                  label: kind.label,
                  active: _kind == kind,
                  onTap: () => setState(() => _kind = kind),
                ),
            ],
          ),
          const SizedBox(height: 4),
          Text(_kind.hint, style: T.micro.copyWith(color: C.disabled)),
          const SizedBox(height: M.xs),
          switch (_kind) {
            LayerFilterKind.motionBlur => Column(
                children: [
                  _row(
                    t('角度'),
                    '${_angle.round()}°',
                    Co2Slider(
                      value: _angle,
                      min: 0,
                      max: 180,
                      onChanged: (v) => setState(() => _angle = v),
                    ),
                  ),
                  _row(
                    t('强度'),
                    '${(_amount * 100).round()}%',
                    Co2Slider(
                      value: _amount,
                      onChanged: (v) => setState(() => _amount = v),
                    ),
                  ),
                ],
              ),
            LayerFilterKind.sharpen => _row(
                t('强度'),
                '${(_amount * 100).round()}%',
                Co2Slider(
                  value: _amount,
                  onChanged: (v) => setState(() => _amount = v),
                ),
              ),
            LayerFilterKind.mosaic => _row(
                t('块大小'),
                '$_block px',
                Co2Slider(
                  value: _block.toDouble(),
                  min: 4,
                  max: 48,
                  onChanged: (v) => setState(() => _block = v.round()),
                ),
              ),
            LayerFilterKind.chromatic => _row(
                t('强度'),
                '${(_amount * 100).round()}%',
                Co2Slider(
                  value: _amount,
                  onChanged: (v) => setState(() => _amount = v),
                ),
              ),
            LayerFilterKind.curves => Padding(
                padding: const EdgeInsets.symmetric(vertical: 6),
                child: Wrap(
                  spacing: 6,
                  children: [
                    for (final preset in CurvePreset.values)
                      Co2Chip(
                        label: preset.label,
                        active: _curve == preset,
                        onTap: () => setState(() => _curve = preset),
                      ),
                  ],
                ),
              ),
          },
          const SizedBox(height: M.xs),
          Text(
            t('作用于当前图层，可撤销；应用后该图层会栅格化。'),
            style: T.micro.copyWith(color: C.disabled),
          ),
          const SizedBox(height: M.sm),
          PressScale(
            onTap: _applying ? null : _apply,
            child: Container(
              height: 48,
              alignment: Alignment.center,
              decoration: BoxDecoration(
                color: C.accent,
                borderRadius: BorderRadius.circular(M.rPill),
              ),
              child: Text(
                t('应用'),
                style: T.label.copyWith(color: const Color(0xFFFFFFFF)),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _row(String label, String value, Widget slider) {
    return Row(
      children: [
        SizedBox(width: 56, child: Text(label, style: T.caption)),
        Expanded(child: slider),
        SizedBox(
          width: 52,
          child: Text(value, style: T.value, textAlign: TextAlign.right),
        ),
      ],
    );
  }
}
