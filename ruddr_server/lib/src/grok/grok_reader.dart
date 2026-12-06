import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:isolate';

import '../machine/programs.dart';
import '../process_end.dart';

/// Grok's conversation, read through Cursor's own SDK by a small Node
/// reader beside the server (S317, S186's Cursor reader made Grok's;
/// other-agents.md, What each agent offers; grok/p2 B; `grok/reader.mjs`):
/// a session's turns, by its id, as transcript lines, each a JSON object,
/// each one of the transcript part's entries (`grok/transcript_lines.mjs`),
/// read from the store Grok writes under [sessions], never written. It
/// runs on Grok's own Node ([nodeOf]), which moves with Grok's updates and
/// meets the SDK's 22.13.
///
/// Cursor's SDK is beside the reader, in its `node_modules`, as
/// `tool/grok_sdk.sh` installs it from its lock: never in the repository,
/// whose terms it isn't under.
final class GrokReader {
  GrokReader({
    required this.node,
    String? script,
    this.sessions,
    Future<Process> Function(String executable, List<String> arguments)? start,
  }) : script = script ?? scriptHere(),
       _start = start ?? Process.start;

  /// The Node it runs on: Grok's own ([nodeOf]).
  final String node;

  /// The reader, `grok/reader.mjs`.
  final String script;

  /// How a follower's Node starts: [Process.start], unless a test holds its
  /// start.
  final Future<Process> Function(String executable, List<String> arguments)
  _start;

  /// Where Grok keeps its sessions: its home's `agent-host/sessions`,
  /// `$GROK_HOME`'s, else `~/.grok`'s, unless given.
  final String? sessions;

  /// Grok's own Node, in its runtime under [home], Grok's own folder,
  /// `<home>/runtime/<its hash>/node/bin/node`, as Grok runs its host on
  /// it: the newest runtime's that runs, looked for afresh at each call, as
  /// an update unpacks a runtime of its own beside the last; null when
  /// there's none that runs.
  static String? nodeOf(String home) {
    final List<Directory> runtimes;
    try {
      runtimes = [
        for (final entry in Directory('$home/runtime').listSync())
          if (entry is Directory) entry,
      ];
    } on FileSystemException {
      return null;
    }
    final found = <(DateTime, String)>[];
    for (final runtime in runtimes) {
      final node = '${runtime.path}/node/bin/node';
      try {
        if (isRunnable(node)) found.add((runtime.statSync().modified, node));
      } on FileSystemException {
        continue;
      }
    }
    if (found.isEmpty) return null;
    found.sort((a, b) => b.$1.compareTo(a.$1));
    return found.first.$2;
  }

  /// The reader as this server's sources hold it: `grok/reader.mjs`,
  /// beside its `lib`.
  static String scriptHere() {
    final library = Isolate.resolvePackageUriSync(
      Uri.parse('package:ruddr_server/src/grok/grok_reader.dart'),
    );
    final lib = library == null
        ? '${Directory.current.path}/lib'
        : File.fromUri(library).parent.parent.parent.path;
    return '${Directory(lib).parent.path}/grok/reader.mjs';
  }

  /// The arguments the reader runs with for session [id].
  ///
  /// Throws [GrokReaderException] when Cursor's SDK isn't beside it,
  /// naming the script that installs it.
  List<String> _arguments(
    String id, {
    bool follow = false,
    String? restLines,
  }) {
    final sdk = File(
      '${File(script).parent.path}/node_modules/@cursor/sdk/package.json',
    );
    if (!sdk.existsSync()) {
      throw const GrokReaderException(
        'Cursor\'s SDK isn\'t installed beside Grok\'s reader: '
        'run ruddr_server/tool/grok_sdk.sh',
      );
    }
    return [
      '--no-warnings',
      script,
      id,
      if (follow) ...['--follow', '--while', '$pid'],
      if (sessions case final sessions?) ...['--sessions', sessions],
      if (restLines case final restLines?) ...['--rest-lines', restLines],
    ];
  }

  /// Session [id]'s lines as its store holds them now; with [restLines],
  /// the server's own file of them, those too, each where its time falls
  /// among the store's, as [follow] gives them.
  ///
  /// Throws [GrokReaderException] for no such conversation, or one it
  /// couldn't read, with what the reader said, and when Cursor's SDK isn't
  /// installed.
  Future<List<Map<String, Object?>>> read(
    String id, {
    String? restLines,
  }) async {
    final ran = await Process.run(
      node,
      _arguments(id, restLines: restLines),
    );
    if (ran.exitCode != 0) {
      throw GrokReaderException(
        '${(ran.stderr as String).trim()} (exit ${ran.exitCode})',
      );
    }
    return [
      for (final line in const LineSplitter().convert(ran.stdout as String))
        if (line.isNotEmpty) jsonDecode(line) as Map<String, Object?>,
    ];
  }

  /// Session [id]'s lines as its store holds them, then each that's new or
  /// changed since, by its id, as its store changes, until the
  /// subscription to its [GrokFollow.lines] is cancelled, which ends the
  /// reader by its pid ([endProcess]), once it started when it was still
  /// starting; with those of [restLines], the server's own file of them,
  /// each where its time falls among the store's (`grok/reader.mjs`). The
  /// reader ends with this process too, the server, which it follows for.
  /// A [GrokReaderException] is its lines' error when Cursor's SDK isn't
  /// installed.
  GrokFollow follow(String id, {String? restLines}) {
    Future<Process>? starting;
    var asked = 0;
    final waiting = <({int ask, Completer<void> done})>[];
    void answer(int upTo) {
      for (final wait in [...waiting]) {
        if (wait.ask > upTo) continue;
        waiting.remove(wait);
        wait.done.complete();
      }
    }

    // Each line given to its listener as it's read, so what a read gave
    // is in before the answer that comes after it.
    late final StreamController<Map<String, Object?>> lines;
    lines = StreamController(
      sync: true,
      onListen: () async {
        try {
          final process = await (starting = _start(
            node,
            _arguments(id, follow: true, restLines: restLines),
          ));
          process.stdin.done.ignore();
          unawaited(process.stderr.drain<void>());
          await process.stdout
              .transform(utf8.decoder)
              .transform(const LineSplitter())
              .where((line) => line.isNotEmpty)
              .forEach((line) {
                final json = jsonDecode(line) as Map<String, Object?>;
                if (json case {
                  'caughtUp': final int upTo,
                } when json.length == 1) {
                  answer(upTo);
                } else {
                  lines.add(json);
                }
              });
        } on Object catch (error, stack) {
          lines.addError(error, stack);
        }
        answer(asked);
        if (!lines.isClosed) await lines.close();
      },
      onCancel: () async {
        answer(asked);
        final pending = starting;
        if (pending == null) return;
        final Process process;
        try {
          process = await pending;
        } on Object {
          // It never started: there's none to end.
          return;
        }
        await endProcess(process);
      },
    );
    return GrokFollow._(lines.stream, () async {
      final pending = starting;
      if (pending == null || lines.isClosed) return;
      final ask = ++asked;
      final done = Completer<void>();
      waiting.add((ask: ask, done: done));
      try {
        (await pending).stdin.add(utf8.encode('read\n'));
      } on Object {
        // Its reader never started, or ended: nothing more comes to wait
        // for.
        answer(ask);
      }
      return done.future;
    });
  }
}

/// A reader's follow of a session ([GrokReader.follow]).
final class GrokFollow {
  GrokFollow._(this.lines, this._caughtUp);

  /// The session's lines, each given to the listener as the reader read it.
  final Stream<Map<String, Object?>> lines;

  final Future<void> Function() _caughtUp;

  /// Asks the reader for a read of the store at once: resolves once a read
  /// that started after the ask has given what it read into [lines], so
  /// what [lines] gave by then holds the store as it was when asked; or
  /// once the reader ended, or at once before [lines] is listened to.
  Future<void> caughtUp() => _caughtUp();
}

/// What the reader said of a conversation it couldn't read.
final class GrokReaderException implements Exception {
  const GrokReaderException(this.message);

  final String message;

  @override
  String toString() => message;
}
