import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_flutter/src/backend/fake_backend.dart';
import 'package:ruddr_flutter/src/shell/chat_threads.dart' show ThreadCard;
import 'package:ruddr_flutter/src/shell/margin.dart';
import 'package:ruddr_flutter/src/shell/page_pane.dart' show NoteCard;

import '../phone/files_test.dart' show inFileScreen, showFilesOnPhone;
import '../support/app.dart' show showChat;
import '../support/decision_panel.dart' show wordsIn;
import '../support/files_fixtures.dart';
import '../support/keys.dart' show findTip;
import '../support/page_fixtures.dart';
import '../support/pages.dart';
import '../support/same_threads.dart';
import '../support/semantics.dart';
import 'files_test.dart' show showKestrelFiles, socketPathRows;

// A file's threads stand as a page's do (AGENTS.md, Code, one core; A498):
// from the same threads, Files' margin says what a page's margin says, and
// the phone's sheet over a file what it says over a page, in the same order
// and with the same count; but for words of yours that didn't go, which a
// page keeps for Send notes and a file's thread has back from the server.

/// Five threads down a page, or down a file: one its agent answered, one it
/// hasn't yet, one you resolve as its last act, one whose last words didn't
/// go, and one resolved.
const five = <Same>[
  (words: 'Which chats wait on you?', stands: Stands.waiting),
  (words: 'Keep the dates short.', stands: Stands.answered),
  (words: 'The bar jumps as it opens.', stands: Stands.answered),
  (words: 'Say who is typing.', stands: Stands.notSent),
  (words: 'Round the corners.', stands: Stands.resolved),
];

/// What the phone's sheet says over [five] then, the third's Resolve on its
/// way past its wait: its title and its count, its rows under Open, then
/// under Resolved; the [fourth]'s words standing so.
String onThePhone({required String fourth}) =>
    'Threads  3 / '
    'Open Resolved All / '
    'Which chats wait on you? 1 reply / '
    'Keep the dates short. / '
    'Say who is typing. $fourth / '
    'Resolved: / '
    'The bar jumps as it opens. On its way / '
    'Round the corners. 1 reply';

/// What a margin says beside [five] then, under Open and under Resolved, the
/// fourth's words standing so.
String onTheDesktop({required String fourth}) =>
    'Threads 3 / '
    'Open Resolved All / '
    'Which chats wait on you? / '
    'Keep the dates short. / '
    'Say who is typing. $fourth / '
    'Resolved: / '
    'The bar jumps as it opens. On its way / '
    'Round the corners.';

/// Resolves [five]'s third from the phone's sheet, as its list shows, and
/// says what the sheet reads once the act is past its wait.
Future<String> sheetSaid(WidgetTester tester, FakeBackend backend) async {
  await tester.tap(fileThreadRow(five[2].words));
  await letPageSettle(tester);
  await resolveLate(tester, backend, anySheet);
  Finder within(Finder finder) =>
      find.descendant(of: anySheet, matching: finder);
  final title = wordsIn(tester, anySheet).first;
  final tabs = wordsIn(
    tester,
    within(find.byType(ThreadsFilterTabs)),
  ).join(' ');
  final open = rowsSaid(tester);
  await tester.tap(within(find.text(ThreadsFilter.resolved.label)));
  await letPageSettle(tester);
  return [title, tabs, ...open, 'Resolved:', ...rowsSaid(tester)].join(' / ');
}

/// Resolves [five]'s third from its card in [margin], and says what the
/// margin reads once the act is past its wait, under Open, then Resolved.
Future<String> marginSaid(
  WidgetTester tester,
  FakeBackend backend,
  Finder margin,
) async {
  Finder within(Finder finder) => find.descendant(of: margin, matching: finder);
  final third = within(
    find.ancestor(
      of: find.text(five[2].words),
      matching: find.byWidgetPredicate(
        (widget) => widget is ThreadCard || widget is NoteCard,
      ),
    ),
  );
  await tester.tap(third);
  await letPageSettle(tester);
  await resolveLate(tester, backend, third);
  final head = wordsIn(tester, within(find.byType(MarginHead))).join(' ');
  final tabs = wordsIn(
    tester,
    within(find.byType(ThreadsFilterTabs)),
  ).join(' ');
  final open = cardsSaid(tester, margin);
  await tester.tap(within(find.text(ThreadsFilter.resolved.label)));
  await letPageSettle(tester);
  return [
    head,
    tabs,
    ...open,
    'Resolved:',
    ...cardsSaid(tester, margin),
  ].join(' / ');
}

void main() {
  readsSemantics();

  testWidgets(
    'Given five threads on a page and the same five on a file, one answered, two not yet, one with words not sent and one resolved, '
    "when each one's Threads is opened in the phone's sheet and the third is resolved there, the server silent past its wait, "
    "then both say the same words, in the same order, with the same count, but that the fourth's wait for Send notes on the page and are Not sent on the file.",
    (tester) async {
      final page = pageWith(five);
      await startPhoneWithPage(tester, page, pageWebWith(five));
      await showChat(tester, PagesPage.chat.id);
      await tester.tap(find.text('Open page'));
      await letPageSettle(tester);
      await openThreads(tester);
      final overPage = await sheetSaid(tester, page);

      await tester.pumpWidget(const SizedBox());
      final file = fileWith(five);
      await showFilesOnPhone(tester, file);
      await openInTree(tester, socketPathRows);
      await tester.tap(inFileScreen(findTip('Threads')));
      await letPageSettle(tester);
      final overFile = await sheetSaid(tester, file);

      expect(
        (page: overPage, file: overFile),
        (
          page: onThePhone(fourth: 'Waits for Send notes'),
          file: onThePhone(fourth: 'Not sent'),
        ),
      );
    },
  );

  testWidgets(
    'Given five threads on a page and the same five on a file, one answered, two not yet, one with words not sent and one resolved, '
    "when each one's margin stands on the desktop and the third is resolved there, the server silent past its wait, "
    "then both say the same words, in the same order, with the same count, but that the fourth's wait for Send notes on the page and are Not sent on the file.",
    (tester) async {
      final page = pageWith(five);
      await startWithPage(tester, page, pageWebWith(five));
      await openPageExpanded(tester);
      await openThreads(tester);
      final besidePage = await marginSaid(tester, page, theMargin);

      await tester.pumpWidget(const SizedBox());
      final file = fileWith(five);
      await showKestrelFiles(tester, file);
      await openInTree(tester, socketPathRows);
      final besideFile = await marginSaid(tester, file, filesMargin);

      expect(
        (page: besidePage, file: besideFile),
        (
          page: onTheDesktop(fourth: 'Waits for Send notes'),
          file: onTheDesktop(fourth: 'Not sent'),
        ),
      );
    },
  );
}
