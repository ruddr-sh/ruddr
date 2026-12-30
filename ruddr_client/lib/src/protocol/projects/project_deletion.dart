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

/// What a project's delete takes along (S837), counted for its question.
abstract class ProjectDeletion
    implements _isc.SerializableModel, _isc.ProtocolSerialization {
  ProjectDeletion._({
    required this.chats,
    required this.decisions,
    required this.pages,
    required this.notes,
  });

  factory ProjectDeletion({
    required int chats,
    required int decisions,
    required int pages,
    required int notes,
  }) = _ProjectDeletionImpl;

  factory ProjectDeletion.fromJson(Map<String, dynamic> jsonSerialization) {
    return ProjectDeletion(
      chats: jsonSerialization['chats'] as int,
      decisions: jsonSerialization['decisions'] as int,
      pages: jsonSerialization['pages'] as int,
      notes: jsonSerialization['notes'] as int,
    );
  }

  /// Its chats, archived ones too, without their members, which go with their
  /// coordinator's.
  int chats;

  int decisions;

  int pages;

  int notes;

  /// Returns a shallow copy of this [ProjectDeletion]
  /// with some or all fields replaced by the given arguments.
  @_isc.useResult
  ProjectDeletion copyWith({
    int? chats,
    int? decisions,
    int? pages,
    int? notes,
  });
  @override
  Map<String, dynamic> toJson() {
    return {
      '__className__': 'ProjectDeletion',
      'chats': chats,
      'decisions': decisions,
      'pages': pages,
      'notes': notes,
    };
  }

  @override
  Map<String, dynamic> toJsonForProtocol() {
    return {
      '__className__': 'ProjectDeletion',
      'chats': chats,
      'decisions': decisions,
      'pages': pages,
      'notes': notes,
    };
  }

  @override
  String toString() {
    return _isc.SerializationManager.encode(this);
  }
}

class _ProjectDeletionImpl extends ProjectDeletion {
  _ProjectDeletionImpl({
    required int chats,
    required int decisions,
    required int pages,
    required int notes,
  }) : super._(
         chats: chats,
         decisions: decisions,
         pages: pages,
         notes: notes,
       );

  /// Returns a shallow copy of this [ProjectDeletion]
  /// with some or all fields replaced by the given arguments.
  @_isc.useResult
  @override
  ProjectDeletion copyWith({
    int? chats,
    int? decisions,
    int? pages,
    int? notes,
  }) {
    return ProjectDeletion(
      chats: chats ?? this.chats,
      decisions: decisions ?? this.decisions,
      pages: pages ?? this.pages,
      notes: notes ?? this.notes,
    );
  }
}
