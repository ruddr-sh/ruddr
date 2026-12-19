import 'package:flutter/gestures.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_flutter/src/backend/fake_backend.dart';
import 'package:ruddr_flutter/src/model/thread.dart' show YourMessage;
import 'package:ruddr_flutter/src/phone/decision_screen.dart'
    show DecisionScreen;
import 'package:ruddr_flutter/src/shell/chat_threads.dart' show ThreadWhole;
import 'package:ruddr_flutter/src/shell/decision_view.dart' show DecisionPane;
import 'package:ruddr_flutter/src/shell/decisions_state.dart';
import 'package:ruddr_flutter/src/shell/margin.dart';
import 'package:ruddr_flutter/src/theme/palette.dart';
import 'package:ruddr_flutter/src/widgets/glyph.dart';

import '../support/app.dart';
import '../support/decision_fixtures.dart';
import '../support/decision_panel.dart';
import '../support/fixtures.dart' show Projects;
import '../support/phone_decision.dart' show showPhoneDecision, wordsOnDecision;
import '../support/motion.dart';
import '../support/page_fixtures.dart';
import '../support/pages.dart';
import '../support/semantics.dart';
import '../support/system.dart';
import '../support/thread_fixtures.dart';
import '../support/threads.dart';
import 'copy_test.dart' show aMouse, click, copyOf, copyShown, pressCopy;
import 'page_margin_test.dart'
    show n1Card, n4Card, twoNotesBackend, unreadDot, webWith;
import 'team_lines_test.dart' show clipboardOf;
import 'thread_fold_test.dart' show besideTitle, n4Head;
import 'thread_foot_test.dart'
    show
        endsIn,
        n4Reply,
        n4Talk,
        n4TalkedBackend,
        scrollToFoot,
        scrollUpFromFoot,
        talkIn;

// A page's notes and a chat's threads share one card (threads.md, *One
// core*; A187): their messages are drawn and copied as the chat's, the
// card folds, focuses and resolves through the one piece, and its thread
// scrolls by the chat's rules, To the latest marking what came below.

/// [card]'s To the latest, by its double chevron.
Finder latestIn(Finder card) =>
    find.descendant(of: card, matching: findGlyph(Glyphs.chevronsDown));

/// How opaque [card]'s To the latest is drawn.
double latestShown(WidgetTester tester, Finder card) =>
    opacityOf(tester, latestIn(card));

/// How opaque the dot on [card]'s To the latest is drawn, through the
/// button's own fade.
double latestDotShown(WidgetTester tester, Finder card) {
  final accent = Palette.of(tester.element(latestIn(card))).accent;
  return opacityOf(
    tester,
    find.descendant(
      of: find.ancestor(of: latestIn(card), matching: find.byType(Stack)).first,
      matching: find.byWidgetPredicate(
        (widget) =>
            widget is Container &&
            widget.decoration is BoxDecoration &&
            (widget.decoration! as BoxDecoration).color == accent,
      ),
    ),
  );
}

/// The one card around a page's note's card, [card], as it reads to a
/// screen reader.
MarginThreadCard oneCardAround(WidgetTester tester, Finder card) =>
    tester.widget<MarginThreadCard>(
      find.ancestor(of: card, matching: find.byType(MarginThreadCard)).first,
    );

/// The one card in a chat's thread's card, [card].
MarginThreadCard oneCardIn(WidgetTester tester, Finder card) =>
    tester.widget<MarginThreadCard>(
      find.descendant(of: card, matching: find.byType(MarginThreadCard)),
    );

/// The words of n1's reply, in n1's card.
Finder get n1ReplyWords => find.descendant(
  of: n1Card,
  matching: find.textContaining(PagesPage.reply.words!),
);

/// Opens v1 given the window on [backend], its threads beside it, and
/// clicks n1's card whole.
Future<void> showN1Whole(WidgetTester tester, FakeBackend backend) async {
  await startWithPage(tester, backend, webWith());
  await openPageExpanded(tester);
  await openThreads(tester);
  await tester.tap(n1Card);
  await letPageSettle(tester);
}

/// Opens v1 given the window on [backend], n4 whole in its card.
Future<void> showN4Whole(WidgetTester tester, FakeBackend backend) async {
  await startWithPage(tester, backend, webWith());
  await openPageExpanded(tester, shows: const PageNoteShows('n4'));
}

/// The agent's reply in A context with no window's card that says [text].
Finder contextReply(String text) => find.ancestor(
  of: find.descendant(
    of: cardOf(Threaded.context),
    matching: find.textContaining(text),
  ),
  matching: find.byType(AgentNote),
);

void main() {
  readsSemantics();

  group(
    "Given v1 given the window, its threads beside it, and n1's card clicked whole,",
    () {
      late FakeBackend backend;

      setUp(() => backend = twoNotesBackend());

      testWidgets("when the pointer rests over its agent's reply, "
          "then the reply's Copy shows.", (tester) async {
        await showN1Whole(tester, backend);
        final mouse = await aMouse(tester);

        await mouse.moveTo(tester.getCenter(n1ReplyWords));
        await settle(tester);

        expect(copyShown(tester, copyOf(PagesPage.reply.words!)), 1);
      });

      testWidgets("when you click its agent's reply's Copy, "
          'then the clipboard holds the reply as written.', (tester) async {
        await showN1Whole(tester, backend);
        final copied = clipboardOf(tester);
        final mouse = await aMouse(tester);

        await mouse.moveTo(tester.getCenter(n1ReplyWords));
        await settle(tester);
        await click(tester, mouse, copyOf(PagesPage.reply.words!));
        await settle(tester);

        expect(copied, [PagesPage.reply.words]);
      });

      testWidgets(
        "when you select its agent's reply from its start to its end and press Ctrl+C, "
        'then the clipboard holds the reply.',
        (tester) async {
          await showN1Whole(tester, backend);
          final copied = clipboardOf(tester);

          final words = tester.getRect(n1ReplyWords);
          final drag = await tester.startGesture(
            words.topLeft + const Offset(1, 4),
            kind: PointerDeviceKind.mouse,
          );
          await tester.pump();
          await drag.moveTo(words.bottomRight - const Offset(1, 4));
          await tester.pump();
          await drag.up();
          await tester.pump();
          await pressCopy(tester);

          expect(copied, [PagesPage.reply.words]);
        },
      );
    },
  );

  group(
    "Given v1 given the window, its threads beside it, and n4's card at its line,",
    () {
      late FakeBackend backend;

      setUp(() => backend = twoNotesBackend());

      Future<void> show(WidgetTester tester) async {
        await startWithPage(tester, backend, webWith());
        await openPageExpanded(tester);
        await openThreads(tester);
      }

      testWidgets("when n4's card is clicked, "
          'then the one card shows it whole, taller, Resolve on its head.', (
        tester,
      ) async {
        await show(tester);
        final atItsLine = tester.getSize(n4Card).height;

        await tester.tap(n4Card);
        await letPageSettle(tester);

        expect(
          (
            look: oneCardAround(tester, n4Card).look,
            taller: tester.getSize(n4Card).height > atItsLine,
            resolve: find
                .descendant(of: n4Card, matching: find.byType(ResolveButton))
                .evaluate()
                .length,
          ),
          (look: ThreadCardLook.whole, taller: true, resolve: 1),
        );
      });

      testWidgets("when n4's card is clicked and its head clicked, "
          'then the one card folds it to its line.', (tester) async {
        await show(tester);

        await tester.tap(n4Card);
        await letPageSettle(tester);
        await tester.tap(n4Head);
        await letPageSettle(tester);

        expect(oneCardAround(tester, n4Card).look, ThreadCardLook.line);
      });

      testWidgets("when n4's card is clicked and its Resolve pressed, "
          'then the server resolves n4.', (tester) async {
        await show(tester);

        await tester.tap(n4Card);
        await letPageSettle(tester);
        await tester.tap(
          find.descendant(of: n4Card, matching: find.byType(ResolveButton)),
        );
        await letPageSettle(tester);

        expect(backend.pageNotesResolved, [(PagesPage.id, 'n4')]);
      });
    },
  );

  group("Given Design pages' threads in the panel, on the desktop,", () {
    late FakeBackend backend;

    setUp(() => backend = Threaded.backend());

    Future<void> show(WidgetTester tester) async {
      await startThreaded(tester, backend);
      await goThrough(tester, PanelKind.threads);
      await settle(tester);
    }

    testWidgets("when A context with no window's card is clicked, "
        'then the one card shows it whole, taller, Resolve on its head.', (
      tester,
    ) async {
      await show(tester);
      final atRest = tester.getSize(cardOf(Threaded.context)).height;

      await tapThenSettle(tester, cardOf(Threaded.context));

      expect(
        (
          look: oneCardIn(tester, cardOf(Threaded.context)).look,
          taller: tester.getSize(cardOf(Threaded.context)).height > atRest,
          resolve: find
              .descendant(
                of: cardOf(Threaded.context),
                matching: find.byType(ResolveButton),
              )
              .evaluate()
              .length,
        ),
        (look: ThreadCardLook.whole, taller: true, resolve: 1),
      );
    });

    testWidgets(
      "when A context with no window's card is clicked and its head clicked past its title, "
      'then the one card folds it to the look it rested in.',
      (tester) async {
        await show(tester);
        final atRest = oneCardIn(tester, cardOf(Threaded.context)).look;

        await tapThenSettle(tester, cardOf(Threaded.context));
        await tester.tapAt(besideTitle(tester, Threaded.context));
        await settle(tester);

        expect(oneCardIn(tester, cardOf(Threaded.context)).look, atRest);
      },
    );

    testWidgets(
      "when A context with no window's card is clicked and its Resolve pressed, "
      'then the server resolves it.',
      (tester) async {
        await show(tester);

        await tapThenSettle(tester, cardOf(Threaded.context));
        await tapThenSettle(
          tester,
          find.descendant(
            of: cardOf(Threaded.context),
            matching: find.byType(ResolveButton),
          ),
        );

        expect(backend.threadsResolved, [Threaded.context.id]);
      },
    );
  });

  testWidgets(
    'Given Design pages, A context with no window read up to its reply at 15:14 and its reply at 15:21 unread, '
    "when A context with no window's line is clicked, "
    'then a dot leads its reply at 15:21, and none its reply at 15:14.',
    (tester) async {
      await startThreaded(tester, Threaded.backend());

      await tapThenSettle(tester, lineOf(Threaded.context));

      expect(
        (
          at1521: find
              .descendant(
                of: contextReply('The same: 212k beside Send'),
                matching: unreadDot,
              )
              .evaluate()
              .length,
          at1514: contextReply(
            "No: without a window there's nothing",
          ).evaluate().length,
          at1514Dots: find
              .descendant(
                of: contextReply("No: without a window there's nothing"),
                matching: unreadDot,
              )
              .evaluate()
              .length,
        ),
        (at1521: 1, at1514: 1, at1514Dots: 0),
      );
    },
  );

  testWidgets(
    "Given A context with no window given the whole panel, 38 questions of yours after its reply at 15:21, its older page on its way, scrolled up from its foot, "
    'when its older page comes, its reply at 15:14 in it, '
    'then To the latest wears no dot.',
    (tester) async {
      final backend = ThreadedBackend(threadPageSize: 39)
        ..writeToThread(Threaded.context.id, [
          for (var index = 0; index < 38; index++)
            YourMessage(
              id: 'question-$index',
              at: Threaded.at(15, 22).add(Duration(seconds: index)),
              text: 'Question $index about how the context sheet works.',
            ),
        ])
        ..holdOlderPages();
      addTearDown(backend.letOlderPagesCome);
      await startThreaded(tester, backend);
      await tapThenSettle(tester, lineOf(Threaded.context));
      await tapThenSettle(tester, iconNamed('Open in the panel'));
      await scrollUpFromFoot(tester, find.byType(ThreadWhole));

      backend.letOlderPagesCome();
      await deliver(tester);
      await settle(tester);

      expect(latestDotShown(tester, find.byType(ThreadWhole)), 0);
    },
  );

  group(
    'Given v1 given the window, n4 whole in its card, its talk longer than the card holds, scrolled to its foot,',
    () {
      late FakeBackend backend;

      setUp(() => backend = n4TalkedBackend());

      testWidgets('when its agent replies, '
          'then To the latest stays hidden.', (tester) async {
        await showN4Whole(tester, backend);
        await scrollToFoot(tester, n4Card);

        backend.replyInPageNote(PagesPage.id, 'n4', n4Reply);
        await deliver(tester);
        await settle(tester);

        expect(latestIn(n4Card).hitTestable(), findsNothing);
      });

      testWidgets('when you scroll it up, '
          'then To the latest shows, with no dot.', (tester) async {
        await showN4Whole(tester, backend);
        await scrollToFoot(tester, n4Card);

        await tester.drag(talkIn(n4Card), const Offset(0, 120));
        await settle(tester);

        expect(
          (
            shown: latestShown(tester, n4Card),
            dot: latestDotShown(tester, n4Card),
          ),
          (shown: 1, dot: 0),
        );
      });

      testWidgets(
        'when you scroll it up, '
        "then To the latest stands inside its talk, on its right, above the card's box.",
        (tester) async {
          await showN4Whole(tester, backend);
          await scrollToFoot(tester, n4Card);

          await tester.drag(talkIn(n4Card), const Offset(0, 120));
          await settle(tester);

          final talk = tester.getRect(talkIn(n4Card));
          final latest = tester.getRect(latestIn(n4Card));
          final box = tester.getRect(
            find.descendant(of: n4Card, matching: find.byType(EditableText)),
          );
          expect(
            (
              inside: talk.contains(latest.center),
              right: latest.center.dx > talk.center.dx,
              above: latest.bottom <= box.top,
            ),
            (inside: true, right: true, above: true),
          );
        },
      );
    },
  );

  group(
    'Given v1 given the window, n4 whole in its card, its talk longer than the card holds, scrolled up from its foot,',
    () {
      late FakeBackend backend;

      setUp(() => backend = n4TalkedBackend());

      /// n4's last words before the new ones.
      Finder lastWords() => find.descendant(
        of: n4Card,
        matching: find.text(n4Talk.last.words!, findRichText: true),
      );

      testWidgets('when its agent replies, '
          'then To the latest wears its dot.', (tester) async {
        await showN4Whole(tester, backend);
        await scrollUpFromFoot(tester, n4Card);

        backend.replyInPageNote(PagesPage.id, 'n4', n4Reply);
        await deliver(tester);
        await settle(tester);

        expect(latestDotShown(tester, n4Card), 1);
      });

      testWidgets('when you press To the latest, '
          "then n4's last words end at the card's foot, in sight.", (
        tester,
      ) async {
        await showN4Whole(tester, backend);
        await scrollUpFromFoot(tester, n4Card);

        await tester.tap(latestIn(n4Card));
        await settle(tester);

        expect(
          tester.getRect(lastWords()),
          endsIn(tester.getRect(talkIn(n4Card))),
        );
      });

      testWidgets('when its agent replies and you press To the latest, '
          'then To the latest fades away, its dot with it.', (tester) async {
        await showN4Whole(tester, backend);
        await scrollUpFromFoot(tester, n4Card);

        backend.replyInPageNote(PagesPage.id, 'n4', n4Reply);
        await deliver(tester);
        await settle(tester);
        await tester.tap(latestIn(n4Card));
        await settle(tester);

        expect(
          (
            shown: latestShown(tester, n4Card),
            dot: latestDotShown(tester, n4Card),
          ),
          (shown: 0, dot: 0),
        );
      });

      testWidgets(
        'when you press To the latest and its agent replies as it glides, '
        "then the reply ends at the card's foot, in sight.",
        (tester) async {
          await showN4Whole(tester, backend);
          await scrollUpFromFoot(tester, n4Card);

          await tester.tap(latestIn(n4Card));
          await tester.pump();
          await tester.pump(midMotion ~/ 2);
          backend.replyInPageNote(PagesPage.id, 'n4', n4Reply);
          await deliver(tester);
          await settle(tester);

          expect(
            tester.getRect(
              find.descendant(
                of: n4Card,
                matching: find.text(n4Reply, findRichText: true),
              ),
            ),
            endsIn(tester.getRect(talkIn(n4Card))),
          );
        },
      );

      testWidgets(
        'when you press To the latest and its agent replies as it glides, '
        "then by motion.md's limit its talk rests at its new foot.",
        (tester) async {
          await showN4Whole(tester, backend);
          await scrollUpFromFoot(tester, n4Card);
          final talk = tester.state<ScrollableState>(talkIn(n4Card)).position;

          await tester.tap(latestIn(n4Card));
          await tester.pump();
          // At a screen's pace, as it glides.
          await eachFrame(tester, midMotion ~/ 2, () => null);
          backend.replyInPageNote(PagesPage.id, 'n4', n4Reply);
          await deliver(tester);
          final standing = await eachFrame(
            tester,
            motionLimit - midMotion ~/ 2,
            () => talk.maxScrollExtent - talk.pixels,
          );

          expect(standing.last, 0);
        },
      );

      testWidgets('when you press To the latest, '
          "then by motion.md's limit its talk rests at its foot.", (
        tester,
      ) async {
        await showN4Whole(tester, backend);
        await scrollUpFromFoot(tester, n4Card);
        final talk = tester.state<ScrollableState>(talkIn(n4Card)).position;

        await tester.tap(latestIn(n4Card));
        await tester.pump();
        final standing = await eachFrame(
          tester,
          motionLimit,
          () => talk.maxScrollExtent - talk.pixels,
        );

        expect(standing.last, 0);
      });
    },
  );

  testWidgets(
    'Given reduced motion, v1 given the window, n4 whole in its card, its talk longer than the card holds, scrolled up from its foot, '
    'when you press To the latest, '
    "then one frame shows n4's last words at the card's foot.",
    (tester) async {
      setReducedMotion(tester);
      final backend = n4TalkedBackend();
      await showN4Whole(tester, backend);
      await scrollUpFromFoot(tester, n4Card);

      await tester.tap(latestIn(n4Card));
      await tester.pump();

      expect(
        tester.getRect(
          find.descendant(
            of: n4Card,
            matching: find.text(n4Talk.last.words!, findRichText: true),
          ),
        ),
        endsIn(tester.getRect(talkIn(n4Card))),
      );
    },
  );

  testWidgets(
    'Given P8 on the phone, its chat named Page navigation and review on the desktop and phone, its agent replied in its thread, scrolled to its foot, '
    'when you tap the reply and its Copy, '
    'then the clipboard holds the reply as written.',
    (tester) async {
      final backend = FakeBackend(
        chats: [
          DecisionsPage.designPages.copyWith(
            name: 'Page navigation and review on the desktop and phone',
          ),
        ],
        projects: Projects.all,
        decisions: [DecisionsPage.p8],
        decisionViews: {DecisionsPage.p8.id: DecisionsPage.p8Thread},
      );
      await showPhoneDecision(tester, backend, DecisionsPage.p8.id);
      final copied = clipboardOf(tester);
      await scrollToFoot(tester, find.byType(DecisionScreen));

      await tester.tap(wordsOnDecision(DecisionsPage.p8Reply.text!));
      await settle(tester);
      await tester.tap(copyOf(DecisionsPage.p8Reply.text!));
      await settle(tester);

      expect(copied, [DecisionsPage.p8Reply.text]);
    },
  );

  group(
    'Given P8 at v2 in the side panel, its agent replied in its thread, scrolled to its foot,',
    () {
      late FakeBackend backend;

      setUp(
        () => backend = DecisionsPage.backend(
          views: {DecisionsPage.p8.id: DecisionsPage.p8Thread},
        ),
      );

      testWidgets("when the pointer rests over its agent's reply, "
          "then the reply's Copy shows.", (tester) async {
        await showDecision(tester, backend, DecisionsPage.p8.id);
        await scrollToFoot(tester, find.byType(DecisionPane));
        final mouse = await aMouse(tester);

        await mouse.moveTo(
          tester.getCenter(
            inThread(find.textContaining(DecisionsPage.p8Reply.text!)),
          ),
        );
        await settle(tester);

        expect(copyShown(tester, copyOf(DecisionsPage.p8Reply.text!)), 1);
      });

      testWidgets("when you click its agent's reply's Copy, "
          'then the clipboard holds the reply as written.', (tester) async {
        await showDecision(tester, backend, DecisionsPage.p8.id);
        await scrollToFoot(tester, find.byType(DecisionPane));
        final copied = clipboardOf(tester);
        final mouse = await aMouse(tester);

        await mouse.moveTo(
          tester.getCenter(
            inThread(find.textContaining(DecisionsPage.p8Reply.text!)),
          ),
        );
        await settle(tester);
        await click(tester, mouse, copyOf(DecisionsPage.p8Reply.text!));
        await settle(tester);

        expect(copied, [DecisionsPage.p8Reply.text]);
      });
    },
  );
}
