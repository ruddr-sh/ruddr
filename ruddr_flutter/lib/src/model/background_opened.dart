import 'package:flutter/foundation.dart';

import 'background_run.dart';
import 'chat.dart' show ChatId;
import 'thread.dart';

// What one of the things a chat's agent runs beside its turn tells of itself
// once it's opened (A766; design page 150, *What a click opens*): a subagent's
// run, as a thread, and a command, with what it printed.

/// One of what [chat]'s agent runs beside its turn, or ran, by its
/// [BackgroundRun.id].
typedef RunOf = ({ChatId chat, String id});

/// How what an agent ran beside its turn ended.
enum RunEnding {
  done,
  failed,
  stopped,

  /// Its agent's program was gone, as at the PC's restart, before it ended.
  restart,

  /// It ended, how isn't told.
  ended,
}

/// The end of what an agent ran beside its turn: [how], and [at] what time,
/// null where that isn't told.
@immutable
class RunEnd {
  const RunEnd(this.how, {this.at, this.why, this.exitCode});

  final RunEnding how;
  final DateTime? at;

  /// Why a subagent failed, in its agent's words; null where it doesn't say.
  final String? why;

  /// The code a command ended with; null for a subagent, and where its agent
  /// doesn't tell it.
  final int? exitCode;

  @override
  bool operator ==(Object other) =>
      other is RunEnd &&
      other.how == how &&
      other.at == at &&
      other.why == why &&
      other.exitCode == exitCode;

  @override
  int get hashCode => Object.hash(how, at, why, exitCode);
}

/// What can be read of what a subagent wrote, or of what a command printed.
enum RunRecord {
  /// All of it, as it's written.
  live,

  /// A command's, once it ended: its agent keeps none of it until then.
  atItsEnd,

  /// None yet: its agent's program keeps it in a form Ruddr doesn't read.
  unread,

  /// None any more: its agent's program let it go.
  gone,
}

/// What a subagent's run says of itself: whose it is and what it was started
/// for, [subagent]; where it is [at], its tokens at its end once it ended; its
/// [end], null while it runs; and whether what it wrote can be read. One that
/// ended can go on again, under the same id.
@immutable
class SubagentRun {
  const SubagentRun(
    this.subagent, {
    this.at = (step: null, tokens: null),
    this.end,
    this.record = RunRecord.live,
  });

  final Subagent subagent;
  final SubagentAt at;
  final RunEnd? end;
  final RunRecord record;

  /// Whether what it wrote can't be read, now or any more: no page of it comes.
  bool get unreadable => record == RunRecord.unread || record == RunRecord.gone;

  /// How long it ran, from its start to its end; null while it runs, and where
  /// either isn't told.
  Duration? get took => switch ((subagent.since, end?.at)) {
    (final since?, final at?) when !at.isBefore(since) => at.difference(since),
    _ => null,
  };

  @override
  bool operator ==(Object other) =>
      other is SubagentRun &&
      other.subagent == subagent &&
      other.at == at &&
      other.end == end &&
      other.record == record;

  @override
  int get hashCode => Object.hash(subagent, at, end, record);
}

/// What a subagent's run tells while it's open, one by one (S976).
@immutable
sealed class SubagentRunChange {
  const SubagentRunChange();
}

/// What it says of itself now: as it opens, and each time that moves.
final class SubagentRunTold extends SubagentRunChange {
  const SubagentRunTold(this.run);

  final SubagentRun run;
}

/// Its newest page, as a chat's thread's: as it opens, and whole again after a
/// drop. A run that can't be read has what it was asked alone, or nothing.
final class SubagentRunPage extends SubagentRunChange {
  const SubagentRunPage(this.page);

  final ThreadPage page;
}

/// What came in it, or what of it changed, as a chat's live tail brings it.
final class SubagentRunMoved extends SubagentRunChange {
  const SubagentRunMoved(this.change);

  final ThreadChange change;
}

/// A command an agent left running, as its view has it: the [command] itself,
/// null where its agent doesn't tell it beside its words; the end of what it
/// [printed] so far, as its file holds it, and the byte of that file it begins at,
/// [from]; and its [end], null while it runs.
@immutable
class CommandRun {
  const CommandRun(
    this.of, {
    this.command,
    this.printed = '',
    this.from = 0,
    this.end,
    this.record = RunRecord.live,
  });

  final BackgroundCommand of;
  final String? command;
  final String printed;
  final int from;
  final RunEnd? end;
  final RunRecord record;

  /// Whether it printed more before what's here of it.
  bool get cut => from > 0;

  /// It as a view that holds [held]'s text shows it: with its own, but while you
  /// read above the foot and that begins further on, when it has [held]'s still, so
  /// that no word goes from under you. One that begins at the same byte is [held]'s
  /// with more at its end. The two are never joined.
  CommandRun shownOver(CommandRun? held, {required bool atFoot}) =>
      held == null || atFoot || held.from == from
      ? this
      : CommandRun(
          of,
          command: command,
          printed: held.printed,
          from: held.from,
          end: end,
          record: record,
        );
}

/// Where a chat's subagents are, while a view shows them: [at] what step and
/// tokens each is that runs, by its id, none for one whose agent tells neither
/// (A765); and how each of the newest that ended did, [ended], by the id of the
/// call that started it, which the chat's own stream tells no more of once its
/// turn went on without it (A766).
typedef SubagentsNow = ({
  Map<String, SubagentAt> at,
  Map<String, CallRun> ended,
});

/// The subagent a call started, or wrote to, as its line has it: its [id],
/// which opens its run; its kind, [type], as its agent names it; and once it
/// ended, how, its tokens and its time.
@immutable
class CallRun {
  const CallRun(this.id, {this.type, this.end, this.tokens, this.took});

  final String id;
  final String? type;
  final RunEnd? end;
  final int? tokens;
  final Duration? took;

  /// It with what [told] says of the same run besides, which may be its id alone,
  /// as Claude's answer to a call it goes on without; or [told], of another.
  CallRun and(CallRun told) => told.id != id
      ? told
      : CallRun(
          id,
          type: told.type ?? type,
          end: told.end ?? end,
          tokens: told.tokens ?? tokens,
          took: told.took ?? took,
        );

  @override
  bool operator ==(Object other) =>
      other is CallRun &&
      other.id == id &&
      other.type == type &&
      other.end == end &&
      other.tokens == tokens &&
      other.took == took;

  @override
  int get hashCode => Object.hash(id, type, end, tokens, took);
}
