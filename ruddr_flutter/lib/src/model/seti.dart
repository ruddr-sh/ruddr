import 'seti_map.dart';

export 'seti_map.dart' show SetiIcon, SetiInk, setiIcons;

// A file's mark (review.md, *File icons*; review-r5/p1 A): Seti's, VS
// Code's own set, picked from its map as VS Code picks it, the set coming
// whole with its own map (seti_map.dart).

/// The id of Seti's mark for the file at [path], as VS Code picks one: by
/// its whole name; else by its longest extension Seti names, `spy.yaml`
/// before `yaml`; else by its language, as VS Code's built-in languages
/// name it ([languageOf]); else its plain mark. Names are read in lower
/// case, as VS Code reads them.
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

/// The language VS Code's built-in languages give the file at [path], by
/// its id, as VS Code's languages pick one: by its whole name; else by the
/// longest of their patterns it matches, on its path for one with a `/`,
/// else on its name; else by the longest end of its name they name, such
/// as `.dart`; a later language's winning a tie. None for a file none
/// names.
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
      longest(languageExtensions.entries, name.endsWith);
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
