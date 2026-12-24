import 'package:ruddr_server/src/generated/protocol.dart';
import 'package:test/test.dart';

import '../decisions/support/decision_world.dart';
import '../hc/support/waits.dart';
import '../integration/test_tools/serverpod_test_tools.dart';
import '../team/support/team_support.dart';

/// Each note's mark for a reply you haven't read (design page 9, the
/// threads at rest; S63): its agent's reply marks the note it is in, and
/// the app's read, once that note's card shows whole, clears it on every
/// device, as an entry of the page's thread. The page's own mark stays its
/// own.
void main() {
  withServerpod(
    'Each note\'s mark for a reply you haven\'t read',
    (
      sessionBuilder,
      _,
    ) {
      group('Given the page on "design" with your notes n1 and n2,', () {
        late DecisionWorld world;
        late Teammate coordinator;
        late int pageId;

        setUp(() async {
          world = await DecisionWorld.start(sessionBuilder);
          final repository = await gitRepository(name: 'app');
          coordinator = await world.coordinatorInRepository(repository);
          await writeIn(repository, 'design/index.html', '<p>Drawn</p>');
          await world.pages.open(
            coordinator.token,
            file: '$repository/design/index.html',
            topic: 'design',
          );
          pageId = (await world.pageRowsOf(coordinator)).single.id!;
          await world.pages.note(
            pageId,
            version: 1,
            path: '#rules',
            element: 'Rules',
            text: 'Too hard?',
          );
          await world.pages.note(
            pageId,
            version: 1,
            path: '#card',
            element: 'Card',
            text: 'Smaller?',
          );
        });

        test(
          'when its agent replies "Fair." in n1\'s thread, '
          'then the app\'s snapshot marks n1 alone.',
          () async {
            await world.pages.reply(coordinator.token, 'design/n1', 'Fair.');

            final snapshot = (await world.pageViewing(pageId)).first;
            expect(snapshot.unread, ['n1']);
          },
        );

        test(
          'when its agent replies "Fair." in n1\'s thread and the app shows the page, '
          'then the app\'s snapshot still marks n1.',
          () async {
            await world.pages.reply(coordinator.token, 'design/n1', 'Fair.');
            await world.pages.seen(pageId);

            final snapshot = (await world.pageViewing(pageId)).first;
            expect(snapshot.unread, ['n1']);
          },
        );

        group('and its agent\'s reply "Fair." in n1\'s thread,', () {
          setUp(() async {
            await world.pages.reply(coordinator.token, 'design/n1', 'Fair.');
          });

          group('when two devices show the page and one reads n1,', () {
            late List<PageViewEvent> first;
            late List<PageViewEvent> second;
            late PageViewEvent after;

            setUp(() async {
              first = await world.pageViewing(pageId);
              second = await world.pageViewing(pageId);
              await world.pages.read(pageId, 'n1');
              await until(() => first.length > 1 && second.length > 1);
              after = (await world.pageViewing(pageId)).first;
            });

            test(
              'then each device\'s stream gets the read of n1, up to the reply n3.',
              () {
                expect(
                  [
                    for (final events in [first, second])
                      [
                        for (final event in events.skip(1))
                          (
                            event.kind,
                            event.entry?.kind,
                            event.entry?.note,
                            event.entry?.upTo,
                          ),
                      ],
                  ],
                  [
                    [(PageViewEventKind.entry, PageEntryKind.read, 'n1', 3)],
                    [(PageViewEventKind.entry, PageEntryKind.read, 'n1', 3)],
                  ],
                );
              },
            );

            test('then the app\'s snapshot marks no note.', () {
              expect(after.unread, isEmpty);
            });
          });

          test(
            'when the app reads n1 and its agent replies "Also." in n1\'s thread, '
            'then the app\'s snapshot marks n1 again.',
            () async {
              await world.pages.read(pageId, 'n1');
              await world.pages.reply(coordinator.token, 'design/n1', 'Also.');

              final snapshot = (await world.pageViewing(pageId)).first;
              expect(snapshot.unread, ['n1']);
            },
          );

          test(
            'when the app reads n1 and its agent replies "Sure." in n2\'s thread, '
            'then the app\'s snapshot marks n2 alone.',
            () async {
              await world.pages.read(pageId, 'n1');
              await world.pages.reply(coordinator.token, 'design/n2', 'Sure.');

              final snapshot = (await world.pageViewing(pageId)).first;
              expect(snapshot.unread, ['n2']);
            },
          );

          test(
            'when you write "Softer, then." in n1\'s thread without reading it, '
            'then the app\'s snapshot marks no note.',
            () async {
              await world.pages.write(pageId, 'n1', 'Softer, then.');

              final snapshot = (await world.pageViewing(pageId)).first;
              expect(snapshot.unread, isEmpty);
            },
          );

          test(
            'when you write "Softer, then." in n1\'s thread and its agent replies "Done." there, '
            'then the app\'s snapshot marks n1 again.',
            () async {
              await world.pages.write(pageId, 'n1', 'Softer, then.');
              await world.pages.reply(coordinator.token, 'design/n1', 'Done.');

              final snapshot = (await world.pageViewing(pageId)).first;
              expect(snapshot.unread, ['n1']);
            },
          );

          test(
            'when the app reads n1 twice, '
            'then its thread takes one read.',
            () async {
              await world.pages.read(pageId, 'n1');
              await world.pages.read(pageId, 'n1');

              expect(
                [
                  for (final line in world.pageThreadOf(coordinator, 'design'))
                    if (line['kind'] == 'read') (line['note'], line['upTo']),
                ],
                [('n1', 3)],
              );
            },
          );

          test(
            'when the server starts again, '
            'then the app\'s snapshot still marks n1.',
            () async {
              await world.restart();

              final snapshot = (await world.pageViewing(pageId)).first;
              expect(snapshot.unread, ['n1']);
            },
          );

          test(
            'when you resolve n1 without reading its reply, '
            'then the app\'s snapshot marks no note.',
            () async {
              await world.pages.resolveYours(pageId, 'n1');

              final snapshot = (await world.pageViewing(pageId)).first;
              expect(snapshot.unread, isEmpty);
            },
          );

          test(
            'when you resolve n1 without reading its reply and the server starts again, '
            'then the app\'s snapshot marks no note.',
            () async {
              await world.pages.resolveYours(pageId, 'n1');
              await world.restart();

              final snapshot = (await world.pageViewing(pageId)).first;
              expect(snapshot.unread, isEmpty);
            },
          );

          test(
            'when you resolve n1 without reading its reply and its agent replies "Also." in n1\'s thread, '
            'then the app\'s snapshot marks n1 again.',
            () async {
              await world.pages.resolveYours(pageId, 'n1');
              await world.pages.reply(coordinator.token, 'design/n1', 'Also.');

              final snapshot = (await world.pageViewing(pageId)).first;
              expect(snapshot.unread, ['n1']);
            },
          );

          test(
            'when the app reads n9, '
            'then it is refused, as no note of the page\'s.',
            () async {
              final refusal = await world.pages
                  .read(pageId, 'n9')
                  .then<Object?>((_) => null, onError: (Object error) => error);

              expect(
                (refusal as AgentException?)?.message,
                'design has no note n9',
              );
            },
          );
        });
      });

      group(
        'Given a page kept before notes had their own marks, '
        'with its agent\'s reply "Fair." in your note n1\'s thread,',
        () {
          late DecisionWorld world;
          late Teammate coordinator;
          late int pageId;

          setUp(() async {
            world = await DecisionWorld.start(sessionBuilder);
            final repository = await gitRepository(name: 'app');
            coordinator = await world.coordinatorInRepository(repository);
            await writeIn(repository, 'design/index.html', '<p>Drawn</p>');
            await world.pages.open(
              coordinator.token,
              file: '$repository/design/index.html',
              topic: 'design',
            );
            final row = (await world.pageRowsOf(coordinator)).single;
            pageId = row.id!;
            await world.pages.note(
              pageId,
              version: 1,
              path: '#rules',
              element: 'Rules',
              text: 'Too hard?',
            );
            await world.pages.reply(coordinator.token, 'design/n1', 'Fair.');
            // Its row as a server before S63 kept it.
            await Page.db.updateRow(
              sessionBuilder.build(),
              row.copyWith(notesReadUpTo: null),
              columns: (t) => [t.notesReadUpTo],
            );
          });

          test(
            'when the server starts again, '
            'then the app\'s snapshot marks no note.',
            () async {
              await world.restart();

              final snapshot = (await world.pageViewing(pageId)).first;
              expect(snapshot.unread, isEmpty);
            },
          );

          test(
            'when the server starts again and its agent replies "Also." in n1\'s thread, '
            'then the app\'s snapshot marks n1.',
            () async {
              await world.restart();
              await world.pages.reply(coordinator.token, 'design/n1', 'Also.');

              final snapshot = (await world.pageViewing(pageId)).first;
              expect(snapshot.unread, ['n1']);
            },
          );
        },
      );
    },
    rollbackDatabase: RollbackDatabase.disabled,
  );
}
