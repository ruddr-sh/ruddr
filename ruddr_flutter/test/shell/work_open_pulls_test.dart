import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_flutter/src/backend/fake_backend.dart';
import 'package:ruddr_flutter/src/model/pull_standing.dart';
import 'package:ruddr_flutter/src/model/review.dart' show ReviewGroup;

import '../phone/work_pull_titles_test.dart' show openOwnCodeOnPhone;
import '../support/motion.dart' show settle;
import '../support/pull_says.dart';
import '../support/pull_says_fixtures.dart';
import '../support/work_fixtures.dart';
import 'code_door_test.dart' show openCodeDoor;
import 'project_code_test.dart' show openCode, workListed;

// A PR you've read stays in sight in Work while it's open, under Open pull
// requests, between To review and Reviewed, so that you see its checks end and
// its approval come (A796; review-card/p2; design page 158). Everything of that
// is here and in `WorkGroup`.

/// The headings and the titles of the Work on screen, in their order.
List<String> _listed(WidgetTester tester) => [
  for (final row in workListed(tester)) row.split(' / ').first,
];

void main() {
  group(
    "Given a chat's reviews of four PRs: #479, open, its agent's answer unread; #481, a draft you have yet to read; #476, open, and #470, merged, both read; and another chat's work with no PR, read too,",
    () {
      late FakeBackend backend;

      setUp(
        () => backend = SaidPull.backend(
          FourPulls.all,
          others: [CodeWork.implementer2Work],
        ),
      );

      testWidgets(
        "when the project's Code opens, "
        'then the one read that is open stands under Open pull requests, after To review, and the rest of what is read in Reviewed, folded.',
        (tester) async {
          await startOnKestrel(tester, backend);

          await openCode(tester);

          expect(_listed(tester), [
            'WAITING ON YOU 1',
            'docs: wasm in Safari',
            'TO REVIEW 1',
            'feat: A week of tides with no network',
            'OPEN PULL REQUESTS 1',
            'feat: Depths beside each chart',
            'REVIEWED 2',
          ]);
        },
      );

      testWidgets(
        "when the chat's own Code opens on the phone, "
        'then the one read that is open stands under Open pull requests there too.',
        (tester) async {
          await startOnKestrelPhone(tester, backend);

          await openOwnCodeOnPhone(tester, CodeWork.designPages.id);

          expect(_listed(tester), [
            'WAITING ON YOU 1',
            'docs: wasm in Safari',
            'TO REVIEW 1',
            'feat: A week of tides with no network',
            'OPEN PULL REQUESTS 1',
            'feat: Depths beside each chart',
            'REVIEWED 1',
          ]);
        },
      );
    },
  );

  group(
    "Given a chat's review of #476, open and read, in sight in the chat's own Code,",
    () {
      late FakeBackend backend;

      setUp(() => backend = SaidPull.backend([FourPulls.approved]));

      testWidgets('when it merges, '
          'then it folds into Reviewed.', (tester) async {
        await startOnKestrel(tester, backend);
        await openCodeDoor(tester, CodeWork.designPages.id);

        SaidPull.tell(
          backend,
          FourPulls.approved.as(
            pull: const ReviewPull(state: PullState.merged),
          ),
        );
        await settle(tester);

        expect(_listed(tester), ['REVIEWED 1']);
      });

      testWidgets('when a commit comes that you have yet to read, '
          'then it stands under To review.', (tester) async {
        await startOnKestrel(tester, backend);
        await openCodeDoor(tester, CodeWork.designPages.id);

        SaidPull.tell(
          backend,
          FourPulls.approved.as(group: ReviewGroup.toReview),
        );
        await settle(tester);

        expect(_listed(tester), [
          'TO REVIEW 1',
          'feat: Depths beside each chart',
        ]);
      });
    },
  );
}
