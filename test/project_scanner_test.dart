import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:code_graph/models/class_relation.dart';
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

  test('Java: классы, интерфейс, наследование и использование', () async {
    final dir = await Directory.systemTemp.createTemp('code_graph_java_');
    addTearDown(() => dir.delete(recursive: true));
    await File('${dir.path}/Demo.java').writeAsString('''
interface Repository {}
abstract class BaseService {}
class Helper {}
class UserService extends BaseService implements Repository {
    private Repository repository;
    void run() { new Helper(); }
}
''');

    final (nodes, relations, count) = await ProjectScanner().scanProject(
      dir.path,
    );
    final service = nodes.singleWhere((n) => n.name == 'UserService');
    final byName = {for (final node in nodes) node.name: node};
    expect(count, 1);
    expect(nodes.length, 4);
    expect(byName['Repository']!.isAbstract, isTrue);
    expect(byName['BaseService']!.isAbstract, isTrue);
    expect(
      relations,
      containsAll([
        ClassRelation(
          fromClassId: service.id,
          toClassId: byName['BaseService']!.id,
          type: 'inheritance',
        ),
        ClassRelation(
          fromClassId: service.id,
          toClassId: byName['Repository']!.id,
          type: 'inheritance',
        ),
        ClassRelation(
          fromClassId: service.id,
          toClassId: byName['Repository']!.id,
          type: 'usage',
        ),
        ClassRelation(
          fromClassId: service.id,
          toClassId: byName['Helper']!.id,
          type: 'usage',
        ),
      ]),
    );
  });

  test('TypeScript: .ts и .tsx дают классы и связи', () async {
    final dir = await Directory.systemTemp.createTemp('code_graph_ts_');
    addTearDown(() => dir.delete(recursive: true));
    await File('${dir.path}/base.ts').writeAsString('''
export interface Store {}
export abstract class Base {}
export class Helper {}
''');
    await File('${dir.path}/client.tsx').writeAsString('''
export class Client extends Base implements Store {
    private helper: Helper;
    run() { return new Helper(); }
}
''');

    final (nodes, relations, count) = await ProjectScanner().scanProject(
      dir.path,
    );
    final byName = {for (final node in nodes) node.name: node};
    final client = byName['Client']!;
    expect(count, 2);
    expect(nodes.length, 4);
    expect(byName['Store']!.isAbstract, isTrue);
    expect(byName['Base']!.isAbstract, isTrue);
    expect(
      relations,
      containsAll([
        ClassRelation(
          fromClassId: client.id,
          toClassId: byName['Base']!.id,
          type: 'inheritance',
        ),
        ClassRelation(
          fromClassId: client.id,
          toClassId: byName['Store']!.id,
          type: 'inheritance',
        ),
        ClassRelation(
          fromClassId: client.id,
          toClassId: byName['Helper']!.id,
          type: 'usage',
        ),
      ]),
    );
  });
}
