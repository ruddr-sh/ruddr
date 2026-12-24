import 'dart:async';
import 'dart:convert';

import 'package:hc_client/hc_client.dart';

import '../server_clock.dart';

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
final class SessionStarts {
  SessionStarts({
    required this.gateway,
    DateTime Function()? now,
    void Function(String message)? log,
    this.keptPathOf,
  }) : _now = now ?? serverNow,
       _log = log ?? ((_) {});

  final HcGateway gateway;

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
        terminals.values.forEach(_take);
      case HcAdded(:final terminal) || HcChanged(:final terminal):
        _take(terminal);
      case HcRemoved():
        break;
    }
  }

  void _take(HcTerminal terminal) {
    if (_writing.contains(terminal.address)) return;
    final told = [
      for (final session in toldSessions(terminal.labels))
        switch ((session.path, keptPathOf)) {
          (final path?, final kept?) => (
            key: session.key,
            id: session.id,
            path: kept(terminal, path),
            source: session.source,
          ),
          _ => session,
        },
    ];
    if (told.isEmpty) return;
    final labels = sessionStartLabels(
      told,
      _now().toUtc(),
      started: terminal.labels[startedLabel],
    );
    _writing.add(terminal.address);
    unawaited(
      gateway
          .label(terminal.address, labels)
          .then<void>(
            (after) {
              _writing.remove(terminal.address);
              // What the hook told while it was written.
              if (toldSessions(after.labels).isNotEmpty) _take(after);
            },
            onError: (Object error) {
              _writing.remove(terminal.address);
              _log(
                'the sessions told on ${terminal.address} wait for its next '
                'change: $error',
              );
            },
          ),
    );
  }
}
