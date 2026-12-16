import 'dart:async';

import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_flutter/src/backend/fake_backend.dart';
import 'package:ruddr_flutter/src/model/decision.dart';
import 'package:ruddr_flutter/src/phone/app_bar.dart';
import 'package:ruddr_flutter/src/phone/page_screen.dart';
import 'package:ruddr_flutter/src/phone/threads_screen.dart';
import 'package:ruddr_flutter/src/shell/decisions_state.dart';
import 'package:ruddr_flutter/src/shell/find_field.dart';
import 'package:ruddr_flutter/src/theme/palette.dart';

import '../shell/chat_doors_test.dart' show drawnInDoor;
import '../shell/list_heads_test.dart' show cardsShown;
import '../shell/queue_back_test.dart' show waiting;
import '../shell/queue_test.dart' show asked;
import '../support/app.dart';
import '../support/decision_fixtures.dart';
import '../support/fixtures.dart';
import '../support/motion.dart';
import '../support/page_fixtures.dart';
import '../support/pages.dart';
import '../support/phone.dart' show setPhoneDrawingSize;
import '../support/phone_head_fixtures.dart';
import '../support/thread_fixtures.dart';
import '../support/threads.dart';
import 'chat_head_test.dart' show openTheChat;
import 'menus_test.dart' show newPageHasKeys, newPageScreen;
import 'threads_test.dart' show pressBack;

// The phone's lists as the desktop's (navigation.md, *Doors, menus and
// keys*, the phone; design page 23, The phone): Find in the app bar of a
// chat's Decisions and Threads, as its Pages has it; + beside Pages' Find
// for a new page; ✓ in the bar of a thread on its own screen; the doors'
// counts on the accent; and a tap on the queued line that takes back what
// you queued to edit.

/// [finder]'s widgets on the screen of [screen]'s type.
Finder onScreen(Type screen, Finder finder) =>
    find.descendant(of: find.byType(screen), matching: finder);

/// The Find in the app bar of the list screen of [screen]'s type.
Finder findOn(Type screen) => onScreen(screen, find.byType(FindField));

/// Types [text] in the Find of the list screen of [screen]'s type, and
/// waits out what it finds and moves.
Future<void> typeInFind(WidgetTester tester, Type screen, String text) async {
  await tester.enterText(
    find.descendant(of: findOn(screen), matching: find.byType(EditableText)),
    text,
  );
  await deliver(tester);
  await letPageSettle(tester);
}

/// The ✓ or the Resolved at the end of the app bar of a thread's own screen.
Finder inThreadBar(Finder finder) => find.descendant(
  of: onScreen(ThreadsScreen, find.byType(PhoneAppBar)),
  matching: finder,
);

/// Opens A context with no window on its own screen, from its card in the
/// chat's Threads.
Future<void> openContextOnItsScreen(WidgetTester tester) async {
  await goThrough(tester, PanelKind.threads);
  await tapThenSettle(tester, cardOf(Threaded.context));
  await tapThenSettle(tester, iconNamed('Open in the panel'));
}

void main() {
  group("Given Design pages' threads on the phone,", () {
    late FakeBackend backend;

    setUp(() => backend = Threaded.backend());

    testWidgets('when its Threads is tapped, '
        "then Find stands in their app bar, reading 'Find a thread'.", (
      tester,
    ) async {
      await startThreadedPhone(tester, backend);

      await goThrough(tester, PanelKind.threads);

      expect(
        find
            .descendant(
              of: findOn(ThreadsScreen),
              matching: find.text('Find a thread'),
            )
            .evaluate()
            .length,
        1,
      );
    });

    testWidgets("when its Threads is tapped and 'Pause' typed in their Find, "
        'then the cards show Pause beside the name alone.', (tester) async {
      await startThreadedPhone(tester, backend);
      await goThrough(tester, PanelKind.threads);

      await typeInFind(tester, ThreadsScreen, 'Pause');

      expect(cardsShown(tester), [Threaded.pause.topic]);
    });

    testWidgets('when A context with no window is opened on its own screen, '
        'then its app bar ends in ✓.', (tester) async {
      await startThreadedPhone(tester, backend);

      await openContextOnItsScreen(tester);

      expect(inThreadBar(iconNamed('Resolve')), findsOneWidget);
    });

    testWidgets(
      'when A context with no window is opened on its own screen and its ✓ tapped, '
      'then the server resolves it, and its app bar reads Resolved.',
      (tester) async {
        await startThreadedPhone(tester, backend);
        await openContextOnItsScreen(tester);

        await tester.tap(inThreadBar(iconNamed('Resolve')));
        await deliver(tester);
        await settle(tester);

        expect(
          (
            resolved: backend.threadsResolved.single,
            bar: inThreadBar(find.text('Resolved')).evaluate().length,
          ),
          (resolved: Threaded.context.id, bar: 1),
        );
      },
    );
  });

  group(
    "Given Design pages open on the phone, P8 and P10 in its Decisions, and Find finding its P8 and Brief's P3 for 'window',",
    () {
      late FakeBackend backend;

      setUp(
        () => backend = FakeBackend(
          chats: DecisionsPage.chats,
          projects: Projects.all,
          threads: {DecisionsPage.designPages.id: const []},
          decisions: [
            DecisionsPage.p8.copyWith(question: DecisionsPage.p8Question),
            DecisionsPage.p10.copyWith(question: DecisionsPage.p10Question),
            DecisionsPage.p3.copyWith(question: DecisionsPage.p3Question),
          ],
          decisionViews: DecisionsPage.views,
          chatDecisionFinds: {
            ('window', DecisionsPage.designPages.id): [
              DecisionMatch(
                decision: DecisionsPage.p8.id,
                where: MatchedIn.question,
                line: DecisionsPage.p8Question,
              ),
              DecisionMatch(
                decision: DecisionsPage.p3.id,
                where: MatchedIn.context,
                line: 'The first window of the prototypes.',
              ),
            ],
          },
        ),
      );

      Future<void> openDesignPages(WidgetTester tester) async {
        setPhoneDrawingSize(tester);
        await pumpApp(
          tester,
          backend: backend,
          clock: drawingClock(DecisionsPage.drawnAt),
        );
        await readDecisions(tester);
        await showChat(tester, DecisionsPage.designPages.id);
      }

      testWidgets(
        'when its Decisions is tapped, '
        "then Find stands in their app bar, reading 'Find a decision, a topic or a code'.",
        (tester) async {
          await openDesignPages(tester);

          await goThrough(tester, PanelKind.decisions);

          expect(
            find
                .descendant(
                  of: findOn(DecisionsScreen),
                  matching: find.text('Find a decision, a topic or a code'),
                )
                .evaluate()
                .length,
            1,
          );
        },
      );

      testWidgets(
        "when its Decisions is tapped and 'window' typed in their Find, "
        "then the list holds P8 alone, P10 holding no 'window' and Brief's P3 being another chat's.",
        (tester) async {
          await openDesignPages(tester);
          await goThrough(tester, PanelKind.decisions);

          await typeInFind(tester, DecisionsScreen, 'window');

          expect(
            (
              p8: onScreen(
                DecisionsScreen,
                find.text(DecisionsPage.p8Question),
              ).evaluate().length,
              p10: onScreen(
                DecisionsScreen,
                find.text(DecisionsPage.p10Question),
              ).evaluate().length,
              p3: onScreen(
                DecisionsScreen,
                find.text(DecisionsPage.p3Question),
              ).evaluate().length,
            ),
            (p8: 1, p10: 0, p3: 0),
          );
        },
      );
    },
  );

  group('Given Design pages open on the phone, with its pages,', () {
    late FakeBackend backend;

    setUp(() => backend = KestrelPages.backend());

    Future<void> openPages(WidgetTester tester) async {
      await startPhoneWithPage(tester, backend, FakePageWeb());
      await showChat(tester, PagesPage.chat.id);
      await goThrough(tester, PanelKind.pages);
    }

    /// + beside the Find of the chat's Pages.
    Finder pagesPlus() => onScreen(PagesScreen, iconNamed('New page'));

    testWidgets(
      'when its Pages is tapped and + beside their Find, '
      "then a new page's screen comes over them, its field holding the keys.",
      (tester) async {
        await openPages(tester);

        await tapThenSettle(tester, pagesPlus());

        expect(
          (
            screen: newPageScreen.evaluate().length,
            keys: newPageHasKeys(tester),
          ),
          (screen: 1, keys: true),
        );
      },
    );

    testWidgets(
      "when its Pages is tapped, + beside their Find and then Android's Back, "
      "then its Pages show again, the new page's screen gone.",
      (tester) async {
        await openPages(tester);
        await tapThenSettle(tester, pagesPlus());

        await pressBack(tester);

        expect(
          (
            screen: newPageScreen.evaluate().length,
            pages: findOn(PagesScreen).hitTestable().evaluate().length,
          ),
          (screen: 0, pages: 1),
        );
      },
    );
  });

  testWidgets(
    'Given Conflict resolution v2 on the phone, with its team of three, three pages, two threads and a decision waiting on you, '
    'when it opens, '
    "then Decisions' count stands on the accent, as a desktop door's does.",
    (tester) async {
      await openTheChat(
        tester,
        PhoneHead.backend(team: 3, doors: PhoneHead.allDoors),
      );

      final count = drawnInDoor(PanelKind.decisions, '1');
      final ground = find
          .ancestor(of: count, matching: find.byType(Container))
          .first;
      expect(
        (tester.widget<Container>(ground).decoration as BoxDecoration?)?.color,
        Palette.of(tester.element(count)).accent,
      );
    },
  );

  group(
    'Given Design pages open on the phone, with your message queued while its agent works,',
    () {
      late FakeBackend backend;

      setUp(
        () => backend = FakeBackend(
          chats: ChatState.chats,
          threads: {
            ChatState.designPages.id: [
              asked('Draw the Projects view.'),
              waiting('live:q:1', 'And the same in dark theme.'),
            ],
          },
        ),
      );

      Future<void> openDesignPages(WidgetTester tester) async {
        setPhoneDrawingSize(tester);
        await pumpApp(tester, backend: backend);
        await showChat(tester, ChatState.designPages.id);
      }

      /// Taps the queued line on its first word, Queued, clear of
      /// Interrupt and send.
      Future<void> tapQueued(WidgetTester tester) => tester.tapAt(
        tester.getCenter(queuedLineWords) -
            Offset(tester.getSize(queuedLineWords).width / 2 - 12, 0),
      );

      testWidgets('when its Queued line is tapped, '
          'then the composer holds your message, and has the keys.', (
        tester,
      ) async {
        await openDesignPages(tester);

        await tapQueued(tester);
        await deliver(tester);
        await settle(tester);

        final field = tester.widget<EditableText>(composerField);
        expect(
          (text: field.controller.text, keys: field.focusNode.hasFocus),
          (text: 'And the same in dark theme.', keys: true),
        );
      });

      testWidgets(
        "when its Queued line is tapped, Android's Back leaves the chat before the server's answer comes and the chat opens again once it came, "
        'then the composer holds your message.',
        (tester) async {
          final answer = Completer<void>();
          backend.pullsWait.add(answer.future);
          await openDesignPages(tester);

          await tapQueued(tester);
          await deliver(tester);
          await pressBack(tester);
          answer.complete();
          await deliver(tester);
          await showChat(tester, ChatState.designPages.id);

          expect(
            tester.widget<EditableText>(composerField).controller.text,
            'And the same in dark theme.',
          );
        },
      );
    },
  );
}
