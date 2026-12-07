import 'package:flutter/foundation.dart';

import 'decision.dart' show DecisionId;
import 'page.dart' show PageId;

/// Where a thread its chat's agent answered you in is (S356): a note's on
/// a review, a page's note's, or a decision's.
enum AnsweredKind {
  review('Review'),
  page('Page'),
  decision('Decision');

  const AnsweredKind(this.label);

  /// Its name, as the chat's row says it before the thread's: `Page ·
  /// Decisions page: coordinator replied`.
  final String label;
}

/// A thread where a chat's agent answered words of yours, and you haven't
/// read its answer (S356; threads.md, *A reply to your note says where it
/// is*): a note's on its review or one of its pages, or a decision's. Its
/// chat's row names the newest until you read it, and a bar over its box
/// a chip each, which opens its answer where it stands. It goes once
/// you've read that answer.
@immutable
class AnsweredThread {
  const AnsweredThread({
    required this.kind,
    required this.title,
    required this.at,
    required this.note,
    this.page,
    this.decision,
  });

  final AnsweredKind kind;

  /// What your note is on, as the server names it: a page's title, else
  /// its topic; a review's note's file and lines, as
  /// `lib/src/picker.dart:42-43`, or the review's topic for one on the
  /// review itself; a decision's id, as `shell/p8`.
  final String title;

  /// When its agent's latest answer there came.
  final DateTime at;

  /// The note whose thread it is, by its id there, as `n3`: a page's or a
  /// review's note; on a decision, your note or answer its agent's latest
  /// reply went to.
  final String note;

  /// A page's or a review's: its page.
  final PageId? page;

  /// A decision's: the decision.
  final DecisionId? decision;

  /// What it's known by across changes: where it is and its note, whatever
  /// its title and time.
  Object get key => (kind, page, decision, note);

  @override
  bool operator ==(Object other) =>
      other is AnsweredThread &&
      other.kind == kind &&
      other.title == title &&
      other.at == at &&
      other.note == note &&
      other.page == page &&
      other.decision == decision;

  @override
  int get hashCode => Object.hash(kind, title, at, note, page, decision);
}
