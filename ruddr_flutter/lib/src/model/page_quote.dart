import 'page_change.dart';
import 'quoted_words.dart';
import 'review.dart' show CodeSide;

// The words of a review's Markdown page a note is on (A706; review.md, *A
// Markdown file reads as its page*): what a selection holds of its blocks, as
// the file reads at one end, never as the page draws both, the words that went
// among those that came; and where such words are drawn, for the mark they keep
// while their note is open.

/// A block of a page as it's drawn: its [part], and the pieces of each of its
/// texts, a cell's each for a table's row.
typedef DrawnBlock = ({PagePart part, List<List<PagePiece>> pieces});

/// Whether the file reads [piece] of [part] at [side]: its words, never what the
/// page puts among them.
bool _readsAt(PagePart part, PagePiece piece, CodeSide side) =>
    piece.at != null &&
    switch ((piece.word, part.stands)) {
      (PageWord.stays, PageStands.gone) => side == CodeSide.base,
      (PageWord.stays, PageStands.came) => side == CodeSide.head,
      (PageWord.stays, _) => true,
      (PageWord.went, _) => side == CodeSide.base,
      (PageWord.came, _) => side == CodeSide.head,
      (PageWord.addressWent || PageWord.addressCame, _) => false,
    };

/// What [held], a stretch of each of its texts, holds of [block]'s words as the
/// file reads them at [side], a space between two cells', and where they start
/// in the block's words there; null for none of them.
QuotedWords? heldWords(DrawnBlock block, List<Stretch?> held, CodeSide side) {
  final text = StringBuffer();
  int? start;
  var at = 0;
  for (final (cell, pieces) in block.pieces.indexed) {
    // The space between two cells.
    if (cell > 0) at++;
    final stretch = cell < held.length ? held[cell] : null;
    var from = 0;
    var parted = text.isNotEmpty;
    for (final piece in pieces) {
      final to = from + piece.run.words.length;
      if (_readsAt(block.part, piece, side)) {
        final first = stretch == null || stretch.from < from
            ? from
            : stretch.from;
        final last = stretch == null
            ? from
            : stretch.to > to
            ? to
            : stretch.to;
        if (first < last) {
          start ??= at + first - from;
          if (parted) text.write(' ');
          parted = false;
          text.write(piece.run.words.substring(first - from, last - from));
        }
        at += piece.run.words.length;
      }
      from = to;
    }
  }
  return start == null
      ? null
      : QuotedWords(text: text.toString(), start: start);
}

/// What [held] holds of [block] as it's drawn, the words that went and those
/// that came alike; null for none.
String? drawnWords(DrawnBlock block, List<Stretch?> held) {
  final texts = [
    for (final (cell, pieces) in block.pieces.indexed)
      if (cell < held.length)
        if (held[cell] case (:final from, :final to))
          [
            for (final piece in pieces) piece.run.words,
          ].join().substring(from, to),
  ];
  return texts.isEmpty ? null : texts.join(' ');
}

/// Where [words], a note's on [blocks], those of its lines at [side] in their
/// order, stand in each of them as it's drawn: a list for each of its texts, in
/// more than one stretch where words that went are drawn among them. The time
/// nearest where they start is the one, counted from the first block's first
/// word; none anywhere for words that aren't there any more.
List<List<List<Stretch>>> stretchesOf(
  List<DrawnBlock> blocks,
  QuotedWords words,
  CodeSide side,
) {
  final text = StringBuffer();
  // Where each character of the text is drawn: none for a space or a line
  // break between two cells or two blocks.
  final drawn = <({int block, int cell, int at})?>[];
  for (final (index, block) in blocks.indexed) {
    if (index > 0) {
      text.write('\n');
      drawn.add(null);
    }
    for (final (cell, pieces) in block.pieces.indexed) {
      if (cell > 0) {
        text.write(' ');
        drawn.add(null);
      }
      var from = 0;
      for (final piece in pieces) {
        final length = piece.run.words.length;
        if (_readsAt(block.part, piece, side)) {
          text.write(piece.run.words);
          for (var at = from; at < from + length; at++) {
            drawn.add((block: index, cell: cell, at: at));
          }
        }
        from += length;
      }
    }
  }
  final found = [
    for (final block in blocks) [for (final _ in block.pieces) <Stretch>[]],
  ];
  final times = words.timesIn(text.toString());
  final nearest = QuotedWords.nearestOf([
    for (final time in times) time.from,
  ], words.start);
  if (nearest == null) return found;
  final (:from, :to) = times[nearest];
  for (final place in drawn.sublist(from, to).nonNulls) {
    final stretches = found[place.block][place.cell];
    if (stretches.lastOrNull case (
      from: final first,
      to: final last,
    ) when last == place.at) {
      stretches.last = (from: first, to: last + 1);
    } else {
      stretches.add((from: place.at, to: place.at + 1));
    }
  }
  return found;
}
