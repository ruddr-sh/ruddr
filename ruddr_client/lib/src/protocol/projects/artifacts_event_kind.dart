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

/// What a project's kept list's event tells (S171, S173).
enum ArtifactsEventKind implements _isc.SerializableModel {
  snapshot,
  changed,
  page,
  question,

  /// What moved of a page the watch holds, as its card reads it (S527).
  pageMoved,

  /// What moved of a question the watch holds, as pageMoved (S527).
  questionMoved,
  unknown;

  static ArtifactsEventKind fromJson(String name) {
    switch (name) {
      case 'snapshot':
        return ArtifactsEventKind.snapshot;
      case 'changed':
        return ArtifactsEventKind.changed;
      case 'page':
        return ArtifactsEventKind.page;
      case 'question':
        return ArtifactsEventKind.question;
      case 'pageMoved':
        return ArtifactsEventKind.pageMoved;
      case 'questionMoved':
        return ArtifactsEventKind.questionMoved;
      case 'unknown':
        return ArtifactsEventKind.unknown;
      default:
        return ArtifactsEventKind.unknown;
    }
  }

  @override
  String toJson() => name;

  @override
  String toString() => name;
}
