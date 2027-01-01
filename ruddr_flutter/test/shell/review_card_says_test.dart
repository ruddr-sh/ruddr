import 'package:flutter/services.dart' show LogicalKeyboardKey;
import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_flutter/src/backend/fake_backend.dart';
import 'package:ruddr_flutter/src/model/pull_standing.dart';
import 'package:ruddr_flutter/src/model/review.dart';
import 'package:ruddr_flutter/src/shell/decisions_state.dart'
    show sidePanelProvider;
import 'package:ruddr_flutter/src/widgets/buttons.dart' show ButtonLook;

import '../support/app.dart' show showChat;
import '../support/calls.dart' show containerOf;
import '../support/key_stops.dart' show pressOn, tabTo;
import '../support/motion.dart';
import '../support/pages.dart' show letPageSettle;
import '../support/pull_says.dart';
import '../support/pull_says_fixtures.dart';
import '../support/semantics.dart';
import '../support/system.dart' show setReducedMotion;
import '../support/work_fixtures.dart';

// A PR's card in the chat says how it stands (A796; review-card/p1 A; review.md,
// *A PR's card in the chat says how it stands*; design page 158): its state, its
// checks and its size, whose move it is, and whether you've read its changes;
// merged or closed, it closes up to its title. The phone's is in
// test/phone/review_card_says_test.dart, its row in Work in
// work_pull_says_test.dart.

/// Shows Design pages' chat on [backend], on the desktop, at rest.
Future<void> openTheirChat(WidgetTester tester, FakeBackend backend) async {
  await startOnKestrel(tester, backend);
  await showChat(tester, CodeWork.designPages.id);
  await letPageSettle(tester);
}

/// The PR's review the panel beside the chat shows, by its number.
int? shownBeside(WidgetTester tester) {
  final panel = containerOf(tester).read(sidePanelProvider);
  return (panel.reviewPageShown ?? panel.pageShown)?.value;
}

void main() {
  readsSemantics();

  group(
    "Given a chat's reviews of four PRs: #470 merged; #476 open and approved by tvaldez, its 48 checks passed, which you've read; #479 with changes requested of you, 3 of its 48 checks failed and its agent's answer unread; and #481, a draft with no reviewer, 31 of its 48 checks done, not read yet,",
    () {
      late FakeBackend backend;

      setUp(() => backend = SaidPull.backend(FourPulls.all));

      testWidgets('when the chat shows, '
          "then each open one's card says its state after its title, its checks and its size under it, and whose move it is, and the merged one's its state alone.", (
        tester,
      ) async {
        await openTheirChat(tester, backend);

        expect(
          [
            for (final number in [470, 476, 479, 481]) cardSays(tester, number),
          ],
          [
            'harbor#470 · dd5deef · 3 commits / Nov 16 / fix: Read a tide table with an hour missing / Merged',
            'harbor#476 · a41c9e2 · 5 commits / Yesterday / feat: Depths beside each chart / Open / ✓ 48 checks passed · 9 files +412 −96 / Approved · tvaldez / Open review',
            'harbor#479 · 74271bd · 1 commit / 09:12 / docs: wasm in Safari / Open / ✕ 3 of 48 checks failed · 1 file +12 −3 / Changes requested / Open review',
            'harbor#481 · c09be71 · 2 commits / 13:30 / feat: A week of tides with no network / Draft / 31 of 48 checks done · 14 files +530 −71 / No reviewer / Open review',
          ],
        );
      });

      testWidgets(
        'when the chat shows, '
        "then Open review is gold on the two whose changes you haven't read, and plain on the one you have.",
        (tester) async {
          await openTheirChat(tester, backend);

          expect(
            (
              read: openReviewLook(tester, 476),
              answered: openReviewLook(tester, 479),
              unread: openReviewLook(tester, 481),
            ),
            (
              read: ButtonLook.plain,
              answered: ButtonLook.primary,
              unread: ButtonLook.primary,
            ),
          );
        },
      );

      testWidgets("when the merged one's card is clicked at its foot, "
          'then its review opens beside the chat.', (tester) async {
        await openTheirChat(tester, backend);

        await tester.tapAt(
          tester.getBottomLeft(pullCard(470)) + const Offset(4, -4),
        );
        await letPageSettle(tester);

        expect(shownBeside(tester), 470);
      });
    },
  );

  testWidgets(
    "Given a chat's review of #470, merged, its card the only one there, "
    'when Tab comes on it and Enter is pressed, '
    'then its review opens beside the chat.',
    (tester) async {
      await openTheirChat(tester, SaidPull.backend([FourPulls.merged]));

      await tabTo(tester, pullCard(470));
      await pressOn(tester, LogicalKeyboardKey.enter);
      await letPageSettle(tester);

      expect(shownBeside(tester), 470);
    },
  );

  group(
    "Given a chat's review of #476, open and approved by tvaldez, its 48 checks passed, which you've read, its chat on screen,",
    () {
      late FakeBackend backend;

      setUp(() => backend = SaidPull.backend([FourPulls.approved]));

      testWidgets('when a commit comes that you have yet to read, '
          'then its Open review is gold again.', (tester) async {
        await openTheirChat(tester, backend);

        SaidPull.tell(
          backend,
          FourPulls.approved.as(group: ReviewGroup.toReview),
        );
        await settle(tester);

        expect(openReviewLook(tester, 476), ButtonLook.primary);
      });

      testWidgets(
        "when a commit's push leaves its checks and whose move it is unknown, "
        'then its card says its state and its size, and nothing of either.',
        (tester) async {
          await openTheirChat(tester, backend);

          SaidPull.tell(
            backend,
            FourPulls.approved.as(
              pull: const ReviewPull(state: PullState.open),
            ),
          );
          await settle(tester);

          expect(
            cardSays(tester, 476),
            'harbor#476 · a41c9e2 · 5 commits / Yesterday / feat: Depths beside each chart / Open / 9 files +412 −96 / Open review',
          );
        },
      );

      testWidgets(
        'when it merges, '
        'then its card says its commits, its title and that it merged, with no button.',
        (tester) async {
          await openTheirChat(tester, backend);

          SaidPull.tell(
            backend,
            FourPulls.approved.as(
              pull: const ReviewPull(state: PullState.merged),
            ),
          );
          await settle(tester);

          expect(
            cardSays(tester, 476),
            'harbor#476 · a41c9e2 · 5 commits / Yesterday / feat: Depths beside each chart / Merged',
          );
        },
      );

      testWidgets('when it merges, '
          'then its card closes up a step each frame, to its title.', (
        tester,
      ) async {
        await openTheirChat(tester, backend);

        SaidPull.tell(
          backend,
          FourPulls.approved.as(
            pull: const ReviewPull(state: PullState.merged),
          ),
        );
        await tester.pump();
        final heights = await eachFrame(
          tester,
          motionLimit,
          () => tester.getSize(pullCard(476)).height,
        );
        await settle(tester);

        expect(heights, stepsEachFrameTo(tester.getSize(pullCard(476)).height));
      });

      testWidgets(
        'when it merges under reduced motion, '
        'then the first frame that says merged has its card closed up, its facts and its button gone.',
        (tester) async {
          setReducedMotion(tester);
          await openTheirChat(tester, backend);
          final whole = tester.getSize(pullCard(476)).height;

          SaidPull.tell(
            backend,
            FourPulls.approved.as(
              pull: const ReviewPull(state: PullState.merged),
            ),
          );
          await framesUntilFound(
            tester,
            find.descendant(of: pullCard(476), matching: find.text('Merged')),
          );
          final said = cardSays(tester, 476);
          final first = tester.getSize(pullCard(476)).height;
          await settle(tester);

          expect(
            (
              said: said,
              lower: first < whole,
              still: first == tester.getSize(pullCard(476)).height,
            ),
            (
              said:
                  'harbor#476 · a41c9e2 · 5 commits / Yesterday / feat: Depths beside each chart / Merged',
              lower: true,
              still: true,
            ),
          );
        },
      );

      testWidgets('when it closes and is opened again on GitHub, '
          'then its card is whole again.', (tester) async {
        await openTheirChat(tester, backend);
        final whole = cardSays(tester, 476);

        SaidPull.tell(
          backend,
          FourPulls.approved.as(
            pull: const ReviewPull(state: PullState.closed),
          ),
        );
        await settle(tester);
        final closed = cardSays(tester, 476);
        SaidPull.tell(backend, FourPulls.approved);
        await settle(tester);

        expect(
          (closed: closed == whole, again: cardSays(tester, 476) == whole),
          (closed: false, again: true),
        );
      });
    },
  );

  testWidgets(
    "Given a chat's review of #481, one of its 48 checks failed and two cancelled, "
    'when the chat shows, '
    'then its card says how many failed and how many were cancelled.',
    (tester) async {
      final pull = FourPulls.draft.as(
        pull: const ReviewPull(
          state: PullState.open,
          checks: PullChecks(checks: 48, failedChecks: 1, cancelledChecks: 2),
        ),
      );

      await openTheirChat(tester, SaidPull.backend([pull]));

      expect(
        cardSays(tester, 481),
        contains(' / ✕ 1 of 48 checks failed, 2 cancelled · 14 files '),
      );
    },
  );

  testWidgets("Given a chat's review of #481, whose repository runs no checks, "
      'when the chat shows, '
      'then its card says its size alone under its title.', (tester) async {
    final pull = FourPulls.draft.as(
      pull: const ReviewPull(
        state: PullState.open,
        checks: PullChecks(checks: 0),
      ),
    );

    await openTheirChat(tester, SaidPull.backend([pull]));

    expect(
      cardSays(tester, 481),
      contains(' / Open / 14 files +530 −71 / Open review'),
    );
  });

  testWidgets(
    "Given a chat's review of #470, merged, whose commits and size the server lost as it closed, "
    'when the chat shows, '
    'then its card says its last commit, its title and that it merged, and no count.',
    (tester) async {
      final emptied = SaidPull(
        number: 470,
        title: 'fix: Read a tide table with an hour missing',
        head: 'dd5deef5e4d3c2b1a09f8e7d6c5b4a3928170650',
        commits: 0,
        size: null,
        pull: const ReviewPull(state: PullState.merged),
        group: ReviewGroup.reviewed,
        at: DateTime(2026, 11, 16, 11),
      );

      await openTheirChat(tester, SaidPull.backend([emptied]));

      expect(
        cardSays(tester, 470),
        'harbor#470 · dd5deef / Nov 16 / fix: Read a tide table with an hour missing / Merged',
      );
    },
  );

  testWidgets(
    "Given a chat's review of #470 from a server that tells none of how its PR stands, and says it has 0 commits, "
    'when the chat shows, '
    'then its card says its last commit and its title, with no count, its Open review gold.',
    (tester) async {
      final older = SaidPull(
        number: 470,
        title: 'fix: Read a tide table with an hour missing',
        head: 'dd5deef5e4d3c2b1a09f8e7d6c5b4a3928170650',
        commits: 0,
        size: null,
        pull: null,
        group: null,
        at: DateTime(2026, 11, 16, 11),
      );

      await openTheirChat(tester, SaidPull.backend([older]));

      expect(
        (says: cardSays(tester, 470), look: openReviewLook(tester, 470)),
        (
          says:
              'harbor#470 · dd5deef / Nov 16 / fix: Read a tide table with an hour missing / Open review',
          look: ButtonLook.primary,
        ),
      );
    },
  );

  testWidgets(
    "Given a chat's review of a branch with no PR, of 9 files, not read yet, "
    'when the chat shows, '
    'then its card says its size alone under its title, with no state.',
    (tester) async {
      await openTheirChat(tester, BranchReview.backend());

      expect(
        saidOn(tester, cardTitled('depths against main')),
        'harbor · a41c9e2 · 5 commits / Yesterday / depths against main / 9 files +412 −96 / Open review',
      );
    },
  );
}
