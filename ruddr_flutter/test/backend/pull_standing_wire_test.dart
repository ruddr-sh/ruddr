import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_client/ruddr_client.dart' as wire;
import 'package:ruddr_flutter/src/backend/backend.dart';
import 'package:ruddr_flutter/src/model/page.dart';
import 'package:ruddr_flutter/src/model/project.dart';
import 'package:ruddr_flutter/src/model/pull_request.dart';
import 'package:ruddr_flutter/src/model/pull_standing.dart';
import 'package:ruddr_flutter/src/model/review.dart';

import '../support/fake_api.dart';
import '../support/heard.dart';
import 'pull_requests_wire_test.dart' show harbor, pullRow;
import 'pull_review_wire_test.dart' show githubBy;
import 'reviews_wire_test.dart' show first, picker, reviewPage, stateAt, viewAt;
import 'server_backend_test.dart' show backendOver;

// How a pull request stands on GitHub, on the wire (S1006; A787): its state,
// what GitHub lets you do and who's in its review, on its row and in its
// review, and what you do to it, as the server takes it.

/// A pull request standing as [state], which GitHub lets you do [may] to, with
/// tove's approval of 29 December and the crew's review asked for.
wire.PullRequestStanding _standing(
  wire.PullRequestState state, {
  required List<wire.PullRequestAct> may,
}) => wire.PullRequestStanding(
  state: state,
  may: may,
  reviewers: [
    wire.PullRequestReviewer(
      name: 'tove',
      team: false,
      avatarUrl: 'https://avatars.example/tove',
      asked: false,
      said: wire.ReviewTalkState.approved,
      saidAt: DateTime.utc(2026, 12, 29, 9),
    ),
    wire.PullRequestReviewer(
      name: 'crew',
      team: true,
      asked: true,
      askedAt: DateTime.utc(2026, 12, 29, 8),
    ),
  ],
  login: 'mira',
);

/// The same as the app has it.
PullStanding _stands(PullState state, {required Set<PullAct> may}) =>
    PullStanding(
      state: state,
      may: may,
      reviewers: [
        PullReviewer(
          name: 'tove',
          avatarUrl: 'https://avatars.example/tove',
          said: ReviewTalkState.approved,
          saidAt: DateTime.utc(2026, 12, 29, 9),
        ),
        PullReviewer(
          name: 'crew',
          team: true,
          asked: true,
          askedAt: DateTime.utc(2026, 12, 29, 8),
        ),
      ],
      login: 'mira',
    );

void main() {
  group("Given the server watching harbor's open PRs,", () {
    late FakeApi api;
    late Heard<PullRequests> pulls;

    setUp(() async {
      api = FakeApi();
      pulls = Heard(
        backendOver(api).watchPullRequests(const ProjectId(harbor)),
      );
      await pumpEventQueue();
    });

    test(
      "when its snapshot comes with the draft #11, which GitHub lets you make ready and an act the app doesn't know yet, "
      'then the app has how it stands, but for that act.',
      () async {
        api.pullRequestStreams[harbor]!.last.add(
          wire.PullRequestEvent(
            kind: wire.PullRequestEventKind.snapshot,
            rows: [
              pullRow(
                11,
                title: 'Moor the ferries',
                author: 'mira',
                lane: wire.PullRequestLane.collaborators,
                move: 'No reviewer',
              ).copyWith(
                standing: _standing(
                  wire.PullRequestState.draft,
                  may: [wire.PullRequestAct.ready, wire.PullRequestAct.unknown],
                ),
              ),
            ],
          ),
        );
        final read = await pulls.next;

        expect(
          read.rows.single.standing,
          _stands(PullState.draft, may: {PullAct.ready}),
        );
      },
    );

    test(
      "when its snapshot comes with #11, from a server that doesn't say how it stands, "
      'then the app has nothing of it.',
      () async {
        api.pullRequestStreams[harbor]!.last.add(
          wire.PullRequestEvent(
            kind: wire.PullRequestEventKind.snapshot,
            rows: [
              pullRow(
                11,
                title: 'Moor the ferries',
                author: 'mira',
                lane: wire.PullRequestLane.collaborators,
                move: 'No reviewer',
              ),
            ],
          ),
        );
        final read = await pulls.next;

        expect(read.rows.single.standing, isNull);
      },
    );
  });

  group("Given the server watching PR #212's review,", () {
    late FakeApi api;
    late Backend backend;
    late Heard<Review> reviews;

    setUp(() async {
      api = FakeApi();
      backend = backendOver(api);
      reviews = Heard(backend.watchReview(const PageId(reviewPage)));
      await pumpEventQueue();
    });

    test('when its snapshot comes with a draft, then an event says it is open, '
        'then the app has it a draft, then open.', () async {
      api.reviewStreams[reviewPage]!.last
        ..add(
          wire.ReviewEvent(
            kind: wire.ReviewEventKind.snapshot,
            view: viewAt(first),
            state: stateAt(first),
            standing: _standing(
              wire.PullRequestState.draft,
              may: [wire.PullRequestAct.ready, wire.PullRequestAct.close],
            ),
          ),
        )
        ..add(
          wire.ReviewEvent(
            kind: wire.ReviewEventKind.standing,
            standing: _standing(
              wire.PullRequestState.open,
              may: [wire.PullRequestAct.draft, wire.PullRequestAct.close],
            ),
          ),
        );
      final told = [await reviews.next, await reviews.next];

      expect(
        [for (final review in told) review.pullStanding],
        [
          _stands(PullState.draft, may: {PullAct.ready, PullAct.close}),
          _stands(PullState.open, may: {PullAct.draft, PullAct.close}),
        ],
      );
    });

    test(
      'when its snapshot comes with a draft, then a new head without how it stands, '
      'then the app keeps it a draft.',
      () async {
        api.reviewStreams[reviewPage]!.last
          ..add(
            wire.ReviewEvent(
              kind: wire.ReviewEventKind.snapshot,
              view: viewAt(first),
              state: stateAt(first),
              standing: _standing(wire.PullRequestState.draft, may: []),
            ),
          )
          ..add(
            wire.ReviewEvent(
              kind: wire.ReviewEventKind.head,
              view: viewAt(first),
              state: stateAt(first),
            ),
          );
        await reviews.next;
        final review = await reviews.next;

        expect(review.pullStanding, _stands(PullState.draft, may: {}));
      },
    );

    test('when how it stands comes before its code does, '
        'then the app has it already.', () async {
      final arrivals = Heard(
        backend.watchReviewArrival(const PageId(reviewPage)),
      );
      await pumpEventQueue();

      api.reviewStreams[reviewPage]!.last.add(
        wire.ReviewEvent(
          kind: wire.ReviewEventKind.standing,
          standing: _standing(wire.PullRequestState.draft, may: []),
        ),
      );
      await pumpEventQueue();

      expect(
        arrivals.said.last.pullStanding,
        _stands(PullState.draft, may: {}),
      );
    });

    test(
      'when its snapshot comes with a thread mira resolved on GitHub, which you may open again, '
      'then the app has who, and that you may.',
      () async {
        final github = githubBy('fxschwartz');
        api.reviewStreams[reviewPage]!.last.add(
          wire.ReviewEvent(
            kind: wire.ReviewEventKind.snapshot,
            view: viewAt(first),
            state: stateAt(first),
            github: github.copyWith(
              threads: [
                github.threads.single.copyWith(
                  resolvedBy: 'mira',
                  canMove: true,
                ),
              ],
            ),
          ),
        );
        final thread = (await reviews.next).github!.threads.single;

        expect(
          (path: thread.path, by: thread.resolvedBy, moves: thread.canMove),
          (path: picker, by: 'mira', moves: true),
        );
      },
    );
  });

  group("Given the server holding PR #212's review and harbor's #11,", () {
    late FakeApi api;
    late Backend backend;

    setUp(() {
      api = FakeApi();
      backend = backendOver(api);
    });

    test('when the review closes its PR with your word, '
        'then the server is asked to, on its page, with the word.', () async {
      await backend.movePull(
        const PullOfReview(PageId(reviewPage)),
        PullAct.close,
        word: '#240 has it now.',
      );

      expect(api.calls.single, [
        'movePull',
        reviewPage,
        wire.PullRequestAct.close,
        '#240 has it now.',
      ]);
    });

    test("when #11's row makes it ready, "
        'then the server is asked to, by its project and number.', () async {
      await backend.movePull(
        const PullOfProject(ProjectId(harbor), 11),
        PullAct.ready,
      );

      expect(api.calls.single, [
        'movePull',
        harbor,
        11,
        wire.PullRequestAct.ready,
      ]);
    });

    test("when tove's review and the crew's are asked for, "
        'then the server is asked for both at once.', () async {
      await backend.askForReview(
        const PullOfReview(PageId(reviewPage)),
        people: ['tove'],
        teams: ['crew'],
      );

      expect(api.calls.single, [
        'askForReview',
        reviewPage,
        ['tove'],
        ['crew'],
      ]);
    });

    test("when the crew's ask is taken back, "
        'then the server takes back the team alone.', () async {
      await backend.takeAskBack(
        const PullOfReview(PageId(reviewPage)),
        'crew',
        team: true,
      );

      expect(api.calls.single, [
        'takeAskBack',
        reviewPage,
        <String>[],
        ['crew'],
      ]);
    });

    test('when ri is looked for, '
        "then the app has whom the server finds, and why it's one.", () async {
      api.pullPersons = [
        wire.PullRequestPerson(
          name: 'rider',
          team: false,
          called: 'Rida Eriksen',
          changedFiles: true,
          commented: false,
        ),
      ];

      final found = await backend.pullPeople(
        const PullOfReview(PageId(reviewPage)),
        'ri',
      );

      expect(found, const [
        PullPerson(name: 'rider', called: 'Rida Eriksen', changedFiles: true),
      ]);
      expect(api.calls.single, ['pullPeople', reviewPage, 'ri']);
    });

    test('when thread 501, resolved here before, is resolved on GitHub, '
        'then the server is asked to move the one there alone.', () async {
      await backend.resolveOnGitHub(
        const PageId(reviewPage),
        501,
        resolved: true,
        onGitHubAlone: true,
      );

      expect(api.calls.single, [
        'resolveOnGitHub',
        reviewPage,
        501,
        true,
        'on GitHub alone',
      ]);
    });

    test('when thread 501 is opened again on GitHub, '
        'then the server is asked to open it, not to resolve it.', () async {
      await backend.resolveOnGitHub(
        const PageId(reviewPage),
        501,
        resolved: false,
      );

      expect(api.calls.single, ['resolveOnGitHub', reviewPage, 501, false]);
    });
  });
}
