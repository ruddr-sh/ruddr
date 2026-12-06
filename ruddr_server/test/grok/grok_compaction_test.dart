import 'dart:async';
import 'dart:io';

import 'package:ruddr_server/src/agents/agent_programs.dart';
import 'package:ruddr_server/src/generated/protocol.dart';
import 'package:test/test.dart';

import '../chats/support/pause_world.dart';
import '../chats/support/pick_fixtures.dart';
import '../hc/support/waits.dart';
import '../integration/test_tools/serverpod_test_tools.dart';
import 'support/grok_mirrors.dart';

/// Grok's compactions (S317; other-agents.md, Grok's column): its
/// `/compact` takes no focus, so it goes bare, and the focus as a note once
/// it compacted, as Codex's; it compacted once its session lists the
/// compaction (`grok-compactions`), which the server reads at its rest, with
/// no hook file of its own.
void main() {
  withServerpod(
    'A Grok chat\'s compaction',
    (builder, _) {
      group(
        'Given a Grok chat, its transcript the server\'s, its store as its recorded first turn left it, that turn ended, idle, '
        'and whose Grok keeps what it recorded after its `/compact` once typed it, and reports it working, "Compacting", then idle,',
        () {
          late PauseWorld world;
          late GrokMirrors grok;
          late AgentView agent;
          late String session;

          setUpAll(() async {
            world = await PauseWorld.start(builder);
            grok = await GrokMirrors.follow(world.agents.gateway);
            final folder = await Directory.systemTemp.createTemp('work.');
            addTearDown(() => folder.delete(recursive: true));
            agent = await world.agents.launch(
              LaunchRequest(kind: AgentKind.grok, cwd: folder.path),
            );
            await until(() => world.agents.agents.containsKey(agent.id));
            session = programOf(
              AgentKind.grok,
            )!.sessionIn(world.runsOf(agent.chatId).single)!.id;
            await grok.storesAsAt(
              session,
              'turn',
              recorded: grokRecordedSession,
            );
            await grok.keepsAsAt(session, grokRest(1));
            await world.status(agent.id, 'working');
            await world.status(agent.id, 'idle');
            await rowRead(
              world.list,
              agent.chatId,
              (row) => row.lastTurnEndedAt != null,
              what: 'its row to read its first turn\'s end',
            );
            world.terminals.answeringSend = (terminal, text) async {
              if (text == '/compact') {
                await grok.keepsAsAt(session, grokRest(3));
                unawaited(compacting(world, agent));
              }
            };
          });

          group(
            'when it is compacted at its coordinator\'s ask with the focus "S317 in hand.",',
            () {
              setUpAll(() async {
                await world.compactor.compactMember(
                  agent.chatId,
                  focus: 'S317 in hand.',
                );
                await until(() => world.typedInto(agent.id).length >= 2);
                await until(
                  () => grok
                      .linesOf(session)
                      .any((line) => line.contains('"grok":"compaction"')),
                  what: 'its compaction in its transcript',
                );
                await grok.mirrors.settled;
              });

              test(
                'then a bare /compact goes in, then the focus as a note once it compacted.',
                () {
                  expect(world.typedInto(agent.id), [
                    '/compact',
                    '<ruddr-watch>\n'
                        'compacted as asked, to carry on from this focus:\n'
                        'S317 in hand.\n'
                        '</ruddr-watch>',
                  ]);
                },
              );

              test(
                'then its transcript holds the compaction its session listed, once.',
                () {
                  expect(
                    [
                      for (final line in grok.linesOf(session))
                        if (line.contains('"grok":"compaction"')) line,
                    ],
                    hasLength(1),
                  );
                },
              );
            },
          );
        },
      );
    },
    rollbackDatabase: RollbackDatabase.disabled,
  );
}
