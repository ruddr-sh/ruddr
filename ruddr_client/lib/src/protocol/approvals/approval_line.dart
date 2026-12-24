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
import '../approvals/approval_end.dart' as _igfy4vhk;
import '../approvals/approval_kind.dart' as _i0hur6u6;

/// An Allow? of a chat's agent (S31), kept from when its card came and,
/// once it went, with what became of it and when, so that its line stands
/// where its card was whenever the chat opens, after a restart too.
/// SPEC §6's exception: it keeps the tool and the one-line summary its card
/// showed, as a held message keeps its text, since nothing else keeps them
/// once the hook clears its ask.
abstract class ApprovalLine
    implements _isc.SerializableModel, _isc.ProtocolSerialization {
  ApprovalLine._({
    this.id,
    required this.chatId,
    required this.approvalId,
    this.askId,
    required this.agentId,
    required this.kind,
    required this.tool,
    required this.summary,
    required this.requestedAt,
    required this.at,
    this.end,
    this.wentAt,
  });

  factory ApprovalLine({
    int? id,
    required int chatId,
    required String approvalId,
    String? askId,
    required String agentId,
    required _i0hur6u6.ApprovalKind kind,
    required String tool,
    required String summary,
    required DateTime requestedAt,
    required DateTime at,
    _igfy4vhk.ApprovalEnd? end,
    DateTime? wentAt,
  }) = _ApprovalLineImpl;

  factory ApprovalLine.fromJson(Map<String, dynamic> jsonSerialization) {
    return ApprovalLine(
      id: jsonSerialization['id'] as int?,
      chatId: jsonSerialization['chatId'] as int,
      approvalId: jsonSerialization['approvalId'] as String,
      askId: jsonSerialization['askId'] as String?,
      agentId: jsonSerialization['agentId'] as String,
      kind: _i0hur6u6.ApprovalKind.fromJson(
        (jsonSerialization['kind'] as String),
      ),
      tool: jsonSerialization['tool'] as String,
      summary: jsonSerialization['summary'] as String,
      requestedAt: _isc.DateTimeJsonExtension.fromJson(
        jsonSerialization['requestedAt'],
      ),
      at: _isc.DateTimeJsonExtension.fromJson(jsonSerialization['at']),
      end: jsonSerialization['end'] == null
          ? null
          : _igfy4vhk.ApprovalEnd.fromJson(
              (jsonSerialization['end'] as String),
            ),
      wentAt: jsonSerialization['wentAt'] == null
          ? null
          : _isc.DateTimeJsonExtension.fromJson(jsonSerialization['wentAt']),
    );
  }

  /// The database id, set if the object has been inserted into the
  /// database or if it has been fetched from the database. Otherwise,
  /// the id will be null.
  int? id;

  int chatId;

  /// The hook's request id, or `dialog:<agent>:<turn>` for one that came as
  /// Claude's own dialog.
  String approvalId;

  /// The hook's request that took that dialog's place (S657;
  /// ApprovalRequest.askId), whose ack tells its end; null for none.
  String? askId;

  String agentId;

  _i0hur6u6.ApprovalKind kind;

  String tool;

  /// As the card showed it, cut at 160 characters.
  String summary;

  DateTime requestedAt;

  /// When the server first listed it pending, or the start's time for one
  /// first seen at a start: its line's place among the chat's items.
  DateTime at;

  /// What became of it, once it went; null while it waits.
  _igfy4vhk.ApprovalEnd? end;

  /// When the server saw it go, or the start's time for one that went
  /// while the server was down.
  DateTime? wentAt;

  /// Returns a shallow copy of this [ApprovalLine]
  /// with some or all fields replaced by the given arguments.
  @_isc.useResult
  ApprovalLine copyWith({
    int? id,
    int? chatId,
    String? approvalId,
    String? askId,
    String? agentId,
    _i0hur6u6.ApprovalKind? kind,
    String? tool,
    String? summary,
    DateTime? requestedAt,
    DateTime? at,
    _igfy4vhk.ApprovalEnd? end,
    DateTime? wentAt = const _isc.$UndefinedDateTime(),
  });
  @override
  Map<String, dynamic> toJson() {
    return {
      '__className__': 'ApprovalLine',
      if (id != null) 'id': id,
      'chatId': chatId,
      'approvalId': approvalId,
      if (askId != null) 'askId': askId,
      'agentId': agentId,
      'kind': kind.toJson(),
      'tool': tool,
      'summary': summary,
      'requestedAt': requestedAt.toJson(),
      'at': at.toJson(),
      if (end != null) 'end': end?.toJson(),
      if (wentAt != null) 'wentAt': wentAt?.toJson(),
    };
  }

  @override
  Map<String, dynamic> toJsonForProtocol() {
    return {
      '__className__': 'ApprovalLine',
      if (id != null) 'id': id,
      'chatId': chatId,
      'approvalId': approvalId,
      if (askId != null) 'askId': askId,
      'agentId': agentId,
      'kind': kind.toJson(),
      'tool': tool,
      'summary': summary,
      'requestedAt': requestedAt.toJson(),
      'at': at.toJson(),
      if (end != null) 'end': end?.toJson(),
      if (wentAt != null) 'wentAt': wentAt?.toJson(),
    };
  }

  @override
  String toString() {
    return _isc.SerializationManager.encode(this);
  }
}

class _Undefined {}

class _ApprovalLineImpl extends ApprovalLine {
  _ApprovalLineImpl({
    int? id,
    required int chatId,
    required String approvalId,
    String? askId,
    required String agentId,
    required _i0hur6u6.ApprovalKind kind,
    required String tool,
    required String summary,
    required DateTime requestedAt,
    required DateTime at,
    _igfy4vhk.ApprovalEnd? end,
    DateTime? wentAt,
  }) : super._(
         id: id,
         chatId: chatId,
         approvalId: approvalId,
         askId: askId,
         agentId: agentId,
         kind: kind,
         tool: tool,
         summary: summary,
         requestedAt: requestedAt,
         at: at,
         end: end,
         wentAt: wentAt,
       );

  /// Returns a shallow copy of this [ApprovalLine]
  /// with some or all fields replaced by the given arguments.
  @_isc.useResult
  @override
  ApprovalLine copyWith({
    Object? id = _Undefined,
    int? chatId,
    String? approvalId,
    Object? askId = _Undefined,
    String? agentId,
    _i0hur6u6.ApprovalKind? kind,
    String? tool,
    String? summary,
    DateTime? requestedAt,
    DateTime? at,
    Object? end = _Undefined,
    DateTime? wentAt = const _isc.$UndefinedDateTime(),
  }) {
    return ApprovalLine(
      id: id is int? ? id : this.id,
      chatId: chatId ?? this.chatId,
      approvalId: approvalId ?? this.approvalId,
      askId: askId is String? ? askId : this.askId,
      agentId: agentId ?? this.agentId,
      kind: kind ?? this.kind,
      tool: tool ?? this.tool,
      summary: summary ?? this.summary,
      requestedAt: requestedAt ?? this.requestedAt,
      at: at ?? this.at,
      end: end is _igfy4vhk.ApprovalEnd? ? end : this.end,
      wentAt: wentAt is _isc.UndefinedSentinel ? this.wentAt : wentAt,
    );
  }
}
