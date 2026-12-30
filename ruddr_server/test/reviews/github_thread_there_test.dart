import 'dart:async';

import 'package:ruddr_server/src/generated/protocol.dart';
import 'package:ruddr_server/src/services.dart';
import 'package:test/test.dart';

import '../github/support/graphql_pulls.dart' show GitHubLets;
import '../github/support/harbor_pulls.dart';
import '../github/support/pull_shapes.dart' show reviewCommentShape;
import '../hc/support/waits.dart';
import '../integration/test_tools/serverpod_test_tools.dart';
import '../support/refusals.dart';
import '../support/sessions.dart';
import 'support/pull_on_github.dart';

/// ✓ on a GitHub thread of a PR's review resolves it on GitHub too, and opening
/// it again opens it there (S1006; review.md, *A pull request's own actions
/// stand where each shows*), your talk with your agent in it going with it, on
/// a fake GitHub with a made-up PR. An app from before calls `resolveHere`,
/// which stays here alone (github_thread_here_test.dart).
void main() {
  withServerpod('✓ on a GitHub thread', (sessionBuilder, endpoints) {
    const key = '${PullOnGitHub.repository}#${PullOnGitHub.number}';

    /// The review of a PR with rider's thread "Why 2?" on lib/sled.dart:2, 101,
    /// read by a device, on a GitHub that lets you do what [lets] says; and what
    /// that device is told.
    Future<({PullOnGitHub pull, List<ReviewEvent> events})> read({
      GitHubLets lets = const GitHubLets(),
    }) async {
      final pull = await pullOnGitHub(
        sessionBuilder,
        author: 'sled-maker',
        description: 'Softer brakes for the hill.',
        commits: [
          (message: 'feat: Tune the brakes', lines: {2: 'brakes 2'}),
        ],
      );
      pull
        ..github.lets = lets
        ..threadOn(id: 101, who: 'rider', body: 'Why 2?', line: 2);
      await pull.open();
      return (pull: pull, events: await pull.readByDevice());
    }

    /// The thread as [events] last told it.
    ReviewGitHubThread threadIn(List<ReviewEvent> events) => [
      for (final event in events) ?event.github?.threads.singleOrNull,
    ].last;

    /// The kinds of the entries of [pull]'s review's thread, in order.
    List<Object?> entriesOf(PullOnGitHub pull) => [
      for (final entry in pull.world.pageThreadOf(
        pull.first,
        PullOnGitHub.topic,
      ))
        entry['kind'],
    ];

    /// How many times GitHub was asked to resolve a thread, or to open one
    /// again.
    int askedOf(PullOnGitHub pull) =>
        pull.github.questions('ResolveThread').length +
        pull.github.questions('UnresolveThread').length;

    group('Given a thread that holds none of your words,', () {
      late PullOnGitHub pull;
      late List<ReviewEvent> events;

      setUp(() async {
        (:pull, :events) = await read();
      });

      test(
        'when you resolve it on GitHub, '
        'then it is resolved there by you, the device is told so, and nothing is written here.',
        () async {
          await pull.world.reviews.resolveThread(
            pull.pageId,
            101,
            resolved: true,
          );
          await until(() => threadIn(events).resolved, what: 'its ✓');

          expect(
            [
              pull.github.resolvedThreads[key]![101],
              threadIn(events).resolvedBy,
              threadIn(events).canMove,
              entriesOf(pull).length,
            ],
            [true, 'you', true, 0],
          );
        },
      );

      test(
        'when you resolve it here alone, then open it again on GitHub, '
        'then it is open on both, and holds none of your words.',
        () async {
          await pull.world.reviews.resolveHere(pull.pageId, 101);
          await pull.world.reviews.resolveThread(
            pull.pageId,
            101,
            resolved: false,
          );

          expect(
            [
              pull.github.resolvedThreads[key]?[101] ?? false,
              entriesOf(pull).join(' '),
            ],
            [false, 'note resolve delete'],
          );
        },
      );
    });

    group('Given a thread you resolved here alone, GitHub\'s standing open,', () {
      late PullOnGitHub pull;

      setUp(() async {
        (:pull, events: _) = await read();
        await pull.world.reviews.resolveHere(pull.pageId, 101);
      });

      test(
        'when you resolve the one on GitHub alone, then undo that, '
        'then GitHub has it open, and your talk in it stands resolved, with no new entry.',
        () async {
          await pull.world.reviews.resolveThread(
            pull.pageId,
            101,
            resolved: true,
            onGitHubAlone: true,
          );
          await pull.world.reviews.resolveThread(
            pull.pageId,
            101,
            resolved: false,
            onGitHubAlone: true,
          );

          expect(
            [
              askedOf(pull),
              pull.github.resolvedThreads[key]![101],
              entriesOf(pull).join(' '),
            ],
            [2, false, 'note resolve'],
          );
        },
      );
    });

    group('Given a thread with your note "Soften it." to your agent,', () {
      late PullOnGitHub pull;

      setUp(() async {
        (:pull, events: _) = await read();
        await pull.world.reviews.noteOnGitHub(
          pull.pageId,
          101,
          'Soften it.',
          draft: false,
        );
      });

      test(
        'when you resolve it on GitHub, '
        'then your note is resolved with it.',
        () async {
          await pull.world.reviews.resolveThread(
            pull.pageId,
            101,
            resolved: true,
          );

          expect(entriesOf(pull), ['note', 'resolve']);
        },
      );

      test(
        'when you resolve it on GitHub, then open it again, '
        'then it is open there, and your note waits for its agent again.',
        () async {
          await pull.world.reviews.resolveThread(
            pull.pageId,
            101,
            resolved: true,
          );
          await pull.world.reviews.resolveThread(
            pull.pageId,
            101,
            resolved: false,
          );

          final listed = await pull.world.pages.listNotes(
            pull.first.token,
            PullOnGitHub.topic,
          );
          expect(
            [
              pull.github.resolvedThreads[key]![101],
              entriesOf(pull).join(' '),
              listed.contains('resolved'),
            ],
            [false, 'note resolve reopen', false],
          );
        },
      );

      test(
        'when you resolve it and GitHub refuses, '
        'then its own words say why, and your note is as it was.',
        () async {
          pull.github.answerNext(
            200,
            path: '/graphql#ResolveThread',
            body: {
              'data': {'done': null},
              'errors': [
                {
                  'type': 'FORBIDDEN',
                  'path': ['done'],
                  'message': 'The brakes are locked.',
                },
              ],
            },
          );

          final refusal = await refusalOf(
            pull.world.reviews.resolveThread(
              pull.pageId,
              101,
              resolved: true,
            ),
          );

          expect(
            [
              refusal?.says?.contains('The brakes are locked.'),
              entriesOf(pull).join(' '),
            ],
            [true, 'note'],
          );
        },
      );

      test(
        'when you resolve it, and GitHub answers with no thread and holds it open, '
        'then it is refused, and your note is as it was.',
        () async {
          pull.github.answerNext(
            200,
            path: '/graphql#ResolveThread',
            body: {
              'data': {
                'done': {'thread': null},
              },
            },
          );

          final refusal = await refusalOf(
            pull.world.reviews.resolveThread(
              pull.pageId,
              101,
              resolved: true,
            ),
          );

          expect(
            (refusal?.kind, entriesOf(pull).join(' ')),
            (AgentErrorKind.failed, 'note'),
          );
        },
      );

      test(
        'when you resolve it, and GitHub answers that it is open, '
        'then it is refused, and your note is as it was.',
        () async {
          pull.github.answerNext(
            200,
            path: '/graphql#ResolveThread',
            body: {
              'data': {
                'done': {
                  'thread': {
                    'id': 'PRRT_101',
                    'isResolved': false,
                    'viewerCanResolve': true,
                    'viewerCanUnresolve': false,
                    'resolvedBy': null,
                  },
                },
              },
            },
          );

          final refusal = await refusalOf(
            pull.world.reviews.resolveThread(
              pull.pageId,
              101,
              resolved: true,
            ),
          );

          expect(
            (refusal?.kind, entriesOf(pull).join(' ')),
            (AgentErrorKind.failed, 'note'),
          );
        },
      );

      test(
        'when an agent\'s token resolves it, '
        'then it is refused, with GitHub asked nothing.',
        () async {
          RuddrServices.decisions = pull.world.decisions;
          addTearDown(() => RuddrServices.decisions = null);

          final refusal = await refusalOf(
            endpoints.reviews.resolveThread(
              asAgent(sessionBuilder),
              pull.pageId,
              101,
              true,
            ),
          );

          expect(
            (refusal?.kind, askedOf(pull)),
            (AgentErrorKind.unauthorized, 0),
          );
        },
      );

      test(
        'when rider resolves it on GitHub while yours is on its way, whose answer is lost, '
        'then it is resolved once, and your note with it.',
        () async {
          pull.github.loseNextAnswer(
            '/graphql#ResolveThread',
            taken: false,
            then: () {
              (pull.github.resolvedThreads[key] ??= {})[101] = true;
              (pull.github.resolvers[key] ??= {})[101] = 'rider';
            },
          );

          final thread = await pull.world.reviews.resolveThread(
            pull.pageId,
            101,
            resolved: true,
          );

          expect(
            [thread.resolved, thread.resolvedBy, entriesOf(pull).join(' ')],
            [true, 'rider', 'note resolve'],
          );
        },
      );
    });

    group(
      'Given rider\'s thread 101 on harbor\'s PR #12, whose review is open in two projects, each read by a device,',
      () {
        const pull = '${HarborPulls.repository}#12';
        late HarborPulls harbor;
        late List<int> pages;
        late List<List<ReviewEvent>> devices;

        setUp(() async {
          final at = DateTime.utc(2026, 12, 10, 8);
          harbor = await harborPulls(sessionBuilder);
          await harbor.put([
            HarborPull(
              12,
              title: 'Light the pier',
              author: 'tove',
              association: 'CONTRIBUTOR',
              at: at,
            ),
          ], updated: at);
          harbor.github.putList(
            '${HarborPulls.api}/pulls/12/comments',
            [
              reviewCommentShape(
                id: 101,
                review: 41,
                who: 'rider',
                at: at,
                body: 'Why here?',
                path: 'lib/dock.dart',
                line: 1,
                commit: harbor.heads[12]!,
                repository: HarborPulls.repository,
                number: 12,
              ),
            ],
            modified: at.add(const Duration(hours: 1)),
          );
          final quay = await harbor.projectOnRepository('quay');
          pages = [
            for (final project in [harbor.projectId, quay])
              (await harbor.world.reviews.openPull(project, 12)).id!,
          ];
          devices = [
            for (final page in pages) await harbor.world.reviewViewing(page),
          ];
          await until(
            () => devices.every(
              (events) => events.any(
                (event) => event.github?.threads.isNotEmpty ?? false,
              ),
            ),
            what: 'the thread in both',
          );
        });

        test(
          'when you resolve it from the first, '
          'then the second shows it resolved too.',
          () async {
            await harbor.world.reviews.resolveThread(
              pages.first,
              101,
              resolved: true,
            );
            await until(
              () => threadIn(devices.last).resolved,
              what: 'its ✓ in the second',
            );

            expect(
              [
                for (final events in devices) threadIn(events).resolvedBy,
              ],
              ['sam', 'sam'],
            );
          },
        );

        test(
          'when you resolve it from the first and open it again from the second at once, '
          'then both show it as GitHub holds it.',
          () async {
            await Future.wait([
              harbor.world.reviews.resolveThread(
                pages.first,
                101,
                resolved: true,
              ),
              harbor.world.reviews.resolveThread(
                pages.last,
                101,
                resolved: false,
              ),
            ]);
            await pumpEventQueue();

            expect(
              [
                harbor.github.resolvedThreads[pull]![101],
                for (final events in devices) threadIn(events).resolved,
              ],
              [false, false, false],
            );
          },
        );
      },
    );

    group('Given a thread that GitHub doesn\'t let you resolve,', () {
      late PullOnGitHub pull;
      late List<ReviewEvent> events;

      setUp(() async {
        (:pull, :events) = await read(
          lets: const GitHubLets(permission: 'READ', resolve: false),
        );
      });

      test(
        'when its review is read, '
        'then the device is told so.',
        () {
          expect(threadIn(events).canMove, isFalse);
        },
      );

      test(
        'when you resolve it here, as an app from before does, '
        'then GitHub is asked nothing of it.',
        () async {
          await pull.world.reviews.resolveHere(pull.pageId, 101);

          expect(
            (askedOf(pull), entriesOf(pull).join(' ')),
            (0, 'note resolve'),
          );
        },
      );
    });

    group(
      'Given a thread whose state GitHub is slow to say, the question of it on its way since before your ✓,',
      () {
        late PullOnGitHub pull;
        late List<ReviewEvent> events;
        late Completer<void> held;

        setUp(() async {
          (:pull, :events) = await read();
          held = Completer<void>();
          addTearDown(() {
            if (!held.isCompleted) held.complete();
          });
          pull.github
            ..answersAsAsked = true
            ..holdsAnswers = held.future
            ..holdsOnly = (path) => path == '/graphql#PullThreads';
          final asked = pull.github.questions('PullThreads').length;
          pull.threadOn(id: 101, who: 'rider', body: 'Why 2, then?', line: 2);
          await pull.readByDevice();
          await until(
            () => pull.github.questions('PullThreads').length > asked,
            what: 'the question of the threads',
          );
        });

        test(
          'when you resolve it, and then that question is answered as it stood before, '
          'then it stays resolved on the device.',
          () async {
            await pull.world.reviews.resolveThread(
              pull.pageId,
              101,
              resolved: true,
            );
            held.complete();
            await until(
              () => threadIn(events).comments.single.body == 'Why 2, then?',
              what: 'that reading\'s end',
            );

            expect(threadIn(events).resolved, isTrue);
          },
        );
      },
    );
  }, rollbackDatabase: RollbackDatabase.disabled);
}
