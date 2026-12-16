import 'package:flutter/gestures.dart' show PointerDeviceKind;
import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_flutter/src/backend/fake_backend.dart';
import 'package:ruddr_flutter/src/shell/decisions_state.dart';
import 'package:ruddr_flutter/src/shell/page_web.dart' show pageWebProvider;
import 'package:ruddr_flutter/src/shell/read_selection.dart' show SelectionMenu;
import 'package:ruddr_flutter/src/shell/whats_new.dart';
import 'package:ruddr_flutter/src/widgets/popover.dart' show MenuPanel;

import '../support/calls.dart' show containerOf;
import '../support/changes_fixtures.dart';
import '../support/motion.dart';
import '../support/page_fixtures.dart';
import '../support/pages.dart';
import '../support/selection.dart';
import '../support/state_page_fixtures.dart';
import '../support/state_strip.dart';
import '../support/thread_fixtures.dart';
import '../support/threads.dart';
import 'copy_test.dart' show pressCopy;
import 'page_margin_test.dart' show webWith;
import 'page_notes_test.dart' show waitingBackend, wordsIn;
import 'state_list_test.dart' show openSyncV2;
import 'team_lines_test.dart' show clipboardOf;
import 'whats_new_test.dart' show startWith;

/// The first change What's new shows after the Reopen that brought 5ecfe92.
final firstChange = find.descendant(
  of: find.byType(WhatsNewSheet),
  matching: find.text(PageChanges.bold.text),
);

/// The foot of What's new that opens Changes.
final allChanges = find.descendant(
  of: find.byType(WhatsNewSheet),
  matching: find.text('All changes'),
);

void main() {
  group('Given the app starting after the Reopen that brought 5ecfe92, '
      "What's new over the window,", () {
    testWidgets(
      'when a drag runs across its first change and Ctrl+C is pressed, '
      'then the clipboard holds the change.',
      (tester) async {
        await startWith(tester, PageChanges.afterReopen);
        final copied = clipboardOf(tester);

        await dragAcross(tester, from: firstChange, to: firstChange);
        await pressCopy(tester);

        expect(copied, [PageChanges.bold.text]);
      },
    );

    testWidgets(
      "when a drag runs across its first change on into the sheet's right margin and Ctrl+C is pressed, "
      'then the clipboard holds the change alone, with no line break after it.',
      (tester) async {
        await startWith(tester, PageChanges.afterReopen);
        final copied = clipboardOf(tester);
        final line = tester.getRect(firstChange);
        final margin = tester.getRect(find.byType(WhatsNewSheet)).right - 8;

        final mouse = await tester.startGesture(
          line.centerLeft + const Offset(1, 0),
          kind: PointerDeviceKind.mouse,
        );
        await tester.pump();
        await mouse.moveTo(Offset(margin, line.center.dy));
        await tester.pump();
        await mouse.up();
        await tester.pump();
        await pressCopy(tester);

        expect(copied, [PageChanges.bold.text]);
      },
    );

    testWidgets(
      'when its first change is selected and Copy clicked in its menu, '
      'then the clipboard holds the change.',
      (tester) async {
        await startWith(tester, PageChanges.afterReopen);
        final copied = clipboardOf(tester);

        await dragAcross(tester, from: firstChange, to: firstChange);
        await rightClick(tester, firstChange);
        await tester.tap(inMenu('Copy'));
        await tester.pump();

        expect(copied, [PageChanges.bold.text]);
      },
    );

    testWidgets(
      'when its first change is selected and right-clicked in its middle, '
      'then its menu stands with its corner where the pointer is.',
      (tester) async {
        await startWith(tester, PageChanges.afterReopen);

        await dragAcross(tester, from: firstChange, to: firstChange);
        await rightClick(tester, firstChange);

        expect(
          tester.getTopLeft(
            find.descendant(
              of: find.byType(SelectionMenu),
              matching: find.byType(MenuPanel),
            ),
          ),
          offsetMoreOrLessEquals(tester.getCenter(firstChange), epsilon: .5),
        );
      },
    );

    testWidgets(
      'when its first change is selected and Search clicked in its menu, '
      "then the panel holds a live page of Google's results for the change.",
      (tester) async {
        await startWith(
          tester,
          PageChanges.afterReopen,
          overrides: [pageWebProvider.overrideWithValue(FakePageWeb())],
        );

        await dragAcross(tester, from: firstChange, to: firstChange);
        await rightClick(tester, firstChange);
        await tester.tap(inMenu('Search'));
        await settle(tester);

        expect(
          containerOf(tester).read(sidePanelProvider).webPage,
          Uri.parse(
            'https://www.google.com/search?q='
            '${Uri.encodeQueryComponent(PageChanges.bold.text)}',
          ),
        );
      },
    );

    testWidgets(
      'when a drag starts on All changes and runs up across its first change, '
      'and Ctrl+C is pressed, '
      'then the clipboard holds nothing.',
      (tester) async {
        await startWith(tester, PageChanges.afterReopen);
        final copied = clipboardOf(tester);

        await dragAcross(tester, from: allChanges, to: firstChange);
        await pressCopy(tester);

        expect(copied, isEmpty);
      },
    );

    testWidgets('when its first change is selected and All changes clicked, '
        'then Changes shows in its place.', (tester) async {
      await startWith(tester, PageChanges.afterReopen);

      await dragAcross(tester, from: firstChange, to: firstChange);
      await tester.tap(allChanges);
      await settle(tester);

      expect(
        find.descendant(
          of: find.byType(WhatsNewSheet),
          matching: find.text('Changes'),
        ),
        findsOneWidget,
      );
    });
  });

  group('Given Design pages with its threads, '
      'A context with no window whole in the Threads panel,', () {
    late FakeBackend backend;

    setUp(() => backend = Threaded.backend());

    testWidgets(
      'when a drag runs across your "Good. And the phone?" and Ctrl+C is pressed, '
      'then the clipboard holds your message.',
      (tester) async {
        await startThreaded(tester, backend);
        await tapThenSettle(tester, pillOf(Threaded.context));
        final yours = find.descendant(
          of: cardOf(Threaded.context),
          matching: find.text('Good. And the phone?', findRichText: true),
        );
        final copied = clipboardOf(tester);

        await dragAcross(tester, from: yours, to: yours);
        await pressCopy(tester);

        expect(copied, ['Good. And the phone?']);
      },
    );
  });

  group(
    'Given Sync v2 working alone, coming back, read at 16:30, its state open,',
    () {
      late FakeBackend backend;

      setUp(() => backend = StatePage.backend(chats: StatePage.alone));

      testWidgets(
        'when a drag runs from "3 new since you read it at 16:30" down across Conflict resolution\'s title, '
        'and Ctrl+C is pressed, '
        'then the clipboard holds the line and the item\'s row.',
        (tester) async {
          await openSyncV2(tester, backend);
          final copied = clipboardOf(tester);

          await dragAcross(
            tester,
            from: inState(find.text('3 new since you read it at 16:30')),
            to: inState(find.text('Conflict resolution')),
          );
          await pressCopy(tester);

          expect(copied, [
            '3 new since you read it at 16:30\nConflict resolution',
          ]);
        },
      );

      testWidgets(
        "when a drag starts on Conflict resolution's row and runs down across Batch uploads', "
        'and Ctrl+C is pressed, '
        'then the clipboard holds nothing.',
        (tester) async {
          await openSyncV2(tester, backend);
          final copied = clipboardOf(tester);

          await dragAcross(
            tester,
            from: inState(find.text('Conflict resolution')),
            to: inState(find.text('Batch uploads')),
          );
          await pressCopy(tester);

          expect(copied, isEmpty);
        },
      );
    },
  );

  group(
    'Given Design pages holding the decisions page, its P9 waiting on you, its Pages open,',
    () {
      late FakeBackend backend;

      setUp(() => backend = KestrelPages.backend());

      testWidgets(
        "when a drag runs from Waiting on you's head across the decisions page's title, "
        'and Ctrl+C is pressed, '
        'then the clipboard holds the head, its count and the title.',
        (tester) async {
          await startWithPage(tester, backend, FakePageWeb());
          await openPages(tester);
          final copied = clipboardOf(tester);

          await dragAcross(
            tester,
            from: find.descendant(
              of: pagesList,
              matching: find.text('WAITING ON YOU'),
            ),
            to: find.descendant(
              of: pagesList,
              matching: find.text('Decisions page · v2 · 1 question'),
            ),
          );
          await pressCopy(tester);

          expect(copied, [
            'WAITING ON YOU 1\nDecisions page · v2 · 1 question',
          ]);
        },
      );
    },
  );

  group('Given the decisions page beside Design pages, '
      'n4 whole in its margin, given the window,', () {
    late FakeBackend backend;

    setUp(() => backend = waitingBackend());

    testWidgets("when a drag runs across n4's words and Ctrl+C is pressed, "
        'then the clipboard holds them.', (tester) async {
      await startWithPage(tester, backend, webWith());
      await openPageExpanded(tester, shows: const PageNoteShows('n4'));
      final words = wordsIn(PagesPage.n4.words!);
      final copied = clipboardOf(tester);

      await dragAcross(tester, from: words, to: words);
      await pressCopy(tester);

      expect(copied, [PagesPage.n4.words]);
    });
  });
}
