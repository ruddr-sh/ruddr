import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:ruddr_server/src/grok/grok_reader.dart';
import 'package:ruddr_server/src/grok/grok_sdk.dart';
import 'package:sqlite3/sqlite3.dart';
import 'package:test/test.dart';

import '../../contract/support/kit.dart';
import '../../hc/support/waits.dart' as waits;

/// Grok's own Node, which the reader runs on: the newest runtime's in your
/// Grok's home, `~/.grok` ([GrokReader.nodeOf]), once Cursor's SDK is here
/// for the reader ([installGrokSdk]).
///
/// Throws [StateError] where there's none, so the tests of Grok's reader
/// fail, never skip, without it.
String grokNode() {
  installGrokSdk();
  return grokNodeAlone();
}

/// Grok's own Node, for a test whose reader runs on an SDK of the test's
/// own: this machine's isn't looked for, nor fetched.
///
/// Throws [StateError] where there's none.
String grokNodeAlone() {
  final node = GrokReader.nodeOf('${Platform.environment['HOME']}/.grok');
  if (node == null) {
    throw StateError(
      'Grok\'s own Node isn\'t in ~/.grok/runtime: install Grok, and run it '
      'once',
    );
  }
  return node;
}

/// Gives every reader a test starts Cursor's SDK ([GrokSdk.here]), fetched
/// from npm into your caches as `tool/grok_sdk.dart` does, once per test
/// file (S397): [grokNode] calls it, and a test whose reader starts no Node
/// of Grok's calls it itself. It's fetched before a reader needs it, as a
/// reader that starts without it waits, which a test's own times don't
/// count. The tool fetches it once, under a lock, however many test files
/// ask together, and it's looked for first, so it runs only until it's here.
///
/// Throws [StateError] when it can't come, with what the tool said.
void installGrokSdk() {
  final sdk = GrokSdk.inCaches();
  GrokSdk.here ??= sdk;
  if (sdk.ready != null) return;
  final fetched = Process.runSync('dart', ['run', 'tool/grok_sdk.dart']);
  if (fetched.exitCode != 0) {
    throw StateError(
      'Fetching Cursor\'s SDK, which Grok\'s reader runs on, failed '
      '(exit ${fetched.exitCode}):\n${fetched.stderr}',
    );
  }
}

/// The lines Grok's reader gives of [turns], a conversation's turns as
/// its store holds them (`agentConversationTurn`), read by its own lines'
/// maker (`grok/transcript_lines.mjs`'s `linesOf`) on Grok's Node, for a
/// step its kit holds no recording of (mechanics only).
Future<List<Map<String, Object?>>> grokLinesOfTurns(
  List<Map<String, Object?>> turns,
) async {
  final script = File(
    '${File(GrokReader.scriptHere()).parent.path}/transcript_lines.mjs',
  ).uri;
  final read = await Process.run(grokNode(), [
    '--input-type=module',
    '-e',
    "import { linesOf } from '$script';\n"
        'const turns = JSON.parse(process.argv[1]);\n'
        'for (const line of linesOf({}, turns)) '
        'process.stdout.write(JSON.stringify(line) + "\\n");\n',
    jsonEncode(turns),
  ]);
  if (read.exitCode != 0) {
    throw StateError('Grok\'s lines maker failed: ${read.stderr}');
  }
  return [
    for (final line in const LineSplitter().convert(read.stdout as String))
      if (line.isNotEmpty) (jsonDecode(line) as Map).cast<String, Object?>(),
  ];
}

/// A Grok home holding the model cache Grok's kit recorded, as `grok
/// models` writes it there (S318), gone after the test or group that made
/// it (mechanics only).
Future<String> grokModelsHome() async {
  final home = await Directory.systemTemp.createTemp('grok-home.');
  addTearDown(() => home.delete(recursive: true));
  final cache = File('${home.path}/agent-host/models_cache.json');
  await cache.create(recursive: true);
  await cache.writeAsBytes(
    Kit.named('grok').bytes('models/agent-host/models_cache.json'),
  );
  return home.path;
}

/// A scratch folder of sessions as Grok keeps them, gone after the test or
/// group, holding session [id] as Grok's kit recorded it at [phase]:
/// `<sessions>/<id>/`, its `session.sqlite` and its `meta.json` (mechanics
/// only).
Future<String> sessionsAt(String phase, String id) async {
  final sessions = await Directory.systemTemp.createTemp('grok-sessions.');
  addTearDown(() => sessions.delete(recursive: true));
  for (final name in const ['session.sqlite', 'meta.json']) {
    final file = File('${sessions.path}/$id/$name');
    await file.create(recursive: true);
    await file.writeAsBytes(
      Kit.named('grok').bytes('history/$phase/$id/$name'),
    );
  }
  return sessions.path;
}

/// Session [id]'s store in [sessions] as Grok holds it while its session
/// runs: open, its journal a write-ahead log, as Grok's is, so its writes go
/// to its log until it ends; a store another connection holds, as Ruddr's
/// reader rebuilding the log's index, waited on as Grok's own connection
/// waits, rusqlite's default 5 s (L430).
///
/// It's read as it opens, as Grok reads its own, so its log's index is in
/// shared memory from then on, and no reader rebuilds it, which holds the
/// store's write lock: a reader a test pauses in a rebuild would keep that
/// lock from Grok's write (L625).
final class RunningGrok {
  RunningGrok(this.sessions, this.id)
    : _store = sqlite3.open('$sessions/$id/session.sqlite') {
    _store.execute('PRAGMA busy_timeout = 5000');
    _store.execute('PRAGMA journal_mode = WAL');
    _store.select('SELECT count(*) FROM ItemTable');
  }

  /// The folder of its session's folder.
  final String sessions;

  /// Its session's id.
  final String id;

  final Database _store;

  /// Writes what Grok's kit recorded of the session at [phase] beyond what
  /// its store holds, as Grok writes a turn: each new blob, then its
  /// manifest naming its latest root and the model its turns take, in one
  /// transaction; then its `meta.json`, as the kit holds it, written beside
  /// it and moved into its place whole.
  Future<void> writes(String phase) async {
    final scratch = await Directory.systemTemp.createTemp('grok-phase.');
    try {
      final recorded = File('${scratch.path}/session.sqlite');
      await recorded.writeAsBytes(
        Kit.named('grok').bytes('history/$phase/$id/session.sqlite'),
      );
      final from = sqlite3.open(recorded.path, mode: OpenMode.readOnly);
      try {
        final had = {
          for (final row in _store.select('SELECT key FROM cursorDiskKV'))
            row['key'],
        };
        _store.execute('BEGIN');
        for (final row in from.select('SELECT key, value FROM cursorDiskKV')) {
          if (had.contains(row['key'])) continue;
          _store.execute(
            'INSERT INTO cursorDiskKV (key, value) VALUES (?, ?)',
            [row['key'], row['value']],
          );
        }
        for (final row in from.select('SELECT key, value FROM ItemTable')) {
          _store.execute(
            'INSERT OR REPLACE INTO ItemTable (key, value) VALUES (?, ?)',
            [row['key'], row['value']],
          );
        }
        _store.execute('COMMIT');
      } finally {
        from.close();
      }
    } finally {
      await scratch.delete(recursive: true);
    }
    final meta = File('$sessions/$id/meta.json.new');
    await meta.writeAsBytes(
      Kit.named('grok').bytes('history/$phase/$id/meta.json'),
    );
    await meta.rename('$sessions/$id/meta.json');
  }

  /// Holds its store for itself until [letsGo], as Grok's connection
  /// does as it ends its session, its log checkpointed into the store: no
  /// other connection reads it meanwhile; its own writes go on. Read as it
  /// opened, it lets go again: a store first read once held keeps its log's
  /// index in its connection's own memory, and its hold till it closes.
  void holds() {
    _store.execute('PRAGMA locking_mode = EXCLUSIVE');
    _store.execute('BEGIN IMMEDIATE');
    _store.execute('COMMIT');
  }

  /// Lets go of its store, held since [holds], at its next read.
  void letsGo() {
    _store.execute('PRAGMA locking_mode = NORMAL');
    _store.select('SELECT count(*) FROM ItemTable');
  }

  /// Ends, as Grok's session does: its log checkpointed into the store,
  /// and gone with the store's last connection.
  void end() => _store.close();
}

/// Session [id]'s `meta.json` in [sessions] made a pipe, which the reader's
/// next read of it waits on until [release] (mechanics only): a read held
/// in the middle, its store's manifest read before it, as a read Grok's
/// next write comes during.
final class HeldMeta {
  HeldMeta._(this._handle, this.waited);

  /// Holds session [id]'s `meta.json` in [sessions], until [release], or
  /// the test's end lets a read waiting on it go on with nothing.
  static Future<HeldMeta> hold(String sessions, String id) async {
    final path = '$sessions/$id/meta.json';
    final handle = '$sessions/held-meta.json';
    await File(path).delete();
    for (final command in [
      ['mkfifo', path],
      // A second name for the pipe, so it's reached once the file is a
      // plain one again.
      ['ln', path, handle],
    ]) {
      final ran = await Process.run(command.first, command.skip(1).toList());
      if (ran.exitCode != 0) throw StateError('$command: ${ran.stderr}');
    }
    final held = HeldMeta._(
      handle,
      File(handle).open(mode: FileMode.writeOnly),
    );
    addTearDown(held._end);
    return held;
  }

  final String _handle;

  /// The pipe, open once a reader waits on it.
  final Future<RandomAccessFile> waited;

  /// Puts session [id]'s `meta.json` in [sessions] back as a plain file,
  /// as Grok's kit recorded it at [phase], moved into its place whole, so
  /// a read after the held one reads it; the held read still waits.
  Future<void> putBack(String sessions, String phase, String id) async {
    final meta = File('$sessions/$id/meta.json.new');
    await meta.writeAsBytes(
      Kit.named('grok').bytes('history/$phase/$id/meta.json'),
    );
    await meta.rename('$sessions/$id/meta.json');
  }

  /// Lets the waiting read go on, with what Grok's kit recorded as the
  /// session's `meta.json` at [phase] of session [id].
  Future<void> release(String phase, String id) async {
    final pipe = await waited;
    await pipe.writeFrom(
      Kit.named('grok').bytes('history/$phase/$id/meta.json'),
    );
    await pipe.close();
    _released = true;
  }

  var _released = false;

  /// Ends the hold at the test's end: a pipe no reader opened is opened
  /// here, so the wait to write into it ends too.
  Future<void> _end() async {
    if (!_released) {
      final reading = File(_handle).open();
      await (await waited).close();
      await (await reading).close();
    }
    await File(_handle).delete();
  }
}

/// A reader's Node, started as [GrokReader]'s own start does ([start]),
/// which a test pauses and resumes, as a signal stops and continues it,
/// and whose next ask ([GrokFollow.caughtUp]) it waits to be in its input
/// ([nextAsk]), or it to wait on a busy store ([waitsOnStore]) (mechanics
/// only).
final class PausableNode {
  final _started = Completer<Process>();
  final _asks = StreamController<void>.broadcast();

  /// Starts it, for [GrokReader]'s `start`.
  Future<Process> start(String executable, List<String> arguments) async {
    final process = await Process.start(executable, arguments);
    _started.complete(process);
    return _Asked(process, _AskSink(process.stdin, () => _asks.add(null)));
  }

  /// Resolves once its next ask is in its input, flushed.
  Future<void> get nextAsk => _asks.stream.first;

  /// Pauses it, until [resume], or the test's end.
  Future<void> pause() async {
    Process.killPid((await _started.future).pid, ProcessSignal.sigstop);
    addTearDown(resume);
  }

  /// Lets it go on.
  Future<void> resume() async {
    Process.killPid((await _started.future).pid, ProcessSignal.sigcont);
  }

  /// Resolves once it waits on a store another connection holds, as
  /// SQLite's busy wait sleeps between its tries, its main thread asleep
  /// in the kernel's timer (`/proc/<pid>/wchan`), or once [unless] does,
  /// as a read that doesn't wait ends.
  Future<void> waitsOnStore({required Future<Object?> unless}) async {
    var ended = false;
    unless.whenComplete(() => ended = true).ignore();
    final wchan = File('/proc/${(await _started.future).pid}/wchan');
    await waits.until(() {
      if (ended) return true;
      try {
        return wchan.readAsStringSync() == 'hrtimer_nanosleep';
      } on FileSystemException {
        return false;
      }
    }, what: 'the reader waiting on its store');
  }
}

/// [process], its input [stdin].
final class _Asked implements Process {
  _Asked(this._process, this.stdin);

  final Process _process;

  @override
  final IOSink stdin;

  @override
  int get pid => _process.pid;

  @override
  Future<int> get exitCode => _process.exitCode;

  @override
  Stream<List<int>> get stdout => _process.stdout;

  @override
  Stream<List<int>> get stderr => _process.stderr;

  @override
  bool kill([ProcessSignal signal = ProcessSignal.sigterm]) =>
      _process.kill(signal);
}

/// [_sink], each write told [_onAsk] once it's flushed.
final class _AskSink implements IOSink {
  _AskSink(this._sink, this._onAsk);

  final IOSink _sink;
  final void Function() _onAsk;

  @override
  void add(List<int> data) {
    _sink.add(data);
    unawaited(_sink.flush().then((_) => _onAsk()));
  }

  @override
  Future<void> get done => _sink.done;

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

/// A reader following session [id] until the test's end, its lines in
/// [lines], with those of [restLines] where given (mechanics only). Each
/// wait on it fails at once with the reader's error, as a missing SDK's,
/// or its end, should it stop first.
final class Following {
  Following(GrokReader reader, String id, {String? restLines})
    : _follow = reader.follow(id, restLines: restLines) {
    final subscription = _follow.lines.listen(
      lines.add,
      onError: _stopped,
      onDone: () => _stopped(
        StateError('the reader ended while it followed'),
        StackTrace.current,
      ),
    );
    addTearDown(subscription.cancel);
  }

  /// The lines it gave, in order.
  final lines = <Map<String, Object?>>[];

  final GrokFollow _follow;

  /// Asks the reader to catch up ([GrokFollow.caughtUp]): resolves with
  /// the lines it gave by then.
  Future<List<Map<String, Object?>>> caughtUp() async {
    await _follow.caughtUp();
    return [...lines];
  }

  Object? _error;
  StackTrace? _stack;

  void _stopped(Object error, StackTrace stack) {
    _error ??= error;
    _stack ??= stack;
  }

  /// Waits until [condition] holds, [what] it waits for.
  ///
  /// Throws what stopped the reader, should it stop first.
  Future<void> until(bool Function() condition, {required String what}) async {
    await waits.until(() => _error != null || condition(), what: what);
    if (_error case final error?) Error.throwWithStackTrace(error, _stack!);
  }

  /// Waits for [future], [what] it waits for.
  ///
  /// Throws what stopped the reader, should it stop first.
  Future<void> untilDone(Future<Object?> future, {required String what}) {
    var done = false;
    unawaited(future.then((_) => done = true));
    return until(() => done, what: what);
  }
}

/// [lines], the reader's, each as what it says: its type, and its words,
/// a call's command or the file it names, or the server's own line's kind
/// and id (mechanics only).
List<String> said(Iterable<Map<String, Object?>> lines) => [
  for (final line in lines)
    switch (line) {
      {'grok': final String kind, 'id': final String id} => 'grok $kind: $id',
      {'type': 'title', 'title': final title} => 'title: $title',
      {'type': 'runsOn', 'model': final model} => 'runsOn: $model',
      {
        'type': 'userText' || 'assistantText' || 'thinking',
        'text': final text,
      } =>
        '${line['type']}${line['note'] == true ? ' (note)' : ''}: $text',
      {'type': 'toolCall', 'args': final Map args} =>
        'toolCall: ${args['command'] ?? args['path']}',
      _ => '${line['type']}',
    },
];

/// Has the store of session [id] in [sessions] hold its goal with
/// [status], `active`, `paused` or `complete`, after [idleRounds] goal turns in a row
/// with no call, as Grok keeps a goal it holds so (S531; S530's probe):
/// its latest root's `goal_state`, field 32 of its wire format, its
/// status field 4 and its rounds field 5, written again, its other fields
/// as recorded; a store a server's mirror reads waited on as Grok's own
/// connection waits, rusqlite's default 5 s (L430) (mechanics only).
void grokGoalHolds(
  String sessions,
  String id, {
  required String status,
  int idleRounds = 0,
}) {
  final meta =
      jsonDecode(File('$sessions/$id/meta.json').readAsStringSync())
          as Map<String, Object?>;
  final key = 'agentKv:blob:${meta['latestRootBlobIdHex']}';
  final store = sqlite3.open('$sessions/$id/session.sqlite')
    ..execute('PRAGMA busy_timeout = 5000');
  try {
    final root =
        store.select('SELECT value FROM cursorDiskKV WHERE key = ?', [
              key,
            ]).single['value']
            as List<int>;
    final number = const {'active': 1, 'paused': 2, 'complete': 3}[status]!;
    final out = <int>[];
    for (final (field, wire, value) in _protoFields(root)) {
      if (field != 32) {
        out.addAll(value);
        continue;
      }
      final goal = <int>[];
      for (final (inner, _, raw) in _protoFields(_payloadOf(value))) {
        if (inner == 4 || inner == 5) continue;
        goal.addAll(raw);
      }
      goal
        ..addAll(_varint(4 << 3))
        ..addAll(_varint(number))
        ..addAll(_varint(5 << 3))
        ..addAll(_varint(idleRounds));
      out
        ..addAll(_varint(32 << 3 | wire))
        ..addAll(_varint(goal.length))
        ..addAll(goal);
    }
    store.execute('UPDATE cursorDiskKV SET value = ? WHERE key = ?', [
      Uint8List.fromList(out),
      key,
    ]);
  } finally {
    store.close();
  }
}

/// The fields of a protocol buffer message, [bytes], in order: each its
/// number, its wire type and its bytes whole, tag and all.
List<(int, int, List<int>)> _protoFields(List<int> bytes) {
  final fields = <(int, int, List<int>)>[];
  var at = 0;
  int varint() {
    var value = 0;
    var shift = 0;
    while (true) {
      final byte = bytes[at++];
      value |= (byte & 0x7f) << shift;
      if (byte & 0x80 == 0) return value;
      shift += 7;
    }
  }

  while (at < bytes.length) {
    final start = at;
    final tag = varint();
    switch (tag & 7) {
      case 0:
        varint();
      case 1:
        at += 8;
      case 2:
        final length = varint();
        at += length;
      case 5:
        at += 4;
      default:
        throw StateError('wire type ${tag & 7}');
    }
    fields.add((tag >> 3, tag & 7, bytes.sublist(start, at)));
  }
  return fields;
}

/// A length-delimited field's payload, [field] whole, past its tag and
/// length.
List<int> _payloadOf(List<int> field) {
  var at = 0;
  while (field[at++] & 0x80 != 0) {}
  while (field[at++] & 0x80 != 0) {}
  return field.sublist(at);
}

/// [value] as a protocol buffer varint.
List<int> _varint(int value) {
  final out = <int>[];
  var left = value;
  while (left >= 0x80) {
    out.add(left & 0x7f | 0x80);
    left >>= 7;
  }
  out.add(left);
  return out;
}
