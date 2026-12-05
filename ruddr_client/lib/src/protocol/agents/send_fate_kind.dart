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

/// What became of a message the app sent with its id (S307; startup.md, A
/// message is on its way until a caught-up server confirms or refuses
/// it), as agents.sendFate tells it.
enum SendFateKind implements _isc.SerializableModel {
  /// Its own line in its agent's transcript proved it typed: the chat
  /// item that line became is its copy.
  typed,

  /// The server took it, and types it, after a restart too: on its way.
  saved,

  /// The server refused it, with why: nothing went.
  refused,

  /// You canceled it while it waited (§21, Cancel; S335): nothing went,
  /// and its words stay where you canceled it, never brought back.
  canceled,

  /// No record of it: from a server caught up with its chat, it never
  /// reached the server, and the app sends it again.
  none,
  unknown;

  static SendFateKind fromJson(String name) {
    switch (name) {
      case 'typed':
        return SendFateKind.typed;
      case 'saved':
        return SendFateKind.saved;
      case 'refused':
        return SendFateKind.refused;
      case 'canceled':
        return SendFateKind.canceled;
      case 'none':
        return SendFateKind.none;
      case 'unknown':
        return SendFateKind.unknown;
      default:
        return SendFateKind.unknown;
    }
  }

  @override
  String toJson() => name;

  @override
  String toString() => name;
}
