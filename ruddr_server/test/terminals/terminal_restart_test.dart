import 'package:ruddr_server/src/generated/protocol.dart';
import 'package:test/test.dart';

import '../agents/support/terminal_watch.dart';
import '../hc/support/waits.dart';
import '../integration/test_tools/serverpod_test_tools.dart';
import 'support/terminals_world.dart';

/// A terminal once its PC restarted (A627; terminal.md, *A chat's own
/// terminals*), on a real hc core of the test's own: hc keeps one of yours,
/// ended, and lets go of an agent's as its chat pauses, and what a view of
/// either brings has the app say that it ended, and why.
void main() {
  withServerpod('A terminal after a restart', (sessionBuilder, _) {
    group(
      'Given a chat at rest on its session, its agent\'s terminal open in a view, "All 214 tests passed" on it,',
      () {
        late TerminalsWorld world;
        late Chat chat;
        late String agent;

        setUpAll(() async {
          world = await TerminalsWorld.make(sessionBuilder);
          final folder = await world.folder('app');
          chat = await world.chat(
            folder,
            project: await world.project('app', folder),
            paused: false,
          );
          agent = await world.agentRuns(
            chat,
            script:
                "printf '\\033]7501;state=idle:app=claude\\007'; "
                "echo 'All 214 tests passed'; sleep 600",
            labels: onSession(chat.sessionId!, at: 1000),
          );
          await world.serverStarts();
          await until(
            () => world.agents.agents[agent]?.status?.state == AgentState.idle,
            what: "the agent's rest",
          );
          final before = TerminalWatch.sized(
            (view) => world.agents.sizedTerminal(chat.id!, view),
          )..size(80, 24);
          await before.untilOutputHas('All 214 tests passed');
          await before.close();
        });

        group(
          'when the PC restarts, and the view opens again once hc let go of its terminal,',
          () {
            late TerminalWatch view;

            setUpAll(() async {
              await world.pcRestarts();
              await until(
                () => world.inHc(agent) == null,
                what: "hc to let go of the agent's terminal",
              );
              view = TerminalWatch.sized(
                (view) => world.agents.sizedTerminal(chat.id!, view),
              )..size(80, 24);
              addTearDown(view.close);
              await untilDone(view.ended, "the view's end");
            });

            test(
              "then it gets its end by hc's restart, and when it was, alone.",
              () {
                final end = view.events.single;

                expect(end.kind, TerminalEventKind.ended);
                expect(end.reason, 'stopped_by_restart');
                expect(end.endedAt, isNotNull);
              },
            );
          },
        );
      },
    );

    group(
      'Given a chat\'s terminal with "port 3000 is taken" on its screen,',
      () {
        late TerminalsWorld world;
        late Chat chat;
        late ChatTerminal terminal;

        setUpAll(() async {
          world = await TerminalsWorld.make(sessionBuilder);
          final folder = await world.folder('app');
          chat = await world.chat(
            folder,
            project: await world.project('app', folder),
          );
          await world.serverStarts();
          terminal = await world.terminals.open(chat.id!);
          await world.types(terminal.address, 'echo port 3000 is taken');
          final before = TerminalWatch.sized(
            (view) => world.terminals.view(terminal.address, view),
          )..size(80, 24);
          await before.untilOutputHas('port 3000 is taken');
          await before.close();
        });

        group('when the PC restarts and a view opens on it,', () {
          late TerminalsSeen chatSees;
          late TerminalWatch view;

          setUpAll(() async {
            await world.pcRestarts();
            chatSees = world.watching(world.terminals.watch(chat.id!));
            await chatSees.until(
              (listed) => listed.isNotEmpty,
              what: 'the terminal listed',
            );
            view = TerminalWatch.sized(
              (view) => world.terminals.view(terminal.address, view),
            )..size(80, 24);
            addTearDown(view.close);
            await untilDone(view.ended, 'the view\'s end');
          });

          test('then its chat still lists it, ended, with when it did.', () {
            final listed = chatSees.listed.single;

            expect(listed.running, isFalse);
            expect(listed.endedAt, isNotNull);
          });

          test('then its view ends by hc\'s restart, with no screen left.', () {
            expect(view.text.trim(), isEmpty);
            expect(view.events.last.kind, TerminalEventKind.ended);
            expect(view.events.last.reason, 'stopped_by_restart');
          });
        });
      },
    );
  }, rollbackDatabase: RollbackDatabase.disabled);
}
