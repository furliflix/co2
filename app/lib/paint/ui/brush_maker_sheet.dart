import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:co2/ui_kit.dart';
import 'package:co2/i18n/i18n.dart';

import '../../design/co2_colors.dart';
import '../../design/co2_metrics.dart';
import '../../design/co2_type.dart';
import '../brush_store.dart';
import '../engine/paint_controller.dart';
import '../model/brush.dart';
import '../model/brush_settings.dart';
import '../model/custom_brush.dart';
import 'brush_preview.dart';
import 'co2_slider.dart';
import 'press_scale.dart';
import 'sheet_title_bar.dart';

Future<CustomBrush?> showBrushMakerSheet(
  BuildContext context, {
  required PaintController controller,
  required ui.Image tip,
}) {
  return showModalBottomSheet<CustomBrush>(
    context: context,
    isScrollControlled: true,
    useSafeArea: true,
    builder: (sheetContext) => SizedBox(
      height: MediaQuery.sizeOf(sheetContext).height * 0.72,
      child: _BrushMakerSheet(controller: controller, tip: tip),
    ),
  );
}

class _BrushMakerSheet extends StatefulWidget {
  const _BrushMakerSheet({required this.controller, required this.tip});

  final PaintController controller;
  final ui.Image tip;

  @override
  State<_BrushMakerSheet> createState() => _BrushMakerSheetState();
}

class _BrushMakerSheetState extends State<_BrushMakerSheet> {
  late final TextEditingController _name = TextEditingController(
    text: t('我的笔刷'),
  );
  late final String _id = 'brush-${DateTime.now().microsecondsSinceEpoch}';
  late double _size = widget.controller.brush.size;
  late BrushSettings _settings = widget.controller.brush.settings.copyWith(
    pressureOpacity: widget.controller.brush.settings.pressureOpacity,
  );
  bool _saving = false;

  @override
  void dispose() {
    _name.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    if (_saving) return;
    final name = _name.text.trim();
    if (name.isEmpty) return;
    setState(() => _saving = true);
    try {
      final custom = CustomBrush(
        id: _id,
        name: name,
        type: BrushType.custom,
        settings: _settings,
        size: _size,
        opacity: widget.controller.brush.opacity,
        tip: BrushTip(
          id: 'tip-$_id',
          name: name,
          image: widget.tip,
          sourceSize: math.max(
            widget.tip.width.toDouble(),
            widget.tip.height.toDouble(),
          ),
          spacing: 0.12,
        ),
      );
      final saved = await BrushStore.save(custom);
      if (!mounted) return;
      Navigator.of(context).pop(saved);
    } catch (error) {
      if (!mounted) return;
      setState(() => _saving = false);
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(t('保存笔刷失败：{error}', {'error': '$error'}), style: T.body),
        ),
      );
    }
  }

  Brush get _previewBrush => Brush(
        type: BrushType.custom,
        size: _size,
        color: C.inkDefault,
        settings: _settings,
        tip: BrushTip(
          id: 'tip-$_id',
          name: _name.text,
          image: widget.tip,
          sourceSize: math.max(
            widget.tip.width.toDouble(),
            widget.tip.height.toDouble(),
          ),
          spacing: 0.12,
        ),
      );

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          SheetTitleBar(title: t('制作笔刷')),
          Expanded(
            child: SingleChildScrollView(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Container(
                        width: 108,
                        height: 108,
                        padding: const EdgeInsets.all(8),
                        decoration: BoxDecoration(
                          color: C.paper,
                          borderRadius: BorderRadius.circular(M.rMd),
                          border: Border.all(color: C.hairlineSoft, width: 1),
                        ),
                        child: RawImage(image: widget.tip, fit: BoxFit.contain),
                      ),
                      const SizedBox(width: M.sm),
                      Expanded(
                        child: TextField(
                          controller: _name,
                          style: T.body,
                          onChanged: (_) => setState(() {}),
                          decoration: InputDecoration(
                            labelText: t('笔刷名称'),
                            labelStyle: T.caption,
                            isDense: true,
                            filled: true,
                            fillColor: C.field,
                            border: OutlineInputBorder(
                              borderRadius: BorderRadius.circular(M.rMd),
                              borderSide: BorderSide.none,
                            ),
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: M.sm),
                  Container(
                    height: 88,
                    padding: const EdgeInsets.symmetric(horizontal: 12),
                    decoration: BoxDecoration(
                      color: C.paper,
                      borderRadius: BorderRadius.circular(M.rMd),
                      border: Border.all(color: C.hairlineSoft, width: 1),
                    ),
                    child: Center(
                      child: BrushPreview(
                        brush: _previewBrush,
                        size: 62,
                      ),
                    ),
                  ),
                  const SizedBox(height: M.sm),
                  _row(
                    t('大小'),
                    '${_size.round()} px',
                    Co2Slider(
                      value: _size,
                      min: 1,
                      max: 300,
                      onChanged: (v) => setState(() => _size = v),
                    ),
                  ),
                  _row(
                    t('间距'),
                    _settings.spacing.toStringAsFixed(2),
                    Co2Slider(
                      value: _settings.spacing,
                      min: 0.3,
                      max: 2.5,
                      onChanged: (v) => setState(
                        () => _settings = _settings.copyWith(spacing: v),
                      ),
                    ),
                  ),
                  _row(
                    t('硬度'),
                    '${(_settings.hardness * 100).round()}%',
                    Co2Slider(
                      value: _settings.hardness,
                      onChanged: (v) => setState(
                        () => _settings = _settings.copyWith(hardness: v),
                      ),
                    ),
                  ),
                  _row(
                    t('流量'),
                    '${(_settings.flow * 100).round()}%',
                    Co2Slider(
                      value: _settings.flow,
                      min: 0.15,
                      max: 1,
                      onChanged: (v) => setState(
                        () => _settings = _settings.copyWith(flow: v),
                      ),
                    ),
                  ),
                  _row(
                    t('压感透明度'),
                    '${(_settings.pressureOpacity * 100).round()}%',
                    Co2Slider(
                      value: _settings.pressureOpacity,
                      onChanged: (v) => setState(
                        () => _settings =
                            _settings.copyWith(pressureOpacity: v),
                      ),
                    ),
                  ),
                  _row(
                    t('收笔'),
                    '${(_settings.taper * 100).round()}%',
                    Co2Slider(
                      value: _settings.taper,
                      onChanged: (v) => setState(
                        () => _settings = _settings.copyWith(taper: v),
                      ),
                    ),
                  ),
                  _row(
                    t('高度'),
                    '${(_settings.height * 100).round()}%',
                    Co2Slider(
                      value: _settings.height,
                      onChanged: (v) => setState(
                        () => _settings = _settings.copyWith(height: v),
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: M.sm),
          PressScale(
            onTap: _saving ? null : _save,
            child: Container(
              height: 48,
              alignment: Alignment.center,
              decoration: BoxDecoration(
                color: C.accent,
                borderRadius: BorderRadius.circular(M.rPill),
              ),
              child: Text(
                _saving ? t('保存中…') : t('保存笔刷'),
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
        SizedBox(width: 72, child: Text(label, style: T.caption)),
        Expanded(child: slider),
        SizedBox(
          width: 52,
          child: Text(value, style: T.value, textAlign: TextAlign.right),
        ),
      ],
    );
  }
}
