import 'package:co2/ui_kit.dart';
import 'package:co2/i18n/i18n.dart';

import '../../design/co2_colors.dart';
import '../../design/co2_metrics.dart';
import '../../design/co2_type.dart';
import '../model/color_input.dart';
import '../model/pantone.dart';
import 'press_scale.dart';

/// 快捷色板。中性色 + 常用色相，不放装饰性配色。
const List<Color> _presets = [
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

/// 打开取色面板。滑动时实时回调 [onChanged]，关闭时返回最终颜色。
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
  final TextEditingController _input = TextEditingController();
  String? _error;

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
    setState(() {
      _hsv = value;
      _error = null;
      _input.text = _hex(value.toColor());
    });
    widget.onChanged(value.toColor());
  }

  void _submitInput(String raw) {
    final parsed = parseColorInput(raw);
    if (parsed == null) {
      setState(() => _error = t('认不出「{input}」，试试 #RRGGBB 或 185C', {'input': raw.trim()}));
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
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(t('颜色'), style: T.title),
          const SizedBox(height: M.xs),
          _InputField(
            controller: _input,
            error: _error,
            onSubmit: _submitInput,
          ),
          const SizedBox(height: M.sm),
          SizedBox(
            height: 150,
            child: _SaturationValueField(hsv: _hsv, onChanged: _apply),
          ),
          const SizedBox(height: M.sm),
          _HueField(hsv: _hsv, onChanged: (hue) => _apply(_hsv.withHue(hue))),
          const SizedBox(height: M.sm),
          SizedBox(
            height: 32,
            child: ListView.separated(
              scrollDirection: Axis.horizontal,
              itemCount: _presets.length,
              separatorBuilder: (_, _) => const SizedBox(width: M.xs),
              itemBuilder: (context, index) {
                final preset = _presets[index];
                final selected = preset.toARGB32() == color.toARGB32();
                return GestureDetector(
                  onTap: () => _apply(HSVColor.fromColor(preset)),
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
          const SizedBox(height: M.sm),
          Text(t('潘通（sRGB 近似）'), style: T.micro),
          const SizedBox(height: 4),
          SizedBox(height: 34, child: _pantoneStrip(color)),
          const SizedBox(height: M.md),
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
    );
  }

  Widget _pantoneStrip(Color current) {
    return ListView.separated(
      scrollDirection: Axis.horizontal,
      itemCount: Pantone.all.length,
      separatorBuilder: (_, _) => const SizedBox(width: 6),
      itemBuilder: (context, index) {
        final entry = Pantone.all[index];
        final active = entry.value == (current.toARGB32() & 0xFFFFFF);
        return PressScale(
          onTap: () => _apply(HSVColor.fromColor(entry.color)),
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 8),
            decoration: BoxDecoration(
              color: active ? C.field : Colors.transparent,
              borderRadius: BorderRadius.circular(M.rMd),
            ),
            child: Row(
              children: [
                Container(
                  width: 16,
                  height: 16,
                  decoration: BoxDecoration(
                    color: entry.color,
                    shape: BoxShape.circle,
                    border: Border.all(color: C.hairline, width: 1),
                  ),
                ),
                const SizedBox(width: 6),
                Text(
                  Pantone.displayCode(entry),
                  style: T.micro.copyWith(color: active ? C.accent : C.muted),
                ),
              ],
            ),
          ),
        );
      },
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

class _HueField extends StatelessWidget {
  const _HueField({required this.hsv, required this.onChanged});

  final HSVColor hsv;
  final ValueChanged<double> onChanged;

  static const double _height = 26;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      height: _height,
      child: LayoutBuilder(
        builder: (context, constraints) {
          final width = constraints.maxWidth;
          if (width <= 0) return const SizedBox.shrink();

          void handle(Offset position) {
            onChanged(((position.dx / width).clamp(0.0, 1.0)) * 360);
          }

          final markerX = (hsv.hue / 360 * width).clamp(0.0, width);
          return GestureDetector(
            behavior: HitTestBehavior.opaque,
            onTapDown: (d) => handle(d.localPosition),
            onPanDown: (d) => handle(d.localPosition),
            onPanUpdate: (d) => handle(d.localPosition),
            child: ClipRRect(
              borderRadius: BorderRadius.circular(M.rPill),
              child: Stack(
                children: [
                  Positioned.fill(
                    child: DecoratedBox(
                      decoration: BoxDecoration(
                        gradient: LinearGradient(
                          colors: [
                            for (var i = 0; i <= 6; i++)
                              HSVColor.fromAHSV(1, i * 60.0 % 360, 1, 1)
                                  .toColor(),
                          ],
                        ),
                      ),
                    ),
                  ),
                  Positioned(
                    left: (markerX - 9).clamp(0.0, width - 18),
                    top: (_height - 18) / 2,
                    child: Container(
                      width: 18,
                      height: 18,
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
      ),
    );
  }
}
