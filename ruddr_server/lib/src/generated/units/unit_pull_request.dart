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

/// A unit's pull request on GitHub, as its lands by pull request opened it
/// and pushed its head (S425): the one its next land reuses and its drop
/// closes, never another of its branch's.
abstract class UnitPullRequest
    implements _is.SerializableModel, _is.ProtocolSerialization {
  UnitPullRequest._({
    required this.number,
    required this.head,
    required this.round,
    required this.pushedAt,
    this.jobs,
  });

  factory UnitPullRequest({
    required int number,
    required String head,
    required int round,
    required DateTime pushedAt,
    int? jobs,
  }) = _UnitPullRequestImpl;

  factory UnitPullRequest.fromJson(Map<String, dynamic> jsonSerialization) {
    return UnitPullRequest(
      number: jsonSerialization['number'] as int,
      head: jsonSerialization['head'] as String,
      round: jsonSerialization['round'] as int,
      pushedAt: _is.DateTimeJsonExtension.fromJson(
        jsonSerialization['pushedAt'],
      ),
      jobs: jsonSerialization['jobs'] as int?,
    );
  }

  int number;

  /// The commit its lands last pushed as its head, or found it at.
  String head;

  /// The round of its unit whose land pushed [head]: a land of that round
  /// again, as after `--out`, keeps [head] and its run, a failed one too,
  /// whose log gives the unit back, on the tip it ran on, as its turn
  /// rebases it once its branch moved; a later round's keeps it only when
  /// no job of it failed.
  int round;

  /// When [head] was pushed, from which a run with no check started
  /// counts its 10 minutes, a land that keeps it included.
  DateTime pushedAt;

  /// How many jobs its last run on GitHub was dealt (S692), as
  /// [LandPullRequest.jobs]; null before any was.
  int? jobs;

  /// Returns a shallow copy of this [UnitPullRequest]
  /// with some or all fields replaced by the given arguments.
  @_is.useResult
  UnitPullRequest copyWith({
    int? number,
    String? head,
    int? round,
    DateTime? pushedAt,
    int? jobs,
  });
  @override
  Map<String, dynamic> toJson() {
    return {
      '__className__': 'UnitPullRequest',
      'number': number,
      'head': head,
      'round': round,
      'pushedAt': pushedAt.toJson(),
      if (jobs != null) 'jobs': jobs,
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

class _UnitPullRequestImpl extends UnitPullRequest {
  _UnitPullRequestImpl({
    required int number,
    required String head,
    required int round,
    required DateTime pushedAt,
    int? jobs,
  }) : super._(
         number: number,
         head: head,
         round: round,
         pushedAt: pushedAt,
         jobs: jobs,
       );

  /// Returns a shallow copy of this [UnitPullRequest]
  /// with some or all fields replaced by the given arguments.
  @_is.useResult
  @override
  UnitPullRequest copyWith({
    int? number,
    String? head,
    int? round,
    DateTime? pushedAt,
    Object? jobs = _Undefined,
  }) {
    return UnitPullRequest(
      number: number ?? this.number,
      head: head ?? this.head,
      round: round ?? this.round,
      pushedAt: pushedAt ?? this.pushedAt,
      jobs: jobs is int? ? jobs : this.jobs,
    );
  }
}
