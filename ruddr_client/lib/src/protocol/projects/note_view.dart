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

/// A note as the app shows and saves it (SPEC §19): its id is a UUID v4
/// the app made for it.
abstract class NoteView
    implements _isc.SerializableModel, _isc.ProtocolSerialization {
  NoteView._({
    required this.id,
    required this.projectId,
    required this.title,
    required this.text,
    this.updatedAt,
  });

  factory NoteView({
    required String id,
    required int projectId,
    required String title,
    required String text,
    DateTime? updatedAt,
  }) = _NoteViewImpl;

  factory NoteView.fromJson(Map<String, dynamic> jsonSerialization) {
    return NoteView(
      id: jsonSerialization['id'] as String,
      projectId: jsonSerialization['projectId'] as int,
      title: jsonSerialization['title'] as String,
      text: jsonSerialization['text'] as String,
      updatedAt: jsonSerialization['updatedAt'] == null
          ? null
          : _isc.DateTimeJsonExtension.fromJson(jsonSerialization['updatedAt']),
    );
  }

  String id;

  int projectId;

  String title;

  String text;

  /// When the server last saved it; what a save sends is ignored.
  DateTime? updatedAt;

  /// Returns a shallow copy of this [NoteView]
  /// with some or all fields replaced by the given arguments.
  @_isc.useResult
  NoteView copyWith({
    String? id,
    int? projectId,
    String? title,
    String? text,
    DateTime? updatedAt = const _isc.$UndefinedDateTime(),
  });
  @override
  Map<String, dynamic> toJson() {
    return {
      '__className__': 'NoteView',
      'id': id,
      'projectId': projectId,
      'title': title,
      'text': text,
      if (updatedAt != null) 'updatedAt': updatedAt?.toJson(),
    };
  }

  @override
  Map<String, dynamic> toJsonForProtocol() {
    return {
      '__className__': 'NoteView',
      'id': id,
      'projectId': projectId,
      'title': title,
      'text': text,
      if (updatedAt != null) 'updatedAt': updatedAt?.toJson(),
    };
  }

  @override
  String toString() {
    return _isc.SerializationManager.encode(this);
  }
}

class _NoteViewImpl extends NoteView {
  _NoteViewImpl({
    required String id,
    required int projectId,
    required String title,
    required String text,
    DateTime? updatedAt,
  }) : super._(
         id: id,
         projectId: projectId,
         title: title,
         text: text,
         updatedAt: updatedAt,
       );

  /// Returns a shallow copy of this [NoteView]
  /// with some or all fields replaced by the given arguments.
  @_isc.useResult
  @override
  NoteView copyWith({
    String? id,
    int? projectId,
    String? title,
    String? text,
    DateTime? updatedAt = const _isc.$UndefinedDateTime(),
  }) {
    return NoteView(
      id: id ?? this.id,
      projectId: projectId ?? this.projectId,
      title: title ?? this.title,
      text: text ?? this.text,
      updatedAt: updatedAt is _isc.UndefinedSentinel
          ? this.updatedAt
          : updatedAt,
    );
  }
}
