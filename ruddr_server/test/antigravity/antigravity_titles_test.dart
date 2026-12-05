import 'dart:io';

import 'package:ruddr_server/src/generated/protocol.dart';
import 'package:ruddr_server/src/transcripts/session_titles.dart';
import 'package:test/test.dart';

import '../chats/support/chat_world.dart';
import '../contract/support/kit.dart';
import '../hc/support/waits.dart';
import '../integration/test_tools/serverpod_test_tools.dart';

/// An Antigravity chat's name, else its conversation's title, the agent
/// contract's tenth part (L337; other-agents.md, Ten parts): the title agy
/// keeps in its home's `annotations/<conversation>.pbtxt`, its own or a
/// `/rename`'s, live as agy writes it. The files are L337's probe's
/// (test/contract/kits/README.md); the conversation is made up, in a
/// scratch home.
void main() {
  withServerpod(
    'An Antigravity chat named by its conversation\'s title',
    (builder, _) {
      /// This file's own conversation.
      const conversation = 'a1b2c3d4-0000-4337-8337-000000000337';

      /// A scratch home of agy's, gone after the test.
      Future<String> agyHome() async {
        final home = await Directory('/dev/shm').createTemp('agy-home.');
        addTearDown(() => home.delete(recursive: true));
        return home.path;
      }

      /// Writes the probe's annotation [recording] in [home] as
      /// [conversation]'s, as agy writes its titles.
      Future<void> annotate(String home, String recording) async {
        final file = File('$home/annotations/$conversation.pbtxt');
        await file.parent.create(recursive: true);
        await file.writeAsBytes(
          await File(Kit.named('antigravity').path(recording)).readAsBytes(),
        );
      }

      /// The titles of the agents whose homes the server found, Antigravity's
      /// alone, in [home], as the server reads them; closed after the test.
      Future<SessionTitles> titlesIn(String home) async {
        final titles = SessionTitles.inHomes({AgentKind.antigravity: home});
        addTearDown(titles.close);
        await titles.indexOf(AgentKind.antigravity)?.read;
        return titles;
      }

      /// A live Antigravity chat in [world] running [conversation], its
      /// steps the kit's first turn.
      Future<AgentView> antigravityChat(ChatWorld world) async {
        final agent = await world.launch(kind: AgentKind.antigravity);
        await world.recordFor(
          agent,
          Kit.named('antigravity').lines('transcripts/turn.jsonl'),
          session: conversation,
        );
        return agent;
      }

      test(
        'Given agy\'s home titling the conversation "Command To Reply Blue", as agy titled the probe\'s, '
        'when an Antigravity chat runs that conversation, '
        'then its row is named "Command To Reply Blue".',
        () async {
          final home = await agyHome();
          await annotate(home, 'annotations/generated.pbtxt');
          final world = await ChatWorld.start(
            builder,
            titles: await titlesIn(home),
          );

          final agent = await antigravityChat(world);
          await until(
            () =>
                world.list.rowOf(agent.chatId)?.name == 'Command To Reply Blue',
          );

          expect(world.list.rowOf(agent.chatId)?.name, 'Command To Reply Blue');
        },
      );

      group(
        'Given a live Antigravity chat named "Command To Reply Blue" by its conversation\'s title,',
        () {
          late String home;
          late ChatWorld world;
          late AgentView agent;

          setUp(() async {
            home = await agyHome();
            await annotate(home, 'annotations/generated.pbtxt');
            world = await ChatWorld.start(
              builder,
              titles: await titlesIn(home),
            );
            agent = await antigravityChat(world);
            await until(
              () =>
                  world.list.rowOf(agent.chatId)?.name ==
                  'Command To Reply Blue',
            );
          });

          test(
            'when agy writes its title again as "Harbour notes", as a /rename does, '
            'then its row is named "Harbour notes" while its agent runs.',
            () async {
              await annotate(home, 'annotations/renamed.pbtxt');
              await until(
                () => world.list.rowOf(agent.chatId)?.name == 'Harbour notes',
              );

              expect(world.list.rowOf(agent.chatId)?.name, 'Harbour notes');
            },
          );
        },
      );
    },
    rollbackDatabase: RollbackDatabase.disabled,
  );
}
