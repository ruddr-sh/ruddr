import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/foundation.dart';
import 'package:flutter/gestures.dart';
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_hooks/flutter_hooks.dart';
import 'package:hooks_riverpod/hooks_riverpod.dart';
import 'package:ruddr_client/find_words.dart';
import 'package:ruddr_client/markdown_file.dart'
    show MarkdownCode, MarkdownCodeLine, MarkdownItem;

import '../model/page.dart' show elementNameOf;
import '../model/page_change.dart';
import '../model/page_elements.dart';
import '../model/page_heard.dart';
import '../model/page_text.dart' show RowsChange, TypedRow;
import '../model/page_typing.dart';
import '../model/quoted_words.dart';
import '../model/review.dart' show CodeSide;
import '../model/web_address.dart';
import '../theme/form_factor.dart' show FormFactor, onPhoneProvider;
import '../theme/motion.dart';
import '../theme/palette.dart';
import '../widgets/found_words.dart';
import '../widgets/key_stops.dart' show KeysTaken, NoKeyStop;
import '../widgets/primary_key.dart';
import '../widgets/wheel_glide.dart';
import '../widgets/whole_pixels.dart' show onWholePixels;
import '../widgets/written_field.dart';
import '../widgets/zoom.dart';
import 'page_blocks.dart';
import 'page_field.dart';
import 'page_pictures.dart';
import 'page_reading.dart';
import 'page_row.dart';
import 'page_rows.dart';
import 'page_script.dart' show hoverRest;
import 'page_selection.dart';
import 'page_web.dart';

// A Markdown page where you read it, drawn by the app itself (docs.md, *Read,
// Edit, Markdown*; A756): what a chat's page and a Markdown file of Files show, on
// the desktop and the phone, in place of a web view on the server's drawing of it.

/// A note or a question that a screen reader opens from the page, by its [id] in its
/// layer, and what it's [called] ([LayerNote.called]).
typedef _Door = ({String id, String called});

/// A Markdown page's view, drawn by the app: its rows in the app's own list
/// ([PageRows]), and the app's layer on them. What asks a page's view of anything
/// asks this one the same, and hears the same of it ([PageSurface]), so that a
/// page's pane, its margin, its sheets and Files read one as the other. A text of
/// its page is shown in one of its own, as a version is in a web view.
///
/// What a view needs of the web alone does nothing here: its scheme and its
/// colours are the app's as they stand, and its keys the app's to hear.
final class DrawnSurface extends ChangeNotifier implements PageSurface {
  /// What you set of its page as you read it, which each of the page's views has
  /// from the one before it.
  DrawnSurface([PageReading? reading]) : reading = reading ?? PageReading();

  final PageReading reading;

  /// What has the keys as you read it, from your click in it on; and, in it, what
  /// takes what you type.
  final keys = FocusNode(debugLabel: 'A page');
  final _typed = FocusNode(debugLabel: 'What you type in a page');

  /// What the row over a phone's keyboard asks of the page you type in.
  final typedKeys = PageTypingKeys();

  /// Gives it the keys, as your click in it does.
  void takesKeys() => (_types ? _typed : keys).requestFocus();

  /// Where its pictures come from, let go with it; none draws their names.
  PagePictures? get pictures => _pictures;
  PagePictures? _pictures;

  /// None: the app draws it, as wide as its pane in the same frame.
  @override
  final ValueListenable<Color?> ground = ValueNotifier(null);

  final _events = StreamController<PageEvent>.broadcast();
  @override
  Stream<PageEvent> get events => _events.stream;
  void _tell(PageEvent event) {
    if (!_disposed) _events.add(event);
  }

  @override
  Stream<void> get gone => const Stream.empty();

  var _disposed = false;

  /// Has its view draw it again: soon, as it may be told as the window builds.
  void _redraw() => scheduleMicrotask(() {
    if (!_disposed) notifyListeners();
  });

  /// What its version says, in Markdown; and whether it's an `.mdx`'s.
  String get text => _text;
  var _text = '';
  bool get mdx => _mdx;
  var _mdx = false;

  /// Its rows, each named by its place, as its version's text never changes; or, once
  /// you type in it, those of the page as you typed it, each named as that has it.
  List<PageRowRead> get rows => _rows;
  var _rows = const <PageRowRead>[];

  /// Where each of [rows] stands among them, by its name.
  Map<Object, int> get _at =>
      _placesOf ??= {for (final (at, row) in _rows.indexed) row.id: at};
  Map<Object, int>? _placesOf;

  /// What a note is on among them, read as something is looked up: what's found stands
  /// on its rows from then on ([_On]), so that a letter you type asks for none of it.
  PageElements? get _elements => _elementsNow ??= !_hasShown && _typing == null
      ? null
      : _typing == null
      ? PageElements([for (final row in _rows) row.part])
      : PageElements.typed([
          for (final at in _partsAt) _typedOf[at],
        ], _typing!.page);
  PageElements? _elementsNow;
  var _hasShown = false;

  /// Which of its rows each part of the page is: each, but for the blank lines you
  /// made, which are none of its own, and a link's definition, which is none of the
  /// page as you read it, so none that a note names by its place there; one on lines
  /// has it where you type.
  List<int> get _partsAt => _partsNow ??= [
    for (var at = 0; at < _rows.length; at++)
      if (_isPart(at)) at,
  ];
  List<int>? _partsNow;
  bool _isPart(int at) {
    if (_typing == null) return true;
    final row = _typedOf[at];
    return !row.isMade && (_onLines || !row.part.block.defines);
  }

  /// What [row] is, as a screen reader says it (A761): one of your changes by what
  /// they made of it, and any other as the page has it now.
  PageHeard _heardOf(PageRowDrawn row) {
    final at = _at[row.id];
    if (at == null || row.stands.changed) return pageHeardOf(row.part);
    final typed = _typing == null ? null : _typedOf.elementAtOrNull(at);
    final part = typed?.part ?? row.part;
    // Its lists are read for an item alone.
    final PageBlock(:begins, :block) = part.block;
    if (begins == 0 || !block.within.any((each) => each is MarkdownItem)) {
      return pageHeardOf(part);
    }
    final place = _placeOf(at);
    return pageHeardOf(
      part,
      item: place == null ? null : _elements?.itemFrom(place),
    );
  }

  /// The part of the page that the row at [at] is; null for one that's none.
  int? _placeOf(int at) => switch (_partOf(at)) {
    final place? when _partsAt[place] == at => place,
    _ => null,
  };

  /// The part of the page that the row at [at] is; for a blank line you made, the
  /// one over it, or the first.
  int? _partOf(int at) {
    final parts = _partsAt;
    if (parts.isEmpty) return null;
    var (low, high) = (0, parts.length - 1);
    while (low < high) {
      final middle = (low + high + 1) >> 1;
      if (parts[middle] <= at) {
        low = middle;
      } else {
        high = middle - 1;
      }
    }
    return low;
  }

  /// What the row at [at] says, for its Find ([PageFind.page]).
  String saysAt(int at) => _saysOf(_rows[at]);
  static String _saysOf(PageRowDrawn row) => [
    ?row.part.block.alert?.label,
    for (final words in row.part.block.words) words.text,
  ].join(' ');

  /// Told what you typed, for its Find: which of its rows say something else now, or
  /// where some came or went ([PageFind.typed]).
  void Function(List<int> rows, RowsChange? came)? onTyped;

  // ---- The page as you type in it.

  /// The page as you type in it, which it draws in place of its version's text; and
  /// whether it takes what you type, waits for a save's answer first, or shows your
  /// changes ([PageField.changes]).
  PageTyping? get typing => _typing;
  PageTyping? _typing;
  var _types = false;
  var _waits = false;
  ValueNotifier<bool>? _showsChanges;
  ValueNotifier<bool>? _takesAll;
  final _typedRows = TypedRowsDrawn();

  /// Draws the page as you type in it from now on, [typing], or as it had it, where
  /// that's none: with a caret in it while it's [on], first at the words in sight,
  /// and none of what you type while a save's answer [waits] to come.
  void types({
    PageTyping? typing,
    ValueNotifier<bool>? changes,
    ValueNotifier<bool>? takesAll,
    required bool on,
    bool waits = false,
  }) {
    final comes = on && !_types;
    if (comes) _startsInSight(typing ?? _typing);
    if (typing != null && !identical(typing, _typing)) {
      _typing?.removeListener(_retyped);
      _typing = typing..addListener(_retyped);
      _showsChanges = changes;
      _takesAll = takesAll;
      _follows = false;
      _retyped();
    }
    if (!comes && on == _types && waits == _waits) return;
    final turns = on != _types;
    _types = on;
    _waits = waits;
    if (_typing case final typing? when turns) {
      _follows = false;
      // A page you read has none of a picture's lines.
      if (!on) typing.shut();
      _rows = const [];
      _takesTyped();
    }
    _redraw();
  }

  /// Has the caret of [typing] stand at the first words in sight, unless you left
  /// it in sight.
  void _startsInSight(PageTyping? typing) {
    final view = _view;
    if (view == null || typing == null || _rows.isEmpty) return;
    final had = identical(typing, _typing);
    if (had) {
      final box = places.placeOf(typing.names[typing.caret.at]);
      if (box != null && box.top < view.height && box.bottom > 0) return;
    }
    final first = firstInSight;
    final line = had
        ? _typedOf[first].first
        : _rows[first].part.nowLines?.first;
    if (line != null) typing.moveToLine(line);
  }

  List<TypedRow>? _typedAs;

  /// Those of the page's rows as you typed it that [rows] are, each at its place:
  /// all of them where you type; where you read it, none that defines a link, which a
  /// page draws nothing of there ([PageBlock.defines]), and each Mermaid block drawn,
  /// the one you wrote in last too.
  var _typedOf = const <TypedRow>[];

  void _takesTyped() {
    final typing = _typing!;
    final rows = _rows;
    final drawn = _typedRows.of(typing, places.look);
    bool isOwn(TypedRow row) => row.part.block.defines || row.asLines;
    if (_types || !typing.rows.any(isOwn)) {
      _typedOf = typing.rows;
      _rows = drawn;
    } else {
      final read = [
        for (final (at, row) in typing.rows.indexed)
          if (!row.part.block.defines) (row: row, drawn: drawn[at]),
      ];
      _typedOf = [for (final (:row, drawn: _) in read) row];
      _rows = [
        for (final (row: _, :drawn) in read)
          drawn.asLines
              ? PageRowRead(
                  drawn.part,
                  id: drawn.id,
                  cardParts: drawn.cardParts,
                  colours: drawn.colours,
                  held: drawn.held,
                )
              : drawn,
      ];
    }
    _elementsNow = null;
    _partsNow = null;
    if (identical(_rows, rows)) {
      final changed = _typedRows.changed;
      final own = [for (final (:at, was: _) in changed) at];
      onTyped?.call(own, null);
      return _staysOn(own, [for (final (at: _, :was) in changed) was]);
    }
    _placesOf = null;
    if (_typedRows.came case final came? when _follows) {
      final (:from, :to, was: end) = came;
      onTyped?.call(const [], came);
      return _staysOn(
        [for (var at = from; at < to; at++) at],
        rows.sublist(from, end),
        came: came,
      );
    }
    _follows = _types;
    _anchor = _anchorNow();
    if (_isMarked) _onLayer();
  }

  /// Whether what's on the page follows the rows it's on, as you type; else each is
  /// looked up anew, as in the page you read, and as you come to type in it.
  var _follows = false;

  /// What you typed changed the page, or moved the caret alone.
  void _retyped() {
    final typing = _typing!;
    if (identical(typing.rows, _typedAs)) return;
    _typedAs = typing.rows;
    _takesTyped();
    if (!_types) return _redraw();
    // Where you type, the field draws its rows by itself.
    scheduleMicrotask(() {
      if (!_disposed) _retypes.value++;
    });
  }

  final _retypes = ValueNotifier(0);

  /// Tells as its rows change, drawn again or by what you type, by which they find
  /// their places, and its Find what they say.
  late final moves = Listenable.merge([this, _retypes]);

  /// Whether anything of it is marked, or followed, by where it stands.
  bool get _isMarked =>
      _layer.notes.isNotEmpty ||
      _layer.questions.isNotEmpty ||
      _layer.ring != null ||
      _changes.isNotEmpty ||
      _anchorOn != null;

  @override
  String get title => _title;
  var _title = '';

  final places = PageRowPlaces();
  final _spot = ScrollSpot();
  late final scroll = _PageScroll(_spot);

  /// How large its view is, in its own pixels, once its rows are laid out in it.
  Size? _view;
  final _laid = Completer<void>();

  /// How many times its rows were laid out, for what's drawn round them.
  final _stands = ValueNotifier(0);

  /// Shows [text], an `.mdx`'s with [mdx], and completes once it's laid out, as a
  /// view that loaded it; at the heading that [address] names, if any; its
  /// pictures from [pictures].
  Future<void> shows(
    String text, {
    bool mdx = false,
    String address = '',
    PagePictures? pictures,
  }) async {
    _pictures?.dispose();
    _pictures = pictures;
    _text = text;
    _mdx = mdx;
    final read = PageChange.whole(text, mdx: mdx);
    final parts = read?.parts ?? const <PagePart>[];
    _rows = [
      for (final (place, part) in parts.indexed)
        PageRowRead(
          part,
          id: place,
          cardParts: read!.cards[part.card] ?? [part],
        ),
    ];
    _hasShown = true;
    _placesOf = null;
    _partsNow = null;
    _elementsNow = null;
    final elements = _elements!;
    _title = elements.firstHeading ?? '';
    _redraw();
    await _laid.future;
    if (_disposed) return;
    if (elements.heading(address) case final heading?) {
      _jumpTo(_offsetOf(heading, under: PageRows.over));
    }
    _tell(const PageReady(address: ''));
    _tell(PageTitled(_title));
  }

  /// It's shown a text ([shows]), never an address.
  @override
  Future<void> load(Uri url, {Uri? beside}) =>
      throw UnsupportedError('a page the app draws is shown its text');

  /// Its rows are laid out in a view of [size], again as anything of them moved.
  void _laidIn(Size size) {
    if (_disposed) return;
    _view = size;
    if (!_laid.isCompleted) _laid.complete();
    _stands.value++;
    _tellPlaces();
  }

  // ---- The app's layer on it.

  var _layer = const PageLayer();

  /// What the layer's notes and its questions are on, by their ids, none for one
  /// that's gone; what changed, in the layer's order; and what the ring is on, and the
  /// note it's of, where the layer has that.
  var _notes = const <String, _On?>{};
  var _questions = const <String, _On?>{};
  var _changes = const <_On?>[];
  _On? _ring;
  String? _ringed;

  /// The notes and the questions a screen reader opens from the page, by the name of
  /// the row that each stands on, or begins on.
  var _doors = const <Object, List<_Door>>{};

  /// Those of the row that [id] names; none for most.
  List<_Door>? _doorsOn(Object id) => _doors[id];

  void _findDoors() {
    final was = _doors;
    final doors = <Object, List<_Door>>{};
    void add(String id, String? called, _On? on) {
      if (called == null || on == null) return;
      (doors[on.begins] ??= []).add((id: id, called: called));
    }

    for (final LayerNote(:id, :called) in _layer.notes) {
      add(id, called, _notes[id]);
    }
    for (final LayerQuestion(:id, :called) in _layer.questions) {
      add(id, called, _questions[id]);
    }
    // The same ones for as long as they are, so that nothing of theirs is built
    // again as you type.
    _doors = {
      for (final MapEntry(key: row, value: own) in doors.entries)
        row: listEquals(was[row], own) ? was[row]! : own,
    };
  }

  /// Whether its notes are on the lines of the blocks they're on, as Files' are.
  var _onLines = false;

  @override
  Future<LayerFound> layer(PageLayer layer) async {
    final was = _layer;
    _layer = layer;
    if (_elements == null) return const LayerFound();
    final found = _onLayer(was: _follows ? was : null);
    _said = null;
    _redraw();
    _tellPlaces();
    return found;
  }

  /// Finds what the layer's on in the page as it is now; but what stood as well in
  /// [was], the one before it, stays on the rows it's on, whatever they say since.
  LayerFound _onLayer({PageLayer? was}) {
    final layer = _layer;
    if (_elements == null) return const LayerFound();
    final notes = {
      if (was != null)
        for (final LayerNote(:id, :says) in was.notes) (id, says): ?_notes[id],
    };
    final questions = {
      if (was != null)
        for (final LayerQuestion(:id, :on) in was.questions)
          (id, on): ?_questions[id],
    };
    _notes = {
      for (final LayerNote(:id, :says) in layer.notes)
        id: notes[(id, says)] ?? _onOf(_notedBy(says)),
    };
    _questions = {
      for (final LayerQuestion(:id, :on) in layer.questions)
        id: questions[(id, on)] ?? _onAll(_asked(on)),
    };
    _findDoors();
    if (was == null || !listEquals(was.changes, layer.changes)) {
      _changes = [
        for (final path in layer.changes) _onAll(_elements!.at(path)),
      ];
    }
    final ring = layer.ringSays;
    _ringed = ring == null || ring.lines != null
        ? null
        : layer.notes.where((note) => note.says == ring).firstOrNull?.id;
    if (_ringed case final id?) {
      _ring = _notes[id];
    } else if (was == null || was.ringSays != ring) {
      _ring = _onOf(_ringedBy(ring));
    }
    final asked = {
      for (final MapEntry(key: id, value: on) in _questions.entries)
        id: _elementOf(on),
    };
    return LayerFound(
      notes: {
        for (final MapEntry(key: id, value: on) in _notes.entries)
          id: _elementOf(on)?.from,
      },
      questions: {
        for (final MapEntry(key: id, value: on) in asked.entries) id: on?.from,
      },
      questionsOn: {
        for (final MapEntry(key: id, value: on) in asked.entries)
          if (on != null) id: elementNameOf(on.text, on.tag),
      },
      changes: _changes.nonNulls.length,
    );
  }

  /// What a note that [says] so is on in the page as it is now; null for one that's
  /// gone.
  PageNoted? _notedBy(NoteSays says) {
    final (:path, :text, :words, :lines) = says;
    return lines == null
        ? _elements!.noted(path, text, words: words)
        : _whole(_elements!.byLines(lines));
  }

  /// What a ring that [says] so is on: as a note, or on what a way to its lines lands
  /// on.
  PageNoted? _ringedBy(NoteSays? says) => switch (says) {
    null => null,
    (path: _, text: _, words: _, lines: final lines?) => _whole(
      _elements!.landingOn(lines),
    ),
    final says => _notedBy(says),
  };

  /// The element that a question [on] a selector decides.
  PageElement? _asked(String? on) => on == null ? null : _elements!.select(on);

  static PageNoted? _whole(PageElement? element) =>
      element == null ? null : (element: element, words: null);

  // ---- What's on it stands on its rows, by their names, whatever you type.

  _On? _onAll(PageElement? element) => _onOf(_whole(element));

  /// [noted] by its rows; null for nothing, or for what holds none.
  _On? _onOf(PageNoted? noted) {
    if (noted == null) return null;
    final (:element, :words) = noted;
    final PageElement(:from, :to, :tag, :depth) = element;
    if (from == to) return null;
    Object nameOf(int place) => _rows[_partsAt[place]].id;
    return _On(
      nameOf(from),
      nameOf(to - 1),
      tag: tag,
      depth: depth,
      words: words == null
          ? null
          : {
              for (final (at, texts) in words.indexed)
                if (texts.any((each) => each.isNotEmpty))
                  nameOf(from + at): texts,
            },
    );
  }

  /// Which of its rows [on] is on, from the first to the last; null for one that's gone.
  ({int first, int last})? _rowsOn(_On? on) =>
      switch ((_at[on?.first], _at[on?.last])) {
        (final first?, final last?) => (first: first, last: last),
        _ => null,
      };

  /// The element that [on] is, as the page has it now; null for one that's gone.
  PageElement? _elementOf(_On? on) {
    if (on == null) return null;
    PageElement? found;
    for (final name in {on.first, on.last}) {
      final at = _at[name];
      final place = at == null ? null : _placeOf(at);
      if (place == null) continue;
      final its = _elements!.likest(place, tag: on.tag, depth: on.depth);
      if (its.tag == on.tag) return its;
      found ??= its;
    }
    return found;
  }

  /// You typed: the [rows] at these places are others now than the [olds], and with them
  /// some [came] or went. All that's on any other stays there, looked up in none of the
  /// page. What's on one of them is on what it is now: on the row that says what its own
  /// did; else on what's left of it, its words looked for again there; else, until those
  /// are back, on what stands where it was.
  void _staysOn(List<int> rows, List<PageRowRead> olds, {RowsChange? came}) {
    if (rows.isEmpty && came == null) return;
    // What holds rows beside those that came may hold them too.
    final (from, to) = came == null
        ? (rows.first, rows.last)
        : (came.from - 1, came.to);
    final went = {for (final row in olds) row.id: row.part};
    late final said = _sayings(rows);
    _follow((on, {finds, says}) {
      if (on == null) {
        final its = says?.call();
        final isBack =
            came != null ||
            its != null &&
                (said.containsKey(its.text) ||
                    its.words != null && _wordsIn(rows, its.words!) != null);
        if (!isBack) return null;
        return _onOf(its == null ? _whole(finds?.call()) : _notedBy(its));
      }
      final own = went[on.first];
      final its = on.said ?? (own == null ? null : PageElements.textOf(own));
      final stays = on.said == null && its == _saysNow(_at[on.first]);
      if (its != null && !stays) {
        if (said[its] case final at?) {
          return _wordsOf(_likest(at, on), says?.call().words);
        }
      }
      final stands = _rowsOn(on);
      if (stands != null && (stands.last < from || stands.first > to)) {
        return on;
      }
      final words = says?.call().words;
      // A letter leaves it what it is.
      if (came == null && (stays || rows.length == 1)) {
        return _wordsOf(on, words);
      }
      if (own != null && on.first == on.last && words != null) {
        // Counted from its own row, as they were.
        final under = rows.where((at) => at >= (stands?.first ?? 0)).toList();
        if (_wordsIn(under, words) case final found?) {
          return _likest(_at[found.keys.first]!, on).withWords(found);
        }
      }
      if (_elementOf(on) case final left?) {
        return _wordsOf(_onAll(left)!.saying(on.said), words);
      }
      // A blank line in its place.
      if (stands != null) return on.saying(its);
      final last = math.min(rows.lastOrNull ?? from + 1, _rows.length - 1);
      final place = _partOf(last);
      return (place == null ? on : _onAll(_elements!.of(place))!).saying(its);
    });
  }

  /// Which of [rows] says what, the first that says it.
  Map<String, int> _sayings(List<int> rows) {
    final said = <String, int>{};
    for (final at in rows) {
      if (_saysNow(at) case final text? when text.isNotEmpty) {
        said.putIfAbsent(text, () => at);
      }
    }
    return said;
  }

  /// What the row [at] says, as an element's text; null for one that's no part.
  String? _saysNow(int? at) =>
      at == null || !_isPart(at) ? null : PageElements.textOf(_rows[at].part);

  /// What's most like [on] that the row [at] is in.
  _On _likest(int at, _On on) =>
      _onAll(_elements!.likest(_placeOf(at)!, tag: on.tag, depth: on.depth))!;

  /// [on] with its [words] where they stand in its rows now; on all of it, with none
  /// there.
  _On _wordsOf(_On on, QuotedWords? words) {
    final stands = _rowsOn(on);
    if (words == null || stands == null) return on;
    final (:first, :last) = stands;
    return on.withWords(
      _wordsIn([for (var at = first; at <= last; at++) at], words),
    );
  }

  /// Has each thing that's on the page be on what [stands] says, given what it was on:
  /// a note by what it [says], and what else by what [finds] it in the page.
  void _follow(
    _On? Function(
      _On? on, {
      NoteSays Function()? says,
      PageElement? Function()? finds,
    })
    stands,
  ) {
    if (_anchorOn case final says?) _anchor = stands(_anchor, says: () => says);
    if (!_isMarked) return;
    final PageLayer(:notes, :questions, :changes, :ringSays) = _layer;
    _notes = {
      for (final note in notes)
        note.id: stands(_notes[note.id], says: () => note.says),
    };
    _questions = {
      for (final LayerQuestion(:id, :on) in questions)
        id: stands(_questions[id], finds: () => _asked(on)),
    };
    _changes = [
      for (final (at, on) in _changes.indexed)
        stands(on, finds: () => _elements!.at(changes[at])),
    ];
    _ring = _ringed == null
        ? (ringSays == null ? null : stands(_ring, says: () => ringSays))
        : _notes[_ringed];
    _findDoors();
  }

  /// Where [words] stand in the page's [rows], by the names of those they're in; null
  /// where they don't.
  Map<Object, List<List<Stretch>>>? _wordsIn(
    List<int> rows,
    QuotedWords words,
  ) {
    final own = [
      for (final at in rows)
        if (_isPart(at)) _rows[at],
    ];
    final found = PageElements.stretchesAmong([
      for (final PageRowRead(:part) in own) part,
    ], words);
    final all = {
      for (final (at, texts) in found.indexed)
        if (texts.any((each) => each.isNotEmpty)) own[at].id: texts,
    };
    return all.isEmpty ? null : all;
  }

  /// The words of the row [id] names that what you have open is on, a list for
  /// each of its texts; none for a row it isn't on, or one it's on whole.
  List<List<Stretch>>? _markedOf(Object id) => _ring?.words?[id];

  @override
  Future<void> onLines(bool on) async {
    if (on == _onLines) return;
    _onLines = on;
    _elementsNow = null;
    _partsNow = null;
  }

  // ---- Where what's on it stands, from its view's top left.

  /// Where [on] is drawn: its words, or the ground they stand on; null with nothing
  /// laid out, or for one that's gone.
  Rect? _boxOf(_On? on) {
    final rows = _rowsOn(on);
    if (on == null || rows == null) return null;
    final (:first, :last) = rows;
    Rect? box;
    for (var at = first; at <= last; at++) {
      final its = _rowBox(at, named: on.tag == 'blockquote' && at == first);
      if (its != null) box = box?.expandToInclude(its) ?? its;
    }
    // What stands round all of it, and not each of its rows.
    return switch (on.tag) {
      'pre' when _diagramAt(first) == null => box?.inflateBy(
        vertical: PageLook.codeOver,
      ),
      'table' => box?.inflateBy(
        vertical: PageLook.tableOver + PageLook.cellOver,
      ),
      'blockquote' when box != null => Rect.fromLTRB(
        box.left - PageLook.quoteIn,
        box.top,
        box.right,
        box.bottom,
      ),
      _ => box,
    };
  }

  /// The rows of the Mermaid block drawn as one thing whose line the row [at] is; null
  /// for any other row ([PageLook.drawsDiagram]).
  ({int first, int last})? _diagramAt(int at) {
    final row = _rows[at];
    if (!(places.look?.drawsDiagram(row) ?? false)) return null;
    final code = _codeOf(row);
    var (first, last) = (at, at);
    while (first > 0 && identical(_codeOf(_rows[first - 1]), code)) {
      first--;
    }
    while (last < _rows.length - 1 &&
        identical(_codeOf(_rows[last + 1]), code)) {
      last++;
    }
    return (first: first, last: last);
  }

  static MarkdownCode? _codeOf(PageRowRead row) =>
      switch (row.part.block.block) {
        MarkdownCodeLine(:final code) => code,
        _ => null,
      };

  /// Where what the row [at] draws stands, with an alert's name over its words where
  /// [named].
  Rect? _rowBox(int at, {bool named = false}) {
    // The first of a Mermaid block's lines draws all of it.
    final row = _rows[_diagramAt(at)?.first ?? at];
    final stands = places.placeOf(row.id);
    final look = places.look;
    if (stands == null || look == null) return null;
    final stood = look.stoodOf(row, places.across, _formOf(look, row));
    final (left, right) = switch (stood) {
      PageStood(card: (:final left, :final width)) => (left, left + width),
      PageStood(:final diagram?) => (diagram.left, diagram.right),
      PageStood(frames: [final first, ...final others]) => others.fold(
        (first.at.left, first.at.right),
        (sides, frame) => (
          math.min(sides.$1, frame.at.left),
          math.max(sides.$2, frame.at.right),
        ),
      ),
      PageStood(:final lefts, :final widths) when lefts.isNotEmpty => (
        lefts.first,
        lefts.last + widths.last,
      ),
      _ => (0.0, places.across),
    };
    final top = named ? stood.first : stood.top;
    return Rect.fromLTRB(
      left,
      top,
      right,
      math.max(top, stood.tall - stood.under),
    ).shift(stands.topLeft);
  }

  static PageForm _formOf(PageLook look, PageRowDrawn row) =>
      look.formOf(row, diff: true);

  /// Where the words that something is on stand in their rows, worked out once for how
  /// their page is set: it's asked at each step of a scroll.
  final _wordsLaid = Expando<_WordsLaid>('where the words of a note stand');

  Rect? _rectOf(_On? on) {
    final words = on?.words;
    final look = places.look;
    if (words == null || look == null) return _boxOf(on);
    final rows = _rowsOn(on);
    if (rows == null) return null;
    // Words of a Mermaid block that's drawn stand nowhere of their own.
    if (_diagramAt(rows.first) case final drawn? when rows.last <= drawn.last) {
      return _rowBox(drawn.first);
    }
    var laid = _wordsLaid[words];
    if (laid == null ||
        !identical(laid.look, look) ||
        laid.across != places.across) {
      laid = _wordsLaid[words] = (
        look: look,
        across: places.across,
        rows: [
          for (final MapEntry(key: id, value: texts) in words.entries)
            if (_at[id] case final at?)
              if (_boxInRow(_rows[at], texts) case final box?)
                (id: id, box: box),
        ],
      );
    }
    Rect? box;
    for (final (:id, box: its) in laid.rows) {
      final stands = places.placeOf(id);
      if (stands == null) continue;
      final here = its.shift(stands.topLeft);
      box = box?.expandToInclude(here) ?? here;
    }
    return box;
  }

  /// Where [texts], stretches of each of the texts of [row], stand in it.
  Rect? _boxInRow(PageRowRead row, List<List<Stretch>> texts) {
    if (texts.every((stretches) => stretches.isEmpty)) return null;
    final look = places.look!;
    final letters = look.lettersOf(row, places.across, _formOf(look, row));
    try {
      final boxes = [
        for (final (at, stretches) in texts.indexed)
          if (at < letters.texts.length)
            for (final (:from, :to) in stretches)
              ...letters.texts[at].boxesOf(from, to),
      ];
      return boxes.isEmpty
          ? null
          : boxes.reduce((box, each) => box.expandToInclude(each));
    } finally {
      letters.dispose();
    }
  }

  /// It came to rest, for the panel the chat area leaves to keep how far down.
  void _rested() {
    if (!_layer.follows) _tell(PageDepth(_y));
  }

  /// What was told last of where its notes stand, for a scroll that moves nothing
  /// to tell nothing.
  PagePlaces? _said;

  /// Tells where the notes, the questions and what a new note is on stand now, as
  /// whoever follows them asks.
  void _tellPlaces() {
    final view = _view;
    if (view == null || _disposed) return;
    _tellAnchor(view);
    if (!_layer.follows) return;
    Rect? shown(Rect? box) => box == null || box.isEmpty ? null : box;
    final places = PagePlaces(
      notes: {
        for (final MapEntry(key: id, value: noted) in _notes.entries)
          id: shown(_rectOf(noted)),
      },
      questions: {
        for (final MapEntry(key: id, value: on) in _questions.entries)
          id: shown(_boxOf(on)),
      },
      viewport: view,
      y: _y,
      height: _height,
    );
    final said = _said;
    if (said != null &&
        said.y == places.y &&
        said.height == places.height &&
        said.viewport == places.viewport &&
        mapEquals(said.notes, places.notes) &&
        mapEquals(said.questions, places.questions)) {
      return;
    }
    _tell(_said = places);
  }

  /// What a note being written is on, as it was said and as the page has it, and
  /// where it was last told to stand.
  NoteSays? _anchorOn;
  _On? _anchor;
  _On? _anchorNow() => switch (_anchorOn) {
    final says? when _elements != null => _onOf(_notedBy(says)),
    _ => null,
  };
  ({Rect? rect})? _anchorSaid;

  @override
  Future<void> anchor(String? path, {String? text, QuotedWords? words}) async {
    _anchorOn = path == null
        ? null
        : (path: path, text: text ?? '', words: words, lines: null);
    _anchor = _anchorNow();
    _anchorSaid = null;
    if (_view case final view? when path != null) _tellAnchor(view, now: true);
  }

  void _tellAnchor(Size view, {bool now = false}) {
    if (_anchor == null && !now) return;
    final rect = _rectOf(_anchor);
    if (_anchorSaid case (rect: final said) when said == rect) return;
    _anchorSaid = (rect: rect);
    _tell(PageRect(rect: rect, viewport: view));
  }

  // ---- How far down it is, and what takes it anywhere.

  double get y => _y;
  double get _y => scroll.hasClients ? scroll.offset : _spot.offset;

  /// How tall it is, scrolled whole.
  double get _height => scroll.hasClients
      ? scroll.position.maxScrollExtent + scroll.position.viewportDimension
      : 0;

  void _jumpTo(double y) {
    if (!scroll.hasClients) {
      _spot.offset = math.max(0, y);
      return;
    }
    final position = scroll.position;
    position.jumpTo(
      clampDouble(y, position.minScrollExtent, position.maxScrollExtent),
    );
  }

  void _glideTo(double y) {
    if (!scroll.hasClients) return _jumpTo(y);
    final position = scroll.position;
    unawaited(
      jumpThenGlide(
        position,
        clampDouble(y, position.minScrollExtent, position.maxScrollExtent),
        Motion.of(position.context.storageContext).medium,
      ),
    );
  }

  /// How far down the page stands with [element]'s top [under] down its view.
  double _offsetOf(PageElement element, {required double under}) =>
      _y + (_boxOf(_onAll(element))?.top ?? 0) - under;

  @override
  Future<double> scrollY() async => _y;

  @override
  Future<void> scrollTo(double y) async => _jumpTo(y);

  @override
  Future<void> scrollDown(double by, {required bool glides}) async {
    if (!scroll.hasClients) return;
    glides ? scroll.position.pointerScroll(by) : _jumpTo(_y + by);
  }

  @override
  Future<void> wheel(
    Offset scrollDelta, {
    required Offset at,
    required double ratio,
  }) => _wheel(scrollDelta.dy);

  /// Goes [by] down the window, as the wheel turned, however large it's drawn.
  Future<void> _wheel(double by) =>
      scrollDown(by / reading.zoom.value, glides: true);

  @override
  Future<void> flyOn(double by, {required double speed}) async {
    if (!scroll.hasClients) return;
    if (scroll.position case final ScrollActivityDelegate position) {
      position.goBallistic(speed);
    }
  }

  @override
  Future<void> land() async {
    if (scroll.hasClients) _jumpTo(_y);
  }

  /// The first of its rows that begins in sight, by its place; the one in sight,
  /// where none does.
  int get firstInSight {
    var over = 0;
    for (final id in places.built) {
      final (at, stands) = (_at[id], places.placeOf(id));
      if (at == null || stands == null) continue;
      if (stands.top >= 0) {
        return stands.top < (_view?.height ?? 0) ? at : over;
      }
      over = at;
    }
    return over;
  }

  /// Takes it to the first of [words] in the row at [at], in the middle of its
  /// view, unless they're in sight already, clear of what stands [covered] wide and
  /// tall over its top right.
  void goToFound(int at, FindWords words, {required Size covered}) {
    final view = _view;
    final box = _foundIn(at, words);
    if (view == null || box == null) return;
    final over = Offset(view.width - covered.width, 0) & covered;
    if (box.top >= 0 && box.bottom <= view.height && !box.overlaps(over)) {
      return;
    }
    _glideTo(_y + box.center.dy - view.height / 2);
  }

  /// Where the first of [words] in the row at [at] stands; the row, where none of
  /// its words is drawn, as a picture's name.
  Rect? _foundIn(int at, FindWords words) {
    if (at >= _rows.length) return null;
    final row = _rows[at];
    final stands = places.placeOf(row.id);
    if (stands == null) return null;
    final marks = [
      for (final text in row.part.block.words)
        words.marksIn(text.text).firstOrNull,
    ];
    final first = marks.indexWhere((mark) => mark != null);
    final box = _boxInRow(row, [
      for (final (at, mark) in marks.indexed)
        [if (at == first && mark != null) (from: mark.start, to: mark.end)],
    ]);
    return box == null ? stands : box.shift(stands.topLeft);
  }

  /// Takes it back to [y] down it, where you read before.
  void goBack(double y) => _glideTo(y);

  /// Reads it on by a view, [by] times, less the lines that you read last.
  void _pageOn(int by) {
    if (_view case final view?) _glideTo(_y + by * view.height * _paged);
  }

  /// How much of its view a page's step takes, as a browser's does.
  static const _paged = .875;

  @override
  Future<bool> go(
    String? address, {
    String? path,
    String? text,
    QuotedWords? words,
    BlockLines? lines,
    double covered = 0,
  }) async {
    await _laid.future;
    final elements = _elements;
    final view = _view;
    if (_disposed || elements == null || view == null) return false;
    final to = lines != null
        ? _onAll(elements.landingOn(lines))
        : path != null && path.isNotEmpty
        ? _onOf(elements.noted(path, text ?? '', words: words))
        : null;
    if (to == null) {
      final heading = elements.heading(address ?? '');
      if (heading == null) return false;
      _glideTo(_offsetOf(heading, under: PageRows.over));
      return true;
    }
    return _goesTo(to, view, covered: covered);
  }

  /// Takes it to what [to] is on, in the middle of what its [view] shows; whether that
  /// stands anywhere.
  bool _goesTo(_On to, Size view, {double covered = 0}) {
    final box = _rectOf(to);
    if (box == null) return false;
    final room = view.height * (1 - covered);
    final y = _y + box.top - math.max(0, (room - box.height) / 2);
    // Under a sheet it's there as the sheet comes.
    covered > 0 ? _jumpTo(y) : _glideTo(y);
    return true;
  }

  @override
  Future<void> firstChange() async {
    await _laid.future;
    if (_disposed) return;
    if ((_changes.nonNulls.firstOrNull, _view) case (
      final first?,
      final view?,
    )) {
      _goesTo(first, view);
    }
  }

  @override
  Future<({BlockLines lines, double at})?> blockRead() async {
    final elements = _elements;
    final view = _view;
    if (elements == null || view == null || _y <= 0) return null;
    for (final (place, at) in _partsAt.indexed) {
      final box = _rowBox(at);
      if (box == null || box.bottom <= 0) continue;
      if (box.top >= view.height) return null;
      final on = elements.namedOn(place);
      if (on.lines case final lines?) {
        return (lines: lines, at: (_boxOf(_onAll(on)) ?? box).top);
      }
    }
    return null;
  }

  @override
  Future<double> standBlock(BlockLines lines, {required double at}) async {
    await _laid.future;
    if (!_disposed) {
      if (_elements?.landingOn(lines) case final on?) {
        _jumpTo(_offsetOf(on, under: at));
      }
    }
    return _y;
  }

  // ---- Notes you begin on it.

  var _noteMode = false;
  var _ctrl = false;

  /// Whether a click notes what it's on.
  bool get _notesNow => _noteMode || _ctrl || primaryHeld();

  @override
  Future<void> noting(bool on) async {
    _noteMode = on;
    _redraw();
  }

  @override
  Future<void> ctrl(bool held) async {
    _ctrl = held;
    _redraw();
  }

  /// The element a note at [at] of its view is on; null with nothing there.
  PageElement? _elementAt(Offset at) {
    final elements = _elements;
    final row = _at[places.rowAt(at)?.row.id];
    final place = row == null ? null : _partOf(row);
    if (elements == null || place == null) return null;
    return _onLines
        ? elements.namedOn(place)
        : _diagramAt(row!) == null
        ? elements.of(place)
        : elements.codeOn(place);
  }

  /// Tells of a note on what stands at [at].
  void _noteAt(Offset at) {
    final on = _elementAt(at);
    if (on == null) return;
    _tell(
      _clickOn(
        on,
        rect: _boxOf(_onAll(on)),
        lines: _onLines ? on.lines : null,
        takesIn: _onLines ? const [] : _takenIn(on, null),
      ),
    );
  }

  /// A note on [blocks], words selected of its rows, down the page; null for none.
  PageNoteClick? _noteOn(List<PageWordsHeld>? blocks) {
    final elements = _elements;
    if (elements == null || blocks == null) return null;
    final held = [
      for (final (:row, :words) in blocks)
        if (_at[row.id] case final at?)
          if (_partOf(at) case final place?) (place: place, words: words),
    ];
    final on = elements.quoted(held);
    if (on == null) return null;
    final (:element, :words) = on;
    final rect = _rectOf(
      _onOf((
        element: element,
        words: elements.stretchesIn(element.from, element.to, words),
      )),
    );
    if (!_onLines) {
      return _clickOn(
        element,
        rect: rect,
        words: words,
        takesIn: _takenIn(element, words),
      );
    }
    final first = elements.namedOn(held.first.place);
    final last = elements.namedOn(held.last.place);
    return _clickOn(
      first,
      rect: rect,
      lines: switch ((first.lines, last.lines)) {
        (final from?, final to?) => (
          first: math.min(from.first, to.first),
          last: math.max(from.last, to.last),
        ),
        (final lines, _) => lines,
      },
    );
  }

  List<String> _takenIn(PageElement element, QuotedWords? words) => [
    for (final MapEntry(key: id, value: on) in _notes.entries)
      if (_elementOf(on) case final its?
          when _elements!.takesIn(element, words, (
            element: its,
            words: switch (on?.words) {
              final words? => [
                for (final at in _partsAt.getRange(its.from, its.to))
                  words[_rows[at].id] ?? const [],
              ],
              null => null,
            },
          )))
        id,
  ];

  PageNoteClick _clickOn(
    PageElement element, {
    required Rect? rect,
    QuotedWords? words,
    BlockLines? lines,
    List<String> takesIn = const [],
  }) => PageNoteClick(
    path: element.path,
    tag: element.tag,
    text: element.text,
    rect: rect ?? Rect.zero,
    viewport: _view ?? Size.zero,
    address: '',
    words: words,
    lines: lines,
    takesIn: takesIn,
  );

  // ---- Its links.

  /// Opens [address], a link's of its own, [way]: a heading of the page where the
  /// page has it, and whatever else beside it, as the app has it (A727).
  void _open(String address, LinkWay way) {
    if (address.startsWith('#') || address.isEmpty) {
      if (_elements?.heading(address) case final heading?) {
        return _glideTo(_offsetOf(heading, under: PageRows.over));
      }
      if (!_onLines) return;
    }
    if (webAddressOf(address) case final url?) {
      return _tell(PageLink(SiteLink(url, way)));
    }
    _tell(_onLines ? PageFileLink(address) : PageLacks(address));
  }

  /// The link drawn at [at] of its view; null for none.
  String? _linkAt(Offset at) {
    final look = places.look;
    final found = places.rowAt(at);
    if (look == null || found == null) return null;
    final (:row, at: here) = found;
    final letters = look.lettersOf(row, places.across, _formOf(look, row));
    try {
      for (final (place, text) in letters.texts.indexed) {
        if (!text.rect.contains(here)) continue;
        final letter = text.letterUnder(here);
        // Past the end of a line is on none of its letters.
        if (!text
            .boxesOf(letter, letter + 1)
            .any((box) => box.contains(here))) {
          return null;
        }
        final words = row.part.block.words.elementAtOrNull(place);
        return words?.linkAt(letter);
      }
      return null;
    } finally {
      letters.dispose();
    }
  }

  // ---- What it shows beside its rows.

  var _ownBar = true;

  @override
  Future<void> ownBar(bool shows) async {
    if (shows == _ownBar) return;
    _ownBar = shows;
    _redraw();
  }

  @override
  Widget build(BuildContext context) => _DrawnPage(this);

  @override
  bool get standsAsLeft => false;

  /// Once the frame that draws it as it stands has been, where it's built.
  @override
  Future<void> drawn({
    Duration within = const Duration(milliseconds: 250),
  }) async {
    if (_view == null || _disposed) return;
    await WidgetsBinding.instance.endOfFrame.timeout(within, onTimeout: () {});
  }

  @override
  Future<Map<String, String?>> names(List<String> addresses) async => {
    for (final address in addresses) address: _elements?.heading(address)?.text,
  };

  // What a web view alone needs.

  @override
  set markdown(bool value) {}
  @override
  void pause() {}
  @override
  void resume() {}
  @override
  void leaveKeys() {}
  @override
  Future<void> scheme(Brightness brightness) async {}
  @override
  Future<void> theme(Map<String, String> colors) async {}
  @override
  Future<void> sendKey(bool takes) async {}

  @override
  void dispose() {
    if (_disposed) return;
    _disposed = true;
    if (!_laid.isCompleted) _laid.complete();
    unawaited(_events.close());
    _stands.dispose();
    _retypes.dispose();
    _typing?.removeListener(_retyped);
    _typed.dispose();
    typedKeys.dispose();
    keys.dispose();
    _pictures?.dispose();
    scroll.dispose();
    super.dispose();
  }
}

/// Where the words of a note stand in their rows, each by its name, as [look] sets them
/// [across] wide.
typedef _WordsLaid = ({
  PageLook look,
  double across,
  List<({Object id, Rect box})> rows,
});

/// What something of the app's layer is on, by the names of the rows that hold it, from
/// the [first] to the [last]: it stays on them, whatever you type in them and whatever
/// comes or goes beside them.
@immutable
final class _On {
  const _On(
    this.first,
    this.last, {
    required this.tag,
    required this.depth,
    this.words,
    this.said,
  });

  final Object first;
  final Object last;

  /// The page's element that was, by its tag, and how many it stood in
  /// ([PageElement.depth]).
  final String tag;
  final int depth;

  /// The words it's on, by the name of each of its rows that they're in, a list for
  /// each of the row's texts; null for all of it.
  final Map<Object, List<List<Stretch>>>? words;

  /// What its first row said, for one whose rows you took out: it's on what stands
  /// where it was, until a row says that again.
  final String? said;

  /// The row it begins on.
  Object get begins => words?.keys.first ?? first;

  _On withWords(Map<Object, List<List<Stretch>>>? words) =>
      _On(first, last, tag: tag, depth: depth, words: words, said: said);

  _On saying(String? said) =>
      _On(first, last, tag: tag, depth: depth, words: words, said: said);

  /// Whether [other] is all of the same.
  bool isAs(_On? other) =>
      other != null &&
      other.first == first &&
      other.last == last &&
      other.depth == depth;
}

extension on Rect {
  Rect inflateBy({required double vertical}) =>
      Rect.fromLTRB(left, top - vertical, right, bottom + vertical);
}

/// A page's scroll, whose list is built in another pane before the one it had goes,
/// as from Files to a chat's: the one built last says where it stands.
class _PageScroll extends WheelGlideController {
  _PageScroll(ScrollSpot spot) : super(spot: spot);

  @override
  ScrollPosition get position => positions.last;
}

/// A Markdown page's rows with the app's layer on them, where [page]'s view
/// stands: your presses on them, and what's outlined of them.
class _DrawnPage extends ConsumerStatefulWidget {
  _DrawnPage(this.page) : super(key: ObjectKey(page));

  final DrawnSurface page;

  @override
  ConsumerState<_DrawnPage> createState() => _DrawnPageState();
}

class _DrawnPageState extends ConsumerState<_DrawnPage>
    with TickerProviderStateMixin {
  DrawnSurface get _page => widget.page;
  PageReading get _reading => _page.reading;

  /// Whether it's typed in here.
  bool get _types => _page._types;

  late final _selection = PageSelection((row) => _page._at[row]);
  late final _ring = _PageRing(_page, this);
  late final _hover = _PageOutline(_page, this);

  /// Where a mouse's pointer stands on it, the element it's on while a click
  /// would note it, and how long until the outline goes there.
  Offset? _pointer;
  _On? _under;
  Timer? _rest;

  /// The press on its way, [words] what it began on that were selected; and
  /// whether it notes what it's on, which is then no link's, nor a selection's.
  ({int pointer, Offset at, int buttons, List<PageWordsHeld>? words})? _press;
  var _notes = false;

  @override
  void initState() {
    super.initState();
    _page
      ..addListener(_changed)
      .._retypes.addListener(_retyped)
      ..scroll.addListener(_scrolled);
    _reading.zoom.addListener(_changed);
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _rings();
  }

  @override
  void dispose() {
    _page
      ..removeListener(_changed)
      .._retypes.removeListener(_retyped)
      ..scroll.removeListener(_scrolled);
    _reading.zoom.removeListener(_changed);
    _rest?.cancel();
    _ring.dispose();
    _hover.dispose();
    super.dispose();
  }

  void _changed() {
    if (!mounted) return;
    setState(() {});
    if (identical(_page._typedAs, _drew)) {
      _rings();
      _points();
    } else {
      _regrips();
    }
  }

  /// The rows you typed that it drew last.
  List<TypedRow>? _drew;

  /// What you typed where the field draws it: what it holds may have moved.
  void _retyped() {
    if (!mounted) return;
    _regrips();
    if (_page._isMarked) _laidIn(_size);
  }

  /// Rings what it rang, and outlines what's under the pointer, in the page as you
  /// typed it, each at once.
  void _regrips() {
    _drew = _page._typedAs;
    _under = null;
    _hover.stand(null);
    _rings(glides: false);
    _points();
  }

  void _rings({bool glides = true}) => _ring.rings(
    _page._ring,
    _page._layer.ringMoment,
    Motion.of(context),
    glides: glides,
  );

  void _scrolled() {
    _page._tellPlaces();
    _points();
  }

  /// Its rows are laid out in [size], or moved in it.
  void _laidIn(Size size) => WidgetsBinding.instance.addPostFrameCallback((_) {
    if (mounted) _page._laidIn(size);
  });

  // ---- What a click would note.

  /// Has the outline go to what's under the pointer once it has rested there, so
  /// that what it crosses on its way moves nothing (A51); it goes at once.
  void _points() {
    final at = _pointer;
    final under = at == null || !_page._notesNow
        ? null
        : _page._onAll(_page._elementAt(at));
    if (under == null ? _under == null : under.isAs(_under)) return;
    _under = under;
    _rest?.cancel();
    if (under == null) return _hover.stand(null);
    if (under.isAs(_hover.on)) return;
    _rest = Timer(hoverRest, () {
      if (mounted) _hover.stand(under, glide: Motion.of(context).medium);
    });
  }

  void _down(PointerDownEvent event) {
    // The box you write in on the phone keeps its keyboard as a finger reads on; and
    // a page you type in asks for the keys itself.
    final writesOn =
        event.kind == PointerDeviceKind.touch &&
        ref.read(onPhoneProvider) &&
        writtenField() != null;
    if (!_types && !writesOn && !_page.keys.hasFocus) _page.keys.requestFocus();
    final primary =
        event.kind != PointerDeviceKind.mouse ||
        event.buttons == kPrimaryButton;
    _notes = primary && _page._notesNow;
    _press = (
      pointer: event.pointer,
      at: event.localPosition,
      buttons: event.buttons,
      words: _notes && !_types && _selection.isOn(event.position)
          ? _selection.blocks
          : null,
    );
  }

  void _up(PointerUpEvent event) {
    final press = _press;
    _press = null;
    if (press == null ||
        press.pointer != event.pointer ||
        (event.localPosition - press.at).distance > kTouchSlop) {
      return;
    }
    if (_notes) {
      final words = _page._noteOn(press.words);
      _selection.clear();
      return words == null ? _page._noteAt(press.at) : _page._tell(words);
    }
    if (press.buttons == kMiddleMouseButton && !_types) {
      if (_page._linkAt(press.at) case final link?) {
        _page._open(link, LinkWay.behind);
      }
    }
  }

  void _linked(CodeSide side, String address) {
    if (_notes) return;
    final keys = HardwareKeyboard.instance;
    _page._open(address, keys.isShiftPressed ? LinkWay.glance : LinkWay.front);
  }

  /// A finger held on it notes what it's on, as anywhere you read a page.
  void _held(LongPressStartDetails details) {
    // The press is its own: no tap's, as it lifts.
    _press = null;
    _notes = true;
    if (!_types) _selection.clear();
    unawaited(HapticFeedback.mediumImpact());
    _page._noteAt(details.localPosition);
  }

  // ---- How large its words are, and its keys.

  /// How far the wheel turned with Ctrl held since it last took a step, and how
  /// far it turns for one, in the window's pixels: a notch, on any system.
  var _turned = 0.0;
  static const _perStep = 40.0;

  /// How large its words were as fingers began to pinch it.
  var _pinched = 1.0;

  /// The wheel over it: with Ctrl held it takes its words a step larger or
  /// smaller, as a browser's page; else down it as far as it turned, however large
  /// it's drawn.
  void _wheeled(PointerSignalEvent event) {
    if (event is! PointerScrollEvent) return;
    final PointerScrollEvent(scrollDelta: Offset(:dx, :dy)) = event;
    void takes(void Function() turn) => GestureBinding
        .instance
        .pointerSignalResolver
        .register(event, (_) => turn());
    if (primaryHeld()) {
      return takes(() {
        if (_turned.sign != dy.sign) _turned = 0;
        _turned += dy;
        if (_turned.abs() < _perStep) return;
        _reading.step(_turned < 0 ? 1 : -1);
        _turned = 0;
      });
    }
    if (_reading.zoom.value == 1 ||
        dx != 0 ||
        HardwareKeyboard.instance.isShiftPressed) {
      return;
    }
    takes(() => unawaited(_page._wheel(dy)));
  }

  void _pinches() => _pinched = _reading.zoom.value;
  void _pinch(double scale) => _reading.reach(_pinched * scale);

  KeyEventResult _keyed(FocusNode _, KeyEvent event) {
    if (event is KeyUpEvent) return KeyEventResult.ignored;
    final keys = HardwareKeyboard.instance;
    if (primaryHeld()) {
      if (keys.isAltPressed) return KeyEventResult.ignored;
      switch (event.logicalKey) {
        case LogicalKeyboardKey.equal ||
            LogicalKeyboardKey.add ||
            LogicalKeyboardKey.numpadAdd:
          _reading.step(1);
        case LogicalKeyboardKey.minus || LogicalKeyboardKey.numpadSubtract:
          _reading.step(-1);
        case LogicalKeyboardKey.digit0 || LogicalKeyboardKey.numpad0:
          _reading.whole();
        case LogicalKeyboardKey.keyS when _page._typing != null:
          _page._tell(const PageSaveKey());
        default:
          return KeyEventResult.ignored;
      }
      return KeyEventResult.handled;
    }
    // Where you type, any other is what you type there.
    if (_types ||
        keys.isAltPressed ||
        keys.isMetaPressed ||
        keys.isControlPressed) {
      return KeyEventResult.ignored;
    }
    // The arrows and the pages' keys scroll it by the window's own.
    switch (event.logicalKey) {
      case LogicalKeyboardKey.space:
        _page._pageOn(keys.isShiftPressed ? -1 : 1);
      case LogicalKeyboardKey.home when !keys.isShiftPressed:
        _page._glideTo(0);
      case LogicalKeyboardKey.end when !keys.isShiftPressed:
        _page._glideTo(_page._height);
      default:
        return KeyEventResult.ignored;
    }
    return KeyEventResult.handled;
  }

  Widget _rowOf(PageRowDrawn row, PageLook look, double across) => _DrawnRow(
    page: _page,
    row: row,
    look: look,
    across: across,
    selection: _selection,
    onLink: _linked,
  );

  /// A row where you type in it, with what's drawn [under] its words.
  Widget _typedRowOf(
    PageRowDrawn row,
    PageLook look,
    double across, {
    Widget? under,
    bool isHeard = true,
  }) => _DrawnRow(
    page: _page,
    row: row,
    look: look,
    across: across,
    under: under,
    isHeard: isHeard,
  );

  /// The list its rows stand in, the same one where you read it and where you type
  /// in it, so that nothing of it is laid out again as you go from one to the other.
  Widget _rowsOf(
    List<PageRowDrawn> rows,
    PageRowBody bodyOf, {
    bool glides = true,
    Widget? floats,
  }) => PageRows(
    key: _list,
    rows: rows,
    places: _page.places,
    scroll: _page.scroll,
    bodyOf: bodyOf,
    pictures: _page.pictures,
    glides: glides,
    scrollbar: _page._ownBar,
    foot: _page._layer.under * _size.height,
    zoom: _reading.zoom.value,
    floats: floats,
  );

  final _list = GlobalKey(debugLabel: "A page's rows");
  var _size = Size.zero;

  @override
  Widget build(BuildContext context) {
    final palette = Palette.of(context);
    return PageOverKeyboard(
      keys: _types && FormFactor.of(context) == FormFactor.phone
          ? _page.typedKeys
          : null,
      givesAll: _page._takesAll,
      child: Zoom(
        factor: _reading.zoom.value / Zoom.factorOf(context),
        child: ColoredBox(
          color: palette.page,
          // Its keys scroll it, once it has them.
          child: PrimaryScrollController(
            controller: _page.scroll,
            child: KeysTaken(
              focusNode: _page.keys,
              onKeyEvent: _keyed,
              child: _Found(
                _page,
                child: LayoutBuilder(
                  builder: (context, room) {
                    _size = room.biggest;
                    // Until its text is read it has no list: rows that came to one
                    // that stood with none would open into it, as new ones do, and
                    // what goes to a place in it would find none.
                    if (!_page._hasShown) return const SizedBox.expand();
                    _laidIn(_size);
                    return _pressed(_drawn(context, palette));
                  },
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }

  /// Your presses on it, over [drawn], and what else your hands do there.
  Widget _pressed(Widget drawn) => Listener(
    onPointerDown: _down,
    onPointerUp: _up,
    onPointerCancel: (_) => _press = null,
    onPointerPanZoomStart: (_) => _pinches(),
    onPointerPanZoomUpdate: (event) => _pinch(event.scale),
    child: MouseRegion(
      onHover: (event) {
        _pointer = event.localPosition;
        _points();
      },
      onExit: (_) {
        _pointer = null;
        _points();
      },
      child: RawGestureDetector(
        excludeFromSemantics: true,
        gestures: {
          _Pinches: GestureRecognizerFactoryWithHandlers<_Pinches>(
            () => _Pinches(supportedDevices: _fingers),
            (pinch) => pinch
              ..onStart = ((_) => _pinches())
              ..onUpdate = (details) {
                if (details.pointerCount > 1) _pinch(details.scale);
              },
          ),
        },
        child: Stack(
          fit: StackFit.expand,
          children: [
            drawn,
            // Over what scrolls, whose wheel it has first.
            Listener(
              behavior: HitTestBehavior.translucent,
              onPointerSignal: _wheeled,
            ),
          ],
        ),
      ),
    ),
  );

  static const _fingers = {PointerDeviceKind.touch, PointerDeviceKind.stylus};

  /// [rows], where a finger held notes what it's on: inside what selects their
  /// words, whose own hold would take the finger first. A double tap selects, as in
  /// a review.
  Widget _heldBy(Widget rows) => RawGestureDetector(
    excludeFromSemantics: true,
    gestures: {
      LongPressGestureRecognizer:
          GestureRecognizerFactoryWithHandlers<LongPressGestureRecognizer>(
            () => LongPressGestureRecognizer(supportedDevices: _fingers),
            (hold) => hold.onLongPressStart = _held,
          ),
    },
    child: rows,
  );

  Widget _drawn(BuildContext context, Palette palette) {
    final layered = CustomPaint(
      foregroundPainter: _LayerPainter(
        page: _page,
        ring: _ring,
        hover: _hover,
        palette: palette,
        pixels: MediaQuery.devicePixelRatioOf(context),
      ),
      child: NotificationListener<ScrollMetricsNotification>(
        onNotification: (_) {
          _laidIn(_size);
          return false;
        },
        child: NotificationListener<ScrollEndNotification>(
          onNotification: (_) {
            _page._rested();
            return false;
          },
          child: _types
              ? PageField(
                  typing: _page._typing!,
                  drawn: _page._typedRows,
                  places: _page.places,
                  scroll: _page.scroll,
                  focus: _page._typed,
                  changes: _page._showsChanges,
                  keys: _page.typedKeys,
                  waits: _page._waits,
                  ignores: () => _notes,
                  list: _rowsOf,
                  bodyOf: _typedRowOf,
                )
              : _heldBy(_rowsOf(_page.rows, _rowOf)),
        ),
      ),
    );
    // Where you type, what's selected is what you'd type over.
    return _types
        ? layered
        : PageWordsSelected<PageNoteClick>(
            selection: _selection,
            onWords: (_) => !_page._notesNow,
            quoted: () => _page._noteOn(_selection.blocks),
            onNote: _page._tell,
            child: layered,
          );
  }
}

/// Two fingers that part or meet on a page. One that moves alone is the page's
/// scroll's, or a hold's; the second to come down makes them a pinch at once,
/// unless the first scrolls already.
class _Pinches extends ScaleGestureRecognizer {
  _Pinches({super.supportedDevices});

  @override
  void handleEvent(PointerEvent event) {
    super.handleEvent(event);
    // A finger counts from here on, no sooner.
    if (event is PointerDownEvent && pointerCount == 2) {
      resolve(GestureDisposition.accepted);
    }
  }

  @override
  void resolve(GestureDisposition disposition) {
    if (disposition == GestureDisposition.accepted && pointerCount < 2) return;
    super.resolve(disposition);
  }
}

/// What [page]'s Find looks for, lit in the rows under it, which are built again for
/// none of it.
class _Found extends ConsumerWidget {
  const _Found(this.page, {required this.child});

  final DrawnSurface page;
  final Widget child;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final finder = pageFindProvider(page.reading);
    final finding = ref.watch(finder);
    final words = finding.open ? FindWords.of(finding.typed) : null;
    return FoundScope(
      words: words == null || words.isEmpty ? null : words,
      // A version on its way in, or out, has no line that you're on.
      onId: identical(ref.read(finder.notifier).page, page.rows)
          ? finding.line?.toString()
          : null,
      child: child,
    );
  }
}

/// A row of [page], what you have open marked in its words, and what Find looks
/// for lit in them.
class _DrawnRow extends HookWidget {
  const _DrawnRow({
    required this.page,
    required this.row,
    required this.look,
    required this.across,
    this.selection,
    this.onLink,
    this.under,
    this.isHeard = true,
  });

  final DrawnSurface page;
  final PageRowDrawn row;
  final PageLook look;
  final double across;
  final PageSelection? selection;
  final void Function(CodeSide side, String address)? onLink;
  final Widget? under;
  final bool isHeard;

  @override
  Widget build(BuildContext context) {
    // Found by where it stands, which it may do no longer once it's drawn.
    final at = useListenableSelector(page.moves, () => page._at[row.id]);
    final doors = useListenableSelector(
      page.moves,
      () => page._doorsOn(row.id),
    );
    return Stack(
      fit: StackFit.expand,
      clipBehavior: Clip.none,
      children: [
        FoundWords(
          item: '$at',
          whole: () => DrawnSurface._saysOf(row),
          child: PageBody(
            row: row,
            look: look,
            across: across,
            form: DrawnSurface._formOf(look, row),
            selection: selection,
            quotes: useListenableSelector(
              page.moves,
              () => page._markedOf(row.id),
            ),
            onLink: onLink,
            under: under,
            heard: useListenableSelector(
              page.moves,
              () => isHeard ? page._heardOf(row) : const PageHeard([]),
            ),
            isHeard: isHeard,
          ),
        ),
        // The way to the threads on it, for a screen reader alone: beside them
        // stand their cards, or the button that lists them.
        if (doors != null)
          Positioned(
            right: 0,
            top: 0,
            bottom: 0,
            width: _door,
            child: NoKeyStop(
              child: Column(
                children: [
                  for (final (:id, :called) in doors)
                    Expanded(
                      child: Semantics(
                        container: true,
                        button: true,
                        label: called,
                        onTap: () => page._tell(PageDoor(id)),
                        child: const SizedBox.expand(),
                      ),
                    ),
                ],
              ),
            ),
          ),
      ],
    );
  }

  /// How wide a door is, for a finger that looks for one.
  static const _door = 24.0;
}

/// An outline round an element of [_page], which goes from one to the next.
class _PageOutline extends ChangeNotifier {
  _PageOutline(this._page, TickerProvider vsync)
    : _glides = AnimationController(vsync: vsync, value: 1) {
    _glides.addListener(notifyListeners);
  }

  final DrawnSurface _page;
  final AnimationController _glides;

  /// What it stands round; none while it doesn't show.
  _On? get on => _on;
  _On? _on;

  /// Where it goes from, down the page.
  Rect? _from;

  /// Goes to [to], over [glide] from where it stands; with none, or from nowhere,
  /// at once.
  void stand(_On? to, {Duration glide = Duration.zero}) {
    if (to == null ? _on == null : to.isAs(_on)) return;
    final was = box;
    _on = to;
    if (to == null || was == null || glide == Duration.zero) {
      _from = null;
      _glides.value = 1;
      notifyListeners();
    } else {
      _from = was.translate(0, _page._y);
      _glides
        ..duration = glide
        ..forward(from: 0);
    }
  }

  /// What it's drawn round now, in the page's view; null for nothing.
  Rect? get box {
    final to = _page._boxOf(_on);
    final from = _from;
    return to == null || from == null
        ? to
        : Rect.lerp(
            from.translate(0, -_page._y),
            to,
            Motion.curve.transform(_glides.value),
          );
  }

  @override
  void dispose() {
    _glides.dispose();
    super.dispose();
  }
}

/// The ring on what you have open: one that comes and goes at once, gliding from
/// one thing to the next; or a moment's, which fades in, each from nothing, and
/// out ([PageLayer.ringMoment]).
class _PageRing extends _PageOutline {
  _PageRing(super.page, super.vsync)
    : _shows = AnimationController(vsync: vsync, value: 1) {
    _shows
      ..addListener(notifyListeners)
      ..addStatusListener((status) {
        if (status == AnimationStatus.dismissed) stand(null);
      });
  }

  final AnimationController _shows;

  /// How far it shows, from 0 to 1.
  double get shown => Motion.curve.transform(_shows.value);

  /// The moment it stands for; null for one that's no moment's.
  int? get moment => _moment;
  int? _moment;

  void rings(_On? ring, int? moment, Motion motion, {bool glides = true}) {
    // On words, they are marked in its place.
    final to = ring?.words == null ? ring : null;
    if (to == null) {
      if (on == null || _shows.status == AnimationStatus.reverse) return;
      if (_moment == null) return stand(null);
      _shows
        ..duration = motion.short
        ..reverse();
      return;
    }
    final anew =
        moment != null &&
        (moment != _moment ||
            on == null ||
            _shows.status == AnimationStatus.reverse);
    _moment = moment;
    if (!anew) {
      if (moment == null) _shows.value = 1;
      return stand(to, glide: glides ? motion.medium : Duration.zero);
    }
    // To nothing at once, with no fade to it: [stand] first, as reaching nothing
    // is what lets it go.
    _shows.duration = motion.short;
    stand(to);
    _shows.forward(from: 0);
  }

  @override
  void dispose() {
    _shows.dispose();
    super.dispose();
  }
}

/// What the app's layer draws over the page's rows: the outlines of what changed
/// since you last looked, the ring on what you have open, and the outline on what
/// a click would note.
class _LayerPainter extends CustomPainter {
  _LayerPainter({
    required this.page,
    required this.ring,
    required this.hover,
    required this.palette,
    required this.pixels,
  }) : _changes = page._changes,
       super(
         repaint: Listenable.merge([page.scroll, page._stands, ring, hover]),
       );

  final DrawnSurface page;
  final List<_On?> _changes;
  final _PageRing ring;
  final _PageOutline hover;
  final Palette palette;

  /// How many of the screen's pixels one of the page's takes.
  final double pixels;

  @override
  void paint(Canvas canvas, Size size) {
    canvas.clipRect(Offset.zero & size);
    void outline(
      Rect? box, {
      required (double, double) apart,
      required double corner,
      required double line,
      required Color color,
    }) {
      if (box == null) return;
      final (aside, over) = apart;
      // A line between two pixels smears.
      final out = Rect.fromLTRB(
        onWholePixels(box.left - aside, pixels),
        onWholePixels(box.top - over, pixels),
        onWholePixels(box.right + aside, pixels),
        onWholePixels(box.bottom + over, pixels),
      );
      if (!out.overlaps(Offset.zero & size)) return;
      canvas.drawRRect(
        RRect.fromRectAndRadius(out, Radius.circular(corner)).deflate(line / 2),
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = line
          ..color = color,
      );
    }

    for (final changed in page._changes) {
      outline(
        page._boxOf(changed),
        apart: (3, 3),
        corner: 5,
        line: 2,
        color: palette.accent,
      );
    }
    ring.moment == null
        ? outline(
            ring.box,
            apart: (6, 4),
            corner: 6,
            line: 1.5,
            color: palette.ink3,
          )
        : outline(
            ring.box,
            apart: (7, 7),
            corner: 11,
            line: 2,
            color: palette.accent.withValues(alpha: ring.shown),
          );
    outline(
      hover.box,
      apart: (2, 2),
      corner: 7,
      line: 1.5,
      color: palette.ink3.withValues(alpha: .5),
    );
  }

  @override
  bool shouldRepaint(_LayerPainter oldDelegate) =>
      !identical(oldDelegate._changes, _changes) ||
      oldDelegate.palette != palette ||
      oldDelegate.pixels != pixels;
}
