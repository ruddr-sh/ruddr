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
import '../reviews/review_checks_state.dart' as _iu4s6ksc;

/// One step of a job of Actions (S970).
abstract class ReviewCheckStep
    implements _isc.SerializableModel, _isc.ProtocolSerialization {
  ReviewCheckStep._({
    required this.number,
    required this.name,
    required this.state,
    this.startedAt,
    this.endedAt,
    this.runs,
    this.firstLine,
    this.lastLine,
  });

  factory ReviewCheckStep({
    required int number,
    required String name,
    required _iu4s6ksc.ReviewChecksState state,
    DateTime? startedAt,
    DateTime? endedAt,
    String? runs,
    int? firstLine,
    int? lastLine,
  }) = _ReviewCheckStepImpl;

  factory ReviewCheckStep.fromJson(Map<String, dynamic> jsonSerialization) {
    return ReviewCheckStep(
      number: jsonSerialization['number'] as int,
      name: jsonSerialization['name'] as String,
      state: _iu4s6ksc.ReviewChecksState.fromJson(
        (jsonSerialization['state'] as String),
      ),
      startedAt: jsonSerialization['startedAt'] == null
          ? null
          : _isc.DateTimeJsonExtension.fromJson(jsonSerialization['startedAt']),
      endedAt: jsonSerialization['endedAt'] == null
          ? null
          : _isc.DateTimeJsonExtension.fromJson(jsonSerialization['endedAt']),
      runs: jsonSerialization['runs'] as String?,
      firstLine: jsonSerialization['firstLine'] as int?,
      lastLine: jsonSerialization['lastLine'] as int?,
    );
  }

  /// GitHub's number of it: they grow, and may leave some out.
  int number;

  /// As GitHub names it.
  String name;

  _iu4s6ksc.ReviewChecksState state;

  /// When it began, in UTC; null while it waits its turn.
  DateTime? startedAt;

  /// When it ended, in UTC; null until then.
  DateTime? endedAt;

  /// The first line of what it runs, as its log's first line has it, its first
  /// 1000 characters at most; null for one that GitHub marks none of.
  String? runs;

  /// Its first line in the check's log, and its last, by their numbers there:
  /// null until the log is kept, for a step that no mark of GitHub's places,
  /// whose lines stand with the step before it, and for one whose lines
  /// aren't kept ([ReviewCheckLog.missingBytes]). One that failed ends at its
  /// error: a line between that and the next step's first is no step's.
  int? firstLine;

  int? lastLine;

  /// Returns a shallow copy of this [ReviewCheckStep]
  /// with some or all fields replaced by the given arguments.
  @_isc.useResult
  ReviewCheckStep copyWith({
    int? number,
    String? name,
    _iu4s6ksc.ReviewChecksState? state,
    DateTime? startedAt = const _isc.$UndefinedDateTime(),
    DateTime? endedAt = const _isc.$UndefinedDateTime(),
    String? runs,
    int? firstLine,
    int? lastLine,
  });
  @override
  Map<String, dynamic> toJson() {
    return {
      '__className__': 'ReviewCheckStep',
      'number': number,
      'name': name,
      'state': state.toJson(),
      if (startedAt != null) 'startedAt': startedAt?.toJson(),
      if (endedAt != null) 'endedAt': endedAt?.toJson(),
      if (runs != null) 'runs': runs,
      if (firstLine != null) 'firstLine': firstLine,
      if (lastLine != null) 'lastLine': lastLine,
    };
  }

  @override
  Map<String, dynamic> toJsonForProtocol() {
    return {
      '__className__': 'ReviewCheckStep',
      'number': number,
      'name': name,
      'state': state.toJson(),
      if (startedAt != null) 'startedAt': startedAt?.toJson(),
      if (endedAt != null) 'endedAt': endedAt?.toJson(),
      if (runs != null) 'runs': runs,
      if (firstLine != null) 'firstLine': firstLine,
      if (lastLine != null) 'lastLine': lastLine,
    };
  }

  @override
  String toString() {
    return _isc.SerializationManager.encode(this);
  }
}

class _Undefined {}

class _ReviewCheckStepImpl extends ReviewCheckStep {
  _ReviewCheckStepImpl({
    required int number,
    required String name,
    required _iu4s6ksc.ReviewChecksState state,
    DateTime? startedAt,
    DateTime? endedAt,
    String? runs,
    int? firstLine,
    int? lastLine,
  }) : super._(
         number: number,
         name: name,
         state: state,
         startedAt: startedAt,
         endedAt: endedAt,
         runs: runs,
         firstLine: firstLine,
         lastLine: lastLine,
       );

  /// Returns a shallow copy of this [ReviewCheckStep]
  /// with some or all fields replaced by the given arguments.
  @_isc.useResult
  @override
  ReviewCheckStep copyWith({
    int? number,
    String? name,
    _iu4s6ksc.ReviewChecksState? state,
    DateTime? startedAt = const _isc.$UndefinedDateTime(),
    DateTime? endedAt = const _isc.$UndefinedDateTime(),
    Object? runs = _Undefined,
    Object? firstLine = _Undefined,
    Object? lastLine = _Undefined,
  }) {
    return ReviewCheckStep(
      number: number ?? this.number,
      name: name ?? this.name,
      state: state ?? this.state,
      startedAt: startedAt is _isc.UndefinedSentinel
          ? this.startedAt
          : startedAt,
      endedAt: endedAt is _isc.UndefinedSentinel ? this.endedAt : endedAt,
      runs: runs is String? ? runs : this.runs,
      firstLine: firstLine is int? ? firstLine : this.firstLine,
      lastLine: lastLine is int? ? lastLine : this.lastLine,
    );
  }
}
