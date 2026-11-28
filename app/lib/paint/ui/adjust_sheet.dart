import 'package:co2/ui_kit.dart';
import 'package:co2/i18n/i18n.dart';

import '../../design/co2_colors.dart';
import '../../design/co2_metrics.dart';
import '../../design/co2_type.dart';
import '../engine/paint_controller.dart';
import '../model/adjustments.dart';
import 'co2_chip.dart';
import 'co2_slider.dart';
import 'color_sheet.dart';
import 'pill_switch.dart';
import 'press_scale.dart';
import 'sheet_title_bar.dart';

Future<void> showAdjustSheet(
  BuildContext context,
  PaintController controller,
) {
  return showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    useSafeArea: true,
    builder: (sheetContext) => SizedBox(
      height: MediaQuery.sizeOf(sheetContext).height * 0.64,
      child: _AdjustSheet(controller: controller),
    ),
  );
}

class _AdjustSheet extends StatefulWidget {
  const _AdjustSheet({required this.controller});

  final PaintController controller;

  @override
  State<_AdjustSheet> createState() => _AdjustSheetState();
}

class _AdjustSheetState extends State<_AdjustSheet> {
  AdjustmentKind _kind = AdjustmentKind.levels;
  int _levelChannel = 0;

  List<double> _black = const [0, 0, 0, 0];
  List<double> _white = const [255, 255, 255, 255];
  List<double> _gamma = const [1, 1, 1, 1];

  double _vibrance = 0;

  List<double> _shadows = const [0, 0, 0];
  List<double> _midtones = const [0, 0, 0];
  List<double> _highlights = const [0, 0, 0];
  int _balanceRange = 1;
  bool _preserve = true;

  int _gShadow = 0xFF10131A;
  int _gHigh = 0xFFF6D9A8;

  int _posterize = 6;
  int _threshold = 128;

  List<int>? _histogram;
  bool _applying = false;

  @override
  void initState() {
    super.initState();
    _loadHistogram();
  }

  Future<void> _loadHistogram() async {
    final data = await widget.controller.activeLayerHistogram();
    if (mounted) setState(() => _histogram = data);
  }

  void _autoLevels() {
    final hist = _histogram;
    if (hist == null) return;
    final channel = _levelChannel;
    final values = <int>[];
    if (channel == 0) {
      for (var i = 0; i < 256; i++) {
        values.add(hist[i] + hist[256 + i] + hist[512 + i]);
      }
    } else {
      values.addAll(hist.sublist(channel * 256, channel * 256 + 256));
    }
    final total = values.fold<int>(0, (sum, value) => sum + value);
    if (total == 0) return;

    var low = 0;
    var count = 0;
    while (low < 255 && count < total * 0.005) {
      count += values[low];
      low++;
    }
    var high = 255;
    count = 0;
    while (high > 0 && count < total * 0.005) {
      count += values[high];
      high--;
    }
    if (high - low < 8) return;
    setState(() {
      _black = [..._black]..[channel] = low.toDouble();
      _white = [..._white]..[channel] = high.toDouble();
    });
  }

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
      await widget.controller.applyAdjustment(AdjustmentParams(
        kind: _kind,
        levelsChannel: _levelChannel,
        black: _black,
        white: _white,
        gamma: _gamma,
        vibrance: _vibrance,
        shadows: _shadows,
        midtones: _midtones,
        highlights: _highlights,
        preserveLuminosity: _preserve,
        gradientShadow: _gShadow,
        gradientHighlight: _gHigh,
        posterize: _posterize,
        threshold: _threshold,
      ));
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
          content: Text(t('调整失败：{error}', {'error': '$error'}), style: T.body),
        ),
      );
    }
  }

  Future<void> _pickGradient({required bool shadow}) async {
    final initial = Color(shadow ? _gShadow : _gHigh);
    final picked = await showColorSheet(
      context,
      initial: initial,
      onChanged: (color) => setState(() {
        if (shadow) {
          _gShadow = color.toARGB32();
        } else {
          _gHigh = color.toARGB32();
        }
      }),
    );
    if (picked != null) {
      setState(() {
        if (shadow) {
          _gShadow = picked.toARGB32();
        } else {
          _gHigh = picked.toARGB32();
        }
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Padding(
            padding: const EdgeInsets.only(top: 10),
            child: SheetTitleBar(title: t('图像调整')),
          ),
          const SizedBox(height: M.xs),
          Wrap(
            spacing: 6,
            runSpacing: 6,
            children: [
              for (final kind in AdjustmentKind.values)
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
          Expanded(
            child: SingleChildScrollView(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  switch (_kind) {
                    AdjustmentKind.levels => _levels(),
                    AdjustmentKind.vibrance => _sliderRow(
                        t('自然饱和度'),
                        '${(_vibrance * 100).round()}',
                        _vibrance,
                        -1,
                        1,
                        (v) => setState(() => _vibrance = v),
                      ),
                    AdjustmentKind.colorBalance => _colorBalance(),
                    AdjustmentKind.gradientMap => _gradientMap(),
                    AdjustmentKind.posterize => _sliderRow(
                        t('色调分离'),
                        '$_posterize',
                        _posterize.toDouble(),
                        2,
                        32,
                        (v) => setState(() => _posterize = v.round()),
                      ),
                    AdjustmentKind.threshold => _sliderRow(
                        t('阈值'),
                        '$_threshold',
                        _threshold.toDouble(),
                        0,
                        255,
                        (v) => setState(() => _threshold = v.round()),
                      ),
                  },
                ],
              ),
            ),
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

  Widget _levels() {
    final channel = _levelChannel;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          children: [
            for (var i = 0; i < 4; i++) ...[
              if (i > 0) const SizedBox(width: 4),
              Co2Chip(
                label: [t('RGB'), t('红'), t('绿'), t('蓝')][i],
                active: channel == i,
                onTap: () => setState(() => _levelChannel = i),
              ),
            ],
            const Spacer(),
            PressScale(
              onTap: _histogram == null ? null : _autoLevels,
              child: Container(
                height: 30,
                padding: const EdgeInsets.symmetric(horizontal: 12),
                alignment: Alignment.center,
                decoration: BoxDecoration(
                  color: C.field,
                  borderRadius: BorderRadius.circular(M.rMd),
                ),
                child: Text(
                  t('自动'),
                  style: T.caption.copyWith(color: C.ink),
                ),
              ),
            ),
          ],
        ),
        const SizedBox(height: M.xs),
        _HistogramBars(data: _histogram, channel: channel),
        _sliderRow(
          t('黑场'),
          '${_black[channel].round()}',
          _black[channel],
          0,
          (_white[channel] - 1).clamp(1.0, 254.0),
          (v) => setState(() {
            _black = [..._black]..[channel] = v;
          }),
        ),
        _sliderRow(
          t('白场'),
          '${_white[channel].round()}',
          _white[channel],
          (_black[channel] + 1).clamp(1.0, 255.0),
          255,
          (v) => setState(() {
            _white = [..._white]..[channel] = v;
          }),
        ),
        _sliderRow(
          t('中间调'),
          _gamma[channel].toStringAsFixed(2),
          _gamma[channel],
          0.1,
          3,
          (v) => setState(() {
            _gamma = [..._gamma]..[channel] = v;
          }),
        ),
      ],
    );
  }

  Widget _colorBalance() {
    final values = switch (_balanceRange) {
      0 => _shadows,
      1 => _midtones,
      _ => _highlights,
    };
    void update(int index, double value) {
      final next = [...values]..[index] = value;
      setState(() {
        switch (_balanceRange) {
          case 0:
            _shadows = next;
          case 1:
            _midtones = next;
          default:
            _highlights = next;
        }
      });
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Wrap(
          spacing: 6,
          children: [
            for (final (index, label) in [
              (0, t('阴影')),
              (1, t('中间调')),
              (2, t('高光')),
            ])
              Co2Chip(
                label: label,
                active: _balanceRange == index,
                onTap: () => setState(() => _balanceRange = index),
              ),
          ],
        ),
        const SizedBox(height: M.xs),
        _sliderRow(
          t('青 — 红'),
          '${(values[0] * 100).round()}',
          values[0],
          -1,
          1,
          (v) => update(0, v),
        ),
        _sliderRow(
          t('洋红 — 绿'),
          '${(values[1] * 100).round()}',
          values[1],
          -1,
          1,
          (v) => update(1, v),
        ),
        _sliderRow(
          t('黄 — 蓝'),
          '${(values[2] * 100).round()}',
          values[2],
          -1,
          1,
          (v) => update(2, v),
        ),
        Row(
          children: [
            Expanded(child: Text(t('保护亮度'), style: T.caption)),
            PillSwitch(
              value: _preserve,
              onChanged: (v) => setState(() => _preserve = v),
            ),
          ],
        ),
      ],
    );
  }

  Widget _gradientMap() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const SizedBox(height: 4),
        Row(
          children: [
            _swatch(Color(_gShadow), () => _pickGradient(shadow: true)),
            const SizedBox(width: 10),
            Expanded(
              child: Container(
                height: 26,
                decoration: BoxDecoration(
                  gradient: LinearGradient(
                    colors: [Color(_gShadow), Color(_gHigh)],
                  ),
                  borderRadius: BorderRadius.circular(M.rXs),
                  border: Border.all(color: C.hairlineSoft, width: 1),
                ),
              ),
            ),
            const SizedBox(width: 10),
            _swatch(Color(_gHigh), () => _pickGradient(shadow: false)),
          ],
        ),
        const SizedBox(height: M.sm),
        Wrap(
          spacing: 6,
          runSpacing: 6,
          children: [
            for (final preset in const [
              (0xFF000000, 0xFFFFFFFF, '黑白'),
              (0xFF0B2A3A, 0xFFFFB066, '青橙'),
              (0xFF3A1C4A, 0xFFFFD27A, '紫金'),
              (0xFF101820, 0xFFE4572E, '墨红'),
            ])
              Co2Chip(
                label: t(preset.$3),
                active: _gShadow == preset.$1 && _gHigh == preset.$2,
                onTap: () => setState(() {
                  _gShadow = preset.$1;
                  _gHigh = preset.$2;
                }),
              ),
          ],
        ),
      ],
    );
  }

  Widget _swatch(Color color, VoidCallback onTap) {
    return PressScale(
      onTap: onTap,
      child: Container(
        width: 36,
        height: 36,
        decoration: BoxDecoration(
          color: color,
          borderRadius: BorderRadius.circular(M.rSm),
          border: Border.all(color: C.hairline, width: 1),
        ),
      ),
    );
  }

  Widget _sliderRow(
    String label,
    String value,
    double current,
    double min,
    double max,
    ValueChanged<double> onChanged,
  ) {
    return Row(
      children: [
        SizedBox(width: 72, child: Text(label, style: T.caption)),
        Expanded(
          child: Co2Slider(
            value: current,
            min: min,
            max: max,
            onChanged: onChanged,
          ),
        ),
        SizedBox(
          width: 48,
          child: Text(value, style: T.value, textAlign: TextAlign.right),
        ),
      ],
    );
  }
}

class _HistogramBars extends StatelessWidget {
  const _HistogramBars({required this.data, required this.channel});

  final List<int>? data;
  final int channel;

  @override
  Widget build(BuildContext context) {
    return Container(
      height: 56,
      margin: const EdgeInsets.only(bottom: 6),
      decoration: BoxDecoration(
        color: C.field,
        borderRadius: BorderRadius.circular(M.rSm),
        border: Border.all(color: C.hairlineSoft, width: 1),
      ),
      child: data == null
          ? Center(
              child: Text(t('读取中…'), style: T.micro),
            )
          : CustomPaint(
              painter: _HistogramPainter(
                values: _values(),
                color: C.accent,
              ),
              size: Size.infinite,
            ),
    );
  }

  List<int> _values() {
    final hist = data!;
    if (channel != 0) {
      return hist.sublist(channel * 256, channel * 256 + 256);
    }
    return [
      for (var i = 0; i < 256; i++) hist[i] + hist[256 + i] + hist[512 + i],
    ];
  }
}

class _HistogramPainter extends CustomPainter {
  const _HistogramPainter({required this.values, required this.color});

  final List<int> values;
  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    var max = 0;
    for (final value in values) {
      if (value > max) max = value;
    }
    if (max <= 0) return;
    final paint = Paint()..color = color.withValues(alpha: 0.55);
    final step = size.width / 256;
    for (var i = 0; i < 256; i++) {
      final height = size.height * values[i] / max;
      if (height <= 0) continue;
      canvas.drawRect(
        Rect.fromLTWH(
          i * step,
          size.height - height,
          step + 0.5,
          height,
        ),
        paint,
      );
    }
  }

  @override
  bool shouldRepaint(_HistogramPainter oldDelegate) =>
      oldDelegate.values != values ||
      oldDelegate.color != color;
}
