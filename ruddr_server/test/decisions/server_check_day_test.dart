import 'package:ruddr_server/src/generated/protocol.dart';
import 'package:test/test.dart';

import '../hc/support/waits.dart';
import '../integration/test_tools/serverpod_test_tools.dart';
import 'support/decision_world.dart';

/// The day that a check of the server's own names (S846): said by its PC's
/// clock in the check's words, and kept with its instant beside them, so that
/// an app writes its reader's.
void main() {
  withServerpod('A server check\'s day', (sessionBuilder, _) {
    group(
      'Given the server\'s check "Log Claude in before Jan 5" in coordinator "app"\'s chat, for a login that ends at 22:30 UTC that day,',
      () {
        late DecisionWorld world;
        late int check;

        setUp(() async {
          // The server opens its checks in a chat its agents hold.
          world = await DecisionWorld.start(sessionBuilder, typesNotes: true);
          final coordinator = await world.coordinatorOf('app');
          check = await world.decisions.openServerCheck(
            coordinator.chatId,
            topic: 'login',
            markdown:
                '# Log Claude in before Jan 5\n'
                'Claude\'s login runs out on Jan 5.\n',
            waits: false,
            day: SaidDay(
              said: 'Jan 5',
              at: DateTime.utc(2027, 1, 5, 22, 30),
            ),
          );
        });

        group('when the server starts again, and you open the check,', () {
          late Decision? row;
          late DecisionVersion? opened;

          setUp(() async {
            await world.restart();
            opened = (await untilDone(
              world.decisions.get(check).first,
              'the check as it opens',
            )).version;
            row = world.decisions.rowOf(check);
          });

          test(
            'then its row names Jan 5, and gives the time its login ends.',
            () {
              expect(
                (row?.question, row?.day?.said, row?.day?.at.toUtc()),
                (
                  'Log Claude in before Jan 5',
                  'Jan 5',
                  DateTime.utc(2027, 1, 5, 22, 30),
                ),
              );
            },
          );

          test(
            'then what it opens on names Jan 5, and gives that time too.',
            () {
              expect(
                (opened?.day?.said, opened?.day?.at.toUtc()),
                ('Jan 5', DateTime.utc(2027, 1, 5, 22, 30)),
              );
            },
          );
        });
      },
    );
  }, rollbackDatabase: RollbackDatabase.disabled);
}
