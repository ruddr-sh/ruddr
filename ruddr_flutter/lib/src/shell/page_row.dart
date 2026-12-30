import 'package:flutter/foundation.dart' show immutable;

import '../model/code_grammar.dart' show TypedColours;
import '../model/page_change.dart';
import '../model/page_text.dart' show CodeHeld;
import '../model/review.dart' show CodeSide;

// A Markdown page's rows as one thing draws them, wherever they stand: in a
// review, where you read the page and where you type in it (docs.md, *You type
// into the page*; A757).

/// A row of a page as it's drawn (`PageLook`, `PageBody`): a block of the page,
/// and how far its change is marked and folded, where it's among a review's
/// (`CodeBlock`), whose diff then folds away to how it reads now.
abstract interface class PageRowDrawn {
  /// What names it among the page's rows, the same for as long as it stands.
  Object get id;
  PagePart get part;

  /// All the parts of the code block or the table it's one of ([PagePart.card]),
  /// the same list for each; it alone for any other.
  List<PagePart> get cardParts;

  /// The colours of the code block it's a line of, where you type in it: they're
  /// read from the line you changed on. Null for any other.
  TypedColours? get colours;

  /// What the ground of the code block it's a line of holds by, as you type in it;
  /// null where it's as wide as its longest line.
  CodeHeld? get held;

  /// The end its words lead from, as a link's.
  CodeSide get side;

  /// How it stands among the changes shown: as it did, for one that none of them
  /// changes.
  PageStands get stands;

  /// How far its diff has folded away, and how far its change stands marked, from
  /// 0 to 1.
  double get folded;
  double get markedBy;

  /// Whether it carries its change's box; whether its end says show diff once
  /// it's marked, or hide diff, where either is said; and in how many places its
  /// change stands, where that's said too.
  bool get first;
  bool get saysShow;
  bool get saysHide;
  bool get saysDiff;
  int? get same;

  /// Whether a line of a Mermaid block stands as it's written, whatever the block
  /// draws, as while you write in it (`TypedRow.asLines`).
  bool get asLines;
}

/// A row of a page you read or type in: at rest, with no box and nothing said at
/// its end; one changed as its diff.
@immutable
final class PageRowRead implements PageRowDrawn {
  const PageRowRead(
    this.part, {
    required this.id,
    required this.cardParts,
    this.colours,
    this.held,
    this.asLines = false,
  });

  @override
  final Object id;
  @override
  final PagePart part;
  @override
  final List<PagePart> cardParts;
  @override
  final TypedColours? colours;
  @override
  final CodeHeld? held;
  @override
  final bool asLines;

  @override
  CodeSide get side => part.now == null ? CodeSide.base : CodeSide.head;
  @override
  PageStands get stands => part.stands;
  @override
  double get folded => 0;
  @override
  double get markedBy => 0;
  @override
  bool get first => false;
  @override
  bool get saysShow => false;
  @override
  bool get saysHide => false;
  @override
  bool get saysDiff => false;
  @override
  int? get same => null;
}
