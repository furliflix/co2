import 'package:co2/ui_kit.dart';
import 'package:co2/i18n/i18n.dart';

import '../design/co2_colors.dart';
import '../design/co2_metrics.dart';
import '../design/co2_type.dart';
import '../paint/ui/co2_chip.dart';
import '../paint/ui/press_scale.dart';
import 'ai_client.dart';
import 'ai_prefs.dart';
import 'ai_provider.dart';

class AiSettingsScreen extends StatefulWidget {
  const AiSettingsScreen({super.key});

  @override
  State<AiSettingsScreen> createState() => _AiSettingsScreenState();
}

class _AiSettingsScreenState extends State<AiSettingsScreen> {
  late AiConfig _config;
  late final TextEditingController _base;
  late final TextEditingController _model;
  late final TextEditingController _key;
  String _status = '';
  bool _busy = false;

  @override
  void initState() {
    super.initState();
    _config = AiPrefs.config.value;
    _base = TextEditingController(text: _config.baseUrl);
    _model = TextEditingController(text: _config.model);
    _key = TextEditingController(text: AiSession.apiKey);
  }

  @override
  void dispose() {
    _base.dispose();
    _model.dispose();
    _key.dispose();
    super.dispose();
  }

  AiConfig _commit() {
    final next = _config.copyWith(
      baseUrl: _base.text.trim(),
      model: _model.text.trim(),
    );
    _config = next;
    AiSession.apiKey = _key.text.trim();
    AiPrefs.save(next);
    return next;
  }

  void _selectProvider(AiProvider provider) {
    setState(() {
      _config = _config.copyWith(providerId: provider.id);
      if (provider.baseUrl.isNotEmpty) _base.text = provider.baseUrl;
      if (provider.defaultModel.isNotEmpty) _model.text = provider.defaultModel;
      _status = '';
    });
  }

  Future<void> _test() async {
    final config = _commit();
    setState(() {
      _busy = true;
      _status = t('正在测试…');
    });
    try {
      await AiClient.complete(
        config: config,
        apiKey: AiSession.apiKey,
        system: 'You are a connectivity probe. Reply with exactly OK.',
        user: 'ping',
        timeout: const Duration(seconds: 30),
      );
      if (!mounted) return;
      setState(() => _status = t('连接成功'));
    } catch (error) {
      if (!mounted) return;
      setState(() => _status = t('连接失败：{error}', {'error': '$error'}));
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  void _save() {
    final config = _commit();
    setState(() {
      _status = t('已保存');
    });
    if (!config.configured) return;
  }

  @override
  Widget build(BuildContext context) {
    final provider = aiProviderById(_config.providerId);
    return Scaffold(
      backgroundColor: C.ground,
      body: SafeArea(
        child: Column(
          children: [
            _AiBar(
              title: t('AI 模型'),
              onBack: () => Navigator.of(context).maybePop(),
            ),
            Expanded(
              child: ListView(
                padding: const EdgeInsets.fromLTRB(16, 16, 16, 32),
                children: [
                  Container(
                    padding: const EdgeInsets.all(16),
                    decoration: BoxDecoration(
                      color: C.chrome,
                      border: Border.all(color: C.chromeHairline, width: 1),
                    ),
                    child: Text(
                      t('AI 只读取坐标、图层和帧参数，不读取画布像素。它负责建议，不代替你画。'),
                      style: T.body.copyWith(color: C.onChrome),
                    ),
                  ),
                  const SizedBox(height: M.lg),
                  Text(t('模型供应商'), style: T.micro.copyWith(color: C.disabled)),
                  const SizedBox(height: M.xs),
                  Wrap(
                    spacing: 4,
                    runSpacing: 4,
                    children: [
                      for (final item in aiProviders)
                        Co2Chip(
                          label: item.name,
                          active: item.id == _config.providerId,
                          onTap: () => _selectProvider(item),
                        ),
                    ],
                  ),
                  if (provider != null) ...[
                    const SizedBox(height: M.xs),
                    Text(
                      provider.protocol == AiProtocol.openai
                          ? t('OpenAI 兼容接口')
                          : provider.protocol == AiProtocol.anthropic
                              ? 'Anthropic Messages'
                              : 'Google Gemini',
                      style: T.caption,
                    ),
                  ],
                  const SizedBox(height: M.lg),
                  _field(
                    label: t('服务器地址'),
                    controller: _base,
                    hint: 'https://api.openai.com/v1',
                    keyboard: TextInputType.url,
                  ),
                  const SizedBox(height: M.sm),
                  _field(
                    label: t('模型'),
                    controller: _model,
                    hint: 'gpt-4o-mini',
                  ),
                  const SizedBox(height: M.sm),
                  _field(
                    label: 'API Key',
                    controller: _key,
                    obscure: true,
                  ),
                  const SizedBox(height: M.xs),
                  Text(
                    t('API Key 只保存在本次运行内存里，不写入本地文件。Ollama 本地模型可以不填。'),
                    style: T.caption.copyWith(color: C.disabled),
                  ),
                  if (!AiClient.supported) ...[
                    const SizedBox(height: M.xs),
                    Text(
                      t('网页端受浏览器 CORS 限制，AI 连接在 Android/桌面端使用。'),
                      style: T.caption.copyWith(color: C.danger),
                    ),
                  ],
                  const SizedBox(height: M.lg),
                  Row(
                    children: [
                      Expanded(
                        child: _button(
                          label: t('保存'),
                          onTap: _save,
                          primary: true,
                        ),
                      ),
                      const SizedBox(width: M.sm),
                      Expanded(
                        child: _button(
                          label: _busy ? t('测试中…') : t('测试连接'),
                          onTap: _busy ? null : _test,
                        ),
                      ),
                    ],
                  ),
                  if (_status.isNotEmpty) ...[
                    const SizedBox(height: M.md),
                    Text(
                      _status,
                      style: T.caption.copyWith(
                        color: _status.contains('失败') ? C.danger : C.body,
                      ),
                    ),
                  ],
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _field({
    required String label,
    required TextEditingController controller,
    String? hint,
    bool obscure = false,
    TextInputType? keyboard,
  }) {
    return TextField(
      controller: controller,
      obscureText: obscure,
      keyboardType: keyboard,
      style: T.body,
      decoration: InputDecoration(
        labelText: label,
        hintText: hint,
        labelStyle: T.caption,
        hintStyle: T.caption,
        isDense: true,
        filled: true,
        fillColor: C.field,
        contentPadding:
            const EdgeInsets.symmetric(horizontal: 12, vertical: 12),
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(M.rSm),
          borderSide: const BorderSide(width: 1),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(M.rSm),
          borderSide: BorderSide(color: C.accent, width: 2),
        ),
      ),
    );
  }

  Widget _button({
    required String label,
    VoidCallback? onTap,
    bool primary = false,
  }) {
    return PressScale(
      onTap: onTap,
      child: Container(
        height: 44,
        alignment: Alignment.center,
        decoration: BoxDecoration(
          color: primary ? C.accent : Colors.transparent,
          border: Border.all(color: C.hairline, width: 1),
          borderRadius: BorderRadius.circular(M.rSm),
        ),
        child: Text(
          label,
          style: T.button.copyWith(
            color: primary ? C.onAccent : C.ink,
          ),
        ),
      ),
    );
  }
}

class _AiBar extends StatelessWidget {
  const _AiBar({required this.title, required this.onBack});

  final String title;
  final VoidCallback onBack;

  @override
  Widget build(BuildContext context) {
    return Container(
      height: M.topBar,
      padding: const EdgeInsets.only(right: 6),
      decoration: BoxDecoration(
        color: C.chrome,
        border: Border(bottom: BorderSide(color: C.chromeHairline, width: 1)),
      ),
      child: Row(
        children: [
          SizedBox(
            width: M.minTouch,
            height: M.minTouch,
            child: PressScale(
              onTap: onBack,
              child: Center(
                child: Icon(Icons.arrow_back, size: 22, color: C.onChrome),
              ),
            ),
          ),
          Expanded(
            child: Text(
              title,
              style: T.label.copyWith(color: C.onChrome),
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
            ),
          ),
        ],
      ),
    );
  }
}
