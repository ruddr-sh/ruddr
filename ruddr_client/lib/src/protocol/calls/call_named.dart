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
import '../calls/call_type.dart' as _i4n6rnb7;

/// One of the things a call stands for beside the one it names (S874;
/// CallView.also): a question of its page, or a reply on one, due with it.
abstract class CallNamed
    implements _isc.SerializableModel, _isc.ProtocolSerialization {
  CallNamed._({
    required this.type,
    required this.decisionId,
  });

  factory CallNamed({
    required _i4n6rnb7.CallType type,
    required int decisionId,
  }) = _CallNamedImpl;

  factory CallNamed.fromJson(Map<String, dynamic> jsonSerialization) {
    return CallNamed(
      type: _i4n6rnb7.CallType.fromJson((jsonSerialization['type'] as String)),
      decisionId: jsonSerialization['decisionId'] as int,
    );
  }

  /// `decision`, or `reply` for a reply on it, which waits until you read it.
  _i4n6rnb7.CallType type;

  int decisionId;

  /// Returns a shallow copy of this [CallNamed]
  /// with some or all fields replaced by the given arguments.
  @_isc.useResult
  CallNamed copyWith({
    _i4n6rnb7.CallType? type,
    int? decisionId,
  });
  @override
  Map<String, dynamic> toJson() {
    return {
      '__className__': 'CallNamed',
      'type': type.toJson(),
      'decisionId': decisionId,
    };
  }

  @override
  Map<String, dynamic> toJsonForProtocol() {
    return {
      '__className__': 'CallNamed',
      'type': type.toJson(),
      'decisionId': decisionId,
    };
  }

  @override
  String toString() {
    return _isc.SerializationManager.encode(this);
  }
}

class _CallNamedImpl extends CallNamed {
  _CallNamedImpl({
    required _i4n6rnb7.CallType type,
    required int decisionId,
  }) : super._(
         type: type,
         decisionId: decisionId,
       );

  /// Returns a shallow copy of this [CallNamed]
  /// with some or all fields replaced by the given arguments.
  @_isc.useResult
  @override
  CallNamed copyWith({
    _i4n6rnb7.CallType? type,
    int? decisionId,
  }) {
    return CallNamed(
      type: type ?? this.type,
      decisionId: decisionId ?? this.decisionId,
    );
  }
}
