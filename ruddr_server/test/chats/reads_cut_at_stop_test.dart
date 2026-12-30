import 'dart:async';
import 'dart:io' show File;

import 'package:hc_client/hc_client.dart' show HcGateway;
import 'package:ruddr_server/src/agents/agent_machine.dart'
    show CompactionPhase;
import 'package:ruddr_server/src/generated/protocol.dart';
import 'package:test/test.dart';

import '../agents/support/outside_homes.dart';
import '../agents/support/pull_world.dart' show claudeScreen;
import '../agents/support/timer_gate.dart';
import '../hc/support/fake_core.dart';
import '../hc/support/waits.dart';
import '../integration/test_tools/serverpod_test_tools.dart';
import '../support/cut_reads.dart';
import '../transcripts/support/counted_reads.dart';
import '../transcripts/support/fixtures.dart'
    show appendLines, scratchFolder, writeLines;
import 'support/chat_world.dart';
import 'support/compaction_world.dart';
import 'support/fake_clock.dart';
import 'support/held_stops.dart' show HeldWrites;
import 'support/pause_world.dart';
import 'support/resume_world.dart';

/// What a read cut as the server stops leaves (S983): it's no transcript that
/// holds nothing, so nothing is settled by it, and the next start finds the
/// same and settles it as if no stop had come between. A message that went in
/// is not_sent_test's, and a finished call's words call_words_said_test's.
void main() {
  withServerpod(
    'A read cut as the server stops',
    rollbackDatabase: RollbackDatabase.disabled,
    (builder, _) {
      group(
        'Given a Claude chat in its turn on your prompt "Check the parser.", whose server went away as hc kept its terminal finished for the reason stopped_by_restart, '
        'and whose transcript ends that turn since,',
        () {
          final askedAt = DateTime.utc(2026, 12, 25, 14, 33);
          final backAt = DateTime.utc(2026, 12, 25, 14, 35);
          late ResumeWorld before;
          late ({String agentId, int chatId, String path}) agent;

          Future<ResumeWorld> startsAgain() => ResumeWorld.start(
            builder,
            clock: before.clock,
            core: before.chats.core,
            terminals: before.chats.terminals,
          );

          setUp(() async {
            before = await ResumeWorld.start(
              builder,
              clock: FakeClock(askedAt),
            );
            agent = await before.idleAgent('s983-ended');
            await before.writes(agent.path, [
              claudePrompt('u1', 'Check the parser.', askedAt),
            ]);
            await before.status(agent.agentId, 'working');
            await before.chats.agents.until(
              agent.chatId,
              (record) => record.liveTerminal?.begunAt != null,
              timeout: hangAfter,
            );
            await before.close();
            final endedAt = askedAt.add(const Duration(seconds: 2));
            await before.writes(agent.path, [
              claudeReply('r1', 'The parser is fine.', endedAt, tokens: 3000),
              claudeTurnEnd('e1', endedAt),
            ]);
            before.chats.terminals.finishedAway(
              agent.agentId,
              reason: 'stopped_by_restart',
            );
            before.clock.moveTo(backAt);
          });

          test(
            'when its server starts and is asked to end before it read that transcript, and starts once more, '
            'then it stays paused, with nothing to go on with.',
            () async {
              await withReadsCut(() async {
                final cut = await startsAgain();
                await cut.chats.list.summarized.then<void>(
                  (_) {},
                  onError: (Object _) {},
                );
                await cut.chats.agents.recordHeard(agent.chatId);
                await cut.close();
              });
              final world = await startsAgain();
              await until(
                () => world.chats.list.transcriptsRead(agent.chatId),
                what: 'its transcript read',
              );
              await world.chats.agents.recordHeard(agent.chatId);

              expect(
                (
                  world.chats.agents.rowOf(agent.chatId)?.pausedAt != null,
                  world.interruptionOf(agent.chatId),
                  world.runsFor(agent.chatId).length,
                ),
                (true, null, 1),
              );
            },
          );
        },
      );

      test(
        'Given a chat whose terminal hc lost, its transcript still to be read for that, and a write of its under way, '
        'when that loss is told as one nothing could be read of, and the server is asked to end before the write is in, '
        'then the loss stands as it was, still to be read.',
        () async {
          final writes = HeldWrites(builder);
          final at = DateTime.utc(2026, 12, 25, 14, 33);
          final world = await ResumeWorld.start(
            builder,
            clock: FakeClock(at),
            agentSessions: writes.call,
          );
          final agent = await world.idleAgent('s983-told-late');
          await world.writes(agent.path, [
            claudePrompt('u1', 'Check the parser.', at),
          ]);
          await world.status(agent.agentId, 'working');
          await withReadsCut(() async {
            world.chats.terminals.finish(agent.agentId, reason: 'holder_lost');
            await world.chats.agents.until(
              agent.chatId,
              (record) => record.latestTerminal?.lossUnread ?? false,
              timeout: hangAfter,
            );
          });
          final held = writes.hold<Chat>();
          unawaited(
            world.chats.agents.answersRead(
              agent.chatId,
              readTo: DateTime.now(),
            ),
          );
          await untilDone(held.reached, 'the write under way');

          final told = world.chats.agents.tellLossUnread(
            agent.chatId,
            agent.agentId,
          );
          await withReadsCut(() async {
            held.release();
            await told;
          });

          expect(
            world.chats.agents
                .recordOf(agent.chatId)
                ?.latestTerminal
                ?.lossUnread,
            isTrue,
          );
        },
      );

      group(
        'Given an idle Claude chat whose /compact was typed with hc\'s answer lost, its box empty, and whose transcript has its compaction since its server went away,',
        () {
          const settles = Duration(hours: 1);
          late CompactionWorld before;
          late AgentView agent;

          setUp(() async {
            final settle = TimerGate(settles);
            before = await settle.run(
              () => CompactionWorld.start(builder, settleAfter: settles),
            );
            agent = await before.launch();
            final path = '${(await scratchFolder()).path}/s983-compact.jsonl';
            final ended = DateTime.now().toUtc();
            await writeLines(path, [
              claudePrompt('p1', 'Write it.', ended),
              claudeReply('r1', 'Written.', ended, tokens: 40000),
              claudeTurnEnd('e1', ended),
            ]);
            await before.labelSession(agent.id, path);
            await before.status(agent.id, 'idle');
            await rowRead(
              before.list,
              agent.chatId,
              (row) => row.lastTurnEndedAt != null,
            );
            final answer = before.core.onCall;
            final typed = Completer<void>();
            before.core.onCall = (method, params) {
              if (method != 'terminal.send' || params['text'] != '/compact') {
                return answer(method, params);
              }
              typed.complete();
              return FakeHcCore.noReply;
            };
            // Its wait for hc's answer, which ends at once.
            final hold = TimerGate(HcGateway.sendTimeout);
            final sent = hold.run(
              () => settle.run(
                () => before.compactor.compactMember(agent.chatId),
              ),
            );
            await untilDone(typed.future, '/compact typed');
            await until(() => hold.pending, what: 'its wait for hc\'s answer');
            hold.fire();
            await untilDone(sent, 'its send given up');
            await until(() => settle.pending, what: 'its settle');
            before.core.onCall = answer;
            before.terminals.screens[agent.id] = claudeScreen('');
            await before.close();
            await appendLines(path, [
              claudeCompaction(
                'c1',
                DateTime.now().toUtc(),
                trigger: 'manual',
                before: 40000,
                after: 8000,
              ),
            ]);
          });

          test(
            'when its server starts and is asked to end as it reads whether it went in, and starts once more, '
            'then it was asked for still as that server ended, and the chat holds it as the one asked for, typed once.',
            () async {
              final asked = await withReadsCut(() async {
                final settle = TimerGate(settles);
                final server = await settle.run(
                  () => CompactionWorld.start(
                    builder,
                    core: before.core,
                    terminals: before.terminals,
                    settleAfter: settles,
                  ),
                );
                await until(() => settle.pending, what: 'its settle');
                final cut = Completer<void>();
                final read = server.agents.readSince!;
                server.agents.readSince = (chatId, {required after}) =>
                    read(chatId, after: after).whenComplete(() {
                      if (!cut.isCompleted) cut.complete();
                    });
                settle.fire();
                await untilDone(cut.future, 'the read cut');
                // Its box, where it asked hc for it next, is told before this.
                await pumpEventQueue();
                await server.agents.gateway.read(agent.id);
                await server.agents.recordHeard(agent.chatId);
                final it = server.agents
                    .recordOf(agent.chatId)
                    ?.compactions
                    .lastOrNull;
                await server.close();
                return it?.phase;
              });
              final after = await CompactionWorld.start(
                builder,
                core: before.core,
                terminals: before.terminals,
              );
              await until(
                () => after.agents.recordOf(agent.chatId) != null,
                what: 'its record',
              );
              await after.agents.until(
                agent.chatId,
                (record) => !record.compactions.any((it) => it.open),
                timeout: hangAfter,
              );

              final kept = await Compaction.db.find(
                builder.build(),
                where: (t) => t.chatId.equals(agent.chatId),
              );

              expect(
                [
                  asked,
                  ...after.typedInto(agent.id),
                  for (final row in kept) (row.cause, row.seen),
                ],
                [
                  CompactionPhase.asked,
                  '/compact',
                  (CompactionCause.agent, true),
                ],
              );
            },
          );
        },
      );

      test(
        'Given an idle Claude chat whose /compact hc has yet to answer, '
        'when hc refuses it once the server is asked to end, '
        'then that compaction is still to be typed, as hc\'s word is no read.',
        () async {
          final world = await CompactionWorld.start(builder);
          final agent = await world.launch();
          await world.status(agent.id, 'idle');
          final asked = Completer<void>();
          final answers = Completer<void>();
          final answer = world.core.onCall;
          world.core.onCall = (method, params) async {
            if (method != 'terminal.send' || params['text'] != '/compact') {
              return answer(method, params);
            }
            asked.complete();
            await untilDone(answers.future, 'hc\'s answer let go');
            throw FakeHcError('finished', 'Synthetic refusal');
          };
          final compacts = world.compactor.compactMember(agent.chatId)
            ..ignore();
          await untilDone(asked.future, 'hc asked to type it');

          await withReadsCut(() async {
            answers.complete();
            await untilDone(
              compacts.then<void>((_) {}, onError: (Object _) {}),
              'the refusal told',
            );
            await world.agents.until(
              agent.chatId,
              (record) => !record.asks.any((ask) => ask.open),
              timeout: hangAfter,
            );
          });

          expect(
            [
              for (final it in world.agents.recordOf(agent.chatId)!.compactions)
                if (it.open) it.phase,
            ],
            [CompactionPhase.owed],
          );
        },
      );

      group(
        'Given Claude\'s session, busy in a process of its own, brought in and waiting for its turn there,',
        () {
          const session = '0b0e5d9c-aaaa-4a1a-8a1a-000000000983';
          late OutsideHomes homes;
          late ChatWorld before;
          late OutsideProcess process;
          late Completer<void> choicesRead;
          late int chatId;

          Future<ChatWorld> serverOn({ChatWorld? after}) => ChatWorld.start(
            builder,
            outside: homes.sessions,
            core: after?.core,
            terminals: after?.terminals,
            sessionPoll: const Duration(milliseconds: 20),
          );

          setUp(() async {
            homes = await OutsideHomes.create();
            process = await OutsideProcess.start();
            choicesRead = Completer<void>();
            final reads = CountedReads(
              only: (path) => path.contains(session),
              // The choices it ran with, read once it ended there.
              onClosed: (_) {
                if (!process.running && !choicesRead.isCompleted) {
                  choicesRead.complete();
                }
              },
            );
            before = await reads.run(serverOn);
            final folder = await homes.folder('stops-$session');
            await homes.claudeSession(session, cwd: folder);
            await homes.record(
              process.pid,
              sessionId: session,
              procStart: process.procStart,
              status: 'busy',
            );
            chatId = (await reads.run(
              () => before.agents.beginBringIn(
                LaunchRequest(
                  kind: AgentKind.claude,
                  cwd: folder,
                  session: session,
                ),
              ),
            )).chatId;
            await until(
              () => before.list.rowOf(chatId)?.comingIn == ComingIn.afterTurn,
              what: 'its wait',
            );
          });

          test(
            'when its turn there ends as the server is asked to end, and the server starts again, '
            'then the session comes in to that chat.',
            () async {
              await withReadsCut(() async {
                await homes.record(
                  process.pid,
                  sessionId: session,
                  procStart: process.procStart,
                );
                await untilDone(
                  choicesRead.future,
                  'its process ended, and the read of its choices cut',
                );
                await pumpEventQueue();
                await before.agents.recordHeard(chatId);
                await before.close();
              });
              final after = await serverOn(after: before);
              await until(
                () => after.agents.rowOf(chatId)?.hcAddress != null,
                what: 'the session in',
              );

              expect(
                (
                  after.agents.chat(chatId)?.sessionId,
                  after.agents.rowOf(chatId)?.comingIn,
                ),
                (session, null),
              );
            },
          );
        },
      );

      group(
        'Given a paused Claude chat that your message brings back, where its transcript stands read, and hc yet to be asked to launch it,',
        () {
          late PauseWorld before;
          late AgentView paused;
          late Completer<void> goesOn;

          setUp(() async {
            before = await PauseWorld.start(builder);
            (paused, _) = await before.pausedChat('s983-unsent');
            final read = Completer<void>();
            goesOn = Completer<void>();
            addTearDown(() {
              if (!goesOn.isCompleted) goesOn.complete();
            });
            final end = before.agents.transcriptEnd!;
            before.agents.transcriptEnd = (chatId) async {
              final at = await end(chatId);
              if (!read.isCompleted) read.complete();
              await untilDone(goesOn.future, 'the launch let go on');
              return at;
            };
            await before.agents.sendToChat(paused.chatId, 'Look again.');
            await untilDone(read.future, 'where its transcript stands');
          });

          test(
            'when the server is asked to end, and starts again, '
            'then the next server alone has hc launch it, once.',
            () async {
              final first = before.runsOf(paused.chatId).length;
              late int asked;
              await withReadsCut(() async {
                final waited = before.agents.launchesAnswered;
                goesOn.complete();
                await untilDone(waited, 'the stop\'s wait');
                asked = before.runsOf(paused.chatId).length - first;
                await before.close();
              });
              final after = await PauseWorld.start(
                builder,
                core: before.core,
                terminals: before.terminals,
              );
              await after.agents.until(
                paused.chatId,
                (record) => record.liveTerminal != null,
                timeout: hangAfter,
              );

              expect(
                (asked, after.runsOf(paused.chatId).length - first),
                (0, 1),
              );
            },
          );
        },
      );

      group(
        'Given a paused Claude chat that your message brings back, and hc yet to answer its launch,',
        () {
          late PauseWorld before;
          late AgentView paused;
          late String path;
          late int length;
          late Completer<void> answers;

          setUp(() async {
            before = await PauseWorld.start(builder);
            (paused, path) = await before.pausedChat('s983-launch');
            length = await File(path).length();
            final asked = Completer<void>();
            answers = Completer<void>();
            addTearDown(() {
              if (!answers.isCompleted) answers.complete();
            });
            final answer = before.core.onCall;
            before.core.onCall = (method, params) async {
              if (method == 'terminal.run') {
                asked.complete();
                await untilDone(answers.future, 'hc\'s answer let go');
              }
              return answer(method, params);
            };
            addTearDown(() => before.core.onCall = answer);
            await before.agents.sendToChat(paused.chatId, 'Look again.');
            await untilDone(asked.future, 'hc asked to launch it');
          });

          test(
            'when hc answers only once the server is asked to end, '
            'then the stop\'s wait for it ends with where the chat\'s transcript stood known.',
            () async {
              final known = await withReadsCut(() {
                final waited = before.agents.launchesAnswered.then(
                  (_) => before.agents
                      .recordOf(paused.chatId)
                      ?.liveTerminal
                      ?.resumedAt,
                );
                answers.complete();
                return untilDone(waited, 'the stop\'s wait');
              });

              expect(known, (path: path, offset: length));
            },
          );

          test(
            'when hc answers only once the server is asked to end, and the server starts again, '
            'then the chat still knows where its transcript stood as its agent came back.',
            () async {
              await withReadsCut(() async {
                final answered = before.agents.launchesAnswered;
                answers.complete();
                await untilDone(answered, 'the launch answered');
                await before.close();
              });
              final after = await PauseWorld.start(
                builder,
                core: before.core,
                terminals: before.terminals,
              );
              await after.agents.until(
                paused.chatId,
                (record) => record.liveTerminal != null,
                timeout: hangAfter,
              );

              expect(
                after.agents.recordOf(paused.chatId)?.liveTerminal?.resumedAt,
                (path: path, offset: length),
              );
            },
          );
        },
      );
    },
  );
}
