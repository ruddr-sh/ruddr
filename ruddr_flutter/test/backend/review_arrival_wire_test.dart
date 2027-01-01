import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_client/ruddr_client.dart' as wire;
import 'package:ruddr_flutter/src/backend/server_backend.dart';
import 'package:ruddr_flutter/src/model/page.dart';
import 'package:ruddr_flutter/src/model/review.dart';
import 'package:ruddr_flutter/src/model/review_arrival.dart';

import '../support/fake_api.dart';
import '../support/heard.dart';
import 'reviews_wire_test.dart' show first, reviewPage, snapshotAt;
import 'server_backend_test.dart' show backendOver;

// How a review comes on the wire (S875; A662): its steps in its review's own
// stream, before its snapshot too, and there what GitHub says of a PR.

/// That its code came as far as [coming] says.
wire.ReviewEvent _step(wire.ReviewComing coming) =>
    wire.ReviewEvent(kind: wire.ReviewEventKind.coming, coming: coming);

/// What GitHub says of the PR before its code is in: its description alone.
final _said = wire.ReviewEvent(
  kind: wire.ReviewEventKind.github,
  github: wire.ReviewGitHub(
    talk: [
      wire.ReviewTalk(
        kind: wire.ReviewTalkKind.description,
        who: 'mira-k',
        at: DateTime.utc(2026, 11, 22, 14),
        body: 'One parser reads them for both now.',
      ),
    ],
    threads: [],
  ),
);

void main() {
  group("Given the server watching PR #212's review, its code not in,", () {
    late FakeApi api;
    late ServerBackend backend;
    late Heard<Review> reviews;
    late Heard<ReviewArrival> arrivals;

    setUp(() async {
      api = FakeApi();
      backend = backendOver(api);
      reviews = Heard(backend.watchReview(const PageId(reviewPage)));
      arrivals = Heard(backend.watchReviewArrival(const PageId(reviewPage)));
      await pumpEventQueue();
    });

    test('when git counts 1,240 of 2,918 objects, '
        'then its arrival says so, and no review is told.', () async {
      api.reviewStreams[reviewPage]!.single.add(
        _step(
          wire.ReviewComing(
            step: wire.ReviewComingStep.fetch,
            received: 1240,
            objects: 2918,
          ),
        ),
      );
      await pumpEventQueue();

      expect(
        arrivals.said.last.coming,
        const ReviewComing(
          ReviewComingStep.fetch,
          received: 1240,
          objects: 2918,
        ),
      );
      expect(reviews.said, isEmpty);
    });

    test(
      'when its code is ready but for its packages, seven that wait for your word, as pallas-o wrote it, '
      'then its arrival says whose they are (S961).',
      () async {
        api.reviewStreams[reviewPage]!.single.add(
          _step(
            wire.ReviewComing(
              step: wire.ReviewComingStep.ready,
              packages: 7,
              waitsFor: 'pallas-o',
            ),
          ),
        );
        await pumpEventQueue();

        expect(
          arrivals.said.last.coming,
          const ReviewComing(
            ReviewComingStep.ready,
            packages: 7,
            waitsFor: 'pallas-o',
          ),
        );
      },
    );

    test(
      'when its packages wait for your word, and a new commit of it is brought in, its folder made, before the server says they wait still, '
      'then its arrival says so all along (S961).',
      () async {
        final waits = _step(
          wire.ReviewComing(
            step: wire.ReviewComingStep.ready,
            packages: 7,
            waitsFor: 'pallas-o',
          ),
        );
        final stream = api.reviewStreams[reviewPage]!.single..add(waits);
        await pumpEventQueue();
        final told = arrivals.said.length;

        stream.add(
          _step(wire.ReviewComing(step: wire.ReviewComingStep.folder)),
        );
        await pumpEventQueue();
        stream.add(waits);
        await pumpEventQueue();

        expect(
          {
            for (final arrival in arrivals.said.skip(told - 1))
              arrival.coming?.waitsFor,
          },
          {'pallas-o'},
        );
      },
    );

    test(
      'when its packages waited for your word, and the server prepares them, '
      'then its arrival says how many are, and waits for nothing (S961).',
      () async {
        final stream = api.reviewStreams[reviewPage]!.single
          ..add(
            _step(
              wire.ReviewComing(
                step: wire.ReviewComingStep.ready,
                packages: 7,
                waitsFor: 'pallas-o',
              ),
            ),
          );
        await pumpEventQueue();

        stream.add(
          _step(
            wire.ReviewComing(
              step: wire.ReviewComingStep.packages,
              prepared: 0,
              packages: 7,
            ),
          ),
        );
        await pumpEventQueue();

        expect(
          arrivals.said.last.coming,
          const ReviewComing(
            ReviewComingStep.packages,
            prepared: 0,
            packages: 7,
          ),
        );
      },
    );

    test('when you turn its code navigation on, '
        'then the server is told once, of that review (S961).', () async {
      await backend.preparePackages(const PageId(reviewPage));

      expect(
        [
          for (final call in api.calls)
            if (call.first == 'prepare') call,
        ],
        [
          ['prepare', reviewPage],
        ],
      );
    });

    test("when GitHub's conversation comes before its snapshot, "
        'then its arrival has it.', () async {
      api.reviewStreams[reviewPage]!.single.add(_said);
      await pumpEventQueue();

      expect(arrivals.said.last.github?.talk.single.who, 'mira-k');
    });

    test("when the server tells why a package couldn't be prepared, "
        'then its arrival has it by that package (L725).', () async {
      api.reviewStreams[reviewPage]!.single.add(
        _step(
          wire.ReviewComing(
            step: wire.ReviewComingStep.ready,
            prepared: 2,
            packages: 2,
            failed: ['dock'],
            whyFailed: {'dock': 'No version of rope fits.'},
          ),
        ),
      );
      await pumpEventQueue();

      expect(
        arrivals.said.last.coming,
        const ReviewComing(
          ReviewComingStep.ready,
          prepared: 2,
          packages: 2,
          failed: ['dock'],
          whyFailed: {'dock': 'No version of rope fits.'},
        ),
      );
    });

    test(
      "when the server tells why the folder its languages read couldn't be made, "
      'then its arrival has it (S933).',
      () async {
        api.reviewStreams[reviewPage]!.single.add(
          _step(
            wire.ReviewComing(
              step: wire.ReviewComingStep.ready,
              whyNoFolder: "There's no room left for it on this PC.",
            ),
          ),
        );
        await pumpEventQueue();

        expect(
          arrivals.said.last.coming,
          const ReviewComing(
            ReviewComingStep.ready,
            whyNoFolder: "There's no room left for it on this PC.",
          ),
        );
      },
    );

    test('when the folder its languages read is made, '
        'then its packages are what goes.', () async {
      api.reviewStreams[reviewPage]!.single.add(
        _step(wire.ReviewComing(step: wire.ReviewComingStep.folder)),
      );
      await pumpEventQueue();

      expect(
        arrivals.said.last.coming,
        const ReviewComing(ReviewComingStep.packages),
      );
    });

    test('when a step it has no word for comes after a fetch, '
        'then its arrival stays as it was.', () async {
      api.reviewStreams[reviewPage]!.single
        ..add(_step(wire.ReviewComing(step: wire.ReviewComingStep.fetch)))
        ..add(_step(wire.ReviewComing(step: wire.ReviewComingStep.unknown)));
      await pumpEventQueue();

      expect(
        arrivals.said.last.coming,
        const ReviewComing(ReviewComingStep.fetch),
      );
    });

    test('when the server tells a step, '
        'then it is known to tell them.', () async {
      api.reviewStreams[reviewPage]!.single.add(
        _step(wire.ReviewComing(step: wire.ReviewComingStep.files)),
      );
      await pumpEventQueue();

      expect(backend.tellsReviewSteps, isTrue);
    });
  });

  group(
    "Given the server watching PR #212's review, its conversation told and its fetch refused,",
    () {
      late FakeApi api;
      late ServerBackend backend;
      late Heard<ReviewArrival> arrivals;

      setUp(() async {
        api = FakeApi();
        backend = backendOver(api);
        final reading = backend
            .watchReview(const PageId(reviewPage))
            .listen((_) {}, onError: (_) {});
        addTearDown(reading.cancel);
        arrivals = Heard(backend.watchReviewArrival(const PageId(reviewPage)));
        await pumpEventQueue();
        api.reviewStreams[reviewPage]!.single
          ..add(_step(wire.ReviewComing(step: wire.ReviewComingStep.fetch)))
          ..add(_said)
          ..addError(
            wire.AgentException(
              kind: wire.AgentErrorKind.unavailable,
              message: "GitHub didn't send its code.",
            ),
          );
        await pumpEventQueue();
      });

      test(
        'when it is read again, '
        'then its arrival keeps the conversation, its steps to come anew.',
        () async {
          final again = backend
              .watchReview(const PageId(reviewPage))
              .listen((_) {});
          addTearDown(again.cancel);
          await pumpEventQueue();

          expect(
            (arrivals.said.last.coming, arrivals.said.last.github?.talk.length),
            (null, 1),
          );
        },
      );
    },
  );

  group('Given a server from before it told steps,', () {
    late FakeApi api;
    late ServerBackend backend;

    setUp(() async {
      api = FakeApi();
      backend = backendOver(api);
      Heard(backend.watchReview(const PageId(reviewPage)));
      await pumpEventQueue();
    });

    test("when a PR's review comes with no step before it, "
        'then it is known to tell none.', () async {
      final snapshot = snapshotAt(first);

      api.reviewStreams[reviewPage]!.single.add(
        snapshot.copyWith(
          view: snapshot.view!.copyWith(source: wire.ReviewSource.pr),
        ),
      );
      await pumpEventQueue();

      expect(backend.tellsReviewSteps, isFalse);
    });

    test("when a closed PR's review comes with no step before it, "
        'then nothing is known of it yet.', () async {
      final snapshot = snapshotAt(first);

      // As a server tells a closed one: none of its files, nor its commits.
      api.reviewStreams[reviewPage]!.single.add(
        snapshot.copyWith(
          view: snapshot.view!.copyWith(
            source: wire.ReviewSource.pr,
            files: [],
            commits: [],
          ),
        ),
      );
      await pumpEventQueue();

      expect(backend.tellsReviewSteps, isNull);
    });

    test("when a chat's own review comes with no step before it, "
        'then nothing is known of it yet.', () async {
      final snapshot = snapshotAt(first);

      api.reviewStreams[reviewPage]!.single.add(
        snapshot.copyWith(
          view: snapshot.view!.copyWith(source: wire.ReviewSource.branch),
        ),
      );
      await pumpEventQueue();

      expect(backend.tellsReviewSteps, isNull);
    });
  });
}
