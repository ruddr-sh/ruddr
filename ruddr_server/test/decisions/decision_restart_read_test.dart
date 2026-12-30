import 'dart:async';
import 'dart:io';

import 'package:ruddr_server/src/decisions/decision_service.dart';
import 'package:ruddr_server/src/generated/protocol.dart';
import 'package:test/test.dart';

import '../hc/support/waits.dart' show untilDone;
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
          await untilDone(
            reading.future,
            'the restarted server\'s read of its rows',
          );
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

    group(
      'Given docs/p1 stored before S181, its folder with no addresses mark, its option A headed "Explicit heading {#overview}" and B "Show {#overview} {rec} {#details}",',
      () {
        late DecisionWorld world;
        late Decision kept;

        setUpAll(() async {
          world = await DecisionWorld.start(sessionBuilder);
          final caller = await world.coordinatorOf('docs');
          await world.decisions.open(
            caller.token,
            topic: 'docs',
            kind: DecisionKind.one,
            waits: true,
            markdown: '# Which documentation example?\n## A. One\n## B. Two',
          );
          kept = (await world.rowsOf(caller)).single;
          // As a folder written before S181, which has no mark.
          await File('${world.directory}/${kept.folder}/addresses').delete();
          await File('${world.directory}/${kept.folder}/v1.md').writeAsString(
            '# Which documentation example?\n'
            '## A. Explicit heading {#overview}\n'
            '## B. Show {#overview} {rec} {#details}',
          );
        });

        group('when the server starts again,', () {
          late DecisionViewEvent view;

          setUpAll(() async {
            await world.restart();
            view = (await world.viewing(kept.id!)).first;
          });

          test(
            'then it reads A and B titled as written, B not recommended, neither naming a state, as before S181.',
            () {
              expect(
                [
                  for (final block in view.version!.blocks.skip(2))
                    (block.id, block.title, block.recommended, block.address),
                ],
                [
                  ('A', 'Explicit heading {#overview}', false, null),
                  ('B', 'Show {#overview} {rec} {#details}', false, null),
                ],
              );
            },
          );
        });
      },
    );
  }, rollbackDatabase: RollbackDatabase.disabled);
}
