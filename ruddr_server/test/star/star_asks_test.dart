import 'dart:async';
import 'dart:io';

import 'package:ruddr_server/src/generated/protocol.dart';
import 'package:ruddr_server/src/star/star_asks.dart';
import 'package:test/test.dart';

import '../integration/test_tools/serverpod_test_tools.dart';
import '../support/scratch_files.dart' show newScratch;
import 'support/star_world.dart';

/// When Ruddr may ask you for a star on GitHub, the star itself, and its
/// end (S642; stars.md, *The app asks once*; stars/p1 A): from your second
/// day, after ten messages or answers, once GitHub said your login hasn't
/// starred it, and never again once you closed it or starred. Whether you've
/// starred it, which Star Ruddr behind the R goes by, is read as the server
/// starts and once a day until you have (L564). GitHub and gh are stand-ins,
/// and the clock is the test's.
void main() {
  withServerpod('The ask for a star', (sessionBuilder, _) {
    /// 23 December at 22:30, this machine's time, and the two days' times
    /// after it.
    DateTime on23rd(int hour, [int minute = 0]) =>
        DateTime(2026, 12, 23, hour, minute);
    DateTime on24th(int hour, [int minute = 0]) =>
        DateTime(2026, 12, 24, hour, minute);

    group(
      'Given Ruddr first started on 23 December at 22:30, that evening, gh logged in as ana-dev, who hasn\'t starred Ruddr,',
      () {
        late StarWorld world;

        setUp(() async {
          world = await StarWorld.make(
            sessionBuilder,
            firstStart: on23rd(22, 30),
            now: on23rd(22, 40),
            login: 'ana-dev',
          );
          await world.serverStarts();
        });

        test(
          'when ten messages of yours go before midnight, '
          'then it doesn\'t ask, and GitHub isn\'t read again since the server started (stars/p1 A).',
          () async {
            await world.youSend(10);

            expect(world.appReads, ('ana-dev', asks: false, starred: false));
            expect(world.starRequests, [('GET', 'Bearer gho_ana-dev')]);
          },
        );

        test(
          'when ten messages of yours go before midnight, and midnight comes, '
          'then it asks as ana-dev (stars/p1 A).',
          () async {
            await world.youSend(10);
            await world.timeComes(on24th(0));

            expect(world.appReads, ('ana-dev', asks: true, starred: false));
          },
        );

        test(
          'when ten messages of yours go, ana-dev stars it on GitHub before midnight, and midnight comes, '
          'then it never asked, and reads starred.',
          () async {
            await world.youSend(10);
            world.github.stars.add(ruddr);
            await world.timeComes(on24th(0));

            expect([
              for (final ask in world.seen) ask.asks,
            ], everyElement(false));
            expect(world.appReads, ('ana-dev', asks: false, starred: true));
          },
        );

        test(
          'when ana-dev stars it on GitHub, and it\'s 22:39 the next day, '
          'then GitHub isn\'t read again yet.',
          () async {
            world.github.stars.add(ruddr);
            await world.timeComes(on24th(22, 39));

            expect(world.appReads, ('ana-dev', asks: false, starred: false));
            expect(world.starRequests, hasLength(1));
          },
        );

        test(
          'when ana-dev stars it on GitHub, and it\'s 22:40 the next day, '
          'then it reads starred.',
          () async {
            world.github.stars.add(ruddr);
            await world.timeComes(on24th(22, 40));

            expect(world.appReads, ('ana-dev', asks: false, starred: true));
          },
        );
      },
    );

    group(
      'Given Ruddr first started on 23 December, now the 24th, gh logged in as ana-dev, who hasn\'t starred Ruddr,',
      () {
        late StarWorld world;

        setUp(() async {
          world = await StarWorld.make(
            sessionBuilder,
            firstStart: on23rd(22, 30),
            now: on24th(9),
            login: 'ana-dev',
          );
          await world.serverStarts();
        });

        test(
          'when nine messages of yours go, '
          'then it doesn\'t ask, and GitHub isn\'t read again since the server started (stars/p1 A).',
          () async {
            await world.youSend(9);

            expect(world.appReads, ('ana-dev', asks: false, starred: false));
            expect(world.starRequests, [('GET', 'Bearer gho_ana-dev')]);
          },
        );

        test(
          'when ten messages of yours go, '
          'then it asks as ana-dev, GitHub read once more since the server started (stars/p1 A).',
          () async {
            await world.youSend(10);

            expect(world.appReads, ('ana-dev', asks: true, starred: false));
            expect(world.starRequests, [
              ('GET', 'Bearer gho_ana-dev'),
              ('GET', 'Bearer gho_ana-dev'),
            ]);
          },
        );

        test(
          'when nine messages of yours go, the server starts again, and one more goes, '
          'then it asks as ana-dev.',
          () async {
            await world.youSend(9);
            await world.serverStarts();
            await world.youSend(1);

            expect(world.appReads, ('ana-dev', asks: true, starred: false));
          },
        );
      },
    );

    group(
      'Given it asks as ana-dev, on your second day after ten messages of yours,',
      () {
        late StarWorld world;

        setUp(() async {
          world = await StarWorld.make(
            sessionBuilder,
            firstStart: on23rd(22, 30),
            now: on24th(9),
            login: 'ana-dev',
          );
          await world.serverStarts();
          await world.youSend(10);
        });

        test(
          'when the server starts again, '
          'then it asks as before.',
          () async {
            await world.serverStarts();

            expect(world.appReads, ('ana-dev', asks: true, starred: false));
          },
        );

        test(
          'when ana-dev stars it on GitHub, and a day goes by, '
          'then it asks no more, and reads starred.',
          () async {
            world.github.stars.add(ruddr);
            await world.timeComes(on24th(9).add(StarAsks.readEvery));

            expect(world.appReads, ('ana-dev', asks: false, starred: true));
          },
        );

        test(
          'when you close it, ana-dev stars it on GitHub, and a day goes by, '
          'then it reads starred.',
          () async {
            await world.star.close();
            world.github.stars.add(ruddr);
            await world.timeComes(on24th(9).add(StarAsks.readEvery));

            expect(world.appReads, ('ana-dev', asks: false, starred: true));
          },
        );

        test(
          'when you close it, ana-dev stars it on GitHub, and the server starts again, '
          'then it reads starred.',
          () async {
            await world.star.close();
            world.github.stars.add(ruddr);
            await world.serverStarts();

            expect(world.appReads, ('ana-dev', asks: false, starred: true));
          },
        );

        test(
          'when you close it, '
          'then it asks no more, and you haven\'t starred Ruddr.',
          () async {
            await world.star.close();

            expect(world.appReads, ('ana-dev', asks: false, starred: false));
          },
        );

        test(
          'when you close it, the server starts again, and ten more messages of yours go, '
          'then it doesn\'t ask (stars/p1 A).',
          () async {
            await world.star.close();
            await world.serverStarts();
            await world.youSend(10);

            expect(world.appReads, ('ana-dev', asks: false, starred: false));
          },
        );

        group('when you star it,', () {
          late StarOutcome outcome;
          late int asked;

          setUp(() async {
            asked = world.starRequests.length;
            outcome = await world.star.give();
          });

          test('then it answers starred.', () {
            expect(outcome, StarOutcome.starred);
          });

          test('then GitHub has ana-dev\'s star for ruddr-sh/ruddr.', () {
            expect(world.github.stars, {ruddr});
          });

          test('then GitHub was asked it in one write, as ana-dev.', () {
            expect(world.starRequests.skip(asked), [
              ('PUT', 'Bearer gho_ana-dev'),
            ]);
          });

          test('then it asks no more, and reads starred.', () {
            expect(world.appReads, ('ana-dev', asks: false, starred: true));
          });
        });

        test(
          'when you star it, and the server starts again, '
          'then it reads starred, and GitHub isn\'t read again.',
          () async {
            await world.star.give();
            await world.serverStarts();

            expect(world.appReads, ('ana-dev', asks: false, starred: true));
            expect(world.starRequests.last, ('PUT', 'Bearer gho_ana-dev'));
          },
        );

        test(
          'when you star it and GitHub refuses with 403, '
          'then it answers refused, and you haven\'t starred Ruddr.',
          () async {
            world.github.answerNext(
              HttpStatus.forbidden,
              path: starPath,
              body: {
                'message': 'Resource not accessible by personal access token',
              },
            );
            final outcome = await world.star.give();

            expect(outcome, StarOutcome.refused);
            expect(world.appReads, ('ana-dev', asks: true, starred: false));
          },
        );

        test(
          'when you star it and GitHub can\'t be reached, '
          'then it fails as unavailable, and the ask stands.',
          () async {
            world.github.loseNextAnswer(starPath, taken: false);
            final failure = await world.star.give().then<Object?>(
              (outcome) => outcome,
              onError: (Object error) => error,
            );

            expect(
              failure,
              isA<AgentException>().having(
                (error) => error.kind,
                'kind',
                AgentErrorKind.unavailable,
              ),
            );
            expect(world.appReads, ('ana-dev', asks: true, starred: false));
          },
        );

        test(
          'when gh logs in as ben-dev instead, and you star it, '
          'then the star goes as ben-dev, whom the app reads.',
          () async {
            await world.logsIn('ben-dev');
            await world.star.give();

            expect(world.starRequests.last, ('PUT', 'Bearer gho_ben-dev'));
            expect(world.appReads, ('ben-dev', asks: false, starred: true));
          },
        );
      },
    );

    group(
      'Given Ruddr first starts on 23 December at 22:30, and ana-dev, gh\'s login, starred it on GitHub already,',
      () {
        late StarWorld world;

        setUp(() async {
          world = await StarWorld.make(
            sessionBuilder,
            firstStart: on23rd(22, 30),
            now: on23rd(22, 30),
            login: 'ana-dev',
          );
          world.github.stars.add(ruddr);
        });

        test(
          'when the server starts, '
          'then it reads starred on that first day.',
          () async {
            await world.serverStarts();

            expect(world.appReads, ('ana-dev', asks: false, starred: true));
          },
        );

        test(
          'when the server starts, and a day goes by, '
          'then GitHub isn\'t read again.',
          () async {
            await world.serverStarts();
            await world.timeComes(on23rd(22, 30).add(StarAsks.readEvery));

            expect(world.starRequests, hasLength(1));
          },
        );

        test(
          'when the server starts as GitHub refuses the read, and an hour goes by, '
          'then it reads starred.',
          () async {
            world.github.answerNext(
              HttpStatus.unauthorized,
              path: starPath,
              body: {'message': 'Bad credentials'},
            );
            await world.serverStarts();
            final refused = world.appReads;
            await world.timeComes(on23rd(23, 30));

            expect(refused, ('ana-dev', asks: false, starred: false));
            expect(world.appReads, ('ana-dev', asks: false, starred: true));
          },
        );
      },
    );

    group(
      'Given Ruddr first started on 23 December at 22:30, gh with no login, and ana-dev, who starred it on GitHub already,',
      () {
        late StarWorld world;

        setUp(() async {
          world = await StarWorld.make(
            sessionBuilder,
            firstStart: on23rd(22, 30),
            now: on23rd(22, 30),
            login: null,
          );
          world.github.stars.add(ruddr);
          await world.serverStarts();
        });

        test(
          'when a day goes by, '
          'then GitHub isn\'t read.',
          () async {
            await world.timeComes(on23rd(22, 30).add(StarAsks.readEvery));

            expect(world.github.requests, isEmpty);
          },
        );

        test(
          'when gh logs in as ana-dev, and an hour goes by, '
          'then it reads starred.',
          () async {
            await world.logsIn('ana-dev');
            await world.timeComes(on23rd(23, 30));

            expect(world.appReads, ('ana-dev', asks: false, starred: true));
          },
        );

        test(
          'when you close the ask, gh logs in as ana-dev, and you send a message, '
          'then it reads starred.',
          () async {
            await world.star.close();
            await world.logsIn('ana-dev');
            await world.youSend(1);

            expect(world.appReads, ('ana-dev', asks: false, starred: true));
          },
        );
      },
    );

    group(
      'Given Ruddr first started on 23 December, now the 24th, and ana-dev starred it on GitHub already,',
      () {
        late StarWorld world;

        setUp(() async {
          world = await StarWorld.make(
            sessionBuilder,
            firstStart: on23rd(22, 30),
            now: on24th(9),
            login: 'ana-dev',
          );
          world.github.stars.add(ruddr);
          await world.serverStarts();
        });

        test(
          'when ten messages of yours go, '
          'then it never asks, and reads starred (stars/p1 A).',
          () async {
            await world.youSend(10);

            expect([
              for (final ask in world.seen) ask.asks,
            ], everyElement(false));
            expect(world.appReads, ('ana-dev', asks: false, starred: true));
          },
        );
      },
    );

    group(
      'Given Ruddr first started on 23 December, now the 24th, and gh with no login,',
      () {
        late StarWorld world;

        setUp(() async {
          world = await StarWorld.make(
            sessionBuilder,
            firstStart: on23rd(22, 30),
            now: on24th(9),
            login: null,
          );
          await world.serverStarts();
        });

        test(
          'when ten messages of yours go, '
          'then it asks with no login, and GitHub isn\'t read (stars/p1 A).',
          () async {
            await world.youSend(10);

            expect(world.appReads, (null, asks: true, starred: false));
            expect(world.github.requests, isEmpty);
          },
        );

        test(
          'when you star it, '
          'then it answers no login, and GitHub is asked nothing.',
          () async {
            final outcome = await world.star.give();

            expect(outcome, StarOutcome.noLogin);
            expect(world.github.requests, isEmpty);
          },
        );

        test(
          'when it asks after ten messages of yours, gh logs in as ana-dev, who starred Ruddr, and you send another, '
          'then it asks no more, and reads starred.',
          () async {
            await world.youSend(10);
            await world.logsIn('ana-dev');
            world.github.stars.add(ruddr);
            await world.youSend(1);

            expect(world.appReads, ('ana-dev', asks: false, starred: true));
          },
        );
      },
    );

    group(
      'Given ten messages of yours went on your second day, at 9:00, as GitHub couldn\'t be reached, ana-dev not having starred Ruddr,',
      () {
        late StarWorld world;
        late int read;

        setUp(() async {
          world = await StarWorld.make(
            sessionBuilder,
            firstStart: on23rd(22, 30),
            now: on24th(9),
            login: 'ana-dev',
          );
          await world.serverStarts();
          world.github.loseNextAnswer(starPath, taken: false);
          await world.youSend(10);
          read = world.starRequests.length;
        });

        test(
          'when another message goes at 9:59, GitHub back, '
          'then it doesn\'t ask, and GitHub isn\'t read again yet.',
          () async {
            await world.timeComes(on24th(9, 59));
            await world.youSend(1);

            expect(world.appReads, ('ana-dev', asks: false, starred: false));
            expect(world.starRequests, hasLength(read));
          },
        );

        test(
          'when it\'s 10:00, GitHub back, '
          'then it asks as ana-dev, GitHub read once more.',
          () async {
            await world.timeComes(on24th(10));

            expect(world.appReads, ('ana-dev', asks: true, starred: false));
            expect(world.starRequests, hasLength(read + 1));
          },
        );
      },
    );

    test(
      'Given a server starting its ask for a star, what it kept not read yet, '
      'when the server stops, '
      'then it follows nothing of yours (S930).',
      () async {
        final yours = StreamController<int>.broadcast();
        addTearDown(yours.close);
        final star = StarAsks(
          github: null,
          path: '${await newScratch('star-stops')}/${StarAsks.fileName}',
          withSession: <T>(action) => action(sessionBuilder.build()),
        );
        final starting = star.start(yours: [yours.stream]);
        await star.stop();
        await starting;

        expect(yours.hasListener, isFalse);
      },
    );
  }, rollbackDatabase: RollbackDatabase.disabled);
}
