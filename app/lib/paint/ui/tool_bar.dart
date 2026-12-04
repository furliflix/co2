import 'package:co2/ui_kit.dart';
import 'package:co2/i18n/i18n.dart';

import '../../design/co2_colors.dart';
import '../../design/co2_metrics.dart';
import '../../design/co2_type.dart';
import '../model/paint_tool.dart';
import 'eraser_icon.dart';
import 'press_scale.dart';

class QuickToolEntry {
  const QuickToolEntry({
    required this.label,
    required this.icon,
    required this.active,
    required this.onTap,
  });

  final String label;
  final IconData icon;
  final bool active;
  final VoidCallback onTap;
}

class ToolBar extends StatelessWidget {
  const ToolBar({
    super.key,
    required this.tool,
    required this.color,
    required this.onTool,
    required this.onColor,
    required this.onTools,
    this.extras = const [],
  });

  final PaintTool tool;
  final Color color;
  final ValueChanged<PaintTool> onTool;
  final VoidCallback onColor;
  final VoidCallback onTools;
  final List<QuickToolEntry> extras;

  @override
  Widget build(BuildContext context) {
    return Container(
      height: M.toolBar,
      decoration: BoxDecoration(
        color: C.chrome,
        border: Border(top: BorderSide(color: C.chromeHairline, width: 1)),
      ),
      child: Row(
        children: [
          Expanded(
            child: _ToolItem(
              label: t('画笔'),
              active: tool == PaintTool.brush,
              onTap: () => onTool(PaintTool.brush),
              icon: const Icon(Icons.brush_outlined, size: 22),
            ),
          ),
          Expanded(
            child: _ToolItem(
              label: t('橡皮'),
              active: tool == PaintTool.eraser,
              onTap: () => onTool(PaintTool.eraser),
              icon: EraserIcon(
                color: tool == PaintTool.eraser ? C.accent : C.muted,
              ),
            ),
          ),
          Expanded(
            child: _ToolItem(
              label: t('颜色'),
              active: false,
              onTap: onColor,
              icon: _ColorDot(color: color),
            ),
          ),
          Expanded(
            child: _ToolItem(
              label: t('吸管'),
              active: tool == PaintTool.eyedropper,
              onTap: () => onTool(PaintTool.eyedropper),
              icon: const Icon(Icons.colorize, size: 22),
            ),
          ),
          Expanded(
            child: _ToolItem(
              label: t('移动'),
              active: tool == PaintTool.pan,
              onTap: () => onTool(PaintTool.pan),
              icon: const Icon(Icons.pan_tool_outlined, size: 22),
            ),
          ),
          for (final entry in extras)
            Expanded(
              child: _ToolItem(
                label: entry.label,
                active: entry.active,
                onTap: entry.onTap,
                icon: Icon(entry.icon, size: 22),
              ),
            ),
          Expanded(
            child: _ToolItem(
              label: t('工具'),
              active: tool == PaintTool.text,
              onTap: onTools,
              icon: const Icon(Icons.handyman_outlined, size: 22),
            ),
          ),
        ],
      ),
    );
  }
}

class _ToolItem extends StatelessWidget {
  const _ToolItem({
    required this.label,
    required this.active,
    required this.onTap,
    required this.icon,
  });

  final String label;
  final bool active;
  final VoidCallback onTap;
  final Widget icon;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      label: label,
      button: true,
      selected: active,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 2, vertical: 6),
        child: PressScale(
          onTap: onTap,
          child: DecoratedBox(
            decoration: BoxDecoration(
              color: active ? C.onChrome : Colors.transparent,
              borderRadius: BorderRadius.circular(M.rSm),
            ),
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                IconTheme(
                  data: IconThemeData(
                    color: active ? C.chrome : C.chromeMuted,
                    size: 22,
                  ),
                  child: icon,
                ),
                const SizedBox(height: 2),
                FittedBox(
                  fit: BoxFit.scaleDown,
                  child: Text(
                    label,
                    maxLines: 1,
                    softWrap: false,
                    style: T.micro.copyWith(
                      color: active ? C.chrome : C.chromeMuted,
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _ColorDot extends StatelessWidget {
  const _ColorDot({required this.color});

  final Color color;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: 26,
      height: 26,
      decoration: BoxDecoration(
        color: C.chromeField,
        shape: BoxShape.circle,
        border: Border.all(color: C.chromeHairline, width: 1),
      ),
      alignment: Alignment.center,
      child: Container(
        width: 16,
        height: 16,
        decoration: BoxDecoration(
          color: color,
          shape: BoxShape.circle,
          border: Border.all(color: const Color(0x33000000), width: 1),
        ),
      ),
    );
  }
}
