import 'dart:async';

import 'package:ruddr_server/src/agents/agent_machine.dart' as m;
import 'package:ruddr_server/src/agents/agent_service.dart' show GoesBack;
import 'package:ruddr_server/src/generated/protocol.dart';
import 'package:ruddr_server/src/transcripts/adapter.dart' show typedNote;
import 'package:serverpod/serverpod.dart' show Session;
import 'package:test/test.dart';

import '../chats/support/compaction_world.dart'
    show
        claudeEnqueue,
        claudeOwnCommand,
        claudePrompt,
        claudeTurnEnd,
        codexPrompt,
        codexReply,
        codexTurnEnd;
import '../chats/support/pause_chats.dart' show noEarlierChats;
import '../chats/support/pause_world.dart';
import '../chats/support/relaunch_fixtures.dart';
import '../grok/support/grok_lines.dart';
import '../hc/support/waits.dart';
import '../integration/test_tools/serverpod_test_tools.dart';
import '../transcripts/support/fixtures.dart';
import 'support/agent_boxes.dart';
import 'support/held_messages.dart' show heldOnDisk, untilHeld;
import 'support/pull_world.dart' show claudeScreen;
import 'support/timer_gate.dart';

/// What you send that no line of its agent's transcript shows (S752): a
/// command it runs itself, as Codex's `/ps`, or one Ruddr doesn't know. Its
/// agent took it once it stands at rest since, its box without it, so its chat
/// rests, and what you sent stands in it as your message: for every agent
/// alike, typed at its rest or as it works, across a restart, and in one line
/// alone, should its own come late. What its box still holds is Not sent
/// (S335).
void main() {
  withServerpod(
    'What you send that no line shows',
    (builder, _) {
      // The server's clock, which the test moves, and what holds its next
      // look for what no line shows until the test lets it go.
      late DateTime clock;
      late TimerGate look;
      // What the server's writes wait for, when a test holds them.
      Future<void>? kept;

      /// Starts a fresh server, or restarts it on [after]'s hc and database.
      /// Each chat's tail waits for [opens] before it opens, when given.
      Future<PauseWorld> server({
        PauseWorld? after,
        Future<void>? opens,
        Duration pasteHold = const Duration(seconds: 10),
      }) async {
        if (after == null) {
          // Keep the clock at the precision of a saved ask.
          clock = DateTime.fromMillisecondsSinceEpoch(
            DateTime.now().millisecondsSinceEpoch,
          );
          await noEarlierChats(builder);
        }
        kept = null;
        look = TimerGate(const Duration(hours: 3));
        return look.run(() async {
          late final PauseWorld started;
          return started = await PauseWorld.start(
            builder,
            core: after?.core,
            terminals: after?.terminals,
            now: () => clock,
            settleAfter: look.delay,
            pasteHold: pasteHold,
            recordedLines: (chatId) => started.agents.sentLinesOf(chatId),
            tailPace: (_) => opens,
            agentSessions: <T>(Future<T> Function(Session) action) async {
              await kept;
              return action(builder.build());
            },
          );
        });
      }

      /// Lets the server's look go, its time come, once it waits for it
      /// (mechanics only).
      Future<void> looks() async {
        await until(() => look.pending, what: 'its look for the words');
        clock = clock.add(look.delay);
        look.fire();
      }

      /// Lets each of the server's looks go, its time come, until [done]: one
      /// that comes before anything tells, as a server starts or a message is
      /// still watched going in, comes again. So each may press the Enter of a
      /// box that still keeps its words, the one after the first too, while the
      /// first's is on its way (mechanics only).
      Future<void> looksUntil(
        FutureOr<bool> Function() done, {
        required String what,
      }) => until(() async {
        if (await done()) return true;
        if (look.pending) {
          clock = clock.add(look.delay);
          look.fire();
        }
        return false;
      }, what: what);

      /// Has [agent]'s box empty, as [screen] shows it, and waits until its
      /// chat's tail follows its transcript (mechanics only).
      Future<void> settled(
        PauseWorld world,
        AgentView agent, {
        required String screen,
      }) async {
        world.terminals.screens[agent.id] = screen;
        await until(
          () => world.list.follows(agent.chatId),
          what: 'its tail following its transcript',
        );
      }

      /// Sends [text] to [agent] with the id [sendId], and waits until the
      /// server no longer watches it go in (mechanics only).
      Future<void> sends(
        PauseWorld world,
        AgentView agent,
        String text, {
        required String sendId,
      }) async {
        await look.run(
          () => world.agents.sendToChat(agent.chatId, text, sendId: sendId),
        );
        await world.agents.sendOnce.fateOf(sendId);
      }

      /// Waits for [agent]'s record to rest in [world], and gives its phase
      /// then, as it is when the wait runs out (mechanics only).
      Future<m.AgentPhase?> phaseOnceResting(
        PauseWorld world,
        AgentView agent,
      ) async {
        await world.agents.until(
          agent.chatId,
          (record) => record.phase == m.AgentPhase.resting,
          timeout: hangAfter,
        );
        return world.agents.recordOf(agent.chatId)?.phase;
      }

      /// Waits until [agent]'s chat in [world] draws a message no line of its
      /// transcript shows (mechanics only).
      Future<void> stands(PauseWorld world, AgentView agent) => until(
        () => world.agents.sentLinesOf(agent.chatId).isNotEmpty,
        what: 'its message standing',
      );

      /// Waits until [agent]'s record in [world] holds the end of the turn that
      /// ended now: a look before it tells nothing, and comes again (mechanics
      /// only).
      Future<void> endRead(PauseWorld world, AgentView agent) => until(
        () =>
            world.agents
                .recordOf(agent.chatId)
                ?.liveTerminal
                ?.endedAt
                ?.isAtSameMomentAs(clock) ??
            false,
        what: 'its turn\'s end read',
      );

      /// Your messages after the fixture's initial "Ready?" prompt.
      Future<List<ChatItem>> yours(PauseWorld world, AgentView agent) async => [
        for (final item in (await world.transcripts.page(agent.chatId)).items)
          if (item.kind == ChatItemKind.userText && item.text != 'Ready?') item,
      ];

      group('Given a resting Codex chat with an empty box,', () {
        late PauseWorld world;
        late AgentView agent;

        setUpAll(() async {
          world = await server();
          agent = await codexIn(
            world,
            session: 's752-${clock.microsecondsSinceEpoch}',
            state: 'idle',
            // By the server's clock: its row names the newest by its time.
            at: clock.subtract(const Duration(seconds: 5)),
          );
          await settled(world, agent, screen: codexScreen(''));
        });

        group(
          'when you send it "/ps" and it runs with no transcript line,',
          () {
            late m.AgentPhase? phase;
            late List<ChatItem> items;
            late SendFate fate;
            late String? preview;

            setUpAll(() async {
              await sends(world, agent, '/ps', sendId: 'app-2');
              await looks();
              phase = await phaseOnceResting(world, agent);
              await stands(world, agent);
              items = await yours(world, agent);
              fate = await world.agents.sendOnce.fateOf('app-2');
              await until(
                () => world.list.rowOf(agent.chatId)?.line?.text == '/ps',
                what: 'its row reading your message',
              );
              preview = world.list.rowOf(agent.chatId)?.line?.text;
            });

            test('then the chat rests.', () {
              expect(phase, m.AgentPhase.resting);
            });

            test('then the chat shows "/ps" as your sent message.', () {
              expect(
                [
                  for (final item in items)
                    (item.text, item.sendId, item.queued),
                ],
                [('/ps', 'app-2', false)],
              );
            });

            test('then the app links the send to that message.', () {
              expect(
                (fate.kind, fate.chatItemId),
                (SendFateKind.typed, items.single.id),
              );
            });

            test('then the chat row previews "/ps".', () {
              expect(preview, '/ps');
            });
          },
        );
      });

      group('Given a resting Codex chat, its box empty,', () {
        late PauseWorld world;
        late AgentView agent;

        setUp(() async {
          world = await server();
          agent = await codexIn(
            world,
            session: 's752-${clock.microsecondsSinceEpoch}',
            state: 'idle',
          );
          await settled(world, agent, screen: codexScreen(''));
        });

        test(
          'when you send it "/ps", and the server looks while a panel of Codex\'s stands over its box, '
          'then it is blocked at that panel: nothing tells of "/ps" yet.',
          () async {
            await sends(world, agent, '/ps', sendId: 'app-5');
            world.terminals.screens[agent.id] = codexPanel;
            await looks();
            await until(() => look.pending, what: 'its next look');

            expect(
              world.agents.recordOf(agent.chatId)?.phase,
              m.AgentPhase.blocked,
            );
          },
        );

        test(
          'when you send it "/ps" and pause it, '
          'then it\'s paused once the server looked.',
          () async {
            await sends(world, agent, '/ps', sendId: 'app-6');
            final pausing = world.pauses.pause(agent.chatId);
            await looks();
            await untilDone(pausing, 'its pause');

            expect(
              world.agents.recordOf(agent.chatId)?.stand,
              isA<m.Paused>(),
            );
          },
        );

        test(
          'when you send it "/ps", then "Go on.", which it answers, '
          'then its chat holds both, in the order you sent them.',
          () async {
            await sends(world, agent, '/ps', sendId: 'app-7');
            clock = clock.add(const Duration(seconds: 1));
            await sends(world, agent, 'Go on.', sendId: 'app-8');
            clock = clock.add(const Duration(seconds: 1));
            await appendLines(transcriptOf(world, agent), [
              codexPrompt('go-on-8', 'Go on.', clock.toUtc()),
              codexReply('went-on', 'Done.', clock.toUtc()),
              codexTurnEnd(clock.toUtc()),
            ]);
            await stands(world, agent);
            final items = await yours(world, agent);

            expect(
              [for (final item in items) (item.text, item.sendId)],
              [('/ps', 'app-7'), ('Go on.', 'app-8')],
            );
          },
        );

        test(
          'when you send it "Go on." and its line comes only once the server looked, as on a slow disk, '
          'then its chat holds it once, by that line.',
          () async {
            await sends(world, agent, 'Go on.', sendId: 'app-9');
            await looks();
            await stands(world, agent);
            await appendLines(transcriptOf(world, agent), [
              codexPrompt('late-9', 'Go on.', clock.toUtc()),
              codexReply('answer', 'Done.', clock.toUtc()),
              codexTurnEnd(clock.toUtc()),
            ]);
            await until(
              () => world.agents.sentLinesOf(agent.chatId).isEmpty,
              what: 'its own line taking its place',
            );
            final items = await yours(world, agent);

            expect(
              [for (final item in items) (item.id, item.text, item.sendId)],
              [('late-9', 'Go on.', 'app-9')],
            );
          },
        );

        test(
          'when you send "Go on.", it stands with no line of it, and its line comes late, '
          'then your open chat drops the one that stood.',
          () async {
            await sends(world, agent, 'Go on.', sendId: 'app-13');
            await looks();
            await stands(world, agent);
            final [stood] = await yours(world, agent);
            final events = <ChatEvent>[];
            final watch = world.streams.watch(agent.chatId).listen(events.add);
            addTearDown(watch.cancel);
            await until(() => events.isNotEmpty, what: 'your chat open');
            await appendLines(transcriptOf(world, agent), [
              codexPrompt('late-13', 'Go on.', clock.toUtc()),
              codexReply('answer', 'Done.', clock.toUtc()),
              codexTurnEnd(clock.toUtc()),
            ]);
            await until(
              () => events.any((it) => it.removedIds?.isNotEmpty ?? false),
              what: 'a line dropped',
            );

            expect(
              [for (final event in events) ...?event.removedIds],
              [stood.id],
            );
          },
        );

        test(
          'when you send "Go on.", and its line and its answer are written just as the server looks, '
          'then your open chat draws it by that line alone.',
          () async {
            await sends(world, agent, 'Go on.', sendId: 'app-15');
            final events = <ChatEvent>[];
            final watch = world.streams.watch(agent.chatId).listen(events.add);
            addTearDown(watch.cancel);
            await until(() => events.isNotEmpty, what: 'your chat open');
            await until(() => look.pending, what: 'its look for the words');
            await appendLines(transcriptOf(world, agent), [
              codexPrompt('just-now', 'Go on.', clock.toUtc()),
              codexReply('answer', 'Done.', clock.toUtc()),
              codexTurnEnd(clock.toUtc()),
            ]);
            await looks();
            await phaseOnceResting(world, agent);
            await until(
              () => events.any(
                (it) => it.items?.any((item) => item.id == 'just-now') ?? false,
              ),
              what: 'its line in your chat',
            );

            expect(
              {
                for (final event in events)
                  for (final item in event.items ?? const <ChatItem>[])
                    if (item.text == 'Go on.') item.id,
              },
              {'just-now'},
            );
          },
        );

        test(
          'when you send "Go on.", the server stops, its line and its answer are written, and the server starts again and looks, '
          'then its chat holds it once, by that line.',
          () async {
            await look.run(
              () => world.agents.sendToChat(
                agent.chatId,
                'Go on.',
                sendId: 'app-14',
              ),
            );
            await world.close();
            await appendLines(transcriptOf(world, agent), [
              codexPrompt('meanwhile', 'Go on.', clock.toUtc()),
              codexReply('answer', 'Done.', clock.toUtc()),
              codexTurnEnd(clock.toUtc()),
            ]);
            final again = await server(after: world);
            await looksUntil(
              () =>
                  again.agents.recordOf(agent.chatId)?.phase ==
                  m.AgentPhase.resting,
              what: 'its rest',
            );
            final items = await yours(again, agent);

            expect(
              [for (final item in items) (item.id, item.text, item.sendId)],
              [('meanwhile', 'Go on.', 'app-14')],
            );
          },
        );

        test(
          'when you send "Go on.", it stands with no line of it, the server stops, its line is written, and the server starts again, '
          'then its chat holds it once, by that line.',
          () async {
            await sends(world, agent, 'Go on.', sendId: 'app-16');
            await looks();
            await stands(world, agent);
            await world.close();
            await appendLines(transcriptOf(world, agent), [
              codexPrompt('late-16', 'Go on.', clock.toUtc()),
              codexReply('answer', 'Done.', clock.toUtc()),
              codexTurnEnd(clock.toUtc()),
            ]);
            final again = await server(after: world);
            await until(
              () => again.agents.sendOnce.isSends('late-16'),
              what: 'its own line taking its place',
            );
            final items = await yours(again, agent);

            expect(
              [for (final item in items) (item.id, item.text, item.sendId)],
              [('late-16', 'Go on.', 'app-16')],
            );
          },
        );

        test(
          'when you send "Go on.", it stands with no line of it, the server stops, its line is written, and the server starts again and is caught up with the chat, '
          'then the chat\'s first page holds it once, by that line.',
          () async {
            await sends(world, agent, 'Go on.', sendId: 'app-28');
            await looks();
            await stands(world, agent);
            await world.close();
            await appendLines(transcriptOf(world, agent), [
              codexPrompt('late-28', 'Go on.', clock.toUtc()),
              codexReply('answer', 'Done.', clock.toUtc()),
              codexTurnEnd(clock.toUtc()),
            ]);
            final again = await server(after: world);
            await settled(again, agent, screen: codexScreen(''));
            await until(
              () => again.list.caughtUp(agent.chatId),
              what: 'the server caught up with its chat',
            );
            final items = await yours(again, agent);

            expect(
              [for (final item in items) (item.id, item.text, item.sendId)],
              [('late-28', 'Go on.', 'app-28')],
            );
          },
        );

        group(
          'when you send "Go on.", it stands with no line of it, the server starts again, and its line is written just before its tail opens,',
          () {
            late List<String?> standingAtCatchUp;
            late List<ChatItem> items;

            setUp(() async {
              await sends(world, agent, 'Go on.', sendId: 'app-36');
              await looks();
              await stands(world, agent);
              await world.close();
              final opens = Completer<void>();
              addTearDown(() {
                if (!opens.isCompleted) opens.complete();
              });
              final again = await server(after: world, opens: opens.future);
              await again.list.startReads.idle;
              await appendLines(transcriptOf(world, agent), [
                codexPrompt('late-36', 'Go on.', clock.toUtc()),
                codexReply('answer', 'Done.', clock.toUtc()),
                codexTurnEnd(clock.toUtc()),
              ]);
              List<String?>? standing;
              final moves = again.list.tailMoves.listen((chatId) {
                if (chatId != agent.chatId || !again.list.caughtUp(chatId)) {
                  return;
                }
                standing ??= [
                  for (final item in again.agents.sentLinesOf(chatId))
                    item.text,
                ];
              });
              addTearDown(moves.cancel);
              opens.complete();
              await until(
                () => standing != null,
                what: 'the server caught up with its chat',
              );
              standingAtCatchUp = standing!;
              items = await yours(again, agent);
            });

            test(
              'then at catch-up only its transcript line holds the message and its send ID.',
              () {
                expect(standingAtCatchUp, isEmpty);
                expect(
                  [for (final item in items) (item.id, item.text, item.sendId)],
                  [('late-36', 'Go on.', 'app-36')],
                );
              },
            );
          },
        );

        test(
          'when you send "Go on.", it stands with no line of it, its line is written, and this PC restarts, which ends its terminal, '
          'then its chat holds it once, by that line, with no agent running.',
          () async {
            await sends(world, agent, 'Go on.', sendId: 'app-29');
            await looks();
            await stands(world, agent);
            await world.close();
            await appendLines(transcriptOf(world, agent), [
              codexPrompt('late-29', 'Go on.', clock.toUtc()),
              codexReply('answer', 'Done.', clock.toUtc()),
              codexTurnEnd(clock.toUtc()),
            ]);
            world.terminals.restartedPc();
            final again = await server(after: world);
            await until(
              () =>
                  again.list.isReady &&
                  again.agents.agents[agent.id]?.live != true &&
                  again.list.caughtUp(agent.chatId),
              what: 'the server caught up with its chat, no agent in it',
            );
            final items = await yours(again, agent);

            expect(
              [for (final item in items) (item.id, item.text, item.sendId)],
              [('late-29', 'Go on.', 'app-29')],
            );
          },
        );

        test(
          'when you send "Go on.", it stands with no line of it, and its line is written just as its terminal ends, '
          'then its chat holds it once, by that line.',
          () async {
            await sends(world, agent, 'Go on.', sendId: 'app-33');
            await looks();
            await stands(world, agent);
            await appendLines(transcriptOf(world, agent), [
              codexPrompt('late-33', 'Go on.', clock.toUtc()),
            ]);
            world.terminals.stoppedByRestart(agent.id);
            await until(
              () => world.agents.sentLinesOf(agent.chatId).isEmpty,
              what: 'its own line taking its place',
            );
            final items = await yours(world, agent);

            expect(
              [for (final item in items) (item.id, item.text, item.sendId)],
              [('late-33', 'Go on.', 'app-33')],
            );
          },
        );

        test(
          'when you send "Go on." twice, both stand with no line of theirs, and the first\'s line is written and read twice before the server has kept whose it is, '
          'then its chat holds the first by that line, and the second as it stood.',
          () async {
            await sends(world, agent, 'Go on.', sendId: 'app-34');
            await looks();
            await stands(world, agent);
            final first = clock.toUtc();
            clock = clock.add(const Duration(seconds: 1));
            await sends(world, agent, 'Go on.', sendId: 'app-35');
            await looks();
            await until(
              () => world.agents.sentLinesOf(agent.chatId).length == 2,
              what: 'both standing',
            );
            final keeps = Completer<void>();
            addTearDown(() {
              if (!keeps.isCompleted) keeps.complete();
            });
            kept = keeps.future;
            await appendLines(transcriptOf(world, agent), [
              codexPrompt('late-34', 'Go on.', first),
            ]);
            await world.list.readToEnd(agent.chatId);
            await world.agents.readLate(agent.chatId);
            keeps.complete();
            await until(() async {
              final fate = await world.agents.sendOnce.fateOf('app-34');
              return fate.chatItemId == 'late-34';
            }, what: 'the first\'s line kept');
            final items = await yours(world, agent);

            expect(
              [for (final item in items) (item.id, item.text, item.sendId)],
              [
                ('late-34', 'Go on.', 'app-34'),
                ('sent:app-35', 'Go on.', 'app-35'),
              ],
            );
          },
        );

        test(
          'when you send "Check it." and then "Go on.", both stand with no line of theirs, and their lines come late, in that order, '
          'then its chat holds each once, by its own line.',
          () async {
            await sends(world, agent, 'Check it.', sendId: 'app-17');
            await looks();
            await stands(world, agent);
            clock = clock.add(const Duration(seconds: 1));
            await sends(world, agent, 'Go on.', sendId: 'app-18');
            await looks();
            await until(
              () => world.agents.sentLinesOf(agent.chatId).length == 2,
              what: 'both standing',
            );
            await appendLines(transcriptOf(world, agent), [
              codexPrompt('late-1', 'Check it.', clock.toUtc()),
              codexReply('checked', 'Checked.', clock.toUtc()),
              codexTurnEnd(clock.toUtc()),
              codexPrompt('late-2', 'Go on.', clock.toUtc()),
              codexReply('went-on', 'Done.', clock.toUtc()),
              codexTurnEnd(clock.toUtc()),
            ]);
            await until(
              () => world.agents.sentLinesOf(agent.chatId).isEmpty,
              what: 'their own lines taking their places',
            );
            final items = await yours(world, agent);

            expect(
              [for (final item in items) (item.id, item.text, item.sendId)],
              [
                ('late-1', 'Check it.', 'app-17'),
                ('late-2', 'Go on.', 'app-18'),
              ],
            );
          },
        );

        test(
          'when you send "/ps", which it runs with no line of it, and "Go on." is typed in its terminal before the server looks, '
          'then its chat holds "/ps" as yours, and "Go on." as typed there.',
          () async {
            await sends(world, agent, '/ps', sendId: 'app-19');
            clock = clock.add(const Duration(seconds: 1));
            await appendLines(transcriptOf(world, agent), [
              codexPrompt('by-hand-19', 'Go on.', clock.toUtc()),
              codexReply('went-on', 'Done.', clock.toUtc()),
              codexTurnEnd(clock.toUtc()),
            ]);
            await looks();
            await until(
              () =>
                  world.agents.sentLinesOf(agent.chatId).isNotEmpty ||
                  world.agents.sendOnce.isSends('by-hand-19'),
              what: 'what your "/ps" became',
            );
            final items = await yours(world, agent);

            expect(
              [for (final item in items) (item.text, item.sendId)],
              [('/ps', 'app-19'), ('Go on.', null)],
            );
          },
        );

        test(
          'when your "/ps" stands with no line of it, "Go on." is typed in its terminal, the server starts again, and "/ps" is typed there, '
          'then its chat holds all three, the last as typed there.',
          () async {
            await sends(world, agent, '/ps', sendId: 'app-20');
            await looks();
            await stands(world, agent);
            clock = clock.add(const Duration(seconds: 1));
            await appendLines(transcriptOf(world, agent), [
              codexPrompt('by-hand-1', 'Go on.', clock.toUtc()),
              codexReply('went-on', 'Done.', clock.toUtc()),
              codexTurnEnd(clock.toUtc()),
            ]);
            await until(
              () => world.agents.sendOnce.awaitingLine(agent.chatId).isEmpty,
              what: 'no line awaited any more',
            );
            await world.close();
            final again = await server(after: world);
            await settled(again, agent, screen: codexScreen(''));
            clock = clock.add(const Duration(seconds: 1));
            await appendLines(transcriptOf(again, agent), [
              codexPrompt('by-hand-2', '/ps', clock.toUtc()),
              codexReply('listed', 'None runs.', clock.toUtc()),
              codexTurnEnd(clock.toUtc()),
            ]);
            await until(
              () => again.list.rowOf(agent.chatId)?.line?.text == 'None runs.',
              what: 'its last answer read',
            );
            final items = await yours(again, agent);

            expect(
              [for (final item in items) (item.text, item.sendId)],
              [('/ps', 'app-20'), ('Go on.', null), ('/ps', null)],
            );
          },
        );

        test(
          'when your "/ps" stands with no line of it, and "Go on." is typed in its terminal, '
          'then no later start reads its transcript back for a line of "/ps".',
          () async {
            await sends(world, agent, '/ps', sendId: 'app-27');
            await looks();
            await stands(world, agent);
            clock = clock.add(const Duration(seconds: 1));
            await appendLines(transcriptOf(world, agent), [
              codexPrompt('by-hand-27', 'Go on.', clock.toUtc()),
              codexReply('went-on', 'Done.', clock.toUtc()),
              codexTurnEnd(clock.toUtc()),
            ]);
            late SentMessage kept;
            await until(() async {
              kept = (await SentMessage.db.findFirstRow(
                builder.build(),
                where: (t) => t.sendId.equals('app-27'),
              ))!;
              return kept.unseenAfter == null;
            }, what: 'the end of its wait kept');

            expect(
              (kept.typedItem, kept.unseenAfter),
              ('sent:app-27', null),
            );
          },
        );

        test(
          'when your "Go on." stands with no line of it, and you send "Go on." again, which it answers, '
          'then its chat holds both.',
          () async {
            await sends(world, agent, 'Go on.', sendId: 'app-25');
            await looks();
            await stands(world, agent);
            clock = clock.add(const Duration(seconds: 1));
            await sends(world, agent, 'Go on.', sendId: 'app-26');
            clock = clock.add(const Duration(seconds: 1));
            await appendLines(transcriptOf(world, agent), [
              codexPrompt('go-on-26', 'Go on.', clock.toUtc()),
              codexReply('went-on', 'Done.', clock.toUtc()),
              codexTurnEnd(clock.toUtc()),
            ]);
            await until(
              () => world.agents.sendOnce.isSends('go-on-26'),
              what: 'its line taken as one of yours',
            );
            final items = await yours(world, agent);

            expect(
              [for (final item in items) (item.text, item.sendId)],
              [('Go on.', 'app-25'), ('Go on.', 'app-26')],
            );
          },
        );

        test(
          'when you send it "/ps", and the server starts again before it looked, '
          'then it rests.',
          () async {
            await sends(world, agent, '/ps', sendId: 'app-10');
            await world.close();
            final again = await server(after: world);
            await looksUntil(
              () =>
                  again.agents.recordOf(agent.chatId)?.phase ==
                  m.AgentPhase.resting,
              what: 'its rest',
            );
            final phase = again.agents.recordOf(agent.chatId)?.phase;

            expect(phase, m.AgentPhase.resting);
          },
        );

        test(
          'when you send it "/ps", and the server starts again before it looked, '
          'then its chat holds "/ps" as your message.',
          () async {
            await sends(world, agent, '/ps', sendId: 'app-12');
            await world.close();
            final again = await server(after: world);
            await looksUntil(
              () => again.agents.sentLinesOf(agent.chatId).isNotEmpty,
              what: 'its message standing',
            );
            final items = await yours(again, agent);

            expect(
              [for (final item in items) (item.text, item.sendId)],
              [('/ps', 'app-12')],
            );
          },
        );

        test(
          'when you send it "/ps", the server looks and starts again, '
          'then its chat holds "/ps" as your message still.',
          () async {
            await sends(world, agent, '/ps', sendId: 'app-11');
            await looks();
            await stands(world, agent);
            await world.close();
            final again = await server(after: world);
            final items = await yours(again, agent);

            expect(
              [for (final item in items) (item.text, item.sendId)],
              [('/ps', 'app-11')],
            );
          },
        );
      });

      group('Given a Codex chat at work, its box empty,', () {
        late PauseWorld world;
        late AgentView agent;
        // Its own send in each scenario: one known is typed once.
        late String first;

        setUp(() async {
          world = await server();
          first = 'app-20-${clock.microsecondsSinceEpoch}';
          agent = await codexIn(
            world,
            session: 's752-${clock.microsecondsSinceEpoch}',
            state: 'idle',
          );
          await settled(world, agent, screen: codexScreen(''));
          await sends(world, agent, 'Check the parser.', sendId: first);
          await world.status(agent.id, 'working');
          await appendLines(transcriptOf(world, agent), [
            codexPrompt('check-$first', 'Check the parser.', clock.toUtc()),
          ]);
          await world.agents.until(
            agent.chatId,
            (record) => record.liveAsks.any((it) => it.takenAt != null),
            timeout: hangAfter,
          );
        });

        test(
          'when you send it "/ps", which it runs with no line of it, and its turn ends, '
          'then it rests.',
          () async {
            clock = clock.add(const Duration(seconds: 1));
            await sends(world, agent, '/ps', sendId: 'app-21');
            clock = clock.add(const Duration(seconds: 1));
            await appendLines(transcriptOf(world, agent), [
              codexReply('checked', 'It parses.', clock.toUtc()),
              codexTurnEnd(clock.toUtc()),
            ]);
            await world.status(agent.id, 'idle');
            await endRead(world, agent);
            await looks();
            final phase = await phaseOnceResting(world, agent);

            expect(phase, m.AgentPhase.resting);
          },
        );

        test(
          'when you send it "/ps", which it runs with no line of it, and its turn ends, '
          'then its chat holds "/ps" after that turn.',
          () async {
            clock = clock.add(const Duration(seconds: 1));
            await sends(world, agent, '/ps', sendId: 'app-22');
            clock = clock.add(const Duration(seconds: 1));
            await appendLines(transcriptOf(world, agent), [
              codexReply('checked', 'It parses.', clock.toUtc()),
              codexTurnEnd(clock.toUtc()),
            ]);
            await world.status(agent.id, 'idle');
            await endRead(world, agent);
            await looks();
            await stands(world, agent);
            final page = await world.transcripts.page(agent.chatId);

            expect(
              [
                for (final item in page.items)
                  if (item.text != 'Ready?' && item.text != 'Ready.') item.text,
              ],
              ['Check the parser.', 'It parses.', '/ps'],
            );
          },
        );

        test(
          'when you send it "/ps", its turn ends, and the server starts again before it looked, '
          'then its chat holds "/ps" as your message.',
          () async {
            clock = clock.add(const Duration(seconds: 1));
            await sends(world, agent, '/ps', sendId: 'app-23');
            await world.close();
            clock = clock.add(const Duration(seconds: 1));
            await appendLines(transcriptOf(world, agent), [
              codexReply('checked', 'It parses.', clock.toUtc()),
              codexTurnEnd(clock.toUtc()),
            ]);
            world.terminals.status(agent.id, 'idle');
            final again = await server(after: world);
            await looksUntil(
              () => again.agents.sentLinesOf(agent.chatId).isNotEmpty,
              what: 'its message standing',
            );
            final items = await yours(again, agent);

            expect(
              [for (final item in items) (item.text, item.sendId)],
              [('Check the parser.', first), ('/ps', 'app-23')],
            );
          },
        );

        test(
          'when you send it "/foo", which it keeps in its box, the server stops at once, its turn ends, and the server starts again and looks, '
          'then the app is told it wasn\'t sent.',
          () async {
            clock = clock.add(const Duration(seconds: 1));
            world.terminals.answeringSend = (terminal, text) =>
                world.terminals.screens[terminal] = codexScreen(text);
            await look.run(
              () => world.agents.sendToChat(
                agent.chatId,
                '/foo',
                sendId: 'app-24',
              ),
            );
            await world.close();
            clock = clock.add(const Duration(seconds: 1));
            await appendLines(transcriptOf(world, agent), [
              codexReply('checked', 'It parses.', clock.toUtc()),
              codexTurnEnd(clock.toUtc()),
            ]);
            world.terminals.status(agent.id, 'idle');
            final again = await server(after: world);
            late SendFate fate;
            await looksUntil(() async {
              fate = await again.agents.sendOnce.fateOf('app-24');
              return fate.kind != SendFateKind.saved;
            }, what: 'what came of it');

            expect(fate.kind, SendFateKind.none);
          },
        );
      });

      group(
        'Given a resting Codex chat, which keeps "/foo", no command of its own, in its box,',
        () {
          late PauseWorld world;
          late AgentView agent;

          setUp(() async {
            world = await server();
            agent = await codexIn(
              world,
              session: 's752-${clock.microsecondsSinceEpoch}',
              state: 'idle',
            );
            world.terminals.answeringSend = (terminal, text) =>
                world.terminals.screens[terminal] = codexScreen(text);
          });

          test(
            'when you send it "/foo", the server stops at once, and it starts again and looks, '
            'then the app is told it wasn\'t sent.',
            () async {
              await look.run(
                () => world.agents.sendToChat(
                  agent.chatId,
                  '/foo',
                  sendId: 'app-30',
                ),
              );
              await world.close();
              final again = await server(after: world);
              late SendFate fate;
              await looksUntil(() async {
                fate = await again.agents.sendOnce.fateOf('app-30');
                return fate.kind != SendFateKind.saved;
              }, what: 'what came of it');

              expect(fate.kind, SendFateKind.none);
            },
          );

          test(
            'when you send it "/foo", the server stops at once, it starts again and looks, and you send "Go on.", '
            'then "Go on." is refused, saying what the box holds.',
            () async {
              await look.run(
                () => world.agents.sendToChat(
                  agent.chatId,
                  '/foo',
                  sendId: 'app-31',
                ),
              );
              await world.close();
              final again = await server(after: world);
              await looksUntil(
                () async =>
                    (await again.agents.sendOnce.fateOf('app-31')).kind !=
                    SendFateKind.saved,
                what: 'what came of it',
              );
              String? refusal;
              try {
                await again.agents.sendToChat(
                  agent.chatId,
                  'Go on.',
                  sendId: 'app-32',
                );
              } on AgentException catch (error) {
                refusal = error.message;
              }

              expect(
                refusal,
                'a message you sent before still stands in Codex\'s terminal: '
                'send it again, or clear it there',
              );
            },
          );
        },
      );

      group('Given a resting Claude chat, its box empty,', () {
        late PauseWorld world;
        late AgentView agent;

        setUp(() async {
          world = await server();
          agent = await claudeIn(
            world,
            session: 's752-${clock.microsecondsSinceEpoch}',
            state: 'idle',
          );
          await settled(world, agent, screen: claudeScreen(''));
        });

        test(
          'when you send it "/context", which it runs itself, on a line that draws nothing, '
          'then its chat holds "/context" as your message at once.',
          () async {
            await sends(world, agent, '/context', sendId: 'app-40');
            await appendLines(transcriptOf(world, agent), [
              claudeOwnCommand('ran', 'context', clock),
            ]);
            await stands(world, agent);
            final items = await yours(world, agent);

            expect(
              [for (final item in items) (item.text, item.sendId)],
              [('/context', 'app-40')],
            );
          },
        );

        test(
          'when you send it "/foo", which it doesn\'t know, hc says it worked and rests, and its transcript tells of no turn, '
          'then it rests once the server looked.',
          () async {
            await sends(world, agent, '/foo', sendId: 'app-41');
            await world.status(agent.id, 'working');
            await world.status(agent.id, 'idle');
            await looks();
            final phase = await phaseOnceResting(world, agent);

            expect(phase, m.AgentPhase.resting);
          },
        );

        test(
          'when hc says it works beside a server its turn left running, and you send it "/foo", which it doesn\'t know, '
          'then its chat holds "/foo" as your message once the server looked.',
          () async {
            world.terminals.status(
              agent.id,
              'working',
              msg: '1 shell still running',
            );
            await world.agents.until(
              agent.chatId,
              (record) => record.liveTerminal?.shells ?? false,
              timeout: hangAfter,
            );
            await sends(world, agent, '/foo', sendId: 'app-42');
            await looks();
            await stands(world, agent);
            final items = await yours(world, agent);

            expect(
              [for (final item in items) (item.text, item.sendId)],
              [('/foo', 'app-42')],
            );
          },
        );
      });

      group('Given a Claude chat at work, its box empty,', () {
        late PauseWorld world;
        late AgentView agent;

        setUp(() async {
          world = await server();
          agent = await claudeIn(
            world,
            session: 's752-${clock.microsecondsSinceEpoch}',
            state: 'idle',
          );
          await settled(world, agent, screen: claudeScreen(''));
          await world.status(agent.id, 'working');
          await appendLines(transcriptOf(world, agent), [
            claudePrompt('by-hand', 'Check the parser.', clock),
          ]);
          await world.agents.until(
            agent.chatId,
            (record) => record.liveTerminal?.begunAt != null,
            timeout: hangAfter,
          );
        });

        Future<({bool waiting, List<String> untakenLines})> recordQueue(
          String sent, {
          String? caller,
          required String recorded,
        }) async {
          final before = world.agents
              .recordOf(agent.chatId)!
              .liveAsks
              .map((ask) => ask.id)
              .toSet();
          await look.run(
            () => world.agents.sendToChat(agent.chatId, sent, caller: caller),
          );
          final ask = world.agents
              .recordOf(agent.chatId)!
              .liveAsks
              .singleWhere((ask) => !before.contains(ask.id))
              .id;
          final ended = clock.add(const Duration(seconds: 2));
          await appendLines(transcriptOf(world, agent), [
            claudeEnqueue(recorded, clock.add(const Duration(seconds: 1))),
            claudeTurnEnd('end-by-hand', ended),
          ]);
          await world.agents.until(
            agent.chatId,
            (record) => record.liveTerminal?.endedAt == ended.toUtc(),
            timeout: hangAfter,
          );
          return (
            waiting: world.agents
                .recordOf(agent.chatId)!
                .asks
                .singleWhere((it) => it.id == ask)
                .waiting,
            untakenLines: [
              for (final line in world.logLines)
                if (line.contains('typed still')) line,
            ],
          );
        }

        test(
          'when Claude queues another agent\'s "Merge it." and ends its turn, '
          'then the server records the mail as waiting without warning that it has no transcript line.',
          () async {
            final queued = await recordQueue(
              'Merge it.',
              caller: 't7',
              recorded: '<hc from="t7">Merge it.</hc>',
            );

            expect(queued.waiting, isTrue);
            expect(queued.untakenLines, isEmpty);
          },
        );

        test(
          'when Claude queues another agent\'s "Merge it." beside an image and ends its turn, '
          'then the server records the mail as waiting.',
          () async {
            final queued = await recordQueue(
              'Merge it.',
              caller: 't7',
              recorded: '[Image #1]<hc from="t7">Merge it.</hc>',
            );

            expect(queued.waiting, isTrue);
          },
        );

        test(
          'when Claude queues Ruddr\'s note "Use the parser." beside an image and ends its turn, '
          'then the server records that note as waiting.',
          () async {
            final note = typedNote(['Use the parser.']);
            final queued = await recordQueue(
              note,
              recorded: '[Image #1]$note',
            );

            expect(queued.waiting, isTrue);
          },
        );
      });

      group('Given a resting Grok chat, its box empty,', () {
        late PauseWorld world;
        late AgentView agent;
        late String session;

        setUp(() async {
          world = await server();
          session = 's752-${clock.microsecondsSinceEpoch}';
          agent = await grokIn(world, session: session, state: 'idle');
          await settled(world, agent, screen: grokScreen(''));
        });

        test(
          'when you send it "/context", which it runs with no line of it, '
          'then it rests.',
          () async {
            await sends(world, agent, '/context', sendId: 'app-50');
            await looks();
            final phase = await phaseOnceResting(world, agent);

            expect(phase, m.AgentPhase.resting);
          },
        );

        test(
          'when you send "/context" and restart the server before it looks, '
          'then the chat shows "/context" as your sent message.',
          () async {
            await sends(world, agent, '/context', sendId: 'grok-context');
            await world.close();
            final again = await server(after: world);
            await looksUntil(
              () => again.agents.sentLinesOf(agent.chatId).isNotEmpty,
              what: 'the command standing in the chat',
            );
            final items = await yours(again, agent);

            expect(
              [for (final item in items) (item.text, item.sendId)],
              [('/context', 'grok-context')],
            );
          },
        );

        test(
          'when you send it "/flush now", a command of its own it writes as "/builtin:flush now", and its turn ends, '
          'then its chat holds it once, as you sent it.',
          () async {
            await sends(world, agent, '/flush now', sendId: 'app-51');
            await appendLines(transcriptOf(world, agent), [
              grokUser(session, 2, '/builtin:flush now', clock),
              grokReply(session, 3, 'Done.', clock),
              grokTurn(session, 2, clock),
            ]);
            await phaseOnceResting(world, agent);
            final items = await yours(world, agent);

            expect(
              [for (final item in items) (item.text, item.sendId)],
              [('/flush now', 'app-51')],
            );
          },
        );
      });

      group('Given a resting Antigravity chat, its box empty,', () {
        late PauseWorld world;
        late AgentView agent;

        setUp(() async {
          world = await server(pasteHold: const Duration(seconds: 1));
          agent = await antigravityIn(
            world,
            session: 's752-${clock.microsecondsSinceEpoch}',
            model: 'gemini-4-hydrogen',
            effort: 'low',
            state: 'idle',
          );
          await settled(world, agent, screen: antigravityScreen(''));
        });

        test(
          'when you send it "/copy", which it runs with no line of it, '
          'then it rests.',
          () async {
            await sends(world, agent, '/copy', sendId: 'app-60');
            await looks();
            final phase = await phaseOnceResting(world, agent);

            expect(phase, m.AgentPhase.resting);
          },
        );

        test(
          'when you send it "/context", and the server looks while the panel it opened stands under its empty box, '
          'then it is blocked at that panel: nothing tells of "/context" yet.',
          () async {
            await sends(world, agent, '/context', sendId: 'app-61');
            world.terminals.screens[agent.id] = antigravityPanel;
            await looks();
            await until(() => look.pending, what: 'its next look');

            expect(
              world.agents.recordOf(agent.chatId)?.phase,
              m.AgentPhase.blocked,
            );
          },
        );

        test(
          'when you send it "/foo", no command of its own, which its box keeps as "Unknown command: /foo", '
          'then the app is told it wasn\'t sent.',
          () async {
            world.terminals.answeringSend = (terminal, text) =>
                world.terminals.screens[terminal] = antigravityScreen(
                  'Unknown command: $text',
                );
            await look.run(
              () => world.agents.sendToChat(
                agent.chatId,
                '/foo',
                sendId: 'app-62',
              ),
            );
            late SendFate fate;
            await looksUntil(() async {
              fate = await world.agents.sendOnce.fateOf('app-62');
              return fate.kind != SendFateKind.saved;
            }, what: 'what came of it');

            expect(fate.kind, SendFateKind.none);
          },
        );
      });

      group('Given an Antigravity chat checking the parser,', () {
        late PauseWorld world;
        late AgentView agent;

        setUp(() async {
          world = await server();
          agent = await antigravityIn(
            world,
            session: 's752-${clock.microsecondsSinceEpoch}',
            model: 'gemini-4-hydrogen',
            effort: 'low',
            state: 'idle',
          );
          await settled(world, agent, screen: antigravityScreen(''));
          clock = clock.add(const Duration(seconds: 2));
          await world.status(agent.id, 'working');
          await appendLines(transcriptOf(world, agent), [
            antigravityStep(
              2,
              'USER_INPUT',
              clock,
              content: 'Check the parser.',
            ),
          ]);
          await world.agents.until(
            agent.chatId,
            (record) =>
                record.liveTerminal?.begunAt ==
                DateTime.fromMillisecondsSinceEpoch(
                  clock.millisecondsSinceEpoch ~/ 1000 * 1000,
                  isUtc: true,
                ),
            timeout: hangAfter,
          );
        });

        test(
          'when you send "/copy" during the turn and the server restarts after the turn ends, '
          'then the chat shows "/copy" after the turn that finished.',
          () async {
            clock = clock.add(const Duration(seconds: 2));
            await sends(world, agent, '/copy', sendId: 'agy-copy');
            clock = clock.add(const Duration(seconds: 2));
            await appendLines(transcriptOf(world, agent), [
              antigravityStep(
                3,
                'PLANNER_RESPONSE',
                clock,
                content: 'It parses.',
                model: 'gemini-4-hydrogen-low',
              ),
            ]);
            await world.status(agent.id, 'idle');
            await world.close();

            final again = await server(after: world);
            await looksUntil(
              () => again.agents.sentLinesOf(agent.chatId).isNotEmpty,
              what: 'the command standing in the chat',
            );
            final page = await again.transcripts.page(agent.chatId);
            expect(
              [
                for (final item in page.items)
                  if (item.text != 'Ready?' && item.text != 'Ready.')
                    (item.text, item.sendId),
              ],
              [
                ('Check the parser.', null),
                ('It parses.', null),
                ('/copy', 'agy-copy'),
              ],
            );
          },
        );
      });

      group('Given a paused Codex chat,', () {
        late PauseWorld world;
        late AgentView agent;

        setUp(() async {
          world = await server();
          agent = await codexIn(
            world,
            session: 's752-${clock.microsecondsSinceEpoch}',
            state: 'idle',
          );
          await world.pauses.pause(agent.chatId);
        });

        test(
          'when you send it "/ps" and it comes back and runs it with no transcript line, '
          'then the chat shows "/ps" once, as your sent message.',
          () async {
            await look.run(
              () => world.agents.sendToChat(
                agent.chatId,
                '/ps',
                sendId: 'app-70',
              ),
            );
            final back = await world.readyResumed(agent);
            world.terminals.screens[back.id] = codexScreen('');
            await untilHeld(builder, agent.chatId, [('/ps', HeldState.typed)]);
            await looksUntil(
              () async => (await heldOnDisk(builder, agent.chatId)).isEmpty,
              what: 'its message no longer held',
            );
            final items = await yours(world, back);

            expect(
              [for (final item in items) (item.text, item.sendId, item.held)],
              [('/ps', 'app-70', false)],
            );
          },
        );
      });

      group(
        'Given a paused Codex chat, which keeps "/foo", no command of its own, in its box once it\'s back,',
        () {
          late PauseWorld world;
          late AgentView agent;

          setUp(() async {
            world = await server(
              pasteHold: const Duration(milliseconds: 600),
            );
            agent = await codexIn(
              world,
              session: 's853-${clock.microsecondsSinceEpoch}',
              state: 'idle',
            );
            await world.pauses.pause(agent.chatId);
            world.terminals.answeringSend = (terminal, text) =>
                world.terminals.screens[terminal] = codexScreen(text);
          });

          /// Sends it "/foo" with the id [sendId], and waits until hc typed it
          /// into its agent, back for it (mechanics only).
          Future<AgentView> sendsFoo(String sendId) async {
            await look.run(
              () => world.agents.sendToChat(
                agent.chatId,
                '/foo',
                sendId: sendId,
              ),
            );
            final back = await world.readyResumed(agent);
            await untilHeld(builder, agent.chatId, [
              ('/foo', HeldState.typed),
            ]);
            return back;
          }

          test(
            'when you send it "/foo", hc shows no screen while the server watches it go in, and then the server looks, '
            'then the app is told it wasn\'t sent.',
            () async {
              final screen = Completer<void>();
              final shown = world.terminals.answeringSend!;
              world.terminals.answeringSend = (terminal, text) {
                world.terminals.answeringRead = (_) => screen.future;
                return shown(terminal, text);
              };
              await sendsFoo('app-80');
              // Once the server watches it no more.
              await world.agents.sendOnce.fateOf('app-80');
              screen.complete();
              late SendFate fate;
              await looksUntil(() async {
                fate = await world.agents.sendOnce.fateOf('app-80');
                return fate.kind != SendFateKind.saved;
              }, what: 'what came of it');

              expect(fate.kind, SendFateKind.none);
            },
          );

          test(
            'when you send it "/foo", the server stops at once, and it starts again and looks, '
            'then the app is told it wasn\'t sent.',
            () async {
              await sendsFoo('app-81');
              await world.close();
              final again = await server(after: world);
              late SendFate fate;
              await looksUntil(() async {
                fate = await again.agents.sendOnce.fateOf('app-81');
                return fate.kind != SendFateKind.saved;
              }, what: 'what came of it');

              expect(fate.kind, SendFateKind.none);
            },
          );

          test(
            'when you send it "/foo", the server stops at once, and it starts again and looks, '
            'then no Enter is pressed on it.',
            () async {
              await sendsFoo('app-82');
              await world.close();
              final before = world.terminals.pressed.length;
              final again = await server(after: world);
              await looksUntil(
                () async =>
                    world.terminals.pressed.length > before ||
                    (await again.agents.sendOnce.fateOf('app-82')).kind !=
                        SendFateKind.saved,
                what: 'an Enter, or what came of it',
              );

              expect(world.terminals.pressed.skip(before), isEmpty);
            },
          );
        },
      );

      test(
        'Given a resting Codex chat whose box keeps Ruddr\'s own note "Main moved.", typed back into it as Up pulled it out of its queue, its Enter lost, '
        'when the server looks, '
        'then it presses that Enter.',
        () async {
          final world = await server(
            pasteHold: const Duration(milliseconds: 600),
          );
          final agent = await codexIn(
            world,
            session: 's853-${clock.microsecondsSinceEpoch}',
            state: 'idle',
          );
          final note = typedNote(['Main moved.']);
          world.terminals
            ..answeringSend = (terminal, text) {
              world.terminals.screens[terminal] = codexScreen(text);
            }
            // Refused as it's typed back, so it's held for the next rest.
            ..refuseSend = 'blocked';
          await world.agents.typeBack(agent.chatId, agent.id, [
            GoesBack(note),
          ]);
          world.terminals.refuseSend = null;
          await world.status(agent.id, 'working');
          await look.run(() => world.status(agent.id, 'idle'));
          await until(
            () => world.typedInto(agent.id).contains(note),
            what: 'the note typed',
          );
          await looksUntil(
            () => world.terminals.pressed.isNotEmpty,
            what: 'its Enter',
          );

          expect(world.terminals.pressed.toSet(), {'${agent.id} enter'});
        },
      );

      group(
        'Given a resting Codex chat whose box keeps what\'s typed into it, its Enter lost, until another comes,',
        () {
          late PauseWorld world;
          late AgentView agent;

          setUp(() async {
            world = await server();
            agent = await codexIn(
              world,
              session: 's853-${clock.microsecondsSinceEpoch}',
              state: 'idle',
            );
            world.terminals.answeringSend = (terminal, text) {
              world.terminals.screens[terminal] = codexScreen(text);
            };
          });

          test(
            'when another agent sends it "Merge it.", and the server starts again and looks, '
            'then it presses that Enter.',
            () async {
              await world.agents.sendToChat(
                agent.chatId,
                'Merge it.',
                caller: 't7',
              );
              await world.close();
              final again = await server(after: world);
              await looksUntil(
                () => again.terminals.pressed.isNotEmpty,
                what: 'its Enter',
              );

              expect(again.terminals.pressed.toSet(), {'${agent.id} enter'});
            },
          );

          test(
            'when Ruddr types what it\'s owed, "Main moved.", and looks, '
            'then it presses that Enter.',
            () async {
              await look.run(
                () => world.agents.typeFor(
                  agent.chatId,
                  typedNote(['Main moved.']),
                ),
              );
              await looksUntil(
                () => world.terminals.pressed.isNotEmpty,
                what: 'its Enter',
              );

              expect(world.terminals.pressed.toSet(), {'${agent.id} enter'});
            },
          );
        },
      );
    },
    rollbackDatabase: RollbackDatabase.disabled,
  );
}
