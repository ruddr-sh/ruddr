import 'dart:io';
import 'dart:typed_data';

import 'package:ruddr_server/src/generated/protocol.dart';
import 'package:test/test.dart';

import '../decisions/support/decision_world.dart';
import '../integration/test_tools/serverpod_test_tools.dart';
import '../support/sessions.dart';
import '../team/support/team_support.dart' show Teammate;
import 'support/box_world.dart';

/// The pictures you paste into a box are the server's as its words are
/// (S748): put up as they're pasted, held by the draft in their places, and
/// sent as they are. A chat's draft and its staged messages hold theirs too,
/// and an app from before, which knows of none, leaves them. One that no
/// draft and no staged message has held for a day goes.
void main() {
  withServerpod(
    'A draft\'s pictures',
    (builder, endpoints) {
      late DateTime now;
      late BoxWorld boxes;
      var hours = 0;

      setUp(() async {
        // An hour of its own for each test, by which its pictures are named:
        // the chats and boxes of those before stay in the database, and hold
        // theirs.
        now = DateTime.utc(2026, 12, 25).add(Duration(hours: hours++));
        boxes = await BoxWorld.start(builder, now: () => now);
      });

      /// Whether the server keeps your drafts' picture [id].
      bool kept(String id) =>
          File('${boxes.world.directory}/images/drafts/$id').existsSync();

      /// [images], as their ids and their places.
      List<(String, int?)> placed(List<DraftImage>? images) => [
        for (final image in images!) (image.id, image.at),
      ];

      group(
        'Given gauge.png pasted into decision 51\'s note, after "Look at ",',
        () {
          late String id;

          setUp(() async {
            id = await endpoints.drafts.putUp(
              asOwner(builder),
              pngImage('gauge.png'),
            );
            await boxes.drafts.set(
              decisionBox(51),
              'Look at , then the belt',
              images: [DraftImage(id: id, name: 'gauge.png', at: 8)],
            );
          });

          group('when the server restarts and your phone opens,', () {
            late ChatDraft draft;
            late ByteData bytes;

            setUp(() async {
              await boxes.restart();
              draft = (await boxes.device()).boxAt(decisionBox(51))!;
              bytes = await endpoints.drafts.image(
                asOwner(builder),
                draft.images!.single.id,
              );
            });

            test('then its note has the picture in its place.', () {
              expect(placed(draft.images), [(id, 8)]);
            });

            test('then your phone reads the picture.', () {
              expect(Uint8List.sublistView(bytes), pngBytes('gauge.png'));
            });
          });

          test(
            'when two days pass, '
            'then the picture stays.',
            () async {
              now = now.add(const Duration(days: 2));

              await boxes.drafts.clean();

              expect(kept(id), isTrue);
            },
          );

          test(
            'when you take it out of the note three days later, and an hour passes, '
            'then it stays, for an Undo.',
            () async {
              now = now.add(const Duration(days: 3));
              await boxes.drafts.set(decisionBox(51), 'Look at the belt');
              now = now.add(const Duration(hours: 1));

              await boxes.drafts.clean();

              expect(kept(id), isTrue);
            },
          );

          test(
            'when you take it out of the note three days later, and a day passes, '
            'then it\'s gone.',
            () async {
              now = now.add(const Duration(days: 3));
              await boxes.drafts.set(decisionBox(51), 'Look at the belt');
              now = now.add(const Duration(days: 1));

              await boxes.drafts.clean();

              expect(kept(id), isFalse);
            },
          );
        },
      );

      test(
        'Given gauge.png put up and in no draft, '
        'when a day passes, '
        'then it goes.',
        () async {
          final id = boxes.drafts.putUp(pngImage('gauge.png'));
          now = now.add(const Duration(days: 1));

          await boxes.drafts.clean();

          expect(kept(id), isFalse);
        },
      );

      test(
        'Given a picture the server keeps no more, '
        'when you write a note that names it, '
        'then it\'s refused, naming the picture.',
        () async {
          final id = boxes.drafts.putUp(pngImage('gauge.png'));
          now = now.add(const Duration(days: 1));
          await boxes.drafts.clean();

          final refused = await boxes.drafts
              .set(
                decisionBox(52),
                'Look at it',
                images: [DraftImage(id: id, name: 'gauge.png')],
              )
              .then<Object>((draft) => draft, onError: (Object it) => it);

          expect(
            refused,
            isA<AgentException>()
                .having((it) => it.kind, 'kind', AgentErrorKind.notFound)
                .having((it) => it.message, 'message', contains(id)),
          );
        },
      );

      test(
        'Given a file that is no image, '
        'when you paste it, '
        'then it\'s refused.',
        () async {
          final refused = await endpoints.drafts
              .putUp(
                asOwner(builder),
                ChatImage(
                  name: 'notes.txt',
                  bytes: ByteData.sublistView(Uint8List.fromList([1, 2, 3])),
                ),
              )
              .then<Object>((id) => id, onError: (Object it) => it);

          expect(
            refused,
            isA<AgentException>().having(
              (it) => it.kind,
              'kind',
              AgentErrorKind.invalid,
            ),
          );
        },
      );

      group('Given a chat with gauge.png in its draft, after "Look at ",', () {
        late Teammate chat;
        late String id;
        late List<DraftImage> images;

        ChatDraft draft() => boxes.world.chats.agents.draftOf(chat.chatId)!;

        setUp(() async {
          chat = await boxes.world.coordinatorOf('pictured');
          id = boxes.drafts.putUp(pngImage('gauge.png'));
          images = [DraftImage(id: id, name: 'gauge.png', at: 8)];
          await endpoints.chat.setDraft(
            asOwner(builder),
            chat.chatId,
            'Look at , then #belt.dart',
            images: images,
            chips: [
              MessageChip(
                kind: MessageChipKind.file,
                start: 15,
                end: 25,
                value: 'lib/belt.dart',
              ),
            ],
            extra: '{"goal":true}',
          );
        });

        test(
          'when you stage it and bring it back, '
          'then the draft is as it was.',
          () async {
            final agents = boxes.world.chats.agents;
            final box = await agents.stage(
              chat.chatId,
              'Look at , then #belt.dart',
              images: images,
              chips: draft().chips,
              extra: '{"goal":true}',
            );

            final back = await agents.bringBack(
              chat.chatId,
              box.staged!.single.id,
            );

            expect(
              [
                back.text,
                placed(back.images),
                back.chips!.single.value,
                back.extra,
                back.staged,
              ],
              [
                'Look at , then #belt.dart',
                [(id, 8)],
                'lib/belt.dart',
                '{"goal":true}',
                isEmpty,
              ],
            );
          },
        );

        group('when you stage it, and two days pass,', () {
          late StagedMessage staged;

          setUp(() async {
            final box = await endpoints.chat.stage(
              asOwner(builder),
              chat.chatId,
              'Look at , then #belt.dart',
              images: images,
              chips: draft().chips,
              extra: '{"goal":true}',
            );
            staged = box.staged!.single;
            now = now.add(const Duration(days: 2));
            await boxes.drafts.clean();
          });

          test('then the draft is empty.', () {
            expect([draft().text, draft().images], ['', isEmpty]);
          });

          test('then the staged message keeps its picture.', () {
            expect(
              [placed(staged.images), kept(id)],
              [
                [(id, 8)],
                isTrue,
              ],
            );
          });
        });

        test(
          'when an older app, which knows of no picture, writes more after the words, '
          'then the picture and the file stay in their places.',
          () async {
            await boxes.world.chats.agents.setDraft(
              chat.chatId,
              'Look at , then #belt.dart today',
            );

            expect(
              [placed(draft().images), draft().chips!.single.value],
              [
                [(id, 8)],
                'lib/belt.dart',
              ],
            );
          },
        );

        test(
          'when an older app writes other words, '
          'then the picture waits after them, and the file is words.',
          () async {
            await boxes.world.chats.agents.setDraft(chat.chatId, 'Is it worn?');

            expect(
              [placed(draft().images), draft().chips],
              [
                [(id, null)],
                isEmpty,
              ],
            );
          },
        );

        test(
          'when an older app empties it, '
          'then it holds nothing.',
          () async {
            await boxes.world.chats.agents.setDraft(chat.chatId, '');

            expect(
              [draft().images, draft().chips, draft().extra],
              [isEmpty, isEmpty, isNull],
            );
          },
        );

        group('when you send it, naming the picture by its id,', () {
          setUp(() async {
            await boxes.world.chats.agents.sendToChat(
              chat.chatId,
              'Look at [image 1]',
              images: [heldImage(id, 'gauge.png')],
            );
          });

          test('then its agent is given a picture with the same bytes.', () {
            final sent = Directory(
              '${boxes.world.directory}/images/${chat.chatId}',
            ).listSync().whereType<File>().single;

            expect(sent.readAsBytesSync(), pngBytes('gauge.png'));
          });

          test('then the picture stays, for the message to come back.', () {
            expect(kept(id), isTrue);
          });
        });
      });

      group(
        'Given pictures in a chat\'s draft and in its new thread\'s box, one in decision 53\'s note, and one of the chat\'s in that note too,',
        () {
          late Teammate chat;
          late String inDraft;
          late String inThread;
          late String inBoth;

          setUp(() async {
            chat = await boxes.world.coordinatorOf('deleted');
            inDraft = boxes.drafts.putUp(pngImage('draft.png'));
            inThread = boxes.drafts.putUp(pngImage('thread.png'));
            inBoth = boxes.drafts.putUp(pngImage('both.png'));
            await boxes.world.chats.agents.setDraft(
              chat.chatId,
              'Look',
              images: [
                DraftImage(id: inDraft, name: 'draft.png'),
                DraftImage(id: inBoth, name: 'both.png'),
              ],
            );
            await boxes.drafts.set(
              newThreadBox(chat.chatId),
              'Which belt?',
              images: [DraftImage(id: inThread, name: 'thread.png')],
            );
            await boxes.drafts.set(
              decisionBox(53),
              'As here',
              images: [DraftImage(id: inBoth, name: 'both.png')],
            );
          });

          group(
            'when you delete the chat a day later, and your phone writes in its new thread\'s box after,',
            () {
              late Object lateWrite;
              late BoxDevice phone;

              setUp(() async {
                now = now.add(const Duration(days: 1));
                await boxes.deletes.delete(chat.chatId);
                lateWrite = await boxes.drafts
                    .set(newThreadBox(chat.chatId), 'Which belt fits?')
                    .then<Object>((draft) => draft, onError: (Object it) => it);
                phone = await boxes.device();
              });

              test('then its new thread\'s box is gone.', () {
                expect(phone.boxAt(newThreadBox(chat.chatId)), isNull);
              });

              test('then the decision\'s note stays.', () {
                expect(phone.boxAt(decisionBox(53))?.text, 'As here');
              });

              test('then of its pictures, the note\'s alone stays.', () {
                expect(
                  [kept(inDraft), kept(inThread), kept(inBoth)],
                  [false, false, true],
                );
              });

              test('then the late write is refused.', () {
                expect(
                  lateWrite,
                  isA<AgentException>().having(
                    (it) => it.kind,
                    'kind',
                    AgentErrorKind.notFound,
                  ),
                );
              });
            },
          );
        },
      );

      test(
        'Given a chat\'s draft with a picture last used a day ago, '
        'when you delete the chat, '
        'then the picture goes with it.',
        () async {
          final chat = await boxes.world.coordinatorOf('gone');
          final id = boxes.drafts.putUp(pngImage('gauge.png'));
          await boxes.world.chats.agents.setDraft(
            chat.chatId,
            'Look',
            images: [DraftImage(id: id, name: 'gauge.png')],
          );
          now = now.add(const Duration(days: 1));

          await boxes.deletes.delete(chat.chatId);

          expect(kept(id), isFalse);
        },
      );
    },
    rollbackDatabase: RollbackDatabase.disabled,
  );
}
