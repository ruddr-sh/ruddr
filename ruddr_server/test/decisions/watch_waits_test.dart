import 'package:ruddr_server/src/generated/protocol.dart';
import 'package:ruddr_server/src/timing/call_timing.dart';
import 'package:test/test.dart';

import '../hc/support/waits.dart';
import '../integration/test_tools/serverpod_test_tools.dart';
import '../team/support/team_support.dart';
import 'support/decision_world.dart';

/// An agent's `ruddr decision watch` waits for your note inside its call
/// (S155): waiting, it works no more, so the server's spare-time work, as
/// the warming after a start, goes on while it waits.
void main() {
  withServerpod('A watch that waits', (sessionBuilder, _) {
    group(
      'Given a coordinator whose shell/p1 waits on you, its watch holding 20 s for your note,',
      () {
        late DecisionWorld world;
        late Teammate coordinator;

        setUpAll(() async {
          world = await DecisionWorld.start(
            sessionBuilder,
            hold: const Duration(seconds: 20),
          );
          coordinator = await world.coordinatorOf('app');
          await world.decisions.open(
            coordinator.token,
            topic: 'shell',
            kind: DecisionKind.one,
            waits: true,
            markdown:
                '# Where?\nContext.\n'
                '## A. Docked {rec}\nAt the side.\n'
                '## B. Separate\nIn a window.',
          );
        });

        group(
          'when its watch calls and waits, and your note "Please clarify." comes after,',
          () {
            late bool idle;
            late bool givenWhileIdle;
            late String given;

            setUpAll(() async {
              final watch = CallTiming()..begin();
              var returned = false;
              final watching = watch
                  .run(() => world.decisions.nextNotes(coordinator.token))
                  .whenComplete(() {
                    returned = true;
                    watch.end();
                  });
              idle = await CallTiming.idle
                  .then((_) => true)
                  .timeout(hangAfter, onTimeout: () => false);
              givenWhileIdle = returned;
              final id = (await world.rowsOf(coordinator)).single.id!;
              await world.decisions.note(
                id,
                version: 1,
                pin: 'q',
                text: 'Please clarify.',
              );
              given = await watching;
            });

            test(
              'then the server hears no call works, while the watch still waits.',
              () {
                expect((idle, givenWhileIdle), (true, false));
              },
            );

            test('then the watch gives your note.', () {
              expect(
                given,
                'shell/p1 note n1 on the question · “Please clarify.”',
              );
            });
          },
        );
      },
    );
  }, rollbackDatabase: RollbackDatabase.disabled);
}
