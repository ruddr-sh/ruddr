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
import '../units/wake_kind.dart' as _iiqwh2v0;

/// An agent's ask to be woken (S157): once a land of a unit of its team
/// ends, another agent rests, a set time comes (S297), or a try it asked
/// for ends (S679). It fires once, in the transaction of what fires it: its
/// line is owed to the agent that asked as a unit's line is, and goes in
/// once, typed as a line of a `<ruddr-watch>` message. One the server
/// writes itself, that the code of a review of the agent's can't be read
/// (S712), is fired as it's written.
abstract class WakeAsk
    implements _isc.SerializableModel, _isc.ProtocolSerialization {
  WakeAsk._({
    this.id,
    required this.chatId,
    required this.kind,
    this.unitId,
    this.restChatId,
    required this.target,
    this.wakesAt,
    required this.at,
    this.line,
    this.firedAt,
    this.toldAt,
    this.droppedAt,
  });

  factory WakeAsk({
    int? id,
    required int chatId,
    required _iiqwh2v0.WakeKind kind,
    int? unitId,
    int? restChatId,
    required String target,
    DateTime? wakesAt,
    required DateTime at,
    String? line,
    DateTime? firedAt,
    DateTime? toldAt,
    DateTime? droppedAt,
  }) = _WakeAskImpl;

  factory WakeAsk.fromJson(Map<String, dynamic> jsonSerialization) {
    return WakeAsk(
      id: jsonSerialization['id'] as int?,
      chatId: jsonSerialization['chatId'] as int,
      kind: _iiqwh2v0.WakeKind.fromJson((jsonSerialization['kind'] as String)),
      unitId: jsonSerialization['unitId'] as int?,
      restChatId: jsonSerialization['restChatId'] as int?,
      target: jsonSerialization['target'] as String,
      wakesAt: jsonSerialization['wakesAt'] == null
          ? null
          : _isc.DateTimeJsonExtension.fromJson(jsonSerialization['wakesAt']),
      at: _isc.DateTimeJsonExtension.fromJson(jsonSerialization['at']),
      line: jsonSerialization['line'] as String?,
      firedAt: jsonSerialization['firedAt'] == null
          ? null
          : _isc.DateTimeJsonExtension.fromJson(jsonSerialization['firedAt']),
      toldAt: jsonSerialization['toldAt'] == null
          ? null
          : _isc.DateTimeJsonExtension.fromJson(jsonSerialization['toldAt']),
      droppedAt: jsonSerialization['droppedAt'] == null
          ? null
          : _isc.DateTimeJsonExtension.fromJson(jsonSerialization['droppedAt']),
    );
  }

  /// The database id, set if the object has been inserted into the
  /// database or if it has been fetched from the database. Otherwise,
  /// the id will be null.
  int? id;

  /// The chat whose agent asked, the one it wakes.
  int chatId;

  _iiqwh2v0.WakeKind kind;

  /// A land's: the unit whose land it waits for.
  int? unitId;

  /// A rest's: the chat whose agent it waits for to rest.
  int? restChatId;

  /// What it waits for as the ask named it: the unit's name, as `S154`,
  /// the agent's, as `reviewer` or `chat:12`, the time's, as `11:00`, or
  /// the try's, as `try 12`; a review's, its topic (S712).
  String target;

  /// A time's: when it fires (S297).
  DateTime? wakesAt;

  DateTime at;

  /// Its line once it fired, as `wake w3 · S154 landed as f79b83e`; null
  /// while it waits.
  String? line;

  DateTime? firedAt;

  /// When its line went in, typed and taken by hc; null while it's owed.
  DateTime? toldAt;

  /// When its agent dropped it, before it fired (S297): it waits no more,
  /// and its row stays, so a stall can name it as the wait that ended
  /// then. Null for one never dropped.
  DateTime? droppedAt;

  /// Returns a shallow copy of this [WakeAsk]
  /// with some or all fields replaced by the given arguments.
  @_isc.useResult
  WakeAsk copyWith({
    int? id,
    int? chatId,
    _iiqwh2v0.WakeKind? kind,
    int? unitId,
    int? restChatId,
    String? target,
    DateTime? wakesAt = const _isc.$UndefinedDateTime(),
    DateTime? at,
    String? line,
    DateTime? firedAt = const _isc.$UndefinedDateTime(),
    DateTime? toldAt = const _isc.$UndefinedDateTime(),
    DateTime? droppedAt = const _isc.$UndefinedDateTime(),
  });
  @override
  Map<String, dynamic> toJson() {
    return {
      '__className__': 'WakeAsk',
      if (id != null) 'id': id,
      'chatId': chatId,
      'kind': kind.toJson(),
      if (unitId != null) 'unitId': unitId,
      if (restChatId != null) 'restChatId': restChatId,
      'target': target,
      if (wakesAt != null) 'wakesAt': wakesAt?.toJson(),
      'at': at.toJson(),
      if (line != null) 'line': line,
      if (firedAt != null) 'firedAt': firedAt?.toJson(),
      if (toldAt != null) 'toldAt': toldAt?.toJson(),
      if (droppedAt != null) 'droppedAt': droppedAt?.toJson(),
    };
  }

  @override
  Map<String, dynamic> toJsonForProtocol() {
    return {
      '__className__': 'WakeAsk',
      if (id != null) 'id': id,
      'chatId': chatId,
      'kind': kind.toJson(),
      if (unitId != null) 'unitId': unitId,
      if (restChatId != null) 'restChatId': restChatId,
      'target': target,
      if (wakesAt != null) 'wakesAt': wakesAt?.toJson(),
      'at': at.toJson(),
      if (line != null) 'line': line,
      if (firedAt != null) 'firedAt': firedAt?.toJson(),
      if (toldAt != null) 'toldAt': toldAt?.toJson(),
      if (droppedAt != null) 'droppedAt': droppedAt?.toJson(),
    };
  }

  @override
  String toString() {
    return _isc.SerializationManager.encode(this);
  }
}

class _Undefined {}

class _WakeAskImpl extends WakeAsk {
  _WakeAskImpl({
    int? id,
    required int chatId,
    required _iiqwh2v0.WakeKind kind,
    int? unitId,
    int? restChatId,
    required String target,
    DateTime? wakesAt,
    required DateTime at,
    String? line,
    DateTime? firedAt,
    DateTime? toldAt,
    DateTime? droppedAt,
  }) : super._(
         id: id,
         chatId: chatId,
         kind: kind,
         unitId: unitId,
         restChatId: restChatId,
         target: target,
         wakesAt: wakesAt,
         at: at,
         line: line,
         firedAt: firedAt,
         toldAt: toldAt,
         droppedAt: droppedAt,
       );

  /// Returns a shallow copy of this [WakeAsk]
  /// with some or all fields replaced by the given arguments.
  @_isc.useResult
  @override
  WakeAsk copyWith({
    Object? id = _Undefined,
    int? chatId,
    _iiqwh2v0.WakeKind? kind,
    Object? unitId = _Undefined,
    Object? restChatId = _Undefined,
    String? target,
    DateTime? wakesAt = const _isc.$UndefinedDateTime(),
    DateTime? at,
    Object? line = _Undefined,
    DateTime? firedAt = const _isc.$UndefinedDateTime(),
    DateTime? toldAt = const _isc.$UndefinedDateTime(),
    DateTime? droppedAt = const _isc.$UndefinedDateTime(),
  }) {
    return WakeAsk(
      id: id is int? ? id : this.id,
      chatId: chatId ?? this.chatId,
      kind: kind ?? this.kind,
      unitId: unitId is int? ? unitId : this.unitId,
      restChatId: restChatId is int? ? restChatId : this.restChatId,
      target: target ?? this.target,
      wakesAt: wakesAt is _isc.UndefinedSentinel ? this.wakesAt : wakesAt,
      at: at ?? this.at,
      line: line is String? ? line : this.line,
      firedAt: firedAt is _isc.UndefinedSentinel ? this.firedAt : firedAt,
      toldAt: toldAt is _isc.UndefinedSentinel ? this.toldAt : toldAt,
      droppedAt: droppedAt is _isc.UndefinedSentinel
          ? this.droppedAt
          : droppedAt,
    );
  }
}
