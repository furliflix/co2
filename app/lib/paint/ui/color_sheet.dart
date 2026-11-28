import 'dart:math' as math;

import 'package:co2/ui_kit.dart';
import 'package:co2/i18n/i18n.dart';

import '../../design/co2_colors.dart';
import '../../design/co2_metrics.dart';
import '../../design/co2_type.dart';
import '../color_memory.dart';
import '../model/cmyk.dart';
import '../model/color_input.dart';
import '../model/pantone.dart';
import 'co2_slider.dart';
import 'press_scale.dart';
import 'sheet_title_bar.dart';

/// 基本色：中性色 + 常用色相，不放装饰性配色。
const List<Color> _basic = [
  Color(0xFF1D1D1F),
  Color(0xFF6E6E73),
  Color(0xFFAEAEB2),
  Color(0xFFFFFFFF),
  Color(0xFFFF453A),
  Color(0xFFFF9F0A),
  Color(0xFFFFD60A),
  Color(0xFF30D158),
  Color(0xFF64D2FF),
  Color(0xFF0A84FF),
  Color(0xFF5E5CE6),
  Color(0xFFBF5AF2),
  Color(0xFFFF375F),
  Color(0xFFAC8E68),
];

/// 肤色：由浅到深，覆盖常见的绘画底色。
const List<Color> _skin = [
  Color(0xFFFDE7D8),
  Color(0xFFF5D0B5),
  Color(0xFFEBC1A2),
  Color(0xFFE0AC85),
  Color(0xFFD19466),
  Color(0xFFB97C50),
  Color(0xFF9A6239),
  Color(0xFF77492B),
  Color(0xFF5A3721),
];

Future<Color?> showColorSheet(
  BuildContext context, {
  required Color initial,
  required ValueChanged<Color> onChanged,
}) {
  return showModalBottomSheet<Color>(
    context: context,
    isScrollControlled: true,
    useSafeArea: true,
    builder: (_) => _ColorSheet(initial: initial, onChanged: onChanged),
  );
}

class _ColorSheet extends StatefulWidget {
  const _ColorSheet({required this.initial, required this.onChanged});

  final Color initial;
  final ValueChanged<Color> onChanged;

  @override
  State<_ColorSheet> createState() => _ColorSheetState();
}

class _ColorSheetState extends State<_ColorSheet> {
  late HSVColor _hsv = HSVColor.fromColor(widget.initial);
  late Cmyk _cmyk = Cmyk.fromColor(widget.initial);
  final TextEditingController _input = TextEditingController();
  String? _error;
  bool _pantoneOpen = false;

  @override
  void initState() {
    super.initState();
    _input.text = _hex(widget.initial);
  }

  @override
  void dispose() {
    _input.dispose();
    super.dispose();
  }

  void _apply(HSVColor value) {
    final color = value.toColor();
    setState(() {
      _hsv = value;
      _cmyk = Cmyk.fromColor(color);
      _error = null;
      _input.text = _hex(color);
    });
    widget.onChanged(color);
  }

  /// CMYK 是一对多的映射：拖动滑块时保留用户输入的值，不每帧从 RGB 反推。
  void _applyCmyk(int index, double value) {
    final cmyk = _cmyk.copyWithChannel(index, value);
    final color = cmyk.toColor();
    setState(() {
      _cmyk = cmyk;
      _hsv = HSVColor.fromColor(color);
      _error = null;
      _input.text = _hex(color);
    });
    widget.onChanged(color);
  }

  void _submitInput(String raw) {
    final parsed = parseColorInput(raw);
    if (parsed == null) {
      setState(() => _error = t(
            '认不出「{input}」，试试 #RRGGBB 或 185C',
            {'input': raw.trim()},
          ));
      return;
    }
    _apply(HSVColor.fromColor(parsed));
  }

  String _hex(Color color) {
    final value = color.toARGB32() & 0xFFFFFF;
    return '#${value.toRadixString(16).padLeft(6, '0').toUpperCase()}';
  }

  @override
  Widget build(BuildContext context) {
    final color = _hsv.toColor();
    final maxHeight = MediaQuery.of(context).size.height * 0.92;
    return ConstrainedBox(
      constraints: BoxConstraints(maxHeight: maxHeight),
      child: Padding(
        padding: const EdgeInsets.fromLTRB(16, 0, 16, 12),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Padding(
              padding: const EdgeInsets.only(top: 10),
              child: SheetTitleBar(title: t('颜色')),
            ),
            const SizedBox(height: M.xs),
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Expanded(
                  child: _InputField(
                    controller: _input,
                    error: _error,
                    onSubmit: _submitInput,
                  ),
                ),
                const SizedBox(width: 10),
                Container(
                  width: 42,
                  height: 42,
                  decoration: BoxDecoration(
                    color: color,
                    borderRadius: BorderRadius.circular(M.rMd),
                    border: Border.all(color: C.hairline, width: 1),
                  ),
                ),
              ],
            ),
            const SizedBox(height: M.sm),
            Flexible(
              child: ListView(
                padding: const EdgeInsets.only(bottom: M.sm),
                children: [
                  SizedBox(
                    height: 236,
                    child: _ColorWheel(hsv: _hsv, onChanged: _apply),
                  ),
                  ValueListenableBuilder<List<Color>>(
                    valueListenable: ColorMemory.recent,
                    builder: (context, recent, _) {
                      if (recent.isEmpty) return const SizedBox.shrink();
                      return _PaletteSection(
                        label: t('记忆色'),
                        colors: recent,
                        current: color,
                        onTap: (c) => _apply(HSVColor.fromColor(c)),
                      );
                    },
                  ),
                  _PaletteSection(
                    label: t('基本色'),
                    colors: _basic,
                    current: color,
                    onTap: (c) => _apply(HSVColor.fromColor(c)),
                  ),
                  _PaletteSection(
                    label: t('肤色'),
                    colors: _skin,
                    current: color,
                    onTap: (c) => _apply(HSVColor.fromColor(c)),
                  ),
                  const SizedBox(height: M.xs),
                  Text('CMYK', style: T.micro.copyWith(color: C.disabled)),
                  const SizedBox(height: 2),
                  for (var i = 0; i < 4; i++)
                    _ChannelRow(
                      label: const ['C', 'M', 'Y', 'K'][i],
                      value: switch (i) {
                        0 => _cmyk.c,
                        1 => _cmyk.m,
                        2 => _cmyk.y,
                        _ => _cmyk.k,
                      },
                      onChanged: (v) => _applyCmyk(i, v),
                    ),
                  const SizedBox(height: M.sm),
                  _PantoneBox(
                    open: _pantoneOpen,
                    current: color,
                    onToggle: () =>
                        setState(() => _pantoneOpen = !_pantoneOpen),
                    onPick: (c) => _apply(HSVColor.fromColor(c)),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 8),
            PressScale(
              onTap: () => Navigator.pop(context, color),
              child: Container(
                height: 48,
                alignment: Alignment.center,
                decoration: BoxDecoration(
                  color: C.accent,
                  borderRadius: BorderRadius.circular(M.rPill),
                ),
                child: Text(
                  t('完成'),
                  style: T.label.copyWith(color: const Color(0xFFFFFFFF)),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }


}

/// 潘通色卡收进一个可展开的盒子，不占整行横向滚动。
class _PantoneBox extends StatelessWidget {
  const _PantoneBox({
    required this.open,
    required this.current,
    required this.onToggle,
    required this.onPick,
  });

  final bool open;
  final Color current;
  final VoidCallback onToggle;
  final ValueChanged<Color> onPick;

  String? get _currentCode {
    final value = current.toARGB32() & 0xFFFFFF;
    for (final entry in Pantone.all) {
      if (entry.value == value) return Pantone.displayCode(entry);
    }
    return null;
  }

  @override
  Widget build(BuildContext context) {
    final code = _currentCode;
    return Container(
      clipBehavior: Clip.antiAlias,
      decoration: BoxDecoration(
        color: C.field,
        borderRadius: BorderRadius.circular(M.rMd),
        border: Border.all(color: C.hairlineSoft, width: 1),
      ),
      child: Column(
        children: [
          PressScale(
            onTap: onToggle,
            child: Padding(
              padding: const EdgeInsets.fromLTRB(12, 10, 10, 10),
              child: Row(
                children: [
                  Text(
                    t('潘通（sRGB 近似）'),
                    style: T.caption.copyWith(color: C.ink),
                  ),
                  const SizedBox(width: 8),
                  if (code != null)
                    Text(code, style: T.micro.copyWith(color: C.accent)),
                  const Spacer(),
                  Icon(
                    open ? Icons.expand_less : Icons.expand_more,
                    size: 18,
                    color: C.muted,
                  ),
                ],
              ),
            ),
          ),
          if (open) ...[
            Container(height: 1, color: C.hairlineSoft),
            Padding(
              padding: const EdgeInsets.all(10),
              child: Wrap(
                spacing: 6,
                runSpacing: 6,
                children: [
                  for (final entry in Pantone.all)
                    _PantoneChip(
                      entry: entry,
                      active: entry.value == (current.toARGB32() & 0xFFFFFF),
                      onTap: () => onPick(entry.color),
                    ),
                ],
              ),
            ),
          ],
        ],
      ),
    );
  }
}

class _PantoneChip extends StatelessWidget {
  const _PantoneChip({
    required this.entry,
    required this.active,
    required this.onTap,
  });

  final PantoneColor entry;
  final bool active;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return PressScale(
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 6),
        decoration: BoxDecoration(
          color: active ? C.accent.withValues(alpha: 0.12) : C.panel,
          borderRadius: BorderRadius.circular(M.rSm),
          border: Border.all(
            color: active ? C.accent : C.hairlineSoft,
            width: 1,
          ),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              width: 12,
              height: 12,
              decoration: BoxDecoration(
                color: entry.color,
                shape: BoxShape.circle,
                border: Border.all(color: C.hairline, width: 1),
              ),
            ),
            const SizedBox(width: 5),
            Text(
              Pantone.displayCode(entry),
              style: T.micro.copyWith(color: active ? C.accent : C.muted),
            ),
          ],
        ),
      ),
    );
  }
}

class _PaletteSection extends StatelessWidget {
  const _PaletteSection({
    required this.label,
    required this.colors,
    required this.current,
    required this.onTap,
  });

  final String label;
  final List<Color> colors;
  final Color current;
  final ValueChanged<Color> onTap;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const SizedBox(height: M.xs),
        Text(label, style: T.micro.copyWith(color: C.disabled)),
        const SizedBox(height: 4),
        SizedBox(
          height: 34,
          child: ListView.separated(
            scrollDirection: Axis.horizontal,
            itemCount: colors.length,
            separatorBuilder: (_, _) => const SizedBox(width: M.xs),
            itemBuilder: (context, index) {
              final preset = colors[index];
              final selected =
                  preset.toARGB32() == current.toARGB32();
              return GestureDetector(
                onTap: () => onTap(preset),
                child: Container(
                  width: 32,
                  height: 32,
                  decoration: BoxDecoration(
                    color: preset,
                    shape: BoxShape.circle,
                    border: Border.all(
                      color: selected ? C.accent : C.hairline,
                      width: selected ? 2 : 1,
                    ),
                  ),
                ),
              );
            },
          ),
        ),
      ],
    );
  }
}

class _ChannelRow extends StatelessWidget {
  const _ChannelRow({
    required this.label,
    required this.value,
    required this.onChanged,
  });

  final String label;
  final double value;
  final ValueChanged<double> onChanged;

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        SizedBox(width: 16, child: Text(label, style: T.caption)),
        Expanded(
          child: Co2Slider(
            value: value,
            height: 30,
            onChanged: onChanged,
          ),
        ),
        SizedBox(
          width: 42,
          child: Text(
            '${(value * 100).round()}',
            style: T.value,
            textAlign: TextAlign.right,
          ),
        ),
      ],
    );
  }
}

class _InputField extends StatelessWidget {
  const _InputField({
    required this.controller,
    required this.error,
    required this.onSubmit,
  });

  final TextEditingController controller;
  final String? error;
  final ValueChanged<String> onSubmit;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        SizedBox(
          height: 42,
          child: TextField(
            controller: controller,
            onSubmitted: onSubmit,
            textInputAction: TextInputAction.done,
            style: T.value,
            cursorColor: C.accent,
            decoration: InputDecoration(
              isDense: true,
              filled: true,
              fillColor: C.field,
              hintText: t('#RRGGBB 或潘通色号，如 185C'),
              hintStyle: T.caption,
              contentPadding:
                  const EdgeInsets.symmetric(horizontal: 12, vertical: 12),
              border: OutlineInputBorder(
                borderRadius: BorderRadius.circular(M.rMd),
                borderSide: BorderSide.none,
              ),
            ),
          ),
        ),
        if (error != null) ...[
          const SizedBox(height: 4),
          Text(
            error!,
            style: T.micro.copyWith(color: C.danger),
          ),
        ],
      ],
    );
  }
}

/// 色相环 + 内嵌的饱和度/明度方块。
class _ColorWheel extends StatelessWidget {
  const _ColorWheel({required this.hsv, required this.onChanged});

  final HSVColor hsv;
  final ValueChanged<HSVColor> onChanged;

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) {
        final size = math.min(constraints.maxWidth, constraints.maxHeight);
        if (size <= 0) return const SizedBox.shrink();
        final center = Offset(size / 2, size / 2);
        final outer = size / 2 - 2;
        const ringWidth = 22.0;
        final ringRadius = outer - ringWidth / 2;
        final square = size * 0.54;

        void handleHue(Offset position) {
          final dx = position.dx - center.dx;
          final dy = position.dy - center.dy;
          if (dx == 0 && dy == 0) return;
          var angle = math.atan2(dy, dx) * 180 / math.pi;
          if (angle < 0) angle += 360;
          onChanged(hsv.withHue(angle));
        }

        return Center(
          child: SizedBox(
            width: size,
            height: size,
            child: GestureDetector(
              behavior: HitTestBehavior.opaque,
              onTapDown: (d) => handleHue(d.localPosition),
              onPanDown: (d) => handleHue(d.localPosition),
              onPanUpdate: (d) => handleHue(d.localPosition),
              child: Stack(
                alignment: Alignment.center,
                children: [
                  CustomPaint(
                    size: Size(size, size),
                    painter: _HueRingPainter(
                      hue: hsv.hue,
                      center: center,
                      radius: ringRadius,
                      width: ringWidth,
                    ),
                  ),
                  SizedBox(
                    width: square,
                    height: square,
                    child: _SaturationValueField(
                      hsv: hsv,
                      onChanged: onChanged,
                    ),
                  ),
                ],
              ),
            ),
          ),
        );
      },
    );
  }
}

class _HueRingPainter extends CustomPainter {
  const _HueRingPainter({
    required this.hue,
    required this.center,
    required this.radius,
    required this.width,
  });

  final double hue;
  final Offset center;
  final double radius;
  final double width;

  @override
  void paint(Canvas canvas, Size size) {
    final rect = Rect.fromCircle(center: center, radius: radius);
    final shader = SweepGradient(
      colors: [
        for (var i = 0; i <= 12; i++)
          HSVColor.fromAHSV(1, i * 30.0 % 360, 1, 1).toColor(),
      ],
    ).createShader(rect);
    canvas.drawCircle(
      center,
      radius,
      Paint()
        ..shader = shader
        ..style = PaintingStyle.stroke
        ..strokeWidth = width,
    );

    final angle = hue / 180 * math.pi;
    final marker = center +
        Offset(math.cos(angle), math.sin(angle)) * radius;
    canvas.drawCircle(
      marker,
      width / 2 + 1,
      Paint()
        ..color = const Color(0xFFFFFFFF)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2,
    );
    canvas.drawCircle(
      marker,
      width / 2 - 6,
      Paint()..color = HSVColor.fromAHSV(1, hue, 1, 1).toColor(),
    );
  }

  @override
  bool shouldRepaint(_HueRingPainter old) =>
      old.hue != hue ||
      old.center != center ||
      old.radius != radius ||
      old.width != width;
}

class _SaturationValueField extends StatelessWidget {
  const _SaturationValueField({required this.hsv, required this.onChanged});

  final HSVColor hsv;
  final ValueChanged<HSVColor> onChanged;

  static const double _marker = 18;

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) {
        final width = constraints.maxWidth;
        final height = constraints.maxHeight;
        if (width <= 0 || height <= 0) return const SizedBox.shrink();

        void handle(Offset position) {
          final saturation = (position.dx / width).clamp(0.0, 1.0);
          final value = 1 - (position.dy / height).clamp(0.0, 1.0);
          onChanged(hsv.withSaturation(saturation).withValue(value));
        }

        final markerX = (hsv.saturation * width).clamp(0.0, width);
        final markerY = ((1 - hsv.value) * height).clamp(0.0, height);

        return GestureDetector(
          behavior: HitTestBehavior.opaque,
          onTapDown: (d) => handle(d.localPosition),
          onPanDown: (d) => handle(d.localPosition),
          onPanUpdate: (d) => handle(d.localPosition),
          child: ClipRRect(
            borderRadius: BorderRadius.circular(M.rMd),
            child: Stack(
              children: [
                Positioned.fill(
                  child: ColoredBox(
                    color: HSVColor.fromAHSV(1, hsv.hue, 1, 1).toColor(),
                  ),
                ),
                // 这里的渐变是功能性的（色彩空间本身），不是装饰。
                Positioned.fill(
                  child: DecoratedBox(
                    decoration: BoxDecoration(
                      gradient: LinearGradient(
                        begin: Alignment.centerLeft,
                        end: Alignment.centerRight,
                        colors: [
                          const Color(0xFFFFFFFF),
                          const Color(0xFFFFFFFF).withValues(alpha: 0),
                        ],
                      ),
                    ),
                  ),
                ),
                Positioned.fill(
                  child: DecoratedBox(
                    decoration: BoxDecoration(
                      gradient: LinearGradient(
                        begin: Alignment.topCenter,
                        end: Alignment.bottomCenter,
                        colors: [
                          const Color(0xFF000000).withValues(alpha: 0),
                          const Color(0xFF000000),
                        ],
                      ),
                    ),
                  ),
                ),
                Positioned(
                  left: markerX - _marker / 2,
                  top: markerY - _marker / 2,
                  child: Container(
                    width: _marker,
                    height: _marker,
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      border: Border.all(
                        color: const Color(0xFFFFFFFF),
                        width: 2,
                      ),
                      boxShadow: const [
                        BoxShadow(color: Color(0x59000000), blurRadius: 6),
                      ],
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
