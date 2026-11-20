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

/// What an entry of a decision's thread is (decisions.md, One thread,
/// each note pinned).
enum DecisionEntryKind implements _isc.SerializableModel {
  /// Your note, pinned to the question, an option or a capture.
  note,

  /// Your answer: the options you picked, with a note or none.
  answer,

  /// Its agent's reply to one of your notes or answers.
  reply,

  /// Its agent's patch of a block, which made a version.
  patch,

  /// Its agent's settle, on your answer.
  settle,

  /// Commits its agent linked to it.
  link,

  /// Your delete of a note of yours on a page's question while it waits
  /// to be sent (S81), or of your answer while it waits with them (S136):
  /// it never reaches its agent.
  delete,

  /// On a page's question: your Send notes, the switch to at once, or the
  /// answer that took them along, which sent your notes that waited (S81):
  /// their lines come into the chat at its time.
  send,

  /// Its agent's withdraw (S83), with its reason: `ruddr decision
  /// withdraw`, or its page's drop, which gives none.
  withdraw,

  /// Your edit of a note of yours on a page's question while it waits to
  /// be sent (S136): its words and images, in place of the note's. Its
  /// agent gets the note as edited, never its earlier words.
  edit,
  unknown;

  static DecisionEntryKind fromJson(String name) {
    switch (name) {
      case 'note':
        return DecisionEntryKind.note;
      case 'answer':
        return DecisionEntryKind.answer;
      case 'reply':
        return DecisionEntryKind.reply;
      case 'patch':
        return DecisionEntryKind.patch;
      case 'settle':
        return DecisionEntryKind.settle;
      case 'link':
        return DecisionEntryKind.link;
      case 'delete':
        return DecisionEntryKind.delete;
      case 'send':
        return DecisionEntryKind.send;
      case 'withdraw':
        return DecisionEntryKind.withdraw;
      case 'edit':
        return DecisionEntryKind.edit;
      case 'unknown':
        return DecisionEntryKind.unknown;
      default:
        return DecisionEntryKind.unknown;
    }
  }

  @override
  String toJson() => name;

  @override
  String toString() => name;
}
