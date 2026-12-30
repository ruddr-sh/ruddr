import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_flutter/src/model/issues.dart' show IssueTab;
import 'package:ruddr_flutter/src/shell/github_reach.dart';
import 'package:ruddr_flutter/src/shell/issue_glance.dart' show IssueHeadline;
import 'package:ruddr_flutter/src/shell/review_conversation.dart' show TalkCard;

import '../support/fixtures.dart';
import '../support/issue_beside.dart';
import '../support/issue_threads.dart';
import '../support/issues.dart';
import '../support/motion.dart';
import '../support/phone_issues.dart' show longLocalDatabase;
import '../support/pull_asks.dart' show HarborAsk;
import '../support/pull_requests.dart';

// An issue opened while GitHub is out of reach (L756; github.md, *Reads and
// refresh*): it says since when it stands by the line its list says it by,
// under its head, in its list's place, beside its chat and at a glance, and
// drops it as GitHub is back; nothing you read moves by it.

void main() {
  testWidgets(
    "Given harbor's #6150, GitHub out of reach since it was read 2 h ago, "
    "when it opens in its list's place, "
    'then a line between its head and its post says GitHub is out of reach, as read 2 h ago (L756).',
    (tester) async {
      final backend = HarborIssues.backend()
        ..tellIssue(
          MadeUp.harbor.id,
          HarborIssues.localDatabaseGlance.standing(
            HarborIssues.ago(const Duration(hours: 2)),
          ),
        );

      await openLocalDatabase(tester, backend);

      final head = tester.getRect(inIssue(find.byType(IssueHeadline)));
      final line = tester.getRect(
        inIssue(find.text(GitHubOutOfReach.labelOf('2 h'))),
      );
      final post = tester.getRect(inIssue(find.byType(TalkCard)).first);
      expect(line.top, greaterThanOrEqualTo(head.bottom));
      expect(line.bottom, lessThanOrEqualTo(post.top));
    },
  );

  testWidgets(
    "Given harbor's #6150, GitHub out of reach since it was read 2 h ago, "
    'when it opens at a glance, '
    'then a line between its head and its post says GitHub is out of reach, as read 2 h ago (L756).',
    (tester) async {
      final backend = HarborIssues.backend()
        ..tellIssue(
          MadeUp.harbor.id,
          HarborIssues.localDatabaseGlance.standing(
            HarborIssues.ago(const Duration(hours: 2)),
          ),
        );
      await startOnIssues(tester, backend);
      await showIssueTab(tester, IssueTab.community);

      await shiftClickIssueRow(tester, HarborIssues.localDatabase.number);
      await settle(tester);

      final head = tester.getRect(inGlance(find.byType(IssueHeadline)));
      final line = tester.getRect(
        inGlance(find.text(GitHubOutOfReach.labelOf('2 h'))),
      );
      final post = tester.getRect(inGlance(find.byType(TalkCard)).first);
      expect(line.top, greaterThanOrEqualTo(head.bottom));
      expect(line.bottom, lessThanOrEqualTo(post.top));
    },
  );

  testWidgets(
    "Given harbor's #6150 given to Release notes, GitHub out of reach since it was read 2 h ago, "
    'when it opens beside that chat, '
    'then it says GitHub is out of reach, as read 2 h ago (L756).',
    (tester) async {
      final backend =
          backendGiven(
            HarborIssues.localDatabase,
            worksOn: HarborAsk.releaseNotes.id,
          )..tellIssue(
            MadeUp.harbor.id,
            HarborIssues.localDatabaseGlance
                .answeredBy(HarborAsk.releaseNotes.id)
                .standing(HarborIssues.ago(const Duration(hours: 2))),
          );
      await startOnReleaseNotes(tester, backend);

      await clickOpenIssue(tester);

      expect(
        inIssue(find.text(GitHubOutOfReach.labelOf('2 h'))),
        findsOneWidget,
      );
    },
  );

  testWidgets(
    "Given harbor's #6150 open, GitHub out of reach since it was read 2 h ago, "
    'when GitHub is reached again, '
    'then its post stands under its head with no line between them (L756).',
    (tester) async {
      final backend = HarborIssues.backend()
        ..tellIssue(
          MadeUp.harbor.id,
          HarborIssues.localDatabaseGlance.standing(
            HarborIssues.ago(const Duration(hours: 2)),
          ),
        );
      await openLocalDatabase(tester, backend);
      final stood = inIssue(find.byType(GitHubOutOfReach)).evaluate().length;

      backend.tellIssue(MadeUp.harbor.id, HarborIssues.localDatabaseGlance);
      await settle(tester);

      expect(
        (stood, inIssue(find.byType(GitHubOutOfReach)).evaluate().length),
        (1, 0),
      );
    },
  );

  testWidgets("Given harbor's #6150 open, its 13th comment of 21 in sight, "
      'when GitHub goes out of reach, and is reached again, '
      'then that comment stands where it stood all along (L756).', (
    tester,
  ) async {
    final issue = longLocalDatabase(20);
    final backend = HarborIssues.backend()..tellIssue(MadeUp.harbor.id, issue);
    await openLocalDatabase(tester, backend);
    final read = inIssue(
      find.text('Berth 12 fails the same way here.', findRichText: true),
    );
    await tester.scrollUntilVisible(
      read,
      200,
      scrollable: inIssue(find.byType(Scrollable)).first,
    );
    await settle(tester);
    final stood = tester.getTopLeft(read);

    backend.tellIssue(
      MadeUp.harbor.id,
      issue.standing(HarborIssues.ago(const Duration(hours: 2))),
    );
    await settle(tester);
    final out = tester.getTopLeft(read);
    backend.tellIssue(MadeUp.harbor.id, issue);
    await settle(tester);

    expect([out, tester.getTopLeft(read)], [stood, stood]);
  });
}
