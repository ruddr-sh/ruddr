import 'package:serverpod/serverpod.dart' show Session, Transaction;

import '../generated/protocol.dart';
import 'agent_machine.dart' as m;

/// The stops of chats' agents (S747; chat.md): a row as a record comes to
/// stand in one ([m.AgentMachine.standingStopOf]), its end as the record
/// stands in none, written only by the record's store, in its transaction,
/// from the record as it moved ([writeOf]), as a compaction's history is. So
/// one that stands through a restart goes on in its row. Kept in memory as
/// well, for the transcripts' readers and the chats' rows.
///
/// One over within [seenAfter] leaves no row: nobody could have seen it.
/// Most are errors hc tells before the transcript tells a failure Ruddr
/// resumes.
final class ChatStops {
  ChatStops({required this.seenAfter});

  /// How long a stop must have stood to leave its line: as long as an
  /// agent's own dialog waits before its card shows ([defaultDialogAfter]),
  /// for the same reason, a card that would flash.
  final Duration seenAfter;

  final _byChat = <int, List<ChatStop>>{};

  /// Takes the rows kept, oldest first.
  void load(Iterable<ChatStop> rows) {
    for (final row in rows) {
      (_byChat[row.chatId] ??= []).add(row);
    }
  }

  /// Takes the stop [record] stands in with no row, as a server from before
  /// S747 left it, a start given [startLimit]: from when its record says, and
  /// written as it next moves, so that its card and its line are one.
  void adopt(
    int chatId,
    m.AgentRecord record, {
    required Duration startLimit,
  }) {
    if (standingOf(chatId) != null) return;
    final row = _rowOf(
      chatId,
      record,
      began: record.since,
      startLimit: startLimit,
    );
    if (row != null) (_byChat[chatId] ??= []).add(row);
  }

  /// The stop chat [chatId]'s agent stands in now; null for none.
  ChatStop? standingOf(int chatId) => switch (_byChat[chatId]?.lastOrNull) {
    final row? when row.wentAt == null => row,
    _ => null,
  };

  /// Chat [chatId]'s latest stop, over or not; null for none.
  ChatStop? latestOf(int chatId) => _byChat[chatId]?.lastOrNull;

  /// What chat [chatId]'s store writes of its stops as its record moved from
  /// [before], as last stored, to [after], at [at], a start given
  /// [startLimit]; null for nothing.
  StopWrite? writeOf(
    int chatId, {
    required m.AgentRecord? before,
    required m.AgentRecord after,
    required DateTime at,
    required Duration startLimit,
  }) {
    final stood = standingOf(chatId);
    // A clean end is over as it comes: its line stands at once, and nothing
    // waits for you (S213).
    if (m.AgentMachine.endsCleanly(before, after)) {
      return StopWrite._(
        ChatStop(
          id: stood?.id,
          chatId: chatId,
          kind: AgentStop.exited,
          agentKind: after.kind,
          at: stood?.at ?? at.toUtc(),
          wentAt: at.toUtc(),
        ),
      );
    }
    final stands = _rowOf(chatId, after, began: at, startLimit: startLimit);
    if (stood == null) return stands == null ? null : StopWrite._(stands);
    if (stands == null) {
      return StopWrite._(
        stood.copyWith(wentAt: at.toUtc()),
        seen: at.difference(stood.at) >= seenAfter,
      );
    }
    // The same stop, whatever it turned into: its agent never went on.
    final now = stands.copyWith(id: stood.id, at: stood.at);
    return _same(stood, now) ? null : StopWrite._(now);
  }

  /// The row of the stop chat [chatId]'s [record] stands in, from its own
  /// date, else from [began]; null for none.
  static ChatStop? _rowOf(
    int chatId,
    m.AgentRecord record, {
    required DateTime began,
    required Duration startLimit,
  }) => switch (m.AgentMachine.standingStopOf(record)) {
    final stop? => ChatStop(
      chatId: chatId,
      kind: stop.kind,
      cause: stop.cause,
      model: stop.model,
      agentKind: record.kind,
      startLimitSeconds: stop.kind == AgentStop.noStatus
          ? startLimit.inSeconds
          : null,
      at: (stop.at ?? began).toUtc(),
    ),
    null => null,
  };

  /// Writes [writes], each a chat's, in [transaction], their records' own,
  /// in as many trips to the database for many chats as for one (S713);
  /// returns them as written, each new row with its id, for [keep] once it
  /// committed.
  static Future<List<StopWrite>> write(
    Session db,
    Transaction transaction,
    List<StopWrite> writes,
  ) async {
    final inserts = [
      for (final StopWrite(:row, :seen) in writes)
        if (row.id == null && seen) row,
    ];
    final updates = [
      for (final StopWrite(:row, :seen) in writes)
        if (row.id != null && seen) row,
    ];
    final deletes = [
      for (final StopWrite(:row, :seen) in writes)
        if (row.id != null && !seen) row,
    ];
    // Each new row comes back in its place.
    final inserted = inserts.isEmpty
        ? const <ChatStop>[]
        : await ChatStop.db.insert(db, inserts, transaction: transaction);
    if (updates.isNotEmpty) {
      await ChatStop.db.update(db, updates, transaction: transaction);
    }
    if (deletes.isNotEmpty) {
      await ChatStop.db.delete(db, deletes, transaction: transaction);
    }
    var next = 0;
    return [
      for (final each in writes)
        each.row.id == null && each.seen ? StopWrite._(inserted[next++]) : each,
    ];
  }

  /// Keeps [written] in memory, once its transaction committed.
  void keep(StopWrite written) {
    final StopWrite(:row, :seen) = written;
    final rows = _byChat[row.chatId] ??= [];
    // The one it stood in, which one adopted has no id of ([adopt]).
    rows.removeWhere((each) => each.wentAt == null);
    if (seen) rows.add(row);
  }

  /// Forgets chat [chatId]'s rows, as it goes: its rows go with it.
  void forget(int chatId) => _byChat.remove(chatId);

  /// Chat [chatId]'s lines of its agent's stops that are over, oldest first.
  List<ChatItem> linesOf(int chatId) => [
    for (final row in _byChat[chatId] ?? const <ChatStop>[])
      if (row.wentAt != null) lineOf(row),
  ];

  /// [row]'s line in its chat, where its stop began, by the id its card has
  /// in the app, from its row's stoppedAt.
  static ChatItem lineOf(ChatStop row) => ChatItem(
    id: 'stop:${row.at.millisecondsSinceEpoch}',
    kind: ChatItemKind.stopped,
    stop: StopLine(
      kind: row.kind,
      cause: row.cause,
      model: row.model,
      agentKind: row.agentKind,
      startLimitSeconds: row.startLimitSeconds,
    ),
    wentAt: row.wentAt,
    truncated: false,
    running: false,
    queued: false,
    at: row.at,
  );

  /// Whether [a] and [b], one stop's, say the same.
  static bool _same(ChatStop a, ChatStop b) =>
      a.kind == b.kind &&
      a.cause == b.cause &&
      a.model == b.model &&
      a.startLimitSeconds == b.startLimitSeconds;
}

/// What a record's store writes of its chat's stop ([ChatStops.writeOf]).
final class StopWrite {
  const StopWrite._(this.row, {this.seen = true});

  final ChatStop row;

  /// Whether it stood long enough to leave its line, or stands; false for
  /// one over at once, whose row goes.
  final bool seen;

  /// Its line, once it's over.
  ChatItem? get line =>
      seen && row.wentAt != null ? ChatStops.lineOf(row) : null;
}
