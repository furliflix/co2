import 'dart:convert';
import 'dart:io';

import 'ai_provider.dart';

class AiException implements Exception {
  const AiException(this.message);
  final String message;
  @override
  String toString() => message;
}

class AiClient {
  const AiClient._();

  static bool get supported => true;

  static Future<String> complete({
    required AiConfig config,
    required String apiKey,
    required String system,
    required String user,
    Duration timeout = const Duration(seconds: 60),
  }) async {
    final provider = aiProviderById(config.providerId);
    final protocol = provider?.protocol ?? AiProtocol.openai;
    final base = config.baseUrl.trim().replaceAll(RegExp(r'/+$'), '');
    if (base.isEmpty) throw const AiException('请先填写服务器地址');
    if (config.model.trim().isEmpty) throw const AiException('请先填写模型名');
    if ((provider?.needsKey ?? true) && apiKey.trim().isEmpty) {
      throw const AiException('请先填写 API Key');
    }

    switch (protocol) {
      case AiProtocol.openai:
        return _openAi(
          base: base,
          model: config.model.trim(),
          apiKey: apiKey.trim(),
          system: system,
          user: user,
          timeout: timeout,
        );
      case AiProtocol.anthropic:
        return _anthropic(
          base: base,
          model: config.model.trim(),
          apiKey: apiKey.trim(),
          system: system,
          user: user,
          timeout: timeout,
        );
      case AiProtocol.gemini:
        return _gemini(
          base: base,
          model: config.model.trim(),
          apiKey: apiKey.trim(),
          system: system,
          user: user,
          timeout: timeout,
        );
    }
  }

  static Future<String> _openAi({
    required String base,
    required String model,
    required String apiKey,
    required String system,
    required String user,
    required Duration timeout,
  }) async {
    final response = await _postJson(
      Uri.parse('$base/chat/completions'),
      {
        'model': model,
        'messages': [
          {'role': 'system', 'content': system},
          {'role': 'user', 'content': user},
        ],
        'temperature': 0.4,
        'max_tokens': 900,
      },
      headers: {
        if (apiKey.isNotEmpty) 'Authorization': 'Bearer $apiKey',
      },
      timeout: timeout,
    );
    final choices = response['choices'] as List?;
    final message = choices?.isNotEmpty == true
        ? (choices!.first as Map)['message'] as Map?
        : null;
    final content = message?['content'];
    if (content is String && content.trim().isNotEmpty) return content.trim();
    throw AiException(_errorOf(response) ?? '模型没有返回文本');
  }

  static Future<String> _anthropic({
    required String base,
    required String model,
    required String apiKey,
    required String system,
    required String user,
    required Duration timeout,
  }) async {
    final response = await _postJson(
      Uri.parse('$base/messages'),
      {
        'model': model,
        'max_tokens': 900,
        'system': system,
        'messages': [
          {'role': 'user', 'content': user},
        ],
      },
      headers: {
        'x-api-key': apiKey,
        'anthropic-version': '2023-06-01',
      },
      timeout: timeout,
    );
    final content = response['content'] as List?;
    if (content != null) {
      final texts = <String>[];
      for (final block in content) {
        if (block is Map && block['type'] == 'text') {
          final text = block['text'];
          if (text is String) texts.add(text);
        }
      }
      if (texts.isNotEmpty) return texts.join('\n').trim();
    }
    throw AiException(_errorOf(response) ?? '模型没有返回文本');
  }

  static Future<String> _gemini({
    required String base,
    required String model,
    required String apiKey,
    required String system,
    required String user,
    required Duration timeout,
  }) async {
    final cleanModel = model.replaceFirst(RegExp(r'^models/'), '');
    final uri = Uri.parse(
      '$base/models/$cleanModel:generateContent?key=${Uri.encodeQueryComponent(apiKey)}',
    );
    final response = await _postJson(
      uri,
      {
        'systemInstruction': {
          'parts': [
            {'text': system},
          ],
        },
        'contents': [
          {
            'role': 'user',
            'parts': [
              {'text': user},
            ],
          },
        ],
        'generationConfig': {
          'temperature': 0.4,
          'maxOutputTokens': 900,
        },
      },
      timeout: timeout,
    );
    final candidates = response['candidates'] as List?;
    final content =
        candidates?.isNotEmpty == true ? (candidates!.first as Map)['content'] : null;
    final parts = content is Map ? content['parts'] as List? : null;
    if (parts != null) {
      final texts = <String>[];
      for (final part in parts) {
        if (part is Map && part['text'] is String) {
          texts.add(part['text'] as String);
        }
      }
      if (texts.isNotEmpty) return texts.join('\n').trim();
    }
    throw AiException(_errorOf(response) ?? '模型没有返回文本');
  }

  static Future<Map<String, dynamic>> _postJson(
    Uri uri,
    Map<String, Object?> body, {
    Map<String, String> headers = const {},
    required Duration timeout,
  }) async {
    final client = HttpClient()..connectionTimeout = timeout;
    try {
      final request = await client.postUrl(uri).timeout(timeout);
      request.headers.contentType =
          ContentType('application', 'json', charset: 'utf-8');
      headers.forEach(request.headers.set);
      final bytes = utf8.encode(jsonEncode(body));
      request.contentLength = bytes.length;
      request.add(bytes);
      final response = await request.close().timeout(timeout);
      final data = await response
          .fold<List<int>>(<int>[], (all, chunk) => all..addAll(chunk))
          .timeout(timeout);
      final text = utf8.decode(data, allowMalformed: true);
      Map<String, dynamic>? json;
      try {
        final decoded = jsonDecode(text);
        if (decoded is Map) json = decoded.cast<String, dynamic>();
      } catch (_) {}
      if (response.statusCode < 200 || response.statusCode >= 300) {
        throw AiException(
          _errorOf(json) ?? '请求失败：${response.statusCode} ${response.reasonPhrase}',
        );
      }
      if (json == null) throw const AiException('模型返回了无法解析的内容');
      return json;
    } on SocketException catch (error) {
      throw AiException('无法连接模型服务：${error.message}');
    } finally {
      client.close(force: true);
    }
  }

  static String? _errorOf(Map<String, dynamic>? json) {
    if (json == null) return null;
    final error = json['error'];
    if (error is Map && error['message'] is String) {
      return error['message'] as String;
    }
    if (error is String) return error;
    if (json['message'] is String) return json['message'] as String;
    return null;
  }
}
