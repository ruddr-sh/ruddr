import 'dart:async';
import 'dart:io';

import 'package:ruddr_server/src/grok/grok_reader.dart';
import 'package:sqlite3/sqlite3.dart';
import 'package:test/test.dart';

import '../../contract/support/kit.dart';
import '../../hc/support/waits.dart' as waits;

/// Grok's own Node, which the reader runs on: the newest runtime's in your
/// Grok's home, `~/.grok` ([GrokReader.nodeOf]), once Cursor's SDK is
/// installed beside the reader ([installGrokSdk]).
///
/// Throws [StateError] where there's none, so the tests of Grok's reader
/// fail, never skip, without it.
String grokNode() {
  installGrokSdk();
  final node = GrokReader.nodeOf('${Platform.environment['HOME']}/.grok');
  if (node == null) {
    throw StateError(
      'Grok\'s own Node isn\'t in ~/.grok/runtime: install Grok, and run it '
      'once',
    );
  }
  return node;
}

/// Installs Cursor's SDK beside Grok's reader from its lock, as
/// `tool/grok_sdk.sh` does, once per test file (S397), for every reader a
/// test starts: [grokNode] calls it, and a test whose reader starts no Node
/// of Grok's calls it itself, as the reader looks for its SDK before it
/// starts any. A worktree checked out afresh, as a land's, holds none until
/// a test installs it, which the server's build for the tests did alone
/// (`tool/test_server.sh`): a reader started before then fails at once,
/// which a mirror's follow takes as its end, followed again only at its
/// terminal's next change. The script installs once, under a lock, however
/// many test files ask together, and returns at once when the SDK is there.
///
/// Throws [StateError] when it can't, with what the script said.
void installGrokSdk() {
  if (_grokSdkInstalled) return;
  final installed = Process.runSync('sh', [
    '${Directory.current.path}/tool/grok_sdk.sh',
  ]);
  if (installed.exitCode != 0) {
    throw StateError(
      'Installing Cursor\'s SDK beside Grok\'s reader failed '
      '(exit ${installed.exitCode}):\n${installed.stderr}',
    );
  }
  _grokSdkInstalled = true;
}

var _grokSdkInstalled = false;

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
final class RunningGrok {
  RunningGrok(this.sessions, this.id)
    : _store = sqlite3.open('$sessions/$id/session.sqlite') {
    _store.execute('PRAGMA busy_timeout = 5000');
    _store.execute('PRAGMA journal_mode = WAL');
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
  /// other connection reads it meanwhile; its own writes go on. The store
  /// is read first, so its log's index is in shared memory, as a store
  /// Grok reads keeps it: a store first read once held keeps that index
  /// in its connection's own memory, and its hold till it closes.
  void holds() {
    _store.select('SELECT count(*) FROM ItemTable');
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
