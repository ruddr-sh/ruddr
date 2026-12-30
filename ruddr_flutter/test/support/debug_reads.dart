import 'dart:io';

// The guard on Flutter's debug-only members (L746): each is false, null or
// empty in a release build, so what the app decides by one works in every
// test and never in the installed app.

/// What the app may name anywhere: words said to a log, names given to its
/// own pieces, members of Flutter's that it overrides, which only Flutter's
/// tools read, and the platform a test sets.
const _free = {
  'debugPrint',
  'debugLabel',
  'debugName',
  'debugOwner',
  'debugFillProperties',
  'debugVisitOnstageChildren',
  'debugTypicalAncestorWidgetClass',
  'debugDefaultTargetPlatformOverride',
};

/// A member named as Flutter names those of a debug build, ours for such a
/// build alone among them, but as the name of an argument, which is given and
/// not read.
final _debugMember = RegExp(r'\b_?debug[A-Z]\w*\b(?!:)');

/// A function or a getter of ours for a debug build alone, named as Flutter
/// names its own, `_debugLaying`: it reads such members in its body, and is
/// itself read only inside an `assert`.
final _debugFunction = RegExp(
  r'\b_debug[A-Z]\w*\s*(?:\([^()]*\)\s*)?(?:\{|=>)',
);

/// What isn't code: a comment, or words between quotes on one line.
final _notCode = RegExp(
  r"//[^\n]*|/\*[\s\S]*?\*/"
  r"|'(?:\\.|[^'\\\n])*'"
  r'|"(?:\\.|[^"\\\n])*"',
);

final _assert = RegExp(r'\bassert\s*\(');

/// Each debug-only member that [source], from the file at [path], reads
/// outside an `assert` and outside a [_debugFunction], as
/// `path:line: the member`.
List<String> debugReadsIn(String path, String source) {
  final code = _codeOf(source);
  final debugOnly = [
    for (final found in _assert.allMatches(code))
      (from: found.start, to: _endOf(code, found.end)),
    for (final found in _debugFunction.allMatches(code))
      (from: found.start, to: _endOf(code, found.end)),
  ];
  return [
    for (final read in _debugMember.allMatches(code))
      if (!_free.contains(read[0]) &&
          !debugOnly.any(
            (each) => read.start >= each.from && read.end <= each.to,
          ))
        '$path:${'\n'.allMatches(code.substring(0, read.start)).length + 1}: '
            '${read[0]}',
  ];
}

/// The debug-only members that the app's code in `lib` reads outside an
/// `assert`, as [debugReadsIn] finds them.
List<String> debugReadsInLib() => [
  for (final file in Directory('lib').listSync(recursive: true))
    if (file is File && file.path.endsWith('.dart'))
      ...debugReadsIn(file.path, file.readAsStringSync()),
];

/// [source] with its comments and its words blank, but the code that words
/// hold in `${…}`, every line and letter in its place.
String _codeOf(String source) => source.replaceAllMapped(_notCode, (found) {
  final words = found[0]!;
  if (!words.startsWith('/') && words.contains(r'${')) return words;
  return words.replaceAll(RegExp(r'[^\n]'), ' ');
});

/// Where what begins just before [from] in [code] ends: at the bracket that
/// closes the one opened there, or, after a `=>`, at its `;`.
int _endOf(String code, int from) {
  final arrow = code[from - 1] == '>';
  var open = arrow ? 0 : 1;
  for (var at = from; at < code.length; at++) {
    if ('({['.contains(code[at])) open++;
    if (')}]'.contains(code[at]) && --open == 0 && !arrow) return at;
    if (arrow && open == 0 && code[at] == ';') return at;
  }
  return code.length;
}
