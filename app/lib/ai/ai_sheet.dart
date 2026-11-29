import 'dart:convert';

import 'package:co2/ui_kit.dart';
import 'package:co2/i18n/i18n.dart';

import '../design/co2_colors.dart';
import '../design/co2_metrics.dart';
import '../design/co2_type.dart';
import '../paint/engine/paint_controller.dart';
import '../paint/ui/co2_chip.dart';
import '../paint/ui/press_scale.dart';
import '../paint/ui/sheet_title_bar.dart';
import 'ai_client.dart';
import 'ai_prefs.dart';
import 'ai_provider.dart';
import 'ai_settings_screen.dart';

Future<void> showAiSheet(
  BuildContext context,
  PaintController controller, {
  Map<String, Object?>? extraContext,
}) {
  return showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    useSafeArea: true,
    builder: (sheetContext) => SizedBox(
      height: MediaQuery.sizeOf(sheetContext).height * 0.88,
      child: _AiSheet(controller: controller, extraContext: extraContext),
    ),
  );
}

class _ChatMessage {
  _ChatMessage(this.text, {required this.user, this.error = false});

  final String text;
  final bool user;
  final bool error;
}

class _AiSheet extends StatefulWidget {
  const _AiSheet({required this.controller, this.extraContext});

  final PaintController controller;
  final Map<String, Object?>? extraContext;

  @override
  State<_AiSheet> createState() => _AiSheetState();
}

class _AiSheetState extends State<_AiSheet> {
  final TextEditingController _input = TextEditingController();
  final ScrollController _scroll = ScrollController();
  final List<_ChatMessage> _messages = [
    _ChatMessage(
      t('我可以读取图层、笔迹坐标、选区和动画帧参数，给你构图、笔刷或走路循环的建议。我不会读取像素，也不会替你画。'),
      user: false,
    ),
  ];
  bool _busy = false;

  @override
  void dispose() {
    _input.dispose();
    _scroll.dispose();
    super.dispose();
  }

  Map<String, Object?> get _context => {
        ...widget.controller.aiContext(),
        if (widget.extraContext != null) ...widget.extraContext!,
      };

  String get _summary {
    final context = widget.controller.aiContext();
    final layers = context['layers'] as List? ?? const [];
    final strokes = context['totalStrokes'] ?? 0;
    final selection = context['selection'] != null ? ' · ${t('有套索')}' : '';
    final animation = widget.extraContext?['animation'] as Map?;
    final frames =
        animation == null ? '' : ' · ${animation['frameCount']} ${t('帧')}';
    return '${layers.length} ${t('图层')} · $strokes ${t('笔画')}'
        '$selection$frames';
  }

  Future<void> _openSettings() async {
    await Navigator.of(context).push<void>(
      MaterialPageRoute<void>(
        builder: (_) => const AiSettingsScreen(),
      ),
    );
    if (mounted) setState(() {});
  }

  Future<void> _send([String? preset]) async {
    if (_busy) return;
    final text = (preset ?? _input.text).trim();
    if (text.isEmpty) return;
    _input.clear();
    final config = AiPrefs.config.value;
    final provider = aiProviderById(config.providerId);
    if (!config.configured) {
      setState(() {
        _messages.add(_ChatMessage(
          '还没有配置模型。先点右上角「模型设置」填写供应商、模型和 API Key。',
          user: false,
          error: true,
        ));
      });
      return;
    }
    if ((provider?.needsKey ?? true) && AiSession.apiKey.trim().isEmpty) {
      setState(() {
        _messages.add(_ChatMessage(
          'API Key 为空。点右上角「模型设置」填入 Key；Ollama 本地模型可以留空。',
          user: false,
          error: true,
        ));
      });
      return;
    }
    if (!AiClient.supported) {
      setState(() {
        _messages.add(_ChatMessage(
          '网页端受浏览器 CORS 限制，AI 面板在 Android/桌面端使用。',
          user: false,
          error: true,
        ));
      });
      return;
    }

    setState(() {
      _busy = true;
      _messages.add(_ChatMessage(text, user: true));
    });
    _scrollToEnd();
    final system = '''
你是 CO2 的绘画/动画助手。你只接收矢量的图层、笔迹坐标、选区、帧和 hold 参数，不接收图像。
你的职责是辅助画手：给构图、笔刷、图层组织、动画节奏的具体建议和参数。
不要声称会直接生成画面或替代画手。不要要求上传图片。
如果用户问走路循环，给出帧数、关键姿态、停顿、位移/旋转角度和每帧的绘制顺序；参数要能用坐标和角度描述。
回答用用户使用的语言，尽量短、具体、可执行。
''';
    final payload = StringBuffer()
      ..writeln('画布参数（只有坐标和元数据，没有像素）：')
      ..writeln(jsonEncode(_context))
      ..writeln()
      ..writeln('用户请求：')
      ..writeln(text);
    try {
      final reply = await AiClient.complete(
        config: config,
        apiKey: AiSession.apiKey,
        system: system,
        user: payload.toString(),
      );
      if (!mounted) return;
      setState(() {
        _messages.add(_ChatMessage(reply, user: false));
        _busy = false;
      });
      _scrollToEnd();
    } catch (error) {
      if (!mounted) return;
      setState(() {
        _messages.add(_ChatMessage(t('AI 请求失败：{error}', {'error': '$error'}),
            user: false, error: true));
        _busy = false;
      });
      _scrollToEnd();
    }
  }

  void _scrollToEnd() {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!_scroll.hasClients) return;
      _scroll.animateTo(
        _scroll.position.maxScrollExtent,
        duration: const Duration(milliseconds: 200),
        curve: Curves.easeOut,
      );
    });
  }

  @override
  Widget build(BuildContext context) {
    final config = AiPrefs.config.value;
    final provider = aiProviderById(config.providerId);
    final summary = _summary;
    return AnimatedPadding(
      duration: const Duration(milliseconds: 160),
      padding: EdgeInsets.only(bottom: MediaQuery.viewInsetsOf(context).bottom),
      child: Padding(
        padding: const EdgeInsets.fromLTRB(16, 0, 16, 12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            SheetTitleBar(
              title: t('AI 助手'),
              trailing: PressScale(
                onTap: _openSettings,
                child: Text(
                  t('模型设置'),
                  style: T.button.copyWith(color: C.accent),
                ),
              ),
            ),
            Row(
              children: [
                Expanded(
                  child: Text(
                    provider == null
                        ? t('未配置模型')
                        : '${provider.name} · ${config.model}',
                    style: T.caption,
                  ),
                ),
                Text(summary, style: T.micro),
              ],
            ),
            const SizedBox(height: M.xs),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
              decoration: BoxDecoration(
                color: C.field,
                border: Border.all(color: C.hairline, width: 1),
              ),
              child: Text(
                t('只读取坐标与图层参数，不读取像素；AI 只给建议，不改画。'),
                style: T.caption,
              ),
            ),
            const SizedBox(height: M.xs),
            Wrap(
              spacing: 4,
              runSpacing: 4,
              children: [
                Co2Chip(
                  label: t('分析画面'),
                  active: false,
                  onTap: () => _send(
                    '请分析当前图层结构、构图和下一笔最值得修改的地方，给出具体步骤。',
                  ),
                ),
                Co2Chip(
                  label: t('走路循环'),
                  active: false,
                  onTap: () => _send(
                    '请基于当前画布/动画参数，给出一个简单的走路循环：帧数、每帧关键姿态、hold、位移和旋转角度。不要生成图像。',
                  ),
                ),
                Co2Chip(
                  label: t('检查动画节奏'),
                  active: false,
                  onTap: () => _send(
                    '请检查当前动画的帧数、fps、hold 和节奏，指出哪里会显得卡顿，并给出调整建议。',
                  ),
                ),
              ],
            ),
            const SizedBox(height: M.xs),
            Expanded(
              child: Container(
                decoration: BoxDecoration(
                  color: C.raised,
                  border: Border.all(color: C.hairline, width: 1),
                ),
                child: ListView.builder(
                  controller: _scroll,
                  padding: const EdgeInsets.all(10),
                  itemCount: _messages.length,
                  itemBuilder: (context, index) {
                    final message = _messages[index];
                    return Align(
                      alignment: message.user
                          ? Alignment.centerRight
                          : Alignment.centerLeft,
                      child: Container(
                        margin: const EdgeInsets.only(bottom: 8),
                        padding: const EdgeInsets.all(12),
                        constraints: const BoxConstraints(maxWidth: 520),
                        decoration: BoxDecoration(
                          color: message.user ? C.ink : C.field,
                          border: Border.all(
                            color: message.error ? C.danger : C.hairline,
                            width: 1,
                          ),
                        ),
                        child: SelectableText(
                          message.text,
                          style: T.body.copyWith(
                            color: message.user
                                ? C.onInk
                                : (message.error ? C.danger : C.ink),
                          ),
                        ),
                      ),
                    );
                  },
                ),
              ),
            ),
            if (_busy)
              Padding(
                padding: const EdgeInsets.symmetric(vertical: 6),
                child: Text(t('AI 正在思考…'), style: T.caption),
              ),
            Row(
              children: [
                Expanded(
                  child: TextField(
                    controller: _input,
                    style: T.body,
                    minLines: 1,
                    maxLines: 3,
                    onSubmitted: (_) => _send(),
                    decoration: InputDecoration(
                      hintText: t('问 AI 关于这幅画的事…'),
                      hintStyle: T.caption,
                      isDense: true,
                      filled: true,
                      fillColor: C.field,
                      contentPadding: const EdgeInsets.symmetric(
                        horizontal: 12,
                        vertical: 11,
                      ),
                      border: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(M.rSm),
                        borderSide: const BorderSide(width: 1),
                      ),
                    ),
                  ),
                ),
                const SizedBox(width: M.xs),
                SizedBox(
                  width: 48,
                  height: 44,
                  child: PressScale(
                    onTap: _busy ? null : () => _send(),
                    child: Container(
                      decoration: BoxDecoration(
                        color: _busy ? C.disabled : C.accent,
                        borderRadius: BorderRadius.circular(M.rSm),
                      ),
                      child: Icon(
                        Icons.arrow_upward,
                        size: 20,
                        color: C.onAccent,
                      ),
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 2),
            Text(
              t('AI 是助手，不是画手。所有修改仍由你确认。'),
              style: T.micro,
            ),
          ],
        ),
      ),
    );
  }
}
