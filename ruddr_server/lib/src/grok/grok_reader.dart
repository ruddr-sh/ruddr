import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:isolate';

import '../machine/programs.dart';
import '../process_end.dart';
import '../process_tree.dart';
import '../starts/limits.dart';
import '../starts/starts.dart';
import 'grok_sdk.dart';

/// Grok's conversation, read through Cursor's own SDK by a small Node
/// reader beside the server (S317, S186's Cursor reader made Grok's;
/// other-agents.md, What each agent offers; grok/p2 B; `grok/reader.mjs`):
/// a session's turns, by its id, as transcript lines, each a JSON object,
/// each one of the transcript part's entries (`grok/transcript_lines.mjs`),
/// read from the store Grok writes under [sessions], never written. It
/// runs on Grok's own Node ([nodeOf]), which moves with Grok's updates and
/// meets the SDK's 22.13.
///
/// Cursor's SDK is never beside the reader, nor in the repository or a build
/// of Ruddr, whose terms it isn't under: it's in the folder [GrokSdk]
/// fetched it into from npm (S575), which each run of the reader is given.
final class GrokReader {
  GrokReader({
    required this.node,
    String? script,
    this.sessions,
    GrokSdk? sdk,
    this.within = readsWholeWithin,
    Future<Process> Function(String executable, List<String> arguments)? start,
  }) : script = script ?? scriptHere(),
       _sdk = sdk ?? GrokSdk.here,
       _start = start ?? Process.start;

  /// The Node it runs on: Grok's own ([nodeOf]).
  final String node;

  /// The reader, `grok/reader.mjs`.
  final String script;

  /// How long a read of a whole store may take ([read]).
  final Duration within;

  /// Cursor's SDK, this process's ([GrokSdk.here]) unless given; null where
  /// it's none's to fetch, as in a test that reads nothing.
  final GrokSdk? _sdk;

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

  /// The arguments the reader runs with for session [id], on the SDK in
  /// [sdk].
  List<String> _arguments(
    String id, {
    required String sdk,
    bool follow = false,
    String? restLines,
  }) => [
    '--no-warnings',
    script,
    id,
    ...['--sdk', sdk],
    if (follow) ...['--follow', '--while', '$pid'],
    if (sessions case final sessions?) ...['--sessions', sessions],
    if (restLines case final restLines?) ...['--rest-lines', restLines],
  ];

  /// Session [id]'s lines as its store holds them now; with [restLines],
  /// the server's own file of them, those too, each where its time falls
  /// among the store's, as [follow] gives them.
  ///
  /// Throws [GrokReaderException] for no such conversation, or one it
  /// couldn't read, with what the reader said, or that it took more than
  /// [within]; and at once while Cursor's
  /// SDK isn't here, which it asks for, so a later read finds it.
  Future<List<Map<String, Object?>>> read(
    String id, {
    String? restLines,
  }) async {
    final sdk = _needed();
    final at = sdk.ready;
    if (at == null) {
      sdk.get().ignore();
      throw GrokReaderWaits(sdk.failure);
    }
    final ended = sdk.reading(at);
    final ProcessResult ran;
    try {
      ran = await Starts.here.run(
        node,
        _arguments(id, sdk: at, restLines: restLines),
        within: within,
      );
    } on TookTooLong catch (error) {
      throw GrokReaderException(error.message);
    } finally {
      ended();
    }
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

  /// Cursor's SDK, for a read.
  ///
  /// Throws [GrokReaderException] in a process that fetches none.
  GrokSdk _needed() =>
      _sdk ??
      (throw const GrokReaderException(
        'Cursor\'s SDK, which reads it, isn\'t this process\'s to fetch',
      ));

  /// Session [id]'s lines as its store holds them, then each that's new or
  /// changed since, by its id, as its store changes, until the
  /// subscription to its [GrokFollow.lines] is cancelled, which ends the
  /// reader by its pid ([endProcess]), once it started when it was still
  /// starting; with those of [restLines], the server's own file of them,
  /// each where its time falls among the store's (`grok/reader.mjs`). It reads
  /// the store whole once, then on from the last turn it read, however long the
  /// session (S880): again whole only when the turns before changed, as by a
  /// compaction or a rewind. The reader ends with this process too, the
  /// server, which it follows for.
  ///
  /// While Cursor's SDK isn't here, it waits for it (S575), however long
  /// that takes, and what was asked meanwhile with it: its lines' errors
  /// say so as it starts to wait, and why at each try that fails, each a
  /// [GrokReaderWaits], which ends nothing.
  GrokFollow follow(String id, {String? restLines}) {
    // Its Node, once it starts; never completed when it's cancelled first.
    final started = Completer<Process>();
    Future<Process>? starting;
    var listening = false;
    var cancelled = false;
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

    // The SDK's folder, once it's here; null once cancelled.
    Future<String?> comes(GrokSdk sdk) async {
      lines.addError(const GrokReaderWaits(null));
      while (!cancelled) {
        try {
          return await sdk.get();
        } on GrokSdkException catch (error) {
          if (cancelled) break;
          lines.addError(GrokReaderWaits(error));
          await sdk.nextTry;
        }
      }
      return null;
    }

    lines = StreamController(
      sync: true,
      onListen: () async {
        listening = true;
        void Function()? ended;
        try {
          final sdk = _needed();
          final at = sdk.ready ?? await comes(sdk);
          if (at == null || cancelled) return;
          ended = sdk.reading(at);
          final process = await (starting = _start(
            node,
            _arguments(id, sdk: at, follow: true, restLines: restLines),
          ));
          started.complete(process);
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
        } finally {
          ended?.call();
        }
        answer(asked);
        if (!lines.isClosed) await lines.close();
      },
      onCancel: () async {
        cancelled = true;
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
      if (!listening || cancelled || lines.isClosed) return;
      final ask = ++asked;
      final done = Completer<void>();
      waiting.add((ask: ask, done: done));
      // A chat read while its SDK isn't here has it tried for at once.
      if (starting == null) _sdk?.get().ignore();
      unawaited(
        started.future.then((process) {
          try {
            process.stdin.add(utf8.encode('read\n'));
          } on Object {
            // Its reader ended: nothing more comes to wait for.
            answer(ask);
          }
        }),
      );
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
  /// once the reader ended, or at once before [lines] is listened to. While
  /// it waits for Cursor's SDK, that read comes once the SDK did.
  Future<void> caughtUp() => _caughtUp();
}

/// What the reader said of a conversation it couldn't read.
class GrokReaderException implements Exception {
  const GrokReaderException(this.message);

  final String message;

  @override
  String toString() => message;
}

/// A conversation that can't be read yet, as Cursor's SDK isn't here
/// (GrokSdk; S575): on its way, or why the last try for it failed,
/// [failure].
final class GrokReaderWaits extends GrokReaderException {
  const GrokReaderWaits(this.failure) : super('');

  final GrokSdkException? failure;

  @override
  String get message => switch (failure) {
    null => 'it waits for Cursor\'s SDK, which reads it, on its way from npm',
    final failure =>
      'it waits for Cursor\'s SDK, which reads it and didn\'t come from npm: '
          '$failure. Ruddr tries again automatically',
  };
}
