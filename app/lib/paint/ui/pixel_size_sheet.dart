import 'package:flutter/services.dart';
import 'package:co2/i18n/i18n.dart';
import 'package:co2/ui_kit.dart';

import '../../design/co2_colors.dart';
import '../../design/co2_metrics.dart';
import '../../design/co2_type.dart';
import 'co2_chip.dart';
import 'press_scale.dart';
import 'sheet_title_bar.dart';

/// 像素画分辨率。常用方图一键选，也可以自己填宽高。
Future<Size?> showPixelSizeSheet(BuildContext context) {
  return showModalBottomSheet<Size>(
    context: context,
    isScrollControlled: true,
    useSafeArea: true,
    builder: (_) => const _PixelSizeSheet(),
  );
}

class _PixelSizeSheet extends StatefulWidget {
  const _PixelSizeSheet();

  @override
  State<_PixelSizeSheet> createState() => _PixelSizeSheetState();
}

class _PixelSizeSheetState extends State<_PixelSizeSheet> {
  static const List<int> _common = [128, 512, 1024, 2048, 4096];

  final TextEditingController _width = TextEditingController(text: '128');
  final TextEditingController _height = TextEditingController(text: '128');
  String? _error;

  @override
  void dispose() {
    _width.dispose();
    _height.dispose();
    super.dispose();
  }

  void _select(int size) {
    setState(() {
      _width.text = '$size';
      _height.text = '$size';
      _error = null;
    });
  }

  void _create() {
    final w = int.tryParse(_width.text.trim());
    final h = int.tryParse(_height.text.trim());
    if (w == null || h == null || w < 8 || h < 8 || w > 4096 || h > 4096) {
      setState(() => _error = t('宽高需要在 8–4096 之间'));
      return;
    }
    Navigator.of(context).pop(Size(w.toDouble(), h.toDouble()));
  }

  @override
  Widget build(BuildContext context) {
    final inset = MediaQuery.viewInsetsOf(context).bottom;
    final square = _width.text.trim() == _height.text.trim();
    final preview = int.tryParse(_width.text.trim()) ?? 0;

    return Padding(
      padding: EdgeInsets.fromLTRB(16, 0, 16, 16 + inset),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SheetTitleBar(title: t('自选尺寸')),
          const SizedBox(height: M.sm),
          Wrap(
            spacing: 6,
            runSpacing: 6,
            children: [
              for (final size in _common)
                Co2Chip(
                  label: '$size × $size',
                  active: _width.text.trim() == '$size' &&
                      _height.text.trim() == '$size',
                  onTap: () => _select(size),
                ),
            ],
          ),
          const SizedBox(height: M.md),
          Row(
            children: [
              Expanded(
                child: _NumberField(
                  label: t('宽'),
                  controller: _width,
                  onChanged: () => setState(() => _error = null),
                ),
              ),
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 10),
                child: Text('×', style: T.body),
              ),
              Expanded(
                child: _NumberField(
                  label: t('高'),
                  controller: _height,
                  onChanged: () => setState(() => _error = null),
                ),
              ),
            ],
          ),
          if (_error != null) ...[
            const SizedBox(height: 8),
            Text(
              _error!,
              style: T.caption.copyWith(color: C.danger),
            ),
          ],
          const SizedBox(height: M.md),
          Text(
            square
                ? t('小画布不会自动抗锯齿，适合逐像素上色。')
                : t('非方图像素画也可以，但常见做法是方图。'),
            style: T.caption,
          ),
          const SizedBox(height: M.md),
          PressScale(
            onTap: _create,
            child: Container(
              height: 48,
              alignment: Alignment.center,
              decoration: BoxDecoration(
                color: preview >= 8 ? C.accent : C.field,
                borderRadius: BorderRadius.circular(M.rPill),
              ),
              child: Text(
                t('创建像素画布'),
                style: T.label.copyWith(color: const Color(0xFFFFFFFF)),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _NumberField extends StatelessWidget {
  const _NumberField({
    required this.label,
    required this.controller,
    required this.onChanged,
  });

  final String label;
  final TextEditingController controller;
  final VoidCallback onChanged;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(label, style: T.micro),
        const SizedBox(height: 4),
        TextField(
          controller: controller,
          keyboardType: TextInputType.number,
          inputFormatters: [FilteringTextInputFormatter.digitsOnly],
          onChanged: (_) => onChanged(),
          style: T.value,
          cursorColor: C.accent,
          decoration: InputDecoration(
            isDense: true,
            filled: true,
            fillColor: C.field,
            contentPadding:
                const EdgeInsets.symmetric(horizontal: 12, vertical: 12),
            border: OutlineInputBorder(
              borderRadius: BorderRadius.circular(M.rMd),
              borderSide: BorderSide.none,
            ),
            suffixText: 'px',
            suffixStyle: T.micro,
          ),
        ),
      ],
    );
  }
}
