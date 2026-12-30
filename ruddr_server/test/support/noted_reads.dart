import 'package:serverpod/serverpod.dart';

/// Notes each row a server reads from its database, by its table, for the
/// `databaseInterceptor` of a test's server ([under]): what one thing asks
/// for costs the rows it's about, whatever else the tables hold (S859). What
/// a statement the server writes itself gives is counted apart ([given]).
final class NotedReads {
  final _rows = <Type, int>{};
  final _given = <({String query, int rows})>[];

  /// How many rows of [T]'s table were read since [clear].
  int of<T extends TableRow>() => _rows[T] ?? 0;

  /// How many rows the server's own statements on [table] gave since
  /// [clear], whatever columns they name.
  int given(Table<Object?> table) => [
    for (final (:query, :rows) in _given)
      if (query.contains('"${table.tableName}"')) rows,
  ].fold(0, (all, rows) => all + rows);

  /// Forgets those read so far.
  void clear() {
    _rows.clear();
    _given.clear();
  }

  Database under(Database database) => _NotedDatabase(database, this);

  Future<List<T>> _all<T extends TableRow>(Future<List<T>> read) async {
    final rows = await read;
    _rows[T] = of<T>() + rows.length;
    return rows;
  }

  Future<T?> _one<T extends TableRow>(Future<T?> read) async {
    final row = await read;
    if (row != null) _rows[T] = of<T>() + 1;
    return row;
  }
}

/// [_inner], its rows read noted in [_notes].
final class _NotedDatabase implements Database {
  _NotedDatabase(this._inner, this._notes);

  final Database _inner;
  final NotedReads _notes;

  @override
  Future<R> transaction<R>(
    TransactionFunction<R> transactionFunction, {
    TransactionSettings? settings,
  }) => _inner.transaction(transactionFunction, settings: settings);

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
  }) => _inner.count<T>(
    where: where,
    limit: limit,
    useCache: useCache,
    transaction: transaction,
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
  }) => _notes._all(
    _inner.find<T>(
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
  }) => _notes._one(
    _inner.findById<T>(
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
  }) => _notes._one(
    _inner.findFirstRow<T>(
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
  }) => _inner.insert<T>(
    rows,
    transaction: transaction,
    ignoreConflicts: ignoreConflicts,
    noReturn: noReturn,
  );

  @override
  Future<T> insertRow<T extends TableRow>(T row, {Transaction? transaction}) =>
      _inner.insertRow<T>(row, transaction: transaction);

  @override
  Future<List<T>> upsert<T extends TableRow>(
    List<T> rows, {
    required List<Column> conflictColumns,
    List<Column>? updateColumns,
    Expression? updateWhere,
    Transaction? transaction,
    bool noReturn = false,
  }) => _inner.upsert<T>(
    rows,
    conflictColumns: conflictColumns,
    updateColumns: updateColumns,
    updateWhere: updateWhere,
    transaction: transaction,
    noReturn: noReturn,
  );

  @override
  Future<T?> upsertRow<T extends TableRow>(
    T row, {
    required List<Column> conflictColumns,
    List<Column>? updateColumns,
    Expression? updateWhere,
    Transaction? transaction,
  }) => _inner.upsertRow<T>(
    row,
    conflictColumns: conflictColumns,
    updateColumns: updateColumns,
    updateWhere: updateWhere,
    transaction: transaction,
  );

  @override
  Future<List<T>> update<T extends TableRow>(
    List<T> rows, {
    List<Column>? columns,
    Transaction? transaction,
    bool noReturn = false,
  }) => _inner.update<T>(
    rows,
    columns: columns,
    transaction: transaction,
    noReturn: noReturn,
  );

  @override
  Future<T> updateRow<T extends TableRow>(
    T row, {
    List<Column>? columns,
    Transaction? transaction,
  }) => _inner.updateRow<T>(row, columns: columns, transaction: transaction);

  @override
  Future<T?> updateById<T extends TableRow>(
    Object id, {
    required List<ColumnValue> columnValues,
    Transaction? transaction,
  }) => _inner.updateById<T>(
    id,
    columnValues: columnValues,
    transaction: transaction,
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
  }) => _inner.updateWhere<T>(
    columnValues: columnValues,
    where: where,
    limit: limit,
    offset: offset,
    orderBy: orderBy,
    orderByList: orderByList,
    transaction: transaction,
    noReturn: noReturn,
  );

  @override
  Future<List<T>> delete<T extends TableRow>(
    List<T> rows, {
    Column? orderBy,
    List<Column>? orderByList,
    Transaction? transaction,
    bool noReturn = false,
  }) => _inner.delete<T>(
    rows,
    orderBy: orderBy,
    orderByList: orderByList,
    transaction: transaction,
    noReturn: noReturn,
  );

  @override
  Future<T> deleteRow<T extends TableRow>(T row, {Transaction? transaction}) =>
      _inner.deleteRow<T>(row, transaction: transaction);

  @override
  Future<List<T>> deleteWhere<T extends TableRow>({
    required Expression where,
    Column? orderBy,
    List<Column>? orderByList,
    Transaction? transaction,
    bool noReturn = false,
  }) => _inner.deleteWhere<T>(
    where: where,
    orderBy: orderBy,
    orderByList: orderByList,
    transaction: transaction,
    noReturn: noReturn,
  );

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
  }) async {
    final rows = await _inner.unsafeQuery(
      query,
      timeoutInSeconds: timeoutInSeconds,
      transaction: transaction,
      parameters: parameters,
    );
    _notes._given.add((query: query, rows: rows.length));
    return rows;
  }

  @override
  Future<int> unsafeExecute(
    String query, {
    int? timeoutInSeconds,
    Transaction? transaction,
    QueryParameters? parameters,
  }) => _inner.unsafeExecute(
    query,
    timeoutInSeconds: timeoutInSeconds,
    transaction: transaction,
    parameters: parameters,
  );

  @override
  Future<DatabaseResult> unsafeSimpleQuery(
    String query, {
    int? timeoutInSeconds,
    Transaction? transaction,
  }) => _inner.unsafeSimpleQuery(
    query,
    timeoutInSeconds: timeoutInSeconds,
    transaction: transaction,
  );

  @override
  Future<int> unsafeSimpleExecute(
    String query, {
    int? timeoutInSeconds,
    Transaction? transaction,
  }) => _inner.unsafeSimpleExecute(
    query,
    timeoutInSeconds: timeoutInSeconds,
    transaction: transaction,
  );
}
