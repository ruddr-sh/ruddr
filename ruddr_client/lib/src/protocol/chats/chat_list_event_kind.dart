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

/// What a chat list event tells (SPEC §12.3).
enum ChatListEventKind implements _isc.SerializableModel {
  snapshot,
  added,
  changed,
  removed,

  /// What an agent can do changed, as its list of models did (S534): each
  /// agent's descriptor, as `agents.descriptors` reads it. An app from
  /// before it takes none, and reads them as it next connects.
  agents,
  unknown;

  static ChatListEventKind fromJson(String name) {
    switch (name) {
      case 'snapshot':
        return ChatListEventKind.snapshot;
      case 'added':
        return ChatListEventKind.added;
      case 'changed':
        return ChatListEventKind.changed;
      case 'removed':
        return ChatListEventKind.removed;
      case 'agents':
        return ChatListEventKind.agents;
      case 'unknown':
        return ChatListEventKind.unknown;
      default:
        return ChatListEventKind.unknown;
    }
  }

  @override
  String toJson() => name;

  @override
  String toString() => name;
}
