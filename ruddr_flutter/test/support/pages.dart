import 'dart:async';
import 'dart:convert' show utf8;
import 'dart:io' show File, HttpOverrides;
import 'dart:typed_data';

import 'package:clock/clock.dart' show Clock;
import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/misc.dart' show Override;
import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_flutter/src/app.dart';
import 'package:ruddr_flutter/src/backend/fake_backend.dart';
import 'package:ruddr_flutter/src/model/chat.dart';
import 'package:ruddr_flutter/src/model/decision.dart';
import 'package:ruddr_flutter/src/model/page.dart';
import 'package:ruddr_flutter/src/model/page_changes.dart';
import 'package:ruddr_flutter/src/model/project.dart' show ProjectId;
import 'package:ruddr_flutter/src/model/quoted_words.dart';
import 'package:ruddr_flutter/src/model/thread.dart';
import 'package:ruddr_flutter/src/shell/chat_doors.dart';
import 'package:ruddr_flutter/src/shell/chat_pages.dart';
import 'package:ruddr_flutter/src/shell/decisions_state.dart';
import 'package:ruddr_flutter/src/shell/live_pages.dart';
import 'package:ruddr_flutter/src/shell/page_pane.dart';
import 'package:ruddr_flutter/src/shell/page_web.dart';
import 'package:ruddr_flutter/src/shell/search_engine.dart';
import 'package:ruddr_flutter/src/shell/side_panel.dart';
import 'package:ruddr_flutter/src/shell/trail.dart' show PlaceKind;
import 'package:ruddr_flutter/src/shell/web_page_pane.dart';
import 'package:ruddr_flutter/src/shell/window_frame.dart';
import 'package:ruddr_flutter/src/widgets/tip.dart';

import 'app.dart';
import 'captures.dart';
import 'motion.dart';
import 'descendant.dart';
import 'page_fixtures.dart';
import 'phone.dart';

// The page in the side panel, as its tests show it, on a stand-in for the
// WebView that tells what the window asked of it.

/// What stands for a page's WebView in the window's tests: it draws [still]
/// where the page goes, tells what a test has it tell, and keeps what the
/// window asked of it.
class FakePageSurface implements PageSurface {
  FakePageSurface({
    this.still,
    this.stillScale = 1,
    this.loadTakes = Duration.zero,
    this.paintsLate = false,
    bool paintWaits = false,
    this.fails,
    this.titled,
  }) : _painting = paintWaits ? Completer<void>() : null;

  final Uint8List? still;

  /// How many of [still]'s pixels make a point, as a page drawn at the
  /// screen's pixel ratio has.
  final double stillScale;

  /// The title the page at each address tells once it loads, as its script
  /// tells its document's `<title>` (L259, L286); null for a page with none.
  final String? Function(Uri url)? titled;

  /// Why a load of each address fails, as its view tells its main frame's
  /// failure (L256); null for one that loads.
  final LoadFailed? Function(Uri url)? fails;

  /// Whether, woken, it draws nothing until [paint], as WebView2 paints a
  /// kept view a few frames after it shows again (L195).
  final bool paintsLate;

  /// Whether it draws nothing, woken, until it paints, and its paint: the
  /// first, made with `paintWaits`, waited for by [drawn] until [paint],
  /// as a new view paints a while after it loads.
  final _blank = ValueNotifier(false);
  Completer<void>? _painting;

  /// Whether its view draws the page: not, woken while it [paintsLate],
  /// until it paints.
  bool get draws => !_blank.value;

  /// Paints what it draws, woken while it [paintsLate], or as it was made
  /// waiting to paint.
  void paint() {
    _blank.value = false;
    _painting?.complete();
    _painting = null;
  }

  /// How many times the window built its view anew, as WebView2 makes its
  /// platform view again each time: once while it stays.
  var mounts = 0;

  /// How long a load takes before the page is ready, as a real page's does.
  final Duration loadTakes;

  /// Where each note's element is in the page's window, by its number, and
  /// each question's, by its decision's id, as the page tells it once the
  /// layer is put: one it hasn't doesn't show at the page's state.
  final notePlaces = <String, Rect>{};

  /// Where an element is, by its path, for a note on it told no place of its
  /// own by [notePlaces], as one you've begun there (A704).
  final elementPlaces = <String, Rect>{};
  final questionPlaces = <String, Rect>{};

  /// What each question's element is called, by its decision's id, as its
  /// selector finds it: one it hasn't, no element, nothing.
  final questionsOn = <String, String>{};
  final _events = StreamController<PageEvent>.broadcast();

  /// The names of the page's states, by their addresses, as its tabs say.
  final stateNames = <String, String>{};

  /// The notes whose elements the page hasn't, by their numbers.
  final goneNotes = <String>{};

  /// Where the block that holds each note on a file's lines is in the
  /// page's window, by those lines, as the page finds it (A301); a note on
  /// lines it hasn't, none.
  final linePlaces = <BlockLines, Rect>{};

  /// How far down the page is.
  double y = 0;

  /// How far down its view draws the page: at its top as it loads, as far
  /// as the window takes it, and as far as it scrolls.
  double drawnAt = 0;

  /// Whether it is suspended, and how many times it woke.
  var paused = false;
  var resumes = 0;

  /// How tall the page is, scrolled whole, in its own pixels; none for one
  /// that tells no height.
  double height = 0;

  final loads = <Uri>[];

  /// The first state of each drawing of a page made from the kit, by its
  /// section, as `{'code': 'a'}`; none for any other page (A734).
  final firstStates = <String, String>{};

  /// The drawing each element is in, by its path, the drawing's section; one
  /// it hasn't is in none.
  final drawingOf = <String, String>{};

  /// The state each drawing went to since the page loaded, and where the page
  /// is.
  final _drawings = <String, String>{};
  String _at = '';

  /// The address of the state the element at [path] stands in, as the page's
  /// script tells it: its own drawing's, none in no drawing of such a page,
  /// and on any other page, where the page is.
  String stateOf(String path) {
    if (firstStates.isEmpty) return _at;
    final drawing = drawingOf[path];
    return drawing == null
        ? ''
        : '#$drawing-${_drawings[drawing] ?? firstStates[drawing]}';
  }

  /// Goes to [address] as the kit's pages do: the drawing it names draws that
  /// state, each other stays as it is, and an empty one changes nothing.
  void _goesTo(String address) {
    _at = address;
    for (final drawing in firstStates.keys) {
      if (address.startsWith('#$drawing-')) {
        _drawings[drawing] = address.substring(drawing.length + 2);
      }
    }
  }

  /// Has the page's tab [name] be picked: it writes the [address] of the state
  /// it draws then itself, as the kit's pages do, and its script tells that,
  /// and where its notes stand.
  void picks(String address, {required String name}) {
    tell(PageAt(address: address, name: name));
    tellPlaces();
  }

  final notings = <bool>[];

  /// Whether its notes were on lines, each time the window said (A301).
  final onLinesSaid = <bool>[];
  final ctrls = <bool>[];
  final themes = <Map<String, String>>[];
  final layers = <PageLayer>[];
  final wentTo =
      <({String? address, String? path, String? text, double covered})>[];

  /// The lines of a file each go of [wentTo] was to, in turn: null for one
  /// to an element (A301).
  final wentToLines = <BlockLines?>[];

  /// The words in its element each go of [wentTo] was to, in turn: null
  /// for the whole element (docs.md, *A note on words*).
  final wentToWords = <QuotedWords?>[];
  final anchors = <String?>[];

  /// The words in its element each of [anchors] follows, in turn: null for
  /// the whole element, or for none.
  final anchoredWords = <QuotedWords?>[];
  final scrolledTo = <double>[];
  final scrolledDown = <({double by, bool glides})>[];

  /// How far down it flies on after a flick, while it does; null once it's
  /// told to stand (A694).
  double? flying;

  /// Each wheel's turn its view was handed from beside it (L371).
  final wheels = <({Offset scrollDelta, Offset at, double ratio})>[];
  final ownBars = <bool>[];

  /// Whether the window had its view take Ctrl+Enter from the page, or
  /// leave it to the page, each time it said, in turn (L355).
  final sendKeys = <bool>[];
  var firstChanges = 0;
  var disposed = false;

  /// Has the page tell [event], as its script does.
  void tell(PageEvent event) {
    if (event case PageAt(:final address)) _goesTo(address);
    // A click tells where any other page is.
    if (event case PageNoteClick(:final address) when firstStates.isEmpty) {
      _goesTo(address);
    }
    if (!_events.isClosed) _events.add(event);
  }

  /// Has its page ask to open [link], as a click, a middle click or a
  /// Shift+click on a link of its, or a window it asks for, do (A727).
  void asks(SiteLink link) => tell(PageLink(link));

  /// Has a link in its page take its view to another file its version keeps,
  /// in the page's place, which loads there and tells it's ready (A727).
  void goesToFileBeside() {
    tell(const PageAside());
    tell(const PageReady(address: '', aside: true));
  }

  /// Has a link in its page take its view to another file its version keeps,
  /// at [url], whose load fails before it tells anything of itself (A727).
  void failsToFileBeside(Uri url) {
    tell(const PageAside());
    tell(PageFailed(LoadFailed(url)));
  }

  @override
  String get title => _title;
  var _title = '';

  /// Has the page tell its own [title], as its script tells its document's
  /// `<title>` once it loads (L286).
  void tellsTitle(String title) {
    _title = title;
    tell(PageTitled(title));
  }

  final _gone = StreamController<void>.broadcast();

  /// Has its view's renderer go, as Android ends it (A93).
  void rendererGoes() {
    if (!_gone.isClosed) _gone.add(null);
  }

  @override
  Stream<void> get gone => _gone.stream;

  /// Each size the page was laid out at, in turn.
  final sizes = <Size>[];

  /// Where each press on the page landed, in its own pixels, as its window
  /// reads the pointer.
  final presses = <Offset>[];

  /// As a page's window does, a new size has it tell where its elements
  /// are.
  @override
  Widget build(BuildContext context) => _FakeView(
    surface: this,
    child: Listener(
      onPointerDown: (event) => presses.add(event.localPosition),
      child: _drawn(),
    ),
  );

  Widget _drawn() => LayoutBuilder(
    builder: (context, room) {
      final resized = sizes.lastOrNull != room.biggest;
      sizes.add(room.biggest);
      if (resized && !holdsPlaces) scheduleMicrotask(tellPlaces);
      // Woken while it paints late, nothing until it paints (L195).
      return ValueListenableBuilder(
        valueListenable: _blank,
        builder: (context, blank, _) => switch (still) {
          final still? when !blank => Image.memory(
            still,
            scale: stillScale,
            fit: BoxFit.none,
            alignment: Alignment.topCenter,
            semanticLabel: 'The page',
          ),
          _ => const SizedBox.expand(),
        },
      );
    },
  );

  @override
  Stream<PageEvent> get events => _events.stream;

  @override
  Future<void> load(Uri url, {Uri? beside}) async {
    loads.add(url);
    drawnAt = 0;
    // The page loaded anew follows nothing till it's asked.
    if (anchors.lastOrNull != null) anchors.add(null);
    if (loadTakes > Duration.zero) await Future<void>.delayed(loadTakes);
    if (fails?.call(url) case final failed?) {
      tell(PageFailed(failed));
      throw failed;
    }
    final address = url.hasFragment ? '#${url.fragment}' : '';
    _drawings.clear();
    _goesTo(address);
    tell(
      PageReady(
        address: address,
        name: stateNames[address],
        aside: beside != null,
      ),
    );
    if (titled?.call(url) case final title?) tellsTitle(title);
  }

  @override
  set markdown(bool value) {}

  @override
  Future<void> noting(bool on) async => notings.add(on);

  @override
  Future<void> onLines(bool on) async => onLinesSaid.add(on);

  @override
  Future<void> ctrl(bool held) async => ctrls.add(held);

  @override
  Future<void> theme(Map<String, String> colors) async => themes.add(colors);

  /// Finds each note where the layer gives it, but those of [goneNotes],
  /// and each question with an element, after the notes, called as
  /// [questionsOn] has it; then tells where each shows.
  @override
  Future<LayerFound> layer(PageLayer layer) async {
    layers.add(layer);
    if (!holdsPlaces) tellPlaces();
    return LayerFound(
      notes: {
        for (final (index, note) in layer.notes.indexed)
          note.id: goneNotes.contains(note.id) ? null : index,
      },
      questions: {
        for (final (index, question) in layer.questions.indexed)
          question.id: question.on == null ? null : 100 + index,
      },
      questionsOn: {
        for (final question in layer.questions)
          if (question.on != null && questionsOn[question.id] != null)
            question.id: questionsOn[question.id]!,
      },
      changes: layer.changes.length,
    );
  }

  /// Whether it's still to answer a layer with where its elements are, until a
  /// test has it tell them ([tellPlaces]).
  bool holdsPlaces = false;

  /// How far down it last told the app it is.
  double? _depthTold;

  /// Has the page, at rest, tell where each of the last layer's notes and
  /// questions is, in a window as big as it was last laid out, and how far down
  /// it is; or how far down alone, once it's news, while nothing in the app
  /// follows them ([PageLayer.follows]), as its script does.
  void tellPlaces() {
    if (layers.isEmpty) return;
    final layer = layers.last;
    final depthTold = _depthTold;
    _depthTold = y;
    if (!layer.follows) {
      if (y != depthTold) tell(PageDepth(y));
      return;
    }
    tell(
      PagePlaces(
        notes: {
          for (final note in layer.notes)
            note.id: switch (note.lines) {
              final lines? => linePlaces[lines],
              null => notePlaces[note.id] ?? elementPlaces[note.path],
            },
        },
        states: {
          for (final note in layer.notes)
            if (!goneNotes.contains(note.id)) note.id: stateOf(note.path),
          for (final question in layer.questions)
            if (question.on case final on?) question.id: stateOf(on),
        },
        questions: {
          for (final question in layer.questions)
            question.id: questionPlaces[question.id],
        },
        viewport: sizes.isEmpty ? Size.zero : sizes.last,
        y: y,
        height: height,
      ),
    );
  }

  /// Where the element the window follows stands in the page's window, as
  /// a new note is written on it ([anchor]), which the page tells as it
  /// scrolls, as its script does; none tells nothing.
  Rect? anchoredAt;

  /// Scrolls the page [dy] down: each element moves up as far, and the
  /// page tells where each is now, while something in the app follows them, or,
  /// where it [rests] after, how far down it is; and where the element the
  /// window follows is ([anchoredAt]) while it follows one.
  void scrollBy(double dy, {bool rests = true}) {
    y += dy;
    drawnAt += dy;
    for (final places in [notePlaces, elementPlaces, questionPlaces]) {
      places.updateAll((_, rect) => rect.translate(0, -dy));
    }
    linePlaces.updateAll((_, rect) => rect.translate(0, -dy));
    if (rests || (layers.lastOrNull?.follows ?? false)) tellPlaces();
    if ((anchors.lastOrNull, anchoredAt) case (_?, final at?)) {
      final now = anchoredAt = at.translate(0, -dy);
      tell(
        PageRect(rect: now, viewport: sizes.isEmpty ? Size.zero : sizes.last),
      );
    }
  }

  @override
  Future<bool> go(
    String? address, {
    String? path,
    String? text,
    QuotedWords? words,
    BlockLines? lines,
    double covered = 0,
  }) async {
    wentTo.add((address: address, path: path, text: text, covered: covered));
    wentToWords.add(words);
    wentToLines.add(lines);
    if (address != null) tell(PageAt(address: address));
    return true;
  }

  @override
  Future<void> firstChange() async => firstChanges++;

  @override
  Future<void> anchor(String? path, {String? text, QuotedWords? words}) async {
    anchors.add(path);
    anchoredWords.add(words);
  }

  @override
  Future<Map<String, String?>> names(List<String> addresses) async => {
    for (final address in addresses) address: stateNames[address],
  };

  @override
  Future<double> scrollY() async => y;

  @override
  Future<void> scrollTo(double y) async {
    scrolledTo.add(y);
    drawnAt = y;
  }

  /// The first block of [linePlaces] in sight, once it's scrolled down.
  @override
  Future<({BlockLines lines, double at})?> blockRead() async {
    if (y <= 0) return null;
    final inSight = [
      for (final MapEntry(:key, :value) in linePlaces.entries)
        if (value.bottom > 0) (lines: key, at: value.top),
    ]..sort((a, b) => a.at.compareTo(b.at));
    return inSight.firstOrNull;
  }

  /// Each block it was stood by, and how far down its window.
  final stoodBy = <({BlockLines lines, double at})>[];

  @override
  Future<double> standBlock(BlockLines lines, {required double at}) async {
    stoodBy.add((lines: lines, at: at));
    if (linePlaces[lines] case final place?) scrollBy(place.top - at);
    return drawnAt = y;
  }

  @override
  Future<void> drawn({
    Duration within = const Duration(milliseconds: 250),
  }) async {
    final painting = _painting;
    if (painting == null) return;
    waitsToPaint = true;
    await painting.future.timeout(within, onTimeout: () {});
    waitsToPaint = false;
  }

  /// Whether the window waits for its view to paint ([drawn]).
  var waitsToPaint = false;

  /// The schemes it was told to draw its page in, in turn.
  final schemes = <Brightness>[];

  @override
  Future<void> scheme(Brightness brightness) async => schemes.add(brightness);

  @override
  void pause() => paused = true;

  @override
  void resume() {
    if (!paused) return;
    paused = false;
    resumes++;
    if (paintsLate) {
      _blank.value = true;
      _painting ??= Completer<void>();
    }
  }

  @override
  Future<void> scrollDown(double by, {required bool glides}) async =>
      scrolledDown.add((by: by, glides: glides));

  @override
  Future<void> flyOn(double by, {required double speed}) async => flying = by;

  @override
  Future<void> land() async => flying = null;

  @override
  Future<void> wheel(
    Offset scrollDelta, {
    required Offset at,
    required double ratio,
  }) async => wheels.add((scrollDelta: scrollDelta, at: at, ratio: ratio));

  @override
  Future<void> ownBar(bool shows) async => ownBars.add(shows);

  @override
  Future<void> sendKey(bool takes) async => sendKeys.add(takes);

  /// Whether Edit is on, and Ctrl+S Save's, each time the window said, in
  /// turn (A268).
  final edits = <({bool on, bool saves})>[];

  /// The block open, as the window opened it, and each it opened and styled,
  /// in turn; none while none is.
  ({int first, int last, String text, List<BlockMarks> marks})? open;
  final opened = <({int first, int last, String text})>[];
  final styled = <({String text, List<BlockMarks> marks})>[];

  /// Each block drawn again, by its id, and each whole drawing, in turn.
  final drawnBlocks = <({int id, String? html, int first})>[];
  final drawnWhole = <({String html, List<({int first, int last})> changed})>[];

  /// The blocks of the page, by their first lines, as [startsAt] finds them.
  final blocks = <int, ({int first, int last})>{};
  var _closed = 0;

  @override
  Future<void> edit({required bool on, required bool saves}) async =>
      edits.add((on: on, saves: saves));

  @override
  Future<bool> openBlock(
    int first,
    int last, {
    required String text,
    required List<BlockMarks> marks,
  }) async {
    open = (first: first, last: last, text: text, marks: marks);
    opened.add((first: first, last: last, text: text));
    return true;
  }

  @override
  Future<void> styleBlock(String text, List<BlockMarks> marks) async {
    styled.add((text: text, marks: marks));
    if (open case final open? when open.text == text) {
      this.open = (
        first: open.first,
        last: open.last,
        text: text,
        marks: marks,
      );
    }
  }

  /// What the close of its block open waits for before it answers, as the
  /// page's script answers a call a while after it's made; null for none.
  Future<void>? closeAnswers;

  @override
  Future<PageBlockClosed?> closeBlock() async {
    final closed = _shut(tell: false);
    if (closeAnswers case final answers?) await answers;
    return closed;
  }

  /// Has you Ctrl-click to note the block at lines [first] to [last], or
  /// press the Note chip on words that run across those lines, as the
  /// page's script tells it with notes on lines (A301): the note on them,
  /// [at] in the page's window.
  void noteOnLines(int first, int last, {required Rect at}) => tell(
    PageNoteClick(
      path: 'main > p',
      tag: 'p',
      text: '',
      rect: at,
      viewport: sizes.isEmpty ? Size.zero : sizes.last,
      address: '',
      lines: (first: first, last: last),
    ),
  );

  /// Has you click the block at lines [first] to [last], a list's [item]
  /// or not, as the page's script tells it with Edit on.
  void clickBlock(int first, int last, {bool item = false}) {
    _items[(first, last)] = item;
    tell(PageBlockClick(first: first, last: last, item: item));
  }

  /// Whether each block clicked is a list's item, by its lines.
  final _items = <(int, int), bool>{};

  /// Has you type in the block open, its words made [text], as the page's
  /// script tells it.
  void typeInBlock(String text) {
    final open = this.open!;
    this.open = (
      first: open.first,
      last: open.last,
      text: text,
      marks: open.marks,
    );
    tell(PageBlockTyped(text));
  }

  /// Has you press Esc in the block open, as the page's script tells it.
  void escapeBlock() => _shut(tell: true);

  /// Has you press Ctrl+S in the page, as its script tells it, closing the
  /// block open first.
  void pressSave() {
    _shut(tell: true);
    tell(const PageSaveKey());
  }

  PageBlockClosed? _shut({required bool tell}) {
    final open = this.open;
    if (open == null) return null;
    this.open = null;
    final opened = this.opened.last;
    if (open.text == opened.text) return null;
    final closed = PageBlockClosed(
      id: ++_closed,
      first: open.first,
      last: open.last,
      text: open.text,
      item: _items[(open.first, open.last)] ?? false,
    );
    if (tell) this.tell(closed);
    return closed;
  }

  @override
  Future<void> drawBlock(int id, String? html, {required int first}) async =>
      drawnBlocks.add((id: id, html: html, first: first));

  @override
  Future<void> drawAll(
    String html, {
    List<({int first, int last})> changed = const [],
  }) async => drawnWhole.add((html: html, changed: changed));

  @override
  Future<({int first, int last})?> startsAt(int first) async => blocks[first];

  @override
  void dispose() {
    disposed = true;
    unawaited(_events.close());
    unawaited(_gone.close());
  }
}

/// A fake page's view as the window builds it, counting each time it's
/// built anew ([FakePageSurface.mounts]).
/// How much of each of [web]'s views the window draws, in the order the
/// window paints them, the last over the others, each by its version's
/// place among the views made, as `v2`: its opacity, 1 whole, as a view
/// fading out over the one that took its place draws less (L260).
List<(String, double)> viewsDrawn(WidgetTester tester, FakePageWeb web) => [
  for (final element in find.byType(_FakeView).evaluate())
    (
      'v${web.surfaces.indexOf((element.widget as _FakeView).surface) + 1}',
      drawnOpacityOf(
        tester,
        find.byElementPredicate((each) => identical(each, element)),
      ),
    ),
];

/// [surface]'s view, as the window builds it.
Finder viewOf(FakePageSurface surface) => find.byWidgetPredicate(
  (widget) => widget is _FakeView && identical(widget.surface, surface),
);

class _FakeView extends StatefulWidget {
  const _FakeView({required this.surface, required this.child});

  final FakePageSurface surface;
  final Widget child;

  @override
  State<_FakeView> createState() => _FakeViewState();
}

class _FakeViewState extends State<_FakeView> {
  @override
  void initState() {
    super.initState();
    widget.surface.mounts++;
  }

  @override
  Widget build(BuildContext context) => widget.child;
}

/// What stands for a web page's WebView in the window's tests (L52): it
/// draws [still] where the page goes, keeps a history as a browser does,
/// what it loads and where its own links take it ([go]), and tells where
/// it is, whether it can go back and forward, and its title; it keeps what
/// the window loaded, how often it reloaded, each size it laid the page
/// out at, whether it is suspended, and each time it woke ([resumes]); it
/// hands the app the head's keys pressed in it ([press]) and the links its
/// page asks to open elsewhere ([asks]); and it keeps the [window] a page
/// asked for, which it stands for.
class FakeSiteSurface implements SiteSurface {
  FakeSiteSurface({
    this.still,
    this.paintsLate = false,
    this.fails,
    this.window,
  });

  final Uint8List? still;

  /// The window a page asked for, which it was made to become; null for
  /// one of its own.
  final int? window;

  /// Why a load of each address fails to reach it, as its view tells its
  /// main frame's failure (L256); null for one that loads.
  final LoadFailed? Function(Uri url)? fails;

  final _failures = StreamController<LoadFailed?>.broadcast();

  @override
  Stream<LoadFailed?> get failures => _failures.stream;

  /// Whether, woken, it draws nothing until [paint], as WebView2 paints a
  /// kept view a few frames after it shows again (L195).
  final bool paintsLate;

  /// Whether it draws nothing, woken, until it paints, and its paint.
  final _blank = ValueNotifier(false);
  Completer<void>? _painting;

  /// Whether its view draws the page: not, woken while it [paintsLate],
  /// until it paints.
  bool get draws => !_blank.value;

  /// Paints what it draws, woken while it [paintsLate].
  void paint() {
    _blank.value = false;
    _painting?.complete();
    _painting = null;
  }

  @override
  Future<void> drawn({
    Duration within = const Duration(milliseconds: 250),
  }) async {
    await _painting?.future.timeout(within, onTimeout: () {});
  }

  final _events = StreamController<SiteAt>.broadcast();
  final _keys = StreamController<SiteKey>.broadcast();
  final _history = <(Uri, String)>[];
  var _at = -1;
  final loads = <Uri>[];
  final sizes = <Size>[];
  var reloads = 0;
  var disposed = false;
  var paused = false;
  var resumes = 0;

  /// Has the page go to [url], titled [title], as its own links take it.
  void go(Uri url, {String title = ''}) {
    _history
      ..removeRange(_at + 1, _history.length)
      ..add((url, title));
    _at = _history.length - 1;
    _tell();
  }

  /// Presses [key] in the page's own view.
  void press(SiteKey key) => _keys.add(key);

  final _links = StreamController<SiteLink>.broadcast();

  /// Has its page ask to open [link], as a middle click, Shift+click or a
  /// window it asks for do.
  void asks(SiteLink link) => _links.add(link);

  @override
  Stream<SiteLink> get links => _links.stream;

  final _gone = StreamController<void>.broadcast();

  /// Has its view's renderer go, as Android ends it (A93).
  void rendererGoes() {
    if (!_gone.isClosed) _gone.add(null);
  }

  @override
  Stream<void> get gone => _gone.stream;

  void _tell() {
    if (_events.isClosed || _at < 0) return;
    final (url, title) = _history[_at];
    _events.add(
      SiteAt(
        url: url,
        canBack: _at > 0,
        canForward: _at < _history.length - 1,
        title: title,
      ),
    );
  }

  @override
  Stream<SiteKey> get keys => _keys.stream;

  /// The schemes it was told to draw its page in, in turn.
  final schemes = <Brightness>[];

  @override
  Future<void> scheme(Brightness brightness) async => schemes.add(brightness);

  @override
  void pause() => paused = true;

  @override
  void resume() {
    if (!paused) return;
    paused = false;
    resumes++;
    if (paintsLate) {
      _blank.value = true;
      _painting ??= Completer<void>();
    }
  }

  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, room) {
      sizes.add(room.biggest);
      // Woken while it paints late, nothing until it paints (L195).
      return ValueListenableBuilder(
        valueListenable: _blank,
        builder: (context, blank, _) => switch (still) {
          final still? when !blank => Image.memory(
            still,
            fit: BoxFit.none,
            alignment: Alignment.topCenter,
          ),
          _ => const SizedBox.expand(),
        },
      );
    },
  );

  @override
  Stream<SiteAt> get events => _events.stream;

  @override
  Future<void> load(Uri url) async {
    loads.add(url);
    if (!_failures.isClosed) _failures.add(null);
    if (fails?.call(url) case final failed?) {
      scheduleMicrotask(() {
        if (!_failures.isClosed) _failures.add(failed);
      });
      return;
    }
    scheduleMicrotask(() => go(url, title: titles[url] ?? ''));
  }

  /// The title each address it loads tells.
  final titles = <Uri, String>{};

  @override
  Future<void> back() async {
    if (_at <= 0) return;
    _at--;
    scheduleMicrotask(_tell);
  }

  @override
  Future<void> forward() async {
    if (_at >= _history.length - 1) return;
    _at++;
    scheduleMicrotask(_tell);
  }

  @override
  Future<void> reload() async => reloads++;

  @override
  void dispose() {
    disposed = true;
    unawaited(_events.close());
    unawaited(_keys.close());
    unawaited(_links.close());
    unawaited(_gone.close());
    unawaited(_failures.close());
  }
}

/// The web side of pages in the window's tests: each version served at a
/// made-up address, each surface a [FakePageSurface] drawing the page's
/// still, each web page's a [FakeSiteSurface] drawing [siteStill], and
/// each version's file rendered as [rendered] has it.
class FakePageWeb implements PageWeb {
  FakePageWeb({Map<(PageId, int, String), List<RenderedElement>>? rendered})
    : rendered = rendered ?? PagesPage.rendered;

  /// Each file of each version of a page as rendered, by the page, the
  /// version and the file's path in it: one it hasn't fails its render.
  final Map<(PageId, int, String), List<RenderedElement>> rendered;

  /// The still each new surface draws.
  Uint8List? still = pageStill(1);

  /// How many of [still]'s pixels make a point.
  double stillScale = 1;

  /// How long each new surface takes over a load.
  Duration loadTakes = Duration.zero;

  /// Whether each new surface, woken, draws nothing until it paints, as
  /// WebView2 paints a kept view a few frames after it shows again (L195).
  bool paintsLate = false;

  /// Whether each new surface waits to paint until it's told
  /// ([FakePageSurface.paint]), as a new version's view paints a while
  /// after it loads beside the one shown.
  bool paintWaits = false;

  /// The surfaces whose views a reader sees in the window, as its
  /// semantics has them: not one under another's, loading beside it. Read
  /// with semantics on.
  List<FakePageSurface> get inSight => [
    for (final element in find.bySemanticsLabel('The page').evaluate())
      if (element.findAncestorWidgetOfExactType<_FakeView>() case final view?)
        view.surface,
  ];

  /// The names of the page's states, which each new surface's tabs say.
  final stateNames = <String, String>{
    '#d-card': 'From the card',
    '#d-tryit': 'Try it',
  };

  /// The first state of each drawing of each new surface's page, one made from
  /// the kit, by its section, and the drawing each element is in, by its path.
  final firstStates = <String, String>{};
  final drawingOf = <String, String>{};

  /// Has each new surface's page be one made from the kit, of two drawings, as
  /// design/review/round5.html's, whose first tabs are both called Today: The
  /// code, which the rule is in, at Reading a change too, and The path, at
  /// Folded too.
  void drawsTwo() {
    firstStates.addAll({'code': 'a', 'path': 'a'});
    drawingOf[PagesPage.rulePath] = 'code';
    stateNames.addAll({
      '#code-a': 'Today',
      '#code-b': 'Reading a change',
      '#path-a': 'Today',
      '#path-b': 'Folded',
    });
  }

  /// The notes whose elements each new surface's page hasn't.
  final goneNotes = <String>{};

  /// Where each note's and question's element is in each new surface's
  /// page window, as it tells once the layer is put, and what each
  /// question's element is called.
  final notePlaces = <String, Rect>{};

  /// Where an element is in each new surface's page window, by its path, for a
  /// note on it with no place of its own.
  final elementPlaces = <String, Rect>{};
  final questionPlaces = <String, Rect>{};
  final questionsOn = <String, String>{};

  /// Where the block that holds each note on a file's lines is in each new
  /// surface's page window, by those lines (A301).
  final linePlaces = <BlockLines, Rect>{};

  final surfaces = <FakePageSurface>[];
  final renders = <Uri>[];

  /// What each render waits for before it comes, as a page that takes long to
  /// load, while set.
  Future<void>? rendersWait;

  /// How the server fails each new surface's loads, as the app's server
  /// answers its view: with [status], and why, as the server said; none
  /// for loads that it serves (L256).
  ({int status, Object? why})? failing;

  /// Why the app's server failed each address it couldn't serve last, by
  /// its path.
  final _whys = <String, Object>{};

  @override
  Object? whyFailed(Uri url) => _whys[url.path];

  /// How a load of [url] fails, as [failing] says, keeping why.
  LoadFailed? _failingAt(Uri url) {
    final failing = this.failing;
    if (failing == null) {
      _whys.remove(url.path);
      return null;
    }
    if (failing.why case final why?) _whys[url.path] = why;
    return LoadFailed(url, status: failing.status);
  }

  /// Why each new web page's surface fails to reach each address; none for
  /// one it reaches (L256).
  LoadFailed? Function(Uri url)? siteFails;

  /// The surface the window made last.
  FakePageSurface get shown => surfaces.last;

  /// The title each version's page tells as a new surface loads it, by its
  /// number (L259); none for a version whose page has none.
  final titles = <int, String>{};

  /// The version [url] serves, as [urlOf] makes it; null for another.
  static int? _versionOf(Uri url) =>
      switch (RegExp(r'^/p\d+/v(\d+)/').firstMatch(url.path)) {
        final at? => int.parse(at[1]!),
        null => null,
      };

  /// The still each new web page's surface draws.
  Uint8List? siteStill;

  /// Whether each new web page's surface, woken, draws nothing until it
  /// paints, as WebView2 paints a view a few frames after it shows again
  /// (L195).
  bool sitePaintsLate = false;

  final sites = <FakeSiteSurface>[];

  /// The web page's surface the window made last.
  FakeSiteSurface get shownSite => sites.last;

  /// The pages it serves now, one for each place that opened one and hasn't let
  /// it go ([PageRoot.drop]).
  final openPages = <PageId>[];

  @override
  PageRoot pageRoot(PageId page) {
    openPages.add(page);
    return _FakePageRoot(this, page);
  }

  /// Each Markdown file it serves for Files, by the number its addresses
  /// carry, as the app's server numbers them, and those let go.
  final fileRoots =
      <
        ({
          ProjectId project,
          String worktree,
          String path,
          String? Function(int version) drawn,
        })
      >[];
  final filesLetGo = <int>{};

  /// The root the app serves the Markdown file at a path at, over 127.0.0.1;
  /// null for the stand-in's own addresses ([servingFile]).
  PageRoot? Function(String path)? servesFile;

  @override
  PageRoot fileRoot(
    ProjectId project,
    String worktree,
    String path, {
    required String? Function(int version) drawn,
  }) {
    fileRoots.add((
      project: project,
      worktree: worktree,
      path: path,
      drawn: drawn,
    ));
    return servesFile?.call(path) ?? _FakeFileRoot(this, fileRoots.length - 1);
  }

  /// What the app's server would serve at a Markdown file's page's [url]
  /// for Files: its version's drawing, as its root keeps it; null for none.
  String? fileDrawnAt(Uri url) {
    final [root, version, ...] = url.pathSegments;
    final number = int.parse(root.substring(1));
    if (filesLetGo.contains(number)) return null;
    return fileRoots[number].drawn(int.parse(version.substring(1)));
  }

  /// The worktree's file the app's server would read for [url], beside a
  /// Markdown file's page, as a page's image beside it is served (S433's
  /// files.pageFile): its root's project and worktree and its path; null
  /// for an address of no root's, its page's own, or a root let go.
  ({ProjectId project, String worktree, String path})? fileAt(Uri url) {
    if (url.pathSegments case [
      final root,
      final version,
      ...final path,
    ] when root.startsWith('f') && version.startsWith('v')) {
      final number = int.tryParse(root.substring(1));
      if (number == null ||
          number >= fileRoots.length ||
          filesLetGo.contains(number)) {
        return null;
      }
      final (:project, :worktree, path: page, drawn: _) = fileRoots[number];
      final file = path.join('/');
      if (file == '$page.html') return null;
      return (project: project, worktree: worktree, path: file);
    }
    return null;
  }

  @override
  PageSurface surface() {
    final surface =
        FakePageSurface(
            still: still,
            stillScale: stillScale,
            loadTakes: loadTakes,
            paintsLate: paintsLate,
            paintWaits: paintWaits,
            fails: _failingAt,
            titled: (url) => titles[_versionOf(url)],
          )
          ..stateNames.addAll(stateNames)
          ..firstStates.addAll(firstStates)
          ..drawingOf.addAll(drawingOf)
          ..goneNotes.addAll(goneNotes)
          ..notePlaces.addAll(notePlaces)
          ..elementPlaces.addAll(elementPlaces)
          ..linePlaces.addAll(linePlaces)
          ..questionPlaces.addAll(questionPlaces)
          ..questionsOn.addAll(questionsOn)
          ..blocks.addAll(blocks);
    surfaces.add(surface);
    return surface;
  }

  /// The blocks of a Markdown page each new surface draws, by their first
  /// lines, as its script finds them (A268).
  final blocks = <int, ({int first, int last})>{};

  /// The title each address a new web page's surface loads tells.
  final siteTitles = <Uri, String>{};

  @override
  SiteSurface site({int? window}) {
    final site = FakeSiteSurface(
      still: siteStill,
      paintsLate: sitePaintsLate,
      fails: (url) => siteFails?.call(url),
      window: window,
    )..titles.addAll(siteTitles);
    sites.add(site);
    return site;
  }

  @override
  Future<List<RenderedElement>> render(Uri url) async {
    renders.add(url);
    if (rendersWait case final wait?) await wait;
    final at = RegExp(r'^/p(\d+)/v(\d+)/(.+)$').firstMatch(url.path)!;
    final key = (PageId(int.parse(at[1]!)), int.parse(at[2]!), at[3]!);
    return rendered[key] ?? (throw StateError('no render of $url'));
  }

  /// Whether the web pages' timers were let run, each time the window
  /// stopped or started them, in turn.
  final timersRunning = <bool>[];

  @override
  void timers({required bool running}) => timersRunning.add(running);

  /// Nothing to make ready: its surfaces draw stills.
  @override
  void warm() {}

  /// Nothing to go through: its surfaces draw stills.
  @override
  void localhost(LocalhostProxy? proxy) {}

  @override
  void dispose() {}
}

/// The time the windows of the page's tests tell: the decisions page's.
final _pagesTime = PagesPage.v2Entry.at.add(const Duration(minutes: 4));

/// When the windows of the page's tests start, as their clocks tell it,
/// a review's among them.
DateTime get pagesTime => _pagesTime;

/// Starts the app as a desktop drawing on [backend], its pages on [web],
/// telling the time by the decisions page's, with Design pages open, and
/// lets its decisions and the page's row come; in a window of [frame] when
/// given, [size] big, with any other [overrides].
Future<void> startWithPage(
  WidgetTester tester,
  FakeBackend backend,
  PageWeb web, {
  WindowFrame? frame,
  Size size = desktopDrawing,
  Clock? clock,
  List<Override> overrides = const [],
}) async {
  tester.view
    ..physicalSize = size
    ..devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  await pumpApp(
    tester,
    backend: backend,
    frame: frame,
    clock: clock ?? drawingClock(_pagesTime),
    overrides: [pageWebProvider.overrideWithValue(web), ...overrides],
  );
  await readDecisions(tester);
  await showChat(tester, PagesPage.chat.id);
}

/// Starts the app on the phone, at its drawing's size or [size], on
/// [backend], its pages on [web], or, with none, on the app's own web side
/// as the window makes it, telling the time by the decisions page's, with
/// [overrides], and lets Home read the decisions (L56).
Future<void> startPhoneWithPage(
  WidgetTester tester,
  FakeBackend backend,
  PageWeb? web, {
  Size? size,
  List<Override> overrides = const [],
}) async {
  if (size == null) {
    setPhoneDrawingSize(tester);
  } else {
    setWindowSize(tester, size);
  }
  await pumpApp(
    tester,
    backend: backend,
    clock: drawingClock(_pagesTime),
    onPhone: true,
    overrides: [
      if (web != null) pageWebProvider.overrideWithValue(web),
      ...overrides,
    ],
  );
  await readDecisions(tester);
}

/// Starts the app in the window's place as `main` starts it with [args],
/// once Reopen gave them, on [backend] in a window of [frame], its pages on
/// [web], telling the time by the decisions page's, standing for the phone
/// as [onPhone] says ([pumpApp]), and lets it come up and its page settle.
Future<void> startReopened(
  WidgetTester tester,
  List<String> args, {
  required FakeBackend backend,
  required WindowFrame frame,
  required FakePageWeb web,
  bool? onPhone,
  List<Override> overrides = const [],
}) async {
  await tester.pumpWidget(const SizedBox());
  await pumpApp(
    tester,
    backend: backend,
    frame: frame,
    onPhone: onPhone,
    clock: drawingClock(_pagesTime),
    overrides: [
      pageWebProvider.overrideWithValue(web),
      ...startedWith(args),
      ...overrides,
    ],
  );
  await readDecisions(tester);
  await letPageSettle(tester);
}

/// Opens page [id] in the side panel, its column showing [shows], as its
/// card does, and waits out what that moves.
Future<void> openPageIn(
  WidgetTester tester, {
  PageId id = PagesPage.id,
  PageShows shows = const PageList(),
}) async {
  ProviderScope.containerOf(
    tester.element(find.byType(RuddrApp)),
  ).read(sidePanelProvider.notifier).openPage(id, shows: shows);
  await letPageOpen(tester);
}

/// Lets a page or a decision just opened take its own read, which comes a
/// frame after it opens (S527; chat-open/p2 A), then waits out what it
/// moves, as [letPageSettle] does.
Future<void> letPageOpen(WidgetTester tester) async {
  await tester.pump();
  await letPageSettle(tester);
}

/// Lets what the page and the window tell each other land, and waits out
/// what it moves.
Future<void> letPageSettle(WidgetTester tester) async {
  await tester.pump();
  await tester.pump();
  await tester.pump(motionLimit);
  await tester.pump();
  await tester.pump();
}

/// Opens page [id] given the window, as Expand does once it opens docked,
/// its column showing [shows], and waits out what that moves.
Future<void> openPageExpanded(
  WidgetTester tester, {
  PageId id = PagesPage.id,
  PageShows shows = const PageList(),
}) async {
  final panel = ProviderScope.containerOf(
    tester.element(find.byType(RuddrApp)),
  ).read(sidePanelProvider.notifier);
  panel.openPage(id, shows: shows);
  await letPageOpen(tester);
  panel.expand();
  await letPageSettle(tester);
}

/// The bar's Threads, which opens the page's questions and threads in the
/// margin beside it, docked and given the window, and in the sheet on the
/// phone: by its words given the window, by its tip docked, where it shows
/// its icon alone, and the margin's or the sheet's ‹ Threads stands after
/// it.
Finder get threadsButton => inPageBar(
  find.byWidgetPredicate(
    (widget) =>
        (widget is Tip && widget.tip == 'Threads') ||
        (widget is Text && widget.data == 'Threads'),
  ),
).first;

/// The sheet the page's threads and a new note come up in on the phone.
Finder get theSheet => inPage(find.bySemanticsLabel("The page's sheet"));

/// The page itself, in its pane.
Finder get thePage => inPage(find.bySemanticsLabel('The page'));

/// Taps ‹ Threads at the head of what the phone's sheet holds, a thread or a
/// question whole, which takes the sheet to the page's list, and waits out
/// what that moves.
Future<void> backToTheList(WidgetTester tester) async {
  await tester.tap(
    find.descendant(
      of: theSheet,
      matching: find.bySemanticsLabel('Back to the threads'),
    ),
  );
  await letPageSettle(tester);
}

/// The page's margin beside it, docked or given the window, with its
/// threads.
Finder get theMargin => inPage(find.bySemanticsLabel("The page's margin"));

/// What [finder] finds in the page's margin, as its ‹ Threads and its ×, the
/// page bar's ‹ saying where it goes as they do (A79).
Finder inMargin(Finder finder) => descendant(of: theMargin, matching: finder);

/// What [finder] finds in the page's bar: the panel's head on the desktop,
/// whose row it is (live.md, *Round 2: the head beside the page*), and the
/// phone's app bar in the page's pane.
Finder inPageBar(Finder finder) => descendant(
  of: find.byWidgetPredicate(
    (widget) => widget is LiveHead || widget is PagePane,
  ),
  matching: finder,
);

/// A list in the page's pane, as the list of its questions and threads
/// once lay over the page beside the margin: none does since A78.
Finder get listOverPage => inPage(find.byType(ListView));

/// A full-HD screen's window, wider than the drawing's.
const wideWindow = Size(1920, 1080);

/// The bar's Note, which turns note mode on and off.
Finder get noteButton => inPageBar(find.text('Note'));

/// Clicks Threads, and waits out what it moves.
Future<void> openThreads(WidgetTester tester) async {
  await tester.tap(threadsButton);
  await letPageSettle(tester);
}

/// The chat's Pages in its header, which lists its pages in the side panel.
Finder get pagesButton => doorTo(PanelKind.pages);

/// The chat's door to [kind], in its header or the phone's app bar.
Finder doorTo(PanelKind kind) => find.byWidgetPredicate(
  (widget) => widget is ChatDoor && widget.kind == kind,
);

/// The tip of the chat's door to [kind], naming it [name], as the desktop's
/// head names a door it draws as its icon alone (newchat/p1 A).
Finder doorTipOf(PanelKind kind, String name) => find.descendant(
  of: doorTo(kind),
  matching: find.byWidgetPredicate(
    (widget) => widget is Tip && widget.tip == name,
  ),
);

/// [name] in the side panel, as its head names what it holds, Pages or
/// Decisions.
Finder panelNamed(String name) =>
    find.descendant(of: find.byType(SidePanelView), matching: find.text(name));

/// Clicks the chat's door to [kind], and waits out what it moves.
Future<void> goThrough(WidgetTester tester, PanelKind kind) async {
  await tester.tap(doorTo(kind));
  await letPageSettle(tester);
}

/// Clicks the chat's Pages, and waits out what it moves.
Future<void> openPages(WidgetTester tester) async {
  await tester.tap(pagesButton);
  await letPageSettle(tester);
}

/// The chat's list of pages in the side panel.
Finder get pagesList => find.byType(ChatPagesList);

/// Every text of the chat's list of pages, in its order.
List<String> pagesListed(WidgetTester tester) => [
  for (final text in tester.widgetList<Text>(
    find.descendant(of: pagesList, matching: find.byType(Text)),
  ))
    text.data ?? text.textSpan!.toPlainText(),
];

/// What [finder] finds in the page's pane.
Finder inPage(Finder finder) =>
    descendant(of: find.byType(PagePane), matching: finder);

/// Design pages, the page's card in it, then the artifact's line (L52).
FakeBackend artifactBackend() =>
    PagesPage.backend(lines: [ClaudeArtifact.line]);

/// A page web whose web pages draw a site's still.
FakePageWeb siteWeb() => FakePageWeb()..siteStill = siteStill(width: 472);

/// The artifact's line in the chat.
Finder get artifactLine => find.text(ClaudeArtifact.title);

/// What [finder] finds in the web page's pane (L52).
Finder inWebPage(Finder finder) =>
    descendant(of: find.byType(WebPagePane), matching: finder);

/// What [finder] finds in a new page's options, over the page or the site
/// in the side panel, and on the phone's screen of a new page.
Finder inNewPageOptions(Finder finder) =>
    descendant(of: find.byType(NewPageOptions), matching: finder);

/// What [finder] finds in a live page's head, the panel's (L105).
Finder inLiveHead(Finder finder) =>
    descendant(of: find.byType(LiveHead), matching: finder);

/// Opens [url] from Design pages, as a click on a link in its chat does on
/// the desktop ([openWebPage]), and waits out what that moves.
Future<void> openLink(WidgetTester tester, Uri url) async {
  openLivePage(
    ProviderScope.containerOf(tester.element(find.byType(RuddrApp))).read,
    url,
    from: PagesPage.chat.id,
    place: (PlaceKind.chat, PagesPage.chat.id),
  );
  await letPageSettle(tester);
}

/// Tells, as the server does when [page]'s agent drops it at [at] (S83):
/// each of its open questions [withdrew] names, by their codes, withdrawn,
/// with no reason; the drop in its thread, naming them; then its row,
/// dropped.
void agentDrops(
  FakeBackend backend,
  AgentPage page, {
  required List<String> withdrew,
  required DateTime at,
}) {
  backend.decisions = [
    for (final each in backend.decisions)
      each.project == page.project &&
              each.topic == page.topic &&
              withdrew.contains(each.code)
          ? each.copyWith(state: DecisionState.withdrawn, withdrawnAt: at)
          : each,
  ];
  backend
    ..tellPage(
      page.id,
      backend
          .pageViewOf(page.id)!
          .gained(
            PageEntry(kind: PageEntryKind.drop, at: at, opened: withdrew),
          ),
    )
    ..agentPages = [
      for (final each in backend.agentPages)
        each.id == page.id ? each.copyWith(droppedAt: () => at) : each,
    ];
}

/// Tells, as the server does when [page]'s agent brings it back with
/// `ruddr page open` at [at] (S83): its coming back in its thread, then its
/// row, no longer dropped.
void agentBringsBack(
  FakeBackend backend,
  AgentPage page, {
  required DateTime at,
}) {
  backend
    ..tellPage(
      page.id,
      backend
          .pageViewOf(page.id)!
          .gained(PageEntry(kind: PageEntryKind.back, at: at)),
    )
    ..agentPages = [
      for (final each in backend.agentPages)
        each.id == page.id ? each.copyWith(droppedAt: () => null) : each,
    ];
}

/// Tells, as the server does when chat [to]'s agent opens [page] at [at],
/// which moves it there (S114): the move in its thread, naming the chat it
/// left and [to]; its row, now [to]'s; in [to], its card and the move's
/// line, at [at]; and in the chat it left, the move's line at [held], when
/// that chat took it, where its card stood.
void anotherAgentOpens(
  FakeBackend backend,
  AgentPage page, {
  required ChatId to,
  required DateTime at,
  required DateTime held,
}) {
  final entry = PageEntry(
    kind: PageEntryKind.move,
    at: at,
    fromChat: page.chat,
    toChat: to,
  );
  final id = 'page:${page.id.value}';
  backend
    ..tellPage(page.id, backend.pageViewOf(page.id)!.gained(entry))
    ..agentPages = [
      for (final each in backend.agentPages)
        each.id == page.id ? each.copyWith(chat: to) : each,
    ]
    ..write(to, [
      PageCard(id: id, at: at, page: page.id),
      PageLine(id: '$id:move', at: at, page: page.id, entry: entry),
    ])
    ..write(page.chat!, [
      PageLine(id: '$id:move', at: held, page: page.id, entry: entry),
    ]);
}

/// Where the window keeps your search engine in the window's tests: in
/// memory, as the file holds it, for the next window to start with
/// ([startsWith]) (L119).
class KeptSearchEngine extends SearchEngineFile {
  KeptSearchEngine() : super(File('search_engine.json'));

  /// What it holds, as the file would.
  String? kept;

  @override
  Future<SearchEngine?> read() async =>
      kept == null ? null : SearchEngineFile.decode(kept!);

  @override
  Future<void> write(SearchEngine engine) async =>
      kept = SearchEngineFile.encode(engine);

  /// The window's overrides for it to keep your engine here.
  List<Override> get keeps => [
    searchEngineFileProvider.overrideWithValue(this),
  ];

  /// The next window's overrides, to start with what it holds.
  List<Override> get startsWith => [
    searchEngineFileProvider.overrideWithValue(this),
    searchEngineAtStartProvider.overrideWithValue(
      kept == null ? null : SearchEngineFile.decode(kept!),
    ),
  ];
}

/// Where the window keeps its live pages in the window's tests: in memory,
/// as the file holds them, for the next window to start with ([startsWith]).
class KeptLivePages extends LivePagesFile {
  KeptLivePages() : super(File('live_pages.json'));

  /// What it holds, as the file would.
  String? kept;

  @override
  Future<LivePages> read() async =>
      kept == null ? const LivePages() : LivePagesFile.decode(kept!);

  @override
  Future<void> write(LivePages pages) async =>
      kept = LivePagesFile.encode(pages);

  /// The window's overrides for it to keep its live pages here.
  List<Override> get keeps => [livePagesFileProvider.overrideWithValue(this)];

  /// The next window's overrides, to start with what it holds.
  List<Override> get startsWith => [
    livePagesFileProvider.overrideWithValue(this),
    livePagesAtStartProvider.overrideWithValue(
      kept == null ? const LivePages() : LivePagesFile.decode(kept!),
    ),
  ];
}

/// A stand-in for the web whose page of the Markdown file at [path] of
/// [worktree] of [project], which Files read, the app itself serves, over
/// 127.0.0.1, reading [backend] as the app's does: its views stand in, the
/// addresses they load are real. It serves from now, as a widget test's clock
/// reaches no socket's answer outside `runAsync`, until the test ends.
Future<FakePageWeb> servingFile(
  WidgetTester tester,
  FakeBackend backend, {
  required ProjectId project,
  required String worktree,
  required String path,
}) async {
  final served = WebPageWeb(backend, windows: false);
  addTearDown(served.dispose);
  final web = FakePageWeb();
  final root = served.fileRoot(
    project,
    worktree,
    path,
    drawn: (version) => web.fileRoots.last.drawn(version),
  );
  web.servesFile = (asked) => asked == path ? root : null;
  await tester.runAsync(() => root.urlOf(1, '$path.html'));
  return web;
}

/// Lets the app's own server's answers come, a turn of their clock at a
/// time, until [web]'s page has loaded the address it serves: a widget
/// test's clock runs none of them ([servingFile]).
Future<void> untilServedPageLoads(WidgetTester tester, FakePageWeb web) async {
  for (var turn = 0; web.surfaces.isEmpty || web.shown.loads.isEmpty; turn++) {
    if (turn == 20) throw StateError("no page loaded from the app's server");
    await tester.runAsync(() => Future<void>.value());
    await tester.pump();
  }
}

/// What the app's server answers for [url], as a page's view fetches it:
/// its status, content type and body. Its client is the platform's own,
/// past the one a widget test puts in, which answers 400 to all.
Future<(int, String?, String)> fetch(Uri url) async {
  final client = _PlatformHttp().createHttpClient(null);
  try {
    final response = await (await client.getUrl(url)).close();
    final body = await utf8.decodeStream(response);
    return (response.statusCode, response.headers.contentType?.mimeType, body);
  } finally {
    client.close(force: true);
  }
}

/// The platform's own HTTP, as no test changes it.
class _PlatformHttp extends HttpOverrides {}

/// A page [FakePageWeb] serves as one place opened it, at its made-up
/// addresses.
class _FakePageRoot implements PageRoot {
  _FakePageRoot(this._web, this._page);

  final FakePageWeb _web;
  final PageId _page;

  @override
  Future<Uri> urlOf(int version, String file, {String address = ''}) async =>
      Uri.parse('http://page.test/p${_page.value}/v$version/$file$address');

  @override
  Future<void> drop() async => _web.openPages.remove(_page);
}

/// A Markdown file [FakePageWeb] serves for Files, at its made-up
/// addresses.
class _FakeFileRoot implements PageRoot {
  _FakeFileRoot(this._web, this._number);

  final FakePageWeb _web;
  final int _number;

  @override
  Future<Uri> urlOf(int version, String file, {String address = ''}) async =>
      Uri.parse('http://page.test/f$_number/v$version/$file$address');

  @override
  Future<void> drop() async => _web.filesLetGo.add(_number);
}
