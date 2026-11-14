import 'package:equatable/equatable.dart';

/// Настройки подключения к локальной ИИ.
///
/// Используется OpenAI-совместимый endpoint, который поддерживают
/// Ollama, LM Studio и llama.cpp server.
class AiConfig extends Equatable {
  final String endpoint;
  final String model;

  const AiConfig({required this.endpoint, required this.model});

  // Значения по умолчанию — для Ollama.
  static const defaults = AiConfig(
    endpoint: 'http://localhost:11434/v1/chat/completions',
    model: 'llama3.2',
  );

  bool get isConfigured =>
      endpoint.trim().isNotEmpty && model.trim().isNotEmpty;

  AiConfig copyWith({String? endpoint, String? model}) {
    return AiConfig(
      endpoint: endpoint ?? this.endpoint,
      model: model ?? this.model,
    );
  }

  @override
  List<Object?> get props => [endpoint, model];
}
