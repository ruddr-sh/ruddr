import 'dart:async';

import 'package:ruddr_server/src/chats/chat_streams.dart';
import 'package:ruddr_server/src/generated/protocol.dart';
import 'package:test/test.dart';

import '../hc/support/waits.dart';
import '../integration/test_tools/serverpod_test_tools.dart';
import 'support/pause_chats.dart';
import 'support/pause_world.dart';

void main() {
  withServerpod('Drafts while a chat opens', (builder, _) {
    group(
      'Given a blocked chat with draft "Check the parser" numbered 1, whose opening stream waits for its screen,',
      () {
        late PauseWorld world;
        late AgentView agent;
        final screenAsked = Completer<void>();
        final screen = Completer<Object?>();
        final events = <ChatEvent>[];
        var clock = DateTime.utc(2026, 11, 9, 15);

        setUpAll(() async {
          world = await PauseWorld.start(builder, now: () => clock);
          (agent, _) = await idleChat(world, 'draft-opening');
          await world.agents.setDraft(agent.chatId, 'Check the parser');
          world.terminals.status(agent.id, 'blocked', kind: 'question');
          await until(
            () =>
                world.agents.agents[agent.id]?.status?.state ==
                AgentState.blocked,
          );
          // Its block is looked at first for Claude's limit question (S219),
          // its reads answered as hc's fake answers them and showing none:
          // the screen held below is the opening stream's alone.
          await world.agents.until(
            agent.chatId,
            (record) => record.liveTerminal?.blockLooked ?? false,
          );
          final answer = world.core.onCall;
          world.core.onCall = (method, params) {
            if (method == 'terminal.read') {
              if (!screenAsked.isCompleted) screenAsked.complete();
              return screen.future;
            }
            return answer(method, params);
          };
          final streams = ChatStreams(
            agents: world.agents,
            transcripts: world.transcripts,
            screenWait: const Duration(hours: 1),
          );
          final subscription = streams.watch(agent.chatId).listen(events.add);
          addTearDown(() async {
            if (!screen.isCompleted) {
              screen.complete({'text': '', 'complete': true, 'how': 'screen'});
            }
            await subscription.cancel();
          });
          await untilDone(screenAsked.future, 'hc asked for its screen');
        });

        group(
          'when you replace the draft, clear it, and the screen arrives,',
          () {
            late ChatEvent resync;
            late List<(String, DateTime, int)> changes;

            setUpAll(() async {
              clock = DateTime.utc(2026, 11, 9, 15, 1);
              await world.agents.setDraft(agent.chatId, 'Check the lexer');
              clock = DateTime.utc(2026, 11, 9, 15, 2);
              await world.agents.setDraft(agent.chatId, '');
              screen.complete({
                'text': 'Choose a parser.',
                'complete': true,
                'how': 'screen',
              });
              await until(
                () =>
                    events.where((e) => e.kind == ChatEventKind.draft).length >=
                    2,
              );
              resync = events.first;
              changes = [
                for (final event in events)
                  if (event.kind == ChatEventKind.draft)
                    (event.draft!.text, event.draft!.at, event.draft!.version),
              ];
            });

            test(
              'then resync still carries the draft from when the watch began.',
              () {
                expect(resync.kind, ChatEventKind.resync);
                expect(resync.screenText, 'Choose a parser.');
                expect(
                  (resync.draft!.text, resync.draft!.at, resync.draft!.version),
                  ('Check the parser', DateTime.utc(2026, 11, 9, 15), 1),
                );
              },
            );

            test(
              'then the replacement and numbered clear follow in order.',
              () {
                expect(changes, [
                  ('Check the lexer', DateTime.utc(2026, 11, 9, 15, 1), 2),
                  ('', DateTime.utc(2026, 11, 9, 15, 2), 3),
                ]);
              },
            );
          },
        );
      },
    );
  }, rollbackDatabase: RollbackDatabase.disabled);
}
