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

/// One pause of a chat's agent (SPEC §21): when it paused, and when the
/// resumed agent joined the chat. Its chat's lines "Paused" and "Resumed",
/// and its coordinator's, come from it. A row with no content.
abstract class ChatPause
    implements _isc.SerializableModel, _isc.ProtocolSerialization {
  ChatPause._({
    this.id,
    required this.chatId,
    required this.pausedAt,
    this.resumedAt,
    this.reason,
  });

  factory ChatPause({
    int? id,
    required int chatId,
    required DateTime pausedAt,
    DateTime? resumedAt,
    String? reason,
  }) = _ChatPauseImpl;

  factory ChatPause.fromJson(Map<String, dynamic> jsonSerialization) {
    return ChatPause(
      id: jsonSerialization['id'] as int?,
      chatId: jsonSerialization['chatId'] as int,
      pausedAt: _isc.DateTimeJsonExtension.fromJson(
        jsonSerialization['pausedAt'],
      ),
      resumedAt: jsonSerialization['resumedAt'] == null
          ? null
          : _isc.DateTimeJsonExtension.fromJson(jsonSerialization['resumedAt']),
      reason: jsonSerialization['reason'] as String?,
    );
  }

  /// The database id, set if the object has been inserted into the
  /// database or if it has been fetched from the database. Otherwise,
  /// the id will be null.
  int? id;

  int chatId;

  DateTime pausedAt;

  DateTime? resumedAt;

  /// hc's reason for the terminal it lost, when a restart made the pause
  /// (S233; startup.md, The agents after a restart): `stopped_by_restart`,
  /// `host_shutdown`, `holder_lost` or `server_stop`; null for every other
  /// pause, and for a terminal hc no longer listed.
  String? reason;

  /// Returns a shallow copy of this [ChatPause]
  /// with some or all fields replaced by the given arguments.
  @_isc.useResult
  ChatPause copyWith({
    int? id,
    int? chatId,
    DateTime? pausedAt,
    DateTime? resumedAt = const _isc.$UndefinedDateTime(),
    String? reason,
  });
  @override
  Map<String, dynamic> toJson() {
    return {
      '__className__': 'ChatPause',
      if (id != null) 'id': id,
      'chatId': chatId,
      'pausedAt': pausedAt.toJson(),
      if (resumedAt != null) 'resumedAt': resumedAt?.toJson(),
      if (reason != null) 'reason': reason,
    };
  }

  @override
  Map<String, dynamic> toJsonForProtocol() {
    return {
      '__className__': 'ChatPause',
      if (id != null) 'id': id,
      'chatId': chatId,
      'pausedAt': pausedAt.toJson(),
      if (resumedAt != null) 'resumedAt': resumedAt?.toJson(),
      if (reason != null) 'reason': reason,
    };
  }

  @override
  String toString() {
    return _isc.SerializationManager.encode(this);
  }
}

class _Undefined {}

class _ChatPauseImpl extends ChatPause {
  _ChatPauseImpl({
    int? id,
    required int chatId,
    required DateTime pausedAt,
    DateTime? resumedAt,
    String? reason,
  }) : super._(
         id: id,
         chatId: chatId,
         pausedAt: pausedAt,
         resumedAt: resumedAt,
         reason: reason,
       );

  /// Returns a shallow copy of this [ChatPause]
  /// with some or all fields replaced by the given arguments.
  @_isc.useResult
  @override
  ChatPause copyWith({
    Object? id = _Undefined,
    int? chatId,
    DateTime? pausedAt,
    DateTime? resumedAt = const _isc.$UndefinedDateTime(),
    Object? reason = _Undefined,
  }) {
    return ChatPause(
      id: id is int? ? id : this.id,
      chatId: chatId ?? this.chatId,
      pausedAt: pausedAt ?? this.pausedAt,
      resumedAt: resumedAt is _isc.UndefinedSentinel
          ? this.resumedAt
          : resumedAt,
      reason: reason is String? ? reason : this.reason,
    );
  }
}
