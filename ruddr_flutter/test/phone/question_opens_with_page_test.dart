import 'dart:async';

import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_flutter/src/backend/fake_backend.dart';
import 'package:ruddr_flutter/src/model/call.dart';
import 'package:ruddr_flutter/src/model/decision.dart';
import 'package:ruddr_flutter/src/phone/decision_screen.dart';
import 'package:ruddr_flutter/src/shell/decision_view.dart' show DecisionPane;
import 'package:ruddr_flutter/src/shell/on_its_way.dart' show onItsWayAfter;
import 'package:ruddr_flutter/src/widgets/head_link.dart' show HeadLink;

import '../support/fixtures.dart' show Projects;
import '../support/issues.dart' show HarborIssues;
import '../support/page_fixtures.dart';
import '../support/pages.dart';
import '../support/phone_decision.dart' show decisionField, tapAndSettle;
import '../support/semantics.dart';
import '../support/wait_faces.dart';
import '../support/way_back.dart';
import 'back_from_notification_test.dart'
    show Lists, startPhone, tapNotification, teamBackend;

// A question asked on a page opens with its page, whatever opened it and
// however late the phone hears of either (A628; decisions.md, *Questions as
// decisions on the page*; L56): it waits for its page as every view does
// (loading.md), and never moves once you've begun there.

/// P9, as its notification names it.
final p9Call = CallItem(
  CallType.decision,
  PagesPage.p9.chat,
  decision: PagesPage.p9.id,
);

/// P9, settled on A by its agent.
final p9Settled = PagesPage.p9.copyWith(
  state: DecisionState.settled,
  chosen: const [TitledOption('A', 'An overlay with its own instance')],
);

/// P9's words in sight, wherever it shows.
Finder get p9Words =>
    find.text(PagesPage.p9Question, findRichText: true).hitTestable();

void main() {
  readsSemantics();

  group('Given Ruddr just started on the phone, its PC yet to answer,', () {
    late FakeBackend backend;

    setUp(() => backend = teamBackend());

    testWidgets("when P9's notification is tapped, and the lists come, "
        'then P9 shows on its page.', (tester) async {
      final lists = Lists(backend);
      final push = await startPhone(tester, backend);

      await tapNotification(tester, push, p9Call);
      await lists.come(tester);

      expect(phoneShows(tester), 'P9 on Decisions page');
    });

    testWidgets(
      "when P9's notification is tapped, and the lists come with P9 settled meanwhile, "
      'then P9 shows on its page.',
      (tester) async {
        final lists = Lists(backend);
        final push = await startPhone(tester, backend);

        await tapNotification(tester, push, p9Call);
        backend.decisions = [p9Settled];
        await lists.come(tester);

        expect(phoneShows(tester), 'P9 on Decisions page');
      },
    );

    testWidgets(
      "when P9's notification is tapped, and its decisions come before its pages, "
      'then its screen is still reading it.',
      (tester) async {
        final pages = Completer<void>();
        backend.pagesHeld = pages.future;
        final push = await startPhone(tester, backend);

        await tapNotification(tester, push, p9Call);
        await tester.pump(onItsWayAfter);

        expect(faceRead(tester, find.byType(DecisionScreen)), [
          'Reading the decision…',
        ]);
      },
    );

    testWidgets(
      "when P9's notification is tapped, and its decisions come with a reply in P9 you haven't seen, before its pages, "
      'then the reply is still unseen.',
      (tester) async {
        final pages = Completer<void>();
        backend
          ..pagesHeld = pages.future
          ..decisions = [
            PagesPage.p9.copyWith(replyUnseen: true, seenVersion: 1),
          ];
        final push = await startPhone(tester, backend);

        await tapNotification(tester, push, p9Call);

        expect(backend.decisions.single.replyUnseen, isTrue);
      },
    );
  });

  group(
    "Given Ruddr on the phone, its PC's lists in, before P9 and its page are made,",
    () {
      late FakeBackend backend;

      setUp(
        () => backend = teamBackend()
          ..decisions = const []
          ..agentPages = const [],
      );

      testWidgets(
        "when P9 comes and its notification is tapped, its page still to come, "
        'then its screen is still reading it.',
        (tester) async {
          final push = await startPhone(tester, backend);

          backend.decisions = [PagesPage.p9];
          await tapNotification(tester, push, p9Call);
          await tester.pump(onItsWayAfter);

          expect(
            (
              face: faceRead(tester, find.byType(DecisionScreen)).join(),
              words: p9Words.evaluate().length,
            ),
            (face: 'Reading the decision…', words: 0),
          );
        },
      );

      testWidgets(
        "when P9 comes with a reply you haven't seen and its notification is tapped, its page still to come, "
        'then the reply is still unseen.',
        (tester) async {
          final push = await startPhone(tester, backend);

          backend.decisions = [
            PagesPage.p9.copyWith(replyUnseen: true, seenVersion: 1),
          ];
          await tapNotification(tester, push, p9Call);
          await letPageSettle(tester);

          expect(backend.decisions.single.replyUnseen, isTrue);
        },
      );

      testWidgets(
        "when P9 comes, its notification is tapped, and its page comes after it, "
        'then P9 shows on its page.',
        (tester) async {
          final push = await startPhone(tester, backend);

          backend.decisions = [PagesPage.p9];
          await tapNotification(tester, push, p9Call);
          backend.agentPages = [PagesPage.page];
          await letPageSettle(tester);

          expect(phoneShows(tester), 'P9 on Decisions page');
        },
      );
    },
  );

  testWidgets("Given a question asked from your note on kestrel's issue #6148, "
      'when its notification is tapped, '
      'then it shows alone, its words in sight.', (tester) async {
    const number = 6148;
    final backend = teamBackend(
      issues: {(Projects.kestrel.id, number): HarborIssues.localDatabaseGlance},
    );
    final issue = await backend.openIssue(Projects.kestrel.id, number);
    final onIssue = Decision(
      id: PagesPage.p9.id,
      project: issue.project,
      topic: issue.topic,
      code: PagesPage.p9.code,
      chat: PagesPage.p9.chat,
      state: DecisionState.waiting,
      kind: DecisionKind.one,
      latestVersion: 1,
      openedAt: PagesPage.p9.openedAt,
      fromNote: 'n1',
    );
    backend.decisions = [onIssue];
    final push = await startPhone(tester, backend);

    await tapNotification(tester, push, p9Call);
    await letPageSettle(tester);

    expect(
      (shows: phoneShows(tester), words: p9Words.evaluate().length),
      (shows: 'P9', words: 1),
    );
  });

  group(
    'Given the phone with P9 and not its page yet, its PC out of reach, and P9 opened from its notification,',
    () {
      late FakeBackend backend;
      late Completer<void> pages;

      setUp(() => backend = teamBackend());

      Future<void> opensP9(WidgetTester tester) async {
        // In the test's own time, as it answers there.
        pages = Completer();
        backend.pagesHeld = pages.future;
        final push = await startPhone(tester, backend);
        backend.loseServer(after: const Duration(seconds: 4));
        await tapNotification(tester, push, p9Call);
      }

      /// The PC answers again, and tells its pages.
      Future<void> answers(WidgetTester tester) async {
        backend.reachServer();
        pages.complete();
        await letPageSettle(tester);
      }

      testWidgets('when nothing answers, '
          'then P9 shows as the phone has it.', (tester) async {
        await opensP9(tester);

        expect(
          (shows: phoneShows(tester), words: p9Words.evaluate().length),
          (shows: 'P9', words: 1),
        );
        backend.reachServer();
        await letPageSettle(tester);
      });

      testWidgets('when its PC answers and tells its pages, '
          'then P9 shows on its page.', (tester) async {
        await opensP9(tester);

        await answers(tester);

        expect(phoneShows(tester), 'P9 on Decisions page');
      });

      testWidgets(
        'when "In its own" is written in its box, and its PC tells its pages, '
        'then P9 stays as it is, "In its own" in its box.',
        (tester) async {
          await opensP9(tester);

          await tester.enterText(decisionField, 'In its own');
          await answers(tester);

          expect(
            (
              shows: phoneShows(tester),
              box: tester.widget<EditableText>(decisionField).controller.text,
            ),
            (shows: 'P9', box: 'In its own'),
          );
        },
      );

      testWidgets('when its box is tapped, and its PC tells its pages, '
          'then P9 stays as it is.', (tester) async {
        await opensP9(tester);

        await tester.tap(decisionField);
        await answers(tester);

        expect(phoneShows(tester), 'P9');
      });

      testWidgets(
        'when "In its own" is written in its box, its PC tells its pages, and its words are taken out again, '
        'then P9 stays as it is.',
        (tester) async {
          await opensP9(tester);

          await tester.enterText(decisionField, 'In its own');
          await answers(tester);
          await tester.enterText(decisionField, '');
          FocusManager.instance.primaryFocus?.unfocus();
          backend.decisions = [...backend.decisions];
          await letPageSettle(tester);

          expect(phoneShows(tester), 'P9');
        },
      );

      testWidgets(
        'when "In its own" is written in its box, its PC tells its pages, and its head is tapped, '
        "then P9 shows on its page, \"In its own\" in the page's box.",
        (tester) async {
          await opensP9(tester);

          await tester.enterText(decisionField, 'In its own');
          await answers(tester);
          await tapAndSettle(
            tester,
            find
                .byWidgetPredicate(
                  (widget) =>
                      widget is HeadLink &&
                      widget.label == 'Where it was asked',
                )
                .hitTestable(),
          );
          await letPageSettle(tester);

          expect(
            (
              shows: phoneShows(tester),
              box: tester
                  .widget<EditableText>(
                    find.descendant(
                      of: inPage(find.byType(DecisionPane)),
                      matching: find.byType(EditableText),
                    ),
                  )
                  .controller
                  .text,
            ),
            (shows: 'P9 on Decisions page', box: 'In its own'),
          );
        },
      );

      testWidgets(
        'when its PC answers and tells its pages, and Back is pressed until Home, '
        "then you go back to its page's threads, the page, Design pages' chat, then Home.",
        (tester) async {
          await opensP9(tester);
          await answers(tester);

          final way = await backToHome(tester);

          expect(way, [
            'P9 on Decisions page',
            "Decisions page's threads",
            'Decisions page',
            'Design pages',
            'Home',
          ]);
        },
      );
    },
  );
}
