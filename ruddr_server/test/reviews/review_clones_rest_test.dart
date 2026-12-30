import 'dart:async';
import 'dart:io';

import 'package:ruddr_server/src/generated/protocol.dart';
import 'package:test/test.dart';

import '../decisions/support/decision_world.dart';
import '../github/support/harbor_pulls.dart';
import '../hc/support/waits.dart';
import '../integration/test_tools/serverpod_test_tools.dart';
import '../team/support/team_support.dart';
import 'support/review_repos.dart';
import 'support/sled_packages.dart';

/// What the reviews keep on your disk goes once nobody reviews there (S863): the
/// files of a review's head 30 days after its review closed or was dropped, and
/// a repository's clone once nothing in it is needed. Each comes back as its
/// review opens again, and whatever git wouldn't bring back stays.
void main() {
  withServerpod(
    'The reviews\' clones at rest',
    (sessionBuilder, _) {
      late DateTime clock;
      late SledPulls pulls;

      /// A server with the PRs [changing], its packages prepared at once, read
      /// again every 50 ms.
      Future<void> started(Map<int, List<String>> changing) async {
        clock = DateTime.now().toUtc();
        final held = await HeldPackages.make();
        held.letAllGo();
        pulls = await SledPulls.start(
          sessionBuilder,
          held: held,
          changing: changing,
          pullEvery: const Duration(milliseconds: 50),
          now: () => clock,
        );
      }

      /// Opens the review of PR [number], and waits until all of its code came
      /// (mechanics only).
      Future<List<ReviewEvent>> opened(int number) async {
        final (pageId: _, :events) = await pulls.follow(number);
        await until(
          () =>
              filesIn(events) != null &&
              comingIn(events)?.step == ReviewComingStep.ready,
          what: '#$number\'s code',
        );
        return events;
      }

      /// The server's look at its clones [days] after the one before.
      Future<void> looks({required int days}) async {
        clock = clock.add(Duration(days: days));
        await pulls.world.reviews.seeToClones();
      }

      /// A backup that reads the disk of [world] until the test ends.
      void backupReads(DecisionWorld world) {
        final read = Completer<void>();
        final backup = world.decisions.disk.undisturbed(() => read.future);
        addTearDown(() => backup);
        addTearDown(read.complete);
      }

      /// Whether PR [number]'s review's folder is there.
      bool stands(int number) => Directory(pulls.folderOf(number)).existsSync();

      /// Whether [package]'s file is in PR [number]'s review's folder.
      bool holds(int number, String package) => File(
        '${pulls.folderOf(number)}/${SledPulls.fileOf(package)}',
      ).existsSync();

      /// Removes what preparing [package] wrote in PR [number]'s review's folder,
      /// which leaves nothing in it that git ignores (mechanics only).
      Future<void> unprepare(int number, String package) => Directory(
        '${pulls.folderOf(number)}/$package/.sled',
      ).delete(recursive: true);

      group(
        'Given the reviews of PR acme/sleds#7, dropped today, and of #8, open, a folder of each on the disk,',
        () {
          setUp(() async {
            await started(const {
              7: ['brakes'],
              8: ['skids'],
            });
            await opened(7);
            await opened(8);
            await pulls.drop(7);
            await looks(days: 0);
          });

          test(
            'when the server looks 29 days on, '
            'then both folders hold their files.',
            () async {
              await looks(days: 29);

              expect([holds(7, 'brakes'), holds(8, 'skids')], [true, true]);
            },
          );

          test(
            'when the server looks 30 days on, '
            'then #7\'s files are gone, and #8\'s are there.',
            () async {
              await looks(days: 30);

              expect([holds(7, 'brakes'), holds(8, 'skids')], [false, true]);
            },
          );

          test(
            'when you changed brakes\'s file in #7\'s folder, and the server looks 30 days on, '
            'then that folder is there, as you left it.',
            () async {
              final yours = File(
                '${pulls.folderOf(7)}/${SledPulls.fileOf('brakes')}',
              );
              await yours.writeAsString('fn brakes() {\n  return 9\n}\n');
              await looks(days: 30);

              expect(yours.readAsStringSync(), contains('return 9'));
            },
          );

          test(
            'when #7\'s review opens again on the 20th day, and the server looks 30 days on, '
            'then its folder holds its files.',
            () async {
              await looks(days: 20);
              await opened(7);
              await looks(days: 5);
              await looks(days: 5);

              expect(holds(7, 'brakes'), isTrue);
            },
          );

          test(
            'when you wrote .env in #7\'s folder, which acme/sleds ignores, and the server looks 30 days on, '
            'then .env is there still, and #7\'s files are gone.',
            () async {
              final yours = File('${pulls.folderOf(7)}/.env');
              await yours.writeAsString('SLED=9\n');
              await looks(days: 30);

              expect(
                [yours.readAsStringSync(), holds(7, 'brakes')],
                ['SLED=9\n', false],
              );
            },
          );

          test(
            'when you changed .sled/config in #7\'s folder, which preparing brakes wrote, the server looks 30 days on, and #7\'s review opens again, '
            'then it\'s as you left it, beside #7\'s files.',
            () async {
              final yours = File('${pulls.folderOf(7)}/brakes/.sled/config');
              await yours.writeAsString('brakes 9\n');
              await looks(days: 30);
              await opened(7);

              expect(
                [yours.readAsStringSync(), holds(7, 'brakes')],
                ['brakes 9\n', true],
              );
            },
          );

          test(
            'when you wrote notes.txt in #7\'s folder, which git doesn\'t ignore, and the server looks 30 days on, '
            'then #7\'s folder holds its files still, and yours.',
            () async {
              final yours = File('${pulls.folderOf(7)}/notes.txt');
              await yours.writeAsString('Try 9.\n');
              await looks(days: 30);

              expect(
                [yours.readAsStringSync(), holds(7, 'brakes')],
                ['Try 9.\n', true],
              );
            },
          );

          test(
            'when a backup reads the disk as the server looks 30 days on, '
            'then #7\'s folder holds its files.',
            () async {
              backupReads(pulls.world);
              await looks(days: 30);

              expect(holds(7, 'brakes'), isTrue);
            },
          );

          test(
            'when the server looks 30 days on, and #7\'s review opens again, '
            'then it shows its file, which is in its folder again.',
            () async {
              await looks(days: 30);
              final events = await opened(7);

              expect(
                [filesIn(events), holds(7, 'brakes')],
                [
                  ['brakes/lib/brakes.sled'],
                  true,
                ],
              );
            },
          );
        },
      );

      group(
        'Given the review of PR acme/sleds#7 alone, dropped, nothing in its folder that git ignores, as the server\'s look today noted,',
        () {
          setUp(() async {
            await started(const {
              7: ['brakes'],
            });
            await opened(7);
            await unprepare(7, 'brakes');
            await pulls.drop(7);
            await looks(days: 0);
          });

          test(
            'when the server looks 30 days on, '
            'then its clone of acme/sleds is gone.',
            () async {
              await looks(days: 30);

              expect(Directory(pulls.clone).existsSync(), isFalse);
            },
          );

          test(
            'when the server looks 30 days on, and the review opens again, '
            'then its code is fetched into a clone made again, and its file shows.',
            () async {
              await looks(days: 30);
              final events = await opened(7);

              expect(
                [Directory(pulls.clone).existsSync(), filesIn(events)],
                [
                  true,
                  ['brakes/lib/brakes.sled'],
                ],
              );
            },
          );
        },
      );

      group(
        'Given the review of PR acme/sleds#7 alone, dropped, with your commit "fix: Try 9" on the branch "try" in its folder, nothing in it that git ignores,',
        () {
          late String tried;

          setUp(() async {
            await started(const {
              7: ['brakes'],
            });
            await opened(7);
            await unprepare(7, 'brakes');
            final folder = pulls.folderOf(7);
            tried = await commitChanges(
              folder,
              'fix: Try 9',
              branch: 'try',
              at: '2026-12-02T09:00:00Z',
              files: {
                SledPulls.fileOf('brakes'): 'fn brakes() {\n  return 9\n}\n',
              },
            );
            await pulls.drop(7);
            await looks(days: 0);
          });

          test(
            'when the server looks 30 days on, '
            'then its folder holds its files, at your commit.',
            () async {
              await looks(days: 30);
              final at = await gitIn(pulls.folderOf(7), ['rev-parse', 'HEAD']);

              expect([holds(7, 'brakes'), at], [true, tried]);
            },
          );

          test(
            'when you put its folder back at the PR\'s head, and the server looks 30 days on, and a day after that, '
            'then its folder is gone, and "try" is in its clone still.',
            () async {
              await gitIn(pulls.folderOf(7), [
                'checkout',
                '-q',
                '--detach',
                'try~1',
              ]);
              await looks(days: 30);
              await looks(days: 1);
              final at = await gitIn(pulls.clone, ['rev-parse', 'try']);

              expect([stands(7), at], [false, tried]);
            },
          );
        },
      );

      group(
        'Given a folder that a stop left set aside to be removed,',
        () {
          late Directory left;

          setUp(() async {
            await started(const {
              7: ['brakes'],
            });
            left = Directory('${pulls.world.directory}/reviews/going/x/folder');
            await left.create(recursive: true);
          });

          test(
            'when the server looks, '
            'then it\'s removed.',
            () async {
              await looks(days: 0);

              expect(left.existsSync(), isFalse);
            },
          );

          test(
            'when the server looks as a backup reads the disk, '
            'then it\'s there still.',
            () async {
              backupReads(pulls.world);
              await looks(days: 0);

              expect(left.existsSync(), isTrue);
            },
          );
        },
      );

      group(
        'Given a repository named "atlas.gone", and the open review of its branch "sync", checked out nowhere,',
        () {
          late DecisionWorld world;
          late ReviewView shown;

          setUp(() async {
            world = await DecisionWorld.start(sessionBuilder);
            final repository = await gitRepository(name: 'atlas.gone');
            await gitIn(repository, ['switch', '-q', '-c', 'sync']);
            await commitChanges(
              repository,
              'feat: Sync the grip',
              branch: 'sync',
              at: '2026-12-01T09:00:00Z',
              files: {'lib/sync.dart': numberedLines(3)},
            );
            await gitIn(repository, ['switch', '-q', 'main']);
            final first = await world.coordinatorInRepository(repository);
            await world.reviews.openFor(
              first.token,
              null,
              cwd: repository,
              branch: 'sync',
            );
            final page = (await world.pageRowsOf(first)).single;
            shown = await world.reviewOnceWhole(page.id!);
          });

          test(
            'when the server looks, '
            'then its folder is there, its file in it.',
            () async {
              await world.reviews.seeToClones();

              expect(
                File('${shown.path}/lib/sync.dart').existsSync(),
                isTrue,
              );
            },
          );
        },
      );

      group(
        'Given a project whose open PR #11 its list fetched, in a clone no review needs, as the server\'s look today noted,',
        () {
          late HarborPulls harbor;

          /// Its clone.
          String clone() =>
              '${harbor.world.directory}/reviews/github.com/${HarborPulls.repository}';

          /// The server's look at its clones [days] after the one before.
          Future<void> looksAt({required int days}) async {
            clock = clock.add(Duration(days: days));
            await harbor.world.reviews.seeToClones();
          }

          /// Puts #11 on GitHub, its one commit mooring [times] (mechanics
          /// only).
          Future<void> puts({required int times}) async {
            final at = DateTime.utc(2026, 12, times, 9);
            await harbor.put([
              HarborPull(
                11,
                title: 'Moor the ferries',
                author: 'tove',
                association: 'CONTRIBUTOR',
                at: at,
                writes: {'lib/dock.dart': 'moor\n' * times},
              ),
            ], updated: at);
          }

          /// Waits until its list fetched #11 as it is on GitHub.
          Future<void> untilFetched() => until(
            () async {
              if (!Directory(clone()).existsSync()) return false;
              final head = await Process.run('git', [
                '-C',
                clone(),
                'rev-parse',
                'refs/ruddr/pull/11/head',
              ]);
              return '${head.stdout}'.trim() == harbor.heads[11];
            },
            what: '#11 fetched',
          );

          setUp(() async {
            clock = DateTime.now().toUtc();
            harbor = await harborPulls(
              sessionBuilder,
              pullEvery: const Duration(milliseconds: 50),
              now: () => clock,
            );
            await puts(times: 1);
            await harbor.follow();
            await untilFetched();
            await looksAt(days: 0);
          });

          test(
            'when its list fetches #11\'s new commit 20 days on, and the server looks that day and 10 days after, '
            'then its clone is there.',
            () async {
              clock = clock.add(const Duration(days: 20));
              await puts(times: 2);
              await untilFetched();
              await looksAt(days: 0);
              await looksAt(days: 10);

              expect(Directory(clone()).existsSync(), isTrue);
            },
          );

          test(
            'when its list fetches nothing more, and the server looks 30 days on, '
            'then its clone is gone.',
            () async {
              await looksAt(days: 30);

              expect(Directory(clone()).existsSync(), isFalse);
            },
          );
        },
      );

      group(
        'Given the review of PR acme/sleds#7, closed as its PR merged, your draft "Softer brakes." on it still, nothing in its folder that git ignores,',
        () {
          setUp(() async {
            await started(const {
              7: ['brakes'],
            });
            await opened(7);
            await unprepare(7, 'brakes');
            await pulls.draft(7, 'Softer brakes.', package: 'brakes');
            await pulls.merge(7);
          });

          test(
            'when the server looks today, 30 days on and 30 days after that, '
            'then its clone is there, its folder gone.',
            () async {
              await looks(days: 0);
              await looks(days: 30);
              await looks(days: 30);

              expect(
                [Directory(pulls.clone).existsSync(), stands(7)],
                [true, false],
              );
            },
          );
        },
      );
    },
    rollbackDatabase: RollbackDatabase.disabled,
  );
}
