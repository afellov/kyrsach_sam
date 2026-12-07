import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:code_graph/main.dart';
import 'package:code_graph/pages/analysis_page.dart';

void main() {
  testWidgets('Экран приветствия отображается', (WidgetTester tester) async {
    SharedPreferences.setMockInitialValues({});

    await tester.pumpWidget(const MyApp());
    await tester.pumpAndSettle();

    expect(find.text('Графовый ИИ Анализатор'), findsOneWidget);
    expect(find.text('Открыть проект'), findsOneWidget);
    expect(find.text('История пуста'), findsOneWidget);
  });

  testWidgets('Ошибка сканирования не оставляет индикатор загрузки', (
    tester,
  ) async {
    SharedPreferences.setMockInitialValues({});
    await tester.binding.setSurfaceSize(const Size(1200, 800));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    await tester.pumpWidget(
      const MaterialApp(
        home: AnalysisPage(
          projectPath: '/definitely_missing_code_graph_project',
          projectName: 'missing',
        ),
      ),
    );
    await tester.runAsync(() async {
      await Future<void>.delayed(const Duration(milliseconds: 100));
    });
    await tester.pump();

    expect(find.text('Не удалось загрузить проект'), findsOneWidget);
    expect(find.byType(CircularProgressIndicator), findsNothing);
  });
}
