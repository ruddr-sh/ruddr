import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_flutter/src/backend/fake_backend.dart';
import 'package:ruddr_flutter/src/shell/margin.dart';
import 'package:ruddr_flutter/src/shell/thread_row.dart' show ThreadRow;
import 'package:ruddr_flutter/src/widgets/popover.dart' show SheetTitle;

import '../support/app.dart' show showChat;
import '../support/decision_panel.dart' show wordsIn;
import '../support/page_fixtures.dart';
import '../support/pages.dart';
import '../support/same_threads.dart';
import '../support/semantics.dart';
import 'page_notes_test.dart' show inSheet;

// The phone's sheet's list under its filter, Open, Resolved and All, as the
// margin's (patches/c6; A500): on Open each time the sheet comes up, kept as
// you go into a thread and back, and over its rows as they scroll.

/// Two threads on the page, the first resolved.
const two = <Same>[
  (words: 'Round the corners.', stands: Stands.resolved),
  (words: 'Keep the dates short.', stands: Stands.answered),
];

/// Thirty threads on the page, all open.
final thirty = <Same>[
  for (var number = 1; number <= 30; number++)
    (words: 'Question $number.', stands: Stands.answered),
];

/// Opens the decisions page with [threads] on the phone from its card, and
/// taps Threads in its bar.
Future<FakeBackend> openOnPhone(WidgetTester tester, List<Same> threads) async {
  final backend = pageWith(threads);
  await startPhoneWithPage(tester, backend, pageWebWith(threads));
  await showChat(tester, PagesPage.chat.id);
  await tester.tap(find.text('Open page'));
  await letPageSettle(tester);
  await openThreads(tester);
  return backend;
}

/// Taps [filter] over the sheet's list, and waits out what that moves.
Future<void> choose(WidgetTester tester, ThreadsFilter filter) async {
  await tester.tap(inSheet(find.text(filter.label)));
  await letPageSettle(tester);
}

/// The words of the threads the sheet lists, from its top down.
String rowsShown(WidgetTester tester) => [
  for (final row in tester.widgetList<ThreadRow>(
    inSheet(find.byType(ThreadRow)),
  ))
    row.text,
].join(' / ');

void main() {
  readsSemantics();

  testWidgets(
    'Given the decisions page on the phone with one thread open and one resolved, its Threads up, '
    'when Resolved is tapped, '
    'then the resolved one shows alone, the count still of the one open.',
    (tester) async {
      await openOnPhone(tester, two);

      await choose(tester, ThreadsFilter.resolved);

      expect(
        (
          rows: rowsShown(tester),
          title: wordsIn(tester, inSheet(find.byType(SheetTitle))).first,
        ),
        (rows: 'Round the corners.', title: 'Threads  1'),
      );
    },
  );

  testWidgets(
    'Given the decisions page on the phone with one thread open and one resolved, its Threads up, '
    'when All is tapped, '
    'then both show, the open one first, as the page orders them.',
    (tester) async {
      await openOnPhone(tester, two);

      await choose(tester, ThreadsFilter.all);

      expect(rowsShown(tester), 'Keep the dates short. / Round the corners.');
    },
  );

  testWidgets(
    'Given the decisions page on the phone with thirty threads, none resolved, its Threads up, '
    'when Resolved is tapped, '
    'then the sheet says none is.',
    (tester) async {
      await openOnPhone(tester, thirty);

      await choose(tester, ThreadsFilter.resolved);

      expect(inSheet(find.text(noResolvedThreads)), findsOneWidget);
    },
  );

  testWidgets(
    'Given the decisions page on the phone with one thread open and one resolved, its Threads up on Resolved, '
    'when the thread is opened and ‹ Threads tapped, '
    'then the list is still on Resolved.',
    (tester) async {
      await openOnPhone(tester, two);
      await choose(tester, ThreadsFilter.resolved);

      await tester.tap(inSheet(find.text('Round the corners.')));
      await letPageSettle(tester);
      await backToTheList(tester);

      expect(rowsShown(tester), 'Round the corners.');
    },
  );

  testWidgets(
    'Given the decisions page on the phone with one thread open and one resolved, its Threads up on Resolved, '
    'when the sheet is put away and Threads tapped again, '
    'then the list is on Open.',
    (tester) async {
      await openOnPhone(tester, two);
      await choose(tester, ThreadsFilter.resolved);

      await tester.binding.handlePopRoute();
      await letPageSettle(tester);
      await openThreads(tester);

      expect(rowsShown(tester), 'Keep the dates short.');
    },
  );

  testWidgets(
    'Given the decisions page on the phone with thirty threads, its Threads up, '
    'when its list is scrolled to its foot, '
    'then its title and its filter stand where they stood.',
    (tester) async {
      await openOnPhone(tester, thirty);
      ({double title, double filter}) heads() => (
        title: tester.getTopLeft(inSheet(find.byType(SheetTitle))).dy,
        filter: tester.getTopLeft(inSheet(find.byType(ThreadsFilterTabs))).dy,
      );
      final stood = heads();
      final list = tester
          .state<ScrollableState>(inSheet(find.byType(Scrollable)).first)
          .position;

      list.jumpTo(list.maxScrollExtent);
      await letPageSettle(tester);

      expect(
        (scrolled: list.pixels > 0, heads: heads()),
        (scrolled: true, heads: stood),
      );
    },
  );
}
