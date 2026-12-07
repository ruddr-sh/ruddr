import 'package:ruddr_server/src/generated/protocol.dart';
import 'package:test/test.dart';

import '../integration/test_tools/serverpod_test_tools.dart';
import '../team/support/team_support.dart';
import 'support/state_world.dart';

/// A unit's item, written in the unit's own transaction (S79; team/p7 C):
/// its version's Markdown waits aside until the transaction commits, so a
/// restart finds the item saying what the unit's rows say: a version whose
/// transaction committed before a stop is kept as the server starts, and
/// one whose transaction never committed is gone.
void main() {
  withServerpod('A unit\'s item across a restart', (sessionBuilder, _) {
    group(
      'Given the coordinator\'s item s79 up next, "Next: S79", and a unit\'s write giving it "S79 · server-implementer works on it" in a transaction that fails after it,',
      () {
        late StateWorld world;
        late Teammate coordinator;
        late Object? failure;

        setUpAll(() async {
          world = await StateWorld.start(
            sessionBuilder,
            clock: DateTime(2026, 11, 13, 18),
          );
          coordinator = await world.coordinatorOf('app');
          await world.state.next(
            coordinator.token,
            's79',
            kind: StateItemKind.feature,
            title: 'The team through Ruddr',
            line: 'Next: S79',
          );
          failure = await failureOf(
            () => world.state.unitItem<void>(
              coordinator.chatId,
              (
                block: 's79',
                unit: 'S79',
                line: 'S79 · server-implementer works on it',
                repeats: false,
                who: null,
                done: false,
                upNext: false,
                makes: null,
              ),
              (writeItem) {
                final session = sessionBuilder.build();
                return session.db.transaction((transaction) async {
                  await writeItem(session, transaction);
                  throw StateError('the unit\'s write failed');
                });
              },
            ),
          );
        });

        group('when the server restarts,', () {
          late String shown;
          late List<String> files;

          setUpAll(() async {
            await world.restart();
            shown = await world.state.show(coordinator.token);
            files = world.filesOf(coordinator, 's79');
          });

          test('then the unit\'s write failed.', () {
            expect(failure, isA<StateError>());
          });

          test('then the item still says "Next: S79".', () {
            expect(
              shown,
              allOf(
                contains('Next: S79'),
                isNot(contains('server-implementer works on it')),
              ),
            );
          });

          test('then nothing of the failed version is left aside.', () {
            expect(files.where((name) => name.endsWith('.aside')), isEmpty);
          });
        });
      },
    );

    group(
      'Given the coordinator\'s item s79 up next, "Next: S79", and a unit\'s write giving it "S79 · server-implementer works on it" whose transaction commits, the server stopping just after,',
      () {
        late StateWorld world;
        late Teammate coordinator;

        setUpAll(() async {
          world = await StateWorld.start(
            sessionBuilder,
            clock: DateTime(2026, 11, 13, 18),
          );
          coordinator = await world.coordinatorOf('app');
          await world.state.next(
            coordinator.token,
            's79',
            kind: StateItemKind.feature,
            title: 'The team through Ruddr',
            line: 'Next: S79',
          );
          await failureOf(
            () => world.state.unitItem<void>(
              coordinator.chatId,
              (
                block: 's79',
                unit: 'S79',
                line: 'S79 · server-implementer works on it',
                repeats: false,
                who: null,
                done: false,
                upNext: false,
                makes: null,
              ),
              (writeItem) async {
                final session = sessionBuilder.build();
                await session.db.transaction(
                  (transaction) => writeItem(session, transaction),
                );
                throw StateError('the server stopped');
              },
            ),
          );
        });

        group('when the server restarts,', () {
          late String shown;
          late List<String> files;

          setUpAll(() async {
            await world.restart();
            shown = await world.state.show(coordinator.token);
            files = world.filesOf(coordinator, 's79');
          });

          test(
            'then the item says "S79 · server-implementer works on it".',
            () {
              expect(shown, contains('S79 · server-implementer works on it'));
            },
          );

          test('then its version is kept, none left aside.', () {
            expect(files.where((name) => name.endsWith('.aside')), isEmpty);
          });
        });
      },
    );
  }, rollbackDatabase: RollbackDatabase.disabled);
}
