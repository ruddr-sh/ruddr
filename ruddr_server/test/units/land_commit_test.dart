import 'dart:io';

import 'package:ruddr_server/src/units/units.dart';
import 'package:test/test.dart';

import '../integration/test_tools/serverpod_test_tools.dart';
import 'support/land_gates.dart';
import 'support/land_pool.dart';
import 'support/land_pulls.dart';
import 'support/unit_world.dart' show HeldTimers;

/// Your own commit, asked as a land moves your folder (S689): a land moves
/// main first, then gives your index its commit's files, then its
/// after-land script brings them to your folder. Your commit holds what you
/// staged and nothing else, wherever the land stands, so it never takes
/// back what that land brought.
void main() {
  withServerpod(
    'Your commit as a land moves your folder',
    (sessionBuilder, _) {
      group(
        'Given a team whose project app lands on main, pushed to its remote, its after-land script bringing each commit\'s files to your folder, '
        'and S80, changing notes.txt and adding changes/s80.md, landed by pull request, main moved to its merge and your index not yet,',
        () {
          late PullLands lands;
          late HeldLand s80;

          setUp(() async {
            lands = await PullLands.start(
              sessionBuilder,
              projects: _byPull,
              passed: _s80,
            );
            await _afterRuns(lands.pool, [_brings]);
            s80 = await lands.pool.holdLand(
              'S80',
              (land) => land.syncStartedAt != null,
            );
            await _merges(lands, 'S80');
            await s80.reached();
          });

          test(
            'when you stage docs.txt and commit it by pull request, S80\'s land goes on, and your commit\'s CI passes, '
            'then your commit adds docs.txt alone, and main keeps S80\'s files.',
            () async {
              await _stage(lands.pool, {'docs.txt': 'Mine\n'});
              final asked = await lands.pool.committing(
                lands.timers,
                'docs: Note it',
              );
              s80.goOn();
              await asked.line;
              await _passes(lands, pull: 2);

              expect(await _historyOf(lands.pool), [
                'feat: Add S80 · A changes/s80.md, M notes.txt',
                'docs: Note it · A docs.txt',
              ]);
            },
          );

          test(
            'when you commit with nothing staged, and S80\'s land goes on, '
            'then your commit is refused, as nothing is staged.',
            () async {
              final asked = await lands.pool.committing(
                lands.timers,
                'docs: Note it',
              );
              s80.goOn();

              expect(
                await asked.line,
                startsWith(
                  'refused: nothing is staged in ${lands.pool.repository}: ',
                ),
              );
            },
          );

          test(
            'when you commit docs.txt and S80\'s land stands there past the wait, '
            'then your commit is refused, naming S80\'s land, and none is queued.',
            () async {
              await _stage(lands.pool, {'docs.txt': 'Mine\n'});
              final asked = await lands.pool.committing(
                lands.timers,
                'docs: Note it',
              );
              lands.timers.fireFor(Units.bringsWait);

              expect(
                await asked.line,
                'refused: S80\'s land, ${await _short(lands.pool)}, still '
                'brings its files to ${lands.pool.repository}, so what you '
                'staged can\'t be told from them: unit commit again once it '
                'ended',
              );
              expect(await _commitsAsked(lands.pool), 0);
            },
          );

          test(
            'when you commit docs.txt and the server stops as it waits, '
            'then your commit is refused, to ask again once the server is back.',
            () async {
              await _stage(lands.pool, {'docs.txt': 'Mine\n'});
              final asked = await lands.pool.committing(
                lands.timers,
                'docs: Note it',
              );
              final restarted = lands.pool.world.restart();
              final refused = await asked.line;
              s80.goOn();
              await restarted;

              expect(
                refused,
                'refused: Ruddr is restarting, so your commit wasn\'t queued: '
                'commit it again once it\'s back',
              );
            },
          );
        },
      );

      group(
        'Given a team whose project app lands on main, pushed to its remote, its after-land script bringing each commit\'s files to your folder, '
        'and docs.txt staged there, and S80, changing notes.txt and adding changes/s80.md, landed by pull request, main moved to its merge and your index not yet,',
        () {
          late PullLands lands;
          late HeldLand s80;

          setUpAll(() async {
            lands = await PullLands.start(
              sessionBuilder,
              projects: _byPull,
              passed: _s80,
            );
            await _afterRuns(lands.pool, [_brings]);
            await _stage(lands.pool, {'docs.txt': 'Mine\n'});
            s80 = await lands.pool.holdLand(
              'S80',
              (land) => land.syncStartedAt != null,
            );
            await _merges(lands, 'S80');
            await s80.reached();
          });

          group(
            'when you commit it by pull request, S80\'s land goes on, and your commit\'s CI passes,',
            () {
              late List<String> history;
              late String staged;

              setUpAll(() async {
                final asked = await lands.pool.committing(
                  lands.timers,
                  'docs: Note it',
                );
                s80.goOn();
                await asked.line;
                await _passes(lands, pull: 2);
                history = await _historyOf(lands.pool);
                staged = await _staged(lands.pool);
              });

              test('then your commit adds docs.txt alone.', () {
                expect(history, [
                  'feat: Add S80 · A changes/s80.md, M notes.txt',
                  'docs: Note it · A docs.txt',
                ]);
              });

              test('then nothing stays staged.', () {
                expect(staged, isEmpty);
              });
            },
          );
        },
      );

      group(
        'Given a team whose project app lands on main with no pull request, its after-land script bringing each commit\'s files to your folder, '
        'and S80, changing notes.txt and adding changes/s80.md, landed, main moved to its commit and your index not yet,',
        () {
          late HeldTimers timers;
          late LandPool pool;
          late HeldLand s80;

          setUpAll(() async {
            timers = HeldTimers();
            pool = await LandPool.start(
              sessionBuilder,
              projects: _project,
              passed: _s80,
              timers: timers,
            );
            await _afterRuns(pool, [_brings]);
            s80 = await pool.holdLand(
              'S80',
              (land) => land.syncStartedAt != null,
            );
            await pool.land('S80');
            await s80.reached();
          });

          group(
            'when you stage docs.txt and commit it, and S80\'s land goes on,',
            () {
              late List<String> history;

              setUpAll(() async {
                await _stage(pool, {'docs.txt': 'Mine\n'});
                final asked = await pool.committing(timers, 'docs: Note it');
                s80.goOn();
                await asked.line;
                await pool.world.units.lands;
                history = await _historyOf(pool);
              });

              test(
                'then your commit adds docs.txt alone, and main keeps S80\'s files.',
                () {
                  expect(history, [
                    'feat: Add S80 · A changes/s80.md, M notes.txt',
                    'docs: Note it · A docs.txt',
                  ]);
                },
              );
            },
          );
        },
      );

      group(
        'Given a team whose project app lands on main, changes/s79.md on it, and S80, adding changes/s80.md, landed, '
        'and your index with its file, its after-land script at a gate, before it brings the file to your folder,',
        () {
          late HeldTimers timers;
          late LandPool pool;
          late GatedCheck script;

          setUpAll(() async {
            timers = HeldTimers();
            pool = await LandPool.start(
              sessionBuilder,
              projects: _project,
              committed: {'changes/s79.md': 'S79\n'},
              passed: {
                'S80': {'changes/s80.md': 'S80\n'},
              },
              timers: timers,
            );
            await _afterRuns(pool, [_gateFor(pool, 'S80'), _brings]);
            await pool.land('S80');
            script = (await untilGated(pool.afters, 1)).single;
          });

          group(
            'when you add changes/mine.md, stage the folder changes whole and commit it, and the script goes on,',
            () {
              late List<String> history;

              setUpAll(() async {
                await _write(pool, {'changes/mine.md': 'Mine\n'});
                await pool.world.git(pool.repository, ['add', 'changes']);
                final asked = await pool.committing(timers, 'docs: Note it');
                await sayAt(script, 'pass');
                await asked.line;
                await pool.world.units.lands;
                history = await _historyOf(pool);
              });

              test(
                'then your commit adds changes/mine.md alone, and main keeps changes/s80.md.',
                () {
                  expect(history, [
                    'feat: Add S80 · A changes/s80.md',
                    'docs: Note it · A changes/mine.md',
                  ]);
                },
              );
            },
          );
        },
      );

      group(
        'Given a team whose project app lands on main, and S80, adding changes/s80.md, landed, '
        'and its after-land script at a gate once it brought the file to your folder,',
        () {
          late HeldTimers timers;
          late LandPool pool;
          late GatedCheck script;

          setUpAll(() async {
            timers = HeldTimers();
            pool = await LandPool.start(
              sessionBuilder,
              projects: _project,
              passed: {
                'S80': {'changes/s80.md': 'S80\n'},
              },
              timers: timers,
            );
            await _afterRuns(pool, [_brings, _gateFor(pool, 'S80')]);
            await pool.land('S80');
            script = (await untilGated(pool.afters, 1)).single;
          });

          group(
            'when you move its line to CHANGELOG.md, stage both and commit them, and the script goes on,',
            () {
              late List<String> history;

              setUpAll(() async {
                await pool.world.git(pool.repository, [
                  'rm',
                  '-q',
                  'changes/s80.md',
                ]);
                await _stage(pool, {'CHANGELOG.md': 'S80\n'});
                final asked = await pool.committing(timers, 'chore: 1.0.1');
                await sayAt(script, 'pass');
                await asked.line;
                await pool.world.units.lands;
                history = await _historyOf(pool);
              });

              test(
                'then your commit holds both, changes/s80.md taken away as you staged it.',
                () {
                  expect(history, [
                    'feat: Add S80 · A changes/s80.md',
                    'chore: 1.0.1 · A CHANGELOG.md, D changes/s80.md',
                  ]);
                },
              );
            },
          );
        },
      );

      group(
        'Given a team whose project app lands on main, its CHANGES.md of five lines, and S80, changing its last line, landed, '
        'and main moved to its commit, your index not yet,',
        () {
          late HeldTimers timers;
          late LandPool pool;
          late HeldLand s80;

          setUp(() async {
            timers = HeldTimers();
            pool = await LandPool.start(
              sessionBuilder,
              projects: _project,
              committed: {'CHANGES.md': _lines()},
              passed: {
                'S80': {'CHANGES.md': _lines(last: 'S80\'s')},
              },
              timers: timers,
            );
            s80 = await pool.holdLand(
              'S80',
              (land) => land.syncStartedAt != null,
            );
            await pool.land('S80');
            await s80.reached();
          });

          test(
            'when you stage CHANGES.md with its first line changed from what it was before S80, commit it, and S80\'s land goes on, '
            'then your commit is refused, as CHANGES.md lacks what S80 changed in it.',
            () async {
              await _stage(pool, {'CHANGES.md': _lines(first: 'mine')});
              final asked = await pool.committing(timers, 'docs: Note it');
              s80.goOn();
              final refused = await asked.line;
              await pool.world.units.lands;

              expect(
                refused,
                'refused: your staged CHANGES.md lacks what S80\'s land, '
                '${await _short(pool)}, changed there: bring that in, stage '
                'it again, then unit commit <<\'MD\'',
              );
              expect(await _historyOf(pool), ['feat: Add S80 · M CHANGES.md']);
            },
          );

          test(
            'when you stage CHANGES.md with its last line changed too, from what it was before S80, commit it, and S80\'s land goes on, '
            'then your commit is refused, as it doesn\'t apply on main.',
            () async {
              await _stage(pool, {'CHANGES.md': _lines(last: 'mine')});
              final asked = await pool.committing(timers, 'docs: Note it');
              s80.goOn();
              final refused = await asked.line;
              await pool.world.units.lands;

              expect(
                refused,
                startsWith('refused: your staged files don\'t apply on main: '),
              );
              expect(await _historyOf(pool), ['feat: Add S80 · M CHANGES.md']);
            },
          );
        },
      );

      group(
        'Given a team whose project app lands on main, its CHANGES.md of five lines, and S80, changing its last line, landed, '
        'and its land failed, as your index held CHANGES.md staged, its first line changed from what it was before S80,',
        () {
          late HeldTimers timers;
          late LandPool pool;

          setUp(() async {
            timers = HeldTimers();
            pool = await _failedOver(
              sessionBuilder,
              timers,
              committed: {'CHANGES.md': _lines()},
              writes: {'CHANGES.md': _lines(last: 'S80\'s')},
              staged: {'CHANGES.md': _lines(first: 'mine')},
            );
          });

          test(
            'when you bring S80\'s line into it, stage it again and commit it, '
            'then your commit lands after S80\'s, and CHANGES.md on main holds both changes.',
            () async {
              final settled = _lines(first: 'mine', last: 'S80\'s');

              await _stage(pool, {'CHANGES.md': settled});
              await pool.committing(timers, 'docs: Note it');
              await pool.world.units.lands;

              expect(await _historyOf(pool), [
                'feat: Add S80 · M CHANGES.md',
                'docs: Note it · M CHANGES.md',
              ]);
              expect('${await _onMain(pool, 'CHANGES.md')}\n', settled);
            },
          );

          test(
            'when you commit it as it\'s still staged, '
            'then your commit is refused, as CHANGES.md lacks what S80 changed in it.',
            () async {
              final refused = await (await pool.committing(
                timers,
                'docs: Note it',
              )).line;

              expect(refused, await _lacksS80s(pool));
            },
          );

          test(
            'when you change the line beside S80\'s too, stage it without S80\'s and commit it, '
            'then your commit is refused, as it doesn\'t apply on main.',
            () async {
              await _stage(pool, {
                'CHANGES.md': _lines(first: 'mine', fourth: 'mine too'),
              });
              final refused = await (await pool.committing(
                timers,
                'docs: Note it',
              )).line;

              expect(
                refused,
                'refused: your staged files don\'t apply on main: a conflict '
                'in CHANGES.md',
              );
            },
          );
        },
      );

      group(
        'Given a team whose project app lands on main, its CHANGES.md of one line, and S80, adding a line at its end, landed, '
        'and its land failed, as your index held CHANGES.md staged, with a line of yours at the end it had before S80,',
        () {
          late HeldTimers timers;
          late LandPool pool;

          setUp(() async {
            timers = HeldTimers();
            pool = await _failedOver(
              sessionBuilder,
              timers,
              committed: {'CHANGES.md': 'one\n'},
              writes: {'CHANGES.md': 'one\nS80\'s\n'},
              staged: {'CHANGES.md': 'one\nmine\n'},
            );
          });

          test(
            'when you put your line after S80\'s, stage it again and commit it, '
            'then your commit lands after S80\'s, and CHANGES.md on main holds both lines.',
            () async {
              await _stage(pool, {'CHANGES.md': 'one\nS80\'s\nmine\n'});
              await pool.committing(timers, 'docs: Note it');
              await pool.world.units.lands;

              expect(await _historyOf(pool), [
                'feat: Add S80 · M CHANGES.md',
                'docs: Note it · M CHANGES.md',
              ]);
              expect(await _onMain(pool, 'CHANGES.md'), 'one\nS80\'s\nmine');
            },
          );

          test(
            'when you commit it as it\'s still staged, '
            'then your commit is refused, as it doesn\'t apply on main.',
            () async {
              final refused = await (await pool.committing(
                timers,
                'docs: Note it',
              )).line;

              expect(
                refused,
                'refused: your staged files don\'t apply on main: a conflict '
                'in CHANGES.md',
              );
            },
          );
        },
      );

      group(
        'Given a team whose project app lands on main, its CHANGES.md of five lines, and S80, changing its last line, landed, '
        'and its land failed, as your index held CHANGES.md staged, its fourth line, beside S80\'s, changed,',
        () {
          late HeldTimers timers;
          late LandPool pool;

          setUp(() async {
            timers = HeldTimers();
            pool = await _failedOver(
              sessionBuilder,
              timers,
              committed: {'CHANGES.md': _lines()},
              writes: {'CHANGES.md': _lines(last: 'S80\'s')},
              staged: {'CHANGES.md': _lines(fourth: 'mine')},
            );
          });

          test(
            'when you bring S80\'s line into it, stage it again and commit it, '
            'then your commit lands after S80\'s, and CHANGES.md on main holds both changes.',
            () async {
              final settled = _lines(fourth: 'mine', last: 'S80\'s');

              await _stage(pool, {'CHANGES.md': settled});
              await pool.committing(timers, 'docs: Note it');
              await pool.world.units.lands;

              expect(await _historyOf(pool), [
                'feat: Add S80 · M CHANGES.md',
                'docs: Note it · M CHANGES.md',
              ]);
              expect('${await _onMain(pool, 'CHANGES.md')}\n', settled);
            },
          );
        },
      );

      group(
        'Given a team whose project app lands on main, and S80, changing notes.txt and adding changes/s80.md, landed, '
        'and its land failed, as your index held notes.txt staged, and you brought its files from main since, in place of yours,',
        () {
          late HeldTimers timers;
          late LandPool pool;

          setUpAll(() async {
            timers = HeldTimers();
            pool = await _failedOver(
              sessionBuilder,
              timers,
              committed: const {},
              writes: _s80['S80']!,
              staged: {'notes.txt': 'mine\n'},
            );
            await pool.world.git(pool.repository, [
              'restore',
              '-SW',
              '--source=main',
              '--',
              '.',
            ]);
          });

          group(
            'when you move changes/s80.md\'s line to CHANGELOG.md, stage both and commit them,',
            () {
              late String line;
              late List<String> history;
              late String staged;

              setUpAll(() async {
                await pool.world.git(pool.repository, [
                  'rm',
                  '-q',
                  'changes/s80.md',
                ]);
                await _stage(pool, {'CHANGELOG.md': 'S80\n'});
                line = await (await pool.committing(
                  timers,
                  'chore: App 1.0.1',
                )).line;
                await pool.world.units.lands;
                history = await _historyOf(pool);
                staged = await _staged(pool);
              });

              test(
                'then your commit holds both, changes/s80.md taken away as you staged it.',
                () {
                  expect(history, [
                    'feat: Add S80 · A changes/s80.md, M notes.txt',
                    'chore: App 1.0.1 · A CHANGELOG.md, D changes/s80.md',
                  ]);
                },
              );

              test(
                'then its answer says it takes changes/s80.md back.',
                () async {
                  final s80 = await pool.world.git(pool.repository, [
                    'rev-parse',
                    'main~1',
                  ]);

                  expect(
                    line,
                    endsWith(
                      ' · takes changes/s80.md back to before S80\'s land, '
                      '${s80.substring(0, 7)}',
                    ),
                  );
                },
              );

              test('then nothing stays staged.', () {
                expect(staged, isEmpty);
              });
            },
          );
        },
      );

      group(
        'Given a team whose project app lands on main, its CHANGES.md of five lines, and S80, changing its last line, landed, '
        'and your index with its file, its land then failed, as its after-land script did,',
        () {
          late HeldTimers timers;
          late LandPool pool;

          setUp(() async {
            timers = HeldTimers();
            pool = await LandPool.start(
              sessionBuilder,
              projects: _project,
              committed: {'CHANGES.md': _lines()},
              passed: {
                'S80': {'CHANGES.md': _lines(last: 'S80\'s')},
              },
              timers: timers,
            );
            await _afterRuns(pool, ['exit 1']);
            await pool.land('S80');
            await pool.world.units.lands;
          });

          test(
            'when you change the line beside S80\'s, stage it and commit it, '
            'then your commit lands after S80\'s, and CHANGES.md on main holds both changes.',
            () async {
              final changed = _lines(fourth: 'mine', last: 'S80\'s');

              await _stage(pool, {'CHANGES.md': changed});
              await pool.committing(timers, 'docs: Note it');
              await pool.world.units.lands;

              expect(await _historyOf(pool), [
                'feat: Add S80 · M CHANGES.md',
                'docs: Note it · M CHANGES.md',
              ]);
              expect('${await _onMain(pool, 'CHANGES.md')}\n', changed);
            },
          );

          test(
            'when you stage it with its first line changed from what it was before S80, and commit it, '
            'then your commit is refused, as CHANGES.md lacks what S80 changed in it.',
            () async {
              await _stage(pool, {'CHANGES.md': _lines(first: 'mine')});
              final refused = await (await pool.committing(
                timers,
                'docs: Note it',
              )).line;

              expect(refused, await _lacksS80s(pool));
            },
          );

          test(
            'when you remove it and commit that, '
            'then your commit takes CHANGES.md away.',
            () async {
              await pool.world.git(pool.repository, [
                'rm',
                '-q',
                '--cached',
                'CHANGES.md',
              ]);
              await pool.committing(timers, 'docs: Note it');
              await pool.world.units.lands;

              expect(await _historyOf(pool), [
                'feat: Add S80 · M CHANGES.md',
                'docs: Note it · D CHANGES.md',
              ]);
            },
          );
        },
      );

      group(
        'Given a team whose project app lands on main, its after-land script bringing each commit\'s files to your folder, '
        'and S80, changing notes.txt and adding changes/s80.md, landing, the server stopped once its sync of your index was written as started,',
        () {
          late HeldTimers timers;
          late LandPool pool;

          setUpAll(() async {
            timers = HeldTimers();
            pool = await LandPool.start(
              sessionBuilder,
              projects: _project,
              passed: _s80,
              timers: timers,
            );
            await _afterRuns(pool, [_brings]);
            await pool.world.restartStoppingWhen(
              () async => (await pool.world.landsOf(
                pool.coordinator,
              )).any((land) => land.syncStartedAt != null),
            );
            await pool.land('S80');
            await pool.world.units.lands;
          });

          group(
            'when you stage docs.txt, the server starts, and you commit it as the sync goes on with your index\'s lock taken,',
            () {
              late List<String> history;

              setUpAll(() async {
                await _stage(pool, {'docs.txt': 'Mine\n'});
                final s80 = await pool.holdLand(
                  'S80',
                  (land) => land.syncLock != null,
                );
                await s80.reached();
                final asked = await pool.committing(timers, 'docs: Note it');
                s80.goOn();
                await asked.line;
                await pool.world.units.lands;
                history = await _historyOf(pool);
              });

              test(
                'then S80\'s land ends, and your commit adds docs.txt alone after it.',
                () {
                  expect(history, [
                    'feat: Add S80 · A changes/s80.md, M notes.txt',
                    'docs: Note it · A docs.txt',
                  ]);
                },
              );
            },
          );
        },
      );

      group(
        'Given a team whose project app lands on main, its after-land script bringing each commit\'s files to your folder, '
        'and your commit of docs.txt, then S80, changing notes.txt and adding changes/s80.md, landed, main moved to S80\'s commit and your index not yet,',
        () {
          late HeldTimers timers;
          late LandPool pool;
          late HeldLand s80;

          setUpAll(() async {
            timers = HeldTimers();
            pool = await LandPool.start(
              sessionBuilder,
              projects: _project,
              passed: _s80,
              timers: timers,
            );
            await _afterRuns(pool, [_brings]);
            await _stage(pool, {'docs.txt': 'First\n'});
            await pool.committing(timers, 'docs: First');
            await pool.world.units.lands;
            s80 = await pool.holdLand(
              'S80',
              (land) => land.syncStartedAt != null,
            );
            await pool.land('S80');
            await s80.reached();
          });

          group(
            'when you change docs.txt again, stage it and commit it, and S80\'s land goes on,',
            () {
              late List<String> history;

              setUpAll(() async {
                await _stage(pool, {'docs.txt': 'Second\n'});
                final asked = await pool.committing(timers, 'docs: Second');
                s80.goOn();
                await asked.line;
                await pool.world.units.lands;
                history = await _historyOf(pool);
              });

              test(
                'then main holds your first commit, S80\'s and your second, each its own files alone.',
                () {
                  expect(history, [
                    'docs: First · A docs.txt',
                    'feat: Add S80 · A changes/s80.md, M notes.txt',
                    'docs: Second · M docs.txt',
                  ]);
                },
              );
            },
          );
        },
      );

      group(
        'Given a team whose project app lands on main, and your commit of docs.txt landed, its after-land script at a gate,',
        () {
          late HeldTimers timers;
          late LandPool pool;
          late GatedCheck script;

          setUpAll(() async {
            timers = HeldTimers();
            pool = await LandPool.start(
              sessionBuilder,
              projects: _project,
              passed: const {},
              timers: timers,
            );
            await _afterRuns(pool, [_gateFor(pool, '')]);
            await _stage(pool, {'docs.txt': 'First\n'});
            await pool.committing(timers, 'docs: First');
            script = (await untilGated(pool.afters, 1)).single;
          });

          group('when you change docs.txt again and commit it,', () {
            late String line;
            late List<String> history;

            setUpAll(() async {
              await _stage(pool, {'docs.txt': 'Second\n'});
              line = await (await pool.committing(timers, 'docs: Second')).line;
              await sayAt(script, 'pass');
              await sayAt((await untilGated(pool.afters, 2)).last, 'pass');
              await pool.world.units.lands;
              history = await _historyOf(pool);
            });

            test(
              'then it\'s queued at once, the script still at its gate.',
              () {
                expect(line, 'your commit · landing on main now');
              },
            );

            test('then it changes docs.txt from your first commit\'s.', () {
              expect(history, [
                'docs: First · A docs.txt',
                'docs: Second · M docs.txt',
              ]);
            });
          });
        },
      );

      group(
        'Given a team whose project app lands on main, and S80, changing notes.txt and adding changes/s80.md, landed, '
        'and its land failed, as another git held your index\'s lock, so your index hasn\'t its files,',
        () {
          late HeldTimers timers;
          late LandPool pool;

          setUp(() async {
            timers = HeldTimers();
            pool = await LandPool.start(
              sessionBuilder,
              projects: _project,
              passed: _s80,
              timers: timers,
            );
            final s80 = await pool.holdLand(
              'S80',
              (land) => land.syncStartedAt != null,
            );
            await pool.land('S80');
            await s80.reached();
            final lock = File('${pool.repository}/.git/index.lock');
            await lock.create();
            s80.goOn();
            await pool.world.units.lands;
            await lock.delete();
          });

          test(
            'when you stage docs.txt and commit it, '
            'then your commit adds docs.txt alone, and main keeps S80\'s files.',
            () async {
              await _stage(pool, {'docs.txt': 'Mine\n'});
              await pool.committing(timers, 'docs: Note it');
              await pool.world.units.lands;

              expect(await _historyOf(pool), [
                'feat: Add S80 · A changes/s80.md, M notes.txt',
                'docs: Note it · A docs.txt',
              ]);
            },
          );

          test(
            'when you stage docs.txt and commit it, '
            'then its answer names S80\'s files, which your commit is without.',
            () async {
              final s80 = await _short(pool);

              await _stage(pool, {'docs.txt': 'Mine\n'});
              final line = await (await pool.committing(
                timers,
                'docs: Note it',
              )).line;

              expect(
                line,
                endsWith(
                  ' · without changes/s80.md and notes.txt, which S80\'s '
                  'land, $s80, never brought to your index',
                ),
              );
            },
          );

          test(
            'when you commit with nothing staged, '
            'then your commit is refused, naming S80 and its files to bring there.',
            () async {
              final refused = await (await pool.committing(
                timers,
                'docs: Note it',
              )).line;

              expect(
                refused,
                'refused: nothing is staged in ${pool.repository} but files '
                'as they were before S80\'s land, ${await _short(pool)}, '
                'which failed as it brought them there: bring each, git '
                'restore -SW --source ${await _short(pool)} -- <file>, or '
                'take it back by a unit:\n'
                'changes/s80.md\n'
                'notes.txt',
              );
            },
          );
        },
      );

      group(
        'Given a team whose project app lands on main, S80, changing notes.txt and adding changes/s80.md, landed and ended, '
        'and its change staged the other way round, to take it back,',
        () {
          late HeldTimers timers;
          late LandPool pool;

          setUpAll(() async {
            timers = HeldTimers();
            pool = await LandPool.start(
              sessionBuilder,
              projects: _project,
              passed: _s80,
              timers: timers,
            );
            await _afterRuns(pool, [_brings]);
            await pool.land('S80');
            await pool.world.units.lands;
            await pool.world.git(pool.repository, [
              'revert',
              '--no-commit',
              'main',
            ]);
          });

          group('when you commit it,', () {
            late List<String> history;

            setUpAll(() async {
              await pool.committing(timers, 'revert: Take S80 back');
              await pool.world.units.lands;
              history = await _historyOf(pool);
            });

            test(
              'then your commit takes S80\'s change back, as you staged it.',
              () {
                expect(history, [
                  'feat: Add S80 · A changes/s80.md, M notes.txt',
                  'revert: Take S80 back · D changes/s80.md, M notes.txt',
                ]);
              },
            );
          });
        },
      );

      group(
        'Given a team whose project app lands on main, S80, changing notes.txt and adding changes/s80.md, landing, '
        'and its database gone as main moved to its commit, back since, the lands stopped there,',
        () {
          late HeldTimers timers;
          late LandPool pool;

          setUpAll(() async {
            timers = HeldTimers();
            pool = await LandPool.start(
              sessionBuilder,
              projects: _project,
              passed: _s80,
              timers: timers,
            );
            await _afterRuns(pool, [_brings]);
            var gone = true;
            final main = File('${pool.repository}/.git/refs/heads/main');
            await pool.world.restartRefusingWhile(
              () => gone && main.readAsStringSync().trim() != pool.before,
            );
            await pool.land('S80');
            await pool.world.units.lands;
            gone = false;
          });

          group('when you stage docs.txt and commit it,', () {
            late List<String> history;

            setUpAll(() async {
              await _stage(pool, {'docs.txt': 'Mine\n'});
              await (await pool.committing(timers, 'docs: Note it')).line;
              await pool.world.units.lands;
              history = await _historyOf(pool);
            });

            test(
              'then S80\'s land goes on to its end, and your commit adds docs.txt alone after it.',
              () {
                expect(history, [
                  'feat: Add S80 · A changes/s80.md, M notes.txt',
                  'docs: Note it · A docs.txt',
                ]);
              },
            );
          });
        },
      );
    },
    rollbackDatabase: RollbackDatabase.disabled,
  );
}

/// S80, passed, changing notes.txt and adding changes/s80.md.
const _s80 = {
  'S80': {'notes.txt': 'first\nS80\n', 'changes/s80.md': 'S80\n'},
};

/// The settings' `projects:` for a project app that lands on main, with
/// the after-land script [_afterRuns] writes in [scripts].
String _project(String scripts) =>
    '''
projects:
  app:
    branch: main
    after: sh $scripts/after.sh
''';

/// [_project]'s, each land by pull request.
String _byPull(String scripts) => '${_project(scripts)}    prs: true\n';

/// Writes [pool]'s after-land script, [lines] in their order, run in the
/// coordinator's folder with the commit and its unit (mechanics only).
Future<void> _afterRuns(LandPool pool, List<String> lines) async {
  await Directory(pool.afters).create();
  await File(
    '${pool.scripts}/after.sh',
  ).writeAsString([for (final line in lines) '$line\n'].join());
}

/// The line of an after-land script that brings its commit's files to the
/// folder it runs in.
const _brings =
    'git checkout -q "\$1" -- \$(git diff --name-only --diff-filter=d "\$1~1" "\$1")';

/// The line of an after-land script that waits at a gate of its own in
/// [pool]'s afters for the land of unit [name], empty for your commit's
/// (mechanics only).
String _gateFor(LandPool pool, String name) =>
    'if [ "\$2" = "$name" ]; then ${ownGateCheck(pool.afters, 'after')}; fi';

/// CHANGES.md's five lines, with its first, its fourth and its last as
/// given.
String _lines({
  String first = 'one',
  String fourth = 'four',
  String last = 'five',
}) => '$first\ntwo\nthree\n$fourth\n$last\n';

/// A team on [_project] whose S80, writing [writes] over [committed], lands
/// while the coordinator's index holds [staged], written as main moved to
/// its commit, so its land fails there (mechanics only).
Future<LandPool> _failedOver(
  TestSessionBuilder sessionBuilder,
  HeldTimers timers, {
  required Map<String, String> committed,
  required Map<String, String> writes,
  required Map<String, String> staged,
}) async {
  final pool = await LandPool.start(
    sessionBuilder,
    projects: _project,
    committed: committed,
    passed: {'S80': writes},
    timers: timers,
  );
  final s80 = await pool.holdLand('S80', (land) => land.syncStartedAt != null);
  await pool.land('S80');
  await s80.reached();
  await _stage(pool, staged);
  s80.goOn();
  await pool.world.units.lands;
  return pool;
}

/// Writes [files] in the coordinator's folder (mechanics only).
Future<void> _write(LandPool pool, Map<String, String> files) async {
  for (final MapEntry(key: path, value: text) in files.entries) {
    final file = File('${pool.repository}/$path');
    await file.parent.create(recursive: true);
    await file.writeAsString(text);
  }
}

/// Writes [files] in the coordinator's folder and stages them there
/// (mechanics only).
Future<void> _stage(LandPool pool, Map<String, String> files) async {
  await _write(pool, files);
  await pool.world.git(pool.repository, ['add', '--', ...files.keys]);
}

/// Lands unit [name] by pull request, its CI passed, up to where its land
/// is held (mechanics only).
Future<void> _merges(PullLands lands, String name) async {
  await lands.land(name);
  await lands.gh.checksOn(await lands.headOf('unit/$name'), {
    'project': 'pass',
  });
  lands.aMinuteTicks();
}

/// Has pull request [pull]'s CI pass and its land end (mechanics only).
Future<void> _passes(PullLands lands, {required int pull}) async {
  await lands.pool.world.units.lands;
  await lands.gh.checksOn(await lands.headOf(lands.gh.pull(pull).branch), {
    'project': 'pass',
  });
  await lands.aMinutePasses();
}

/// main's commits since the lands began, the first first, each its subject
/// and the files it changes from the one before it, as git names each
/// change.
Future<List<String>> _historyOf(LandPool pool) async => [
  for (final subject in await pool.landed())
    '$subject · ${(await pool.world.git(pool.repository, ['log', '-1', '--no-renames', '--name-status', '--format=', '--fixed-strings', '--grep=$subject', 'main'])).split('\n').map((line) => line.replaceAll('\t', ' ')).join(', ')}',
];

/// What `ruddr unit commit` says of CHANGES.md staged without S80's change
/// of it, S80's commit main's.
Future<String> _lacksS80s(LandPool pool) async =>
    'refused: your staged CHANGES.md lacks what S80\'s land, '
    '${await _short(pool)}, changed there: bring that in, stage it again, '
    "then unit commit <<'MD'";

/// What the coordinator's index stages, a path a line.
Future<String> _staged(LandPool pool) =>
    pool.world.git(pool.repository, ['diff', '--cached', '--name-only']);

/// [path] as main holds it.
Future<String> _onMain(LandPool pool, String path) =>
    pool.world.git(pool.repository, ['show', 'main:$path']);

/// main's commit's first seven digits.
Future<String> _short(LandPool pool) async =>
    (await pool.world.git(pool.repository, ['rev-parse', 'main'])).substring(
      0,
      7,
    );

/// How many of the coordinator's own commits were queued to land.
Future<int> _commitsAsked(LandPool pool) async => (await pool.world.landsOf(
  pool.coordinator,
)).where((land) => land.units.isEmpty).length;
