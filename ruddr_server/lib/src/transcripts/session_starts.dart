import 'dart:async';
import 'dart:convert';

import 'package:hc_client/hc_client.dart';

import '../agents/agent_programs.dart' show programLabelled;
import '../server_clock.dart';
import 'packed_transcript.dart';
import 'session_files.dart';

/// The label prefix of a session an agent's terminal ran (SPEC §9.1): one
/// `ruddr.s.<session id>` per session.
const sessionPrefix = 'ruddr.s.';

/// One session a SessionStart hook told, as its input came: its id, its
/// transcript, none for a session with none, and how it started.
typedef ToldSession = ({String key, String id, String? path, String source});

/// The sessions [labels] hold as a SessionStart hook told them (S268;
/// `hooks/on-session-start.sh`): each `ruddr.s.<key>` whose value is the
/// hook's input as it came, its `session_id`, `transcript_path` and
/// `source`, `startup` when it names none, rather than the server's own
/// form, `{path, source, at}`. One whose input names no session is told
/// with no id.
List<ToldSession> toldSessions(Map<String, String> labels) => [
  for (final MapEntry(:key, :value) in labels.entries)
    if (key.startsWith(sessionPrefix) && key.length > sessionPrefix.length)
      if (_input(value) case final input?)
        (
          key: key.substring(sessionPrefix.length),
          id: switch (input['session_id']) {
            final String id => id,
            _ => '',
          },
          path: switch (input['transcript_path']) {
            final String path when path.isNotEmpty => path,
            _ => null,
          },
          source: switch (input['source']) {
            final String source when source.isNotEmpty => source,
            _ => 'startup',
          },
        ),
];

/// [value] as a hook's input: a JSON object naming its session, with no
/// `at`, which the server's own form has.
Map<String, Object?>? _input(String value) {
  try {
    final json = jsonDecode(value);
    return json is Map<String, Object?> &&
            json.containsKey('session_id') &&
            !json.containsKey('at')
        ? json
        : null;
  } on FormatException {
    return null;
  }
}

/// The label naming the session a SessionStart hook told last, as hc kept
/// the last it took (`hooks/on-session-start.sh`): of sessions told while
/// the server was away, which one snapshot brings, the one that started
/// last.
const startedLabel = 'ruddr.started';

/// The labels that put [told] in the server's form at [now], as the hook
/// labelled a session before (SPEC §9.1): each session with a transcript
/// as `{path, source, at}` under its own id; and the newest as the
/// terminal's own, its `ruddr.session`, `ruddr.transcript` and
/// `ruddr.source`. The newest is the one [started] names, the session told
/// last; its `at` is [now], in milliseconds, and the others' a millisecond
/// before, as each started before it. Where [started] names none of them,
/// as a session taken already, each takes the millisecond before [now],
/// and the terminal's own stay as they are. A session with no transcript
/// is none Ruddr can read or resume, as Codex's memory agent's (S225): its
/// label goes, and the terminal's own stay as they are. So does a label
/// whose input names another session than its key, or none.
Map<String, String> sessionStartLabels(
  List<ToldSession> told,
  DateTime now, {
  String? started,
}) {
  final labels = <String, String>{};
  ToldSession? newest;
  final before = now.millisecondsSinceEpoch - 1;
  for (final session in told) {
    final path = session.path;
    if (session.key != session.id) labels['$sessionPrefix${session.key}'] = '';
    if (path == null || session.id.isEmpty || !_isId(session.id)) {
      labels['$sessionPrefix${session.key}'] = '';
      continue;
    }
    final last = session.id == started;
    labels['$sessionPrefix${session.id}'] = jsonEncode({
      'path': path,
      'source': session.source,
      'at': last ? now.millisecondsSinceEpoch : before,
    });
    if (last) newest = session;
  }
  if (newest != null) {
    labels['ruddr.session'] = newest.id;
    labels['ruddr.transcript'] = newest.path!;
    labels['ruddr.source'] = newest.source;
  }
  return labels;
}

bool _isId(String id) => RegExp(r'^[A-Za-z0-9_-]+$').hasMatch(id);

/// Puts each session a SessionStart hook tells on an agent's terminal in
/// the server's form (S268; [sessionStartLabels]), stamped with the time
/// the server took it: as it comes, and, for one told while the server was
/// away, at the snapshot that brings it. Each terminal's are written one
/// at a time; one hc refused is written at its terminal's next change.
///
/// Each session's labels name the file its transcript is in ([files]; S778),
/// so what reads a chat by them reads it there: found as its hook tells it;
/// as its agent names another ([named]); and looked for again each time hc's
/// word on its agent changes, and at each snapshot, while no file is where
/// they name it. An agent that comes to rest with none to be found is told
/// so ([unread]), as no line will say what its turn came to.
final class SessionStarts {
  SessionStarts({
    required this.gateway,
    DateTime Function()? now,
    void Function(String message)? log,
    this.keptPathOf,
    this.files,
  }) : _now = now ?? serverNow,
       _log = log ?? ((_) {});

  final HcGateway gateway;

  /// Which file each session is in (S778); none takes each where it's named.
  final SessionFiles? files;

  /// Hears each live terminal whose agent rests, as hc says, with its
  /// session's transcript nowhere (S778; AgentService.restsUnread).
  void Function(HcTerminal terminal)? unread;

  /// Where Ruddr keeps the transcript a session's hook named at a path on
  /// a terminal (AgentProgram.keptTranscriptOf; S572's round 1): its
  /// labels name that place; none keeps each where the hook named it.
  final String Function(HcTerminal terminal, String path)? keptPathOf;
  final DateTime Function() _now;
  final void Function(String message) _log;
  StreamSubscription<HcChange>? _changes;

  /// The terminals whose labels are being written, by address.
  final _writing = <String>{};

  /// Follows hc. Call it before the gateway starts, so the first snapshot
  /// counts.
  void start() {
    _changes = gateway.changes.listen(_onChange);
  }

  Future<void> close() async => _changes?.cancel();

  void _onChange(HcChange change) {
    switch (change) {
      case HcResync(:final terminals):
        for (final terminal in terminals.values) {
          _take(terminal);
          _look(terminal, worked: terminal.turn > 0);
        }
      case HcAdded(:final terminal):
        _take(terminal);
      case HcChanged(:final before, :final terminal):
        _take(terminal);
        if (before.status?.state != terminal.status?.state) {
          final worked = terminal.turn > 0 || before.status?.state == 'working';
          _look(terminal, worked: worked);
        }
      case HcRemoved():
        break;
    }
  }

  void _take(HcTerminal terminal) {
    if (_writing.contains(terminal.address)) return;
    final told = toldSessions(terminal.labels);
    if (told.isEmpty) return;
    final at = _now().toUtc();
    unawaited(
      _write(
        terminal.address,
        () async => sessionStartLabels(
          [
            for (final session in told)
              (
                key: session.key,
                id: session.id,
                path: switch (session.path) {
                  final path? => await _standing(terminal, session, path),
                  null => null,
                },
                source: session.source,
              ),
          ],
          at,
          started: terminal.labels[startedLabel],
        ),
        waits: 'the sessions told on ${terminal.address} wait',
      ),
    );
  }

  /// The file [session] is in, which its hook named at [path] on
  /// [terminal]: where Ruddr keeps it ([keptPathOf]) while a file is there,
  /// or none is anywhere, as a new session's before its first message.
  Future<String> _standing(
    HcTerminal terminal,
    ToldSession session,
    String path,
  ) async {
    final kept = keptPathOf?.call(terminal, path) ?? path;
    final kind = programLabelled(terminal.labels)?.kind;
    if (kind == null) return kept;
    final awaited = switch (session.source) {
      'resume' || 'compact' => false,
      _ => true,
    };
    return await files?.of(kind, session.id, kept, awaited: awaited) ?? kept;
  }

  /// Looks for the transcript of the session [terminal] runs where no file
  /// is where its label names it (S778): one found elsewhere is its label's
  /// from now on, and one found nowhere, as its agent rests from what it
  /// [worked] on in this terminal, is told ([unread]). Before that, a new
  /// session has none yet.
  Future<void> _look(HcTerminal terminal, {required bool worked}) async {
    final files = this.files;
    final kind = programLabelled(terminal.labels)?.kind;
    final session = terminal.labels['ruddr.session'];
    final path = terminal.labels['ruddr.transcript'];
    if (files == null ||
        kind == null ||
        session == null ||
        path == null ||
        !terminal.live) {
      return;
    }
    final rests = switch (terminal.status?.state) {
      'idle' || 'done' => worked,
      _ => false,
    };
    final found = await files.of(kind, session, path, awaited: !rests);
    if (found != null) return _stands(terminal.address, session, found);
    if (rests) unread?.call(terminal);
  }

  /// The agent on terminal [address] names [path] as the file of [session]
  /// (S778), as Claude's status line does at each line it draws
  /// (AgentProgram.statusLineNamesTranscript): its label's from now on, when
  /// that's the session it's on and a file is there.
  Future<void> named(String address, String session, String path) async {
    final labels = gateway.terminals[address]?.labels;
    if (labels == null ||
        labels['ruddr.session'] != session ||
        labels['ruddr.transcript'] == path ||
        !(programLabelled(labels)?.statusLineNamesTranscript ?? false) ||
        !await transcriptAt(path).exists()) {
      return;
    }
    await _stands(address, session, path);
  }

  /// Labels terminal [address] with [path], the file its [session] is in,
  /// while it's on that session: what else its labels say of it stays, its
  /// time and how it started, as it's the same session.
  Future<void> _stands(String address, String session, String path) => _write(
    address,
    () {
      final labels = gateway.terminals[address]?.labels;
      final key = '$sessionPrefix$session';
      if (labels == null ||
          labels['ruddr.session'] != session ||
          labels['ruddr.transcript'] == path) {
        return const {};
      }
      final told = switch (labels[key]) {
        final told? => jsonDecode(told) as Map<String, Object?>,
        null => null,
      };
      return {
        'ruddr.transcript': path,
        if (told != null) key: jsonEncode({...told, 'path': path}),
      };
    },
    waits: 'the file of session $session on $address waits',
  );

  /// Labels terminal [address] with what [labels] gives, one write of its at
  /// a time: with one under way, none. One hc refused is [waits], logged, for
  /// its terminal's next change.
  Future<void> _write(
    String address,
    FutureOr<Map<String, String>> Function() labels, {
    required String waits,
  }) async {
    if (!_writing.add(address)) return;
    final HcTerminal? after;
    try {
      final written = await labels();
      after = written.isEmpty
          ? gateway.terminals[address]
          : await gateway.label(address, written);
    } on Object catch (error) {
      _log('$waits for its next change: $error');
      return;
    } finally {
      _writing.remove(address);
    }
    // What the hook told while it was written.
    if (after != null && toldSessions(after.labels).isNotEmpty) _take(after);
  }
}
