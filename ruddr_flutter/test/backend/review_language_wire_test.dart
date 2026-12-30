import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_client/ruddr_client.dart' as wire;
import 'package:ruddr_flutter/src/backend/backend.dart'
    show PackagesNotPrepared;
import 'package:ruddr_flutter/src/backend/server_backend.dart';
import 'package:ruddr_flutter/src/model/highlight.dart';
import 'package:ruddr_flutter/src/model/page.dart';
import 'package:ruddr_flutter/src/model/review.dart';

import '../support/fake_api.dart';
import '../support/heard.dart';
import 'reviews_wire_test.dart'
    show
        first,
        pickChange,
        picker,
        reviewPage,
        snapshotAt,
        stateAt,
        third,
        viewAt;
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

/// The server tells that the review's code came as far as [step], waiting for
/// your word on [waitsFor]'s.
wire.ReviewEvent comesTo(wire.ReviewComingStep step, {String? waitsFor}) =>
    wire.ReviewEvent(
      kind: wire.ReviewEventKind.coming,
      coming: wire.ReviewComing(step: step, waitsFor: waitsFor),
    );

/// The files whose code [api] was asked for, in order.
List<Object?> codesAskedOf(FakeApi api) => [
  for (final call in api.calls)
    if (call.first == 'reviewCode') call[2],
];

void main() {
  group(
    "Given the server watching the review, its snapshot come, and the picker's code read by the server as it's shown (S161),",
    () {
      late FakeApi api;
      late ServerBackend backend;
      late StreamController<wire.ReviewEvent> stream;
      late Heard<Review> reviews;

      /// The server's `reviews.code` calls, each as its page and path.
      List<List<Object?>> codesAsked() => [
        for (final call in api.calls)
          if (call.first == 'reviewCode') call.sublist(1),
      ];

      setUp(() async {
        api = FakeApi()
          ..reviewCodes[(reviewPage, picker)] = codeAt(first).code!;
        backend = backendOver(api);
        reviews = Heard(backend.watchReview(const PageId(reviewPage)));
        await pumpEventQueue();
        stream = api.reviewStreams[reviewPage]!.last..add(snapshotAt(first));
        await reviews.next;
      });

      group('when the review shows the picker twice,', () {
        late Review shown;
        late List<List<Object?>> calls;

        setUp(() async {
          backend
            ..showReviewFile(const PageId(reviewPage), picker)
            ..showReviewFile(const PageId(reviewPage), picker);
          shown = await reviews.next;
          calls = codesAsked();
        });

        test('then the server is asked for its code once.', () {
          expect(calls, [
            [reviewPage, picker],
          ]);
        });

        test('then the app has its tokens at the head.', () {
          expect(tokensOf(shown.code[picker], CodeSide.head), [
            '11 keyword 4+6, type 11+9',
          ]);
        });
      });

      group(
        'when the review shows the picker, its code comes, its head moves, and the review shows it again,',
        () {
          late List<List<Object?>> calls;

          setUp(() async {
            backend.showReviewFile(const PageId(reviewPage), picker);
            await reviews.next;
            stream.add(
              wire.ReviewEvent(
                kind: wire.ReviewEventKind.head,
                view: viewAt(third),
                state: stateAt(third),
              ),
            );
            await reviews.next;
            backend.showReviewFile(const PageId(reviewPage), picker);
            await pumpEventQueue();
            calls = codesAsked();
          });

          test(
            'then the server is asked for its code again at the new head.',
            () {
              expect(calls, [
                [reviewPage, picker],
                [reviewPage, picker],
              ]);
            },
          );
        },
      );

      test(
        "when the review shows the picker, its head moves to the third before the server answers, and the answer comes with the picker's code at the third, "
        'then the app holds no code for the picker.',
        () async {
          final answer = Completer<wire.ReviewCode?>();
          api.reviewCodeAnswers[(reviewPage, picker)] = answer.future;
          backend.showReviewFile(const PageId(reviewPage), picker);
          await pumpEventQueue();
          stream.add(
            wire.ReviewEvent(
              kind: wire.ReviewEventKind.head,
              view: viewAt(third),
              state: stateAt(third),
            ),
          );
          await reviews.next;
          answer.complete(codeAt(third).code);
          await pumpEventQueue();

          expect(reviews.said.last.code[picker], isNull);
        },
      );

      test('when the review shows a file the review doesn\'t hold, '
          'then the server is asked for no code.', () async {
        backend.showReviewFile(const PageId(reviewPage), 'lib/elsewhere.dart');
        await pumpEventQueue();

        expect(codesAsked(), isEmpty);
      });
    },
  );

  group(
    "Given the server watching the review of a pull request by pallas-o, whose packages wait for your word, its snapshot come, the review showing the picker,",
    () {
      late FakeApi api;
      late ServerBackend backend;
      late Heard<Review> reviews;

      setUp(() async {
        api = FakeApi();
        backend = backendOver(api);
        reviews = Heard(backend.watchReview(const PageId(reviewPage)));
        await pumpEventQueue();
        api.reviewStreams[reviewPage]!.last
          ..add(comesTo(wire.ReviewComingStep.ready, waitsFor: 'pallas-o'))
          ..add(snapshotAt(first));
        await reviews.next;
        backend.showReviewFile(const PageId(reviewPage), picker);
        await pumpEventQueue();
      });

      test('when the review shows it again, '
          'then the server is asked for none of its code (S961).', () async {
        backend.showReviewFile(const PageId(reviewPage), picker);
        await pumpEventQueue();

        expect(codesAskedOf(api), isEmpty);
      });

      test(
        'when its packages are prepared, and the review shows the picker again, '
        "then the app has the picker's tokens at the head (S961).",
        () async {
          api.reviewCodes[(reviewPage, picker)] = codeAt(first).code!;

          api.reviewStreams[reviewPage]!.last
            ..add(comesTo(wire.ReviewComingStep.packages))
            ..add(comesTo(wire.ReviewComingStep.ready));
          await pumpEventQueue();
          backend.showReviewFile(const PageId(reviewPage), picker);
          final shown = await reviews.next;

          expect(tokensOf(shown.code[picker], CodeSide.head), [
            '11 keyword 4+6, type 11+9',
          ]);
        },
      );

      test(
        'when a definition is asked, which the server refuses, '
        "then it fails as one whose packages aren't prepared (S961).",
        () async {
          api.reviewLanguageRefusal = wire.AgentException(
            kind: wire.AgentErrorKind.unprepared,
            message: "Its packages aren't prepared.",
          );

          Object? failed;
          try {
            await backend.reviewDefinition(
              const PageId(reviewPage),
              picker,
              CodeSide.head,
              11,
              11,
            );
          } catch (error) {
            failed = error;
          }

          expect(failed, isA<PackagesNotPrepared>());
        },
      );

      test('when what a name is is asked, which the server refuses, '
          'then nothing is said of it (S961).', () async {
        api.reviewLanguageRefusal = wire.AgentException(
          kind: wire.AgentErrorKind.unprepared,
          message: "Its packages aren't prepared.",
        );

        final said = await backend.reviewHover(
          const PageId(reviewPage),
          picker,
          CodeSide.head,
          11,
          11,
        );

        expect(said, isNull);
      });
    },
  );

  test(
    "Given the server watching a pull request's review, its snapshot come, the picker shown, its code on its way, "
    "when its packages come to wait for your word, they're prepared, the picker shows again, and the server answers only then that it had none before, "
    "then the app has the picker's tokens at the head (S961).",
    () async {
      final none = Completer<wire.ReviewCode?>();
      final api = FakeApi()
        ..reviewCodeAnswers[(reviewPage, picker)] = none.future;
      final backend = backendOver(api);
      final reviews = Heard(backend.watchReview(const PageId(reviewPage)));
      await pumpEventQueue();
      final stream = api.reviewStreams[reviewPage]!.last
        ..add(snapshotAt(first));
      await reviews.next;
      backend.showReviewFile(const PageId(reviewPage), picker);
      await pumpEventQueue();
      api.reviewCodeAnswers.remove((reviewPage, picker));
      api.reviewCodes[(reviewPage, picker)] = codeAt(first).code!;

      stream
        ..add(comesTo(wire.ReviewComingStep.ready, waitsFor: 'pallas-o'))
        ..add(comesTo(wire.ReviewComingStep.ready));
      await pumpEventQueue();
      backend.showReviewFile(const PageId(reviewPage), picker);
      none.complete(null);
      final shown = await reviews.next;

      expect(tokensOf(shown.code[picker], CodeSide.head), [
        '11 keyword 4+6, type 11+9',
      ]);
    },
  );

  group(
    "Given the server watching the review, its snapshot come, and the picker's code not read by the server yet, the review showing the picker, which got none (S161),",
    () {
      late FakeApi api;
      late ServerBackend backend;
      late Heard<Review> reviews;

      setUp(() async {
        api = FakeApi();
        backend = backendOver(api);
        reviews = Heard(backend.watchReview(const PageId(reviewPage)));
        await pumpEventQueue();
        api.reviewStreams[reviewPage]!.last.add(snapshotAt(first));
        await reviews.next;
        backend.showReviewFile(const PageId(reviewPage), picker);
        await pumpEventQueue();
      });

      group(
        "when the server reads the picker's code then, and the review shows the picker again,",
        () {
          late Review shown;
          late int asked;

          setUp(() async {
            api.reviewCodes[(reviewPage, picker)] = codeAt(first).code!;
            backend.showReviewFile(const PageId(reviewPage), picker);
            shown = await reviews.next;
            asked = api.calls
                .where((call) => call.first == 'reviewCode')
                .length;
          });

          test('then the server is asked for its code again.', () {
            expect(asked, 2);
          });

          test('then the app has its tokens at the head.', () {
            expect(tokensOf(shown.code[picker], CodeSide.head), [
              '11 keyword 4+6, type 11+9',
            ]);
          });
        },
      );
    },
  );

  group(
    'Given the server watching the review, its snapshot come with lib/picker.g.dart, generated, and lib/logo.png, binary (S161),',
    () {
      late FakeApi api;
      late ServerBackend backend;

      setUp(() async {
        api = FakeApi();
        backend = backendOver(api);
        final reviews = Heard(backend.watchReview(const PageId(reviewPage)));
        await pumpEventQueue();
        api.reviewStreams[reviewPage]!.last.add(
          wire.ReviewEvent(
            kind: wire.ReviewEventKind.snapshot,
            view: viewAt(
              first,
              files: [
                wire.ReviewFile(
                  path: 'lib/picker.g.dart',
                  status: wire.ReviewFileStatus.changed,
                  generated: true,
                  folded: true,
                  binary: false,
                  changes: [pickChange()],
                ),
                wire.ReviewFile(
                  path: 'lib/logo.png',
                  status: wire.ReviewFileStatus.changed,
                  generated: false,
                  binary: true,
                  changes: [],
                ),
              ],
            ),
            state: wire.ReviewState(
              pageId: reviewPage,
              head: first,
              seenHead: first,
              marked: [],
              since: [],
              files: [
                wire.ReviewRow(
                  key: 'lib/picker.g.dart',
                  group: wire.ReviewGroup.generated,
                  changes: 1,
                  marked: 0,
                ),
                wire.ReviewRow(
                  key: 'lib/logo.png',
                  group: wire.ReviewGroup.toReview,
                  changes: 0,
                  marked: 0,
                ),
              ],
              commits: [],
              changed: [],
            ),
          ),
        );
        await reviews.next;
      });

      test(
        'when the review shows both, '
        'then the server is asked for no code, neither file having any.',
        () async {
          backend
            ..showReviewFile(const PageId(reviewPage), 'lib/picker.g.dart')
            ..showReviewFile(const PageId(reviewPage), 'lib/logo.png');
          await pumpEventQueue();

          expect(
            api.calls.where((call) => call.first == 'reviewCode'),
            isEmpty,
          );
        },
      );
    },
  );

  group(
    'Given the server watching the review, its snapshot come with bench/results.json, folded as too long to show whole, its one change r1 carrying none of its lines and its text at the head the blob "results-blob", whose 80,780 lines the server holds (S202),',
    () {
      late FakeApi api;
      late ServerBackend backend;

      setUp(() async {
        api = FakeApi()
          ..reviewBlobs[(reviewPage, 'results-blob')] = 'run\n' * 80780
          ..reviewChangesOf[(
            reviewPage,
            'bench/results.json',
          )] = wire.ReviewChanges(
            base: base,
            head: first,
            path: 'bench/results.json',
            changes: [
              wire.ReviewChange(
                id: 'r1',
                oldStart: 0,
                oldCount: 0,
                newStart: 0,
                newCount: 1,
                lines: [
                  wire.ReviewLine(
                    kind: wire.ReviewLineKind.added,
                    newLine: 1,
                    text: 'run',
                  ),
                ],
                commits: [first],
                added: 1,
              ),
            ],
          );
        backend = backendOver(api);
        final reviews = Heard(backend.watchReview(const PageId(reviewPage)));
        await pumpEventQueue();
        api.reviewStreams[reviewPage]!.last.add(
          wire.ReviewEvent(
            kind: wire.ReviewEventKind.snapshot,
            view: viewAt(
              first,
              files: [
                wire.ReviewFile(
                  path: 'bench/results.json',
                  status: wire.ReviewFileStatus.added,
                  generated: false,
                  folded: true,
                  binary: false,
                  newBlob: 'results-blob',
                  changes: [
                    wire.ReviewChange(
                      id: 'r1',
                      oldStart: 0,
                      oldCount: 0,
                      newStart: 0,
                      newCount: 80780,
                      lines: [],
                      commits: [first],
                    ),
                  ],
                ),
              ],
            ),
            state: wire.ReviewState(
              pageId: reviewPage,
              head: first,
              seenHead: first,
              marked: [],
              since: [],
              files: [
                wire.ReviewRow(
                  key: 'bench/results.json',
                  group: wire.ReviewGroup.toReview,
                  changes: 1,
                  marked: 0,
                ),
              ],
              commits: [],
              changed: [],
            ),
          ),
        );
        await reviews.next;
      });

      test(
        'when the review shows it, '
        'then the server is asked for neither its code nor its text, its lines unread until its fold opens.',
        () async {
          backend.showReviewFile(
            const PageId(reviewPage),
            'bench/results.json',
          );
          await pumpEventQueue();

          expect(
            api.calls.where(
              (call) =>
                  call.first == 'reviewCode' || call.first == 'reviewTexts',
            ),
            isEmpty,
          );
        },
      );

      test(
        'when the review shows it with its fold opened, '
        'then the server is asked for its code once, and never for its text.',
        () async {
          backend.showReviewFile(
            const PageId(reviewPage),
            'bench/results.json',
            opened: true,
          );
          await pumpEventQueue();

          expect(
            [
              for (final call in api.calls)
                if (call.first == 'reviewCode' || call.first == 'reviewTexts')
                  call,
            ],
            [
              ['reviewCode', reviewPage, 'bench/results.json'],
            ],
          );
        },
      );

      test(
        'when its fold reads its lines, the review shows it with its fold opened, and then with its fold closed, as the review opened again shows it, '
        'then the server is asked for its code once, for its fold opened.',
        () async {
          await backend.reviewChanges(
            const PageId(reviewPage),
            'bench/results.json',
          );

          backend.showReviewFile(
            const PageId(reviewPage),
            'bench/results.json',
            opened: true,
          );
          await pumpEventQueue();
          backend.showReviewFile(
            const PageId(reviewPage),
            'bench/results.json',
          );
          await pumpEventQueue();

          expect(
            [
              for (final call in api.calls)
                if (call.first == 'reviewCode') call,
            ],
            [
              ['reviewCode', reviewPage, 'bench/results.json'],
            ],
          );
        },
      );
    },
  );

  group(
    "Given the server watching the review, its snapshot come, and the picker shown, its code read with its base unresolved and none of the base's tokens, the server's code then read resolved (S161, rule A),",
    () {
      late FakeApi api;
      late ServerBackend backend;
      late StreamController<wire.ReviewEvent> stream;
      late Heard<Review> reviews;

      /// The server's `reviews.code` calls.
      int codesAsked() =>
          api.calls.where((call) => call.first == 'reviewCode').length;

      setUp(() async {
        api = FakeApi()
          ..reviewCodes[(reviewPage, picker)] = codeAt(
            first,
          ).code!.copyWith(oldTokens: [], baseResolved: false);
        backend = backendOver(api);
        reviews = Heard(backend.watchReview(const PageId(reviewPage)));
        await pumpEventQueue();
        stream = api.reviewStreams[reviewPage]!.last..add(snapshotAt(first));
        await reviews.next;
        backend.showReviewFile(const PageId(reviewPage), picker);
        await reviews.next;
        api.reviewCodes[(reviewPage, picker)] = codeAt(
          first,
        ).code!.copyWith(baseResolved: true);
      });

      group(
        'when the server announces its base exported, and the review shows the picker again,',
        () {
          late List<String> tokens;
          late int asked;

          setUp(() async {
            stream.add(
              wire.ReviewEvent(
                kind: wire.ReviewEventKind.state,
                state: stateAt(first, resolvedBases: [base]),
              ),
            );
            await reviews.next;
            backend.showReviewFile(const PageId(reviewPage), picker);
            tokens = tokensOf((await reviews.next).code[picker], CodeSide.base);
            asked = codesAsked();
          });

          test('then its code is asked again.', () {
            expect(asked, 2);
          });

          test("then its removed line has the base's tokens.", () {
            expect(tokens, ['11 keyword 4+6']);
          });
        },
      );

      test(
        'when a hover asked at the base answers nothing, the server announcing no export, and the review shows the picker again, '
        'then its code is not asked again, the answer proving nothing.',
        () async {
          await backend.reviewHover(
            const PageId(reviewPage),
            picker,
            CodeSide.base,
            11,
            4,
          );
          backend.showReviewFile(const PageId(reviewPage), picker);
          await pumpEventQueue();

          expect(codesAsked(), 1);
        },
      );
    },
  );

  group(
    "Given the server watching the review, its snapshot come, and the picker shown, its code with none of the base's tokens read unresolved, and read resolved as alike after its export (S161, rule A),",
    () {
      late FakeApi api;
      late ServerBackend backend;
      late StreamController<wire.ReviewEvent> stream;
      late Heard<Review> reviews;

      setUp(() async {
        api = FakeApi()
          ..reviewCodes[(reviewPage, picker)] = codeAt(
            first,
          ).code!.copyWith(oldTokens: [], baseResolved: false);
        backend = backendOver(api);
        reviews = Heard(backend.watchReview(const PageId(reviewPage)));
        await pumpEventQueue();
        stream = api.reviewStreams[reviewPage]!.last..add(snapshotAt(first));
        await reviews.next;
        backend.showReviewFile(const PageId(reviewPage), picker);
        await reviews.next;
        api.reviewCodes[(reviewPage, picker)] = codeAt(
          first,
        ).code!.copyWith(oldTokens: [], baseResolved: true);
      });

      test(
        'when the server announces its base exported, then announces its state again unchanged, and the review shows the picker after each, '
        'then its code is asked again once.',
        () async {
          final resolved = wire.ReviewEvent(
            kind: wire.ReviewEventKind.state,
            state: stateAt(first, resolvedBases: [base]),
          );
          stream.add(resolved);
          await reviews.next;
          backend.showReviewFile(const PageId(reviewPage), picker);
          await reviews.next;
          stream.add(resolved);
          await reviews.next;
          backend.showReviewFile(const PageId(reviewPage), picker);
          await pumpEventQueue();

          expect(
            api.calls.where((call) => call.first == 'reviewCode').length,
            2,
          );
        },
      );
    },
  );

  group(
    "Given the server watching the review, its snapshot come naming no base exported, and the server reading the picker's code with its base resolved, ahead of any announcement naming it (S161, review-speed/p3 A),",
    () {
      late FakeApi api;
      late ServerBackend backend;
      late StreamController<wire.ReviewEvent> stream;
      late Heard<Review> reviews;

      setUp(() async {
        api = FakeApi()
          ..reviewCodes[(reviewPage, picker)] = codeAt(
            first,
          ).code!.copyWith(baseResolved: true);
        backend = backendOver(api);
        reviews = Heard(backend.watchReview(const PageId(reviewPage)));
        await pumpEventQueue();
        stream = api.reviewStreams[reviewPage]!.last..add(snapshotAt(first));
        await reviews.next;
      });

      test(
        'when the review shows the picker and its read comes, '
        'then the app keeps no code for the picker, its evidence ahead of what the server said.',
        () async {
          backend.showReviewFile(const PageId(reviewPage), picker);
          await pumpEventQueue();

          expect(reviews.said.last.code.containsKey(picker), isFalse);
        },
      );

      group(
        'when the review shows the picker and its read comes, the server then announces its base exported, and the review shows the picker again,',
        () {
          late int asked;
          late List<String> tokens;

          setUp(() async {
            backend.showReviewFile(const PageId(reviewPage), picker);
            await pumpEventQueue();
            stream.add(
              wire.ReviewEvent(
                kind: wire.ReviewEventKind.state,
                state: stateAt(first, resolvedBases: [base]),
              ),
            );
            await reviews.next;
            backend.showReviewFile(const PageId(reviewPage), picker);
            tokens = tokensOf((await reviews.next).code[picker], CodeSide.base);
            asked = api.calls
                .where((call) => call.first == 'reviewCode')
                .length;
          });

          test('then its code is asked again.', () {
            expect(asked, 2);
          });

          test("then its removed line has the base's tokens.", () {
            expect(tokens, ['11 keyword 4+6']);
          });
        },
      );
    },
  );

  group(
    'Given the server watching the review, its snapshot come, and the picker shown, its code read still under way at its base (S161, rule A),',
    () {
      late FakeApi api;
      late ServerBackend backend;
      late StreamController<wire.ReviewEvent> stream;
      late Heard<Review> reviews;
      late Completer<wire.ReviewCode?> pending;

      setUp(() async {
        pending = Completer<wire.ReviewCode?>();
        api = FakeApi()
          ..reviewCodeAnswers[(reviewPage, picker)] = pending.future;
        backend = backendOver(api);
        reviews = Heard(backend.watchReview(const PageId(reviewPage)));
        await pumpEventQueue();
        stream = api.reviewStreams[reviewPage]!.last..add(snapshotAt(first));
        await reviews.next;
        backend.showReviewFile(const PageId(reviewPage), picker);
      });

      test(
        "when the folder's base moves, as main takes a commit, and the old base's response then arrives, "
        'then the app keeps no code for the picker, that base no longer its.',
        () async {
          final moved = viewAt(third);
          stream.add(
            wire.ReviewEvent(
              kind: wire.ReviewEventKind.head,
              view: moved.copyWith(
                base: 'c2c2c2c2c2c2c2c2c2c2c2c2c2c2c2c2c2c2c2c2',
              ),
              state: stateAt(third),
            ),
          );
          await reviews.next;
          pending.complete(codeAt(first).code!);
          await pumpEventQueue();

          expect(reviews.said.last.code.containsKey(picker), isFalse);
        },
      );
    },
  );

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
      "when the picker's code read at another head comes and its state moves, "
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

    test("when the picker's code comes and a new head arrives, "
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
        api.reviewDefinitionPlaces[(
          reviewPage,
          picker,
          wire.ReviewSide.head,
          11,
          11,
        )] = [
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

    test(
      'when the symbols named pick are asked (A155), '
      'then the app has pick, a method of PickedModel, at the picker\'s line 41, among the changes.',
      () async {
        api.reviewFoundSymbols[(reviewPage, 'pick')] = [
          wire.ReviewFoundSymbol(
            name: 'pick',
            kind: 6,
            container: 'PickedModel',
            place: wire.ReviewPlace(
              path: picker,
              side: wire.ReviewSide.head,
              line: 41,
              start: 7,
              length: 4,
              text: '  void pick(Model model) {',
              changed: true,
              generated: false,
            ),
          ),
        ];

        final found = await backendOver(
          api,
        ).reviewSymbolsNamed(const PageId(reviewPage), 'pick');

        expect(found, [
          (
            name: 'pick',
            kind: 6,
            container: 'PickedModel',
            place: (
              place: (
                path: picker,
                side: CodeSide.head,
                line: 41,
                start: 7,
                length: 4,
                text: '  void pick(Model model) {',
              ),
              changed: true,
              generated: false,
            ),
          ),
        ]);
      },
    );

    test(
      "when the symbols named pick are asked in unit S2's scope, "
      "then the server is asked of S2's folder alone, and the app has the pick it finds there, at S2's picker's line 41 (S459; review-r5/p2 A).",
      () async {
        wire.ReviewFoundSymbol pickIn(String path) => wire.ReviewFoundSymbol(
          name: 'pick',
          kind: 6,
          container: 'PickedModel',
          place: wire.ReviewPlace(
            path: path,
            side: wire.ReviewSide.head,
            line: 41,
            start: 7,
            length: 4,
            text: '  void pick(Model model) {',
            changed: true,
            generated: false,
          ),
        );
        api.reviewFoundSymbols[(reviewPage, 'pick')] = [pickIn('S1/$picker')];
        api.reviewFoundSymbolsIn[(reviewPage, 'pick', 'S2')] = [
          pickIn('S2/$picker'),
        ];

        final found = await backendOver(
          api,
        ).reviewSymbolsNamed(const PageId(reviewPage), 'pick', folder: 'S2');

        expect(
          (
            folder: [
              for (final call in api.calls)
                if (call.first == 'reviewSymbolsNamed') call.last,
            ].join(', '),
            paths: [
              for (final symbol in found) symbol.place.place.path,
            ].join(', '),
          ),
          (folder: 'S2', paths: 'S2/$picker'),
        );
      },
    );

    test(
      'when the symbols named pick are asked twice (A155), '
      'then the server reads ahead for them by one key, this device\'s.',
      () async {
        final backend = backendOver(api);

        await backend.reviewSymbolsNamed(const PageId(reviewPage), 'pick');
        await backend.reviewSymbolsNamed(const PageId(reviewPage), 'pick');

        final keys = {
          for (final call in api.calls)
            if (call.first == 'reviewSymbolsNamed') call.last,
        };
        expect(
          (keys: keys.length, given: keys.every((key) => key != null)),
          (keys: 1, given: true),
        );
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

  test(
    "Given the server blaming the picker at its head c2c2c2c2, its first and third lines A152's land, its second not committed yet, "
    "when the app asks for the picker's blame, "
    "then it has each line's commit, the one a unit landed naming its unit, member and round.",
    () async {
      final api = FakeApi();
      api.reviewBlames[(reviewPage, picker)] = wire.ReviewBlame(
        path: picker,
        head: 'c2c2c2c2',
        commits: [
          wire.ReviewBlameCommit(
            sha: 'c2c2c2c2',
            author: 'Robin Vale',
            at: DateTime.utc(2026, 11, 6, 12, 31),
            subject: 'feat: The picker keeps its scopes',
            landed: [
              wire.ReviewLanded(
                unit: 'A152',
                member: 'app-implementer',
                round: 3,
              ),
            ],
          ),
          wire.ReviewBlameCommit(sha: '00000000', uncommitted: true),
        ],
        lines: [0, 1, 0],
      );

      final blame = await backendOver(
        api,
      ).reviewBlame(const PageId(reviewPage), picker);

      expect(
        blame,
        CodeBlame(
          path: picker,
          head: 'c2c2c2c2',
          commits: [
            CodeBlameCommit(
              sha: 'c2c2c2c2',
              author: 'Robin Vale',
              at: DateTime.utc(2026, 11, 6, 12, 31),
              subject: 'feat: The picker keeps its scopes',
              landed: const [
                CodeLanded(unit: 'A152', member: 'app-implementer', round: 3),
              ],
            ),
            const CodeBlameCommit(sha: '00000000', uncommitted: true),
          ],
          lines: const [0, 1, 0],
        ),
      );
    },
  );

  group(
    'Given a shown picker awaiting its initial code response, read before its base was exported,',
    () {
      late FakeApi api;
      late ServerBackend backend;
      late StreamController<wire.ReviewEvent> stream;
      late Heard<Review> reviews;
      late Completer<wire.ReviewCode?> pending;

      setUp(() async {
        pending = Completer<wire.ReviewCode?>();
        api = FakeApi()
          ..reviewCodeAnswers[(reviewPage, picker)] = pending.future;
        backend = backendOver(api);
        reviews = Heard(backend.watchReview(const PageId(reviewPage)));
        await pumpEventQueue();
        stream = api.reviewStreams[reviewPage]!.last..add(snapshotAt(first));
        await reviews.next;
        backend.showReviewFile(const PageId(reviewPage), picker);
      });

      group(
        'when the server announces its base exported, the earlier response arrives read unresolved without base tokens, and the picker is shown again,',
        () {
          late List<String> tokens;

          setUp(() async {
            api.reviewCodes[(reviewPage, picker)] = codeAt(
              first,
            ).code!.copyWith(baseResolved: true);
            stream.add(
              wire.ReviewEvent(
                kind: wire.ReviewEventKind.state,
                state: stateAt(first, resolvedBases: [base]),
              ),
            );
            await reviews.next;
            api.reviewCodeAnswers.remove((reviewPage, picker));
            pending.complete(
              codeAt(first).code!.copyWith(oldTokens: [], baseResolved: false),
            );
            // Kept nowhere, it says nothing (review-speed/p3 A).
            await pumpEventQueue();
            backend.showReviewFile(const PageId(reviewPage), picker);
            await pumpEventQueue();
            tokens = tokensOf(reviews.said.last.code[picker], CodeSide.base);
          });

          test('then the shown removal receives the exported base tokens.', () {
            expect(tokens, ['11 keyword 4+6']);
          });
        },
      );

      group(
        'when its base is announced exported, a fresh resolved read arrives before the initial unresolved response, and the picker is shown again,',
        () {
          late List<String> beforeLateResponse;
          late List<String> afterShowingAgain;

          setUp(() async {
            api.reviewCodes[(reviewPage, picker)] = codeAt(
              first,
            ).code!.copyWith(baseResolved: true);
            api.reviewCodeAnswers.remove((reviewPage, picker));
            stream.add(
              wire.ReviewEvent(
                kind: wire.ReviewEventKind.state,
                state: stateAt(first, resolvedBases: [base]),
              ),
            );
            await reviews.next;
            backend.showReviewFile(const PageId(reviewPage), picker);
            beforeLateResponse = tokensOf(
              (await reviews.next).code[picker],
              CodeSide.base,
            );
            pending.complete(
              codeAt(first).code!.copyWith(oldTokens: [], baseResolved: false),
            );
            // Kept nowhere, it says nothing (review-speed/p3 A).
            await pumpEventQueue();
            backend.showReviewFile(const PageId(reviewPage), picker);
            await pumpEventQueue();
            afterShowingAgain = tokensOf(
              reviews.said.last.code[picker],
              CodeSide.base,
            );
          });

          test('then the removal has its exported base tokens again.', () {
            expect(beforeLateResponse, ['11 keyword 4+6']);
            expect(afterShowingAgain, ['11 keyword 4+6']);
          });
        },
      );

      group(
        'when its base is announced exported, the picker is shown again, and the initial unresolved response arrives before the fresh resolved read,',
        () {
          late bool heldAfterLateResponse;
          late List<String> tokens;

          setUp(() async {
            final fresh = Completer<wire.ReviewCode?>();
            api.reviewCodeAnswers[(reviewPage, picker)] = fresh.future;
            stream.add(
              wire.ReviewEvent(
                kind: wire.ReviewEventKind.state,
                state: stateAt(first, resolvedBases: [base]),
              ),
            );
            await reviews.next;
            backend.showReviewFile(const PageId(reviewPage), picker);
            await pumpEventQueue();
            pending.complete(
              codeAt(first).code!.copyWith(oldTokens: [], baseResolved: false),
            );
            await pumpEventQueue();
            heldAfterLateResponse = reviews.said.last.code.containsKey(picker);
            fresh.complete(codeAt(first).code!.copyWith(baseResolved: true));
            tokens = tokensOf((await reviews.next).code[picker], CodeSide.base);
          });

          test('then the late unresolved response is kept nowhere.', () {
            expect(heldAfterLateResponse, isFalse);
          });

          test(
            'then the fresh resolved read gives the removal its exported base tokens.',
            () {
              expect(tokens, ['11 keyword 4+6']);
            },
          );
        },
      );
    },
  );
}
