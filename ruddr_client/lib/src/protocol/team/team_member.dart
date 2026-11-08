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

/// One member of a coordinator's team, on the coordinator's row (SPEC §19,
/// §20): its chat and its name in the team.
abstract class TeamMember
    implements _isc.SerializableModel, _isc.ProtocolSerialization {
  TeamMember._({
    required this.chatId,
    required this.name,
  });

  factory TeamMember({
    required int chatId,
    required String name,
  }) = _TeamMemberImpl;

  factory TeamMember.fromJson(Map<String, dynamic> jsonSerialization) {
    return TeamMember(
      chatId: jsonSerialization['chatId'] as int,
      name: jsonSerialization['name'] as String,
    );
  }

  int chatId;

  String name;

  /// Returns a shallow copy of this [TeamMember]
  /// with some or all fields replaced by the given arguments.
  @_isc.useResult
  TeamMember copyWith({
    int? chatId,
    String? name,
  });
  @override
  Map<String, dynamic> toJson() {
    return {
      '__className__': 'TeamMember',
      'chatId': chatId,
      'name': name,
    };
  }

  @override
  Map<String, dynamic> toJsonForProtocol() {
    return {
      '__className__': 'TeamMember',
      'chatId': chatId,
      'name': name,
    };
  }

  @override
  String toString() {
    return _isc.SerializationManager.encode(this);
  }
}

class _TeamMemberImpl extends TeamMember {
  _TeamMemberImpl({
    required int chatId,
    required String name,
  }) : super._(
         chatId: chatId,
         name: name,
       );

  /// Returns a shallow copy of this [TeamMember]
  /// with some or all fields replaced by the given arguments.
  @_isc.useResult
  @override
  TeamMember copyWith({
    int? chatId,
    String? name,
  }) {
    return TeamMember(
      chatId: chatId ?? this.chatId,
      name: name ?? this.name,
    );
  }
}
