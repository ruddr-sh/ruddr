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

/// The window whose use leaves one of an agent's subscriptions no room, as
/// a pick to it is refused naming it and its chat's card names it (S414,
/// S421; subscriptions.md, Pin a subscription): its week, Claude's and
/// Grok's on a `weekly` answer, as a limit of no known window is named on
/// Claude; Grok's month, which has no kind of its own among the windows
/// read (UsageWindowKind.unknown). Unknown is one a newer side names (SPEC
/// §12.1).
enum RoomWindow implements _isc.SerializableModel {
  week,
  month,
  unknown;

  static RoomWindow fromJson(String name) {
    switch (name) {
      case 'week':
        return RoomWindow.week;
      case 'month':
        return RoomWindow.month;
      case 'unknown':
        return RoomWindow.unknown;
      default:
        return RoomWindow.unknown;
    }
  }

  @override
  String toJson() => name;

  @override
  String toString() => name;
}
