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

/// One transcript a chat's agent wrote (SPEC §9.1): a session it started,
/// resumed, cleared into or compacted, from its `command.s.<session>` label.
abstract class ChatTranscript
    implements _isc.SerializableModel, _isc.ProtocolSerialization {
  ChatTranscript._({
    this.id,
    required this.chatId,
    required this.sessionId,
    required this.path,
    required this.source,
    required this.at,
  });

  factory ChatTranscript({
    int? id,
    required int chatId,
    required String sessionId,
    required String path,
    required String source,
    required DateTime at,
  }) = _ChatTranscriptImpl;

  factory ChatTranscript.fromJson(Map<String, dynamic> jsonSerialization) {
    return ChatTranscript(
      id: jsonSerialization['id'] as int?,
      chatId: jsonSerialization['chatId'] as int,
      sessionId: jsonSerialization['sessionId'] as String,
      path: jsonSerialization['path'] as String,
      source: jsonSerialization['source'] as String,
      at: _isc.DateTimeJsonExtension.fromJson(jsonSerialization['at']),
    );
  }

  /// The database id, set if the object has been inserted into the
  /// database or if it has been fetched from the database. Otherwise,
  /// the id will be null.
  int? id;

  int chatId;

  String sessionId;

  String path;

  /// startup, resume, clear or compact, as the hook saw it.
  String source;

  /// When the hook last labelled it; the chat's transcripts go in this
  /// order, the newest last.
  DateTime at;

  /// Returns a shallow copy of this [ChatTranscript]
  /// with some or all fields replaced by the given arguments.
  @_isc.useResult
  ChatTranscript copyWith({
    int? id,
    int? chatId,
    String? sessionId,
    String? path,
    String? source,
    DateTime? at,
  });
  @override
  Map<String, dynamic> toJson() {
    return {
      '__className__': 'ChatTranscript',
      if (id != null) 'id': id,
      'chatId': chatId,
      'sessionId': sessionId,
      'path': path,
      'source': source,
      'at': at.toJson(),
    };
  }

  @override
  Map<String, dynamic> toJsonForProtocol() {
    return {
      '__className__': 'ChatTranscript',
      if (id != null) 'id': id,
      'chatId': chatId,
      'sessionId': sessionId,
      'path': path,
      'source': source,
      'at': at.toJson(),
    };
  }

  @override
  String toString() {
    return _isc.SerializationManager.encode(this);
  }
}

class _Undefined {}

class _ChatTranscriptImpl extends ChatTranscript {
  _ChatTranscriptImpl({
    int? id,
    required int chatId,
    required String sessionId,
    required String path,
    required String source,
    required DateTime at,
  }) : super._(
         id: id,
         chatId: chatId,
         sessionId: sessionId,
         path: path,
         source: source,
         at: at,
       );

  /// Returns a shallow copy of this [ChatTranscript]
  /// with some or all fields replaced by the given arguments.
  @_isc.useResult
  @override
  ChatTranscript copyWith({
    Object? id = _Undefined,
    int? chatId,
    String? sessionId,
    String? path,
    String? source,
    DateTime? at,
  }) {
    return ChatTranscript(
      id: id is int? ? id : this.id,
      chatId: chatId ?? this.chatId,
      sessionId: sessionId ?? this.sessionId,
      path: path ?? this.path,
      source: source ?? this.source,
      at: at ?? this.at,
    );
  }
}
