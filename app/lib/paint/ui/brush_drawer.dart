import 'dart:math' as math;
import 'package:co2/i18n/i18n.dart';

import 'package:co2/ui_kit.dart';
import 'package:share_plus/share_plus.dart';

import '../../design/co2_colors.dart';
import '../../design/co2_metrics.dart';
import '../../design/co2_type.dart';
import '../engine/paint_controller.dart';
import '../model/brush.dart';
import '../model/brush_presets.dart';
import '../model/custom_brush.dart';
import '../brush_store.dart';
import 'brush_preview.dart';
import 'press_scale.dart';
import 'sheet_title_bar.dart';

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
    required this.onCreateBrush,
    required this.onImportCustom,
    required this.importing,
    required this.onTypeSelected,
    required this.onTipSelected,
  });

  final PaintController controller;
  final bool open;
  final VoidCallback onClose;
  final VoidCallback onImport;
  final VoidCallback onCreateBrush;
  final VoidCallback onImportCustom;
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
                clipBehavior: Clip.hardEdge,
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
    final tips = controller.tips;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 10, 8, 6),
          child: Row(
            children: [
              Text(t('笔刷库'), style: T.title),
              const SizedBox(width: 8),
              Text(
                t('{n} 支笔', {'n': '${brushPresets.length}'}),
                style: T.micro,
              ),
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
          child: _BrushSearchList(
            controller: controller,
            tips: tips,
            onCreateBrush: onCreateBrush,
            onImportCustom: onImportCustom,
            onTipSelected: onTipSelected,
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

class _BrushSearchList extends StatefulWidget {
  const _BrushSearchList({
    required this.controller,
    required this.tips,
    required this.onCreateBrush,
    required this.onImportCustom,
    required this.onTipSelected,
  });

  final PaintController controller;
  final List<BrushTip> tips;
  final VoidCallback onCreateBrush;
  final VoidCallback onImportCustom;
  final ValueChanged<BrushTip> onTipSelected;

  @override
  State<_BrushSearchList> createState() => _BrushSearchListState();
}

class _BrushSearchListState extends State<_BrushSearchList> {
  final TextEditingController _query = TextEditingController();

  @override
  void initState() {
    super.initState();
    BrushStore.brushes.addListener(_storeChanged);
  }

  void _storeChanged() {
    if (mounted) setState(() {});
  }

  @override
  void dispose() {
    BrushStore.brushes.removeListener(_storeChanged);
    _query.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final brush = widget.controller.brush;
    final query = _query.text.trim().toLowerCase();
    final items = <Object>[];

    void addPresets(BrushCategory? only) {
      for (final category in BrushCategory.values) {
        if (only != null && category != only) continue;
        final presets = brushPresets
            .where((preset) =>
                (only != null || query.isEmpty || _matchesQuery(preset, query)) &&
                (only == null || preset.category == category))
            .toList();
        if (presets.isEmpty) continue;
        if (query.isEmpty) items.add(category);
        String? group;
        for (final preset in presets) {
          if (query.isEmpty &&
              preset.group != null &&
              preset.group != group) {
            group = preset.group;
            items.add(_BrushGroup(group!));
          }
          items.add(preset);
        }
      }
    }

    final custom = BrushStore.brushes.value
        .where((brush) =>
            query.isEmpty || brush.name.toLowerCase().contains(query))
        .toList();
    final tips = widget.tips
        .where((tip) => query.isEmpty || tip.name.toLowerCase().contains(query))
        .toList();
    final showCustom = query.isEmpty || custom.isNotEmpty || tips.isNotEmpty;
    if (showCustom) {
      items.add(_customHeader);
      if (query.isEmpty) items.add(_createAction);
      items.addAll(custom);
      items.add(_abrHeader);
      if (tips.isEmpty) {
        if (query.isEmpty) items.add(_importEmpty);
      } else {
        items.addAll(tips);
      }
      if (query.isEmpty) items.add(_importAction);
    }

    if (query.isEmpty) {
      addPresets(null);
    } else {
      for (final preset in brushPresets) {
        if (_matchesQuery(preset, query)) items.add(preset);
      }
    }

    return Column(
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(12, 4, 12, 6),
          child: TextField(
            controller: _query,
            style: T.body,
            onChanged: (_) => setState(() {}),
            decoration: InputDecoration(
              isDense: true,
              filled: true,
              fillColor: C.field,
              hintText: t('搜索笔刷'),
              hintStyle: T.caption,
              prefixIcon: Icon(Icons.search, size: 18, color: C.muted),
              contentPadding:
                  const EdgeInsets.symmetric(horizontal: 12, vertical: 9),
              border: OutlineInputBorder(
                borderRadius: BorderRadius.circular(M.rMd),
                borderSide: BorderSide.none,
              ),
            ),
          ),
        ),
        Expanded(
          child: ListView.builder(
            padding: const EdgeInsets.symmetric(vertical: 4),
            itemCount: items.length,
            itemBuilder: (context, index) {
              final item = items[index];
              if (item is BrushCategory) {
                return _SectionLabel(item.label);
              }
              if (item is _BrushGroup) {
                return _GroupLabel(item.label);
              }
              if (item == _customHeader) {
                return _SectionLabel(t('自定义笔刷'));
              }
              if (item == _createAction) {
                return _BrushAction(
                  icon: Icons.add,
                  label: t('制作笔刷'),
                  onTap: widget.onCreateBrush,
                );
              }
              if (item == _abrHeader) {
                return _SectionLabel(t('从 .abr 导入'));
              }
              if (item == _importEmpty) {
                return Padding(
                  padding: const EdgeInsets.fromLTRB(16, 2, 16, 6),
                  child: Text(
                    t('还没有导入的笔刷。支持 Photoshop 的 .abr（采样笔尖）。'),
                    style: T.caption.copyWith(color: C.disabled),
                  ),
                );
              }
              if (item == _importAction) {
                return _BrushAction(
                  icon: Icons.file_upload_outlined,
                  label: t('导入 .co2p'),
                  onTap: widget.onImportCustom,
                );
              }
              if (item is CustomBrush) {
                return _BrushRow(
                  brush: _brushForCustom(item, brush),
                  name: item.name,
                  hint: item.hasTip ? t('位图笔尖') : item.type.hint,
                  selected: _matchesCustom(brush, item),
                  onTap: () => _applyCustom(item),
                  onMore: () => _customMenu(item),
                );
              }
              if (item is BrushPreset) {
                return _BrushRow(
                  brush: item.apply(brush.copyWith(tip: brush.tip)),
                  name: item.name,
                  hint: item.hint ?? item.type.hint,
                  selected: _matchesPreset(brush, item),
                  strokes: item.type == BrushType.watercolor ? 2 : 1,
                  onTap: () => widget.controller.applyPreset(item),
                );
              }
              final tip = item as BrushTip;
              return _BrushRow(
                brush: brush.copyWith(type: BrushType.custom, tip: tip),
                name: tip.name,
                hint: t('位图笔尖'),
                selected:
                    brush.type == BrushType.custom && brush.tip?.id == tip.id,
                onTap: () => widget.onTipSelected(tip),
              );
            },
          ),
        ),
      ],
    );
  }

  Brush _brushForCustom(CustomBrush custom, Brush current) {
    final tip = custom.tip;
    if (tip != null) {
      return current.copyWith(
        type: BrushType.custom,
        tip: tip,
        settings: custom.settings,
        size: custom.size,
        opacity: custom.opacity,
      );
    }
    return custom.toPreset().apply(current.copyWith(tip: current.tip));
  }

  bool _matchesCustom(Brush brush, CustomBrush custom) {
    final tip = custom.tip;
    if (tip != null) {
      return brush.type == BrushType.custom &&
          brush.tip?.id == tip.id &&
          (brush.size - custom.size).abs() < 0.1;
    }
    return brush.type == custom.type &&
        (brush.size - custom.size).abs() < 0.1 &&
        (brush.opacity - custom.opacity).abs() < 0.01 &&
        (brush.settings.spacing - custom.settings.spacing).abs() < 0.01;
  }

  void _applyCustom(CustomBrush custom) {
    final tip = custom.tip;
    if (tip != null) {
      widget.controller.setTip(tip);
      widget.controller.setSettings(custom.settings);
      widget.controller.setSize(custom.size);
      widget.controller.setOpacity(custom.opacity);
    } else {
      widget.controller.applyPreset(custom.toPreset());
    }
  }

  Future<void> _customMenu(CustomBrush custom) async {
    final action = await showModalBottomSheet<String>(
      context: context,
      useSafeArea: true,
      builder: (sheetContext) => Padding(
        padding: const EdgeInsets.fromLTRB(16, 0, 16, 20),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            SheetTitleBar(title: custom.name),
            _BrushAction(
              icon: Icons.ios_share,
              label: t('导出 .co2p'),
              onTap: () => Navigator.pop(sheetContext, 'export'),
            ),
            _BrushAction(
              icon: Icons.delete_outline,
              label: t('删除笔刷'),
              danger: true,
              onTap: () => Navigator.pop(sheetContext, 'delete'),
            ),
          ],
        ),
      ),
    );
    if (action == null || !mounted) return;
    if (action == 'delete') {
      await BrushStore.delete(custom);
      return;
    }
    try {
      final bytes = await BrushStore.exportBytes(custom);
      await SharePlus.instance.share(
        ShareParams(
          files: [
            XFile.fromData(
              bytes,
              name: '${custom.name}.co2p',
              mimeType: 'application/octet-stream',
            ),
          ],
        ),
      );
    } catch (error) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              t('导出失败：{error}', {'error': '$error'}),
              style: T.body,
            ),
          ),
        );
      }
    }
  }

  bool _matchesQuery(BrushPreset preset, String query) {
    return preset.name.toLowerCase().contains(query) ||
        (preset.hint ?? '').toLowerCase().contains(query) ||
        preset.category.label.toLowerCase().contains(query);
  }
}

const _customHeader = 'custom';
const _createAction = 'create';
const _abrHeader = 'abr';
const _importEmpty = 'no-import';
const _importAction = 'import-co2p';

class _BrushAction extends StatelessWidget {
  const _BrushAction({
    required this.icon,
    required this.label,
    required this.onTap,
    this.danger = false,
  });

  final IconData icon;
  final String label;
  final VoidCallback onTap;
  final bool danger;

  @override
  Widget build(BuildContext context) {
    final tint = danger ? C.danger : C.ink;
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 2),
      child: PressScale(
        onTap: onTap,
        child: Container(
          height: 44,
          padding: const EdgeInsets.symmetric(horizontal: 12),
          decoration: BoxDecoration(
            color: C.field.withValues(alpha: 0.55),
            borderRadius: BorderRadius.circular(M.rMd),
          ),
          child: Row(
            children: [
              Icon(icon, size: 18, color: tint),
              const SizedBox(width: 10),
              Expanded(
                child: Text(label, style: T.label.copyWith(color: tint)),
              ),
              Icon(Icons.chevron_right, size: 16, color: C.muted),
            ],
          ),
        ),
      ),
    );
  }
}

class _BrushGroup {
  const _BrushGroup(this.label);
  final String label;
}

class _GroupLabel extends StatelessWidget {
  const _GroupLabel(this.text);

  final String text;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(22, 4, 16, 2),
      child: Text(
        text,
        style: T.micro.copyWith(color: C.muted, fontWeight: FontWeight.w600),
      ),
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
    this.onMore,
    this.strokes = 1,
  });

  final Brush brush;
  final String name;
  final String hint;
  final bool selected;
  final VoidCallback onTap;
  final VoidCallback? onMore;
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
              if (onMore != null)
                SizedBox(
                  width: 34,
                  height: 44,
                  child: PressScale(
                    onTap: onMore,
                    child: Center(
                      child: Icon(
                        Icons.more_horiz,
                        size: 18,
                        color: C.muted,
                      ),
                    ),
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
      (a.height - b.height).abs() < 0.01 &&
      (a.pressureOpacity - b.pressureOpacity).abs() < 0.01 &&
      (a.grain - b.grain).abs() < 0.01 &&
      (a.grainScale - b.grainScale).abs() < 0.01 &&
      (a.clump - b.clump).abs() < 0.01 &&
      (a.textureAngle - b.textureAngle).abs() < 0.01 &&
      a.seed == b.seed;
}
