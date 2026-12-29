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

/// One Start fresh of a chat's agent (S101; agents.md, Start fresh): a new
/// session in the same chat, its line in the chat's history, and in its
/// coordinator's for a member, who is owed a line of the watch saying so.
/// Undo takes it away.
abstract class ChatFresh
    implements _isc.SerializableModel, _isc.ProtocolSerialization {
  ChatFresh._({
    this.id,
    required this.chatId,
    required this.at,
    this.fromSession,
    this.toldAt,
  });

  factory ChatFresh({
    int? id,
    required int chatId,
    required DateTime at,
    String? fromSession,
    DateTime? toldAt,
  }) = _ChatFreshImpl;

  factory ChatFresh.fromJson(Map<String, dynamic> jsonSerialization) {
    return ChatFresh(
      id: jsonSerialization['id'] as int?,
      chatId: jsonSerialization['chatId'] as int,
      at: _isc.DateTimeJsonExtension.fromJson(jsonSerialization['at']),
      fromSession: jsonSerialization['fromSession'] as String?,
      toldAt: jsonSerialization['toldAt'] == null
          ? null
          : _isc.DateTimeJsonExtension.fromJson(jsonSerialization['toldAt']),
    );
  }

  /// The database id, set if the object has been inserted into the
  /// database or if it has been fetched from the database. Otherwise,
  /// the id will be null.
  int? id;

  int chatId;

  /// When the new session's agent came in, in UTC.
  DateTime at;

  /// The session Undo resumes: the one it left, or, where nothing was said
  /// in that one, what the Start fresh before it left; empty for neither
  /// (S770). Null for one its role or its routine started, with no Undo.
  String? fromSession;

  /// When its line went into its coordinator's agent, typed in; null
  /// while it's owed, and for a chat of no team. [at] for
  /// one its role started (S125), which owes its coordinator none.
  DateTime? toldAt;

  /// Returns a shallow copy of this [ChatFresh]
  /// with some or all fields replaced by the given arguments.
  @_isc.useResult
  ChatFresh copyWith({
    int? id,
    int? chatId,
    DateTime? at,
    String? fromSession,
    DateTime? toldAt = const _isc.$UndefinedDateTime(),
  });
  @override
  Map<String, dynamic> toJson() {
    return {
      '__className__': 'ChatFresh',
      if (id != null) 'id': id,
      'chatId': chatId,
      'at': at.toJson(),
      if (fromSession != null) 'fromSession': fromSession,
      if (toldAt != null) 'toldAt': toldAt?.toJson(),
    };
  }

  @override
  Map<String, dynamic> toJsonForProtocol() {
    return {
      '__className__': 'ChatFresh',
      if (id != null) 'id': id,
      'chatId': chatId,
      'at': at.toJson(),
      if (fromSession != null) 'fromSession': fromSession,
      if (toldAt != null) 'toldAt': toldAt?.toJson(),
    };
  }

  @override
  String toString() {
    return _isc.SerializationManager.encode(this);
  }
}

class _Undefined {}

class _ChatFreshImpl extends ChatFresh {
  _ChatFreshImpl({
    int? id,
    required int chatId,
    required DateTime at,
    String? fromSession,
    DateTime? toldAt,
  }) : super._(
         id: id,
         chatId: chatId,
         at: at,
         fromSession: fromSession,
         toldAt: toldAt,
       );

  /// Returns a shallow copy of this [ChatFresh]
  /// with some or all fields replaced by the given arguments.
  @_isc.useResult
  @override
  ChatFresh copyWith({
    Object? id = _Undefined,
    int? chatId,
    DateTime? at,
    Object? fromSession = _Undefined,
    DateTime? toldAt = const _isc.$UndefinedDateTime(),
  }) {
    return ChatFresh(
      id: id is int? ? id : this.id,
      chatId: chatId ?? this.chatId,
      at: at ?? this.at,
      fromSession: fromSession is String? ? fromSession : this.fromSession,
      toldAt: toldAt is _isc.UndefinedSentinel ? this.toldAt : toldAt,
    );
  }
}
