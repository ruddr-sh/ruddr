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

/// A note of yours on a project (SPEC §6; shell.md, Notes stay plain): a
/// title and some text. Its id is a UUID the app made, never used again:
/// a deleted note keeps its row, emptied, so a later save of it is
/// refused as gone.
abstract class Note
    implements _isc.SerializableModel, _isc.ProtocolSerialization {
  Note._({
    this.id,
    required this.uuid,
    required this.projectId,
    required this.title,
    required this.text,
    required this.updatedAt,
    this.deletedAt,
  });

  factory Note({
    int? id,
    required String uuid,
    required int projectId,
    required String title,
    required String text,
    required DateTime updatedAt,
    DateTime? deletedAt,
  }) = _NoteImpl;

  factory Note.fromJson(Map<String, dynamic> jsonSerialization) {
    return Note(
      id: jsonSerialization['id'] as int?,
      uuid: jsonSerialization['uuid'] as String,
      projectId: jsonSerialization['projectId'] as int,
      title: jsonSerialization['title'] as String,
      text: jsonSerialization['text'] as String,
      updatedAt: _isc.DateTimeJsonExtension.fromJson(
        jsonSerialization['updatedAt'],
      ),
      deletedAt: jsonSerialization['deletedAt'] == null
          ? null
          : _isc.DateTimeJsonExtension.fromJson(jsonSerialization['deletedAt']),
    );
  }

  /// The database id, set if the object has been inserted into the
  /// database or if it has been fetched from the database. Otherwise,
  /// the id will be null.
  int? id;

  String uuid;

  int projectId;

  String title;

  String text;

  /// When it was last saved, as the server's clock read it.
  DateTime updatedAt;

  /// When it was deleted; null for a note that stands.
  DateTime? deletedAt;

  /// Returns a shallow copy of this [Note]
  /// with some or all fields replaced by the given arguments.
  @_isc.useResult
  Note copyWith({
    int? id,
    String? uuid,
    int? projectId,
    String? title,
    String? text,
    DateTime? updatedAt,
    DateTime? deletedAt = const _isc.$UndefinedDateTime(),
  });
  @override
  Map<String, dynamic> toJson() {
    return {
      '__className__': 'Note',
      if (id != null) 'id': id,
      'uuid': uuid,
      'projectId': projectId,
      'title': title,
      'text': text,
      'updatedAt': updatedAt.toJson(),
      if (deletedAt != null) 'deletedAt': deletedAt?.toJson(),
    };
  }

  @override
  Map<String, dynamic> toJsonForProtocol() {
    return {
      '__className__': 'Note',
      if (id != null) 'id': id,
      'uuid': uuid,
      'projectId': projectId,
      'title': title,
      'text': text,
      'updatedAt': updatedAt.toJson(),
      if (deletedAt != null) 'deletedAt': deletedAt?.toJson(),
    };
  }

  @override
  String toString() {
    return _isc.SerializationManager.encode(this);
  }
}

class _Undefined {}

class _NoteImpl extends Note {
  _NoteImpl({
    int? id,
    required String uuid,
    required int projectId,
    required String title,
    required String text,
    required DateTime updatedAt,
    DateTime? deletedAt,
  }) : super._(
         id: id,
         uuid: uuid,
         projectId: projectId,
         title: title,
         text: text,
         updatedAt: updatedAt,
         deletedAt: deletedAt,
       );

  /// Returns a shallow copy of this [Note]
  /// with some or all fields replaced by the given arguments.
  @_isc.useResult
  @override
  Note copyWith({
    Object? id = _Undefined,
    String? uuid,
    int? projectId,
    String? title,
    String? text,
    DateTime? updatedAt,
    DateTime? deletedAt = const _isc.$UndefinedDateTime(),
  }) {
    return Note(
      id: id is int? ? id : this.id,
      uuid: uuid ?? this.uuid,
      projectId: projectId ?? this.projectId,
      title: title ?? this.title,
      text: text ?? this.text,
      updatedAt: updatedAt ?? this.updatedAt,
      deletedAt: deletedAt is _isc.UndefinedSentinel
          ? this.deletedAt
          : deletedAt,
    );
  }
}
