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

/// What an entry of a block's thread is (quiet.md, Questions on a block).
enum StateEntryKind implements _isc.SerializableModel {
  /// Your question on the block, from the app.
  question,

  /// Its agent's answer to one of the block's questions, from
  /// `ruddr state reply`.
  answer,
  unknown;

  static StateEntryKind fromJson(String name) {
    switch (name) {
      case 'question':
        return StateEntryKind.question;
      case 'answer':
        return StateEntryKind.answer;
      case 'unknown':
        return StateEntryKind.unknown;
      default:
        return StateEntryKind.unknown;
    }
  }

  @override
  String toJson() => name;

  @override
  String toString() => name;
}
