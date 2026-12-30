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

/// The role a chat takes at its agent's next launch (S133; SPEC §19):
/// set as you give it a role after it's made, kept until that launch is in.
@_isc.immutable
abstract class TakenRole
    implements _isc.SerializableModel, _isc.ProtocolSerialization {
  const TakenRole._({this.role});

  const factory TakenRole({String? role}) = _TakenRoleImpl;

  factory TakenRole.fromJson(Map<String, dynamic> jsonSerialization) {
    return TakenRole(role: jsonSerialization['role'] as String?);
  }

  /// The role's name, or null for no role.
  final String? role;

  /// Returns a shallow copy of this [TakenRole]
  /// with some or all fields replaced by the given arguments.
  @_isc.useResult
  TakenRole copyWith({String? role});
  @override
  bool operator ==(Object other) {
    return identical(
          other,
          this,
        ) ||
        other.runtimeType == runtimeType &&
            other is TakenRole &&
            (identical(
                  other.role,
                  role,
                ) ||
                other.role == role);
  }

  @override
  int get hashCode {
    return Object.hash(
      runtimeType,
      role,
    );
  }

  @override
  Map<String, dynamic> toJson() {
    return {
      '__className__': 'TakenRole',
      if (role != null) 'role': role,
    };
  }

  @override
  Map<String, dynamic> toJsonForProtocol() {
    return {
      '__className__': 'TakenRole',
      if (role != null) 'role': role,
    };
  }

  @override
  String toString() {
    return _isc.SerializationManager.encode(this);
  }
}

class _Undefined {}

class _TakenRoleImpl extends TakenRole {
  const _TakenRoleImpl({String? role}) : super._(role: role);

  /// Returns a shallow copy of this [TakenRole]
  /// with some or all fields replaced by the given arguments.
  @_isc.useResult
  @override
  TakenRole copyWith({Object? role = _Undefined}) {
    return TakenRole(role: role is String? ? role : this.role);
  }
}
