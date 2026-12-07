import 'dart:developer' as developer;
import 'dart:io';

import '../models/class_node.dart';
import '../models/class_relation.dart';
import 'parsers/language_parser.dart';
import 'parsers/dart_parser.dart';
import 'parsers/python_parser.dart';
import 'parsers/csharp_parser.dart';
import 'parsers/brace_parser.dart';

class ProjectScanner {
  final List<LanguageParser> _parsers = [
    DartParser(),
    PythonParser(),
    CSharpParser(),
    BraceParser.java(),
    BraceParser.typescript(),
  ];

  Future<(List<ClassNode>, List<ClassRelation>, int)> scanProject(
    String rootPath,
  ) async {
    final allNodes = <ClassNode>[];
    final allRelations = <ClassRelation>[];
    int filesCount = 0;

    final dir = Directory(rootPath);
    if (!await dir.exists()) {
      throw FileSystemException('Папка проекта не найдена', rootPath);
    }

    final filesToParse = <File>[];
    final parsersForFiles = <LanguageParser>[];
    final ignoredFolders = [
      '.venv',
      'venv',
      'node_modules',
      '.git',
      'build',
      '__pycache__',
    ];

    try {
      await for (final entity in dir.list(
        recursive: true,
        followLinks: false,
      )) {
        if (entity is File) {
          // Проверяем, не лежит ли файл в мусорной папке
          bool isIgnored = false;
          for (final folder in ignoredFolders) {
            if (entity.path.contains('/$folder/') ||
                entity.path.contains('\\$folder\\')) {
              isIgnored = true;
              break;
            }
          }
          if (isIgnored) continue;

          // Игнорируем слишком большие файлы (больше 1 МБ)
          try {
            final size = await entity.length();
            if (size > 1024 * 1024) continue;
          } catch (_) {
            continue;
          }

          // Ищем подходящий парсер
          for (final parser in _parsers) {
            if (parser.canParse(entity.path)) {
              filesToParse.add(entity);
              parsersForFiles.add(parser);
              filesCount++;
              break;
            }
          }
        }
      }
    } catch (e) {
      developer.log('Ошибка при чтении директории: $e');
      rethrow;
    }

    // ПРОХОД 1: Находим все классы
    for (int i = 0; i < filesToParse.length; i++) {
      final nodes = await parsersForFiles[i].extractClasses(filesToParse[i]);
      allNodes.addAll(nodes);
    }

    // У одноимённых классов могут быть разные файлы и языки.
    final classesByName = <String, List<ClassNode>>{};
    for (final node in allNodes) {
      classesByName.putIfAbsent(node.name, () => []).add(node);
    }
    final knownClassNames = classesByName.keys.toSet();
    final nodesById = {for (final node in allNodes) node.id: node};

    // ПРОХОД 2: Ищем связи
    for (int i = 0; i < filesToParse.length; i++) {
      final relations = await parsersForFiles[i].extractRelations(
        filesToParse[i],
        knownClassNames,
      );

      for (final rel in relations) {
        final source = nodesById[rel.fromClassId];
        final candidates = classesByName[rel.toClassId] ?? const <ClassNode>[];
        if (source == null || candidates.isEmpty) continue;

        final inFile = candidates
            .where((n) => n.filePath == source.filePath)
            .toList();
        final inLanguage = candidates
            .where((n) => n.language == source.language)
            .toList();
        final matches = inFile.isNotEmpty ? inFile : inLanguage;
        // Если имя остаётся неоднозначным, не рисуем произвольную связь.
        if (matches.length == 1) {
          allRelations.add(
            ClassRelation(
              fromClassId: rel.fromClassId,
              toClassId: matches.single.id,
              type: rel.type,
            ),
          );
        }
      }
    }

    // УДАЛЯЕМ ДУБЛИКАТЫ: используем Map, где ключ — это ID класса
    final uniqueNodesMap = <String, ClassNode>{};
    for (final node in allNodes) {
      uniqueNodesMap[node.id] = node;
    }
    final uniqueNodes = uniqueNodesMap.values.toList();

    final uniqueRelations = allRelations.toSet().toList();
    developer.log(
      'Сканирование завершено. Файлов: $filesCount, Классов: ${uniqueNodes.length}, Связей: ${uniqueRelations.length}',
    );
    return (uniqueNodes, uniqueRelations, filesCount);
  }
}
