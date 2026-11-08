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

/// The colours a project's avatars are drawn in (shell.md, Avatars), by
/// key: the app maps each to its colours.
enum ProjectPalette implements _isc.SerializableModel {
  warm,
  green,
  purple,
  blue,
  teal,
  unknown;

  static ProjectPalette fromJson(String name) {
    switch (name) {
      case 'warm':
        return ProjectPalette.warm;
      case 'green':
        return ProjectPalette.green;
      case 'purple':
        return ProjectPalette.purple;
      case 'blue':
        return ProjectPalette.blue;
      case 'teal':
        return ProjectPalette.teal;
      case 'unknown':
        return ProjectPalette.unknown;
      default:
        return ProjectPalette.unknown;
    }
  }

  @override
  String toJson() => name;

  @override
  String toString() => name;
}
