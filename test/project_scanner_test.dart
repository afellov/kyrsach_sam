import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:code_graph/services/project_scanner.dart';

void main() {
  test('одноимённые классы не связываются со случайным файлом', () async {
    final dir = await Directory.systemTemp.createTemp('code_graph_scan_');
    addTearDown(() => dir.delete(recursive: true));

    await File('${dir.path}/one.py').writeAsString('''
class Target:
    pass

class Owner:
    value: Target
''');
    await File('${dir.path}/two.py').writeAsString('''
class Target:
    pass
''');
    await File('${dir.path}/three.py').writeAsString('''
class Other:
    value: Target
''');

    final (nodes, relations, _) = await ProjectScanner().scanProject(dir.path);
    final owner = nodes.singleWhere((n) => n.name == 'Owner');
    final other = nodes.singleWhere((n) => n.name == 'Other');
    final localTarget = nodes.singleWhere(
      (n) => n.name == 'Target' && n.filePath.endsWith('one.py'),
    );

    expect(
      relations.where((r) => r.fromClassId == owner.id).single.toClassId,
      localTarget.id,
    );
    expect(relations.where((r) => r.fromClassId == other.id), isEmpty);
  });

  test('аннотация вне Python-класса не становится его связью', () async {
    final dir = await Directory.systemTemp.createTemp('code_graph_scan_');
    addTearDown(() => dir.delete(recursive: true));

    await File('${dir.path}/scope.py').writeAsString('''
class Target:
    pass

class Owner:
    pass

module_value: Target
''');

    final (_, relations, _) = await ProjectScanner().scanProject(dir.path);
    expect(relations, isEmpty);
  });

  test('совпадение имени в другом языке не создаёт связь', () async {
    final dir = await Directory.systemTemp.createTemp('code_graph_scan_');
    addTearDown(() => dir.delete(recursive: true));

    await File('${dir.path}/owner.py').writeAsString('''
class Owner:
    value: Target
''');
    await File('${dir.path}/target.cs').writeAsString('class Target {}');

    final (_, relations, _) = await ProjectScanner().scanProject(dir.path);
    expect(relations, isEmpty);
  });

  test('отсутствующая папка проекта вызывает ошибку', () async {
    final dir = await Directory.systemTemp.createTemp('code_graph_scan_');
    await dir.delete();

    expect(
      () => ProjectScanner().scanProject(dir.path),
      throwsA(isA<FileSystemException>()),
    );
  });
}
