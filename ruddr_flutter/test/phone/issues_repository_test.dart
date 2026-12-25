import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_flutter/src/backend/fake_backend.dart';
import 'package:ruddr_flutter/src/phone/app_bar.dart' show PhoneBarTitle;

import '../support/fixtures.dart';
import '../support/issues.dart';
import '../support/phone.dart' show phoneStack;
import '../support/phone_issues.dart';
import '../support/project_terminals.dart' show waitOutMotion;
import '../support/repository_door.dart';

// The repository a project's Issues read on the phone (A493, A473;
// github.md, *Which repository a project reads*; design page 116, its rules
// 2 and 5): under Issues in the app bar, the PRs' own door, whose pick
// their list follows.

void main() {
  const source = 'harbor-dev/harbor';
  const fork = 'harbor-owner/harbor';

  testWidgets(
    'Given harbor on GitHub as harbor-dev/harbor alone, '
    'when its Issues show on the phone, '
    'then its app bar says "harbor · harbor-dev/harbor" under Issues in plain words, with no door.',
    (tester) async {
      await startOnIssuesPhone(tester, HarborIssues.backend());

      expect(
        (
          under: underPhoneTitle(tester, 'Issues'),
          doors: repositoryDoor.evaluate().length,
        ),
        (under: 'harbor · harbor-dev/harbor', doors: 0),
      );
    },
  );

  group(
    "Given harbor reading harbor-dev/harbor, the source of your fork, with page 106's issues, "
    'and your fork harbor-owner/harbor with two of its own, #5921 and #12, which gh reads in its folder,',
    () {
      late FakeBackend backend;

      setUp(
        () => backend = HarborIssues.backend(
          harbor: harborForked(
            source: source,
            fork: fork,
            ghDefault: fork,
            reads: source,
          ),
          others: {fork: HarborForkIssues.all},
        ),
      );

      testWidgets(
        'when its Issues show on the phone, '
        'then its app bar names harbor-dev/harbor under Issues as a door after "harbor · ".',
        (tester) async {
          await startOnIssuesPhone(tester, backend);

          expect(
            (
              under: underPhoneTitle(tester, 'Issues'),
              door: find
                  .descendant(
                    of: find.byType(PhoneBarTitle),
                    matching: find.descendant(
                      of: repositoryDoor,
                      matching: find.text(source),
                    ),
                  )
                  .evaluate()
                  .length,
            ),
            (under: 'harbor · harbor-dev/harbor', door: 1),
          );
        },
      );

      testWidgets(
        "when a tap falls 16 px under the door's centre, past its words, "
        'then its sheet opens.',
        (tester) async {
          await startOnIssuesPhone(tester, backend);

          await tester.tapAt(
            tester.getCenter(repositoryDoor) + const Offset(0, 16),
          );
          await waitOutMotion(tester);

          expect((sheetsShown(), repositoryMenu.evaluate().length), (1, 1));
        },
      );

      testWidgets(
        'when the door is tapped and harbor-owner/harbor is tapped in its sheet, '
        'then the sheet goes, the app bar names harbor-owner/harbor, and Collaborators lists its #5921 and #12 alone.',
        (tester) async {
          await startOnIssuesPhone(tester, backend);
          await openRepositories(tester);

          await tester.tap(repositoryRow(fork));
          await waitOutMotion(tester);

          expect(
            (
              sheets: sheetsShown(),
              under: underPhoneTitle(tester, 'Issues'),
              rows: issuesListed(tester).join(' / '),
            ),
            (
              sheets: 0,
              under: 'harbor · harbor-owner/harbor',
              rows: '#5921 / #12',
            ),
          );
        },
      );

      testWidgets(
        'when #5921 is opened, and harbor-owner/harbor is picked on another device, '
        "then the list stands again, that repository's #5921 being another.",
        (tester) async {
          await startOnIssuesPhone(tester, backend);
          await tapIssueRow(tester, 5921);
          final opened = phoneStack(tester).last;

          backend.pickedGitHub(MadeUp.harbor.id, fork);
          await waitOutMotion(tester);

          expect(
            [opened, phoneStack(tester).last],
            ['IssueScreen', 'ProjectScreen'],
          );
        },
      );
    },
  );
}
