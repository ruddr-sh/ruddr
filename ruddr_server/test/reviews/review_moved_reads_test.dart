import 'dart:async';
import 'dart:io';

import 'package:ruddr_server/src/generated/protocol.dart';
import 'package:ruddr_server/src/languages/language_server.dart';
import 'package:ruddr_server/src/languages/languages.dart';
import 'package:test/test.dart';

import '../decisions/support/decision_world.dart';
import '../hc/support/waits.dart';
import '../integration/test_tools/serverpod_test_tools.dart';
import '../languages/support/fake_languages.dart';
import '../team/support/team_support.dart'
    show Teammate, agentError, failureOf, gitRepository;
import 'support/review_repos.dart';

/// A read of a review's file that waited while its head or base moved
/// (L152; review.md, Built in Ruddr; SPEC §27): it never puts its older
/// text in the head's folder, where the current head's documents resolve
/// through it, and its older base's folder never takes the current
/// base's away; nor, begun on the open review, answers once it closed
/// (S291). Here the language is sled, served by the tests' fake server.
void main() {
  withServerpod('A read the review moved under', (sessionBuilder, _) {
    /// The tokens of [lines] as (line, start, kind).
    List<(int, int, ReviewTokenKind)> tokensOf(ReviewLines lines) => [
      for (final token in lines.tokens) (token.line, token.start, token.kind),
    ];

    group(
      'Given the review of the branch "shift", whose commit makes "slow" in lib/b.sled return 2, slow being called by "brake" in lib/a.sled, sled served by the fake server holding the tokens of a text returning 2, and git holding a read of lib/b.sled at the head,',
      () {
        late Directory scratch;
        late HeldGit git;
        late DecisionWorld world;
        late String repository;
        late String shift;
        late int pageId;

        setUpAll(() async {
          scratch = await Directory.systemTemp.createTemp('sled.');
          addTearDown(() => scratch.delete(recursive: true));
          git = await HeldGit.make();
          world = await DecisionWorld.start(
            sessionBuilder,
            languages: Languages([
              sledLanguage(
                '${scratch.path}/server.log',
                tokensHeld: (
                  text: 'return 2',
                  gate: '${scratch.path}/tokens',
                ),
              ),
            ]),
            git: git.git,
            gitEnvironment: git.environment,
          );
          repository = await gitRepository(name: 'sled');
          await commitChanges(
            repository,
            'chore: Lay the sled out',
            branch: 'main',
            at: '2026-11-15T08:00:00Z',
            files: {
              'lib/a.sled': 'fn brake(speed) {\n  return slow(speed)\n}\n',
              'lib/b.sled': 'fn slow(grip) {\n  return 1\n}\n',
            },
          );
          shift = await commitChanges(
            repository,
            'feat: Return 2',
            branch: 'shift',
            at: '2026-11-15T09:00:00Z',
            files: {'lib/b.sled': 'fn slow(grip) {\n  return 2\n}\n'},
          );
          final coordinator = await world.coordinatorInRepository(repository);
          pageId = (await world.reviews.openForChat(coordinator.chatId)).id!;
          await git.holdListing(shift);
        });

        group(
          'when the app asks for lib/b.sled\'s line 1 at the head, its read held at git, a device follows the review, a commit moving slow to line 3 lands and the device is told it, the held read goes on, and the app asks for slow\'s definition from lib/a.sled at the head while that read waits,',
          () {
            late String moved;
            late List<ReviewPlace> places;
            late ReviewLines held;
            late ReviewLines current;

            setUpAll(() async {
              final log = '${scratch.path}/server.log';
              var answered = false;
              final asked = world.reviews.lines(
                pageId,
                'lib/b.sled',
                ReviewSide.head,
                1,
                1,
              );
              unawaited(asked.then((_) => answered = true));
              await until(() => git.held);
              final following = await world.reviewViewing(pageId);
              moved = await commitChanges(
                repository,
                'feat: Move slow down',
                branch: 'shift',
                at: '2026-11-15T10:00:00Z',
                files: {
                  'lib/b.sled': '// moved\n\nfn slow(grip) {\n  return 3\n}\n',
                },
              );
              await until(
                () => following.any(
                  (event) =>
                      event.kind == ReviewEventKind.head &&
                      event.view!.head == moved,
                ),
                within: const Duration(seconds: 30),
              );
              await git.release();
              // It answers, or its tokens wait at the server.
              await until(
                () =>
                    answered ||
                    serverLines(
                      log,
                    ).any((line) => line.startsWith('held tokens ')),
                within: const Duration(seconds: 30),
              );
              places = await world.reviews.definition(
                pageId,
                'lib/a.sled',
                ReviewSide.head,
                2,
                9,
              );
              await File('${scratch.path}/tokens').writeAsString('');
              held = await asked;
              current = await world.reviews.lines(
                pageId,
                'lib/b.sled',
                ReviewSide.head,
                3,
                3,
              );
            });

            test(
              'then slow is defined on lib/b.sled\'s line 3, the new head\'s, its declaration there.',
              () {
                expect(
                  [
                    for (final place in places)
                      (place.path, place.side, place.line, place.text),
                  ],
                  [('lib/b.sled', ReviewSide.head, 3, 'fn slow(grip) {')],
                );
              },
            );

            test(
              'then the held read is answered with its line at the head it was read at.',
              () {
                expect(
                  [held.head, held.lines],
                  [
                    shift,
                    ['fn slow(grip) {'],
                  ],
                );
              },
            );

            test(
              'then a read of line 3 at the new head has its tokens: fn, slow and grip.',
              () {
                expect(
                  [current.head, current.lines, tokensOf(current)],
                  [
                    moved,
                    ['fn slow(grip) {'],
                    [
                      (3, 0, ReviewTokenKind.keyword),
                      (3, 3, ReviewTokenKind.method),
                      (3, 8, ReviewTokenKind.variable),
                    ],
                  ],
                );
              },
            );
          },
        );
      },
    );

    group(
      'Given the review of the branch "shift", two commits beyond main, "feat: Return 2" then "feat: Move slow down", each changing lib/b.sled, sled served by the fake server, and git holding the export of the review\'s base,',
      () {
        late Directory scratch;
        late HeldGit git;
        late DecisionWorld world;
        late String repository;
        late String main;
        late String returned;
        late int pageId;

        setUpAll(() async {
          scratch = await Directory.systemTemp.createTemp('sled.');
          addTearDown(() => scratch.delete(recursive: true));
          git = await HeldGit.make();
          world = await DecisionWorld.start(
            sessionBuilder,
            languages: Languages([sledLanguage('${scratch.path}/server.log')]),
            git: git.git,
            gitEnvironment: git.environment,
          );
          repository = await gitRepository(name: 'sled');
          main = await commitChanges(
            repository,
            'chore: Lay the sled out',
            branch: 'main',
            at: '2026-11-15T08:00:00Z',
            files: {'lib/b.sled': 'fn slow(grip) {\n  return 1\n}\n'},
          );
          returned = await commitChanges(
            repository,
            'feat: Return 2',
            branch: 'shift',
            at: '2026-11-15T09:00:00Z',
            files: {'lib/b.sled': 'fn slow(grip) {\n  return 2\n}\n'},
          );
          await commitChanges(
            repository,
            'feat: Move slow down',
            branch: 'shift',
            at: '2026-11-15T10:00:00Z',
            files: {
              'lib/b.sled': '// moved\n\nfn slow(grip) {\n  return 3\n}\n',
            },
          );
          final coordinator = await world.coordinatorInRepository(repository);
          pageId = (await world.reviews.openForChat(coordinator.chatId)).id!;
          await git.holdExport(main);
        });

        group(
          'when the app asks for a hover on "slow" at the base, its read held at the base\'s export, a device follows the review, main takes "feat: Return 2" and the device is told the new base, the held read goes on, and the app asks for a hover there again, then for lib/b.sled\'s line 1 at the base,',
          () {
            late String? held;
            late ReviewLines current;
            late List<String> folders;
            late List<String> served;

            setUpAll(() async {
              final asked = world.reviews.hover(
                pageId,
                'lib/b.sled',
                ReviewSide.base,
                1,
                3,
              );
              await until(() => git.held);
              final following = await world.reviewViewing(pageId);
              await gitIn(repository, ['branch', '-f', 'main', returned]);
              await until(
                () => following.any(
                  (event) =>
                      event.kind == ReviewEventKind.head &&
                      event.view!.base == returned,
                ),
                within: const Duration(seconds: 30),
              );
              await git.release();
              held = await asked;
              await world.reviews.hover(
                pageId,
                'lib/b.sled',
                ReviewSide.base,
                1,
                3,
              );
              current = await world.reviews.lines(
                pageId,
                'lib/b.sled',
                ReviewSide.base,
                1,
                1,
              );
              final bases = Directory(
                '${world.directory}/reviews/bases/$pageId',
              );
              // The older base's folder goes once its read ended.
              await until(
                () => bases.listSync().every(
                  (folder) => folder.path.endsWith('/$returned'),
                ),
                within: const Duration(seconds: 30),
              );
              folders = [
                for (final folder in bases.listSync())
                  folder.path.substring(bases.path.length + 1),
              ];
              final server =
                  world.decisions.servers.serving(repository).single
                      as LspLanguageServer;
              served = [
                for (final folder in server.folders)
                  if (folder.startsWith('${bases.path}/'))
                    folder.substring(bases.path.length + 1),
              ];
            });

            test(
              'then the held hover answers nothing, asked at a base no longer the review\'s.',
              () {
                expect(held, isNull);
              },
            );

            test(
              'then the read at the new base has its tokens: fn, slow and grip.',
              () {
                expect(
                  [current.base, current.lines, tokensOf(current)],
                  [
                    returned,
                    ['fn slow(grip) {'],
                    [
                      (1, 0, ReviewTokenKind.keyword),
                      (1, 3, ReviewTokenKind.method),
                      (1, 8, ReviewTokenKind.variable),
                    ],
                  ],
                );
              },
            );

            test('then the new base\'s folder alone stays.', () {
              expect(folders, [returned]);
            });

            test(
              'then the new base\'s folder alone is in its server\'s workspace, the older one\'s left as it went.',
              () {
                expect(served, [returned]);
              },
            );
          },
        );
      },
    );

    group(
      'Given the review of the branch "shift", whose commit makes "slow" in lib/b.sled return 2, slow being called by "brake" in lib/a.sled, sled served by the fake server, a tip on "slow" at the head asked once, and a device following the review,',
      () {
        late HeldGit git;
        late DecisionWorld world;
        late String repository;
        late int pageId;
        late List<ReviewEvent> events;

        setUpAll(() async {
          final scratch = await Directory.systemTemp.createTemp('sled.');
          addTearDown(() => scratch.delete(recursive: true));
          git = await HeldGit.make();
          world = await DecisionWorld.start(
            sessionBuilder,
            languages: Languages([sledLanguage('${scratch.path}/server.log')]),
            git: git.git,
            gitEnvironment: git.environment,
          );
          repository = await gitRepository(name: 'sled');
          await commitChanges(
            repository,
            'chore: Lay the sled out',
            branch: 'main',
            at: '2026-11-15T08:00:00Z',
            files: {
              'lib/a.sled': 'fn brake(speed) {\n  return slow(speed)\n}\n',
              'lib/b.sled': 'fn slow(grip) {\n  return 1\n}\n',
            },
          );
          await commitChanges(
            repository,
            'feat: Return 2',
            branch: 'shift',
            at: '2026-11-15T09:00:00Z',
            files: {'lib/b.sled': 'fn slow(grip) {\n  return 2\n}\n'},
          );
          final coordinator = await world.coordinatorInRepository(repository);
          pageId = (await world.reviews.openForChat(coordinator.chatId)).id!;
          events = await world.reviewViewing(pageId);
          await world.reviews.hover(
            pageId,
            'lib/a.sled',
            ReviewSide.head,
            2,
            9,
          );
        });

        group(
          'when the app asks where "slow" on lib/a.sled\'s line 2 is defined at the head, its server answers and git holds its read of lib/b.sled there, a commit moving slow to line 3 lands and the device is told it, and git then answers,',
          () {
            late List<ReviewPlace> places;

            setUpAll(() async {
              // git cat-file --batch, as the place's lines are read.
              await git.holdAnswer('--batch');
              final finding = world.reviews.definition(
                pageId,
                'lib/a.sled',
                ReviewSide.head,
                2,
                9,
              );
              await until(() => git.held, what: 'the place\'s lines held');
              final moved = await commitChanges(
                repository,
                'feat: Move slow down',
                branch: 'shift',
                at: '2026-11-15T10:00:00Z',
                files: {
                  'lib/b.sled': '// moved\n\nfn slow(grip) {\n  return 3\n}\n',
                },
              );
              await until(
                () => events.any(
                  (event) =>
                      event.kind == ReviewEventKind.head &&
                      event.view!.head == moved,
                ),
                within: const Duration(seconds: 30),
              );
              await git.release();
              places = await finding;
            });

            test(
              'then it answers no place: its line 1 at the head it was asked at isn\'t the new head\'s (S185).',
              () {
                expect(places, isEmpty);
              },
            );
          },
        );
      },
    );

    group(
      'Given the review of the branch "shift" of a coordinator\'s work, whose commit makes "slow" in lib/b.sled return 2, sled served by the fake server, and git holding a read of lib/b.sled at the head,',
      () {
        late HeldGit git;
        late DecisionWorld world;
        late Teammate coordinator;
        late int pageId;
        late String shift;

        setUp(() async {
          final scratch = await Directory.systemTemp.createTemp('sled.');
          addTearDown(() => scratch.delete(recursive: true));
          git = await HeldGit.make();
          world = await DecisionWorld.start(
            sessionBuilder,
            languages: Languages([sledLanguage('${scratch.path}/server.log')]),
            git: git.git,
            gitEnvironment: git.environment,
          );
          final repository = await gitRepository(name: 'sled');
          await commitChanges(
            repository,
            'chore: Lay the sled out',
            branch: 'main',
            at: '2026-11-15T08:00:00Z',
            files: {'lib/b.sled': 'fn slow(grip) {\n  return 1\n}\n'},
          );
          shift = await commitChanges(
            repository,
            'feat: Return 2',
            branch: 'shift',
            at: '2026-11-15T09:00:00Z',
            files: {'lib/b.sled': 'fn slow(grip) {\n  return 2\n}\n'},
          );
          coordinator = await world.coordinatorInRepository(repository);
          pageId = (await world.reviews.openForChat(coordinator.chatId)).id!;
          await git.holdListing(shift);
        });

        test(
          'when the app asks for lib/b.sled\'s line 1 at the head, its read held at git, its agent runs `ruddr review close review-shift`, and the held read goes on, '
          'then it\'s refused: the review closed while it read, and keeps its threads, not its code.',
          () async {
            final asked = failureOf(
              () => world.reviews.lines(
                pageId,
                'lib/b.sled',
                ReviewSide.head,
                1,
                1,
              ),
            );
            await until(() => git.held, what: 'the line\'s read held');
            await world.reviews.closeFor(coordinator.token, 'review-shift');
            await git.release();
            final failure = await asked;

            expect(
              failure,
              agentError(
                AgentErrorKind.invalid,
                'review $pageId is closed: it keeps its threads, not its '
                'code; `ruddr review open` brings its code back',
              ),
            );
          },
        );
      },
    );
  }, rollbackDatabase: RollbackDatabase.disabled);
}
