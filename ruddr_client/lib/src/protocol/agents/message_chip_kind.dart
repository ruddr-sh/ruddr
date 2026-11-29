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

/// What a chip of your message is (S230; shortcuts.md, What the agent
/// gets): a skill you picked from `$`, a command from `/`, or a file from
/// `#`.
enum MessageChipKind implements _isc.SerializableModel {
  skill,
  command,
  file,
  unknown;

  static MessageChipKind fromJson(String name) {
    switch (name) {
      case 'skill':
        return MessageChipKind.skill;
      case 'command':
        return MessageChipKind.command;
      case 'file':
        return MessageChipKind.file;
      case 'unknown':
        return MessageChipKind.unknown;
      default:
        return MessageChipKind.unknown;
    }
  }

  @override
  String toJson() => name;

  @override
  String toString() => name;
}
