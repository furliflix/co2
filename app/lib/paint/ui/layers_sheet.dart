import 'dart:math' as math;
import 'package:co2/i18n/i18n.dart';

import 'package:co2/ui_kit.dart';

import '../../design/co2_colors.dart';
import '../../design/co2_metrics.dart';
import '../../design/co2_type.dart';
import '../engine/paint_controller.dart';
import 'layer_style_sheet.dart';
import '../model/layer.dart';
import '../model/layer_adjustment.dart';
import '../model/layer_group.dart';
import 'co2_chip.dart';
import 'co2_slider.dart';
import 'pill_switch.dart';
import 'press_scale.dart';
import 'sheet_title_bar.dart';

Future<void> showLayersSheet(BuildContext context, PaintController controller) {
  return showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    useSafeArea: true,
    builder: (sheetContext) => ConstrainedBox(
      constraints: BoxConstraints(
        maxHeight: MediaQuery.sizeOf(sheetContext).height * 0.7,
      ),
      child: _LayersSheet(controller: controller),
    ),
  );
}

class _LayersSheet extends StatefulWidget {
  const _LayersSheet({required this.controller});

  final PaintController controller;

  @override
  State<_LayersSheet> createState() => _LayersSheetState();
}

class _LayersSheetState extends State<_LayersSheet> {
  final TextEditingController _query = TextEditingController();

  PaintController get controller => widget.controller;
  bool _moreOpen = false;

  @override
  void dispose() {
    _query.dispose();
    super.dispose();
  }

  Future<void> _renameGroup(BuildContext context, LayerGroup group) async {
    final input = TextEditingController(text: group.name);
    final name = await showDialog<String>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: Text(t('重命名组'), style: T.title),
        content: TextField(controller: input, autofocus: true, style: T.body),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext),
            child: Text(t('取消'), style: T.label.copyWith(color: C.ink)),
          ),
          TextButton(
            onPressed: () => Navigator.pop(dialogContext, input.text),
            child: Text(t('保存'), style: T.label.copyWith(color: C.accent)),
          ),
        ],
      ),
    );
    input.dispose();
    final trimmed = name?.trim() ?? '';
    if (trimmed.isNotEmpty) controller.renameGroup(group.id, trimmed);
  }

  Future<void> _layerMenu(BuildContext context, PaintLayer layer) async {
    final action = await showModalBottomSheet<String>(
      context: context,
      builder: (sheetContext) => SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            ListTile(
              leading: const Icon(Icons.drive_file_rename_outline),
              title: Text(t('重命名图层'), style: T.body),
              onTap: () => Navigator.pop(sheetContext, 'rename'),
            ),
            ListTile(
              leading: const Icon(Icons.visibility_outlined),
              title: Text(
                layer.reference ? t('取消参考图层') : t('设为参考图层'),
                style: T.body,
              ),
              onTap: () => Navigator.pop(sheetContext, 'reference'),
            ),
            ListTile(
              leading: const Icon(Icons.copy_all_outlined),
              title: Text(t('复制图层'), style: T.body),
              onTap: () => Navigator.pop(sheetContext, 'duplicate'),
            ),
            ListTile(
              leading: const Icon(Icons.drive_file_move_outline),
              title: Text(t('移入组'), style: T.body),
              onTap: () => Navigator.pop(sheetContext, 'group'),
            ),
            ListTile(
              leading: const Icon(Icons.merge_type),
              title: Text(t('向下合并'), style: T.body),
              onTap: () => Navigator.pop(sheetContext, 'merge'),
            ),
            ListTile(
              leading: const Icon(Icons.layers_clear_outlined),
              title: Text(t('展平全部图层'), style: T.body),
              onTap: () => Navigator.pop(sheetContext, 'flatten'),
            ),
            ListTile(
              leading: Icon(Icons.delete_outline, color: C.danger),
              title: Text(t('删除图层'), style: T.body.copyWith(color: C.danger)),
              onTap: () => Navigator.pop(sheetContext, 'delete'),
            ),
          ],
        ),
      ),
    );
    if (!mounted || action == null) return;
    if (!context.mounted) return;
    if (action == 'rename') {
      await _renameLayer(context, layer);
    } else if (action == 'reference') {
      controller.setLayerReference(layer.id, !layer.reference);
    } else if (action == 'duplicate') {
      await controller.duplicateLayer(layer.id);
    } else if (action == 'flatten') {
      final ok = await controller.flattenLayers();
      if (!ok && context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(t('展平需要至少两个图层，且不能有组或剪贴层'))),
        );
      }
    } else if (action == 'merge') {
      final ok = await controller.mergeDown(layer.id);
      if (!ok && context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(t('需要相邻的两个普通图层才能合并'))),
        );
      }
    } else if (action == 'group') {
      await _moveLayer(context, layer);
    } else {
      await _confirmDelete(context);
    }
  }

  Future<void> _renameLayer(BuildContext context, PaintLayer layer) async {
    final input = TextEditingController(text: layer.name);
    final name = await showDialog<String>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: Text(t('重命名图层'), style: T.title),
        content: TextField(controller: input, autofocus: true, style: T.body),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext),
            child: Text(t('取消'), style: T.label.copyWith(color: C.ink)),
          ),
          TextButton(
            onPressed: () => Navigator.pop(dialogContext, input.text),
            child: Text(t('保存'), style: T.label.copyWith(color: C.accent)),
          ),
        ],
      ),
    );
    input.dispose();
    final trimmed = name?.trim() ?? '';
    if (trimmed.isNotEmpty) controller.renameLayer(layer.id, trimmed);
  }

  Future<void> _moveLayer(BuildContext context, PaintLayer layer) async {
    final choice = await showModalBottomSheet<String?>(
      context: context,
      builder: (sheetContext) => SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            ListTile(
              title: Text(t('移出组'), style: T.body),
              onTap: () => Navigator.pop(sheetContext, ''),
            ),
            for (final group in controller.groups)
              ListTile(
                title: Text(group.name, style: T.body),
                onTap: () => Navigator.pop(sheetContext, group.id),
              ),
          ],
        ),
      ),
    );
    if (choice == null) return;
    controller.moveLayerToGroup(layer.id, choice.isEmpty ? null : choice);
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: controller,
      builder: (context, _) {
        final active = controller.activeLayer;
        final query = _query.text.trim().toLowerCase();
        final layers = controller.layers.reversed
            .where((layer) =>
                query.isEmpty || layer.name.toLowerCase().contains(query))
            .toList();
        final items = <Object>[];
        final shownGroups = <String>{};
        for (final layer in layers) {
          final groupId = layer.groupId;
          if (groupId != null && controller.groupById(groupId) != null) {
            final group = controller.groupById(groupId)!;
            if (shownGroups.add(groupId)) items.add(group);
            if (group.collapsed) continue;
          }
          items.add(layer);
        }
        return Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 0, 8, 6),
              child: SheetTitleBar(
                title: t('图层'),
                trailing: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    _HeaderAction(
                      icon: Icons.delete_outline,
                      label: t('删除当前图层'),
                      enabled:
                          active != null && controller.paintLayerCount > 1,
                      onTap: () => _confirmDelete(context),
                    ),
                    _HeaderAction(
                      icon: Icons.tune,
                      label: t('新建调整图层'),
                      onTap: () => controller.addAdjustmentLayer(),
                    ),
                    _HeaderAction(
                      icon: Icons.create_new_folder_outlined,
                      label: t('新建组'),
                      onTap: () => controller.addGroup(),
                    ),
                    _HeaderAction(
                      icon: Icons.add,
                      label: t('新建图层'),
                      onTap: () => controller.addLayer(),
                    ),
                  ],
                ),
              ),
            ),
            if (active != null && active.isAdjustment)
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 0, 16, 6),
                child: Column(
                  children: [
                    _AdjustmentRow(
                      label: t('亮度'),
                      value: active.adjustment!.brightness,
                      min: -1,
                      max: 1,
                      display:
                          '${(active.adjustment!.brightness * 100).round()}%',
                      onChanged: (v) => controller.setAdjustment(
                        active.id,
                        active.adjustment!.copyWith(brightness: v),
                      ),
                    ),
                    _AdjustmentRow(
                      label: t('对比度'),
                      value: active.adjustment!.contrast,
                      min: -1,
                      max: 1,
                      display:
                          '${(active.adjustment!.contrast * 100).round()}%',
                      onChanged: (v) => controller.setAdjustment(
                        active.id,
                        active.adjustment!.copyWith(contrast: v),
                      ),
                    ),
                    _AdjustmentRow(
                      label: t('饱和度'),
                      value: active.adjustment!.saturation,
                      min: -1,
                      max: 1,
                      display:
                          '${(active.adjustment!.saturation * 100).round()}%',
                      onChanged: (v) => controller.setAdjustment(
                        active.id,
                        active.adjustment!.copyWith(saturation: v),
                      ),
                    ),
                    _AdjustmentRow(
                      label: t('色相'),
                      value: active.adjustment!.hue,
                      min: -180,
                      max: 180,
                      display: '${active.adjustment!.hue.round()}°',
                      onChanged: (v) => controller.setAdjustment(
                        active.id,
                        active.adjustment!.copyWith(hue: v),
                      ),
                    ),
                    Align(
                      alignment: Alignment.centerRight,
                      child: Co2Chip(
                        label: t('重置'),
                        active: false,
                        onTap: () => controller.setAdjustment(
                          active.id,
                          const LayerAdjustment(),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            if (_moreOpen && active != null && active.canDraw)
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 0, 16, 4),
                child: Row(
                  children: [
                    SizedBox(
                      width: 60,
                      child: Text(t('不透明度'), style: T.caption),
                    ),
                    Expanded(
                      child: Co2Slider(
                        value: active.opacity,
                        onChanged: (v) => controller.setLayerOpacity(active.id, v),
                      ),
                    ),
                    SizedBox(
                      width: 44,
                      child: Text(
                        '${(active.opacity * 100).round()}%',
                        style: T.value,
                        textAlign: TextAlign.right,
                      ),
                    ),
                  ],
                ),
              ),
            if (active != null && active.canDraw)
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 0, 12, 8),
                child: Row(
                  children: [
                    Icon(Icons.contrast, size: 18, color: C.muted),
                    const SizedBox(width: 8),
                    Text(t('蒙版'), style: T.caption),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Text(
                        active.mask == null
                            ? t('未添加')
                            : (controller.maskEditing ? t('编辑中') : t('已添加')),
                        style: T.micro.copyWith(
                          color: controller.maskEditing
                              ? C.accent
                              : C.disabled,
                        ),
                      ),
                    ),
                    Co2Chip(
                      label: active.mask == null
                          ? t('添加蒙版')
                          : (controller.maskEditing ? t('结束编辑') : t('编辑蒙版')),
                      active: controller.maskEditing,
                      onTap: () => controller.toggleMaskEditing(active.id),
                    ),
                  ],
                ),
              ),
            if (active != null && active.canDraw)
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 0, 12, 8),
                child: Row(
                  children: [
                    Icon(Icons.polyline, size: 18, color: C.muted),
                    const SizedBox(width: 8),
                    Text(t('矢量蒙版'), style: T.caption),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Text(
                        active.vectorMask == null ? t('未添加') : t('已裁切'),
                        style: T.micro.copyWith(color: C.disabled),
                      ),
                    ),
                    if (active.vectorMask == null)
                      Co2Chip(
                        label: t('从选区创建'),
                        active: false,
                        onTap: controller.selection == null
                            ? null
                            : () => controller
                                .applyVectorMaskFromSelection(active.id),
                      )
                    else
                      Co2Chip(
                        label: t('清除'),
                        active: false,
                        onTap: () => controller.clearVectorMask(active.id),
                      ),
                  ],
                ),
              ),
            if (active != null && active.canDraw)
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 0, 12, 8),
                child: Row(
                  children: [
                    Icon(Icons.auto_awesome_outlined, size: 18, color: C.muted),
                    const SizedBox(width: 8),
                    Text(t('图层样式'), style: T.caption),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Text(
                        active.hasStyle ? t('已启用') : t('未设置'),
                        style: T.micro.copyWith(color: C.disabled),
                      ),
                    ),
                    Co2Chip(
                      label: t('编辑'),
                      active: active.hasStyle,
                      onTap: () =>
                          showLayerStyleSheet(context, controller, active.id),
                    ),
                  ],
                ),
              ),
            if (active != null && active.canDraw)
              PressScale(
                onTap: () => setState(() => _moreOpen = !_moreOpen),
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(16, 0, 16, 4),
                  child: Row(
                    children: [
                      Text(t('更多属性'),
                          style: T.caption.copyWith(color: C.muted)),
                      const Spacer(),
                      Icon(
                        _moreOpen ? Icons.expand_less : Icons.expand_more,
                        size: 18,
                        color: C.muted,
                      ),
                    ],
                  ),
                ),
              ),
            if (_moreOpen && active != null && active.canDraw)
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 0, 16, 4),
                child: Row(
                  children: [
                    SizedBox(
                      width: 60,
                      child: Text(t('深度'), style: T.caption),
                    ),
                    Expanded(
                      child: Co2Slider(
                        value: (active.z + 1) / 2,
                        onChanged: (v) =>
                            controller.setLayerZ(active.id, v * 2 - 1),
                      ),
                    ),
                    SizedBox(
                      width: 44,
                      child: Text(
                        active.z.toStringAsFixed(2),
                        style: T.value,
                        textAlign: TextAlign.right,
                      ),
                    ),
                  ],
                ),
              ),
            if (_moreOpen && active != null && active.canDraw)
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 0, 12, 8),
                child: Row(
                  children: [
                    Icon(Icons.opacity, size: 18, color: C.muted),
                    const SizedBox(width: 8),
                    Text(t('锁定透明度'), style: T.caption),
                    const Spacer(),
                    PillSwitch(
                      value: active.alphaLock,
                      onChanged: (v) => controller.setAlphaLock(active.id, v),
                    ),
                  ],
                ),
              ),
            if (_moreOpen && active != null && active.canDraw)
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 0, 12, 8),
                child: Row(
                  children: [
                    Icon(Icons.link, size: 18, color: C.muted),
                    const SizedBox(width: 8),
                    Text(t('剪贴蒙版'), style: T.caption),
                    const Spacer(),
                    PillSwitch(
                      value: active.clipping,
                      onChanged: (v) =>
                          controller.setLayerClipping(active.id, v),
                    ),
                  ],
                ),
              ),
            if (_moreOpen && active != null && active.canDraw)
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 0, 16, 8),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(t('混合模式'), style: T.caption),
                    const SizedBox(height: 4),
                    Wrap(
                      spacing: 6,
                      runSpacing: 6,
                      children: [
                        for (final blend in LayerBlend.values)
                          Co2Chip(
                            label: blend.label,
                            active: active.blend == blend,
                            onTap: () =>
                                controller.setLayerBlend(active.id, blend),
                          ),
                      ],
                    ),
                  ],
                ),
              ),
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 0, 16, 6),
              child: TextField(
                controller: _query,
                style: T.body,
                onChanged: (_) => setState(() {}),
                decoration: InputDecoration(
                  isDense: true,
                  filled: true,
                  fillColor: C.field,
                  hintText: t('搜索图层'),
                  hintStyle: T.caption,
                  prefixIcon: Icon(Icons.search, size: 18, color: C.muted),
                  contentPadding:
                      const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
                  border: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(M.rMd),
                    borderSide: BorderSide.none,
                  ),
                ),
              ),
            ),
            const Divider(),
            Flexible(
              child: ListView.builder(
                shrinkWrap: true,
                padding: const EdgeInsets.only(top: 6, bottom: 16),
                itemCount: items.length,
                itemBuilder: (context, index) {
                  final item = items[index];
                  if (item is LayerGroup) {
                    final members = controller.layers
                        .where((l) => l.groupId == item.id)
                        .length;
                    return _GroupRow(
                      group: item,
                      members: members,
                      onToggleVisible: () =>
                          controller.setGroupVisible(item.id, !item.visible),
                      onToggleCollapse: () =>
                          controller.toggleGroupCollapsed(item.id),
                      onRename: () => _renameGroup(context, item),
                      onOpacity: (v) =>
                          controller.setGroupOpacity(item.id, v),
                    );
                  }
                  final layer = item as PaintLayer;
                  final indent = layer.groupId == null ? 0.0 : 14.0;
                  return Padding(
                    padding: EdgeInsets.only(left: indent),
                    child: _LayerRow(
                    layer: layer,
                    documentSize: controller.canvasSize,
                    maskEditing: controller.maskLayerId == layer.id,
                    selected: layer.id == active?.id,
                    onTap: layer.canDraw
                        ? () => controller.selectLayer(layer.id)
                        : null,
                    onLongPress: layer.canDraw
                        ? () => _moveLayer(context, layer)
                        : null,
                    onMore: layer.canDraw
                        ? () => _layerMenu(context, layer)
                        : null,
                    onToggleVisibility: layer.isBackground
                        ? null
                        : () => controller.toggleVisibility(layer.id),
                  ),
                  );
                },
              ),
            ),
          ],
        );
      },
    );
  }

  Future<void> _confirmDelete(BuildContext context) async {
    final layer = controller.activeLayer;
    if (layer == null || !layer.canDraw) return;

    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: Text(t('删除图层？'), style: T.title),
        content: Text(
          t('「{layer}」上的笔迹会被移除，此操作不可撤销。', {'layer': layer.name}),
          style: T.body,
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext, false),
            child: Text(t('取消'), style: T.label.copyWith(color: C.ink)),
          ),
          TextButton(
            onPressed: () => Navigator.pop(dialogContext, true),
            child: Text(t('删除'), style: T.label.copyWith(color: C.danger)),
          ),
        ],
      ),
    );

    if (confirmed == true) controller.removeLayer(layer.id);
  }
}

class _HeaderAction extends StatelessWidget {
  const _HeaderAction({
    required this.icon,
    required this.label,
    required this.onTap,
    this.enabled = true,
  });

  final IconData icon;
  final String label;
  final VoidCallback? onTap;
  final bool enabled;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      label: label,
      button: true,
      enabled: enabled,
      child: SizedBox(
        width: M.minTouch,
        height: M.minTouch,
        child: PressScale(
          enabled: enabled,
          onTap: enabled ? onTap : null,
          child: Center(
            child: Icon(
              icon,
              size: 22,
              color: enabled ? C.ink : C.disabled,
            ),
          ),
        ),
      ),
    );
  }
}

class _GroupRow extends StatelessWidget {
  const _GroupRow({
    required this.group,
    required this.members,
    required this.onToggleVisible,
    required this.onToggleCollapse,
    required this.onOpacity,
    required this.onRename,
  });

  final LayerGroup group;
  final int members;
  final VoidCallback onToggleVisible;
  final VoidCallback onToggleCollapse;
  final ValueChanged<double> onOpacity;
  final VoidCallback onRename;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
      child: GestureDetector(
        onLongPress: onRename,
        child: Container(
        padding: const EdgeInsets.fromLTRB(6, 4, 8, 4),
        decoration: BoxDecoration(
          color: C.raised,
          borderRadius: BorderRadius.circular(M.rMd),
        ),
        child: Row(
          children: [
            IconButton(
              icon: Icon(
                group.collapsed ? Icons.chevron_right : Icons.expand_more,
                size: 18,
                color: C.muted,
              ),
              onPressed: onToggleCollapse,
            ),
            Icon(Icons.folder_outlined, size: 18, color: C.accent),
            const SizedBox(width: 6),
            Expanded(
              child: Text(
                '${group.name} · $members',
                style: T.label,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
              ),
            ),
            SizedBox(
              width: 90,
              child: Co2Slider(
                value: group.opacity,
                onChanged: onOpacity,
                height: 28,
              ),
            ),
            IconButton(
              icon: Icon(
                group.visible ? Icons.visibility_outlined : Icons.visibility_off_outlined,
                size: 18,
                color: group.visible ? C.muted : C.disabled,
              ),
              onPressed: onToggleVisible,
            ),
          ],
        ),
        ),
      ),
    );
  }
}

class _LayerRow extends StatelessWidget {
  const _LayerRow({
    required this.layer,
    required this.documentSize,
    required this.maskEditing,
    required this.selected,
    required this.onTap,
    this.onLongPress,
    this.onMore,
    required this.onToggleVisibility,
  });

  final PaintLayer layer;
  final Size documentSize;
  final bool maskEditing;
  final bool selected;
  final VoidCallback? onTap;
  final VoidCallback? onLongPress;
  final VoidCallback? onMore;
  final VoidCallback? onToggleVisibility;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 2),
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: onTap,
        onLongPress: onLongPress,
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
              const SizedBox(width: 9),
              _LayerThumbnail(layer: layer, documentSize: documentSize),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      layer.name,
                      style: T.label.copyWith(
                        color: layer.canDraw || layer.isAdjustment
                            ? C.ink
                            : C.muted,
                      ),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                    if (layer.reference)
                      Text(
                        t('参考图层 · 不导出'),
                        style: T.micro.copyWith(color: C.accent),
                      )
                    else if (layer.isAdjustment)
                      Text(
                        t('调整图层 · 影响下方'),
                        style: T.micro.copyWith(color: C.accent),
                      )
                    else if (layer.isBackground)
                      Text(t('不可绘制'), style: T.micro)
                    else if (layer.mask != null)
                      Text(
                        maskEditing ? t('蒙版编辑中') : t('含蒙版'),
                        style: T.micro.copyWith(
                          color: maskEditing ? C.accent : C.muted,
                        ),
                      ),
                  ],
                ),
              ),
              if (onMore != null)
                SizedBox(
                  width: 32,
                  height: M.minTouch,
                  child: PressScale(
                    onTap: onMore,
                    child: Icon(Icons.more_horiz, size: 18, color: C.muted),
                  ),
                ),
              SizedBox(
                width: M.minTouch,
                height: M.minTouch,
                child: onToggleVisibility == null
                    ? Icon(Icons.lock_outline, size: 18, color: C.disabled)
                    : PressScale(
                        onTap: onToggleVisibility,
                        child: Icon(
                          layer.visible
                              ? Icons.visibility_outlined
                              : Icons.visibility_off_outlined,
                          size: 20,
                          color: layer.visible ? C.muted : C.disabled,
                        ),
                      ),
              ),
              const SizedBox(width: 4),
            ],
          ),
        ),
      ),
    );
  }
}

class _AdjustmentRow extends StatelessWidget {
  const _AdjustmentRow({
    required this.label,
    required this.value,
    required this.min,
    required this.max,
    required this.display,
    required this.onChanged,
  });

  final String label;
  final double value;
  final double min;
  final double max;
  final String display;
  final ValueChanged<double> onChanged;

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        SizedBox(width: 56, child: Text(label, style: T.caption)),
        Expanded(
          child: Co2Slider(
            value: value,
            min: min,
            max: max,
            height: 30,
            onChanged: onChanged,
          ),
        ),
        SizedBox(
          width: 46,
          child: Text(display, style: T.value, textAlign: TextAlign.right),
        ),
      ],
    );
  }
}

class _LayerThumbnail extends StatelessWidget {
  const _LayerThumbnail({required this.layer, required this.documentSize});

  final PaintLayer layer;
  final Size documentSize;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: 40,
      height: 40,
      clipBehavior: Clip.antiAlias,
      decoration: BoxDecoration(
        color: C.paper,
        borderRadius: BorderRadius.circular(M.rSm),
        border: Border.all(color: C.hairlineSoft, width: 1),
      ),
      child: layer.isAdjustment
          ? Center(
              child: Icon(Icons.tune, size: 20, color: C.accent),
            )
          : CustomPaint(
              painter: _ThumbnailPainter(layer, documentSize),
            ),
    );
  }
}

class _ThumbnailPainter extends CustomPainter {
  const _ThumbnailPainter(this.layer, this.documentSize);

  final PaintLayer layer;
  final Size documentSize;

  @override
  void paint(Canvas canvas, Size size) {
    if (layer.isEmpty) return;
    final rect = Offset.zero & documentSize;

    // cover：等比填满方形缩略图
    final scale = math.max(
      size.width / documentSize.width,
      size.height / documentSize.height,
    );
    final width = documentSize.width * scale;
    final height = documentSize.height * scale;

    canvas.save();
    canvas.clipRect(Offset.zero & size);
    canvas.translate((size.width - width) / 2, (size.height - height) / 2);
    canvas.scale(scale);
    canvas.saveLayer(rect, Paint());
    canvas.drawPicture(layer.picture(documentSize));
    if (layer.mask != null) {
      canvas.drawImage(
        layer.mask!,
        Offset.zero,
        Paint()..blendMode = BlendMode.dstIn,
      );
    }
    canvas.restore();
    canvas.restore();
  }

  @override
  bool shouldRepaint(covariant _ThumbnailPainter oldDelegate) => true;
}
