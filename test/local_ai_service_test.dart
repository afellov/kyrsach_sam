import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

import 'package:code_graph/models/ai_config.dart';
import 'package:code_graph/services/local_ai_service.dart';

void main() {
  test('локальная ИИ: читает choices[0].message.content', () async {
    final server = await HttpServer.bind(InternetAddress.loopbackIPv4, 0);
    addTearDown(() => server.close(force: true));

    var received = '';
    server.listen((request) async {
      received = await utf8.decoder.bind(request).join();

      request.response.headers.contentType = ContentType.json;
      request.response.write(
        jsonEncode({
          'choices': [
            {
              'message': {
                'role': 'assistant',
                'content': '  Архитектура в порядке.  ',
              },
            },
          ],
        }),
      );
      await request.response.close();
    });

    final summary = await LocalAiService().generateSummary(
      config: AiConfig(
        endpoint: 'http://127.0.0.1:${server.port}/v1/chat/completions',
        model: 'test-model',
      ),
      prompt: 'Проанализируй проект',
    );

    expect(summary, 'Архитектура в порядке.');

    // Приложение отправило корректный OpenAI-совместимый запрос.
    final json = jsonDecode(received) as Map<String, dynamic>;
    expect(json['model'], 'test-model');
    expect(json['stream'], false);
    expect((json['messages'] as List).length, 2);
  });

  test('локальная ИИ: понятная ошибка при коде ответа 500', () async {
    final server = await HttpServer.bind(InternetAddress.loopbackIPv4, 0);
    addTearDown(() => server.close(force: true));

    server.listen((request) async {
      await utf8.decoder.bind(request).join();
      request.response.statusCode = 500;
      request.response.write('model not found');
      await request.response.close();
    });

    expect(
      () => LocalAiService().generateSummary(
        config: AiConfig(
          endpoint: 'http://127.0.0.1:${server.port}/v1/chat/completions',
          model: 'missing',
        ),
        prompt: 'test',
      ),
      throwsA(
        isA<LocalAiException>().having(
          (e) => e.message,
          'message',
          contains('500'),
        ),
      ),
    );
  });

  test('локальная ИИ: пустой content — ошибка', () async {
    final server = await HttpServer.bind(InternetAddress.loopbackIPv4, 0);
    addTearDown(() => server.close(force: true));

    server.listen((request) async {
      await utf8.decoder.bind(request).join();
      request.response.headers.contentType = ContentType.json;
      request.response.write(jsonEncode({'choices': []}));
      await request.response.close();
    });

    expect(
      () => LocalAiService().generateSummary(
        config: AiConfig(
          endpoint: 'http://127.0.0.1:${server.port}/v1/chat/completions',
          model: 'test',
        ),
        prompt: 'test',
      ),
      throwsA(isA<LocalAiException>()),
    );
  });

  test('локальная ИИ: пустой URL не отправляет запрос', () async {
    expect(
      () => LocalAiService().generateSummary(
        config: const AiConfig(endpoint: '  ', model: 'x'),
        prompt: 'test',
      ),
      throwsA(isA<LocalAiException>()),
    );
  });

  test('локальная ИИ: внешний адрес отклоняется', () async {
    expect(
      () => LocalAiService().generateSummary(
        config: const AiConfig(
          endpoint: 'https://example.com/v1/chat/completions',
          model: 'x',
        ),
        prompt: 'test',
      ),
      throwsA(isA<LocalAiException>()),
    );
  });
}
