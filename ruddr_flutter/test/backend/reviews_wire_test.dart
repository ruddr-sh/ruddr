import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_client/ruddr_client.dart' as wire;
import 'package:ruddr_flutter/src/backend/backend.dart';
import 'package:ruddr_flutter/src/model/chat.dart';
import 'package:ruddr_flutter/src/model/page.dart';
import 'package:ruddr_flutter/src/model/review.dart';

import '../support/fake_api.dart';
import '../support/heard.dart';
import 'server_backend_test.dart' show backendOver;

// A review on the wire (A101; S115's `reviews`, S117's `reviews.lines`): its
// stream's snapshot, state, new head and kinds the app doesn't know, and
// its snapshot again after a drop; the marks, Seen, Review on a chat and a
// file's lines at either end, and the server's refusals in its words.

/// The review's page, and the picker it changes.
const reviewPage = 7;
const picker = 'lib/picker.dart';

/// The commits it reviews, and a third that lands on it.
const first = 'a1a1a1a1a1a1a1a1a1a1a1a1a1a1a1a1a1a1a1a1';
const third = 'd3d3d3d3d3d3d3d3d3d3d3d3d3d3d3d3d3d3d3d3';

/// The picker's change, as the server sends it: a line around it, one
/// line the first commit took out, and the one it put in.
wire.ReviewChange pickChange() => wire.ReviewChange(
  id: 'c1',
  oldStart: 10,
  oldCount: 2,
  newStart: 10,
  newCount: 2,
  commits: [first],
  lines: [
    wire.ReviewLine(
      kind: wire.ReviewLineKind.context,
      oldLine: 10,
      newLine: 10,
      text: '  Widget build(BuildContext context) {',
    ),
    wire.ReviewLine(
      kind: wire.ReviewLineKind.removed,
      oldLine: 11,
      text: '    return ModelList(models);',
      commit: first,
    ),
    wire.ReviewLine(
      kind: wire.ReviewLineKind.added,
      newLine: 11,
      text: '    return ModelList(models, picked: picked);',
      commit: first,
    ),
  ],
);

/// The review of the picker branch against main, at [head], its file
/// [files] when given, else the picker with its change; read in the
/// folder at [path] through WSL's [wslDistro], when the server says.
wire.ReviewView viewAt(
  String head, {
  List<wire.ReviewFile>? files,
  String? path,
  String? wslDistro,
}) => wire.ReviewView(
  pageId: reviewPage,
  source: wire.ReviewSource.branch,
  branch: 'picker',
  baseBranch: 'main',
  base: 'b0b0b0b0b0b0b0b0b0b0b0b0b0b0b0b0b0b0b0b0',
  head: head,
  path: path,
  wslDistro: wslDistro,
  files:
      files ??
      [
        wire.ReviewFile(
          path: picker,
          status: wire.ReviewFileStatus.changed,
          generated: false,
          binary: false,
          changes: [pickChange()],
        ),
      ],
  commits: [
    wire.ReviewCommit(
      sha: first,
      subject: 'feat: Pick a model by its name',
      author: 'app-implementer',
      at: DateTime.utc(2026, 11, 6, 16, 10),
      files: [picker],
      changes: ['c1'],
    ),
  ],
);

/// Where it stands at [head], with [marked] reviewed.
wire.ReviewState stateAt(
  String head, {
  List<String> marked = const [],
  List<String>? resolvedBases,
  List<wire.ReviewNoteLines>? lines,
}) => wire.ReviewState(
  pageId: reviewPage,
  head: head,
  resolvedBases: resolvedBases,
  lines: lines,
  seenHead: first,
  marked: marked,
  since: [],
  files: [
    wire.ReviewRow(
      key: picker,
      group: marked.isEmpty
          ? wire.ReviewGroup.toReview
          : wire.ReviewGroup.reviewed,
      changes: 1,
      marked: marked.length,
    ),
  ],
  commits: [],
  changed: [],
);

/// The review's snapshot at [head].
wire.ReviewEvent snapshotAt(String head) => wire.ReviewEvent(
  kind: wire.ReviewEventKind.snapshot,
  view: viewAt(head),
  state: stateAt(head),
);

/// Each of [review]'s lines, as its file, its kind, its numbers at the
/// base and the head, and its text.
List<String> linesOf(Review review) => [
  for (final file in review.files)
    for (final change in file.changes)
      for (final line in change.lines)
        '${file.path} ${change.id} ${line.kind.name} '
            '${line.oldLine} ${line.newLine} ${line.text}',
];

void main() {
  group('Given the server watching the review,', () {
    late FakeApi api;
    late Heard<Review> reviews;

    setUp(() async {
      api = FakeApi();
      reviews = Heard(backendOver(api).watchReview(const PageId(reviewPage)));
      await pumpEventQueue();
    });

    test(
      'when its snapshot comes, '
      'then the app has its branch against its base at its head, with its commits.',
      () async {
        api.reviewStreams[reviewPage]!.last.add(snapshotAt(first));
        final review = await reviews.next;

        expect(
          (
            page: review.page,
            branch: review.branch,
            against: review.baseBranch,
            head: review.head,
            commits: [
              for (final commit in review.commits) commit.subject,
            ].join(', '),
          ),
          (
            page: const PageId(reviewPage),
            branch: 'picker',
            against: 'main',
            head: first,
            commits: 'feat: Pick a model by its name',
          ),
        );
      },
    );

    test("when its snapshot comes, a local branch's review (S283), "
        "then the app has it as a chat's work's.", () async {
      api.reviewStreams[reviewPage]!.last.add(
        wire.ReviewEvent(
          kind: wire.ReviewEventKind.snapshot,
          view: viewAt(first).copyWith(source: wire.ReviewSource.local),
          state: stateAt(first),
        ),
      );
      final review = await reviews.next;

      expect(review.source, ReviewSource.branch);
    });

    test(
      "when its snapshot comes, read in kestrel's folder through WSL's Ubuntu, "
      'then the app has where its code lives, that folder through that distro (S184).',
      () async {
        api.reviewStreams[reviewPage]!.last.add(
          wire.ReviewEvent(
            kind: wire.ReviewEventKind.snapshot,
            view: viewAt(
              first,
              path: '/home/you/code/kestrel',
              wslDistro: 'Ubuntu',
            ),
            state: stateAt(first),
          ),
        );
        final review = await reviews.next;

        expect(
          (path: review.path, distro: review.wslDistro),
          (path: '/home/you/code/kestrel', distro: 'Ubuntu'),
        );
      },
    );

    test(
      'when its snapshot comes, '
      "then the app has the picker's change, each line with its kind, its numbers and its text.",
      () async {
        api.reviewStreams[reviewPage]!.last.add(snapshotAt(first));
        final review = await reviews.next;

        expect(linesOf(review), [
          '$picker c1 context 10 10   Widget build(BuildContext context) {',
          '$picker c1 removed 11 null     return ModelList(models);',
          '$picker c1 added null 11     return ModelList(models, picked: picked);',
        ]);
      },
    );

    test(
      'when its state moves after its snapshot, '
      'then the review stands as the state says, its code as it was.',
      () async {
        api.reviewStreams[reviewPage]!.last
          ..add(snapshotAt(first))
          ..add(
            wire.ReviewEvent(
              kind: wire.ReviewEventKind.state,
              state: stateAt(first, marked: ['c1']),
            ),
          );
        await reviews.next;
        final review = await reviews.next;

        expect(
          (
            marked: review.state.marked.join(', '),
            group: review.state.files.single.group,
            lines: linesOf(review).length,
          ),
          (marked: 'c1', group: ReviewGroup.reviewed, lines: 3),
        );
      },
    );

    test(
      'when its snapshot comes with lib/picker.g.dart, generated code standing Generated, '
      'then the app has the file generated, its row under Generated.',
      () async {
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
                  binary: false,
                  changes: [pickChange()],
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
              ],
              commits: [],
              changed: [],
            ),
          ),
        );
        final review = await reviews.next;

        expect(
          (
            generated: review.files.single.generated,
            group: review.state.files.single.group,
          ),
          (generated: true, group: ReviewGroup.generated),
        );
      },
    );

    test(
      'when a state comes before its snapshot, '
      'then the app waits for the snapshot, which gives the review whole.',
      () async {
        api.reviewStreams[reviewPage]!.last
          ..add(
            wire.ReviewEvent(
              kind: wire.ReviewEventKind.state,
              state: stateAt(first, marked: ['c1']),
            ),
          )
          ..add(snapshotAt(first));
        await reviews.next;
        await pumpEventQueue();

        expect(
          [for (final review in reviews.said) review.state.marked.length],
          [0],
        );
      },
    );

    test(
      'when its state moves with where the server places your notes now, n1 carried to lines 42 to 43 and n2 outdated, '
      'then the app has n1 at the head on lines 42 to 43, and n2 on none.',
      () async {
        api.reviewStreams[reviewPage]!.last
          ..add(snapshotAt(first))
          ..add(
            wire.ReviewEvent(
              kind: wire.ReviewEventKind.state,
              state: stateAt(
                first,
                lines: [
                  wire.ReviewNoteLines(
                    note: 'n1',
                    path: '$picker:42-43',
                    side: wire.ReviewSide.head,
                  ),
                  wire.ReviewNoteLines(note: 'n2', side: wire.ReviewSide.head),
                ],
              ),
            ),
          );
        await reviews.next;
        final review = await reviews.next;

        expect(review.state.places, {
          'n1': (path: '$picker:42-43', side: CodeSide.head),
          'n2': (path: null, side: CodeSide.head),
        });
      },
    );

    test('when a new head comes after its snapshot, '
        "then the review is the new head's, whole.", () async {
      api.reviewStreams[reviewPage]!.last
        ..add(snapshotAt(first))
        ..add(
          wire.ReviewEvent(
            kind: wire.ReviewEventKind.head,
            view: viewAt(third, files: []),
            state: stateAt(third),
          ),
        );
      await reviews.next;
      final review = await reviews.next;

      expect(
        (head: review.head, files: review.files.length),
        (head: third, files: 0),
      );
    });

    test(
      "when events of kinds the app doesn't know come between its snapshot and its state, "
      'then they change nothing.',
      () async {
        api.reviewStreams[reviewPage]!.last
          ..add(snapshotAt(first))
          ..add(wire.ReviewEvent(kind: wire.ReviewEventKind.code))
          ..add(wire.ReviewEvent(kind: wire.ReviewEventKind.unknown))
          ..add(
            wire.ReviewEvent(
              kind: wire.ReviewEventKind.state,
              state: stateAt(first, marked: ['c1']),
            ),
          );
        await reviews.next;
        await reviews.next;
        await pumpEventQueue();

        expect(
          [for (final review in reviews.said) review.state.marked.length],
          [0, 1],
        );
      },
    );

    test(
      'when the connection drops after its snapshot, '
      "then the server's next snapshot gives the review whole again.",
      () async {
        api.reviewStreams[reviewPage]!.last.add(snapshotAt(first));
        await reviews.next;
        final opened = api.reviewOpened;
        await api.close();
        await opened;
        api.reviewStreams[reviewPage]!.last.add(snapshotAt(third));
        final review = await reviews.next;

        expect(review.head, third);
      },
    );
  });

  group('Given the review on the server,', () {
    late FakeApi api;
    late Backend backend;

    setUp(() {
      api = FakeApi();
      backend = backendOver(api);
    });

    test('when a change is marked reviewed, '
        'then the server is asked to mark it.', () async {
      await backend.markReview(const PageId(reviewPage), ['c1'], true);

      expect(api.calls.single, [
        'markReview',
        reviewPage,
        ['c1'],
        true,
      ]);
    });

    test('when the picker is marked reviewed, '
        'then the server is asked to mark the file.', () async {
      await backend.markReviewFile(const PageId(reviewPage), picker, true);

      expect(api.calls.single, ['markReviewFile', reviewPage, picker, true]);
    });

    test("when the first commit's mark is taken back, "
        'then the server is asked to take it back.', () async {
      await backend.markReviewCommit(const PageId(reviewPage), first, false);

      expect(api.calls.single, ['markReviewCommit', reviewPage, first, false]);
    });

    test('when the review is seen, '
        'then the server is told so.', () async {
      await backend.seeReview(const PageId(reviewPage));

      expect(api.calls.single, ['seenReview', reviewPage]);
    });

    test(
      "when the review is seen in unit S2's scope, "
      "then the server is told so of S2's folder alone (S459; review-r5/p2 A).",
      () async {
        await backend.seeReview(const PageId(reviewPage), folder: 'S2');

        expect(api.calls.single, ['seenReview', reviewPage, 'S2']);
      },
    );

    test('when the review, closed, is reopened, '
        'then the server is asked to reopen it (S334).', () async {
      await backend.reopenReview(const PageId(reviewPage));

      expect(api.calls.single, ['reopenReview', reviewPage]);
    });

    test('when the server refuses a mark, '
        'then the refusal comes in its words.', () async {
      api.reviewRefusal = wire.AgentException(
        kind: wire.AgentErrorKind.invalid,
        message: 'the review has no change c9',
      );

      await expectLater(
        backend.markReview(const PageId(reviewPage), ['c9'], true),
        throwsA(
          isA<Refused>().having(
            (refused) => refused.reason,
            'reason',
            'The review has no change c9.',
          ),
        ),
      );
    });
  });

  group(
    "Given the picker's four lines at the review's base, read at its head c2c2c2c,",
    () {
      late FakeApi api;

      setUp(() {
        api = FakeApi()
          ..reviewHead = 'c2c2c2c'
          ..reviewFiles[(reviewPage, picker, wire.ReviewSide.base)] = [
            'one',
            'two',
            'three',
            'four',
          ];
      });

      test(
        'when its lines 2 to 3 at the base are read, '
        'then the server is asked for them at the base, and they come from line 2, with the head they were read at.',
        () async {
          final read = await backendOver(
            api,
          ).reviewLines(const PageId(reviewPage), picker, CodeSide.base, 2, 3);

          expect(api.calls.single, [
            'reviewLines',
            reviewPage,
            picker,
            wire.ReviewSide.base,
            2,
            3,
          ]);
          expect(
            (first: read.first, lines: read.lines.join(', '), head: read.head),
            (first: 2, lines: 'two, three', head: 'c2c2c2c'),
          );
        },
      );
    },
  );

  group(
    "Given the generated lib/picker.g.dart's one change g1, which adds its line 1, \"part of picker;\", written by c1c1c1c, as the server reads it,",
    () {
      late FakeApi api;

      setUp(() {
        api = FakeApi()
          ..reviewChangesOf[(
            reviewPage,
            'lib/picker.g.dart',
          )] = wire.ReviewChanges(
            base: 'b0b0b0b0b0b0b0b0b0b0b0b0b0b0b0b0b0b0b0b0',
            head: first,
            path: 'lib/picker.g.dart',
            changes: [
              wire.ReviewChange(
                id: 'g1',
                oldStart: 0,
                oldCount: 0,
                newStart: 0,
                newCount: 1,
                lines: [
                  wire.ReviewLine(
                    kind: wire.ReviewLineKind.added,
                    newLine: 1,
                    text: 'part of picker;',
                  ),
                ],
                commits: ['c1c1c1c'],
                added: 1,
              ),
            ],
          );
      });

      test(
        'when its fold opens, '
        'then the server is asked for its change, which comes with its line, its count and its commit.',
        () async {
          final read = await backendOver(
            api,
          ).reviewChanges(const PageId(reviewPage), 'lib/picker.g.dart');
          final change = read!.changes.single;

          expect(
            [
              api.calls.single,
              change.id,
              [change.oldCount, change.newCount],
              [
                for (final line in change.lines)
                  [line.kind, line.oldLine, line.newLine, line.text],
              ],
              change.commits,
            ],
            [
              ['reviewChanges', reviewPage, 'lib/picker.g.dart'],
              'g1',
              [0, 1],
              [
                [ReviewLineKind.added, null, 1, 'part of picker;'],
              ],
              ['c1c1c1c'],
            ],
          );
        },
      );
    },
  );

  group("Given a chat whose branch the server reviews,", () {
    late FakeApi api;

    setUp(() => api = FakeApi());

    test("when Review is asked for on it, "
        "then the app has the review's page.", () async {
      api.reviewOpens = wire.Page(
        id: reviewPage,
        projectId: 3,
        topic: 'review-picker',
        chatId: 3,
        file: '',
        folder: 'pages/3/review-picker',
        latestVersion: 0,
        openedAt: DateTime.utc(2026, 11, 6, 13, 40),
        heldSince: DateTime.utc(2026, 11, 6, 13, 40),
        kind: wire.PageKind.review,
      );

      final page = await backendOver(api).openReview(const ChatId(3));

      expect(page, const PageId(reviewPage));
    });

    test('when the server refuses Review on it, '
        'then the refusal comes in its words.', () async {
      await expectLater(
        backendOver(api).openReview(const ChatId(3)),
        throwsA(
          isA<Refused>().having(
            (refused) => refused.reason,
            'reason',
            'No review opens.',
          ),
        ),
      );
    });
  });
}
