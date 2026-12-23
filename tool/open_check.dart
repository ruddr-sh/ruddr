import 'dart:convert';
import 'dart:io';

/// Checks that the open paths name none of the owner's other projects
/// (S441; go-to-market/p1 A): fails, naming each file and line, when a file
/// git tracks under [openPaths], or the commit's message given, holds one of
/// the words, in any case. In the public repository, whose tree holds
/// [_publicFile], every file git tracks is open.
///
/// The words come from the file `--words` names, kept outside what goes
/// public, so that neither this check nor its tests name them: one a line,
/// blank lines aside. With none named, as on GitHub, it checks no words,
/// says so and passes; one named that isn't there fails it. It reads the
/// files git tracks, as the working tree holds them, so a scratch or an
/// ignored file never counts. A name found is a name to rename: it allows no
/// file or folder.
///
/// A line of the words' file that starts with `leave: ` is no word, but a
/// phrase that holds one as plain English, as a licence's text may, which
/// can't be reworded (S584). It's left wherever it stands on one line exactly
/// as written, its capitals too; the word beside it still counts.
///
/// A kit's terminal recording (`terminal/<name>.jsonl`), whose output and
/// input are base64, a chunk a line, is read as the recordings' sanitizer
/// hides it (`ruddr_server/tool/sanitize_recording.dart`, `terminal`):
/// each way's stream decoded whole, so that a word two chunks split counts,
/// at the line of the chunk it starts in.
///
/// Run from the repository's root, with the Dart SDK alone:
///
///     dart run tool/open_check.dart [--words <file>] [--message <file>] [<path>…]
///
/// `--message` reads the file too, a commit's message, since a message goes
/// public with its commit. Paths given narrow it to those, each an open
/// path or inside one once its `.` and `..` are read, as while a package's
/// own rename is still to land.
Future<void> main(List<String> arguments) async {
  final public = File(_publicFile).existsSync();
  String? wordsFile;
  String? messageFile;
  final narrowed = <String>[];
  for (var i = 0; i < arguments.length; i++) {
    final argument = arguments[i];
    if (argument.startsWith('--')) {
      if (i + 1 == arguments.length ||
          !const ['--words', '--message'].contains(argument)) {
        _fail(_usage);
      }
      final file = arguments[++i];
      argument == '--words' ? wordsFile = file : messageFile = file;
      continue;
    }
    final normal = _normalized(argument);
    if (normal == null ||
        !public &&
            !openPaths.any(
              (open) => normal == open || normal.startsWith('$open/'),
            )) {
      _fail(
        public
            ? 'open: $argument is outside this repository.'
            : 'open: $argument is in none of the open paths: '
                  '${openPaths.join(', ')}',
      );
    }
    narrowed.add(normal.isEmpty ? '.' : normal);
  }
  if (wordsFile == null) {
    stdout.writeln(
      'open: no words file named (--words <file>): checked no words.',
    );
    return;
  }
  final words = File(wordsFile);
  if (!words.existsSync()) _fail('open: no words file at $wordsFile.');
  final message = messageFile == null ? null : File(messageFile);
  if (message != null && !message.existsSync()) {
    _fail('open: no message at $messageFile.');
  }
  final given = [
    for (final line in words.readAsLinesSync())
      if (line.trim().isNotEmpty) line.trim(),
  ];
  final named = [
    for (final line in given)
      if (!line.startsWith(_leave)) line.toLowerCase(),
  ];
  final left = [
    for (final line in given)
      if (line.startsWith(_leave)) line.substring(_leave.length),
  ];
  final listed = await Process.run('git', [
    'ls-files',
    '-z',
    '--',
    if (narrowed.isNotEmpty) ...narrowed else if (!public) ...openPaths,
  ], stdoutEncoding: utf8);
  if (listed.exitCode != 0) {
    _fail("open: git didn't list the tracked files:\n${listed.stderr}");
  }
  final paths = [
    for (final path in (listed.stdout as String).split('\x00'))
      if (path.isNotEmpty) path,
  ];
  final found = <String>[];
  var read = 0;
  for (final path in [...paths, ?messageFile]) {
    final file = File(path);
    // Tracked, but gone from the working tree: nothing there to name.
    if (!file.existsSync()) continue;
    read++;
    final lines = const LineSplitter().convert(
      utf8.decode(file.readAsBytesSync(), allowMalformed: true),
    );
    // Each word a line holds, once, by its line, as text then decoded.
    final hits = <(int, String, String)>{};
    for (final (index, line) in lines.indexed) {
      // A space in the phrase's place, so that what's around it makes no word.
      final lower = left
          .fold(line, (said, phrase) => said.replaceAll(phrase, ' '))
          .toLowerCase();
      for (final word in named) {
        if (lower.contains(word)) hits.add((index + 1, word, ''));
      }
    }
    if (_isTerminal(path)) hits.addAll(_inStreams(lines, named));
    // By line, those of one line as they came.
    final ordered = hits.indexed.toList()
      ..sort(
        (a, b) => a.$2.$1 == b.$2.$1
            ? a.$1.compareTo(b.$1)
            : a.$2.$1.compareTo(b.$2.$1),
      );
    found.addAll([
      for (final (_, (line, word, where)) in ordered)
        '$path:$line: $word$where',
    ]);
  }
  final inMessage = message == null ? '' : ' and the message';
  if (found.isEmpty) {
    final files = message == null ? read : read - 1;
    stdout.writeln(
      'open: ${_counted(files, 'tracked file')} under the open paths$inMessage '
      '${_name(read)} none of the ${_counted(named.length, 'word')} in $wordsFile',
    );
    return;
  }
  _fail(
    'open: ${_counted(found.length, 'line')} under the open paths$inMessage '
    '${_name(found.length)} a word of $wordsFile. Rename each to a made-up one:\n'
    '${found.map((line) => '  $line').join('\n')}',
  );
}

/// What starts a line of the words' file that holds a phrase to leave.
const _leave = 'leave: ';

/// The file the public repository's first commit adds, the number its builds
/// count on from (tool/changelog.dart), which no other tree holds.
const _publicFile = 'tool/build_offset';

/// The paths that go public (go-to-market/p1 A, p2 A), from the private
/// repository's root: the app's, the server's and the client's packages,
/// never the cloud's folder, which stays private, its client checked where
/// it's published, on pub.dev (L500); the guard's scripts, which the land
/// system's tests run; and the root's files both repositories hold.
const openPaths = [
  'ruddr_flutter',
  'ruddr_server',
  'ruddr_client',
  'tool',
  '.github',
  '.agents/skills/design-qa-coordinator/scripts',
  'changelog.d',
  'CHANGELOG.md',
  '.gitignore',
];

const _usage =
    'Usage: dart run tool/open_check.dart [--words <file>] [--message <file>] '
    '[<path>…]';

/// [path], a path from the repository's root, with its `.` and `..`
/// segments read, as git reads it: null for an absolute one, or one that
/// leaves the root.
String? _normalized(String path) {
  if (path.startsWith('/')) return null;
  final segments = <String>[];
  for (final segment in path.split('/')) {
    if (segment.isEmpty || segment == '.') continue;
    if (segment != '..') {
      segments.add(segment);
    } else if (segments.isEmpty) {
      return null;
    } else {
      segments.removeLast();
    }
  }
  return segments.join('/');
}

/// Whether [path] is a kit's terminal recording: a `.jsonl` in a folder
/// named `terminal`.
bool _isTerminal(String path) {
  final segments = path.split('/');
  return path.endsWith('.jsonl') &&
      segments.length > 1 &&
      segments[segments.length - 2] == 'terminal';
}

/// Where [words] fall in the streams of [lines], a terminal recording's:
/// each way's chunks, `{"out": <base64>}` and `{"in": <base64>}`, decoded
/// and joined, each word at the line of the chunk it starts in, in any
/// case. A line that isn't such a chunk joins neither.
Iterable<(int, String, String)> _inStreams(
  List<String> lines,
  List<String> words,
) sync* {
  for (final (way, said) in const [
    ('out', ' (in its decoded output)'),
    ('in', ' (in its decoded input)'),
  ]) {
    final stream = <int>[];
    // Where each chunk starts in the stream, and its line.
    final starts = <(int, int)>[];
    for (final (index, line) in lines.indexed) {
      final List<int> chunk;
      try {
        final entry = jsonDecode(line);
        if (entry is! Map || entry[way] is! String) continue;
        chunk = base64.decode(entry[way] as String);
      } on FormatException {
        continue;
      }
      starts.add((stream.length, index + 1));
      stream.addAll(chunk);
    }
    // ASCII's capitals folded, byte by byte, as a chunk may split a
    // character.
    final folded = [
      for (final byte in stream)
        byte >= 0x41 && byte <= 0x5a ? byte + 0x20 : byte,
    ];
    for (final word in words) {
      final sought = utf8.encode(word);
      for (var at = 0; at + sought.length <= folded.length; at++) {
        var match = true;
        for (var i = 0; match && i < sought.length; i++) {
          if (folded[at + i] != sought[i]) match = false;
        }
        if (match) {
          yield (starts.lastWhere((start) => start.$1 <= at).$2, word, said);
        }
      }
    }
  }
}

/// [count] [thing]s, as said.
String _counted(int count, String thing) =>
    count == 1 ? '1 $thing' : '$count ${thing}s';

/// The verb for [count] things that name.
String _name(int count) => count == 1 ? 'names' : 'name';

Never _fail(String message) {
  stderr.writeln(message);
  exit(1);
}
