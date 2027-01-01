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
import 'package:serverpod_client/serverpod_client.dart' as _isc;
import '../github/pull_request_state.dart' as _iwe7j8j8;

/// How a review's pull request stands on GitHub, as the review's card in the
/// chat and its row in Work say it (S1022; review.md, *A PR's card in the chat
/// says how it stands*). One that merged or closed has its [state] alone.
abstract class ReviewPull
    implements _isc.SerializableModel, _isc.ProtocolSerialization {
  ReviewPull._({
    required this.state,
    this.checks,
    this.runningChecks,
    this.failedChecks,
    this.cancelledChecks,
    this.failingCheck,
    this.move,
    required this.onYou,
    required this.approved,
  });

  factory ReviewPull({
    required _iwe7j8j8.PullRequestState state,
    int? checks,
    int? runningChecks,
    int? failedChecks,
    int? cancelledChecks,
    String? failingCheck,
    String? move,
    required bool onYou,
    required bool approved,
  }) = _ReviewPullImpl;

  factory ReviewPull.fromJson(Map<String, dynamic> jsonSerialization) {
    return ReviewPull(
      state: _iwe7j8j8.PullRequestState.fromJson(
        (jsonSerialization['state'] as String),
      ),
      checks: jsonSerialization['checks'] as int?,
      runningChecks: jsonSerialization['runningChecks'] as int?,
      failedChecks: jsonSerialization['failedChecks'] as int?,
      cancelledChecks: jsonSerialization['cancelledChecks'] as int?,
      failingCheck: jsonSerialization['failingCheck'] as String?,
      move: jsonSerialization['move'] as String?,
      onYou: _isc.BoolJsonExtension.fromJson(jsonSerialization['onYou']),
      approved: _isc.BoolJsonExtension.fromJson(jsonSerialization['approved']),
    );
  }

  _iwe7j8j8.PullRequestState state;

  /// The checks of its last commit: how many there are, how many of them still
  /// run, and how many failed or were cancelled. All null while they aren't
  /// known, as a new commit's until they're read; none there are is 0.
  int? checks;

  int? runningChecks;

  int? failedChecks;

  int? cancelledChecks;

  /// The first that failed, else the first cancelled, by its name.
  String? failingCheck;

  /// Whose move it is, in the words of the pull requests' list, as `Waiting on
  /// nielsen-k`; null while it isn't known.
  String? move;

  /// Whether it's yours.
  bool onYou;

  /// Whether [move] says that it's approved.
  bool approved;

  /// Returns a shallow copy of this [ReviewPull]
  /// with some or all fields replaced by the given arguments.
  @_isc.useResult
  ReviewPull copyWith({
    _iwe7j8j8.PullRequestState? state,
    int? checks,
    int? runningChecks,
    int? failedChecks,
    int? cancelledChecks,
    String? failingCheck,
    String? move,
    bool? onYou,
    bool? approved,
  });
  @override
  Map<String, dynamic> toJson() {
    return {
      '__className__': 'ReviewPull',
      'state': state.toJson(),
      if (checks != null) 'checks': checks,
      if (runningChecks != null) 'runningChecks': runningChecks,
      if (failedChecks != null) 'failedChecks': failedChecks,
      if (cancelledChecks != null) 'cancelledChecks': cancelledChecks,
      if (failingCheck != null) 'failingCheck': failingCheck,
      if (move != null) 'move': move,
      'onYou': onYou,
      'approved': approved,
    };
  }

  @override
  Map<String, dynamic> toJsonForProtocol() {
    return {
      '__className__': 'ReviewPull',
      'state': state.toJson(),
      if (checks != null) 'checks': checks,
      if (runningChecks != null) 'runningChecks': runningChecks,
      if (failedChecks != null) 'failedChecks': failedChecks,
      if (cancelledChecks != null) 'cancelledChecks': cancelledChecks,
      if (failingCheck != null) 'failingCheck': failingCheck,
      if (move != null) 'move': move,
      'onYou': onYou,
      'approved': approved,
    };
  }

  @override
  String toString() {
    return _isc.SerializationManager.encode(this);
  }
}

class _Undefined {}

class _ReviewPullImpl extends ReviewPull {
  _ReviewPullImpl({
    required _iwe7j8j8.PullRequestState state,
    int? checks,
    int? runningChecks,
    int? failedChecks,
    int? cancelledChecks,
    String? failingCheck,
    String? move,
    required bool onYou,
    required bool approved,
  }) : super._(
         state: state,
         checks: checks,
         runningChecks: runningChecks,
         failedChecks: failedChecks,
         cancelledChecks: cancelledChecks,
         failingCheck: failingCheck,
         move: move,
         onYou: onYou,
         approved: approved,
       );

  /// Returns a shallow copy of this [ReviewPull]
  /// with some or all fields replaced by the given arguments.
  @_isc.useResult
  @override
  ReviewPull copyWith({
    _iwe7j8j8.PullRequestState? state,
    Object? checks = _Undefined,
    Object? runningChecks = _Undefined,
    Object? failedChecks = _Undefined,
    Object? cancelledChecks = _Undefined,
    Object? failingCheck = _Undefined,
    Object? move = _Undefined,
    bool? onYou,
    bool? approved,
  }) {
    return ReviewPull(
      state: state ?? this.state,
      checks: checks is int? ? checks : this.checks,
      runningChecks: runningChecks is int? ? runningChecks : this.runningChecks,
      failedChecks: failedChecks is int? ? failedChecks : this.failedChecks,
      cancelledChecks: cancelledChecks is int?
          ? cancelledChecks
          : this.cancelledChecks,
      failingCheck: failingCheck is String? ? failingCheck : this.failingCheck,
      move: move is String? ? move : this.move,
      onYou: onYou ?? this.onYou,
      approved: approved ?? this.approved,
    );
  }
}
