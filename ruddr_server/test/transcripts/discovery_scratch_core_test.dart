@Tags(['hc'])
@Timeout(Duration(minutes: 2))
library;

import 'dart:io';

import 'package:hc_client/hc_client.dart';
import 'package:hc_client/testing.dart' show ScratchCore;
import 'package:ruddr_server/src/agents/agent_service.dart';
import 'package:ruddr_server/src/agents/server_hc.dart';
import 'package:ruddr_server/src/generated/protocol.dart';
import 'package:ruddr_server/src/transcripts/chat_tail.dart';
import 'package:ruddr_server/src/transcripts/claude_adapter.dart';
import 'package:ruddr_server/src/transcripts/transcript_service.dart';
import 'package:serverpod/serverpod.dart' show Session;
import 'package:test/test.dart';

import '../agents/agent_service_test.dart' show eventually;
import '../contract/support/kit.dart';
import '../contract/support/player.dart';
import '../hc/support/waits.dart';
import '../integration/test_tools/serverpod_test_tools.dart';
import 'support/fixtures.dart';

/// Discovery through the real hook's labels, on a scratch core of the
/// test's own, Claude played from its kit's recorded launch (S183;
/// test/contract): `dart test -P hc`.
void main() {
  final claude = Player(Kit.named('claude'));
  const launch = 'terminal/launch.jsonl';

  withServerpod(
    'Given a scratch core whose login shells find Claude, played from its recorded launch, and the agent and transcript services following it,',
    (sessionBuilder, endpoints) {
      late ScratchCore core;
      late AgentService agents;
      late TranscriptService transcripts;

      setUpAll(() async {
        core = await ScratchCore.start();
        addTearDown(core.stop);
        await claude.onPath(core, 'claude', launch);
        final gateway = HcGateway(
          socketPath: core.socketPath,
          filter: ServerHc.filter,
          requiredFeatures: ServerHc.requiredFeatures,
          minBackoff: const Duration(milliseconds: 50),
          maxBackoff: const Duration(milliseconds: 500),
        );
        Future<T> withSession<T>(Future<T> Function(Session) action) =>
            action(sessionBuilder.build());
        agents = AgentService(
          gateway: gateway,
          hooksDirectory: '${Directory.current.path}/hooks',
          withSession: withSession,
          attentionAfter: const Duration(seconds: 3),
        );
        transcripts = TranscriptService(
          gateway: gateway,
          withSession: withSession,
          chatOf: agents.chat,
          addressOf: agents.addressOf,
        );
        transcripts.start();
        await agents.start();
        addTearDown(() async {
          await transcripts.close();
          await agents.close();
        });
        await until(() => gateway.connected);
      });

      group(
        'when Claude is launched and its SessionStart hook labels its session,',
        () {
          late AgentView launched;
          late List<ChatTranscript> rows;

          setUpAll(() async {
            launched = await agents.launch(
              LaunchRequest(kind: AgentKind.claude, cwd: core.home),
            );
            rows = await eventually(
              () => transcripts.transcriptsOf(launched.chatId),
              (rows) => rows.isNotEmpty,
            );
          });

          test(
            'then the chat has the transcript Claude gave its hook, in the replay\'s home, from the hook\'s label.',
            () {
              final given = claude.hookInput(launch, 'SessionStart');

              expect(
                [
                  for (final row in rows) (row.sessionId, row.path, row.source),
                ],
                [
                  (
                    given['session_id'],
                    '${core.home}/${'${given['transcript_path']}'.split('/').last}',
                    given['source'],
                  ),
                ],
              );
            },
          );

          group('and the agent writes the main probe transcript there,', () {
            late List<TailEvent> events;
            late ChatPage page;

            setUpAll(() async {
              final tail = (await transcripts.follow(launched.chatId))!;
              events = [];
              final subscription = tail.events.listen(events.add);
              addTearDown(() async {
                await subscription.cancel();
                await tail.close();
              });
              await appendLines(
                rows.single.path,
                fixtureLines('claude/main.jsonl'),
              );
              await until(
                () => events.whereType<TailTurnFinished>().length == 6,
              );
              page = await transcripts.page(launched.chatId);
            });

            test('then its newest page holds every item of it.', () {
              expect(
                [for (final item in page.items) item.id],
                [
                  for (final item in itemsOf(
                    entriesOf(const ClaudeAdapter(), 'claude/main.jsonl'),
                  ))
                    item.id,
                ],
              );
            });

            test('then its live tail told the same items as they came.', () {
              expect(
                [
                  for (final event in events)
                    if (event is TailItems)
                      for (final item in event.items)
                        if (!item.queued) item.id,
                ],
                [for (final item in page.items) item.id],
              );
            });
          });
        },
      );
    },
    rollbackDatabase: RollbackDatabase.disabled,
  );
}
