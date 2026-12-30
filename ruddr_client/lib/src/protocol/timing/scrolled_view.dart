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

/// What of the app scrolled in a [ScrollStretch] (S965; A746), by a name of
/// ours: never which chat, project or page it was. A name this server doesn't
/// know, as a later app's, reads as unknown.
enum ScrolledView implements _isc.SerializableModel {
  /// A chat's conversation.
  chat,

  /// A side thread's.
  thread,
  decision,

  /// A page, drawn by its web view.
  page,

  /// A sheet with no name of its own here.
  sheet,

  /// A review's code.
  reviewCode,

  /// A review's list of files.
  reviewList,
  files,
  home,

  /// A project's list.
  projectList,

  /// A chat's state.
  state,

  /// A phone's screen that Android's swipe back moves, from the finger's
  /// start until it's gone or back in its place.
  swipeBack,

  /// Any other of the app's, as the decisions, Settings or What's new.
  other,
  unknown;

  static ScrolledView fromJson(String name) {
    switch (name) {
      case 'chat':
        return ScrolledView.chat;
      case 'thread':
        return ScrolledView.thread;
      case 'decision':
        return ScrolledView.decision;
      case 'page':
        return ScrolledView.page;
      case 'sheet':
        return ScrolledView.sheet;
      case 'reviewCode':
        return ScrolledView.reviewCode;
      case 'reviewList':
        return ScrolledView.reviewList;
      case 'files':
        return ScrolledView.files;
      case 'home':
        return ScrolledView.home;
      case 'projectList':
        return ScrolledView.projectList;
      case 'state':
        return ScrolledView.state;
      case 'swipeBack':
        return ScrolledView.swipeBack;
      case 'other':
        return ScrolledView.other;
      case 'unknown':
        return ScrolledView.unknown;
      default:
        return ScrolledView.unknown;
    }
  }

  @override
  String toJson() => name;

  @override
  String toString() => name;
}
