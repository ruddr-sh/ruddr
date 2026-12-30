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

/// What a review's event tells (S115).
enum ReviewEventKind implements _isc.SerializableModel {
  /// The review as it is, first.
  snapshot,

  /// A new head, or a new base, as main taking some of its commits: the
  /// review read again, in place.
  head,

  /// Its marks, notes or Seen moved.
  state,

  /// A file's code, as its language's server read it at the review's
  /// head (S116): its tokens at both ends and its changes' symbols.
  code,

  /// A PR's Conversation, GitHub's threads on its lines or your review
  /// begun on GitHub moved (S258), as gh read them again.
  github,

  /// Its marks, notes or Seen moved, told by what moved since the state
  /// told before it (S626; [ReviewEvent.move]): to an app that reads
  /// moves alone.
  moved,

  /// A new head, told by what moved since the view and the state told
  /// before it (S665; [ReviewEvent.viewMove], [ReviewEvent.move]): to an
  /// app that reads the view's moves alone.
  headMoved,

  /// A PR's checks, whole ([ReviewEvent.checks]; S698): once they're first
  /// read, and once a new commit's are.
  checks,

  /// A PR's checks moved on the same commit ([ReviewEvent.checksMove];
  /// S698).
  checksMoved,

  /// How far its code came ([ReviewEvent.coming]; S875), before its snapshot
  /// too: to an app that reads steps alone.
  coming,

  /// The issues a PR closes, whole ([ReviewEvent.closes]; S980): as they move
  /// from those told last, none to begin with, before its snapshot too.
  closes,

  /// How its PR stands on GitHub, whole ([ReviewEvent.standing]; S1006): its
  /// state, its reviewers or what you can do to it moved, by your click or on
  /// GitHub, before its snapshot too.
  standing,
  unknown;

  static ReviewEventKind fromJson(String name) {
    switch (name) {
      case 'snapshot':
        return ReviewEventKind.snapshot;
      case 'head':
        return ReviewEventKind.head;
      case 'state':
        return ReviewEventKind.state;
      case 'code':
        return ReviewEventKind.code;
      case 'github':
        return ReviewEventKind.github;
      case 'moved':
        return ReviewEventKind.moved;
      case 'headMoved':
        return ReviewEventKind.headMoved;
      case 'checks':
        return ReviewEventKind.checks;
      case 'checksMoved':
        return ReviewEventKind.checksMoved;
      case 'coming':
        return ReviewEventKind.coming;
      case 'closes':
        return ReviewEventKind.closes;
      case 'standing':
        return ReviewEventKind.standing;
      case 'unknown':
        return ReviewEventKind.unknown;
      default:
        return ReviewEventKind.unknown;
    }
  }

  @override
  String toJson() => name;

  @override
  String toString() => name;
}
