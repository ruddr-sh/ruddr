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

/// What names a chat's live line while its agent works on a turn (S336;
/// chat.md, *One machine decides it*): one of the steps the server's machine
/// decides, read from the agent's lines in order.
enum ChatStepKind implements _isc.SerializableModel {
  /// Its agent's words for what it does now (ChatStep.text): its newest
  /// progress note, as Codex labels them, or what it reports to hc, as
  /// Claude does.
  words,

  /// The call it runs, or ran last, until its next step, as the thread
  /// draws it (ChatStep.item): the call, or the item standing for it, its
  /// record, a file or a tool's argument; or the line drawn in place of
  /// its call of the agents' CLI.
  call,

  /// A poll of a command it left running: that command (ChatStep.text), as
  /// the call that left it running names it.
  waits,

  /// Thinking, before its first step since it went to work.
  thinking,

  /// Working, before its first step since it went to work, or once it
  /// gave its answer.
  working,

  /// A step an app doesn't know, from a newer server.
  unknown;

  static ChatStepKind fromJson(String name) {
    switch (name) {
      case 'words':
        return ChatStepKind.words;
      case 'call':
        return ChatStepKind.call;
      case 'waits':
        return ChatStepKind.waits;
      case 'thinking':
        return ChatStepKind.thinking;
      case 'working':
        return ChatStepKind.working;
      case 'unknown':
        return ChatStepKind.unknown;
      default:
        return ChatStepKind.unknown;
    }
  }

  @override
  String toJson() => name;

  @override
  String toString() => name;
}
