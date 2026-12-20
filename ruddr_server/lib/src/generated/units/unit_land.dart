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
import '../units/land_entry.dart' as _iiwuxc51;
import '../units/land_flake.dart' as _i5jfvb1o;
import '../units/land_part.dart' as _i2ra9aj0;
import '../units/land_phase.dart' as _izitdmjb;
import '../units/land_place.dart' as _iwbg9ei3;
import '../units/land_pull_request.dart' as _iaaxl27l;

/// A land of a coordinator's units (S164; S80), from `ruddr unit land` to
/// its end: what it was asked, where it stands, and each of its steps'
/// start and end, the start written before the step runs and the end
/// after, so the server, started again, goes on from where it stood and
/// runs no step again that started, unless it's safe to repeat, or fails
/// the land out loud. What it makes is named by its key, never its id,
/// which the database may give again once its row is deleted: its
/// worktree `.ruddr/land_<key>`, its log, its exit status and its lock
/// beside it, and its after-land script's `.ruddr/after-land-<key>`.
abstract class UnitLand
    implements _is.TableRow<int?>, _is.ProtocolSerialization {
  UnitLand._({
    this.id,
    required this.key,
    required this.coordinatorChatId,
    required this.units,
    required this.patches,
    required this.shas,
    required this.message,
    this.entries,
    required this.checks,
    required this.place,
    required this.phase,
    this.half,
    this.splitOf,
    required this.queuedAt,
    this.turn,
    this.goesNext,
    this.checker,
    this.checksHere,
    this.parts,
    this.rechecks,
    this.checksOver,
    this.checkedOn,
    this.flakes,
    this.againParts,
    this.againProject,
    this.checkingAt,
    this.committingAt,
    this.endedAt,
    this.words,
    this.tip,
    this.worktree,
    this.commitStartedAt,
    this.commit,
    this.moveStartedAt,
    this.movedAt,
    this.syncStartedAt,
    this.syncLock,
    this.syncKept,
    this.syncedAt,
    this.pushStartedAt,
    this.pushedAt,
    this.afterStartedAt,
    this.afterRuns,
    this.afterEndedAt,
    this.steps,
    this.stepStartedAt,
    this.stepsRun,
    this.stepsEndedAt,
    this.pullRequest,
    this.deletedAt,
  });

  factory UnitLand({
    int? id,
    required String key,
    required int coordinatorChatId,
    required List<int> units,
    required List<String> patches,
    required List<String> shas,
    required String message,
    List<_iiwuxc51.LandEntry>? entries,
    required List<String> checks,
    required _iwbg9ei3.LandPlace place,
    required _izitdmjb.LandPhase phase,
    String? half,
    int? splitOf,
    required DateTime queuedAt,
    int? turn,
    bool? goesNext,
    String? checker,
    bool? checksHere,
    List<String>? parts,
    int? rechecks,
    List<String>? checksOver,
    String? checkedOn,
    List<_i5jfvb1o.LandFlake>? flakes,
    List<String>? againParts,
    bool? againProject,
    DateTime? checkingAt,
    DateTime? committingAt,
    DateTime? endedAt,
    String? words,
    String? tip,
    String? worktree,
    DateTime? commitStartedAt,
    String? commit,
    DateTime? moveStartedAt,
    DateTime? movedAt,
    DateTime? syncStartedAt,
    String? syncLock,
    List<String>? syncKept,
    DateTime? syncedAt,
    DateTime? pushStartedAt,
    DateTime? pushedAt,
    DateTime? afterStartedAt,
    int? afterRuns,
    DateTime? afterEndedAt,
    List<_i2ra9aj0.LandPart>? steps,
    DateTime? stepStartedAt,
    int? stepsRun,
    DateTime? stepsEndedAt,
    _iaaxl27l.LandPullRequest? pullRequest,
    DateTime? deletedAt,
  }) = _UnitLandImpl;

  factory UnitLand.fromJson(Map<String, dynamic> jsonSerialization) {
    return UnitLand(
      id: jsonSerialization['id'] as int?,
      key: jsonSerialization['key'] as String,
      coordinatorChatId: jsonSerialization['coordinatorChatId'] as int,
      units: _i9eg9cwp.Protocol().deserialize<List<int>>(
        jsonSerialization['units'],
      ),
      patches: _i9eg9cwp.Protocol().deserialize<List<String>>(
        jsonSerialization['patches'],
      ),
      shas: _i9eg9cwp.Protocol().deserialize<List<String>>(
        jsonSerialization['shas'],
      ),
      message: jsonSerialization['message'] as String,
      entries: jsonSerialization['entries'] == null
          ? null
          : _i9eg9cwp.Protocol().deserialize<List<_iiwuxc51.LandEntry>>(
              jsonSerialization['entries'],
            ),
      checks: _i9eg9cwp.Protocol().deserialize<List<String>>(
        jsonSerialization['checks'],
      ),
      place: _i9eg9cwp.Protocol().deserialize<_iwbg9ei3.LandPlace>(
        jsonSerialization['place'],
      ),
      phase: _izitdmjb.LandPhase.fromJson(
        (jsonSerialization['phase'] as String),
      ),
      half: jsonSerialization['half'] as String?,
      splitOf: jsonSerialization['splitOf'] as int?,
      queuedAt: _is.DateTimeJsonExtension.fromJson(
        jsonSerialization['queuedAt'],
      ),
      turn: jsonSerialization['turn'] as int?,
      goesNext: jsonSerialization['goesNext'] == null
          ? null
          : _is.BoolJsonExtension.fromJson(jsonSerialization['goesNext']),
      checker: jsonSerialization['checker'] as String?,
      checksHere: jsonSerialization['checksHere'] == null
          ? null
          : _is.BoolJsonExtension.fromJson(jsonSerialization['checksHere']),
      parts: jsonSerialization['parts'] == null
          ? null
          : _i9eg9cwp.Protocol().deserialize<List<String>>(
              jsonSerialization['parts'],
            ),
      rechecks: jsonSerialization['rechecks'] as int?,
      checksOver: jsonSerialization['checksOver'] == null
          ? null
          : _i9eg9cwp.Protocol().deserialize<List<String>>(
              jsonSerialization['checksOver'],
            ),
      checkedOn: jsonSerialization['checkedOn'] as String?,
      flakes: jsonSerialization['flakes'] == null
          ? null
          : _i9eg9cwp.Protocol().deserialize<List<_i5jfvb1o.LandFlake>>(
              jsonSerialization['flakes'],
            ),
      againParts: jsonSerialization['againParts'] == null
          ? null
          : _i9eg9cwp.Protocol().deserialize<List<String>>(
              jsonSerialization['againParts'],
            ),
      againProject: jsonSerialization['againProject'] == null
          ? null
          : _is.BoolJsonExtension.fromJson(jsonSerialization['againProject']),
      checkingAt: jsonSerialization['checkingAt'] == null
          ? null
          : _is.DateTimeJsonExtension.fromJson(jsonSerialization['checkingAt']),
      committingAt: jsonSerialization['committingAt'] == null
          ? null
          : _is.DateTimeJsonExtension.fromJson(
              jsonSerialization['committingAt'],
            ),
      endedAt: jsonSerialization['endedAt'] == null
          ? null
          : _is.DateTimeJsonExtension.fromJson(jsonSerialization['endedAt']),
      words: jsonSerialization['words'] as String?,
      tip: jsonSerialization['tip'] as String?,
      worktree: jsonSerialization['worktree'] as String?,
      commitStartedAt: jsonSerialization['commitStartedAt'] == null
          ? null
          : _is.DateTimeJsonExtension.fromJson(
              jsonSerialization['commitStartedAt'],
            ),
      commit: jsonSerialization['commit'] as String?,
      moveStartedAt: jsonSerialization['moveStartedAt'] == null
          ? null
          : _is.DateTimeJsonExtension.fromJson(
              jsonSerialization['moveStartedAt'],
            ),
      movedAt: jsonSerialization['movedAt'] == null
          ? null
          : _is.DateTimeJsonExtension.fromJson(jsonSerialization['movedAt']),
      syncStartedAt: jsonSerialization['syncStartedAt'] == null
          ? null
          : _is.DateTimeJsonExtension.fromJson(
              jsonSerialization['syncStartedAt'],
            ),
      syncLock: jsonSerialization['syncLock'] as String?,
      syncKept: jsonSerialization['syncKept'] == null
          ? null
          : _i9eg9cwp.Protocol().deserialize<List<String>>(
              jsonSerialization['syncKept'],
            ),
      syncedAt: jsonSerialization['syncedAt'] == null
          ? null
          : _is.DateTimeJsonExtension.fromJson(jsonSerialization['syncedAt']),
      pushStartedAt: jsonSerialization['pushStartedAt'] == null
          ? null
          : _is.DateTimeJsonExtension.fromJson(
              jsonSerialization['pushStartedAt'],
            ),
      pushedAt: jsonSerialization['pushedAt'] == null
          ? null
          : _is.DateTimeJsonExtension.fromJson(jsonSerialization['pushedAt']),
      afterStartedAt: jsonSerialization['afterStartedAt'] == null
          ? null
          : _is.DateTimeJsonExtension.fromJson(
              jsonSerialization['afterStartedAt'],
            ),
      afterRuns: jsonSerialization['afterRuns'] as int?,
      afterEndedAt: jsonSerialization['afterEndedAt'] == null
          ? null
          : _is.DateTimeJsonExtension.fromJson(
              jsonSerialization['afterEndedAt'],
            ),
      steps: jsonSerialization['steps'] == null
          ? null
          : _i9eg9cwp.Protocol().deserialize<List<_i2ra9aj0.LandPart>>(
              jsonSerialization['steps'],
            ),
      stepStartedAt: jsonSerialization['stepStartedAt'] == null
          ? null
          : _is.DateTimeJsonExtension.fromJson(
              jsonSerialization['stepStartedAt'],
            ),
      stepsRun: jsonSerialization['stepsRun'] as int?,
      stepsEndedAt: jsonSerialization['stepsEndedAt'] == null
          ? null
          : _is.DateTimeJsonExtension.fromJson(
              jsonSerialization['stepsEndedAt'],
            ),
      pullRequest: jsonSerialization['pullRequest'] == null
          ? null
          : _i9eg9cwp.Protocol().deserialize<_iaaxl27l.LandPullRequest>(
              jsonSerialization['pullRequest'],
            ),
      deletedAt: jsonSerialization['deletedAt'] == null
          ? null
          : _is.DateTimeJsonExtension.fromJson(jsonSerialization['deletedAt']),
    );
  }

  static final t = UnitLandTable();

  static const db = UnitLandRepository._();

  @override
  int? id;

  /// A random token made with the row, which never repeats: what names
  /// all it makes.
  String key;

  /// The coordinator's chat, whose team's units it lands.
  int coordinatorChatId;

  /// Its units' rows' ids, in the order they land.
  List<int> units;

  /// Each entry's patch, as its pass named it, and its sha256 then.
  List<String> patches;

  List<String> shas;

  String message;

  /// What it commits, in the order it lands, each its own commit (S227):
  /// its units, and its coordinator's own commit; null on a land from
  /// before S227, whose units land as one commit, with [message].
  List<_iiwuxc51.LandEntry>? entries;

  /// Its checks, run as one: the project's then its parts' (S227), as its
  /// check starts; before S227, the project's then the land's own, as it
  /// was called.
  List<String> checks;

  _iwbg9ei3.LandPlace place;

  _izitdmjb.LandPhase phase;

  /// Which half of a split check it lands (S227): `0` the first, `1` the
  /// second, `01` the second of the first's, and on; null for a land a
  /// call made.
  String? half;

  /// The land a call made whose check its split halves, its own row's id;
  /// null for that land itself.
  int? splitOf;

  DateTime queuedAt;

  /// Its turn in the queue (S243), lower first among the lands that wait
  /// as it does, gone next or not ([goesNext]): the last as it's called,
  /// and changed as `ruddr unit move` moves it; a split's halves take
  /// their split's. Null on a land from before S243, whose turn is its
  /// split's id, or its own.
  int? turn;

  /// Whether it goes next (S243): a land that touches no part, one called
  /// with `--first`, or one moved first, or after a land that goes next.
  /// Those go before the other lands that wait, after the check under
  /// way, in their turns' order; null on a land from before S243, which
  /// doesn't.
  bool? goesNext;

  /// The checker that took it (S280), as its project's settings name it,
  /// written as its check is made ready: it's that checker's till it
  /// ended, or went back to the queue to check again; null before, or on
  /// a land from before S280.
  String? checker;

  /// Whether a checker here takes its next check (S438): its check on
  /// another machine didn't end there, its host gone mid-check or its
  /// guard there stopping it, for memory or as you came back to it, so it
  /// checks again here, never on another machine, while its pool has a
  /// checker here; null for any checker.
  bool? checksHere;

  /// The parts its patches touch, by their names (S280), as its call found
  /// them, and its check again: which checkers take it, which checks under
  /// way it shares one with, and which commits make it check one again;
  /// null on a land from before S280, read as all its project's.
  List<String>? parts;

  /// How many times it went back to the queue to check again (S280), its
  /// branch moved since its check by a commit that touches one of its
  /// parts, or one they read: it goes before the lands that wait, keeps
  /// its place among the lands that passed, and checks those parts alone;
  /// null for none.
  int? rechecks;

  /// The lands its check applies before its own (S456; SPEC §19,
  /// Checkers, a pool), by their keys, in the order their patches apply:
  /// those under way as a checker took it that share one of its parts,
  /// and those that share one with them, or that they were checked over.
  /// It commits once each of them committed; one that ends without
  /// landing sends it back to the queue's front without it. Null on a
  /// land from before S456, or none checked yet.
  List<String>? checksOver;

  /// The tree its last check applied its own patches on (S456): its tip's,
  /// with the patches of the lands it checked over ([checksOver]). Its
  /// commit counts as a move only what its branch holds now that this
  /// tree doesn't, so their commits never send it back. Null on a land
  /// from before S456, read as its tip.
  String? checkedOn;

  /// The tests its checks ran again in their company that passed then
  /// (S469), each recorded with the check's result, before any commit;
  /// null for none.
  List<_i5jfvb1o.LandFlake>? flakes;

  /// The parts its check again checks, by their names (S469; S456): those
  /// a move under it touches, or that read one it touches, those it
  /// shares with a land it was checked over that left, and those the
  /// tree its last check was on and the one it's checked on next tell
  /// apart. Its check again runs their steps, each part's check and its
  /// tests; null for each part its patches touch, as a land's first
  /// check, and a land from before S469.
  List<String>? againParts;

  /// Whether its check again runs its project's check (S469; S456), as
  /// a move under it of any change does; null for yes.
  bool? againProject;

  DateTime? checkingAt;

  /// When its check passed first, which the commits go in the order of
  /// (S280), kept through a check again.
  DateTime? committingAt;

  /// When it ended, landed or failed, and the words its wake said; none
  /// for one that landed with nothing to say.
  DateTime? endedAt;

  String? words;

  /// The branch's tip it's checked at, and its worktree there, both
  /// written before the worktree is made, so a delete that comes while
  /// it's made finds it.
  String? tip;

  String? worktree;

  /// The commit's start, then its end, the commit itself: its last
  /// entry's, which its branch moves to (S227).
  DateTime? commitStartedAt;

  String? commit;

  DateTime? moveStartedAt;

  DateTime? movedAt;

  /// The sync of the index of the tree that has the branch: its start,
  /// the token in the index's lock once it took it, cleared as it lets
  /// it go unrenamed, the paths whose staged changes it keeps, written
  /// before its rename, its commit point, so that a land whose sync kept
  /// them fails after a restart too, and its end.
  DateTime? syncStartedAt;

  String? syncLock;

  List<String>? syncKept;

  DateTime? syncedAt;

  DateTime? pushStartedAt;

  DateTime? pushedAt;

  /// Its after-land script's run for each of its commits, in order
  /// (S227): the current one's start, how many ended, and the last's end.
  DateTime? afterStartedAt;

  int? afterRuns;

  DateTime? afterEndedAt;

  /// Its parts' after-steps, once it landed (S227), run one at a time,
  /// beside the lands after it: the current one's start, how many ended,
  /// and the last's end.
  List<_i2ra9aj0.LandPart>? steps;

  DateTime? stepStartedAt;

  int? stepsRun;

  DateTime? stepsEndedAt;

  /// Its pull request, for a land by pull request (S425): its commit
  /// checked by CI on GitHub and merged there, in place of a check here
  /// and a commit of its own; null for a land as before.
  _iaaxl27l.LandPullRequest? pullRequest;

  /// When its delete began, its coordinator's chat deleted: then its
  /// worktree and its files go, then its row, so a stop between finishes
  /// it at the next start.
  DateTime? deletedAt;

  @override
  _is.Table<int?> get table => t;

  /// Returns a shallow copy of this [UnitLand]
  /// with some or all fields replaced by the given arguments.
  @_is.useResult
  UnitLand copyWith({
    int? id,
    String? key,
    int? coordinatorChatId,
    List<int>? units,
    List<String>? patches,
    List<String>? shas,
    String? message,
    List<_iiwuxc51.LandEntry>? entries =
        const _is.$UndefinedList<_iiwuxc51.LandEntry>(),
    List<String>? checks,
    _iwbg9ei3.LandPlace? place,
    _izitdmjb.LandPhase? phase,
    String? half,
    int? splitOf,
    DateTime? queuedAt,
    int? turn,
    bool? goesNext,
    String? checker,
    bool? checksHere,
    List<String>? parts = const _is.$UndefinedList<String>(),
    int? rechecks,
    List<String>? checksOver = const _is.$UndefinedList<String>(),
    String? checkedOn,
    List<_i5jfvb1o.LandFlake>? flakes =
        const _is.$UndefinedList<_i5jfvb1o.LandFlake>(),
    List<String>? againParts = const _is.$UndefinedList<String>(),
    bool? againProject,
    DateTime? checkingAt = const _is.$UndefinedDateTime(),
    DateTime? committingAt = const _is.$UndefinedDateTime(),
    DateTime? endedAt = const _is.$UndefinedDateTime(),
    String? words,
    String? tip,
    String? worktree,
    DateTime? commitStartedAt = const _is.$UndefinedDateTime(),
    String? commit,
    DateTime? moveStartedAt = const _is.$UndefinedDateTime(),
    DateTime? movedAt = const _is.$UndefinedDateTime(),
    DateTime? syncStartedAt = const _is.$UndefinedDateTime(),
    String? syncLock,
    List<String>? syncKept = const _is.$UndefinedList<String>(),
    DateTime? syncedAt = const _is.$UndefinedDateTime(),
    DateTime? pushStartedAt = const _is.$UndefinedDateTime(),
    DateTime? pushedAt = const _is.$UndefinedDateTime(),
    DateTime? afterStartedAt = const _is.$UndefinedDateTime(),
    int? afterRuns,
    DateTime? afterEndedAt = const _is.$UndefinedDateTime(),
    List<_i2ra9aj0.LandPart>? steps =
        const _is.$UndefinedList<_i2ra9aj0.LandPart>(),
    DateTime? stepStartedAt = const _is.$UndefinedDateTime(),
    int? stepsRun,
    DateTime? stepsEndedAt = const _is.$UndefinedDateTime(),
    _iaaxl27l.LandPullRequest? pullRequest =
        const _UndefinedUnitLand$pullRequest(),
    DateTime? deletedAt = const _is.$UndefinedDateTime(),
  });
  @override
  Map<String, dynamic> toJson() {
    return {
      '__className__': 'UnitLand',
      if (id != null) 'id': id,
      'key': key,
      'coordinatorChatId': coordinatorChatId,
      'units': units.toJson(),
      'patches': patches.toJson(),
      'shas': shas.toJson(),
      'message': message,
      if (entries != null)
        'entries': entries?.toJson(valueToJson: (v) => v.toJson()),
      'checks': checks.toJson(),
      'place': place.toJson(),
      'phase': phase.toJson(),
      if (half != null) 'half': half,
      if (splitOf != null) 'splitOf': splitOf,
      'queuedAt': queuedAt.toJson(),
      if (turn != null) 'turn': turn,
      if (goesNext != null) 'goesNext': goesNext,
      if (checker != null) 'checker': checker,
      if (checksHere != null) 'checksHere': checksHere,
      if (parts != null) 'parts': parts?.toJson(),
      if (rechecks != null) 'rechecks': rechecks,
      if (checksOver != null) 'checksOver': checksOver?.toJson(),
      if (checkedOn != null) 'checkedOn': checkedOn,
      if (flakes != null)
        'flakes': flakes?.toJson(valueToJson: (v) => v.toJson()),
      if (againParts != null) 'againParts': againParts?.toJson(),
      if (againProject != null) 'againProject': againProject,
      if (checkingAt != null) 'checkingAt': checkingAt?.toJson(),
      if (committingAt != null) 'committingAt': committingAt?.toJson(),
      if (endedAt != null) 'endedAt': endedAt?.toJson(),
      if (words != null) 'words': words,
      if (tip != null) 'tip': tip,
      if (worktree != null) 'worktree': worktree,
      if (commitStartedAt != null) 'commitStartedAt': commitStartedAt?.toJson(),
      if (commit != null) 'commit': commit,
      if (moveStartedAt != null) 'moveStartedAt': moveStartedAt?.toJson(),
      if (movedAt != null) 'movedAt': movedAt?.toJson(),
      if (syncStartedAt != null) 'syncStartedAt': syncStartedAt?.toJson(),
      if (syncLock != null) 'syncLock': syncLock,
      if (syncKept != null) 'syncKept': syncKept?.toJson(),
      if (syncedAt != null) 'syncedAt': syncedAt?.toJson(),
      if (pushStartedAt != null) 'pushStartedAt': pushStartedAt?.toJson(),
      if (pushedAt != null) 'pushedAt': pushedAt?.toJson(),
      if (afterStartedAt != null) 'afterStartedAt': afterStartedAt?.toJson(),
      if (afterRuns != null) 'afterRuns': afterRuns,
      if (afterEndedAt != null) 'afterEndedAt': afterEndedAt?.toJson(),
      if (steps != null) 'steps': steps?.toJson(valueToJson: (v) => v.toJson()),
      if (stepStartedAt != null) 'stepStartedAt': stepStartedAt?.toJson(),
      if (stepsRun != null) 'stepsRun': stepsRun,
      if (stepsEndedAt != null) 'stepsEndedAt': stepsEndedAt?.toJson(),
      if (pullRequest != null) 'pullRequest': pullRequest?.toJson(),
      if (deletedAt != null) 'deletedAt': deletedAt?.toJson(),
    };
  }

  @override
  Map<String, dynamic> toJsonForProtocol() {
    return {};
  }

  static UnitLandInclude include() {
    return UnitLandInclude._();
  }

  static UnitLandIncludeList includeList({
    _is.WhereExpressionBuilder<UnitLandTable>? where,
    int? limit,
    int? offset,
    _is.OrderByBuilder<UnitLandTable>? orderBy,
    _is.OrderByListBuilder<UnitLandTable>? orderByList,
    UnitLandInclude? include,
  }) {
    return UnitLandIncludeList._(
      where: where,
      limit: limit,
      offset: offset,
      orderBy: orderBy?.call(UnitLand.t),
      orderByList: orderByList?.call(UnitLand.t),
      include: include,
    );
  }

  @override
  String toString() {
    return _is.SerializationManager.encode(this);
  }
}

class _Undefined {}

class _UndefinedUnitLand$pullRequest extends _is.UndefinedSentinel
    implements _iaaxl27l.LandPullRequest {
  const _UndefinedUnitLand$pullRequest();
}

class _UnitLandImpl extends UnitLand {
  _UnitLandImpl({
    int? id,
    required String key,
    required int coordinatorChatId,
    required List<int> units,
    required List<String> patches,
    required List<String> shas,
    required String message,
    List<_iiwuxc51.LandEntry>? entries,
    required List<String> checks,
    required _iwbg9ei3.LandPlace place,
    required _izitdmjb.LandPhase phase,
    String? half,
    int? splitOf,
    required DateTime queuedAt,
    int? turn,
    bool? goesNext,
    String? checker,
    bool? checksHere,
    List<String>? parts,
    int? rechecks,
    List<String>? checksOver,
    String? checkedOn,
    List<_i5jfvb1o.LandFlake>? flakes,
    List<String>? againParts,
    bool? againProject,
    DateTime? checkingAt,
    DateTime? committingAt,
    DateTime? endedAt,
    String? words,
    String? tip,
    String? worktree,
    DateTime? commitStartedAt,
    String? commit,
    DateTime? moveStartedAt,
    DateTime? movedAt,
    DateTime? syncStartedAt,
    String? syncLock,
    List<String>? syncKept,
    DateTime? syncedAt,
    DateTime? pushStartedAt,
    DateTime? pushedAt,
    DateTime? afterStartedAt,
    int? afterRuns,
    DateTime? afterEndedAt,
    List<_i2ra9aj0.LandPart>? steps,
    DateTime? stepStartedAt,
    int? stepsRun,
    DateTime? stepsEndedAt,
    _iaaxl27l.LandPullRequest? pullRequest,
    DateTime? deletedAt,
  }) : super._(
         id: id,
         key: key,
         coordinatorChatId: coordinatorChatId,
         units: units,
         patches: patches,
         shas: shas,
         message: message,
         entries: entries,
         checks: checks,
         place: place,
         phase: phase,
         half: half,
         splitOf: splitOf,
         queuedAt: queuedAt,
         turn: turn,
         goesNext: goesNext,
         checker: checker,
         checksHere: checksHere,
         parts: parts,
         rechecks: rechecks,
         checksOver: checksOver,
         checkedOn: checkedOn,
         flakes: flakes,
         againParts: againParts,
         againProject: againProject,
         checkingAt: checkingAt,
         committingAt: committingAt,
         endedAt: endedAt,
         words: words,
         tip: tip,
         worktree: worktree,
         commitStartedAt: commitStartedAt,
         commit: commit,
         moveStartedAt: moveStartedAt,
         movedAt: movedAt,
         syncStartedAt: syncStartedAt,
         syncLock: syncLock,
         syncKept: syncKept,
         syncedAt: syncedAt,
         pushStartedAt: pushStartedAt,
         pushedAt: pushedAt,
         afterStartedAt: afterStartedAt,
         afterRuns: afterRuns,
         afterEndedAt: afterEndedAt,
         steps: steps,
         stepStartedAt: stepStartedAt,
         stepsRun: stepsRun,
         stepsEndedAt: stepsEndedAt,
         pullRequest: pullRequest,
         deletedAt: deletedAt,
       );

  /// Returns a shallow copy of this [UnitLand]
  /// with some or all fields replaced by the given arguments.
  @_is.useResult
  @override
  UnitLand copyWith({
    Object? id = _Undefined,
    String? key,
    int? coordinatorChatId,
    List<int>? units,
    List<String>? patches,
    List<String>? shas,
    String? message,
    List<_iiwuxc51.LandEntry>? entries =
        const _is.$UndefinedList<_iiwuxc51.LandEntry>(),
    List<String>? checks,
    _iwbg9ei3.LandPlace? place,
    _izitdmjb.LandPhase? phase,
    Object? half = _Undefined,
    Object? splitOf = _Undefined,
    DateTime? queuedAt,
    Object? turn = _Undefined,
    Object? goesNext = _Undefined,
    Object? checker = _Undefined,
    Object? checksHere = _Undefined,
    List<String>? parts = const _is.$UndefinedList<String>(),
    Object? rechecks = _Undefined,
    List<String>? checksOver = const _is.$UndefinedList<String>(),
    Object? checkedOn = _Undefined,
    List<_i5jfvb1o.LandFlake>? flakes =
        const _is.$UndefinedList<_i5jfvb1o.LandFlake>(),
    List<String>? againParts = const _is.$UndefinedList<String>(),
    Object? againProject = _Undefined,
    DateTime? checkingAt = const _is.$UndefinedDateTime(),
    DateTime? committingAt = const _is.$UndefinedDateTime(),
    DateTime? endedAt = const _is.$UndefinedDateTime(),
    Object? words = _Undefined,
    Object? tip = _Undefined,
    Object? worktree = _Undefined,
    DateTime? commitStartedAt = const _is.$UndefinedDateTime(),
    Object? commit = _Undefined,
    DateTime? moveStartedAt = const _is.$UndefinedDateTime(),
    DateTime? movedAt = const _is.$UndefinedDateTime(),
    DateTime? syncStartedAt = const _is.$UndefinedDateTime(),
    Object? syncLock = _Undefined,
    List<String>? syncKept = const _is.$UndefinedList<String>(),
    DateTime? syncedAt = const _is.$UndefinedDateTime(),
    DateTime? pushStartedAt = const _is.$UndefinedDateTime(),
    DateTime? pushedAt = const _is.$UndefinedDateTime(),
    DateTime? afterStartedAt = const _is.$UndefinedDateTime(),
    Object? afterRuns = _Undefined,
    DateTime? afterEndedAt = const _is.$UndefinedDateTime(),
    List<_i2ra9aj0.LandPart>? steps =
        const _is.$UndefinedList<_i2ra9aj0.LandPart>(),
    DateTime? stepStartedAt = const _is.$UndefinedDateTime(),
    Object? stepsRun = _Undefined,
    DateTime? stepsEndedAt = const _is.$UndefinedDateTime(),
    _iaaxl27l.LandPullRequest? pullRequest =
        const _UndefinedUnitLand$pullRequest(),
    DateTime? deletedAt = const _is.$UndefinedDateTime(),
  }) {
    return UnitLand(
      id: id is int? ? id : this.id,
      key: key ?? this.key,
      coordinatorChatId: coordinatorChatId ?? this.coordinatorChatId,
      units: units ?? this.units.map((e0) => e0).toList(),
      patches: patches ?? this.patches.map((e0) => e0).toList(),
      shas: shas ?? this.shas.map((e0) => e0).toList(),
      message: message ?? this.message,
      entries: entries is _is.UndefinedSentinel
          ? this.entries?.map((e0) => e0.copyWith()).toList()
          : entries,
      checks: checks ?? this.checks.map((e0) => e0).toList(),
      place: place ?? this.place.copyWith(),
      phase: phase ?? this.phase,
      half: half is String? ? half : this.half,
      splitOf: splitOf is int? ? splitOf : this.splitOf,
      queuedAt: queuedAt ?? this.queuedAt,
      turn: turn is int? ? turn : this.turn,
      goesNext: goesNext is bool? ? goesNext : this.goesNext,
      checker: checker is String? ? checker : this.checker,
      checksHere: checksHere is bool? ? checksHere : this.checksHere,
      parts: parts is _is.UndefinedSentinel
          ? this.parts?.map((e0) => e0).toList()
          : parts,
      rechecks: rechecks is int? ? rechecks : this.rechecks,
      checksOver: checksOver is _is.UndefinedSentinel
          ? this.checksOver?.map((e0) => e0).toList()
          : checksOver,
      checkedOn: checkedOn is String? ? checkedOn : this.checkedOn,
      flakes: flakes is _is.UndefinedSentinel
          ? this.flakes?.map((e0) => e0.copyWith()).toList()
          : flakes,
      againParts: againParts is _is.UndefinedSentinel
          ? this.againParts?.map((e0) => e0).toList()
          : againParts,
      againProject: againProject is bool? ? againProject : this.againProject,
      checkingAt: checkingAt is _is.UndefinedSentinel
          ? this.checkingAt
          : checkingAt,
      committingAt: committingAt is _is.UndefinedSentinel
          ? this.committingAt
          : committingAt,
      endedAt: endedAt is _is.UndefinedSentinel ? this.endedAt : endedAt,
      words: words is String? ? words : this.words,
      tip: tip is String? ? tip : this.tip,
      worktree: worktree is String? ? worktree : this.worktree,
      commitStartedAt: commitStartedAt is _is.UndefinedSentinel
          ? this.commitStartedAt
          : commitStartedAt,
      commit: commit is String? ? commit : this.commit,
      moveStartedAt: moveStartedAt is _is.UndefinedSentinel
          ? this.moveStartedAt
          : moveStartedAt,
      movedAt: movedAt is _is.UndefinedSentinel ? this.movedAt : movedAt,
      syncStartedAt: syncStartedAt is _is.UndefinedSentinel
          ? this.syncStartedAt
          : syncStartedAt,
      syncLock: syncLock is String? ? syncLock : this.syncLock,
      syncKept: syncKept is _is.UndefinedSentinel
          ? this.syncKept?.map((e0) => e0).toList()
          : syncKept,
      syncedAt: syncedAt is _is.UndefinedSentinel ? this.syncedAt : syncedAt,
      pushStartedAt: pushStartedAt is _is.UndefinedSentinel
          ? this.pushStartedAt
          : pushStartedAt,
      pushedAt: pushedAt is _is.UndefinedSentinel ? this.pushedAt : pushedAt,
      afterStartedAt: afterStartedAt is _is.UndefinedSentinel
          ? this.afterStartedAt
          : afterStartedAt,
      afterRuns: afterRuns is int? ? afterRuns : this.afterRuns,
      afterEndedAt: afterEndedAt is _is.UndefinedSentinel
          ? this.afterEndedAt
          : afterEndedAt,
      steps: steps is _is.UndefinedSentinel
          ? this.steps?.map((e0) => e0.copyWith()).toList()
          : steps,
      stepStartedAt: stepStartedAt is _is.UndefinedSentinel
          ? this.stepStartedAt
          : stepStartedAt,
      stepsRun: stepsRun is int? ? stepsRun : this.stepsRun,
      stepsEndedAt: stepsEndedAt is _is.UndefinedSentinel
          ? this.stepsEndedAt
          : stepsEndedAt,
      pullRequest: pullRequest is _is.UndefinedSentinel
          ? this.pullRequest?.copyWith()
          : pullRequest,
      deletedAt: deletedAt is _is.UndefinedSentinel
          ? this.deletedAt
          : deletedAt,
    );
  }
}

class UnitLandUpdateTable extends _is.UpdateTable<UnitLandTable> {
  UnitLandUpdateTable(super.table);

  _is.ColumnValue<String, String> key(String value) => _is.ColumnValue(
    table.key,
    value,
  );

  _is.ColumnValue<int, int> coordinatorChatId(int value) => _is.ColumnValue(
    table.coordinatorChatId,
    value,
  );

  _is.ColumnValue<List<int>, List<int>> units(List<int> value) =>
      _is.ColumnValue(
        table.units,
        value,
      );

  _is.ColumnValue<List<String>, List<String>> patches(List<String> value) =>
      _is.ColumnValue(
        table.patches,
        value,
      );

  _is.ColumnValue<List<String>, List<String>> shas(List<String> value) =>
      _is.ColumnValue(
        table.shas,
        value,
      );

  _is.ColumnValue<String, String> message(String value) => _is.ColumnValue(
    table.message,
    value,
  );

  _is.ColumnValue<List<_iiwuxc51.LandEntry>, List<_iiwuxc51.LandEntry>> entries(
    List<_iiwuxc51.LandEntry>? value,
  ) => _is.ColumnValue(
    table.entries,
    value,
  );

  _is.ColumnValue<List<String>, List<String>> checks(List<String> value) =>
      _is.ColumnValue(
        table.checks,
        value,
      );

  _is.ColumnValue<_iwbg9ei3.LandPlace, _iwbg9ei3.LandPlace> place(
    _iwbg9ei3.LandPlace value,
  ) => _is.ColumnValue(
    table.place,
    value,
  );

  _is.ColumnValue<_izitdmjb.LandPhase, _izitdmjb.LandPhase> phase(
    _izitdmjb.LandPhase value,
  ) => _is.ColumnValue(
    table.phase,
    value,
  );

  _is.ColumnValue<String, String> half(String? value) => _is.ColumnValue(
    table.half,
    value,
  );

  _is.ColumnValue<int, int> splitOf(int? value) => _is.ColumnValue(
    table.splitOf,
    value,
  );

  _is.ColumnValue<DateTime, DateTime> queuedAt(DateTime value) =>
      _is.ColumnValue(
        table.queuedAt,
        value,
      );

  _is.ColumnValue<int, int> turn(int? value) => _is.ColumnValue(
    table.turn,
    value,
  );

  _is.ColumnValue<bool, bool> goesNext(bool? value) => _is.ColumnValue(
    table.goesNext,
    value,
  );

  _is.ColumnValue<String, String> checker(String? value) => _is.ColumnValue(
    table.checker,
    value,
  );

  _is.ColumnValue<bool, bool> checksHere(bool? value) => _is.ColumnValue(
    table.checksHere,
    value,
  );

  _is.ColumnValue<List<String>, List<String>> parts(List<String>? value) =>
      _is.ColumnValue(
        table.parts,
        value,
      );

  _is.ColumnValue<int, int> rechecks(int? value) => _is.ColumnValue(
    table.rechecks,
    value,
  );

  _is.ColumnValue<List<String>, List<String>> checksOver(List<String>? value) =>
      _is.ColumnValue(
        table.checksOver,
        value,
      );

  _is.ColumnValue<String, String> checkedOn(String? value) => _is.ColumnValue(
    table.checkedOn,
    value,
  );

  _is.ColumnValue<List<_i5jfvb1o.LandFlake>, List<_i5jfvb1o.LandFlake>> flakes(
    List<_i5jfvb1o.LandFlake>? value,
  ) => _is.ColumnValue(
    table.flakes,
    value,
  );

  _is.ColumnValue<List<String>, List<String>> againParts(List<String>? value) =>
      _is.ColumnValue(
        table.againParts,
        value,
      );

  _is.ColumnValue<bool, bool> againProject(bool? value) => _is.ColumnValue(
    table.againProject,
    value,
  );

  _is.ColumnValue<DateTime, DateTime> checkingAt(DateTime? value) =>
      _is.ColumnValue(
        table.checkingAt,
        value,
      );

  _is.ColumnValue<DateTime, DateTime> committingAt(DateTime? value) =>
      _is.ColumnValue(
        table.committingAt,
        value,
      );

  _is.ColumnValue<DateTime, DateTime> endedAt(DateTime? value) =>
      _is.ColumnValue(
        table.endedAt,
        value,
      );

  _is.ColumnValue<String, String> words(String? value) => _is.ColumnValue(
    table.words,
    value,
  );

  _is.ColumnValue<String, String> tip(String? value) => _is.ColumnValue(
    table.tip,
    value,
  );

  _is.ColumnValue<String, String> worktree(String? value) => _is.ColumnValue(
    table.worktree,
    value,
  );

  _is.ColumnValue<DateTime, DateTime> commitStartedAt(DateTime? value) =>
      _is.ColumnValue(
        table.commitStartedAt,
        value,
      );

  _is.ColumnValue<String, String> commit(String? value) => _is.ColumnValue(
    table.commit,
    value,
  );

  _is.ColumnValue<DateTime, DateTime> moveStartedAt(DateTime? value) =>
      _is.ColumnValue(
        table.moveStartedAt,
        value,
      );

  _is.ColumnValue<DateTime, DateTime> movedAt(DateTime? value) =>
      _is.ColumnValue(
        table.movedAt,
        value,
      );

  _is.ColumnValue<DateTime, DateTime> syncStartedAt(DateTime? value) =>
      _is.ColumnValue(
        table.syncStartedAt,
        value,
      );

  _is.ColumnValue<String, String> syncLock(String? value) => _is.ColumnValue(
    table.syncLock,
    value,
  );

  _is.ColumnValue<List<String>, List<String>> syncKept(List<String>? value) =>
      _is.ColumnValue(
        table.syncKept,
        value,
      );

  _is.ColumnValue<DateTime, DateTime> syncedAt(DateTime? value) =>
      _is.ColumnValue(
        table.syncedAt,
        value,
      );

  _is.ColumnValue<DateTime, DateTime> pushStartedAt(DateTime? value) =>
      _is.ColumnValue(
        table.pushStartedAt,
        value,
      );

  _is.ColumnValue<DateTime, DateTime> pushedAt(DateTime? value) =>
      _is.ColumnValue(
        table.pushedAt,
        value,
      );

  _is.ColumnValue<DateTime, DateTime> afterStartedAt(DateTime? value) =>
      _is.ColumnValue(
        table.afterStartedAt,
        value,
      );

  _is.ColumnValue<int, int> afterRuns(int? value) => _is.ColumnValue(
    table.afterRuns,
    value,
  );

  _is.ColumnValue<DateTime, DateTime> afterEndedAt(DateTime? value) =>
      _is.ColumnValue(
        table.afterEndedAt,
        value,
      );

  _is.ColumnValue<List<_i2ra9aj0.LandPart>, List<_i2ra9aj0.LandPart>> steps(
    List<_i2ra9aj0.LandPart>? value,
  ) => _is.ColumnValue(
    table.steps,
    value,
  );

  _is.ColumnValue<DateTime, DateTime> stepStartedAt(DateTime? value) =>
      _is.ColumnValue(
        table.stepStartedAt,
        value,
      );

  _is.ColumnValue<int, int> stepsRun(int? value) => _is.ColumnValue(
    table.stepsRun,
    value,
  );

  _is.ColumnValue<DateTime, DateTime> stepsEndedAt(DateTime? value) =>
      _is.ColumnValue(
        table.stepsEndedAt,
        value,
      );

  _is.ColumnValue<_iaaxl27l.LandPullRequest, _iaaxl27l.LandPullRequest>
  pullRequest(_iaaxl27l.LandPullRequest? value) => _is.ColumnValue(
    table.pullRequest,
    value,
  );

  _is.ColumnValue<DateTime, DateTime> deletedAt(DateTime? value) =>
      _is.ColumnValue(
        table.deletedAt,
        value,
      );
}

class UnitLandTable extends _is.Table<int?> {
  UnitLandTable({super.tableRelation}) : super(tableName: 'unit_land') {
    updateTable = UnitLandUpdateTable(this);
    key = _is.ColumnString(
      'key',
      this,
    );
    coordinatorChatId = _is.ColumnInt(
      'coordinatorChatId',
      this,
    );
    units = _is.ColumnSerializable<List<int>>(
      'units',
      this,
    );
    patches = _is.ColumnSerializable<List<String>>(
      'patches',
      this,
    );
    shas = _is.ColumnSerializable<List<String>>(
      'shas',
      this,
    );
    message = _is.ColumnString(
      'message',
      this,
    );
    entries = _is.ColumnSerializable<List<_iiwuxc51.LandEntry>>(
      'entries',
      this,
    );
    checks = _is.ColumnSerializable<List<String>>(
      'checks',
      this,
    );
    place = _is.ColumnSerializable<_iwbg9ei3.LandPlace>(
      'place',
      this,
    );
    phase = _is.ColumnEnum(
      'phase',
      this,
      _is.EnumSerialization.byName,
    );
    half = _is.ColumnString(
      'half',
      this,
    );
    splitOf = _is.ColumnInt(
      'splitOf',
      this,
    );
    queuedAt = _is.ColumnDateTime(
      'queuedAt',
      this,
    );
    turn = _is.ColumnInt(
      'turn',
      this,
    );
    goesNext = _is.ColumnBool(
      'goesNext',
      this,
    );
    checker = _is.ColumnString(
      'checker',
      this,
    );
    checksHere = _is.ColumnBool(
      'checksHere',
      this,
    );
    parts = _is.ColumnSerializable<List<String>>(
      'parts',
      this,
    );
    rechecks = _is.ColumnInt(
      'rechecks',
      this,
    );
    checksOver = _is.ColumnSerializable<List<String>>(
      'checksOver',
      this,
    );
    checkedOn = _is.ColumnString(
      'checkedOn',
      this,
    );
    flakes = _is.ColumnSerializable<List<_i5jfvb1o.LandFlake>>(
      'flakes',
      this,
    );
    againParts = _is.ColumnSerializable<List<String>>(
      'againParts',
      this,
    );
    againProject = _is.ColumnBool(
      'againProject',
      this,
    );
    checkingAt = _is.ColumnDateTime(
      'checkingAt',
      this,
    );
    committingAt = _is.ColumnDateTime(
      'committingAt',
      this,
    );
    endedAt = _is.ColumnDateTime(
      'endedAt',
      this,
    );
    words = _is.ColumnString(
      'words',
      this,
    );
    tip = _is.ColumnString(
      'tip',
      this,
    );
    worktree = _is.ColumnString(
      'worktree',
      this,
    );
    commitStartedAt = _is.ColumnDateTime(
      'commitStartedAt',
      this,
    );
    commit = _is.ColumnString(
      'commit',
      this,
    );
    moveStartedAt = _is.ColumnDateTime(
      'moveStartedAt',
      this,
    );
    movedAt = _is.ColumnDateTime(
      'movedAt',
      this,
    );
    syncStartedAt = _is.ColumnDateTime(
      'syncStartedAt',
      this,
    );
    syncLock = _is.ColumnString(
      'syncLock',
      this,
    );
    syncKept = _is.ColumnSerializable<List<String>>(
      'syncKept',
      this,
    );
    syncedAt = _is.ColumnDateTime(
      'syncedAt',
      this,
    );
    pushStartedAt = _is.ColumnDateTime(
      'pushStartedAt',
      this,
    );
    pushedAt = _is.ColumnDateTime(
      'pushedAt',
      this,
    );
    afterStartedAt = _is.ColumnDateTime(
      'afterStartedAt',
      this,
    );
    afterRuns = _is.ColumnInt(
      'afterRuns',
      this,
    );
    afterEndedAt = _is.ColumnDateTime(
      'afterEndedAt',
      this,
    );
    steps = _is.ColumnSerializable<List<_i2ra9aj0.LandPart>>(
      'steps',
      this,
    );
    stepStartedAt = _is.ColumnDateTime(
      'stepStartedAt',
      this,
    );
    stepsRun = _is.ColumnInt(
      'stepsRun',
      this,
    );
    stepsEndedAt = _is.ColumnDateTime(
      'stepsEndedAt',
      this,
    );
    pullRequest = _is.ColumnSerializable<_iaaxl27l.LandPullRequest>(
      'pullRequest',
      this,
    );
    deletedAt = _is.ColumnDateTime(
      'deletedAt',
      this,
    );
  }

  late final UnitLandUpdateTable updateTable;

  /// A random token made with the row, which never repeats: what names
  /// all it makes.
  late final _is.ColumnString key;

  /// The coordinator's chat, whose team's units it lands.
  late final _is.ColumnInt coordinatorChatId;

  /// Its units' rows' ids, in the order they land.
  late final _is.ColumnSerializable<List<int>> units;

  /// Each entry's patch, as its pass named it, and its sha256 then.
  late final _is.ColumnSerializable<List<String>> patches;

  late final _is.ColumnSerializable<List<String>> shas;

  late final _is.ColumnString message;

  /// What it commits, in the order it lands, each its own commit (S227):
  /// its units, and its coordinator's own commit; null on a land from
  /// before S227, whose units land as one commit, with [message].
  late final _is.ColumnSerializable<List<_iiwuxc51.LandEntry>> entries;

  /// Its checks, run as one: the project's then its parts' (S227), as its
  /// check starts; before S227, the project's then the land's own, as it
  /// was called.
  late final _is.ColumnSerializable<List<String>> checks;

  late final _is.ColumnSerializable<_iwbg9ei3.LandPlace> place;

  late final _is.ColumnEnum<_izitdmjb.LandPhase> phase;

  /// Which half of a split check it lands (S227): `0` the first, `1` the
  /// second, `01` the second of the first's, and on; null for a land a
  /// call made.
  late final _is.ColumnString half;

  /// The land a call made whose check its split halves, its own row's id;
  /// null for that land itself.
  late final _is.ColumnInt splitOf;

  late final _is.ColumnDateTime queuedAt;

  /// Its turn in the queue (S243), lower first among the lands that wait
  /// as it does, gone next or not ([goesNext]): the last as it's called,
  /// and changed as `ruddr unit move` moves it; a split's halves take
  /// their split's. Null on a land from before S243, whose turn is its
  /// split's id, or its own.
  late final _is.ColumnInt turn;

  /// Whether it goes next (S243): a land that touches no part, one called
  /// with `--first`, or one moved first, or after a land that goes next.
  /// Those go before the other lands that wait, after the check under
  /// way, in their turns' order; null on a land from before S243, which
  /// doesn't.
  late final _is.ColumnBool goesNext;

  /// The checker that took it (S280), as its project's settings name it,
  /// written as its check is made ready: it's that checker's till it
  /// ended, or went back to the queue to check again; null before, or on
  /// a land from before S280.
  late final _is.ColumnString checker;

  /// Whether a checker here takes its next check (S438): its check on
  /// another machine didn't end there, its host gone mid-check or its
  /// guard there stopping it, for memory or as you came back to it, so it
  /// checks again here, never on another machine, while its pool has a
  /// checker here; null for any checker.
  late final _is.ColumnBool checksHere;

  /// The parts its patches touch, by their names (S280), as its call found
  /// them, and its check again: which checkers take it, which checks under
  /// way it shares one with, and which commits make it check one again;
  /// null on a land from before S280, read as all its project's.
  late final _is.ColumnSerializable<List<String>> parts;

  /// How many times it went back to the queue to check again (S280), its
  /// branch moved since its check by a commit that touches one of its
  /// parts, or one they read: it goes before the lands that wait, keeps
  /// its place among the lands that passed, and checks those parts alone;
  /// null for none.
  late final _is.ColumnInt rechecks;

  /// The lands its check applies before its own (S456; SPEC §19,
  /// Checkers, a pool), by their keys, in the order their patches apply:
  /// those under way as a checker took it that share one of its parts,
  /// and those that share one with them, or that they were checked over.
  /// It commits once each of them committed; one that ends without
  /// landing sends it back to the queue's front without it. Null on a
  /// land from before S456, or none checked yet.
  late final _is.ColumnSerializable<List<String>> checksOver;

  /// The tree its last check applied its own patches on (S456): its tip's,
  /// with the patches of the lands it checked over ([checksOver]). Its
  /// commit counts as a move only what its branch holds now that this
  /// tree doesn't, so their commits never send it back. Null on a land
  /// from before S456, read as its tip.
  late final _is.ColumnString checkedOn;

  /// The tests its checks ran again in their company that passed then
  /// (S469), each recorded with the check's result, before any commit;
  /// null for none.
  late final _is.ColumnSerializable<List<_i5jfvb1o.LandFlake>> flakes;

  /// The parts its check again checks, by their names (S469; S456): those
  /// a move under it touches, or that read one it touches, those it
  /// shares with a land it was checked over that left, and those the
  /// tree its last check was on and the one it's checked on next tell
  /// apart. Its check again runs their steps, each part's check and its
  /// tests; null for each part its patches touch, as a land's first
  /// check, and a land from before S469.
  late final _is.ColumnSerializable<List<String>> againParts;

  /// Whether its check again runs its project's check (S469; S456), as
  /// a move under it of any change does; null for yes.
  late final _is.ColumnBool againProject;

  late final _is.ColumnDateTime checkingAt;

  /// When its check passed first, which the commits go in the order of
  /// (S280), kept through a check again.
  late final _is.ColumnDateTime committingAt;

  /// When it ended, landed or failed, and the words its wake said; none
  /// for one that landed with nothing to say.
  late final _is.ColumnDateTime endedAt;

  late final _is.ColumnString words;

  /// The branch's tip it's checked at, and its worktree there, both
  /// written before the worktree is made, so a delete that comes while
  /// it's made finds it.
  late final _is.ColumnString tip;

  late final _is.ColumnString worktree;

  /// The commit's start, then its end, the commit itself: its last
  /// entry's, which its branch moves to (S227).
  late final _is.ColumnDateTime commitStartedAt;

  late final _is.ColumnString commit;

  late final _is.ColumnDateTime moveStartedAt;

  late final _is.ColumnDateTime movedAt;

  /// The sync of the index of the tree that has the branch: its start,
  /// the token in the index's lock once it took it, cleared as it lets
  /// it go unrenamed, the paths whose staged changes it keeps, written
  /// before its rename, its commit point, so that a land whose sync kept
  /// them fails after a restart too, and its end.
  late final _is.ColumnDateTime syncStartedAt;

  late final _is.ColumnString syncLock;

  late final _is.ColumnSerializable<List<String>> syncKept;

  late final _is.ColumnDateTime syncedAt;

  late final _is.ColumnDateTime pushStartedAt;

  late final _is.ColumnDateTime pushedAt;

  /// Its after-land script's run for each of its commits, in order
  /// (S227): the current one's start, how many ended, and the last's end.
  late final _is.ColumnDateTime afterStartedAt;

  late final _is.ColumnInt afterRuns;

  late final _is.ColumnDateTime afterEndedAt;

  /// Its parts' after-steps, once it landed (S227), run one at a time,
  /// beside the lands after it: the current one's start, how many ended,
  /// and the last's end.
  late final _is.ColumnSerializable<List<_i2ra9aj0.LandPart>> steps;

  late final _is.ColumnDateTime stepStartedAt;

  late final _is.ColumnInt stepsRun;

  late final _is.ColumnDateTime stepsEndedAt;

  /// Its pull request, for a land by pull request (S425): its commit
  /// checked by CI on GitHub and merged there, in place of a check here
  /// and a commit of its own; null for a land as before.
  late final _is.ColumnSerializable<_iaaxl27l.LandPullRequest> pullRequest;

  /// When its delete began, its coordinator's chat deleted: then its
  /// worktree and its files go, then its row, so a stop between finishes
  /// it at the next start.
  late final _is.ColumnDateTime deletedAt;

  @override
  List<_is.Column> get columns => [
    id,
    key,
    coordinatorChatId,
    units,
    patches,
    shas,
    message,
    entries,
    checks,
    place,
    phase,
    half,
    splitOf,
    queuedAt,
    turn,
    goesNext,
    checker,
    checksHere,
    parts,
    rechecks,
    checksOver,
    checkedOn,
    flakes,
    againParts,
    againProject,
    checkingAt,
    committingAt,
    endedAt,
    words,
    tip,
    worktree,
    commitStartedAt,
    commit,
    moveStartedAt,
    movedAt,
    syncStartedAt,
    syncLock,
    syncKept,
    syncedAt,
    pushStartedAt,
    pushedAt,
    afterStartedAt,
    afterRuns,
    afterEndedAt,
    steps,
    stepStartedAt,
    stepsRun,
    stepsEndedAt,
    pullRequest,
    deletedAt,
  ];
}

class UnitLandInclude extends _is.IncludeObject {
  UnitLandInclude._();

  @override
  Map<String, _is.Include?> get includes => {};

  @override
  _is.Table<int?> get table => UnitLand.t;
}

class UnitLandIncludeList extends _is.IncludeList {
  UnitLandIncludeList._({
    _is.WhereExpressionBuilder<UnitLandTable>? where,
    super.limit,
    super.offset,
    super.orderBy,
    super.orderByList,
    super.include,
  }) {
    super.where = where?.call(UnitLand.t);
  }

  @override
  Map<String, _is.Include?> get includes => include?.includes ?? {};

  @override
  _is.Table<int?> get table => UnitLand.t;
}

class UnitLandRepository {
  const UnitLandRepository._();

  /// Returns a list of [UnitLand]s matching the given query parameters.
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
  Future<List<UnitLand>> find(
    _is.DatabaseSession session, {
    _is.WhereExpressionBuilder<UnitLandTable>? where,
    int? limit,
    int? offset,
    _is.OrderByBuilder<UnitLandTable>? orderBy,
    _is.OrderByListBuilder<UnitLandTable>? orderByList,
    _is.Transaction? transaction,
    _is.LockMode? lockMode,
    _is.LockBehavior? lockBehavior,
  }) async {
    return session.db.find<UnitLand>(
      where: where?.call(UnitLand.t),
      orderBy: orderBy?.call(UnitLand.t),
      orderByList: orderByList?.call(UnitLand.t),
      limit: limit,
      offset: offset,
      transaction: transaction,
      lockMode: lockMode,
      lockBehavior: lockBehavior,
    );
  }

  /// Emits [UnitLand]s matching the given query parameters every time the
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
  /// to that set. Pass [Table] instances such as `UnitLand.t`.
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
  _ida.Stream<List<UnitLand>> watch(
    _is.DatabaseSession session, {
    _is.WhereExpressionBuilder<UnitLandTable>? where,
    int? limit,
    int? offset,
    _is.OrderByBuilder<UnitLandTable>? orderBy,
    _is.OrderByListBuilder<UnitLandTable>? orderByList,
    Duration? throttle = const Duration(milliseconds: 30),
    Iterable<_is.Table>? alsoTriggerOnTables,
  }) {
    return session.db.watch<UnitLand>(
      where: where?.call(UnitLand.t),
      orderBy: orderBy?.call(UnitLand.t),
      orderByList: orderByList?.call(UnitLand.t),
      limit: limit,
      offset: offset,
      throttle: throttle,
      alsoTriggerOnTables: alsoTriggerOnTables,
    );
  }

  /// Returns the first matching [UnitLand] matching the given query parameters.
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
  Future<UnitLand?> findFirstRow(
    _is.DatabaseSession session, {
    _is.WhereExpressionBuilder<UnitLandTable>? where,
    int? offset,
    _is.OrderByBuilder<UnitLandTable>? orderBy,
    _is.OrderByListBuilder<UnitLandTable>? orderByList,
    _is.Transaction? transaction,
    _is.LockMode? lockMode,
    _is.LockBehavior? lockBehavior,
  }) async {
    return session.db.findFirstRow<UnitLand>(
      where: where?.call(UnitLand.t),
      orderBy: orderBy?.call(UnitLand.t),
      orderByList: orderByList?.call(UnitLand.t),
      offset: offset,
      transaction: transaction,
      lockMode: lockMode,
      lockBehavior: lockBehavior,
    );
  }

  /// Finds a single [UnitLand] by its [id] or null if no such row exists.
  Future<UnitLand?> findById(
    _is.DatabaseSession session,
    int id, {
    _is.Transaction? transaction,
    _is.LockMode? lockMode,
    _is.LockBehavior? lockBehavior,
  }) async {
    return session.db.findById<UnitLand>(
      id,
      transaction: transaction,
      lockMode: lockMode,
      lockBehavior: lockBehavior,
    );
  }

  /// Inserts all [UnitLand]s in the list and returns the inserted rows.
  ///
  /// The returned [UnitLand]s will have their `id` fields set.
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
  Future<List<UnitLand>> insert(
    _is.DatabaseSession session,
    List<UnitLand> rows, {
    _is.Transaction? transaction,
    bool ignoreConflicts = false,
    bool noReturn = false,
  }) async {
    return session.db.insert<UnitLand>(
      rows,
      transaction: transaction,
      ignoreConflicts: ignoreConflicts,
      noReturn: noReturn,
    );
  }

  /// Inserts a single [UnitLand] and returns the inserted row.
  ///
  /// The returned [UnitLand] will have its `id` field set.
  Future<UnitLand> insertRow(
    _is.DatabaseSession session,
    UnitLand row, {
    _is.Transaction? transaction,
  }) async {
    return session.db.insertRow<UnitLand>(
      row,
      transaction: transaction,
    );
  }

  /// Upserts all [UnitLand]s in the list and returns the resulting rows.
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
  /// The returned [UnitLand]s will have their `id` fields set.
  ///
  /// This is an atomic operation, meaning that if one of the rows fails,
  /// none of the rows will be affected.
  ///
  /// If [noReturn] is set to `true`, the resulting rows are not read back from
  /// the database and an empty list is returned. This avoids the overhead of
  /// transferring and deserializing the rows when the result is not needed.
  Future<List<UnitLand>> upsert(
    _is.DatabaseSession session,
    List<UnitLand> rows, {
    required _is.ColumnSelections<UnitLandTable> conflictColumns,
    _is.ColumnSelections<UnitLandTable>? updateColumns,
    _is.WhereExpressionBuilder<UnitLandTable>? updateWhere,
    _is.Transaction? transaction,
    bool noReturn = false,
  }) async {
    return session.db.upsert<UnitLand>(
      rows,
      conflictColumns: conflictColumns(UnitLand.t),
      updateColumns: updateColumns?.call(UnitLand.t),
      updateWhere: updateWhere?.call(UnitLand.t),
      transaction: transaction,
      noReturn: noReturn,
    );
  }

  /// Upserts a single [UnitLand] and returns the resulting row.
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
  /// The returned [UnitLand] will have its `id` field set.
  Future<UnitLand?> upsertRow(
    _is.DatabaseSession session,
    UnitLand row, {
    required _is.ColumnSelections<UnitLandTable> conflictColumns,
    _is.ColumnSelections<UnitLandTable>? updateColumns,
    _is.WhereExpressionBuilder<UnitLandTable>? updateWhere,
    _is.Transaction? transaction,
  }) async {
    return session.db.upsertRow<UnitLand>(
      row,
      conflictColumns: conflictColumns(UnitLand.t),
      updateColumns: updateColumns?.call(UnitLand.t),
      updateWhere: updateWhere?.call(UnitLand.t),
      transaction: transaction,
    );
  }

  /// Updates all [UnitLand]s in the list and returns the updated rows. If
  /// [columns] is provided, only those columns will be updated. Defaults to
  /// all columns.
  /// This is an atomic operation, meaning that if one of the rows fails to
  /// update, none of the rows will be updated.
  ///
  /// If [noReturn] is set to `true`, the updated rows are not read back from
  /// the database and an empty list is returned. This avoids the overhead of
  /// transferring and deserializing the rows when the result is not needed.
  Future<List<UnitLand>> update(
    _is.DatabaseSession session,
    List<UnitLand> rows, {
    _is.ColumnSelections<UnitLandTable>? columns,
    _is.Transaction? transaction,
    bool noReturn = false,
  }) async {
    return session.db.update<UnitLand>(
      rows,
      columns: columns?.call(UnitLand.t),
      transaction: transaction,
      noReturn: noReturn,
    );
  }

  /// Updates a single [UnitLand]. The row needs to have its id set.
  /// Optionally, a list of [columns] can be provided to only update those
  /// columns. Defaults to all columns.
  Future<UnitLand> updateRow(
    _is.DatabaseSession session,
    UnitLand row, {
    _is.ColumnSelections<UnitLandTable>? columns,
    _is.Transaction? transaction,
  }) async {
    return session.db.updateRow<UnitLand>(
      row,
      columns: columns?.call(UnitLand.t),
      transaction: transaction,
    );
  }

  /// Updates a single [UnitLand] by its [id] with the specified [columnValues].
  /// Returns the updated row or null if no row with the given id exists.
  Future<UnitLand?> updateById(
    _is.DatabaseSession session,
    int id, {
    required _is.ColumnValueListBuilder<UnitLandUpdateTable> columnValues,
    _is.Transaction? transaction,
  }) async {
    return session.db.updateById<UnitLand>(
      id,
      columnValues: columnValues(UnitLand.t.updateTable),
      transaction: transaction,
    );
  }

  /// Updates all [UnitLand]s matching the [where] expression with the specified [columnValues].
  /// Returns the list of updated rows.
  ///
  /// If [noReturn] is set to `true`, the updated rows are not read back from
  /// the database and an empty list is returned. This avoids the overhead of
  /// transferring and deserializing the rows when the result is not needed.
  Future<List<UnitLand>> updateWhere(
    _is.DatabaseSession session, {
    required _is.ColumnValueListBuilder<UnitLandUpdateTable> columnValues,
    required _is.WhereExpressionBuilder<UnitLandTable> where,
    int? limit,
    int? offset,
    _is.OrderByBuilder<UnitLandTable>? orderBy,
    _is.OrderByListBuilder<UnitLandTable>? orderByList,
    _is.Transaction? transaction,
    bool noReturn = false,
  }) async {
    return session.db.updateWhere<UnitLand>(
      columnValues: columnValues(UnitLand.t.updateTable),
      where: where(UnitLand.t),
      limit: limit,
      offset: offset,
      orderBy: orderBy?.call(UnitLand.t),
      orderByList: orderByList?.call(UnitLand.t),
      transaction: transaction,
      noReturn: noReturn,
    );
  }

  /// Deletes all [UnitLand]s in the list and returns the deleted rows.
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
  Future<List<UnitLand>> delete(
    _is.DatabaseSession session,
    List<UnitLand> rows, {
    _is.OrderByBuilder<UnitLandTable>? orderBy,
    _is.OrderByListBuilder<UnitLandTable>? orderByList,
    _is.Transaction? transaction,
    bool noReturn = false,
  }) async {
    return session.db.delete<UnitLand>(
      rows,
      orderBy: orderBy?.call(UnitLand.t),
      orderByList: orderByList?.call(UnitLand.t),
      transaction: transaction,
      noReturn: noReturn,
    );
  }

  /// Deletes a single [UnitLand].
  Future<UnitLand> deleteRow(
    _is.DatabaseSession session,
    UnitLand row, {
    _is.Transaction? transaction,
  }) async {
    return session.db.deleteRow<UnitLand>(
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
  Future<List<UnitLand>> deleteWhere(
    _is.DatabaseSession session, {
    required _is.WhereExpressionBuilder<UnitLandTable> where,
    _is.OrderByBuilder<UnitLandTable>? orderBy,
    _is.OrderByListBuilder<UnitLandTable>? orderByList,
    _is.Transaction? transaction,
    bool noReturn = false,
  }) async {
    return session.db.deleteWhere<UnitLand>(
      where: where(UnitLand.t),
      orderBy: orderBy?.call(UnitLand.t),
      orderByList: orderByList?.call(UnitLand.t),
      transaction: transaction,
      noReturn: noReturn,
    );
  }

  /// Counts the number of rows matching the [where] expression. If omitted,
  /// will return the count of all rows in the table.
  Future<int> count(
    _is.DatabaseSession session, {
    _is.WhereExpressionBuilder<UnitLandTable>? where,
    int? limit,
    _is.Transaction? transaction,
  }) async {
    return session.db.count<UnitLand>(
      where: where?.call(UnitLand.t),
      limit: limit,
      transaction: transaction,
    );
  }

  /// Acquires row-level locks on [UnitLand] rows matching the [where] expression.
  Future<void> lockRows(
    _is.DatabaseSession session, {
    required _is.WhereExpressionBuilder<UnitLandTable> where,
    required _is.LockMode lockMode,
    required _is.Transaction transaction,
    _is.LockBehavior lockBehavior = _is.LockBehavior.wait,
  }) async {
    return session.db.lockRows<UnitLand>(
      where: where(UnitLand.t),
      lockMode: lockMode,
      lockBehavior: lockBehavior,
      transaction: transaction,
    );
  }
}
