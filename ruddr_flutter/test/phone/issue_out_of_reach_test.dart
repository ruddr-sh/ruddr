import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_flutter/src/shell/github_reach.dart';
import 'package:ruddr_flutter/src/shell/issue_glance.dart' show IssueHeadline;
import 'package:ruddr_flutter/src/shell/review_conversation.dart' show TalkCard;

import '../support/fixtures.dart';
import '../support/issues.dart';
import '../support/phone_issues.dart';
import '../support/project_terminals.dart' show waitOutMotion;
import '../support/pull_requests.dart' show inIssue;

// An issue opened on the phone while GitHub is out of reach (L756): it says
// since when it stands as the desktop's does, under its head.

void main() {
  testWidgets(
    "Given harbor's #6150 on the phone, GitHub out of reach since it was read 2 h ago, "
    'when it opens, '
    'then a line between its head and its post says GitHub is out of reach, as read 2 h ago (L756).',
    (tester) async {
      final backend = HarborIssues.backend()
        ..tellIssue(
          MadeUp.harbor.id,
          HarborIssues.localDatabaseGlance.standing(
            HarborIssues.ago(const Duration(hours: 2)),
          ),
        );

      await openLocalDatabaseOnPhone(tester, backend);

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
    "Given harbor's #6150 open on the phone, GitHub out of reach since it was read 2 h ago, "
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
      await openLocalDatabaseOnPhone(tester, backend);
      final stood = inIssue(find.byType(GitHubOutOfReach)).evaluate().length;

      backend.tellIssue(MadeUp.harbor.id, HarborIssues.localDatabaseGlance);
      await tester.pump();
      await waitOutMotion(tester);

      expect(
        (stood, inIssue(find.byType(GitHubOutOfReach)).evaluate().length),
        (1, 0),
      );
    },
  );
}
