import 'package:ruddr_server/src/files/files_service.dart';
import 'package:ruddr_server/src/generated/protocol.dart';
import 'package:test/test.dart';

import '../decisions/support/decision_world.dart';
import '../integration/test_tools/serverpod_test_tools.dart';
import '../team/support/team_support.dart';
import 'support/review_pulls.dart';
import 'support/review_repos.dart';

/// Files' Find in a review's code (S209; review.md, Round 4: "One review
/// for every source"): by its page and a folder's key, never a path, in
/// that folder's code at its head, as its language servers read it: a
/// chat's folder, or a PR's worktree at its head, never its clone; a key
/// of none of its folders refused.
void main() {
  withServerpod('Find in a review\'s code', (sessionBuilder, _) {
    /// [found]'s lines as the tests read them: each one's file, line and
    /// text.
    List<(String, int, String)> linesOf(FilesMatches found) => [
      for (final match in found.matches) (match.path, match.line, match.text),
    ];

    group(
      'Given the PR acme/brakes#7, "Fit softer pads", whose branch "pads" writes line 2 of main\'s lib/brakes.dart as `soft pads` and adds lib/pads.dart, '
      'and opened as a review in Ruddr\'s clone of its repository, Files beside the reviews,',
      () {
        late DecisionWorld world;
        late int pageId;
        late FilesService files;

        setUpAll(() async {
          final repository = await gitRepository(name: 'brakes');
          await commitChanges(
            repository,
            'chore: Lay the brakes out',
            branch: 'main',
            at: '2026-11-22T08:00:00Z',
            files: {'lib/brakes.dart': numberedLines(3)},
          );
          await commitChanges(
            repository,
            'feat: Fit softer pads',
            branch: 'pads',
            at: '2026-11-22T09:00:00Z',
            files: {
              'lib/brakes.dart': numberedLines(3, replaced: {2: 'soft pads'}),
              'lib/pads.dart': 'const pads = 2;\n',
            },
          );
          (world, pageId) = await openPull(
            sessionBuilder,
            repository,
            number: 7,
          );
          files = await world.files();
        });

        test(
          'when Find looks for "soft" in its folder, '
          'then it finds line 2 of lib/brakes.dart as its head writes it.',
          () async {
            final found = await files.findWordsInReview(pageId, '', 'soft');

            expect(linesOf(found), [('lib/brakes.dart', 2, 'soft pads')]);
          },
        );

        test(
          'when Find looks for the name "pads" in its folder, '
          'then it finds lib/pads.dart, which its head adds.',
          () async {
            final found = await files.findByNameInReview(pageId, '', 'pads');

            expect(found.paths, ['lib/pads.dart']);
          },
        );

        test(
          'when Find looks for "soft" in its folder "lib", a key of none of its folders, '
          'then it is refused as invalid.',
          () async {
            final refusal = await failureOf(
              () => files.findWordsInReview(pageId, 'lib', 'soft'),
            );

            expect(
              refusal,
              agentError(
                AgentErrorKind.invalid,
                'review $pageId has no folder "lib"',
              ),
            );
          },
        );

        test(
          'when Find looks for "soft" in a review of no page, '
          'then it is refused as not found.',
          () async {
            final refusal = await failureOf(
              () => files.findWordsInReview(pageId + 1000, '', 'soft'),
            );

            expect(
              refusal,
              agentError(AgentErrorKind.notFound, 'no review ${pageId + 1000}'),
            );
          },
        );
      },
    );

    group(
      'Given the review of the branch "picker", one commit beyond main, "feat: Draw the picker", which adds lib/picker.dart\'s five lines, '
      'and opened on a coordinator\'s chat in its repository and read by the app, Files beside the reviews,',
      () {
        late DecisionWorld world;
        late String repository;
        late Teammate coordinator;
        late int pageId;
        late FilesService files;

        setUpAll(() async {
          world = await DecisionWorld.start(sessionBuilder);
          repository = await gitRepository(name: 'app');
          await commitChanges(
            repository,
            'feat: Draw the picker',
            branch: 'picker',
            at: '2026-11-15T09:00:00Z',
            files: {'lib/picker.dart': numberedLines(5)},
          );
          coordinator = await world.coordinatorInRepository(repository);
          pageId = (await world.reviews.openForChat(coordinator.chatId)).id!;
          await world.reviewViewing(pageId);
          files = await world.files();
        });

        test(
          'when Find looks for "line 3" in its folder, '
          'then it finds what Files\' find finds in the chat\'s worktree, line 3 of lib/picker.dart.',
          () async {
            final inReview = await files.findWordsInReview(
              pageId,
              '',
              'line 3',
            );
            final inWorktree = await files.findWords(
              world.projectOf(coordinator),
              repository,
              'line 3',
            );

            expect(
              [linesOf(inReview), linesOf(inWorktree)],
              [
                [('lib/picker.dart', 3, 'line 3')],
                [('lib/picker.dart', 3, 'line 3')],
              ],
            );
          },
        );
      },
    );
  }, rollbackDatabase: RollbackDatabase.disabled);
}
