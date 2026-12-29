import 'dart:async';

import '../generated/protocol.dart';
import '../server_clock.dart';
import 'agent_service.dart' show WithSession;
import 'agent_programs.dart';
import 'model_part.dart';
import 'settings_file.dart';

/// An agent's own model and effort, each null while unknown: the model by
/// its id as the agent names it.
typedef OwnDefault = ({String? model, String? effort});

/// What each agent runs on when nothing names its model or its effort, its
/// own default (S98; picker.md, A new chat, p2), each of the two apart:
/// what the agent's own [settings] name, read again whenever they change,
/// as its program reads them (AgentProgram.settingsIn): Claude's `model`
/// in its settings and the effort they save for that model (S716), Codex's
/// top-level `model` and `model_reasoning_effort` in its config;
/// else what the latest session started with it unnamed ran on, as the
/// session's own words told the server ([told]), kept on disk, its effort
/// for the model it ran on alone (S716); else what the agent's own list
/// says, the model it marks its default and the effort each model starts
/// at (S743); else none.
final class OwnDefaults {
  OwnDefaults({
    required this.settings,
    this.withSession,
    DateTime Function()? now,
    void Function(String message)? log,
  }) : _now = now ?? serverNow,
       _log = log ?? ((_) {});

  /// Each agent's own settings, by its kind.
  final Map<AgentKind, AgentSettings> settings;

  /// Where what the sessions told is kept; in memory only without one.
  final WithSession? withSession;
  final DateTime Function() _now;
  final void Function(String message) _log;

  /// What the sessions told, by agent.
  final _told = <AgentKind, OwnDefault>{};

  /// Each agent whose sessions told another default ([told]), once it's in
  /// memory: what marks it reads it again (S743; ChatList.startsOnMoved).
  Stream<AgentKind> get changes => _changes.stream;
  final _changes = StreamController<AgentKind>.broadcast();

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
  Future<void> close() async {
    await _writing;
    await _changes.close();
  }

  /// [agent]'s own default now: its model, then the effort its settings
  /// give that model by its id, which [idOf] finds in the agent's lists, as
  /// `claude-opus-5-6` for `opus`, else the effort a session told on that
  /// very model: one told on another says nothing of this one (S716); each
  /// else what the agent's list says, [listed] (S743).
  OwnDefault of(
    AgentKind agent, {
    required String Function(String model) idOf,
    ListedDefaults listed = noDefaults,
  }) {
    final told = _told[agent];
    final settings = this.settings[agent];
    final model = settings?.model ?? told?.model ?? listed.model;
    final id = model == null ? null : idOf(model);
    final toldOn = switch (told?.model) {
      final model? => idOf(model),
      null => null,
    };
    return (
      model: model,
      effort:
          settings?.effortOf(id) ??
          (id != null && id == toldOn ? told?.effort : null) ??
          listed.efforts[id],
    );
  }

  /// Keeps what a session of [agent]'s told it runs on, as it first named
  /// it, on the model [agent] starts on by itself: [model], and [effort]
  /// when its launch named none, null otherwise, which leaves the one told
  /// on that model before. In memory at once, then on disk, a failed write
  /// logged.
  void told(AgentKind agent, {required String model, String? effort}) {
    if (programOf(agent) == null) return;
    final was = _told[agent];
    final now = (
      model: model,
      effort: effort ?? (was?.model == model ? was?.effort : null),
    );
    if (now == was) return;
    _told[agent] = now;
    if (!_changes.isClosed) _changes.add(agent);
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
}
