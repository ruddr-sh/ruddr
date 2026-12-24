import 'dart:io';

import 'package:analyzer/dart/analysis/utilities.dart';
import 'package:analyzer/dart/ast/ast.dart';

/// The changelog's own tool as it is here, for a test's checkout that runs
/// it: each of its files by its path in the repository, `tool/changelog.dart`
/// and those that it or another of them imports by a path, so one it's split
/// into comes along (L545). A package's tests, in its folder, call it.
Future<Map<String, String>> changelogTool() async {
  final files = <String, String>{};
  final toRead = [Uri(path: 'tool/changelog.dart')];
  while (toRead.isNotEmpty) {
    final file = toRead.removeLast();
    if (files.containsKey(file.path)) continue;
    final text = await File('../${file.path}').readAsString();
    files[file.path] = text;
    for (final directive in parseString(content: text).unit.directives) {
      if (directive case UriBasedDirective(:final uri)) {
        final taken = Uri.parse(uri.stringValue!);
        if (!taken.hasScheme) toRead.add(file.resolveUri(taken));
      }
    }
  }
  return files;
}
