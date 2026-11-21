import 'package:material_ui/material_ui.dart';

import 'design/co2_colors.dart';
import 'design/co2_metrics.dart';
import 'design/co2_type.dart';
import 'paint/paint_screen.dart';
import 'paint/ui/press_scale.dart';

class CanvasPreset {
  const CanvasPreset({
    required this.name,
    required this.hint,
    required this.size,
    this.pixel = false,
  });

  final String name;
  final String hint;
  final Size size;
  final bool pixel;
}

const List<CanvasPreset> _presets = [
  CanvasPreset(name: '插画', hint: '3:4 · 1080 × 1440', size: Size(1080, 1440)),
  CanvasPreset(name: '方图', hint: '1:1 · 1600 × 1600', size: Size(1600, 1600)),
  CanvasPreset(name: '竖屏', hint: '9:16 · 1080 × 1920', size: Size(1080, 1920)),
  CanvasPreset(
    name: '像素画',
    hint: '128 × 128 · 小画布',
    size: Size(128, 128),
    pixel: true,
  ),
];

class HomeScreen extends StatelessWidget {
  const HomeScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: C.ground,
      body: SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(20, 32, 20, 20),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text.rich(
                TextSpan(children: [
                  TextSpan(text: 'CO', style: T.display),
                  TextSpan(
                    text: '2',
                    style: T.display.copyWith(color: C.accent),
                  ),
                ]),
              ),
              const SizedBox(height: 4),
              Text(
                'Canvas of Our Own',
                style: T.caption.copyWith(letterSpacing: 0.4),
              ),
              const SizedBox(height: M.xl),
              const Text('新建画布', style: T.title),
              const SizedBox(height: M.sm),
              Expanded(
                child: GridView.count(
                  crossAxisCount: 2,
                  mainAxisSpacing: M.sm,
                  crossAxisSpacing: M.sm,
                  childAspectRatio: 1.08,
                  children: [
                    for (final preset in _presets)
                      _PresetCard(
                        preset: preset,
                        onTap: () => _open(context, preset),
                      ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  void _open(BuildContext context, CanvasPreset preset) {
    Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => PaintScreen(
          canvasSize: preset.size,
          title: preset.name,
        ),
      ),
    );
  }
}

class _PresetCard extends StatelessWidget {
  const _PresetCard({required this.preset, required this.onTap});

  final CanvasPreset preset;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return PressScale(
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.all(14),
        decoration: BoxDecoration(
          color: C.panel,
          borderRadius: BorderRadius.circular(M.rLg),
          border: Border.all(color: C.hairlineSoft, width: 1),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Expanded(
              child: Center(
                child: AspectRatio(
                  aspectRatio: preset.size.width / preset.size.height,
                  child: Container(
                    decoration: BoxDecoration(
                      color: C.paper,
                      borderRadius: BorderRadius.circular(M.rXs),
                    ),
                  ),
                ),
              ),
            ),
            const SizedBox(height: M.sm),
            Row(
              children: [
                Text(preset.name, style: T.label),
                if (preset.pixel) ...[
                  const SizedBox(width: 6),
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 6,
                      vertical: 1,
                    ),
                    decoration: BoxDecoration(
                      color: C.accent.withValues(alpha: 0.16),
                      borderRadius: BorderRadius.circular(M.rXs),
                    ),
                    child: Text(
                      '像素',
                      style: T.micro.copyWith(color: C.accent),
                    ),
                  ),
                ],
              ],
            ),
            const SizedBox(height: 2),
            Text(preset.hint, style: T.micro),
          ],
        ),
      ),
    );
  }
}
