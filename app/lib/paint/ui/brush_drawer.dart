import 'dart:math' as math;
import 'package:co2/i18n/i18n.dart';

import 'package:co2/ui_kit.dart';

import '../../design/co2_colors.dart';
import '../../design/co2_metrics.dart';
import '../../design/co2_type.dart';
import '../engine/paint_controller.dart';
import '../model/brush.dart';
import '../model/brush_presets.dart';
import 'brush_preview.dart';
import 'press_scale.dart';

/// 笔刷库：从左侧滑出的抽屉。
///
/// 不用边缘滑动打开——安卓的返回手势占着屏幕边缘，会和画布手势打架，
/// 所以由底栏的当前笔刷按钮打开，点遮罩或选中笔刷关闭。
class BrushDrawer extends StatelessWidget {
  const BrushDrawer({
    super.key,
    required this.controller,
    required this.open,
    required this.onClose,
    required this.onImport,
    required this.importing,
    required this.onTypeSelected,
    required this.onTipSelected,
  });

  final PaintController controller;
  final bool open;
  final VoidCallback onClose;
  final VoidCallback onImport;
  final bool importing;
  final ValueChanged<BrushType> onTypeSelected;
  final ValueChanged<BrushTip> onTipSelected;

  static const Duration _duration = Duration(milliseconds: 220);

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) {
        final width = math.min(312.0, constraints.maxWidth * 0.82);
        return Stack(
          children: [
            IgnorePointer(
              ignoring: !open,
              child: AnimatedOpacity(
                opacity: open ? 1 : 0,
                duration: _duration,
                child: GestureDetector(
                  behavior: HitTestBehavior.opaque,
                  onTap: onClose,
                  child: ColoredBox(color: C.scrim),
                ),
              ),
            ),
            AnimatedPositioned(
              duration: _duration,
              curve: Curves.easeOutCubic,
              left: open ? 0 : -width - 4,
              top: 0,
              bottom: 0,
              width: width,
              child: Container(
                decoration: BoxDecoration(
                  color: C.raised,
                  border: Border(right: BorderSide(color: C.hairline, width: 1)),
                ),
                child: AnimatedBuilder(
                  animation: controller,
                  builder: (context, _) => _content(context),
                ),
              ),
            ),
          ],
        );
      },
    );
  }

  Widget _content(BuildContext context) {
    final brush = controller.brush;
    final tips = controller.tips;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 10, 8, 6),
          child: Row(
            children: [
              Text(t('笔刷库'), style: T.title),
              const Spacer(),
              SizedBox(
                width: M.minTouch,
                height: M.minTouch,
                child: PressScale(
                  onTap: onClose,
                  child: Center(
                    child: Icon(Icons.close, size: 20, color: C.muted),
                  ),
                ),
              ),
            ],
          ),
        ),
        const Divider(),
        Expanded(
          child: ListView(
            padding: const EdgeInsets.symmetric(vertical: 8),
            children: [
              for (final category in BrushCategory.values) ...[
                _SectionLabel(category.label),
                for (final preset
                    in brushPresets.where((p) => p.category == category))
                  _BrushRow(
                    brush: preset.apply(brush.copyWith(tip: brush.tip)),
                    name: preset.name,
                    hint: preset.type.hint,
                    selected: _matchesPreset(brush, preset),
                    strokes: preset.type == BrushType.watercolor ? 2 : 1,
                    onTap: () => controller.applyPreset(preset),
                  ),
              ],
              const SizedBox(height: 8),
              _SectionLabel(t('导入')),
              if (tips.isEmpty)
                Padding(
                  padding: const EdgeInsets.fromLTRB(16, 4, 16, 8),
                  child: Text(
                    t('还没有导入的笔刷。支持 Photoshop 的 .abr（采样笔尖）。'),
                    style: T.caption.copyWith(color: C.disabled),
                  ),
                )
              else
                for (final tip in tips)
                  _BrushRow(
                    brush: brush.copyWith(type: BrushType.custom, tip: tip),
                    name: tip.name,
                    hint: t('位图笔尖'),
                    selected:
                        brush.type == BrushType.custom && brush.tip?.id == tip.id,
                    onTap: () => onTipSelected(tip),
                  ),
              const SizedBox(height: 12),
            ],
          ),
        ),
        const Divider(),
        Padding(
          padding: const EdgeInsets.fromLTRB(12, 10, 12, 14),
          child: PressScale(
            onTap: importing ? null : onImport,
            child: Container(
              height: 44,
              alignment: Alignment.center,
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(M.rMd),
                border: Border.all(color: C.hairline, width: 1),
              ),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Icon(Icons.file_upload_outlined, size: 18, color: C.ink),
                  const SizedBox(width: 8),
                  Text(
                    importing ? t('导入中…') : t('导入 .abr'),
                    style: T.label,
                  ),
                ],
              ),
            ),
          ),
        ),
      ],
    );
  }
}

class _SectionLabel extends StatelessWidget {
  const _SectionLabel(this.text);

  final String text;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 8, 16, 6),
      child: Text(text, style: T.micro.copyWith(color: C.disabled)),
    );
  }
}

class _BrushRow extends StatelessWidget {
  const _BrushRow({
    required this.brush,
    required this.name,
    required this.hint,
    required this.selected,
    required this.onTap,
    this.strokes = 1,
  });

  final Brush brush;
  final String name;
  final String hint;
  final bool selected;
  final VoidCallback onTap;
  final int strokes;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 2),
      child: PressScale(
        onTap: onTap,
        child: Container(
          height: 56,
          decoration: BoxDecoration(
            color: selected ? C.field.withValues(alpha: 0.36) : Colors.transparent,
            borderRadius: BorderRadius.circular(M.rMd),
          ),
          child: Row(
            children: [
              Container(
                width: 3,
                height: 28,
                decoration: BoxDecoration(
                  color: selected ? C.accent : Colors.transparent,
                  borderRadius: BorderRadius.circular(2),
                ),
              ),
              const SizedBox(width: 8),
              Container(
                width: 62,
                height: 40,
                padding: const EdgeInsets.symmetric(horizontal: 4),
                decoration: BoxDecoration(
                  color: C.paper,
                  borderRadius: BorderRadius.circular(M.rSm),
                ),
                child: Center(
                  child: BrushPreview(brush: brush, size: 26, strokes: strokes),
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(name, style: T.label, maxLines: 1, overflow: TextOverflow.ellipsis),
                    Text(hint, style: T.micro),
                  ],
                ),
              ),
              const SizedBox(width: 8),
            ],
          ),
        ),
      ),
    );
  }
}


bool _matchesPreset(Brush brush, BrushPreset preset) {
  final a = brush.settings;
  final b = preset.settings;
  return brush.type == preset.type &&
      (brush.size - preset.size).abs() < 0.01 &&
      (brush.opacity - preset.opacity).abs() < 0.01 &&
      (a.spacing - b.spacing).abs() < 0.01 &&
      (a.hardness - b.hardness).abs() < 0.01 &&
      (a.flow - b.flow).abs() < 0.01 &&
      (a.taper - b.taper).abs() < 0.01 &&
      (a.height - b.height).abs() < 0.01;
}
