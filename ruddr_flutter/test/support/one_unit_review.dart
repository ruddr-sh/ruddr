import 'package:ruddr_flutter/src/backend/fake_backend.dart';
import 'package:ruddr_flutter/src/model/review.dart';
import 'package:ruddr_flutter/src/model/state.dart';

import 'review_fixtures.dart';
import 'state_page_fixtures.dart';

/// Sync v2 with its team's review holding [row]'s patch, one file of a line,
/// and its state holding [unit], which [row] is of (mechanics only).
FakeBackend withOneUnit(StateUnit unit, ReviewUnit row) => TeamReview.backend(
  state: StatePage.today.copyWith(units: [unit]),
  review: TeamReview.reviewOf(
    folders: [
      const ReviewFolder(
        key: '',
        name: 'pebble_sync',
        branch: 'sync-v2',
        base: TeamReview.base,
        head: TeamReview.landed,
        started: true,
      ),
      ReviewFolder(
        key: row.key,
        name: row.name,
        branch: 'sync-v2',
        base: TeamReview.landed,
        head: TeamReview.a110,
      ),
    ],
    units: [row],
    files: [
      ReviewFile(
        path: '${row.key}/lib/sync/retry.dart',
        folderKey: row.key,
        folderPath: 'lib/sync/retry.dart',
        changes: [
          FoldersReview.added('r1', ['retryOnce(upload);'], TeamReview.a110),
        ],
      ),
    ],
    commits: [
      ReviewCommit(
        sha: TeamReview.a110,
        key: '${row.key}@${TeamReview.a110}',
        folderKey: row.key,
        subject: '${row.name}, its patch',
        author: row.member,
        at: StatePage.at(17, 30),
        files: ['${row.key}/lib/sync/retry.dart'],
        changes: const ['r1'],
      ),
    ],
  ),
);
