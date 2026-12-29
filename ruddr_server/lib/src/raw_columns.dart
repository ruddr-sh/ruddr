import 'package:serverpod/serverpod.dart';
// ignore: implementation_imports
import 'package:serverpod_database/src/adapters/sqlite/value_encoder.dart'
    show SqliteValueEncoder;

/// A table's column in a statement the server writes itself, as Serverpod's
/// own statements name it, bind it and read it (S613).
extension RawColumn on Column<Object?> {
  static SqliteValueEncoder get _encoder =>
      ValueEncoder.instance as SqliteValueEncoder;

  /// Its name, quoted, as SQL names it.
  String get quoted => '"$columnName"';

  /// [value], an expression of SQL that gives what [bound] gave, as its
  /// column holds it: a structured column's as SQLite's binary JSON, any
  /// other's as it is.
  String held(String value) =>
      this is ColumnStructured ? 'jsonb($value)' : value;

  /// [value], as a row's `toJsonForDatabase` gives it, as a statement binds
  /// it: its encoder's parameter.
  Object? bound(Object? value) => _encoder.encodeColumnParameter(this, value);

  /// [value], as the database gives it, as Serverpod reads it into a row: a
  /// date's, a list's.
  Object? read(Object? value) => _encoder.coerceColumnValue(this, value);
}
