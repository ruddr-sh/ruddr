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
import '../agents/send_fate_kind.dart' as _ikfjuln3;

/// What became of a message the app sent with its id (S307; startup.md, A
/// message is on its way until a caught-up server confirms or refuses
/// it): agents.sendFate's answer, asked once its chat is caught up.
abstract class SendFate
    implements _isc.SerializableModel, _isc.ProtocolSerialization {
  SendFate._({
    required this.kind,
    this.chatItemId,
    this.reason,
  });

  factory SendFate({
    required _ikfjuln3.SendFateKind kind,
    String? chatItemId,
    String? reason,
  }) = _SendFateImpl;

  factory SendFate.fromJson(Map<String, dynamic> jsonSerialization) {
    return SendFate(
      kind: _ikfjuln3.SendFateKind.fromJson(
        (jsonSerialization['kind'] as String),
      ),
      chatItemId: jsonSerialization['chatItemId'] as String?,
      reason: jsonSerialization['reason'] as String?,
    );
  }

  _ikfjuln3.SendFateKind kind;

  /// typed: the chat item its own line became.
  String? chatItemId;

  /// refused: why the server refused it.
  String? reason;

  /// Returns a shallow copy of this [SendFate]
  /// with some or all fields replaced by the given arguments.
  @_isc.useResult
  SendFate copyWith({
    _ikfjuln3.SendFateKind? kind,
    String? chatItemId,
    String? reason,
  });
  @override
  Map<String, dynamic> toJson() {
    return {
      '__className__': 'SendFate',
      'kind': kind.toJson(),
      if (chatItemId != null) 'chatItemId': chatItemId,
      if (reason != null) 'reason': reason,
    };
  }

  @override
  Map<String, dynamic> toJsonForProtocol() {
    return {
      '__className__': 'SendFate',
      'kind': kind.toJson(),
      if (chatItemId != null) 'chatItemId': chatItemId,
      if (reason != null) 'reason': reason,
    };
  }

  @override
  String toString() {
    return _isc.SerializationManager.encode(this);
  }
}

class _Undefined {}

class _SendFateImpl extends SendFate {
  _SendFateImpl({
    required _ikfjuln3.SendFateKind kind,
    String? chatItemId,
    String? reason,
  }) : super._(
         kind: kind,
         chatItemId: chatItemId,
         reason: reason,
       );

  /// Returns a shallow copy of this [SendFate]
  /// with some or all fields replaced by the given arguments.
  @_isc.useResult
  @override
  SendFate copyWith({
    _ikfjuln3.SendFateKind? kind,
    Object? chatItemId = _Undefined,
    Object? reason = _Undefined,
  }) {
    return SendFate(
      kind: kind ?? this.kind,
      chatItemId: chatItemId is String? ? chatItemId : this.chatItemId,
      reason: reason is String? ? reason : this.reason,
    );
  }
}
