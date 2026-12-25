import 'package:serverpod/serverpod.dart' show Session, Transaction;

import '../generated/protocol.dart';
import 'agent_machine.dart' as m;

/// The history of the compactions chats' records typed (SPEC §22;
/// compaction.md, One path): a row as a record types its `/compact`,
/// stored before it goes in (S165), its end as the record ends it,
/// written only by the record's store, in its transaction, from the
/// record as it moved ([writesOf]). A compaction's line takes its cause
/// from it, and one not seen shows as its own line; where a compaction
/// stands is its record's alone. Kept in memory as well, for the
/// transcripts' readers.
final class CompactionLog {
  CompactionLog({required this.withSession});

  /// Runs an action with a database session (AgentService's WithSession).
  final Future<T> Function<T>(Future<T> Function(Session session) action)
  withSession;

  /// How long after its typing a compaction's line may come: a compaction
  /// of a large context takes a while, and a row older than this is
  /// another's.
  static const recordFor = Duration(minutes: 15);

  final _byChat = <int, List<Compaction>>{};

  /// Reads the rows kept.
  Future<void> start() async {
    final rows = await withSession(
      (session) => Compaction.db.find(session, orderBy: (t) => t.id),
    );
    _byChat.clear();
    for (final row in rows) {
      (_byChat[row.chatId] ??= []).add(row);
    }
  }

  /// What chat [chatId]'s store writes of its history as its record moved
  /// to [after], at [at], against the rows kept: a row for each compaction
  /// whose `/compact` it typed, dated by its handoff once hc took it, gone
  /// once it went back to what waits or closed with no `/compact` in,
  /// ended once its proof or its limit ended it. Null for none.
  CompactionWrites? writesOf(int chatId, m.AgentRecord after, DateTime at) {
    final rows = _byChat[chatId] ?? const <Compaction>[];
    final inserts = <Compaction>[];
    final updates = <Compaction>[];
    final deletes = <Compaction>[];
    for (final it in after.compactions) {
      final open = rows
          .where((row) => row.rec == it.id && row.endedAt == null)
          .lastOrNull;
      final typedAt = it.typedAt?.toUtc();
      switch (it.phase) {
        case m.CompactionPhase.owed ||
            m.CompactionPhase.asked ||
            m.CompactionPhase.typed:
          if (typedAt == null) {
            // Back to what waits: it names no line until it goes in.
            if (open != null) deletes.add(open);
          } else if (open == null) {
            inserts.add(_rowOf(chatId, it, typedAt));
          } else if (!_same(open.at, typedAt)) {
            updates.add(open.copyWith(at: typedAt));
          }
        case m.CompactionPhase.compacted || m.CompactionPhase.notSeen:
          final seen = it.phase == m.CompactionPhase.compacted;
          if (open != null) {
            updates.add(open.copyWith(seen: seen, endedAt: at));
          } else if (typedAt != null &&
              !rows.any((row) => row.rec == it.id && _same(row.at, typedAt))) {
            inserts.add(
              _rowOf(chatId, it, typedAt).copyWith(seen: seen, endedAt: at),
            );
          }
        case m.CompactionPhase.refused || m.CompactionPhase.skipped:
          // Its `/compact` didn't go in, or its agent ended under it: it
          // names no line.
          if (open != null) deletes.add(open);
      }
    }
    if (inserts.isEmpty && updates.isEmpty && deletes.isEmpty) return null;
    return CompactionWrites._(chatId, inserts, updates, deletes);
  }

  /// Writes [writes], each a chat's, in [transaction], their records' own,
  /// in as many trips to the database for many chats as for one (S713);
  /// returns them as written, each new row with its id, for [kept] once it
  /// committed.
  static Future<List<CompactionWrites>> write(
    Session db,
    Transaction transaction,
    List<CompactionWrites> writes,
  ) async {
    final inserts = [for (final each in writes) ...each.inserts];
    final updates = [for (final each in writes) ...each.updates];
    final deletes = [for (final each in writes) ...each.deletes];
    // Each new row comes back in its place.
    final inserted = inserts.isEmpty
        ? const <Compaction>[]
        : await Compaction.db.insert(db, inserts, transaction: transaction);
    final moved = updates.isEmpty
        ? const <Compaction>[]
        : await Compaction.db.update(db, updates, transaction: transaction);
    final gone = deletes.isEmpty
        ? const <Compaction>[]
        : await Compaction.db.delete(db, deletes, transaction: transaction);
    if (moved.length != updates.length || gone.length != deletes.length) {
      throw StateError('a compaction it moved is in the database no more');
    }
    var next = 0;
    return [
      for (final each in writes)
        CompactionWrites._(
          each.chatId,
          inserted.sublist(next, next += each.inserts.length),
          each.updates,
          each.deletes,
        ),
    ];
  }

  /// Keeps [written] in memory, once its transaction committed.
  void kept(CompactionWrites written) {
    final rows = _byChat[written.chatId] ??= [];
    final gone = {for (final row in written.deletes) row.id};
    rows.removeWhere((row) => gone.contains(row.id));
    for (final row in written.updates) {
      final at = rows.indexWhere((each) => each.id == row.id);
      if (at >= 0) rows[at] = row;
    }
    rows.addAll(written.inserts);
  }

  /// Forgets chat [chatId]'s rows, as it goes: its rows go with it.
  void forget(int chatId) => _byChat.remove(chatId);

  /// Whether the idle rule had its turn in chat [chatId]'s idle stretch
  /// since [from]: a compaction it asked first went in at or after it,
  /// before a restart too. To the millisecond, as the database keeps a
  /// row's time.
  bool idleSince(int chatId, DateTime from) =>
      (_byChat[chatId] ?? const <Compaction>[]).any(
        (row) =>
            row.cause == CompactionCause.idle &&
            row.at.millisecondsSinceEpoch >= from.millisecondsSinceEpoch,
      );

  /// The compaction that chat [chatId]'s compaction line at [at] is the
  /// line of: the latest typed at or before it, within [recordFor], still
  /// open at it; null when none is. One its record ended before the line
  /// was written isn't its: the line is the agent's own, at its window.
  Compaction? lineAt(int chatId, DateTime at) {
    Compaction? latest;
    for (final row in _byChat[chatId] ?? const <Compaction>[]) {
      if (row.at.isAfter(at)) continue;
      if (latest == null || row.at.isAfter(latest.at)) latest = row;
    }
    if (latest == null || at.difference(latest.at) > recordFor) return null;
    if (latest.endedAt case final ended? when ended.isBefore(at)) return null;
    return latest;
  }

  /// Chat [chatId]'s lines of the compactions not seen within their limit
  /// (compaction-path/p2 A), the server's own: its transcript shows none.
  List<ChatItem> notSeenLinesOf(int chatId) => [
    for (final row in _byChat[chatId] ?? const <Compaction>[])
      if (row.seen == false) notSeenLine(row),
  ];

  /// [row]'s line, a compaction not seen within its limit: at its end, its
  /// cause's facts, no figures.
  static ChatItem notSeenLine(Compaction row) => ChatItem(
    id: 'compaction:notseen:${row.id}',
    kind: ChatItemKind.compaction,
    text: '',
    truncated: false,
    running: false,
    queued: false,
    at: (row.endedAt ?? row.at).toUtc(),
    compactionCause: row.cause,
    compactionUnit: row.unit,
    compactionFocus: row.focus,
    compactionSeen: false,
  );

  /// The line's cause [it] carries, its first ask's, as the wire says it.
  static CompactionCause causeOf(m.CompactionFor it) => switch (it) {
    m.CompactionFor.you => CompactionCause.you,
    m.CompactionFor.idle => CompactionCause.idle,
    m.CompactionFor.pause => CompactionCause.pause,
    m.CompactionFor.member => CompactionCause.agent,
    m.CompactionFor.unit => CompactionCause.unit,
    m.CompactionFor.pick => CompactionCause.pick,
    m.CompactionFor.role => CompactionCause.role,
    m.CompactionFor.resume => CompactionCause.resume,
  };

  static Compaction _rowOf(
    int chatId,
    m.CompactionRec it,
    DateTime typedAt,
  ) => Compaction(
    chatId: chatId,
    cause: causeOf(it.cause),
    at: typedAt,
    unit: it.unit,
    focus: it.focus.isEmpty ? null : it.focus,
    rec: it.id,
  );

  /// Whether [a] and [b] are one time, to the millisecond, as the database
  /// keeps a row's time.
  static bool _same(DateTime a, DateTime b) =>
      a.millisecondsSinceEpoch == b.millisecondsSinceEpoch;
}

/// What a record's store writes of chat [chatId]'s compactions' history
/// ([CompactionLog.writesOf]).
final class CompactionWrites {
  const CompactionWrites._(
    this.chatId,
    this.inserts,
    this.updates,
    this.deletes,
  );

  final int chatId;
  final List<Compaction> inserts;
  final List<Compaction> updates;
  final List<Compaction> deletes;

  /// The rows it ends as not seen: each shows its line.
  Iterable<Compaction> get notSeen => [
    ...inserts,
    ...updates,
  ].where((row) => row.seen == false);
}
