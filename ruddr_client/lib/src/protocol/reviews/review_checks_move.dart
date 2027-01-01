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
import 'package:ruddr_client/src/protocol/protocol.dart' as _iiuo4gst;
import 'package:serverpod_client/serverpod_client.dart' as _isc;
import '../reviews/review_checks_row.dart' as _irktpmlt;

/// What moved of a PR's checks (S698) since those its review's devices
/// were told before, on the same commit: a new commit's come whole.
abstract class ReviewChecksMove
    implements _isc.SerializableModel, _isc.ProtocolSerialization {
  ReviewChecksMove._({
    required this.head,
    required this.checks,
    required this.runningChecks,
    this.waitingChecks,
    required this.failedChecks,
    this.cancelledChecks,
    this.failingCheck,
    required this.moved,
    required this.gone,
  });

  factory ReviewChecksMove({
    required String head,
    required int checks,
    required int runningChecks,
    int? waitingChecks,
    required int failedChecks,
    int? cancelledChecks,
    String? failingCheck,
    required List<_irktpmlt.ReviewChecksRow> moved,
    required List<String> gone,
  }) = _ReviewChecksMoveImpl;

  factory ReviewChecksMove.fromJson(Map<String, dynamic> jsonSerialization) {
    return ReviewChecksMove(
      head: jsonSerialization['head'] as String,
      checks: jsonSerialization['checks'] as int,
      runningChecks: jsonSerialization['runningChecks'] as int,
      waitingChecks: jsonSerialization['waitingChecks'] as int?,
      failedChecks: jsonSerialization['failedChecks'] as int,
      cancelledChecks: jsonSerialization['cancelledChecks'] as int?,
      failingCheck: jsonSerialization['failingCheck'] as String?,
      moved: _iiuo4gst.Protocol().deserialize<List<_irktpmlt.ReviewChecksRow>>(
        jsonSerialization['moved'],
      ),
      gone: _iiuo4gst.Protocol().deserialize<List<String>>(
        jsonSerialization['gone'],
      ),
    );
  }

  /// As [ReviewChecks] has them, told always.
  String head;

  int checks;

  int runningChecks;

  int? waitingChecks;

  int failedChecks;

  int? cancelledChecks;

  String? failingCheck;

  /// Each check that's new or moved, whole, in place of its id's.
  List<_irktpmlt.ReviewChecksRow> moved;

  /// The ids of those gone.
  List<String> gone;

  /// Returns a shallow copy of this [ReviewChecksMove]
  /// with some or all fields replaced by the given arguments.
  @_isc.useResult
  ReviewChecksMove copyWith({
    String? head,
    int? checks,
    int? runningChecks,
    int? waitingChecks,
    int? failedChecks,
    int? cancelledChecks,
    String? failingCheck,
    List<_irktpmlt.ReviewChecksRow>? moved,
    List<String>? gone,
  });
  @override
  Map<String, dynamic> toJson() {
    return {
      '__className__': 'ReviewChecksMove',
      'head': head,
      'checks': checks,
      'runningChecks': runningChecks,
      if (waitingChecks != null) 'waitingChecks': waitingChecks,
      'failedChecks': failedChecks,
      if (cancelledChecks != null) 'cancelledChecks': cancelledChecks,
      if (failingCheck != null) 'failingCheck': failingCheck,
      'moved': moved.toJson(valueToJson: (v) => v.toJson()),
      'gone': gone.toJson(),
    };
  }

  @override
  Map<String, dynamic> toJsonForProtocol() {
    return {
      '__className__': 'ReviewChecksMove',
      'head': head,
      'checks': checks,
      'runningChecks': runningChecks,
      if (waitingChecks != null) 'waitingChecks': waitingChecks,
      'failedChecks': failedChecks,
      if (cancelledChecks != null) 'cancelledChecks': cancelledChecks,
      if (failingCheck != null) 'failingCheck': failingCheck,
      'moved': moved.toJson(valueToJson: (v) => v.toJsonForProtocol()),
      'gone': gone.toJson(),
    };
  }

  @override
  String toString() {
    return _isc.SerializationManager.encode(this);
  }
}

class _Undefined {}

class _ReviewChecksMoveImpl extends ReviewChecksMove {
  _ReviewChecksMoveImpl({
    required String head,
    required int checks,
    required int runningChecks,
    int? waitingChecks,
    required int failedChecks,
    int? cancelledChecks,
    String? failingCheck,
    required List<_irktpmlt.ReviewChecksRow> moved,
    required List<String> gone,
  }) : super._(
         head: head,
         checks: checks,
         runningChecks: runningChecks,
         waitingChecks: waitingChecks,
         failedChecks: failedChecks,
         cancelledChecks: cancelledChecks,
         failingCheck: failingCheck,
         moved: moved,
         gone: gone,
       );

  /// Returns a shallow copy of this [ReviewChecksMove]
  /// with some or all fields replaced by the given arguments.
  @_isc.useResult
  @override
  ReviewChecksMove copyWith({
    String? head,
    int? checks,
    int? runningChecks,
    Object? waitingChecks = _Undefined,
    int? failedChecks,
    Object? cancelledChecks = _Undefined,
    Object? failingCheck = _Undefined,
    List<_irktpmlt.ReviewChecksRow>? moved,
    List<String>? gone,
  }) {
    return ReviewChecksMove(
      head: head ?? this.head,
      checks: checks ?? this.checks,
      runningChecks: runningChecks ?? this.runningChecks,
      waitingChecks: waitingChecks is int? ? waitingChecks : this.waitingChecks,
      failedChecks: failedChecks ?? this.failedChecks,
      cancelledChecks: cancelledChecks is int?
          ? cancelledChecks
          : this.cancelledChecks,
      failingCheck: failingCheck is String? ? failingCheck : this.failingCheck,
      moved: moved ?? this.moved.map((e0) => e0.copyWith()).toList(),
      gone: gone ?? this.gone.map((e0) => e0).toList(),
    );
  }
}
