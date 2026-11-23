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
import '../transcripts/compaction_cause.dart' as _i2r63wp3;

/// A `/compact` the server sent a chat's agent (SPEC §22), recorded before
/// it goes in: the chat's compaction line takes its cause. A row with no
/// content. Since S165, each compaction from its ask, or its freeze when
/// none asked, to its end: what it answers, what it types, and its hold,
/// so a restart takes it up as it stood.
abstract class Compaction
    implements _isc.SerializableModel, _isc.ProtocolSerialization {
  Compaction._({
    this.id,
    required this.chatId,
    required this.cause,
    required this.at,
    bool? dropped,
  }) : dropped = dropped ?? false;

  factory Compaction({
    int? id,
    required int chatId,
    required _i2r63wp3.CompactionCause cause,
    required DateTime at,
    bool? dropped,
  }) = _CompactionImpl;

  factory Compaction.fromJson(Map<String, dynamic> jsonSerialization) {
    return Compaction(
      id: jsonSerialization['id'] as int?,
      chatId: jsonSerialization['chatId'] as int,
      cause: _i2r63wp3.CompactionCause.fromJson(
        (jsonSerialization['cause'] as String),
      ),
      at: _isc.DateTimeJsonExtension.fromJson(jsonSerialization['at']),
      dropped: jsonSerialization['dropped'] == null
          ? null
          : _isc.BoolJsonExtension.fromJson(jsonSerialization['dropped']),
    );
  }

  /// The database id, set if the object has been inserted into the
  /// database or if it has been fetched from the database. Otherwise,
  /// the id will be null.
  int? id;

  int chatId;

  _i2r63wp3.CompactionCause cause;

  /// When the server sent it; for a dropped one, its idle stretch's start.
  DateTime at;

  /// Whether it is the idle rule's attempt, dropped since the agent wasn't
  /// ready (§22): no `/compact` went in and it names no line, but its idle
  /// stretch has had its turn, before a restart too.
  bool dropped;

  /// Returns a shallow copy of this [Compaction]
  /// with some or all fields replaced by the given arguments.
  @_isc.useResult
  Compaction copyWith({
    int? id,
    int? chatId,
    _i2r63wp3.CompactionCause? cause,
    DateTime? at,
    bool? dropped,
  });
  @override
  Map<String, dynamic> toJson() {
    return {
      '__className__': 'Compaction',
      if (id != null) 'id': id,
      'chatId': chatId,
      'cause': cause.toJson(),
      'at': at.toJson(),
      'dropped': dropped,
    };
  }

  @override
  Map<String, dynamic> toJsonForProtocol() {
    return {
      '__className__': 'Compaction',
      if (id != null) 'id': id,
      'chatId': chatId,
      'cause': cause.toJson(),
      'at': at.toJson(),
      'dropped': dropped,
    };
  }

  @override
  String toString() {
    return _isc.SerializationManager.encode(this);
  }
}

class _Undefined {}

class _CompactionImpl extends Compaction {
  _CompactionImpl({
    int? id,
    required int chatId,
    required _i2r63wp3.CompactionCause cause,
    required DateTime at,
    bool? dropped,
  }) : super._(
         id: id,
         chatId: chatId,
         cause: cause,
         at: at,
         dropped: dropped,
       );

  /// Returns a shallow copy of this [Compaction]
  /// with some or all fields replaced by the given arguments.
  @_isc.useResult
  @override
  Compaction copyWith({
    Object? id = _Undefined,
    int? chatId,
    _i2r63wp3.CompactionCause? cause,
    DateTime? at,
    bool? dropped,
  }) {
    return Compaction(
      id: id is int? ? id : this.id,
      chatId: chatId ?? this.chatId,
      cause: cause ?? this.cause,
      at: at ?? this.at,
      dropped: dropped ?? this.dropped,
    );
  }
}
