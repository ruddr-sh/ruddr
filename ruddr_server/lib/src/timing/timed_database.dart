import 'dart:async';

import 'package:serverpod/serverpod.dart';

import 'call_timing.dart';

/// The turns on the database's one writer (S629): SQLite takes one write at
/// a time, and its pool hands the writer on in the order it was asked for,
/// so a write waits until the one before it ends. One for the server: every
/// session's [TimedDatabase] shares it.
final class WriterTurns {
  /// The last write asked for, until it ends.
  Future<void>? _last;

  /// Runs [write], the next to ask for the writer, and tells [timing], when
  /// given, its wait and its own time apart: it has the writer once it calls
  /// what it's given, as a transaction does as it begins, or, for one
  /// statement, which can't tell, once the write before it ended.
  Future<T> run<T>(
    CallTiming? timing,
    Future<T> Function(void Function() has) write,
  ) async {
    final watch = Stopwatch()..start();
    var waited = Duration.zero;
    var told = false;
    final done = Completer<void>();
    final before = _last;
    final turn = _last = done.future;
    if (before != null) {
      unawaited(
        before.then((_) {
          if (!told) waited = watch.elapsed;
        }),
      );
    }
    try {
      return await write(() {
        told = true;
        waited = watch.elapsed;
      });
    } finally {
      done.complete();
      if (identical(_last, turn)) _last = null;
      timing
        ?..count(CallPart.writer, waited)
        ..count(CallPart.database, watch.elapsed - waited);
    }
  }
}

/// A session's database whose statements tell the call that makes them
/// their time (S629; [CallTiming]): each read's as [CallPart.database], and
/// each write's apart, its wait for the one writer as [CallPart.writer] and
/// its own from there ([WriterTurns]). What it's asked goes to [_inner] as
/// it is, so it changes no statement and no order.
///
/// A statement of a transaction, or one Serverpod makes for another, is
/// that one's, never counted twice.
final class TimedDatabase implements Database {
  TimedDatabase(this._inner, this._turns);

  final Database _inner;
  final WriterTurns _turns;

  static const _key = #ruddr.statement;

  /// Whether what runs now is part of a statement, or a transaction, under
  /// way, which counts it.
  static bool get _within =>
      (Zone.current[_key] as _Statement?)?.underWay ?? false;

  static Future<T> _as<T>(Future<T> Function() statement) async {
    final whole = _Statement();
    try {
      return await runZoned(statement, zoneValues: {_key: whole});
    } finally {
      whole.underWay = false;
    }
  }

  Future<T> _read<T>(Transaction? transaction, Future<T> Function() read) {
    if (transaction != null || _within || CallTiming.current == null) {
      return read();
    }
    return CallTiming.timed(CallPart.database, () => _as(read));
  }

  Future<T> _write<T>(Transaction? transaction, Future<T> Function() write) {
    if (transaction != null || _within) return write();
    return _turns.run(CallTiming.current, (_) => _as(write));
  }

  /// [query], a raw one: a read when it only selects.
  Future<T> _raw<T>(
    String query,
    Transaction? transaction,
    Future<T> Function() run,
  ) => _selects.hasMatch(query)
      ? _read(transaction, run)
      : _write(transaction, run);

  static final _selects = RegExp(r'^\s*select\b', caseSensitive: false);

  @override
  Future<R> transaction<R>(
    TransactionFunction<R> transactionFunction, {
    TransactionSettings? settings,
  }) {
    if (_within) {
      return _inner.transaction(transactionFunction, settings: settings);
    }
    return _turns.run(
      CallTiming.current,
      (has) => _as(
        () => _inner.transaction((transaction) {
          has();
          return transactionFunction(transaction);
        }, settings: settings),
      ),
    );
  }

  @override
  DatabaseAnalyzer get analyzer => _inner.analyzer;

  @override
  DatabaseDialect get dialect => _inner.dialect;

  @override
  DatabaseSerializationManager get serializationManager =>
      _inner.serializationManager;

  @override
  Future<bool> testConnection() => _inner.testConnection();

  @override
  Future<int> count<T extends TableRow>({
    Expression? where,
    int? limit,
    bool useCache = true,
    Transaction? transaction,
  }) => _read(
    transaction,
    () => _inner.count<T>(
      where: where,
      limit: limit,
      useCache: useCache,
      transaction: transaction,
    ),
  );

  @override
  Future<List<T>> find<T extends TableRow>({
    Expression? where,
    int? limit,
    int? offset,
    Column? orderBy,
    List<Column>? orderByList,
    Transaction? transaction,
    Include? include,
    LockMode? lockMode,
    LockBehavior? lockBehavior,
  }) => _read(
    transaction,
    () => _inner.find<T>(
      where: where,
      limit: limit,
      offset: offset,
      orderBy: orderBy,
      orderByList: orderByList,
      transaction: transaction,
      include: include,
      lockMode: lockMode,
      lockBehavior: lockBehavior,
    ),
  );

  @override
  Future<T?> findById<T extends TableRow>(
    Object id, {
    Transaction? transaction,
    Include? include,
    LockMode? lockMode,
    LockBehavior? lockBehavior,
  }) => _read(
    transaction,
    () => _inner.findById<T>(
      id,
      transaction: transaction,
      include: include,
      lockMode: lockMode,
      lockBehavior: lockBehavior,
    ),
  );

  @override
  Future<T?> findFirstRow<T extends TableRow>({
    Expression? where,
    int? offset,
    Column? orderBy,
    List<Column>? orderByList,
    Transaction? transaction,
    Include? include,
    LockMode? lockMode,
    LockBehavior? lockBehavior,
  }) => _read(
    transaction,
    () => _inner.findFirstRow<T>(
      where: where,
      offset: offset,
      orderBy: orderBy,
      orderByList: orderByList,
      transaction: transaction,
      include: include,
      lockMode: lockMode,
      lockBehavior: lockBehavior,
    ),
  );

  @override
  Future<void> lockRows<T extends TableRow>({
    required Expression where,
    required LockMode lockMode,
    LockBehavior lockBehavior = LockBehavior.wait,
    required Transaction transaction,
  }) => _inner.lockRows<T>(
    where: where,
    lockMode: lockMode,
    lockBehavior: lockBehavior,
    transaction: transaction,
  );

  @override
  Future<List<T>> insert<T extends TableRow>(
    List<T> rows, {
    Transaction? transaction,
    bool ignoreConflicts = false,
    bool noReturn = false,
  }) => _write(
    transaction,
    () => _inner.insert<T>(
      rows,
      transaction: transaction,
      ignoreConflicts: ignoreConflicts,
      noReturn: noReturn,
    ),
  );

  @override
  Future<T> insertRow<T extends TableRow>(T row, {Transaction? transaction}) =>
      _write(
        transaction,
        () => _inner.insertRow<T>(row, transaction: transaction),
      );

  @override
  Future<List<T>> upsert<T extends TableRow>(
    List<T> rows, {
    required List<Column> conflictColumns,
    List<Column>? updateColumns,
    Expression? updateWhere,
    Transaction? transaction,
    bool noReturn = false,
  }) => _write(
    transaction,
    () => _inner.upsert<T>(
      rows,
      conflictColumns: conflictColumns,
      updateColumns: updateColumns,
      updateWhere: updateWhere,
      transaction: transaction,
      noReturn: noReturn,
    ),
  );

  @override
  Future<T?> upsertRow<T extends TableRow>(
    T row, {
    required List<Column> conflictColumns,
    List<Column>? updateColumns,
    Expression? updateWhere,
    Transaction? transaction,
  }) => _write(
    transaction,
    () => _inner.upsertRow<T>(
      row,
      conflictColumns: conflictColumns,
      updateColumns: updateColumns,
      updateWhere: updateWhere,
      transaction: transaction,
    ),
  );

  @override
  Future<List<T>> update<T extends TableRow>(
    List<T> rows, {
    List<Column>? columns,
    Transaction? transaction,
    bool noReturn = false,
  }) => _write(
    transaction,
    () => _inner.update<T>(
      rows,
      columns: columns,
      transaction: transaction,
      noReturn: noReturn,
    ),
  );

  @override
  Future<T> updateRow<T extends TableRow>(
    T row, {
    List<Column>? columns,
    Transaction? transaction,
  }) => _write(
    transaction,
    () => _inner.updateRow<T>(row, columns: columns, transaction: transaction),
  );

  @override
  Future<T?> updateById<T extends TableRow>(
    Object id, {
    required List<ColumnValue> columnValues,
    Transaction? transaction,
  }) => _write(
    transaction,
    () => _inner.updateById<T>(
      id,
      columnValues: columnValues,
      transaction: transaction,
    ),
  );

  @override
  Future<List<T>> updateWhere<T extends TableRow>({
    required List<ColumnValue> columnValues,
    required Expression where,
    int? limit,
    int? offset,
    Column? orderBy,
    List<Column>? orderByList,
    Transaction? transaction,
    bool noReturn = false,
  }) => _write(
    transaction,
    () => _inner.updateWhere<T>(
      columnValues: columnValues,
      where: where,
      limit: limit,
      offset: offset,
      orderBy: orderBy,
      orderByList: orderByList,
      transaction: transaction,
      noReturn: noReturn,
    ),
  );

  @override
  Future<List<T>> delete<T extends TableRow>(
    List<T> rows, {
    Column? orderBy,
    List<Column>? orderByList,
    Transaction? transaction,
    bool noReturn = false,
  }) => _write(
    transaction,
    () => _inner.delete<T>(
      rows,
      orderBy: orderBy,
      orderByList: orderByList,
      transaction: transaction,
      noReturn: noReturn,
    ),
  );

  @override
  Future<T> deleteRow<T extends TableRow>(T row, {Transaction? transaction}) =>
      _write(
        transaction,
        () => _inner.deleteRow<T>(row, transaction: transaction),
      );

  @override
  Future<List<T>> deleteWhere<T extends TableRow>({
    required Expression where,
    Column? orderBy,
    List<Column>? orderByList,
    Transaction? transaction,
    bool noReturn = false,
  }) => _write(
    transaction,
    () => _inner.deleteWhere<T>(
      where: where,
      orderBy: orderBy,
      orderByList: orderByList,
      transaction: transaction,
      noReturn: noReturn,
    ),
  );

  /// A watch's reads are the watch's own, never a call's.
  @override
  Stream<List<T>> watch<T extends TableRow>({
    Expression? where,
    int? limit,
    int? offset,
    Column? orderBy,
    List<Column>? orderByList,
    Include? include,
    Duration? throttle = const Duration(milliseconds: 30),
    Iterable<Table>? alsoTriggerOnTables,
  }) => _inner.watch<T>(
    where: where,
    limit: limit,
    offset: offset,
    orderBy: orderBy,
    orderByList: orderByList,
    include: include,
    throttle: throttle,
    alsoTriggerOnTables: alsoTriggerOnTables,
  );

  @override
  Stream<DatabaseResult> unsafeWatch(
    String query, {
    QueryParameters? parameters,
    Duration? throttle = const Duration(milliseconds: 30),
    Iterable<String>? triggerOnTables,
  }) => _inner.unsafeWatch(
    query,
    parameters: parameters,
    throttle: throttle,
    triggerOnTables: triggerOnTables,
  );

  @override
  Future<DatabaseResult> unsafeQuery(
    String query, {
    int? timeoutInSeconds,
    Transaction? transaction,
    QueryParameters? parameters,
  }) => _raw(
    query,
    transaction,
    () => _inner.unsafeQuery(
      query,
      timeoutInSeconds: timeoutInSeconds,
      transaction: transaction,
      parameters: parameters,
    ),
  );

  @override
  Future<int> unsafeExecute(
    String query, {
    int? timeoutInSeconds,
    Transaction? transaction,
    QueryParameters? parameters,
  }) => _raw(
    query,
    transaction,
    () => _inner.unsafeExecute(
      query,
      timeoutInSeconds: timeoutInSeconds,
      transaction: transaction,
      parameters: parameters,
    ),
  );

  @override
  Future<DatabaseResult> unsafeSimpleQuery(
    String query, {
    int? timeoutInSeconds,
    Transaction? transaction,
  }) => _raw(
    query,
    transaction,
    () => _inner.unsafeSimpleQuery(
      query,
      timeoutInSeconds: timeoutInSeconds,
      transaction: transaction,
    ),
  );

  @override
  Future<int> unsafeSimpleExecute(
    String query, {
    int? timeoutInSeconds,
    Transaction? transaction,
  }) => _raw(
    query,
    transaction,
    () => _inner.unsafeSimpleExecute(
      query,
      timeoutInSeconds: timeoutInSeconds,
      transaction: transaction,
    ),
  );
}

/// A statement of a [TimedDatabase]'s, or a transaction, while it's under
/// way: what it does in its zone is its own.
final class _Statement {
  var underWay = true;
}
