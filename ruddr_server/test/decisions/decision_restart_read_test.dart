import 'dart:async';

import 'package:ruddr_server/src/decisions/decision_service.dart';
import 'package:ruddr_server/src/generated/protocol.dart';
import 'package:test/test.dart';

import '../integration/test_tools/serverpod_test_tools.dart';
import 'support/decision_world.dart';

void main() {
  withServerpod('decisions after restart', (sessionBuilder, endpoints) {
    group(
      'Given editor/p1 kept on disk and a restarted server still reading its rows,',
      () {
        late DecisionService restarted;
        late Decision kept;
        late Future<void> starting;
        late Completer<void> release;

        setUpAll(() async {
          final world = await DecisionWorld.start(sessionBuilder);
          final caller = await world.coordinatorOf('app');
          await world.decisions.open(
            caller.token,
            topic: 'editor',
            kind: DecisionKind.one,
            waits: true,
            markdown: '# Which preview opens?\n## A. The latest version',
          );
          kept = (await world.rowsOf(caller)).single;
          await world.decisions.close();

          final reading = Completer<void>();
          release = Completer<void>();
          restarted = DecisionService(
            directory: world.directory,
            team: world.chats.team,
            withSession: <T>(action) async {
              reading.complete();
              await release.future;
              return action(sessionBuilder.build());
            },
          );
          addTearDown(restarted.close);
          starting = restarted.start();
          addTearDown(() async {
            if (!release.isCompleted) release.complete();
            await starting;
          });
          await reading.future;
        });

        group(
          'when the app watches and gets the decision before the read finishes,',
          () {
            late DecisionEvent snapshot;
            late DecisionVersion version;

            setUpAll(() async {
              final watching = restarted.watch().first;
              final getting = restarted
                  .get(kept.id!)
                  .first
                  .then((event) => event.version!);
              final results = Future.wait<Object>([watching, getting]);

              release.complete();
              await starting;
              final values = await results;
              snapshot = values[0] as DecisionEvent;
              version = values[1] as DecisionVersion;
            });

            test('then its first snapshot includes the kept row.', () {
              expect(snapshot.kind, DecisionEventKind.snapshot);
              expect(
                snapshot.decisions!
                    .where((row) => row.projectId == kept.projectId)
                    .map(
                      (row) => [row.id, row.topic, row.code, row.latestVersion],
                    ),
                [
                  [kept.id, 'editor', 'p1', 1],
                ],
              );
            });

            test('then its read returns the kept version.', () {
              expect(version.decisionId, kept.id);
              expect(version.version, 1);
              expect(
                version.blocks.map(
                  (block) => [block.id, block.title, block.text],
                ),
                [
                  ['q', null, 'Which preview opens?'],
                  ['ctx', null, ''],
                  ['A', 'The latest version', ''],
                ],
              );
            });
          },
        );
      },
    );
  }, rollbackDatabase: RollbackDatabase.disabled);
}
