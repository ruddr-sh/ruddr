import 'dart:async';

import 'package:ruddr_server/src/generated/protocol.dart';
import 'package:test/test.dart';

import '../agents/support/timer_gate.dart';
import '../hc/support/fake_core.dart';
import '../hc/support/waits.dart';
import '../integration/test_tools/serverpod_test_tools.dart';
import '../team/support/team_support.dart';
import 'support/decision_world.dart';

/// Where the live app's window goes: options A, the recommendation, and B.
const window =
    "# Where does the live app's window go?\n"
    "It's a frameless WebView2 with its own title bar and size presets.\n"
    '## A. Docked, with Pop out {rec}\n'
    'In the side panel, scaled to fit.\n'
    '## B. Always its own window\n'
    'Real size every time, snapped beside the app.';

/// Your note "Too small" on shell/p1's A, as the server types it in.
const tooSmall =
    '<ruddr-watch>\n'
    'shell/p1 note n1 on A · “Too small”\n'
    '</ruddr-watch>';

/// Your answer A with "Docked." on shell/p1, after your note, as the
/// server types it in.
const docked =
    '<ruddr-watch>\n'
    'shell/p1 answer n2: A · “Docked.”\n'
    '</ruddr-watch>';

/// Each of your notes and answers reaches its agent once (decisions.md;
/// SPEC §21): through a watch that waits for it, else typed in, as a
/// message is, one `<ruddr-watch>` block of the lines a watch prints. A
/// note typed in counts as given once hc took it, and one a watch took is
/// never typed; a paused or pausing agent gets it once it's back and ready,
/// after what was held for it.
void main() {
  withServerpod('Your notes reach their agent', (sessionBuilder, _) {
    /// Opens shell/p1 [window] for [caller], waited for, and returns its
    /// row's id.
    Future<int> openWindow(DecisionWorld world, Teammate caller) async {
      await world.decisions.open(
        caller.token,
        topic: 'shell',
        kind: DecisionKind.one,
        waits: true,
        markdown: window,
      );
      return (await world.rowsOf(caller)).single.id!;
    }

    /// Holds hc's answers to what is typed into [agentId] until [release]
    /// completes.
    void holdSends(DecisionWorld world, String agentId, Future<void> release) {
      final normal = world.chats.core.onCall;
      world.chats.core.onCall = (method, params) =>
          method == 'terminal.send' && params['terminal'] == agentId
          ? release.then((_) => normal(method, params))
          : normal(method, params);
    }

    /// The next change of [decisionId]'s row that holds its watch had up
    /// to [number].
    Future<DecisionEvent> watchedUpTo(
      DecisionWorld world,
      int decisionId,
      int number,
    ) => world.decisions.watch().firstWhere(
      (event) =>
          event.decision?.id == decisionId &&
          event.decision?.watchedUpTo == number,
    );

    group(
      'Given shell/p1 "Where does the live app\'s window go?" waiting, opened by its agent, '
      'and no watch of its agent waiting,',
      () {
        late DecisionWorld world;
        late Teammate agent;
        late int decisionId;

        setUp(() async {
          world = await DecisionWorld.start(
            sessionBuilder,
            hold: Duration.zero,
            typesNotes: true,
          );
          agent = await world.coordinatorOf('app');
          decisionId = await openWindow(world, agent);
        });

        test(
          'when you note "Too small" on A, '
          'then its agent is typed the line a watch prints, in a ruddr-watch block of its own.',
          () async {
            await world.decisions.note(
              decisionId,
              version: 1,
              pin: 'A',
              text: 'Too small',
            );
            await until(() => world.typedInto(agent.agent.id).isNotEmpty);

            expect(world.typedInto(agent.agent.id), [tooSmall]);
          },
        );

        test(
          'when you note "Too small" on A, and its agent watches once hc took it, '
          'then the watch is given nothing.',
          () async {
            final counted = watchedUpTo(world, decisionId, 1);
            await world.decisions.note(
              decisionId,
              version: 1,
              pin: 'A',
              text: 'Too small',
            );
            await counted;
            final given = await world.decisions.nextNotes(agent.token);

            expect(given, '');
          },
        );
      },
    );

    group(
      'Given shell/p1 "Where does the live app\'s window go?" waiting, opened by its agent, '
      'its agent working on a turn, and no watch of its waiting,',
      () {
        late DecisionWorld world;
        late Teammate agent;
        late int decisionId;

        setUp(() async {
          world = await DecisionWorld.start(
            sessionBuilder,
            hold: Duration.zero,
            typesNotes: true,
          );
          agent = await world.coordinatorOf('app');
          decisionId = await openWindow(world, agent);
          world.chats.terminals.status(agent.agent.id, 'working');
          await until(
            () =>
                world.chats.agents.agents[agent.agent.id]?.status?.state ==
                AgentState.working,
          );
        });

        test(
          'when you note "Too small" on A, '
          'then it is typed in at once, mid-turn.',
          () async {
            await world.decisions.note(
              decisionId,
              version: 1,
              pin: 'A',
              text: 'Too small',
            );
            await until(() => world.typedInto(agent.agent.id).isNotEmpty);

            expect(world.typedInto(agent.agent.id), [tooSmall]);
          },
        );
      },
    );

    group(
      'Given shell/p1 "Where does the live app\'s window go?" waiting, opened by its agent, '
      'and its agent watching, its watch holding a minute,',
      () {
        late DecisionWorld world;
        late Teammate agent;
        late int decisionId;
        late Future<String> watching;

        setUp(() async {
          world = await DecisionWorld.start(
            sessionBuilder,
            hold: const Duration(minutes: 1),
            typesNotes: true,
          );
          agent = await world.coordinatorOf('app');
          decisionId = await openWindow(world, agent);
          watching = world.decisions.nextNotes(agent.token);
          // The watch looks for notes before this read, in the order the
          // server takes them: it waits by the time the read answers.
          await world.decisions.show(agent.token, 'shell/p1');
        });

        test(
          'when you note "Too small" on A, '
          'then the watch is given it.',
          () async {
            await world.decisions.note(
              decisionId,
              version: 1,
              pin: 'A',
              text: 'Too small',
            );

            expect(await watching, 'shell/p1 note n1 on A · “Too small”');
          },
        );

        test(
          'when you note "Too small" on A, and send "Go on" once the watch was given it, '
          'then "Go on" is all its agent is typed.',
          () async {
            await world.decisions.note(
              decisionId,
              version: 1,
              pin: 'A',
              text: 'Too small',
            );
            await watching;
            // What the watch's end would type goes first, in the order the
            // server takes the decisions' writes: in its lane by then.
            await world.decisions.show(agent.token, 'shell/p1');
            await world.chats.agents.send(agent.agent.id, 'Go on');
            await until(
              () => world.typedInto(agent.agent.id).contains('Go on'),
            );

            expect(world.typedInto(agent.agent.id), ['Go on']);
          },
        );
      },
    );

    group(
      'Given shell/p1 "Where does the live app\'s window go?" waiting, opened by its agent, '
      'and its agent\'s watch that answered with nothing, its 5 s not run out,',
      () {
        late DecisionWorld world;
        late Teammate agent;
        late int decisionId;
        late TimerGate grace;

        setUp(() async {
          world = await DecisionWorld.start(
            sessionBuilder,
            hold: Duration.zero,
            typesNotes: true,
          );
          agent = await world.coordinatorOf('app');
          decisionId = await openWindow(world, agent);
          grace = TimerGate(const Duration(seconds: 5));
          await grace.run(() => world.decisions.nextNotes(agent.token));
        });

        test(
          'when you note "Too small" on A, and its agent watches again, '
          'then the watch is given it.',
          () async {
            await world.decisions.note(
              decisionId,
              version: 1,
              pin: 'A',
              text: 'Too small',
            );
            final given = await world.decisions.nextNotes(agent.token);

            expect(given, 'shell/p1 note n1 on A · “Too small”');
          },
        );

        test(
          'when you note "Too small" on A, and the 5 s run out with no watch after it, '
          'then it is typed into its agent.',
          () async {
            await world.decisions.note(
              decisionId,
              version: 1,
              pin: 'A',
              text: 'Too small',
            );
            grace.fire();
            await until(() => world.typedInto(agent.agent.id).isNotEmpty);

            expect(world.typedInto(agent.agent.id), [tooSmall]);
          },
        );
      },
    );

    group(
      'Given shell/p1 "Where does the live app\'s window go?" waiting, opened by its agent, '
      'and your note "Too small" on A going into its agent, hc\'s answer held,',
      () {
        late DecisionWorld world;
        late Teammate agent;
        late int decisionId;
        late Completer<void> release;

        setUp(() async {
          world = await DecisionWorld.start(
            sessionBuilder,
            hold: Duration.zero,
            typesNotes: true,
          );
          agent = await world.coordinatorOf('app');
          decisionId = await openWindow(world, agent);
          release = Completer<void>();
          addTearDown(() {
            if (!release.isCompleted) release.complete();
          });
          holdSends(world, agent.agent.id, release.future);
          await world.decisions.note(
            decisionId,
            version: 1,
            pin: 'A',
            text: 'Too small',
          );
          await until(() => world.typedInto(agent.agent.id).isNotEmpty);
        });

        test(
          'when its agent watches, '
          'then it is given nothing.',
          () async {
            final given = await world.decisions.nextNotes(agent.token);

            expect(given, '');
          },
        );

        test(
          'when you answer A with "Docked.", and hc takes the note after it, '
          'then the answer is typed in after the note, in a block of its own.',
          () async {
            await world.decisions.answer(
              decisionId,
              version: 1,
              options: ['A'],
              note: 'Docked.',
            );
            release.complete();
            await until(() => world.typedInto(agent.agent.id).length == 2);

            expect(world.typedInto(agent.agent.id), [tooSmall, docked]);
          },
        );
      },
    );

    group(
      'Given shell/p1 "Where does the live app\'s window go?" waiting, opened by its agent, '
      'your note "Too small" on A going into its agent, hc\'s answer held, '
      'and its agent watching meanwhile, its watch holding a minute,',
      () {
        late DecisionWorld world;
        late Teammate agent;
        late Completer<void> release;
        late Future<String> watching;

        setUp(() async {
          world = await DecisionWorld.start(
            sessionBuilder,
            hold: const Duration(minutes: 1),
            typesNotes: true,
          );
          agent = await world.coordinatorOf('app');
          final decisionId = await openWindow(world, agent);
          release = Completer<void>();
          addTearDown(() {
            if (!release.isCompleted) release.complete();
          });
          holdSends(world, agent.agent.id, release.future);
          await world.decisions.note(
            decisionId,
            version: 1,
            pin: 'A',
            text: 'Too small',
          );
          await until(() => world.typedInto(agent.agent.id).isNotEmpty);
          watching = world.decisions.nextNotes(agent.token);
          // The watch looks for notes before this read, in the order the
          // server takes them: it waits by the time the read answers.
          await world.decisions.show(agent.token, 'shell/p1');
        });

        test(
          'when hc refuses the note as blocked, '
          'then the watch is given it.',
          () async {
            world.chats.terminals.refuseSend = 'blocked';
            release.complete();

            expect(await watching, 'shell/p1 note n1 on A · “Too small”');
          },
        );
      },
    );

    group(
      'Given shell/p1 "Where does the live app\'s window go?" waiting, opened by its agent, '
      'your note "Too small" on A going into its agent, hc\'s answer held, '
      'and its agent ready meanwhile,',
      () {
        late DecisionWorld world;
        late Teammate agent;
        late Completer<void> release;

        setUp(() async {
          world = await DecisionWorld.start(
            sessionBuilder,
            hold: Duration.zero,
            typesNotes: true,
          );
          agent = await world.coordinatorOf('app');
          final decisionId = await openWindow(world, agent);
          release = Completer<void>();
          addTearDown(() {
            if (!release.isCompleted) release.complete();
          });
          // The first send into the agent, refused once let go.
          final normal = world.chats.core.onCall;
          var first = true;
          world.chats.core.onCall = (method, params) {
            if (method != 'terminal.send' ||
                params['terminal'] != agent.agent.id ||
                !first) {
              return normal(method, params);
            }
            first = false;
            return release.future.then<Object?>(
              (_) => throw FakeHcError('blocked', 'refused: blocked'),
            );
          };
          await world.decisions.note(
            decisionId,
            version: 1,
            pin: 'A',
            text: 'Too small',
          );
          await until(() => world.typedInto(agent.agent.id).isNotEmpty);
          world.chats.terminals.status(agent.agent.id, 'idle');
          await until(
            () =>
                world.chats.agents.agents[agent.agent.id]?.status?.state ==
                AgentState.idle,
          );
        });

        test(
          'when hc refuses the note as blocked, '
          'then it is typed in again at once.',
          () async {
            release.complete();
            await until(() => world.typedInto(agent.agent.id).length == 2);

            expect(world.typedInto(agent.agent.id), [tooSmall, tooSmall]);
          },
        );
      },
    );

    group(
      'Given shell/p1 "Where does the live app\'s window go?" waiting, opened by its agent, '
      'its agent blocked on a card, and hc refusing what is typed into it,',
      () {
        late DecisionWorld world;
        late Teammate agent;
        late int decisionId;

        setUp(() async {
          world = await DecisionWorld.start(
            sessionBuilder,
            hold: Duration.zero,
            typesNotes: true,
          );
          agent = await world.coordinatorOf('app');
          decisionId = await openWindow(world, agent);
          world.chats.terminals
            ..status(agent.agent.id, 'blocked')
            ..refuseSend = 'blocked';
          await until(
            () =>
                world.chats.agents.agents[agent.agent.id]?.status?.state ==
                AgentState.blocked,
          );
        });

        test(
          'when you note "Too small" on A, and its agent is ready again after hc refused it, '
          'then it is typed in again.',
          () async {
            await world.decisions.note(
              decisionId,
              version: 1,
              pin: 'A',
              text: 'Too small',
            );
            await until(() => world.typedInto(agent.agent.id).isNotEmpty);
            world.chats.terminals
              ..refuseSend = null
              ..status(agent.agent.id, 'idle');
            await until(() => world.typedInto(agent.agent.id).length == 2);

            expect(world.typedInto(agent.agent.id), [tooSmall, tooSmall]);
          },
        );

        test(
          'when you note "Too small" on A, and its agent\'s turn is done after hc refused it, '
          'then it is typed in again.',
          () async {
            await world.decisions.note(
              decisionId,
              version: 1,
              pin: 'A',
              text: 'Too small',
            );
            await until(() => world.typedInto(agent.agent.id).isNotEmpty);
            world.chats.terminals
              ..refuseSend = null
              ..status(agent.agent.id, 'done');
            await until(() => world.typedInto(agent.agent.id).length == 2);

            expect(world.typedInto(agent.agent.id), [tooSmall, tooSmall]);
          },
        );

        test(
          'when you note "Too small" on A, its agent is ready again after hc refused it, '
          'and watches once hc took it, '
          'then the watch is given nothing.',
          () async {
            final counted = watchedUpTo(world, decisionId, 1);
            await world.decisions.note(
              decisionId,
              version: 1,
              pin: 'A',
              text: 'Too small',
            );
            await until(() => world.typedInto(agent.agent.id).isNotEmpty);
            world.chats.terminals
              ..refuseSend = null
              ..status(agent.agent.id, 'idle');
            await counted;
            final given = await world.decisions.nextNotes(agent.token);

            expect(given, '');
          },
        );
      },
    );

    group(
      'Given shell/p1 "Where does the live app\'s window go?" waiting, opened by its agent, '
      'its agent ready, and hc gone,',
      () {
        late DecisionWorld world;
        late Teammate agent;
        late int decisionId;

        setUp(() async {
          world = await DecisionWorld.start(
            sessionBuilder,
            hold: Duration.zero,
            typesNotes: true,
          );
          agent = await world.coordinatorOf('app');
          decisionId = await openWindow(world, agent);
          world.chats.terminals.status(agent.agent.id, 'idle');
          await until(
            () =>
                world.chats.agents.agents[agent.agent.id]?.status?.state ==
                AgentState.idle,
          );
          await world.chats.core.down();
          await until(() => !world.chats.agents.gateway.connected);
        });

        test(
          'when you note "Too small" on A, and hc is back once it couldn\'t take it, '
          'then it is typed into its agent.',
          () async {
            await world.decisions.note(
              decisionId,
              version: 1,
              pin: 'A',
              text: 'Too small',
            );
            await until(
              () => world.logLines.any(
                (line) => line.startsWith(
                  'chat ${agent.chatId}\'s agent didn\'t take its notes',
                ),
              ),
            );
            await world.chats.core.restart(
              seq: 0,
              terminals: world.chats.terminals.records.values.toList(),
            );
            await until(() => world.typedInto(agent.agent.id).isNotEmpty);

            expect(world.typedInto(agent.agent.id), [tooSmall]);
          },
        );
      },
    );

    group(
      'Given shell/p1 "Where does the live app\'s window go?" waiting, opened by its agent, '
      'its agent\'s turn done, and hc gone,',
      () {
        late DecisionWorld world;
        late Teammate agent;
        late int decisionId;

        setUp(() async {
          world = await DecisionWorld.start(
            sessionBuilder,
            hold: Duration.zero,
            typesNotes: true,
          );
          agent = await world.coordinatorOf('app');
          decisionId = await openWindow(world, agent);
          world.chats.terminals.status(agent.agent.id, 'done');
          await until(
            () =>
                world.chats.agents.agents[agent.agent.id]?.status?.state ==
                AgentState.done,
          );
          await world.chats.core.down();
          await until(() => !world.chats.agents.gateway.connected);
        });

        test(
          'when you note "Too small" on A, and hc is back once it couldn\'t take it, '
          'then it is typed into its agent.',
          () async {
            await world.decisions.note(
              decisionId,
              version: 1,
              pin: 'A',
              text: 'Too small',
            );
            await until(
              () => world.logLines.any(
                (line) => line.startsWith(
                  'chat ${agent.chatId}\'s agent didn\'t take its notes',
                ),
              ),
            );
            await world.chats.core.restart(
              seq: 0,
              terminals: world.chats.terminals.records.values.toList(),
            );
            await until(() => world.typedInto(agent.agent.id).isNotEmpty);

            expect(world.typedInto(agent.agent.id), [tooSmall]);
          },
        );
      },
    );

    group(
      'Given shell/p1 "Where does the live app\'s window go?" waiting, opened by its agent, '
      'and its agent paused,',
      () {
        late DecisionWorld world;
        late Teammate agent;
        late int decisionId;

        setUp(() async {
          world = await DecisionWorld.start(
            sessionBuilder,
            hold: Duration.zero,
            typesNotes: true,
          );
          agent = await world.coordinatorOf('app');
          decisionId = await openWindow(world, agent);
          await world.pause(
            agent,
            session: '5d0c7a21-0000-4000-8000-000000000001',
          );
        });

        test(
          'when you note "Too small" on A, answer A with "Docked." after it, '
          'and its agent is back and ready, '
          'then both are typed into it in one block, the note first.',
          () async {
            await world.decisions.note(
              decisionId,
              version: 1,
              pin: 'A',
              text: 'Too small',
            );
            await world.decisions.answer(
              decisionId,
              version: 1,
              options: ['A'],
              note: 'Docked.',
            );
            await world.chats.agents.resume(agent.chatId);
            final back = await world.readyBack(agent.chatId);
            await until(() => world.typedInto(back.id).isNotEmpty);

            expect(world.typedInto(back.id), [
              '<ruddr-watch>\n'
                  'shell/p1 note n1 on A · “Too small”\n'
                  'shell/p1 answer n2: A · “Docked.”\n'
                  '</ruddr-watch>',
            ]);
          },
        );

        test(
          'when you note "Too small" on A, '
          'and its agent comes back ready before hc answers its resume, '
          'then the note is typed into it.',
          () async {
            await world.decisions.note(
              decisionId,
              version: 1,
              pin: 'A',
              text: 'Too small',
            );
            world.chats.terminals.onRun = (terminal) =>
                world.chats.terminals.status(terminal, 'idle');
            final back = await world.chats.agents.resume(agent.chatId);
            await until(() => world.typedInto(back.id).isNotEmpty);

            expect(world.typedInto(back.id), [tooSmall]);
          },
        );

        test(
          'when you note "Too small" on A, '
          'and its agent comes back with its turn done before hc answers its resume, '
          'then the note is typed into it.',
          () async {
            await world.decisions.note(
              decisionId,
              version: 1,
              pin: 'A',
              text: 'Too small',
            );
            world.chats.terminals.onRun = (terminal) =>
                world.chats.terminals.status(terminal, 'done');
            final back = await world.chats.agents.resume(agent.chatId);
            await until(() => world.typedInto(back.id).isNotEmpty);

            expect(world.typedInto(back.id), [tooSmall]);
          },
        );

        test(
          'when you note "Too small" on A, the server restarts, '
          'and its agent is back and ready, '
          'then the note is typed into it.',
          () async {
            await world.decisions.note(
              decisionId,
              version: 1,
              pin: 'A',
              text: 'Too small',
            );
            await world.restart();
            await world.chats.agents.resume(agent.chatId);
            final back = await world.readyBack(agent.chatId);
            await until(() => world.typedInto(back.id).isNotEmpty);

            expect(world.typedInto(back.id), [tooSmall]);
          },
        );

        test(
          'when you note "Too small" on A, send "Go on" after it, '
          'and its agent is back and ready, '
          'then "Go on" goes in first, and the note after it.',
          () async {
            await world.decisions.note(
              decisionId,
              version: 1,
              pin: 'A',
              text: 'Too small',
            );
            await world.chats.agents.sendToChat(agent.chatId, 'Go on');
            final back = await world.readyBack(agent.chatId);
            await until(() => world.typedInto(back.id).length == 2);

            expect(world.typedInto(back.id), ['Go on', tooSmall]);
          },
        );
      },
    );

    group(
      'Given shell/p1 "Where does the live app\'s window go?" waiting, opened by its agent, '
      'and its agent marked pausing,',
      () {
        late DecisionWorld world;
        late Teammate agent;
        late int decisionId;

        setUp(() async {
          world = await DecisionWorld.start(
            sessionBuilder,
            hold: Duration.zero,
            typesNotes: true,
          );
          agent = await world.coordinatorOf('app');
          decisionId = await openWindow(world, agent);
          await world.chats.agents.markPausing(
            agent.chatId,
            '5d0c7a21-0000-4000-8000-000000000002',
            ready: () => true,
          );
        });

        test(
          'when you note "Too small" on A, its agent pauses, and is back and ready, '
          'then the note is typed into the agent that came back alone.',
          () async {
            await world.decisions.note(
              decisionId,
              version: 1,
              pin: 'A',
              text: 'Too small',
            );
            await world.chats.agents.endForPause(agent.chatId);
            await world.chats.agents.resume(agent.chatId);
            final back = await world.readyBack(agent.chatId);
            await until(() => world.typedInto(back.id).isNotEmpty);

            expect(
              [world.typedInto(agent.agent.id), world.typedInto(back.id)],
              [
                <String>[],
                [tooSmall],
              ],
            );
          },
        );
      },
    );
  }, rollbackDatabase: RollbackDatabase.disabled);
}
