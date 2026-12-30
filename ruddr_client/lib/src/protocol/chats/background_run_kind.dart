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

/// What a thing an agent runs beside its turn is ([BackgroundRun.kind]).
enum BackgroundRunKind implements _isc.SerializableModel {
  /// A command it left running, or a watch of one's output.
  command,

  /// A subagent, at work from its start to its end.
  subagent,
  unknown;

  static BackgroundRunKind fromJson(String name) {
    switch (name) {
      case 'command':
        return BackgroundRunKind.command;
      case 'subagent':
        return BackgroundRunKind.subagent;
      case 'unknown':
        return BackgroundRunKind.unknown;
      default:
        return BackgroundRunKind.unknown;
    }
  }

  @override
  String toJson() => name;

  @override
  String toString() => name;
}
