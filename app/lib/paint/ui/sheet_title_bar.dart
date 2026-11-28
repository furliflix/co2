import 'package:co2/ui_kit.dart';

import '../../design/co2_colors.dart';
import '../../design/co2_type.dart';
import 'press_scale.dart';

/// 底部面板统一标题栏：大标题 + 可选尾部控件 + 关闭按钮。
///
/// 面板本身由 Theme 提供拖拽把手，这里不再重复画把手。
class SheetTitleBar extends StatelessWidget {
  const SheetTitleBar({
    super.key,
    required this.title,
    this.trailing,
    this.onClose,
  });

  final String title;
  final Widget? trailing;
  final VoidCallback? onClose;

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Expanded(
          child: Text(
            title,
            style: T.title,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
          ),
        ),
        if (trailing != null) ...[
          trailing!,
          const SizedBox(width: 4),
        ],
        SizedBox(
          width: 34,
          height: 34,
          child: PressScale(
            onTap: onClose ?? () => Navigator.maybePop(context),
            child: Center(
              child: Icon(Icons.close, size: 18, color: C.muted),
            ),
          ),
        ),
      ],
    );
  }
}
