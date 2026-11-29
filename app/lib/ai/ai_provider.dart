enum AiProtocol { openai, anthropic, gemini }

class AiProvider {
  const AiProvider({
    required this.id,
    required this.name,
    required this.baseUrl,
    required this.defaultModel,
    this.protocol = AiProtocol.openai,
    this.needsKey = true,
  });

  final String id;
  final String name;
  final String baseUrl;
  final String defaultModel;
  final AiProtocol protocol;
  final bool needsKey;
}

const List<AiProvider> aiProviders = [
  AiProvider(
    id: 'openai',
    name: 'OpenAI',
    baseUrl: 'https://api.openai.com/v1',
    defaultModel: 'gpt-4o-mini',
  ),
  AiProvider(
    id: 'anthropic',
    name: 'Anthropic',
    baseUrl: 'https://api.anthropic.com/v1',
    defaultModel: 'claude-3-5-sonnet-latest',
    protocol: AiProtocol.anthropic,
  ),
  AiProvider(
    id: 'gemini',
    name: 'Google Gemini',
    baseUrl: 'https://generativelanguage.googleapis.com/v1beta',
    defaultModel: 'gemini-1.5-flash',
    protocol: AiProtocol.gemini,
  ),
  AiProvider(
    id: 'deepseek',
    name: 'DeepSeek',
    baseUrl: 'https://api.deepseek.com/v1',
    defaultModel: 'deepseek-chat',
  ),
  AiProvider(
    id: 'moonshot',
    name: 'Moonshot / Kimi',
    baseUrl: 'https://api.moonshot.cn/v1',
    defaultModel: 'moonshot-v1-8k',
  ),
  AiProvider(
    id: 'qwen',
    name: '阿里云百炼 / Qwen',
    baseUrl: 'https://dashscope.aliyuncs.com/compatible-mode/v1',
    defaultModel: 'qwen-plus',
  ),
  AiProvider(
    id: 'zhipu',
    name: '智谱 GLM',
    baseUrl: 'https://open.bigmodel.cn/api/paas/v4',
    defaultModel: 'glm-4-flash',
  ),
  AiProvider(
    id: 'qianfan',
    name: '百度千帆',
    baseUrl: 'https://qianfan.baidubce.com/v2',
    defaultModel: 'ernie-4.0-8k',
  ),
  AiProvider(
    id: 'volc',
    name: '火山方舟 / 豆包',
    baseUrl: 'https://ark.cn-beijing.volces.com/api/v3',
    defaultModel: 'doubao-1-5-pro-32k-250115',
  ),
  AiProvider(
    id: 'openrouter',
    name: 'OpenRouter',
    baseUrl: 'https://openrouter.ai/api/v1',
    defaultModel: 'openai/gpt-4o-mini',
  ),
  AiProvider(
    id: 'groq',
    name: 'Groq',
    baseUrl: 'https://api.groq.com/openai/v1',
    defaultModel: 'llama-3.3-70b-versatile',
  ),
  AiProvider(
    id: 'ollama',
    name: 'Ollama / 本地',
    baseUrl: 'http://localhost:11434/v1',
    defaultModel: 'llama3.1',
    needsKey: false,
  ),
  AiProvider(
    id: 'custom',
    name: '自定义 OpenAI 兼容',
    baseUrl: '',
    defaultModel: '',
  ),
];

AiProvider? aiProviderById(String id) {
  for (final provider in aiProviders) {
    if (provider.id == id) return provider;
  }
  return null;
}

class AiConfig {
  const AiConfig({
    this.providerId = 'openai',
    this.baseUrl = 'https://api.openai.com/v1',
    this.model = 'gpt-4o-mini',
  });

  static const empty = AiConfig();

  final String providerId;
  final String baseUrl;
  final String model;

  bool get configured => baseUrl.trim().isNotEmpty && model.trim().isNotEmpty;

  AiConfig copyWith({
    String? providerId,
    String? baseUrl,
    String? model,
  }) {
    return AiConfig(
      providerId: providerId ?? this.providerId,
      baseUrl: baseUrl ?? this.baseUrl,
      model: model ?? this.model,
    );
  }

  Map<String, Object?> toJson() => {
        'provider': providerId,
        'base': baseUrl,
        'model': model,
      };

  static AiConfig fromJson(Map<String, dynamic>? raw) {
    if (raw == null) return empty;
    return AiConfig(
      providerId: raw['provider'] as String? ?? 'openai',
      baseUrl: raw['base'] as String? ?? '',
      model: raw['model'] as String? ?? '',
    );
  }
}

class AiSession {
  const AiSession._();

  /// API Key 只存在内存中；关闭应用后需要重新输入。
  static String apiKey = '';
}
