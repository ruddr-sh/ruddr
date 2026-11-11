import 'dart:async';
import 'dart:typed_data';

import 'package:flutter/material.dart' show Tooltip;
import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/misc.dart' show Override;
import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_flutter/src/app.dart';
import 'package:ruddr_flutter/src/backend/fake_backend.dart';
import 'package:ruddr_flutter/src/model/page.dart';
import 'package:ruddr_flutter/src/model/page_changes.dart';
import 'package:ruddr_flutter/src/shell/chat_pages.dart';
import 'package:ruddr_flutter/src/shell/decisions_state.dart';
import 'package:ruddr_flutter/src/shell/page_pane.dart';
import 'package:ruddr_flutter/src/shell/page_web.dart';
import 'package:ruddr_flutter/src/shell/window_frame.dart';

import 'app.dart';
import 'captures.dart';
import 'motion.dart';
import 'page_fixtures.dart';

// The page in the side panel, as its tests show it, on a stand-in for the
// WebView that tells what the window asked of it.

/// What stands for a page's WebView in the window's tests: it draws [still]
/// where the page goes, tells what a test has it tell, and keeps what the
/// window asked of it.
class FakePageSurface implements PageSurface {
  FakePageSurface({this.still});

  final Uint8List? still;

  /// Where each note's element is in the page's window, by its number, and
  /// each question's, by its decision's id, as the page tells it once the
  /// layer is put: one it hasn't doesn't show at the page's state.
  final notePlaces = <String, Rect>{};
  final questionPlaces = <String, Rect>{};

  /// What each question's element is called, by its decision's id, as its
  /// selector finds it: one it hasn't, no element, nothing.
  final questionsOn = <String, String>{};
  final _events = StreamController<PageEvent>.broadcast();

  /// The names of the page's states, by their addresses, as its tabs say.
  final stateNames = <String, String>{};

  /// The notes whose elements the page hasn't, by their numbers.
  final goneNotes = <String>{};

  /// How far down the page is.
  double y = 0;

  final loads = <Uri>[];
  final notings = <bool>[];
  final alts = <bool>[];
  final themes = <Map<String, String>>[];
  final layers = <PageLayer>[];
  final wentTo = <({String? address, String? path, String? text})>[];
  final anchors = <String?>[];
  final scrolledTo = <double>[];
  var firstChanges = 0;
  var disposed = false;

  /// Has the page tell [event], as its script does.
  void tell(PageEvent event) {
    if (!_events.isClosed) _events.add(event);
  }

  /// Each size the page was laid out at, in turn.
  final sizes = <Size>[];

  /// As a page's window does, a new size has it tell where its elements
  /// are.
  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, room) {
      final resized = sizes.isNotEmpty && sizes.last != room.biggest;
      sizes.add(room.biggest);
      if (resized) scheduleMicrotask(tellPlaces);
      return switch (still) {
        final still? => Image.memory(
          still,
          fit: BoxFit.none,
          alignment: Alignment.topCenter,
          semanticLabel: 'The page',
        ),
        null => const SizedBox.expand(),
      };
    },
  );

  @override
  Stream<PageEvent> get events => _events.stream;

  @override
  Future<void> load(Uri url) async {
    loads.add(url);
    final address = url.hasFragment ? '#${url.fragment}' : '';
    tell(PageReady(address: address, name: stateNames[address]));
  }

  @override
  Future<void> noting(bool on) async => notings.add(on);

  @override
  Future<void> alt(bool held) async => alts.add(held);

  @override
  Future<void> theme(Map<String, String> colors) async => themes.add(colors);

  /// Finds each note where the layer gives it, but those of [goneNotes],
  /// and each question with an element, after the notes, called as
  /// [questionsOn] has it; then tells where each shows.
  @override
  Future<LayerFound> layer(PageLayer layer) async {
    layers.add(layer);
    tellPlaces();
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

  /// Has the page tell where each of the last layer's notes and questions
  /// is, in a window as big as it was last laid out, as its script does.
  void tellPlaces() {
    if (layers.isEmpty) return;
    final layer = layers.last;
    tell(
      PagePlaces(
        notes: {for (final note in layer.notes) note.id: notePlaces[note.id]},
        questions: {
          for (final question in layer.questions)
            question.id: questionPlaces[question.id],
        },
        viewport: sizes.isEmpty ? Size.zero : sizes.last,
      ),
    );
  }

  /// Scrolls the page [dy] down: each element moves up as far, and the
  /// page tells where each is now.
  void scrollBy(double dy) {
    y += dy;
    for (final places in [notePlaces, questionPlaces]) {
      places.updateAll((_, rect) => rect.translate(0, -dy));
    }
    tellPlaces();
  }

  @override
  Future<bool> go(String? address, {String? path, String? text}) async {
    wentTo.add((address: address, path: path, text: text));
    if (address != null) tell(PageAt(address: address));
    return true;
  }

  @override
  Future<void> firstChange() async => firstChanges++;

  @override
  Future<void> anchor(String? path, {String? text}) async => anchors.add(path);

  @override
  Future<Map<String, String?>> names(List<String> addresses) async => {
    for (final address in addresses) address: stateNames[address],
  };

  @override
  Future<double> scrollY() async => y;

  @override
  Future<void> scrollTo(double y) async => scrolledTo.add(y);

  @override
  void dispose() {
    disposed = true;
    unawaited(_events.close());
  }
}

/// The web side of pages in the window's tests: each version served at a
/// made-up address, each surface a [FakePageSurface] drawing the page's
/// still, and each version rendered as [rendered] has it.
class FakePageWeb implements PageWeb {
  FakePageWeb({Map<(PageId, int), List<RenderedElement>>? rendered})
    : rendered = rendered ?? PagesPage.rendered;

  final Map<(PageId, int), List<RenderedElement>> rendered;

  /// The still each new surface draws.
  Uint8List? still = pageStill(1);

  /// The names of the page's states, which each new surface's tabs say.
  final stateNames = <String, String>{
    '#d-card': 'From the card',
    '#d-tryit': 'Try it',
  };

  /// The notes whose elements each new surface's page hasn't.
  final goneNotes = <String>{};

  /// Where each note's and question's element is in each new surface's
  /// page window, as it tells once the layer is put, and what each
  /// question's element is called.
  final notePlaces = <String, Rect>{};
  final questionPlaces = <String, Rect>{};
  final questionsOn = <String, String>{};

  final surfaces = <FakePageSurface>[];
  final renders = <Uri>[];

  /// The surface the window made last.
  FakePageSurface get shown => surfaces.last;

  @override
  Future<Uri> urlOf(
    PageId page,
    int version,
    String file, {
    String address = '',
  }) async =>
      Uri.parse('http://page.test/p${page.value}/v$version/$file$address');

  @override
  PageSurface surface() {
    final surface = FakePageSurface(still: still)
      ..stateNames.addAll(stateNames)
      ..goneNotes.addAll(goneNotes)
      ..notePlaces.addAll(notePlaces)
      ..questionPlaces.addAll(questionPlaces)
      ..questionsOn.addAll(questionsOn);
    surfaces.add(surface);
    return surface;
  }

  @override
  Future<List<RenderedElement>> render(Uri url) async {
    renders.add(url);
    final at = RegExp(r'^/p(\d+)/v(\d+)/').firstMatch(url.path)!;
    final key = (PageId(int.parse(at[1]!)), int.parse(at[2]!));
    return rendered[key] ?? (throw StateError('no render of $url'));
  }

  @override
  void dispose() {}
}

/// The time the windows of the page's tests tell: the decisions page's.
final _pagesTime = PagesPage.v2Entry.at.add(const Duration(minutes: 4));

/// Starts the app as a desktop drawing on [backend], its pages on [web],
/// telling the time by the decisions page's, with Design pages open, and
/// lets its decisions and the page's row come; in a window of [frame] when
/// given, with any other [overrides].
Future<void> startWithPage(
  WidgetTester tester,
  FakeBackend backend,
  FakePageWeb web, {
  WindowFrame? frame,
  List<Override> overrides = const [],
}) async {
  setDesktopDrawingSize(tester);
  await pumpApp(
    tester,
    backend: backend,
    frame: frame,
    clock: drawingClock(_pagesTime),
    overrides: [pageWebProvider.overrideWithValue(web), ...overrides],
  );
  await readDecisions(tester);
  await showChat(tester, PagesPage.chat.id);
}

/// Starts the app in the window's place as `main` starts it with [args],
/// once Reopen gave them, on [backend] in a window of [frame], its pages on
/// [web], telling the time by the decisions page's, and lets it come up and
/// its page settle.
Future<void> startReopened(
  WidgetTester tester,
  List<String> args, {
  required FakeBackend backend,
  required WindowFrame frame,
  required FakePageWeb web,
}) async {
  await tester.pumpWidget(const SizedBox());
  await pumpApp(
    tester,
    backend: backend,
    frame: frame,
    clock: drawingClock(_pagesTime),
    overrides: [pageWebProvider.overrideWithValue(web), ...startedWith(args)],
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
  await letPageSettle(tester);
  panel.expand();
  await letPageSettle(tester);
}

/// The bar's Threads, which opens the page's questions and threads as a
/// list over it: by its words given the window, by its tip docked, where
/// it shows its icon alone.
Finder get threadsButton => inPage(
  find.byWidgetPredicate(
    (widget) =>
        (widget is Tooltip && widget.message == 'Threads') ||
        (widget is Text && widget.data == 'Threads'),
  ),
);

/// The bar's Note, which turns note mode on and off.
Finder get noteButton => inPage(find.text('Note'));

/// Clicks Threads, and waits out what it moves.
Future<void> openThreads(WidgetTester tester) async {
  await tester.tap(threadsButton);
  await letPageSettle(tester);
}

/// The chat's Pages in its header, which lists its pages in the side panel.
Finder get pagesButton => find.widgetWithText(PagesButton, 'Pages');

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

/// The page's bar's back arrow, to the list it was picked from.
Finder get backToPages => inPage(find.byTooltip("The chat's pages"));

/// What [finder] finds in the page's pane.
Finder inPage(Finder finder) =>
    find.descendant(of: find.byType(PagePane), matching: finder);
