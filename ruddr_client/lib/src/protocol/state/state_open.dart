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

/// A time you opened a chat's state (S87; `ruddr savings`): each time
/// the app tells the state seen as it opens (`state.seen`, `opened`),
/// one row;
/// a second within a minute for the same chat counts once, the first's
/// row taking the items it read. Kept a year, then trimmed. It holds no
/// message's text.
abstract class StateOpen
    implements _isc.SerializableModel, _isc.ProtocolSerialization {
  StateOpen._({
    this.id,
    required this.chatId,
    required this.at,
    required this.items,
    this.contextTokens,
  });

  factory StateOpen({
    int? id,
    required int chatId,
    required DateTime at,
    required int items,
    int? contextTokens,
  }) = _StateOpenImpl;

  factory StateOpen.fromJson(Map<String, dynamic> jsonSerialization) {
    return StateOpen(
      id: jsonSerialization['id'] as int?,
      chatId: jsonSerialization['chatId'] as int,
      at: _isc.DateTimeJsonExtension.fromJson(jsonSerialization['at']),
      items: jsonSerialization['items'] as int,
      contextTokens: jsonSerialization['contextTokens'] as int?,
    );
  }

  /// The database id, set if the object has been inserted into the
  /// database or if it has been fetched from the database. Otherwise,
  /// the id will be null.
  int? id;

  int chatId;

  /// When it opened, by the server's clock, in UTC.
  DateTime at;

  /// How many of its items you read in it: those it showed with
  /// something new since you last read them.
  int items;

  /// The chat's context tokens then, as its row reads them from its
  /// transcript: what a question to its agent, instead, would have had
  /// it read again. Null when its row had none.
  int? contextTokens;

  /// Returns a shallow copy of this [StateOpen]
  /// with some or all fields replaced by the given arguments.
  @_isc.useResult
  StateOpen copyWith({
    int? id,
    int? chatId,
    DateTime? at,
    int? items,
    int? contextTokens,
  });
  @override
  Map<String, dynamic> toJson() {
    return {
      '__className__': 'StateOpen',
      if (id != null) 'id': id,
      'chatId': chatId,
      'at': at.toJson(),
      'items': items,
      if (contextTokens != null) 'contextTokens': contextTokens,
    };
  }

  @override
  Map<String, dynamic> toJsonForProtocol() {
    return {
      '__className__': 'StateOpen',
      if (id != null) 'id': id,
      'chatId': chatId,
      'at': at.toJson(),
      'items': items,
      if (contextTokens != null) 'contextTokens': contextTokens,
    };
  }

  @override
  String toString() {
    return _isc.SerializationManager.encode(this);
  }
}

class _Undefined {}

class _StateOpenImpl extends StateOpen {
  _StateOpenImpl({
    int? id,
    required int chatId,
    required DateTime at,
    required int items,
    int? contextTokens,
  }) : super._(
         id: id,
         chatId: chatId,
         at: at,
         items: items,
         contextTokens: contextTokens,
       );

  /// Returns a shallow copy of this [StateOpen]
  /// with some or all fields replaced by the given arguments.
  @_isc.useResult
  @override
  StateOpen copyWith({
    Object? id = _Undefined,
    int? chatId,
    DateTime? at,
    int? items,
    Object? contextTokens = _Undefined,
  }) {
    return StateOpen(
      id: id is int? ? id : this.id,
      chatId: chatId ?? this.chatId,
      at: at ?? this.at,
      items: items ?? this.items,
      contextTokens: contextTokens is int? ? contextTokens : this.contextTokens,
    );
  }
}
