import 'dart:math' as math;

import 'package:co2/i18n/i18n.dart';
import 'package:co2/ui_kit.dart';

import '../../design/co2_colors.dart';
import '../../design/co2_metrics.dart';
import '../../design/co2_type.dart';
import '../model/text_op.dart';
import 'co2_chip.dart';
import 'co2_slider.dart';
import 'press_scale.dart';
import 'sheet_title_bar.dart';

/// 文字编辑面板。返回 null 表示取消；返回 TextOp 表示新增或改完。
Future<TextOp?> showTextSheet(
  BuildContext context, {
  required Size canvasSize,
  required Color color,
  TextOp? initial,
  Offset? at,
  VoidCallback? onDelete,
}) {
  return showModalBottomSheet<TextOp>(
    context: context,
    isScrollControlled: true,
    useSafeArea: true,
    builder: (_) => _TextSheet(
      canvasSize: canvasSize,
      color: color,
      initial: initial,
      at: at,
      onDelete: onDelete,
    ),
  );
}

class _TextSheet extends StatefulWidget {
  const _TextSheet({
    required this.canvasSize,
    required this.color,
    this.initial,
    this.at,
    this.onDelete,
  });

  final Size canvasSize;
  final Color color;
  final TextOp? initial;
  final Offset? at;
  final VoidCallback? onDelete;

  @override
  State<_TextSheet> createState() => _TextSheetState();
}

class _TextSheetState extends State<_TextSheet> {
  late final TextEditingController _text;
  late TextOp _draft;

  @override
  void initState() {
    super.initState();
    final initial = widget.initial;
    _text = TextEditingController(text: initial?.text ?? '');
    _draft = initial ??
        TextOp(
          id: 'text-${DateTime.now().microsecondsSinceEpoch}',
          text: '',
          position: widget.at ??
              Offset(
                widget.canvasSize.width * 0.12,
                widget.canvasSize.height * 0.42,
              ),
          width: widget.canvasSize.width * 0.76,
          fontSize: math.max(28, widget.canvasSize.shortestSide * 0.075),
          color: widget.color,
          align: TextAlign.center,
        );
    _text.addListener(_syncText);
  }

  @override
  void dispose() {
    _text.removeListener(_syncText);
    _text.dispose();
    super.dispose();
  }

  void _syncText() {
    setState(() => _draft = _draft.copyWith(text: _text.text));
  }

  void _save() {
    final trimmed = _text.text.trimRight();
    if (trimmed.trim().isEmpty) {
      Navigator.pop(context);
      return;
    }
    var result = _draft.copyWith(text: trimmed);
    if (widget.initial == null && widget.at == null) {
      // 从工具面板新建时按内容高度居中，避免文字从画布边缘开始。
      final size = result.measure(widget.canvasSize);
      result = result.copyWith(
        position: Offset(
          result.position.dx,
          (widget.canvasSize.height - size.height) / 2,
        ),
      );
    }
    Navigator.pop(context, result);
  }

  Widget _row(String label, Widget child, {String? value}) {
    return Row(
      children: [
        SizedBox(width: 52, child: Text(label, style: T.caption)),
        Expanded(child: child),
        SizedBox(
          width: 54,
          child: Text(
            value ?? '',
            style: T.value,
            textAlign: TextAlign.right,
          ),
        ),
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    final family = _draft.family;
    final effect = _draft.effect;
    return Padding(
      padding: EdgeInsets.only(bottom: MediaQuery.viewInsetsOf(context).bottom),
      child: ConstrainedBox(
        constraints: BoxConstraints(
          maxHeight: MediaQuery.sizeOf(context).height * 0.86,
        ),
        child: SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(16, 0, 16, 20),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              SheetTitleBar(
                title: t('文字'),
                trailing: widget.initial == null
                    ? null
                    : PressScale(
                        onTap: () {
                          Navigator.pop(context);
                          widget.onDelete?.call();
                        },
                        child: Padding(
                          padding: const EdgeInsets.symmetric(horizontal: 6),
                          child: Text(
                            t('删除'),
                            style: T.button.copyWith(color: C.danger),
                          ),
                        ),
                      ),
              ),
              const SizedBox(height: M.sm),
              SizedBox(
                height: 132,
                child: DecoratedBox(
                  decoration: BoxDecoration(
                    color: C.paper,
                    borderRadius: BorderRadius.circular(M.rMd),
                    border: Border.all(color: C.hairline, width: 1),
                  ),
                  child: CustomPaint(
                    painter: _TextPreviewPainter(
                      op: _draft,
                      canvasSize: widget.canvasSize,
                    ),
                  ),
                ),
              ),
              const SizedBox(height: M.sm),
              TextField(
                controller: _text,
                autofocus: widget.initial == null,
                minLines: 2,
                maxLines: 5,
                style: T.body,
                decoration: InputDecoration(
                  hintText: t('输入文字'),
                  hintStyle: T.caption,
                  filled: true,
                  fillColor: C.field,
                  border: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(M.rMd),
                    borderSide: BorderSide.none,
                  ),
                ),
              ),
              const SizedBox(height: M.sm),
              _row(
                t('字号'),
                Co2Slider(
                  value: _draft.fontSize,
                  min: 12,
                  max: 300,
                  height: 34,
                  onChanged: (v) => setState(
                    () => _draft = _draft.copyWith(fontSize: v.roundToDouble()),
                  ),
                ),
                value: '${_draft.fontSize.round()}',
              ),
              _row(
                t('透明度'),
                Co2Slider(
                  value: _draft.opacity,
                  min: 0.05,
                  max: 1,
                  height: 34,
                  onChanged: (v) =>
                      setState(() => _draft = _draft.copyWith(opacity: v)),
                ),
                value: '${(_draft.opacity * 100).round()}%',
              ),
              _row(
                t('旋转'),
                Co2Slider(
                  value: _draft.rotation * 180 / math.pi,
                  min: -180,
                  max: 180,
                  height: 34,
                  onChanged: (v) => setState(
                    () => _draft = _draft.copyWith(
                      rotation: v * math.pi / 180,
                    ),
                  ),
                ),
                value: '${(_draft.rotation * 180 / math.pi).round()}°',
              ),
              _row(
                t('字距'),
                Co2Slider(
                  value: _draft.letterSpacing,
                  min: -4,
                  max: 30,
                  height: 34,
                  onChanged: (v) =>
                      setState(() => _draft = _draft.copyWith(letterSpacing: v)),
                ),
                value: '${_draft.letterSpacing.round()}',
              ),
              const SizedBox(height: M.sm),
              Text(t('字体'), style: T.label),
              const SizedBox(height: M.xs),
              Wrap(
                spacing: 6,
                runSpacing: 6,
                children: [
                  for (final item in TextFamily.values)
                    Co2Chip(
                      label: item.label,
                      active: family == item,
                      onTap: () =>
                          setState(() => _draft = _draft.copyWith(family: item)),
                    ),
                  Co2Chip(
                    label: t('粗体'),
                    active: _draft.bold,
                    onTap: () => setState(
                      () => _draft = _draft.copyWith(bold: !_draft.bold),
                    ),
                  ),
                  Co2Chip(
                    label: t('斜体'),
                    active: _draft.italic,
                    onTap: () => setState(
                      () => _draft = _draft.copyWith(italic: !_draft.italic),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: M.sm),
              Text(t('对齐'), style: T.label),
              const SizedBox(height: M.xs),
              Wrap(
                spacing: 6,
                runSpacing: 6,
                children: [
                  for (final item in [
                    (TextAlign.left, t('左')),
                    (TextAlign.center, t('中')),
                    (TextAlign.right, t('右')),
                  ])
                    Co2Chip(
                      label: item.$2,
                      active: _draft.align == item.$1,
                      onTap: () => setState(
                        () => _draft = _draft.copyWith(align: item.$1),
                      ),
                    ),
                ],
              ),
              const SizedBox(height: M.sm),
              Text(t('效果'), style: T.label),
              const SizedBox(height: M.xs),
              Wrap(
                spacing: 6,
                runSpacing: 6,
                children: [
                  for (final item in TextEffect.values)
                    Co2Chip(
                      label: item.label,
                      active: effect == item,
                      onTap: () => setState(
                        () => _draft = _draft.copyWith(effect: item),
                      ),
                    ),
                ],
              ),
              const SizedBox(height: M.md),
              SizedBox(
                height: 48,
                child: PressScale(
                  onTap: _save,
                  child: Container(
                    alignment: Alignment.center,
                    decoration: BoxDecoration(
                      color: C.accent,
                      borderRadius: BorderRadius.circular(M.rSm),
                    ),
                    child: Text(
                      t('完成'),
                      style: T.button.copyWith(color: C.onAccent),
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _TextPreviewPainter extends CustomPainter {
  _TextPreviewPainter({required this.op, required this.canvasSize});

  final TextOp op;
  final Size canvasSize;

  @override
  void paint(Canvas canvas, Size size) {
    canvas.drawRect(Offset.zero & size, Paint()..color = C.paper);
    if (op.text.trim().isEmpty) return;
    final bounds = op.rotatedBounds(canvasSize);
    if (bounds.width <= 0 || bounds.height <= 0) return;
    final scale = math.min(
      (size.width - 24) / bounds.width,
      (size.height - 24) / bounds.height,
    );
    canvas.save();
    canvas.translate(12, 12);
    canvas.scale(scale.clamp(0.05, 1.2));
    canvas.translate(-bounds.left, -bounds.top);
    op.paint(canvas, canvasSize);
    canvas.restore();
  }

  @override
  bool shouldRepaint(covariant _TextPreviewPainter old) =>
      old.op != op || old.canvasSize != canvasSize;
}
