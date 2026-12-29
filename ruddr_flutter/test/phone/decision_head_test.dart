import 'package:flutter/rendering.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_flutter/src/backend/fake_backend.dart';
import 'package:ruddr_flutter/src/model/decision.dart';
import 'package:ruddr_flutter/src/phone/app_bar.dart';
import 'package:ruddr_flutter/src/phone/chat_screen.dart';
import 'package:ruddr_flutter/src/phone/decision_history_screen.dart';
import 'package:ruddr_flutter/src/phone/decision_screen.dart';

import '../support/decision_fixtures.dart';
import '../support/motion.dart';
import '../support/phone.dart';
import '../support/phone_decision.dart';
import '../support/semantics.dart';
import '../support/system.dart';
import 'menus_test.dart' show chooseInSheet, openDecisionMenu;

// A decision's head on the phone says its version and what it was built in,
// as the panel's does, and they go where the panel's go (A503;
// navigation.md, *A thing's head carries its links*). What the two say is
// held together by decision_one_view_test.dart.

/// P8, settled on A at v2 and built by [commits], as the server has it.
FakeBackend builtBy(List<DecisionCommit> commits, {Decision? decision}) =>
    DecisionsPage.backend(
      decisions: [
        (decision ?? DecisionsPage.p8).copyWith(
          state: DecisionState.built,
          latestVersion: 2,
        ),
      ],
      views: {
        DecisionsPage.p8.id: DecisionsPage.p8Settled.copyWith(commits: commits),
      },
    );

/// Finds what [finder] finds in the head.
Finder inHead(Finder finder) =>
    find.descendant(of: onDecision(find.byType(PhoneAppBar)), matching: finder);

/// How [words] in the head are drawn.
RenderParagraph drawnInHead(WidgetTester tester, String words) =>
    tester.renderObject<RenderParagraph>(
      find.descendant(
        of: inHead(find.text(words)),
        matching: find.byType(RichText),
      ),
    );

/// Whether the head's [words] are cut short.
bool cut(WidgetTester tester, String words) =>
    drawnInHead(tester, words).didExceedMaxLines;

/// Shows P8 of [backend] on a phone of [size].
Future<void> showP8On(
  WidgetTester tester,
  Size size,
  FakeBackend backend,
) async {
  await showPhoneDecision(tester, backend, DecisionsPage.p8.id);
  setWindowSize(tester, size);
  await settle(tester);
}

void main() {
  readsSemantics();

  testWidgets(
    'Given P8 built by two commits on a phone 360 points wide at the text cap, with its commits below the fold, '
    'when you choose Built in 51f0b7d from More, '
    'then it shows the decision’s commits and the version stays in the head (A596).',
    (tester) async {
      setTextScale(tester, largestText);
      await showP8On(
        tester,
        const Size(360, 420),
        builtBy(DecisionsPage.rowsCommits.sublist(0, 2)),
      );
      final builtIn = find.text('Built in 51f0b7d');
      final commits = onDecision(find.text('COMMITS')).hitTestable();
      final inlineBefore = inHead(builtIn).evaluate().length;
      final shownBefore = commits.evaluate().length;

      await openDecisionMenu(tester);
      await chooseInSheet(tester, 'Built in 51f0b7d');

      expect(inlineBefore, 0);
      expect(shownBefore, 0);
      expect(commits, findsOneWidget);
      expect(inHead(find.text('v2')).hitTestable(), findsOneWidget);
    },
  );

  testWidgets(
    'Given P8 built by two commits on a phone 360 points wide at the text cap, '
    'when the screen widens enough to hold its code, version and Built in together, '
    'then Built in comes back to the head as a whole link (A596).',
    (tester) async {
      setTextScale(tester, largestText);
      await showP8On(
        tester,
        narrowPhone,
        builtBy(DecisionsPage.rowsCommits.sublist(0, 2)),
      );
      const builtIn = 'Built in 51f0b7d';
      final inTheHead = inHead(find.text(builtIn));
      final inlineBefore = inTheHead.evaluate().length;

      setWindowSize(tester, const Size(550, 852));
      await settle(tester);

      expect(inlineBefore, 0);
      expect(inTheHead.hitTestable(), findsOneWidget);
      expect(cut(tester, builtIn), isFalse);
    },
  );

  testWidgets(
    'Given P8 built by two commits with its head at the text cap, '
    'when the phone narrows from 550 to 440 points, '
    'then the version and Built in stay as far apart as they were in the wider head (A596).',
    (tester) async {
      setTextScale(tester, largestText);
      await showP8On(
        tester,
        const Size(550, 852),
        builtBy(DecisionsPage.rowsCommits.sublist(0, 2)),
      );
      final version = inHead(find.text('v2'));
      final builtIn = inHead(find.text('Built in 51f0b7d'));
      double gap() =>
          tester.getRect(builtIn).left - tester.getRect(version).right;
      final wideGap = gap();

      setWindowSize(tester, const Size(440, 852));
      await settle(tester);

      expect(builtIn.hitTestable(), findsOneWidget);
      expect(cut(tester, 'Built in 51f0b7d'), isFalse);
      expect(gap(), moreOrLessEquals(wideGap));
    },
  );

  testWidgets(
    'Given P8 built by two commits on a phone 360 points wide at the text cap, '
    'when you open its commits from More, '
    'then the subject starts after the hash without unused room inside its column (A596).',
    (tester) async {
      setTextScale(tester, largestText);
      await showP8On(
        tester,
        const Size(360, 420),
        builtBy(DecisionsPage.rowsCommits.sublist(0, 2)),
      );
      final hash = onDecision(find.text('51f0b7d'));
      final subject = onDecision(find.text('One line of context per result'));

      await openDecisionMenu(tester);
      await chooseInSheet(tester, 'Built in 51f0b7d');

      final painted = tester.renderObject<RenderParagraph>(
        find.descendant(of: hash, matching: find.byType(RichText)),
      );
      final letters = painted.getBoxesForSelection(
        const TextSelection(baseOffset: 0, extentOffset: '51f0b7d'.length),
      );
      final unused = painted.size.width - letters.single.right;
      final gap = tester.getRect(subject).left - tester.getRect(hash).right;
      expect(subject, findsOneWidget);
      expect(unused, lessThan(gap));
    },
  );

  group(
    'Given P8 built by two commits, 51f0b7d the newest, on a low phone, its commits under what shows,',
    () {
      const low = Size(412, 420);
      final commits = DecisionsPage.rowsCommits.sublist(0, 2);

      Future<void> show(WidgetTester tester) =>
          showP8On(tester, low, builtBy(commits));

      testWidgets('when you tap its version, '
          'then its history shows over it.', (tester) async {
        await show(tester);

        await tapAndSettle(tester, inHead(find.text('v2')));

        expect(find.byType(DecisionHistoryScreen), findsOneWidget);
      });

      testWidgets('when you tap its topic, 4 points short of its end, '
          'then the chat it was asked in shows, not its history.', (
        tester,
      ) async {
        await show(tester);
        final named = tester.getRect(inHead(find.text('P8 · Shell')));

        await tester.tapAt(named.centerRight.translate(-4, 0));
        await tester.pump();
        await settle(tester);

        expect(
          (
            history: find.byType(DecisionHistoryScreen).evaluate().length,
            decision: find.byType(DecisionScreen).evaluate().length,
            chat: find.byType(ChatScreen).evaluate().length,
          ),
          (history: 0, decision: 0, chat: 1),
        );
      });

      testWidgets('when you tap Built in 51f0b7d, '
          'then its commits come into view.', (tester) async {
        await show(tester);
        final before = onDecision(find.text('COMMITS')).hitTestable();
        final shownBefore = before.evaluate().length;

        await tapAndSettle(tester, inHead(find.text('Built in 51f0b7d')));

        expect(
          (
            before: shownBefore,
            now: onDecision(
              find.text('COMMITS'),
            ).hitTestable().evaluate().length,
          ),
          (before: 0, now: 1),
        );
      });

      testWidgets("when you swipe to A's page and tap Built in 51f0b7d, "
          "then its question's page shows its commits.", (tester) async {
        await show(tester);
        await swipeLeft(tester);

        await tapAndSettle(tester, inHead(find.text('Built in 51f0b7d')));

        expect(onDecision(find.text('COMMITS')).hitTestable(), findsOneWidget);
      });

      testWidgets(
        'when you tap Built in 51f0b7d, scroll back up and tap it again, '
        'then its commits come into view again.',
        (tester) async {
          await show(tester);
          await tapAndSettle(tester, inHead(find.text('Built in 51f0b7d')));
          await tester.drag(
            onDecision(find.byType(PageView)),
            const Offset(0, 2000),
          );
          await settle(tester);

          await tapAndSettle(tester, inHead(find.text('Built in 51f0b7d')));

          expect(
            onDecision(find.text('COMMITS')).hitTestable(),
            findsOneWidget,
          );
        },
      );
    },
  );

  group('Given P8 settled on A, on the phone,', () {
    late FakeBackend backend;

    setUp(() {
      backend = DecisionsPage.backend(
        decisions: [
          DecisionsPage.p8.copyWith(
            state: DecisionState.settled,
            latestVersion: 2,
          ),
        ],
        views: {DecisionsPage.p8.id: DecisionsPage.p8Settled},
      );
    });

    /// Its agent links 9c41e2a, which builds it.
    Future<void> lands(WidgetTester tester) async {
      backend
        ..tellView(
          DecisionsPage.p8.id,
          DecisionsPage.p8Settled.copyWith(
            commits: DecisionsPage.rowsCommits.sublist(0, 1),
          ),
        )
        ..decisions = [
          DecisionsPage.p8.copyWith(
            state: DecisionState.built,
            latestVersion: 2,
          ),
        ];
      await tester.pump();
      await tester.pump();
    }

    /// How wide what shows of Built in is.
    double shown(WidgetTester tester) => tester
        .getSize(
          find
              .ancestor(
                of: inHead(find.text('Built in 9c41e2a')),
                matching: find.byType(ClipRect),
              )
              .first,
        )
        .width;

    testWidgets('when its code lands, '
        'then midway Built in is opening after its version.', (tester) async {
      await showPhoneDecision(tester, backend, DecisionsPage.p8.id);

      await lands(tester);
      await tester.pump(midMotion);
      final midway = shown(tester);
      await tester.pump(motionLimit);

      expect(midway, inExclusiveRange(0, shown(tester)));
    });

    testWidgets('when its code lands with reduced motion, '
        'then Built in stands whole in the next frame.', (tester) async {
      setReducedMotion(tester);
      await showPhoneDecision(tester, backend, DecisionsPage.p8.id);

      await lands(tester);

      expect(
        (cut: cut(tester, 'Built in 9c41e2a'), wide: shown(tester) > 0),
        (cut: false, wide: true),
      );
    });
  });

  group(
    'Given P8 on a topic too long for its line, built by two commits, 51f0b7d the newest,',
    () {
      const topic = 'the-live-app-in-a-window-of-its-own';
      const named = 'P8 · The live app in a window of its own';

      FakeBackend backend() => builtBy(
        DecisionsPage.rowsCommits.sublist(0, 2),
        decision: DecisionsPage.p8On(topic),
      );

      testWidgets('when it shows on a phone 360 points wide, '
          'then its topic alone is cut short.', (tester) async {
        await showP8On(tester, narrowPhone, backend());

        expect(
          (
            named: cut(tester, named),
            version: cut(tester, 'v2'),
            built: cut(tester, 'Built in 51f0b7d'),
          ),
          (named: true, version: false, built: false),
        );
      });

      testWidgets(
        "when it shows on a phone 360 points wide with Android's text at 130 %, "
        'then its code stands whole.',
        (tester) async {
          setTextScale(tester, largestBefore14);
          await showP8On(tester, narrowPhone, backend());

          final line = drawnInHead(tester, named);
          final code = line.getBoxesForSelection(
            const TextSelection(baseOffset: 0, extentOffset: 'P8'.length),
          );
          expect(code.single.right, lessThan(line.size.width));
        },
      );
    },
  );
}
