// A178's measure's flow: what it does on the phone, on the fake backend's
// [LongSheets], for its run on a device ([measure_sheets.dart]).
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_flutter/src/app.dart';
import 'package:ruddr_flutter/src/shell/composer.dart' show Composer;
import 'package:ruddr_flutter/src/shell/decisions_state.dart';
import 'package:ruddr_flutter/src/shell/open_chat.dart';
import 'package:ruddr_flutter/src/shell/page_pane.dart' show PageSheet;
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

/// Taps [field], which brings the phone's own keyboard up, and waits it
/// out.
Future<void> _keyboardUp(WidgetTester tester, Steps steps, Finder field) async {
  await tester.tap(field);
  await steps.wait(const Duration(milliseconds: 1800));
}

/// Puts the keyboard away, and waits it out.
Future<void> _keyboardDown(Steps steps) async {
  FocusManager.instance.primaryFocus?.unfocus();
  await SystemChannels.textInput.invokeMethod<void>('TextInput.hide');
  await steps.wait(const Duration(milliseconds: 1800));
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
    reset: () => _keyboardDown(steps),
  );
  await steps.measure(
    'thread box: keyboard down',
    () => _keyboardDown(steps),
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
    reset: () => _keyboardDown(steps),
  );
  await steps.measure(
    'chat box: keyboard down',
    () => _keyboardDown(steps),
    reset: () => _keyboardUp(tester, steps, chatField),
  );
}
