import 'dart:ui' as ui show BoxHeightStyle;

import 'package:flutter/painting.dart';

// Where each letter of a page's words stands, for the caret, a click and what's
// selected (docs.md, *You type into the page*; A757).

/// Where the letters of a row's words stand, in the row's own pixels, as they're
/// drawn ([PageLook.lettersOf]): each of its [texts], a table's row's one for
/// each cell; none for a row with no words, as a rule or a picture. Whoever asks
/// for them lets them go ([dispose]).
final class PageLetters {
  const PageLetters(this.texts);

  final List<LettersLaid> texts;

  /// The text at [x], across the row: the last that starts before it, or the
  /// first; null for a row with none.
  LettersLaid? textAt(double x) => texts.isEmpty
      ? null
      : texts.lastWhere((text) => text.at.dx <= x, orElse: () => texts.first);

  void dispose() {
    for (final text in texts) {
      text._painter.dispose();
    }
  }
}

/// A place between two letters where a caret stands: before the letter [letter];
/// or with [ends], where a line goes on under another with no room between them,
/// at the end of the one over it.
typedef LetterPlace = ({int letter, bool ends});

/// Some words as they're laid out, from [at] in their row, [width] wide.
final class LettersLaid {
  LettersLaid(this._painter, this.at, this.width) : text = _painter.plainText;

  final TextPainter _painter;
  final Offset at;
  final double width;
  final String text;

  double get height => _painter.height;
  Rect get rect => at & Size(width, height);

  static TextPosition _position(LetterPlace place) => TextPosition(
    offset: place.letter,
    affinity: place.ends ? TextAffinity.upstream : TextAffinity.downstream,
  );

  /// Where a caret at [place] stands, no wider than a line.
  Rect caretAt(LetterPlace place) {
    final position = _position(place);
    final from = _painter.getOffsetForCaret(position, Rect.zero);
    return (at + from) &
        Size(0, _painter.getFullHeightForCaret(position, Rect.zero));
  }

  /// The place nearest to [point] of the row.
  LetterPlace placeAt(Offset point) {
    final position = _positionAt(point);
    final letter = position.offset;
    if (position.affinity == TextAffinity.downstream) {
      return (letter: letter, ends: false);
    }
    // Past the end of a line that goes on under it: before its last room, as
    // after it a caret stands on the next.
    return _isRoom(letter)
        ? (letter: letter - 1, ends: false)
        : (letter: letter, ends: goesOnAt(letter));
  }

  /// The letter drawn under [point] of the row, or the nearest to it.
  int letterUnder(Offset point) {
    final TextPosition(:offset, :affinity) = _positionAt(point);
    return affinity == TextAffinity.upstream && offset > 0
        ? offset - 1
        : offset;
  }

  TextPosition _positionAt(Offset point) => _painter.getPositionForOffset(
    Offset(point.dx - at.dx, (point.dy - at.dy).clamp(0, height - .5)),
  );

  /// Whether the letter [letter] starts a line that goes on from the one over it
  /// with no room between them.
  bool goesOnAt(int letter) =>
      letter > 0 &&
      letter < text.length &&
      text[letter - 1] != '\n' &&
      !_isRoom(letter) &&
      caretAt((letter: letter, ends: false)).top >
          caretAt((letter: letter, ends: true)).top + 1;

  bool _isRoom(int letter) =>
      letter > 0 && letter < text.length && text[letter - 1] == ' ';

  /// Where the line that [place] is on starts, and where a caret at its end
  /// stands.
  ({int start, int end}) lineAt(LetterPlace place) {
    final line = _painter.getLineBoundary(_position(place));
    return (
      start: line.start,
      end: _isRoom(line.end) ? line.end - 1 : line.end,
    );
  }

  /// Where a caret before the letter [letter] stands a word on, or a word back.
  int wordFrom(int letter, {required bool forward}) {
    final words = _painter.wordBoundaries.moveByWordBoundary;
    return forward
        ? words.getTrailingTextBoundaryAt(letter) ?? text.length
        : words.getLeadingTextBoundaryAt(letter - 1) ?? 0;
  }

  /// The word the letter [letter] is of.
  TextRange wordAt(int letter) =>
      _painter.getWordBoundary(TextPosition(offset: letter));

  /// Where the letters from [first] up to [end] stand, as what's selected is
  /// drawn: a box on each line they're on.
  List<Rect> boxesOf(int first, int end) => [
    for (final box in _painter.getBoxesForSelection(
      TextSelection(baseOffset: first, extentOffset: end),
      boxHeightStyle: ui.BoxHeightStyle.max,
    ))
      box.toRect().shift(at),
  ];
}
