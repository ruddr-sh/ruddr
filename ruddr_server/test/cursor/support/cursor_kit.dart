import 'dart:async';
import 'dart:io';

import 'package:ruddr_server/src/cursor/cursor_reader.dart';
import 'package:sqlite3/sqlite3.dart';
import 'package:test/test.dart';

import '../../contract/support/kit.dart';
import '../../hc/support/waits.dart' as waits;

/// Cursor's own Node, which the reader runs on: beside the CLI Cursor's
/// kit names, `cursor-agent`, found as a live run finds a CLI ([Kit.resolve]:
/// your PATH, then your `~/.local/bin` and the usual places), through its
/// link ([CursorReader.nodeOf]).
///
/// Throws [StateError] where there's none, so the tests of Cursor's
/// history fail, never skip, without it.
String cursorNode() {
  final cli = Kit.resolve(Kit.named('cursor').program);
  final node = cli == null ? null : CursorReader.nodeOf(cli);
  if (node == null) {
    throw StateError(
      'Cursor\'s own Node isn\'t found beside its CLI, cursor-agent, on your PATH '
      'or in ~/.local/bin: install Cursor\'s CLI',
    );
  }
  return node;
}

/// A scratch folder of chats as Cursor's CLI keeps them, gone after the
/// test or group, holding chat [id] as Cursor's kit recorded it at
/// [phase]: `<chats>/<phase>/<id>/`, its `store.db`, as the kit's
/// `store.sqlite` holds it, and its `meta.json` (mechanics only).
Future<String> chatsAt(String phase, String id) async {
  final chats = await Directory.systemTemp.createTemp('cursor-chats.');
  addTearDown(() => chats.delete(recursive: true));
  for (final (name, recorded) in [
    ('store.db', 'store.sqlite'),
    ('meta.json', 'meta.json'),
  ]) {
    final file = File('${chats.path}/$phase/$id/$name');
    await file.create(recursive: true);
    await file.writeAsBytes(
      Kit.named('cursor').bytes('history/$phase/$id/$recorded'),
    );
  }
  return chats.path;
}

/// Chat [id]'s store in [folder] as Cursor's CLI holds it while its
/// session runs: open, its journal a write-ahead log, as the CLI's is, so
/// its writes go to its log until it ends.
final class RunningCli {
  RunningCli(this.folder, this.id)
    : _store = sqlite3.open('$folder/$id/store.db') {
    _store.execute('PRAGMA journal_mode = WAL');
  }

  /// The folder of the chat's folder: `<chats>/<its hash>`.
  final String folder;

  /// The chat's id.
  final String id;

  final Database _store;

  /// Writes what Cursor's kit recorded of the chat at [phase] beyond what
  /// its store holds, as the CLI writes a turn: each new blob, then the
  /// meta row naming its latest root, in one transaction; then its
  /// `meta.json`, as the kit holds it, written beside it and moved into
  /// its place whole.
  Future<void> writes(String phase) async {
    final scratch = await Directory.systemTemp.createTemp('cursor-phase.');
    try {
      final recorded = File('${scratch.path}/store.db');
      await recorded.writeAsBytes(
        Kit.named('cursor').bytes('history/$phase/$id/store.sqlite'),
      );
      final from = sqlite3.open(recorded.path, mode: OpenMode.readOnly);
      try {
        final had = {
          for (final row in _store.select('SELECT id FROM blobs')) row['id'],
        };
        _store.execute('BEGIN');
        for (final row in from.select('SELECT id, data FROM blobs')) {
          if (had.contains(row['id'])) continue;
          _store.execute('INSERT INTO blobs (id, data) VALUES (?, ?)', [
            row['id'],
            row['data'],
          ]);
        }
        for (final row in from.select('SELECT key, value FROM meta')) {
          _store.execute(
            'INSERT OR REPLACE INTO meta (key, value) VALUES (?, ?)',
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
    final meta = File('$folder/$id/meta.json.new');
    await meta.writeAsBytes(
      Kit.named('cursor').bytes('history/$phase/$id/meta.json'),
    );
    await meta.rename('$folder/$id/meta.json');
  }

  /// Ends, as the CLI's session does: its log checkpointed into the
  /// store, and gone with the store's last connection.
  void end() => _store.close();
}

/// Chat [id]'s `meta.json` in [folder] made a pipe, which the reader's
/// next read of it waits on until [release] (mechanics only): a read held
/// in the middle, its store's latest turn read before it, as a read the
/// CLI's next write comes during.
final class HeldMeta {
  HeldMeta._(this._handle, this.waited);

  /// Holds chat [id]'s `meta.json` in [folder], until [release], or the
  /// test's end lets a read waiting on it go on with nothing.
  static Future<HeldMeta> hold(String folder, String id) async {
    final path = '$folder/$id/meta.json';
    final handle = '$folder/held-meta.json';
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

  /// Lets the waiting read go on, with what Cursor's kit recorded as the
  /// chat's `meta.json` at [phase] of chat [id].
  Future<void> release(String phase, String id) async {
    final pipe = await waited;
    await pipe.writeFrom(
      Kit.named('cursor').bytes('history/$phase/$id/meta.json'),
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

/// A reader following conversation [id] until the test's end, its lines
/// in [lines] (mechanics only). Each wait on it fails at once with the
/// reader's error, as a missing SDK's, or its end, should it stop first.
final class Following {
  Following(CursorReader reader, String id) {
    final subscription = reader
        .follow(id)
        .listen(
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
/// its command or its output (mechanics only).
List<String> said(Iterable<Map<String, Object?>> lines) => [
  for (final line in lines)
    switch (line['type']) {
      'title' => 'title: ${line['title']}',
      'runsOn' => 'runsOn: ${line['model']}',
      'userText' ||
      'assistantText' ||
      'thinking' => '${line['type']}: ${line['text']}',
      'toolCall' => 'toolCall: ${(line['args']! as Map)['command']}',
      'toolResult' =>
        'toolResult: ${(line['result']! as Map)['stdout'] ?? line['status']}',
      _ => '${line['type']}',
    },
];
