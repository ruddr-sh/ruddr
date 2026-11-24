import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:isolate';

import '../machine/programs.dart';
import '../process_end.dart';

/// Cursor's history, read through Cursor's own SDK by a small Node reader
/// beside the server (S186; other-agents.md, What each agent offers;
/// `cursor/reader.mjs`): a conversation's turns, by its id, as transcript
/// lines, each a JSON object, each one of the transcript part's entries
/// (`cursor/transcript_lines.mjs`), read from the store Cursor's CLI writes
/// under [chats], never written. It runs on Cursor's own Node ([nodeOf]),
/// which moves with Cursor's updates and meets the SDK's 22.13.
///
/// Cursor's SDK is beside the reader, in its `node_modules`, as
/// `tool/cursor_sdk.sh` installs it from its lock: never in the repository,
/// whose terms it isn't under. It stands alone until S187 puts it in
/// Cursor's folder, behind the contract.
final class CursorReader {
  CursorReader({
    required this.node,
    String? script,
    this.chats,
    Future<Process> Function(String executable, List<String> arguments)? start,
  }) : script = script ?? scriptHere(),
       _start = start ?? Process.start;

  /// The Node it runs on: Cursor's own ([nodeOf]).
  final String node;

  /// The reader, `cursor/reader.mjs`.
  final String script;

  /// How a follower's Node starts: [Process.start], unless a test holds its
  /// start.
  final Future<Process> Function(String executable, List<String> arguments)
  _start;

  /// Where Cursor's CLI keeps its chats; its own `~/.cursor/chats` unless
  /// given.
  final String? chats;

  /// Cursor's own Node, beside the CLI the link [cli] points to resolves
  /// to, in its version's folder, as Cursor's launcher runs it; null when
  /// there's none that runs.
  static String? nodeOf(String cli) {
    final String resolved;
    try {
      resolved = File(cli).resolveSymbolicLinksSync();
    } on FileSystemException {
      return null;
    }
    final node = '${File(resolved).parent.path}/node';
    try {
      return isRunnable(node) ? node : null;
    } on FileSystemException {
      return null;
    }
  }

  /// The reader as this server's sources hold it: `cursor/reader.mjs`,
  /// beside its `lib`.
  static String scriptHere() {
    final library = Isolate.resolvePackageUriSync(
      Uri.parse('package:ruddr_server/src/cursor/cursor_reader.dart'),
    );
    final lib = library == null
        ? '${Directory.current.path}/lib'
        : File.fromUri(library).parent.parent.parent.path;
    return '${Directory(lib).parent.path}/cursor/reader.mjs';
  }

  /// The arguments the reader runs with for conversation [id].
  ///
  /// Throws [CursorReaderException] when Cursor's SDK isn't beside it,
  /// naming the script that installs it.
  List<String> _arguments(String id, {bool follow = false}) {
    final sdk = File(
      '${File(script).parent.path}/node_modules/@cursor/sdk/package.json',
    );
    if (!sdk.existsSync()) {
      throw const CursorReaderException(
        'Cursor\'s SDK isn\'t installed beside its reader: '
        'run ruddr_server/tool/cursor_sdk.sh',
      );
    }
    return [
      '--no-warnings',
      script,
      id,
      if (follow) '--follow',
      if (chats case final chats?) ...['--chats', chats],
    ];
  }

  /// Conversation [id]'s lines as its store holds them now.
  ///
  /// Throws [CursorReaderException] for no such conversation, or one it
  /// couldn't read, with what the reader said, and when Cursor's SDK isn't
  /// installed.
  Future<List<Map<String, Object?>>> read(String id) async {
    final ran = await Process.run(node, _arguments(id));
    if (ran.exitCode != 0) {
      throw CursorReaderException(
        '${(ran.stderr as String).trim()} (exit ${ran.exitCode})',
      );
    }
    return [
      for (final line in const LineSplitter().convert(ran.stdout as String))
        if (line.isNotEmpty) jsonDecode(line) as Map<String, Object?>,
    ];
  }

  /// Conversation [id]'s lines as its store holds them, then each that's
  /// new or changed since, by its id, as its store changes, until the
  /// subscription is cancelled, which ends the reader by its pid
  /// ([endProcess]), once it started when it was still starting. A
  /// [CursorReaderException] is its error when Cursor's SDK isn't
  /// installed.
  Stream<Map<String, Object?>> follow(String id) {
    Future<Process>? starting;
    late final StreamController<Map<String, Object?>> lines;
    lines = StreamController(
      onListen: () async {
        try {
          final process = await (starting = _start(
            node,
            _arguments(id, follow: true),
          ));
          unawaited(process.stdin.close().catchError((Object _) {}));
          unawaited(process.stderr.drain<void>());
          await process.stdout
              .transform(utf8.decoder)
              .transform(const LineSplitter())
              .where((line) => line.isNotEmpty)
              .forEach(
                (line) => lines.add(jsonDecode(line) as Map<String, Object?>),
              );
        } on Object catch (error, stack) {
          lines.addError(error, stack);
        }
        if (!lines.isClosed) await lines.close();
      },
      onCancel: () async {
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
    return lines.stream;
  }
}

/// What the reader said of a conversation it couldn't read.
final class CursorReaderException implements Exception {
  const CursorReaderException(this.message);

  final String message;

  @override
  String toString() => message;
}
