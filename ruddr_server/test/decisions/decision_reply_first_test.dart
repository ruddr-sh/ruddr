import 'package:ruddr_server/src/generated/protocol.dart';
import 'package:ruddr_server/src/services.dart';
import 'package:test/test.dart';

import '../hc/support/waits.dart';
import '../integration/test_tools/serverpod_test_tools.dart';
import '../team/support/team_support.dart';
import 'support/decision_world.dart';
import '../support/sessions.dart';

/// Your answers reply once they're stored (S155): what can't refuse them,
/// telling the watchers their rows answered, comes after the reply, in the
/// order you answered; what refuses one still refuses before its reply.
void main() {
  withServerpod('Your answers reply first', (sessionBuilder, endpoints) {
    /// A decision of [topic] asking where the live app's window goes,
    /// waiting on you, opened by [caller] in [world].
    Future<void> openIn(DecisionWorld world, Teammate caller, String topic) =>
        world.decisions.open(
          caller.token,
          topic: topic,
          kind: DecisionKind.one,
          waits: true,
          markdown:
              "# Where does the live app's window go?\n"
              "It's a frameless WebView2 with its own title bar.\n"
              '## A. Docked {rec}\nIn the side panel.\n'
              '## B. Its own window\nSnapped beside the app.',
        );

    group(
      'Given shell/p1 and dock/p1, each asking where the live app\'s window goes, waiting on you, their rows\' changes heard,',
      () {
        late DecisionWorld world;
        late Map<String, int> ids;
        late List<String> heard;

        setUpAll(() async {
          world = await DecisionWorld.start(sessionBuilder);
          RuddrServices.decisions = world.decisions;
          addTearDown(() => RuddrServices.decisions = null);
          final coordinator = await world.coordinatorOf('app');
          await openIn(world, coordinator, 'shell');
          await openIn(world, coordinator, 'dock');
          ids = {
            for (final row in await world.rowsOf(coordinator))
              row.topic: row.id!,
          };
          heard = [];
          final changes = world.decisions.rowChanges.listen((row) {
            if (row.answered case final answered? when answered.isNotEmpty) {
              heard.add('${row.topic} told answered ${answered.single.id}');
            }
          });
          addTearDown(changes.cancel);
        });

        group('when you answer shell/p1 A, and dock/p1 B after it,', () {
          setUpAll(() async {
            await endpoints.decisions.answer(
              asOwner(sessionBuilder),
              ids['shell']!,
              1,
              ['A'],
              null,
            );
            heard.add('shell replied');
            await endpoints.decisions.answer(
              asOwner(sessionBuilder),
              ids['dock']!,
              1,
              ['B'],
              null,
            );
            heard.add('dock replied');
            await until(
              () => heard.length == 4,
              what: 'both rows told answered',
            );
          });

          test(
            'then each answer\'s reply comes before its row is told answered.',
            () {
              expect(
                (
                  heard.indexOf('shell replied') <
                      heard.indexOf('shell told answered A'),
                  heard.indexOf('dock replied') <
                      heard.indexOf('dock told answered B'),
                ),
                (true, true),
              );
            },
          );

          test(
            'then the rows are told answered in the order you answered.',
            () {
              expect(
                [
                  for (final each in heard)
                    if (each.contains('told')) each,
                ],
                ['shell told answered A', 'dock told answered B'],
              );
            },
          );
        });
      },
    );

    group(
      'Given shell/p1, asking where the live app\'s window goes, answered A by you, its rows\' changes heard since,',
      () {
        late DecisionWorld world;
        late int id;
        late List<Decision> heard;

        setUpAll(() async {
          world = await DecisionWorld.start(sessionBuilder);
          RuddrServices.decisions = world.decisions;
          addTearDown(() => RuddrServices.decisions = null);
          final coordinator = await world.coordinatorOf('app');
          await openIn(world, coordinator, 'shell');
          id = (await world.rowsOf(coordinator)).single.id!;
          await endpoints.decisions.answer(asOwner(sessionBuilder), id, 1, [
            'A',
          ], null);
          await until(
            () =>
                world.decisions
                    .decisionIn(world.projectOf(coordinator), 'shell/p1')
                    ?.answered
                    ?.isNotEmpty ??
                false,
          );
          heard = [];
          final changes = world.decisions.rowChanges.listen(heard.add);
          addTearDown(changes.cancel);
        });

        group('when you answer it B before its agent replies,', () {
          late Object? refusal;

          setUpAll(() async {
            refusal = await endpoints.decisions
                .answer(asOwner(sessionBuilder), id, 1, ['B'], null)
                .then<Object?>((_) => null, onError: (Object error) => error);
            await pumpEventQueue();
          });

          test(
            'then it\'s refused as answered already, and its row is told nothing.',
            () {
              expect(
                [
                  switch (refusal) {
                    AgentException(:final kind, :final message) => (
                      kind,
                      message,
                    ),
                    _ => refusal,
                  },
                  heard,
                ],
                [
                  (
                    AgentErrorKind.invalid,
                    'shell/p1 is answered: it takes another answer once its agent replies',
                  ),
                  <Decision>[],
                ],
              );
            },
          );
        });
      },
    );
  }, rollbackDatabase: RollbackDatabase.disabled);
}
