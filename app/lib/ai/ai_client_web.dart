import 'ai_provider.dart';

class AiException implements Exception {
  const AiException(this.message);
  final String message;
  @override
  String toString() => message;
}

class AiClient {
  const AiClient._();

  static bool get supported => false;

  static Future<String> complete({
    required AiConfig config,
    required String apiKey,
    required String system,
    required String user,
    Duration timeout = const Duration(seconds: 60),
  }) async {
    throw const AiException('网页端受浏览器 CORS 限制，请使用 Android/桌面端连接 AI 模型。');
  }
}
