import 'dart:io';
import 'dart:typed_data';

import 'package:ruddr_server/src/generated/protocol.dart';
import 'package:test/test.dart';

import '../decisions/support/decision_world.dart'
    show pngBytes, pngId, pngImage;
import '../hc/support/waits.dart';
import '../integration/test_tools/serverpod_test_tools.dart';
import '../team/support/team_support.dart';
import 'support/state_world.dart';

/// The session a pause keeps of the coordinator's.
const session = '5d0c7a21-0000-4000-8000-000000000024';

/// Your questions' images on a block (S192), as a note's on a decision are
/// (S84): kept with the chat's images, named in the thread's entry, and
/// given to its agent in the question's line, the words holding `[image N]`
/// where each stood, the line naming each by its place among the message's
/// images (S97), and each image's path on a line of its own after them.
void main() {
  withServerpod(
    "Your questions' images on a block",
    (sessionBuilder, _) {
      group(
        'Given a coordinator whose s24 "S24 · Pause one agent" is at v1, its agent idle, and the app watching its state,',
        () {
          late StateWorld world;
          late Teammate coordinator;
          late List<StateEvent> events;

          /// Where the chat's image [id] is kept.
          String keptAt(String id) =>
              '${world.directory}/images/${coordinator.chatId}/$id';

          setUp(() async {
            world = await StateWorld.start(
              sessionBuilder,
              clock: DateTime.utc(2026, 11, 9, 17, 2),
            );
            coordinator = await world.coordinatorOf('app');
            await world.state.set(
              coordinator.token,
              's24',
              title: 'S24 · Pause one agent',
              markdown: 'Through the gate, in review',
            );
            world.chats.terminals.status(coordinator.agent.id, 'idle');
            await until(
              () =>
                  world
                      .chats
                      .agents
                      .agents[coordinator.agent.id]
                      ?.status
                      ?.state ==
                  AgentState.idle,
            );
            events = await world.watching(coordinator.chatId);
          });

          group('when you ask "Like [image 1]?" on s24 at 17:30 with red.png,', () {
            late StateEntry asked;
            late StateBlockView whole;

            setUp(() async {
              world.clock = DateTime.utc(2026, 11, 9, 17, 30);
              asked = await world.state.ask(
                coordinator.chatId,
                's24',
                'Like [image 1]?',
                images: [pngImage('red.png')],
              );
              await until(
                () => world.typedInto(coordinator.agent.id).isNotEmpty,
              );
              whole = await world.wholeOf(coordinator, 's24');
            });

            test(
              "then its entry names red.png, kept with the chat's images.",
              () {
                expect(asked.images, [
                  pngId('20261109T173000.000Z', 'red.png'),
                ]);
                expect(
                  File(
                    keptAt(pngId('20261109T173000.000Z', 'red.png')),
                  ).readAsBytesSync(),
                  pngBytes('red.png'),
                );
              },
            );

            test('then the app is told s24 changed.', () {
              expect(
                [events.last.kind, events.last.block?.block],
                [StateEventKind.changed, 's24'],
              );
            });

            test(
              'then the State panel opens s24 with the question in its thread, naming red.png.',
              () {
                final [question] = whole.thread;
                expect(question.text, 'Like [image 1]?');
                expect(question.images, [
                  pngId('20261109T173000.000Z', 'red.png'),
                ]);
              },
            );

            test(
              "then its agent is typed the question's line, naming its [image 1] the message's image 1, then red.png's path on a line of its own.",
              () {
                expect(world.typedInto(coordinator.agent.id), [
                  '<ruddr-watch>\n'
                      "s24 question q1 · “Like [image 1]?” · [image 1] is this message's image 1\n"
                      '${keptAt(pngId('20261109T173000.000Z', 'red.png'))}\n'
                      '</ruddr-watch>',
                ]);
              },
            );
          });

          test(
            'when you ask on s24 at 17:30 with red.png alone, no words, '
            "then its agent is typed the question's line with no words, naming its [image 1], then red.png's path.",
            () async {
              world.clock = DateTime.utc(2026, 11, 9, 17, 30);

              await world.state.ask(
                coordinator.chatId,
                's24',
                '  ',
                images: [pngImage('red.png')],
              );
              await until(
                () => world.typedInto(coordinator.agent.id).isNotEmpty,
              );

              expect(world.typedInto(coordinator.agent.id), [
                '<ruddr-watch>\n'
                    "s24 question q1 · [image 1] is this message's image 1\n"
                    '${keptAt(pngId('20261109T173000.000Z', 'red.png'))}\n'
                    '</ruddr-watch>',
              ]);
            },
          );

          // The space after a picture at a question's end stays, as the box
          // sent it, so the question reads the same once the server answers
          // (A343's answer on its round 2).
          test(
            'when you ask "Like this? [image 1] " on s24 with red.png, the box\'s space after it, '
            'then the question keeps your words as sent, the space after the picture too.',
            () async {
              final asked = await world.state.ask(
                coordinator.chatId,
                's24',
                'Like this? [image 1] ',
                images: [pngImage('red.png')],
              );
              await until(
                () => world.typedInto(coordinator.agent.id).isNotEmpty,
                what: 'the question given to its agent',
              );

              expect(asked.text, 'Like this? [image 1] ');
            },
          );

          test(
            'when you ask "Like this?" on s24 with red.png, then notes.txt, which is no image, '
            "then the question is refused as invalid, s24's thread staying empty and the chat keeping no image.",
            () async {
              final asking = world.state.ask(
                coordinator.chatId,
                's24',
                'Like this?',
                images: [pngImage('red.png'), textFile('notes.txt')],
              );

              await expectLater(
                asking,
                throwsA(
                  agentError(
                    AgentErrorKind.invalid,
                    'notes.txt is not a PNG, JPEG, GIF or WebP image',
                  ),
                ),
              );
              final whole = await world.wholeOf(coordinator, 's24');
              expect(whole.thread, isEmpty);
              expect(
                Directory(
                  '${world.directory}/images/${coordinator.chatId}',
                ).existsSync(),
                isFalse,
              );
            },
          );
        },
      );

      group(
        'Given a coordinator whose s24 "S24 · Pause one agent" and s25 "S25 · Projects and notes" are at v1, and its agent paused,',
        () {
          late StateWorld world;
          late Teammate coordinator;

          /// Where the chat's image [id] is kept.
          String keptAt(String id) =>
              '${world.directory}/images/${coordinator.chatId}/$id';

          setUp(() async {
            world = await StateWorld.start(
              sessionBuilder,
              clock: DateTime.utc(2026, 11, 9, 17, 2),
            );
            coordinator = await world.coordinatorOf('app');
            await world.state.set(
              coordinator.token,
              's24',
              title: 'S24 · Pause one agent',
              markdown: 'Through the gate, in review',
            );
            await world.state.set(
              coordinator.token,
              's25',
              title: 'S25 · Projects and notes',
              markdown: 'Approved · lands after S24',
            );
            await world.chats.pause(coordinator.chatId, session: session);
          });

          test(
            'when you ask "Which tests? [image 1]" on s25 at 17:30 with red.png, then "Like [image 1]?" on s24 at 17:31 with blue.png, and its agent is back and ready, '
            "then both are typed into it in one block, s24's [image 1] named the message's image 2, each image's path after its line.",
            () async {
              world.clock = DateTime.utc(2026, 11, 9, 17, 30);
              await world.state.ask(
                coordinator.chatId,
                's25',
                'Which tests? [image 1]',
                images: [pngImage('red.png')],
              );
              world.clock = DateTime.utc(2026, 11, 9, 17, 31);
              await world.state.ask(
                coordinator.chatId,
                's24',
                'Like [image 1]?',
                images: [pngImage('blue.png')],
              );

              await world.chats.agents.resume(coordinator.chatId);
              final back = await world.chats.readyBack(coordinator.chatId);
              await world.typedUpTo(coordinator, 's24', 1);
              await world.typedUpTo(coordinator, 's25', 1);

              expect(world.typedInto(back.id), [
                '<ruddr-watch>\n'
                    "s25 question q1 · “Which tests? [image 1]” · [image 1] is this message's image 1\n"
                    '${keptAt(pngId('20261109T173000.000Z', 'red.png'))}\n'
                    "s24 question q1 · “Like [image 1]?” · [image 1] is this message's image 2\n"
                    '${keptAt(pngId('20261109T173100.000Z', 'blue.png'))}\n'
                    '</ruddr-watch>',
              ]);
            },
          );

          test(
            'when you ask "Like [image 1]?" on s24 at 17:30 with red.png, the server starts again, '
            "and its agent is back and ready, "
            "then the question is typed into it with red.png's path, read back from its thread.",
            () async {
              world.clock = DateTime.utc(2026, 11, 9, 17, 30);
              await world.state.ask(
                coordinator.chatId,
                's24',
                'Like [image 1]?',
                images: [pngImage('red.png')],
              );

              await world.restart();
              await world.chats.agents.resume(coordinator.chatId);
              final back = await world.chats.readyBack(coordinator.chatId);
              await until(() => world.typedInto(back.id).isNotEmpty);

              expect(world.typedInto(back.id), [
                '<ruddr-watch>\n'
                    "s24 question q1 · “Like [image 1]?” · [image 1] is this message's image 1\n"
                    '${keptAt(pngId('20261109T173000.000Z', 'red.png'))}\n'
                    '</ruddr-watch>',
              ]);
            },
          );
        },
      );
    },
    rollbackDatabase: RollbackDatabase.disabled,
  );
}

/// A file named [name] the app sends as an image that holds no image's
/// bytes.
ChatImage textFile(String name) => ChatImage(
  name: name,
  bytes: ByteData.sublistView(Uint8List.fromList('Only words'.codeUnits)),
);
