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
import 'package:serverpod/serverpod.dart' as _is;

/// What's under way with a project (S837), kept with it, so that a stop of
/// the server or the PC midway goes on to its end at the next start.
enum ProjectStep implements _is.SerializableModel {
  /// Its chats are being archived.
  archiving,

  /// Its chats come back.
  reopening,

  /// It's being forgotten.
  deleting;

  static ProjectStep fromJson(String name) {
    switch (name) {
      case 'archiving':
        return ProjectStep.archiving;
      case 'reopening':
        return ProjectStep.reopening;
      case 'deleting':
        return ProjectStep.deleting;
      default:
        throw ArgumentError(
          'Value "$name" cannot be converted to "ProjectStep"',
        );
    }
  }

  @override
  String toJson() => name;

  @override
  String toString() => name;
}
