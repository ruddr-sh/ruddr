import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_client/ruddr_client.dart' as wire;
import 'package:ruddr_flutter/src/model/page.dart';
import 'package:ruddr_flutter/src/model/review.dart';

import '../support/fake_api.dart';
import '../support/heard.dart';
import 'reviews_wire_test.dart' show pickChange, reviewPage, stateAt;
import 'server_backend_test.dart' show backendOver;

// A chat's work's review on the wire (A116; S130's folders): each folder
// with its own commits, each file and commit in its folder; and a file's
// code kept at its own folder's ends, left out at another's.

/// The commits the folders stand at: where both start; herdr's head, and
/// what herdr hasn't committed over it; herdr-optimizer's head.
const base = 'b0b0b0b0b0b0b0b0b0b0b0b0b0b0b0b0b0b0b0b0';
const herdrHead = 'b9b9b9b9b9b9b9b9b9b9b9b9b9b9b9b9b9b9b9b9';
const herdrNow = 'f0f0f0f0f0f0f0f0f0f0f0f0f0f0f0f0f0f0f0f0';
const worktreeHead = 'e2e2e2e2e2e2e2e2e2e2e2e2e2e2e2e2e2e2e2e2';

/// The picker, in herdr-optimizer.
const picker = '../herdr-optimizer/lib/picker.dart';

/// The code of the file at [path] as its language's server read it between
/// [base] and [head], its changes' [symbols].
wire.ReviewEvent codeOf({
  required String path,
  required String base,
  required String head,
  required Map<String, String> symbols,
}) => wire.ReviewEvent(
  kind: wire.ReviewEventKind.code,
  code: wire.ReviewCode(
    base: base,
    head: head,
    path: path,
    oldTokens: [],
    newTokens: [],
    symbols: symbols,
  ),
);

void main() {
  group(
    "Given the server watching the review of a chat's work: herdr, where it started, at its head with what it hasn't committed over it, and herdr-optimizer, the worktree it made, at its own head, the picker changed there by that head's commit,",
    () {
      late FakeApi api;
      late Heard<Review> reviews;
      late wire.ReviewView work;

      setUp(() async {
        work = wire.ReviewView(
          pageId: reviewPage,
          source: wire.ReviewSource.branch,
          branch: 'projects',
          baseBranch: 'main',
          base: base,
          head: herdrNow,
          folders: [
            wire.ReviewFolderView(
              key: '',
              path: '/scratch/herdr',
              name: 'herdr',
              branch: 'projects',
              baseBranch: 'main',
              base: base,
              head: herdrHead,
              uncommitted: herdrNow,
              started: true,
            ),
            wire.ReviewFolderView(
              key: '../herdr-optimizer',
              path: '/scratch/herdr-optimizer',
              name: 'herdr-optimizer',
              branch: 'measure-tokens',
              baseBranch: 'main',
              base: base,
              head: worktreeHead,
            ),
          ],
          files: [
            wire.ReviewFile(
              path: picker,
              folder: '../herdr-optimizer',
              folderPath: 'lib/picker.dart',
              uncommitted: false,
              status: wire.ReviewFileStatus.changed,
              generated: false,
              binary: false,
              changes: [pickChange()],
            ),
          ],
          commits: [
            wire.ReviewCommit(
              sha: worktreeHead,
              key: '../herdr-optimizer@$worktreeHead',
              folder: '../herdr-optimizer',
              subject: 'feat: Pick a model by its name',
              author: 'app-implementer',
              at: DateTime.utc(2026, 11, 6, 16, 10),
              files: [picker],
              changes: ['c1'],
            ),
          ],
        );
        api = FakeApi();
        reviews = Heard(backendOver(api).watchReview(const PageId(reviewPage)));
        await pumpEventQueue();
      });

      test(
        'when its snapshot comes, '
        'then the app has each folder at its own commits, and the picker and its commit in herdr-optimizer.',
        () async {
          api.reviewStreams[reviewPage]!.last.add(
            wire.ReviewEvent(
              kind: wire.ReviewEventKind.snapshot,
              view: work,
              state: stateAt(herdrNow),
            ),
          );
          final review = await reviews.next;

          expect(
            (
              folders: [
                for (final folder in review.folders)
                  '${folder.key} ${folder.name} ${folder.branch} '
                      '${folder.base} ${folder.head} ${folder.uncommitted} '
                      '${folder.started}',
              ].join(', '),
              files: [
                for (final file in review.files)
                  '${file.path} ${file.folderKey} ${file.folderPath} '
                      '${file.uncommitted}',
              ].join(', '),
              commits: [
                for (final commit in review.commits)
                  '${commit.key} ${commit.folderKey} ${commit.uncommitted}',
              ].join(', '),
            ),
            (
              folders:
                  ' herdr projects $base $herdrHead $herdrNow true, '
                  '../herdr-optimizer herdr-optimizer measure-tokens $base '
                  '$worktreeHead null false',
              files: '$picker ../herdr-optimizer lib/picker.dart false',
              commits:
                  '../herdr-optimizer@$worktreeHead ../herdr-optimizer false',
            ),
          );
        },
      );

      test(
        'when its snapshot comes, '
        'then each folder has its full path, where Open in VS Code opens its files (A136).',
        () async {
          api.reviewStreams[reviewPage]!.last.add(
            wire.ReviewEvent(
              kind: wire.ReviewEventKind.snapshot,
              view: work,
              state: stateAt(herdrNow),
            ),
          );
          final review = await reviews.next;

          expect(
            [for (final folder in review.folders) folder.path],
            ['/scratch/herdr', '/scratch/herdr-optimizer'],
          );
        },
      );

      test("when the picker's code comes at herdr-optimizer's commits, "
          'then the app keeps it.', () async {
        api.reviewStreams[reviewPage]!.last
          ..add(
            wire.ReviewEvent(
              kind: wire.ReviewEventKind.snapshot,
              view: work,
              state: stateAt(herdrNow),
            ),
          )
          ..add(
            codeOf(
              path: picker,
              base: base,
              head: worktreeHead,
              symbols: {'c1': 'PickerView.build'},
            ),
          );
        await reviews.next;
        final review = await reviews.next;

        expect(review.code[picker]?.symbols, {'c1': 'PickerView.build'});
      });

      test("when the picker's code comes at herdr's commits, "
          'then the app leaves it out.', () async {
        api.reviewStreams[reviewPage]!.last
          ..add(
            wire.ReviewEvent(
              kind: wire.ReviewEventKind.snapshot,
              view: work,
              state: stateAt(herdrNow),
            ),
          )
          ..add(
            codeOf(
              path: picker,
              base: base,
              head: herdrNow,
              symbols: {'c1': 'PickerView.build'},
            ),
          )
          ..add(
            wire.ReviewEvent(
              kind: wire.ReviewEventKind.state,
              state: stateAt(herdrNow),
            ),
          );
        await reviews.next;
        final review = await reviews.next;

        expect(review.code.containsKey(picker), false);
      });
    },
  );
}
