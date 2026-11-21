import 'package:material_ui/material_ui.dart';

import 'design/co2_colors.dart';
import 'design/co2_metrics.dart';
import 'design/co2_type.dart';
import 'paint/paint_screen.dart';
import 'paint/ui/co2_chip.dart';
import 'paint/ui/pixel_size_sheet.dart';
import 'paint/ui/press_scale.dart';

class HomeScreen extends StatefulWidget {
  const HomeScreen({super.key});

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
  bool _landscape = false;

  /// 纸张按 300dpi 换算；A3/A2 降低 dpi 把像素量压在手机能承受的范围内。
  static const List<({String name, String mm, int w, int h, int dpi})> _papers = [
    (name: 'A5', mm: '148 × 210', w: 1748, h: 2480, dpi: 300),
    (name: 'A4', mm: '210 × 297', w: 2480, h: 3508, dpi: 300),
    (name: 'A3', mm: '297 × 420', w: 2339, h: 3307, dpi: 200),
    (name: 'A2', mm: '420 × 594', w: 2970, h: 4201, dpi: 150),
  ];

  static const List<({String name, String aspect, int w, int h})> _digital = [
    (name: '插画', aspect: '3:4', w: 1080, h: 1440),
    (name: '方图', aspect: '1:1', w: 1600, h: 1600),
    (name: '屏幕', aspect: '9:16', w: 1080, h: 1920),
  ];

  Size _size(int width, int height) => _landscape
      ? Size(height.toDouble(), width.toDouble())
      : Size(width.toDouble(), height.toDouble());

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: C.ground,
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.fromLTRB(20, 28, 20, 28),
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
            Row(
              children: [
                const Text('新建画布', style: T.title),
                const Spacer(),
                _OrientationToggle(
                  landscape: _landscape,
                  onChanged: (value) => setState(() => _landscape = value),
                ),
              ],
            ),
            const SizedBox(height: M.md),
            const _SectionLabel('纸张'),
            GridView.count(
              crossAxisCount: 2,
              shrinkWrap: true,
              physics: const NeverScrollableScrollPhysics(),
              childAspectRatio: 2.05,
              mainAxisSpacing: 10,
              crossAxisSpacing: 10,
              children: [
                for (final paper in _papers)
                  _PaperCard(
                    name: paper.name,
                    mm: paper.mm,
                    dpi: paper.dpi,
                    size: _size(paper.w, paper.h),
                    onTap: () => _open(_size(paper.w, paper.h), paper.name),
                  ),
              ],
            ),
            const SizedBox(height: M.lg),
            const _SectionLabel('数字'),
            SizedBox(
              height: 132,
              child: Row(
                children: [
                  for (var i = 0; i < _digital.length; i++) ...[
                    if (i > 0) const SizedBox(width: 10),
                    Expanded(
                      child: _DigitalCard(
                        name: _digital[i].name,
                        aspect: _digital[i].aspect,
                        size: _size(_digital[i].w, _digital[i].h),
                        onTap: () => _open(
                          _size(_digital[i].w, _digital[i].h),
                          _digital[i].name,
                        ),
                      ),
                    ),
                  ],
                ],
              ),
            ),
            const SizedBox(height: M.lg),
            const _SectionLabel('像素'),
            _PixelCard(onTap: _openPixel),
            const SizedBox(height: M.md),
            Text(
              '纸张按 300dpi 换算；A3 / A2 降低 dpi，保证手机内存撑得住。',
              style: T.micro.copyWith(color: C.disabled),
            ),
          ],
        ),
      ),
    );
  }

  void _open(Size size, String title) {
    Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => PaintScreen(canvasSize: size, title: title),
      ),
    );
  }

  Future<void> _openPixel() async {
    final size = await showPixelSizeSheet(context);
    if (size == null || !mounted) return;
    _open(size, '像素画');
  }
}

class _SectionLabel extends StatelessWidget {
  const _SectionLabel(this.text);

  final String text;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: M.xs),
      child: Text(text, style: T.micro.copyWith(color: C.disabled)),
    );
  }
}

class _OrientationToggle extends StatelessWidget {
  const _OrientationToggle({required this.landscape, required this.onChanged});

  final bool landscape;
  final ValueChanged<bool> onChanged;

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Co2Chip(
          label: '竖',
          active: !landscape,
          onTap: () => onChanged(false),
        ),
        const SizedBox(width: 6),
        Co2Chip(
          label: '横',
          active: landscape,
          onTap: () => onChanged(true),
        ),
      ],
    );
  }
}

class _CardShell extends StatelessWidget {
  const _CardShell({required this.child, required this.onTap});

  final Widget child;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return PressScale(
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.all(10),
        decoration: BoxDecoration(
          color: C.panel,
          borderRadius: BorderRadius.circular(M.rLg),
          border: Border.all(color: C.hairlineSoft, width: 1),
        ),
        child: child,
      ),
    );
  }
}

class _PaperPreview extends StatelessWidget {
  const _PaperPreview();

  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: BoxDecoration(
        color: C.paper,
        borderRadius: BorderRadius.circular(M.rXs),
      ),
    );
  }
}

class _PaperCard extends StatelessWidget {
  const _PaperCard({
    required this.name,
    required this.mm,
    required this.dpi,
    required this.size,
    required this.onTap,
  });

  final String name;
  final String mm;
  final int dpi;
  final Size size;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return _CardShell(
      onTap: onTap,
      child: Row(
        children: [
          SizedBox(
            width: 30,
            child: Center(
              child: AspectRatio(
                aspectRatio: size.width / size.height,
                child: const _PaperPreview(),
              ),
            ),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(name, style: T.label),
                Text('$mm mm', style: T.micro),
                Text(
                  '${size.width.round()} × ${size.height.round()}',
                  style: T.micro,
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _DigitalCard extends StatelessWidget {
  const _DigitalCard({
    required this.name,
    required this.aspect,
    required this.size,
    required this.onTap,
  });

  final String name;
  final String aspect;
  final Size size;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return _CardShell(
      onTap: onTap,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Expanded(
            child: Center(
              child: AspectRatio(
                aspectRatio: size.width / size.height,
                child: const _PaperPreview(),
              ),
            ),
          ),
          const SizedBox(height: 8),
          Text(name, style: T.label),
          Text(
            '$aspect · ${size.width.round()}×${size.height.round()}',
            style: T.micro,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
          ),
        ],
      ),
    );
  }
}

class _PixelCard extends StatelessWidget {
  const _PixelCard({required this.onTap});

  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return PressScale(
      onTap: onTap,
      child: Container(
        height: 64,
        padding: const EdgeInsets.symmetric(horizontal: 14),
        decoration: BoxDecoration(
          color: C.panel,
          borderRadius: BorderRadius.circular(M.rLg),
          border: Border.all(color: C.hairlineSoft, width: 1),
        ),
        child: Row(
          children: [
            const Icon(Icons.grid_on, size: 20, color: C.accent),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text('像素画', style: T.label),
                  Text('自选分辨率 · 8–2048', style: T.micro),
                ],
              ),
            ),
            const Icon(Icons.chevron_right, size: 20, color: C.muted),
          ],
        ),
      ),
    );
  }
}
