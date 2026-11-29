import 'package:co2/ui_kit.dart';

import '../../design/co2_colors.dart';
import '../../design/co2_metrics.dart';

/// 胶囊开关：开 = 强调色底 + 白色圆钮，关 = 浅色槽 + 灰钮。
class PillSwitch extends StatelessWidget {
  const PillSwitch({
    super.key,
    required this.value,
    required this.onChanged,
  });

  final bool value;
  final ValueChanged<bool> onChanged;

  static const double _width = 44;
  static const double _height = 26;
  static const double _thumb = 18;

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: () => onChanged(!value),
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 160),
        curve: Curves.easeOut,
        width: _width,
        height: _height,
        padding: const EdgeInsets.all(3),
        decoration: BoxDecoration(
          color: value ? C.accent : C.field,
          borderRadius: BorderRadius.circular(M.rSm),
          border: Border.all(color: C.hairline, width: 1),
        ),
        child: AnimatedAlign(
          duration: const Duration(milliseconds: 160),
          curve: Curves.easeOut,
          alignment: value ? Alignment.centerRight : Alignment.centerLeft,
          child: Container(
            width: _thumb,
            height: _thumb,
            decoration: BoxDecoration(
              color: value ? C.onAccent : C.muted,
              borderRadius: BorderRadius.circular(M.rXs),
            ),
          ),
        ),
      ),
    );
  }
}
