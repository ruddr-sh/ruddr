import 'dart:async';

import '../generated/protocol.dart';
import 'agent_service.dart' show WithSession;
import 'settings_file.dart';

/// An agent's own model and effort, each null while unknown: the model by
/// its id as the agent names it.
typedef OwnDefault = ({String? model, String? effort});

/// What each agent runs on when nothing names its model or its effort, its
/// own default (S98; picker.md, A new chat, p2), each of the two apart:
/// what the agent's own settings name, read again whenever they change,
/// Claude's `model` and `effortLevel` in its [claude] settings, Codex's
/// top-level `model` and `model_reasoning_effort` in its [codex] config;
/// else what the latest session started with it unnamed ran on, as the
/// session's own words told the server ([told]), kept on disk; else none.
final class OwnDefaults {
  OwnDefaults({
    required this.claude,
    required this.codex,
    this.withSession,
    DateTime Function()? now,
    void Function(String message)? log,
  }) : _now = now ?? DateTime.now,
       _log = log ?? ((_) {});

  /// Claude's own settings ([claudeSettingsFile]).
  final SettingsFile<Map<Object?, Object?>> claude;

  /// Codex's own config ([codexConfigFile]).
  final SettingsFile<Map<String, String>> codex;

  /// Where what the sessions told is kept; in memory only without one.
  final WithSession? withSession;
  final DateTime Function() _now;
  final void Function(String message) _log;

  /// What the sessions told, by agent.
  final _told = <AgentKind, OwnDefault>{};

  /// The writes, one after another.
  Future<void> _writing = Future.value();

  /// Reads what sessions told before the server started.
  Future<void> start() async {
    final withSession = this.withSession;
    if (withSession == null) return;
    final rows = await withSession((db) => SessionDefault.db.find(db));
    for (final row in rows) {
      _told[row.agent] = (model: row.model, effort: row.effort);
    }
  }

  /// Waits for what was told to be on disk.
  Future<void> close() => _writing;

  /// [agent]'s own default now.
  OwnDefault of(AgentKind agent) {
    final told = _told[agent];
    final OwnDefault named = switch (agent) {
      AgentKind.claude => (
        model: _text(claude.current['model']),
        effort: _text(claude.current['effortLevel']),
      ),
      AgentKind.codex => (
        model: _text(codex.current['model']),
        effort: _text(codex.current['model_reasoning_effort']),
      ),
      AgentKind.unknown => (model: null, effort: null),
    };
    return (
      model: named.model ?? told?.model,
      effort: named.effort ?? told?.effort,
    );
  }

  /// Keeps what a session of [agent]'s told it runs on, as it first named
  /// it: [model] when its launch named none, [effort] likewise, each null
  /// otherwise. In memory at once, then on disk, a failed write logged.
  void told(AgentKind agent, {String? model, String? effort}) {
    if (agent == AgentKind.unknown) return;
    final was = _told[agent];
    final now = (model: model ?? was?.model, effort: effort ?? was?.effort);
    if (now == was || (now.model == null && now.effort == null)) return;
    _told[agent] = now;
    _writing = _writing.then((_) => _write(agent, now));
  }

  /// Writes [told] as [agent]'s row: the one it has, or a new one.
  Future<void> _write(AgentKind agent, OwnDefault told) async {
    final withSession = this.withSession;
    if (withSession == null) return;
    try {
      await withSession((db) async {
        final kept = await SessionDefault.db.findFirstRow(
          db,
          where: (t) => t.agent.equals(agent),
        );
        final row = SessionDefault(
          id: kept?.id,
          agent: agent,
          model: told.model,
          effort: told.effort,
          at: _now().toUtc(),
        );
        if (kept == null) {
          await SessionDefault.db.insertRow(db, row);
        } else {
          await SessionDefault.db.updateRow(db, row);
        }
      });
    } on Object catch (error) {
      _log('could not keep what a ${agent.name} session ran on: $error');
    }
  }

  /// [value] when it is a text with something in it.
  static String? _text(Object? value) => switch (value) {
    final String text when text.trim().isNotEmpty => text.trim(),
    _ => null,
  };
}
