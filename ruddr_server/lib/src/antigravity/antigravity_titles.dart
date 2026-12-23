import 'dart:async';
import 'dart:convert';
import 'dart:io';

import '../file_watch.dart';
import '../said_duration.dart';
import '../transcripts/session_titles.dart';

/// Antigravity's titles for its conversations, its sessions' titles
/// (L337's probe, agy 1.5.24): one file for each conversation it titled,
/// `annotations/<conversation>.pbtxt` in its home, a text protobuf whose
/// `title` field is the title, as agy writes it
/// (test/contract/kits/antigravity/annotations): its own, a few seconds
/// into an interactive conversation's first turn, and each `/rename`, which
/// writes the file again. A headless `agy -p` titles none. Read rather
/// than `conversation_summaries.db`, which holds the same title beside the
/// rest of its summary; read once for every conversation, then followed as
/// agy writes them, so a title it gives mid-run shows at once.
final class AntigravityTitles implements TitleIndex {
  /// Reads the titles in [home], `~/.gemini/antigravity-cli`, and follows
  /// them by the folder's watch. While the folder isn't watched, as it
  /// isn't there yet or its watch stopped, it's looked for every [lookAgain]
  /// on a timer from [timer], the clock's unless given; once it's watched
  /// again it's read whole once, for what came meanwhile, and from then on
  /// a file is read only on its event. While its watch fails, as one that
  /// can't start does ([watched]), each of those looks reads it whole.
  AntigravityTitles(
    String home, {
    this.lookAgain = const Duration(seconds: 5),
    Timer Function(Duration duration, void Function() callback)? timer,
    void Function(String message)? log,
  }) : folder = '$home/annotations',
       _timerOf = timer ?? Timer.new,
       _log = log ?? ((_) {}) {
    read = _scan(tell: false).then((_) => _follow(scanned: true));
  }

  /// Where agy keeps them.
  final String folder;

  /// How long it waits to look for the folder again while it isn't
  /// watched.
  final Duration lookAgain;

  final Timer Function(Duration duration, void Function() callback) _timerOf;
  final void Function(String message) _log;

  /// Each conversation's title, by its id.
  final _titles = <String, String>{};
  final _titled = StreamController<String>.broadcast();
  StreamSubscription<FileSystemEvent>? _watch;
  Timer? _timer;

  /// Whether its watch failed and none told an event since: said once.
  var _failing = false;
  var _closed = false;

  /// What a conversation's file ends in.
  static const _suffix = '.pbtxt';

  @override
  late final Future<void> read;

  @override
  String? of(String session) => _titles[session];

  @override
  Stream<String> get titled => _titled.stream;

  /// Watches the folder, reading it whole once first unless it was
  /// [scanned] just now; while it can't, looks again after [lookAgain].
  void _follow({required bool scanned}) {
    if (_closed || _watch != null) return;
    if (_watchFolder()) {
      if (!scanned) unawaited(_scan(tell: true));
    } else {
      _timer = _timerOf(lookAgain, () => _follow(scanned: false));
    }
  }

  /// Watches the folder for the files agy writes, renames or deletes;
  /// false when it isn't there. A watch that fails, as it starts or later,
  /// has it looked for again after [lookAgain] ([_failed]), and one that
  /// ends, at once ([_unwatched]).
  bool _watchFolder() {
    final directory = Directory(folder);
    if (!directory.existsSync()) return false;
    _watch = watched(directory.watch).listen(
      (event) {
        _failing = false;
        for (final path in [
          event.path,
          if (event case FileSystemMoveEvent(:final destination?)) destination,
        ]) {
          unawaited(_readFile(path, tell: true));
        }
      },
      onError: _failed,
      onDone: _unwatched,
    );
    return true;
  }

  /// Its watch failed with [error], as one does that can't start: said
  /// once, till a watch tells an event again. The folder is watched and
  /// read whole again after [lookAgain], never at once, as the next watch
  /// may fail the same.
  void _failed(Object error) {
    if (!_failing) {
      _log(
        'could not watch $folder, reading it every '
        '${saidDuration(lookAgain)}: $error',
      );
    }
    _failing = true;
    _drop();
    _timer = _timerOf(lookAgain, () => _follow(scanned: false));
  }

  /// Its watch ended, as its folder went: it looks for it again.
  void _unwatched() {
    _drop();
    _follow(scanned: false);
  }

  /// Lets its watch go.
  void _drop() {
    final watch = _watch;
    _watch = null;
    unawaited(watch?.cancel());
  }

  /// Reads every conversation's file, dropping the titles of those gone.
  Future<void> _scan({required bool tell}) async {
    final List<FileSystemEntity> files;
    try {
      files = await Directory(folder).list().toList();
    } on PathNotFoundException {
      return;
    } on FileSystemException catch (error) {
      _log('could not read $folder: $error');
      return;
    }
    final seen = <String>{};
    for (final file in files) {
      if (_idOf(file.path) case final id?) {
        seen.add(id);
        await _readFile(file.path, tell: tell);
      }
    }
    for (final id in [..._titles.keys]) {
      if (!seen.contains(id)) _take(id, null, tell: tell);
    }
  }

  /// Reads the file at [path], a conversation's, as its title now: none
  /// once it's gone. Any other file is no title.
  Future<void> _readFile(String path, {required bool tell}) async {
    final id = _idOf(path);
    if (id == null || _closed) return;
    try {
      _take(id, titleIn(await File(path).readAsString()), tell: tell);
    } on PathNotFoundException {
      _take(id, null, tell: tell);
    } on FileSystemException catch (error) {
      _log('could not read $path: $error');
    }
  }

  /// The conversation [path]'s file is of, its name less `.pbtxt`; null
  /// for any other file, as agy's temporary ones.
  String? _idOf(String path) {
    final name = path.substring(path.lastIndexOf('/') + 1);
    if (!name.endsWith(_suffix) || name.length == _suffix.length) return null;
    return name.substring(0, name.length - _suffix.length);
  }

  /// Takes [title] as conversation [id]'s, telling it when [tell] and it
  /// changed. A blank one is none.
  void _take(String id, String? title, {required bool tell}) {
    final now = title == null || title.trim().isEmpty ? null : title;
    if (_titles[id] == now) return;
    if (now == null) {
      _titles.remove(id);
    } else {
      _titles[id] = now;
    }
    if (tell && !_closed) _titled.add(id);
  }

  /// The `title` field of [text], a text protobuf as agy writes its
  /// annotations, `title:"Harbour notes"`, its escapes read; the last one
  /// when it holds several; null for none.
  static String? titleIn(String text) {
    String? title;
    for (final match in _field.allMatches(text)) {
      title = _unquote(match[1] ?? match[2]!);
    }
    return title;
  }

  /// A `title` field, its value in double quotes or single.
  static final _field = RegExp(
    r'''(?:^|[\s{;,])title\s*:\s*(?:"((?:[^"\\\n]|\\.)*)"|'((?:[^'\\\n]|\\.)*)')''',
  );

  /// The text a text protobuf's quoted string holds, its escapes read as
  /// Go's encoder, agy's, writes them: `\n`, `\r`, `\t`, a quote or a
  /// backslash escaped, a control byte as `\xHH`, and a code point as
  /// `\uHHHH` or `\UHHHHHHHH`.
  static String _unquote(String quoted) {
    final bytes = <int>[];
    var at = 0;
    while (at < quoted.length) {
      final escape = _escape.matchAsPrefix(quoted, at);
      if (escape == null) {
        bytes.addAll(utf8.encode(quoted[at]));
        at++;
        continue;
      }
      at = escape.end;
      final what = escape[1]!;
      switch (what[0]) {
        case 'n':
          bytes.add(0x0a);
        case 'r':
          bytes.add(0x0d);
        case 't':
          bytes.add(0x09);
        case 'x':
          bytes.add(int.parse(what.substring(1), radix: 16));
        case 'u' || 'U':
          final point = int.parse(what.substring(1), radix: 16);
          bytes.addAll(utf8.encode(String.fromCharCode(point)));
        default:
          bytes.addAll(utf8.encode(what));
      }
    }
    return utf8.decode(bytes, allowMalformed: true);
  }

  /// An escape in a quoted string, what follows its backslash.
  static final _escape = RegExp(
    r'\\(x[0-9A-Fa-f]{2}|u[0-9A-Fa-f]{4}|U[0-9A-Fa-f]{8}|.)',
  );

  @override
  Future<void> close() async {
    if (_closed) return;
    _closed = true;
    await read;
    _timer?.cancel();
    await _watch?.cancel();
    await _titled.close();
  }
}
