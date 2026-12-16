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

/// The commits the folders stand at: where both start; kestrel's head, and
/// what kestrel hasn't committed over it; kestrel-optimizer's head.
const base = 'b0b0b0b0b0b0b0b0b0b0b0b0b0b0b0b0b0b0b0b0';
const kestrelHead = 'b9b9b9b9b9b9b9b9b9b9b9b9b9b9b9b9b9b9b9b9';
const kestrelNow = 'f0f0f0f0f0f0f0f0f0f0f0f0f0f0f0f0f0f0f0f0';
const worktreeHead = 'e2e2e2e2e2e2e2e2e2e2e2e2e2e2e2e2e2e2e2e2';

/// The picker, in kestrel-optimizer.
const picker = '../kestrel-optimizer/lib/picker.dart';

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
    "Given the server watching the review of a chat's work: kestrel, where it started, at its head with what it hasn't committed over it, and kestrel-optimizer, the worktree it made, at its own head, the picker changed there by that head's commit,",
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
          head: kestrelNow,
          folders: [
            wire.ReviewFolderView(
              key: '',
              path: '/scratch/kestrel',
              name: 'kestrel',
              branch: 'projects',
              baseBranch: 'main',
              base: base,
              head: kestrelHead,
              uncommitted: kestrelNow,
              started: true,
            ),
            wire.ReviewFolderView(
              key: '../kestrel-optimizer',
              path: '/scratch/kestrel-optimizer',
              name: 'kestrel-optimizer',
              branch: 'measure-tokens',
              baseBranch: 'main',
              base: base,
              head: worktreeHead,
            ),
          ],
          files: [
            wire.ReviewFile(
              path: picker,
              folder: '../kestrel-optimizer',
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
              key: '../kestrel-optimizer@$worktreeHead',
              folder: '../kestrel-optimizer',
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
        'then the app has each folder at its own commits, and the picker and its commit in kestrel-optimizer.',
        () async {
          api.reviewStreams[reviewPage]!.last.add(
            wire.ReviewEvent(
              kind: wire.ReviewEventKind.snapshot,
              view: work,
              state: stateAt(kestrelNow),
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
                  ' kestrel projects $base $kestrelHead $kestrelNow true, '
                  '../kestrel-optimizer kestrel-optimizer measure-tokens $base '
                  '$worktreeHead null false',
              files: '$picker ../kestrel-optimizer lib/picker.dart false',
              commits:
                  '../kestrel-optimizer@$worktreeHead ../kestrel-optimizer false',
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
              state: stateAt(kestrelNow),
            ),
          );
          final review = await reviews.next;

          expect(
            [for (final folder in review.folders) folder.path],
            ['/scratch/kestrel', '/scratch/kestrel-optimizer'],
          );
        },
      );

      test("when the picker's code comes at kestrel-optimizer's commits, "
          'then the app keeps it.', () async {
        api.reviewStreams[reviewPage]!.last
          ..add(
            wire.ReviewEvent(
              kind: wire.ReviewEventKind.snapshot,
              view: work,
              state: stateAt(kestrelNow),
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

      test("when the picker's code comes at kestrel's commits, "
          'then the app leaves it out.', () async {
        api.reviewStreams[reviewPage]!.last
          ..add(
            wire.ReviewEvent(
              kind: wire.ReviewEventKind.snapshot,
              view: work,
              state: stateAt(kestrelNow),
            ),
          )
          ..add(
            codeOf(
              path: picker,
              base: base,
              head: kestrelNow,
              symbols: {'c1': 'PickerView.build'},
            ),
          )
          ..add(
            wire.ReviewEvent(
              kind: wire.ReviewEventKind.state,
              state: stateAt(kestrelNow),
            ),
          );
        await reviews.next;
        final review = await reviews.next;

        expect(review.code.containsKey(picker), false);
      });
    },
  );
}
