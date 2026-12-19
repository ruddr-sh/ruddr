import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_flutter/src/backend/fake_backend.dart';
import 'package:ruddr_flutter/src/model/page.dart';
import 'package:ruddr_flutter/src/model/quoted_words.dart';
import 'package:ruddr_flutter/src/shell/decision_thread.dart' show CardOn;
import 'package:ruddr_flutter/src/shell/page_web.dart';

import '../support/page_fixtures.dart';
import '../support/pages.dart';
import '../support/semantics.dart';
import 'page_margin_test.dart'
    show endsBeside, lineOf, n1Card, n1Rule, newNoteCard, onScreen, webWith;
import 'page_pane_test.dart' show sendNote;

// A note on words you selected on a page (docs.md, *A note on words*;
// design page 73's #words-c), as the window holds it: its card's head
// quotes them, its box asks for your note on them, the page marks them in
// the ring's place and follows them, its line leads to them, and the other
// cards fold while you write. The page's own half, the chip and the marks,
// is page_words_test's.

/// "the App tab", in the rule "Try it opens that option in the App tab, at
/// the bar's state, screen and theme.", where they start in it.
const appTab = QuotedWords(
  text: 'the App tab',
  start: 'Try it opens that option in '.length,
);

/// Where "the App tab" stands in the page's window, on n1's rule.
final appTabRect = Rect.fromLTWH(300, n1Rule.top, 80, n1Rule.height);

/// The page's note on "the App tab" in the rule, by its Note chip or a
/// Ctrl-click inside the words.
PageNoteClick appTabNoted() => PageNoteClick(
  path: PagesPage.rulePath,
  tag: 'li',
  text: PagesPage.ruleText,
  rect: appTabRect,
  viewport: const Size(904, 720),
  address: '#d-card',
  name: 'From the card',
  words: appTab,
);

/// What [finder] finds in the new note's card.
Finder inNewNote(Finder finder) =>
    find.descendant(of: newNoteCard, matching: finder);

void main() {
  readsSemantics();

  group(
    "Given v1 given the window, its threads beside it, n1's card open whole beside its rule, Try it opens that option in the App tab, 420 points down the page's window,",
    () {
      late FakeBackend backend;
      late FakePageWeb web;

      setUp(() {
        backend = PagesPage.backend(
          row: PagesPage.page.copyWith(seenVersion: 1),
          view: PagesPage.v1TwoNotes,
          questions: [PagesPage.p9],
        );
        web = webWith();
      });

      Future<void> showWithN1Open(WidgetTester tester) async {
        await startWithPage(tester, backend, web);
        await openPageExpanded(tester);
        await openThreads(tester);
        await tester.tap(n1Card);
        await letPageSettle(tester);
      }

      group(
        'when the page tells a note on the words "the App tab" in the rule,',
        () {
          Future<void> noteOnWords(WidgetTester tester) async {
            await showWithN1Open(tester);
            web.shown.tell(appTabNoted());
            await letPageSettle(tester);
          }

          testWidgets('then a new note opens, its head quoting the words.', (
            tester,
          ) async {
            await noteOnWords(tester);

            expect(
              inNewNote(
                find.textContaining('On “the App tab”', findRichText: true),
              ),
              findsOneWidget,
            );
          });

          testWidgets('then its box asks for your note on these words.', (
            tester,
          ) async {
            await noteOnWords(tester);

            expect(
              inNewNote(find.text('Your note on these words…')),
              findsOneWidget,
            );
          });

          testWidgets("then the page marks the words in the rule's ring.", (
            tester,
          ) async {
            await noteOnWords(tester);

            final layer = web.shown.layers.last;
            expect(
              (layer.ring, layer.ringWords),
              ((path: PagesPage.rulePath, text: PagesPage.ruleText), appTab),
            );
          });

          testWidgets('then the page follows the words.', (tester) async {
            await noteOnWords(tester);

            expect(
              (web.shown.anchors.last, web.shown.anchoredWords.last),
              (PagesPage.rulePath, appTab),
            );
          });

          testWidgets('then a line goes from the new note to the words.', (
            tester,
          ) async {
            await noteOnWords(tester);

            expect(
              lineOf(tester)?.end,
              endsBeside(onScreen(tester, appTabRect)),
            );
          });

          testWidgets(
            "then n1's card folds while you write, no card showing whole.",
            (tester) async {
              await noteOnWords(tester);

              expect(inPage(find.text('Reply…')), findsNothing);
            },
          );
        },
      );

      group(
        'when the page tells a note on the words "the App tab" in the rule, '
        'and "Does it keep its tab?" is sent,',
        () {
          Future<void> sendOnWords(WidgetTester tester) async {
            await showWithN1Open(tester);
            web.shown.tell(appTabNoted());
            await letPageSettle(tester);
            await sendNote(tester, 'Does it keep its tab?');
          }

          testWidgets(
            'then the server takes your note on the rule, on the words.',
            (tester) async {
              await sendOnWords(tester);

              final (_, entry) = backend.pageNotes.single;
              expect(
                (entry.kind, entry.path, entry.text, entry.quoted, entry.words),
                (
                  PageEntryKind.note,
                  PagesPage.rulePath,
                  PagesPage.ruleText,
                  appTab,
                  'Does it keep its tab?',
                ),
              );
            },
          );

          testWidgets("then its card's head quotes the words.", (tester) async {
            await sendOnWords(tester);

            expect(
              inPage(
                find.descendant(
                  of: find.byType(CardOn),
                  matching: find.textContaining(
                    'On “the App tab”',
                    findRichText: true,
                  ),
                ),
              ),
              findsOneWidget,
            );
          });

          testWidgets('then the page still marks the words, its card open.', (
            tester,
          ) async {
            await sendOnWords(tester);

            expect(web.shown.layers.last.ringWords, appTab);
          });
        },
      );
    },
  );
}
