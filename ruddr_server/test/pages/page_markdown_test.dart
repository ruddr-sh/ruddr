import 'dart:convert';
import 'dart:typed_data';

import 'package:ruddr_server/src/generated/protocol.dart';
import 'package:test/test.dart';

import '../decisions/support/decision_world.dart';
import '../hc/support/waits.dart' show untilDone;
import '../integration/test_tools/serverpod_test_tools.dart';
import '../team/support/team_support.dart';

/// The text [data], a file a version keeps, holds.
String textOf(ByteData data) => utf8.decode(
  data.buffer.asUint8List(data.offsetInBytes, data.lengthInBytes),
);

/// docs/features/threads.md: its heading, a paragraph, a list whose first
/// item starts in bold, a code block of two lines, and pics/flow.png.
const threadsMarkdown = '''# A chat's threads

Settled on 2026-11-12.

- **A thread starts** from a message.
- The chat shows its line alone.

```sh
ruddr thread open --topic T
ruddr thread reply 3
```

![The flow](pics/flow.png)
''';

/// A Markdown file is a page (S93; pages.md, A Markdown file is a page):
/// `ruddr page open` and `ruddr page publish` take it as they take an HTML
/// file, and the server draws it as the chat draws a message's Markdown,
/// its first heading its title; its notes and versions are any page's.
void main() {
  withServerpod('A Markdown page', (sessionBuilder, _) {
    group(
      'Given the git repository "app" with docs/features/threads.md, headed "A chat\'s threads", a list whose first item starts in bold, a code block of two lines, and the image pics/flow.png beside it,',
      () {
        late DecisionWorld world;
        late String repository;
        late Teammate coordinator;

        setUpAll(() async {
          world = await DecisionWorld.start(
            sessionBuilder,
          );
          repository = await gitRepository(name: 'app');
          coordinator = await world.coordinatorInRepository(repository);
          await writeIn(
            repository,
            'docs/features/threads.md',
            threadsMarkdown,
          );
          await writeIn(repository, 'docs/features/pics/flow.png', 'drawn');
        });

        group('when its coordinator opens it on "threads",', () {
          late String line;
          late Page row;
          late Page listed;
          late PageVersion version;
          late String drawn;

          setUpAll(() async {
            line = await world.pages.open(
              coordinator.token,
              file: '$repository/docs/features/threads.md',
              topic: 'threads',
            );
            row = (await world.pageRowsOf(coordinator)).single;
            listed = (await untilDone(
              world.pages.watch().first,
              'the pages read',
            )).pages!.single;
            version = (await world.pageViewing(row.id!)).first.version!;
            drawn = textOf(await world.pages.file(row.id!, 1, version.file));
          });

          test('then it prints its v1.', () {
            expect(line, 'threads · page · v1');
          });

          test(
            'then its row is the Markdown file, and the app\'s row is titled by its first heading.',
            () {
              expect(
                (row.file, listed.title),
                ('docs/features/threads.md', 'A chat\'s threads'),
              );
            },
          );

          test(
            'then v1 opens the page drawn of it, and keeps that page, the file and its image.',
            () {
              expect(version.file, 'docs/features/threads.md.html');
              expect(version.files, [
                'docs/features/threads.md.html',
                'docs/features/threads.md',
                'docs/features/pics/flow.png',
              ]);
            },
          );

          test(
            'then the drawn page holds the list\'s first item with its bold words, and each of the code block\'s lines on its own.',
            () {
              expect(
                drawn,
                allOf(
                  contains(
                    '<li data-lines="5-5"><strong>A thread starts</strong> from a message.</li>',
                  ),
                  contains(
                    '<span class="ln">ruddr thread open --topic T</span>'
                    '<span class="ln">ruddr thread reply 3</span>',
                  ),
                ),
              );
            },
          );
        });
      },
    );

    group(
      'Given the Markdown page docs/features/threads.md opened on "threads", its list of two items, its image there,',
      () {
        late DecisionWorld world;
        late String repository;
        late Teammate coordinator;
        late int pageId;

        setUpAll(() async {
          world = await DecisionWorld.start(
            sessionBuilder,
          );
          repository = await gitRepository(name: 'app');
          coordinator = await world.coordinatorInRepository(repository);
          await writeIn(
            repository,
            'docs/features/threads.md',
            threadsMarkdown,
          );
          await writeIn(repository, 'docs/features/pics/flow.png', 'drawn');
          await world.pages.open(
            coordinator.token,
            file: '$repository/docs/features/threads.md',
            topic: 'threads',
          );
          pageId = (await world.pageRowsOf(coordinator)).single.id!;
        });

        group(
          'when its coordinator adds "A thread resolves." to its list and publishes it,',
          () {
            late String line;
            late String drawn;

            setUpAll(() async {
              await writeIn(
                repository,
                'docs/features/threads.md',
                threadsMarkdown.replaceFirst(
                  '- The chat shows its line alone.\n',
                  '- The chat shows its line alone.\n- A thread resolves.\n',
                ),
              );
              line = await world.pages.publish(
                coordinator.token,
                topic: 'threads',
              );
              drawn = textOf(
                await world.pages.file(
                  pageId,
                  2,
                  'docs/features/threads.md.html',
                ),
              );
            });

            test('then it prints its v2.', () {
              expect(line, 'threads · v2');
            });

            test('then v2\'s page is drawn from the file as it is now.', () {
              expect(
                drawn,
                contains('<li data-lines="7-7">A thread resolves.</li>'),
              );
            });
          },
        );
      },
    );

    group(
      'Given the Markdown page docs/features/threads.md opened on "threads", its image there, your notes on it going at once,',
      () {
        late DecisionWorld world;
        late Teammate coordinator;
        late int pageId;

        setUpAll(() async {
          world = await DecisionWorld.start(
            sessionBuilder,
            typesNotes: true,
          );
          final repository = await gitRepository(name: 'app');
          coordinator = await world.coordinatorInRepository(repository);
          await writeIn(
            repository,
            'docs/features/threads.md',
            threadsMarkdown,
          );
          await writeIn(repository, 'docs/features/pics/flow.png', 'drawn');
          await world.pages.open(
            coordinator.token,
            file: '$repository/docs/features/threads.md',
            topic: 'threads',
          );
          pageId = (await world.pageRowsOf(coordinator)).single.id!;
          await world.pages.setNotes(pageId, PageNotes.atOnce);
        });

        test(
          'when you note its list\'s first item on v1, '
          'then its agent is typed your note on that item, with its words.',
          () async {
            await world.pages.note(
              pageId,
              version: 1,
              path: 'main > ul:nth-child(3) > li:nth-child(1)',
              element: 'A thread starts from a message.',
              text: 'Why from a message?',
            );

            final watched = await world.nextWatch(coordinator);

            expect(
              watched,
              'threads page note n1 on main > ul:nth-child(3) > li:nth-child(1) '
              '“A thread starts from a message.” · “Why from a message?”',
            );
          },
        );
      },
    );
  }, rollbackDatabase: RollbackDatabase.disabled);
}
