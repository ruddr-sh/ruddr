import 'package:flutter/foundation.dart' show listEquals;
import 'package:flutter/rendering.dart' show SelectionRegistrar;
import 'package:flutter/widgets.dart';
import 'package:flutter_hooks/flutter_hooks.dart';

import '../model/page_quote.dart';
import '../model/quoted_words.dart';
import '../model/review.dart';
import '../widgets/glyph.dart';
import '../widgets/selection_lines.dart';
import '../widgets/unselected.dart';
import 'page_blocks.dart' show drawnBlockOf;
import 'page_row.dart';
import 'read_selection.dart';
import 'review_code.dart';

// Selecting a Markdown page's words in a review's code (A706; review.md, *A
// Markdown file reads as its page*): by a drag or a double click on the desktop,
// a double tap on the phone, as in what you read elsewhere ([ReadSelection]),
// with a note on them beside Copy. The code's lines keep their own cursor's
// selection, and its heads, its folds and its cards are no part of it.

/// Words of a review's page, by the lines of the blocks they're in.
typedef PageQuoted = ({CodeLines lines, QuotedWords words});

/// Words of one block of a page that are selected, as the file reads them.
typedef PageWordsHeld = ({PageRowDrawn row, QuotedWords words});

/// A block of a page as it's drawn now, and what of it is selected.
class PageBlockHeld {
  PageBlockHeld(this.row, this.drawn);

  PageRowDrawn row;
  DrawnBlock drawn;
  final held = SelectionHeld();

  /// The letters of each of its texts that a picture among them stands for
  /// (A764); none for one with no pictures drawn.
  List<List<Stretch>> pictures = const [];

  /// A stretch of each of its texts; one with nothing in it takes no selection,
  /// so it has none.
  List<Stretch?> get _stretches {
    final parts = held.parts.iterator;
    return [
      for (final (at, pieces) in drawn.pieces.indexed)
        _around(
          pictures.elementAtOrNull(at) ?? const [],
          pieces.fold(0, (sum, piece) => sum + piece.run.words.length),
          parts,
        ),
    ];
  }

  /// What's selected of a text of [length] letters, whose [pictures] part it for
  /// Flutter, which selects no picture: from the first of its [parts] with any to
  /// the last, each picture in it or out of it whole. Those that begin the text are
  /// in it with the first letter after them where it comes from before them, as no
  /// words before them say so.
  static Stretch? _around(
    List<Stretch> pictures,
    int length,
    Iterator<PartHeld> parts,
  ) {
    int? from, to;
    var at = 0;
    // Whether it comes from before the text, by the first part of it.
    bool? comes;
    void takes(int until) {
      if (until <= at || !parts.moveNext()) return;
      final (:words, :all, :before) = parts.current;
      comes ??= before;
      final held = all ? (from: at, to: until) : words;
      if (held == null) return;
      from ??= held.from;
      to = held.to;
    }

    for (final picture in pictures) {
      takes(picture.from);
      at = picture.from + 1;
    }
    takes(length);
    var (first, last) = (from, to);
    if (first == null || last == null) return null;
    var begins = 0;
    for (final picture in pictures) {
      if (picture.from == begins) begins = picture.to;
    }
    if (first <= begins && comes!) first = 0;
    for (final picture in pictures) {
      if (first! > picture.from && first < picture.to) first = picture.to;
      if (last! > picture.from && last < picture.to) last = picture.to;
    }
    return first! < last! ? (from: first, to: last) : null;
  }
}

/// What's selected of the pages of a review's code, which holds one for as long
/// as it's drawn: its blocks, as they're built, in the order [_placeOf] says of
/// their rows.
class PageSelection {
  PageSelection(this._placeOf);

  final int? Function(Object row) _placeOf;
  final held = SelectionHeld();
  final _blocks = <PageBlockHeld>{};

  void holds(PageBlockHeld block) => _blocks.add(block);
  void letsGo(PageBlockHeld block) => _blocks.remove(block);

  /// Whether [at], in the window, stands on words selected.
  bool isOn(Offset at) => _blocks.any((block) => block.held.isOn(at));

  /// Lets go of what's selected.
  void clear() => held.clear();

  /// The words selected, block by block, down the page, as the files read at
  /// the end that has some of every block's: at the head, a word replaced giving
  /// the one that came; or at the base, as in a paragraph taken out, alone or
  /// with one that stands around it. Where neither has them all, as in a
  /// paragraph and the one it was rewritten as, those at the head; and as
  /// they're drawn where neither has any, as a link's address.
  ({CodeSide side, List<PageWordsHeld> blocks})? _read() {
    final blocks = [
      for (final block in _blocks)
        if (_placeOf(block.row.id) case final place?)
          (place: place, row: block.row, block: block, held: block._stretches),
    ]..sort((a, b) => a.place.compareTo(b.place));
    final read = [
      for (final (place: _, :row, :block, :held) in blocks)
        (
          row: row,
          head: _some(heldWords(block.drawn, held, CodeSide.head)),
          base: _some(heldWords(block.drawn, held, CodeSide.base)),
        ),
    ].where((block) => block.head != null || block.base != null).toList();
    if (read.isNotEmpty) {
      final side =
          read.every((block) => block.head != null) ||
              (read.any((block) => block.base == null) &&
                  read.any((block) => block.head != null))
          ? CodeSide.head
          : CodeSide.base;
      return (
        side: side,
        blocks: [
          for (final (:row, :head, :base) in read)
            if (side == CodeSide.head ? head : base case final words?)
              (row: row, words: words),
        ],
      );
    }
    final drawn = [
      for (final (place: _, :row, :block, :held) in blocks)
        if (drawnWords(block.drawn, held) case final text?
            when text.trim().isNotEmpty)
          (row: row, words: QuotedWords(text: text, start: 0)),
    ];
    return drawn.isEmpty ? null : (side: drawn.first.row.side, blocks: drawn);
  }

  /// [words], but for none and for those of whitespace alone.
  static QuotedWords? _some(QuotedWords? words) =>
      words == null || words.text.trim().isEmpty ? null : words;

  /// The words selected of each block, down the page; null while nothing is.
  List<PageWordsHeld>? get blocks => _read()?.blocks;

  /// What Copy copies of it, a line for each block; null while nothing is.
  String? get copied => switch (_read()) {
    (side: _, :final blocks) => [
      for (final (row: _, :words) in blocks) words.text,
    ].join('\n'),
    null => null,
  };

  /// What a review's note on it is on: the words, and the lines of all the blocks
  /// they're in; null while nothing is selected, and for words in two files, which
  /// no note is on.
  PageQuoted? get quoted {
    final read = _read();
    if (read == null) return null;
    final (:side, blocks: held) = read;
    final blocks = [
      for (final (:row, :words) in held)
        if (row is CodeBlock) (row: row, words: words),
    ];
    final first = blocks.firstOrNull;
    if (first == null) return null;
    final file = pathAt(first.row.file, side);
    int? low, high;
    for (final (:row, words: _) in blocks) {
      if (pathAt(row.file, side) != file) return null;
      final own = notedAt(row, side);
      if (own == null) continue;
      low = low == null || own.first < low ? own.first : low;
      high = high == null || own.last > high ? own.last : high;
    }
    if (low == null || high == null) return null;
    final text = [for (final (row: _, :words) in blocks) words.text].join('\n');
    return (
      lines: (file: file, first: low, last: high, side: side),
      words: QuotedWords(
        text: text.trim(),
        start: first.words.start + text.length - text.trimLeft().length,
      ),
    );
  }
}

/// Whether a code's rows have a page's blocks among them, asked again only as they
/// change.
class PagesAmong {
  List<CodeRow>? _rows;
  var _pages = false;

  bool among(List<CodeRow> rows) {
    if (identical(rows, _rows)) return _pages;
    _rows = rows;
    return _pages = rows.any((row) => row is CodeBlock);
  }
}

/// Where the words of [quotes] are drawn in the blocks of [rows] they're in, by
/// each block's row: worked out again only once the rows or the words change.
class PageQuotes {
  List<CodeRow>? _rows;
  List<PageQuoted> _quotes = const [];
  var _on = const <Object, List<List<Stretch>>>{};

  Map<Object, List<List<Stretch>>> on(
    List<CodeRow> rows,
    List<PageQuoted> quotes,
  ) {
    if (identical(rows, _rows) && listEquals(quotes, _quotes)) return _on;
    _rows = rows;
    _quotes = quotes;
    final on = <Object, List<List<Stretch>>>{};
    for (final (:lines, :words) in quotes) {
      final blocks = [
        for (final row in rows)
          if (row is CodeBlock && isIn(row, lines)) row,
      ];
      final found = stretchesOf(
        [for (final row in blocks) drawnBlockOf(row)],
        words,
        lines.side,
      );
      for (final (index, row) in blocks.indexed) {
        if (found[index].every((stretches) => stretches.isEmpty)) continue;
        final others = on[row.id];
        on[row.id] = others == null
            ? found[index]
            : [
                for (final (cell, stretches) in found[index].indexed)
                  [...others[cell], ...stretches],
              ];
      }
    }
    return _on = on;
  }
}

/// [child], a page's rows, or a review's code, whose pages' words are selected
/// ([selection]): from a press [onWords], and no other, which stays the code's,
/// but one in a thread's card ([inCard]), whose words are its own. [onNote] starts
/// a note on what's selected, as [quoted] has it, none for null and none where the
/// code takes none; [keys] hold the keys as it's selected.
class PageWordsSelected<Q extends Object> extends StatelessWidget {
  const PageWordsSelected({
    super.key,
    required this.selection,
    required this.onWords,
    this.inCard,
    required this.quoted,
    required this.onNote,
    this.keys,
    required this.child,
  });

  final PageSelection selection;
  final bool Function(PointerDownEvent event) onWords;
  final bool Function(PointerDownEvent event)? inCard;
  final Q? Function() quoted;
  final ValueChanged<Q>? onNote;
  final FocusNode? keys;
  final Widget child;

  @override
  Widget build(BuildContext context) => ReadSelection(
    keys: keys,
    whole: false,
    child: _Noted<Q>(
      selection: selection,
      quoted: quoted,
      onNote: onNote,
      child: Builder(
        builder: (context) => RawGestureDetector(
          gestures: {
            ...unselectedDrag(context, from: (event) => !onWords(event)),
            ...unselectedMenu(
              from: (event) =>
                  !onWords(event) && !(inCard?.call(event) ?? false),
            ),
          },
          child: SelectionLines(
            held: selection.held,
            says: () => selection.copied,
            child: child,
          ),
        ),
      ),
    ),
  );
}

/// A sliver a code's rows stand among, as History's commit over its file
/// (`ReviewCode.around`), whose words are no part of what's selected of the
/// rows', which take the selection past it ([PagesAmongOthers]).
class NoPagesIn extends StatelessWidget {
  const NoPagesIn({super.key, required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) => _Selecting(
    registrar: SelectionContainer.maybeOf(context),
    child: SelectionContainer.disabled(child: child),
  );
}

class _Selecting extends InheritedWidget {
  const _Selecting({required this.registrar, required super.child});

  final SelectionRegistrar? registrar;

  @override
  bool updateShouldNotify(_Selecting oldWidget) =>
      registrar != oldWidget.registrar;
}

/// A code's rows, [child], in a sliver of what stands around them
/// ([NoPagesIn]): selected as they are with nothing around them.
class PagesAmongOthers extends StatelessWidget {
  const PagesAmongOthers({super.key, required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) => switch (context
      .dependOnInheritedWidgetOfExactType<_Selecting>()
      ?.registrar) {
    final registrar? => SelectionRegistrarScope(
      registrar: registrar,
      child: child,
    ),
    null => child,
  };
}

/// [child], whose selection's bar offers a note on it ([onNote]).
class _Noted<Q extends Object> extends HookWidget {
  const _Noted({
    required this.selection,
    required this.quoted,
    required this.onNote,
    required this.child,
  });

  final PageSelection selection;
  final Q? Function() quoted;
  final ValueChanged<Q>? onNote;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    final quotables = ReadSelection.quotablesOf(context);
    final note = useRef((quoted: quoted, onNote: onNote));
    note.value = (quoted: quoted, onNote: onNote);
    useEffect(() {
      // What it was as the bar opened: the selection goes before its act runs.
      Q? on;
      final quotable = Quotable(
        held: selection.held,
        label: noteWordsLabel,
        onPhone: noteWordsOnPhoneLabel,
        glyph: Glyphs.quote,
        offered: () =>
            note.value.onNote != null && (on = note.value.quoted()) != null,
        onQuote: (_) {
          if (on case final on?) note.value.onNote?.call(on);
        },
      );
      quotables?.add(quotable);
      return () => quotables?.remove(quotable);
    }, [quotables, selection]);
    return child;
  }
}
