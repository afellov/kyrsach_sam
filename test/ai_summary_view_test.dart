import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:code_graph/blocs/project_bloc.dart';
import 'package:code_graph/models/ai_config.dart';
import 'package:code_graph/models/class_node.dart';
import 'package:code_graph/widgets/analysis_views.dart';

void main() {
  const state = ProjectLoaded(
    nodes: [
      ClassNode(
        id: 'a',
        name: 'A',
        filePath: '/project/a.dart',
        language: 'Dart',
      ),
    ],
    relations: [],
    filesCount: 1,
    aiConfig: AiConfig(
      endpoint: 'http://localhost:11434/v1/chat/completions',
      model: 'llama3.2',
    ),
  );

  Future<void> pumpView(WidgetTester tester, ProjectLoaded value) async {
    await tester.binding.setSurfaceSize(const Size(1100, 900));
    addTearDown(() => tester.binding.setSurfaceSize(null));

    await tester.pumpWidget(
      MaterialApp(
        theme: ThemeData.dark(useMaterial3: true),
        home: Scaffold(
          body: AiSummaryView(state: value, projectName: 'Demo'),
        ),
      ),
    );
    await tester.pump();
  }

  testWidgets('экран ИИ показывает настройки и кнопку', (tester) async {
    await pumpView(tester, state);

    expect(find.text('Итог от локальной ИИ'), findsOneWidget);
    expect(find.text('Настройки подключения'), findsOneWidget);
    expect(find.text('Сгенерировать итог'), findsOneWidget);
    expect(find.textContaining('Быстрый старт с Ollama'), findsOneWidget);

    final fields = tester
        .widgetList<TextField>(find.byType(TextField))
        .toList();
    expect(fields.length, 2);
    expect(fields.first.controller!.text, state.aiConfig.endpoint);
    expect(fields.last.controller!.text, 'llama3.2');
  });

  testWidgets('экран ИИ показывает резюме и ошибку', (tester) async {
    await pumpView(
      tester,
      state.copyWith(
        aiSummary: 'Архитектура выглядит здоровой.',
        aiError: 'Сервер не запущен.',
      ),
    );

    expect(find.text('Резюме анализа'), findsOneWidget);
    expect(find.text('Архитектура выглядит здоровой.'), findsOneWidget);
    expect(find.text('Сервер не запущен.'), findsOneWidget);
    expect(find.text('Сгенерировать заново'), findsOneWidget);
  });

  testWidgets('подсказка быстрого старта скрывается после генерации', (
    tester,
  ) async {
    await pumpView(tester, state.copyWith(aiHintVisible: false));

    expect(find.textContaining('Быстрый старт с Ollama'), findsNothing);
    expect(find.text('Сгенерировать итог'), findsOneWidget);
  });

  testWidgets('во время запроса кнопка заблокирована', (tester) async {
    await pumpView(tester, state.copyWith(aiLoading: true));

    final button = tester.widget<FilledButton>(find.byType(FilledButton));
    expect(button.onPressed, isNull);
    expect(find.text('ИИ думает…'), findsOneWidget);
  });
}
