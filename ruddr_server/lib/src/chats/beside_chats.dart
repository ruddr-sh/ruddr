import 'dart:convert';

import 'package:serverpod/serverpod.dart';

import '../generated/protocol.dart';
import '../raw_columns.dart';

/// What the server keeps beside its chats, written in one statement (S811):
/// the database's one writer is held for one trip to it, however many rows
/// it writes, where a transaction holds it for one more to begin, one to
/// end, and each waits for a turn of the server's loop, busiest when an
/// agent is at work.
abstract final class BesideChats {
  /// Writes those of [rows] whose chat, in [chat], stands: none of one that
  /// went, deleted, whose row stays as its id's alone (S101). The write
  /// itself looks, so no delete comes between. With [inPlaceOf], a column no
  /// two rows share, each goes in place of the one with the same there.
  static Future<void> write<T extends TableRow>(
    Session session,
    List<T> rows, {
    required Column<Object?> chat,
    Column<Object?>? inPlaceOf,
  }) async {
    if (rows.isEmpty) return;
    final table = rows.first.table;
    final columns = [
      for (final column in table.columns)
        if (column != table.id) column,
    ];
    String valueOf(Column<Object?> column) =>
        'r."value" ->> ${columns.indexOf(column)}';
    final names = [for (final column in columns) column.quoted];
    final values = [for (final column in columns) column.held(valueOf(column))];
    // As a query, which is one trip: Serverpod's execute makes another, for
    // how many rows it wrote.
    await session.db.unsafeQuery(
      'INSERT INTO "${table.tableName}" (${names.join(', ')}) '
      'SELECT ${values.join(', ')} '
      'FROM json_each(@rows) r '
      'JOIN "${Chat.t.tableName}" c ON c.${Chat.t.id.quoted} = ${valueOf(chat)} '
      'WHERE c.${Chat.t.deletedAt.quoted} IS NULL '
      'ORDER BY r."key"'
      '${inPlaceOf == null ? '' : ' ON CONFLICT (${inPlaceOf.quoted}) '
                'DO UPDATE SET ${[for (final name in names) '$name = excluded.$name'].join(', ')}'}',
      parameters: QueryParameters.named({
        'rows': jsonEncode([
          for (final row in rows.map(_valuesOf))
            [
              for (final column in columns)
                column.bound(row[column.columnName]),
            ],
        ]),
      }),
    );
  }

  static Map<String, dynamic> _valuesOf(TableRow row) =>
      row.toJsonForDatabase() as Map<String, dynamic>;
}
