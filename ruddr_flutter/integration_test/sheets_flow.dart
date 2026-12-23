// A178's measure's flow: what it does on the phone, on the fake backend's
// [LongSheets], for its run on a device ([measure_sheets.dart]); A184's,
// the page's own scroll and a site's, and the keyboard over the page,
// through the web view as the phone draws it; and A420's, the page's own
// scroll behind each sheet at rest.
import 'dart:math' as math;

import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_flutter/src/app.dart';
import 'package:ruddr_flutter/src/shell/composer.dart' show Composer;
import 'package:ruddr_flutter/src/shell/decisions_state.dart';
import 'package:ruddr_flutter/src/shell/live_pages.dart' show openLivePage;
import 'package:ruddr_flutter/src/shell/open_chat.dart';
import 'package:ruddr_flutter/src/shell/page_pane.dart'
    show NewNoteCard, PageSheet, PageThreadList, SheetThread;
import 'package:ruddr_flutter/src/widgets/popover.dart' show SheetGrab;

import '../test/support/page_fixtures.dart';

/// What the flow asks of the run it's in: to wait, a frame or a while, and
/// to measure an action, with how to bring back where it began before each
/// of its passes.
abstract class Steps {
  Future<void> frame();
  Future<void> wait(Duration duration);
  Future<void> measure(
    String name,
    Future<void> Function() action, {
    Future<void> Function()? reset,
  });
}

/// How a pass's action failed, if it did, kept apart from how the pass
/// itself did: a pass that fails says so in its place, and the run goes
/// on, but an action that fails fails the run, as its timed pass does.
class ActionFailure {
  ({Object error, StackTrace stack})? it;

  /// [action], keeping how it failed instead of failing the pass.
  Future<void> Function() keeping(Future<void> Function() action) => () async {
    try {
      await action();
    } on Object catch (error, stack) {
      it = (error: error, stack: stack);
    }
  };

  /// Throws how the action failed, if it did.
  void rethrowIt() {
    if (it case (:final error, :final stack)) {
      Error.throwWithStackTrace(error, stack);
    }
  }
}

ProviderContainer _container(WidgetTester tester) =>
    ProviderScope.containerOf(tester.element(find.byType(RuddrApp)));

/// The sheet's grab, and what scrolls in it.
Finder get _grab => find
    .descendant(of: find.byType(PageSheet), matching: find.byType(SheetGrab))
    .first;
Finder get _sheetScroll => find
    .descendant(of: find.byType(PageSheet), matching: find.byType(Scrollable))
    .first;

/// Drags the sheet by its grab a frame at a time: down 160 px and back,
/// then up 240 px, pulling it up when it holds more than its half, and back
/// down, then lets go.
Future<void> _dragSheet(WidgetTester tester, Steps steps) async {
  final gesture = await tester.startGesture(tester.getCenter(_grab));
  for (final (by, times) in [(8.0, 20), (-8.0, 20), (-8.0, 30), (8.0, 30)]) {
    for (var n = 0; n < times; n++) {
      await gesture.moveBy(Offset(0, by));
      await steps.frame();
    }
  }
  await gesture.up();
  await steps.wait(const Duration(milliseconds: 900));
}

/// Flings what scrolls in the sheet up, and once it rests, down slower.
Future<void> _flingSheet(WidgetTester tester, Steps steps) async {
  final at = tester.getCenter(_sheetScroll);
  await tester.flingFrom(at, const Offset(0, -320), 2400);
  await steps.wait(const Duration(milliseconds: 1600));
  await tester.flingFrom(at, const Offset(0, 240), 1400);
  await steps.wait(const Duration(milliseconds: 1600));
}

/// Back to the top of what scrolls in the sheet, at once.
Future<void> _sheetTop(WidgetTester tester, Steps steps) async {
  final scroll = tester.state<ScrollableState>(_sheetScroll).position;
  scroll.jumpTo(scroll.minScrollExtent);
  await steps.wait(const Duration(milliseconds: 600));
}

/// Fails unless the phone's keyboard stands [up], or away, as the window's
/// insets at its foot say: a step that meant to move it measured nothing
/// if it didn't.
void _keyboardStands(WidgetTester tester, {required bool up}) {
  final inset = tester.view.viewInsets.bottom;
  if ((inset > 0) != up) {
    throw StateError(
      'the keyboard stands ${inset > 0 ? 'up' : 'away'}, '
      'its inset $inset, where the step meant it ${up ? 'up' : 'away'}; '
      'focus on ${FocusManager.instance.primaryFocus}',
    );
  }
}

/// Taps [at], a field, which brings the phone's own keyboard up, waits it
/// out, and fails unless it came up.
Future<void> _keyboardUpAt(WidgetTester tester, Steps steps, Offset at) async {
  _keyboardStands(tester, up: false);
  await tester.tapAt(at);
  await steps.wait(const Duration(milliseconds: 1800));
  _keyboardStands(tester, up: true);
}

/// Taps [field], as [_keyboardUpAt].
Future<void> _keyboardUp(WidgetTester tester, Steps steps, Finder field) =>
    _keyboardUpAt(tester, steps, tester.getCenter(field));

/// Puts the keyboard away, waits it out, and fails unless it went.
Future<void> _keyboardDown(WidgetTester tester, Steps steps) async {
  _keyboardStands(tester, up: true);
  FocusManager.instance.primaryFocus?.unfocus();
  await SystemChannels.textInput.invokeMethod<void>('TextInput.hide');
  await steps.wait(const Duration(milliseconds: 1800));
  _keyboardStands(tester, up: false);
}

/// The flow: Design pages' chat, its page's card's Open page, P9 whole in
/// the sheet, dragged and flung; the page's threads, dragged and flung; n4's
/// thread, dragged and flung, and its box's keyboard, up and down; then the
/// chat's box's keyboard, up and down.
Future<void> sheetsFlow(WidgetTester tester, Steps steps) async {
  final container = _container(tester);
  container.read(openChatIdProvider.notifier).open(PagesPage.chat.id);
  await steps.wait(const Duration(seconds: 2));
  await tester.tap(find.text('Open page').last);
  // The page's web view loads.
  await steps.wait(const Duration(seconds: 5));
  final panel = container.read(sidePanelProvider.notifier);
  if (find.byType(SheetGrab).evaluate().isEmpty) {
    panel.showOnPage(PageQuestionShows(PagesPage.p9.id));
    await steps.wait(const Duration(seconds: 2));
  }

  Future<void> sheet(String name) async {
    await steps.measure('$name: drag', () => _dragSheet(tester, steps));
    await steps.measure(
      '$name: fling',
      () => _flingSheet(tester, steps),
      reset: () => _sheetTop(tester, steps),
    );
  }

  await sheet('decision');
  panel.showOnPage(const PageList());
  await steps.wait(const Duration(seconds: 2));
  await sheet('threads');
  panel.showOnPage(const PageNoteShows('n4'));
  await steps.wait(const Duration(seconds: 2));
  await sheet('thread');

  final sheetField = find
      .descendant(
        of: find.byType(PageSheet),
        matching: find.byType(EditableText),
      )
      .last;
  await steps.measure(
    'thread box: keyboard up',
    () => _keyboardUp(tester, steps, sheetField),
    reset: () => _keyboardDown(tester, steps),
  );
  await steps.measure(
    'thread box: keyboard down',
    () => _keyboardDown(tester, steps),
    reset: () => _keyboardUp(tester, steps, sheetField),
  );

  // Back to the chat, a level at a time.
  for (var n = 0; n < 6 && find.byType(Composer).evaluate().isEmpty; n++) {
    await tester.binding.handlePopRoute();
    await steps.wait(const Duration(seconds: 1));
  }
  final chatField = find
      .descendant(
        of: find.byType(Composer),
        matching: find.byType(EditableText),
      )
      .first;
  await steps.measure(
    'chat box: keyboard up',
    () => _keyboardUp(tester, steps, chatField),
    reset: () => _keyboardDown(tester, steps),
  );
  await steps.measure(
    'chat box: keyboard down',
    () => _keyboardDown(tester, steps),
    reset: () => _keyboardUp(tester, steps, chatField),
  );
}

/// What a page told of its content's moves over 200 ms ([LongSheets.tells]):
/// when they began, where it stood at least and at most, from where it
/// stood before them, and where it stood at their end.
typedef _Move = ({int since, double low, double high, double at});

/// What the web views' own pages tell the run of themselves, as
/// [LongSheets.tells] has them tell it, by the page: `page` for ours,
/// `site` for the site.
class WebTold {
  final _loaded = <String>{};
  final _moves = <String, List<_Move>>{};

  /// Takes what a page told, from its request to the run's server.
  void heard(Uri told) {
    final query = told.queryParameters;
    final from = query['from'];
    if (from == null) return;
    if (query['loaded'] != null) _loaded.add(from);
    if ((
          double.tryParse(query['low'] ?? ''),
          double.tryParse(query['high'] ?? ''),
          double.tryParse(query['at'] ?? ''),
          int.tryParse(query['since'] ?? ''),
        )
        case (final low?, final high?, final at?, final since?)) {
      (_moves[from] ??= []).add((since: since, low: low, high: high, at: at));
    }
  }

  /// Waits for [from] to tell it loaded, for at most 20 s, and fails if it
  /// never did: a view that couldn't reach its page shows a failure, which
  /// nothing measures.
  Future<void> loaded(String from, Steps steps) async {
    for (var n = 0; n < 40 && !_loaded.contains(from); n++) {
      await steps.wait(const Duration(milliseconds: 500));
    }
    if (!_loaded.contains(from)) throw StateError('$from never loaded');
  }

  /// Where [from]'s content stands down, as it last told it: at its top,
  /// as it loaded, if it never moved.
  double standsAt(String from) => _moves[from]?.last.at ?? 0;

  /// Fails unless [from]'s content stands at its top ([standsAt]): where
  /// each drag and fling starts.
  void atTop(String from) {
    final at = standsAt(from);
    if (at != 0) throw StateError('$from stands at $at, not at its top');
  }

  /// Runs [action], and fails unless [from]'s content moved at least 100
  /// of its pixels meanwhile, from where it stood as it began to where it
  /// went farthest, as it told it: only what it told of its moves since
  /// [action] began counts, never the reset's before it.
  Future<void> moves(String from, Future<void> Function() action) async {
    final began = DateTime.now().millisecondsSinceEpoch;
    await action();
    final since = [
      for (final move in _moves[from] ?? const <_Move>[])
        if (move.since >= began) move,
    ];
    final moved = since.isEmpty
        ? 0.0
        : since.map((move) => move.high).reduce(math.max) -
              since.map((move) => move.low).reduce(math.min);
    if (moved < 100) {
      throw StateError('$from moved $moved px, where it was dragged');
    }
  }

  /// How each web view was drawn, by the page it showed
  /// ([compositionOf]).
  final drawn = <String, String>{};
}

/// How the web view on screen is drawn, as its controller says: texture
/// layer (`SurfaceAndroidViewController`, not composed as views), hybrid
/// (`ExpensiveAndroidViewController`, or a texture layer's fallback to it,
/// composed as views), or HCPP (`HybridAndroidViewController`); its
/// controller's class, whether it's composed as views, and its texture.
String compositionOf(WidgetTester tester) {
  final surfaces = find.byType(AndroidViewSurface).evaluate();
  if (surfaces.isEmpty) return 'no Android view';
  final controller = (surfaces.last.widget as AndroidViewSurface).controller;
  final views = controller.requiresViewComposition;
  final mode = switch (controller) {
    ExpensiveAndroidViewController() => 'hybrid',
    HybridAndroidViewController() => 'HCPP',
    SurfaceAndroidViewController() when views =>
      'hybrid, as texture layer fell back',
    SurfaceAndroidViewController() => 'texture layer',
    _ => 'unknown',
  };
  // A view composed as views has no texture, and says so by throwing.
  String texture;
  try {
    texture = '${controller.textureId}';
  } on Object {
    texture = 'none';
  }
  return '$mode: ${controller.runtimeType}, composed as views $views, '
      'texture $texture';
}

/// The web view on screen.
Finder get _webView => find.byType(PlatformViewLink).last;

/// Drags what [at] stands on a frame at a time: up 400 px and back down,
/// then lets go. Each of its events carries when it went, as a finger's
/// do: with none, it lifts where it went down the instant it went, and
/// reads as a tap, which on the page above a sheet closes it.
Future<void> _dragAt(WidgetTester tester, Steps steps, Offset at) async {
  final clock = Stopwatch()..start();
  final gesture = await tester.createGesture();
  await gesture.down(at, timeStamp: clock.elapsed);
  for (final (by, times) in [(-8.0, 50), (8.0, 50)]) {
    for (var n = 0; n < times; n++) {
      await gesture.moveBy(Offset(0, by), timeStamp: clock.elapsed);
      await steps.frame();
    }
  }
  await gesture.up(timeStamp: clock.elapsed);
  await steps.wait(const Duration(milliseconds: 900));
}

/// Flings what [at] stands on up, and once it rests, down slower.
Future<void> _flingAt(WidgetTester tester, Steps steps, Offset at) async {
  await tester.flingFrom(at, const Offset(0, -400), 2400);
  await steps.wait(const Duration(milliseconds: 2000));
  await tester.flingFrom(at, const Offset(0, 300), 1400);
  await steps.wait(const Duration(milliseconds: 2000));
}

/// Back to the top of what [at] stands on, by two hard flings down.
Future<void> _topAt(WidgetTester tester, Steps steps, Offset at) async {
  for (var n = 0; n < 2; n++) {
    await tester.flingFrom(at, const Offset(0, 600), 6000);
    await steps.wait(const Duration(milliseconds: 1200));
  }
}

/// Back to the top of [from]'s content, which [at] stands on ([_topAt]),
/// again while it says it stands below it, four times more at most, and
/// fails unless it does ([WebTold.atTop]).
Future<void> _toTop(
  WidgetTester tester,
  Steps steps,
  WebTold told,
  String from,
  Offset at,
) async {
  await _topAt(tester, steps, at);
  for (var n = 0; n < 4 && told.standsAt(from) != 0; n++) {
    await _topAt(tester, steps, at);
  }
  told.atTop(from);
}

/// Swipes the page's sheet away by its grab, three times at most, and
/// waits out each swipe.
Future<void> _sheetAway(WidgetTester tester, Steps steps) async {
  for (var n = 0; n < 3 && find.byType(SheetGrab).evaluate().isNotEmpty; n++) {
    await tester.flingFrom(tester.getCenter(_grab), const Offset(0, 600), 2400);
    await steps.wait(const Duration(milliseconds: 1500));
  }
}

/// Fails unless the page's sheet holds a widget of type [holds], or, for
/// none, stands nowhere: a step that meant to scroll the page behind a
/// sheet measured nothing if it wasn't.
void _sheetHolds(WidgetTester tester, Type? holds) {
  final sheets = find.byType(SheetGrab).evaluate().length;
  final held = holds == null
      ? sheets == 0
      : find
            .descendant(
              of: find.byType(PageSheet),
              matching: find.byType(holds),
            )
            .evaluate()
            .isNotEmpty;
  if (!held) {
    throw StateError(
      'the sheet holds no ${holds ?? 'nothing'}, $sheets grab(s) standing',
    );
  }
}

/// A184's flow, from the chat A178's flow ends in: its page's card's Open
/// page, the sheet swiped away, and the page's own content dragged and
/// flung; the keyboard on the page's box, up and down; then [site], a long
/// page the run serves itself, dragged and flung. Each page must tell
/// [told] it loaded, and each drag and fling that its content moved, or the
/// flow fails; how each view is drawn goes in [WebTold.drawn].
Future<void> webFlow(
  WidgetTester tester,
  Steps steps,
  Uri site,
  WebTold told,
) async {
  final container = _container(tester);
  await tester.tap(find.text('Open page').last);
  await told.loaded('page', steps);
  // The page's web view lays out.
  await steps.wait(const Duration(seconds: 2));
  await _sheetAway(tester, steps);
  told.drawn['page'] = compositionOf(tester);
  final page = tester.getRect(_webView);
  final at = page.center + Offset(0, page.height / 4);
  Future<void> pageTop() => _toTop(tester, steps, told, 'page', at);

  await pageTop();
  await steps.measure(
    'page: drag',
    () => told.moves('page', () => _dragAt(tester, steps, at)),
    reset: pageTop,
  );
  await pageTop();
  await steps.measure(
    'page: fling',
    () => told.moves('page', () => _flingAt(tester, steps, at)),
    reset: pageTop,
  );
  await pageTop();

  final box = page.topLeft + Offset(LongSheets.boxTap.x, LongSheets.boxTap.y);
  await steps.measure(
    'page box: keyboard up',
    () => _keyboardUpAt(tester, steps, box),
    reset: () => _keyboardDown(tester, steps),
  );
  await steps.measure(
    'page box: keyboard down',
    () => _keyboardDown(tester, steps),
    reset: () => _keyboardUpAt(tester, steps, box),
  );

  openLivePage(container.read, site, from: PagesPage.chat.id);
  await told.loaded('site', steps);
  // The site's web view lays out.
  await steps.wait(const Duration(seconds: 2));
  told.drawn['site'] = compositionOf(tester);
  final view = tester.getRect(_webView);
  final siteAt = view.center + Offset(0, view.height / 4);
  Future<void> siteTop() => _toTop(tester, steps, told, 'site', siteAt);

  await siteTop();
  await steps.measure(
    'site: drag',
    () => told.moves('site', () => _dragAt(tester, steps, siteAt)),
    reset: siteTop,
  );
  await siteTop();
  await steps.measure(
    'site: fling',
    () => told.moves('site', () => _flingAt(tester, steps, siteAt)),
    reset: siteTop,
  );
}

/// A420's flow, from the chat: its page's card's Open page, with its
/// pictures ([LongSheets.page]), and the page's own content dragged and
/// flung by the same script four times, at a point above every sheet at
/// rest: with no sheet; with the new note's sheet, which a long press on
/// the page's paragraph brings, its keyboard put away as Back puts it
/// where it came, its box keeping the cursor, as the owner had it; with n4's thread in the
/// sheet at rest; and with the page's threads, its list, at rest. The page
/// must tell [told] it loaded, each drag and fling that its content moved,
/// and each sheet must hold what its step says, or the flow fails.
Future<void> pageBehindSheetsFlow(
  WidgetTester tester,
  Steps steps,
  WebTold told,
) async {
  final container = _container(tester);
  container.read(openChatIdProvider.notifier).open(PagesPage.chat.id);
  await steps.wait(const Duration(seconds: 2));
  await tester.tap(find.text('Open page').last);
  await told.loaded('page', steps);
  // The page's web view lays out.
  await steps.wait(const Duration(seconds: 2));
  await _sheetAway(tester, steps);
  told.drawn['page'] = compositionOf(tester);
  final page = tester.getRect(_webView);
  // In the page's upper third, above each sheet at rest.
  final at = Offset(page.center.dx, page.top + page.height * .3);
  Future<void> pageTop() => _toTop(tester, steps, told, 'page', at);

  // Each pass of each measure, as the sheet still holds what [holds] says
  // once it's done: one that closed it measured the page with none after.
  Future<void> scroll(String sheet, Type? holds) async {
    Future<void> held(Future<void> Function() action) async {
      await told.moves('page', action);
      _sheetHolds(tester, holds);
    }

    await pageTop();
    await steps.measure(
      '$sheet: page drag',
      () => held(() => _dragAt(tester, steps, at)),
      reset: pageTop,
    );
    await pageTop();
    await steps.measure(
      '$sheet: page fling',
      () => held(() => _flingAt(tester, steps, at)),
      reset: pageTop,
    );
  }

  _sheetHolds(tester, null);
  await scroll('no sheet', null);

  await pageTop();
  final press = await tester.startGesture(
    page.topLeft + Offset(LongSheets.pressTap.x, LongSheets.pressTap.y),
  );
  await steps.wait(const Duration(milliseconds: 900));
  await press.up();
  await steps.wait(const Duration(milliseconds: 1800));
  _sheetHolds(tester, NewNoteCard);
  // A phone's keyboard comes up with it; the emulator's, with its own
  // keyboard, may not.
  await SystemChannels.textInput.invokeMethod<void>('TextInput.hide');
  await steps.wait(const Duration(milliseconds: 1800));
  _keyboardStands(tester, up: false);
  await scroll('new note', NewNoteCard);
  await _sheetAway(tester, steps);

  final panel = container.read(sidePanelProvider.notifier);
  panel.showOnPage(const PageNoteShows('n4'));
  await steps.wait(const Duration(seconds: 2));
  _sheetHolds(tester, SheetThread);
  await scroll('thread', SheetThread);

  // Back to the threads, as the thread's ‹ Threads takes it.
  panel.focusOnPage(const PageList());
  await steps.wait(const Duration(seconds: 2));
  _sheetHolds(tester, PageThreadList);
  await scroll('list', PageThreadList);
}
