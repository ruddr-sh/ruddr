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

/// Where a template lives (S101; agents.md, Templates, Two places): the
/// project's own, in its repository's `.agents/`, beside the skills its
/// agents share, or yours everywhere, in Ruddr's folder.
enum TemplatePlace implements _isc.SerializableModel {
  project,
  yours,
  unknown;

  static TemplatePlace fromJson(String name) {
    switch (name) {
      case 'project':
        return TemplatePlace.project;
      case 'yours':
        return TemplatePlace.yours;
      case 'unknown':
        return TemplatePlace.unknown;
      default:
        return TemplatePlace.unknown;
    }
  }

  @override
  String toJson() => name;

  @override
  String toString() => name;
}
