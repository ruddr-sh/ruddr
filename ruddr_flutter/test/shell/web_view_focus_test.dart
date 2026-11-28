import 'dart:ui';

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

import '../support/webview.dart';

// A click in a page's field on WebView2 keeps the field's focus (L246): a
// press in the view asks Flutter for no focus, so Flutter's window never
// takes Windows' focus back from WebView2's, which took it with the
// page's first click; a click places the caret and a drag selects, as in
// a browser.

/// Tells the window it took Windows' focus, as it is the active one, or,
/// [focused] false, that it lost it, as WebView2's window takes it.
void tellWindowFocus(WidgetTester tester, {required bool focused}) {
  tester.binding.platformDispatcher.onViewFocusChange!(
    ViewFocusEvent(
      viewId: tester.view.viewId,
      state: focused ? ViewFocusState.focused : ViewFocusState.unfocused,
      direction: ViewFocusDirection.undefined,
    ),
  );
}

/// Clicks the mouse's main button at [at].
Future<void> clickAt(WidgetTester tester, Offset at) async {
  final mouse = await tester.createGesture(kind: PointerDeviceKind.mouse);
  await mouse.moveTo(at);
  await mouse.down(at);
  await mouse.up();
  await mouse.removePointer();
  await tester.pump();
}

/// What of the view's calls since the [from]th tells WebView2 of the
/// mouse, in turn: `press` and `release` for its main button, and `move`.
List<String> mouseCallsOf(WebViewChannels channels, int from) => [
  for (final call in channels.calls.skip(from))
    switch (call) {
      MethodCall(
        method: 'setPointerButton',
        :final Map<Object?, Object?> arguments,
      ) =>
        arguments['isDown'] == true ? 'press' : 'release',
      MethodCall(method: 'setCursorPos') => 'move',
      _ => null,
    },
].nonNulls.toList();

void main() {
  testWidgets(
    "Given a site's view whose page took Windows' focus with a first click in its field, "
    'when the field is clicked again, '
    'then the window asks Windows for no focus.',
    (tester) async {
      WebViewChannels(wheelLines: 3).answer(tester);
      final field = await showPageView(
        tester,
        size: const Size(600, 400),
        zoom: 1,
        site: true,
      );
      tellWindowFocus(tester, focused: true);
      await clickAt(tester, field);
      tellWindowFocus(tester, focused: false);
      await tester.pump();
      tester.binding.platformDispatcher.resetFocusedViewTestValues();

      await clickAt(tester, field);

      expect(tester.binding.platformDispatcher.testFocusEvents, isEmpty);
    },
  );

  testWidgets(
    "Given a site's view whose page took Windows' focus with a first click in its field, "
    'when the field is clicked again, '
    'then WebView2 is told of the press and the release.',
    (tester) async {
      final channels = WebViewChannels(wheelLines: 3)..answer(tester);
      final field = await showPageView(
        tester,
        size: const Size(600, 400),
        zoom: 1,
        site: true,
      );
      tellWindowFocus(tester, focused: true);
      await clickAt(tester, field);
      tellWindowFocus(tester, focused: false);
      await tester.pump();
      final before = channels.calls.length;

      await clickAt(tester, field);

      expect(mouseCallsOf(channels, before), ['move', 'press', 'release']);
    },
  );

  testWidgets(
    "Given a site's view whose page took Windows' focus with a first click in its field, "
    'when the mouse drags 40 points across the field, '
    'then the window asks Windows for no focus.',
    (tester) async {
      WebViewChannels(wheelLines: 3).answer(tester);
      final field = await showPageView(
        tester,
        size: const Size(600, 400),
        zoom: 1,
        site: true,
      );
      tellWindowFocus(tester, focused: true);
      await clickAt(tester, field);
      tellWindowFocus(tester, focused: false);
      await tester.pump();
      tester.binding.platformDispatcher.resetFocusedViewTestValues();

      final mouse = await tester.createGesture(kind: PointerDeviceKind.mouse);
      await mouse.moveTo(field);
      await mouse.down(field);
      await mouse.moveBy(const Offset(40, 0));
      await mouse.up();
      await tester.pump();

      expect(tester.binding.platformDispatcher.testFocusEvents, isEmpty);
    },
  );

  testWidgets(
    "Given a site's view whose page took Windows' focus with a first click in its field, "
    'when the mouse drags 40 points across the field, '
    'then WebView2 is told of the press, the move and the release.',
    (tester) async {
      final channels = WebViewChannels(wheelLines: 3)..answer(tester);
      final field = await showPageView(
        tester,
        size: const Size(600, 400),
        zoom: 1,
        site: true,
      );
      tellWindowFocus(tester, focused: true);
      await clickAt(tester, field);
      tellWindowFocus(tester, focused: false);
      await tester.pump();
      final mouse = await tester.createGesture(kind: PointerDeviceKind.mouse);
      await mouse.moveTo(field);
      await tester.pump();
      final before = channels.calls.length;

      await mouse.down(field);
      await mouse.moveBy(const Offset(40, 0));
      await mouse.up();
      await tester.pump();

      expect(mouseCallsOf(channels, before), ['press', 'move', 'release']);
    },
  );

  testWidgets(
    "Given one of our pages' view whose page took Windows' focus with a first click in its field, "
    'when the field is clicked again, '
    'then the window asks Windows for no focus.',
    (tester) async {
      WebViewChannels(wheelLines: 3).answer(tester);
      final field = await showPageView(
        tester,
        size: const Size(600, 400),
        zoom: 1,
      );
      tellWindowFocus(tester, focused: true);
      await clickAt(tester, field);
      tellWindowFocus(tester, focused: false);
      await tester.pump();
      tester.binding.platformDispatcher.resetFocusedViewTestValues();

      await clickAt(tester, field);

      expect(tester.binding.platformDispatcher.testFocusEvents, isEmpty);
    },
  );
}
