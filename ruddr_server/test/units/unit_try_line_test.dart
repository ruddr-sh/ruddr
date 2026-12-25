@Timeout(Duration(minutes: 3))
library;

import 'dart:io';

import 'package:ruddr_server/src/generated/protocol.dart';
import 'package:test/test.dart';

import '../integration/test_tools/serverpod_test_tools.dart';
import '../team/support/team_support.dart';
import 'support/try_team.dart';
import 'support/unit_world.dart' show briefOf;

/// The line of the members' tries for GitHub's machines (S692): each goes
/// once it fits in what the lands leave, a review's ahead of the members',
/// and one that doesn't fit lets those after it by, for 10 minutes (S742). A
/// coordinator lists its team's, and moves one ahead of the members' (S722).
/// A restart keeps the line, and what each land's jobs were read to hold.
void main() {
  withServerpod(
    'The line of the members\' tries',
    (sessionBuilder, _) {
      group(
        'Given a project for which GitHub runs 7 machines at once, a try of two tests on GitHub, which may take 3, '
        'and one of four, which may take 5, waiting since 10:00,',
        () {
          late TryTeam team;
          late DateTime clock;
          late String running;
          late String large;

          setUp(() async {
            clock = DateTime.utc(2026, 12, 24, 10);
            team = await _team(sessionBuilder, machines: 7, now: () => clock);
            running = _branchOf(await _ask(team, 'lands', tests: 2));
            large = _branchOf(await _ask(team, 'lands-2', tests: 4));
          });

          test(
            'when two of one test each are asked for at 10:09, '
            'then both go, and the one of four still waits.',
            () async {
              clock = DateTime.utc(2026, 12, 24, 10, 9);
              final small = [
                _branchOf(await _ask(team, 'lands-3', tests: 1)),
                _branchOf(await _ask(team, 'lands-4', tests: 1)),
              ];

              expect(
                await team.branches(),
                unorderedEquals([running, ...small]),
              );
              expect(team.pushesOf(large), isEmpty);
            },
          );

          test(
            'when one of one test is asked for at 10:10, and the first ends, '
            'then it\'s told nothing goes by the one of four, which goes, and then the one of one test (S742).',
            () async {
              clock = DateTime.utc(2026, 12, 24, 10, 10);
              final printed = await _ask(team, 'lands-3', tests: 1);
              final waited = team.pushesOf(_branchOf(printed));
              await _ends(team, running, run: '91');
              await team.aMinutePasses();

              expect(
                printed,
                contains(
                  ' · waits for room, 1 try before it · nothing goes by try ${large.split('-').last} any more · takes 2 machines · ',
                ),
              );
              expect(waited, isEmpty);
              expect(
                await team.branches(),
                unorderedEquals([large, _branchOf(printed)]),
              );
            },
          );

          test(
            'when the server starts again at 10:03, and one of one test is asked for at 10:10, '
            'then it waits behind the one of four.',
            () async {
              clock = DateTime.utc(2026, 12, 24, 10, 3);
              await team.world.restart();
              await team.world.tries.idle;
              clock = DateTime.utc(2026, 12, 24, 10, 10);
              final printed = await _ask(team, 'lands-3', tests: 1);

              expect(
                printed,
                contains(' · waits for room, 1 try before it · '),
              );
              expect(await team.branches(), [running]);
            },
          );
        },
      );

      group(
        'Given a project for which GitHub runs one machine at once, a member\'s try on it, ten more of the members\' waiting, '
        'and S80 in its reviewer\'s hands,',
        () {
          late TryTeam team;
          late String running;
          late String review;

          setUp(() async {
            team = await _team(sessionBuilder, machines: 1);
            running = _branchOf(await _ask(team, 'lands', tests: 1));
            for (var at = 2; at <= 11; at++) {
              await _ask(team, 'lands-$at', tests: 1);
            }
            review = await team.inReview('S80', {'test/1_test.dart': 'S80\n'});
          });

          test(
            'when the reviewer asks for a try, '
            'then it\'s next in line, and the members\' last has ten before it.',
            () async {
              final printed = await _asReviewer(team, review);
              final last = await _again(team, 'lands-11');

              expect(printed, contains(' · waits for room, next in line · '));
              expect(
                last,
                contains(' · waits for room, 10 tries before it · '),
              );
            },
          );

          test(
            'when the reviewer asks for a try, and the one on GitHub ends, '
            'then the reviewer\'s goes, alone.',
            () async {
              final branch = _branchOf(await _asReviewer(team, review));
              await _ends(team, running, run: '91');
              await team.aMinutePasses();

              expect(await team.branches(), [branch]);
            },
          );

          test(
            'when the reviewer asks for a try, the server starts again, and the one on GitHub ends, '
            'then the reviewer\'s goes, alone.',
            () async {
              final branch = _branchOf(await _asReviewer(team, review));
              await team.world.restart();
              await team.world.tries.idle;
              await _ends(team, running, run: '91');
              await team.aMinutePasses();

              expect(await team.branches(), [branch]);
            },
          );
        },
      );

      group(
        'Given a project for which GitHub runs one machine at once, a member\'s try on it since 10:00, eleven more of the members\' waiting, '
        'and S80 in its reviewer\'s hands,',
        () {
          late TryTeam team;
          late String running;
          late List<String> waiting;
          late String review;

          setUp(() async {
            var clock = DateTime.utc(2026, 12, 24, 10);
            team = await _team(
              sessionBuilder,
              machines: 1,
              // Each reading a little later, as a clock's are.
              now: () => clock = clock.add(const Duration(milliseconds: 1)),
            );
            running = await _ask(team, 'lands', tests: 1);
            waiting = [
              for (var at = 2; at <= 12; at++)
                await _ask(team, 'lands-$at', tests: 1),
            ];
            review = await team.inReview('S80', {'test/1_test.dart': 'S80\n'});
          });

          test(
            'when you move the last, '
            'then it\'s next in line, past the ten before it, and you\'re told how many machines it takes.',
            () async {
              final last = numberIn(waiting.last);
              final moved = await _moves(team, last);
              final first = await _again(team, 'lands-2');

              expect(
                moved,
                'try $last · moved · waits for room, next in line · goes once 1 machine is free, none now · takes 1 machine',
              );
              expect(first, contains(' · waits for room, 1 try before it · '));
            },
          );

          test(
            'when you move the last and then the first, the one on GitHub ends, and the next one after it, '
            'then the last went, and then the first.',
            () async {
              await _moves(team, numberIn(waiting.last));
              await _moves(team, numberIn(waiting.first));
              await _ends(team, _branchOf(running), run: '91');
              await team.aMinutePasses();
              final next = await team.branches();
              await _ends(team, _branchOf(waiting.last), run: '92');
              await team.aMinutePasses();

              expect(
                [...next, ...await team.branches()],
                [_branchOf(waiting.last), _branchOf(waiting.first)],
              );
            },
          );

          test(
            'when you move the last, and the reviewer asks for a try, '
            'then the reviewer\'s is next in line, and the last has it alone before it.',
            () async {
              await _moves(team, numberIn(waiting.last));
              final reviewers = await _asReviewer(team, review);
              final last = await _again(team, 'lands-12');

              expect(
                reviewers,
                contains(' · waits for room, next in line · '),
              );
              expect(last, contains(' · waits for room, 1 try before it · '));
            },
          );

          test(
            'when you move the last, the server starts again, and the one on GitHub ends, '
            'then the last goes, alone.',
            () async {
              await _moves(team, numberIn(waiting.last));
              await team.world.restart();
              await team.world.tries.idle;
              await _ends(team, _branchOf(running), run: '91');
              await team.aMinutePasses();

              expect(await team.branches(), [_branchOf(waiting.last)]);
            },
          );

          test(
            'when you move the last, and its member asks for its test again as its folder moved on, '
            'then the new one is next in line, in its place.',
            () async {
              final last = numberIn(waiting.last);
              await _moves(team, last);
              await team.write(_folderOf(team, 'lands-12'), {
                'test/1_test.dart': 'Moored\n',
              });
              final again = await _again(team, 'lands-12');

              expect(
                again,
                contains(' · takes try $last\'s place, next in line · '),
              );
            },
          );

          test(
            'when you move the one on GitHub, '
            'then you\'re told it\'s there already, and since when.',
            () async {
              final number = numberIn(running);

              expect(
                await _refusalOf(_moves(team, number)),
                'try $number is on GitHub already, since 10:00',
              );
            },
          );

          test(
            'when you move one its member took back, '
            'then you\'re told it\'s over.',
            () async {
              final last = numberIn(waiting.last);
              await team.world.tries.drop(team.implementer.token, '$last');

              expect(
                await _refusalOf(_moves(team, last)),
                'try $last is over already',
              );
            },
          );

          test(
            'when its member moves the last, '
            'then it\'s refused with who can, and the last has ten before it still.',
            () async {
              final refused = await _refusalOf(
                team.world.tries.first(
                  team.implementer.token,
                  '${numberIn(waiting.last)}',
                ),
              );

              expect(refused, startsWith('only your coordinator moves a try'));
              expect(
                await _again(team, 'lands-12'),
                contains(' · waits for room, 10 tries before it · '),
              );
            },
          );

          test(
            'when another team\'s coordinator moves the last, '
            'then it\'s refused, and the last has ten before it still.',
            () async {
              final last = numberIn(waiting.last);
              final other = await coordinatorIn(
                team.world.chats,
                cwd: team.world.repositoryOf(team.coordinator),
              );
              final refused = await _refusalOf(
                team.world.tries.first(other.token, '$last'),
              );

              expect(refused, 'your team asked for no try $last');
              expect(
                await _again(team, 'lands-12'),
                contains(' · waits for room, 10 tries before it · '),
              );
            },
          );
        },
      );

      group(
        'Given a project for which GitHub runs 7 machines at once, a try of two tests on GitHub, which may take 3, '
        'and one of four, which may take 5, first in line since 10:00, so nothing goes by it at 10:11, with one of one test, which may take 2, asked for then,',
        () {
          late TryTeam team;
          late DateTime clock;
          late String running;
          late String large;
          late String small;

          setUp(() async {
            clock = DateTime.utc(2026, 12, 24, 10);
            team = await _team(sessionBuilder, machines: 7, now: () => clock);
            running = _branchOf(await _ask(team, 'lands', tests: 2));
            large = _branchOf(await _ask(team, 'lands-2', tests: 4));
            clock = DateTime.utc(2026, 12, 24, 10, 11);
            small = await _ask(team, 'lands-3', tests: 1);
          });

          test(
            'when you move the one of one test, '
            'then it goes as it\'s moved, and you\'re told so.',
            () async {
              final number = numberIn(small);
              final moved = await _moves(team, number);
              await team.world.tries.idle;

              expect(
                moved,
                'try $number · moved · on its way to GitHub · takes 2 machines',
              );
              expect(
                await team.branches(),
                unorderedEquals([running, _branchOf(small)]),
              );
            },
          );

          test(
            'when you move the one of one test, the two on GitHub end, and one more is asked for, '
            'then the one of four goes before it.',
            () async {
              await _moves(team, numberIn(small));
              await team.world.tries.idle;
              final more = await _ask(team, 'lands-4', tests: 1);
              await _ends(team, running, run: '91');
              await _ends(team, _branchOf(small), run: '92');
              await team.aMinutePasses();

              expect(more, contains(' · waits for room, 1 try before it · '));
              expect(
                await team.branches(),
                unorderedEquals([large, _branchOf(more)]),
              );
            },
          );
        },
      );

      group(
        'Given a project for which GitHub runs 7 machines at once, a try of two tests on GitHub, which may take 3, '
        'and one of four, which may take 5, first in line since 10:00, so nothing goes by it at 10:11, another of four asked for then, and S80 in its reviewer\'s hands,',
        () {
          late TryTeam team;
          late DateTime clock;
          late int large;
          late int later;
          late String review;

          setUp(() async {
            clock = DateTime.utc(2026, 12, 24, 10);
            team = await _team(sessionBuilder, machines: 7, now: () => clock);
            await _ask(team, 'lands', tests: 2);
            large = numberIn(await _ask(team, 'lands-2', tests: 4));
            clock = DateTime.utc(2026, 12, 24, 10, 11);
            later = numberIn(await _ask(team, 'lands-3', tests: 4));
            review = await team.inReview('S80', {'test/1_test.dart': 'S80\n'});
          });

          test(
            'when you move the later one, and the first in line a minute after, '
            'then the later one is next, and the other has it before it.',
            () async {
              await _moves(team, later);
              clock = DateTime.utc(2026, 12, 24, 10, 12);
              final moved = await _moves(team, large);

              expect(
                moved,
                'try $large · moved · waits for room, 1 try before it · goes once 5 machines are free, 4 now · takes 5 machines',
              );
              expect(
                await team.world.tries.list(team.coordinator.token),
                contains(
                  'try $later · server-implementer · 5 machines · waits for room, next in line · goes once 5 machines are free, 4 now · since 10:11\n',
                ),
              );
            },
          );

          test(
            'when you move them both, and the reviewer asks for a try of one test, '
            'then the reviewer\'s goes at once, ahead of both.',
            () async {
              await _moves(team, later);
              await _moves(team, large);
              final reviewers = await _asReviewer(team, review);

              expect(reviewers, contains(' · on GitHub · '));
            },
          );
        },
      );

      group(
        'Given a push of a member\'s try on its way to GitHub,',
        () {
          late TryTeam team;
          late Future<String> asking;

          setUp(() async {
            team = await _team(sessionBuilder, machines: 7);
            team.holdPushes();
            asking = _ask(team, 'lands', tests: 1);
            await team.pushHeld();
          });

          test(
            'when you move it, '
            'then you\'re told it\'s on its way there already.',
            () async {
              final number = (await team.rows()).single.id!;
              final refused = await _refusalOf(_moves(team, number));
              team.letPushes();
              await asking;

              expect(refused, 'try $number is on its way to GitHub already');
            },
          );
        },
      );

      group(
        'Given a project for which GitHub runs 3 machines at once, S80 in its reviewer\'s hands, server-implementer building S81, '
        'and its try of two tests, which may take 3, on GitHub since 10:00, one of one test, which may take 2, waiting since 10:02, and the reviewer\'s from S80\'s review since 10:04,',
        () {
          late TryTeam team;
          late int running;
          late int waiting;
          late int reviewers;

          setUp(() async {
            var clock = DateTime.utc(2026, 12, 24, 10);
            team = await _team(sessionBuilder, machines: 3, now: () => clock);
            final review = await team.inReview('S80', {
              'test/1_test.dart': 'S80\n',
            });
            await team.world.units.add(
              team.coordinator.token,
              member: 'server-implementer',
              brief: briefOf('S81', 'The phone\'s half'),
            );
            await team.world.watchWith(team.implementer, 'unit S81 is yours');
            running = numberIn(await _ask(team, 'lands', tests: 2));
            clock = DateTime.utc(2026, 12, 24, 10, 2);
            waiting = numberIn(await _ask(team, 'lands-2', tests: 1));
            clock = DateTime.utc(2026, 12, 24, 10, 4);
            reviewers = numberIn(await _asReviewer(team, review));
          });

          test(
            'when you list your team\'s tries, '
            'then each is there in its order, with who asked, its unit, its machines, where it stands and why, and since when.',
            () async {
              final listed = await team.world.tries.list(
                team.coordinator.token,
              );

              expect(
                listed,
                'try $running · server-implementer · S81 · 3 machines · on GitHub · since 10:00\n'
                'try $reviewers · server-reviewer · S80 · 2 machines · waits for room, next in line · goes once 2 machines are free, none now · since 10:04\n'
                'try $waiting · server-implementer · S81 · 2 machines · waits for room, 1 try before it · goes once 2 machines are free, none now · since 10:02',
              );
            },
          );

          test(
            'when a member lists them, '
            'then it\'s refused with who can.',
            () async {
              expect(
                await _refusalOf(
                  team.world.tries.list(team.implementer.token),
                ),
                startsWith('only your coordinator lists its team\'s tries'),
              );
            },
          );

          test(
            'when another team\'s coordinator lists its own, '
            'then it\'s told none waits or runs.',
            () async {
              final other = await coordinatorIn(
                team.world.chats,
                cwd: team.world.repositoryOf(team.coordinator),
              );

              expect(
                await team.world.tries.list(other.token),
                'no try of your team waits or runs',
              );
            },
          );
        },
      );

      group(
        'Given a project for which GitHub runs 20 machines at once, four lands under way with four jobs each to end, '
        'and three tries of four tests each, which may take five machines, asked for since,',
        () {
          late TryTeam team;
          late List<String> tries;

          setUp(() async {
            team = await _team(
              sessionBuilder,
              machines: 20,
              passed: {
                'S80': {'s80.txt': 'S80\n'},
                'S81': {'s81.txt': 'S81\n'},
                'S82': {'s82.txt': 'S82\n'},
                'S83': {'s83.txt': 'S83\n'},
              },
            );
            for (final name in ['S80', 'S81', 'S82', 'S83']) {
              await team.lands.land(name);
              await _jobs(team, name, going: 4);
            }
            await team.lands.aMinutePasses();
            tries = [
              _branchOf(await _ask(team, 'lands', tests: 4)),
              _branchOf(await _ask(team, 'lands-2', tests: 4)),
              _branchOf(await _ask(team, 'lands-3', tests: 4)),
            ];
          });

          test(
            'when a minute passes, '
            'then two hold 10 of the 12 machines kept for tries, and the third waits.',
            () async {
              await team.aMinutePasses();

              expect(_pushed(team, tries), [true, true, false]);
            },
          );

          test(
            'when the four lands\' jobs end, '
            'then the third goes as they\'re read.',
            () async {
              for (final name in ['S80', 'S81', 'S82', 'S83']) {
                await _jobs(team, name, going: 0);
              }
              await team.lands.aMinutePasses();
              await team.world.tries.idle;

              expect(_pushed(team, tries), [true, true, true]);
            },
          );
        },
      );

      group(
        'Given a project for which GitHub runs 20 machines at once, and four lands under way, each read with one job to end,',
        () {
          late TryTeam team;

          setUp(() async {
            team = await _team(
              sessionBuilder,
              machines: 20,
              passed: {
                'S80': {'s80.txt': 'S80\n'},
                'S81': {'s81.txt': 'S81\n'},
                'S82': {'s82.txt': 'S82\n'},
                'S83': {'s83.txt': 'S83\n'},
              },
            );
            for (final name in ['S80', 'S81', 'S82', 'S83']) {
              await team.lands.land(name);
              await _jobs(team, name, going: 1);
            }
            await team.lands.aMinutePasses();
          });

          test(
            'when the server starts again, and three tries of four tests each are asked for before it reads a land, '
            'then the three go, in the 16 machines the lands leave.',
            () async {
              await team.world.restart();
              final tries = [
                _branchOf(await _ask(team, 'lands', tests: 4)),
                _branchOf(await _ask(team, 'lands-2', tests: 4)),
                _branchOf(await _ask(team, 'lands-3', tests: 4)),
              ];

              expect(_pushed(team, tries), [true, true, true]);
            },
          );
        },
      );

      group(
        'Given a project for which GitHub runs 20 machines at once, S80\'s first run of 16 jobs failed, S81\'s after it dealt 3, '
        'and S80 handed in again and landed, its new run listing its first job alone,',
        () {
          late TryTeam team;

          setUp(() async {
            team = await _team(
              sessionBuilder,
              machines: 20,
              passed: {
                'S80': {'s80.txt': 'S80\n'},
                'S81': {'s81.txt': 'S81\n'},
              },
            );
            await team.lands.land('S80');
            await _fails(team, 'S80', jobs: 16);
            await team.lands.land('S81');
            await _jobs(team, 'S81', going: 1);
            await team.lands.aMinutePasses();
            await team.world.watchWith(team.implementer, 'unit S80');
            await team.lands.pool.passedAgain('S80', {'s80.txt': 'Again\n'});
            await team.lands.land('S80');
            await team.lands.gh.checksOn(await team.lands.headOf('unit/S80'), {
              'project': 'running',
            }, run: '82');
            await team.lands.aMinutePasses();
          });

          test(
            'when three tries of four tests each are asked for, '
            'then the third waits, S80\'s run counted as its last one\'s 16.',
            () async {
              final tries = [
                _branchOf(await _ask(team, 'lands', tests: 4)),
                _branchOf(await _ask(team, 'lands-2', tests: 4)),
                _branchOf(await _ask(team, 'lands-3', tests: 4)),
              ];

              expect(_pushed(team, tries), [true, true, false]);
            },
          );

          test(
            'when that job ends, alone still, a minute passes and three tries of four tests each are asked for, '
            'then the third waits, S80\'s run still counted as its last one\'s 16.',
            () async {
              await team.gh.checksOn(
                await team.lands.headOf('unit/S80'),
                {'project': 'pass'},
                run: '82',
                ended: false,
              );
              await team.lands.aMinutePasses();
              final tries = [
                _branchOf(await _ask(team, 'lands', tests: 4)),
                _branchOf(await _ask(team, 'lands-2', tests: 4)),
                _branchOf(await _ask(team, 'lands-3', tests: 4)),
              ];

              expect(_pushed(team, tries), [true, true, false]);
            },
          );

          test(
            'when S80\'s run is dealt 3 jobs, one to end, a minute passes and three tries of four tests each are asked for, '
            'then the three go.',
            () async {
              await _jobs(team, 'S80', going: 1, run: '82');
              await team.lands.aMinutePasses();
              final tries = [
                _branchOf(await _ask(team, 'lands', tests: 4)),
                _branchOf(await _ask(team, 'lands-2', tests: 4)),
                _branchOf(await _ask(team, 'lands-3', tests: 4)),
              ];

              expect(_pushed(team, tries), [true, true, true]);
            },
          );
        },
      );

      group(
        'Given a project for which GitHub runs 20 machines at once, whose land of S80, of its server part, was dealt 3 jobs, its land of S81, of its app part, 16 after it, '
        'and S82, of its server part, landed since, its run listing its first job alone,',
        () {
          late TryTeam team;

          setUp(() async {
            team = await _team(
              sessionBuilder,
              machines: 20,
              parts: {'server': 'server/', 'app': 'app/'},
              passed: {
                'S80': {'server/s80.txt': 'S80\n'},
                'S81': {'app/s81.txt': 'S81\n'},
                'S82': {'server/s82.txt': 'S82\n'},
              },
            );
            await team.lands.land('S80');
            await _fails(team, 'S80', jobs: 3);
            await team.lands.land('S81');
            await _fails(team, 'S81', jobs: 16);
            await team.lands.land('S82');
            await team.gh.checksOn(await team.lands.headOf('unit/S82'), {
              'project': 'running',
            }, run: '82');
            await team.lands.aMinutePasses();
          });

          test(
            'when three tries of four tests each are asked for, '
            'then the three go, S82\'s run counted as the server part\'s last 3 (S733).',
            () async {
              final tries = [
                _branchOf(await _ask(team, 'lands', tests: 4)),
                _branchOf(await _ask(team, 'lands-2', tests: 4)),
                _branchOf(await _ask(team, 'lands-3', tests: 4)),
              ];

              expect(_pushed(team, tries), [true, true, true]);
            },
          );

          test(
            'when the server starts again, and three tries of four tests each are asked for before it reads a land, '
            'then the three go, S82\'s run counted so still (S733).',
            () async {
              await team.world.restart();
              final tries = [
                _branchOf(await _ask(team, 'lands', tests: 4)),
                _branchOf(await _ask(team, 'lands-2', tests: 4)),
                _branchOf(await _ask(team, 'lands-3', tests: 4)),
              ];

              expect(_pushed(team, tries), [true, true, true]);
            },
          );
        },
      );

      group(
        'Given a project for which GitHub runs 20 machines at once, S80\'s land under way with 16 jobs to end, and no try on GitHub,',
        () {
          late TryTeam team;

          setUpAll(() async {
            team = await _team(
              sessionBuilder,
              machines: 20,
              passed: {
                'S80': {'s80.txt': 'S80\n'},
              },
              many: 161,
            );
            await team.lands.land('S80');
            await _jobs(team, 'S80', going: 16);
            await team.lands.aMinutePasses();
          });

          group(
            'when a try of 161 files, which would take 14 machines, is asked for,',
            () {
              late String message;

              setUpAll(() async {
                final branch = _branchOf(
                  await team.world.tries.ask(
                    team.implementer.token,
                    await team.folder('lands'),
                    ['many'],
                  ),
                );
                message = await team.world.git(team.lands.remote, [
                  'log',
                  '-1',
                  '--format=%b',
                  branch,
                ]);
              });

              test('then it goes at once, on the 12 machines there are.', () {
                expect(message, 'machines 12\nmany');
              });
            },
          );
        },
      );

      group(
        'Given a project for which GitHub runs 12 machines at once, and a try of two tests on GitHub, which may take 3,',
        () {
          late TryTeam team;

          setUp(() async {
            team = await _team(sessionBuilder, machines: 12, many: 161);
            await _ask(team, 'lands', tests: 2);
          });

          test(
            'when a try of 161 files, which would take 12 machines, is asked for, '
            'then it goes at once, its commit having the workflow deal it over the 9 free (S742).',
            () async {
              final branch = _branchOf(
                await team.world.tries.ask(
                  team.implementer.token,
                  await team.folder('lands-2'),
                  ['many'],
                ),
              );

              expect(
                await team.world.git(team.lands.remote, [
                  'log',
                  '-1',
                  '--format=%b',
                  branch,
                ]),
                'machines 9\nmany',
              );
            },
          );
        },
      );
    },
    rollbackDatabase: RollbackDatabase.disabled,
  );
}

/// A team whose tries run by `try.yml`, GitHub running [machines] at once
/// for it, four lands of its at once, main holding that workflow, five
/// tests, 1 to 5, and [many] more in a folder of their own, [passed]
/// passed, its [parts], each its name and its folder, and its clock [now].
Future<TryTeam> _team(
  TestSessionBuilder sessionBuilder, {
  required int machines,
  Map<String, Map<String, String>> passed = const {},
  Map<String, String> parts = const {},
  int many = 0,
  DateTime Function()? now,
}) => TryTeam.start(
  sessionBuilder,
  tries: [
    'prs_at_once: 4',
    'tries: { workflow: try.yml, machines: $machines }',
    if (parts.isNotEmpty) 'parts:',
    for (final MapEntry(key: name, value: folder) in parts.entries)
      '  $name: { paths: [$folder], check: \'true\' }',
  ].join('\n    '),
  committed: {
    '.github/workflows/try.yml': 'name: Try\n',
    for (var at = 1; at <= 5; at++) 'test/${at}_test.dart': '$at\n',
    for (var at = 1; at <= many; at++) 'many/${at}_test.dart': '$at\n',
  },
  passed: passed,
  now: now,
);

/// server-implementer's try of the first [tests] tests, which may take a
/// machine each and one more, from [folder], one of its own at main; returns
/// its line.
Future<String> _ask(TryTeam team, String folder, {required int tests}) async =>
    team.world.tries.ask(
      team.implementer.token,
      await team.folder(folder),
      [for (var at = 1; at <= tests; at++) 'test/${at}_test.dart'],
    );

/// server-implementer's try of the first test from [folder], as [_ask] made
/// it, asked for again; returns its line.
Future<String> _again(TryTeam team, String folder) => team.world.tries.ask(
  team.implementer.token,
  _folderOf(team, folder),
  ['test/1_test.dart'],
);

/// Where [folder], one of [_ask]'s, is.
String _folderOf(TryTeam team, String folder) =>
    '${Directory(team.world.repositoryOf(team.coordinator)).parent.path}/$folder';

/// The coordinator's move of try [number] to the front; returns its line.
Future<String> _moves(TryTeam team, int number) =>
    team.world.tries.first(team.coordinator.token, '$number');

/// The words [call] is refused with; null for one that isn't.
Future<String?> _refusalOf(Future<String> call) async {
  try {
    await call;
    return null;
  } on AgentException catch (error) {
    return error.message;
  }
}

/// server-reviewer's try of the first test in [worktree], its review's;
/// returns its line.
Future<String> _asReviewer(TryTeam team, String worktree) =>
    team.world.tries.ask(team.reviewer.token, worktree, ['test/1_test.dart']);

/// The branch of the try whose call printed [line].
String _branchOf(String line) =>
    RegExp(r'branch%3A(\S+)').firstMatch(line)![1]!.replaceAll('%2F', '/');

/// Whether GitHub took each of [branches].
List<bool> _pushed(TryTeam team, List<String> branches) => [
  for (final branch in branches) team.pushesOf(branch).isNotEmpty,
];

/// Has [branch]'s run, [run], end with its tests passed.
Future<void> _ends(TryTeam team, String branch, {required String run}) async {
  await team.runs(branch, run: run, jobs: {'deal': 'pass'});
  await team.ends(run, report: {'result.json': passedWith(tests: 1)});
}

/// Unit [name]'s pull request's CI, its first job over and [going] of its
/// others under way, one at least dealt.
Future<void> _jobs(
  TryTeam team,
  String name, {
  required int going,
  String run = '7',
}) async => team.gh.checksOn(await team.lands.headOf('unit/$name'), {
  'project': 'pass',
  'gate': 'pass',
  for (var at = 1; at <= going; at++) 'server $at': 'running',
}, run: run);

/// Has unit [name]'s pull request's CI fail in the last of its [jobs], and
/// its land end.
Future<void> _fails(TryTeam team, String name, {required int jobs}) async {
  await team.gh.checksOn(await team.lands.headOf('unit/$name'), {
    'project': 'pass',
    for (var at = 1; at < jobs; at++)
      'server $at': at < jobs - 1 ? 'pass' : 'fail',
  }, run: '80');
  await team.gh.failedLogOf('80', 'server\tIts tests\tfailed');
  await team.lands.aMinutePasses();
}
