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

/// A part of a chat's model that may come after it on its stream
/// (chat-open/p1 A, 2026-12-17; ChatModel.follows): sent as soon as its
/// turn's items are read, each other part as its own change once it's
/// read.
enum ChatModelPart implements _isc.SerializableModel {
  /// Its decisions and pages: each comes as a `decision` or a `page`
  /// event; one gone for good never comes.
  records,

  /// Its map, whole, as a `map` event from its first stretch.
  map,

  /// Its state, whole, as a `state` event whose change is a `snapshot`.
  state,

  /// Its threads, as a `threads` event.
  threads,

  /// What its agent's screen shows, as a `screen` event.
  screen,

  /// When Claude starts deleting its history, as a `historyExpiry` event.
  historyExpiry,
  unknown;

  static ChatModelPart fromJson(String name) {
    switch (name) {
      case 'records':
        return ChatModelPart.records;
      case 'map':
        return ChatModelPart.map;
      case 'state':
        return ChatModelPart.state;
      case 'threads':
        return ChatModelPart.threads;
      case 'screen':
        return ChatModelPart.screen;
      case 'historyExpiry':
        return ChatModelPart.historyExpiry;
      case 'unknown':
        return ChatModelPart.unknown;
      default:
        return ChatModelPart.unknown;
    }
  }

  @override
  String toJson() => name;

  @override
  String toString() => name;
}
