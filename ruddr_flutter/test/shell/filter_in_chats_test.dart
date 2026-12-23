import 'package:flutter_test/flutter_test.dart';
import 'package:hooks_riverpod/hooks_riverpod.dart';
import 'package:ruddr_flutter/src/app.dart';
import 'package:ruddr_flutter/src/backend/fake_backend.dart';
import 'package:ruddr_flutter/src/shell/rail_state.dart';

import '../phone/home_swipe_test.dart'
    show startOnHome, swipeAcross, tapView, viewShown;
import '../support/app.dart';
import '../support/captures.dart' show setDesktopDrawingSize;
import '../support/chat_filter.dart';
import '../support/chat_menu.dart' show showAgentsPage;
import '../support/fixtures.dart';
import '../support/motion.dart';
import 'projects_rail_test.dart' show viewLink;

// The list's filter narrows the list in Chats, and shows there alone
// (shell.md; the owner, 2026-12-22: "The chat groups config button make no
// sense on the projects tab"): going to Projects, it folds away where it
// stands, fading, as Bring in does beside +, and opens in again in Chats
// (motion.md, *Rail views*), on the desktop's rail, with the window's bar
// and without, and in the phone's app bar over Home (L512).

/// Starts the desktop with Design pages open, in a window with no bar of
/// its own over the rail, as a frame the system draws leaves it.
Future<void> showWithNoBar(WidgetTester tester) async {
  setDesktopDrawingSize(tester);
  await pumpApp(tester, backend: FakeBackend(chats: [ChatState.designPages]));
  await showChat(tester, ChatState.designPages.id);
  await settle(tester);
}

/// Starts the desktop with Design pages open, the window's bar over the
/// rail.
Future<void> showWithBar(WidgetTester tester) => showAgentsPage(
  tester,
  FakeBackend(chats: [ChatState.designPages]),
  chat: ChatState.designPages.id,
);

void main() {
  group(
    "Given Design pages open on the desktop, the window's bar over the rail,",
    () {
      testWidgets("when Projects is clicked and motion.md's limit passes, "
          "then the rail's head holds no filter.", (tester) async {
        await showWithBar(tester);

        await tester.tap(viewLink('Projects'));
        await settle(tester);

        expect(filterButton, findsNothing);
      });

      testWidgets(
        'when Projects is clicked and half a short motion passes, '
        'then the filter is folding away where it stands, part of its width left, fading.',
        (tester) async {
          await showWithBar(tester);
          final whole = tester.getSize(filterButton).width;

          await tester.tap(viewLink('Projects'));
          await tester.pump();
          await tester.pump(midMotion);

          final left = uncutOf(
            tester,
            filterButton,
          ).intersect(tester.getRect(filterButton)).width;
          final shown = drawnOpacityOf(tester, filterButton);
          expect(
            (folding: left > 0 && left < whole, fading: shown > 0 && shown < 1),
            (folding: true, fading: true),
          );
        },
      );

      testWidgets(
        "when Projects is clicked, then Chats, and motion.md's limit passes, "
        'then the filter is back in its place, whole.',
        (tester) async {
          await showWithBar(tester);
          final stood = tester.getRect(filterButton);
          await tester.tap(viewLink('Projects'));
          await settle(tester);

          await tester.tap(viewLink('Chats'));
          await settle(tester);

          expect(tester.getRect(filterButton), stood);
        },
      );
    },
  );

  testWidgets(
    "Given Design pages open on the desktop, the filter's popover open, "
    'when kestrel opens in Projects with no click outside the popover, as a note kept from the keyboard opens its project, '
    'then the popover closes.',
    (tester) async {
      await showWithBar(tester);
      await openFilter(tester);

      ProviderScope.containerOf(
        tester.element(find.byType(RuddrApp)),
      ).read(railProvider.notifier).openProject(Projects.kestrel.id);
      await settle(tester);

      expect(filterPanel, findsNothing);
    },
  );

  group(
    'Given Design pages open on the desktop, with no bar of the window over the rail,',
    () {
      testWidgets("when Projects is clicked and motion.md's limit passes, "
          'then the head holds no filter, and + stays where it stood.', (
        tester,
      ) async {
        await showWithNoBar(tester);
        final plus = tester.getRect(plusButton);

        await tester.tap(viewLink('Projects'));
        await settle(tester);

        expect(
          (
            filters: filterButton.evaluate().length,
            plus: tester.getRect(plusButton),
          ),
          (filters: 0, plus: plus),
        );
      });

      testWidgets(
        "when Projects is clicked, then Chats, and motion.md's limit passes, "
        'then the filter is back before Bring in, whole.',
        (tester) async {
          await showWithNoBar(tester);
          final stood = tester.getRect(filterButton);
          await tester.tap(viewLink('Projects'));
          await settle(tester);

          await tester.tap(viewLink('Chats'));
          await settle(tester);

          expect(tester.getRect(filterButton), stood);
        },
      );
    },
  );

  testWidgets("Given the phone's Home on All, "
      "when Projects is tapped and motion.md's limit passes, "
      'then its app bar holds no filter, and + stays where it stood.', (
    tester,
  ) async {
    await startOnHome(tester);
    final plus = tester.getRect(plusButton);

    await tapView(tester, 'Projects');

    expect(
      (
        filters: filterButton.evaluate().length,
        plus: tester.getRect(plusButton),
      ),
      (filters: 0, plus: plus),
    );
  });

  testWidgets("Given the phone's Home on Focus, "
      'when its list is swiped left past half the screen, '
      'then Home shows Projects, its app bar holding no filter.', (
    tester,
  ) async {
    await startOnHome(tester);
    await tapView(tester, 'Focus');

    await swipeAcross(tester, -.7);

    expect(
      (view: viewShown(tester), filters: filterButton.evaluate().length),
      (view: 'Projects', filters: 0),
    );
  });

  testWidgets(
    "Given the phone's Home on Projects, "
    'when its list is swiped right past half the screen, '
    'then Home shows Focus, its app bar holding the filter where it stood in Chats.',
    (tester) async {
      await startOnHome(tester);
      final stood = tester.getRect(filterButton);
      await tapView(tester, 'Projects');

      await swipeAcross(tester, .7);

      expect(
        (view: viewShown(tester), filter: tester.getRect(filterButton)),
        (view: 'Focus', filter: stood),
      );
    },
  );
}
