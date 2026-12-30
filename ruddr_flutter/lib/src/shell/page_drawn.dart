import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/foundation.dart';
import 'package:flutter/gestures.dart';
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_hooks/flutter_hooks.dart';
import 'package:hooks_riverpod/hooks_riverpod.dart';
import 'package:ruddr_client/find_words.dart';
import 'package:ruddr_client/markdown_file.dart' show MarkdownItem;

import '../model/page.dart' show elementNameOf;
import '../model/page_change.dart';
import '../model/page_elements.dart';
import '../model/page_heard.dart';
import '../model/page_text.dart' show TypedRow;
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

  /// What a note is on among them; and which of them each part of the page is, but
  /// for the blank lines you made, which are none of its own.
  PageElements? get _elements => _elementsNow ??= _reads();
  PageElements? _elementsNow;
  var _partsAt = const <int>[];

  PageElements? _reads() {
    if (_typing != null) {
      // A link's definition is no part of the page as you read it, so none that a
      // note names by its place there; one on lines has it where you type.
      final parts = [
        for (final (at, row) in _typedOf.indexed)
          if (!row.isMade && (_onLines || !row.part.block.defines))
            (at: at, row: row),
      ];
      _partsAt = [for (final (:at, row: _) in parts) at];
      return PageElements.typed([
        for (final (at: _, :row) in parts) row,
      ], _typing!.page);
    }
    _partsAt = [for (var at = 0; at < _rows.length; at++) at];
    return _hasShown ? PageElements([for (final row in _rows) row.part]) : null;
  }

  var _hasShown = false;

  /// The row that the part at [place] of the page is.
  PageRowRead? _rowOf(int place) => switch (_partsAt.elementAtOrNull(place)) {
    final at? => _rows.elementAtOrNull(at),
    null => null,
  };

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
    final place = _partOf(at);
    return pageHeardOf(
      part,
      item: place == null || _partsAt[place] != at
          ? null
          : _elements?.itemFrom(place),
    );
  }

  /// The part of the page that the row at [at] is; for a blank line you made, the
  /// one over it, or the first.
  int? _partOf(int at) {
    _elements;
    if (_partsAt.isEmpty) return null;
    var place = _partsAt.length - 1;
    while (place > 0 && _partsAt[place] > at) {
      place--;
    }
    return place;
  }

  /// What each of them says, for Find ([PageFind.rows]).
  List<String> get says => _saysNow ??= [
    for (final PageRowRead(:part) in _rows)
      [
        ?part.block.alert?.label,
        for (final words in part.block.words) words.text,
      ].join(' '),
  ];
  List<String>? _saysNow;

  /// Has what's read of its rows read again, as they're others now.
  void _reread() {
    _placesOf = null;
    _elementsNow = null;
    _saysNow = null;
  }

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
      _retyped();
    }
    if (!comes && on == _types && waits == _waits) return;
    final turns = on != _types;
    _types = on;
    _waits = waits;
    if (_typing case final typing? when turns) {
      // A page you read has none of a picture's lines.
      if (!on) typing.shut();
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
    _reread();
    _anchor = _anchorOf();
    if (_isMarked) _onLayer();
  }

  /// What you typed changed the page, or moved the caret alone.
  void _retyped() {
    final typing = _typing!;
    if (identical(typing.rows, _typedAs)) return;
    _typedAs = typing.rows;
    _takesTyped();
    if (!_types || _changes.isNotEmpty) return _redraw();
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
    _reread();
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
  /// that's gone; what changed; and what the ring is on.
  var _notes = const <String, PageNoted?>{};
  var _questions = const <String, PageElement?>{};

  /// The notes and the questions a screen reader opens from the page, by the part
  /// of it that each stands on, or begins on.
  var _doors = const <int, List<_Door>>{};

  /// Those of the row that [id] names; none for most.
  List<_Door>? _doorsOn(Object id) {
    if (_doors.isEmpty) return null;
    final at = _at[id];
    if (at == null) return null;
    final place = _partsAt.indexOf(at);
    return place < 0 ? null : _doors[place];
  }

  void _findDoors(PageLayer layer) {
    final was = _doors;
    final doors = <int, List<_Door>>{};
    void add(String id, String? called, PageElement? on, [int past = 0]) {
      if (called == null || on == null || on.from == on.to) return;
      (doors[on.from + past] ??= []).add((id: id, called: called));
    }

    for (final LayerNote(:id, :called) in layer.notes) {
      final noted = _notes[id];
      final past = noted?.words?.indexWhere(
        (texts) => texts.any((each) => each.isNotEmpty),
      );
      add(id, called, noted?.element, math.max(0, past ?? 0));
    }
    for (final LayerQuestion(:id, :called) in layer.questions) {
      add(id, called, _questions[id]);
    }
    // The same ones for as long as they are, so that nothing of theirs is built
    // again as you type.
    _doors = {
      for (final MapEntry(key: place, value: own) in doors.entries)
        place: listEquals(was[place], own) ? was[place]! : own,
    };
  }

  var _changes = const <PageElement>[];
  PageNoted? _ring;

  /// Whether its notes are on the lines of the blocks they're on, as Files' are.
  var _onLines = false;

  @override
  Future<LayerFound> layer(PageLayer layer) async {
    _layer = layer;
    if (_elements == null) return const LayerFound();
    _onLayer();
    _said = null;
    _redraw();
    _tellPlaces();
    return LayerFound(
      notes: {
        for (final MapEntry(key: id, value: noted) in _notes.entries)
          id: noted?.element.from,
      },
      questions: {
        for (final MapEntry(key: id, value: on) in _questions.entries)
          id: on?.from,
      },
      questionsOn: {
        for (final MapEntry(key: id, value: on) in _questions.entries)
          if (on != null) id: elementNameOf(on.text, on.tag),
      },
      changes: _changes.length,
    );
  }

  /// Finds what the layer's on in the page as it is now.
  void _onLayer() {
    final layer = _layer;
    final elements = _elements;
    if (elements == null) return;
    PageNoted? on(
      String path,
      String text,
      QuotedWords? words,
      BlockLines? lines,
    ) => lines == null
        ? elements.noted(path, text, words: words)
        : _whole(elements.byLines(lines));
    _notes = {
      for (final LayerNote(:id, :path, :text, :words, :lines) in layer.notes)
        id: on(path, text, words, lines),
    };
    _questions = {
      for (final LayerQuestion(:id, :on) in layer.questions)
        id: on == null ? null : elements.select(on),
    };
    _findDoors(layer);
    _changes = [for (final path in layer.changes) ?elements.at(path)];
    _ring = switch (layer.ring) {
      (:final path, :final text) => switch (layer.ringLines) {
        final lines? => _whole(elements.landingOn(lines)),
        null => on(path, text, layer.ringWords, null),
      },
      null => null,
    };
  }

  static PageNoted? _whole(PageElement? element) =>
      element == null ? null : (element: element, words: null);

  /// The words of the row [id] names that what you have open is on, a list for
  /// each of its texts; none for a row it isn't on, or one it's on whole.
  List<List<Stretch>>? _markedOf(Object id) {
    final (at, ring) = (_at[id], _ring);
    if (at == null || ring?.words == null) return null;
    final (:element, :words!) = ring!;
    final place = _partsAt.indexOf(at, element.from);
    return place >= element.from && place < element.to
        ? words[place - element.from]
        : null;
  }

  @override
  Future<void> onLines(bool on) async {
    if (on == _onLines) return;
    _onLines = on;
    _elementsNow = null;
  }

  // ---- Where what's on it stands, from its view's top left.

  /// Where [element] is drawn: its words, or the ground they stand on; null with
  /// nothing laid out.
  Rect? _boxOf(PageElement element) {
    Rect? box;
    for (var place = element.from; place < element.to; place++) {
      final its = _rowBox(
        place,
        named: element.tag == 'blockquote' && place == element.from,
      );
      if (its != null) box = box?.expandToInclude(its) ?? its;
    }
    // What stands round all of it, and not each of its rows.
    return switch (element.tag) {
      'pre' when _diagramAt(element.from) == null => box?.inflateBy(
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

  /// The Mermaid block drawn as one thing whose line the row at [place] is; null
  /// for any other row ([PageLook.drawsDiagram]).
  PageElement? _diagramAt(int place) => switch ((_rowOf(place), places.look)) {
    (final row?, final look?) when look.drawsDiagram(row) => _elements?.codeOn(
      place,
    ),
    _ => null,
  };

  /// Where what the row at [place] draws stands, with an alert's name over its
  /// words where [named].
  Rect? _rowBox(int place, {bool named = false}) {
    // The first of a Mermaid block's lines draws all of it.
    final row = _rowOf(_diagramAt(place)?.from ?? place);
    final stands = row == null ? null : places.placeOf(row.id);
    final look = places.look;
    if (row == null || stands == null || look == null) return null;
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

  /// Where the words [noted] are on stand in their rows, worked out once for how
  /// their page is set: it's asked at each step of a scroll.
  final _wordsIn = Expando<_WordsLaid>('where the words of a note stand');

  Rect? _rectOf(PageNoted? noted) {
    if (noted == null) return null;
    final (:element, :words) = noted;
    final look = places.look;
    if (words == null || look == null) return _boxOf(element);
    // Words of a Mermaid block that's drawn stand nowhere of their own.
    if (_diagramAt(element.from) case final drawn?
        when element.to <= drawn.to) {
      return _boxOf(drawn);
    }
    var laid = _wordsIn[words];
    if (laid == null ||
        !identical(laid.look, look) ||
        laid.across != places.across) {
      laid = _wordsIn[words] = (
        look: look,
        across: places.across,
        rows: [
          for (final (at, texts) in words.indexed)
            if (_boxIn(element.from + at, texts) case final box?)
              (place: element.from + at, box: box),
        ],
      );
    }
    Rect? box;
    for (final (:place, box: its) in laid.rows) {
      final row = _rowOf(place);
      final stands = row == null ? null : places.placeOf(row.id);
      if (stands == null) continue;
      final here = its.shift(stands.topLeft);
      box = box?.expandToInclude(here) ?? here;
    }
    return box;
  }

  /// Where [texts], stretches of each of the texts of the part at [place], stand in
  /// its row.
  Rect? _boxIn(int place, List<List<Stretch>> texts) => switch (_rowOf(place)) {
    final row? => _boxInRow(row, texts),
    null => null,
  };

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
          id: on == null ? null : shown(_boxOf(on)),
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
  ({String path, String text, QuotedWords? words})? _anchorOn;
  PageNoted? _anchor;
  PageNoted? _anchorOf() => switch (_anchorOn) {
    (:final path, :final text, :final words) => _elements?.noted(
      path,
      text,
      words: words,
    ),
    null => null,
  };
  ({Rect? rect})? _anchorSaid;

  @override
  Future<void> anchor(String? path, {String? text, QuotedWords? words}) async {
    _anchorOn = path == null
        ? null
        : (path: path, text: text ?? '', words: words);
    _anchor = _anchorOf();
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
      _y + (_boxOf(element)?.top ?? 0) - under;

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
    for (final (at, row) in _rows.indexed) {
      final stands = places.placeOf(row.id);
      if (stands == null) continue;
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
        ? _whole(elements.landingOn(lines))
        : path != null && path.isNotEmpty
        ? elements.noted(path, text ?? '', words: words)
        : null;
    if (to == null) {
      final heading = elements.heading(address ?? '');
      if (heading == null) return false;
      _glideTo(_offsetOf(heading, under: PageRows.over));
      return true;
    }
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
    if (_changes.firstOrNull case final first?) {
      await go(null, path: first.path, text: first.text);
    }
  }

  @override
  Future<({BlockLines lines, double at})?> blockRead() async {
    final elements = _elements;
    final view = _view;
    if (elements == null || view == null || _y <= 0) return null;
    for (var place = 0; place < _partsAt.length; place++) {
      final box = _rowBox(place);
      if (box == null || box.bottom <= 0) continue;
      if (box.top >= view.height) return null;
      final on = elements.namedOn(place);
      if (on.lines case final lines?) {
        return (lines: lines, at: (_boxOf(on) ?? box).top);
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
        : _diagramAt(place) ?? elements.of(place);
  }

  /// Tells of a note on what stands at [at].
  void _noteAt(Offset at) {
    final on = _elementAt(at);
    if (on == null) return;
    _tell(
      _clickOn(
        on,
        rect: _boxOf(on),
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
    final rect = _rectOf((
      element: element,
      words: elements.stretchesIn(element.from, element.to, words),
    ));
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
    for (final MapEntry(key: id, value: noted) in _notes.entries)
      if (noted != null && _elements!.takesIn(element, words, noted)) id,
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

/// Where the words of a note stand in their rows, as [look] sets them [across]
/// wide.
typedef _WordsLaid = ({
  PageLook look,
  double across,
  List<({int place, Rect box})> rows,
});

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
  PageElement? _under;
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

  /// What you typed where the field draws it: what it holds moved, and what finds
  /// its words looks again.
  void _retyped() {
    if (!mounted) return;
    if (ref.read(pageFindProvider(_reading)).open) setState(() {});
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
    final under = at == null || !_page._notesNow ? null : _page._elementAt(at);
    if (identical(under, _under)) return;
    _under = under;
    _rest?.cancel();
    if (under == null) return _hover.stand(null);
    if (identical(under, _hover.on)) return;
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
    final finding = ref.watch(pageFindProvider(_reading));
    // A version on its way in, or out, has no line that you're on.
    final finds = identical(
      ref.read(pageFindProvider(_reading).notifier).rows,
      _page.says,
    );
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
              child: FoundScope(
                words: finding.open && finding.typed.trim().isNotEmpty
                    ? FindWords.of(finding.typed)
                    : null,
                onId: finds ? finding.line?.toString() : null,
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
          whole: at == null ? null : page.says.elementAtOrNull(at),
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
  PageElement? get on => _on;
  PageElement? _on;

  /// Where it goes from, down the page.
  Rect? _from;

  /// Goes to [to], over [glide] from where it stands; with none, or from nowhere,
  /// at once.
  void stand(PageElement? to, {Duration glide = Duration.zero}) {
    if (identical(to, _on)) return;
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
    final to = switch (_on) {
      final on? => _page._boxOf(on),
      null => null,
    };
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

  void rings(
    PageNoted? ring,
    int? moment,
    Motion motion, {
    bool glides = true,
  }) {
    // On words, they are marked in its place.
    final to = ring?.words == null ? ring?.element : null;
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
  }) : changes = page._changes,
       super(
         repaint: Listenable.merge([page.scroll, page._stands, ring, hover]),
       );

  final DrawnSurface page;
  final List<PageElement> changes;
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

    for (final changed in changes) {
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
      !identical(oldDelegate.changes, changes) ||
      oldDelegate.palette != palette ||
      oldDelegate.pixels != pixels;
}
