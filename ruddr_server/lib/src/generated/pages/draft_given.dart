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
import 'package:serverpod/serverpod.dart' as _is;

/// A draft for GitHub of a page's that the agent of the chat that holds it
/// has as you left it (S979; review.md, *An agent reads a draft you
/// edited*): it went in with words of yours, or the agent read it itself
/// (`ruddr note show`), so it goes in with no others. By its thread, the
/// last of each ([Page.draftsGiven]).
abstract class DraftGiven
    implements _is.SerializableModel, _is.ProtocolSerialization {
  DraftGiven._({
    this.note,
    required this.draft,
    required this.wentWith,
    required this.chatId,
  });

  factory DraftGiven({
    String? note,
    required String draft,
    required int wentWith,
    required int chatId,
  }) = _DraftGivenImpl;

  factory DraftGiven.fromJson(Map<String, dynamic> jsonSerialization) {
    return DraftGiven(
      note: jsonSerialization['note'] as String?,
      draft: jsonSerialization['draft'] as String,
      wentWith: jsonSerialization['wentWith'] as int,
      chatId: jsonSerialization['chatId'] as int,
    );
  }

  /// The note whose thread it's in, as `n3`; null for an issue's one reply,
  /// which is in none.
  String? note;

  /// Which draft: its entry's id, as `n5`, its first one's where your Undo
  /// put it back; an issue's reply's, when it was written.
  String draft;

  /// The number of your note or write it went in with, as 8 for n8: that one
  /// owed again, as after an Undo, the draft is too. 0 for one the agent read
  /// itself.
  int wentWith;

  /// The chat whose agent has it: another one the page goes to hasn't.
  int chatId;

  /// Returns a shallow copy of this [DraftGiven]
  /// with some or all fields replaced by the given arguments.
  @_is.useResult
  DraftGiven copyWith({
    String? note,
    String? draft,
    int? wentWith,
    int? chatId,
  });
  @override
  Map<String, dynamic> toJson() {
    return {
      '__className__': 'DraftGiven',
      if (note != null) 'note': note,
      'draft': draft,
      'wentWith': wentWith,
      'chatId': chatId,
    };
  }

  @override
  Map<String, dynamic> toJsonForProtocol() {
    return {};
  }

  @override
  String toString() {
    return _is.SerializationManager.encode(this);
  }
}

class _Undefined {}

class _DraftGivenImpl extends DraftGiven {
  _DraftGivenImpl({
    String? note,
    required String draft,
    required int wentWith,
    required int chatId,
  }) : super._(
         note: note,
         draft: draft,
         wentWith: wentWith,
         chatId: chatId,
       );

  /// Returns a shallow copy of this [DraftGiven]
  /// with some or all fields replaced by the given arguments.
  @_is.useResult
  @override
  DraftGiven copyWith({
    Object? note = _Undefined,
    String? draft,
    int? wentWith,
    int? chatId,
  }) {
    return DraftGiven(
      note: note is String? ? note : this.note,
      draft: draft ?? this.draft,
      wentWith: wentWith ?? this.wentWith,
      chatId: chatId ?? this.chatId,
    );
  }
}
