import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_client/ruddr_client.dart' as wire;
import 'package:ruddr_flutter/src/model/page.dart';
import 'package:ruddr_flutter/src/model/review.dart';

import '../support/fake_api.dart';
import '../support/heard.dart';
import '../support/told_heads.dart' show ToldHead;
import 'reviews_wire_test.dart' show first, reviewPage, stateAt, viewAt;
import 'server_backend_test.dart' show backendOver;

// A PR's checks on the wire (S698; A488): in its review's stream, as a
// snapshot last read them, whole once they're read and once a new commit's
// are, then what moves of them.

/// The commit that comes after [first].
const second = 'c2c2c2c2c2c2c2c2c2c2c2c2c2c2c2c2c2c2c2c2';

/// When the checks began.
final _began = DateTime.utc(2026, 11, 22, 14);

final _lint = wire.ReviewChecksRow(
  id: 'run/1',
  name: 'Analyze',
  state: wire.ReviewChecksState.passed,
  startedAt: _began,
  endedAt: _began.add(const Duration(seconds: 48)),
  url: 'https://github.com/acme/rocket-sled/actions/runs/9/job/1',
);

/// App tests, as it [state]s: failed at [step] after 6 minutes, or running.
wire.ReviewChecksRow _tests(wire.ReviewChecksState state, {String? step}) =>
    wire.ReviewChecksRow(
      id: 'run/2',
      name: 'App tests',
      state: state,
      startedAt: _began,
      endedAt: state == wire.ReviewChecksState.running
          ? null
          : _began.add(const Duration(minutes: 6)),
      step: step,
    );

/// Commit [head]'s checks: Analyze passed, and App tests running.
wire.ReviewChecks _running(String head) => wire.ReviewChecks(
  head: head,
  checks: 2,
  runningChecks: 1,
  failedChecks: 0,
  rows: [_lint, _tests(wire.ReviewChecksState.running)],
);

/// [review]'s checks, as their commit, the counts of the failed and the
/// running, and each row's name and state; null for none read.
String? checksSaid(Review review) => switch (review.checks) {
  final checks? => [
    checks.head,
    '${checks.checks} checks, ${checks.failedChecks} failed, ${checks.runningChecks} running',
    for (final row in checks.rows)
      [row.name, row.state.name, ?row.step].join(' '),
  ].join(' · '),
  null => null,
};

void main() {
  group("Given the server watching PR #212's review,", () {
    late FakeApi api;
    late Heard<Review> reviews;

    setUp(() async {
      api = FakeApi();
      reviews = Heard(backendOver(api).watchReview(const PageId(reviewPage)));
      await pumpEventQueue();
    });

    test('when its snapshot comes with its checks as last read, '
        'then the app has them, their counts and each with its state.', () async {
      api.reviewStreams[reviewPage]!.last.add(
        wire.ReviewEvent(
          kind: wire.ReviewEventKind.snapshot,
          view: viewAt(first),
          state: stateAt(first),
          checks: _running(first),
        ),
      );
      final review = await reviews.next;

      expect(
        checksSaid(review),
        '$first · 2 checks, 0 failed, 1 running · Analyze passed · App tests running',
      );
    });

    test('when its snapshot comes from a server that reads no checks, '
        'then the app has none.', () async {
      api.reviewStreams[reviewPage]!.last.add(
        wire.ReviewEvent(
          kind: wire.ReviewEventKind.snapshot,
          view: viewAt(first),
          state: stateAt(first),
        ),
      );
      final review = await reviews.next;

      expect(checksSaid(review), isNull);
    });

    test(
      'when its snapshot comes with a check that stands some way the app does not know, '
      'then that one says nothing, as a neutral one.',
      () async {
        api.reviewStreams[reviewPage]!.last.add(
          wire.ReviewEvent(
            kind: wire.ReviewEventKind.snapshot,
            view: viewAt(first),
            state: stateAt(first),
            checks: wire.ReviewChecks(
              head: first,
              checks: 1,
              runningChecks: 0,
              failedChecks: 0,
              rows: [_tests(wire.ReviewChecksState.unknown)],
            ),
          ),
        );
        final review = await reviews.next;

        expect(review.checks?.rows.single.state, ReviewChecksState.neutral);
      },
    );
  });

  group("Given PR #212's review shown with its checks, one running,", () {
    late FakeApi api;
    late Heard<Review> reviews;

    setUp(() async {
      api = FakeApi();
      reviews = Heard(backendOver(api).watchReview(const PageId(reviewPage)));
      await pumpEventQueue();
      api.reviewStreams[reviewPage]!.last.add(
        wire.ReviewEvent(
          kind: wire.ReviewEventKind.snapshot,
          view: viewAt(first),
          state: stateAt(first),
          checks: _running(first),
        ),
      );
      await reviews.next;
    });

    test('when the server tells that it failed, and at which step, '
        'then it stands failed there, and Analyze as it was.', () async {
      api.reviewStreams[reviewPage]!.last.add(
        wire.ReviewEvent(
          kind: wire.ReviewEventKind.checksMoved,
          checksMove: wire.ReviewChecksMove(
            head: first,
            checks: 2,
            runningChecks: 0,
            failedChecks: 1,
            failingCheck: 'App tests',
            moved: [
              _tests(wire.ReviewChecksState.failed, step: 'Run the tests'),
            ],
            gone: [],
          ),
        ),
      );
      final review = await reviews.next;

      expect(
        checksSaid(review),
        '$first · 2 checks, 1 failed, 0 running · Analyze passed · App tests failed Run the tests',
      );
    });

    test('when the server tells that it was cancelled, '
        'then it stands cancelled, and one is counted so (S897).', () async {
      api.reviewStreams[reviewPage]!.last.add(
        wire.ReviewEvent(
          kind: wire.ReviewEventKind.checksMoved,
          checksMove: wire.ReviewChecksMove(
            head: first,
            checks: 2,
            runningChecks: 0,
            failedChecks: 0,
            cancelledChecks: 1,
            failingCheck: 'App tests',
            moved: [_tests(wire.ReviewChecksState.cancelled)],
            gone: [],
          ),
        ),
      );
      final checks = (await reviews.next).checks;

      expect(
        (
          checks?.cancelledChecks,
          checks?.standing(ReviewChecksState.cancelled).single.name,
        ),
        (1, 'App tests'),
      );
    });

    test('when a new commit comes, its checks not read yet, '
        'then those of the commit before it stay.', () async {
      api.reviewStreams[reviewPage]!.last.add(
        wire.ReviewEvent(
          kind: wire.ReviewEventKind.head,
          view: viewAt(second),
          state: stateAt(second),
        ),
      );
      final review = await reviews.next;

      expect((review.head, review.checks?.head), (second, first));
    });

    test('when a new commit comes told by what moved, its checks not read yet, '
        'then those of the commit before it stay.', () async {
      final head = ToldHead(
        viewAt(second),
        stateAt(second),
        before: wire.ReviewEvent(
          kind: wire.ReviewEventKind.snapshot,
          view: viewAt(first),
          state: stateAt(first),
        ),
      );
      api.reviewStreams[reviewPage]!.last.add(head.moved);
      final review = await reviews.next;

      expect(head.moved.kind, wire.ReviewEventKind.headMoved);
      expect((review.head, review.checks?.head), (second, first));
    });

    test("when the server tells a new commit's checks, "
        'then they take the place of those before.', () async {
      api.reviewStreams[reviewPage]!.last.add(
        wire.ReviewEvent(
          kind: wire.ReviewEventKind.checks,
          checks: wire.ReviewChecks(
            head: second,
            checks: 1,
            runningChecks: 0,
            failedChecks: 0,
            rows: [_lint],
          ),
        ),
      );
      final review = await reviews.next;

      expect(
        checksSaid(review),
        '$second · 1 checks, 0 failed, 0 running · Analyze passed',
      );
    });
  });
}
