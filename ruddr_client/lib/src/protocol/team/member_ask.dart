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

/// A member's Allow? or stop (S55), which reaches its coordinator first:
/// one per item, keyed as its call is (S51), with what its line says, when
/// that line went into the coordinator's agent, and its forward to you.
abstract class MemberAsk
    implements _isc.SerializableModel, _isc.ProtocolSerialization {
  MemberAsk._({
    this.id,
    required this.chatId,
    required this.coordinatorChatId,
    required this.type,
    required this.item,
    this.approvalId,
    required this.what,
    required this.at,
    this.toldAt,
    this.forward,
    this.forwardedAt,
  });

  factory MemberAsk({
    int? id,
    required int chatId,
    required int coordinatorChatId,
    required _i4n6rnb7.CallType type,
    required String item,
    String? approvalId,
    required String what,
    required DateTime at,
    DateTime? toldAt,
    String? forward,
    DateTime? forwardedAt,
  }) = _MemberAskImpl;

  factory MemberAsk.fromJson(Map<String, dynamic> jsonSerialization) {
    return MemberAsk(
      id: jsonSerialization['id'] as int?,
      chatId: jsonSerialization['chatId'] as int,
      coordinatorChatId: jsonSerialization['coordinatorChatId'] as int,
      type: _i4n6rnb7.CallType.fromJson((jsonSerialization['type'] as String)),
      item: jsonSerialization['item'] as String,
      approvalId: jsonSerialization['approvalId'] as String?,
      what: jsonSerialization['what'] as String,
      at: _isc.DateTimeJsonExtension.fromJson(jsonSerialization['at']),
      toldAt: jsonSerialization['toldAt'] == null
          ? null
          : _isc.DateTimeJsonExtension.fromJson(jsonSerialization['toldAt']),
      forward: jsonSerialization['forward'] as String?,
      forwardedAt: jsonSerialization['forwardedAt'] == null
          ? null
          : _isc.DateTimeJsonExtension.fromJson(
              jsonSerialization['forwardedAt'],
            ),
    );
  }

  /// The database id, set if the object has been inserted into the
  /// database or if it has been fetched from the database. Otherwise,
  /// the id will be null.
  int? id;

  /// The member's chat.
  int chatId;

  /// Its coordinator's chat, which its line goes to.
  int coordinatorChatId;

  _i4n6rnb7.CallType type;

  /// As its call's: the Allow?'s id, or the stop's episode.
  String item;

  String? approvalId;

  /// What its line says it asks: the Allow?'s tool and its card's summary,
  /// or why it stopped.
  String what;

  /// When the server first saw it.
  DateTime at;

  /// When its line went into the coordinator's agent: given by its watch,
  /// or typed in and taken by hc. Null while it's owed.
  DateTime? toldAt;

  /// Why it's in Needs you: the coordinator's note, or the server's reason
  /// when the coordinator wasn't running; null while it isn't.
  String? forward;

  DateTime? forwardedAt;

  /// Returns a shallow copy of this [MemberAsk]
  /// with some or all fields replaced by the given arguments.
  @_isc.useResult
  MemberAsk copyWith({
    int? id,
    int? chatId,
    int? coordinatorChatId,
    _i4n6rnb7.CallType? type,
    String? item,
    String? approvalId,
    String? what,
    DateTime? at,
    DateTime? toldAt = const _isc.$UndefinedDateTime(),
    String? forward,
    DateTime? forwardedAt = const _isc.$UndefinedDateTime(),
  });
  @override
  Map<String, dynamic> toJson() {
    return {
      '__className__': 'MemberAsk',
      if (id != null) 'id': id,
      'chatId': chatId,
      'coordinatorChatId': coordinatorChatId,
      'type': type.toJson(),
      'item': item,
      if (approvalId != null) 'approvalId': approvalId,
      'what': what,
      'at': at.toJson(),
      if (toldAt != null) 'toldAt': toldAt?.toJson(),
      if (forward != null) 'forward': forward,
      if (forwardedAt != null) 'forwardedAt': forwardedAt?.toJson(),
    };
  }

  @override
  Map<String, dynamic> toJsonForProtocol() {
    return {
      '__className__': 'MemberAsk',
      if (id != null) 'id': id,
      'chatId': chatId,
      'coordinatorChatId': coordinatorChatId,
      'type': type.toJson(),
      'item': item,
      if (approvalId != null) 'approvalId': approvalId,
      'what': what,
      'at': at.toJson(),
      if (toldAt != null) 'toldAt': toldAt?.toJson(),
      if (forward != null) 'forward': forward,
      if (forwardedAt != null) 'forwardedAt': forwardedAt?.toJson(),
    };
  }

  @override
  String toString() {
    return _isc.SerializationManager.encode(this);
  }
}

class _Undefined {}

class _MemberAskImpl extends MemberAsk {
  _MemberAskImpl({
    int? id,
    required int chatId,
    required int coordinatorChatId,
    required _i4n6rnb7.CallType type,
    required String item,
    String? approvalId,
    required String what,
    required DateTime at,
    DateTime? toldAt,
    String? forward,
    DateTime? forwardedAt,
  }) : super._(
         id: id,
         chatId: chatId,
         coordinatorChatId: coordinatorChatId,
         type: type,
         item: item,
         approvalId: approvalId,
         what: what,
         at: at,
         toldAt: toldAt,
         forward: forward,
         forwardedAt: forwardedAt,
       );

  /// Returns a shallow copy of this [MemberAsk]
  /// with some or all fields replaced by the given arguments.
  @_isc.useResult
  @override
  MemberAsk copyWith({
    Object? id = _Undefined,
    int? chatId,
    int? coordinatorChatId,
    _i4n6rnb7.CallType? type,
    String? item,
    Object? approvalId = _Undefined,
    String? what,
    DateTime? at,
    DateTime? toldAt = const _isc.$UndefinedDateTime(),
    Object? forward = _Undefined,
    DateTime? forwardedAt = const _isc.$UndefinedDateTime(),
  }) {
    return MemberAsk(
      id: id is int? ? id : this.id,
      chatId: chatId ?? this.chatId,
      coordinatorChatId: coordinatorChatId ?? this.coordinatorChatId,
      type: type ?? this.type,
      item: item ?? this.item,
      approvalId: approvalId is String? ? approvalId : this.approvalId,
      what: what ?? this.what,
      at: at ?? this.at,
      toldAt: toldAt is _isc.UndefinedSentinel ? this.toldAt : toldAt,
      forward: forward is String? ? forward : this.forward,
      forwardedAt: forwardedAt is _isc.UndefinedSentinel
          ? this.forwardedAt
          : forwardedAt,
    );
  }
}
