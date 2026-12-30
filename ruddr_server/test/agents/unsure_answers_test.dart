import 'package:ruddr_server/src/agents/agent_rows.dart';
import 'package:ruddr_server/src/agents/agent_service.dart' show GoesBack;
import 'package:ruddr_server/src/generated/protocol.dart';
import 'package:test/test.dart';

import '../chats/support/compaction_world.dart'
    show
        claudeCompaction,
        claudeEnqueue,
        claudePrompt,
        claudeReply,
        claudeTurnEnd;
import '../chats/support/held_sessions.dart';
import '../chats/support/pause_chats.dart' show noEarlierChats;
import '../chats/support/pause_world.dart';
import '../chats/support/pick_fixtures.dart';
import '../chats/support/relaunch_fixtures.dart';
import '../hc/support/unsure_answers.dart';
import '../hc/support/waits.dart';
import '../integration/test_tools/serverpod_test_tools.dart';
import '../transcripts/support/fixtures.dart';
import 'support/held_messages.dart';
import 'support/pull_world.dart' show claudeScreen;
import 'support/timer_gate.dart';

/// Another agent's "Merge it.", as it's typed into the agent it's for.
const mail = '<hc from="t7">Merge it.</hc>';

/// A note of the server's, as it's typed.
const note = '<ruddr-watch>\nKeep the plan.\n</ruddr-watch>';

/// Your question on a block of its state, as it's typed.
const question =
    '<ruddr-watch>\ns24 question q1 · “How far is the review?”\n</ruddr-watch>';

/// Claude's Haiku and Opus, at low and high.
const listed = '''
claude:
  models:
    Haiku: claude-haiku-5-5
    Opus: claude-opus-5-5
  efforts: [low, high]
''';

/// Words hc may have typed (S750; startup.md): on a slow disk it types them
/// and answers that it "may already have completed", as its registry's write
/// takes too long, or answers so with nothing typed. Neither is a yes or a
/// no: they're on their way until their agent's transcript shows them, and
/// only those its transcript and its box show aren't there go in again. The
/// same for each kind the server types, and across a restart.
void main() {
  withServerpod(
    'Words hc may have typed',
    (builder, _) {
      // The server's clock, which the test moves, and what holds its next
      // look for words with no sure answer until the test lets it go.
      late DateTime clock;
      late TimerGate look;
      // The agents' own writes, which a test holds.
      late HeldSessions writes;

      setUp(() async {
        clock = DateTime.now();
        // The look let go is this scenario's alone.
        await noEarlierChats(builder);
      });

      /// Starts a server, on [after]'s hc when given, as a restart does.
      Future<PauseWorld> server({PauseWorld? after}) {
        look = TimerGate(const Duration(hours: 3));
        writes = HeldSessions(builder);
        addTearDown(writes.release);
        return look.run(
          () => PauseWorld.start(
            builder,
            agentSessions: writes.call,
            core: after?.core,
            terminals: after?.terminals,
            now: () => clock,
            settleAfter: look.delay,
          ),
        );
      }

      /// Adds the turn that [words] began to [agent]'s transcript, whole
      /// (mechanics only).
      Future<void> writesTurn(
        PauseWorld world,
        AgentView agent,
        String words,
      ) async {
        final at = DateTime.now().toUtc();
        final id = '${at.microsecondsSinceEpoch}';
        await appendLines(transcriptOf(world, agent), [
          claudePrompt('p$id', words, at),
          claudeReply('r$id', 'Done.', at, tokens: 41000),
          claudeTurnEnd('e$id', at),
        ]);
      }

      /// Has [agent] take [words] into a turn, to its end: hc tells it
      /// working, its transcript writes the turn, and hc tells it idle
      /// (mechanics only).
      Future<void> takes(
        PauseWorld world,
        AgentView agent,
        String words,
      ) async {
        await world.status(agent.id, 'working');
        await writesTurn(world, agent, words);
        await world.status(agent.id, 'idle');
      }

      /// Has [agent] take [words] at once, and holds the server's write of its
      /// record that says so, once it's on disk (mechanics only).
      Future<void> takesUnkept(
        PauseWorld world,
        AgentView agent,
        String words,
      ) async {
        writes.holdAnswer(
          (answer) =>
              answer is Chat &&
              (AgentRows.storedOf(
                    answer,
                  )?.asks.any((ask) => ask.takenAt != null) ??
                  false),
        );
        await writesTurn(world, agent, words);
        await untilDone(writes.held, 'its line written in its record');
      }

      /// Has [agent] work and rest five seconds on, as hc tells it, none of
      /// it in its transcript yet, as on a slow disk (mechanics only).
      Future<void> worksUnwritten(PauseWorld world, AgentView agent) async {
        clock = clock.add(const Duration(seconds: 5));
        await world.status(agent.id, 'working');
        await world.status(agent.id, 'idle');
      }

      /// Sends [agent] your "Merge it." with the id [sendId], and gives what the
      /// send fails with, if it does: the app shows it on its way from then
      /// (mechanics only).
      Future<AgentErrorKind?> sendsYours(
        PauseWorld world,
        AgentView agent, {
        required String sendId,
      }) async {
        try {
          await look.run(
            () => world.agents.sendToChat(
              agent.chatId,
              'Merge it.',
              sendId: sendId,
            ),
          );
          return null;
        } on AgentException catch (error) {
          return error.kind;
        }
      }

      /// Lets the server's look go, once it waits for its time, [later] by the
      /// clock (mechanics only).
      Future<void> looks({Duration later = Duration.zero}) async {
        await until(() => look.pending, what: 'its look for the words');
        clock = clock.add(later);
        look.fire();
      }

      group('Given an idle Claude chat, its box empty,', () {
        late PauseWorld world;
        late AgentView agent;
        late List<String> typed;

        setUp(() async {
          world = await server();
          agent = await claudeIn(
            world,
            session: 's750-${clock.microsecondsSinceEpoch}',
            state: 'idle',
          );
          world.terminals.screens[agent.id] = claudeScreen('');
          typed = typedBy(world.terminals);
        });

        group(
          'when another agent sends it "Merge it.", which hc types and can\'t tell of,',
          () {
            late bool waits;

            setUp(() async {
              nextUnsure(world.core, typing, does: true);
              waits = await look.run(
                () => world.agents.sendToChat(
                  agent.chatId,
                  'Merge it.',
                  caller: 't7',
                ),
              );
            });

            test('then its sender is told that it waits.', () {
              expect(waits, isTrue);
            });

            test('then the chat shows it, on its way.', () {
              expect(
                [
                  for (final item in world.agents.heldOf(agent.chatId))
                    item.text,
                ],
                ['Merge it.'],
              );
            });
          },
        );

        test(
          'when another agent sends it "Merge it.", which hc types and can\'t tell of, and Claude answers it, '
          'then it went in once.',
          () async {
            nextUnsure(world.core, typing, does: true);
            await look.run(
              () => world.agents.sendToChat(
                agent.chatId,
                'Merge it.',
                caller: 't7',
              ),
            );
            await takes(world, agent, mail);
            await untilHeld(builder, agent.chatId, []);

            expect(typed, [mail]);
          },
        );

        test(
          'when another agent sends it "Merge it.", which hc types and can\'t tell of, and Claude works on it and rests, its transcript written only after the server looked, '
          'then it went in once.',
          () async {
            nextUnsure(world.core, typing, does: true);
            await look.run(
              () => world.agents.sendToChat(
                agent.chatId,
                'Merge it.',
                caller: 't7',
              ),
            );
            await worksUnwritten(world, agent);
            await looks();
            await until(() => look.pending, what: 'its next look');
            await writesTurn(world, agent, mail);
            await untilHeld(builder, agent.chatId, []);

            expect(typed, [mail]);
          },
        );

        test(
          'when another agent sends it "Merge it.", which hc types and can\'t tell of, and Claude works on it and rests, and the server starts again and looks, its transcript written only after, '
          'then it went in once.',
          () async {
            nextUnsure(world.core, typing, does: true);
            await look.run(
              () => world.agents.sendToChat(
                agent.chatId,
                'Merge it.',
                caller: 't7',
              ),
            );
            await worksUnwritten(world, agent);
            await world.close();
            await server(after: world);
            await looks();
            await until(() => look.pending, what: 'its next look');
            await writesTurn(world, agent, mail);
            await untilHeld(builder, agent.chatId, []);

            expect(typed, [mail]);
          },
        );

        test(
          'when another agent sends it "Merge it.", which hc can\'t tell of and never typed, and the server looks for it, '
          'then it goes in, once.',
          () async {
            nextUnsure(world.core, typing, does: false);
            await look.run(
              () => world.agents.sendToChat(
                agent.chatId,
                'Merge it.',
                caller: 't7',
              ),
            );
            await looks();
            await until(() => typed.isNotEmpty, what: 'the mail typed');
            await takes(world, agent, mail);
            await untilHeld(builder, agent.chatId, []);

            expect(typed, [mail]);
          },
        );

        test(
          'when another agent sends it "Merge it.", which hc types into its box and can\'t tell of, its Enter lost, and the server looks for it, '
          'then its Enter alone goes in.',
          () async {
            nextUnsure(world.core, typing, does: true);
            await look.run(
              () => world.agents.sendToChat(
                agent.chatId,
                'Merge it.',
                caller: 't7',
              ),
            );
            world.terminals.screens[agent.id] = claudeScreen(mail);
            await looks();
            await until(
              () => world.terminals.pressed.isNotEmpty,
              what: 'its Enter pressed',
            );

            expect(
              [...typed, ...world.terminals.pressed],
              [mail, '${agent.id} enter'],
            );
          },
        );

        test(
          'when another agent sends it "Merge it.", which hc types and can\'t tell of, and the server starts again, Claude having answered it meanwhile, '
          'then it went in once.',
          () async {
            nextUnsure(world.core, typing, does: true);
            await look.run(
              () => world.agents.sendToChat(
                agent.chatId,
                'Merge it.',
                caller: 't7',
              ),
            );
            await world.close();
            await writesTurn(world, agent, mail);
            await server(after: world);
            await looks();
            await untilHeld(builder, agent.chatId, []);

            expect(typed, [mail]);
          },
        );

        test(
          'when another agent sends it "Merge it.", which hc can\'t tell of and never typed, and the server starts again and looks for it, '
          'then it goes in, once.',
          () async {
            nextUnsure(world.core, typing, does: false);
            await look.run(
              () => world.agents.sendToChat(
                agent.chatId,
                'Merge it.',
                caller: 't7',
              ),
            );
            await world.close();
            await server(after: world);
            await looks();
            await until(() => typed.isNotEmpty, what: 'the mail typed');

            expect(typed, [mail]);
          },
        );

        test(
          'when you send it "Merge it.", which fails as hc can\'t tell of it and never typed it, and the server looks for it, '
          'then it goes in, once.',
          () async {
            nextUnsure(world.core, typing, does: false);
            final failed = await sendsYours(
              world,
              agent,
              sendId: 's853-again-${agent.chatId}',
            );
            await looks(later: look.delay);
            await until(() => typed.isNotEmpty, what: 'your message typed');
            await takes(world, agent, 'Merge it.');
            await untilHeld(builder, agent.chatId, []);

            expect(
              [failed, ...typed],
              [AgentErrorKind.unavailable, 'Merge it.'],
            );
          },
        );

        test(
          'when you send it "Merge it.", which fails as hc types it and can\'t tell of it, and Claude works on it and rests, its transcript written only after the server looked, '
          'then it went in once.',
          () async {
            nextUnsure(world.core, typing, does: true);
            final failed = await sendsYours(
              world,
              agent,
              sendId: 's853-late-${agent.chatId}',
            );
            await worksUnwritten(world, agent);
            await looks();
            await until(() => look.pending, what: 'its next look');
            await writesTurn(world, agent, 'Merge it.');
            await world.agents.until(
              agent.chatId,
              (record) => record.liveAsks.every((it) => it.takenAt != null),
              timeout: hangAfter,
            );

            expect(
              [failed, ...typed],
              [AgentErrorKind.unavailable, 'Merge it.'],
            );
          },
        );

        test(
          'when you send it "Merge it.", which fails as hc types it and can\'t tell of it, the server looks for it, and Claude\'s line of it comes as the server writes it down to go in again, '
          'then it went in once (S1002).',
          () async {
            nextUnsure(world.core, typing, does: true);
            final failed = await sendsYours(
              world,
              agent,
              sendId: 's1002-again-${agent.chatId}',
            );
            writes.holdAnswer((answer) => answer is HeldMessage);
            await looks(later: look.delay);
            await untilDone(writes.held, 'your message written down');
            await writesTurn(world, agent, 'Merge it.');
            await world.agents.until(
              agent.chatId,
              (record) => record.asks.any((ask) => ask.takenAt != null),
              timeout: hangAfter,
            );
            writes.release();
            await untilHeld(builder, agent.chatId, []);

            expect(
              [failed, ...typed],
              [AgentErrorKind.unavailable, 'Merge it.'],
            );
          },
        );

        test(
          'when you send it "Merge it.", which fails as hc types it and can\'t tell of it, the server looks for it, and Claude, at work by then, queues it as the server writes it down to go in again, '
          'then it went in once (S1002).',
          () async {
            nextUnsure(world.core, typing, does: true);
            final failed = await sendsYours(
              world,
              agent,
              sendId: 's1002-queued-${agent.chatId}',
            );
            writes.holdAnswer((answer) => answer is HeldMessage);
            await looks(later: look.delay);
            await untilDone(writes.held, 'your message written down');
            await world.status(agent.id, 'working');
            await appendLines(transcriptOf(world, agent), [
              claudeEnqueue('Merge it.', DateTime.now().toUtc()),
            ]);
            await until(
              () => world.agents
                  .recordOf(agent.chatId)!
                  .liveAsks
                  .any((ask) => ask.waiting),
              what: 'your message read in Claude\'s queue',
            );
            writes.release();
            await untilHeld(builder, agent.chatId, []);
            await takes(world, agent, 'Merge it.');
            await world.agents.until(
              agent.chatId,
              (record) => record.asks.any((ask) => ask.takenAt != null),
              timeout: hangAfter,
            );

            expect(
              [failed, ...typed],
              [AgentErrorKind.unavailable, 'Merge it.'],
            );
          },
        );

        test(
          'when a note of the server\'s, "Keep the plan.", goes to it, which hc types and can\'t tell of, '
          'then the chat shows none of it.',
          () async {
            nextUnsure(world.core, typing, does: true);
            await look.run(() => world.agents.typeFor(agent.chatId, note));

            expect(world.agents.heldOf(agent.chatId), isEmpty);
          },
        );

        test(
          'when a note of the server\'s, "Keep the plan.", goes to it, which hc types and can\'t tell of, and Claude takes it, '
          'then it went in once.',
          () async {
            nextUnsure(world.core, typing, does: true);
            await look.run(() => world.agents.typeFor(agent.chatId, note));
            await takes(world, agent, note);
            await untilHeld(builder, agent.chatId, []);

            expect(typed, [note]);
          },
        );

        test(
          'when a note of the server\'s, "Keep the plan.", goes to it, which hc types and can\'t tell of, Claude having answered it before hc says so, the server still writing that down, '
          'then it went in once (S1002).',
          () async {
            nextUnsure(
              world.core,
              typing,
              does: true,
              once: () => takesUnkept(world, agent, note),
            );
            await look.run(() => world.agents.typeFor(agent.chatId, note));
            writes.release();
            await untilHeld(builder, agent.chatId, []);

            expect(typed, [note]);
          },
        );

        test(
          'when a note of the server\'s, "Keep the plan.", goes to it, which hc types and can\'t tell of, and Claude answers it while the server still keeps it, '
          'then it went in once.',
          () async {
            nextUnsure(world.core, typing, does: true);
            writes.holdAnswer((answer) => answer is HeldMessage);
            final noted = look.run(
              () => world.agents.typeFor(agent.chatId, note),
            );
            await untilDone(writes.held, 'the note\'s row written');
            await takes(world, agent, note);
            await rowRead(
              world.list,
              agent.chatId,
              (row) => row.line?.text == 'Done.',
            );
            writes.release();
            await noted;
            await untilHeld(builder, agent.chatId, []);

            expect(typed, [note]);
          },
        );

        test(
          'when a note of the server\'s, "Keep the plan.", goes to it, which hc types and can\'t tell of, and Claude, at work by then, queues it while the server still keeps it, '
          'then it went in once.',
          () async {
            nextUnsure(world.core, typing, does: true);
            writes.holdAnswer((answer) => answer is HeldMessage);
            final noted = look.run(
              () => world.agents.typeFor(agent.chatId, note),
            );
            await untilDone(writes.held, 'the note\'s row written');
            await world.status(agent.id, 'working');
            await appendLines(transcriptOf(world, agent), [
              claudeEnqueue(note, DateTime.now().toUtc()),
            ]);
            await until(
              () => world.agents
                  .recordOf(agent.chatId)!
                  .liveAsks
                  .any((ask) => ask.waiting),
              what: 'the note read in Claude\'s queue',
            );
            writes.release();
            await noted;
            await untilHeld(builder, agent.chatId, []);

            expect(typed, [note]);
          },
        );

        test(
          'when a note of the server\'s, "Keep the plan.", goes to it, which hc types and can\'t tell of, and Claude works on it and rests, its transcript written only then, '
          'then the server\'s next note, "Build passed.", goes in after it, with no look for the first.',
          () async {
            nextUnsure(world.core, typing, does: true);
            await look.run(() => world.agents.typeFor(agent.chatId, note));
            await worksUnwritten(world, agent);
            await writesTurn(world, agent, note);
            await until(
              () => world.agents.takesTyping(agent.chatId),
              what: 'Claude taking the next',
            );
            await world.agents.typeFor(agent.chatId, 'Build passed.');

            expect(typed, [note, 'Build passed.']);
          },
        );

        test(
          'when two agents send it "Merge it." and "Fix the typo.", the first of which hc types and can\'t tell of, and Claude works on that one and rests, its transcript written only then, '
          'then the second goes in after it, with no look for the first.',
          () async {
            nextUnsure(world.core, typing, does: true);
            await look.run(() async {
              await world.agents.sendToChat(
                agent.chatId,
                'Merge it.',
                caller: 't7',
              );
              await world.agents.sendToChat(
                agent.chatId,
                'Fix the typo.',
                caller: 't8',
              );
            });
            await worksUnwritten(world, agent);
            await writesTurn(world, agent, mail);
            await until(() => typed.length > 1, what: 'the second typed');

            expect(typed, [mail, '<hc from="t8">Fix the typo.</hc>']);
          },
        );

        test(
          'when three agents send it "Merge it.", "Fix the typo." and "Run the tests.", hc can\'t tell of the first two, and Claude\'s transcript shows the second before hc says so, '
          'then the third goes in after them.',
          () async {
            nextUnsure(world.core, typing, does: true);
            await look.run(() async {
              for (final (caller, words) in [
                ('t7', 'Merge it.'),
                ('t8', 'Fix the typo.'),
                ('t9', 'Run the tests.'),
              ]) {
                await world.agents.sendToChat(
                  agent.chatId,
                  words,
                  caller: caller,
                );
              }
            });
            const second = '<hc from="t8">Fix the typo.</hc>';
            const third = '<hc from="t9">Run the tests.</hc>';
            nextUnsure(
              world.core,
              typing,
              does: true,
              once: () async {
                await writesTurn(world, agent, second);
                await until(
                  () async =>
                      (await heldOnDisk(builder, agent.chatId)).length == 1,
                  what: 'the third alone held',
                );
              },
            );
            await worksUnwritten(world, agent);
            await writesTurn(world, agent, mail);
            await until(() => typed.length > 2, what: 'the third typed');

            expect(typed, [mail, second, third]);
          },
        );

        test(
          'when a note of the server\'s, "Keep the plan.", goes to it, which hc can\'t tell of and never typed, and the server looks for it, '
          'then it goes in, once.',
          () async {
            nextUnsure(world.core, typing, does: false);
            await look.run(() => world.agents.typeFor(agent.chatId, note));
            await looks();
            await until(() => typed.isNotEmpty, what: 'the note typed');
            await takes(world, agent, note);
            await untilHeld(builder, agent.chatId, []);

            expect(typed, [note]);
          },
        );

        test(
          'when a note of the server\'s, "Keep the plan.", goes to it, which hc can\'t tell of and never typed, Claude answers "Fix the typo.", typed in its terminal by hand, and the server looks for the note, '
          'then it goes in, once.',
          () async {
            nextUnsure(world.core, typing, does: false);
            await look.run(() => world.agents.typeFor(agent.chatId, note));
            await takes(world, agent, 'Fix the typo.');
            await world.agents.until(
              agent.chatId,
              (record) =>
                  record.liveTerminal?.begunIn != null &&
                  !record.liveTerminal!.turnOpen,
              timeout: hangAfter,
            );
            await looks();
            await until(() => typed.isNotEmpty, what: 'the note typed');
            await takes(world, agent, note);
            await untilHeld(builder, agent.chatId, []);

            expect(typed, [note]);
          },
        );

        test(
          'when a note of the server\'s, "Keep the plan.", goes to it, which hc can\'t tell of and never typed, and the server starts again and looks for it, '
          'then it goes in, once.',
          () async {
            nextUnsure(world.core, typing, does: false);
            await look.run(() => world.agents.typeFor(agent.chatId, note));
            await world.close();
            await server(after: world);
            await looks();
            await until(() => typed.isNotEmpty, what: 'the note typed');

            expect(typed, [note]);
          },
        );

        test(
          'when "Also the tests.", pulled back from its queue, is typed back into it, which hc types and can\'t tell of, and Claude takes it, '
          'then it went back once.',
          () async {
            nextUnsure(world.core, typing, does: true);
            await look.run(
              () => world.agents.typeBack(agent.chatId, agent.id, [
                GoesBack('Also the tests.'),
              ]),
            );
            await takes(world, agent, 'Also the tests.');
            await untilHeld(builder, agent.chatId, []);

            expect(typed, ['Also the tests.']);
          },
        );

        test(
          'when "Also the tests.", pulled back from its queue, is typed back into it, which hc types and can\'t tell of, Claude having taken it before hc says so, the server still writing that down, '
          'then it went back once (S1002).',
          () async {
            nextUnsure(
              world.core,
              typing,
              does: true,
              once: () => takesUnkept(world, agent, 'Also the tests.'),
            );
            await look.run(
              () => world.agents.typeBack(agent.chatId, agent.id, [
                GoesBack('Also the tests.'),
              ]),
            );
            writes.release();
            await untilHeld(builder, agent.chatId, []);

            expect(typed, ['Also the tests.']);
          },
        );

        test(
          'when "Also the tests.", pulled back from its queue, is typed back into it, which hc can\'t tell of and never typed, and the server looks for it, '
          'then it goes back, once.',
          () async {
            nextUnsure(world.core, typing, does: false);
            await look.run(
              () => world.agents.typeBack(agent.chatId, agent.id, [
                GoesBack('Also the tests.'),
              ]),
            );
            await looks();
            await until(() => typed.isNotEmpty, what: 'the message typed back');
            await takes(world, agent, 'Also the tests.');
            await untilHeld(builder, agent.chatId, []);

            expect(typed, ['Also the tests.']);
          },
        );

        test(
          'when a note of the server\'s, "Keep the plan.", goes to it, which hc types and can\'t tell of, and Claude works on it and rests, its transcript written only after the server looked, '
          'then it went in once.',
          () async {
            nextUnsure(world.core, typing, does: true);
            await look.run(() => world.agents.typeFor(agent.chatId, note));
            await worksUnwritten(world, agent);
            await looks();
            await until(() => look.pending, what: 'its next look');
            await writesTurn(world, agent, note);
            await untilHeld(builder, agent.chatId, []);

            expect(typed, [note]);
          },
        );

        test(
          'when a note of the server\'s, "Keep the plan.", goes to it, which hc types and can\'t tell of, and Claude works on it and rests, and the server starts again and looks, its transcript written only after, '
          'then it went in once.',
          () async {
            nextUnsure(world.core, typing, does: true);
            await look.run(() => world.agents.typeFor(agent.chatId, note));
            await worksUnwritten(world, agent);
            await world.close();
            await server(after: world);
            await looks();
            await until(() => look.pending, what: 'its next look');
            await writesTurn(world, agent, note);
            await untilHeld(builder, agent.chatId, []);

            expect(typed, [note]);
          },
        );

        test(
          'when a note of the server\'s, "Keep the plan.", goes to it, which hc types and can\'t tell of, and the server starts again while Claude works on it and looks as it rests, its transcript written only after, '
          'then it went in once.',
          () async {
            nextUnsure(world.core, typing, does: true);
            await look.run(() => world.agents.typeFor(agent.chatId, note));
            await world.close();
            world.terminals.status(agent.id, 'working');
            final again = await server(after: world);
            await again.agents.until(
              agent.chatId,
              (record) => record.liveTerminal?.status == AgentState.working,
              timeout: hangAfter,
            );
            await again.status(agent.id, 'idle');
            await looks();
            await until(() => look.pending, what: 'its next look');
            await writesTurn(world, agent, note);
            await untilHeld(builder, agent.chatId, []);

            expect(typed, [note]);
          },
        );

        test(
          'when your question "How far is the review?" on its s24 goes to it, which hc types and can\'t tell of, and Claude works on it and rests, its transcript written only after the server looked, '
          'then it went in once.',
          () async {
            nextUnsure(world.core, typing, does: true);
            await look.run(
              () => world.agents.typeFor(agent.chatId, question, yours: true),
            );
            await worksUnwritten(world, agent);
            await looks();
            await until(() => look.pending, what: 'its next look');
            await writesTurn(world, agent, question);
            await untilHeld(builder, agent.chatId, []);

            expect(typed, [question]);
          },
        );

        test(
          'when your question "How far is the review?" on its s24 goes to it, which hc types and can\'t tell of, and Claude works on it and rests, and the server starts again and looks, its transcript written only after, '
          'then it went in once.',
          () async {
            nextUnsure(world.core, typing, does: true);
            await look.run(
              () => world.agents.typeFor(agent.chatId, question, yours: true),
            );
            await worksUnwritten(world, agent);
            await world.close();
            await server(after: world);
            await looks();
            await until(() => look.pending, what: 'its next look');
            await writesTurn(world, agent, question);
            await untilHeld(builder, agent.chatId, []);

            expect(typed, [question]);
          },
        );

        test(
          'when "Also the tests.", pulled back from its queue, is typed back into it, which hc types and can\'t tell of, and Claude works on it and rests, its transcript written only after the server looked, '
          'then it went back once.',
          () async {
            nextUnsure(world.core, typing, does: true);
            await look.run(
              () => world.agents.typeBack(agent.chatId, agent.id, [
                GoesBack('Also the tests.'),
              ]),
            );
            await worksUnwritten(world, agent);
            await looks();
            await until(() => look.pending, what: 'its next look');
            await writesTurn(world, agent, 'Also the tests.');
            await untilHeld(builder, agent.chatId, []);

            expect(typed, ['Also the tests.']);
          },
        );

        test(
          'when "Also the tests.", pulled back from its queue, is typed back into it, which hc types and can\'t tell of, and Claude works on it and rests, and the server starts again and looks, its transcript written only after, '
          'then it went back once.',
          () async {
            nextUnsure(world.core, typing, does: true);
            await look.run(
              () => world.agents.typeBack(agent.chatId, agent.id, [
                GoesBack('Also the tests.'),
              ]),
            );
            await worksUnwritten(world, agent);
            await world.close();
            await server(after: world);
            await looks();
            await until(() => look.pending, what: 'its next look');
            await writesTurn(world, agent, 'Also the tests.');
            await untilHeld(builder, agent.chatId, []);

            expect(typed, ['Also the tests.']);
          },
        );

        test(
          'when another agent sends it "Merge it.", which hc types and can\'t tell of, the end of the turn before comes in its transcript, and Claude works on it and rests, its transcript written only after the server looked, '
          'then it went in once.',
          () async {
            nextUnsure(world.core, typing, does: true);
            await look.run(
              () => world.agents.sendToChat(
                agent.chatId,
                'Merge it.',
                caller: 't7',
              ),
            );
            final before = DateTime.now().toUtc();
            await appendLines(transcriptOf(world, agent), [
              claudeReply('before', 'Before.', before, tokens: 41000),
              claudeTurnEnd('before-end', before),
            ]);
            await world.agents.until(
              agent.chatId,
              (record) => record.liveTerminal?.endedIn != null,
              timeout: hangAfter,
            );
            await worksUnwritten(world, agent);
            await looks();
            await until(() => look.pending, what: 'its next look');
            await writesTurn(world, agent, mail);
            await untilHeld(builder, agent.chatId, []);

            expect(typed, [mail]);
          },
        );

        test(
          'when you compact it, hc types /compact and can\'t tell of it, and Claude compacts and rests, its line written only after the server looked, '
          'then /compact went in once.',
          () async {
            nextUnsure(world.core, typing, does: true);
            await look.run(() => world.compactor.compact(agent.chatId));
            await until(() => typed.isNotEmpty, what: '/compact typed');
            await worksUnwritten(world, agent);
            await looks();
            await until(() => look.pending, what: 'its next look');
            await appendLines(transcriptOf(world, agent), [
              claudeCompaction(
                'compacted',
                clock.toUtc(),
                trigger: 'manual',
                before: 40000,
                after: 8000,
              ),
            ]);
            await rowRead(
              world.list,
              agent.chatId,
              (row) => row.contextTokens == 8000,
              what: 'its row to read the compaction',
            );
            await world.agents.until(
              agent.chatId,
              (record) => !record.compactions.any((it) => it.open),
              timeout: hangAfter,
            );

            expect(typed, ['/compact']);
          },
        );

        test(
          'when you compact it, hc can\'t tell of /compact and never typed it, and the server looks for it, '
          'then /compact goes in, once.',
          () async {
            nextUnsure(world.core, typing, does: false);
            await look.run(() => world.compactor.compact(agent.chatId));
            await looks();
            await until(() => typed.isNotEmpty, what: '/compact typed');

            expect(typed, ['/compact']);
          },
        );

        test(
          'when you compact it, hc can\'t tell of /compact and never typed it, Claude stops on an error, and the server looks for it, '
          'then /compact goes in once Claude rests, with no look more.',
          () async {
            nextUnsure(world.core, typing, does: false);
            await look.run(() => world.compactor.compact(agent.chatId));
            await world.status(agent.id, 'error');
            await looks();
            await world.agents.until(
              agent.chatId,
              (record) => !record.compactions.any((it) => it.handed),
              timeout: hangAfter,
            );
            await world.status(agent.id, 'idle');
            await until(() => typed.isNotEmpty, what: '/compact typed');

            expect(typed, ['/compact']);
          },
        );
      });

      group(
        'Given a Claude chat at work on "Check the build.", its box empty,',
        () {
          late PauseWorld world;
          late AgentView agent;
          late List<String> typed;

          setUp(() async {
            world = await server();
            agent = await claudeIn(
              world,
              session: 's750-${clock.microsecondsSinceEpoch}',
              state: 'idle',
            );
            world.terminals.screens[agent.id] = claudeScreen('');
            await world.status(agent.id, 'working');
            await appendLines(transcriptOf(world, agent), [
              claudePrompt('build', 'Check the build.', DateTime.now().toUtc()),
            ]);
            await world.agents.until(
              agent.chatId,
              (record) => record.liveTerminal?.begunIn != null,
              timeout: hangAfter,
            );
            typed = typedBy(world.terminals);
          });

          test(
            'when another agent sends it "Merge it.", hc\'s connection ends before a word of it, an Allow? stops its turn, and it goes on and ends, '
            'then "Merge it." goes in, once.',
            () async {
              nextCutOff(world.core, world.terminals, does: false);
              await look.run(
                () => world.agents.sendToChat(
                  agent.chatId,
                  'Merge it.',
                  caller: 't7',
                ),
              );
              await world.status(agent.id, 'blocked');
              await world.status(agent.id, 'working');
              final end = DateTime.now().toUtc();
              await appendLines(transcriptOf(world, agent), [
                claudeReply('built', 'It builds.', end, tokens: 41000),
                claudeTurnEnd('built-end', end),
              ]);
              await world.agents.until(
                agent.chatId,
                (record) => !(record.liveTerminal?.turnOpen ?? true),
                timeout: hangAfter,
              );
              await world.status(agent.id, 'idle');
              await looks();
              await until(() => typed.isNotEmpty, what: 'the mail typed');

              expect(typed, [mail]);
            },
          );

          test(
            'when another agent sends it "Merge it.", hc\'s connection ends before a word of it, its turn ends, and the server looks for it, '
            'then it goes in, once.',
            () async {
              nextCutOff(world.core, world.terminals, does: false);
              await look.run(
                () => world.agents.sendToChat(
                  agent.chatId,
                  'Merge it.',
                  caller: 't7',
                ),
              );
              final end = DateTime.now().toUtc();
              await appendLines(transcriptOf(world, agent), [
                claudeReply('built', 'It builds.', end, tokens: 41000),
                claudeTurnEnd('built-end', end),
              ]);
              await world.agents.until(
                agent.chatId,
                (record) => !(record.liveTerminal?.turnOpen ?? true),
                timeout: hangAfter,
              );
              await world.status(agent.id, 'idle');
              await looks();
              await until(() => typed.isNotEmpty, what: 'the mail typed');

              expect(typed, [mail]);
            },
          );

          test(
            'when its turn ends in its transcript, another agent sends it "Merge it." before hc tells it rests, hc\'s connection ends before a word of it, and the server looks for it, '
            'then it goes in, once.',
            () async {
              final end = DateTime.now().toUtc();
              await appendLines(transcriptOf(world, agent), [
                claudeReply('built', 'It builds.', end, tokens: 41000),
                claudeTurnEnd('built-end', end),
              ]);
              await world.agents.until(
                agent.chatId,
                (record) => !(record.liveTerminal?.turnOpen ?? true),
                timeout: hangAfter,
              );
              nextCutOff(world.core, world.terminals, does: false);
              await look.run(
                () => world.agents.sendToChat(
                  agent.chatId,
                  'Merge it.',
                  caller: 't7',
                ),
              );
              await world.status(agent.id, 'idle');
              await looks();
              await until(() => typed.isNotEmpty, what: 'the mail typed');

              expect(typed, [mail]);
            },
          );

          test(
            'when another agent sends it "Merge it.", hc\'s connection ends as it\'s typed, and Claude ends its turn, works on it and rests, all of it written only after the server looked, '
            'then it went in once.',
            () async {
              nextCutOff(world.core, world.terminals, does: true);
              await look.run(
                () => world.agents.sendToChat(
                  agent.chatId,
                  'Merge it.',
                  caller: 't7',
                ),
              );
              await world.status(agent.id, 'idle');
              await looks();
              await until(() => look.pending, what: 'its next look');
              final end = DateTime.now().toUtc();
              await appendLines(transcriptOf(world, agent), [
                claudeReply('built', 'It builds.', end, tokens: 41000),
                claudeTurnEnd('built-end', end),
              ]);
              await writesTurn(world, agent, mail);
              await untilHeld(builder, agent.chatId, []);

              expect(typed, [mail]);
            },
          );

          /// Has [agent] ask for a permission as each of [asking] comes into
          /// its box (mechanics only).
          void asksOn(List<String> asking) {
            world.terminals.onPaste = (terminal, words) {
              if (!asking.contains(words)) return;
              world.terminals.status(terminal, 'blocked', kind: 'permission');
            };
          }

          /// Ends the build's turn in its transcript, then adds that of each
          /// of [taken], whole (mechanics only).
          Future<void> writesAfterBuild(List<String> taken) async {
            final end = DateTime.now().toUtc();
            await appendLines(transcriptOf(world, agent), [
              claudeReply('built', 'It builds.', end, tokens: 41000),
              claudeTurnEnd('built-end', end),
            ]);
            for (final words in taken) {
              await writesTurn(world, agent, words);
            }
          }

          test(
            'when three agents send it "Run the tests.", "Merge it." and "Fix the typo.", it asks for a permission as each of the first two comes into its box, hc\'s connection ends as the second\'s Enter goes in, and Claude works on both and rests, its transcript written only then, '
            'then the third goes in after them, with no look for either.',
            () async {
              const tests = '<hc from="t9">Run the tests.</hc>';
              asksOn([tests, mail]);
              await look.run(() async {
                for (final (caller, words) in [
                  ('t9', 'Run the tests.'),
                  ('t7', 'Merge it.'),
                  ('t8', 'Fix the typo.'),
                ]) {
                  await world.agents.sendToChat(
                    agent.chatId,
                    words,
                    caller: caller,
                  );
                }
              });
              await untilHeld(builder, agent.chatId, [
                ('Run the tests.', HeldState.inBox),
                ('Merge it.', HeldState.waiting),
                ('Fix the typo.', HeldState.waiting),
              ]);
              await world.status(agent.id, 'working');
              await untilHeld(builder, agent.chatId, [
                ('Run the tests.', HeldState.typed),
                ('Merge it.', HeldState.inBox),
                ('Fix the typo.', HeldState.waiting),
              ]);
              nextCutOff(world.core, world.terminals, does: true);
              await world.status(agent.id, 'working');
              await until(() => typed.length > 1, what: 'the second\'s Enter');
              await worksUnwritten(world, agent);
              await writesAfterBuild([tests, mail]);
              await until(() => typed.length > 2, what: 'the third typed');

              expect(typed, [tests, mail, '<hc from="t8">Fix the typo.</hc>']);
            },
          );

          test(
            'when two agents send it "Merge it." and "Fix the typo.", it asks for a permission as the first comes into its box, and Claude works on that one and rests, its transcript written, before hc\'s connection ends with no answer to its Enter, '
            'then the second goes in after it, with no look for the first.',
            () async {
              asksOn([mail]);
              await look.run(() async {
                await world.agents.sendToChat(
                  agent.chatId,
                  'Merge it.',
                  caller: 't7',
                );
                await world.agents.sendToChat(
                  agent.chatId,
                  'Fix the typo.',
                  caller: 't8',
                );
              });
              await untilHeld(builder, agent.chatId, [
                ('Merge it.', HeldState.inBox),
                ('Fix the typo.', HeldState.waiting),
              ]);
              nextCutOff(
                world.core,
                world.terminals,
                does: true,
                once: () async {
                  await worksUnwritten(world, agent);
                  await writesAfterBuild([mail]);
                  await until(
                    () async =>
                        (await heldOnDisk(builder, agent.chatId)).length == 1,
                    what: 'the second alone held',
                  );
                },
              );
              await world.status(agent.id, 'working');
              await until(() => typed.length > 1, what: 'the second typed');

              expect(typed, [mail, '<hc from="t8">Fix the typo.</hc>']);
            },
          );
        },
      );

      group(
        'Given a paused Claude chat, whose agent comes back with its box empty,',
        () {
          late PauseWorld world;
          late AgentView paused;
          late String path;
          late List<String> typed;

          setUp(() async {
            world = await server();
            (paused, path) = await world.pausedChat('s750-paused');
            world.terminals.onRun = (terminal) =>
                world.terminals.screens[terminal] = claudeScreen('');
            typed = typedBy(world.terminals);
          });

          /// The chat's agent, back and on its session, once your message is
          /// going into it (mechanics only).
          Future<AgentView> backWith(String message) async {
            final resumed = await world.readyResumed(paused);
            await world.labelSession(
              resumed.id,
              sessionId: 's750-paused',
              path: path,
              source: 'resume',
            );
            await untilHeld(builder, paused.chatId, [
              (message, HeldState.going),
            ]);
            return resumed;
          }

          test(
            'when you send it "Merge it.", which hc types as it\'s back and can\'t tell of, and Claude answers it, '
            'then it went in once.',
            () async {
              nextUnsure(world.core, typing, does: true);
              await look.run(
                () => world.agents.sendToChat(paused.chatId, 'Merge it.'),
              );
              final resumed = await backWith('Merge it.');
              await until(() => typed.isNotEmpty, what: 'your message typed');
              await takes(world, resumed, 'Merge it.');
              await untilHeld(builder, paused.chatId, []);

              expect(typed, ['Merge it.']);
            },
          );

          test(
            'when you send it "Merge it.", which hc can\'t tell of as it\'s back and never typed, and the server looks for it, '
            'then it goes in, once.',
            () async {
              nextUnsure(world.core, typing, does: false);
              await look.run(
                () => world.agents.sendToChat(paused.chatId, 'Merge it.'),
              );
              final resumed = await backWith('Merge it.');
              await looks();
              await until(() => typed.isNotEmpty, what: 'your message typed');
              await takes(world, resumed, 'Merge it.');
              await untilHeld(builder, paused.chatId, []);

              expect(typed, ['Merge it.']);
            },
          );

          test(
            'when you send it "Merge it.", which hc types into its box as it\'s back and can\'t tell of, its Enter lost, and the server looks for it, '
            'then it says Not sent, its Enter yours to press.',
            () async {
              nextUnsure(world.core, typing, does: true);
              await look.run(
                () => world.agents.sendToChat(
                  paused.chatId,
                  'Merge it.',
                  sendId: 's853-box-${paused.chatId}',
                ),
              );
              final resumed = await backWith('Merge it.');
              await until(() => typed.isNotEmpty, what: 'your message typed');
              world.terminals.screens[resumed.id] = claudeScreen('Merge it.');
              await looks();
              await untilHeld(builder, paused.chatId, []);
              final fate = await untilDone(
                world.agents.sendOnce.fateOf('s853-box-${paused.chatId}'),
                'its fate',
              );

              expect(
                (fate.kind, world.terminals.pressed.length),
                (SendFateKind.none, 0),
              );
            },
          );
        },
      );

      /// Starts a server on Claude's list, which waits [takeWithin] for each
      /// of a pick's commands to be taken (mechanics only).
      Future<PauseWorld> picksWithin(Duration takeWithin) async =>
          PauseWorld.start(
            builder,
            models: await listing(listed),
            picking: (
              compactionLimit: unhurried.compactionLimit,
              takeWithin: takeWithin,
            ),
          );

      /// Launches Claude on Haiku · low in [world], idle, which takes what a
      /// pick types and names it on its status line (mechanics only).
      Future<AgentView> takesPicksIn(PauseWorld world) async {
        final agent = await claudeIn(
          world,
          session: 's750-pick-${clock.microsecondsSinceEpoch}',
          model: 'claude-haiku-5-5',
          effort: 'low',
          state: 'idle',
        );
        await statusLine(
          world,
          agent,
          model: 'claude-haiku-5-5',
          effort: 'low',
        );
        takesPicks(world, agent);
        return agent;
      }

      group(
        'Given an idle Claude chat on Haiku · low, '
        'and hc, which types the /model of its next pick and can\'t tell of it,',
        () {
          late PauseWorld world;
          late AgentView agent;
          late List<String> typed;

          setUp(() async {
            world = await picksWithin(unhurried.takeWithin);
            agent = await takesPicksIn(world);
            typed = typedBy(world.terminals);
            nextUnsure(
              world.core,
              (method, params) =>
                  typing(method, params) &&
                  params['text'] == '/model claude-opus-5-5',
              does: true,
            );
          });

          test(
            'when you pick Opus at high, '
            'then each of its commands goes in once.',
            () async {
              await world.picks!.pick(
                agent.chatId,
                model: 'Opus',
                effort: 'high',
              );
              await until(
                () => world.agents.pickLinesOf(agent.chatId).isNotEmpty,
                what: 'its line that it runs on Opus',
              );

              expect(typed, [
                '/compact',
                '/model claude-opus-5-5',
                '/effort high',
              ]);
            },
          );
        },
      );

      group(
        'Given an idle Claude chat on Haiku · low, '
        'and hc, which can\'t tell of the /model of its next pick and never types it,',
        () {
          late PauseWorld world;
          late AgentView agent;

          setUp(() async {
            world = await picksWithin(picking.takeWithin);
            agent = await takesPicksIn(world);
            nextUnsure(
              world.core,
              (method, params) =>
                  typing(method, params) &&
                  params['text'] == '/model claude-opus-5-5',
              does: false,
            );
          });

          test(
            'when you pick Opus at high, Claude names nothing in the time it has, and it rests again, '
            'then it takes the pick.',
            () async {
              await world.picks!.pick(
                agent.chatId,
                model: 'Opus',
                effort: 'high',
              );
              await until(
                () => world
                    .typedInto(agent.id)
                    .contains('/model claude-opus-5-5'),
                what: 'hc asked for its /model',
              );
              await world.agents.until(
                agent.chatId,
                (record) => record.openMove == null,
                timeout: hangAfter,
              );
              await world.status(agent.id, 'working');
              await world.status(agent.id, 'idle');
              await until(
                () => world.agents.pickLinesOf(agent.chatId).isNotEmpty,
                what: 'its line that it runs on Opus',
              );

              expect(said(world.agents.pickLinesOf(agent.chatId)), [
                (ChatItemKind.runsOn, 'Opus', 'high'),
              ]);
            },
          );
        },
      );
    },
    rollbackDatabase: RollbackDatabase.disabled,
  );
}
