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

/// The checks of a PR's last commit (S698; github.md, *PR lanes and a
/// project's PRs*): its check runs, the latest of each, and its commit
/// statuses, as last read from GitHub.
abstract class ReviewChecks
    implements _isc.SerializableModel, _isc.ProtocolSerialization {
  ReviewChecks._({
    required this.head,
    required this.checks,
    required this.runningChecks,
    this.waitingChecks,
    required this.failedChecks,
    this.cancelledChecks,
    this.failingCheck,
    required this.rows,
  });

  factory ReviewChecks({
    required String head,
    required int checks,
    required int runningChecks,
    int? waitingChecks,
    required int failedChecks,
    int? cancelledChecks,
    String? failingCheck,
    required List<_irktpmlt.ReviewChecksRow> rows,
  }) = _ReviewChecksImpl;

  factory ReviewChecks.fromJson(Map<String, dynamic> jsonSerialization) {
    return ReviewChecks(
      head: jsonSerialization['head'] as String,
      checks: jsonSerialization['checks'] as int,
      runningChecks: jsonSerialization['runningChecks'] as int,
      waitingChecks: jsonSerialization['waitingChecks'] as int?,
      failedChecks: jsonSerialization['failedChecks'] as int,
      cancelledChecks: jsonSerialization['cancelledChecks'] as int?,
      failingCheck: jsonSerialization['failingCheck'] as String?,
      rows: _iiuo4gst.Protocol().deserialize<List<_irktpmlt.ReviewChecksRow>>(
        jsonSerialization['rows'],
      ),
    );
  }

  /// The commit they're of: the one before the review's head for a moment,
  /// as a new commit's are read.
  String head;

  /// As [PullRequestRow] counts them, by the same rule: how many, none for
  /// none, how many of them still run, how many failed, how many were
  /// cancelled (S897), null from a server before it, and the first that
  /// failed, else the first cancelled, by its name; null while none did.
  int checks;

  int runningChecks;

  /// How many of those that still run wait their turn ([ReviewChecksRow.waits];
  /// S1038): none for none, null from a server before it.
  int? waitingChecks;

  int failedChecks;

  int? cancelledChecks;

  String? failingCheck;

  /// Each check, in no order the app keeps.
  List<_irktpmlt.ReviewChecksRow> rows;

  /// Returns a shallow copy of this [ReviewChecks]
  /// with some or all fields replaced by the given arguments.
  @_isc.useResult
  ReviewChecks copyWith({
    String? head,
    int? checks,
    int? runningChecks,
    int? waitingChecks,
    int? failedChecks,
    int? cancelledChecks,
    String? failingCheck,
    List<_irktpmlt.ReviewChecksRow>? rows,
  });
  @override
  Map<String, dynamic> toJson() {
    return {
      '__className__': 'ReviewChecks',
      'head': head,
      'checks': checks,
      'runningChecks': runningChecks,
      if (waitingChecks != null) 'waitingChecks': waitingChecks,
      'failedChecks': failedChecks,
      if (cancelledChecks != null) 'cancelledChecks': cancelledChecks,
      if (failingCheck != null) 'failingCheck': failingCheck,
      'rows': rows.toJson(valueToJson: (v) => v.toJson()),
    };
  }

  @override
  Map<String, dynamic> toJsonForProtocol() {
    return {
      '__className__': 'ReviewChecks',
      'head': head,
      'checks': checks,
      'runningChecks': runningChecks,
      if (waitingChecks != null) 'waitingChecks': waitingChecks,
      'failedChecks': failedChecks,
      if (cancelledChecks != null) 'cancelledChecks': cancelledChecks,
      if (failingCheck != null) 'failingCheck': failingCheck,
      'rows': rows.toJson(valueToJson: (v) => v.toJsonForProtocol()),
    };
  }

  @override
  String toString() {
    return _isc.SerializationManager.encode(this);
  }
}

class _Undefined {}

class _ReviewChecksImpl extends ReviewChecks {
  _ReviewChecksImpl({
    required String head,
    required int checks,
    required int runningChecks,
    int? waitingChecks,
    required int failedChecks,
    int? cancelledChecks,
    String? failingCheck,
    required List<_irktpmlt.ReviewChecksRow> rows,
  }) : super._(
         head: head,
         checks: checks,
         runningChecks: runningChecks,
         waitingChecks: waitingChecks,
         failedChecks: failedChecks,
         cancelledChecks: cancelledChecks,
         failingCheck: failingCheck,
         rows: rows,
       );

  /// Returns a shallow copy of this [ReviewChecks]
  /// with some or all fields replaced by the given arguments.
  @_isc.useResult
  @override
  ReviewChecks copyWith({
    String? head,
    int? checks,
    int? runningChecks,
    Object? waitingChecks = _Undefined,
    int? failedChecks,
    Object? cancelledChecks = _Undefined,
    Object? failingCheck = _Undefined,
    List<_irktpmlt.ReviewChecksRow>? rows,
  }) {
    return ReviewChecks(
      head: head ?? this.head,
      checks: checks ?? this.checks,
      runningChecks: runningChecks ?? this.runningChecks,
      waitingChecks: waitingChecks is int? ? waitingChecks : this.waitingChecks,
      failedChecks: failedChecks ?? this.failedChecks,
      cancelledChecks: cancelledChecks is int?
          ? cancelledChecks
          : this.cancelledChecks,
      failingCheck: failingCheck is String? ? failingCheck : this.failingCheck,
      rows: rows ?? this.rows.map((e0) => e0.copyWith()).toList(),
    );
  }
}
