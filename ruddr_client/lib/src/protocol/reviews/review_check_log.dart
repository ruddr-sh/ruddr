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
import '../reviews/review_check_log_state.dart' as _ix5kl3d1;

/// How a check's log stands (S970).
abstract class ReviewCheckLog
    implements _isc.SerializableModel, _isc.ProtocolSerialization {
  ReviewCheckLog._({
    required this.state,
    this.firstLine,
    this.lastLine,
    this.missingBytes,
    this.keptDays,
  });

  factory ReviewCheckLog({
    required _ix5kl3d1.ReviewCheckLogState state,
    int? firstLine,
    int? lastLine,
    int? missingBytes,
    int? keptDays,
  }) = _ReviewCheckLogImpl;

  factory ReviewCheckLog.fromJson(Map<String, dynamic> jsonSerialization) {
    return ReviewCheckLog(
      state: _ix5kl3d1.ReviewCheckLogState.fromJson(
        (jsonSerialization['state'] as String),
      ),
      firstLine: jsonSerialization['firstLine'] as int?,
      lastLine: jsonSerialization['lastLine'] as int?,
      missingBytes: jsonSerialization['missingBytes'] as int?,
      keptDays: jsonSerialization['keptDays'] as int?,
    );
  }

  _ix5kl3d1.ReviewCheckLogState state;

  /// Of one that's kept: the numbers of its first line kept, 1 unless it was
  /// too long to keep whole, and of its last. An empty log has a last of 0.
  int? firstLine;

  int? lastLine;

  /// How many bytes of its start aren't kept: null for one kept whole.
  int? missingBytes;

  /// Of one that's gone: for how many days its repository keeps its logs, as
  /// it's set now; null where GitHub doesn't let you read that.
  int? keptDays;

  /// Returns a shallow copy of this [ReviewCheckLog]
  /// with some or all fields replaced by the given arguments.
  @_isc.useResult
  ReviewCheckLog copyWith({
    _ix5kl3d1.ReviewCheckLogState? state,
    int? firstLine,
    int? lastLine,
    int? missingBytes,
    int? keptDays,
  });
  @override
  Map<String, dynamic> toJson() {
    return {
      '__className__': 'ReviewCheckLog',
      'state': state.toJson(),
      if (firstLine != null) 'firstLine': firstLine,
      if (lastLine != null) 'lastLine': lastLine,
      if (missingBytes != null) 'missingBytes': missingBytes,
      if (keptDays != null) 'keptDays': keptDays,
    };
  }

  @override
  Map<String, dynamic> toJsonForProtocol() {
    return {
      '__className__': 'ReviewCheckLog',
      'state': state.toJson(),
      if (firstLine != null) 'firstLine': firstLine,
      if (lastLine != null) 'lastLine': lastLine,
      if (missingBytes != null) 'missingBytes': missingBytes,
      if (keptDays != null) 'keptDays': keptDays,
    };
  }

  @override
  String toString() {
    return _isc.SerializationManager.encode(this);
  }
}

class _Undefined {}

class _ReviewCheckLogImpl extends ReviewCheckLog {
  _ReviewCheckLogImpl({
    required _ix5kl3d1.ReviewCheckLogState state,
    int? firstLine,
    int? lastLine,
    int? missingBytes,
    int? keptDays,
  }) : super._(
         state: state,
         firstLine: firstLine,
         lastLine: lastLine,
         missingBytes: missingBytes,
         keptDays: keptDays,
       );

  /// Returns a shallow copy of this [ReviewCheckLog]
  /// with some or all fields replaced by the given arguments.
  @_isc.useResult
  @override
  ReviewCheckLog copyWith({
    _ix5kl3d1.ReviewCheckLogState? state,
    Object? firstLine = _Undefined,
    Object? lastLine = _Undefined,
    Object? missingBytes = _Undefined,
    Object? keptDays = _Undefined,
  }) {
    return ReviewCheckLog(
      state: state ?? this.state,
      firstLine: firstLine is int? ? firstLine : this.firstLine,
      lastLine: lastLine is int? ? lastLine : this.lastLine,
      missingBytes: missingBytes is int? ? missingBytes : this.missingBytes,
      keptDays: keptDays is int? ? keptDays : this.keptDays,
    );
  }
}
