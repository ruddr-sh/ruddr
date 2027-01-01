import '../said_duration.dart' show limitWords;

// Why a package couldn't be prepared, in one line for people (L725), from what
// its language's tool said of it: never a path of this PC's, nor a stack, nor who
// a URL signs in as.

/// How a line of a tool's errors that concludes what's wrong reads, a pattern,
/// and what's [told] of it, `$1` its first group and so on. One that needs what
/// a line before it says too spans both, `\n` between two lines, each with no
/// spaces at its ends and none of them empty.
typedef Fault = ({String line, String told});

/// What the first of [faults] that [said], a tool's errors, reads as tells of
/// it, else the first line with words of its own.
String faultLineOf(String said, List<Fault> faults) {
  final lines = [
    for (final line
        in said
            .replaceAll(_colours, '')
            .replaceAllMapped(
              _quotedPath,
              (match) => '${match[1]}${match[2]}${match[1]}',
            )
            .split('\n'))
      if (line.trim() case final words
          when words.isNotEmpty && !_stack.hasMatch(words))
        words,
  ];
  final whole = lines.join('\n');
  for (final fault in faults) {
    final match = RegExp(fault.line, multiLine: true).firstMatch(whole);
    if (match == null) continue;
    return _lineOf(
      fault.told.replaceAllMapped(
        RegExp(r'\$(\d)'),
        (group) => match.group(int.parse(group.group(1)!)) ?? '',
      ),
    );
  }
  final line = lines.where(_hasWords).firstOrNull;
  if (line == null) return 'Its tool stopped, and said nothing.';
  return _lineOf('${line[0].toUpperCase()}${line.substring(1)}');
}

/// That its tool ran past [limit], and was ended.
String tookTooLongLine(Duration limit) =>
    'It took longer than ${limitWords(limit)}.';

/// That nothing came of its tool for [limit] as it downloaded, and it was
/// ended.
String wentQuietLine(Duration limit) =>
    'Nothing came of its download for ${limitWords(limit)}.';

/// That its tool, [command], couldn't be started.
String didNotStartLine(String command) =>
    "${command.split(RegExp(r'[\\/]')).last} didn't start on this PC.";

/// The most letters of it that are told.
const _most = 240;

/// A terminal's colours, and a frame of a Dart stack.
final _colours = RegExp(r'\x1B\[[0-9;]*m');
final _stack = RegExp(r'^#\d+ +');

/// A folder or a file by its path from this PC's root or its home, on Linux
/// and on Windows, up to its last name. A URL's isn't one.
final _path = RegExp(
  r'''(?:file://|(?<![\w.:/~\\-]))(?:~|[A-Za-z]:)?(?:[\\/][^\\/\s"'`,;()]+)*[\\/]([^\\/\s"'`,;()]+)[\\/]?''',
);

/// One in quotes, the quote and its last name, which tells where it ends when
/// a folder's name holds a space (S933).
final _quotedPath = RegExp(
  r'''(["'`])(?:file://)?(?:~|[A-Za-z]:)?[\\/][^"'`\n]*?([^\\/"'`\n]+)[\\/]?\1''',
);

/// Who a URL signs in as, its password too.
final _signsIn = RegExp(r'(?<=://)[^/@\s]+@');

String _lineOf(String words) => _cut(_ended(_withoutFolders(words)));

bool _hasWords(String line) => line.contains(RegExp('[A-Za-z]{2}'));

String _withoutFolders(String line) => line
    .replaceAll(_signsIn, '')
    .replaceAllMapped(_path, (match) => match.group(1)!);

String _ended(String line) =>
    line.endsWith('.') || line.endsWith('…') ? line : '$line.';

String _cut(String line) => line.length <= _most
    ? line
    : '${line.substring(0, _most - 1).trimRight()}…';
