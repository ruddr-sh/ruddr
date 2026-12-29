import 'dart:io';

import 'package:ruddr_server/src/generated/protocol.dart';
import 'package:test/test.dart';

import '../decisions/support/decision_world.dart';
import '../hc/support/waits.dart';
import '../integration/test_tools/serverpod_test_tools.dart';
import '../support/sessions.dart';
import '../transcripts/support/fixtures.dart' show scratchFolder;
import 'support/box_world.dart';

/// A new chat's draft, kept by the id the app launches it with (S748), is
/// its chat's from the moment that stands: it becomes one chat, once, and
/// what comes late to its box is the chat's own draft.
void main() {
  withServerpod(
    'A new chat\'s draft',
    (builder, endpoints) {
      group(
        'Given "Fix the parser" in the box of a new chat, written on your desktop, and your phone showing it,',
        () {
          late BoxWorld boxes;
          late String folder;
          late String sendId;
          late ChatDraft written;
          late BoxDevice phone;
          var chats = 0;

          setUp(() async {
            boxes = await BoxWorld.start(builder);
            folder = (await scratchFolder()).path;
            sendId = 'new-chat-${chats++}';
            written = await boxes.drafts.set(
              newChatBox(sendId),
              'Fix the parser',
            );
            phone = await boxes.device();
          });

          /// The launch of this new chat with [task], as the app calls it.
          Future<AgentView> launches(String task, {String? at}) =>
              endpoints.agents.launch(
                asOwner(builder),
                LaunchRequest(
                  kind: AgentKind.claude,
                  cwd: at ?? folder,
                  task: task,
                ),
                sendId: sendId,
              );

          /// The own draft of the chat [agent] runs in.
          ChatDraft draftOf(AgentView agent) =>
              boxes.world.chats.agents.draftOf(agent.chatId)!;

          group('when you send it from your desktop,', () {
            late AgentView agent;
            late ChatDraft box;
            late ChatDraft own;

            setUp(() async {
              agent = await launches('Fix the parser');
              box = await phone.tells(
                newChatBox(sendId),
                (draft) => draft.version > written.version,
              );
              own = draftOf(agent);
            });

            test('then the new chat\'s box is empty on your phone.', () {
              expect(box.text, '');
            });

            test(
              'then the chat\'s own draft is empty, its number past the box\'s last words.',
              () {
                expect(
                  [own.text, own.version],
                  ['', greaterThan(written.version)],
                );
              },
            );
          });

          group(
            'when you send it from your desktop, and your phone writes "Fix the parser and the lexer" in its box after,',
            () {
              late AgentView agent;
              late ChatDraft answer;
              late BoxDevice tablet;

              setUp(() async {
                agent = await launches('Fix the parser');
                answer = await boxes.drafts.set(
                  newChatBox(sendId),
                  'Fix the parser and the lexer',
                );
                tablet = await boxes.device();
              });

              test('then those words are the chat\'s draft.', () {
                expect(draftOf(agent).text, 'Fix the parser and the lexer');
              });

              test(
                'then your phone\'s write is numbered past its words before.',
                () {
                  expect(answer.version, greaterThan(written.version));
                },
              );

              test('then no new chat\'s draft stands.', () {
                expect(tablet.boxAt(newChatBox(sendId)), isNull);
              });
            },
          );

          test(
            'when "Check the tests" is drafted in the chat after it starts, and the phone reconnects with "Fix the lexer" typed in the new-chat box a minute earlier, '
            'then the phone gets the chat\'s newer draft.',
            () async {
              final agent = await launches('Fix the parser');
              await phone.tells(
                newChatBox(sendId),
                (draft) => draft.version > written.version,
              );
              final newer = await endpoints.chat.setDraft(
                asOwner(builder),
                agent.chatId,
                'Check the tests',
              );

              final answer = await endpoints.drafts.set(
                asOwner(builder),
                newChatBox(sendId),
                'Fix the lexer',
                typedAgo: const Duration(minutes: 1),
                typedOver: written.version,
              );

              expect(
                (answer.text, answer.version, draftOf(agent).text),
                ('Check the tests', newer.version, 'Check the tests'),
              );
            },
          );

          group(
            'when you send it from your desktop, then "Fix the lexer" from your phone\'s box of the same chat,',
            () {
              late AgentView first;
              late AgentView second;

              setUp(() async {
                first = await launches('Fix the parser');
                second = await launches('Fix the lexer');
                await until(
                  () => draftOf(first).text.isNotEmpty,
                  what: 'the chat\'s draft',
                );
              });

              test('then one chat is made.', () {
                expect(second.chatId, first.chatId);
              });

              test('then "Fix the lexer" is that chat\'s draft.', () {
                expect(draftOf(first).text, 'Fix the lexer');
              });
            },
          );

          group(
            'when it\'s sent twice from your desktop, its first answer lost,',
            () {
              late ChatDraft between;
              late ChatDraft next;

              setUp(() async {
                final agent = await launches('Fix the parser');
                between = draftOf(agent);
                await launches('Fix the parser');
                // Its box's writes are all done once the next one is.
                await boxes.drafts.set(decisionBox(2), 'Prefer B');
                next = await boxes.world.chats.agents.setDraft(
                  agent.chatId,
                  'And the lexer',
                );
              });

              test(
                'then nothing was written in the chat\'s draft before your next words.',
                () {
                  expect(
                    [between.text, next.version],
                    ['', between.version + 1],
                  );
                },
              );
            },
          );

          test(
            'when its folder is gone as you send it, and you send it again in another, '
            'then its chat starts.',
            () async {
              await expectLater(
                launches('Fix the parser', at: '$folder/gone'),
                throwsA(isA<AgentException>()),
              );

              final agent = await launches('Fix the parser');

              expect(
                boxes.world.chats.agents.chat(agent.chatId)?.sendId,
                sendId,
              );
            },
          );

          group('when its folder is gone as you send it,', () {
            late Object refused;
            late String? held;

            setUp(() async {
              refused = await launches(
                'Fix the parser',
                at: '$folder/gone',
              ).then<Object>((agent) => agent, onError: (Object it) => it);
              await boxes.drafts.set(decisionBox(3), 'Prefer B');
              held = (await boxes.device()).boxAt(newChatBox(sendId))?.text;
            });

            test('then it\'s refused, and its box keeps it.', () {
              expect(
                [refused, held],
                [isA<AgentException>(), 'Fix the parser'],
              );
            });
          });
        },
      );

      test(
        'Given a new chat\'s box with a picture put up, '
        'when you send it, naming the picture by its id, '
        'then its agent is given a picture with the same bytes.',
        () async {
          final boxes = await BoxWorld.start(builder);
          final folder = (await scratchFolder()).path;
          final id = boxes.drafts.putUp(pngImage('gauge.png'));

          final agent = await endpoints.agents.launch(
            asOwner(builder),
            LaunchRequest(
              kind: AgentKind.claude,
              cwd: folder,
              task: 'Is it worn?',
              images: [heldImage(id, 'gauge.png')],
            ),
            sendId: 'new-chat-picture',
          );

          final kept = Directory(
            '${boxes.world.directory}/images/${agent.chatId}',
          ).listSync().single;
          expect(File(kept.path).readAsBytesSync(), pngBytes('gauge.png'));
        },
      );
    },
    rollbackDatabase: RollbackDatabase.disabled,
  );
}
