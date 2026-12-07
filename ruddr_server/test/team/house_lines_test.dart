import 'package:ruddr_server/src/generated/protocol.dart';
import 'package:test/test.dart';

import '../chats/support/pause_world.dart';
import '../integration/test_tools/serverpod_test_tools.dart';
import 'support/house_world.dart';

/// Each change an agent makes on your ask shows in the chat that called it
/// as done on your ask (S358; SPEC §20; design page 46, house a): a line
/// the server records once the change succeeded, as it records a pause,
/// naming the chat it changed as the server reached it, whatever the agent
/// and whatever its call printed, and the name it showed just before. It
/// comes to the chat's tail as it's kept, and stays on its pages after a
/// restart.
void main() {
  withServerpod('Your housekeeping\'s lines', (builder, _) {
    group(
      'Given a coordinator in project payments and its member implementer, both idle,',
      () {
        late HouseWorld world;
        late AgentView lead;
        late AgentView implementer;

        setUpAll(() async {
          world = await HouseWorld.start(builder, project: 'payments');
          lead = await world.coordinator('s358-lead');
          implementer = await world.member(
            lead,
            role: 'implementer',
            session: 's358-member',
          );
        });

        group(
          'when the implementer renames the chat it names implementer, its own handle, to Checks,',
          () {
            late List<HouseLineHeld> implementers;
            late List<HouseLineHeld> leads;

            setUpAll(() async {
              await world.house.renameChat(
                world.tokenOf(implementer),
                'implementer',
                'Checks',
              );
              implementers = await world.houseLinesOf(implementer.chatId);
              leads = await world.houseLinesOf(lead.chatId);
            });

            test(
              'then the implementer\'s chat holds one line of it: this chat renamed to Checks, as it names none.',
              () {
                expect(implementers, [
                  (
                    ChatItemKind.renamedChat,
                    null,
                    implementer.chatId,
                    'Checks',
                  ),
                ]);
              },
            );

            test('then the coordinator\'s chat holds none.', () {
              expect(leads, isEmpty);
            });
          },
        );
      },
    );

    group(
      'Given a coordinator in project payments, and another chat of no team, named Payments review, both idle,',
      () {
        late HouseWorld world;
        late AgentView lead;
        late AgentView other;

        setUpAll(() async {
          world = await HouseWorld.start(builder, project: 'payments');
          lead = await world.coordinator('s358-lead');
          other = await world.coordinator('s358-other');
          await world.named(other, 'Payments review');
        });

        test(
          'when the coordinator renames the other chat by its number to Payments, '
          'then its chat holds one line of it: the other chat, named Payments review as it was, renamed to Payments.',
          () async {
            await world.house.renameChat(
              world.tokenOf(lead),
              'chat:${other.chatId}',
              'Payments',
            );

            expect(await world.houseLinesOf(lead.chatId), [
              (
                ChatItemKind.renamedChat,
                'Payments review',
                other.chatId,
                'Payments',
              ),
            ]);
          },
        );
      },
    );

    group('Given a coordinator in project payments, idle, its chat watched,', () {
      late HouseWorld world;
      late AgentView lead;
      late List<ChatItem> told;

      setUpAll(() async {
        world = await HouseWorld.start(builder, project: 'payments');
        lead = await world.coordinator('s358-lead');
        told = [];
        final watch = world.rename.chats.agents.liveLines
            .where((live) => live.chatId == lead.chatId)
            .listen((live) => told.add(live.line));
        addTearDown(watch.cancel);
      });

      test(
        'when it renames its own chat to Payments, '
        'then its chat\'s tail is told the one line its page holds, this chat renamed to Payments, as it is kept.',
        () async {
          await world.house.renameChat(world.tokenOf(lead), null, 'Payments');
          final paged = [
            for (final line in (await world.rename.chats.streams.page(
              lead.chatId,
            )).items)
              if (houseKinds.contains(line.kind)) line.id,
          ];

          expect(
            [
              for (final line in told)
                if (houseKinds.contains(line.kind)) (line.id, heldOf(line)),
            ],
            [
              (
                paged.singleOrNull,
                (ChatItemKind.renamedChat, null, lead.chatId, 'Payments'),
              ),
            ],
          );
        },
      );
    });

    group(
      'Given a coordinator in project payments, idle, that renamed its own chat to Payments,',
      () {
        late HouseWorld world;
        late AgentView lead;

        setUpAll(() async {
          world = await HouseWorld.start(builder, project: 'payments');
          lead = await world.coordinator('s358-lead');
          await world.house.renameChat(world.tokenOf(lead), null, 'Payments');
        });

        test(
          'when the server starts again, '
          'then its chat still holds that line.',
          () async {
            final before = world.rename.chats;
            await before.close();
            await before.core.down();
            final after = await PauseWorld.start(
              builder,
              core: before.core,
              terminals: before.terminals,
              waitForCore: false,
              relaunching: true,
            );
            await after.core.listen();
            await after.agents.untilRead();

            expect(
              [
                for (final line in after.agents.houseLinesOf(lead.chatId))
                  heldOf(line),
              ],
              [(ChatItemKind.renamedChat, null, lead.chatId, 'Payments')],
            );
          },
        );
      },
    );

    group(
      'Given a coordinator in project payments, idle, that renamed its own chat to Disposable work, and another coordinator, idle,',
      () {
        late HouseWorld world;
        late AgentView old;
        late AgentView cleaner;

        setUpAll(() async {
          world = await HouseWorld.start(builder, project: 'payments');
          old = await world.coordinator('s358-old');
          cleaner = await world.coordinator('s358-cleaner');
          await world.house.renameChat(
            world.tokenOf(old),
            null,
            'Disposable work',
          );
        });

        test(
          'when the other deletes its chat by its number, '
          'then of the one housekeeping line its chat kept, none is left.',
          () async {
            Future<int> keptLines() => HouseLine.db.count(
              builder.build(),
              where: (t) => t.chatId.equals(old.chatId),
            );
            final before = await keptLines();
            await world.house.deleteChat(
              world.tokenOf(cleaner),
              'chat:${old.chatId}',
            );

            expect((before, await keptLines()), (1, 0));
          },
        );
      },
    );
  }, rollbackDatabase: RollbackDatabase.disabled);
}
