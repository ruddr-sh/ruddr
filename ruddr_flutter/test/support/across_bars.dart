import 'dart:io';

// The guard on the app's bars across (A773; scroll.md, *What's wider than its
// room*): what's wider than its room stands in a `WideBlock`, whose bar has a
// lane of its own, and a row of tabs rolls in a `SideRoll`, with none. A
// scroll across by itself takes the app's bar on its last line's words.

/// The files whose scroll across has its bar at its pane's foot, under no
/// words it covers: the terminal, which shows a screen wider than its room.
const barsAtTheirPanesFoot = {'lib/src/shell/live_terminal.dart'};

/// A scroll view's name as its constructor is called.
final _scroll = RegExp(
  r'\b(SingleChildScrollView|GlideScrollView|CustomScrollView|ListView'
  r'(?:\.builder|\.separated|\.custom)?)\(',
);
final _across = RegExp(r'scrollDirection:\s*Axis\.horizontal');
final _bar = RegExp(r'scrollbar:\s*true');
final _comment = RegExp(r'//[^\n]*');

/// The lines of [source], from the file at [path], on which a scroll across
/// that would take a bar on its words begins, each as `path:line: the line`:
/// any of Flutter's own, and the app's where it asks for its bar.
List<String> barsAcrossIn(String path, String source) {
  final code = source.replaceAllMapped(
    _comment,
    (comment) => ' ' * comment.group(0)!.length,
  );
  final lines = source.split('\n');
  return [
    for (final found in _scroll.allMatches(code))
      if (_argumentsAt(code, found.end) case final arguments
          when _across.hasMatch(arguments) &&
              (found[1] != 'GlideScrollView' || _bar.hasMatch(arguments)))
        () {
          final line = '\n'.allMatches(code.substring(0, found.start)).length;
          return '$path:${line + 1}: ${lines[line].trim()}';
        }(),
  ];
}

/// The arguments of the call whose bracket opened just before [from], those of
/// the calls among them left out.
String _argumentsAt(String code, int from) {
  final own = StringBuffer();
  var depth = 0;
  for (var at = from; at < code.length; at++) {
    final each = code[at];
    if ('([{'.contains(each)) depth++;
    if (')]}'.contains(each)) depth--;
    if (depth < 0) break;
    if (depth == 0) own.write(each);
  }
  return own.toString();
}

/// Those in the app's code in `lib`, but in [barsAtTheirPanesFoot].
List<String> barsAcrossInLib() => [
  for (final file in Directory('lib').listSync(recursive: true))
    if (file is File &&
        file.path.endsWith('.dart') &&
        !barsAtTheirPanesFoot.contains(file.path))
      ...barsAcrossIn(file.path, file.readAsStringSync()),
];
