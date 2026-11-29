import 'dart:convert';
import 'dart:io';

import 'package:co2/ai/ai_client.dart';
import 'package:co2/ai/ai_provider.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('OpenAI 兼容接口能解析回复', () async {
    final server = await HttpServer.bind(InternetAddress.loopbackIPv4, 0);
    addTearDown(() => server.close(force: true));
    server.listen((request) async {
      final body = await utf8.decoder.bind(request).join();
      expect(body, contains('"model":"test-model"'));
      request.response.headers.contentType =
          ContentType('application', 'json', charset: 'utf-8');
      request.response.write(jsonEncode({
        'choices': [
          {
            'message': {'content': 'OK from mock'},
          },
        ],
      }));
      await request.response.close();
    });

    final reply = await AiClient.complete(
      config: AiConfig(
        providerId: 'custom',
        baseUrl: 'http://127.0.0.1:${server.port}/v1',
        model: 'test-model',
      ),
      apiKey: 'test-key',
      system: 'system',
      user: 'ping',
    );
    expect(reply, 'OK from mock');
  });

  test('Gemini 接口能解析回复', () async {
    final server = await HttpServer.bind(InternetAddress.loopbackIPv4, 0);
    addTearDown(() => server.close(force: true));
    server.listen((request) async {
      request.response.headers.contentType =
          ContentType('application', 'json', charset: 'utf-8');
      request.response.write(jsonEncode({
        'candidates': [
          {
            'content': {
              'parts': [
                {'text': 'Gemini mock'},
              ],
            },
          },
        ],
      }));
      await request.response.close();
    });
    final reply = await AiClient.complete(
      config: AiConfig(
        providerId: 'gemini',
        baseUrl: 'http://127.0.0.1:${server.port}/v1beta',
        model: 'gemini-test',
      ),
      apiKey: 'key',
      system: 'system',
      user: 'ping',
    );
    expect(reply, 'Gemini mock');
  });
}
