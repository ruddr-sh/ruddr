import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_client/ruddr_client.dart' as wire;
import 'package:ruddr_flutter/src/model/highlight.dart';
import 'package:ruddr_flutter/src/model/page.dart';
import 'package:ruddr_flutter/src/model/review.dart';

import '../support/fake_api.dart';
import '../support/heard.dart';
import 'reviews_wire_test.dart'
    show first, picker, reviewPage, snapshotAt, third;
import 'server_backend_test.dart' show backendOver;

// A review's language on the wire (A102; S116's `code` events,
// `reviews.definition` and `reviews.hover`, S117's tokens of a file's
// lines): the tokens and symbols a file's code brings, one read at another
// head left out, kept through a snapshot after a drop; where a name is
// defined, what its language says of it, and the tokens of lines read.

/// The base every event of the review's is at.
const base = 'b0b0b0b0b0b0b0b0b0b0b0b0b0b0b0b0b0b0b0b0';

/// The picker's code as its language's server read it at [head]: line 11's
/// `return` and `ModelList` at the head, the removed line 11's `return` at
/// the base, a token of a kind the app doesn't know yet, and the change's
/// symbol.
wire.ReviewEvent codeAt(String head) => wire.ReviewEvent(
  kind: wire.ReviewEventKind.code,
  code: wire.ReviewCode(
    base: base,
    head: head,
    path: picker,
    oldTokens: [
      wire.ReviewToken(
        line: 11,
        start: 4,
        length: 6,
        kind: wire.ReviewTokenKind.keyword,
      ),
    ],
    newTokens: [
      wire.ReviewToken(
        line: 11,
        start: 11,
        length: 9,
        kind: wire.ReviewTokenKind.type,
      ),
      wire.ReviewToken(
        line: 11,
        start: 4,
        length: 6,
        kind: wire.ReviewTokenKind.keyword,
      ),
      wire.ReviewToken(
        line: 11,
        start: 21,
        length: 6,
        kind: wire.ReviewTokenKind.unknown,
      ),
    ],
    symbols: {'c1': 'PickerView.build'},
  ),
);

/// [code]'s tokens at [side], each line's as its number and its tokens.
List<String> tokensOf(ReviewFileCode? code, CodeSide side) => [
  for (final MapEntry(:key, :value)
      in (side == CodeSide.base ? code?.base : code?.head)?.entries ??
          const <MapEntry<int, List<CodeToken>>>[])
    '$key ${value.join(', ')}',
];

void main() {
  group('Given the server watching the review, its snapshot come,', () {
    late FakeApi api;
    late StreamController<wire.ReviewEvent> stream;
    late Heard<Review> reviews;

    setUp(() async {
      api = FakeApi();
      reviews = Heard(backendOver(api).watchReview(const PageId(reviewPage)));
      await pumpEventQueue();
      stream = api.reviewStreams[reviewPage]!.last..add(snapshotAt(first));
      await reviews.next;
    });

    test(
      "when the picker's code comes, "
      'then the app has its tokens at the head, in their order along the line, the kind it knows not left out.',
      () async {
        stream.add(codeAt(first));
        final review = await reviews.next;

        expect(tokensOf(review.code[picker], CodeSide.head), [
          '11 keyword 4+6, type 11+9',
        ]);
      },
    );

    test("when the picker's code comes, "
        'then the app has its tokens at the base.', () async {
      stream.add(codeAt(first));
      final review = await reviews.next;

      expect(tokensOf(review.code[picker], CodeSide.base), ['11 keyword 4+6']);
    });

    test("when the picker's code comes, "
        "then the app has its change's symbol.", () async {
      stream.add(codeAt(first));
      final review = await reviews.next;

      expect(review.code[picker]?.symbols, {'c1': 'PickerView.build'});
    });

    test(
      "when the picker's code read at another head comes, then its state moves, "
      'then the app has no code for it.',
      () async {
        stream
          ..add(codeAt(third))
          ..add(
            wire.ReviewEvent(
              kind: wire.ReviewEventKind.state,
              state: snapshotAt(first).state,
            ),
          );
        final review = await reviews.next;

        expect(review.code, isEmpty);
      },
    );

    test(
      "when the picker's code comes, the stream drops and its snapshot comes again, "
      'then the app keeps its code.',
      () async {
        stream.add(codeAt(first));
        await reviews.next;
        final opened = api.reviewOpened;
        await stream.close();
        await opened;
        api.reviewStreams[reviewPage]!.last.add(snapshotAt(first));
        final review = await reviews.next;

        expect(tokensOf(review.code[picker], CodeSide.head), [
          '11 keyword 4+6, type 11+9',
        ]);
      },
    );

    test("when the picker's code comes, then a new head, "
        'then the app has no code for it.', () async {
      stream.add(codeAt(first));
      await reviews.next;
      stream.add(
        wire.ReviewEvent(
          kind: wire.ReviewEventKind.head,
          view: snapshotAt(third).view,
          state: snapshotAt(third).state,
        ),
      );
      final review = await reviews.next;

      expect(review.code, isEmpty);
    });
  });

  group("Given the review's language on the server,", () {
    late FakeApi api;

    setUp(() => api = FakeApi());

    test(
      "when where line 11's ModelList is defined is asked, "
      'then the app has its file, its end, its line, its name and its text.',
      () async {
        api.reviewPlaces[(reviewPage, picker, wire.ReviewSide.head, 11, 11)] = [
          wire.ReviewPlace(
            path: 'lib/model_list.dart',
            side: wire.ReviewSide.head,
            line: 4,
            start: 6,
            length: 9,
            text: 'class ModelList extends StatelessWidget {',
          ),
        ];

        final places = await backendOver(api).reviewDefinition(
          const PageId(reviewPage),
          picker,
          CodeSide.head,
          11,
          11,
        );

        expect(places, [
          (
            path: 'lib/model_list.dart',
            side: CodeSide.head,
            line: 4,
            start: 6,
            length: 9,
            text: 'class ModelList extends StatelessWidget {',
          ),
        ]);
      },
    );

    test("when what line 11's ModelList is is asked, "
        'then the app has what its language says, as written.', () async {
      api.reviewHovers[(reviewPage, picker, wire.ReviewSide.head, 11, 11)] =
          '```dart\nclass ModelList\n```';

      final said = await backendOver(
        api,
      ).reviewHover(const PageId(reviewPage), picker, CodeSide.head, 11, 11);

      expect(said, '```dart\nclass ModelList\n```');
    });

    test("when the picker's lines 2 to 3 at its head are read, "
        'then the app has their tokens by their numbers.', () async {
      api.reviewFiles[(reviewPage, picker, wire.ReviewSide.head)] = [
        'one',
        '  // two',
        'three',
      ];
      api.reviewTokens[(reviewPage, picker, wire.ReviewSide.head)] = [
        wire.ReviewToken(
          line: 2,
          start: 2,
          length: 6,
          kind: wire.ReviewTokenKind.comment,
        ),
      ];

      final read = await backendOver(
        api,
      ).reviewLines(const PageId(reviewPage), picker, CodeSide.head, 2, 3);

      expect(read.tokens, {
        2: [const CodeToken(2, 6, CodeKind.comment)],
      });
    });
  });
}
