import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_client/ruddr_client.dart' as wire;
import 'package:ruddr_flutter/src/backend/wire.dart';
import 'package:ruddr_flutter/src/model/page.dart';
import 'package:ruddr_flutter/src/model/review.dart';

import '../support/fake_api.dart';
import '../support/heard.dart';
import 'reviews_wire_test.dart' show reviewPage, stateAt;
import 'server_backend_test.dart' show backendOver;

// A team's review on the wire (A117; S131): its source, its units, each
// where it stands; and a unit's reviewer's finding, an entry of its page's
// thread with its reviewer and round.

/// What landed on the coordinator's branch beyond main, and A1's patch.
const base = 'a0a0a0a0a0a0a0a0a0a0a0a0a0a0a0a0a0a0a0a0';
const landed = 'a9a9a9a9a9a9a9a9a9a9a9a9a9a9a9a9a9a9a9a9';
const patch = 'c1c1c1c1c1c1c1c1c1c1c1c1c1c1c1c1c1c1c1c1';

void main() {
  group(
    "Given the server watching Sync v2's team's review, what landed on sync-v2 and A1's patch, A1 in review in round 3 of the implementer's, reviewed by the reviewer,",
    () {
      late FakeApi api;
      late Heard<Review> reviews;
      late wire.ReviewView team;

      setUp(() async {
        team = wire.ReviewView(
          pageId: reviewPage,
          source: wire.ReviewSource.team,
          title: "The team's work",
          branch: 'sync-v2',
          baseBranch: 'main',
          base: base,
          head: landed,
          folders: [
            wire.ReviewFolderView(
              key: '',
              path: '/scratch/pebble_sync',
              name: 'pebble_sync',
              branch: 'sync-v2',
              baseBranch: 'main',
              base: base,
              head: landed,
              started: true,
            ),
            wire.ReviewFolderView(
              key: 'A1',
              path: '/scratch/pebble_sync',
              name: 'A1',
              branch: 'sync-v2',
              baseBranch: 'sync-v2',
              base: landed,
              head: patch,
            ),
          ],
          units: [
            wire.ReviewUnitView(
              key: 'A1',
              name: 'A1',
              title: 'Conflict resolution',
              member: 'implementer',
              reviewer: 'reviewer',
              status: wire.UnitStatus.review,
              round: 3,
              unitRound: 3,
              base: landed,
              head: patch,
            ),
          ],
          files: [],
          commits: [],
        );
        api = FakeApi();
        reviews = Heard(backendOver(api).watchReview(const PageId(reviewPage)));
        await pumpEventQueue();
      });

      test(
        'when its snapshot comes, '
        "then the app has a team's review, A1 its unit, where it stands and the round it reads.",
        () async {
          api.reviewStreams[reviewPage]!.last.add(
            wire.ReviewEvent(
              kind: wire.ReviewEventKind.snapshot,
              view: team,
              state: stateAt(landed),
            ),
          );
          final review = await reviews.next;

          expect(
            (
              team: review.ofTeam,
              title: review.title,
              units: [
                for (final unit in review.units)
                  '${unit.key} ${unit.name} ${unit.title} ${unit.member} '
                      '${unit.reviewer} ${unit.status.name} ${unit.round}',
              ].join(', '),
            ),
            (
              team: true,
              title: "The team's work",
              units: 'A1 A1 Conflict resolution implementer reviewer review 3',
            ),
          );
        },
      );
    },
  );

  test("Given the reviewer's finding on A1's merge.dart line 12 in round 3, "
      'when the app reads it, '
      'then it is a finding, its own thread, by the reviewer in round 3.', () {
    final entry = pageEntryOf(
      wire.PageEntry(
        id: 'n4',
        kind: wire.PageEntryKind.finding,
        at: DateTime.utc(2026, 11, 14, 18, 40),
        path: 'A1/lib/sync/merge.dart:12',
        element: 'mergeFields(local, remote);',
        address: patch,
        text: 'A field both sides changed keeps the remote one.',
        by: 'reviewer',
        round: 3,
      ),
    );

    expect(
      (
        kind: entry?.kind,
        note: entry?.note,
        by: entry?.by,
        round: entry?.round,
        path: entry?.path,
        words: entry?.words,
      ),
      (
        kind: PageEntryKind.finding,
        note: 'n4',
        by: 'reviewer',
        round: 3,
        path: 'A1/lib/sync/merge.dart:12',
        words: 'A field both sides changed keeps the remote one.',
      ),
    );
  });
}
