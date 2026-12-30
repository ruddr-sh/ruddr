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
import '../chats/run_ending.dart' as _i3gqi9xl;

/// The end of one thing an agent ran beside its turn (S976; design page 150,
/// *What a click opens*): a subagent's, or a command's it left running.
@_isc.immutable
abstract class RunEnd
    implements _isc.SerializableModel, _isc.ProtocolSerialization {
  const RunEnd._({
    required this.how,
    this.at,
    this.why,
    this.exitCode,
  });

  const factory RunEnd({
    required _i3gqi9xl.RunEnding how,
    DateTime? at,
    String? why,
    int? exitCode,
  }) = _RunEndImpl;

  factory RunEnd.fromJson(Map<String, dynamic> jsonSerialization) {
    return RunEnd(
      how: _i3gqi9xl.RunEnding.fromJson((jsonSerialization['how'] as String)),
      at: jsonSerialization['at'] == null
          ? null
          : _isc.DateTimeJsonExtension.fromJson(jsonSerialization['at']),
      why: jsonSerialization['why'] as String?,
      exitCode: jsonSerialization['exitCode'] as int?,
    );
  }

  final _i3gqi9xl.RunEnding how;

  /// When; null where that isn't told, as for what a restart cut.
  final DateTime? at;

  /// Why it failed, in its agent's words; null where it doesn't say.
  final String? why;

  /// The code a command ended with; null for a subagent, and where its agent
  /// doesn't tell it.
  final int? exitCode;

  /// Returns a shallow copy of this [RunEnd]
  /// with some or all fields replaced by the given arguments.
  @_isc.useResult
  RunEnd copyWith({
    _i3gqi9xl.RunEnding? how,
    DateTime? at = const _isc.$UndefinedDateTime(),
    String? why,
    int? exitCode,
  });
  @override
  bool operator ==(Object other) {
    return identical(
          other,
          this,
        ) ||
        other.runtimeType == runtimeType &&
            other is RunEnd &&
            (identical(
                  other.how,
                  how,
                ) ||
                other.how == how) &&
            (identical(
                  other.at,
                  at,
                ) ||
                other.at == at) &&
            (identical(
                  other.why,
                  why,
                ) ||
                other.why == why) &&
            (identical(
                  other.exitCode,
                  exitCode,
                ) ||
                other.exitCode == exitCode);
  }

  @override
  int get hashCode {
    return Object.hash(
      runtimeType,
      how,
      at,
      why,
      exitCode,
    );
  }

  @override
  Map<String, dynamic> toJson() {
    return {
      '__className__': 'RunEnd',
      'how': how.toJson(),
      if (at != null) 'at': at?.toJson(),
      if (why != null) 'why': why,
      if (exitCode != null) 'exitCode': exitCode,
    };
  }

  @override
  Map<String, dynamic> toJsonForProtocol() {
    return {
      '__className__': 'RunEnd',
      'how': how.toJson(),
      if (at != null) 'at': at?.toJson(),
      if (why != null) 'why': why,
      if (exitCode != null) 'exitCode': exitCode,
    };
  }

  @override
  String toString() {
    return _isc.SerializationManager.encode(this);
  }
}

class _Undefined {}

class _RunEndImpl extends RunEnd {
  const _RunEndImpl({
    required _i3gqi9xl.RunEnding how,
    DateTime? at,
    String? why,
    int? exitCode,
  }) : super._(
         how: how,
         at: at,
         why: why,
         exitCode: exitCode,
       );

  /// Returns a shallow copy of this [RunEnd]
  /// with some or all fields replaced by the given arguments.
  @_isc.useResult
  @override
  RunEnd copyWith({
    _i3gqi9xl.RunEnding? how,
    DateTime? at = const _isc.$UndefinedDateTime(),
    Object? why = _Undefined,
    Object? exitCode = _Undefined,
  }) {
    return RunEnd(
      how: how ?? this.how,
      at: at is _isc.UndefinedSentinel ? this.at : at,
      why: why is String? ? why : this.why,
      exitCode: exitCode is int? ? exitCode : this.exitCode,
    );
  }
}
