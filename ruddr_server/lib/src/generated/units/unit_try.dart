/* AUTOMATICALLY GENERATED CODE DO NOT MODIFY */
/*   To generate run: "serverpod generate"    */

// ignore_for_file: implementation_imports
// ignore_for_file: library_private_types_in_public_api
// ignore_for_file: non_constant_identifier_names
// ignore_for_file: public_member_api_docs
// ignore_for_file: type_literal_in_constant_pattern
// ignore_for_file: use_super_parameters
// ignore_for_file: invalid_use_of_internal_member

// ignore_for_file: no_leading_underscores_for_library_prefixes
import 'dart:async' as _ida;
import 'package:ruddr_server/src/generated/protocol.dart' as _i9eg9cwp;
import 'package:serverpod/serverpod.dart' as _is;

/// A run of a folder's tests on GitHub's machines (S679; team/p33 A), asked
/// for by `ruddr unit try`: the folder's change as one commit, pushed as
/// [branch], whose push starts the project's workflow. Its id is its number,
/// as `try 12`. Its report is fetched and each who asked woken once its run
/// ended, then its branch goes, each kept as it's done, so a restart takes
/// it up where it stood.
abstract class UnitTry
    implements _is.TableRow<int?>, _is.ProtocolSerialization {
  UnitTry._({
    this.id,
    required this.project,
    required this.repository,
    required this.onto,
    required this.folder,
    required this.workflow,
    required this.branch,
    required this.base,
    required this.tree,
    this.commit,
    required this.paths,
    required this.most,
    required this.machines,
    required this.askedAt,
    bool? review,
    this.movedAt,
    this.units,
    this.firstAt,
    this.pushedAt,
    this.run,
    this.url,
    this.endedAt,
    this.branchGoneAt,
    this.wakeId,
  }) : review = review ?? false;

  factory UnitTry({
    int? id,
    required String project,
    required String repository,
    required String onto,
    required String folder,
    required String workflow,
    required String branch,
    required String base,
    required String tree,
    String? commit,
    required List<String> paths,
    required int most,
    required int machines,
    required DateTime askedAt,
    bool? review,
    DateTime? movedAt,
    List<String>? units,
    DateTime? firstAt,
    DateTime? pushedAt,
    String? run,
    String? url,
    DateTime? endedAt,
    DateTime? branchGoneAt,
    int? wakeId,
  }) = _UnitTryImpl;

  factory UnitTry.fromJson(Map<String, dynamic> jsonSerialization) {
    return UnitTry(
      id: jsonSerialization['id'] as int?,
      project: jsonSerialization['project'] as String,
      repository: jsonSerialization['repository'] as String,
      onto: jsonSerialization['onto'] as String,
      folder: jsonSerialization['folder'] as String,
      workflow: jsonSerialization['workflow'] as String,
      branch: jsonSerialization['branch'] as String,
      base: jsonSerialization['base'] as String,
      tree: jsonSerialization['tree'] as String,
      commit: jsonSerialization['commit'] as String?,
      paths: _i9eg9cwp.Protocol().deserialize<List<String>>(
        jsonSerialization['paths'],
      ),
      most: jsonSerialization['most'] as int,
      machines: jsonSerialization['machines'] as int,
      askedAt: _is.DateTimeJsonExtension.fromJson(jsonSerialization['askedAt']),
      review: jsonSerialization['review'] == null
          ? null
          : _is.BoolJsonExtension.fromJson(jsonSerialization['review']),
      movedAt: jsonSerialization['movedAt'] == null
          ? null
          : _is.DateTimeJsonExtension.fromJson(jsonSerialization['movedAt']),
      units: jsonSerialization['units'] == null
          ? null
          : _i9eg9cwp.Protocol().deserialize<List<String>>(
              jsonSerialization['units'],
            ),
      firstAt: jsonSerialization['firstAt'] == null
          ? null
          : _is.DateTimeJsonExtension.fromJson(jsonSerialization['firstAt']),
      pushedAt: jsonSerialization['pushedAt'] == null
          ? null
          : _is.DateTimeJsonExtension.fromJson(jsonSerialization['pushedAt']),
      run: jsonSerialization['run'] as String?,
      url: jsonSerialization['url'] as String?,
      endedAt: jsonSerialization['endedAt'] == null
          ? null
          : _is.DateTimeJsonExtension.fromJson(jsonSerialization['endedAt']),
      branchGoneAt: jsonSerialization['branchGoneAt'] == null
          ? null
          : _is.DateTimeJsonExtension.fromJson(
              jsonSerialization['branchGoneAt'],
            ),
      wakeId: jsonSerialization['wakeId'] as int?,
    );
  }

  static final t = UnitTryTable();

  static const db = UnitTryRepository._();

  @override
  int? id;

  /// Its project's name, whose tries hold its machines between them.
  String project;

  /// The folder git and gh run in for it, its team's, which outlives
  /// [folder].
  String repository;

  /// The branch its team lands on, whose remote [branch] is pushed to.
  String onto;

  /// The top of the folder it was asked from, whose `.ruddr/scratch/tries/`
  /// takes its report.
  String folder;

  /// The workflow its push starts, its file's name.
  String workflow;

  String branch;

  /// The commit [folder] was at, and the tree of its files.
  String base;

  String tree;

  /// The commit pushed: [tree] over [base]. Null while it's made and
  /// checked, before its call answered: a start drops one left so.
  String? commit;

  /// The test files and folders it runs, from the repository's root.
  List<String> paths;

  /// How many of GitHub's machines it may take at the most, as [commit]'s
  /// message says, fewer when it went alone on those there were (S692), and
  /// how many it holds once pushed: [most], then those its run's jobs hold
  /// still.
  int most;

  int machines;

  /// When it was asked for, or when the one whose place in line it took was
  /// (L595).
  DateTime askedAt;

  /// Whether a unit's review asked for it, as its asker held one in hand
  /// (S692): it goes ahead of the members'.
  bool review;

  /// When its team's coordinator moved it to the front of its project's line
  /// (S722): it goes after those a review asked for and before every other,
  /// the first moved first. Null for one never moved.
  DateTime? movedAt;

  /// The units it's for, by their names (S722): the one whose review's
  /// worktree [folder] is, else those its asker built, fixed or reviewed as
  /// it asked. Null for one asked for before they were kept.
  List<String>? units;

  /// When it stood first in its project's line, with too few machines free
  /// for it (S692): 5 minutes on, nothing goes before it. Null till then.
  DateTime? firstAt;

  /// When its push went through; null while it waits for room, or for
  /// GitHub.
  DateTime? pushedAt;

  /// Its run on GitHub, and that run's page, once found.
  String? run;

  String? url;

  /// When its askers' wakes were fired with what it came to, or when nobody
  /// waited for it any more, each having taken it back, by itself or by a
  /// newer one in its place, or gone, and it tells no one (L595, S721):
  /// what's left is its run's stop and its branch's end.
  DateTime? endedAt;

  /// When its branch was gone from GitHub.
  DateTime? branchGoneAt;

  /// The wake of who asked for it first; null once it's gone, with its
  /// chat. Who waits for it is told by their asks, each of which names it
  /// (S721); this one is what a server from before reads.
  int? wakeId;

  @override
  _is.Table<int?> get table => t;

  /// Returns a shallow copy of this [UnitTry]
  /// with some or all fields replaced by the given arguments.
  @_is.useResult
  UnitTry copyWith({
    int? id,
    String? project,
    String? repository,
    String? onto,
    String? folder,
    String? workflow,
    String? branch,
    String? base,
    String? tree,
    String? commit,
    List<String>? paths,
    int? most,
    int? machines,
    DateTime? askedAt,
    bool? review,
    DateTime? movedAt = const _is.$UndefinedDateTime(),
    List<String>? units = const _is.$UndefinedList<String>(),
    DateTime? firstAt = const _is.$UndefinedDateTime(),
    DateTime? pushedAt = const _is.$UndefinedDateTime(),
    String? run,
    String? url,
    DateTime? endedAt = const _is.$UndefinedDateTime(),
    DateTime? branchGoneAt = const _is.$UndefinedDateTime(),
    int? wakeId,
  });
  @override
  Map<String, dynamic> toJson() {
    return {
      '__className__': 'UnitTry',
      if (id != null) 'id': id,
      'project': project,
      'repository': repository,
      'onto': onto,
      'folder': folder,
      'workflow': workflow,
      'branch': branch,
      'base': base,
      'tree': tree,
      if (commit != null) 'commit': commit,
      'paths': paths.toJson(),
      'most': most,
      'machines': machines,
      'askedAt': askedAt.toJson(),
      'review': review,
      if (movedAt != null) 'movedAt': movedAt?.toJson(),
      if (units != null) 'units': units?.toJson(),
      if (firstAt != null) 'firstAt': firstAt?.toJson(),
      if (pushedAt != null) 'pushedAt': pushedAt?.toJson(),
      if (run != null) 'run': run,
      if (url != null) 'url': url,
      if (endedAt != null) 'endedAt': endedAt?.toJson(),
      if (branchGoneAt != null) 'branchGoneAt': branchGoneAt?.toJson(),
      if (wakeId != null) 'wakeId': wakeId,
    };
  }

  @override
  Map<String, dynamic> toJsonForProtocol() {
    return {};
  }

  static UnitTryInclude include() {
    return UnitTryInclude._();
  }

  static UnitTryIncludeList includeList({
    _is.WhereExpressionBuilder<UnitTryTable>? where,
    int? limit,
    int? offset,
    _is.OrderByBuilder<UnitTryTable>? orderBy,
    _is.OrderByListBuilder<UnitTryTable>? orderByList,
    UnitTryInclude? include,
  }) {
    return UnitTryIncludeList._(
      where: where,
      limit: limit,
      offset: offset,
      orderBy: orderBy?.call(UnitTry.t),
      orderByList: orderByList?.call(UnitTry.t),
      include: include,
    );
  }

  @override
  String toString() {
    return _is.SerializationManager.encode(this);
  }
}

class _Undefined {}

class _UnitTryImpl extends UnitTry {
  _UnitTryImpl({
    int? id,
    required String project,
    required String repository,
    required String onto,
    required String folder,
    required String workflow,
    required String branch,
    required String base,
    required String tree,
    String? commit,
    required List<String> paths,
    required int most,
    required int machines,
    required DateTime askedAt,
    bool? review,
    DateTime? movedAt,
    List<String>? units,
    DateTime? firstAt,
    DateTime? pushedAt,
    String? run,
    String? url,
    DateTime? endedAt,
    DateTime? branchGoneAt,
    int? wakeId,
  }) : super._(
         id: id,
         project: project,
         repository: repository,
         onto: onto,
         folder: folder,
         workflow: workflow,
         branch: branch,
         base: base,
         tree: tree,
         commit: commit,
         paths: paths,
         most: most,
         machines: machines,
         askedAt: askedAt,
         review: review,
         movedAt: movedAt,
         units: units,
         firstAt: firstAt,
         pushedAt: pushedAt,
         run: run,
         url: url,
         endedAt: endedAt,
         branchGoneAt: branchGoneAt,
         wakeId: wakeId,
       );

  /// Returns a shallow copy of this [UnitTry]
  /// with some or all fields replaced by the given arguments.
  @_is.useResult
  @override
  UnitTry copyWith({
    Object? id = _Undefined,
    String? project,
    String? repository,
    String? onto,
    String? folder,
    String? workflow,
    String? branch,
    String? base,
    String? tree,
    Object? commit = _Undefined,
    List<String>? paths,
    int? most,
    int? machines,
    DateTime? askedAt,
    bool? review,
    DateTime? movedAt = const _is.$UndefinedDateTime(),
    List<String>? units = const _is.$UndefinedList<String>(),
    DateTime? firstAt = const _is.$UndefinedDateTime(),
    DateTime? pushedAt = const _is.$UndefinedDateTime(),
    Object? run = _Undefined,
    Object? url = _Undefined,
    DateTime? endedAt = const _is.$UndefinedDateTime(),
    DateTime? branchGoneAt = const _is.$UndefinedDateTime(),
    Object? wakeId = _Undefined,
  }) {
    return UnitTry(
      id: id is int? ? id : this.id,
      project: project ?? this.project,
      repository: repository ?? this.repository,
      onto: onto ?? this.onto,
      folder: folder ?? this.folder,
      workflow: workflow ?? this.workflow,
      branch: branch ?? this.branch,
      base: base ?? this.base,
      tree: tree ?? this.tree,
      commit: commit is String? ? commit : this.commit,
      paths: paths ?? this.paths.map((e0) => e0).toList(),
      most: most ?? this.most,
      machines: machines ?? this.machines,
      askedAt: askedAt ?? this.askedAt,
      review: review ?? this.review,
      movedAt: movedAt is _is.UndefinedSentinel ? this.movedAt : movedAt,
      units: units is _is.UndefinedSentinel
          ? this.units?.map((e0) => e0).toList()
          : units,
      firstAt: firstAt is _is.UndefinedSentinel ? this.firstAt : firstAt,
      pushedAt: pushedAt is _is.UndefinedSentinel ? this.pushedAt : pushedAt,
      run: run is String? ? run : this.run,
      url: url is String? ? url : this.url,
      endedAt: endedAt is _is.UndefinedSentinel ? this.endedAt : endedAt,
      branchGoneAt: branchGoneAt is _is.UndefinedSentinel
          ? this.branchGoneAt
          : branchGoneAt,
      wakeId: wakeId is int? ? wakeId : this.wakeId,
    );
  }
}

class UnitTryUpdateTable extends _is.UpdateTable<UnitTryTable> {
  UnitTryUpdateTable(super.table);

  _is.ColumnValue<String, String> project(String value) => _is.ColumnValue(
    table.project,
    value,
  );

  _is.ColumnValue<String, String> repository(String value) => _is.ColumnValue(
    table.repository,
    value,
  );

  _is.ColumnValue<String, String> onto(String value) => _is.ColumnValue(
    table.onto,
    value,
  );

  _is.ColumnValue<String, String> folder(String value) => _is.ColumnValue(
    table.folder,
    value,
  );

  _is.ColumnValue<String, String> workflow(String value) => _is.ColumnValue(
    table.workflow,
    value,
  );

  _is.ColumnValue<String, String> branch(String value) => _is.ColumnValue(
    table.branch,
    value,
  );

  _is.ColumnValue<String, String> base(String value) => _is.ColumnValue(
    table.base,
    value,
  );

  _is.ColumnValue<String, String> tree(String value) => _is.ColumnValue(
    table.tree,
    value,
  );

  _is.ColumnValue<String, String> commit(String? value) => _is.ColumnValue(
    table.commit,
    value,
  );

  _is.ColumnValue<List<String>, List<String>> paths(List<String> value) =>
      _is.ColumnValue(
        table.paths,
        value,
      );

  _is.ColumnValue<int, int> most(int value) => _is.ColumnValue(
    table.most,
    value,
  );

  _is.ColumnValue<int, int> machines(int value) => _is.ColumnValue(
    table.machines,
    value,
  );

  _is.ColumnValue<DateTime, DateTime> askedAt(DateTime value) =>
      _is.ColumnValue(
        table.askedAt,
        value,
      );

  _is.ColumnValue<bool, bool> review(bool value) => _is.ColumnValue(
    table.review,
    value,
  );

  _is.ColumnValue<DateTime, DateTime> movedAt(DateTime? value) =>
      _is.ColumnValue(
        table.movedAt,
        value,
      );

  _is.ColumnValue<List<String>, List<String>> units(List<String>? value) =>
      _is.ColumnValue(
        table.units,
        value,
      );

  _is.ColumnValue<DateTime, DateTime> firstAt(DateTime? value) =>
      _is.ColumnValue(
        table.firstAt,
        value,
      );

  _is.ColumnValue<DateTime, DateTime> pushedAt(DateTime? value) =>
      _is.ColumnValue(
        table.pushedAt,
        value,
      );

  _is.ColumnValue<String, String> run(String? value) => _is.ColumnValue(
    table.run,
    value,
  );

  _is.ColumnValue<String, String> url(String? value) => _is.ColumnValue(
    table.url,
    value,
  );

  _is.ColumnValue<DateTime, DateTime> endedAt(DateTime? value) =>
      _is.ColumnValue(
        table.endedAt,
        value,
      );

  _is.ColumnValue<DateTime, DateTime> branchGoneAt(DateTime? value) =>
      _is.ColumnValue(
        table.branchGoneAt,
        value,
      );

  _is.ColumnValue<int, int> wakeId(int? value) => _is.ColumnValue(
    table.wakeId,
    value,
  );
}

class UnitTryTable extends _is.Table<int?> {
  UnitTryTable({super.tableRelation}) : super(tableName: 'unit_try') {
    updateTable = UnitTryUpdateTable(this);
    project = _is.ColumnString(
      'project',
      this,
    );
    repository = _is.ColumnString(
      'repository',
      this,
    );
    onto = _is.ColumnString(
      'onto',
      this,
    );
    folder = _is.ColumnString(
      'folder',
      this,
    );
    workflow = _is.ColumnString(
      'workflow',
      this,
    );
    branch = _is.ColumnString(
      'branch',
      this,
    );
    base = _is.ColumnString(
      'base',
      this,
    );
    tree = _is.ColumnString(
      'tree',
      this,
    );
    commit = _is.ColumnString(
      'commit',
      this,
    );
    paths = _is.ColumnSerializable<List<String>>(
      'paths',
      this,
    );
    most = _is.ColumnInt(
      'most',
      this,
    );
    machines = _is.ColumnInt(
      'machines',
      this,
    );
    askedAt = _is.ColumnDateTime(
      'askedAt',
      this,
    );
    review = _is.ColumnBool(
      'review',
      this,
      hasDefault: true,
    );
    movedAt = _is.ColumnDateTime(
      'movedAt',
      this,
    );
    units = _is.ColumnSerializable<List<String>>(
      'units',
      this,
    );
    firstAt = _is.ColumnDateTime(
      'firstAt',
      this,
    );
    pushedAt = _is.ColumnDateTime(
      'pushedAt',
      this,
    );
    run = _is.ColumnString(
      'run',
      this,
    );
    url = _is.ColumnString(
      'url',
      this,
    );
    endedAt = _is.ColumnDateTime(
      'endedAt',
      this,
    );
    branchGoneAt = _is.ColumnDateTime(
      'branchGoneAt',
      this,
    );
    wakeId = _is.ColumnInt(
      'wakeId',
      this,
    );
  }

  late final UnitTryUpdateTable updateTable;

  /// Its project's name, whose tries hold its machines between them.
  late final _is.ColumnString project;

  /// The folder git and gh run in for it, its team's, which outlives
  /// [folder].
  late final _is.ColumnString repository;

  /// The branch its team lands on, whose remote [branch] is pushed to.
  late final _is.ColumnString onto;

  /// The top of the folder it was asked from, whose `.ruddr/scratch/tries/`
  /// takes its report.
  late final _is.ColumnString folder;

  /// The workflow its push starts, its file's name.
  late final _is.ColumnString workflow;

  late final _is.ColumnString branch;

  /// The commit [folder] was at, and the tree of its files.
  late final _is.ColumnString base;

  late final _is.ColumnString tree;

  /// The commit pushed: [tree] over [base]. Null while it's made and
  /// checked, before its call answered: a start drops one left so.
  late final _is.ColumnString commit;

  /// The test files and folders it runs, from the repository's root.
  late final _is.ColumnSerializable<List<String>> paths;

  /// How many of GitHub's machines it may take at the most, as [commit]'s
  /// message says, fewer when it went alone on those there were (S692), and
  /// how many it holds once pushed: [most], then those its run's jobs hold
  /// still.
  late final _is.ColumnInt most;

  late final _is.ColumnInt machines;

  /// When it was asked for, or when the one whose place in line it took was
  /// (L595).
  late final _is.ColumnDateTime askedAt;

  /// Whether a unit's review asked for it, as its asker held one in hand
  /// (S692): it goes ahead of the members'.
  late final _is.ColumnBool review;

  /// When its team's coordinator moved it to the front of its project's line
  /// (S722): it goes after those a review asked for and before every other,
  /// the first moved first. Null for one never moved.
  late final _is.ColumnDateTime movedAt;

  /// The units it's for, by their names (S722): the one whose review's
  /// worktree [folder] is, else those its asker built, fixed or reviewed as
  /// it asked. Null for one asked for before they were kept.
  late final _is.ColumnSerializable<List<String>> units;

  /// When it stood first in its project's line, with too few machines free
  /// for it (S692): 5 minutes on, nothing goes before it. Null till then.
  late final _is.ColumnDateTime firstAt;

  /// When its push went through; null while it waits for room, or for
  /// GitHub.
  late final _is.ColumnDateTime pushedAt;

  /// Its run on GitHub, and that run's page, once found.
  late final _is.ColumnString run;

  late final _is.ColumnString url;

  /// When its askers' wakes were fired with what it came to, or when nobody
  /// waited for it any more, each having taken it back, by itself or by a
  /// newer one in its place, or gone, and it tells no one (L595, S721):
  /// what's left is its run's stop and its branch's end.
  late final _is.ColumnDateTime endedAt;

  /// When its branch was gone from GitHub.
  late final _is.ColumnDateTime branchGoneAt;

  /// The wake of who asked for it first; null once it's gone, with its
  /// chat. Who waits for it is told by their asks, each of which names it
  /// (S721); this one is what a server from before reads.
  late final _is.ColumnInt wakeId;

  @override
  List<_is.Column> get columns => [
    id,
    project,
    repository,
    onto,
    folder,
    workflow,
    branch,
    base,
    tree,
    commit,
    paths,
    most,
    machines,
    askedAt,
    review,
    movedAt,
    units,
    firstAt,
    pushedAt,
    run,
    url,
    endedAt,
    branchGoneAt,
    wakeId,
  ];
}

class UnitTryInclude extends _is.IncludeObject {
  UnitTryInclude._();

  @override
  Map<String, _is.Include?> get includes => {};

  @override
  _is.Table<int?> get table => UnitTry.t;
}

class UnitTryIncludeList extends _is.IncludeList {
  UnitTryIncludeList._({
    _is.WhereExpressionBuilder<UnitTryTable>? where,
    super.limit,
    super.offset,
    super.orderBy,
    super.orderByList,
    super.include,
  }) {
    super.where = where?.call(UnitTry.t);
  }

  @override
  Map<String, _is.Include?> get includes => include?.includes ?? {};

  @override
  _is.Table<int?> get table => UnitTry.t;
}

class UnitTryRepository {
  const UnitTryRepository._();

  /// Returns a list of [UnitTry]s matching the given query parameters.
  ///
  /// Use [where] to specify which items to include in the return value.
  /// If none is specified, all items will be returned.
  ///
  /// To specify the order of the items use [orderBy] or [orderByList]
  /// when sorting by multiple columns.
  ///
  /// The maximum number of items can be set by [limit]. If no limit is set,
  /// all items matching the query will be returned.
  ///
  /// [offset] defines how many items to skip, after which [limit] (or all)
  /// items are read from the database.
  ///
  /// ```dart
  /// var persons = await Persons.db.find(
  ///   session,
  ///   where: (t) => t.lastName.equals('Jones'),
  ///   orderBy: (t) => t.firstName,
  ///   limit: 100,
  /// );
  /// ```
  Future<List<UnitTry>> find(
    _is.DatabaseSession session, {
    _is.WhereExpressionBuilder<UnitTryTable>? where,
    int? limit,
    int? offset,
    _is.OrderByBuilder<UnitTryTable>? orderBy,
    _is.OrderByListBuilder<UnitTryTable>? orderByList,
    _is.Transaction? transaction,
    _is.LockMode? lockMode,
    _is.LockBehavior? lockBehavior,
  }) async {
    return session.db.find<UnitTry>(
      where: where?.call(UnitTry.t),
      orderBy: orderBy?.call(UnitTry.t),
      orderByList: orderByList?.call(UnitTry.t),
      limit: limit,
      offset: offset,
      transaction: transaction,
      lockMode: lockMode,
      lockBehavior: lockBehavior,
    );
  }

  /// Emits [UnitTry]s matching the given query parameters every time the
  /// source tables are modified.
  ///
  /// Use [where] to specify which items to include in the return value.
  /// If none is specified, all items will be returned.
  ///
  /// To specify the order of the items use [orderBy] or [orderByList]
  /// when sorting by multiple columns.
  ///
  /// The maximum number of items can be set by [limit]. If no limit is set,
  /// all items matching the query will be returned.
  ///
  /// [offset] defines how many items to skip, after which [limit] (or all)
  /// items are read from the database.
  ///
  /// Use [throttle] to specify the minimum interval between queries. It can
  /// also be set to `null`, in which case the stream will only be throttled
  /// when its subscription is paused.
  ///
  /// Source tables are collected from the queried table, [where], [orderBy],
  /// [orderByList], and the [include] graph. [alsoTriggerOnTables] is added
  /// to that set. Pass [Table] instances such as `UnitTry.t`.
  ///
  /// Raw [Expression] SQL is not inspected. Tables referenced only in raw
  /// SQL must be passed via [alsoTriggerOnTables].
  ///
  /// The stream always reads committed state and never joins an ambient
  /// [Transaction]. Emissions for a write fire after that write commits.
  ///
  /// Currently only supported on SQLite. Calling this method on PostgreSQL
  /// throws an [UnsupportedError].
  ///
  /// ```dart
  /// var subscription = Persons.db.watch(
  ///   session,
  ///   where: (t) => t.lastName.equals('Jones'),
  ///   orderBy: (t) => t.firstName,
  ///   limit: 100,
  /// ).listen((persons) {
  ///   // Handle the latest matching rows.
  /// });
  /// ```
  _ida.Stream<List<UnitTry>> watch(
    _is.DatabaseSession session, {
    _is.WhereExpressionBuilder<UnitTryTable>? where,
    int? limit,
    int? offset,
    _is.OrderByBuilder<UnitTryTable>? orderBy,
    _is.OrderByListBuilder<UnitTryTable>? orderByList,
    Duration? throttle = const Duration(milliseconds: 30),
    Iterable<_is.Table>? alsoTriggerOnTables,
  }) {
    return session.db.watch<UnitTry>(
      where: where?.call(UnitTry.t),
      orderBy: orderBy?.call(UnitTry.t),
      orderByList: orderByList?.call(UnitTry.t),
      limit: limit,
      offset: offset,
      throttle: throttle,
      alsoTriggerOnTables: alsoTriggerOnTables,
    );
  }

  /// Returns the first matching [UnitTry] matching the given query parameters.
  ///
  /// Use [where] to specify which items to include in the return value.
  /// If none is specified, all items will be returned.
  ///
  /// To specify the order use [orderBy] or [orderByList]
  /// when sorting by multiple columns.
  ///
  /// [offset] defines how many items to skip, after which the next one will be picked.
  ///
  /// ```dart
  /// var youngestPerson = await Persons.db.findFirstRow(
  ///   session,
  ///   where: (t) => t.lastName.equals('Jones'),
  ///   orderBy: (t) => t.age,
  /// );
  /// ```
  Future<UnitTry?> findFirstRow(
    _is.DatabaseSession session, {
    _is.WhereExpressionBuilder<UnitTryTable>? where,
    int? offset,
    _is.OrderByBuilder<UnitTryTable>? orderBy,
    _is.OrderByListBuilder<UnitTryTable>? orderByList,
    _is.Transaction? transaction,
    _is.LockMode? lockMode,
    _is.LockBehavior? lockBehavior,
  }) async {
    return session.db.findFirstRow<UnitTry>(
      where: where?.call(UnitTry.t),
      orderBy: orderBy?.call(UnitTry.t),
      orderByList: orderByList?.call(UnitTry.t),
      offset: offset,
      transaction: transaction,
      lockMode: lockMode,
      lockBehavior: lockBehavior,
    );
  }

  /// Finds a single [UnitTry] by its [id] or null if no such row exists.
  Future<UnitTry?> findById(
    _is.DatabaseSession session,
    int id, {
    _is.Transaction? transaction,
    _is.LockMode? lockMode,
    _is.LockBehavior? lockBehavior,
  }) async {
    return session.db.findById<UnitTry>(
      id,
      transaction: transaction,
      lockMode: lockMode,
      lockBehavior: lockBehavior,
    );
  }

  /// Inserts all [UnitTry]s in the list and returns the inserted rows.
  ///
  /// The returned [UnitTry]s will have their `id` fields set.
  ///
  /// This is an atomic operation, meaning that if one of the rows fails to
  /// insert, none of the rows will be inserted.
  ///
  /// If [ignoreConflicts] is set to `true`, rows that conflict with existing
  /// rows are silently skipped, and only the successfully inserted rows are
  /// returned.
  ///
  /// If [noReturn] is set to `true`, the inserted rows are not read back from
  /// the database and an empty list is returned. This avoids the overhead of
  /// transferring and deserializing the rows when the result is not needed.
  Future<List<UnitTry>> insert(
    _is.DatabaseSession session,
    List<UnitTry> rows, {
    _is.Transaction? transaction,
    bool ignoreConflicts = false,
    bool noReturn = false,
  }) async {
    return session.db.insert<UnitTry>(
      rows,
      transaction: transaction,
      ignoreConflicts: ignoreConflicts,
      noReturn: noReturn,
    );
  }

  /// Inserts a single [UnitTry] and returns the inserted row.
  ///
  /// The returned [UnitTry] will have its `id` field set.
  Future<UnitTry> insertRow(
    _is.DatabaseSession session,
    UnitTry row, {
    _is.Transaction? transaction,
  }) async {
    return session.db.insertRow<UnitTry>(
      row,
      transaction: transaction,
    );
  }

  /// Upserts all [UnitTry]s in the list and returns the resulting rows.
  ///
  /// If a row conflicts on the given [conflictColumns], the existing row is
  /// updated with the new values. Otherwise, a new row is inserted.
  ///
  /// If [updateColumns] is provided, only those columns will be updated on
  /// conflict. If null, all non-conflict, non-id columns are updated.
  ///
  /// If [updateWhere] is provided, the update only applies to rows matching the
  /// given expression. Conflicting rows that don't match are skipped and not
  /// returned, so the resulting list may be shorter than [rows].
  ///
  /// The returned [UnitTry]s will have their `id` fields set.
  ///
  /// This is an atomic operation, meaning that if one of the rows fails,
  /// none of the rows will be affected.
  ///
  /// If [noReturn] is set to `true`, the resulting rows are not read back from
  /// the database and an empty list is returned. This avoids the overhead of
  /// transferring and deserializing the rows when the result is not needed.
  Future<List<UnitTry>> upsert(
    _is.DatabaseSession session,
    List<UnitTry> rows, {
    required _is.ColumnSelections<UnitTryTable> conflictColumns,
    _is.ColumnSelections<UnitTryTable>? updateColumns,
    _is.WhereExpressionBuilder<UnitTryTable>? updateWhere,
    _is.Transaction? transaction,
    bool noReturn = false,
  }) async {
    return session.db.upsert<UnitTry>(
      rows,
      conflictColumns: conflictColumns(UnitTry.t),
      updateColumns: updateColumns?.call(UnitTry.t),
      updateWhere: updateWhere?.call(UnitTry.t),
      transaction: transaction,
      noReturn: noReturn,
    );
  }

  /// Upserts a single [UnitTry] and returns the resulting row.
  ///
  /// If the row conflicts on the given [conflictColumns], the existing row is
  /// updated. Otherwise, a new row is inserted.
  ///
  /// If [updateColumns] is provided, only those columns will be updated on
  /// conflict. If null, all non-conflict, non-id columns are updated.
  ///
  /// If [updateWhere] is provided, the update only applies when the existing
  /// row matches the expression. Returns `null` if no row was affected — for
  /// example when [updateWhere] does not match the conflicting row.
  ///
  /// The returned [UnitTry] will have its `id` field set.
  Future<UnitTry?> upsertRow(
    _is.DatabaseSession session,
    UnitTry row, {
    required _is.ColumnSelections<UnitTryTable> conflictColumns,
    _is.ColumnSelections<UnitTryTable>? updateColumns,
    _is.WhereExpressionBuilder<UnitTryTable>? updateWhere,
    _is.Transaction? transaction,
  }) async {
    return session.db.upsertRow<UnitTry>(
      row,
      conflictColumns: conflictColumns(UnitTry.t),
      updateColumns: updateColumns?.call(UnitTry.t),
      updateWhere: updateWhere?.call(UnitTry.t),
      transaction: transaction,
    );
  }

  /// Updates all [UnitTry]s in the list and returns the updated rows. If
  /// [columns] is provided, only those columns will be updated. Defaults to
  /// all columns.
  /// This is an atomic operation, meaning that if one of the rows fails to
  /// update, none of the rows will be updated.
  ///
  /// If [noReturn] is set to `true`, the updated rows are not read back from
  /// the database and an empty list is returned. This avoids the overhead of
  /// transferring and deserializing the rows when the result is not needed.
  Future<List<UnitTry>> update(
    _is.DatabaseSession session,
    List<UnitTry> rows, {
    _is.ColumnSelections<UnitTryTable>? columns,
    _is.Transaction? transaction,
    bool noReturn = false,
  }) async {
    return session.db.update<UnitTry>(
      rows,
      columns: columns?.call(UnitTry.t),
      transaction: transaction,
      noReturn: noReturn,
    );
  }

  /// Updates a single [UnitTry]. The row needs to have its id set.
  /// Optionally, a list of [columns] can be provided to only update those
  /// columns. Defaults to all columns.
  Future<UnitTry> updateRow(
    _is.DatabaseSession session,
    UnitTry row, {
    _is.ColumnSelections<UnitTryTable>? columns,
    _is.Transaction? transaction,
  }) async {
    return session.db.updateRow<UnitTry>(
      row,
      columns: columns?.call(UnitTry.t),
      transaction: transaction,
    );
  }

  /// Updates a single [UnitTry] by its [id] with the specified [columnValues].
  /// Returns the updated row or null if no row with the given id exists.
  Future<UnitTry?> updateById(
    _is.DatabaseSession session,
    int id, {
    required _is.ColumnValueListBuilder<UnitTryUpdateTable> columnValues,
    _is.Transaction? transaction,
  }) async {
    return session.db.updateById<UnitTry>(
      id,
      columnValues: columnValues(UnitTry.t.updateTable),
      transaction: transaction,
    );
  }

  /// Updates all [UnitTry]s matching the [where] expression with the specified [columnValues].
  /// Returns the list of updated rows.
  ///
  /// If [noReturn] is set to `true`, the updated rows are not read back from
  /// the database and an empty list is returned. This avoids the overhead of
  /// transferring and deserializing the rows when the result is not needed.
  Future<List<UnitTry>> updateWhere(
    _is.DatabaseSession session, {
    required _is.ColumnValueListBuilder<UnitTryUpdateTable> columnValues,
    required _is.WhereExpressionBuilder<UnitTryTable> where,
    int? limit,
    int? offset,
    _is.OrderByBuilder<UnitTryTable>? orderBy,
    _is.OrderByListBuilder<UnitTryTable>? orderByList,
    _is.Transaction? transaction,
    bool noReturn = false,
  }) async {
    return session.db.updateWhere<UnitTry>(
      columnValues: columnValues(UnitTry.t.updateTable),
      where: where(UnitTry.t),
      limit: limit,
      offset: offset,
      orderBy: orderBy?.call(UnitTry.t),
      orderByList: orderByList?.call(UnitTry.t),
      transaction: transaction,
      noReturn: noReturn,
    );
  }

  /// Deletes all [UnitTry]s in the list and returns the deleted rows.
  ///
  /// To specify the order of the returned rows use [orderBy] or [orderByList]
  /// when sorting by multiple columns.
  ///
  /// This is an atomic operation, meaning that if one of the rows fail to
  /// be deleted, none of the rows will be deleted.
  ///
  /// If [noReturn] is set to `true`, the deleted rows are not read back from
  /// the database and an empty list is returned. This avoids the overhead of
  /// transferring and deserializing the rows when the result is not needed.
  Future<List<UnitTry>> delete(
    _is.DatabaseSession session,
    List<UnitTry> rows, {
    _is.OrderByBuilder<UnitTryTable>? orderBy,
    _is.OrderByListBuilder<UnitTryTable>? orderByList,
    _is.Transaction? transaction,
    bool noReturn = false,
  }) async {
    return session.db.delete<UnitTry>(
      rows,
      orderBy: orderBy?.call(UnitTry.t),
      orderByList: orderByList?.call(UnitTry.t),
      transaction: transaction,
      noReturn: noReturn,
    );
  }

  /// Deletes a single [UnitTry].
  Future<UnitTry> deleteRow(
    _is.DatabaseSession session,
    UnitTry row, {
    _is.Transaction? transaction,
  }) async {
    return session.db.deleteRow<UnitTry>(
      row,
      transaction: transaction,
    );
  }

  /// Deletes all rows matching the [where] expression.
  ///
  /// To specify the order of the returned rows use [orderBy] or [orderByList]
  /// when sorting by multiple columns.
  ///
  /// If [noReturn] is set to `true`, the deleted rows are not read back from
  /// the database and an empty list is returned. This avoids the overhead of
  /// transferring and deserializing the rows when the result is not needed.
  Future<List<UnitTry>> deleteWhere(
    _is.DatabaseSession session, {
    required _is.WhereExpressionBuilder<UnitTryTable> where,
    _is.OrderByBuilder<UnitTryTable>? orderBy,
    _is.OrderByListBuilder<UnitTryTable>? orderByList,
    _is.Transaction? transaction,
    bool noReturn = false,
  }) async {
    return session.db.deleteWhere<UnitTry>(
      where: where(UnitTry.t),
      orderBy: orderBy?.call(UnitTry.t),
      orderByList: orderByList?.call(UnitTry.t),
      transaction: transaction,
      noReturn: noReturn,
    );
  }

  /// Counts the number of rows matching the [where] expression. If omitted,
  /// will return the count of all rows in the table.
  Future<int> count(
    _is.DatabaseSession session, {
    _is.WhereExpressionBuilder<UnitTryTable>? where,
    int? limit,
    _is.Transaction? transaction,
  }) async {
    return session.db.count<UnitTry>(
      where: where?.call(UnitTry.t),
      limit: limit,
      transaction: transaction,
    );
  }

  /// Acquires row-level locks on [UnitTry] rows matching the [where] expression.
  Future<void> lockRows(
    _is.DatabaseSession session, {
    required _is.WhereExpressionBuilder<UnitTryTable> where,
    required _is.LockMode lockMode,
    required _is.Transaction transaction,
    _is.LockBehavior lockBehavior = _is.LockBehavior.wait,
  }) async {
    return session.db.lockRows<UnitTry>(
      where: where(UnitTry.t),
      lockMode: lockMode,
      lockBehavior: lockBehavior,
      transaction: transaction,
    );
  }
}
