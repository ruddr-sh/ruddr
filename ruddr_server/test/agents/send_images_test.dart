import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:ruddr_server/src/chats/chat_images.dart';
import 'package:ruddr_server/src/generated/protocol.dart';
import 'package:ruddr_server/src/transcripts/transcript_place.dart';
import 'package:test/test.dart';

import '../chats/support/chat_world.dart';
import '../hc/support/waits.dart';
import '../integration/test_tools/serverpod_test_tools.dart';
import '../team/support/team_support.dart';
import '../transcripts/support/fixtures.dart';
import '../support/picture_ids.dart';

/// The first bytes of a PNG, then [rest]: what the server knows a PNG by.
ByteData png(List<int> rest) => ByteData.sublistView(
  Uint8List.fromList([0x89, 0x50, 0x4E, 0x47, 0x0D, 0x0A, 0x1A, 0x0A, ...rest]),
);

/// The id a [png] of [rest], sent as [name], is kept by, come [at].
String saved(String at, String name, List<int> rest) =>
    pictureId(at, name, bytesOf(png(rest)));

/// The bytes of [data].
List<int> bytesOf(ByteData data) =>
    data.buffer.asUint8List(data.offsetInBytes, data.lengthInBytes);

/// A chat world whose images are kept in a scratch folder's `images`, each
/// saved at 15:00 UTC on 2026-11-11, a message holding its agent's lane for
/// [pasteHold] at most: returns it and that folder.
Future<(ChatWorld, String)> imagesWorld(
  TestSessionBuilder builder, {
  Duration pasteHold = const Duration(seconds: 10),
}) async {
  final images = '${(await scratchFolder()).path}/images';
  final world = await ChatWorld.start(
    builder,
    images: ChatImages(
      directory: images,
      now: () => DateTime.utc(2026, 11, 11, 15),
    ),
    pasteHold: pasteHold,
  );
  return (world, images);
}

/// Launches a Claude chat and reports it ready, idle, as hc does.
Future<AgentView> readyChatIn(ChatWorld world) async {
  final agent = await world.launch();
  world.terminals.status(agent.id, 'idle');
  await until(
    () => world.agents.agents[agent.id]?.status?.state == AgentState.idle,
  );
  return agent;
}

/// Codex's line for a message of yours, [text], with the id [id], as it
/// records one a second from now.
String codexMessage(String id, String text) => jsonEncode({
  'timestamp': DateTime.now()
      .toUtc()
      .add(const Duration(seconds: 1))
      .toIso8601String(),
  'type': 'event_msg',
  'payload': {
    'type': 'item_completed',
    'item': {
      'type': 'UserMessage',
      'id': id,
      'content': [
        {'type': 'text', 'text': text},
      ],
    },
  },
});

/// What [call] threw, or null.
Future<Object?> failureOf(Future<Object?> Function() call) async {
  try {
    await call();
  } on Object catch (error) {
    return error;
  }
  return null;
}

/// A message's images (S72): the app sends them with its words, the server
/// saves each in the chat's folder under its data directory, named by when
/// it came and its own name, and the agent gets each path on a line of its
/// own after the words; refused, an image is neither saved nor sent. The
/// app reads an image back by its id, from the chat's own folder only.
void main() {
  withServerpod('Images sent with a message', (builder, _) {
    group('Given a live Claude chat whose images are kept in a folder,', () {
      late ChatWorld world;
      late String images;
      late AgentView agent;

      setUp(() async {
        (world, images) = await imagesWorld(builder);
        agent = await readyChatIn(world);
      });

      test(
        'when you send "Look at this" with a PNG named pasted-1432.png, '
        'then the agent is typed the words, then the image\'s path on a line of its own.',
        () async {
          await world.agents.sendToChat(
            agent.chatId,
            'Look at this',
            images: [
              ChatImage(name: 'pasted-1432.png', bytes: png([1, 2])),
            ],
          );

          expect(
            sends(world.core).last,
            (
              agent.id,
              'Look at this\n'
                  '$images/${agent.chatId}/${saved('20261111T150000.000Z', 'pasted-1432.png', [1, 2])}',
              null,
            ),
          );
        },
      );

      test(
        'when you send "Look at this" with a PNG named pasted-1432.png, '
        'then its path holds that PNG\'s bytes.',
        () async {
          await world.agents.sendToChat(
            agent.chatId,
            'Look at this',
            images: [
              ChatImage(name: 'pasted-1432.png', bytes: png([1, 2])),
            ],
          );

          expect(
            File(
              '$images/${agent.chatId}/${saved('20261111T150000.000Z', 'pasted-1432.png', [1, 2])}',
            ).readAsBytesSync(),
            bytesOf(png([1, 2])),
          );
        },
      );

      test(
        'when you send a PNG named pasted-1432.png with no words, '
        'then the agent is typed its path alone.',
        () async {
          await world.agents.sendToChat(
            agent.chatId,
            '',
            images: [
              ChatImage(name: 'pasted-1432.png', bytes: png([1])),
            ],
          );

          expect(
            sends(world.core).last.$2,
            '$images/${agent.chatId}/${saved('20261111T150000.000Z', 'pasted-1432.png', [1])}',
          );
        },
      );

      test(
        'when you send "Both" with b.png, then a.png, '
        'then each path is on a line of its own, in that order, a millisecond apart.',
        () async {
          await world.agents.sendToChat(
            agent.chatId,
            'Both',
            images: [
              ChatImage(name: 'b.png', bytes: png([1])),
              ChatImage(name: 'a.png', bytes: png([2])),
            ],
          );

          expect(
            sends(world.core).last.$2,
            'Both\n'
            '$images/${agent.chatId}/${saved('20261111T150000.000Z', 'b.png', [1])}\n'
            '$images/${agent.chatId}/${saved('20261111T150000.001Z', 'a.png', [2])}',
          );
        },
      );

      test(
        'when you send a GIF named clip, '
        'then its path takes the GIF\'s extension: clip.gif.',
        () async {
          await world.agents.sendToChat(
            agent.chatId,
            '',
            images: [
              ChatImage(
                name: 'clip',
                bytes: ByteData.sublistView(
                  Uint8List.fromList([...'GIF89a'.codeUnits, 1, 2]),
                ),
              ),
            ],
          );

          expect(
            sends(world.core).last.$2,
            '$images/${agent.chatId}/${pictureId('20261111T150000.000Z', 'clip.gif', [...'GIF89a'.codeUnits, 1, 2])}',
          );
        },
      );

      test(
        'when you send a PNG named "my shot (2).png", '
        'then its path keeps letters, digits and .-_ of its name, each other run a dash.',
        () async {
          await world.agents.sendToChat(
            agent.chatId,
            '',
            images: [
              ChatImage(name: 'my shot (2).png', bytes: png([1])),
            ],
          );

          expect(
            sends(world.core).last.$2,
            '$images/${agent.chatId}/${saved('20261111T150000.000Z', 'my-shot-2-.png', [1])}',
          );
        },
      );

      group('when you send "Look" with a PNG and a text file as images,', () {
        late Object? failure;

        setUp(() async {
          failure = await failureOf(
            () => world.agents.sendToChat(
              agent.chatId,
              'Look',
              images: [
                ChatImage(name: 'shot.png', bytes: png([1])),
                ChatImage(
                  name: 'notes.txt',
                  bytes: ByteData.sublistView(
                    Uint8List.fromList('not an image'.codeUnits),
                  ),
                ),
              ],
            ),
          );
        });

        test('then the send is refused as invalid, naming the text file.', () {
          expect(
            failure,
            isA<AgentException>()
                .having((e) => e.kind, 'kind', AgentErrorKind.invalid)
                .having(
                  (e) => e.message,
                  'message',
                  'notes.txt is not a PNG, JPEG, GIF or WebP image',
                ),
          );
        });

        test('then nothing is typed.', () {
          expect(sends(world.core), isEmpty);
        });

        test('then neither image is saved.', () {
          expect(Directory('$images/${agent.chatId}').existsSync(), isFalse);
        });
      });

      group('when you send "Look" with a PNG of 20 MB and a byte,', () {
        late Object? failure;

        setUp(() async {
          failure = await failureOf(
            () => world.agents.sendToChat(
              agent.chatId,
              'Look',
              images: [
                ChatImage(
                  name: 'big.png',
                  bytes: png(List.filled(20 * 1024 * 1024 - 7, 0)),
                ),
              ],
            ),
          );
        });

        test('then the send is refused as invalid, as over 20 MB.', () {
          expect(
            failure,
            isA<AgentException>()
                .having((e) => e.kind, 'kind', AgentErrorKind.invalid)
                .having(
                  (e) => e.message,
                  'message',
                  'image big.png is over 20 MB',
                ),
          );
        });

        test('then nothing is typed.', () {
          expect(sends(world.core), isEmpty);
        });
      });

      test(
        'when you send "Look" with a PNG of exactly 20 MB, '
        'then the agent is typed its path.',
        () async {
          await world.agents.sendToChat(
            agent.chatId,
            'Look',
            images: [
              ChatImage(
                name: 'big.png',
                bytes: png(List.filled(20 * 1024 * 1024 - 8, 0)),
              ),
            ],
          );

          expect(
            sends(world.core).last.$2,
            'Look\n$images/${agent.chatId}/${saved('20261111T150000.000Z', 'big.png', List.filled(20 * 1024 * 1024 - 8, 0))}',
          );
        },
      );
    });

    group(
      'Given a Claude chat paused at session "s72-paused", its images kept in a folder,',
      () {
        late ChatWorld world;
        late String images;
        late AgentView agent;

        setUpAll(() async {
          (world, images) = await imagesWorld(builder);
          agent = await world.launch();
          await world.pause(agent.chatId, session: 's72-paused');
        });

        group(
          'when you send "Look at this" with a PNG named pasted-1432.png,',
          () {
            late ChatItem waiting;
            late (Object?, Object?, Object?) typed;

            setUpAll(() async {
              await world.agents.sendToChat(
                agent.chatId,
                'Look at this',
                images: [
                  ChatImage(name: 'pasted-1432.png', bytes: png([1])),
                ],
              );
              waiting = world.agents.heldOf(agent.chatId).single;
              final back = await world.readyBack(agent.chatId);
              await until(
                () => sends(world.core).any((send) => send.$1 == back.id),
              );
              typed = sends(world.core).last;
            });

            test(
              'then, while it waits, its message shows the words and the image.',
              () {
                expect(
                  [waiting.text, waiting.images],
                  [
                    'Look at this',
                    [
                      saved('20261111T150000.000Z', 'pasted-1432.png', [1]),
                    ],
                  ],
                );
              },
            );

            test(
              'then, once the chat is back, its agent is typed the words, then the image\'s path.',
              () {
                expect(
                  typed.$2,
                  'Look at this\n'
                  '$images/${agent.chatId}/${saved('20261111T150000.000Z', 'pasted-1432.png', [1])}',
                );
              },
            );
          },
        );
      },
    );

    group(
      'Given an image you sent to a live Claude chat, and another live chat with an image of its own,',
      () {
        late ChatWorld world;
        late String images;
        late AgentView agent;
        late AgentView other;

        setUpAll(() async {
          (world, images) = await imagesWorld(builder);
          agent = await readyChatIn(world);
          other = await readyChatIn(world);
          await world.agents.sendToChat(
            agent.chatId,
            'Look',
            images: [
              ChatImage(name: 'mine.png', bytes: png([1, 2, 3])),
            ],
          );
          await world.agents.sendToChat(
            other.chatId,
            'Look',
            images: [
              ChatImage(name: 'theirs.png', bytes: png([4])),
            ],
          );
        });

        test(
          'when the app asks the chat for that image by its id, '
          'then it gets its bytes.',
          () async {
            final bytes = await world.agents.image(
              agent.chatId,
              saved('20261111T150000.000Z', 'mine.png', [1, 2, 3]),
            );

            expect(bytesOf(bytes), bytesOf(png([1, 2, 3])));
          },
        );

        test(
          'when the app asks the chat for the other chat\'s image by its id, '
          'then it is not found.',
          () async {
            final failure = await failureOf(
              () => world.agents.image(
                agent.chatId,
                saved('20261111T150000.000Z', 'theirs.png', [4]),
              ),
            );

            expect(
              failure,
              isA<AgentException>().having(
                (e) => e.kind,
                'kind',
                AgentErrorKind.notFound,
              ),
            );
          },
        );

        test(
          'when the app asks the chat for the other chat\'s image by a path up out of its folder, '
          'then it is not found.',
          () async {
            final failure = await failureOf(
              () => world.agents.image(
                agent.chatId,
                '../${other.chatId}/${saved('20261111T150000.000Z', 'theirs.png', [4])}',
              ),
            );

            expect(
              failure,
              isA<AgentException>().having(
                (e) => e.kind,
                'kind',
                AgentErrorKind.notFound,
              ),
            );
          },
        );

        test(
          'when the app asks the chat for a file its folder holds that is not named as an image, '
          'then it is not found.',
          () async {
            File(
              '$images/${agent.chatId}/notes.txt',
            ).writeAsStringSync('not an image');

            final failure = await failureOf(
              () => world.agents.image(agent.chatId, 'notes.txt'),
            );

            expect(
              failure,
              isA<AgentException>().having(
                (e) => e.kind,
                'kind',
                AgentErrorKind.notFound,
              ),
            );
          },
        );

        test(
          'when the app asks the chat for a link in its folder named as an image, '
          'then it is not found.',
          () async {
            Link(
              '$images/${agent.chatId}/20261111T150001.000Z-link.png',
            ).createSync(
              '$images/${other.chatId}/${saved('20261111T150000.000Z', 'theirs.png', [4])}',
            );

            final failure = await failureOf(
              () => world.agents.image(
                agent.chatId,
                '20261111T150001.000Z-link.png',
              ),
            );

            expect(
              failure,
              isA<AgentException>().having(
                (e) => e.kind,
                'kind',
                AgentErrorKind.notFound,
              ),
            );
          },
        );
      },
    );

    group(
      'Given a chat, and an image already in the folder of the chat the next launch makes,',
      () {
        late ChatWorld world;
        late String folder;

        setUpAll(() async {
          final String images;
          (world, images) = await imagesWorld(builder);
          final first = await world.launch();
          folder = '$images/${first.chatId + 1}';
          Directory(folder).createSync(recursive: true);
          File(
            '$folder/20261111T140000.000Z-old.png',
          ).writeAsBytesSync(bytesOf(png([1])));
        });

        group('when hc refuses that launch, and its chat row goes,', () {
          late Object? failure;

          setUpAll(() async {
            world.terminals.refuseRun = 'spawn_failed';
            final work = await Directory.systemTemp.createTemp('work.');
            addTearDown(() => work.delete(recursive: true));
            failure = await failureOf(
              () => world.agents.launch(
                LaunchRequest(kind: AgentKind.claude, cwd: work.path),
              ),
            );
          });

          test('then the launch fails as invalid.', () {
            expect(
              failure,
              isA<AgentException>().having(
                (e) => e.kind,
                'kind',
                AgentErrorKind.invalid,
              ),
            );
          });

          test('then its images\' folder goes with it.', () {
            expect(Directory(folder).existsSync(), isFalse);
          });
        });
      },
    );

    group(
      'Given a Codex chat that came back for your message "Taken once" with blue.png, its agent typed it,',
      () {
        late ChatWorld world;
        late AgentView back;
        late String path;
        late String typed;

        setUpAll(() async {
          (world, _) = await imagesWorld(builder);
          final agent = await world.launch(kind: AgentKind.codex);
          await world.pause(agent.chatId, session: 's72-taken-once');
          await world.agents.sendToChat(
            agent.chatId,
            'Taken once',
            images: [
              ChatImage(name: 'blue.png', bytes: png([1])),
            ],
          );
          back = await world.readyBack(agent.chatId);
          await until(
            () => sends(world.core).any((send) => send.$1 == back.id),
          );
          typed = sends(world.core).last.$2! as String;
          path = '${(await scratchFolder()).path}/rollout.jsonl';
          await writeLines(path, []);
          await world.labelSession(
            back.id,
            sessionId: 's72-taken-once',
            path: path,
          );
        });

        group(
          'when its transcript records that message, and the server reads it back,',
          () {
            setUpAll(() async {
              await appendLines(path, [codexMessage('taken-once', typed)]);
              await world.agents.readHeldBack(
                back.chatId,
                after: TranscriptPlace.start,
              );
            });

            test('then the message waits for the chat no more.', () {
              expect(world.agents.heldOf(back.chatId), isEmpty);
            });
          },
        );
      },
    );

    group(
      'Given a Codex chat whose message "Taken once" with blue.png its transcript recorded, and the server read back,',
      () {
        late ChatWorld world;
        late AgentView back;
        late String typed;

        setUpAll(() async {
          (world, _) = await imagesWorld(builder);
          final agent = await world.launch(kind: AgentKind.codex);
          await world.pause(agent.chatId, session: 's72-taken-again');
          await world.agents.sendToChat(
            agent.chatId,
            'Taken once',
            images: [
              ChatImage(name: 'blue.png', bytes: png([1])),
            ],
          );
          back = await world.readyBack(agent.chatId);
          await until(
            () => sends(world.core).any((send) => send.$1 == back.id),
          );
          typed = sends(world.core).last.$2! as String;
          final path = '${(await scratchFolder()).path}/rollout.jsonl';
          await writeLines(path, [codexMessage('taken-again', typed)]);
          await world.labelSession(
            back.id,
            sessionId: 's72-taken-again',
            path: path,
          );
          await world.agents.readHeldBack(
            back.chatId,
            after: TranscriptPlace.start,
          );
        });

        group('when you pause it, send it "Next", and it comes back,', () {
          late List<Object?> repeated;

          setUpAll(() async {
            await world.pause(back.chatId, session: 's72-taken-again');
            await world.agents.sendToChat(back.chatId, 'Next');
            final next = await world.readyBack(back.chatId);
            await until(
              () => sends(
                world.core,
              ).any((send) => send.$1 == next.id && send.$2 == 'Next'),
            );
            repeated = [
              for (final send in sends(world.core))
                if (send.$2 == typed) send.$2,
            ];
          });

          test('then "Taken once" was typed into its agent once.', () {
            expect(repeated, hasLength(1));
          });
        });
      },
    );

    group('Given a live Claude chat,', () {
      late ChatWorld world;
      late AgentView agent;

      setUpAll(() async {
        (world, _) = await imagesWorld(
          builder,
          pasteHold: const Duration(seconds: 1),
        );
        agent = await readyChatIn(world);
      });

      group(
        'when you send "First" with blue.png, and "Second" right after it, before the first is answered,',
        () {
          late List<String> firstLines;

          setUpAll(() async {
            final first = world.agents.sendToChat(
              agent.chatId,
              'First',
              images: [
                ChatImage(name: 'blue.png', bytes: png([1])),
              ],
            );
            final second = world.agents.sendToChat(agent.chatId, 'Second');
            await Future.wait([first, second]);
            firstLines = [
              for (final send in sends(world.core))
                (send.$2! as String).split('\n').first,
            ];
          });

          test('then its agent is typed "First", then "Second".', () {
            expect(firstLines, ['First', 'Second']);
          });
        },
      );
    });

    group(
      'Given a live Claude chat whose hc refuses what is sent, as its terminal has ended,',
      () {
        late ChatWorld world;
        late String images;
        late AgentView agent;

        setUpAll(() async {
          (world, images) = await imagesWorld(builder);
          agent = await readyChatIn(world);
          world.terminals.refuseSend = 'finished';
        });

        group('when you send "Look" with refused.png,', () {
          late Object? failure;

          setUpAll(() async {
            failure = await failureOf(
              () => world.agents.sendToChat(
                agent.chatId,
                'Look',
                images: [
                  ChatImage(name: 'refused.png', bytes: png([1])),
                ],
              ),
            );
          });

          test('then the send is refused as stopped.', () {
            expect(
              failure,
              isA<AgentException>().having(
                (e) => e.kind,
                'kind',
                AgentErrorKind.stopped,
              ),
            );
          });

          test('then nothing it saved stays.', () {
            expect(Directory('$images/${agent.chatId}').existsSync(), isFalse);
          });
        });
      },
    );

    group('Given a folder a new chat can start in, its images kept in a folder,', () {
      late ChatWorld world;
      late String images;
      late String folder;

      setUp(() async {
        (world, images) = await imagesWorld(builder);
        folder = (await scratchFolder()).path;
      });

      test(
        'when the app launches a Claude chat there with "Look at this" and pasted-1432.png, '
        'then, once it is ready, its agent is typed the words, then the image\'s path.',
        () async {
          final agent = await world.agents.launch(
            LaunchRequest(
              kind: AgentKind.claude,
              cwd: folder,
              task: 'Look at this',
              images: [
                ChatImage(name: 'pasted-1432.png', bytes: png([1])),
              ],
            ),
          );
          world.terminals.status(agent.id, 'idle');
          await until(
            () => sends(world.core).any((send) => send.$1 == agent.id),
          );

          expect(
            sends(world.core).last.$2,
            'Look at this\n'
            '$images/${agent.chatId}/${saved('20261111T150000.000Z', 'pasted-1432.png', [1])}',
          );
        },
      );

      test(
        'when the app launches a Claude chat there with pasted-1432.png and no words, '
        'then, once it is ready, its agent is typed the image\'s path alone.',
        () async {
          final agent = await world.agents.launch(
            LaunchRequest(
              kind: AgentKind.claude,
              cwd: folder,
              images: [
                ChatImage(name: 'pasted-1432.png', bytes: png([1])),
              ],
            ),
          );
          world.terminals.status(agent.id, 'idle');
          await until(
            () => sends(world.core).any((send) => send.$1 == agent.id),
          );

          expect(
            sends(world.core).last.$2,
            '$images/${agent.chatId}/${saved('20261111T150000.000Z', 'pasted-1432.png', [1])}',
          );
        },
      );

      group(
        'when the app launches a Claude chat there with "Look" and a text file as its image,',
        () {
          late int chatsBefore;
          late Object? failure;

          setUp(() async {
            chatsBefore = await Chat.db.count(builder.build());
            failure = await failureOf(
              () => world.agents.launch(
                LaunchRequest(
                  kind: AgentKind.claude,
                  cwd: folder,
                  task: 'Look',
                  images: [
                    ChatImage(
                      name: 'notes.txt',
                      bytes: ByteData.sublistView(
                        Uint8List.fromList('not an image'.codeUnits),
                      ),
                    ),
                  ],
                ),
              ),
            );
          });

          test('then the launch is refused as invalid, naming the file.', () {
            expect(
              failure,
              isA<AgentException>()
                  .having((e) => e.kind, 'kind', AgentErrorKind.invalid)
                  .having(
                    (e) => e.message,
                    'message',
                    'notes.txt is not a PNG, JPEG, GIF or WebP image',
                  ),
            );
          });

          test('then no chat is made.', () async {
            expect(await Chat.db.count(builder.build()), chatsBefore);
          });

          test('then nothing is typed.', () {
            expect(sends(world.core), isEmpty);
          });
        },
      );
    });
  }, rollbackDatabase: RollbackDatabase.disabled);
}
