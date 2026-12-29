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

/// A call the server made (S51; SPEC §24): one per item, written before
/// anything goes out, so a restart never makes it again. Ids only: its
/// words are read when it's sent.
abstract class Call
    implements _isc.SerializableModel, _isc.ProtocolSerialization {
  Call._({
    this.id,
    required this.type,
    required this.item,
    required this.chatId,
    this.decisionId,
    this.approvalId,
    required this.at,
    this.threadId,
  });

  factory Call({
    int? id,
    required _i4n6rnb7.CallType type,
    required String item,
    required int chatId,
    int? decisionId,
    String? approvalId,
    required DateTime at,
    int? threadId,
  }) = _CallImpl;

  factory Call.fromJson(Map<String, dynamic> jsonSerialization) {
    return Call(
      id: jsonSerialization['id'] as int?,
      type: _i4n6rnb7.CallType.fromJson((jsonSerialization['type'] as String)),
      item: jsonSerialization['item'] as String,
      chatId: jsonSerialization['chatId'] as int,
      decisionId: jsonSerialization['decisionId'] as int?,
      approvalId: jsonSerialization['approvalId'] as String?,
      at: _isc.DateTimeJsonExtension.fromJson(jsonSerialization['at']),
      threadId: jsonSerialization['threadId'] as int?,
    );
  }

  /// The database id, set if the object has been inserted into the
  /// database or if it has been fetched from the database. Otherwise,
  /// the id will be null.
  int? id;

  _i4n6rnb7.CallType type;

  /// What calls, within its type: an Allow?'s id, a stop's episode, a
  /// decision's id, a reply's decision and entry, or a turn's chat and end.
  String item;

  int chatId;

  int? decisionId;

  String? approvalId;

  /// When it was made.
  DateTime at;

  /// The side thread whose answer it is, by its row's id (S834); null for
  /// any other. Last, as a migration adds its column.
  int? threadId;

  /// Returns a shallow copy of this [Call]
  /// with some or all fields replaced by the given arguments.
  @_isc.useResult
  Call copyWith({
    int? id,
    _i4n6rnb7.CallType? type,
    String? item,
    int? chatId,
    int? decisionId,
    String? approvalId,
    DateTime? at,
    int? threadId,
  });
  @override
  Map<String, dynamic> toJson() {
    return {
      '__className__': 'Call',
      if (id != null) 'id': id,
      'type': type.toJson(),
      'item': item,
      'chatId': chatId,
      if (decisionId != null) 'decisionId': decisionId,
      if (approvalId != null) 'approvalId': approvalId,
      'at': at.toJson(),
      if (threadId != null) 'threadId': threadId,
    };
  }

  @override
  Map<String, dynamic> toJsonForProtocol() {
    return {
      '__className__': 'Call',
      if (id != null) 'id': id,
      'type': type.toJson(),
      'item': item,
      'chatId': chatId,
      if (decisionId != null) 'decisionId': decisionId,
      if (approvalId != null) 'approvalId': approvalId,
      'at': at.toJson(),
      if (threadId != null) 'threadId': threadId,
    };
  }

  @override
  String toString() {
    return _isc.SerializationManager.encode(this);
  }
}

class _Undefined {}

class _CallImpl extends Call {
  _CallImpl({
    int? id,
    required _i4n6rnb7.CallType type,
    required String item,
    required int chatId,
    int? decisionId,
    String? approvalId,
    required DateTime at,
    int? threadId,
  }) : super._(
         id: id,
         type: type,
         item: item,
         chatId: chatId,
         decisionId: decisionId,
         approvalId: approvalId,
         at: at,
         threadId: threadId,
       );

  /// Returns a shallow copy of this [Call]
  /// with some or all fields replaced by the given arguments.
  @_isc.useResult
  @override
  Call copyWith({
    Object? id = _Undefined,
    _i4n6rnb7.CallType? type,
    String? item,
    int? chatId,
    Object? decisionId = _Undefined,
    Object? approvalId = _Undefined,
    DateTime? at,
    Object? threadId = _Undefined,
  }) {
    return Call(
      id: id is int? ? id : this.id,
      type: type ?? this.type,
      item: item ?? this.item,
      chatId: chatId ?? this.chatId,
      decisionId: decisionId is int? ? decisionId : this.decisionId,
      approvalId: approvalId is String? ? approvalId : this.approvalId,
      at: at ?? this.at,
      threadId: threadId is int? ? threadId : this.threadId,
    );
  }
}
