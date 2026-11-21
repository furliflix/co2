import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:material_ui/material_ui.dart';

import '../../design/co2_colors.dart';
import '../../design/co2_metrics.dart';
import '../../design/co2_type.dart';
import '../engine/paint_controller.dart';
import '../model/layer.dart';
import 'co2_slider.dart';
import 'press_scale.dart';

Future<void> showLayersSheet(BuildContext context, PaintController controller) {
  return showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    useSafeArea: true,
    builder: (sheetContext) => SizedBox(
      height: MediaQuery.sizeOf(sheetContext).height * 0.66,
      child: _LayersSheet(controller: controller),
    ),
  );
}

class _LayersSheet extends StatelessWidget {
  const _LayersSheet({required this.controller});

  final PaintController controller;

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: controller,
      builder: (context, _) {
        final active = controller.activeLayer;
        final layers = controller.layers.reversed.toList();
        return Column(
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 0, 8, 6),
              child: Row(
                children: [
                  const Text('图层', style: T.title),
                  const Spacer(),
                  _HeaderAction(
                    icon: Icons.contrast,
                    label: '蒙版',
                    enabled: active != null && active.canDraw,
                    tint: controller.maskEditing ? C.accent : null,
                    onTap: active == null
                        ? null
                        : () => controller.toggleMaskEditing(active.id),
                  ),
                  _HeaderAction(
                    icon: Icons.delete_outline,
                    label: '删除当前图层',
                    enabled: active != null && controller.paintLayerCount > 1,
                    onTap: () => _confirmDelete(context),
                  ),
                  _HeaderAction(
                    icon: Icons.add,
                    label: '新建图层',
                    onTap: () => controller.addLayer(),
                  ),
                ],
              ),
            ),
            if (active != null && active.canDraw)
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 0, 16, 4),
                child: Row(
                  children: [
                    SizedBox(
                      width: 60,
                      child: Text('不透明度', style: T.caption),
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
            const Divider(),
            Expanded(
              child: ListView.builder(
                padding: const EdgeInsets.symmetric(vertical: 6),
                itemCount: layers.length,
                itemBuilder: (context, index) {
                  final layer = layers[index];
                  return _LayerRow(
                    layer: layer,
                    maskEditing: controller.maskLayerId == layer.id,
                    selected: layer.id == active?.id,
                    onTap: layer.canDraw
                        ? () => controller.selectLayer(layer.id)
                        : null,
                    onToggleVisibility: layer.isBackground
                        ? null
                        : () => controller.toggleVisibility(layer.id),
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
        title: const Text('删除图层？', style: T.title),
        content: Text(
          '「${layer.name}」上的笔迹会被移除，此操作不可撤销。',
          style: T.body,
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext, false),
            child: Text('取消', style: T.label.copyWith(color: C.ink)),
          ),
          TextButton(
            onPressed: () => Navigator.pop(dialogContext, true),
            child: Text('删除', style: T.label.copyWith(color: C.danger)),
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
    this.tint,
  });

  final IconData icon;
  final String label;
  final VoidCallback? onTap;
  final bool enabled;
  final Color? tint;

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
              color: enabled ? (tint ?? C.ink) : C.disabled,
            ),
          ),
        ),
      ),
    );
  }
}

class _LayerRow extends StatelessWidget {
  const _LayerRow({
    required this.layer,
    required this.maskEditing,
    required this.selected,
    required this.onTap,
    required this.onToggleVisibility,
  });

  final PaintLayer layer;
  final bool maskEditing;
  final bool selected;
  final VoidCallback? onTap;
  final VoidCallback? onToggleVisibility;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 2),
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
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
              const SizedBox(width: 9),
              _LayerThumbnail(layer: layer),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      layer.name,
                      style: T.label.copyWith(
                        color: layer.canDraw ? C.ink : C.muted,
                      ),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                    if (layer.isBackground)
                      Text('不可绘制', style: T.micro)
                    else if (layer.mask != null)
                      Text(
                        maskEditing ? '蒙版编辑中' : '含蒙版',
                        style: T.micro.copyWith(
                          color: maskEditing ? C.accent : C.muted,
                        ),
                      ),
                  ],
                ),
              ),
              SizedBox(
                width: M.minTouch,
                height: M.minTouch,
                child: onToggleVisibility == null
                    ? const Icon(Icons.lock_outline, size: 18, color: C.disabled)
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

class _LayerThumbnail extends StatelessWidget {
  const _LayerThumbnail({required this.layer});

  final PaintLayer layer;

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
      child: CustomPaint(painter: _ThumbnailPainter(layer)),
    );
  }
}

class _ThumbnailPainter extends CustomPainter {
  const _ThumbnailPainter(this.layer);

  final PaintLayer layer;

  @override
  void paint(Canvas canvas, Size size) {
    final content = layer.content;
    if (content == null) return;
    final rect = Offset.zero & size;

    canvas.save();
    canvas.clipRect(rect);
    canvas.saveLayer(rect, Paint());
    _cover(canvas, content, size);
    if (layer.mask != null) {
      _cover(canvas, layer.mask!, size, blend: BlendMode.dstIn);
    }
    canvas.restore();
    canvas.restore();
  }

  /// 缩略图用 cover 裁切：画布比例和方形缩略图不同，等比填满即可。
  void _cover(
    Canvas canvas,
    ui.Image image,
    Size size, {
    BlendMode blend = BlendMode.srcOver,
  }) {
    final width = image.width.toDouble();
    final height = image.height.toDouble();
    final scale = math.max(size.width / width, size.height / height);
    final dstWidth = width * scale;
    final dstHeight = height * scale;
    canvas.drawImageRect(
      image,
      Rect.fromLTWH(0, 0, width, height),
      Rect.fromLTWH(
        (size.width - dstWidth) / 2,
        (size.height - dstHeight) / 2,
        dstWidth,
        dstHeight,
      ),
      Paint()
        ..blendMode = blend
        ..filterQuality = FilterQuality.medium,
    );
  }

  @override
  bool shouldRepaint(covariant _ThumbnailPainter oldDelegate) =>
      oldDelegate.layer.content != layer.content ||
      oldDelegate.layer.mask != layer.mask;
}
