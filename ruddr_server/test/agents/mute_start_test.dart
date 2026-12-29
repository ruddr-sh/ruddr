import 'dart:async';

import 'package:ruddr_server/src/agents/agent_machine.dart' as m;
import 'package:ruddr_server/src/generated/protocol.dart';
import 'package:ruddr_server/src/roles/roles.dart';
import 'package:test/test.dart';

import '../chats/support/pause_world.dart';
import '../chats/support/relaunch_fixtures.dart';
import '../hc/support/unsure_answers.dart';
import '../hc/support/waits.dart';
import '../integration/test_tools/serverpod_test_tools.dart';
import '../team/support/team_support.dart' show teamRoles, tokenOf;
import '../transcripts/support/fixtures.dart';
import 'support/held_messages.dart';
import 'support/mute_claude.dart';
import 'support/timer_gate.dart';

/// Another agent's "Merge it.", as it's typed into the agent it's for.
const mail = '<hc from="t7">Merge it.</hc>';

/// A start hc couldn't tell of in time (S763; startup.md): on a slow disk hc
/// stands still, answers the start that it "may already have completed", and
/// leaves the one question Claude asks its terminal as it starts unanswered,
/// so that Claude never tells it works or rests. Its start runs again, for
/// each kind of start, and what waited goes in once, into the agent that
/// tells.
void main() {
  withServerpod(
    'Starts hc told of too late',
    (builder, _) {
      // What holds the server's next look at an agent that tells no status,
      // the end of the time hc has to answer it, and a start's 5 minutes,
      // until the test lets each go.
      late TimerGate look;
      late TimerGate answer;
      late TimerGate limit;
      late Roles roles;

      setUp(() async {
        roles = await teamRoles();
        look = TimerGate(const Duration(hours: 3));
        limit = TimerGate(const Duration(hours: 4));
        answer = TimerGate(const Duration(hours: 5));
        await noEarlierHeld(builder);
      });

      /// Runs [body] with the server's waits held (mechanics only).
      Future<T> held<T>(Future<T> Function() body) =>
          limit.run(() => answer.run(() => look.run(body)));

      /// Starts a server, on [after]'s hc when given, as a restart does.
      Future<PauseWorld> server({PauseWorld? after}) => held(
        () => PauseWorld.start(
          builder,
          core: after?.core,
          terminals: after?.terminals,
          muteAfter: look.delay,
          lookWithin: answer.delay,
          startLimit: limit.delay,
          roles: roles,
        ),
      );

      /// Lets the server look at its agent, once it waits for its time
      /// (mechanics only).
      Future<void> looks() async {
        await until(() => look.pending, what: 'its look at its agent');
        look.fire();
      }

      /// Lets a start's 5 minutes pass, each wait of them as it comes, until
      /// chat [chatId]'s record is as [called] says (mechanics only).
      Future<void> limitPasses(
        PauseWorld world,
        int chatId,
        bool Function(m.AgentRecord record) called,
      ) => until(() {
        if (limit.pending) limit.fire();
        return called(world.agents.recordOf(chatId)!);
      }, what: 'the end of its 5 minutes');

      /// Chat [chatId]'s agent, up in another terminal than [after]'s, its
      /// session in (mechanics only).
      Future<AgentView> upIn(
        PauseWorld world,
        int chatId, {
        String? after,
      }) async {
        await world.agents.until(
          chatId,
          (record) => switch (record.liveTerminal) {
            final live? => live.named && live.address != after,
            null => false,
          },
          timeout: hangAfter,
        );
        await until(
          () => world.agentOf(chatId) != null,
          what: 'its agent in the fleet',
        );
        return world.agentOf(chatId)!;
      }

      /// Lets the server find that [mute] tells no status, at two looks, and
      /// gives the agent that starts in its place, its session in, no status
      /// told yet (mechanics only).
      Future<AgentView> foundMute(PauseWorld world, AgentView mute) async {
        await looks();
        await looks();
        return upIn(world, mute.chatId, after: mute.id);
      }

      /// What hc types from now on, each with the terminal it went into, in
      /// order (mechanics only).
      List<(String, String)> typedIn(PauseWorld world) {
        final typed = <(String, String)>[];
        world.terminals.answeringSend = (terminal, text) =>
            typed.add((terminal, text));
        return typed;
      }

      /// Whether each launch of chat [chatId], in order, resumed a session
      /// (mechanics only).
      List<bool> resumesIn(PauseWorld world, int chatId) => [
        for (final argv in world.runsOf(chatId)) argv.contains('--resume'),
      ];

      group(
        'Given an idle Claude chat, hc standing still as its next agent starts,',
        () {
          late PauseWorld world;
          late AgentView agent;
          late List<(String, String)> typed;

          setUp(() async {
            world = await server();
            agent = await claudeIn(
              world,
              session: 's763-${DateTime.now().microsecondsSinceEpoch}',
              state: 'idle',
            );
            typed = typedIn(world);
            comesUpMute(world, folder: (await scratchFolder()).path);
            nextUnsure(world.core, starting, does: true);
          });

          /// Another agent sends the chat "Merge it.".
          Future<void> mailed(PauseWorld to) => held(
            () => to.agents.sendToChat(
              agent.chatId,
              'Merge it.',
              caller: 't7',
            ),
          );

          test(
            'when its role starts it fresh, and another agent sends it "Merge it.", '
            'then "Merge it." goes into the agent that tells it rests, once.',
            () async {
              await held(() => world.agents.startFreshByRole(agent.chatId));
              final mute = await upIn(world, agent.chatId, after: agent.id);
              await mailed(world);
              final next = await foundMute(world, mute);
              await world.status(next.id, 'idle');
              await until(() => typed.isNotEmpty, what: 'its mail typed');

              expect(typed, [(next.id, mail)]);
            },
          );

          test(
            'when its role starts it fresh, and another agent sends it "Merge it." as that one ends, '
            'then "Merge it." goes into the agent that tells it rests, once.',
            () async {
              await held(() => world.agents.startFreshByRole(agent.chatId));
              final mute = await upIn(world, agent.chatId, after: agent.id);
              final end = holds(world, 'terminal.kill', mute.id);
              await looks();
              await looks();
              await end.asked;
              await mailed(world);
              end.goes();
              final next = await upIn(world, agent.chatId, after: mute.id);
              await world.status(next.id, 'idle');
              await until(() => typed.isNotEmpty, what: 'its mail typed');

              expect(typed, [(next.id, mail)]);
            },
          );

          test(
            'when you start it fresh and send it "Merge it.", '
            'then "Merge it." goes into the agent that tells it rests, once.',
            () async {
              await held(() => world.agents.startFresh(agent.chatId));
              final mute = await upIn(world, agent.chatId, after: agent.id);
              await held(
                () => world.agents.sendToChat(agent.chatId, 'Merge it.'),
              );
              final next = await foundMute(world, mute);
              await world.status(next.id, 'idle');
              await until(() => typed.isNotEmpty, what: 'your message typed');

              expect(typed, [(next.id, 'Merge it.')]);
            },
          );

          test(
            'when it relaunches for a newer version, and another agent sends it "Merge it.", '
            'then "Merge it." goes into the agent that tells it rests, once.',
            () async {
              await held(
                () => world.agents.relaunch(
                  agent.chatId,
                  m.RelaunchCause.newCli,
                ),
              );
              final mute = await upIn(world, agent.chatId, after: agent.id);
              await mailed(world);
              final next = await foundMute(world, mute);
              await world.status(next.id, 'idle');
              await until(() => typed.isNotEmpty, what: 'its mail typed');

              expect(typed, [(next.id, mail)]);
            },
          );

          test(
            'when its role starts it fresh, another agent sends it "Merge it.", and the server starts again, '
            'then "Merge it." goes into the agent that tells it rests, once.',
            () async {
              await held(() => world.agents.startFreshByRole(agent.chatId));
              final mute = await upIn(world, agent.chatId, after: agent.id);
              await mailed(world);
              await world.close();
              final after = await server(after: world);
              final next = await foundMute(after, mute);
              await after.status(next.id, 'idle');
              await until(() => typed.isNotEmpty, what: 'its mail typed');

              expect(typed, [(next.id, mail)]);
            },
          );

          test(
            'when its role starts it fresh, its 5 minutes pass, and another agent sends it "Merge it.", '
            'then "Merge it." goes into the agent that tells it rests, once.',
            () async {
              await held(() => world.agents.startFreshByRole(agent.chatId));
              final mute = await upIn(world, agent.chatId, after: agent.id);
              await limitPasses(
                world,
                agent.chatId,
                (record) => record.stand is m.Stopped,
              );
              await mailed(world);
              final next = await foundMute(world, mute);
              await world.status(next.id, 'idle');
              await until(() => typed.isNotEmpty, what: 'its mail typed');

              expect(typed, [(next.id, mail)]);
            },
          );

          test(
            'when its role starts it fresh, and it tells it rests after the server\'s first look, '
            'then it goes on where it is.',
            () async {
              await held(() => world.agents.startFreshByRole(agent.chatId));
              final late = await upIn(world, agent.chatId, after: agent.id);
              await looks();
              await until(() => look.pending, what: 'its next look');
              await world.status(late.id, 'idle');
              await mailed(world);
              await until(() => typed.isNotEmpty, what: 'its mail typed');

              expect(typed, [(late.id, mail)]);
              expect(
                (world.agentOf(agent.chatId)?.id, look.pending),
                (late.id, false),
              );
            },
          );

          test(
            'when you start it fresh, '
            'then its chat says once that it started fresh.',
            () async {
              await held(() => world.agents.startFresh(agent.chatId));
              final mute = await upIn(world, agent.chatId, after: agent.id);
              await foundMute(world, mute);
              // What its being back writes is in by then.
              await world.agents.untilBack(agent.chatId);

              expect(world.agents.freshLinesOf(agent.chatId), hasLength(1));
            },
          );

          test(
            'when you start it fresh and undo it, '
            'then its chat says no more that it started fresh.',
            () async {
              await held(() => world.agents.startFresh(agent.chatId));
              final mute = await upIn(world, agent.chatId, after: agent.id);
              final next = await foundMute(world, mute);
              await world.status(next.id, 'idle');
              await world.agents.until(
                agent.chatId,
                (record) => record.openMove == null,
                timeout: hangAfter,
              );
              // What its being back writes is in by then.
              await world.agents.untilBack(agent.chatId);
              await held(() => world.agents.undoFresh(agent.chatId));

              expect(world.agents.freshLinesOf(agent.chatId), isEmpty);
            },
          );

          test(
            'when its role starts it fresh, and it asks a question as it starts, '
            'then it waits for you where it is.',
            () async {
              await held(() => world.agents.startFreshByRole(agent.chatId));
              final asking = await upIn(world, agent.chatId, after: agent.id);
              world.terminals.screens[asking.id] =
                  'Use this server?\n\n  1. Yes\n  2. No';
              await looks();
              await looks();
              await until(() => look.pending, what: 'its next look');

              expect(world.agentOf(agent.chatId)?.id, asking.id);
            },
          );

          test(
            'when its role starts it fresh, and hc answers the server\'s first look and its third, not its second, '
            'then it goes on where it is, as hc stood still meanwhile.',
            () async {
              await held(() => world.agents.startFreshByRole(agent.chatId));
              final mute = await upIn(world, agent.chatId, after: agent.id);
              await looks();
              await until(() => look.pending, what: 'its second look');
              nextUnsure(world.core, reading, does: false);
              await looks();
              await looks();
              await until(() => look.pending, what: 'its next look');

              expect(world.agentOf(agent.chatId)?.id, mute.id);
            },
          );

          test(
            'when its role starts it fresh, and hc answers the server\'s first look and its third, its second too late, '
            'then it goes on where it is, as hc stood still meanwhile.',
            () async {
              await held(() => world.agents.startFreshByRole(agent.chatId));
              final mute = await upIn(world, agent.chatId, after: agent.id);
              await looks();
              await until(() => look.pending, what: 'its second look');
              final read = holds(world, 'terminal.read', mute.id);
              look.fire();
              await read.asked;
              answer.fire();
              read.goes();
              await looks();
              await until(() => look.pending, what: 'its next look');

              expect(world.agentOf(agent.chatId)?.id, mute.id);
            },
          );
        },
      );

      group(
        'Given an idle Claude chat, hc answering its next start that it can\'t tell of it, and running nothing,',
        () {
          late PauseWorld world;
          late AgentView agent;
          late List<(String, String)> typed;

          setUp(() async {
            world = await server();
            agent = await claudeIn(
              world,
              session: 's763-never-${DateTime.now().microsecondsSinceEpoch}',
              state: 'idle',
            );
            typed = typedIn(world);
            comesUpMute(world, folder: (await scratchFolder()).path);
            nextUnsure(world.core, starting, does: false);
          });

          test(
            'when its role starts it fresh, '
            'then it\'s on its way, not failed.',
            () async {
              final started = await held(
                () => world.agents.startFreshByRole(agent.chatId),
              );

              expect(
                (started, world.stateOf(agent.chatId).resuming),
                (true, true),
              );
            },
          );

          test(
            'when its role starts it fresh, its 5 minutes pass, and another agent sends it "Merge it.", '
            'then "Merge it." goes into the agent it wakes, once.',
            () async {
              await held(() => world.agents.startFreshByRole(agent.chatId));
              await limitPasses(
                world,
                agent.chatId,
                (record) => record.stand is m.Paused,
              );
              await held(
                () => world.agents.sendToChat(
                  agent.chatId,
                  'Merge it.',
                  caller: 't7',
                ),
              );
              final next = await upIn(world, agent.chatId, after: agent.id);
              await world.status(next.id, 'idle');
              await until(() => typed.isNotEmpty, what: 'its mail typed');

              expect(typed, [(next.id, mail)]);
            },
          );
        },
      );

      group(
        'Given an idle Claude chat, hc answering its next start that it can\'t tell of it, before it runs it,',
        () {
          late PauseWorld world;
          late AgentView agent;
          late List<(String, String)> typed;
          late Future<void> Function() runs;

          setUp(() async {
            world = await server();
            agent = await claudeIn(
              world,
              session: 's763-late-${DateTime.now().microsecondsSinceEpoch}',
              state: 'idle',
            );
            typed = typedIn(world);
            comesUpMute(world, folder: (await scratchFolder()).path);
            runs = runsLate(world);
          });

          test(
            'when its role starts it fresh, another agent sends it "Merge it.", and hc runs it, '
            'then "Merge it." goes into that agent once it rests, once.',
            () async {
              await held(() => world.agents.startFreshByRole(agent.chatId));
              await held(
                () => world.agents.sendToChat(
                  agent.chatId,
                  'Merge it.',
                  caller: 't7',
                ),
              );
              await held(runs);
              final next = await upIn(world, agent.chatId, after: agent.id);
              await world.status(next.id, 'idle');
              await until(() => typed.isNotEmpty, what: 'its mail typed');

              expect(typed, [(next.id, mail)]);
            },
          );
        },
      );

      group(
        'Given a paused Claude chat, hc standing still as its next agent starts,',
        () {
          late PauseWorld world;
          late AgentView paused;
          late List<(String, String)> typed;

          setUp(() async {
            world = await server();
            (paused, _) = await world.pausedChat(
              's763-paused-${DateTime.now().microsecondsSinceEpoch}',
            );
            typed = typedIn(world);
            comesUpMute(world, folder: (await scratchFolder()).path);
            nextUnsure(world.core, starting, does: true);
          });

          test(
            'when you send it "Merge it.", '
            'then "Merge it." goes into the agent that tells it rests, once.',
            () async {
              await held(
                () => world.agents.sendToChat(paused.chatId, 'Merge it.'),
              );
              final mute = await upIn(world, paused.chatId, after: paused.id);
              final next = await foundMute(world, mute);
              await world.status(next.id, 'idle');
              await until(() => typed.isNotEmpty, what: 'your message typed');

              expect(typed, [(next.id, 'Merge it.')]);
            },
          );

          test(
            'when you resume it, '
            'then each of its agents resumes the session it had.',
            () async {
              final session = world.chatOf(paused.chatId).sessionId;
              final before = world.runsOf(paused.chatId).length;

              await held(() => world.agents.resume(paused.chatId));
              final mute = await upIn(world, paused.chatId, after: paused.id);
              await foundMute(world, mute);

              expect(
                [
                  for (final argv in world.runsOf(paused.chatId).skip(before))
                    argv[argv.indexOf('--resume') + 1],
                ],
                [session, session],
              );
            },
          );
        },
      );

      group(
        'Given an idle Claude chat whose terminal went with a restart of your PC, hc standing still as its next agent starts,',
        () {
          late PauseWorld world;
          late AgentView agent;
          late List<(String, String)> typed;

          setUp(() async {
            final before = await server();
            agent = await claudeIn(
              before,
              session: 's763-pc-${DateTime.now().microsecondsSinceEpoch}',
              state: 'idle',
            );
            await before.close();
            before.terminals.finishedAway(
              agent.id,
              reason: 'stopped_by_restart',
            );
            world = await server(after: before);
            await world.agents.until(
              agent.chatId,
              (record) => record.stand is m.Paused,
              timeout: hangAfter,
            );
            typed = typedIn(world);
            comesUpMute(world, folder: (await scratchFolder()).path);
            nextUnsure(world.core, starting, does: true);
          });

          test(
            'when another agent sends it "Merge it.", '
            'then "Merge it." goes into the agent that tells it rests, once.',
            () async {
              await held(
                () => world.agents.sendToChat(
                  agent.chatId,
                  'Merge it.',
                  caller: 't7',
                ),
              );
              final mute = await upIn(world, agent.chatId, after: agent.id);
              final next = await foundMute(world, mute);
              await world.status(next.id, 'idle');
              await until(() => typed.isNotEmpty, what: 'its mail typed');

              expect(typed, [(next.id, mail)]);
            },
          );
        },
      );

      group(
        'Given a server, hc standing still as its next agent starts,',
        () {
          late PauseWorld world;
          late List<(String, String)> typed;

          setUp(() async {
            world = await server();
            typed = typedIn(world);
            comesUpMute(world, folder: (await scratchFolder()).path);
            nextUnsure(world.core, starting, does: true);
          });

          test(
            'when you start Claude on "Check the build.", '
            'then "Check the build." goes into the agent that tells it rests, once.',
            () async {
              await answerLost(
                () => held(() => world.launch(task: 'Check the build.')),
              );
              final mute = await upIn(world, newestChatOf(world));
              final next = await foundMute(world, mute);
              await world.status(next.id, 'idle');
              await until(() => typed.isNotEmpty, what: 'its task typed');

              expect(typed, [(next.id, 'Check the build.')]);
            },
          );

          test(
            'when you start Claude on "Check the build.", '
            'then each of its agents starts a session of its own.',
            () async {
              await answerLost(
                () => held(() => world.launch(task: 'Check the build.')),
              );
              final mute = await upIn(world, newestChatOf(world));
              await foundMute(world, mute);

              expect(resumesIn(world, mute.chatId), [false, false]);
            },
          );
        },
      );

      group(
        'Given Claude started with no task as hc stood still, up, hc refusing words as it starts,',
        () {
          late PauseWorld world;
          late AgentView mute;
          late List<(String, String)> typed;

          setUp(() async {
            world = await server();
            typed = typedIn(world);
            comesUpMute(world, folder: (await scratchFolder()).path);
            nextUnsure(world.core, starting, does: true);
            await answerLost(() => held(() => world.launch()));
            mute = await upIn(world, newestChatOf(world));
            nextRefused(world);
          });

          test(
            'when you send it "Check the build.", '
            'then "Check the build." goes into the agent that tells it rests, once.',
            () async {
              await held(
                () => world.agents.sendToChat(mute.chatId, 'Check the build.'),
              );
              final next = await foundMute(world, mute);
              await world.status(next.id, 'idle');
              await until(() => typed.isNotEmpty, what: 'your message typed');

              expect(typed, [(next.id, 'Check the build.')]);
            },
          );

          test(
            'when you send it "Check the build.", '
            'then each of its agents starts a session of its own.',
            () async {
              await held(
                () => world.agents.sendToChat(mute.chatId, 'Check the build.'),
              );
              await foundMute(world, mute);

              expect(resumesIn(world, mute.chatId), [false, false]);
            },
          );
        },
      );

      group(
        'Given an idle coordinator, hc standing still as its next member starts,',
        () {
          late PauseWorld world;
          late AgentView coordinator;
          late List<(String, String)> typed;

          setUp(() async {
            world = await server();
            coordinator = await claudeIn(
              world,
              session: 's763-lead-${DateTime.now().microsecondsSinceEpoch}',
              state: 'idle',
            );
            typed = typedIn(world);
            comesUpMute(world, folder: (await scratchFolder()).path);
            nextUnsure(world.core, starting, does: true);
          });

          test(
            'when it starts a member on "Check the build.", '
            'then "Check the build." goes into the agent that tells it rests, once.',
            () async {
              await answerLost(
                () => held(
                  () => world.team.start(
                    tokenOf(world.core, coordinator.chatId),
                    role: 'implementer',
                    task: 'Check the build.',
                  ),
                ),
              );
              final mute = await upIn(world, newestChatOf(world));
              final next = await foundMute(world, mute);
              await world.status(next.id, 'idle');
              await until(() => typed.isNotEmpty, what: 'its task typed');

              expect(typed, [
                (next.id, '<hc from="${coordinator.id}">Check the build.</hc>'),
              ]);
            },
          );
        },
      );
    },
    rollbackDatabase: RollbackDatabase.disabled,
  );
}
