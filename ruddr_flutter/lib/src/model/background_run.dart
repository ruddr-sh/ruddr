import 'package:flutter/foundation.dart';

import 'thread.dart' show LiveStep;

/// What a chat's agent runs beside its turn, whose own calls it isn't
/// (A765): a command it left running, or a subagent it started. The server
/// has it from its start to its end, by an [id] of its own through both.
@immutable
sealed class BackgroundRun {
  const BackgroundRun({
    required this.id,
    this.words,
    this.since,
    this.startedBy,
  });

  /// Its own for its life: a subagent that goes on after its end is back under
  /// the same one.
  final String id;

  /// What it is in its agent's own words: a command's description, or itself
  /// where it has none; a subagent's task, or its short name where its agent
  /// tells no more. Null where the agent tells neither.
  final String? words;

  /// Since when it runs; null where that isn't known.
  final DateTime? since;

  /// The [id] of the subagent that started it; null for one its chat's agent
  /// did.
  final String? startedBy;
}

/// A command an agent left running.
final class BackgroundCommand extends BackgroundRun {
  const BackgroundCommand({
    required super.id,
    super.words,
    super.since,
    super.startedBy,
    this.code,
  });

  /// Whether its [words] are code, as its call's adapter marks them (S426);
  /// null for one nothing names, and from a server that marks none.
  final bool? code;

  @override
  bool operator ==(Object other) =>
      other is BackgroundCommand &&
      other.id == id &&
      other.words == words &&
      other.since == since &&
      other.startedBy == startedBy &&
      other.code == code;

  @override
  int get hashCode =>
      Object.hash(BackgroundCommand, id, words, since, startedBy, code);
}

/// A subagent an agent started, whether its turn waits for it or not. What
/// it's at now and its tokens come apart ([SubagentAt]), as they change all
/// along.
final class Subagent extends BackgroundRun {
  const Subagent({
    required super.id,
    super.words,
    super.since,
    super.startedBy,
    this.type,
    this.model,
  });

  /// Its kind, as its agent names it: `Explore`; null where it names none.
  final String? type;

  /// The model it runs on, by its name; null where its agent doesn't tell it.
  final String? model;

  @override
  bool operator ==(Object other) =>
      other is Subagent &&
      other.id == id &&
      other.words == words &&
      other.since == since &&
      other.startedBy == startedBy &&
      other.type == type &&
      other.model == model;

  @override
  int get hashCode =>
      Object.hash(Subagent, id, words, since, startedBy, type, model);
}

/// The [step] a subagent is at now, as its chat's agent's own is told
/// ([LiveStep]), and how many [tokens] it used so far; null for what its agent
/// doesn't tell.
typedef SubagentAt = ({LiveStep? step, int? tokens});

/// All that a chat's agent runs beside its turn, the oldest first: the same as
/// another of the same runs.
@immutable
class BackgroundRuns {
  const BackgroundRuns(this.all, {this.listed = true});

  static const none = BackgroundRuns([]);

  final List<BackgroundRun> all;

  /// Whether they're all of them, as its server lists them, which opens; else
  /// the one command an older server tells, the newest, alone.
  final bool listed;

  bool get isEmpty => all.isEmpty;
  bool get isNotEmpty => all.isNotEmpty;

  Iterable<BackgroundCommand> get commands => all.whereType();
  Iterable<Subagent> get subagents => all.whereType();

  /// These in one line; null for none.
  LeftRunning? get inOneLine {
    if (isEmpty) return null;
    final only = all.length == 1 ? all.single : null;
    // A subagent whose task isn't told goes by its kind, as its line has it.
    final words = switch (only) {
      Subagent(:final words, :final type) => words ?? type,
      _ => only?.words,
    };
    return (
      commands: commands.length,
      subagents: subagents.length,
      command: only is BackgroundCommand ? only.id : null,
      words: words,
      code: switch (only) {
        BackgroundCommand(:final code) => code,
        _ => null,
      },
      since: words == null ? null : only?.since,
    );
  }

  /// The one whose id is [id], if it's among them.
  BackgroundRun? named(String? id) =>
      all.where((each) => each.id == id).firstOrNull;

  /// These but the one whose id is [id].
  BackgroundRuns without(String id) => BackgroundRuns([
    for (final each in all)
      if (each.id != id) each,
  ], listed: listed);

  @override
  bool operator ==(Object other) =>
      other is BackgroundRuns &&
      other.listed == listed &&
      listEquals(other.all, all);

  @override
  int get hashCode => Object.hash(listed, Object.hashAll(all));
}

/// The subagent that the call an agent is at started, by its [id], and how many
/// work under that agent now, [atWork], it among them.
typedef StartedSubagent = ({String id, int atWork});

/// What an agent left running once its turn ended, as one line says it: how
/// many [commands] and how many [subagents]; of a command alone, which one, its
/// [command]'s id; and of one alone that its agent has words for, its [words],
/// whether they're [code], and [since] when it runs. It holds no list, so that a
/// record of what a row draws can hold it.
typedef LeftRunning = ({
  int commands,
  int subagents,
  String? command,
  String? words,
  bool? code,
  DateTime? since,
});
