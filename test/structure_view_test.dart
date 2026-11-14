import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:code_graph/blocs/project_bloc.dart';
import 'package:code_graph/models/class_node.dart';
import 'package:code_graph/models/class_relation.dart';
import 'package:code_graph/widgets/analysis_views.dart';

void main() {
  const root = ClassNode(
    id: 'base',
    name: 'Base',
    filePath: '/project/base.dart',
    language: 'Dart',
    isAbstract: true,
  );
  const child = ClassNode(
    id: 'child',
    name: 'Child',
    filePath: '/project/child.dart',
    language: 'Dart',
  );
  const standalone = ClassNode(
    id: 'other',
    name: 'Other',
    filePath: '/project/other.dart',
    language: 'Dart',
  );

  const state = ProjectLoaded(
    nodes: [root, child, standalone],
    relations: [
      ClassRelation(
        fromClassId: 'child',
        toClassId: 'base',
        type: 'inheritance',
      ),
    ],
    filesCount: 3,
  );

  testWidgets('структура показывает поиск и логотип VS Code', (tester) async {
    await tester.binding.setSurfaceSize(const Size(1200, 900));
    addTearDown(() => tester.binding.setSurfaceSize(null));

    final bloc = ProjectBloc();
    addTearDown(bloc.close);

    await tester.pumpWidget(
      BlocProvider<ProjectBloc>.value(
        value: bloc,
        child: MaterialApp(
          theme: ThemeData.dark(useMaterial3: true),
          home: const Scaffold(body: StructureView(state: state)),
        ),
      ),
    );
    await tester.pump();

    expect(find.text('Структура классов'), findsOneWidget);
    expect(find.text('Поиск по названию класса'), findsOneWidget);
    expect(find.text('Base'), findsOneWidget);
    expect(find.text('Child'), findsOneWidget);
    expect(find.text('Other'), findsOneWidget);

    // Логотипы VS Code стоят вместо стандартной иконки открытия ссылки.
    expect(find.byType(Image), findsWidgets);
    expect(find.byIcon(Icons.open_in_new), findsNothing);
  });
}
