import 'package:ruddr_server/src/generated/protocol.dart';
import 'package:test/test.dart';

import '../hc/support/waits.dart' show untilDone;
import '../integration/test_tools/serverpod_test_tools.dart';
import '../team/support/team_support.dart';
import 'support/decision_world.dart';

void main() {
  withServerpod('Captures across versions', (sessionBuilder, _) {
    group(
      'Given editor/p1 at v2 with A renamed, and a capture of A made at v1,',
      () {
        late DecisionWorld world;
        late Teammate caller;
        late int decisionId;

        setUpAll(() async {
          world = await DecisionWorld.start(sessionBuilder);
          caller = await world.coordinatorOf('app');
          await world.decisions.open(
            caller.token,
            topic: 'editor',
            kind: DecisionKind.one,
            waits: true,
            markdown:
                '# Which preview opens?\n'
                '## A. Beside the chat\n'
                '## B. In a separate window',
          );
          decisionId = (await world.rowsOf(caller)).single.id!;
          await world.decisions.addCaptures(caller.token, 'editor/p1', [
            await pngNamed('a.preview.1280.light.png', body: 'first A'),
          ]);
          await world.decisions.patch(
            caller.token,
            'editor/p1',
            'A',
            '## A. Beside the chat, with Expand',
          );
        });

        group(
          'when the agent replaces A’s capture and adds B’s, and the app reads v1,',
          () {
            late DecisionVersion first;
            late List<int> capture;

            setUpAll(() async {
              await world.decisions.addCaptures(caller.token, 'editor/p1', [
                await pngNamed('a.preview.1280.light.png', body: 'second A'),
                await pngNamed('b.preview.1280.light.png', body: 'first B'),
              ]);

              first = (await untilDone(
                world.decisions.get(decisionId, version: 1).first,
                'the read of editor/p1 at v1',
              )).version!;
              capture = (await world.decisions.capture(
                decisionId,
                'a.preview.1280.light.png',
              )).buffer.asUint8List();
            });

            test('then v1 keeps its original option text.', () {
              expect(first.version, 1);
              expect(first.blocks[2].title, 'Beside the chat');
            });

            test('then v1 lists both captures as they stand today.', () {
              expect(first.captures, [
                'a.preview.1280.light.png',
                'b.preview.1280.light.png',
              ]);
            });

            test('then A’s capture has the replacement bytes.', () {
              expect(capture, pngBytes('second A'));
            });
          },
        );
      },
    );
  }, rollbackDatabase: RollbackDatabase.disabled);
}
