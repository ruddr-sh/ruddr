import 'seti_map.dart';

export 'seti_map.dart' show SetiIcon, SetiInk, setiIcons;

// A file's mark (review.md, *File icons*; review-r5/p1 A): Seti's, VS
// Code's own set, picked from its map as VS Code picks it, the set coming
// whole with its own map (seti_map.dart).

/// The id of Seti's mark for the file at [path], as VS Code picks one: by
/// its whole name; else by its longest extension Seti names, `test.js`
/// before `js`; else by its language, as VS Code's languages name it
/// ([languageOf]); else its plain mark. Names are read in lower case, as
/// VS Code reads them.
String setiIdOf(String path) {
  final lower = path.toLowerCase();
  final name = lower.substring(lower.lastIndexOf('/') + 1);
  if (setiFileNames[name] case final id?) return id;
  for (
    var dot = name.indexOf('.');
    dot >= 0;
    dot = name.indexOf('.', dot + 1)
  ) {
    if (setiFileExtensions[name.substring(dot + 1)] case final id?) return id;
  }
  if (setiLanguageIds[languageOf(path)] case final id?) return id;
  return setiFile;
}

/// Seti's mark for the file at [path] ([setiIdOf]).
SetiIcon setiIconOf(String path) => setiIcons[setiIdOf(path)]!;

/// The languages the app knows beside VS Code's built-in ones, by the ends
/// of names they name, as their VS Code extensions add them: Serverpod's,
/// its model files (review.md, *File icons*; L394), from
/// serverpod.serverpod 1.6.0's `package.json`.
const extensionLanguageExtensions = <String, String>{
  '.spy.yaml': 'serverpod',
  '.spy.yml': 'serverpod',
  '.spy': 'serverpod',
};

/// The marks those languages bring, by their ids, the same in light and
/// dark, as their extensions draw them: Serverpod's server on three legs.
/// Their notices ship beside them (`LICENSE.txt`).
const languageMarks = <String, String>{
  'serverpod': 'assets/marks/serverpod/serverpod.png',
};

/// The mark of the language of the file at [path], drawn in place of
/// Seti's, as VS Code draws a language's own mark for a file Seti marks
/// with its plain one alone (its map's `showLanguageModeIcons`): none
/// when Seti has a mark of its own for the file, or its language none.
String? languageMarkOf(String path) =>
    setiIdOf(path) == setiFile ? languageMarks[languageOf(path)] : null;

/// The language VS Code's languages give the file at [path], by its id, as
/// VS Code picks one: by its whole name; else by the longest of their
/// patterns it matches, on its path for one with a `/`, else on its name;
/// else by the longest end of its name they name, such as `.dart`, or
/// `.spy.yaml` before `.yaml`; a later language's winning a tie. Its
/// languages are its built-in ones and those the app's extensions add
/// ([extensionLanguageExtensions]). None for a file none names.
String? languageOf(String path) {
  final lower = path.toLowerCase();
  final name = lower.substring(lower.lastIndexOf('/') + 1);
  if (languageNames[name] case final id?) return id;
  String? longest(
    Iterable<MapEntry<String, String>> entries,
    bool Function(String) matches,
  ) {
    MapEntry<String, String>? found;
    for (final entry in entries.toList().reversed) {
      if (entry.key.length > (found?.key.length ?? -1) && matches(entry.key)) {
        found = entry;
      }
    }
    return found?.value;
  }

  return longest(
        languagePatterns.entries,
        (pattern) =>
            _globOf(pattern).hasMatch(pattern.contains('/') ? lower : name),
      ) ??
      longest([
        ...languageExtensions.entries,
        ...extensionLanguageExtensions.entries,
      ], name.endsWith);
}

/// Each pattern of [languagePatterns] as a pattern of the whole path or
/// name: `**` any folders, `*` any run within a name, `?` one of its
/// letters.
final _globs = <String, RegExp>{};

RegExp _globOf(String pattern) => _globs[pattern] ??= RegExp(
  '^${pattern.splitMapJoin(RegExp(r'\*\*/|/\*\*|\*\*|\*|\?'), onMatch: (match) => switch (match[0]) {
    '**/' => '(?:.*/)?',
    '/**' => '(?:/.*)?',
    '**' => '.*',
    '*' => '[^/]*',
    _ => '[^/]',
  }, onNonMatch: RegExp.escape)}\$',
);
