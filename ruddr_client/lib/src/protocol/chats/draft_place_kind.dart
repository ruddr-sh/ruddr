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

/// What a box you write in stands on (S748), which names it with an id
/// ([DraftPlace]).
enum DraftPlaceKind implements _isc.SerializableModel {
  /// A decision, by its id.
  decision,

  /// A page, by its id.
  page,

  /// A chat's thread, by its id.
  thread,

  /// A chat, by its id: a box of its besides its own, whose words are the
  /// chat's draft (chat.setDraft).
  chat,

  /// A project, by its id; 0 for no project's.
  project,

  /// Nothing the server gives an id, as a file, or Ruddr itself: its id is
  /// 0, and its key names it.
  app,

  /// A chat that hasn't started, its id 0: its key is the id the app
  /// launches it with (agents.launch's sendId).
  newChat,
  unknown;

  static DraftPlaceKind fromJson(String name) {
    switch (name) {
      case 'decision':
        return DraftPlaceKind.decision;
      case 'page':
        return DraftPlaceKind.page;
      case 'thread':
        return DraftPlaceKind.thread;
      case 'chat':
        return DraftPlaceKind.chat;
      case 'project':
        return DraftPlaceKind.project;
      case 'app':
        return DraftPlaceKind.app;
      case 'newChat':
        return DraftPlaceKind.newChat;
      case 'unknown':
        return DraftPlaceKind.unknown;
      default:
        return DraftPlaceKind.unknown;
    }
  }

  @override
  String toJson() => name;

  @override
  String toString() => name;
}
