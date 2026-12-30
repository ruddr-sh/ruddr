import 'dart:async';

import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_flutter/src/backend/backend.dart' show Refused;
import 'package:ruddr_flutter/src/backend/fake_backend.dart';
import 'package:ruddr_flutter/src/model/pull_standing.dart';
import 'package:ruddr_flutter/src/model/review.dart' show ReviewTalkState;
import 'package:ruddr_flutter/src/shell/decision_view.dart' show ChoiceMark;
import 'package:ruddr_flutter/src/shell/pull_actions.dart';
import 'package:ruddr_flutter/src/widgets/buttons.dart' show Button;
import 'package:ruddr_flutter/src/widgets/glyph.dart' show Glyph, Glyphs;
import 'package:ruddr_flutter/src/widgets/whole_pixels.dart' show WholePixelBox;

import '../support/descendant.dart';
import '../support/keys.dart' show findTip;
import '../support/pages.dart' show letPageSettle;
import '../support/pull_reviews.dart';
import '../support/pull_standing.dart';
import '../support/review_fixtures.dart';
import '../support/reviews.dart';
import '../support/semantics.dart';
import '../support/system.dart' show setSystemBrightness;
import '../support/wait_faces.dart' show faceRead;

// A pull request's reviewers at its Conversation's head, with what each last
// said, and Ask for a review, which picks more, asks one again, or takes back
// an ask (A787; review.md, *A pull request's own actions stand where each
// shows*; pull-actions/p1 A). The phone's: test/phone/pull_actions_test.dart.

const _on = PullOfReview(ReviewPage.id);

const _refusal = Refused(
  'GitHub refused this: “dara-o can no longer read this repository.” Nobody '
  'was asked.',
);

/// What the server says of GitHub silent, which may answer the next time.
const _silence = Refused("GitHub didn't answer.", passes: true);

/// tvaldez, whose review came on 4 November, [said] what it says; and mira-k,
/// asked the same day, who hasn't answered.
PullReviewer _tvaldez(ReviewTalkState said) => PullReviewer(
  name: 'tvaldez',
  said: said,
  saidAt: DateTime(2026, 11, 4, 11),
);
final _miraAsked = PullReviewer(
  name: 'mira-k',
  asked: true,
  askedAt: DateTime(2026, 11, 4, 9),
);

/// What a pull request open on GitHub, [reviewers] in its review, lets you do:
/// ask for a review, and nothing else.
PullStanding _asksFor(List<PullReviewer> reviewers) => PullStanding(
  state: PullState.open,
  may: const {PullAct.ask},
  reviewers: reviewers,
  login: 'you-there',
);

/// Opens the review on [backend], given the window, on its Conversation.
Future<void> _opens(WidgetTester tester, FakeBackend backend) async {
  await startWithReview(tester, backend);
  await openReviewExpanded(tester);
  await openConversation(tester);
}

/// The same, with Ask for a review's card open.
Future<void> _opensAsk(WidgetTester tester, FakeBackend backend) async {
  await _opens(tester, backend);
  await openAsk(tester);
}

void main() {
  readsSemantics();

  testWidgets(
    "Given PR #212's review, tvaldez having commented in it, dara-o approved it and kit-ng asked for changes, and mira-k yet to answer an ask, "
    'when its Conversation is opened, '
    'then they stand at its head in that order, a dot, ✓, ✕ and a ring at their corners, each saying what and when.',
    (tester) async {
      final backend = pullStands(
        _asksFor([
          _tvaldez(ReviewTalkState.commented),
          PullReviewer(
            name: 'dara-o',
            said: ReviewTalkState.approved,
            saidAt: DateTime(2026, 11, 5, 15),
          ),
          PullReviewer(
            name: 'kit-ng',
            said: ReviewTalkState.changesRequested,
            saidAt: DateTime(2026, 11, 3, 10),
          ),
          _miraAsked,
        ]),
      );

      await _opens(tester, backend);

      expect(facesIn(tester, reviewersShown), [
        (name: 'tvaldez', asked: false, mark: null),
        (name: 'dara-o', asked: false, mark: Glyphs.check),
        (name: 'kit-ng', asked: false, mark: Glyphs.x),
        (name: 'mira-k', asked: true, mark: null),
      ]);
      expect(
        [
          for (final says in [
            'tvaldez · Commented on Nov 4',
            'dara-o · Approved yesterday',
            'kit-ng · Asked for changes on Nov 3',
            'mira-k · Asked on Nov 4',
          ])
            find
                .descendant(of: reviewersShown, matching: findTip(says))
                .evaluate()
                .length,
        ],
        [1, 1, 1, 1],
      );
    },
  );

  testWidgets(
    "Given PR #212's review with 24 reviewers, in a window 1000 wide, "
    'when its Conversation is opened in the side panel, '
    'then its head shows as many as it has room for, how many more there are, and Ask for a review as its mark.',
    (tester) async {
      final backend = pullStands(
        _asksFor([
          for (var each = 1; each <= 24; each++)
            PullReviewer(name: 'reader-$each', asked: true),
        ]),
      );
      await startWithReview(tester, backend, size: const Size(1000, 700));
      await openReviewDocked(tester);
      await showReviewList(tester);

      await openConversation(tester);

      final shown = facesIn(tester, reviewersShown).length;
      expect(
        (
          more: find
              .descendant(
                of: reviewersShown,
                matching: find.text('+${24 - shown}'),
              )
              .evaluate()
              .length,
          words: find
              .descendant(of: reviewersShown, matching: find.byType(Button))
              .evaluate()
              .length,
          asks: find
              .descendant(
                of: reviewersShown,
                matching: find.bySemanticsLabel(PullReviewers.askLabel),
              )
              .evaluate()
              .length,
        ),
        (more: 1, words: 0, asks: 1),
      );
    },
  );

  testWidgets(
    "Given PR #212's review, tvaldez having commented in it, which GitHub doesn't let you ask anybody to review, "
    'when its Conversation is opened and the face at its head clicked, '
    "then who's in it is listed, and nothing asks.",
    (tester) async {
      final backend = pullStands(
        PullStanding(
          state: PullState.open,
          reviewers: [_tvaldez(ReviewTalkState.commented)],
        ),
      );
      await _opens(tester, backend);

      await tester.tap(
        find.descendant(
          of: reviewersShown,
          matching: find.byType(ReviewerFace),
        ),
      );
      await letPageSettle(tester);

      expect(askReads(tester), [
        PullAskCard.inIt,
        'tvaldez',
        'Commented on Nov 4',
      ]);
      expect(
        (
          button: find
              .bySemanticsLabel(PullReviewers.askLabel)
              .evaluate()
              .length,
          asked: backend.peopleAsked.length,
        ),
        (button: 0, asked: 0),
      );
    },
  );

  testWidgets(
    "Given PR #212's review of nobody's yet, which GitHub doesn't let you ask anybody to review, "
    'when its Conversation is opened, '
    'then no reviewer nor ask stands at its head.',
    (tester) async {
      final backend = pullStands(const PullStanding(state: PullState.open));

      await _opens(tester, backend);

      expect(
        (
          faces: find.byType(ReviewerFace).evaluate().length,
          button: find
              .bySemanticsLabel(PullReviewers.askLabel)
              .evaluate()
              .length,
        ),
        (faces: 0, button: 0),
      );
    },
  );

  group(
    "Given PR #212's review, tvaldez having commented in it and mira-k asked, GitHub suggesting fxschwartz, who changed its files, and dara-o, who commented on them,",
    () {
      late FakeBackend backend;

      setUp(
        () => backend =
            pullStands(
                _asksFor([_tvaldez(ReviewTalkState.commented), _miraAsked]),
              )
              ..peopleSuggested = const [
                PullPerson(name: 'fxschwartz', changedFiles: true),
                PullPerson(name: 'dara-o', commented: true),
              ]
              ..peopleFound = const [
                PullPerson(name: 'rider', called: 'Rida Eriksen'),
                PullPerson(name: 'readers', team: true, called: 'The readers'),
              ],
      );

      testWidgets(
        'when Ask for a review is clicked, '
        "then it lists whom GitHub suggests and why, then who's in it and what each last said (pull-actions/p1 A).",
        (tester) async {
          await _opens(tester, backend);

          await openAsk(tester);

          expect(askReads(tester), [
            PullAskCard.suggests,
            'fxschwartz',
            PullAskCard.changed,
            'dara-o',
            PullAskCard.commented,
            PullAskCard.inIt,
            'tvaldez',
            'Commented on Nov 4 · ask again',
            'mira-k',
            'Asked on Nov 4',
            PullAskCard.tells,
            'Ask',
          ]);
        },
      );

      testWidgets(
        'when Ask for a review is clicked, and GitHub says whom it suggests a second later, '
        "then who's in it stood there from the start, and stays where it was.",
        (tester) async {
          final says = Completer<void>();
          backend.peopleWait.add(says.future);
          await _opens(tester, backend);

          await openAsk(tester);
          final before = tester.getTopLeft(inAskCard(find.text('mira-k')));
          await tester.pump(const Duration(seconds: 1));
          says.complete();
          await letPageSettle(tester);

          expect(
            (
              mira: tester.getTopLeft(inAskCard(find.text('mira-k'))),
              suggested: inAskCard(find.text('fxschwartz')).evaluate().length,
            ),
            (mira: before, suggested: 1),
          );
        },
      );

      testWidgets('when ri is written in its Find, '
          'then it lists whom GitHub finds by it, and by their names.', (
        tester,
      ) async {
        await _opensAsk(tester, backend);

        await findPeople(tester, 'ri');

        expect(backend.peopleAsked, [(_on, ''), (_on, 'ri')]);
        expect(askReads(tester).take(2), ['rider', 'Rida Eriksen']);
      });

      testWidgets(
        "when ri is written in its Find, and GitHub doesn't answer, "
        'then it says so and why, and whom GitHub suggested stand no more under it.',
        (tester) async {
          await _opensAsk(tester, backend);
          backend.peopleFailure = _silence;

          await findPeople(tester, 'ri');

          expect(faceRead(tester, askCard), [
            'Couldn\'t look for "ri" on GitHub',
            _silence.reason,
          ]);
          expect(inAskCard(find.text('fxschwartz')), findsNothing);
        },
      );

      testWidgets(
        "when ri is written in its Find, GitHub doesn't answer, and what says so is clicked once it does, "
        'then whom it finds are listed.',
        (tester) async {
          await _opensAsk(tester, backend);
          backend.peopleFailure = _silence;
          await findPeople(tester, 'ri');
          backend.peopleFailure = null;

          await tester.tap(
            inAskCard(find.text('Couldn\'t look for "ri" on GitHub')),
          );
          await letPageSettle(tester);

          expect(askReads(tester).take(2), ['rider', 'Rida Eriksen']);
        },
      );

      testWidgets('when fxschwartz is ticked in the light theme, '
          "then its ✓ shows, in another ink than its box's ground.", (
        tester,
      ) async {
        setSystemBrightness(tester, Brightness.light);
        await _opensAsk(tester, backend);

        await tick(tester, 'fxschwartz');

        final ticked = inAskCard(
          find.byWidgetPredicate(
            (widget) => widget is ChoiceMark && widget.picked,
          ),
        );
        final box = tester.widget<WholePixelBox>(
          descendant(of: ticked, matching: find.byType(WholePixelBox)),
        );
        final check = tester.widget<Glyph>(
          descendant(of: ticked, matching: find.byType(Glyph)),
        );
        expect(check.color, isNot(box.decoration.color));
      });

      testWidgets(
        'when fxschwartz and tvaldez are ticked and Ask 2 clicked, '
        'then GitHub is asked for both at once, the card goes, and both stand at the head, asked.',
        (tester) async {
          await _opensAsk(tester, backend);
          await tick(tester, 'fxschwartz');
          await tick(tester, 'tvaldez');

          await pressInAskCard(tester, 'Ask 2');

          expect(
            [
              for (final (on, people, teams) in backend.reviewAsks)
                (on, people.join(', '), teams.join(', ')),
            ],
            [(_on, 'fxschwartz, tvaldez', '')],
          );
          expect(askCard, findsNothing);
          expect(
            [
              for (final each in facesIn(tester, reviewersShown))
                if (each.asked) each.name,
            ],
            ['tvaldez', 'mira-k', 'fxschwartz'],
          );
        },
      );

      testWidgets(
        'when readers is found and ticked, the words cleared, and Ask 1 clicked, '
        'then its tick stands meanwhile, and GitHub is asked for the team.',
        (tester) async {
          await _opensAsk(tester, backend);
          await findPeople(tester, 'readers');
          await tick(tester, 'readers');
          await findPeople(tester, '');

          await pressInAskCard(tester, 'Ask 1');

          expect(
            [
              for (final (_, people, teams) in backend.reviewAsks)
                (people.join(', '), teams.join(', ')),
            ],
            [('', 'readers')],
          );
        },
      );

      testWidgets(
        'when dara-o is ticked and Ask 1 clicked, and GitHub refuses it, '
        "then the card stays with the tick and says why in GitHub's words, and nobody else is asked.",
        (tester) async {
          backend.gitHubRefusal = _refusal;
          await _opensAsk(tester, backend);
          await tick(tester, 'dara-o');

          await pressInAskCard(tester, 'Ask 1');

          expect(
            (
              why: inAskCard(find.text(_refusal.reason)).evaluate().length,
              ticked: inAskCard(find.text('Ask 1')).evaluate().length,
              asked: [
                for (final each in facesIn(tester, reviewersShown))
                  if (each.asked) each.name,
              ].join(', '),
            ),
            (why: 1, ticked: 1, asked: 'mira-k'),
          );
        },
      );

      testWidgets("when ✕ on mira-k's row is clicked, GitHub yet to take it, "
          'then the ask is gone from the card and from the head at once.', (
        tester,
      ) async {
        final takes = Completer<void>();
        addTearDown(takes.complete);
        backend.gitHubTakes.add(takes.future);
        await _opensAsk(tester, backend);

        await tester.tap(
          inAskCard(find.bySemanticsLabel("Take back mira-k's ask")),
        );
        await letPageSettle(tester);

        expect(
          (
            row: inAskCard(find.text('mira-k')).evaluate().length,
            faces: [
              for (final each in facesIn(tester, reviewersShown)) each.name,
            ].join(', '),
            asked: backend.asksTakenBack.single,
          ),
          (row: 0, faces: 'tvaldez', asked: (_on, 'mira-k', team: false)),
        );
      });

      testWidgets("when ✕ on mira-k's row is clicked, and GitHub refuses it, "
          "then the ask is back, and the toast says why in GitHub's words.", (
        tester,
      ) async {
        backend.gitHubRefusal = _refusal;
        await _opensAsk(tester, backend);

        await tester.tap(
          inAskCard(find.bySemanticsLabel("Take back mira-k's ask")),
        );
        await letPageSettle(tester);
        final reported = tester.takeException();

        expect(inAskCard(find.text('mira-k')), findsOneWidget);
        expect(toastReads(tester), [
          "Take back mira-k's review",
          _refusal.reason,
        ]);
        expect('$reported', '$_refusal');
      });
    },
  );
}
