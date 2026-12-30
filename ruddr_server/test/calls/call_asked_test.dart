import 'package:ruddr_server/src/chats/chat_deletes.dart';
import 'package:ruddr_server/src/generated/protocol.dart';
import 'package:test/test.dart';

import '../decisions/support/decision_world.dart';
import '../integration/test_tools/serverpod_test_tools.dart';
import '../team/support/team_support.dart';
import 'support/call_world.dart';

/// Deletes chat [chatId] of [world], as you do on the list.
Future<void> deleteChat(CallWorld world, int chatId) => ChatDeletes(
  agents: world.chats.agents,
  list: world.chats.list,
  transcripts: world.chats.transcripts,
  asks: world.chats.asks,
  decisions: world.decisions.decisions,
).delete(chatId);

/// Which of the calls an app asks about have gone (A643), as a desktop asks
/// about its notifications that stand: it hears at once of those gone before
/// it asked, as while it was closed, and of each as it goes, by the rule a
/// phone's push is taken down by (S112).
void main() {
  withServerpod('Which calls have gone', (sessionBuilder, _) {
    group(
      'Given a desktop behind, an agent\'s Allow? for "git push" its notification,',
      () {
        late CallWorld world;
        late AgentView agent;
        late Watching desktop;
        late int ask;

        setUp(() async {
          world = await CallWorld.start(sessionBuilder);
          agent = await world.launch();
          desktop = watchAs(world, desktopAt(front: false, shown: const []));
          await world.ask(agent, 'git push');
          await world.made();
          ask = desktop.calls.single.id;
          desktop.asks([ask]);
          await world.made();
        });

        /// You allow it on the phone, and its agent goes on.
        Future<void> allowIt() async {
          world.hookTakes(agent, 'allow');
          await world.statusOf(agent, 'working');
          await world.made();
        }

        test('when nothing answers it, '
            'then the desktop hears of none gone.', () {
          expect(desktop.gones, isEmpty);
        });

        test('when you answer it on the phone, '
            'then the desktop hears that it has gone, once.', () async {
          await allowIt();

          expect(desktop.gones, [ask]);
        });

        test(
          'when you answer it on the phone with the desktop closed, and the desktop opens again, '
          'then it hears that the ask has gone.',
          () async {
            await allowIt();

            final opened = watchAs(
              world,
              desktopAt(front: true, shown: const [], asks: [ask]),
            );
            await world.made();

            expect(opened.gones, [ask]);
          },
        );

        test(
          'when the server restarts, and the desktop asks about it before the apps had their 6 s to come back, '
          'then the desktop hears of none gone, before or after.',
          () async {
            await world.restart(comesBack: const Duration(seconds: 6));
            final back = watchAs(
              world,
              desktopAt(front: false, shown: const [], asks: [ask]),
            );
            await world.made();
            final before = [...back.gones];
            world.advance(const Duration(seconds: 6));
            await world.made();

            expect((before.length, back.gones.length), (0, 0));
          },
        );

        test(
          'when you answer it on the phone, the server restarts, and the desktop asks about it, '
          'then the desktop hears that it has gone.',
          () async {
            await allowIt();
            await world.restart();

            final back = watchAs(
              world,
              desktopAt(front: false, shown: const [], asks: [ask]),
            );
            await world.made();

            expect(back.gones, [ask]);
          },
        );

        test('when you delete its chat, '
            'then the desktop hears that it has gone.', () async {
          await deleteChat(world, agent.chatId);
          await world.made();

          expect(desktop.gones, [ask]);
        });

        test(
          'when you answer it on the phone after the desktop asks about it no more, as its notification was opened, '
          'then the desktop hears of none gone.',
          () async {
            desktop.asks(const []);
            await allowIt();

            expect(desktop.gones, isEmpty);
          },
        );
      },
    );

    test(
      'Given an agent that stopped, worked again and stopped anew, each stop a notification on a desktop, '
      'when the desktop opens again, '
      'then it hears that the first stop has gone, and not the second.',
      () async {
        final world = await CallWorld.start(sessionBuilder);
        final agent = await world.launch();
        final desktop = watchAs(
          world,
          desktopAt(front: false, shown: const []),
        );
        await world.statusOf(agent, 'error', msg: 'API Error: 500');
        await world.made();
        await world.statusOf(agent, 'working');
        await world.made();
        await world.statusOf(agent, 'error', msg: 'API Error: 500');
        await world.made();
        final stops = [for (final call in desktop.calls) call.id];

        final opened = watchAs(
          world,
          desktopAt(front: false, shown: const [], asks: stops),
        );
        await world.made();

        expect(
          (stops: stops.length, gone: opened.gones.join(', ')),
          (stops: 2, gone: '${stops.first}'),
        );
      },
    );

    group(
      'Given a coordinator\'s waiting decision "Where does the window go?", a notification on a desktop behind,',
      () {
        late CallWorld world;
        late Teammate caller;
        late Watching desktop;
        late int question;

        setUp(() async {
          world = await CallWorld.start(sessionBuilder);
          desktop = watchAs(world, desktopAt(front: false, shown: const []));
          caller = await world.decisions.coordinatorOf('app');
          await world.statusOf(caller.agent, 'working');
          await world.decisions.decisions.open(
            caller.token,
            topic: 'shell',
            kind: DecisionKind.one,
            waits: true,
            markdown:
                '# Where does the window go?\n## A. Beside the chat\n## B. Below it',
          );
          await world.endTurnOf(caller.agent);
          await world.made();
          question = desktop.calls.single.id;
          desktop.asks([question]);
          await world.made();
        });

        test('when its agent settles it on A, '
            'then the desktop hears that it has gone.', () async {
          await world.decisions.decisions.settle(caller.token, 'shell/p1', [
            'A',
          ]);
          await world.made();

          expect(desktop.gones, [question]);
        });

        test('when you delete its chat, '
            'then the desktop hears that it has gone.', () async {
          await deleteChat(world, caller.chatId);
          await world.made();

          expect(desktop.gones, [question]);
        });

        test(
          'when you delete its chat, the server restarts, and the desktop asks about it, '
          'then the desktop hears that it has gone.',
          () async {
            await deleteChat(world, caller.chatId);
            await world.restart();

            final back = watchAs(
              world,
              desktopAt(front: false, shown: const [], asks: [question]),
            );
            await world.made();

            expect(back.gones, [question]);
          },
        );
      },
    );

    group(
      'Given a coordinator\'s question on its page "design", a notification on a desktop behind, and the page opened since by another coordinator, which took both,',
      () {
        late CallWorld world;
        late Teammate asker;
        late Teammate taker;
        late Watching desktop;
        late int question;

        setUp(() async {
          world = await CallWorld.start(sessionBuilder);
          desktop = watchAs(world, desktopAt(front: false, shown: const []));
          final repository = await gitRepository(name: 'app');
          await writeIn(repository, 'design/index.html', '<p>Drawn</p>');
          final page = '$repository/design/index.html';
          asker = await world.decisions.coordinatorInRepository(repository);
          await world.statusOf(asker.agent, 'working');
          await world.decisions.pages.open(
            asker.token,
            file: page,
            topic: 'design',
          );
          await world.decisions.decisions.open(
            asker.token,
            topic: 'design',
            kind: DecisionKind.one,
            waits: true,
            markdown: '# Where does Try it open?\n## A. Here\n## B. Beside it',
            pageOn: '#rules',
          );
          await world.endTurnOf(asker.agent);
          await world.made();
          question = desktop.calls.single.id;
          desktop.asks([question]);
          taker = await world.decisions.coordinatorBeside(asker);
          await world.decisions.pages.open(
            taker.token,
            file: page,
            topic: 'design',
          );
          await world.made();
        });

        test('when you delete the chat that asked it, '
            'then the desktop hears of none gone.', () async {
          await deleteChat(world, asker.chatId);
          await world.made();

          expect(desktop.gones, isEmpty);
        });

        test('when you delete the chat that took it, '
            'then the desktop hears that it has gone.', () async {
          await deleteChat(world, taker.chatId);
          await world.made();

          expect(desktop.gones, [question]);
        });
      },
    );
  }, rollbackDatabase: RollbackDatabase.disabled);
}
