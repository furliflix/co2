import 'package:co2/ui_kit.dart';
import 'package:co2/i18n/i18n.dart';

import '../../design/co2_colors.dart';
import '../../design/co2_metrics.dart';
import '../../design/co2_type.dart';
import 'press_scale.dart';

/// 顶栏：品牌标记、作品名、撤销/重做、图层入口。
///
/// 52dp 高，比 Material 的 AppBar 矮，给画布让出垂直空间。
class TopBar extends StatelessWidget {
  const TopBar({
    super.key,
    required this.title,
    required this.canUndo,
    required this.canRedo,
    required this.onUndo,
    required this.onRedo,
    required this.onLayers,
    required this.onMore,
    this.onBack,
    this.subtitle,
  });

  final String title;
  final String? subtitle;
  final bool canUndo;
  final bool canRedo;
  final VoidCallback onUndo;
  final VoidCallback onRedo;
  final VoidCallback onLayers;
  final VoidCallback onMore;
  final VoidCallback? onBack;

  @override
  Widget build(BuildContext context) {
    return Container(
      height: M.topBar,
      decoration: BoxDecoration(
        color: C.chrome,
        border: Border(bottom: BorderSide(color: C.chromeHairline, width: 1)),
      ),
      child: Row(
        children: [
          const SizedBox(width: 4),
          if (onBack != null)
            _BarAction(icon: Icons.arrow_back, label: t('返回'), onTap: onBack)
          else
            const SizedBox(width: M.minTouch),
          const SizedBox(width: 2),
          Expanded(
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  title,
                  style: T.label.copyWith(color: C.onChrome),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
                if (subtitle != null)
                  Text(
                    subtitle!,
                    style: T.micro.copyWith(color: C.chromeMuted),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
              ],
            ),
          ),
          _BarAction(
            icon: Icons.undo,
            label: t('撤销'),
            onTap: canUndo ? onUndo : null,
          ),
          _BarAction(
            icon: Icons.redo,
            label: t('重做'),
            onTap: canRedo ? onRedo : null,
          ),
          _BarAction(
            icon: Icons.layers_outlined,
            label: t('图层'),
            onTap: onLayers,
          ),
          _BarAction(
            icon: Icons.more_vert,
            label: t('更多'),
            onTap: onMore,
          ),
          const SizedBox(width: 2),
        ],
      ),
    );
  }
}

class _BarAction extends StatelessWidget {
  const _BarAction({
    required this.icon,
    required this.label,
    required this.onTap,
  });

  final IconData icon;
  final String label;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    return Tooltip(
      message: label,
      child: Semantics(
      label: label,
      button: true,
      enabled: onTap != null,
      child: SizedBox(
        width: M.minTouch,
        height: M.minTouch,
        child: PressScale(
          enabled: onTap != null,
          onTap: onTap,
          child: Center(
            child: Icon(
              icon,
              size: 22,
              color: onTap == null ? C.chromeDisabled : C.onChrome,
            ),
          ),
        ),
      ),
      ),
    );
  }
}
