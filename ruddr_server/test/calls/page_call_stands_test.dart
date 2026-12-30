import 'package:ruddr_server/src/generated/protocol.dart';
import 'package:test/test.dart';

import '../decisions/support/decision_world.dart';
import '../integration/test_tools/serverpod_test_tools.dart';
import '../team/support/team_support.dart';
import 'support/call_world.dart';

/// The questions of one page that go out as one call (S52's rule review)
/// keep its notification until none of them waits for you (S874), whichever
/// you answer first, by its gone as by what a phone asks as it connects.
void main() {
  withServerpod('A page\'s call that stands', (sessionBuilder, _) {
    /// A coordinator at work whose page on "design" is open, with the phone
    /// pushed to as the devices 3 and 5.
    Future<(CallWorld, Teammate)> openPage() async {
      final world = await CallWorld.start(sessionBuilder);
      world.reaches = [3, 5];
      final repository = await gitRepository(name: 'app');
      final caller = await world.decisions.coordinatorInRepository(repository);
      await world.statusOf(caller.agent, 'working');
      await writeIn(repository, 'design/index.html', '<p>Drawn</p>');
      await world.decisions.pages.open(
        caller.token,
        file: '$repository/design/index.html',
        topic: 'design',
      );
      return (world, caller);
    }

    /// Opens [question] on [caller]'s page, waited for; its row's id.
    Future<int> ask(CallWorld world, Teammate caller, String question) async {
      await world.decisions.decisions.open(
        caller.token,
        topic: 'design',
        kind: DecisionKind.one,
        waits: true,
        markdown: '# $question\n## A. Yes\n## B. No',
        pageOn: '#rules',
      );
      return (await world.decisions.rowsOf(caller)).last.id!;
    }

    /// Answers A on the question [id], as its [version] asks it.
    Future<void> answer(CallWorld world, int id, {int version = 1}) async {
      await world.decisions.decisions.answer(
        id,
        version: version,
        options: ['A'],
      );
      await world.made();
    }

    group(
      'Given a page\'s questions design/p1, design/p2 and design/p3, which went out as one call, pushed to your phone,',
      () {
        late CallWorld world;
        late Teammate caller;
        late int p1;
        late int p2;
        late int p3;
        late int call;

        setUp(() async {
          (world, caller) = await openPage();
          p1 = await ask(world, caller, 'Where does Try it open?');
          p2 = await ask(world, caller, 'Does a reply call?');
          p3 = await ask(world, caller, 'Is a note a thread?');
          await world.endTurnOf(caller.agent);
          await world.made();
          call = world.pushedCalls.single;
        });

        /// How many gones went by the time each of [questions] was answered,
        /// in turn.
        Future<List<int>> gonesAsYouAnswer(List<int> questions) async {
          final gones = <int>[];
          for (final question in questions) {
            await answer(world, question);
            gones.add(world.gones.length);
          }
          return gones;
        }

        test(
          'when you answer p1, p2, then p3, '
          'then it goes with p3.',
          () async {
            final gones = await gonesAsYouAnswer([p1, p2, p3]);

            expect(gones, [0, 0, 1]);
          },
        );

        test(
          'when you answer p1, p3, then p2, '
          'then it goes with p2.',
          () async {
            final gones = await gonesAsYouAnswer([p1, p3, p2]);

            expect(gones, [0, 0, 1]);
          },
        );

        test(
          'when you answer p2, p1, then p3, '
          'then it goes with p3.',
          () async {
            final gones = await gonesAsYouAnswer([p2, p1, p3]);

            expect(gones, [0, 0, 1]);
          },
        );

        test(
          'when you answer p2, p3, then p1, '
          'then it goes with p1.',
          () async {
            final gones = await gonesAsYouAnswer([p2, p3, p1]);

            expect(gones, [0, 0, 1]);
          },
        );

        test(
          'when you answer p3, p1, then p2, '
          'then it goes with p2.',
          () async {
            final gones = await gonesAsYouAnswer([p3, p1, p2]);

            expect(gones, [0, 0, 1]);
          },
        );

        test(
          'when you answer p3, p2, then p1, '
          'then it goes with p1.',
          () async {
            final gones = await gonesAsYouAnswer([p3, p2, p1]);

            expect(gones, [0, 0, 1]);
          },
        );

        test(
          'when you answer all three, '
          'then its gone names the call it was pushed as, to the devices 3 and 5.',
          () async {
            await gonesAsYouAnswer([p1, p2, p3]);

            expect(
              [
                for (final gone in world.gones) [gone.call, gone.to],
              ],
              [
                [
                  call,
                  [3, 5],
                ],
              ],
            );
          },
        );

        test(
          'when you answer p1, '
          'then nothing more is pushed.',
          () async {
            await answer(world, p1);

            expect(world.pushedCalls, [call]);
          },
        );

        test(
          'when its agent withdraws p1, and you answer p2, then p3, '
          'then it goes with p3.',
          () async {
            await world.decisions.decisions.withdraw(
              caller.token,
              'design/p1',
              'The page settles it.',
            );
            final gones = await gonesAsYouAnswer([p2, p3]);

            expect(gones, [0, 1]);
          },
        );

        test(
          'when you answer p1 and p3, and its agent withdraws p2, '
          'then it goes as p2 is withdrawn.',
          () async {
            final before = await gonesAsYouAnswer([p1, p3]);
            await world.decisions.decisions.withdraw(
              caller.token,
              'design/p2',
              'The page settles it.',
            );
            await world.made();

            expect([...before, world.gones.length], [0, 0, 1]);
          },
        );

        test(
          'when its agent rewrites an option of p2, and you answer p1, p3, then p2, '
          'then it goes with p2.',
          () async {
            await world.decisions.decisions.patch(
              caller.token,
              'design/p2',
              'A',
              '## A. Yes, once',
            );
            final before = await gonesAsYouAnswer([p1, p3]);
            await answer(world, p2, version: 2);

            expect([...before, world.gones.length], [0, 0, 1]);
          },
        );

        test(
          'when its agent opens design/p4, which calls by itself, and you answer p1, p2, then p3, '
          'then it goes with p3, and p4\'s call stands.',
          () async {
            await world.statusOf(caller.agent, 'working');
            await ask(world, caller, 'Where does the window go?');
            await world.endTurnOf(caller.agent);
            await world.made();
            final fourth = world.pushedCalls.last;
            await gonesAsYouAnswer([p1, p2, p3]);

            expect(
              (
                pushed: world.pushedCalls.length,
                gone: world.gones.map((gone) => gone.call).join(', '),
                fourthIsItsOwn: fourth != call,
              ),
              (pushed: 2, gone: '$call', fourthIsItsOwn: true),
            );
          },
        );

        test(
          'when you answer p1, the server starts again, and you answer p2, then p3, '
          'then it goes with p3.',
          () async {
            final before = await gonesAsYouAnswer([p1]);
            await world.restart();
            await world.made();
            final restarted = world.gones.length;
            final after = await gonesAsYouAnswer([p2, p3]);

            expect([...before, restarted, ...after], [0, 0, 0, 1]);
          },
        );

        test(
          'when you answer p1, and a phone asks if the call is over, '
          'then it isn\'t.',
          () async {
            await answer(world, p1);

            final over = await phoneAsks(world, [call]);

            expect(over, isEmpty);
          },
        );

        test(
          'when you answer p2, p3, then p1, and a phone that was away asks if the call is over, '
          'then it is.',
          () async {
            await gonesAsYouAnswer([p2, p3, p1]);

            final over = await phoneAsks(world, [call]);

            expect(over, [call]);
          },
        );
      },
    );

    group(
      'Given a page\'s questions design/p1 and design/p2, due together as the cloud is out of reach,',
      () {
        late CallWorld world;
        late int p1;
        late int p2;

        setUp(() async {
          final Teammate caller;
          (world, caller) = await openPage();
          world.away = true;
          p1 = await ask(world, caller, 'Where does Try it open?');
          p2 = await ask(world, caller, 'Does a reply call?');
          await world.endTurnOf(caller.agent);
          await world.made();
        });

        test(
          'when you answer p1, and the cloud is back, '
          'then one push goes out, naming p2 in its words.',
          () async {
            await answer(world, p1);
            world
              ..away = false
              ..advance(const Duration(seconds: 15));
            await world.made();

            expect(
              [
                for (final (at, push) in world.pushes.indexed)
                  (push.decisionId, world.pushedWords[at]?.title),
              ],
              [(p2, 'Does a reply call?')],
            );
          },
        );

        test(
          'when you answer both, and the cloud is back, '
          'then nothing is pushed.',
          () async {
            await answer(world, p1);
            await answer(world, p2);
            world
              ..away = false
              ..advance(const Duration(seconds: 15));
            await world.made();

            expect(world.pushes, isEmpty);
          },
        );
      },
    );

    group(
      'Given the desktop behind another app, and a page\'s questions design/p1 and design/p2 open on it,',
      () {
        late CallWorld world;
        late Teammate caller;
        late Watching desktop;
        late int p1;
        late int p2;

        setUp(() async {
          (world, caller) = await openPage();
          desktop = watchAs(world, desktopAt(front: false));
          p1 = await ask(world, caller, 'Where does Try it open?');
          p2 = await ask(world, caller, 'Does a reply call?');
        });

        test(
          'when their agent\'s turn ends, '
          'then the desktop gets one call, of p1, which stands for p2 too.',
          () async {
            await world.endTurnOf(caller.agent);
            await world.made();

            expect(
              [
                for (final call in desktop.calls)
                  [
                    call.decisionId,
                    for (final also in call.also ?? const <CallNamed>[])
                      also.decisionId,
                  ],
              ],
              [
                [p1, p2],
              ],
            );
          },
        );
      },
    );
  }, rollbackDatabase: RollbackDatabase.disabled);
}
