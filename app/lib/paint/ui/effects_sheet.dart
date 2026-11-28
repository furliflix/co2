import 'dart:convert';
import 'dart:math' as math;

import 'package:co2/ui_kit.dart';
import 'package:file_picker/file_picker.dart';
import 'package:co2/i18n/i18n.dart';

import '../../design/co2_colors.dart';
import '../../design/co2_metrics.dart';
import '../../design/co2_type.dart';
import '../engine/paint_controller.dart';
import '../model/document_effects.dart';
import '../model/gltf_light.dart';
import 'co2_chip.dart';
import 'color_sheet.dart';
import 'pill_switch.dart';
import 'co2_slider.dart';
import 'press_scale.dart';

Future<void> showEffectsSheet(BuildContext context, PaintController controller) {
  return showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    useSafeArea: true,
    builder: (sheetContext) => SizedBox(
      height: MediaQuery.sizeOf(sheetContext).height * 0.58,
      child: _EffectsSheet(controller: controller),
    ),
  );
}

typedef _LightPreset = ({
  String name,
  double angle,
  double intensity,
  int bands,
  double relief,
  double shadow,
  double ambient,
  double rim,
  Color color,
});

class _EffectsSheet extends StatefulWidget {
  const _EffectsSheet({required this.controller});

  final PaintController controller;

  @override
  State<_EffectsSheet> createState() => _EffectsSheetState();
}

class _EffectsSheetState extends State<_EffectsSheet> {
  bool _advanced = false;

  PaintController get controller => widget.controller;

  static final List<_LightPreset> _lightPresets = [
    (
      name: t('柔光'),
      angle: 135,
      intensity: 0.35,
      bands: 0,
      relief: 0.5,
      shadow: 0.3,
      ambient: 0.78,
      rim: 0.2,
      color: const Color(0xFFCFE3FF),
    ),
    (
      name: t('漫画'),
      angle: 135,
      intensity: 0.55,
      bands: 3,
      relief: 0.7,
      shadow: 0.45,
      ambient: 0.6,
      rim: 0.5,
      color: const Color(0xFFFFF4D8),
    ),
    (
      name: t('日落'),
      angle: 160,
      intensity: 0.5,
      bands: 2,
      relief: 0.6,
      shadow: 0.4,
      ambient: 0.7,
      rim: 0.6,
      color: const Color(0xFFFFB27A),
    ),
    (
      name: t('冷夜'),
      angle: 110,
      intensity: 0.45,
      bands: 2,
      relief: 0.5,
      shadow: 0.5,
      ambient: 0.55,
      rim: 0.5,
      color: const Color(0xFF9FC4FF),
    ),
  ];

  static final List<({String name, DocumentEffects effects})> _presets = [
    (name: t('原图'), effects: DocumentEffects.none),
    (name: t('黑白'), effects: DocumentEffects(saturation: -1)),
    (
      name: t('暖调'),
      effects: DocumentEffects(
        hue: -10,
        saturation: 0.12,
        brightness: 0.04,
        temperature: 0.6,
        lightOn: true,
        lightIntensity: 0.3,
      ),
    ),
    (
      name: t('冷调'),
      effects: DocumentEffects(
        hue: 12,
        saturation: 0.1,
        lightOn: true,
        lightIntensity: 0.3,
        temperature: -0.6,
      ),
    ),
    (
      name: t('高反差'),
      effects: DocumentEffects(contrast: 0.35, saturation: 0.1),
    ),
  ];

  bool _isLightPreset(DocumentEffects e, _LightPreset preset) =>
      e.lightOn &&
      (e.lightAngle - preset.angle).abs() < 0.5 &&
      (e.lightIntensity - preset.intensity).abs() < 0.01 &&
      e.lightBands == preset.bands &&
      (e.relief - preset.relief).abs() < 0.01 &&
      (e.shadowStrength - preset.shadow).abs() < 0.01 &&
      (e.ambient - preset.ambient).abs() < 0.01 &&
      (e.rimStrength - preset.rim).abs() < 0.01 &&
      e.lightColor == preset.color;

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: controller,
      builder: (context, _) {
        final e = controller.effects;
        void update(DocumentEffects next) => controller.setEffects(next);

        return Column(
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 0, 16, 8),
              child: Row(
                children: [
                  Text(t('滤镜与光影'), style: T.title),
                  const Spacer(),
                  PressScale(
                    onTap: () => update(DocumentEffects.none),
                    child: Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 12,
                        vertical: 6,
                      ),
                      decoration: BoxDecoration(
                        color: C.field,
                        borderRadius: BorderRadius.circular(M.rMd),
                      ),
                      child: Text(
                        t('重置'),
                        style: T.caption.copyWith(color: C.ink),
                      ),
                    ),
                  ),
                ],
              ),
            ),
            Expanded(
              child: ListView(
                padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
                children: [
                  Row(
                    children: [
                      _SectionTitle(t('光影')),
                      const Spacer(),
                      PillSwitch(
                        value: e.lightOn,
                        onChanged: (v) => update(e.copyWith(lightOn: v)),
                      ),
                    ],
                  ),
                  Wrap(
                    spacing: 6,
                    runSpacing: 6,
                    children: [
                      for (final preset in _lightPresets)
                        Co2Chip(
                          label: preset.name,
                          active: _isLightPreset(e, preset),
                          onTap: () => update(e.copyWith(
                            lightOn: true,
                            lightAngle: preset.angle,
                            lightIntensity: preset.intensity,
                            lightBands: preset.bands,
                            relief: preset.relief,
                            shadowStrength: preset.shadow,
                            ambient: preset.ambient,
                            rimStrength: preset.rim,
                            lightColor: preset.color,
                          )),
                        ),
                    ],
                  ),
                  if (e.lightOn) ...[
                    const SizedBox(height: M.sm),
                    Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        _LightPad(
                          angle: e.lightAngle,
                          onAngle: (v) => update(
                            e.copyWith(lightOn: true, lightAngle: v),
                          ),
                        ),
                        const SizedBox(width: M.sm),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              _ValueRow(
                                label: t('强度'),
                                value: _percent(e.lightIntensity),
                                child: Co2Slider(
                                  value: e.lightIntensity,
                                  min: 0,
                                  max: 1,
                                  onChanged: (v) => update(
                                    e.copyWith(
                                      lightOn: true,
                                      lightIntensity: v,
                                    ),
                                  ),
                                ),
                              ),
                              const SizedBox(height: 4),
                              Text(
                                '${t('角度')} ${e.lightAngle.round()}°',
                                style: T.caption,
                              ),
                              const SizedBox(height: 8),
                              Row(
                                children: [
                                  Expanded(
                                    child: Text(
                                      t('透视预览'),
                                      style: T.caption,
                                    ),
                                  ),
                                  PillSwitch(
                                    value: controller.tiltPreview,
                                    onChanged: controller.setTiltPreview,
                                  ),
                                ],
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: M.xs),
                    PressScale(
                      onTap: () => setState(() => _advanced = !_advanced),
                      child: Container(
                        height: 38,
                        padding: const EdgeInsets.symmetric(horizontal: 10),
                        decoration: BoxDecoration(
                          color: C.field,
                          borderRadius: BorderRadius.circular(M.rMd),
                        ),
                        child: Row(
                          children: [
                            Icon(Icons.tune, size: 16, color: C.muted),
                            const SizedBox(width: 8),
                            Text(
                              _advanced ? t('收起') : t('更多参数'),
                              style: T.caption.copyWith(color: C.ink),
                            ),
                            const Spacer(),
                            Icon(
                              _advanced
                                  ? Icons.expand_less
                                  : Icons.expand_more,
                              size: 18,
                              color: C.muted,
                            ),
                          ],
                        ),
                      ),
                    ),
                    if (_advanced) ...[
                      const SizedBox(height: M.xs),
                      Wrap(
                        spacing: 6,
                        runSpacing: 6,
                        children: [
                          for (final shape in LightShape.values)
                            Co2Chip(
                              label: shape == LightShape.linear
                                  ? t('线性')
                                  : t('径向'),
                              active: e.lightShape == shape,
                              onTap: () =>
                                  update(e.copyWith(lightShape: shape)),
                            ),
                          const SizedBox(width: 10),
                          for (final blend in LightBlend.values)
                            Co2Chip(
                              label: blend.label,
                              active: e.lightBlend == blend,
                              onTap: () => update(e.copyWith(lightBlend: blend)),
                            ),
                        ],
                      ),
                      const SizedBox(height: M.xs),
                      _ValueRow(
                        label: t('分色阶'),
                        value: e.lightBands == 0 ? t('关') : '${e.lightBands}',
                        child: Co2Slider(
                          value: e.lightBands.toDouble(),
                          min: 0,
                          max: 4,
                          onChanged: (v) =>
                              update(e.copyWith(lightBands: v.round())),
                        ),
                      ),
                      _ValueRow(
                        label: t('色温'),
                        value: _percent(e.temperature),
                        child: Co2Slider(
                          value: e.temperature,
                          min: -1,
                          max: 1,
                          onChanged: (v) => update(e.copyWith(temperature: v)),
                        ),
                      ),
                      _ValueRow(
                        label: t('浮雕'),
                        value: _percent(e.relief),
                        child: Co2Slider(
                          value: e.relief,
                          onChanged: (v) => update(e.copyWith(relief: v)),
                        ),
                      ),
                      _ValueRow(
                        label: t('阴影'),
                        value: _percent(e.shadowStrength),
                        child: Co2Slider(
                          value: e.shadowStrength,
                          onChanged: (v) =>
                              update(e.copyWith(shadowStrength: v)),
                        ),
                      ),
                      _ValueRow(
                        label: t('环境光'),
                        value: _percent(e.ambient),
                        child: Co2Slider(
                          value: e.ambient,
                          onChanged: (v) => update(e.copyWith(ambient: v)),
                        ),
                      ),
                      _ValueRow(
                        label: t('边缘光'),
                        value: _percent(e.rimStrength),
                        child: Co2Slider(
                          value: e.rimStrength,
                          onChanged: (v) =>
                              update(e.copyWith(rimStrength: v)),
                        ),
                      ),
                      Padding(
                        padding: const EdgeInsets.symmetric(vertical: 4),
                        child: Row(
                          children: [
                            Expanded(
                              child: Text(t('灯色'), style: T.caption),
                            ),
                            PressScale(
                              onTap: () => showColorSheet(
                                context,
                                initial:
                                    e.lightColor ?? const Color(0xFFFFE7C2),
                                onChanged: (color) => update(
                                  e.copyWith(lightOn: true, lightColor: color),
                                ),
                              ),
                              child: Container(
                                width: 30,
                                height: 30,
                                decoration: BoxDecoration(
                                  color:
                                      e.lightColor ?? const Color(0xFFFFE7C2),
                                  shape: BoxShape.circle,
                                  border:
                                      Border.all(color: C.hairline, width: 1),
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(height: M.xs),
                      _GltfLightButton(controller: controller),
                    ],
                  ],
                  const SizedBox(height: M.md),
                  Divider(color: C.hairlineSoft, height: M.lg),
                  _SectionTitle(t('滤镜')),
                  Wrap(
                    spacing: 6,
                    runSpacing: 6,
                    children: [
                      for (final preset in _presets)
                        Co2Chip(
                          label: preset.name,
                          active: _matches(e, preset.effects),
                          onTap: () => update(preset.effects),
                        ),
                    ],
                  ),
                  const SizedBox(height: M.xs),
                  _ValueRow(
                    label: t('亮度'),
                    value: _percent(e.brightness),
                    child: Co2Slider(
                      value: e.brightness,
                      min: -1,
                      max: 1,
                      onChanged: (v) => update(e.copyWith(brightness: v)),
                    ),
                  ),
                  _ValueRow(
                    label: t('对比度'),
                    value: _percent(e.contrast),
                    child: Co2Slider(
                      value: e.contrast,
                      min: -1,
                      max: 1,
                      onChanged: (v) => update(e.copyWith(contrast: v)),
                    ),
                  ),
                  _ValueRow(
                    label: t('饱和度'),
                    value: _percent(e.saturation),
                    child: Co2Slider(
                      value: e.saturation,
                      min: -1,
                      max: 1,
                      onChanged: (v) => update(e.copyWith(saturation: v)),
                    ),
                  ),
                  _ValueRow(
                    label: t('色相'),
                    value: '${e.hue.round()}°',
                    child: Co2Slider(
                      value: e.hue,
                      min: -180,
                      max: 180,
                      onChanged: (v) => update(e.copyWith(hue: v)),
                    ),
                  ),
                  _ValueRow(
                    label: t('模糊'),
                    value: '${e.blur.round()} px',
                    child: Co2Slider(
                      value: e.blur,
                      min: 0,
                      max: 24,
                      onChanged: (v) => update(e.copyWith(blur: v)),
                    ),
                  ),
                  _ValueRow(
                    label: t('发光'),
                    value: _percent(e.glow),
                    child: Co2Slider(
                      value: e.glow,
                      onChanged: (v) => update(e.copyWith(glow: v)),
                    ),
                  ),
                  _ValueRow(
                    label: t('颗粒'),
                    value: _percent(e.grain),
                    child: Co2Slider(
                      value: e.grain,
                      onChanged: (v) => update(e.copyWith(grain: v)),
                    ),
                  ),
                  Row(
                    children: [
                      Expanded(child: Text(t('反转色'), style: T.caption)),
                      PillSwitch(
                        value: e.invert,
                        onChanged: (v) => update(e.copyWith(invert: v)),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ],
        );
      },
    );
  }

  bool _matches(DocumentEffects a, DocumentEffects b) =>
      a.brightness == b.brightness &&
      a.contrast == b.contrast &&
      a.saturation == b.saturation &&
      a.hue == b.hue &&
      a.blur == b.blur &&
      a.lightOn == b.lightOn &&
      a.temperature == b.temperature;

  static String _percent(double value) =>
      '${value >= 0 ? '+' : ''}${(value * 100).round()}%';
}

/// 拖动的光源：圆点方向就是光来的方向，距离不影响强度。
class _LightPad extends StatelessWidget {
  const _LightPad({required this.angle, required this.onAngle});

  final double angle;
  final ValueChanged<double> onAngle;

  static const double _size = 104;

  void _emit(Offset local) {
    final dx = local.dx - _size / 2;
    final dy = local.dy - _size / 2;
    if (dx.abs() + dy.abs() < 2) return;
    var degrees = math.atan2(dx, -dy) * 180 / math.pi;
    if (degrees < 0) degrees += 360;
    onAngle(degrees);
  }

  @override
  Widget build(BuildContext context) {
    final radians = angle * math.pi / 180;
    final radius = _size / 2 - 14;
    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTapDown: (details) => _emit(details.localPosition),
      onPanDown: (details) => _emit(details.localPosition),
      onPanUpdate: (details) => _emit(details.localPosition),
      child: Container(
        width: _size,
        height: _size,
        decoration: BoxDecoration(
          color: C.field,
          borderRadius: BorderRadius.circular(M.rMd),
          border: Border.all(color: C.hairlineSoft, width: 1),
        ),
        child: Stack(
          children: [
            Center(
              child: Container(
                width: _size * 0.58,
                height: _size * 0.58,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  border: Border.all(color: C.hairlineSoft, width: 1),
                ),
              ),
            ),
            Center(
              child: Container(
                width: 1,
                height: _size * 0.66,
                color: C.hairlineSoft,
              ),
            ),
            Center(
              child: Container(
                width: _size * 0.66,
                height: 1,
                color: C.hairlineSoft,
              ),
            ),
            Positioned(
              left: _size / 2 + math.sin(radians) * radius - 11,
              top: _size / 2 - math.cos(radians) * radius - 11,
              child: Container(
                width: 22,
                height: 22,
                decoration: BoxDecoration(
                  color: C.accent,
                  shape: BoxShape.circle,
                  border: Border.all(color: C.paper, width: 2),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _SectionTitle extends StatelessWidget {
  const _SectionTitle(this.text);

  final String text;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 6),
      child: Text(text, style: T.label),
    );
  }
}

class _ValueRow extends StatelessWidget {
  const _ValueRow({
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


class _GltfLightButton extends StatelessWidget {
  const _GltfLightButton({required this.controller});

  final PaintController controller;

  Future<void> _import(BuildContext context) async {
    final messenger = ScaffoldMessenger.of(context);
    try {
      final files = await FilePicker.pickFiles(
        type: FileType.custom,
        allowedExtensions: const ['gltf'],
      );
      if (files.isEmpty) return;
      final bytes = await files.first.readAsBytes();
      final lights = parseGltfLights(utf8.decode(bytes));
      if (lights.isEmpty) {
        messenger.showSnackBar(
          SnackBar(content: Text(t('未找到灯光'), style: T.body)),
        );
        return;
      }
      final light = lights.first;
      controller.setEffects(controller.effects.copyWith(
        lightOn: true,
        lightColor: light.color,
        lightIntensity: (light.intensity / 3).clamp(0.0, 1.0),
        lightAngle: light.angle,
        lightShape: light.isRadial ? LightShape.radial : LightShape.linear,
      ));
      messenger.showSnackBar(
        SnackBar(
          content: Text(
            t('已导入 {n} 个灯光', {'n': '${lights.length}'}),
            style: T.body,
          ),
        ),
      );
    } catch (error) {
      messenger.showSnackBar(
        SnackBar(
          content: Text(t('打开失败：{error}', {'error': '$error'}), style: T.body),
        ),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    return PressScale(
      onTap: () => _import(context),
      child: Container(
        height: 44,
        padding: const EdgeInsets.symmetric(horizontal: 12),
        decoration: BoxDecoration(
          color: C.field,
          borderRadius: BorderRadius.circular(M.rMd),
          border: Border.all(color: C.hairlineSoft, width: 1),
        ),
        child: Row(
          children: [
            Icon(Icons.lightbulb_outline, size: 18, color: C.accent),
            const SizedBox(width: 8),
            Expanded(child: Text(t('导入 glTF 灯光'), style: T.caption)),
            Icon(Icons.chevron_right, size: 18, color: C.muted),
          ],
        ),
      ),
    );
  }
}
