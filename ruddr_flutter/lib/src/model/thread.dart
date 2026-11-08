import 'package:flutter/foundation.dart';

import 'chat.dart';

/// An item of a chat's thread: what one line of its agent's transcript draws
/// (SPEC §9.4, §9.5).
@immutable
sealed class ThreadItem {
  const ThreadItem({required this.id, required this.at});

  /// Stable across pages and the live tail, so an item that changes, such as
  /// a call whose result came, replaces the one with its id.
  final String id;

  final DateTime at;
}

/// A message you sent.
final class YourMessage extends ThreadItem {
  const YourMessage({
    required super.id,
    required super.at,
    required this.text,
    this.queued = false,
  });

  final String text;

  /// Whether it waits for the agent to take it: you sent it while the agent
  /// worked (shell.md, *Send as in the TUI*). It goes, and the message comes
  /// again where the agent took it.
  final bool queued;
}

/// A block of the agent's reply. The blocks of one message share
/// [messageId].
final class AgentMessage extends ThreadItem {
  const AgentMessage({
    required super.id,
    required super.at,
    required this.text,
    this.messageId,
  });

  final String text;
  final String? messageId;
}

/// What the agent thought, folded; empty when the agent keeps it to itself,
/// as Haiku's and Codex's are.
final class Thinking extends ThreadItem {
  const Thinking({required super.id, required super.at, this.text = ''});

  final String text;
}

/// A tool the agent called, with what it was called on.
final class ToolCall extends ThreadItem {
  const ToolCall({
    required super.id,
    required super.at,
    required this.name,
    this.summary,
  });

  final String name;
  final String? summary;
}

/// Where the agent's context was compacted. The chat keeps all that came
/// before it (shell.md, *Compaction keeps the history*).
final class Compaction extends ThreadItem {
  const Compaction({required super.id, required super.at, this.cause});

  /// Why it ran, when the transcript says (SPEC §9.4).
  final CompactionCause? cause;
}

/// Why a compaction ran, as Claude records it: you asked with `/compact`, or
/// the context filled its window.
enum CompactionCause { you, fullWindow }

/// What the agent's program says outside the conversation, such as a turn
/// cut short, or a key you pressed on its screen.
final class Notice extends ThreadItem {
  const Notice({
    required super.id,
    required super.at,
    required this.text,
    this.live = false,
  });

  final String text;

  /// Whether only the live tail brings it, as it brings the line of a key you
  /// pressed (SPEC §12.3): no page holds it, so none can bring it back.
  final bool live;
}

/// A transcript line too large to read.
final class TooLarge extends ThreadItem {
  const TooLarge({required super.id, required super.at});
}

/// A message another agent sent this one through hc, such as a member's
/// report (shell.md, *Messages from other agents*): never yours.
final class FromAgent extends ThreadItem {
  const FromAgent({
    required super.id,
    required super.at,
    required this.text,
    required this.terminal,
    this.name,
    this.chat,
  });

  /// The whole message.
  final String text;

  /// The hc terminal that sent it, such as t7.
  final String terminal;

  /// That terminal's hc name, when it has one.
  final String? name;

  /// The chat whose agent sent it, when the app started that agent.
  final ChatId? chat;
}

/// An artifact the agent published. Opening it comes with the side panel.
final class Artifact extends ThreadItem {
  const Artifact({required super.id, required super.at, required this.title});

  final String title;
}

/// An Allow? the agent waits on, drawn as its card at the end of the thread,
/// and, once it [went], as its information line (motion.md, *Cards*). The
/// transcript doesn't hold it: the window draws it from the chat's
/// approvals, live only.
final class Asked extends ThreadItem {
  Asked(this.approval, {this.wentAt, this.lineAt, this.unansweredSince})
    : super(id: 'ask:${approval.id}', at: approval.requestedAt);

  final Approval approval;

  /// When it went, answered or expired, or null while it waits.
  final DateTime? wentAt;

  /// Once it went, the time its line takes among the transcript's items:
  /// that of the latest line the chat had as it went, as far as the window
  /// knew, so that the line stays where its card was, under what it asked
  /// about.
  final DateTime? lineAt;

  /// Whether it went.
  bool get went => wentAt != null;

  /// For Claude's own dialog, when the Allow? its hook asked before it was
  /// asked, which went without an answer.
  final DateTime? unansweredSince;
}

/// A stop of the agent, drawn as its card at the end of the thread while it
/// lasts, and then as its information line. Like [Asked], it is the window's
/// own, live only.
final class Stopped extends ThreadItem {
  const Stopped({
    required super.id,
    required super.at,
    required this.stop,
    this.screen,
    this.went = false,
  });

  final AgentStop stop;

  /// What the agent's screen showed.
  final String? screen;

  /// Whether the agent runs again, whoever restarted it.
  final bool went;
}

/// What a chat's thread gains and loses at once (SPEC §12.4).
@immutable
class ThreadChange {
  const ThreadChange({
    this.items = const [],
    this.gone = const [],
    this.resync = false,
    this.reread = false,
    this.ended,
    this.expiry,
  });

  /// Each new item, and each item that changed, oldest first.
  final List<ThreadItem> items;

  /// The ids of the items that went: queued messages the agent took.
  final List<String> gone;

  /// Whether [items] are every message queued now, as the `resync` after a
  /// dropped connection holds them: one queued before that isn't among them
  /// went while the window couldn't hear.
  final bool resync;

  /// Whether the thread reads its newest page again, as after a dropped
  /// connection, or once the agent's transcript changed.
  final bool reread;

  /// What the server said when it ended the chat's stream, such as that it
  /// has no such chat: nothing comes after it until the chat opens again.
  final String? ended;

  /// When Claude starts deleting the chat's history, as the stream's start
  /// says it, and again each time it moves; null when this change doesn't
  /// say.
  final HistoryExpiry? expiry;
}

/// When Claude starts deleting a chat's history (SPEC §9.1): the soonest day
/// it deletes one of its transcripts, the file's last write plus
/// `cleanupPeriodDays`.
@immutable
class HistoryExpiry {
  const HistoryExpiry(this.at);

  /// That day, or null when Claude deletes none of it, as for a Codex chat.
  final DateTime? at;
}

/// A page of a chat's thread (SPEC §9.2).
@immutable
class ThreadPage {
  const ThreadPage({required this.items, this.before});

  /// Its items, the oldest first.
  final List<ThreadItem> items;

  /// Where the page before it ends, or null at the chat's start.
  final String? before;
}

/// What the thread draws as one piece: a bubble, a run of information lines,
/// or a line that stands alone.
@immutable
sealed class ThreadEntry {
  const ThreadEntry();

  /// Its first item's id.
  String get id => items.first.id;

  /// Its items, the oldest first.
  List<ThreadItem> get items;
}

/// One message: yours, or the agent's blocks of one message.
final class Bubble extends ThreadEntry {
  const Bubble(this.blocks);

  final List<ThreadItem> blocks;

  bool get yours => blocks.first is YourMessage;

  /// Whether it is a message of yours that waits for the agent to take it.
  bool get queued => switch (blocks.first) {
    YourMessage(:final queued) => queued,
    _ => false,
  };

  @override
  List<ThreadItem> get items => blocks;
}

/// Information lines one after another: the agent's calls, its thinking,
/// its program's notices and what other agents send it (shell.md,
/// *Information lines pass by*).
final class Run extends ThreadEntry {
  const Run(this.lines);

  final List<ThreadItem> lines;

  @override
  List<ThreadItem> get items => lines;
}

/// A compaction, which stands alone so that it never folds out of sight.
final class CompactionLine extends ThreadEntry {
  const CompactionLine(this.item);

  final Compaction item;

  @override
  List<ThreadItem> get items => [item];
}

/// An Allow? or a stop of the agent: a card, then a line of its own.
final class Attention extends ThreadEntry {
  const Attention(this.item);

  /// An [Asked] or a [Stopped].
  final ThreadItem item;

  @override
  List<ThreadItem> get items => [item];
}

/// [items], the oldest first, as the thread draws them: each of your messages
/// a bubble, the blocks of one agent message one bubble, the information
/// lines between them runs, a message from another agent among them, and
/// each compaction, Allow? and stop a piece of its own. Your queued messages
/// wait at the end, as the agent's queue does.
List<ThreadEntry> entriesOf(List<ThreadItem> items) {
  final entries = <ThreadEntry>[];
  final queued = <ThreadEntry>[];
  for (final item in items) {
    final last = entries.lastOrNull;
    switch (item) {
      case YourMessage(queued: true):
        queued.add(Bubble([item]));
      case YourMessage():
        entries.add(Bubble([item]));
      case AgentMessage(:final messageId?)
          when last is Bubble &&
              switch (last.blocks.last) {
                AgentMessage(messageId: final previous) =>
                  previous == messageId,
                _ => false,
              }:
        entries.last = Bubble([...last.blocks, item]);
      case AgentMessage():
        entries.add(Bubble([item]));
      case Compaction():
        entries.add(CompactionLine(item));
      case Asked() || Stopped():
        entries.add(Attention(item));
      case Thinking() ||
          ToolCall() ||
          Notice() ||
          TooLarge() ||
          Artifact() ||
          FromAgent():
        if (last is Run) {
          entries.last = Run([...last.lines, item]);
        } else {
          entries.add(Run([item]));
        }
    }
  }
  return [...entries, ...queued];
}
