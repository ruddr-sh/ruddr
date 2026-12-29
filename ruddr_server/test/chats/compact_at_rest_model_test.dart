import 'dart:io';

import 'package:ruddr_server/src/agents/model_lists.dart';
import 'package:test/test.dart';

import 'support/listed_models.dart';
import 'support/pause_world.dart';
import 'support/relaunch_fixtures.dart' show claudeIn, owesLaunch;
import '../hc/support/waits.dart';
import '../integration/test_tools/serverpod_test_tools.dart';
import '../transcripts/support/fixtures.dart' show scratchFolder;

void main() {
  withServerpod(
    'Compact now on a chat following a model tab',
    (builder, _) {
      group(
        'Given a Claude chat following Opus at xhigh on 5.6, a newer 5.7 available, and no process after Resume all,',
        () {
          late PauseWorld world;
          late int chatId;

          setUp(() async {
            final listing = await ClaudeListing.start();
            final modelsFile = File(
              '${(await scratchFolder()).path}/models.yaml',
            );
            await modelsFile.writeAsString(
              'claude:\n  models:\n    Opus: claude-opus-5-6\n',
            );
            world = await PauseWorld.start(
              builder,
              relaunching: true,
              models: ModelLists(path: modelsFile.path, reads: listing.reads),
            );
            final chat = await claudeIn(
              world,
              session: 'atlas-opus',
              model: 'Opus',
              effort: 'xhigh',
              replyModel: 'claude-opus-5-6',
              state: 'idle',
            );
            chatId = chat.chatId;
            await listing.names([
              (
                id: 'claude-opus-5-7',
                name: 'Opus 5.7',
                efforts: ['low', 'medium', 'high'],
              ),
            ]);
            await owesLaunch(world, chat);
            await world.pauses.pauseAll();
            await until(
              () => world.stateOf(chatId).pausedAt != null,
              what: 'the chat to pause',
            );
            await world.pauses.resumeAll();
            await until(
              () => world.agents.asleep(chatId),
              what: 'the chat to rest without a process',
            );
          });

          test(
            'when the owner presses Compact now, '
            'then its session resumes on Opus 5.6 with xhigh effort.',
            () async {
              await world.compactor.compact(chatId);
              final runs = world.runsOf(chatId);

              expect(runs, hasLength(2));
              expect(
                runs.last,
                containsAllInOrder([
                  '--model',
                  'claude-opus-5-6',
                  '--effort',
                  'xhigh',
                  '--resume',
                  'atlas-opus',
                ]),
              );
            },
          );
          group(
            'when the owner sends "Review the notes." while Compact now is working,',
            () {
              late String compactingTerminal;
              late String? replacementTerminal;
              late List<String> deliveredTo;
              late List<List<String>> runs;

              setUp(() async {
                await world.compactor.compact(chatId);
                compactingTerminal = world.agents.agentOf(chatId)!.id;
                await world.status(compactingTerminal, 'idle');
                await until(
                  () =>
                      world.typedInto(compactingTerminal).contains('/compact'),
                  what: 'the agent to receive its compaction',
                );
                await world.status(compactingTerminal, 'working');
                final received = <String>[];
                world.terminals.answeringSend = (terminal, text) {
                  if (text == 'Review the notes.') received.add(terminal);
                };
                await world.agents.sendToChat(chatId, 'Review the notes.');
                String? replacement;
                world.terminals.onRun = (next) {
                  replacement = next;
                  world.terminals.status(next, 'idle');
                };
                await world.status(compactingTerminal, 'idle');
                await until(
                  () => received.isNotEmpty,
                  what: 'the queued message to reach an agent',
                );
                deliveredTo = List.of(received);
                replacementTerminal = replacement;
                runs = world.runsOf(chatId);
              });

              test('then the next message waits for Opus 5.7.', () {
                expect(replacementTerminal, isNotNull);
                expect(replacementTerminal, isNot(compactingTerminal));
                expect(deliveredTo, [replacementTerminal]);
                expect(runs, hasLength(3));
                expect(
                  runs.last,
                  containsAllInOrder([
                    '--model',
                    'claude-opus-5-7',
                    '--effort',
                    'high',
                    '--resume',
                    'atlas-opus',
                  ]),
                );
              });
            },
          );
        },
      );
    },
    rollbackDatabase: RollbackDatabase.disabled,
  );
}
