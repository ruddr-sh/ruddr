import 'dart:convert';
import 'dart:io';

import 'package:ruddr_server/src/generated/protocol.dart';
import 'package:ruddr_server/src/services.dart';
import 'package:test/test.dart';

import '../decisions/support/decision_world.dart';
import '../integration/test_tools/serverpod_test_tools.dart';
import '../team/support/team_support.dart';
import '../transcripts/support/fixtures.dart';
import '../support/sessions.dart';

/// What each of S97's probe's two long notes opens with, words that ask for
/// nothing, three times (docs/probes/s97-probe.txt).
final filler =
    'This note is long on purpose: it is filler for a probe of how a long '
        'typed note comes back once it is sent, and it asks for nothing '
        'of its own. ' *
    3;

/// The text of the user line in Claude's record [lines] that Claude wrote
/// its images' placeholders first in, `[Image #1]`.
String placeheld(List<String> lines) => [
  for (final line in lines)
    if (jsonDecode(line) case {
      'type': 'user',
      'message': {
        'content': [{'type': 'text', 'text': final String text}, ...],
      },
    } when text.startsWith('[Image #'))
      text,
].single;

/// Your notes' and writes' images on a page (S84, A70's server half), as a
/// message's are (S72): kept with the page's chat's images, named in the
/// thread's entry, and given to its agent in its typed line, the words
/// holding `[image N]` where each stood, the line naming each by its place
/// among the message's images (S97), and each image's path on a line of
/// its own after them; those of notes that wait keep theirs until sent
/// (S81), and a deleted one's go.
void main() {
  withServerpod(
    'Your notes\' and writes\' images on a page',
    (sessionBuilder, endpoints) {
      /// Opens design/index.html, in [caller]'s [repository], as its page on
      /// "design", and returns its row's id.
      Future<int> openPage(
        DecisionWorld world,
        String repository,
        Teammate caller,
      ) async {
        await writeIn(repository, 'design/index.html', '<p>Drawn</p>');
        await world.pages.open(
          caller.token,
          file: '$repository/design/index.html',
          topic: 'design',
        );
        return (await world.pageRowsOf(caller)).single.id!;
      }

      group(
        'Given the page on "design" open by its coordinator, its notes at once, at 14:30,',
        () {
          late DecisionWorld world;
          late Teammate coordinator;
          late int pageId;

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
            final repository = await gitRepository(name: 'app');
            coordinator = await world.coordinatorInRepository(repository);
            pageId = await openPage(world, repository, coordinator);
            await world.pages.setNotes(pageId, PageNotes.atOnce);
          });

          group(
            'when you note "Fewer, as [image 1]" on #rules with red.png,',
            () {
              late PageEntry entry;
              late String given;

              setUp(() async {
                entry = await endpoints.pages.note(
                  asOwner(sessionBuilder),
                  pageId,
                  1,
                  '#rules',
                  'Rules',
                  null,
                  'Fewer, as [image 1]',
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
                    "design page note n1 on #rules “Rules” · “Fewer, as [image 1]” · [image 1] is this message's image 1\n"
                    '${keptAt(pngId('20261109T143000.000Z', 'red.png'))}',
                  );
                },
              );
            },
          );

          group(
            'when you note "[image 1] or [image 2]?" on #rules with red.png and blue.png,',
            () {
              late PageEntry entry;
              late String given;

              setUp(() async {
                entry = await endpoints.pages.note(
                  asOwner(sessionBuilder),
                  pageId,
                  1,
                  '#rules',
                  'Rules',
                  null,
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
                    "design page note n1 on #rules “Rules” · “[image 1] or [image 2]?” · [image 1] and [image 2] are this message's images 1 and 2\n"
                    '${keptAt(pngId('20261109T143000.000Z', 'red.png'))}\n'
                    '${keptAt(pngId('20261109T143000.001Z', 'blue.png'))}',
                  );
                },
              );
            },
          );

          group(
            'when you note "Fewer?" on #rules, write "Like [image 1]" in n1 with red.png,',
            () {
              late PageEntry entry;
              late String given;

              setUp(() async {
                await world.pages.note(
                  pageId,
                  version: 1,
                  path: '#rules',
                  element: 'Rules',
                  text: 'Fewer?',
                );
                entry = await endpoints.pages.write(
                  asOwner(sessionBuilder),
                  pageId,
                  'n1',
                  'Like [image 1]',
                  images: [pngImage('red.png')],
                );
                given = (await world.nextWatchLines(coordinator, 3)).join('\n');
              });

              test(
                'then the write\'s entry names red.png, kept with the chat\'s images.',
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
                'then its agent is typed n1\'s line, then the write\'s, naming its [image 1] the message\'s image 1, then red.png\'s path on a line of its own.',
                () {
                  expect(
                    given,
                    'design page note n1 on #rules “Rules” · “Fewer?”\n'
                    "design page note n2 in n1 · “Like [image 1]” · [image 1] is this message's image 1\n"
                    '${keptAt(pngId('20261109T143000.000Z', 'red.png'))}',
                  );
                },
              );
            },
          );

          group(
            'when you note "Fewer?" on #rules, write "[image 1], not [image 2]" in n1 with red.png and blue.png,',
            () {
              late PageEntry entry;
              late String given;

              setUp(() async {
                await world.pages.note(
                  pageId,
                  version: 1,
                  path: '#rules',
                  element: 'Rules',
                  text: 'Fewer?',
                );
                entry = await endpoints.pages.write(
                  asOwner(sessionBuilder),
                  pageId,
                  'n1',
                  '[image 1], not [image 2]',
                  images: [pngImage('red.png'), pngImage('blue.png')],
                );
                given = (await world.nextWatchLines(coordinator, 4)).join('\n');
              });

              test('then the write\'s entry names red.png, then blue.png.', () {
                expect(entry.images, [
                  pngId('20261109T143000.000Z', 'red.png'),
                  pngId('20261109T143000.001Z', 'blue.png'),
                ]);
              });

              test(
                'then its agent is typed n1\'s line, then the write\'s, naming its [image 1] and [image 2] the message\'s images 1 and 2, then red.png\'s path and blue.png\'s, each on a line of its own.',
                () {
                  expect(
                    given,
                    'design page note n1 on #rules “Rules” · “Fewer?”\n'
                    "design page note n2 in n1 · “[image 1], not [image 2]” · [image 1] and [image 2] are this message's images 1 and 2\n"
                    '${keptAt(pngId('20261109T143000.000Z', 'red.png'))}\n'
                    '${keptAt(pngId('20261109T143000.001Z', 'blue.png'))}',
                  );
                },
              );
            },
          );
        },
      );

      group(
        'Given the page on "design" open by its coordinator, its notes at once, at 14:30, with your note "Fewer, as [image 1]" on #rules with red.png,',
        () {
          late DecisionWorld world;
          late Teammate coordinator;
          late int pageId;

          setUpAll(() async {
            world = await DecisionWorld.start(
              sessionBuilder,
              now: () => DateTime.utc(2026, 11, 9, 14, 30),
              typesNotes: true,
            );
            final repository = await gitRepository(name: 'app');
            coordinator = await world.coordinatorInRepository(repository);
            pageId = await openPage(world, repository, coordinator);
            await world.pages.setNotes(pageId, PageNotes.atOnce);
            await world.pages.note(
              pageId,
              version: 1,
              path: '#rules',
              element: 'Rules',
              text: 'Fewer, as [image 1]',
              images: [pngImage('red.png')],
            );
          });

          group(
            'when the server starts again, its agent is typed its notes, and the app views the page,',
            () {
              late String given;
              late List<PageViewEvent> events;

              setUpAll(() async {
                await world.restart();
                given = await world.nextWatch(coordinator);
                events = await world.pageViewing(pageId);
              });

              test(
                'then its agent is typed its line, naming its [image 1] the message\'s image 1, then red.png\'s path on a line of its own.',
                () {
                  expect(
                    given,
                    "design page note n1 on #rules “Rules” · “Fewer, as [image 1]” · [image 1] is this message's image 1\n"
                    '${world.directory}/images/${coordinator.chatId}/'
                    '${pngId('20261109T143000.000Z', 'red.png')}',
                  );
                },
              );

              test('then the snapshot\'s n1 names red.png.', () {
                expect(
                  [
                    for (final entry in events.first.thread!)
                      if (entry.kind == PageEntryKind.note)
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
        'Given the page on "design" open by its coordinator, its notes at once, at 14:30, with your note "Fewer, as [image 1]" on #rules with red.png, typed into its agent,',
        () {
          late DecisionWorld world;
          late Teammate coordinator;

          setUpAll(() async {
            world = await DecisionWorld.start(
              sessionBuilder,
              now: () => DateTime.utc(2026, 11, 9, 14, 30),
              typesNotes: true,
            );
            final repository = await gitRepository(name: 'app');
            coordinator = await world.coordinatorInRepository(repository);
            final pageId = await openPage(world, repository, coordinator);
            await world.pages.setNotes(pageId, PageNotes.atOnce);
            await world.pages.note(
              pageId,
              version: 1,
              path: '#rules',
              element: 'Rules',
              text: 'Fewer, as [image 1]',
              images: [pngImage('red.png')],
            );
            await world.nextWatch(coordinator);
          });

          group(
            'when its agent opens design/p1 "Where does Try it open?" on #rules from n1, the server starts again, and the app views p1,',
            () {
              late List<DecisionViewEvent> events;

              setUpAll(() async {
                await world.decisions.open(
                  coordinator.token,
                  topic: 'design',
                  kind: DecisionKind.one,
                  waits: true,
                  markdown:
                      '# Where does Try it open?\n'
                      '## A. An overlay\n'
                      '## B. The App tab',
                  pageOn: '#rules',
                  fromNote: 'n1',
                );
                await world.restart();
                events = await world.viewing(
                  (await world.rowsOf(coordinator)).single.id!,
                );
              });

              test(
                'then the snapshot\'s n1 holds the note\'s words, and names red.png.',
                () {
                  expect(
                    [
                      for (final entry in events.first.thread!)
                        [entry.id, entry.text, entry.images],
                    ],
                    [
                      [
                        'n1',
                        'Fewer, as [image 1]',
                        [pngId('20261109T143000.000Z', 'red.png')],
                      ],
                    ],
                  );
                },
              );
            },
          );
        },
      );

      group(
        'Given the page on "design" open by its coordinator, its notes set together, with "Fewer, as [image 1]" on #rules with red.png and "[image 1] and [image 2]" in n1 with blue.png and green.png waiting, at 14:30,',
        () {
          late DecisionWorld world;
          late Teammate coordinator;
          late int pageId;

          /// Where the chat's image [id] is kept.
          String keptAt(String id) =>
              '${world.directory}/images/${coordinator.chatId}/$id';

          /// Whether red.png, blue.png and green.png are kept, in that order.
          List<bool> kept() => [
            for (final id in [
              pngId('20261109T143000.000Z', 'red.png'),
              pngId('20261109T143000.000Z', 'blue.png'),
              pngId('20261109T143000.001Z', 'green.png'),
            ])
              File(keptAt(id)).existsSync(),
          ];

          setUp(() async {
            world = await DecisionWorld.start(
              sessionBuilder,
              now: () => DateTime.utc(2026, 11, 9, 14, 30),
              typesNotes: true,
            );
            final repository = await gitRepository(name: 'app');
            coordinator = await world.coordinatorInRepository(repository);
            pageId = await openPage(world, repository, coordinator);
            await world.pages.setNotes(pageId, PageNotes.together);
            await world.pages.note(
              pageId,
              version: 1,
              path: '#rules',
              element: 'Rules',
              text: 'Fewer, as [image 1]',
              images: [pngImage('red.png')],
            );
            await world.pages.write(
              pageId,
              'n1',
              '[image 1] and [image 2]',
              images: [pngImage('blue.png'), pngImage('green.png')],
            );
          });

          test(
            'when you send its notes, '
            'then its agent is typed n1\'s line, naming its [image 1] the message\'s image 1, then red.png\'s path, then n2\'s line, naming its [image 1] and [image 2] the message\'s images 2 and 3, then blue.png\'s path and green.png\'s, each on a line of its own.',
            () async {
              await world.pages.sendNotes(pageId);

              expect(
                await world.nextWatch(coordinator),
                "design page note n1 on #rules “Rules” · “Fewer, as [image 1]” · [image 1] is this message's image 1\n"
                '${keptAt(pngId('20261109T143000.000Z', 'red.png'))}\n'
                "design page note n2 in n1 · “[image 1] and [image 2]” · [image 1] and [image 2] are this message's images 2 and 3\n"
                '${keptAt(pngId('20261109T143000.000Z', 'blue.png'))}\n'
                '${keptAt(pngId('20261109T143000.001Z', 'green.png'))}',
              );
            },
          );

          test(
            'when you delete n1, '
            'then red.png, blue.png and green.png, kept until then, all go: n1\'s write goes with it.',
            () async {
              final keptBefore = kept();
              await world.pages.delete(pageId, 'n1');

              expect(
                [keptBefore, kept()],
                [
                  [true, true, true],
                  [false, false, false],
                ],
              );
            },
          );

          test(
            'when you delete n2, '
            'then blue.png and green.png, kept until then, go, and red.png stays.',
            () async {
              final keptBefore = kept();
              await world.pages.delete(pageId, 'n2');

              expect(
                [keptBefore, kept()],
                [
                  [true, true, true],
                  [true, false, false],
                ],
              );
            },
          );
        },
      );

      group(
        'Given the page on "design" open by its coordinator, its notes set together and typed in, with "Fewer, as [image 1]" on #rules with red.png and "Bigger, as [image 1]" on #cards with blue.png waiting, at 14:30,',
        () {
          late DecisionWorld world;
          late Teammate coordinator;
          late int pageId;

          /// Where the chat's image [id] is kept.
          String keptAt(String id) =>
              '${world.directory}/images/${coordinator.chatId}/$id';

          setUp(() async {
            world = await DecisionWorld.start(
              sessionBuilder,
              now: () => DateTime.utc(2026, 11, 9, 14, 30),
              typesNotes: true,
            );
            final repository = await gitRepository(name: 'app');
            coordinator = await world.coordinatorInRepository(repository);
            pageId = await openPage(world, repository, coordinator);
            await world.pages.setNotes(pageId, PageNotes.together);
            await world.pages.note(
              pageId,
              version: 1,
              path: '#rules',
              element: 'Rules',
              text: 'Fewer, as [image 1]',
              images: [pngImage('red.png')],
            );
            await world.pages.note(
              pageId,
              version: 1,
              path: '#cards',
              element: 'Cards',
              text: 'Bigger, as [image 1]',
              images: [pngImage('blue.png')],
            );
          });

          test(
            'when you send its notes, '
            'then its agent is typed one ruddr-watch block: n1\'s line, naming its [image 1] the message\'s image 1, then red.png\'s path, then n2\'s line, naming its [image 1] the message\'s image 2, then blue.png\'s path.',
            () async {
              final given = world.pages.watch().firstWhere(
                (event) => [
                  ...?event.pages,
                  ?event.page,
                ].any((page) => page.id == pageId && page.watchedUpTo == 2),
              );
              await world.pages.sendNotes(pageId);
              await given;

              expect(world.typedInto(coordinator.agent.id), [
                '<ruddr-watch>\n'
                    "design page note n1 on #rules “Rules” · “Fewer, as [image 1]” · [image 1] is this message's image 1\n"
                    '${keptAt(pngId('20261109T143000.000Z', 'red.png'))}\n'
                    "design page note n2 on #cards “Cards” · “Bigger, as [image 1]” · [image 1] is this message's image 2\n"
                    '${keptAt(pngId('20261109T143000.000Z', 'blue.png'))}\n'
                    '</ruddr-watch>',
              ]);
            },
          );
        },
      );

      group(
        'Given the page on "design" open by its coordinator, its notes set together and typed in, with two long notes waiting, at 14:30, "…The square [image 1] is of one color." on #rules with purple.png and "…Reply with two words: the colors of n1\'s square and of [image 1], in order." on #cards with red.png, as S97\'s probe typed them into Claude, whose record of them is its fixture,',
        () {
          late DecisionWorld world;
          late Teammate coordinator;
          late int pageId;
          late String recorded;

          setUp(() async {
            world = await DecisionWorld.start(
              sessionBuilder,
              now: () => DateTime.utc(2026, 11, 9, 14, 30),
              typesNotes: true,
            );
            final repository = await gitRepository(name: 'app');
            coordinator = await world.coordinatorInRepository(repository);
            pageId = await openPage(world, repository, coordinator);
            await world.pages.setNotes(pageId, PageNotes.together);
            await world.pages.note(
              pageId,
              version: 1,
              path: '#rules',
              element: 'Rules',
              text: '${filler}The square [image 1] is of one color.',
              images: [pngImage('purple.png')],
            );
            await world.pages.note(
              pageId,
              version: 1,
              path: '#cards',
              element: 'Cards',
              text:
                  '${filler}Reply with two words: the colors of n1\'s square and of [image 1], in order.',
              images: [pngImage('red.png')],
            );
            recorded = placeheld(
              fixtureLines('claude/typed_note_image_places.jsonl'),
            );
          });

          test(
            'when you send its notes, '
            'then Claude\'s record holds what its agent is typed, its paths\' lines taken out, behind a placeholder for each image and a paste\'s marks.',
            () async {
              final given = world.pages.watch().firstWhere(
                (event) => [
                  ...?event.pages,
                  ?event.page,
                ].any((page) => page.id == pageId && page.watchedUpTo == 2),
              );
              await world.pages.sendNotes(pageId);
              await given;
              final words = [
                for (final line
                    in world.typedInto(coordinator.agent.id).single.split('\n'))
                  if (!line.startsWith('${world.directory}/images/')) line,
              ].join('\n');

              expect(
                recorded,
                '[Image #1] [Image #2]\n\n'
                '<pasted_content id="9173">\n'
                '$words\n'
                '</pasted_content id="9173">\n',
              );
            },
          );
        },
      );
    },
    rollbackDatabase: RollbackDatabase.disabled,
  );
}
