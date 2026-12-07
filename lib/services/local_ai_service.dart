import 'dart:async';
import 'dart:convert';
import 'dart:io';

import '../models/ai_config.dart';

/// Ошибка при работе с локальной ИИ (с понятным текстом для UI).
class LocalAiException implements Exception {
  final String message;
  const LocalAiException(this.message);

  @override
  String toString() => message;
}

/// Запрос к локальной ИИ через OpenAI-совместимый API.
///
/// Подходит для Ollama, LM Studio и llama.cpp server:
/// POST /v1/chat/completions с JSON-телом.
/// Никакие данные не уходят в интернет — запрос идёт на localhost.
class LocalAiService {
  static const _timeout = Duration(minutes: 3);

  Future<String> generateSummary({
    required AiConfig config,
    required String prompt,
  }) async {
    final uri = Uri.tryParse(config.endpoint.trim());
    if (uri == null || !uri.hasScheme || uri.host.isEmpty) {
      throw const LocalAiException(
        'Некорректный URL. Пример: '
        'http://localhost:11434/v1/chat/completions',
      );
    }
    if (!{'localhost', '127.0.0.1', '::1'}.contains(uri.host) ||
        (uri.scheme != 'http' && uri.scheme != 'https')) {
      throw const LocalAiException(
        'Укажите адрес локального сервера: localhost или 127.0.0.1.',
      );
    }

    final client = HttpClient()..connectionTimeout = const Duration(seconds: 5);

    try {
      final request = await client.postUrl(uri).timeout(_timeout);
      request.followRedirects = false;
      request.headers.contentType = ContentType.json;
      request.write(
        jsonEncode({
          'model': config.model.trim(),
          'stream': false,
          'temperature': 0.2,
          'messages': [
            {
              'role': 'system',
              'content':
                  'Ты архитектурный аналитик. Отвечай ТОЛЬКО на русском языке, '
                  'кратко и по делу. Все пояснения и связки пиши по-русски; '
                  'английские слова и фразы запрещены, кроме имён классов, '
                  'файлов и названий технологий. Не выдумывай факты.',
            },
            {'role': 'user', 'content': prompt},
          ],
        }),
      );

      final response = await request.close().timeout(_timeout);
      final body = await response
          .transform(utf8.decoder)
          .join()
          .timeout(_timeout);

      if (response.statusCode < 200 || response.statusCode >= 300) {
        throw LocalAiException(
          'Сервер ответил ${response.statusCode}. '
          'Проверьте URL и модель.\n${_short(body)}',
        );
      }

      final decoded = jsonDecode(body);
      final choices = decoded is Map ? decoded['choices'] : null;
      final message = choices is List && choices.isNotEmpty
          ? choices.first['message']
          : null;
      final content = message is Map ? message['content'] : null;

      if (content is! String || content.trim().isEmpty) {
        throw LocalAiException(
          'Ответ сервера не содержит текста. '
          'Проверьте, что endpoint поддерживает /chat/completions.',
        );
      }
      return content.trim();
    } on SocketException {
      throw const LocalAiException(
        'Не удалось подключиться к локальной ИИ. '
        'Проверьте, что сервер запущен и URL указан верно.',
      );
    } on TimeoutException {
      throw const LocalAiException(
        'Локальная ИИ не ответила за 3 минуты. '
        'Попробуйте модель поменьше или проверьте сервер.',
      );
    } on FormatException {
      throw const LocalAiException(
        'Сервер вернул не JSON. Проверьте, что это OpenAI-совместимый '
        'endpoint (/v1/chat/completions).',
      );
    } finally {
      client.close(force: true);
    }
  }

  String _short(String text) {
    final flat = text.replaceAll(RegExp(r'\s+'), ' ').trim();
    return flat.length <= 300 ? flat : '${flat.substring(0, 300)}...';
  }
}
