import 'package:material_ui/material_ui.dart';

import '../../design/co2_colors.dart';
import '../../design/co2_metrics.dart';
import '../../design/co2_type.dart';
import 'press_scale.dart';

/// 选择用的胶囊标签。笔尖选择、对称模式、透视模式共用一套。
class Co2Chip extends StatelessWidget {
  const Co2Chip({
    super.key,
    required this.label,
    required this.active,
    required this.onTap,
  });

  final String label;
  final bool active;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    return PressScale(
      onTap: onTap,
      // 注意：Container 一旦设置 alignment 就会吃满可用宽度，
      // 在 Wrap 里会变成整行。用 Row(min) 保持收缩并让文字垂直居中。
      child: Container(
        height: 30,
        padding: const EdgeInsets.symmetric(horizontal: 12),
        decoration: BoxDecoration(
          color: active ? C.field : Colors.transparent,
          borderRadius: BorderRadius.circular(M.rMd),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(
              label,
              style: T.caption.copyWith(
                color: active ? C.accent : C.muted,
                fontWeight: active ? FontWeight.w600 : FontWeight.w400,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
