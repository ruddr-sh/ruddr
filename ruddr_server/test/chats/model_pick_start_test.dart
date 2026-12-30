import 'dart:async';
import 'dart:io';

import 'package:hc_client/hc_client.dart';
import 'package:ruddr_server/src/agents/agent_machine.dart' show AgentColumns;
import 'package:ruddr_server/src/agents/agent_service.dart';
import 'package:ruddr_server/src/agents/model_lists.dart';
import 'package:ruddr_server/src/agents/server_hc.dart';
import 'package:ruddr_server/src/generated/protocol.dart';
import 'package:test/test.dart';

import '../hc/support/waits.dart' show untilDone;
import '../integration/test_tools/serverpod_test_tools.dart';
import '../transcripts/support/fixtures.dart';
import 'support/pause_world.dart';
import 'support/relaunch_fixtures.dart';

void main() {
  withServerpod('A pick during server startup', (builder, _) {
    group(
      'Given a working Haiku low chat whose restarted server has not finished reading its rows,',
      () {
        late AgentService after;
        late AgentView agent;
        late Completer<void> release;
        late Future<void> starting;

        setUpAll(() async {
          final file = File('${(await scratchFolder()).path}/models.yaml');
          await file.writeAsString(
            'claude:\n  models:\n    Haiku: claude-haiku-5-5\n    Opus: claude-opus-5-5\n  efforts: [low, high]\n',
          );
          final lists = ModelLists(path: file.path);
          final before = await PauseWorld.start(builder, models: lists);
          agent = await claudeIn(
            before,
            session: 'pick-before-read',
            model: 'claude-haiku-5-5',
            effort: 'low',
            state: 'working',
          );
          await before.close();
          final reading = Completer<void>();
          release = Completer<void>();
          var held = false;
          after = AgentService(
            gateway: HcGateway(
              socketPath: before.core.socketPath,
              filter: ServerHc.filter,
              requiredFeatures: ServerHc.requiredFeatures,
            ),
            hooksDirectory: '/srv/ruddr/hooks',
            models: lists,
            withSession: <T>(action) async {
              final result = await action(builder.build());
              if (!held && result is List<Chat>) {
                held = true;
                reading.complete();
                await release.future;
              }
              return result;
            },
          );
          addTearDown(after.close);
          starting = after.start();
          await untilDone(
            reading.future,
            'the restarted server\'s read of its rows',
          );
        });

        group('when the app picks Opus high and the row read finishes,', () {
          late Object? failure;
          late AgentColumns kept;

          setUpAll(() async {
            final picking = after
                .pick(agent.chatId, model: 'Opus', effort: 'high')
                .then<Object?>((_) => null, onError: (Object error) => error);
            release.complete();
            await starting;
            failure = await picking;
            kept = after.rowOf(agent.chatId)!;
          });

          test(
            'then the existing chat keeps the pick rather than answering notFound.',
            () {
              expect(failure, isNull);
              expect(
                (kept.pick?.model, kept.pick?.effort),
                ('claude-opus-5-5', 'high'),
              );
            },
          );
        });
      },
    );
  }, rollbackDatabase: RollbackDatabase.disabled);
}
