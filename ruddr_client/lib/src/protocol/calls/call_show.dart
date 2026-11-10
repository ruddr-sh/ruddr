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

/// How an app shows a call (SPEC §24; shell.md, A quiet toast): its quiet
/// toast while it's in front, a system notification while it's behind.
enum CallShow implements _isc.SerializableModel {
  toast,
  notification,
  unknown;

  static CallShow fromJson(String name) {
    switch (name) {
      case 'toast':
        return CallShow.toast;
      case 'notification':
        return CallShow.notification;
      case 'unknown':
        return CallShow.unknown;
      default:
        return CallShow.unknown;
    }
  }

  @override
  String toJson() => name;

  @override
  String toString() => name;
}
