import 'package:material_ui/material_ui.dart';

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
    required this.onExport,
    required this.onMore,
  });

  final String title;
  final bool canUndo;
  final bool canRedo;
  final VoidCallback onUndo;
  final VoidCallback onRedo;
  final VoidCallback onLayers;
  final VoidCallback onExport;
  final VoidCallback onMore;

  @override
  Widget build(BuildContext context) {
    return Container(
      height: M.topBar,
      decoration: const BoxDecoration(
        color: C.panel,
        border: Border(bottom: BorderSide(color: C.hairline, width: 1)),
      ),
      child: Row(
        children: [
          const SizedBox(width: 14),
          Text.rich(
            TextSpan(children: [
              TextSpan(text: 'CO', style: T.label),
              TextSpan(text: '2', style: T.label.copyWith(color: C.accent)),
            ]),
          ),
          const SizedBox(width: 10),
          Container(width: 1, height: 16, color: C.hairline),
          const SizedBox(width: 10),
          Expanded(
            child: Text(
              title,
              style: T.caption,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
            ),
          ),
          _BarAction(
            icon: Icons.undo,
            label: '撤销',
            onTap: canUndo ? onUndo : null,
          ),
          _BarAction(
            icon: Icons.redo,
            label: '重做',
            onTap: canRedo ? onRedo : null,
          ),
          _BarAction(
            icon: Icons.layers_outlined,
            label: '图层',
            onTap: onLayers,
          ),
          _BarAction(
            icon: Icons.share_outlined,
            label: '导出',
            onTap: onExport,
          ),
          _BarAction(
            icon: Icons.more_vert,
            label: '更多',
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
    return Semantics(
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
              color: onTap == null ? C.disabled : C.ink,
            ),
          ),
        ),
      ),
    );
  }
}
