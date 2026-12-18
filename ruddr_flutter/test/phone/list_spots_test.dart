import 'package:flutter/widgets.dart' show EditableText;
import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_flutter/src/model/chat.dart' show ChatId;
import 'package:ruddr_flutter/src/phone/code_screen.dart' show ChatCodeScreen;
import 'package:ruddr_flutter/src/phone/page_screen.dart'
    show DecisionsScreen, PagesScreen;
import 'package:ruddr_flutter/src/phone/threads_screen.dart' show ThreadsScreen;
import 'package:ruddr_flutter/src/shell/chat_threads.dart' show ThreadsFind;
import 'package:ruddr_flutter/src/shell/decisions_state.dart' show PanelKind;

import '../support/app.dart';
import '../support/list_spots_fixtures.dart';
import '../support/motion.dart';
import '../support/pages.dart';
import '../support/work_fixtures.dart';
import 'chat_head_test.dart' show onScreen;
import 'code_door_test.dart' show showCodesFiles;
import 'threads_test.dart' show pressBack;

// Each chat keeps where its lists stand on the phone too (A344): its
// Pages, Decisions, Threads and Code's Files each come back where you left
// them as its door brings them over the chat again, whatever you scrolled
// meanwhile in another chat's.

/// Shows [chat] and taps its doors row's [kind].
Future<void> openThrough(
  WidgetTester tester,
  ChatId chat,
  PanelKind kind,
) async {
  await showChat(tester, chat);
  await settle(tester);
  await tester.tap(onScreen(doorTo(kind)));
  await letPageSettle(tester);
}

/// Scrolls the list [list] finds down by [by], and lets it come to rest.
Future<void> scrollList(WidgetTester tester, Finder list, double by) async {
  await tester.drag(list, Offset(0, -by));
  await settle(tester);
}

void main() {
  group(
    'Given Design pages and Brief in kestrel on the phone, each with 40 pages, 40 decisions and 40 threads, and 40 files more at the top of the worktree both work in,',
    () {
      Future<void> start(WidgetTester tester) =>
          startOnKestrelPhone(tester, LongLists.backend());

      testWidgets(
        "when Design pages' Pages has its 35 more opened, is scrolled down and left, Brief's has its 35 more opened, is scrolled further and left, and Design pages' Pages opened again, "
        'then they stand where you left them.',
        (tester) async {
          final screen = find.byType(PagesScreen);
          final pages = listUnder(screen);
          await start(tester);
          await openThrough(tester, CodeWork.designPages.id, PanelKind.pages);
          await tapAndSettle(tester, screen, '35 more');
          await scrollList(tester, pages, 300);
          final left = standsAt(tester, pages);
          await pressBack(tester);

          await openThrough(tester, CodeWork.brief.id, PanelKind.pages);
          await tapAndSettle(tester, screen, '35 more');
          await scrollList(tester, pages, 600);
          await pressBack(tester);
          await openThrough(tester, CodeWork.designPages.id, PanelKind.pages);

          expect(
            (at: standsAt(tester, pages), scrolled: left > 0),
            (at: left, scrolled: true),
          );
        },
      );

      testWidgets(
        "when Design pages' Decisions is scrolled down and left, Brief's scrolled further and left, and Design pages' Decisions opened again, "
        'then they stand where you left them.',
        (tester) async {
          final decisions = listUnder(find.byType(DecisionsScreen));
          await start(tester);
          await openThrough(
            tester,
            CodeWork.designPages.id,
            PanelKind.decisions,
          );
          await scrollList(tester, decisions, 300);
          final left = standsAt(tester, decisions);
          await pressBack(tester);

          await openThrough(tester, CodeWork.brief.id, PanelKind.decisions);
          await scrollList(tester, decisions, 600);
          await pressBack(tester);
          await openThrough(
            tester,
            CodeWork.designPages.id,
            PanelKind.decisions,
          );

          expect(
            (at: standsAt(tester, decisions), scrolled: left > 0),
            (at: left, scrolled: true),
          );
        },
      );

      testWidgets(
        "when Design pages' Threads is scrolled down and left, Brief's scrolled further and left, and Design pages' Threads opened again, "
        'then they stand where you left them.',
        (tester) async {
          final threads = listUnder(find.byType(ThreadsScreen));
          await start(tester);
          await openThrough(tester, CodeWork.designPages.id, PanelKind.threads);
          await scrollList(tester, threads, 300);
          final left = standsAt(tester, threads);
          await pressBack(tester);

          await openThrough(tester, CodeWork.brief.id, PanelKind.threads);
          await scrollList(tester, threads, 600);
          await pressBack(tester);
          await openThrough(tester, CodeWork.designPages.id, PanelKind.threads);

          expect(
            (at: standsAt(tester, threads), scrolled: left > 0),
            (at: left, scrolled: true),
          );
        },
      );

      // Find's list keeps no place: the place you left stands while it finds,
      // and its list comes back there as Find clears (A344's round 1).
      testWidgets(
        "when Design pages' Threads is scrolled down, then Part 40 typed in its Find and cleared, "
        'then they stand where you left them.',
        (tester) async {
          final screen = find.byType(ThreadsScreen);
          final threads = listUnder(screen);
          final findField = find.descendant(
            of: find.descendant(of: screen, matching: find.byType(ThreadsFind)),
            matching: find.byType(EditableText),
          );
          await start(tester);
          await openThrough(tester, CodeWork.designPages.id, PanelKind.threads);
          await scrollList(tester, threads, 300);
          final left = standsAt(tester, threads);

          await tester.enterText(findField, 'Part 40');
          await settle(tester);
          await tester.enterText(findField, '');
          await settle(tester);

          expect(
            (at: standsAt(tester, threads), scrolled: left > 0),
            (at: left, scrolled: true),
          );
        },
      );

      testWidgets(
        "when Design pages' Threads shows its resolved ones and is left, Brief's Threads opened and left, and Design pages' Threads opened again, "
        'then it still shows its resolved ones, none.',
        (tester) async {
          final screen = find.byType(ThreadsScreen);
          await start(tester);
          await openThrough(tester, CodeWork.designPages.id, PanelKind.threads);
          await tapAndSettle(tester, screen, 'Resolved');
          await pressBack(tester);

          await openThrough(tester, CodeWork.brief.id, PanelKind.threads);
          await pressBack(tester);
          await openThrough(tester, CodeWork.designPages.id, PanelKind.threads);

          expect(
            find.descendant(
              of: screen,
              matching: find.text('No resolved threads'),
            ),
            findsOneWidget,
          );
        },
      );

      testWidgets(
        "when Design pages' Code shows its Files, scrolled down and left, Brief's scrolled further and left, and Design pages' Code opened again on its Files, "
        'then its Files stand where you left them.',
        (tester) async {
          final files = listUnder(find.byType(ChatCodeScreen));
          await start(tester);
          await openThrough(tester, CodeWork.designPages.id, PanelKind.code);
          await showCodesFiles(tester);
          await scrollList(tester, files, 300);
          final left = standsAt(tester, files);
          await pressBack(tester);

          await openThrough(tester, CodeWork.brief.id, PanelKind.code);
          await showCodesFiles(tester);
          await scrollList(tester, files, 600);
          await pressBack(tester);
          await openThrough(tester, CodeWork.designPages.id, PanelKind.code);
          await showCodesFiles(tester);

          expect(
            (at: standsAt(tester, files), scrolled: left > 0),
            (at: left, scrolled: true),
          );
        },
      );
    },
  );
}
