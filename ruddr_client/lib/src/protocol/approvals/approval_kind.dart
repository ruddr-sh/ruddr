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

/// Where an approval came from (SPEC §10).
enum ApprovalKind implements _isc.SerializableModel {
  /// The PermissionRequest hook's `ruddr.ask.<id>` label. One that came
  /// late, as its agent's own dialog had its card, takes that dialog's
  /// place, under its id (S657).
  hook,

  /// Claude's own dialog: hc reports it blocked on a permission with no
  /// ask pending; Allow presses Enter and Deny Esc.
  dialog,
  unknown;

  static ApprovalKind fromJson(String name) {
    switch (name) {
      case 'hook':
        return ApprovalKind.hook;
      case 'dialog':
        return ApprovalKind.dialog;
      case 'unknown':
        return ApprovalKind.unknown;
      default:
        return ApprovalKind.unknown;
    }
  }

  @override
  String toJson() => name;

  @override
  String toString() => name;
}
