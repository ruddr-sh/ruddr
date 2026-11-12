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

/// What a check's one answer does, as its word says it (S86; the owner,
/// 2026-11-12: "Done" makes it seem like I would have to do and inform you
/// that is done).
enum CheckAnswer implements _isc.SerializableModel {
  /// Done: something you do or look at (`--check`, by default).
  done,

  /// Approve: a go its agent asks for, and acts on once it comes
  /// (`--answer Approve`).
  approve,
  unknown;

  static CheckAnswer fromJson(String name) {
    switch (name) {
      case 'done':
        return CheckAnswer.done;
      case 'approve':
        return CheckAnswer.approve;
      case 'unknown':
        return CheckAnswer.unknown;
      default:
        return CheckAnswer.unknown;
    }
  }

  @override
  String toJson() => name;

  @override
  String toString() => name;
}
