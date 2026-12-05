import 'dart:convert';

import 'package:ruddr_server/src/agents/agent_rows.dart';
import 'package:ruddr_server/src/agents/agent_service.dart' show formDigest;
import 'package:ruddr_server/src/chats/chat_images.dart';
import 'package:ruddr_server/src/generated/protocol.dart';
import 'package:test/test.dart';

import '../chats/support/chat_world.dart';
import '../chats/support/compaction_world.dart'
    show
        claudeDequeue,
        claudeEnqueue,
        claudeImagePrompt,
        claudePrompt,
        claudeTaskNotice,
        claudeTurnEnd;
import '../chats/support/fake_clock.dart';
import '../chats/support/pause_world.dart';
import '../chats/support/resume_world.dart';
import '../chats/support/sends.dart' show fateOnce;
import '../hc/support/waits.dart';
import '../integration/test_tools/serverpod_test_tools.dart';
import '../team/support/team_support.dart' show sends;
import '../transcripts/support/fixtures.dart';
import 'send_enter_test.dart' show AtRest, claudeAtRest;
import 'send_images_test.dart' show imagesWorld, png;
import 'support/held_messages.dart';
import 'support/pull_world.dart' show claudeScreen;
import 'support/timer_gate.dart';

/// A message typed into Claude is known by its words in its line, however
/// Claude laid its white space out (S340): a message it attached images
/// to from their paths has no blank line in its line, nor the white space
/// after its words (docs/probes/s340-probe.txt), so each run of white
/// space reads as one space on both sides. A held message is let go by such a
/// line, a turn ask proved, a stuck one let go by the settle after a
/// restart, and an ask kept from before S340 proved by its line still;
/// words that differ still prove nothing.
void main() {
  withServerpod(
    'A typed message\'s line, however Claude laid its white space out',
    (sessionBuilder, _) {
      group(
        'Given a Claude chat that came back for your message "Look at these.", a blank line, then "Both are blue. " and a line break, sent with a.png and b.png and the id app-1, its agent typed it,',
        () {
          late ChatWorld world;
          late AgentView back;
          late String path;

          setUpAll(() async {
            (world, _) = await imagesWorld(sessionBuilder);
            final agent = await world.launch();
            await world.pause(agent.chatId, session: 's340-images');
            await world.agents.sendToChat(
              agent.chatId,
              'Look at these.\n\nBoth are blue. \n',
              images: [
                ChatImage(name: 'a.png', bytes: png([1])),
                ChatImage(name: 'b.png', bytes: png([2])),
              ],
              sendId: 'app-1',
            );
            back = await world.readyBack(agent.chatId);
            await until(
              () => sends(world.core).any((send) => send.$1 == back.id),
            );
            path = await world.recordFor(
              back,
              const [],
              session: 's340-images',
            );
          });

          group(
            'when its transcript records its line, its two placeholders first, one blank line fewer and no white space after its words,',
            () {
              late SendFate fate;

              setUpAll(() async {
                await appendLines(path, [
                  claudeImagePrompt(
                    'line-1',
                    '[Image #1] [Image #2] Look at these.\nBoth are blue.',
                    DateTime.now(),
                    images: 2,
                  ),
                ]);
                fate = await fateOnce(world, 'app-1', SendFateKind.typed);
              });

              test('then the message waits for its chat no more.', () {
                expect(world.agents.heldOf(back.chatId), isEmpty);
              });

              test('then its fate is typed, as that line.', () {
                expect(
                  (fate.kind, fate.chatItemId),
                  (SendFateKind.typed, 'line-1'),
                );
              });
            },
          );
        },
      );

      group(
        'Given a Claude chat at rest, whose agent takes "Fix the parser.", a blank line, then "Then stop.", and writes its line with that blank line gone,',
        () {
          late AtRest world;

          setUpAll(() async {
            world = await claudeAtRest(
              sessionBuilder,
              session: 's340-at-rest',
            );
            final terminals = world.chats.terminals;
            terminals.answeringSend = (terminal, text) async {
              terminals.screens[terminal] = claudeScreen('');
              await writeLines(world.path, [
                claudePrompt(
                  'line-2',
                  'Fix the parser.\nThen stop.',
                  DateTime.now(),
                ),
              ]);
            };
          });

          test(
            'when you send it with the id app-2, '
            'then its turn is proved by that line, its fate typed, as that line.',
            () async {
              await world.chats.agents.sendToChat(
                world.agent.chatId,
                'Fix the parser.\n\nThen stop.',
                sendId: 'app-2',
              );

              final fate = await fateOnce(
                world.chats,
                'app-2',
                SendFateKind.typed,
              );
              expect(
                (fate.kind, fate.chatItemId),
                (SendFateKind.typed, 'line-2'),
              );
            },
          );
        },
      );

      group(
        'Given a resumed Claude chat typed your messages "Fix the parser.", a blank line, then "Then stop.", and "Check the tests.", its transcript followed,',
        () {
          late PauseWorld world;
          late AgentView resumed;
          late String path;

          setUpAll(() async {
            world = await PauseWorld.start(sessionBuilder);
            final (paused, transcript) = await world.pausedChat('s340-words');
            path = transcript;
            await world.agents.sendToChat(
              paused.chatId,
              'Fix the parser.\n\nThen stop.',
            );
            await world.agents.sendToChat(paused.chatId, 'Check the tests.');
            resumed = await world.readyResumed(paused);
            await untilHeld(sessionBuilder, paused.chatId, [
              ('Fix the parser.\n\nThen stop.', HeldState.typed),
              ('Check the tests.', HeldState.typed),
            ]);
            await world.labelSession(
              resumed.id,
              sessionId: 's340-words',
              path: path,
              source: 'resume',
            );
            await world.untilTailReads(paused.chatId, path);
          });

          group(
            'when its transcript records "Fix the parser.", a line break, then "Then go on.", and after it "Check the tests.", which lets that one go,',
            () {
              late List<(String, HeldState)> held;

              setUpAll(() async {
                final at = DateTime.now().toUtc();
                await appendLines(path, [
                  claudePrompt(
                    'other-words',
                    'Fix the parser.\nThen go on.',
                    at,
                  ),
                  claudePrompt('check', 'Check the tests.', at),
                ]);
                await until(
                  () => !world.agents
                      .heldOf(resumed.chatId)
                      .any((item) => item.text == 'Check the tests.'),
                  what: '"Check the tests." let go',
                );
                held = await heldOnDisk(sessionBuilder, resumed.chatId);
              });

              test(
                'then the first still waits for its own line, typed, as words that differ prove nothing.',
                () {
                  expect(
                    held.where(
                      (message) =>
                          message.$1 == 'Fix the parser.\n\nThen stop.',
                    ),
                    [('Fix the parser.\n\nThen stop.', HeldState.typed)],
                  );
                },
              );
            },
          );
        },
      );

      group(
        'Given a resumed Claude chat typed your message "Fix the parser.", a blank line, then "Then stop.", with the id app-4, its server stopping before its line came with that blank line gone,',
        () {
          late PauseWorld before;
          late AgentView resumed;

          setUpAll(() async {
            before = await PauseWorld.start(sessionBuilder);
            final (paused, path) = await before.pausedChat('s340-restart');
            await before.agents.sendToChat(
              paused.chatId,
              'Fix the parser.\n\nThen stop.',
              sendId: 'app-4',
            );
            resumed = await before.readyResumed(paused);
            await untilHeld(sessionBuilder, paused.chatId, [
              ('Fix the parser.\n\nThen stop.', HeldState.typed),
            ]);
            await before.labelSession(
              resumed.id,
              sessionId: 's340-restart',
              path: path,
              source: 'resume',
            );
            await before.untilTailReads(paused.chatId, path);
            await before.close();
            await appendLines(path, [
              claudePrompt(
                'line-4',
                'Fix the parser.\nThen stop.',
                DateTime.now().toUtc(),
              ),
            ]);
          });

          group(
            'when the server starts again and settles what it left typed against that transcript,',
            () {
              late PauseWorld after;
              late SendFate fate;

              setUpAll(() async {
                final gate = TimerGate(const Duration(hours: 1));
                final clock = DateTime.now();
                after = await gate.run(
                  () => PauseWorld.start(
                    sessionBuilder,
                    core: before.core,
                    terminals: before.terminals,
                    now: () => clock,
                    settleAfter: gate.delay,
                  ),
                );
                await until(() => gate.pending);
                gate.fire();
                await untilHeld(sessionBuilder, resumed.chatId, []);
                fate = await after.agents.sendOnce.fateOf('app-4');
              });

              test(
                'then the message waits for its chat no more, its fate typed, as that line.',
                () {
                  expect(
                    [
                      after.agents.heldOf(resumed.chatId).length,
                      fate.kind,
                      fate.chatItemId,
                    ],
                    [0, SendFateKind.typed, 'line-4'],
                  );
                },
              );
            },
          );
        },
      );

      group(
        'Given a Claude chat at rest sent "Fix the parser.", a blank line, then "Then stop.", with the id app-5, its turn ask kept as a server before S340 kept one, known by those words with their blank line, its server then stopping,',
        () {
          const text = 'Fix the parser.\n\nThen stop.';
          final sentAt = DateTime.utc(2026, 12, 5, 16);
          late ResumeWorld before;
          late ({String agentId, int chatId, String path}) agent;

          setUpAll(() async {
            before = await ResumeWorld.start(
              sessionBuilder,
              clock: FakeClock(sentAt),
            );
            agent = await before.idleAgent('s340-before');
            await before.chats.agents.sendToChat(
              agent.chatId,
              text,
              sendId: 'app-5',
            );
            await before.chats.agents.until(
              agent.chatId,
              (record) => record.liveAsks.any((ask) => ask.send == 'app-5'),
            );
            await before.close();
            final session = sessionBuilder.build();
            final chat = (await Chat.db.findById(session, agent.chatId))!;
            final stored = AgentRows.storedOf(chat)!;
            final kept = stored.copyWith(
              asks: [
                for (final ask in stored.asks)
                  ask.send == 'app-5'
                      ? ask.copyWith(form: formDigest(text))
                      : ask,
              ],
            );
            await Chat.db.updateRow(
              session,
              chat.copyWith(agentRecord: jsonEncode(kept.toJson())),
              columns: (t) => [t.agentRecord],
            );
          });

          group(
            'when Claude records that message as it was typed and ends its turn while the server is down, and the server starts again,',
            () {
              late SendFate fate;

              setUpAll(() async {
                await appendLines(agent.path, [
                  claudePrompt(
                    'line-5',
                    text,
                    sentAt.add(const Duration(seconds: 1)),
                  ),
                  claudeTurnEnd(
                    'end-5',
                    sentAt.add(const Duration(seconds: 2)),
                  ),
                ]);
                final after = await ResumeWorld.start(
                  sessionBuilder,
                  clock: before.clock,
                  core: before.chats.core,
                  terminals: before.chats.terminals,
                );
                await after.chats.agents.until(
                  agent.chatId,
                  (record) => record.asks.any(
                    (ask) => ask.send == 'app-5' && !ask.open,
                  ),
                );
                fate = await after.chats.agents.sendOnce.fateOf('app-5');
              });

              test(
                'then that line proves its turn, its fate typed, as that line.',
                () {
                  expect(
                    (fate.kind, fate.chatItemId),
                    (SendFateKind.typed, 'line-5'),
                  );
                },
              );
            },
          );
        },
      );

      group(
        'Given a Claude chat at work, after a background task\'s notice, sent "Look at this.", a blank line, then "It is blue.", with blue.png and the id app-6, its turn ask kept as a server before S340 kept one, known by those words with their blank line, its server then stopping,',
        () {
          const text = 'Look at this.\n\nIt is blue.';
          final sentAt = DateTime.utc(2026, 12, 5, 17);
          late ChatImages images;
          late ResumeWorld before;
          late ({String agentId, int chatId, String path}) agent;

          setUpAll(() async {
            images = ChatImages(
              directory: '${(await scratchFolder()).path}/images',
            );
            before = await ResumeWorld.start(
              sessionBuilder,
              clock: FakeClock(sentAt),
              images: images,
            );
            agent = await before.idleAgent('s340-image-before');
            await before.writes(agent.path, [
              claudeTaskNotice(
                'task-notice',
                'The background task completed.',
                sentAt.subtract(const Duration(minutes: 1)),
              ),
            ]);
            await before.readThrough(agent.chatId, agent.path);
            await before.status(agent.agentId, 'working');
            await before.chats.agents.sendToChat(
              agent.chatId,
              text,
              sendId: 'app-6',
              images: [
                ChatImage(name: 'blue.png', bytes: png([1])),
              ],
            );
            await before.chats.agents.until(
              agent.chatId,
              (record) => record.liveAsks.any((ask) => ask.send == 'app-6'),
            );
            await before.close();
            final session = sessionBuilder.build();
            final chat = (await Chat.db.findById(session, agent.chatId))!;
            final stored = AgentRows.storedOf(chat)!;
            final kept = stored.copyWith(
              asks: [
                for (final ask in stored.asks)
                  ask.send == 'app-6'
                      ? ask.copyWith(form: formDigest('$text\n[image]'))
                      : ask,
              ],
            );
            await Chat.db.updateRow(
              session,
              chat.copyWith(agentRecord: jsonEncode(kept.toJson())),
              columns: (t) => [t.agentRecord],
            );
          });

          group(
            'when, while the server is down, Claude queues it, ends the task\'s turn, and takes it without that blank line, and the server starts again,',
            () {
              late SendFate fate;

              setUpAll(() async {
                await appendLines(agent.path, [
                  claudeEnqueue(
                    '[Image #1]Look at this.\nIt is blue.',
                    sentAt.add(const Duration(seconds: 1)),
                  ),
                  claudeDequeue(sentAt.add(const Duration(minutes: 2))),
                  claudeTurnEnd(
                    'task-end',
                    sentAt.add(const Duration(minutes: 2, milliseconds: 1)),
                  ),
                  claudeImagePrompt(
                    'line-6',
                    '[Image #1]Look at this.\nIt is blue.',
                    sentAt.add(const Duration(minutes: 2, seconds: 1)),
                    images: 1,
                  ),
                  claudeTurnEnd(
                    'image-end',
                    sentAt.add(const Duration(minutes: 2, seconds: 15)),
                  ),
                ]);
                before.chats.terminals.status(agent.agentId, 'idle');
                final after = await ResumeWorld.start(
                  sessionBuilder,
                  clock: before.clock,
                  core: before.chats.core,
                  terminals: before.chats.terminals,
                  images: images,
                );
                await after.chats.agents.until(
                  agent.chatId,
                  (record) => record.asks.any(
                    (ask) => ask.send == 'app-6' && !ask.open,
                  ),
                );
                fate = await after.chats.agents.sendOnce.fateOf('app-6');
              });

              test(
                'then its line proves its turn, its fate typed, as that line.',
                () {
                  expect(
                    (fate.kind, fate.chatItemId),
                    (SendFateKind.typed, 'line-6'),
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
