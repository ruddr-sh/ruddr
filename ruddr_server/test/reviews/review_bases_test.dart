import 'dart:io';

import 'package:ruddr_server/src/generated/protocol.dart';
import 'package:ruddr_server/src/languages/languages.dart';
import 'package:test/test.dart';

import '../decisions/support/decision_world.dart';
import '../hc/support/waits.dart';
import '../integration/test_tools/serverpod_test_tools.dart';
import '../languages/support/fake_languages.dart';
import '../team/support/team_support.dart' show gitRepository;
import 'support/review_repos.dart';

/// A review's bases on disk (S177; S116): its folder keeps each of its
/// folders' bases as it is now, and those a read is under way in, each
/// going once its last read ends, and no other. Here the language is
/// sled, served by the tests' fake server.
void main() {
  withServerpod('A review\'s bases', (sessionBuilder, _) {
    /// The names in review [pageId]'s bases' folder of [world], sorted.
    List<String> basesOf(DecisionWorld world, int pageId) {
      final bases = Directory('${world.directory}/reviews/bases/$pageId');
      if (!bases.existsSync()) return const [];
      return [
        for (final entry in bases.listSync())
          entry.path.substring(bases.path.length + 1),
      ]..sort();
    }

    /// Moves [repository]'s main to [commit], and waits for [following] to
    /// be told review's new base is [commit] (mechanics only).
    Future<void> mainTo(
      String repository,
      String commit,
      List<ReviewEvent> following,
    ) async {
      await gitIn(repository, ['branch', '-f', 'main', commit]);
      await until(
        () => following.any(
          (event) =>
              event.kind == ReviewEventKind.head && event.view!.base == commit,
        ),
        within: const Duration(seconds: 30),
      );
    }

    group(
      'Given the review of the branch "shift", four commits beyond main, each changing lib/b.sled, sled served by the fake server, and a device following it,',
      () {
        late Directory scratch;
        late DecisionWorld world;
        late String repository;
        late List<String> commits;
        late int pageId;
        late List<ReviewEvent> following;

        setUpAll(() async {
          scratch = await Directory.systemTemp.createTemp('sled.');
          addTearDown(() => scratch.delete(recursive: true));
          world = await DecisionWorld.start(
            sessionBuilder,
            languages: Languages([sledLanguage('${scratch.path}/server.log')]),
          );
          repository = await gitRepository(name: 'sled');
          await commitChanges(
            repository,
            'chore: Lay the sled out',
            branch: 'main',
            at: '2026-11-15T08:00:00Z',
            files: {'lib/b.sled': 'fn slow(grip) {\n  return 0\n}\n'},
          );
          commits = [
            for (var n = 1; n <= 4; n++)
              await commitChanges(
                repository,
                'feat: Return $n',
                branch: 'shift',
                at: '2026-11-15T0${8 + n}:00:00Z',
                files: {'lib/b.sled': 'fn slow(grip) {\n  return $n\n}\n'},
              ),
          ];
          final coordinator = await world.coordinatorInRepository(repository);
          pageId = (await world.reviews.openForChat(coordinator.chatId)).id!;
          following = await world.reviewViewing(pageId);
        });

        group(
          'when main takes "feat: Return 1", then "feat: Return 2", then "feat: Return 3", the app hovering on "slow" at the base after each,',
          () {
            late List<String> bases;

            setUpAll(() async {
              for (final commit in commits.take(3)) {
                await mainTo(repository, commit, following);
                await world.reviews.hover(
                  pageId,
                  'lib/b.sled',
                  ReviewSide.base,
                  1,
                  3,
                );
              }
              bases = basesOf(world, pageId);
            });

            test(
              'then its bases\' folder holds one base, "feat: Return 3"\'s.',
              () {
                expect(bases, [commits[2]]);
              },
            );
          },
        );
      },
    );

    group(
      'Given the review of the branch "shift", four commits beyond main, each changing lib/b.sled, sled served by the fake server, and a device following it,',
      () {
        late Directory scratch;
        late DecisionWorld world;
        late String repository;
        late String main;
        late List<String> commits;
        late int pageId;
        late List<ReviewEvent> following;

        setUpAll(() async {
          scratch = await Directory.systemTemp.createTemp('sled.');
          addTearDown(() => scratch.delete(recursive: true));
          world = await DecisionWorld.start(
            sessionBuilder,
            languages: Languages([sledLanguage('${scratch.path}/server.log')]),
          );
          repository = await gitRepository(name: 'sled');
          main = await commitChanges(
            repository,
            'chore: Lay the sled out',
            branch: 'main',
            at: '2026-11-15T08:00:00Z',
            files: {'lib/b.sled': 'fn slow(grip) {\n  return 0\n}\n'},
          );
          commits = [
            for (var n = 1; n <= 4; n++)
              await commitChanges(
                repository,
                'feat: Return $n',
                branch: 'shift',
                at: '2026-11-15T0${8 + n}:00:00Z',
                files: {'lib/b.sled': 'fn slow(grip) {\n  return $n\n}\n'},
              ),
          ];
          final coordinator = await world.coordinatorInRepository(repository);
          pageId = (await world.reviews.openForChat(coordinator.chatId)).id!;
          following = await world.reviewViewing(pageId);
        });

        group(
          'when the app hovers on "slow" at the base, then main takes "feat: Return 1", then "feat: Return 2", then "feat: Return 3", no device reading at the bases they make,',
          () {
            late List<String> read;
            late List<String> bases;

            setUpAll(() async {
              await world.reviews.hover(
                pageId,
                'lib/b.sled',
                ReviewSide.base,
                1,
                3,
              );
              read = basesOf(world, pageId);
              for (final commit in commits.take(3)) {
                await mainTo(repository, commit, following);
              }
              await until(
                () => basesOf(world, pageId).isEmpty,
                within: const Duration(seconds: 30),
                what: 'the base read to go',
              );
              bases = basesOf(world, pageId);
            });

            test(
              'then its bases\' folder holds no base, the one read gone as main moved.',
              () {
                expect(
                  [read, bases],
                  [
                    [main],
                    <String>[],
                  ],
                );
              },
            );
          },
        );
      },
    );

    group(
      'Given the review of the branch "shift", whose commit makes "slow" in lib/b.sled and "grip" in lib/c.skid return 2 over main\'s 1, sled served by a fake server holding a hover on "slow" until its gate is there, skid by another, and a device following it,',
      () {
        late Directory scratch;
        late DecisionWorld world;
        late String repository;
        late String main;
        late String returned;
        late String gate;
        late int pageId;
        late List<ReviewEvent> following;

        setUpAll(() async {
          scratch = await Directory.systemTemp.createTemp('sled.');
          addTearDown(() => scratch.delete(recursive: true));
          gate = '${scratch.path}/tokens';
          world = await DecisionWorld.start(
            sessionBuilder,
            languages: Languages([
              sledLanguage(
                '${scratch.path}/server.log',
                hoversHeld: (word: 'slow', gate: gate),
              ),
              Language(
                id: 'skid',
                extensions: const ['.skid'],
                command: fakeServerCommand('${scratch.path}/skid.log'),
              ),
            ]),
          );
          repository = await gitRepository(name: 'sled');
          main = await commitChanges(
            repository,
            'chore: Lay the sled out',
            branch: 'main',
            at: '2026-11-15T08:00:00Z',
            files: {
              'lib/b.sled': 'fn slow(grip) {\n  return 1\n}\n',
              'lib/c.skid': 'fn grip(slow) {\n  return 1\n}\n',
            },
          );
          returned = await commitChanges(
            repository,
            'feat: Return 2',
            branch: 'shift',
            at: '2026-11-15T09:00:00Z',
            files: {
              'lib/b.sled': 'fn slow(grip) {\n  return 2\n}\n',
              'lib/c.skid': 'fn grip(slow) {\n  return 2\n}\n',
            },
          );
          await commitChanges(
            repository,
            'feat: Return 3',
            branch: 'shift',
            at: '2026-11-15T10:00:00Z',
            files: {
              'lib/b.sled': 'fn slow(grip) {\n  return 3\n}\n',
              'lib/c.skid': 'fn grip(slow) {\n  return 3\n}\n',
            },
          );
          final coordinator = await world.coordinatorInRepository(repository);
          pageId = (await world.reviews.openForChat(coordinator.chatId)).id!;
          following = await world.reviewViewing(pageId);
        });

        group(
          'when the app hovers on "slow" in lib/b.sled at the base, its hover held, main then takes "feat: Return 2", and the app hovers on "grip" in lib/c.skid at the new base,',
          () {
            late Future<String?> held;
            late List<String> bases;

            setUpAll(() async {
              held = world.reviews.hover(
                pageId,
                'lib/b.sled',
                ReviewSide.base,
                1,
                3,
              );
              // Held at its server, in its base's folder: exported, and
              // past the turn a moved base would drop it in (L465).
              final atBase = Uri.file(
                '${world.directory}/reviews/bases/$pageId/$main/lib/b.sled',
              ).toString();
              await until(
                () => serverLines('${scratch.path}/server.log').any(
                  (line) =>
                      line.startsWith('held hover ') &&
                      line.endsWith(' $atBase'),
                ),
                what: 'the hover on "slow" held at the base',
              );
              await mainTo(repository, returned, following);
              await world.reviews.hover(
                pageId,
                'lib/c.skid',
                ReviewSide.base,
                1,
                3,
              );
              bases = basesOf(world, pageId);
            });

            test(
              'then the older base, the held read\'s, stays beside the new one.',
              () {
                expect(bases, unorderedEquals([main, returned]));
              },
            );

            group('when the gate opens and the held read ends,', () {
              late List<String> bases;

              setUpAll(() async {
                await File(gate).create();
                await held;
                await until(
                  () => !basesOf(world, pageId).contains(main),
                  within: const Duration(seconds: 30),
                  what: 'the older base to go',
                );
                bases = basesOf(world, pageId);
              });

              test('then the new base alone stays.', () {
                expect(bases, [returned]);
              });
            });
          },
        );
      },
    );
  }, rollbackDatabase: RollbackDatabase.disabled);
}
