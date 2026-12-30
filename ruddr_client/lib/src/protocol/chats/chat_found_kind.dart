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

/// What a Find in a chat found (S758).
enum ChatFoundKind implements _isc.SerializableModel {
  /// A message of yours.
  yours,

  /// The chat's agent's words, in a reply or between its calls.
  agent,

  /// What another agent sent its agent.
  mailIn,

  /// What its agent sent another, the task it started one with too.
  mailOut,

  /// A decision, a page or a thread of the chat's, by its name.
  decision,
  page,
  thread,

  /// An image a message of yours carried, by its name.
  attached,

  /// An issue you gave the chat, by its title (A688).
  issue,
  unknown;

  static ChatFoundKind fromJson(String name) {
    switch (name) {
      case 'yours':
        return ChatFoundKind.yours;
      case 'agent':
        return ChatFoundKind.agent;
      case 'mailIn':
        return ChatFoundKind.mailIn;
      case 'mailOut':
        return ChatFoundKind.mailOut;
      case 'decision':
        return ChatFoundKind.decision;
      case 'page':
        return ChatFoundKind.page;
      case 'thread':
        return ChatFoundKind.thread;
      case 'attached':
        return ChatFoundKind.attached;
      case 'issue':
        return ChatFoundKind.issue;
      case 'unknown':
        return ChatFoundKind.unknown;
      default:
        return ChatFoundKind.unknown;
    }
  }

  @override
  String toJson() => name;

  @override
  String toString() => name;
}
