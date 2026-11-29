import 'dart:math' as math;

import 'package:flutter/foundation.dart';
import 'package:co2/i18n/i18n.dart';
import 'package:co2/ui_kit.dart';

import 'design/co2_colors.dart';
import 'design/corner_square.dart';
import 'ui_scope.dart';
import 'design/co2_metrics.dart';
import 'design/co2_type.dart';
import 'paint/document/document_codec.dart';
import 'paint/document/document_store.dart';
import 'paint/animation/animation_project.dart';
import 'paint/animation/animation_screen.dart';
import 'paint/paint_screen.dart';
import 'settings_screen.dart';
import 'paint/ui/co2_chip.dart';
import 'paint/ui/pixel_size_sheet.dart';
import 'paint/ui/press_scale.dart';

class HomeScreen extends StatefulWidget {
  const HomeScreen({super.key});

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
  List<SavedFile> _recent = const [];
  String? _recentError;

  @override
  void initState() {
    super.initState();
    _loadRecent();
  }

  Future<void> _loadRecent() async {
    try {
      final files = await DocumentStore.list();
      if (!mounted) return;
      setState(() {
        _recent = files;
        _recentError = null;
      });
    } catch (error) {
      debugPrint('CO2 读取本地作品失败：$error');
      if (!mounted) return;
      // 浏览器预览没有本地文件系统，这是预期内的，不弹红字。
      setState(() {
        _recent = const [];
        _recentError = kIsWeb ? null : '$error';
      });
    }
  }

  @override
  Widget build(BuildContext context) => ScreenScope(builder: _build);

  Widget _build(BuildContext context) {
    return Scaffold(
      backgroundColor: C.ground,
      body: SafeArea(
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 720),
            child: ListView(
          padding: const EdgeInsets.fromLTRB(20, 28, 20, 28),
          children: [
            Container(
              padding: const EdgeInsets.all(20),
              decoration: BoxDecoration(
                color: C.chrome,
                border: Border.all(color: C.chromeHairline, width: 1),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text.rich(
                              TextSpan(children: [
                                TextSpan(
                                  text: 'CO',
                                  style: T.display.copyWith(
                                    color: C.onChrome,
                                  ),
                                ),
                                TextSpan(
                                  text: '2',
                                  style: T.display.copyWith(
                                    color: C.accent,
                                  ),
                                ),
                              ]),
                            ),
                            const SizedBox(height: 4),
                            Text(
                              'Canvas of Our Own',
                              style: T.caption.copyWith(
                                color: C.chromeMuted,
                              ),
                            ),
                          ],
                        ),
                      ),
                      _SettingsButton(
                        onTap: () => Navigator.of(context).push(
                          MaterialPageRoute<void>(
                            builder: (_) => const SettingsScreen(),
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: M.lg),
                  _CreateButton(onTap: _showCreateSheet),
                ],
              ),
            ),
            const SizedBox(height: M.lg),
            if (_recentError != null) ...[
              _SectionLabel(t('最近')),
              Text(
                t('读不到本地作品：{error}', {'error': '$_recentError'}),
                style: T.caption.copyWith(color: C.danger),
              ),
            ] else if (_recent.isEmpty) ...[
              _SectionLabel(t('最近')),
              Text(
                t('还没有作品'),
                style: T.caption.copyWith(color: C.disabled),
              ),
            ] else ...[
              _SectionLabel(t('最近')),
              for (final file in _recent) ...[
                _RecentRow(
                  file: file,
                  onTap: () => _openSaved(file),
                  onDelete: () => _deleteSaved(file),
                ),
                const SizedBox(height: 8),
              ],
            ],
          ],
            ),
          ),
        ),
      ),
    );
  }

  Future<void> _startAnimation(Size size) async {
    var fps = 24;
    final picked = await showDialog<int>(
      context: context,
      builder: (dialogContext) => StatefulBuilder(
        builder: (context, setDialogState) => AlertDialog(
          title: Text(t('手书动画'), style: T.title),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(t('帧率'), style: T.caption),
              const SizedBox(height: 8),
              Wrap(
                spacing: 6,
                children: [
                  for (final value in const [12, 24, 30, 60])
                    Co2Chip(
                      label: '$value',
                      active: fps == value,
                      onTap: () => setDialogState(() => fps = value),
                    ),
                ],
              ),
            ],
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(dialogContext),
              child: Text(t('取消'), style: T.label.copyWith(color: C.ink)),
            ),
            TextButton(
              onPressed: () => Navigator.pop(dialogContext, fps),
              child: Text(t('开始'), style: T.label.copyWith(color: C.accent)),
            ),
          ],
        ),
      ),
    );
    if (picked == null || !mounted) return;
    Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => AnimationScreen(
          project: AnimationProject(canvasSize: size, fps: picked),
        ),
      ),
    );
  }

  Future<void> _showCreateSheet() async {
    final choice = await showModalBottomSheet<_CanvasChoice>(
      context: context,
      isScrollControlled: true,
      constraints: const BoxConstraints(maxWidth: 640),
      backgroundColor: C.panel,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(M.rSm)),
      ),
      builder: (_) => _CreateSheet(onAnimation: _startAnimation),
    );
    if (choice == null || !mounted) return;
    if (choice.pixel) {
      await _openPixel();
      return;
    }
    _open(choice.size, choice.name);
  }

  void _open(Size size, String title) {
    Navigator.of(context)
        .push(
          MaterialPageRoute<void>(
            builder: (_) => PaintScreen(canvasSize: size, title: title),
          ),
        )
        .then((_) => _loadRecent());
  }

  Future<void> _openSaved(SavedFile file) async {
    try {
      final bytes = await DocumentStore.read(file.path);
      final document = await DocumentCodec.decode(bytes);
      if (!mounted) return;
      await Navigator.of(context).push(
        MaterialPageRoute<void>(
          builder: (_) => PaintScreen(
            initial: document,
            documentPath: file.path,
            title: document.name,
          ),
        ),
      );
      await _loadRecent();
    } catch (error) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(t('打开失败：{error}', {'error': '$error'}), style: T.body)),
      );
    }
  }

  Future<void> _deleteSaved(SavedFile file) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: Text(t('删除这个作品？'), style: T.title),
        content: Text(t('「{file}」会从设备上移除，不能恢复。', {'file': file.name}), style: T.body),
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
    if (confirmed != true) return;
    await DocumentStore.delete(file.path);
    await _loadRecent();
  }

  Future<void> _openPixel() async {
    final size = await showPixelSizeSheet(context);
    if (size == null || !mounted) return;
    _open(size, t('像素画'));
  }
}

class _CanvasChoice {
  const _CanvasChoice(this.size, this.name, {this.pixel = false});

  final Size size;
  final String name;
  final bool pixel;
}

/// 首页的主入口：只放一个「创作」，画布选项都在弹层里。
class _CreateButton extends StatelessWidget {
  const _CreateButton({required this.onTap});

  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return PressScale(
      onTap: onTap,
      child: Container(
        height: 44,
        padding: const EdgeInsets.symmetric(horizontal: 16),
        decoration: BoxDecoration(
          color: C.accent,
          borderRadius: BorderRadius.circular(M.rSm),
        ),
        child: Row(
          children: [
            Icon(Icons.add, size: 20, color: C.onAccent),
            const SizedBox(width: 10),
            Expanded(
              child: Text(
                t('创作'),
                style: T.button.copyWith(color: C.onAccent),
              ),
            ),
            Icon(Icons.arrow_forward, size: 18, color: C.onAccent),
          ],
        ),
      ),
    );
  }
}

class _CreateSheet extends StatefulWidget {
  const _CreateSheet({required this.onAnimation});

  final Future<void> Function(Size size) onAnimation;

  @override
  State<_CreateSheet> createState() => _CreateSheetState();
}

class _CreateSheetState extends State<_CreateSheet> {
  bool _landscape = false;
  int _tab = 0;

  /// 纸张按 300dpi 换算；A3/A2 降低 dpi 把像素量压在手机能承受的范围内。
  List<({String name, String mm, int w, int h, int dpi})> get _papers => [
        (name: 'A5', mm: '148 × 210', w: 1748, h: 2480, dpi: 300),
        (name: 'A4', mm: '210 × 297', w: 2480, h: 3508, dpi: 300),
        (name: 'A3', mm: '297 × 420', w: 2339, h: 3307, dpi: 200),
        (name: 'A2', mm: '420 × 594', w: 2970, h: 4201, dpi: 150),
        (name: t('明信片'), mm: '148 × 105', w: 1748, h: 1240, dpi: 300),
        (name: t('美国信纸'), mm: '216 × 279', w: 2551, h: 3295, dpi: 300),
        (name: t('水彩纸'), mm: '180 × 260', w: 2126, h: 3071, dpi: 300),
      ];

  List<({String name, String aspect, int w, int h})> get _digital => [
        (name: t('插画'), aspect: '3:4', w: 1080, h: 1440),
        (name: t('方图'), aspect: '1:1', w: 1600, h: 1600),
        (name: t('横插画'), aspect: '4:3', w: 1440, h: 1080),
        (name: t('宽屏'), aspect: '16:9', w: 1920, h: 1080),
      ];

  Size _size(int width, int height) => _landscape
      ? Size(height.toDouble(), width.toDouble())
      : Size(width.toDouble(), height.toDouble());

  Size _screenCanvasSize(BuildContext context) {
    final media = MediaQuery.of(context);
    final dpr = media.devicePixelRatio;
    var width = media.size.width * dpr;
    var height = media.size.height * dpr;
    final longest = math.max(width, height);
    if (longest > 4096) {
      final scale = 4096 / longest;
      width *= scale;
      height *= scale;
    }
    return Size(width.roundToDouble(), height.roundToDouble());
  }

  @override
  Widget build(BuildContext context) {
    final maxHeight = MediaQuery.of(context).size.height * 0.86;
    final screenSize = _screenCanvasSize(context);
    return ConstrainedBox(
      constraints: BoxConstraints(maxHeight: maxHeight),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          const SizedBox(height: 8),
          Container(
            width: 36,
            height: 4,
            decoration: BoxDecoration(
              color: C.hairline,
              borderRadius: BorderRadius.circular(2),
            ),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(20, 12, 12, 0),
            child: Row(
              children: [
                Expanded(child: Text(t('新建画布'), style: T.title)),
                _CloseButton(onTap: () => Navigator.pop(context)),
              ],
            ),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 8, 16, 4),
            child: Row(
              children: [
                for (var i = 0; i < 3; i++) ...[
                  if (i > 0) const SizedBox(width: 6),
                  Co2Chip(
                    label: [t('画布'), t('动画'), t('自定义')][i],
                    active: _tab == i,
                    onTap: () => setState(() => _tab = i),
                  ),
                ],
              ],
            ),
          ),
          Flexible(
            child: ListView(
              padding: const EdgeInsets.fromLTRB(16, 8, 16, 24),
              children: [
                if (_tab == 0) ...[
                  _ScreenCanvasCard(
                    size: screenSize,
                    onTap: () => Navigator.pop(
                      context,
                      _CanvasChoice(screenSize, t('屏幕画布')),
                    ),
                  ),
                  const SizedBox(height: M.md),
                  Row(
                    children: [
                      Expanded(child: _SectionLabel(t('纸张'))),
                      _OrientationToggle(
                        landscape: _landscape,
                        onChanged: (value) => setState(() => _landscape = value),
                      ),
                    ],
                  ),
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
                          onTap: () => Navigator.pop(
                            context,
                            _CanvasChoice(
                              _size(paper.w, paper.h),
                              paper.name,
                            ),
                          ),
                        ),
                    ],
                  ),
                  const SizedBox(height: M.lg),
                  _SectionLabel(t('数字')),
                  GridView.count(
                    crossAxisCount: 2,
                    shrinkWrap: true,
                    physics: const NeverScrollableScrollPhysics(),
                    childAspectRatio: 1.45,
                    mainAxisSpacing: 10,
                    crossAxisSpacing: 10,
                    children: [
                      for (final item in _digital)
                        _DigitalCard(
                          name: item.name,
                          aspect: item.aspect,
                          size: Size(item.w.toDouble(), item.h.toDouble()),
                          onTap: () => Navigator.pop(
                            context,
                            _CanvasChoice(
                              Size(item.w.toDouble(), item.h.toDouble()),
                              item.name,
                            ),
                          ),
                        ),
                    ],
                  ),
                ],
                if (_tab == 1) ...[
                  _AnimationCard(
                    onTap: () {
                      final size = screenSize;
                      Navigator.pop(context);
                      widget.onAnimation(size);
                    },
                  ),
                ],
                if (_tab == 2) ...[
                  _SectionLabel(t('自选尺寸')),
                  _PixelCard(
                    onTap: () => Navigator.pop(
                      context,
                      const _CanvasChoice(Size(64, 64), '', pixel: true),
                    ),
                  ),
                  const SizedBox(height: M.md),
                  Wrap(
                    spacing: 6,
                    runSpacing: 6,
                    children: [
                      for (final size in const [
                        Size(1024, 1024),
                        Size(2048, 2048),
                        Size(1920, 1080),
                        Size(1080, 1920),
                        Size(3840, 2160),
                      ])
                        Co2Chip(
                          label: '${size.width.round()} × ${size.height.round()}',
                          active: false,
                          onTap: () => Navigator.pop(
                            context,
                            _CanvasChoice(size, t('自选尺寸')),
                          ),
                        ),
                    ],
                  ),
                ],
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _AnimationCard extends StatelessWidget {
  const _AnimationCard({required this.onTap});

  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return PressScale(
      onTap: onTap,
      child: Container(
        height: 64,
        padding: const EdgeInsets.symmetric(horizontal: 14),
        decoration: BoxDecoration(
          color: C.field,
          borderRadius: BorderRadius.circular(M.rLg),
          border: Border.all(color: C.hairlineSoft, width: 1),
        ),
        child: Row(
          children: [
            Icon(Icons.movie_outlined, size: 20, color: C.accent),
            const SizedBox(width: 12),
            Expanded(
              child: Text(t('手书动画'), style: T.label),
            ),
            Icon(Icons.chevron_right, size: 20, color: C.muted),
          ],
        ),
      ),
    );
  }
}

class _ScreenCanvasCard extends StatelessWidget {
  const _ScreenCanvasCard({required this.size, required this.onTap});

  final Size size;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return PressScale(
      onTap: onTap,
      child: Container(
        height: 64,
        padding: const EdgeInsets.symmetric(horizontal: 14),
        decoration: BoxDecoration(
          color: C.raised,
          borderRadius: BorderRadius.circular(M.rSm),
          border: Border.all(color: C.hairline, width: 1),
        ),
        child: Row(
          children: [
            const CornerSquare(size: 12),
            const SizedBox(width: 10),
            Icon(Icons.phone_iphone, size: 20, color: C.accent),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(t('屏幕画布'), style: T.label),
                  Text(
                    '${size.width.round()} × ${size.height.round()}',
                    style: T.micro,
                  ),
                ],
              ),
            ),
            Icon(Icons.chevron_right, size: 20, color: C.muted),
          ],
        ),
      ),
    );
  }
}

class _CloseButton extends StatelessWidget {
  const _CloseButton({required this.onTap});

  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return PressScale(
      onTap: onTap,
      child: Container(
        width: 36,
        height: 36,
        decoration: BoxDecoration(
          color: C.field,
          borderRadius: BorderRadius.circular(M.rSm),
          border: Border.all(color: C.hairline, width: 1),
        ),
        child: Icon(Icons.close, size: 18, color: C.muted),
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
      padding: const EdgeInsets.only(bottom: M.xs),
      child: Row(
        children: [
          const CornerSquare(size: 12),
          const SizedBox(width: 8),
          Text(text, style: T.micro.copyWith(color: C.muted)),
        ],
      ),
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
          label: t('竖'),
          active: !landscape,
          onTap: () => onChanged(false),
        ),
        const SizedBox(width: 6),
        Co2Chip(
          label: t('横'),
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
          color: C.raised,
          borderRadius: BorderRadius.circular(M.rSm),
          border: Border.all(color: C.hairline, width: 1),
        ),
        child: Stack(
          children: [
            child,
            const Positioned(top: 0, left: 0, child: CornerSquare(size: 12)),
          ],
        ),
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
        // 浅色模式下白纸和白卡片同色，需要一圈发丝线才分得开。
        border: Border.all(color: C.hairlineSoft, width: 1),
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
                Text(name, style: T.label, maxLines: 1, overflow: TextOverflow.ellipsis),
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
          Text(name, style: T.label, maxLines: 1, overflow: TextOverflow.ellipsis),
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
          color: C.field,
          borderRadius: BorderRadius.circular(M.rLg),
          border: Border.all(color: C.hairlineSoft, width: 1),
        ),
        child: Row(
          children: [
            Icon(Icons.grid_on, size: 20, color: C.accent),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(t('像素画'), style: T.label),
                  Text(t('自选分辨率 · 8–2048'), style: T.micro),
                ],
              ),
            ),
            Icon(Icons.chevron_right, size: 20, color: C.muted),
          ],
        ),
      ),
    );
  }
}

class _RecentRow extends StatelessWidget {
  const _RecentRow({
    required this.file,
    required this.onTap,
    required this.onDelete,
  });

  final SavedFile file;
  final VoidCallback onTap;
  final VoidCallback onDelete;

  @override
  Widget build(BuildContext context) {
    return PressScale(
      onTap: onTap,
      onLongPress: onDelete,
      child: Container(
        height: 64,
        padding: const EdgeInsets.symmetric(horizontal: 10),
        decoration: BoxDecoration(
          color: C.raised,
          borderRadius: BorderRadius.circular(M.rSm),
          border: Border.all(color: C.hairline, width: 1),
        ),
        child: Row(
          children: [
            Container(
              width: 44,
              height: 44,
              clipBehavior: Clip.antiAlias,
              decoration: BoxDecoration(
                color: C.paper,
                borderRadius: BorderRadius.circular(M.rXs),
              ),
              child: file.thumb == null
                  ? null
                  : Image.memory(
                      file.thumb!,
                      fit: BoxFit.cover,
                      gaplessPlayback: true,
                    ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    file.name,
                    style: T.label,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                  Text(
                    '${_formatTime(file.updated)} · ${_formatSize(file.size)}',
                    style: T.micro,
                  ),
                ],
              ),
            ),
            Icon(Icons.chevron_right, size: 18, color: C.muted),
            const SizedBox(width: 6),
          ],
        ),
      ),
    );
  }
}

String _formatTime(DateTime time) {
  String two(int value) => value.toString().padLeft(2, '0');
  return '${time.month}/${time.day} ${two(time.hour)}:${two(time.minute)}';
}

String _formatSize(int bytes) {
  if (bytes < 1024) return '$bytes B';
  if (bytes < 1024 * 1024) return '${(bytes / 1024).toStringAsFixed(0)} KB';
  return '${(bytes / (1024 * 1024)).toStringAsFixed(1)} MB';
}

class _SettingsButton extends StatelessWidget {
  const _SettingsButton({required this.onTap});

  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return PressScale(
      onTap: onTap,
      child: Container(
        width: 44,
        height: 44,
        decoration: BoxDecoration(
          color: Colors.transparent,
          borderRadius: BorderRadius.circular(M.rSm),
          border: Border.all(color: C.chromeHairline, width: 1),
        ),
        child: Icon(
          Icons.settings_outlined,
          size: 20,
          color: C.onChrome,
        ),
      ),
    );
  }
}
