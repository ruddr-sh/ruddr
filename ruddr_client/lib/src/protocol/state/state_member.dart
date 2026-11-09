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

/// A member on a block of the state (quiet.md, One under the header at a
/// time): its name in the writer's team, as `--who` named it, and the chat
/// that name was when the block was written, whose avatar it shows.
abstract class StateMember
    implements _isc.SerializableModel, _isc.ProtocolSerialization {
  StateMember._({
    required this.name,
    required this.chatId,
  });

  factory StateMember({
    required String name,
    required int chatId,
  }) = _StateMemberImpl;

  factory StateMember.fromJson(Map<String, dynamic> jsonSerialization) {
    return StateMember(
      name: jsonSerialization['name'] as String,
      chatId: jsonSerialization['chatId'] as int,
    );
  }

  String name;

  int chatId;

  /// Returns a shallow copy of this [StateMember]
  /// with some or all fields replaced by the given arguments.
  @_isc.useResult
  StateMember copyWith({
    String? name,
    int? chatId,
  });
  @override
  Map<String, dynamic> toJson() {
    return {
      '__className__': 'StateMember',
      'name': name,
      'chatId': chatId,
    };
  }

  @override
  Map<String, dynamic> toJsonForProtocol() {
    return {
      '__className__': 'StateMember',
      'name': name,
      'chatId': chatId,
    };
  }

  @override
  String toString() {
    return _isc.SerializationManager.encode(this);
  }
}

class _StateMemberImpl extends StateMember {
  _StateMemberImpl({
    required String name,
    required int chatId,
  }) : super._(
         name: name,
         chatId: chatId,
       );

  /// Returns a shallow copy of this [StateMember]
  /// with some or all fields replaced by the given arguments.
  @_isc.useResult
  @override
  StateMember copyWith({
    String? name,
    int? chatId,
  }) {
    return StateMember(
      name: name ?? this.name,
      chatId: chatId ?? this.chatId,
    );
  }
}
