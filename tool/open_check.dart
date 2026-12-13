import 'dart:convert';
import 'dart:io';

/// Checks that the open paths name none of the owner's other projects
/// (S441; go-to-market/p1 A; AGENTS.md, *The open paths name neither*):
/// fails, naming each file and line, when a file git tracks under
/// [openPaths] holds one of the words in [wordsFile], in any case.
///
/// The words live in [wordsFile], tracked at the repository's root,
/// outside the open paths, so that neither this check nor its tests name
/// them: one a line, blank lines aside. It refuses to run without it. It
/// reads the files git tracks, as the working tree holds them, so a
/// scratch or an ignored file never counts, and it holds nothing to allow:
/// a name found is a name to rename.
///
/// A kit's terminal recording (`terminal/<name>.jsonl`), whose output and
/// input are base64, a chunk a line, is read as the recordings' sanitizer
/// hides it (`ruddr_server/tool/sanitize_recording.dart`, `terminal`):
/// each way's stream decoded whole, so that a word two chunks split counts,
/// at the line of the chunk it starts in.
///
/// Run from the repository's root, with the Dart SDK alone:
/// `dart run tool/open_check.dart [<path>…]`. Paths given narrow it to
/// those, each an open path or inside one once its `.` and `..` are read,
/// as while a package's own rename is still to land.
Future<void> main(List<String> arguments) async {
  final narrowed = <String>[];
  for (final path in arguments) {
    final normal = _normalized(path);
    if (normal == null ||
        !openPaths.any(
          (open) => normal == open || normal.startsWith('$open/'),
        )) {
      _fail(
        'open: $path is in none of the open paths: ${openPaths.join(', ')}',
      );
    }
    narrowed.add(normal);
  }
  final words = File(wordsFile);
  if (!words.existsSync()) {
    _fail(
      'open: no $wordsFile here. Run this script from the root of the '
      'repository: `dart run tool/open_check.dart`.',
    );
  }
  final named = [
    for (final line in words.readAsLinesSync())
      if (line.trim().isNotEmpty) line.trim().toLowerCase(),
  ];
  final listed = await Process.run('git', [
    'ls-files',
    '-z',
    '--',
    ...(narrowed.isEmpty ? openPaths : narrowed),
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
  for (final path in paths) {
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
      final lower = line.toLowerCase();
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
  if (found.isEmpty) {
    stdout.writeln(
      'open: ${_counted(read, 'tracked file')} under the open paths '
      '${_name(read)} none of the ${_counted(named.length, 'word')} in $wordsFile',
    );
    return;
  }
  _fail(
    'open: ${_counted(found.length, 'line')} under the open paths '
    '${_name(found.length)} a word of $wordsFile. Rename each to a made-up one:\n'
    '${found.map((line) => '  $line').join('\n')}',
  );
}

/// The paths that go public (go-to-market/p1 A), from the repository's
/// root: the cloud's client and its pass where the cloud keeps them, beside
/// its server and its site, which stay private.
const openPaths = [
  'ruddr_flutter',
  'ruddr_server',
  'ruddr_client',
  'ruddr_cloud/ruddr_cloud_client',
  'ruddr_cloud/ruddr_pass',
  'tool',
  '.github',
];

/// The words no open path may hold, at the repository's root.
const wordsFile = 'open_check.words';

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
