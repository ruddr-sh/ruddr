import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:ruddr_server/src/generated/protocol.dart';
import 'package:ruddr_server/src/agents/outside_sessions.dart';
import 'package:ruddr_server/src/antigravity/antigravity_sessions.dart';
import 'package:test/test.dart';

import '../../antigravity/support/antigravity_summaries.dart';
import '../../chats/support/relaunch_fixtures.dart' show antigravityStep;
import '../../grok/support/grok_records.dart';
import '../../hc/support/waits.dart';

/// Scratch homes for Claude, Codex, Grok and Antigravity, with sessions
/// and records the test writes (AGENTS.md, Transcripts): never the
/// owner's. Removed after the test or group that made them.
final class OutsideHomes {
  OutsideHomes._(this.root);

  static Future<OutsideHomes> create() async {
    final root = await Directory.systemTemp.createTemp('homes.');
    addTearDown(() => root.delete(recursive: true));
    final homes = OutsideHomes._(root.path);
    await Directory(homes.claude).create();
    await Directory(homes.codex).create();
    await Directory(homes.grok).create();
    await Directory(homes.antigravity).create();
    return homes;
  }

  final String root;

  String get claude => '$root/claude';
  String get codex => '$root/codex';
  String get grok => '$root/grok';
  String get antigravity => '$root/antigravity';

  /// The sessions these homes hold, as the server reads them.
  OutsideSessions get sessions => OutsideSessions(
    homes: {AgentKind.claude: claude, AgentKind.codex: codex},
  );

  /// A new folder for sessions to have run in.
  Future<String> folder(String name) async =>
      (await Directory('$root/work/$name').create(recursive: true)).path;

  /// Writes Claude's transcript of [id] under the directory Claude names
  /// [directoryOf] by, as run in [cwd], whose first message is
  /// [firstMessage], last written at [at]. Its reply names the [model] it
  /// answered on, the [requestedModel] it asked for and its [effort], and a
  /// line after it its [permissionMode], each only when given; then its
  /// [aiTitle], as Claude titles a session.
  Future<String> claudeSession(
    String id, {
    required String cwd,
    String? directoryOf,
    String? firstMessage = 'Check the build',
    DateTime? at,
    String? model,
    String? requestedModel,
    String? effort,
    String? permissionMode,
    String? aiTitle,
  }) async {
    final directory = Directory(
      '$claude/projects/${(directoryOf ?? cwd).replaceAll(RegExp('[^A-Za-z0-9]'), '-')}',
    );
    await directory.create(recursive: true);
    final file = File('${directory.path}/$id.jsonl');
    await file.writeAsString(
      [
        jsonEncode({
          'type': 'queue-operation',
          'operation': 'dequeue',
          'timestamp': '2026-11-07T08:00:00.000Z',
          'sessionId': id,
        }),
        if (firstMessage != null)
          jsonEncode({
            'type': 'user',
            'uuid': '$id-u1',
            'timestamp': '2026-11-07T08:00:01.000Z',
            'cwd': cwd,
            'sessionId': id,
            'message': {'role': 'user', 'content': firstMessage},
          }),
        jsonEncode({
          'type': 'assistant',
          'uuid': '$id-a1',
          'timestamp': '2026-11-07T08:00:02.000Z',
          'cwd': cwd,
          'sessionId': id,
          'requestedModel': ?requestedModel,
          'effort': ?effort,
          'message': {
            'id': 'msg-$id',
            'role': 'assistant',
            'model': ?model,
            'content': [
              {'type': 'text', 'text': 'Done.'},
            ],
          },
        }),
        if (permissionMode != null)
          jsonEncode({
            'type': 'permission-mode',
            'permissionMode': permissionMode,
            'sessionId': id,
          }),
        if (aiTitle != null)
          jsonEncode({'type': 'ai-title', 'aiTitle': aiTitle, 'sessionId': id}),
      ].map((line) => '$line\n').join(),
    );
    if (at != null) await file.setLastModified(at);
    return file.path;
  }

  /// Appends to Claude's transcript at [path] the AI title [title] it
  /// gives session [id] anew, as it titles a session again on a later
  /// turn (S197).
  Future<void> claudeRetitle(
    String path,
    String id,
    String title,
  ) => File(path).writeAsString(
    '${jsonEncode({'type': 'ai-title', 'aiTitle': title, 'sessionId': id})}\n',
    mode: FileMode.append,
  );

  /// Appends [mebibytes] of later output to Claude's transcript at
  /// [path], in lines of 64 KiB that the chat shows none of.
  Future<void> claudeOutput(String path, {required int mebibytes}) {
    final line = jsonEncode({'type': 'progress', 'text': 'x' * 65536});
    return File(
      path,
    ).writeAsString('$line\n' * (mebibytes * 16), mode: FileMode.append);
  }

  /// Writes Codex's rollout of thread [id], run in [cwd], whose first
  /// message is [firstMessage], last written at [at]; with [turn], its
  /// turn's context names that model, effort and approval policy.
  Future<String> codexRollout(
    String id, {
    required String cwd,
    String firstMessage = 'Look around',
    DateTime? at,
    ({String model, String effort, String approvalPolicy})? turn,
  }) async {
    final directory = Directory('$codex/sessions/2026/11/07');
    await directory.create(recursive: true);
    final file = File(
      '${directory.path}/rollout-2026-11-07T08-00-00-$id.jsonl',
    );
    await file.writeAsString(
      [
        jsonEncode({
          'timestamp': '2026-11-07T08:00:00.000Z',
          'type': 'session_meta',
          'payload': {'id': id, 'cwd': cwd, 'cli_version': '0.167.0'},
        }),
        jsonEncode({
          'timestamp': '2026-11-07T08:00:01.000Z',
          'type': 'response_item',
          'payload': {
            'type': 'message',
            'role': 'user',
            'content': [
              {'type': 'input_text', 'text': '<environment_context/>'},
            ],
          },
        }),
        if (turn != null)
          jsonEncode({
            'timestamp': '2026-11-07T08:00:01.000Z',
            'type': 'turn_context',
            'payload': {
              'cwd': cwd,
              'approval_policy': turn.approvalPolicy,
              'model': turn.model,
              'effort': turn.effort,
              'summary': 'none',
            },
          }),
        jsonEncode({
          'timestamp': '2026-11-07T08:00:01.000Z',
          'type': 'event_msg',
          'payload': {
            'type': 'item_completed',
            'item': {
              'type': 'UserMessage',
              'id': '$id-u1',
              'content': [
                {'text': firstMessage},
              ],
            },
          },
        }),
      ].map((line) => '$line\n').join(),
    );
    if (at != null) await file.setLastModified(at);
    return file.path;
  }

  /// Appends [lines] to Codex's session index, `session_index.jsonl`, as
  /// Codex appends one for each name it gives a thread (S197).
  Future<void> codexIndex(List<String> lines) => File(
    '$codex/session_index.jsonl',
  ).writeAsString(lines.map((line) => '$line\n').join(), mode: FileMode.append);

  /// Writes Grok's session [id], as run in [cwd]: its record, as Grok
  /// writes it (grokRecord), titled [title] once Grok titled it,
  /// [archived] when its dashboard archived it, last written at [at].
  /// Returns the record's path.
  Future<String> grokSession(
    String id, {
    required String cwd,
    String? title,
    bool archived = false,
    DateTime? at,
  }) => grokRecord(
    grok,
    id,
    folders: [cwd],
    title: title,
    archived: archived,
    at: at,
  );

  /// Writes Antigravity's conversation [id], as run in [cwd]: its steps in
  /// its brain, your [firstMessage] as agy wraps a request, and its
  /// summary naming [cwd] (antigravitySummary), last written at [at].
  /// Returns its steps' path.
  Future<String> antigravityConversation(
    String id, {
    required String cwd,
    String firstMessage = 'Look around',
    DateTime? at,
  }) async {
    final when = at ?? DateTime.utc(2026, 12, 8, 8);
    final steps = File(antigravityTranscriptOf(antigravity, id));
    await steps.parent.create(recursive: true);
    await steps.writeAsString(
      '${antigravityStep(0, 'USER_INPUT', when, content: firstMessage)}\n',
    );
    if (at != null) await steps.setLastModified(at);
    await antigravitySummary(antigravity, id, folders: [cwd]);
    return steps.path;
  }

  /// Writes the title [title] Antigravity gives conversation [id], as agy
  /// writes it in its `annotations/<id>.pbtxt`.
  Future<void> antigravityTitle(String id, String title) async {
    final file = File('$antigravity/annotations/$id.pbtxt');
    await file.parent.create(recursive: true);
    await file.writeAsString('title:${jsonEncode(title)}');
  }

  /// Writes Claude's record of a running session, `sessions/<pid>.json`.
  Future<void> record(
    int pid, {
    required String sessionId,
    required String? procStart,
    String status = 'idle',
    String? cwd,
  }) async {
    await Directory('$claude/sessions').create(recursive: true);
    await File('$claude/sessions/$pid.json').writeAsString(
      jsonEncode({
        'pid': pid,
        'sessionId': sessionId,
        'cwd': ?cwd,
        'procStart': ?procStart,
        'version': '2.1.319',
        'kind': 'interactive',
        'status': status,
      }),
    );
  }

  /// Runs Claude's session [id] at rest in a process of its own, outside the
  /// app: one brought in stops there, and its agent loads it here at once,
  /// where one that runs nowhere comes in at rest (S944). With [working], a
  /// turn of its goes on there, until [claudeRests].
  Future<OutsideProcess> claudeRuns(String id, {bool working = false}) async {
    final process = await OutsideProcess.start();
    await record(
      process.pid,
      sessionId: id,
      procStart: process.procStart,
      status: working ? 'busy' : 'idle',
    );
    return process;
  }

  /// Ends the turn of Claude's session [id] in [process] ([claudeRuns]).
  Future<void> claudeRests(String id, OutsideProcess process) =>
      record(process.pid, sessionId: id, procStart: process.procStart);

  /// Opens Codex's thread [id] in a process of its own, as Codex Desktop does,
  /// which holds its writer lock till it's closed ([OutsideProcess.close]).
  Future<OutsideProcess> codexOpens(String id) =>
      OutsideProcess.start(holding: '$codex/thread-writer-locks/$id.lock');

  /// Removes the record of [pid], as Claude does when it ends.
  Future<void> removeRecord(int pid) async {
    final file = File('$claude/sessions/$pid.json');
    if (await file.exists()) await file.delete();
  }
}

/// A process the test started to stand for a session running outside the
/// app; killed by its pid after the test if it still runs.
final class OutsideProcess {
  OutsideProcess._(this._process);

  /// Starts it; with [ignoringTerm], it ignores SIGTERM. Its command line
  /// ends with [arguments], as a Claude launched with them shows its own.
  /// With [appendOnTerm], it appends that text to its scratch transcript
  /// before exiting, to exercise a read after the outside process stops.
  /// With [holding], it holds that file open, and locked, until it ends, as
  /// Codex Desktop's daemon holds the writer lock of a thread it opened.
  static Future<OutsideProcess> start({
    bool ignoringTerm = false,
    List<String> arguments = const [],
    ({String path, String text})? appendOnTerm,
    String? holding,
  }) async {
    final process = await Process.start('/usr/bin/python3', [
      '-c',
      '''
import fcntl
import os
import signal
import sys

${holding == null ? '' : 'os.makedirs(os.path.dirname(${jsonEncode(holding)}), exist_ok=True)\nheld = open(${jsonEncode(holding)}, "a")\nfcntl.flock(held, fcntl.LOCK_EX)'}

def end(signum, frame):
    ${appendOnTerm == null ? 'pass' : 'with open(${jsonEncode(appendOnTerm.path)}, "a") as transcript:\n        transcript.write(${jsonEncode(appendOnTerm.text)})'}
    sys.exit(0)

signal.signal(signal.SIGTERM, ${ignoringTerm
          ? 'signal.SIG_IGN'
          : appendOnTerm == null
          ? 'signal.SIG_DFL'
          : 'end'})
print('ready', flush=True)

while True:
    signal.pause()
''',
      ...arguments,
    ]);
    final outside = OutsideProcess._(process);
    unawaited(process.exitCode.then((code) => outside.exitCode = code));
    addTearDown(() async {
      if (outside.exitCode == null) {
        Process.killPid(process.pid, ProcessSignal.sigkill);
        await process.exitCode;
      }
    });
    // The handler is installed before the test may signal it. This process
    // has no children, including when it ignores SIGTERM.
    await process.stdout
        .transform(systemEncoding.decoder)
        .first
        .timeout(hangAfter);
    return outside;
  }

  final Process _process;

  /// Its exit code once it ended.
  int? exitCode;

  /// Closes it, as you close Codex Desktop, and waits for its end.
  Future<void> close() async {
    Process.killPid(pid);
    await _process.exitCode.timeout(hangAfter);
  }

  int get pid => _process.pid;

  /// When it started, in clock ticks since boot, read from its stat as
  /// Claude's records give it.
  String get procStart {
    final stat = _stat(pid);
    return stat.substring(stat.lastIndexOf(')') + 2).split(' ')[19];
  }

  /// Whether it still runs.
  bool get running => exitCode == null;

  static String _stat(int pid) {
    try {
      return File('/proc/$pid/stat').readAsStringSync();
    } on FileSystemException {
      return '';
    }
  }
}
