import 'package:serverpod/serverpod.dart';

import 'generated/protocol.dart';
import 'raw_columns.dart';

/// Gives rows their numbers, each once (S978). SQLite numbers a row one past
/// the greatest there is, so one that follows a deleted row takes its number,
/// and what's still on its way for the first, as a write, a file's delete or a
/// line its agent has yet to take, reaches the second.
///
/// A table is one of [_tables] when something knows its rows by their numbers
/// past their own end: another table with no foreign key, a file, a chat's
/// record, an app, or a write under way. Its rows are inserted by [insert] and
/// [insertRow] alone.
///
/// The last number given is kept in the database ([RowNumber]), so it holds
/// over a restart, goes with a backup, and needs no look at what's deleted. A
/// table's next is past its greatest too: rows it hasn't counted, as those of
/// before S978, or those the version before wrote after an update went back,
/// are never written over. A number taken for a row that wasn't written is
/// left out.
///
/// Those rows, and what names them, are all that tells such a number was given:
/// the server counts them as it starts, before anything deletes one ([hold]).
///
/// The tables can't say it themselves: Serverpod writes SQLite's with no
/// `AUTOINCREMENT`, and one put in a migration by hand goes with the next that
/// makes its table again.
abstract final class NumberedRows {
  /// The tables whose rows are numbered here, each with the columns that name
  /// its rows with no foreign key: they still name one that went before its
  /// table's numbers were counted.
  static final _tables = <Table<int?>, List<ColumnInt>>{
    Call.t: const [],
    Chat.t: const [],
    ChatFresh.t: const [],
    ChatThread.t: const [],
    // A project deleted before S978 left its decisions' calls.
    Decision.t: [Call.t.decisionId],
    HeldMessage.t: const [],
    IssueChat.t: const [],
    UnitLine.t: const [],
  };

  /// Those tables' names.
  static final names = {for (final table in _tables.keys) table.tableName};

  /// Counts every number the database shows given: the server's first, as it
  /// starts, before any service of its deletes a row, or a row that names one. A
  /// row the version before wrote, or a backup put back, is counted so while
  /// it's there to see.
  static Future<void> hold(DatabaseSession session) async {
    for (final table in _tables.keys) {
      await _take(session, table, count: 0, past: 0, transaction: null);
    }
  }

  /// Inserts [rows], in their order, each [numbered] with its own, past [past]:
  /// the greatest that something outside the database names.
  static Future<List<T>> insert<T extends TableRow<int?>>(
    DatabaseSession session,
    List<T> rows, {
    required T Function(T row, int id) numbered,
    int past = 0,
    Transaction? transaction,
  }) async {
    if (rows.isEmpty) return const [];
    final last = await _take(
      session,
      rows.first.table,
      count: rows.length,
      past: past,
      transaction: transaction,
    );
    final first = last - rows.length + 1;
    return session.db.insert<T>([
      for (final (index, row) in rows.indexed) numbered(row, first + index),
    ], transaction: transaction);
  }

  /// Inserts [row], as [insert] does.
  static Future<T> insertRow<T extends TableRow<int?>>(
    DatabaseSession session,
    T row, {
    required T Function(T row, int id) numbered,
    int past = 0,
    Transaction? transaction,
  }) async {
    final id = await _take(
      session,
      row.table,
      count: 1,
      past: past,
      transaction: transaction,
    );
    return session.db.insertRow<T>(
      numbered(row, id),
      transaction: transaction,
    );
  }

  /// Takes the next [count] numbers of [table], and returns the last of them,
  /// or with none, the last given: in one statement, so no other's come between
  /// the look and the count.
  static Future<int> _take(
    DatabaseSession session,
    Table<int?> table, {
    required int count,
    required int past,
    required Transaction? transaction,
  }) async {
    final name = table.tableName;
    final namedBy = _tables[table];
    assert(namedBy != null, 'NumberedRows has no $name');
    final last = RowNumber.t.last.quoted;
    final greatest = [
      for (final column in [table.id, ...?namedBy])
        'coalesce((SELECT max(${column.quoted}) '
            'FROM "${column.table.tableName}"), 0)',
      '@past',
    ];
    final taken = await session.db.unsafeQuery(
      'INSERT INTO "${RowNumber.t.tableName}" '
      '(${RowNumber.t.name.quoted}, $last) '
      'VALUES (@name, max(${greatest.join(', ')}) + @count) '
      'ON CONFLICT (${RowNumber.t.name.quoted}) '
      'DO UPDATE SET $last = max($last + @count, excluded.$last) '
      'RETURNING $last',
      transaction: transaction,
      parameters: QueryParameters.named({
        'name': name,
        'past': past,
        'count': count,
      }),
    );
    return taken.single.single as int;
  }
}
