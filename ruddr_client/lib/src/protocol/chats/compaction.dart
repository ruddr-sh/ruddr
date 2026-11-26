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

/// A compaction a chat's record typed (SPEC §22; compaction.md, One path):
/// its history, which only the record's store writes, from the record, as
/// its `/compact` is handed to hc and as it ends. Nothing reads it for where
/// a compaction stands, which is its record's alone: its line takes its
/// cause from it, and a Not seen one shows as its own line. A row with no
/// content.
abstract class Compaction
    implements _isc.SerializableModel, _isc.ProtocolSerialization {
  Compaction._({
    this.id,
    required this.chatId,
    required this.cause,
    required this.at,
    this.unit,
    this.focus,
    this.seen,
    this.endedAt,
  });

  factory Compaction({
    int? id,
    required int chatId,
    required _i2r63wp3.CompactionCause cause,
    required DateTime at,
    String? unit,
    String? focus,
    bool? seen,
    DateTime? endedAt,
  }) = _CompactionImpl;

  factory Compaction.fromJson(Map<String, dynamic> jsonSerialization) {
    return Compaction(
      id: jsonSerialization['id'] as int?,
      chatId: jsonSerialization['chatId'] as int,
      cause: _i2r63wp3.CompactionCause.fromJson(
        (jsonSerialization['cause'] as String),
      ),
      at: _isc.DateTimeJsonExtension.fromJson(jsonSerialization['at']),
      unit: jsonSerialization['unit'] as String?,
      focus: jsonSerialization['focus'] as String?,
      seen: jsonSerialization['seen'] == null
          ? null
          : _isc.BoolJsonExtension.fromJson(jsonSerialization['seen']),
      endedAt: jsonSerialization['endedAt'] == null
          ? null
          : _isc.DateTimeJsonExtension.fromJson(jsonSerialization['endedAt']),
    );
  }

  /// The database id, set if the object has been inserted into the
  /// database or if it has been fetched from the database. Otherwise,
  /// the id will be null.
  int? id;

  int chatId;

  /// Its first ask's: its line's.
  _i2r63wp3.CompactionCause cause;

  /// When its `/compact` was handed to hc: its line, and that line's cause,
  /// go by it.
  DateTime at;

  /// The unit its first ask compacted for, as `S163`; null for another.
  String? unit;

  /// Its first ask's focus, its coordinator's; null for none.
  String? focus;

  /// How it ended: true on its proof, false when it wasn't seen within its
  /// limit (compaction-path/p2 A); null while it's open.
  bool? seen;

  /// When it ended; null while it's open.
  DateTime? endedAt;

  /// Returns a shallow copy of this [Compaction]
  /// with some or all fields replaced by the given arguments.
  @_isc.useResult
  Compaction copyWith({
    int? id,
    int? chatId,
    _i2r63wp3.CompactionCause? cause,
    DateTime? at,
    String? unit,
    String? focus,
    bool? seen,
    DateTime? endedAt = const _isc.$UndefinedDateTime(),
  });
  @override
  Map<String, dynamic> toJson() {
    return {
      '__className__': 'Compaction',
      if (id != null) 'id': id,
      'chatId': chatId,
      'cause': cause.toJson(),
      'at': at.toJson(),
      if (unit != null) 'unit': unit,
      if (focus != null) 'focus': focus,
      if (seen != null) 'seen': seen,
      if (endedAt != null) 'endedAt': endedAt?.toJson(),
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
      if (unit != null) 'unit': unit,
      if (focus != null) 'focus': focus,
      if (seen != null) 'seen': seen,
      if (endedAt != null) 'endedAt': endedAt?.toJson(),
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
    String? unit,
    String? focus,
    bool? seen,
    DateTime? endedAt,
  }) : super._(
         id: id,
         chatId: chatId,
         cause: cause,
         at: at,
         unit: unit,
         focus: focus,
         seen: seen,
         endedAt: endedAt,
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
    Object? unit = _Undefined,
    Object? focus = _Undefined,
    Object? seen = _Undefined,
    DateTime? endedAt = const _isc.$UndefinedDateTime(),
  }) {
    return Compaction(
      id: id is int? ? id : this.id,
      chatId: chatId ?? this.chatId,
      cause: cause ?? this.cause,
      at: at ?? this.at,
      unit: unit is String? ? unit : this.unit,
      focus: focus is String? ? focus : this.focus,
      seen: seen is bool? ? seen : this.seen,
      endedAt: endedAt is _isc.UndefinedSentinel ? this.endedAt : endedAt,
    );
  }
}
