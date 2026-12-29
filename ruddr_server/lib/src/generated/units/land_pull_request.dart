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
import 'package:serverpod/serverpod.dart' as _is;

/// A land by pull request (S425; lands.md, A unit's way to projects): its
/// commit pushed to [branch] of its branch's remote, `unit/<name>` for a
/// unit and `commit/<id>` for your own commit, its pull request to its
/// land's branch, whose CI on GitHub stands for its check. It waits in
/// the queue like any land while its CI runs; at its turn it's rebased
/// three-way when its branch moved since its run, runs its CI again, and
/// merges squashed, which its branch follows. A line of units (S806) goes
/// so whole, from `line/<key>`, on the tip it was laid on, and merges with
/// its commits kept.
abstract class LandPullRequest
    implements _is.SerializableModel, _is.ProtocolSerialization {
  LandPullRequest._({
    required this.branch,
    this.number,
    this.line,
    this.head,
    this.pushedAt,
    this.startedAt,
    this.unstartedWoke,
    this.here,
    this.endedAt,
    this.refusedAt,
    this.refusedWoke,
    this.greenAt,
    this.jobs,
    this.going,
    this.mergeStartedAt,
  });

  factory LandPullRequest({
    required String branch,
    int? number,
    String? line,
    String? head,
    DateTime? pushedAt,
    DateTime? startedAt,
    bool? unstartedWoke,
    bool? here,
    DateTime? endedAt,
    DateTime? refusedAt,
    bool? refusedWoke,
    DateTime? greenAt,
    int? jobs,
    int? going,
    DateTime? mergeStartedAt,
  }) = _LandPullRequestImpl;

  factory LandPullRequest.fromJson(Map<String, dynamic> jsonSerialization) {
    return LandPullRequest(
      branch: jsonSerialization['branch'] as String,
      number: jsonSerialization['number'] as int?,
      line: jsonSerialization['line'] as String?,
      head: jsonSerialization['head'] as String?,
      pushedAt: jsonSerialization['pushedAt'] == null
          ? null
          : _is.DateTimeJsonExtension.fromJson(jsonSerialization['pushedAt']),
      startedAt: jsonSerialization['startedAt'] == null
          ? null
          : _is.DateTimeJsonExtension.fromJson(jsonSerialization['startedAt']),
      unstartedWoke: jsonSerialization['unstartedWoke'] == null
          ? null
          : _is.BoolJsonExtension.fromJson(jsonSerialization['unstartedWoke']),
      here: jsonSerialization['here'] == null
          ? null
          : _is.BoolJsonExtension.fromJson(jsonSerialization['here']),
      endedAt: jsonSerialization['endedAt'] == null
          ? null
          : _is.DateTimeJsonExtension.fromJson(jsonSerialization['endedAt']),
      refusedAt: jsonSerialization['refusedAt'] == null
          ? null
          : _is.DateTimeJsonExtension.fromJson(jsonSerialization['refusedAt']),
      refusedWoke: jsonSerialization['refusedWoke'] == null
          ? null
          : _is.BoolJsonExtension.fromJson(jsonSerialization['refusedWoke']),
      greenAt: jsonSerialization['greenAt'] == null
          ? null
          : _is.DateTimeJsonExtension.fromJson(jsonSerialization['greenAt']),
      jobs: jsonSerialization['jobs'] as int?,
      going: jsonSerialization['going'] as int?,
      mergeStartedAt: jsonSerialization['mergeStartedAt'] == null
          ? null
          : _is.DateTimeJsonExtension.fromJson(
              jsonSerialization['mergeStartedAt'],
            ),
    );
  }

  String branch;

  /// Its pull request's number, once opened, or found open for [branch].
  int? number;

  /// The commit its coordinator gave as a line of units (S806), whose units
  /// are its land's, a commit each, in its order; null for one unit's, or
  /// your own commit's.
  String? line;

  /// The commit pushed as [branch]'s head, on its land's tip: what its CI
  /// runs on and what merges, as its merge's head must match.
  String? head;

  /// When [head] was pushed, or found pushed already, its last run kept:
  /// a run with no check started 10 minutes after it wakes its
  /// coordinator, once ([unstartedWoke]).
  DateTime? pushedAt;

  DateTime? startedAt;

  bool? unstartedWoke;

  /// Whether its project's checks run on this PC in place of GitHub's CI
  /// (S885), as its settings said, `checks: here`, as it was called: a
  /// checker here takes [head] once it's opened, [startedAt] its check's
  /// start; null for GitHub's.
  bool? here;

  /// When [head]'s check here ended, passed or failed, off its checker, its
  /// result still to tell GitHub, which [greenAt] follows once it passed;
  /// null before.
  DateTime? endedAt;

  /// When GitHub first refused its merge as its branch's protection has it,
  /// its checks passed here (S885): it's asked again each minute, and its
  /// coordinator woken once, [refusedWoke], as it's refused again.
  DateTime? refusedAt;

  bool? refusedWoke;

  /// When [head]'s checks were first read all passed; null while they
  /// run.
  DateTime? greenAt;

  /// How many jobs its last run was dealt (S692), an earlier land's of its
  /// unit at first: what its next counts as till GitHub deals it. Null
  /// before any was.
  int? jobs;

  /// How many of [head]'s run's jobs hadn't ended when they were last read;
  /// null till they're dealt.
  int? going;

  /// When its merge was asked, written before it's asked, so a restart
  /// reads whether it merged before it asks again.
  DateTime? mergeStartedAt;

  /// Returns a shallow copy of this [LandPullRequest]
  /// with some or all fields replaced by the given arguments.
  @_is.useResult
  LandPullRequest copyWith({
    String? branch,
    int? number,
    String? line,
    String? head,
    DateTime? pushedAt = const _is.$UndefinedDateTime(),
    DateTime? startedAt = const _is.$UndefinedDateTime(),
    bool? unstartedWoke,
    bool? here,
    DateTime? endedAt = const _is.$UndefinedDateTime(),
    DateTime? refusedAt = const _is.$UndefinedDateTime(),
    bool? refusedWoke,
    DateTime? greenAt = const _is.$UndefinedDateTime(),
    int? jobs,
    int? going,
    DateTime? mergeStartedAt = const _is.$UndefinedDateTime(),
  });
  @override
  Map<String, dynamic> toJson() {
    return {
      '__className__': 'LandPullRequest',
      'branch': branch,
      if (number != null) 'number': number,
      if (line != null) 'line': line,
      if (head != null) 'head': head,
      if (pushedAt != null) 'pushedAt': pushedAt?.toJson(),
      if (startedAt != null) 'startedAt': startedAt?.toJson(),
      if (unstartedWoke != null) 'unstartedWoke': unstartedWoke,
      if (here != null) 'here': here,
      if (endedAt != null) 'endedAt': endedAt?.toJson(),
      if (refusedAt != null) 'refusedAt': refusedAt?.toJson(),
      if (refusedWoke != null) 'refusedWoke': refusedWoke,
      if (greenAt != null) 'greenAt': greenAt?.toJson(),
      if (jobs != null) 'jobs': jobs,
      if (going != null) 'going': going,
      if (mergeStartedAt != null) 'mergeStartedAt': mergeStartedAt?.toJson(),
    };
  }

  @override
  Map<String, dynamic> toJsonForProtocol() {
    return {};
  }

  @override
  String toString() {
    return _is.SerializationManager.encode(this);
  }
}

class _Undefined {}

class _LandPullRequestImpl extends LandPullRequest {
  _LandPullRequestImpl({
    required String branch,
    int? number,
    String? line,
    String? head,
    DateTime? pushedAt,
    DateTime? startedAt,
    bool? unstartedWoke,
    bool? here,
    DateTime? endedAt,
    DateTime? refusedAt,
    bool? refusedWoke,
    DateTime? greenAt,
    int? jobs,
    int? going,
    DateTime? mergeStartedAt,
  }) : super._(
         branch: branch,
         number: number,
         line: line,
         head: head,
         pushedAt: pushedAt,
         startedAt: startedAt,
         unstartedWoke: unstartedWoke,
         here: here,
         endedAt: endedAt,
         refusedAt: refusedAt,
         refusedWoke: refusedWoke,
         greenAt: greenAt,
         jobs: jobs,
         going: going,
         mergeStartedAt: mergeStartedAt,
       );

  /// Returns a shallow copy of this [LandPullRequest]
  /// with some or all fields replaced by the given arguments.
  @_is.useResult
  @override
  LandPullRequest copyWith({
    String? branch,
    Object? number = _Undefined,
    Object? line = _Undefined,
    Object? head = _Undefined,
    DateTime? pushedAt = const _is.$UndefinedDateTime(),
    DateTime? startedAt = const _is.$UndefinedDateTime(),
    Object? unstartedWoke = _Undefined,
    Object? here = _Undefined,
    DateTime? endedAt = const _is.$UndefinedDateTime(),
    DateTime? refusedAt = const _is.$UndefinedDateTime(),
    Object? refusedWoke = _Undefined,
    DateTime? greenAt = const _is.$UndefinedDateTime(),
    Object? jobs = _Undefined,
    Object? going = _Undefined,
    DateTime? mergeStartedAt = const _is.$UndefinedDateTime(),
  }) {
    return LandPullRequest(
      branch: branch ?? this.branch,
      number: number is int? ? number : this.number,
      line: line is String? ? line : this.line,
      head: head is String? ? head : this.head,
      pushedAt: pushedAt is _is.UndefinedSentinel ? this.pushedAt : pushedAt,
      startedAt: startedAt is _is.UndefinedSentinel
          ? this.startedAt
          : startedAt,
      unstartedWoke: unstartedWoke is bool?
          ? unstartedWoke
          : this.unstartedWoke,
      here: here is bool? ? here : this.here,
      endedAt: endedAt is _is.UndefinedSentinel ? this.endedAt : endedAt,
      refusedAt: refusedAt is _is.UndefinedSentinel
          ? this.refusedAt
          : refusedAt,
      refusedWoke: refusedWoke is bool? ? refusedWoke : this.refusedWoke,
      greenAt: greenAt is _is.UndefinedSentinel ? this.greenAt : greenAt,
      jobs: jobs is int? ? jobs : this.jobs,
      going: going is int? ? going : this.going,
      mergeStartedAt: mergeStartedAt is _is.UndefinedSentinel
          ? this.mergeStartedAt
          : mergeStartedAt,
    );
  }
}
