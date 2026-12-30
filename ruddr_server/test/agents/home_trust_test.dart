import 'dart:convert';
import 'dart:io';

import 'package:ruddr_server/src/generated/protocol.dart';
import 'package:ruddr_server/src/projects/agent_keeps.dart';
import 'package:test/test.dart';

import '../chats/support/chat_world.dart';
import '../contract/support/kit.dart';
import '../hc/support/waits.dart';
import '../integration/test_tools/serverpod_test_tools.dart';
import '../transcripts/support/fixtures.dart' show scratchFolder;
import 'support/outside_homes.dart';

/// A Claude started in your home (S612): Claude's trust there would reach
/// every folder below it in no repository, so nothing is saved, Claude asks,
/// and Ruddr answers its question Yes for that session, as you asked for the
/// chat. Its question's screen is its kit's, as hc read it on a live Claude.
void main() {
  withServerpod('A chat in your home', (sessionBuilder, _) {
    final question =
        Kit.named('claude').json('screens/trust.json')['text']! as String;

    var sessions = 0;

    /// A session id of its own for each bring-in: the database is shared.
    String newSession() =>
        '0b0e5d9c-aaaa-4a1a-8a1a-${'${6200 + sessions++}'.padLeft(12, '0')}';

    /// [world]'s agent [id] stops at its trust question, as Claude does
    /// before its session starts.
    void asks(ChatWorld world, String id) {
      world.terminals.screens[id] = question;
      world.terminals.status(
        id,
        'blocked',
        kind: 'permission',
        msg: 'trust this folder',
        turn: 0,
      );
    }

    /// A world whose home is [home], whose Claude goes to its prompt once
    /// its question is answered when [takes], and a dialog of its own shows
    /// [dialogAfter] after it opened: longer than a test runs unless given,
    /// so a slow machine shows none before it's answered. A session of
    /// [outside]'s coming in loads only once its question is answered. On the
    /// hc and the terminals [after] left when given, as its server started
    /// again.
    Future<ChatWorld> worldIn(
      String home, {
      bool takes = true,
      Duration dialogAfter = const Duration(hours: 1),
      OutsideHomes? outside,
      ChatWorld? after,
    }) async {
      final world = await ChatWorld.start(
        sessionBuilder,
        home: home,
        keeps: AgentKeeps.of(const {}, home),
        dialogAfter: dialogAfter,
        outside: outside?.sessions,
        core: after?.core,
        terminals: after?.terminals,
        sessionPoll: const Duration(milliseconds: 20),
      );
      world.terminals.nextLoads = outside == null;
      if (takes) {
        world.terminals.onKeys = (id, keys) {
          if (keys.last != 'enter') return;
          world.terminals.screens[id] = '❯ ';
          if (outside != null) world.terminals.loadLate(id);
          world.terminals.status(id, 'idle', turn: 0);
        };
      }
      return world;
    }

    /// What each view of [agentId] asked of you, from now on: the ids of its
    /// cards.
    Set<String> cardsOf(ChatWorld world, String agentId) {
      final cards = <String>{};
      final views = world.agents.watchFleet().listen((event) {
        for (final card in event.agent?.pendingApprovals ?? const []) {
          if (event.agent?.id == agentId) cards.add(card.id);
        }
      });
      addTearDown(views.cancel);
      return cards;
    }

    /// The cards [agentId]'s view shows you now.
    List<String> cardsNow(ChatWorld world, String agentId) => [
      for (final card
          in world.agents.agents[agentId]?.pendingApprovals ?? const [])
        card.id,
    ];

    Future<void> untilReady(ChatWorld world, int chatId) => until(
      () => world.agents.agentOf(chatId)?.status?.state == AgentState.idle,
      what: 'its agent ready',
    );

    /// Waits until the session chat [chatId] brings in is in: its question
    /// answered, which comes a while after its launch returns, then loaded,
    /// and its agent at its prompt.
    Future<void> untilIn(ChatWorld world, int chatId) async {
      await until(
        () => world.terminals.pressed.isNotEmpty,
        what: 'its question answered',
      );
      await until(
        () => switch (world.list.rowOf(chatId)) {
          final row? => row.comingIn == null,
          null => false,
        },
        what: 'its session in',
      );
      await untilReady(world, chatId);
    }

    group('Given a home in no repository,', () {
      late String home;
      late ChatWorld world;

      setUp(() async {
        home = (await scratchFolder()).path;
        world = await worldIn(home);
      });

      group(
        'when you start a Claude chat in it and Claude asks whether it trusts it,',
        () {
          late AgentView agent;
          late Set<String> cards;

          setUp(() async {
            agent = await world.launch(cwd: home);
            cards = cardsOf(world, agent.id);
            asks(world, agent.id);
            await untilReady(world, agent.chatId);
          });

          test('then Yes is chosen in its terminal, once.', () {
            expect(world.terminals.pressed, ['${agent.id} down enter']);
          });

          test('then the chat never shows you the question.', () {
            expect(cards, isEmpty);
          });

          test("then Claude's config trusts no folder.", () {
            expect(_claudeTrusts(home), isEmpty);
          });
        },
      );
    });

    group(
      'Given a paused Claude chat in your home, its question answered as it started,',
      () {
        late String home;
        late ChatWorld world;
        late AgentView first;

        setUp(() async {
          home = (await scratchFolder()).path;
          world = await worldIn(home);
          first = await world.launch(cwd: home);
          asks(world, first.id);
          await untilReady(world, first.chatId);
          await world.pause(
            first.chatId,
            session: '0b0e5d9c-aaaa-4a1a-8a1a-000000006121',
          );
        });

        group('when you resume it and Claude asks again,', () {
          late AgentView agent;

          setUp(() async {
            await world.agents.resume(first.chatId);
            agent = world.agents.agentOf(first.chatId)!;
            asks(world, agent.id);
            await untilReady(world, first.chatId);
          });

          test(
            "then Yes is chosen in its new terminal, and Claude's config trusts no folder.",
            () {
              expect(
                [world.terminals.pressed.last, _claudeTrusts(home)],
                ['${agent.id} down enter', isEmpty],
              );
            },
          );
        });

        group('when you start it fresh and Claude asks again,', () {
          late AgentView agent;

          setUp(() async {
            await world.agents.startFresh(first.chatId);
            agent = world.agents.agentOf(first.chatId)!;
            asks(world, agent.id);
            await untilReady(world, first.chatId);
          });

          test(
            "then Yes is chosen in its new terminal, and Claude's config trusts no folder.",
            () {
              expect(
                [world.terminals.pressed.last, _claudeTrusts(home)],
                ['${agent.id} down enter', isEmpty],
              );
            },
          );
        });
      },
    );

    group(
      'Given a Claude session at rest in your home, in a process of its own,',
      () {
        late String home;
        late String session;
        late ChatWorld world;

        setUp(() async {
          home = (await scratchFolder()).path;
          session = newSession();
          final homes = await OutsideHomes.create();
          await homes.claudeSession(session, cwd: home);
          await homes.claudeRuns(session);
          world = await worldIn(home, outside: homes);
        });

        group('when you bring it in and Claude asks before it loads it,', () {
          late AgentView agent;

          setUp(() async {
            world.terminals.onRun = (id) => asks(world, id);
            agent = await world.agents.launch(
              LaunchRequest(
                kind: AgentKind.claude,
                cwd: home,
                session: session,
                stop: true,
              ),
            );
            await untilIn(world, agent.chatId);
          });

          test('then it comes in, Yes chosen in its terminal once.', () {
            expect(
              [
                world.agents.agentOf(agent.chatId)?.live,
                world.terminals.pressed,
              ],
              [
                true,
                ['${agent.id} down enter'],
              ],
            );
          });

          test("then Claude's config trusts no folder.", () {
            expect(_claudeTrusts(home), isEmpty);
          });
        });
      },
    );

    group(
      'Given a Claude session busy in your home in a process of its own, brought in and waiting for its turn there to end,',
      () {
        late String home;
        late OutsideHomes homes;
        late OutsideProcess process;
        late String session;
        late ChatWorld world;
        late int chatId;

        setUp(() async {
          home = (await scratchFolder()).path;
          session = newSession();
          homes = await OutsideHomes.create();
          await homes.claudeSession(session, cwd: home);
          process = await OutsideProcess.start();
          await homes.record(
            process.pid,
            sessionId: session,
            procStart: process.procStart,
            status: 'busy',
          );
          world = await worldIn(home, outside: homes);
          chatId = (await world.agents.beginBringIn(
            LaunchRequest(kind: AgentKind.claude, cwd: home, session: session),
          )).chatId;
          await until(
            () => world.list.rowOf(chatId)?.comingIn == ComingIn.afterTurn,
            what: 'its wait for its turn there',
          );
        });

        test(
          'when its turn there ends and Claude asks before it loads it here, '
          'then it comes in, Yes chosen in its terminal once.',
          () async {
            world.terminals.onRun = (id) => asks(world, id);
            await homes.record(
              process.pid,
              sessionId: session,
              procStart: process.procStart,
              status: 'idle',
            );
            await untilIn(world, chatId);

            expect(world.terminals.pressed, [
              '${world.agents.agentOf(chatId)!.id} down enter',
            ]);
          },
        );
      },
    );

    group(
      'Given a Claude session busy in your home in a process of its own, brought in and waiting for its turn there as its server stopped,',
      () {
        late String home;
        late OutsideHomes homes;
        late OutsideProcess process;
        late String session;
        late ChatWorld before;
        late int chatId;

        setUp(() async {
          home = (await scratchFolder()).path;
          session = newSession();
          homes = await OutsideHomes.create();
          await homes.claudeSession(session, cwd: home);
          process = await OutsideProcess.start();
          await homes.record(
            process.pid,
            sessionId: session,
            procStart: process.procStart,
            status: 'busy',
          );
          before = await worldIn(home, outside: homes);
          chatId = (await before.agents.beginBringIn(
            LaunchRequest(kind: AgentKind.claude, cwd: home, session: session),
          )).chatId;
          await until(
            () => before.list.rowOf(chatId)?.comingIn == ComingIn.afterTurn,
            what: 'its wait for its turn there',
          );
          await before.close();
        });

        test(
          'when the server starts again, its turn there ends and Claude asks before it loads it here, '
          'then it comes in, Yes chosen in its terminal once.',
          () async {
            final after = await worldIn(home, outside: homes, after: before);
            after.terminals.onRun = (id) => asks(after, id);
            await homes.record(
              process.pid,
              sessionId: session,
              procStart: process.procStart,
              status: 'idle',
            );
            await untilIn(after, chatId);

            expect(after.terminals.pressed, [
              '${after.agents.agentOf(chatId)!.id} down enter',
            ]);
          },
        );
      },
    );

    group(
      'Given a Claude chat in your home asking whether it trusts it, as its server stopped before it answered,',
      () {
        late String home;
        late ChatWorld before;
        late AgentView agent;

        setUp(() async {
          home = (await scratchFolder()).path;
          before = await worldIn(home);
          agent = await before.launch(cwd: home);
          await before.close();
          asks(before, agent.id);
        });

        test(
          'when the server starts again, '
          'then Yes is chosen in its terminal, once.',
          () async {
            final after = await worldIn(home, after: before);
            await untilReady(after, agent.chatId);

            expect(after.terminals.pressed, ['${agent.id} down enter']);
          },
        );
      },
    );

    group('Given a Claude whose trust question takes no answer,', () {
      late String home;
      late ChatWorld world;

      setUp(() async {
        home = (await scratchFolder()).path;
        world = await worldIn(
          home,
          takes: false,
          dialogAfter: const Duration(milliseconds: 100),
        );
      });

      test(
        'when you start a chat in your home and it asks, '
        'then Yes is chosen once, and the chat shows you the question.',
        () async {
          final agent = await world.launch(cwd: home);
          asks(world, agent.id);
          await until(
            () =>
                world.terminals.pressed.isNotEmpty &&
                cardsNow(world, agent.id).isNotEmpty,
            what: 'its answer and its card',
          );

          expect(
            [world.terminals.pressed, cardsNow(world, agent.id)],
            [
              ['${agent.id} down enter'],
              ['dialog:${agent.id}:0'],
            ],
          );
        },
      );
    });

    group(
      "Given a folder below your home, and Claude's config, which can't be written,",
      () {
        late String notes;
        late ChatWorld world;

        setUp(() async {
          final home = (await scratchFolder()).path;
          notes = '$home/notes';
          await Directory(notes).create();
          await File('$home/.claude.json').writeAsString('[]');
          world = await worldIn(
            home,
            dialogAfter: const Duration(milliseconds: 100),
          );
        });

        test(
          'when you start a Claude chat in that folder and Claude asks whether it trusts it, '
          'then no key is pressed, and the chat shows you the question.',
          () async {
            final agent = await world.launch(cwd: notes);
            asks(world, agent.id);
            await until(
              () => cardsNow(world, agent.id).isNotEmpty,
              what: 'its card',
            );

            expect(
              [world.terminals.pressed, cardsNow(world, agent.id)],
              [
                isEmpty,
                ['dialog:${agent.id}:0'],
              ],
            );
          },
        );
      },
    );
  }, rollbackDatabase: RollbackDatabase.disabled);
}

/// The folders Claude's config in [home] trusts, as it is now.
Set<String> _claudeTrusts(String home) {
  final config = File('$home/.claude.json');
  if (!config.existsSync()) return const {};
  final read = jsonDecode(config.readAsStringSync()) as Map;
  return {
    for (final MapEntry(:key, :value)
        in ((read['projects'] as Map?) ?? const {}).entries)
      if ((value as Map)['hasTrustDialogAccepted'] == true) key as String,
  };
}
