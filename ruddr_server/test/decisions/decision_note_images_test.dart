import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:ruddr_server/src/generated/protocol.dart';
import 'package:ruddr_server/src/services.dart';
import 'package:test/test.dart';

import '../integration/test_tools/serverpod_test_tools.dart';
import '../team/support/team_support.dart';
import 'support/decision_world.dart';
import '../support/sessions.dart';

/// Where the live app's window goes: options A, the recommendation, and B.
const window =
    "# Where does the live app's window go?\n"
    "It's a frameless WebView2 with its own title bar and size presets.\n"
    '## A. Docked, with Pop out {rec}\n'
    'In the side panel, scaled to fit.\n'
    '## B. Always its own window\n'
    'Real size every time, snapped beside the app.';

/// Your notes' and answers' images on a decision (S84, A70's server half),
/// as a message's are (S72): kept with the decision's chat's images, named
/// in the thread's entry, and given to its agent in the watch's line, the
/// words holding `[image N]` where each stood, the line naming each by its
/// place among the message's images (S97), and each image's path on a
/// line of its own after them.
void main() {
  withServerpod(
    'Your notes\' and answers\' images on a decision',
    (sessionBuilder, endpoints) {
      group(
        'Given shell/p1 "Where does the live app\'s window go?" in the project "app", waiting, at 14:30,',
        () {
          late DecisionWorld world;
          late Teammate coordinator;
          late int decisionId;

          /// Where the chat's image [id] is kept.
          String keptAt(String id) =>
              '${world.directory}/images/${coordinator.chatId}/$id';

          setUp(() async {
            world = await DecisionWorld.start(
              sessionBuilder,
              now: () => DateTime.utc(2026, 11, 9, 14, 30),
              typesNotes: true,
            );
            RuddrServices.decisions = world.decisions;
            addTearDown(() => RuddrServices.decisions = null);
            coordinator = await world.coordinatorOf('app');
            await world.decisions.open(
              coordinator.token,
              topic: 'shell',
              kind: DecisionKind.one,
              waits: true,
              markdown: window,
            );
            decisionId = (await world.rowsOf(coordinator)).single.id!;
          });

          group(
            'when you note "Too small next to [image 1]" on A at v1 with red.png,',
            () {
              late DecisionEntry entry;
              late String given;

              setUp(() async {
                entry = await endpoints.decisions.note(
                  asOwner(sessionBuilder),
                  decisionId,
                  1,
                  'A',
                  'Too small next to [image 1]',
                  images: [pngImage('red.png')],
                );
                given = await world.nextWatch(coordinator);
              });

              test(
                'then its entry names red.png, kept with the chat\'s images.',
                () {
                  expect(entry.images, [
                    pngId('20261109T143000.000Z', 'red.png'),
                  ]);
                  expect(
                    File(
                      keptAt(pngId('20261109T143000.000Z', 'red.png')),
                    ).readAsBytesSync(),
                    pngBytes('red.png'),
                  );
                },
              );

              test(
                'then its agent is typed its line, naming its [image 1] the message\'s image 1, then red.png\'s path on a line of its own.',
                () {
                  expect(
                    given,
                    "shell/p1 note n1 on A · “Too small next to [image 1]” · [image 1] is this message's image 1\n"
                    '${keptAt(pngId('20261109T143000.000Z', 'red.png'))}',
                  );
                },
              );
            },
          );

          // The space after a picture at a note's end stays, as the box
          // sent it, so the note reads the same once the server answers
          // (A343's answer on its round 2).
          test(
            'when you note "Too small next to [image 1] " on A at v1 with red.png, the box\'s space after it, '
            'then its entry keeps your words as sent, the space after the picture too.',
            () async {
              final entry = await endpoints.decisions.note(
                asOwner(sessionBuilder),
                decisionId,
                1,
                'A',
                'Too small next to [image 1] ',
                images: [pngImage('red.png')],
              );
              await world.nextWatch(coordinator);

              expect(entry.text, 'Too small next to [image 1] ');
            },
          );

          group(
            'when you note "[image 1] or [image 2]?" on B at v1 with red.png and blue.png,',
            () {
              late DecisionEntry entry;
              late String given;

              setUp(() async {
                entry = await endpoints.decisions.note(
                  asOwner(sessionBuilder),
                  decisionId,
                  1,
                  'B',
                  '[image 1] or [image 2]?',
                  images: [pngImage('red.png'), pngImage('blue.png')],
                );
                given = await world.nextWatch(coordinator);
              });

              test('then its entry names red.png, then blue.png.', () {
                expect(entry.images, [
                  pngId('20261109T143000.000Z', 'red.png'),
                  pngId('20261109T143000.001Z', 'blue.png'),
                ]);
              });

              test(
                'then its agent is typed its line, naming its [image 1] and [image 2] the message\'s images 1 and 2, then red.png\'s path and blue.png\'s, each on a line of its own.',
                () {
                  expect(
                    given,
                    "shell/p1 note n1 on B · “[image 1] or [image 2]?” · [image 1] and [image 2] are this message's images 1 and 2\n"
                    '${keptAt(pngId('20261109T143000.000Z', 'red.png'))}\n'
                    '${keptAt(pngId('20261109T143000.001Z', 'blue.png'))}',
                  );
                },
              );
            },
          );

          group(
            'when you answer A with the note "Like [image 1]" and red.png,',
            () {
              late DecisionEntry entry;
              late String given;

              setUp(() async {
                entry = await endpoints.decisions.answer(
                  asOwner(sessionBuilder),
                  decisionId,
                  1,
                  ['A'],
                  'Like [image 1]',
                  images: [pngImage('red.png')],
                );
                given = await world.nextWatch(coordinator);
              });

              test(
                'then its entry names red.png, kept with the chat\'s images.',
                () {
                  expect(entry.images, [
                    pngId('20261109T143000.000Z', 'red.png'),
                  ]);
                  expect(
                    File(
                      keptAt(pngId('20261109T143000.000Z', 'red.png')),
                    ).readAsBytesSync(),
                    pngBytes('red.png'),
                  );
                },
              );

              test(
                'then its agent is typed its line, naming its [image 1] the message\'s image 1, ending with the command that settles it on A, then red.png\'s path on a line of its own.',
                () {
                  expect(
                    given,
                    "shell/p1 answer n1: A · “Like [image 1]” · [image 1] is this message's image 1 · "
                    'ruddr decision settle shell/p1 A\n'
                    '${keptAt(pngId('20261109T143000.000Z', 'red.png'))}',
                  );
                },
              );
            },
          );

          test(
            'when you answer A with the note "Like [image 1] " and red.png, the box\'s space after it, '
            'then its entry keeps your words as sent, the space after the picture too.',
            () async {
              final entry = await endpoints.decisions.answer(
                asOwner(sessionBuilder),
                decisionId,
                1,
                ['A'],
                'Like [image 1] ',
                images: [pngImage('red.png')],
              );
              await world.nextWatch(coordinator);

              expect(entry.text, 'Like [image 1] ');
            },
          );

          group(
            'when you answer A with the note "[image 1], not [image 2]" and red.png and blue.png,',
            () {
              late DecisionEntry entry;
              late String given;

              setUp(() async {
                entry = await endpoints.decisions.answer(
                  asOwner(sessionBuilder),
                  decisionId,
                  1,
                  ['A'],
                  '[image 1], not [image 2]',
                  images: [pngImage('red.png'), pngImage('blue.png')],
                );
                given = await world.nextWatch(coordinator);
              });

              test('then its entry names red.png, then blue.png.', () {
                expect(entry.images, [
                  pngId('20261109T143000.000Z', 'red.png'),
                  pngId('20261109T143000.001Z', 'blue.png'),
                ]);
              });

              test(
                'then its agent is typed its line, naming its [image 1] and [image 2] the message\'s images 1 and 2, ending with the command that settles it on A, then red.png\'s path and blue.png\'s, each on a line of its own.',
                () {
                  expect(
                    given,
                    "shell/p1 answer n1: A · “[image 1], not [image 2]” · [image 1] and [image 2] are this message's images 1 and 2 · "
                    'ruddr decision settle shell/p1 A\n'
                    '${keptAt(pngId('20261109T143000.000Z', 'red.png'))}\n'
                    '${keptAt(pngId('20261109T143000.001Z', 'blue.png'))}',
                  );
                },
              );
            },
          );

          test(
            'when you note red.png alone on A at v1, '
            'then its agent is typed its line with no words, naming [image 1] the message\'s image 1, then red.png\'s path.',
            () async {
              await endpoints.decisions.note(
                asOwner(sessionBuilder),
                decisionId,
                1,
                'A',
                '',
                images: [pngImage('red.png')],
              );

              expect(
                await world.nextWatch(coordinator),
                "shell/p1 note n1 on A · [image 1] is this message's image 1\n"
                '${keptAt(pngId('20261109T143000.000Z', 'red.png'))}',
              );
            },
          );

          group(
            'when you note "Too small next to [image 1]" on A at v1 with notes.txt, which is no image,',
            () {
              AgentException? refused;

              setUp(() async {
                refused = null;
                try {
                  await endpoints.decisions.note(
                    asOwner(sessionBuilder),
                    decisionId,
                    1,
                    'A',
                    'Too small next to [image 1]',
                    images: [
                      ChatImage(
                        name: 'notes.txt',
                        bytes: ByteData.sublistView(
                          Uint8List.fromList(utf8.encode('Too small')),
                        ),
                      ),
                    ],
                  );
                } on AgentException catch (error) {
                  refused = error;
                }
              });

              test('then the note is refused as invalid.', () {
                expect(refused?.kind, AgentErrorKind.invalid);
              });

              test(
                'then its thread holds no note, and the chat no image.',
                () {
                  expect(
                    [
                      world.threadOf(coordinator, 'shell', 'p1'),
                      Directory(
                        '${world.directory}/images/${coordinator.chatId}',
                      ).existsSync(),
                    ],
                    [<Object?>[], false],
                  );
                },
              );
            },
          );
        },
      );

      group(
        'Given shell/p1 "Where does the live app\'s window go?" in the project "app", waiting, at 14:30, with your note "Too small next to [image 1]" on A at v1 with red.png, its coordinator paused when you wrote it,',
        () {
          late DecisionWorld world;
          late Teammate coordinator;
          late int decisionId;

          setUpAll(() async {
            world = await DecisionWorld.start(
              sessionBuilder,
              now: () => DateTime.utc(2026, 11, 9, 14, 30),
              typesNotes: true,
            );
            coordinator = await world.coordinatorOf('app');
            await world.decisions.open(
              coordinator.token,
              topic: 'shell',
              kind: DecisionKind.one,
              waits: true,
              markdown: window,
            );
            decisionId = (await world.rowsOf(coordinator)).single.id!;
            await world.pause(
              coordinator,
              session: '5d0c7a21-0000-4000-8000-000000000157',
            );
            await world.decisions.note(
              decisionId,
              version: 1,
              pin: 'A',
              text: 'Too small next to [image 1]',
              images: [pngImage('red.png')],
            );
          });

          group(
            'when the server starts again, its coordinator is back and ready, and the app views it,',
            () {
              late String given;
              late List<DecisionViewEvent> events;

              setUpAll(() async {
                await world.restart();
                await world.chats.agents.resume(coordinator.chatId);
                final back = await world.readyBack(coordinator.chatId);
                given = await world.nextWatch((
                  agent: back,
                  chatId: coordinator.chatId,
                  token: coordinator.token,
                ));
                events = await world.viewing(decisionId);
              });

              test(
                'then its agent is typed its line, naming its [image 1] the message\'s image 1, then red.png\'s path on a line of its own.',
                () {
                  expect(
                    given,
                    "shell/p1 note n1 on A · “Too small next to [image 1]” · [image 1] is this message's image 1\n"
                    '${world.directory}/images/${coordinator.chatId}/'
                    '${pngId('20261109T143000.000Z', 'red.png')}',
                  );
                },
              );

              test('then the snapshot\'s n1 names red.png.', () {
                expect(
                  [
                    for (final entry in events.first.thread!)
                      [entry.id, entry.images],
                  ],
                  [
                    [
                      'n1',
                      [pngId('20261109T143000.000Z', 'red.png')],
                    ],
                  ],
                );
              });
            },
          );
        },
      );

      group(
        'Given the page on "design" open by its coordinator, its notes set together, with design/p1 "Where does Try it open?" on its #d-card and "Overlay like [image 1]?" on p1\'s question with red.png waiting, at 14:30,',
        () {
          late DecisionWorld world;
          late Teammate coordinator;
          late int pageId;
          late int questionId;
          late String red;

          setUp(() async {
            world = await DecisionWorld.start(
              sessionBuilder,
              now: () => DateTime.utc(2026, 11, 9, 14, 30),
              typesNotes: true,
            );
            final repository = await gitRepository(name: 'app');
            coordinator = await world.coordinatorInRepository(repository);
            await writeIn(
              repository,
              'design/index.html',
              '<section id="d" data-states="card"><p>Drawn</p></section>',
            );
            await world.pages.open(
              coordinator.token,
              file: '$repository/design/index.html',
              topic: 'design',
            );
            pageId = (await world.pageRowsOf(coordinator)).single.id!;
            await world.pages.setNotes(pageId, PageNotes.together);
            await world.decisions.open(
              coordinator.token,
              topic: 'design',
              kind: DecisionKind.one,
              waits: true,
              markdown:
                  '# Where does Try it open?\n'
                  '## A. An overlay\n'
                  '## B. The App tab',
              pageAt: '#d-card',
            );
            questionId = (await world.rowsOf(coordinator)).single.id!;
            await world.decisions.note(
              questionId,
              version: 1,
              pin: 'q',
              text: 'Overlay like [image 1]?',
              images: [pngImage('red.png')],
            );
            red =
                '${world.directory}/images/${coordinator.chatId}/'
                '${pngId('20261109T143000.000Z', 'red.png')}';
          });

          test(
            'when you send its notes, '
            'then its agent is typed n1\'s line, naming its [image 1] the message\'s image 1, then red.png\'s path on a line of its own.',
            () async {
              await world.pages.sendNotes(pageId);

              expect(
                await world.nextWatch(coordinator),
                "design/p1 note n1 on the question · “Overlay like [image 1]?” · [image 1] is this message's image 1\n"
                '$red',
              );
            },
          );

          test(
            'when you delete n1 on p1, '
            'then red.png, kept until then, goes from the chat\'s images.',
            () async {
              final keptBefore = File(red).existsSync();
              await world.decisions.delete(questionId, 'n1');

              expect((keptBefore, File(red).existsSync()), (true, false));
            },
          );
        },
      );
    },
    rollbackDatabase: RollbackDatabase.disabled,
  );
}
