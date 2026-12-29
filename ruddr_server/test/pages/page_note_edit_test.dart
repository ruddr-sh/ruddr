import 'dart:io';

import 'package:ruddr_server/src/generated/protocol.dart';
import 'package:test/test.dart';

import '../decisions/support/decision_world.dart';
import '../hc/support/waits.dart';
import '../integration/test_tools/serverpod_test_tools.dart';
import '../team/support/team_support.dart';

/// A note that waits can be edited (S136; decisions.md, A page's notes go
/// together or at once): a page's note or write, and a note on one of its
/// questions, while it waits to be sent, takes new words and images in
/// place of its own, an entry of its thread every device takes. Its agent
/// and its chat get it as edited, never its earlier words. Once it's sent,
/// an edit is refused.
void main() {
  withServerpod(
    'A waiting note\'s edit',
    (sessionBuilder, _) {
      /// Opens [topic]/index.html, in [caller]'s [repository], as its page on
      /// [topic], and returns its row's id.
      Future<int> openPage(
        DecisionWorld world,
        String repository,
        Teammate caller, {
        required String topic,
      }) async {
        await writeIn(
          repository,
          '$topic/index.html',
          '<section id="d" data-states="card"><p>Drawn</p></section>',
        );
        await world.pages.open(
          caller.token,
          file: '$repository/$topic/index.html',
          topic: topic,
        );
        return (await world.pageRowsOf(caller)).single.id!;
      }

      group(
        'Given the page on "design" open by its coordinator, its notes set together, with "Fewer?" on its #rules, the write "And the App tab?" in n1, and "Overlay?" on its question design/p1 waiting,',
        () {
          late DecisionWorld world;
          late Teammate coordinator;
          late int pageId;
          late int questionId;

          setUp(() async {
            world = await DecisionWorld.start(
              sessionBuilder,
              typesNotes: true,
            );
            final repository = await gitRepository(name: 'app');
            coordinator = await world.coordinatorInRepository(repository);
            pageId = await openPage(
              world,
              repository,
              coordinator,
              topic: 'design',
            );
            await world.pages.setNotes(pageId, PageNotes.together);
            await world.decisions.open(
              coordinator.token,
              topic: 'design',
              kind: DecisionKind.one,
              waits: true,
              markdown:
                  '# Where does Try it open?\n## A. An overlay\n## B. The App tab',
              pageAt: '#d-card',
            );
            questionId = (await world.rowsOf(coordinator)).single.id!;
            await world.pages.note(
              pageId,
              version: 1,
              path: '#rules',
              element: 'Rules',
              text: 'Fewer?',
            );
            await world.pages.write(pageId, 'n1', 'And the App tab?');
            await world.decisions.note(
              questionId,
              version: 1,
              pin: 'q',
              text: 'Overlay?',
            );
          });

          group(
            'when you edit n1 to "Far fewer?", n2 to "And the Code tab?" and p1\'s n1 to "An overlay, then?", send its notes,',
            () {
              late List<String> watched;
              late Map<String, String?> said;

              setUp(() async {
                await world.pages.edit(pageId, 'n1', 'Far fewer?');
                await world.pages.edit(pageId, 'n2', 'And the Code tab?');
                await world.decisions.edit(
                  questionId,
                  'n1',
                  text: 'An overlay, then?',
                );
                await world.pages.sendNotes(pageId);
                watched = (await world.nextWatch(coordinator)).split('\n');
                said = {
                  for (final item in (await world.streams.page(
                    coordinator.chatId,
                  )).items)
                    if (item.pageEntry?.kind == PageEntryKind.note ||
                        item.pageEntry?.kind == PageEntryKind.write ||
                        item.entry?.kind == DecisionEntryKind.note)
                      item.id: item.pageEntry?.text ?? item.entry?.text,
                };
              });

              test(
                'then its agent is typed, in one message, the three with their new words, in the order you wrote them.',
                () {
                  expect(watched, [
                    'design page note n1 on #rules “Rules” · “Far fewer?”',
                    'design page note n2 in n1 · “And the Code tab?”',
                    'design/p1 note n1 on the question · “An overlay, then?”',
                  ]);
                },
              );

              test(
                'then the chat\'s lines of the three say their new words.',
                () {
                  expect(said, {
                    'page:$pageId:n1': 'Far fewer?',
                    'page:$pageId:n2': 'And the Code tab?',
                    'decision:$questionId:n1': 'An overlay, then?',
                  });
                },
              );
            },
          );

          // The space after a picture at an edit's end stays, as the box
          // sent it, so the edit reads the same once the server answers
          // (A343's answer on its round 2).
          test(
            'when you edit p1\'s n1 to "An overlay, as here: [image 1] " with red.png, '
            'then the edit keeps your words as sent, the space after the picture too.',
            () async {
              final edit = await world.decisions.edit(
                questionId,
                'n1',
                text: 'An overlay, as here: [image 1] ',
                images: [pngImage('red.png')],
              );

              expect(edit.text, 'An overlay, as here: [image 1] ');
            },
          );

          group(
            'when the app watches the page and p1, and you edit n1 to "Far fewer?" and p1\'s n1 to "An overlay, then?",',
            () {
              late List<PageViewEvent> paged;
              late List<DecisionViewEvent> decided;
              late PageViewEvent pageAgain;

              setUp(() async {
                paged = await world.pageViewing(pageId);
                decided = await world.viewing(questionId);
                await world.pages.edit(pageId, 'n1', 'Far fewer?');
                await world.decisions.edit(
                  questionId,
                  'n1',
                  text: 'An overlay, then?',
                );
                await until(
                  () =>
                      paged.any(
                        (event) => event.entry?.kind == PageEntryKind.edit,
                      ) &&
                      decided.any(
                        (event) => event.entry?.kind == DecisionEntryKind.edit,
                      ),
                );
                pageAgain = (await world.pageViewing(pageId)).first;
              });

              test(
                'then the page\'s stream takes the edit of n1, in its own thread, with its new words.',
                () {
                  expect(
                    [
                      for (final event in paged)
                        if (event.entry case final entry?)
                          (entry.kind, entry.note, entry.edits, entry.text),
                    ],
                    [(PageEntryKind.edit, 'n1', 'n1', 'Far fewer?')],
                  );
                },
              );

              test(
                'then p1\'s stream takes the edit of its n1, with its new words.',
                () {
                  expect(
                    [
                      for (final event in decided)
                        if (event.entry case final entry?)
                          (entry.kind, entry.edits, entry.text),
                    ],
                    [(DecisionEntryKind.edit, 'n1', 'An overlay, then?')],
                  );
                },
              );

              test(
                'then the page\'s next snapshot holds n1 with its new words.',
                () {
                  expect(
                    pageAgain.thread!
                        .singleWhere(
                          (entry) =>
                              entry.kind == PageEntryKind.note &&
                              entry.id == 'n1',
                        )
                        .text,
                    'Far fewer?',
                  );
                },
              );
            },
          );

          test(
            'when you send its notes and edit n1 after, '
            'then the edit is refused: n1 went to its agent.',
            () async {
              await world.pages.sendNotes(pageId);

              await expectLater(
                world.pages.edit(pageId, 'n1', 'Far fewer?'),
                throwsA(
                  isA<AgentException>()
                      .having(
                        (error) => error.kind,
                        'kind',
                        AgentErrorKind.invalid,
                      )
                      .having(
                        (error) => error.says,
                        'says',
                        "It was already sent, so it can't be edited. Reply instead.",
                      ),
                ),
              );
            },
          );

          test(
            'when you send its notes and edit p1\'s n1 after, '
            'then the edit is refused: p1\'s n1 went to its agent.',
            () async {
              await world.pages.sendNotes(pageId);

              await expectLater(
                world.decisions.edit(
                  questionId,
                  'n1',
                  text: 'An overlay, then?',
                ),
                throwsA(
                  isA<AgentException>()
                      .having(
                        (error) => error.kind,
                        'kind',
                        AgentErrorKind.invalid,
                      )
                      .having(
                        (error) => error.says,
                        'says',
                        "It was already sent, so it can't be edited. Reply instead.",
                      ),
                ),
              );
            },
          );

          test(
            'when you edit n9, '
            'then the edit is refused: the page has no such note.',
            () async {
              await expectLater(
                world.pages.edit(pageId, 'n9', 'Far fewer?'),
                throwsA(
                  isA<AgentException>().having(
                    (error) => error.kind,
                    'kind',
                    AgentErrorKind.notFound,
                  ),
                ),
              );
            },
          );
        },
      );

      group(
        'Given the page on "design" open by its coordinator, its notes set together, with "Fewer, as [image 1]" on its #rules with red.png waiting,',
        () {
          late DecisionWorld world;
          late Teammate coordinator;
          late int pageId;
          late String red;

          /// Where the chat's image [id] is kept.
          String keptAt(String id) =>
              '${world.directory}/images/${coordinator.chatId}/$id';

          setUpAll(() async {
            world = await DecisionWorld.start(
              sessionBuilder,
              typesNotes: true,
            );
            final repository = await gitRepository(name: 'app');
            coordinator = await world.coordinatorInRepository(repository);
            pageId = await openPage(
              world,
              repository,
              coordinator,
              topic: 'design',
            );
            await world.pages.setNotes(pageId, PageNotes.together);
            final note = await world.pages.note(
              pageId,
              version: 1,
              path: '#rules',
              element: 'Rules',
              text: 'Fewer, as [image 1]',
              images: [pngImage('red.png')],
            );
            red = note.images!.single;
          });

          group(
            'when you edit n1 to "Bluer, as [image 1]" with blue.png, send its notes,',
            () {
              late String blue;
              late String watched;

              setUpAll(() async {
                final edited = await world.pages.edit(
                  pageId,
                  'n1',
                  'Bluer, as [image 1]',
                  images: [pngImage('blue.png')],
                );
                blue = edited.images!.single;
                await world.pages.sendNotes(pageId);
                watched = await world.nextWatch(coordinator);
              });

              test(
                'then its agent is typed its new words, then blue.png\'s path on a line of its own.',
                () {
                  expect(
                    watched,
                    "design page note n1 on #rules “Rules” · “Bluer, as [image 1]” · [image 1] is this message's image 1\n"
                    '${keptAt(blue)}',
                  );
                },
              );

              test('then red.png is no longer kept.', () {
                expect(File(keptAt(red)).existsSync(), isFalse);
              });
            },
          );
        },
      );
    },
    rollbackDatabase: RollbackDatabase.disabled,
  );
}
