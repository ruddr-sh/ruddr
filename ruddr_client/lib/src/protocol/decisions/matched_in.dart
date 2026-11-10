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

/// Where a find matched a decision first (S46; the decisions page's find
/// state, How it behaves 2).
enum MatchedIn implements _isc.SerializableModel {
  /// Its code, or its id, is what was looked for.
  code,

  /// Its question, its latest version's `#` line.
  question,

  /// Its context, the Markdown up to the first option.
  context,

  /// One of its options, its title or its text.
  option,

  /// One of your notes.
  note,

  /// One of your answers, its note.
  answer,

  /// One of its agent's replies.
  reply,
  unknown;

  static MatchedIn fromJson(String name) {
    switch (name) {
      case 'code':
        return MatchedIn.code;
      case 'question':
        return MatchedIn.question;
      case 'context':
        return MatchedIn.context;
      case 'option':
        return MatchedIn.option;
      case 'note':
        return MatchedIn.note;
      case 'answer':
        return MatchedIn.answer;
      case 'reply':
        return MatchedIn.reply;
      case 'unknown':
        return MatchedIn.unknown;
      default:
        return MatchedIn.unknown;
    }
  }

  @override
  String toJson() => name;

  @override
  String toString() => name;
}
