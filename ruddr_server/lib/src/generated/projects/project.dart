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
import 'package:serverpod/serverpod.dart' as _is;
import '../projects/project_palette.dart' as _icg83g0k;
import '../projects/project_step.dart' as _i9hqswy0;

/// A project (SPEC §6, §19): a folder its chats run in, made by the first
/// chat in a folder outside every project, named after it, or by New
/// project with its name and its colour (S106).
abstract class Project
    implements _is.TableRow<int?>, _is.ProtocolSerialization {
  Project._({
    this.id,
    required this.name,
    required this.folder,
    this.gitDir,
    required this.palette,
    this.color,
    required this.createdAt,
    this.flagsSeenAt,
    this.sourceRepository,
    this.forkRepository,
    this.pickedRepository,
    this.archivedAt,
    this.step,
    this.deletedAt,
    this.knownBy,
    this.approvedAs,
  });

  factory Project({
    int? id,
    required String name,
    required String folder,
    String? gitDir,
    required _icg83g0k.ProjectPalette palette,
    String? color,
    required DateTime createdAt,
    DateTime? flagsSeenAt,
    String? sourceRepository,
    String? forkRepository,
    String? pickedRepository,
    DateTime? archivedAt,
    _i9hqswy0.ProjectStep? step,
    DateTime? deletedAt,
    String? knownBy,
    String? approvedAs,
  }) = _ProjectImpl;

  factory Project.fromJson(Map<String, dynamic> jsonSerialization) {
    return Project(
      id: jsonSerialization['id'] as int?,
      name: jsonSerialization['name'] as String,
      folder: jsonSerialization['folder'] as String,
      gitDir: jsonSerialization['gitDir'] as String?,
      palette: _icg83g0k.ProjectPalette.fromJson(
        (jsonSerialization['palette'] as String),
      ),
      color: jsonSerialization['color'] as String?,
      createdAt: _is.DateTimeJsonExtension.fromJson(
        jsonSerialization['createdAt'],
      ),
      flagsSeenAt: jsonSerialization['flagsSeenAt'] == null
          ? null
          : _is.DateTimeJsonExtension.fromJson(
              jsonSerialization['flagsSeenAt'],
            ),
      sourceRepository: jsonSerialization['sourceRepository'] as String?,
      forkRepository: jsonSerialization['forkRepository'] as String?,
      pickedRepository: jsonSerialization['pickedRepository'] as String?,
      archivedAt: jsonSerialization['archivedAt'] == null
          ? null
          : _is.DateTimeJsonExtension.fromJson(jsonSerialization['archivedAt']),
      step: jsonSerialization['step'] == null
          ? null
          : _i9hqswy0.ProjectStep.fromJson(
              (jsonSerialization['step'] as String),
            ),
      deletedAt: jsonSerialization['deletedAt'] == null
          ? null
          : _is.DateTimeJsonExtension.fromJson(jsonSerialization['deletedAt']),
      knownBy: jsonSerialization['knownBy'] as String?,
      approvedAs: jsonSerialization['approvedAs'] as String?,
    );
  }

  static final t = ProjectTable();

  static const db = ProjectRepository._();

  @override
  int? id;

  String name;

  /// Its folder, absolute: a git repository's main worktree's top, or a
  /// folder in none.
  String folder;

  /// A git repository's common git directory, absolute, by which each of
  /// its worktrees finds it, wherever that directory is kept; null for a
  /// folder in none.
  String? gitDir;

  /// The palette it takes when it has no [color], and the one an app from
  /// before draws it in.
  _icg83g0k.ProjectPalette palette;

  /// The one colour its avatars' shades are made from, `#rrggbb` in lower
  /// case (S106; agents.md, A project of your own); null for none.
  String? color;

  /// When it was made: projects are listed in that order.
  DateTime createdAt;

  /// When you last opened its flags' fold in Notes (S150), which is gone
  /// with the flags (S367): neither read nor written since S898. S908 drops
  /// the column, a version later: the version before starts on this data too.
  DateTime? flagsSeenAt;

  /// Your fork's source and your fork, as `owner/name`, as GitHub last
  /// named them for its folder's remotes (S673; github.md, Which
  /// repository a project reads): the fork's parent, kept so that a
  /// restart or GitHub out of reach changes nothing. Null for none, and
  /// for a project GitHub was never asked about.
  String? sourceRepository;

  String? forkRepository;

  /// The one of the two you picked, as `owner/name` (S673): it's read over
  /// the rule until you pick again or its folder loses that remote. Null
  /// for none.
  String? pickedRepository;

  /// When you archived it (S837); null for one that stands in your list. The
  /// chats it put away keep this same time as theirs, which tells its Reopen
  /// them from those you had archived before.
  DateTime? archivedAt;

  /// What's under way with it, which a start of the server goes on with;
  /// null for nothing.
  _i9hqswy0.ProjectStep? step;

  /// When you deleted it (S837): its row stays as its id's alone, so that no
  /// later project takes the id what named it still holds. Null for one you
  /// have.
  DateTime? deletedAt;

  /// What its repository is known by (S837), taken once, while its folder is
  /// in place: its source on GitHub, as `github.com/owner/name`, or with none
  /// there, its first commit. Only GitHub's own new name for it changes it. Null
  /// for none yet, as for a folder in no repository.
  String? knownBy;

  /// What its folder held as you said yes to it, though it isn't what the
  /// project is known by (S837; ProjectFit.holds): it's the project's there, and
  /// nowhere else. Null for a folder that needed no yes.
  String? approvedAs;

  @override
  _is.Table<int?> get table => t;

  /// Returns a shallow copy of this [Project]
  /// with some or all fields replaced by the given arguments.
  @_is.useResult
  Project copyWith({
    int? id,
    String? name,
    String? folder,
    String? gitDir,
    _icg83g0k.ProjectPalette? palette,
    String? color,
    DateTime? createdAt,
    DateTime? flagsSeenAt = const _is.$UndefinedDateTime(),
    String? sourceRepository,
    String? forkRepository,
    String? pickedRepository,
    DateTime? archivedAt = const _is.$UndefinedDateTime(),
    _i9hqswy0.ProjectStep? step,
    DateTime? deletedAt = const _is.$UndefinedDateTime(),
    String? knownBy,
    String? approvedAs,
  });
  @override
  Map<String, dynamic> toJson() {
    return {
      '__className__': 'Project',
      if (id != null) 'id': id,
      'name': name,
      'folder': folder,
      if (gitDir != null) 'gitDir': gitDir,
      'palette': palette.toJson(),
      if (color != null) 'color': color,
      'createdAt': createdAt.toJson(),
      if (flagsSeenAt != null) 'flagsSeenAt': flagsSeenAt?.toJson(),
      if (sourceRepository != null) 'sourceRepository': sourceRepository,
      if (forkRepository != null) 'forkRepository': forkRepository,
      if (pickedRepository != null) 'pickedRepository': pickedRepository,
      if (archivedAt != null) 'archivedAt': archivedAt?.toJson(),
      if (step != null) 'step': step?.toJson(),
      if (deletedAt != null) 'deletedAt': deletedAt?.toJson(),
      if (knownBy != null) 'knownBy': knownBy,
      if (approvedAs != null) 'approvedAs': approvedAs,
    };
  }

  @override
  Map<String, dynamic> toJsonForProtocol() {
    return {
      '__className__': 'Project',
      if (id != null) 'id': id,
      'name': name,
      'folder': folder,
      if (gitDir != null) 'gitDir': gitDir,
      'palette': palette.toJson(),
      if (color != null) 'color': color,
      'createdAt': createdAt.toJson(),
      if (flagsSeenAt != null) 'flagsSeenAt': flagsSeenAt?.toJson(),
      if (sourceRepository != null) 'sourceRepository': sourceRepository,
      if (forkRepository != null) 'forkRepository': forkRepository,
      if (pickedRepository != null) 'pickedRepository': pickedRepository,
      if (archivedAt != null) 'archivedAt': archivedAt?.toJson(),
    };
  }

  static ProjectInclude include() {
    return ProjectInclude._();
  }

  static ProjectIncludeList includeList({
    _is.WhereExpressionBuilder<ProjectTable>? where,
    int? limit,
    int? offset,
    _is.OrderByBuilder<ProjectTable>? orderBy,
    _is.OrderByListBuilder<ProjectTable>? orderByList,
    ProjectInclude? include,
  }) {
    return ProjectIncludeList._(
      where: where,
      limit: limit,
      offset: offset,
      orderBy: orderBy?.call(Project.t),
      orderByList: orderByList?.call(Project.t),
      include: include,
    );
  }

  @override
  String toString() {
    return _is.SerializationManager.encode(this);
  }
}

class _Undefined {}

class _ProjectImpl extends Project {
  _ProjectImpl({
    int? id,
    required String name,
    required String folder,
    String? gitDir,
    required _icg83g0k.ProjectPalette palette,
    String? color,
    required DateTime createdAt,
    DateTime? flagsSeenAt,
    String? sourceRepository,
    String? forkRepository,
    String? pickedRepository,
    DateTime? archivedAt,
    _i9hqswy0.ProjectStep? step,
    DateTime? deletedAt,
    String? knownBy,
    String? approvedAs,
  }) : super._(
         id: id,
         name: name,
         folder: folder,
         gitDir: gitDir,
         palette: palette,
         color: color,
         createdAt: createdAt,
         flagsSeenAt: flagsSeenAt,
         sourceRepository: sourceRepository,
         forkRepository: forkRepository,
         pickedRepository: pickedRepository,
         archivedAt: archivedAt,
         step: step,
         deletedAt: deletedAt,
         knownBy: knownBy,
         approvedAs: approvedAs,
       );

  /// Returns a shallow copy of this [Project]
  /// with some or all fields replaced by the given arguments.
  @_is.useResult
  @override
  Project copyWith({
    Object? id = _Undefined,
    String? name,
    String? folder,
    Object? gitDir = _Undefined,
    _icg83g0k.ProjectPalette? palette,
    Object? color = _Undefined,
    DateTime? createdAt,
    DateTime? flagsSeenAt = const _is.$UndefinedDateTime(),
    Object? sourceRepository = _Undefined,
    Object? forkRepository = _Undefined,
    Object? pickedRepository = _Undefined,
    DateTime? archivedAt = const _is.$UndefinedDateTime(),
    Object? step = _Undefined,
    DateTime? deletedAt = const _is.$UndefinedDateTime(),
    Object? knownBy = _Undefined,
    Object? approvedAs = _Undefined,
  }) {
    return Project(
      id: id is int? ? id : this.id,
      name: name ?? this.name,
      folder: folder ?? this.folder,
      gitDir: gitDir is String? ? gitDir : this.gitDir,
      palette: palette ?? this.palette,
      color: color is String? ? color : this.color,
      createdAt: createdAt ?? this.createdAt,
      flagsSeenAt: flagsSeenAt is _is.UndefinedSentinel
          ? this.flagsSeenAt
          : flagsSeenAt,
      sourceRepository: sourceRepository is String?
          ? sourceRepository
          : this.sourceRepository,
      forkRepository: forkRepository is String?
          ? forkRepository
          : this.forkRepository,
      pickedRepository: pickedRepository is String?
          ? pickedRepository
          : this.pickedRepository,
      archivedAt: archivedAt is _is.UndefinedSentinel
          ? this.archivedAt
          : archivedAt,
      step: step is _i9hqswy0.ProjectStep? ? step : this.step,
      deletedAt: deletedAt is _is.UndefinedSentinel
          ? this.deletedAt
          : deletedAt,
      knownBy: knownBy is String? ? knownBy : this.knownBy,
      approvedAs: approvedAs is String? ? approvedAs : this.approvedAs,
    );
  }
}

class ProjectUpdateTable extends _is.UpdateTable<ProjectTable> {
  ProjectUpdateTable(super.table);

  _is.ColumnValue<String, String> name(String value) => _is.ColumnValue(
    table.name,
    value,
  );

  _is.ColumnValue<String, String> folder(String value) => _is.ColumnValue(
    table.folder,
    value,
  );

  _is.ColumnValue<String, String> gitDir(String? value) => _is.ColumnValue(
    table.gitDir,
    value,
  );

  _is.ColumnValue<_icg83g0k.ProjectPalette, _icg83g0k.ProjectPalette> palette(
    _icg83g0k.ProjectPalette value,
  ) => _is.ColumnValue(
    table.palette,
    value,
  );

  _is.ColumnValue<String, String> color(String? value) => _is.ColumnValue(
    table.color,
    value,
  );

  _is.ColumnValue<DateTime, DateTime> createdAt(DateTime value) =>
      _is.ColumnValue(
        table.createdAt,
        value,
      );

  _is.ColumnValue<DateTime, DateTime> flagsSeenAt(DateTime? value) =>
      _is.ColumnValue(
        table.flagsSeenAt,
        value,
      );

  _is.ColumnValue<String, String> sourceRepository(String? value) =>
      _is.ColumnValue(
        table.sourceRepository,
        value,
      );

  _is.ColumnValue<String, String> forkRepository(String? value) =>
      _is.ColumnValue(
        table.forkRepository,
        value,
      );

  _is.ColumnValue<String, String> pickedRepository(String? value) =>
      _is.ColumnValue(
        table.pickedRepository,
        value,
      );

  _is.ColumnValue<DateTime, DateTime> archivedAt(DateTime? value) =>
      _is.ColumnValue(
        table.archivedAt,
        value,
      );

  _is.ColumnValue<_i9hqswy0.ProjectStep, _i9hqswy0.ProjectStep> step(
    _i9hqswy0.ProjectStep? value,
  ) => _is.ColumnValue(
    table.step,
    value,
  );

  _is.ColumnValue<DateTime, DateTime> deletedAt(DateTime? value) =>
      _is.ColumnValue(
        table.deletedAt,
        value,
      );

  _is.ColumnValue<String, String> knownBy(String? value) => _is.ColumnValue(
    table.knownBy,
    value,
  );

  _is.ColumnValue<String, String> approvedAs(String? value) => _is.ColumnValue(
    table.approvedAs,
    value,
  );
}

class ProjectTable extends _is.Table<int?> {
  ProjectTable({super.tableRelation}) : super(tableName: 'project') {
    updateTable = ProjectUpdateTable(this);
    name = _is.ColumnString(
      'name',
      this,
    );
    folder = _is.ColumnString(
      'folder',
      this,
    );
    gitDir = _is.ColumnString(
      'gitDir',
      this,
    );
    palette = _is.ColumnEnum(
      'palette',
      this,
      _is.EnumSerialization.byName,
    );
    color = _is.ColumnString(
      'color',
      this,
    );
    createdAt = _is.ColumnDateTime(
      'createdAt',
      this,
    );
    flagsSeenAt = _is.ColumnDateTime(
      'flagsSeenAt',
      this,
    );
    sourceRepository = _is.ColumnString(
      'sourceRepository',
      this,
    );
    forkRepository = _is.ColumnString(
      'forkRepository',
      this,
    );
    pickedRepository = _is.ColumnString(
      'pickedRepository',
      this,
    );
    archivedAt = _is.ColumnDateTime(
      'archivedAt',
      this,
    );
    step = _is.ColumnEnum(
      'step',
      this,
      _is.EnumSerialization.byName,
    );
    deletedAt = _is.ColumnDateTime(
      'deletedAt',
      this,
    );
    knownBy = _is.ColumnString(
      'knownBy',
      this,
    );
    approvedAs = _is.ColumnString(
      'approvedAs',
      this,
    );
  }

  late final ProjectUpdateTable updateTable;

  late final _is.ColumnString name;

  /// Its folder, absolute: a git repository's main worktree's top, or a
  /// folder in none.
  late final _is.ColumnString folder;

  /// A git repository's common git directory, absolute, by which each of
  /// its worktrees finds it, wherever that directory is kept; null for a
  /// folder in none.
  late final _is.ColumnString gitDir;

  /// The palette it takes when it has no [color], and the one an app from
  /// before draws it in.
  late final _is.ColumnEnum<_icg83g0k.ProjectPalette> palette;

  /// The one colour its avatars' shades are made from, `#rrggbb` in lower
  /// case (S106; agents.md, A project of your own); null for none.
  late final _is.ColumnString color;

  /// When it was made: projects are listed in that order.
  late final _is.ColumnDateTime createdAt;

  /// When you last opened its flags' fold in Notes (S150), which is gone
  /// with the flags (S367): neither read nor written since S898. S908 drops
  /// the column, a version later: the version before starts on this data too.
  late final _is.ColumnDateTime flagsSeenAt;

  /// Your fork's source and your fork, as `owner/name`, as GitHub last
  /// named them for its folder's remotes (S673; github.md, Which
  /// repository a project reads): the fork's parent, kept so that a
  /// restart or GitHub out of reach changes nothing. Null for none, and
  /// for a project GitHub was never asked about.
  late final _is.ColumnString sourceRepository;

  late final _is.ColumnString forkRepository;

  /// The one of the two you picked, as `owner/name` (S673): it's read over
  /// the rule until you pick again or its folder loses that remote. Null
  /// for none.
  late final _is.ColumnString pickedRepository;

  /// When you archived it (S837); null for one that stands in your list. The
  /// chats it put away keep this same time as theirs, which tells its Reopen
  /// them from those you had archived before.
  late final _is.ColumnDateTime archivedAt;

  /// What's under way with it, which a start of the server goes on with;
  /// null for nothing.
  late final _is.ColumnEnum<_i9hqswy0.ProjectStep> step;

  /// When you deleted it (S837): its row stays as its id's alone, so that no
  /// later project takes the id what named it still holds. Null for one you
  /// have.
  late final _is.ColumnDateTime deletedAt;

  /// What its repository is known by (S837), taken once, while its folder is
  /// in place: its source on GitHub, as `github.com/owner/name`, or with none
  /// there, its first commit. Only GitHub's own new name for it changes it. Null
  /// for none yet, as for a folder in no repository.
  late final _is.ColumnString knownBy;

  /// What its folder held as you said yes to it, though it isn't what the
  /// project is known by (S837; ProjectFit.holds): it's the project's there, and
  /// nowhere else. Null for a folder that needed no yes.
  late final _is.ColumnString approvedAs;

  @override
  List<_is.Column> get columns => [
    id,
    name,
    folder,
    gitDir,
    palette,
    color,
    createdAt,
    flagsSeenAt,
    sourceRepository,
    forkRepository,
    pickedRepository,
    archivedAt,
    step,
    deletedAt,
    knownBy,
    approvedAs,
  ];
}

class ProjectInclude extends _is.IncludeObject {
  ProjectInclude._();

  @override
  Map<String, _is.Include?> get includes => {};

  @override
  _is.Table<int?> get table => Project.t;
}

class ProjectIncludeList extends _is.IncludeList {
  ProjectIncludeList._({
    _is.WhereExpressionBuilder<ProjectTable>? where,
    super.limit,
    super.offset,
    super.orderBy,
    super.orderByList,
    super.include,
  }) {
    super.where = where?.call(Project.t);
  }

  @override
  Map<String, _is.Include?> get includes => include?.includes ?? {};

  @override
  _is.Table<int?> get table => Project.t;
}

class ProjectRepository {
  const ProjectRepository._();

  /// Returns a list of [Project]s matching the given query parameters.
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
  Future<List<Project>> find(
    _is.DatabaseSession session, {
    _is.WhereExpressionBuilder<ProjectTable>? where,
    int? limit,
    int? offset,
    _is.OrderByBuilder<ProjectTable>? orderBy,
    _is.OrderByListBuilder<ProjectTable>? orderByList,
    _is.Transaction? transaction,
    _is.LockMode? lockMode,
    _is.LockBehavior? lockBehavior,
  }) async {
    return session.db.find<Project>(
      where: where?.call(Project.t),
      orderBy: orderBy?.call(Project.t),
      orderByList: orderByList?.call(Project.t),
      limit: limit,
      offset: offset,
      transaction: transaction,
      lockMode: lockMode,
      lockBehavior: lockBehavior,
    );
  }

  /// Emits [Project]s matching the given query parameters every time the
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
  /// to that set. Pass [Table] instances such as `Project.t`.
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
  _ida.Stream<List<Project>> watch(
    _is.DatabaseSession session, {
    _is.WhereExpressionBuilder<ProjectTable>? where,
    int? limit,
    int? offset,
    _is.OrderByBuilder<ProjectTable>? orderBy,
    _is.OrderByListBuilder<ProjectTable>? orderByList,
    Duration? throttle = const Duration(milliseconds: 30),
    Iterable<_is.Table>? alsoTriggerOnTables,
  }) {
    return session.db.watch<Project>(
      where: where?.call(Project.t),
      orderBy: orderBy?.call(Project.t),
      orderByList: orderByList?.call(Project.t),
      limit: limit,
      offset: offset,
      throttle: throttle,
      alsoTriggerOnTables: alsoTriggerOnTables,
    );
  }

  /// Returns the first matching [Project] matching the given query parameters.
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
  Future<Project?> findFirstRow(
    _is.DatabaseSession session, {
    _is.WhereExpressionBuilder<ProjectTable>? where,
    int? offset,
    _is.OrderByBuilder<ProjectTable>? orderBy,
    _is.OrderByListBuilder<ProjectTable>? orderByList,
    _is.Transaction? transaction,
    _is.LockMode? lockMode,
    _is.LockBehavior? lockBehavior,
  }) async {
    return session.db.findFirstRow<Project>(
      where: where?.call(Project.t),
      orderBy: orderBy?.call(Project.t),
      orderByList: orderByList?.call(Project.t),
      offset: offset,
      transaction: transaction,
      lockMode: lockMode,
      lockBehavior: lockBehavior,
    );
  }

  /// Finds a single [Project] by its [id] or null if no such row exists.
  Future<Project?> findById(
    _is.DatabaseSession session,
    int id, {
    _is.Transaction? transaction,
    _is.LockMode? lockMode,
    _is.LockBehavior? lockBehavior,
  }) async {
    return session.db.findById<Project>(
      id,
      transaction: transaction,
      lockMode: lockMode,
      lockBehavior: lockBehavior,
    );
  }

  /// Inserts all [Project]s in the list and returns the inserted rows.
  ///
  /// The returned [Project]s will have their `id` fields set.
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
  Future<List<Project>> insert(
    _is.DatabaseSession session,
    List<Project> rows, {
    _is.Transaction? transaction,
    bool ignoreConflicts = false,
    bool noReturn = false,
  }) async {
    return session.db.insert<Project>(
      rows,
      transaction: transaction,
      ignoreConflicts: ignoreConflicts,
      noReturn: noReturn,
    );
  }

  /// Inserts a single [Project] and returns the inserted row.
  ///
  /// The returned [Project] will have its `id` field set.
  Future<Project> insertRow(
    _is.DatabaseSession session,
    Project row, {
    _is.Transaction? transaction,
  }) async {
    return session.db.insertRow<Project>(
      row,
      transaction: transaction,
    );
  }

  /// Upserts all [Project]s in the list and returns the resulting rows.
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
  /// The returned [Project]s will have their `id` fields set.
  ///
  /// This is an atomic operation, meaning that if one of the rows fails,
  /// none of the rows will be affected.
  ///
  /// If [noReturn] is set to `true`, the resulting rows are not read back from
  /// the database and an empty list is returned. This avoids the overhead of
  /// transferring and deserializing the rows when the result is not needed.
  Future<List<Project>> upsert(
    _is.DatabaseSession session,
    List<Project> rows, {
    required _is.ColumnSelections<ProjectTable> conflictColumns,
    _is.ColumnSelections<ProjectTable>? updateColumns,
    _is.WhereExpressionBuilder<ProjectTable>? updateWhere,
    _is.Transaction? transaction,
    bool noReturn = false,
  }) async {
    return session.db.upsert<Project>(
      rows,
      conflictColumns: conflictColumns(Project.t),
      updateColumns: updateColumns?.call(Project.t),
      updateWhere: updateWhere?.call(Project.t),
      transaction: transaction,
      noReturn: noReturn,
    );
  }

  /// Upserts a single [Project] and returns the resulting row.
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
  /// The returned [Project] will have its `id` field set.
  Future<Project?> upsertRow(
    _is.DatabaseSession session,
    Project row, {
    required _is.ColumnSelections<ProjectTable> conflictColumns,
    _is.ColumnSelections<ProjectTable>? updateColumns,
    _is.WhereExpressionBuilder<ProjectTable>? updateWhere,
    _is.Transaction? transaction,
  }) async {
    return session.db.upsertRow<Project>(
      row,
      conflictColumns: conflictColumns(Project.t),
      updateColumns: updateColumns?.call(Project.t),
      updateWhere: updateWhere?.call(Project.t),
      transaction: transaction,
    );
  }

  /// Updates all [Project]s in the list and returns the updated rows. If
  /// [columns] is provided, only those columns will be updated. Defaults to
  /// all columns.
  /// This is an atomic operation, meaning that if one of the rows fails to
  /// update, none of the rows will be updated.
  ///
  /// If [noReturn] is set to `true`, the updated rows are not read back from
  /// the database and an empty list is returned. This avoids the overhead of
  /// transferring and deserializing the rows when the result is not needed.
  Future<List<Project>> update(
    _is.DatabaseSession session,
    List<Project> rows, {
    _is.ColumnSelections<ProjectTable>? columns,
    _is.Transaction? transaction,
    bool noReturn = false,
  }) async {
    return session.db.update<Project>(
      rows,
      columns: columns?.call(Project.t),
      transaction: transaction,
      noReturn: noReturn,
    );
  }

  /// Updates a single [Project]. The row needs to have its id set.
  /// Optionally, a list of [columns] can be provided to only update those
  /// columns. Defaults to all columns.
  Future<Project> updateRow(
    _is.DatabaseSession session,
    Project row, {
    _is.ColumnSelections<ProjectTable>? columns,
    _is.Transaction? transaction,
  }) async {
    return session.db.updateRow<Project>(
      row,
      columns: columns?.call(Project.t),
      transaction: transaction,
    );
  }

  /// Updates a single [Project] by its [id] with the specified [columnValues].
  /// Returns the updated row or null if no row with the given id exists.
  Future<Project?> updateById(
    _is.DatabaseSession session,
    int id, {
    required _is.ColumnValueListBuilder<ProjectUpdateTable> columnValues,
    _is.Transaction? transaction,
  }) async {
    return session.db.updateById<Project>(
      id,
      columnValues: columnValues(Project.t.updateTable),
      transaction: transaction,
    );
  }

  /// Updates all [Project]s matching the [where] expression with the specified [columnValues].
  /// Returns the list of updated rows.
  ///
  /// If [noReturn] is set to `true`, the updated rows are not read back from
  /// the database and an empty list is returned. This avoids the overhead of
  /// transferring and deserializing the rows when the result is not needed.
  Future<List<Project>> updateWhere(
    _is.DatabaseSession session, {
    required _is.ColumnValueListBuilder<ProjectUpdateTable> columnValues,
    required _is.WhereExpressionBuilder<ProjectTable> where,
    int? limit,
    int? offset,
    _is.OrderByBuilder<ProjectTable>? orderBy,
    _is.OrderByListBuilder<ProjectTable>? orderByList,
    _is.Transaction? transaction,
    bool noReturn = false,
  }) async {
    return session.db.updateWhere<Project>(
      columnValues: columnValues(Project.t.updateTable),
      where: where(Project.t),
      limit: limit,
      offset: offset,
      orderBy: orderBy?.call(Project.t),
      orderByList: orderByList?.call(Project.t),
      transaction: transaction,
      noReturn: noReturn,
    );
  }

  /// Deletes all [Project]s in the list and returns the deleted rows.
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
  Future<List<Project>> delete(
    _is.DatabaseSession session,
    List<Project> rows, {
    _is.OrderByBuilder<ProjectTable>? orderBy,
    _is.OrderByListBuilder<ProjectTable>? orderByList,
    _is.Transaction? transaction,
    bool noReturn = false,
  }) async {
    return session.db.delete<Project>(
      rows,
      orderBy: orderBy?.call(Project.t),
      orderByList: orderByList?.call(Project.t),
      transaction: transaction,
      noReturn: noReturn,
    );
  }

  /// Deletes a single [Project].
  Future<Project> deleteRow(
    _is.DatabaseSession session,
    Project row, {
    _is.Transaction? transaction,
  }) async {
    return session.db.deleteRow<Project>(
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
  Future<List<Project>> deleteWhere(
    _is.DatabaseSession session, {
    required _is.WhereExpressionBuilder<ProjectTable> where,
    _is.OrderByBuilder<ProjectTable>? orderBy,
    _is.OrderByListBuilder<ProjectTable>? orderByList,
    _is.Transaction? transaction,
    bool noReturn = false,
  }) async {
    return session.db.deleteWhere<Project>(
      where: where(Project.t),
      orderBy: orderBy?.call(Project.t),
      orderByList: orderByList?.call(Project.t),
      transaction: transaction,
      noReturn: noReturn,
    );
  }

  /// Counts the number of rows matching the [where] expression. If omitted,
  /// will return the count of all rows in the table.
  Future<int> count(
    _is.DatabaseSession session, {
    _is.WhereExpressionBuilder<ProjectTable>? where,
    int? limit,
    _is.Transaction? transaction,
  }) async {
    return session.db.count<Project>(
      where: where?.call(Project.t),
      limit: limit,
      transaction: transaction,
    );
  }

  /// Acquires row-level locks on [Project] rows matching the [where] expression.
  Future<void> lockRows(
    _is.DatabaseSession session, {
    required _is.WhereExpressionBuilder<ProjectTable> where,
    required _is.LockMode lockMode,
    required _is.Transaction transaction,
    _is.LockBehavior lockBehavior = _is.LockBehavior.wait,
  }) async {
    return session.db.lockRows<Project>(
      where: where(Project.t),
      lockMode: lockMode,
      lockBehavior: lockBehavior,
      transaction: transaction,
    );
  }
}
