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

/// What a chat a usage limit holds waits for (S219; subscriptions.md, The
/// switch, at the limit): the reset of the window that ran out where it
/// runs, "Waits for `Second`'s 5 hours · goes on at 11:00"; another
/// subscription's five hours, to move there as they reset; or room, when
/// no subscription has any, "No subscription has usage left · waits until Sun
/// 01:00".
enum LimitWait implements _isc.SerializableModel {
  itsReset,
  moveAt,
  room,
  unknown;

  static LimitWait fromJson(String name) {
    switch (name) {
      case 'itsReset':
        return LimitWait.itsReset;
      case 'moveAt':
        return LimitWait.moveAt;
      case 'room':
        return LimitWait.room;
      case 'unknown':
        return LimitWait.unknown;
      default:
        return LimitWait.unknown;
    }
  }

  @override
  String toJson() => name;

  @override
  String toString() => name;
}
