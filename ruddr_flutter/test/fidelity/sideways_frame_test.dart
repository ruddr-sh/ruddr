import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_flutter/src/backend/fake_backend.dart';
import 'package:ruddr_flutter/src/phone/phone_shell.dart';
import 'package:ruddr_flutter/src/shell/rail.dart';

import '../phone/page_screen_test.dart' show n1OnPhone, n4OnPhone;
import '../phone/sideways_test.dart' show bars;
import '../phone/sideways_page_test.dart' show openP9FromTheSheet;
import '../shell/page_margin_test.dart' show twoNotesBackend, webWith;
import '../support/app.dart';
import '../support/captures.dart';
import '../support/fixtures.dart';
import '../support/motion.dart';
import '../support/page_fixtures.dart';
import '../support/pages.dart';
import '../support/phone.dart';
import '../support/semantics.dart';
import '../support/system.dart';

// A phone turned sideways keeps the phone's frame: one screen at a time, no
// rail, the whole width its own (L122). Captures of Home, a chat and a page
// at 915 by 412, light and dark.

/// A phone turned sideways, as wide as a Pixel 7 is tall.
const sideways = Size(915, 412);

/// Turns the test's phone sideways, with Android's bars and the camera's
/// cutout, until the test ends.
void turnSideways(WidgetTester tester) {
  setWindowSize(tester, sideways);
  tester.view.padding = bars;
  tester.view.viewPadding = bars;
}

/// Opens Design pages and its page from the card's Open page, takes the
/// sheet back to the page's threads with ‹ Threads, then turns the phone
/// sideways, and waits out what that moves.
Future<void> showPageSideways(WidgetTester tester) async {
  await startPhoneWithPage(
    tester,
    twoNotesBackend(),
    webWith(n4: n4OnPhone, n1: n1OnPhone),
  );
  await showChat(tester, PagesPage.chat.id);
  await tester.tap(find.text('Open page'));
  await letPageSettle(tester);
  await backToTheList(tester);
  turnSideways(tester);
  await letPageSettle(tester);
}

void main() {
  readsSemantics();

  testWidgets('Given a phone turned sideways in the light theme, '
      'when Home is captured, '
      "then it shows in the phone's frame, with no rail.", (tester) async {
    setSystemBrightness(tester, Brightness.light);
    turnSideways(tester);
    await pumpApp(tester, backend: FakeBackend(chats: ChatState.chats));
    await settle(tester);

    await captureWindow(tester, 'sideways.home.light');

    expect(find.byType(PhoneShell), findsOneWidget);
    expect(find.byType(Rail), findsNothing);
  });

  testWidgets('Given a phone turned sideways in the dark theme, '
      'when Home is captured, '
      "then it shows in the phone's frame, with no rail.", (tester) async {
    setSystemBrightness(tester, Brightness.dark);
    turnSideways(tester);
    await pumpApp(tester, backend: FakeBackend(chats: ChatState.chats));
    await settle(tester);

    await captureWindow(tester, 'sideways.home.dark');

    expect(find.byType(PhoneShell), findsOneWidget);
    expect(find.byType(Rail), findsNothing);
  });

  testWidgets(
    'Given Search\'s chat on a phone turned sideways in the light theme, '
    'when it is captured, '
    "then it shows in the phone's frame, with no rail.",
    (tester) async {
      setSystemBrightness(tester, Brightness.light);
      turnSideways(tester);
      await pumpApp(
        tester,
        backend: FakeBackend(
          chats: ChatState.chats,
          threads: {ChatState.search.id: ChatState.searchThread},
        ),
      );
      openChat(tester, ChatState.search.id);
      await settle(tester);

      await captureWindow(tester, 'sideways.chat.light');

      expect(find.byType(PhoneShell), findsOneWidget);
      expect(find.byType(Rail), findsNothing);
    },
  );

  testWidgets(
    'Given Search\'s chat on a phone turned sideways in the dark theme, '
    'when it is captured, '
    "then it shows in the phone's frame, with no rail.",
    (tester) async {
      setSystemBrightness(tester, Brightness.dark);
      turnSideways(tester);
      await pumpApp(
        tester,
        backend: FakeBackend(
          chats: ChatState.chats,
          threads: {ChatState.search.id: ChatState.searchThread},
        ),
      );
      openChat(tester, ChatState.search.id);
      await settle(tester);

      await captureWindow(tester, 'sideways.chat.dark');

      expect(find.byType(PhoneShell), findsOneWidget);
      expect(find.byType(Rail), findsNothing);
    },
  );

  testWidgets(
    'Given the decisions page open on a phone turned sideways in the light theme, '
    'when it is captured, '
    "then it shows in the phone's frame, with no rail.",
    (tester) async {
      setSystemBrightness(tester, Brightness.light);

      await showPageSideways(tester);

      await captureWindow(tester, 'sideways.page.light');

      expect(find.byType(PhoneShell), findsOneWidget);
      expect(find.byType(Rail), findsNothing);
    },
  );

  testWidgets(
    'Given the decisions page open on a phone turned sideways in the dark theme, '
    'when it is captured, '
    "then it shows in the phone's frame, with no rail.",
    (tester) async {
      setSystemBrightness(tester, Brightness.dark);

      await showPageSideways(tester);

      await captureWindow(tester, 'sideways.page.dark');

      expect(find.byType(PhoneShell), findsOneWidget);
      expect(find.byType(Rail), findsNothing);
    },
  );

  testWidgets(
    'Given P9 opened from the sheet on a phone turned sideways in the light theme, '
    'when it is captured, '
    'then nothing overflows.',
    (tester) async {
      setSystemBrightness(tester, Brightness.light);
      await openP9FromTheSheet(tester);

      await captureWindow(tester, 'sideways.question.light');

      expect(tester.takeException(), isNull);
    },
  );

  testWidgets(
    'Given P9 opened from the sheet on a phone turned sideways in the dark theme, '
    'when it is captured, '
    'then nothing overflows.',
    (tester) async {
      setSystemBrightness(tester, Brightness.dark);
      await openP9FromTheSheet(tester);

      await captureWindow(tester, 'sideways.question.dark');

      expect(tester.takeException(), isNull);
    },
  );
}
