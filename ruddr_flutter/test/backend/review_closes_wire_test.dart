import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_client/ruddr_client.dart' as wire;
import 'package:ruddr_flutter/src/model/page.dart';
import 'package:ruddr_flutter/src/model/review.dart';

import '../support/fake_api.dart';
import '../support/heard.dart';
import 'reviews_wire_test.dart' show first, reviewPage, stateAt, viewAt;
import 'server_backend_test.dart' show backendOver;

// The issues a pull request closes on the wire (S980; A770), in its review's stream: in
// its snapshot, as an event of their own as they move, and before the snapshot too.

/// The commit that comes after [first].
const _second = 'c2c2c2c2c2c2c2c2c2c2c2c2c2c2c2c2c2c2c2c2';

/// Issue [number], [open] or closed, atlas's own or [repository]'s.
wire.PullRequestIssue _issue(
  int number, {
  bool open = true,
  String? repository,
}) => wire.PullRequestIssue(
  repository: repository,
  number: number,
  title: 'Berth $number',
  open: open,
  comments: 0,
  labels: const [],
  openedAt: DateTime.utc(2026, 11, 20),
);

/// The review's snapshot at [first], closing [closes], and [elsewhere] in other
/// repositories.
wire.ReviewEvent _snapshot({
  List<wire.PullRequestIssue>? closes,
  List<wire.PullRequestIssue>? elsewhere,
}) => wire.ReviewEvent(
  kind: wire.ReviewEventKind.snapshot,
  view: viewAt(first),
  state: stateAt(first),
  closes: closes,
  closesElsewhere: elsewhere,
);

/// The issues [review] closes, each by its number after its repository where it's
/// another's, a closed one said so; null for none told.
String? _closes(Review review) => review.closes
    ?.map(
      (issue) =>
          '${issue.repository ?? ''}#${issue.number}${issue.open ? '' : ' closed'}',
    )
    .join(' ');

void main() {
  group("Given the server watching PR #212's review,", () {
    late FakeApi api;
    late Heard<Review> reviews;

    setUp(() async {
      api = FakeApi();
      reviews = Heard(backendOver(api).watchReview(const PageId(reviewPage)));
      await pumpEventQueue();
    });

    void tell(wire.ReviewEvent event) =>
        api.reviewStreams[reviewPage]!.last.add(event);

    test('when its snapshot comes with #12, open, and #15, closed, '
        'then the app has both, in that order.', () async {
      tell(_snapshot(closes: [_issue(12), _issue(15, open: false)]));
      final review = await reviews.next;

      expect(_closes(review), '#12 #15 closed');
    });

    test("when its snapshot comes from a server that doesn't say, "
        'then the app has none.', () async {
      tell(_snapshot());
      final review = await reviews.next;

      expect(_closes(review), isNull);
    });

    test('when the issues it closes come before its snapshot, which has none, '
        'then the app has them with it.', () async {
      tell(
        wire.ReviewEvent(
          kind: wire.ReviewEventKind.closes,
          closes: [_issue(12)],
        ),
      );
      tell(_snapshot());
      final review = await reviews.next;

      expect(_closes(review), '#12');
    });

    test('when it closed #12 and its description comes to name none, '
        'then the app has none.', () async {
      tell(_snapshot(closes: [_issue(12)]));
      await reviews.next;
      tell(
        wire.ReviewEvent(kind: wire.ReviewEventKind.closes, closes: const []),
      );
      final review = await reviews.next;

      expect(_closes(review), '');
    });

    test('when it closed #12 and a new commit comes, which says nothing of it, '
        'then the app still has #12.', () async {
      tell(_snapshot(closes: [_issue(12)]));
      await reviews.next;
      tell(
        wire.ReviewEvent(
          kind: wire.ReviewEventKind.head,
          view: viewAt(_second),
          state: stateAt(_second),
        ),
      );
      final review = await reviews.next;

      expect(
        (head: review.head, closes: _closes(review)),
        (head: _second, closes: '#12'),
      );
    });

    test(
      "when its snapshot comes with atlas's #12 and, elsewhere, #7 of tide-dev/tide, open, and #12 of pier-dev/pier_docs, closed, "
      "then the app has atlas's, then each other with its repository (A807).",
      () async {
        tell(
          _snapshot(
            closes: [_issue(12)],
            elsewhere: [
              _issue(7, repository: 'tide-dev/tide'),
              _issue(12, open: false, repository: 'pier-dev/pier_docs'),
            ],
          ),
        );
        final review = await reviews.next;

        expect(
          _closes(review),
          '#12 tide-dev/tide#7 pier-dev/pier_docs#12 closed',
        );
      },
    );

    test(
      "when the issues it closes come before its snapshot, which has none, #7 of tide-dev/tide alone, "
      'then the app has it with the snapshot (A807).',
      () async {
        tell(
          wire.ReviewEvent(
            kind: wire.ReviewEventKind.closes,
            closes: const [],
            closesElsewhere: [_issue(7, repository: 'tide-dev/tide')],
          ),
        );
        tell(_snapshot());
        final review = await reviews.next;

        expect(_closes(review), 'tide-dev/tide#7');
      },
    );

    test(
      "when it closed atlas's #12 and comes to close #7 of tide-dev/tide with it, "
      'then the app has both (A807).',
      () async {
        tell(_snapshot(closes: [_issue(12)]));
        await reviews.next;
        tell(
          wire.ReviewEvent(
            kind: wire.ReviewEventKind.closes,
            closes: [_issue(12)],
            closesElsewhere: [_issue(7, repository: 'tide-dev/tide')],
          ),
        );
        final review = await reviews.next;

        expect(_closes(review), '#12 tide-dev/tide#7');
      },
    );

    test(
      "when it closed atlas's #12 and #7 of tide-dev/tide, and comes to close #12 alone, "
      'then the app has #12 alone (A807).',
      () async {
        tell(
          _snapshot(
            closes: [_issue(12)],
            elsewhere: [_issue(7, repository: 'tide-dev/tide')],
          ),
        );
        await reviews.next;
        tell(
          wire.ReviewEvent(
            kind: wire.ReviewEventKind.closes,
            closes: [_issue(12)],
            closesElsewhere: const [],
          ),
        );
        final review = await reviews.next;

        expect(_closes(review), '#12');
      },
    );

    test(
      "when it closed #7 of tide-dev/tide and a new commit comes, which says nothing of it, "
      'then the app still has it (A807).',
      () async {
        tell(
          _snapshot(
            closes: const [],
            elsewhere: [_issue(7, repository: 'tide-dev/tide')],
          ),
        );
        await reviews.next;
        tell(
          wire.ReviewEvent(
            kind: wire.ReviewEventKind.head,
            view: viewAt(_second),
            state: stateAt(_second),
          ),
        );
        final review = await reviews.next;

        expect(
          (head: review.head, closes: _closes(review)),
          (head: _second, closes: 'tide-dev/tide#7'),
        );
      },
    );

    test(
      "when its snapshot comes from a server that says atlas's #12 alone, not which issues of others it closes, "
      'then the app has #12 alone (A807).',
      () async {
        tell(_snapshot(closes: [_issue(12)]));
        final review = await reviews.next;

        expect(_closes(review), '#12');
      },
    );
  });
}
