import 'package:ruddr_server/src/generated/protocol.dart';
import 'package:test/test.dart';

import '../github/support/pull_shapes.dart';
import '../hc/support/waits.dart';
import '../integration/test_tools/serverpod_test_tools.dart';
import 'support/pull_on_github.dart';

/// A GitHub thread carries its lines as they were where it was written
/// (S323; review.md: an outdated thread shows its lines as they were):
/// read in the review's clone at its commit, on the head's side; GitHub's
/// own record of them, its first comment's hunk, on the base's, whose
/// commit GitHub doesn't name, and on the head's when the clone lacks its
/// commit, as after a force push; none for a thread on the whole file.
void main() {
  withServerpod(
    'A GitHub thread\'s lines as they were',
    (sessionBuilder, _) {
      const api = PullOnGitHub.api;
      const repository = PullOnGitHub.repository;
      final at = DateTime.utc(2026, 11, 29, 12);

      /// A commit of the PR's that a force push replaced, which no ref of
      /// GitHub's holds any more, so the review's clone never fetched it.
      const replaced = 'f0f0f0f0f0f0f0f0f0f0f0f0f0f0f0f0f0f0f0f0';

      /// GitHub's threads [events] last told, by their first comments' ids.
      Map<int, ReviewGitHubThread> threadsLastToldIn(
        List<ReviewEvent> events,
      ) => {
        for (final thread
            in events
                .lastWhere((event) => event.kind == ReviewEventKind.github)
                .github!
                .threads)
          thread.id: thread,
      };

      group(
        'Given PR acme/rocket-sled#7, whose lib/sled.dart reads "line 1" to "line 5" on main, its commit "feat: Tune the brakes" making line 2 "brakes 2", then "feat: Add grip" making line 4 "grip 4", '
        'and rider\'s outdated thread "Why 2 to 4?" on lib/sled.dart\'s lines 2-4 at "feat: Tune the brakes", its hunk left out, '
        'and rider\'s outdated thread "Why 3 and 4?" on lines 3-4 at a commit a force push replaced, its hunk ending " line 3", "-line 4", "+old grip 4", '
        'and rider\'s outdated thread "Was 2 worn?" on the base\'s line 2 at that commit, its hunk ending "-worn brakes 2", "+soft brakes 2", '
        'and rider\'s thread "Split this file?" on the whole file,',
        () {
          late PullOnGitHub pull;

          setUpAll(() async {
            pull = await pullOnGitHub(
              sessionBuilder,
              author: 'sled-maker',
              description: 'Softer brakes for the hill.',
              commits: [
                (message: 'feat: Tune the brakes', lines: {2: 'brakes 2'}),
                (message: 'feat: Add grip', lines: {4: 'grip 4'}),
              ],
            );
            final [tune, grip] = pull.commits;
            pull.github.putList('$api/pulls/7/comments', [
              reviewCommentShape(
                id: 201,
                review: 41,
                who: 'rider',
                at: DateTime.utc(2026, 11, 29, 11),
                body: 'Why 2 to 4?',
                path: 'lib/sled.dart',
                startLine: 2,
                line: 4,
                commit: tune,
                outdated: true,
                repository: repository,
                number: 7,
              ),
              reviewCommentShape(
                id: 203,
                review: 41,
                who: 'rider',
                at: DateTime.utc(2026, 11, 29, 11),
                body: 'Why 3 and 4?',
                path: 'lib/sled.dart',
                startLine: 3,
                line: 4,
                commit: replaced,
                outdated: true,
                hunk:
                    '@@ -1,5 +1,5 @@\n'
                    ' line 1\n'
                    '-line 2\n'
                    '+soft brakes 2\n'
                    ' line 3\n'
                    '-line 4\n'
                    '+old grip 4',
                repository: repository,
                number: 7,
              ),
              reviewCommentShape(
                id: 204,
                review: 41,
                who: 'rider',
                at: DateTime.utc(2026, 11, 29, 11),
                body: 'Was 2 worn?',
                path: 'lib/sled.dart',
                line: 2,
                side: 'LEFT',
                commit: replaced,
                outdated: true,
                hunk:
                    '@@ -1,5 +1,5 @@\n'
                    ' line 1\n'
                    '-worn brakes 2\n'
                    '+soft brakes 2',
                repository: repository,
                number: 7,
              ),
              reviewCommentShape(
                id: 205,
                review: 41,
                who: 'rider',
                at: DateTime.utc(2026, 11, 29, 11),
                body: 'Split this file?',
                path: 'lib/sled.dart',
                onFile: true,
                commit: grip,
                hunk:
                    '@@ -1,5 +1,5 @@\n'
                    ' line 1',
                repository: repository,
                number: 7,
              ),
            ], modified: at);
            await pull.open();
          });

          group('when a device follows its review,', () {
            late Map<int, ReviewGitHubThread> threads;

            setUpAll(() async {
              threads = threadsLastToldIn(await pull.readByDevice());
            });

            test(
              'then "Why 2 to 4?" carries lines 2-4 as "feat: Tune the brakes" had them, before "grip 4".',
              () {
                expect(threads[201]!.text, 'brakes 2\nline 3\nline 4');
              },
            );

            test(
              'then "Why 3 and 4?" carries its hunk\'s lines 3-4 on the head\'s side, without their marks.',
              () {
                expect(threads[203]!.text, 'line 3\nold grip 4');
              },
            );

            test(
              'then "Was 2 worn?" carries its hunk\'s line 2 on the base\'s side, without its mark.',
              () {
                expect(threads[204]!.text, 'worn brakes 2');
              },
            );

            test('then "Split this file?" carries none.', () {
              expect(threads[205]!.text, isNull);
            });
          });
        },
      );

      group(
        'Given PR acme/rocket-sled#7, whose commit "feat: Tune the brakes" makes lib/sled.dart\'s line 2 "brakes 2", '
        'and rider\'s outdated thread "Why 2?" on its lines 1-2 at a commit a force push replaced, its hunk ending "+soft brakes 2", '
        'and its review read by a device,',
        () {
          late PullOnGitHub pull;
          late List<ReviewEvent> events;

          setUpAll(() async {
            pull = await pullOnGitHub(
              sessionBuilder,
              author: 'sled-maker',
              description: 'Softer brakes for the hill.',
              commits: [
                (message: 'feat: Tune the brakes', lines: {2: 'brakes 2'}),
              ],
            );
            pull.github.putList('$api/pulls/7/comments', [
              reviewCommentShape(
                id: 301,
                review: 41,
                who: 'rider',
                at: DateTime.utc(2026, 11, 29, 11),
                body: 'Why 2?',
                path: 'lib/sled.dart',
                startLine: 1,
                line: 2,
                commit: replaced,
                outdated: true,
                hunk:
                    '@@ -1,5 +1,5 @@\n'
                    ' line 1\n'
                    '-line 2\n'
                    '+soft brakes 2',
                repository: repository,
                number: 7,
              ),
            ], modified: at);
            await pull.open();
            events = await pull.readByDevice();
          });

          test(
            'when sled-maker replies "For the hill." in it and a second device opens the review, '
            'then the thread told again carries its hunk\'s lines still, with its reply.',
            () async {
              pull.github.putList(
                '$api/pulls/7/comments',
                [
                  reviewCommentShape(
                    id: 301,
                    review: 41,
                    who: 'rider',
                    at: DateTime.utc(2026, 11, 29, 11),
                    body: 'Why 2?',
                    path: 'lib/sled.dart',
                    startLine: 1,
                    line: 2,
                    commit: replaced,
                    outdated: true,
                    hunk:
                        '@@ -1,5 +1,5 @@\n'
                        ' line 1\n'
                        '-line 2\n'
                        '+soft brakes 2',
                    repository: repository,
                    number: 7,
                  ),
                  reviewCommentShape(
                    id: 302,
                    review: 42,
                    who: 'sled-maker',
                    at: DateTime.utc(2026, 11, 29, 11, 30),
                    body: 'For the hill.',
                    path: 'lib/sled.dart',
                    startLine: 1,
                    line: 2,
                    commit: replaced,
                    inReplyTo: 301,
                    outdated: true,
                    hunk:
                        '@@ -1,5 +1,5 @@\n'
                        ' line 1\n'
                        '-line 2\n'
                        '+soft brakes 2',
                    repository: repository,
                    number: 7,
                  ),
                ],
                modified: at.add(const Duration(minutes: 5)),
              );
              await pull.world.reviewViewing(pull.pageId);
              await until(
                () =>
                    events
                        .where((event) => event.kind == ReviewEventKind.github)
                        .length >
                    1,
                what: 'GitHub\'s parts told again',
              );

              final thread = threadsLastToldIn(events)[301]!;
              expect(
                [
                  thread.text,
                  for (final comment in thread.comments) comment.body,
                ],
                ['line 1\nsoft brakes 2', 'Why 2?', 'For the hill.'],
              );
            },
          );
        },
      );

      group(
        'Given PR acme/rocket-sled#7, whose lib/sled.dart reads "line 1" to "line 5" on main, its commit "feat: Tune the brakes" making line 2 "brakes 2", then "feat: Add grip" making line 4 "grip 4", '
        'and rider\'s outdated thread "Why remove this?" on the base\'s line 2 at "feat: Tune the brakes", its hunk ending "-line 2", written while the PR went onto main, '
        'and the PR retargeted since onto release, which holds "feat: Tune the brakes",',
        () {
          late PullOnGitHub pull;

          setUpAll(() async {
            pull = await pullOnGitHub(
              sessionBuilder,
              author: 'sled-maker',
              description: 'Softer brakes for the hill.',
              commits: [
                (message: 'feat: Tune the brakes', lines: {2: 'brakes 2'}),
                (message: 'feat: Add grip', lines: {4: 'grip 4'}),
              ],
              onto: (branch: 'release', holds: 1),
            );
            final [tune, _] = pull.commits;
            pull.github.putList('$api/pulls/7/comments', [
              reviewCommentShape(
                id: 401,
                review: 41,
                who: 'rider',
                at: DateTime.utc(2026, 11, 29, 11),
                body: 'Why remove this?',
                path: 'lib/sled.dart',
                line: 2,
                side: 'LEFT',
                commit: tune,
                outdated: true,
                hunk:
                    '@@ -1,5 +1,5 @@\n'
                    ' line 1\n'
                    '-line 2',
                repository: repository,
                number: 7,
              ),
            ], modified: at);
            await pull.open();
          });

          test(
            'when a device follows its review, '
            'then the thread carries "line 2", as its diff onto main had it, not release\'s "brakes 2".',
            () async {
              final threads = threadsLastToldIn(await pull.readByDevice());

              expect(threads[401]!.text, 'line 2');
            },
          );
        },
      );
    },
    rollbackDatabase: RollbackDatabase.disabled,
  );
}
