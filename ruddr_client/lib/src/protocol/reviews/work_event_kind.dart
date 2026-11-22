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

/// What a project's work's event tells (S130).
enum WorkEventKind implements _isc.SerializableModel {
  snapshot,
  changed,
  removed,

  /// The rows the snapshot sent are each read again now (S159): the
  /// stream's first reading ended, so an empty list is known to be one.
  /// Once, after each snapshot; at once after one of rows already read.
  read,
  unknown;

  static WorkEventKind fromJson(String name) {
    switch (name) {
      case 'snapshot':
        return WorkEventKind.snapshot;
      case 'changed':
        return WorkEventKind.changed;
      case 'removed':
        return WorkEventKind.removed;
      case 'read':
        return WorkEventKind.read;
      case 'unknown':
        return WorkEventKind.unknown;
      default:
        return WorkEventKind.unknown;
    }
  }

  @override
  String toJson() => name;

  @override
  String toString() => name;
}
