import 'dart:io';

import '../../models/class_node.dart';
import '../../models/class_relation.dart';
import 'language_parser.dart';

/// Базовый разбор классов Java и TypeScript без дополнительных зависимостей.
class BraceParser implements LanguageParser {
  @override
  final String languageName;
  final Set<String> extensions;
  final RegExp _fieldType;

  BraceParser.java()
    : languageName = 'Java',
      extensions = const {'.java'},
      _fieldType = RegExp(
        r'^[ \t]*(?:(?:public|private|protected|static|final|volatile|transient)\s+)*([A-Za-z_$]\w*)\s+[A-Za-z_$]\w*\s*(?:[;=])',
        multiLine: true,
      );

  BraceParser.typescript()
    : languageName = 'TypeScript',
      extensions = const {'.ts', '.tsx'},
      _fieldType = RegExp(
        r'^[ \t]*(?:(?:public|private|protected|readonly|static|declare|override|abstract)\s+)*[A-Za-z_$]\w*[!?]?\s*:\s*([A-Za-z_$]\w*)\b',
        multiLine: true,
      );

  static final _declaration = RegExp(
    r'^[ \t]*((?:(?:export|default|declare|public|private|protected|final|abstract|sealed|static)\s+)*)'
    r'(class|interface)\s+([A-Za-z_$]\w*)',
    multiLine: true,
  );
  static final _extends = RegExp(r'\bextends\s+(.+?)(?=\bimplements\b|$)');
  static final _implements = RegExp(r'\bimplements\s+(.+)$');
  static final _constructorCall = RegExp(r'\bnew\s+([A-Za-z_$]\w*)\s*\(');

  @override
  bool canParse(String filePath) =>
      extensions.any((extension) => filePath.endsWith(extension));

  @override
  Future<List<ClassNode>> extractClasses(File file) async {
    final content = await file.readAsString();
    return _declaration.allMatches(content).map((match) {
      final name = match.group(3)!;
      return ClassNode(
        id: '${file.path}:$name',
        name: name,
        filePath: file.path,
        line: '\n'.allMatches(content.substring(0, match.start)).length + 1,
        language: languageName,
        isAbstract:
            match.group(2) == 'interface' ||
            RegExp(r'\babstract\b').hasMatch(match.group(1)!),
      );
    }).toList();
  }

  @override
  Future<List<ClassRelation>> extractRelations(
    File file,
    Set<String> knownClassNames,
  ) async {
    final content = await file.readAsString();
    final declarations = _declaration.allMatches(content).toList();
    final relations = <ClassRelation>[];

    for (var i = 0; i < declarations.length; i++) {
      final match = declarations[i];
      final name = match.group(3)!;
      final fromId = '${file.path}:$name';
      final open = content.indexOf('{', match.end);
      if (open < 0 ||
          (i + 1 < declarations.length && open > declarations[i + 1].start)) {
        continue;
      }

      final header = content
          .substring(match.end, open)
          .replaceAll(RegExp(r'<[^<>]*>'), ' ')
          .replaceAll(RegExp(r'\s+'), ' ');
      for (final section in [
        _extends.firstMatch(header)?.group(1),
        _implements.firstMatch(header)?.group(1),
      ]) {
        if (section == null) continue;
        for (final base in section.split(',')) {
          final type = base.trim().split('.').last.trim();
          if (knownClassNames.contains(type) && type != name) {
            relations.add(
              ClassRelation(
                fromClassId: fromId,
                toClassId: type,
                type: 'inheritance',
              ),
            );
          }
        }
      }

      final close = _closingBrace(content, open);
      final body = content.substring(open + 1, close);
      for (final regex in [_fieldType, _constructorCall]) {
        for (final use in regex.allMatches(body)) {
          final type = use.group(1)!;
          if (knownClassNames.contains(type) && type != name) {
            relations.add(
              ClassRelation(
                fromClassId: fromId,
                toClassId: type,
                type: 'usage',
              ),
            );
          }
        }
      }
    }
    return relations.toSet().toList();
  }

  int _closingBrace(String content, int open) {
    var depth = 0;
    for (var i = open; i < content.length; i++) {
      if (content[i] == '{') depth++;
      if (content[i] == '}') depth--;
      if (depth == 0) return i;
    }
    return content.length;
  }
}
