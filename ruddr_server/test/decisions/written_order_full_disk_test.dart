import 'package:ruddr_server/src/generated/protocol.dart';
import 'package:test/test.dart';

import '../chats/support/pause_chats.dart' show holdNoChat;
import '../integration/test_tools/serverpod_test_tools.dart';
import '../machine/support/filling_disk.dart';
import 'support/decision_world.dart';
import 'support/written_chat.dart';

/// What you wrote an agent, while your PC's disk takes no writes (S749, S967):
/// that it went in couldn't be kept, so it waits, your note as the message sent
/// after it, and goes in in its order once the disk takes them again.
void main() {
  final disk = FillingDisk();

  withServerpod(
    'What you wrote an agent as the disk fills',
    (sessions, _) {
      group(
        'Given a Claude agent waiting on your answer to a card, your note "Too small" and then your message "Go on." waiting for it, and a full disk,',
        () {
          late WrittenChat chat;

          setUp(() async {
            await disk.start();
            await holdNoChat(sessions);
            final world = await DecisionWorld.start(sessions, typesNotes: true);
            world.chats.agents.disk = disk.writes;
            // It stops on a disk with room.
            addTearDown(disk.hasRoom);
            chat = await WrittenChat.atRest(sessions, world, AgentKind.claude);
            await chat.asksYou();
            await chat.notes('Too small');
            await chat.sends('Go on.');
            await disk.fills();
          });

          test(
            'when you answer the card, '
            'then neither goes in.',
            () async {
              chat.rests();
              await chat.tried();

              expect(chat.typed, isEmpty);
            },
          );

          test(
            'when you answer the card, and the disk then has room, '
            'then the note goes in first, and then the message, each once.',
            () async {
              chat.rests();
              await chat.tried();
              await disk.hasRoom();
              final went = await chat.wentIn(2);

              expect(went, ['Too small', 'Go on.']);
            },
          );
        },
      );
    },
    rollbackDatabase: RollbackDatabase.disabled,
    databaseInterceptor: (_, database) => disk.under(database),
  );
}
