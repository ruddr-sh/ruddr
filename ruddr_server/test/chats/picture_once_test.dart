import 'dart:io';
import 'dart:typed_data';

import 'package:ruddr_client/pictures.dart';
import 'package:ruddr_server/src/generated/protocol.dart';
import 'package:ruddr_server/src/services.dart';
import 'package:test/test.dart';

import '../hc/support/waits.dart';
import '../integration/test_tools/serverpod_test_tools.dart';
import '../support/sessions.dart';
import '../team/support/team_support.dart' show Teammate;
import 'support/box_world.dart';
import 'support/pictures_kept.dart';

/// One picture through your boxes, chats and notes (S795; chat.md, *Your
/// draft follows you*): it's put up once, whatever holds it names it, the
/// server has one file for it, and that goes once nothing holds it.
void main() {
  withServerpod(
    'A picture put up once',
    (builder, endpoints) {
      late DateTime now;
      late BoxWorld boxes;
      late Uint8List gauge;
      late String key;
      var hours = 0;

      setUp(() async {
        // An hour of its own for each test, by which its pictures are named:
        // the chats and boxes of those before stay in the database, and hold
        // theirs.
        now = DateTime.utc(2026, 12, 26).add(Duration(hours: hours++));
        boxes = await BoxWorld.start(builder, now: () => now);
        gauge = pngOf('gauge $hours', size: 150000);
        key = pictureKey(gauge);
      });

      String images() => '${boxes.world.directory}/images';

      /// The files the server has of gauge.png, each with its names.
      List<List<String>> files() => [
        for (final names in filesUnder(images()))
          if (names.first.contains(key)) names,
      ];

      /// Puts gauge.png up, whole, as your phone does: its id.
      Future<String> putUp() async => (await RuddrServices.pictures.take(
        'gauge.png',
        key,
        gauge.length,
        0,
        coming(gauge),
      )).id!;

      /// What [chat]'s agent was typed last.
      String typedInto(Teammate chat) =>
          boxes.world.typedInto(chat.agent.id).last;

      group('Given gauge.png put up into a chat\'s draft,', () {
        late Teammate chat;
        late String id;

        setUp(() async {
          chat = await boxes.world.coordinatorOf('pictured-$hours');
          id = await putUp();
          await endpoints.chat.setDraft(
            asOwner(builder),
            chat.chatId,
            'Look at ',
            images: [DraftImage(id: id, name: 'gauge.png', at: 8)],
          );
        });

        group('when you send it, naming the picture,', () {
          late String sent;

          setUp(() async {
            await boxes.world.chats.agents.sendToChat(
              chat.chatId,
              'Look at [image 1]',
              images: [heldImage(id, 'gauge.png')],
            );
            await until(
              () => boxes.world.typedInto(chat.agent.id).isNotEmpty,
              what: 'the message typed',
            );
            sent = typedInto(chat).split('\n').last;
          });

          test('then its agent is given the whole picture, by its path.', () {
            expect(File(sent).readAsBytesSync(), gauge);
          });

          test('then the draft\'s and the message\'s are one file.', () {
            expect(files(), [
              unorderedEquals([sent, '${images()}/drafts/$id']),
            ]);
          });

          test('then a device knows the message\'s for the draft\'s.', () {
            expect(pictureKeyOf(sent.split('/').last), pictureKeyOf(id));
          });
        });

        group(
          'when you send it, a day passes, and the chat is deleted,',
          () {
            late List<List<String>> afterADay;
            late Uint8List readAfterADay;

            setUp(() async {
              await boxes.world.chats.agents.sendToChat(
                chat.chatId,
                'Look at [image 1]',
                images: [heldImage(id, 'gauge.png')],
              );
              await until(
                () => boxes.world.typedInto(chat.agent.id).isNotEmpty,
                what: 'the message typed',
              );
              await boxes.world.chats.agents.setDraft(chat.chatId, '');
              now = now.add(const Duration(days: 1));
              await boxes.drafts.clean();
              afterADay = files();
              readAfterADay = File(
                typedInto(chat).split('\n').last,
              ).readAsBytesSync();
              await boxes.deletes.delete(chat.chatId);
            });

            test(
              'then its agent could still read it by the path it was given, as the chat stood.',
              () {
                expect(readAfterADay, gauge);
              },
            );

            test('then the message alone held it until then.', () {
              expect(afterADay, [
                [startsWith('${images()}/${chat.chatId}/')],
              ]);
            });

            test('then the server has it no more.', () {
              expect(files(), isEmpty);
            });
          },
        );

        test(
          'when you empty the draft, and a day passes, '
          'then the server has it no more.',
          () async {
            await boxes.world.chats.agents.setDraft(chat.chatId, '');
            now = now.add(const Duration(days: 1));

            await boxes.drafts.clean();

            expect(files(), isEmpty);
          },
        );

        group(
          'when you send it here and to another chat, note it on decision 51, and stage it,',
          () {
            setUp(() async {
              final other = await boxes.world.coordinatorOf('other-$hours');
              final agents = boxes.world.chats.agents;
              for (final to in [chat.chatId, other.chatId]) {
                await agents.sendToChat(
                  to,
                  'Look at [image 1]',
                  images: [heldImage(id, 'gauge.png')],
                );
              }
              final held = [DraftImage(id: id, name: 'gauge.png')];
              await boxes.drafts.set(decisionBox(51), 'As here', images: held);
              await agents.stage(chat.chatId, 'Later', images: held);
            });

            test('then the server has one file of it.', () {
              expect(files().map((names) => names.length), [3]);
            });
          },
        );

        test(
          'when an older app puts the same picture up, as its bytes, '
          'then the server has one file of the two, and gives that app its bytes.',
          () async {
            final older = await endpoints.drafts.putUp(
              asOwner(builder),
              ChatImage(name: 'old.png', bytes: ByteData.sublistView(gauge)),
            );
            final read = await endpoints.drafts.image(asOwner(builder), older);

            expect(
              [files().length, Uint8List.sublistView(read)],
              [1, gauge],
            );
          },
        );

        test(
          'when an older app sends the same picture, as its bytes, '
          'then the server has one file of the two.',
          () async {
            await boxes.world.chats.agents.sendToChat(
              chat.chatId,
              'Look',
              images: [
                ChatImage(
                  name: 'old.png',
                  bytes: ByteData.sublistView(gauge),
                ),
              ],
            );

            expect(files().map((names) => names.length), [2]);
          },
        );
      });

      test(
        'Given gauge.png put up 23 hours ago, and in no box, '
        'when your phone begins to put it up again, and two hours pass, '
        'then the server has it still, for the box it goes in.',
        () async {
          await putUp();
          now = now.add(const Duration(hours: 23));

          RuddrServices.pictures.begin('gauge.png', key, gauge.length);
          now = now.add(const Duration(hours: 2));
          await boxes.drafts.clean();

          expect(files().map((names) => names.length), [1]);
        },
      );

      group(
        'Given a chat, and gauge.png on your phone, half of it put up,',
        () {
          late Teammate chat;
          late String named;

          /// Sends "Look at [image 1]", with gauge.png, by the message's own
          /// id: what it ended with, null once it's taken.
          Future<AgentException?> send() async {
            try {
              await boxes.world.chats.agents.sendToChat(
                chat.chatId,
                'Look at [image 1]',
                images: [heldImage(named, 'gauge.png')],
                sendId: 'half-$hours',
              );
              return null;
            } on AgentException catch (error) {
              return error;
            }
          }

          setUp(() async {
            chat = await boxes.world.coordinatorOf('half-$hours');
            named = '20261226T000000.000Z-k$key-gauge.png';
            await RuddrServices.pictures.take(
              'gauge.png',
              key,
              gauge.length,
              0,
              coming(gauge, cutAfter: 75000),
            );
          });

          group('when you send it already,', () {
            late AgentException? refused;

            setUp(() async {
              refused = await send();
            });

            test('then it\'s refused, naming the picture to put up.', () {
              expect(
                (refused?.kind, pictureGoneIn(refused?.message ?? '')),
                (AgentErrorKind.notFound, named),
              );
            });

            test('then its agent is given nothing.', () {
              expect(boxes.world.typedInto(chat.agent.id), isEmpty);
            });
          });

          test(
            'when you send it already, the other half comes, and the same message goes again, '
            'then its agent is given it once, the picture whole.',
            () async {
              await send();
              await RuddrServices.pictures.take(
                'gauge.png',
                key,
                gauge.length,
                75000,
                coming(Uint8List.sublistView(gauge, 75000)),
              );
              await send();
              await until(
                () => boxes.world.typedInto(chat.agent.id).isNotEmpty,
                what: 'the message typed',
              );

              expect(
                [
                  boxes.world.typedInto(chat.agent.id).length,
                  File(typedInto(chat).split('\n').last).readAsBytesSync(),
                ],
                [1, gauge],
              );
            },
          );
        },
      );

      test(
        'Given an agent\'s own call, '
        'when it begins to put a picture up, '
        'then it\'s refused, as only your apps speak for you.',
        () async {
          final refused = await endpoints.pictures
              .begin(asAgent(builder), 'gauge.png', key, gauge.length)
              .then<Object>((up) => up, onError: (Object error) => error);

          expect(
            refused,
            isA<AgentException>().having(
              (error) => error.kind,
              'kind',
              AgentErrorKind.unauthorized,
            ),
          );
        },
      );
    },
    rollbackDatabase: RollbackDatabase.disabled,
  );
}
