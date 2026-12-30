import 'dart:convert';
import 'dart:io';

import 'package:ruddr_server/src/generated/protocol.dart';
import 'package:test/test.dart';

import '../decisions/support/decision_world.dart';
import '../hc/support/waits.dart';
import '../integration/test_tools/serverpod_test_tools.dart';
import '../team/support/team_support.dart';

/// design/decisions/index.html: it loads ../shell/app.css, app.js,
/// missing.css, which isn't there, and a.png and b.png from a srcset, by
/// relative addresses; it links to other.html, loads a font over https,
/// draws an image from data:, and names ghost.png and x.json only in its
/// script, commented.png only in a comment, and shown.png only as a
/// textarea's text.
const decisionsPage = '''<!doctype html>
<html><head><title>Decisions &amp; pages</title>
<link rel="stylesheet" href="../shell/app.css">
<link rel="stylesheet" href="missing.css">
<link rel="stylesheet" href="https://fonts.googleapis.com/css2?family=Geist">
<script src="app.js"></script>
<script>fetch('x.json'); const row = '<img src="ghost.png">';</script>
</head><body>
<a href="other.html">Other</a>
<img src="data:image/png;base64,AAAA">
<img srcset="a.png 1x, b.png 2x">
<!-- <img src="commented.png"> -->
<textarea><img src="shown.png"></textarea>
</body></html>
''';

/// design/shell/app.css: it imports fonts.css and draws img/bg.png by
/// relative addresses, and imports a font over https.
const shellStyles = '''@import "fonts.css";
@import url("https://fonts.googleapis.com/css2?family=Literata");
body { background: url(img/bg.png); }
''';

/// `ruddr page open` (decisions.md, A page in the app; S52): the agent's
/// own file in its repository goes on its chat as its topic's page, with
/// its v1 kept in the data directory: the file and every file it loads by
/// a relative address, at their paths from the repository's root.
void main() {
  withServerpod('A page opened', (sessionBuilder, _) {
    group(
      'Given the git repository "app" with design/decisions/index.html, which loads ../shell/app.css, app.js, a.png, b.png and missing.css, and design/shell/app.css, which loads fonts.css and img/bg.png, all there but missing.css and b.png,',
      () {
        late DecisionWorld world;
        late String repository;
        late Teammate coordinator;

        setUpAll(() async {
          world = await DecisionWorld.start(sessionBuilder);
          repository = await gitRepository(name: 'app');
          coordinator = await world.coordinatorInRepository(repository);
          await writeIn(
            repository,
            'design/decisions/index.html',
            decisionsPage,
          );
          await writeIn(repository, 'design/decisions/app.js', 'drawn();');
          await writeIn(repository, 'design/decisions/a.png', 'a');
          await writeIn(repository, 'design/shell/app.css', shellStyles);
          await writeIn(repository, 'design/shell/fonts.css', 'p {}');
          await writeIn(repository, 'design/shell/img/bg.png', 'bg');
        });

        group('when its coordinator opens the page on "design",', () {
          late String line;
          late Page row;
          late PageVersion version;
          late Page listed;
          late List<String> chat;

          setUpAll(() async {
            line = await world.pages.open(
              coordinator.token,
              file: '$repository/design/decisions/index.html',
              topic: 'design',
            );
            row = (await world.pageRowsOf(coordinator)).single;
            version = (await world.pageViewing(row.id!)).first.version!;
            listed = (await untilDone(
              world.pages.watch().first,
              'the pages read',
            )).pages!.single;
            chat = [
              for (final item in (await world.chats.streams.page(
                coordinator.chatId,
              )).items)
                item.id,
            ];
          });

          test(
            'then it prints its v1, the files the page names that aren\'t there, and that it links no kit (S208).',
            () {
              expect(
                line,
                'design · page · v1 · 2 missing: design/decisions/missing.css, '
                'design/decisions/b.png · links no kit: '
                '`ruddr page new` starts one with it',
              );
            },
          );

          test(
            'then v1 keeps the page and each file it loads by a relative address, by their paths from the repository\'s root.',
            () {
              expect(version.files, [
                'design/decisions/index.html',
                'design/shell/app.css',
                'design/decisions/app.js',
                'design/decisions/a.png',
                'design/shell/img/bg.png',
                'design/shell/fonts.css',
              ]);
            },
          );

          test('then v1 lists the files it names that weren\'t there.', () {
            expect(version.missing, [
              'design/decisions/missing.css',
              'design/decisions/b.png',
            ]);
          });

          test(
            'then its row holds the file\'s path from the repository\'s root, on the coordinator\'s chat, at v1.',
            () {
              expect(
                (row.file, row.chatId, row.latestVersion),
                ('design/decisions/index.html', coordinator.chatId, 1),
              );
            },
          );

          test('then the app\'s row carries the page\'s title.', () {
            expect(listed.title, 'Decisions & pages');
          });

          test('then the coordinator\'s chat holds the page\'s card.', () {
            expect(chat, contains('page:${row.id}'));
          });
        });
      },
    );

    group('Given the page on "design" open as v1, its file "first",', () {
      late DecisionWorld world;
      late String repository;
      late Page row;

      setUp(() async {
        world = await DecisionWorld.start(sessionBuilder);
        repository = await gitRepository(name: 'app');
        final coordinator = await world.coordinatorInRepository(repository);
        await writeIn(repository, 'design/index.html', 'first');
        await world.pages.open(
          coordinator.token,
          file: '$repository/design/index.html',
          topic: 'design',
        );
        row = (await world.pageRowsOf(coordinator)).single;
      });

      group('when its file changes to "second" and the app reads v1,', () {
        late String read;

        setUp(() async {
          await writeIn(repository, 'design/index.html', 'second');
          final bytes = await world.pages.file(
            row.id!,
            1,
            'design/index.html',
          );
          read = utf8.decode(bytes.buffer.asUint8List());
        });

        test('then v1 is the file as it was opened.', () {
          expect(read, 'first');
        });
      });

      test(
        'when the app reads a file v1 doesn\'t keep, '
        'then it is refused as not found.',
        () async {
          final refusal = await world.pages
              .file(row.id!, 1, '../../thread.jsonl')
              .then<Object?>((_) => null, onError: (Object error) => error);

          expect(
            (refusal as AgentException?)?.kind,
            AgentErrorKind.notFound,
          );
        },
      );
    });

    group(
      'Given a coordinator in the git repository "app", a stylesheet in it and an HTML file outside it,',
      () {
        late DecisionWorld world;
        late String repository;
        late Teammate coordinator;
        late Directory outside;

        setUpAll(() async {
          world = await DecisionWorld.start(sessionBuilder);
          repository = await gitRepository(name: 'app');
          coordinator = await world.coordinatorInRepository(repository);
          await writeIn(repository, 'design/styles.css', 'p {}');
          outside = await Directory.systemTemp.createTemp('outside.');
          addTearDown(() => outside.delete(recursive: true));
          await writeIn(outside.path, 'page.html', '<p>Away</p>');
        });

        test(
          'when it opens a file outside its repository, '
          'then it is refused, as outside it.',
          () async {
            final refusal = await world.pages
                .open(
                  coordinator.token,
                  file: '${outside.path}/page.html',
                  topic: 'design',
                )
                .then<Object?>((_) => null, onError: (Object error) => error);

            expect(
              (refusal as AgentException?)?.message,
              '${outside.path}/page.html is outside your repository: a page is '
              'a file in it',
            );
          },
        );

        test(
          'when it opens a stylesheet, '
          'then it is refused, as no HTML or Markdown file.',
          () async {
            final refusal = await world.pages
                .open(
                  coordinator.token,
                  file: '$repository/design/styles.css',
                  topic: 'design',
                )
                .then<Object?>((_) => null, onError: (Object error) => error);

            expect(
              (refusal as AgentException?)?.message,
              'design/styles.css is no HTML or Markdown file: a page is one',
            );
          },
        );
      },
    );

    group(
      'Given the page on "design" open from design/decisions/index.html,',
      () {
        late DecisionWorld world;
        late String repository;
        late Teammate coordinator;

        setUpAll(() async {
          world = await DecisionWorld.start(sessionBuilder);
          repository = await gitRepository(name: 'app');
          coordinator = await world.coordinatorInRepository(repository);
          await writeIn(repository, 'design/decisions/index.html', 'drawn');
          await writeIn(repository, 'design/shell/index.html', 'drawn');
          await world.pages.open(
            coordinator.token,
            file: '$repository/design/decisions/index.html',
            topic: 'design',
          );
        });

        test(
          'when its coordinator opens design/shell/index.html on "design", '
          'then it is refused, naming the page\'s file.',
          () async {
            final refusal = await world.pages
                .open(
                  coordinator.token,
                  file: '$repository/design/shell/index.html',
                  topic: 'design',
                )
                .then<Object?>((_) => null, onError: (Object error) => error);

            expect(
              (refusal as AgentException?)?.message,
              'design\'s page is design/decisions/index.html: one topic has '
              'one page',
            );
          },
        );
      },
    );

    group(
      'Given a coordinator in the git repository "app", its design a link to a folder outside it, which holds x/index.html, loading ../shell/app.css, and shell/app.css,',
      () {
        late DecisionWorld world;
        late String repository;
        late Teammate coordinator;
        late String outside;

        setUpAll(() async {
          world = await DecisionWorld.start(sessionBuilder);
          repository = await gitRepository(name: 'app');
          coordinator = await world.coordinatorInRepository(repository);
          outside = await folderOutside();
          await writeIn(
            outside,
            'x/index.html',
            '<link rel="stylesheet" href="../shell/app.css"><p>First</p>\n',
          );
          await writeIn(outside, 'shell/app.css', 'p {}');
          await Link('$repository/design').create(outside);
        });

        group(
          'when its coordinator opens design/x/index.html on "design", x/index.html then changes, and it publishes the page (S571),',
          () {
            late String opened;
            late Page row;
            late PageVersion second;
            late String read;
            late String stylesheet;

            setUpAll(() async {
              opened = await world.pages.open(
                coordinator.token,
                file: '$repository/design/x/index.html',
                topic: 'design',
              );
              await writeIn(
                outside,
                'x/index.html',
                '<link rel="stylesheet" href="../shell/app.css"><p>Second</p>\n',
              );
              await world.pages.publish(coordinator.token, topic: 'design');
              row = (await world.pageRowsOf(coordinator)).single;
              second = (await world.pageViewing(
                row.id!,
                version: 2,
              )).first.version!;
              read = utf8.decode(
                (await world.pages.file(
                  row.id!,
                  2,
                  'design/x/index.html',
                )).buffer.asUint8List(),
              );
              stylesheet = utf8.decode(
                (await world.pages.file(
                  row.id!,
                  2,
                  'design/shell/app.css',
                )).buffer.asUint8List(),
              );
            });

            test(
              'then it opened as v1, its row holding design/x/index.html, its path as written from the repository\'s root.',
              () {
                expect(
                  (opened, row.file),
                  (
                    'design · page · v1 · links no kit: `ruddr page new` '
                        'starts one with it',
                    'design/x/index.html',
                  ),
                );
              },
            );

            test(
              'then v2 keeps the page as it is now and the stylesheet it loads, by their paths through design.',
              () {
                expect(second.files, [
                  'design/x/index.html',
                  'design/shell/app.css',
                ]);
                expect(
                  read,
                  '<link rel="stylesheet" href="../shell/app.css"><p>Second</p>\n',
                );
              },
            );

            test(
              'then v2 serves that stylesheet, by its path through design, as the folder outside holds it.',
              () {
                expect(stylesheet, 'p {}');
              },
            );
          },
        );
      },
    );

    group(
      'Given a coordinator in the git repository "app", its docs a link to a folder outside it, which holds notes.md, "# Notes", a blank line and "First.", and the page on "notes" opened from docs/notes.md,',
      () {
        late DecisionWorld world;
        late String outside;
        late Page row;

        setUpAll(() async {
          world = await DecisionWorld.start(sessionBuilder);
          final repository = await gitRepository(name: 'app');
          final coordinator = await world.coordinatorInRepository(repository);
          outside = await folderOutside();
          await writeIn(outside, 'notes.md', '# Notes\n\nFirst.\n');
          await Link('$repository/docs').create(outside);
          await world.pages.open(
            coordinator.token,
            file: '$repository/docs/notes.md',
            topic: 'notes',
          );
          row = (await world.pageRowsOf(coordinator)).single;
        });

        group('when the app saves v1\'s line 3 as "Second." (S571),', () {
          late MarkdownSaved saved;
          late String file;
          late String kept;

          setUpAll(() async {
            saved = await world.pages.save(
              row.id!,
              version: 1,
              changes: [
                MarkdownChange(from: 3, to: 3, lines: ['Second.']),
              ],
            );
            file = await File('$outside/notes.md').readAsString();
            kept = utf8.decode(
              (await world.pages.file(
                row.id!,
                2,
                'docs/notes.md',
              )).buffer.asUint8List(),
            );
          });

          test(
            'then the file outside holds it, and v2 keeps it, the line saved.',
            () {
              expect(
                (file, kept, saved.saved.length),
                ('# Notes\n\nSecond.\n', '# Notes\n\nSecond.\n', 1),
              );
            },
          );
        });
      },
    );

    group(
      'Given the page on "design" opened from design/x/index.html as v1, its file "first", and design then moved out of the repository, a link to where it went in its place,',
      () {
        late DecisionWorld world;
        late String repository;
        late Teammate coordinator;
        late Page before;

        setUpAll(() async {
          world = await DecisionWorld.start(sessionBuilder);
          repository = await gitRepository(name: 'app');
          coordinator = await world.coordinatorInRepository(repository);
          await writeIn(repository, 'design/x/index.html', 'first');
          await world.pages.open(
            coordinator.token,
            file: '$repository/design/x/index.html',
            topic: 'design',
          );
          before = (await world.pageRowsOf(coordinator)).single;
          final outside = await folderOutside();
          await Directory(
            '$repository/design',
          ).rename('$outside/design');
          await Link('$repository/design').create('$outside/design');
        });

        group(
          'when its coordinator opens design/x/index.html on "design" again, the file then "second", and publishes it (S571),',
          () {
            late String opened;
            late List<Page> rows;
            late (String, String) read;

            setUpAll(() async {
              opened = await world.pages.open(
                coordinator.token,
                file: '$repository/design/x/index.html',
                topic: 'design',
              );
              await writeIn(repository, 'design/x/index.html', 'second');
              await world.pages.publish(coordinator.token, topic: 'design');
              rows = await world.pageRowsOf(coordinator);
              Future<String> version(int number) async => utf8.decode(
                (await world.pages.file(
                  before.id!,
                  number,
                  'design/x/index.html',
                )).buffer.asUint8List(),
              );
              read = (await version(1), await version(2));
            });

            test(
              'then it is the same page, at v1 still as it opened.',
              () {
                expect(
                  opened,
                  'design · page · v1 · links no kit: `ruddr page new` '
                  'starts one with it',
                );
                expect([for (final row in rows) row.id], [before.id]);
              },
            );

            test(
              'then its v1 is the file as it was, and its v2 the file as it is now.',
              () {
                expect(read, ('first', 'second'));
              },
            );
          },
        );
      },
    );

    group(
      'Given the page on "design" opened from design/x/index.html as v1, in the git repository "app", which holds the folder server, and design then moved out of the repository, a link to where it went in its place,',
      () {
        late DecisionWorld world;
        late String repository;
        late Teammate coordinator;
        late Page before;

        setUpAll(() async {
          world = await DecisionWorld.start(sessionBuilder);
          repository = await gitRepository(name: 'app');
          coordinator = await world.coordinatorInRepository(repository);
          await writeIn(repository, 'design/x/index.html', 'first');
          await writeIn(repository, 'server/README.md', 'The server.');
          await world.pages.open(
            coordinator.token,
            file: '$repository/design/x/index.html',
            topic: 'design',
          );
          before = (await world.pageRowsOf(coordinator)).single;
          final outside = await folderOutside();
          await Directory(
            '$repository/design',
          ).rename('$outside/design');
          await Link('$repository/design').create('$outside/design');
        });

        test(
          'when its coordinator opens ../design/x/index.html from server on "design", as the CLI sends it, its folder before it, '
          'then it is the same page, at v1 still (S571).',
          () async {
            final opened = await world.pages.open(
              coordinator.token,
              file: '$repository/server/../design/x/index.html',
              topic: 'design',
            );
            final rows = await world.pageRowsOf(coordinator);

            expect(
              opened,
              'design · page · v1 · links no kit: `ruddr page new` starts one '
              'with it',
            );
            expect([for (final row in rows) row.id], [before.id]);
          },
        );
      },
    );

    group(
      'Given a coordinator in the git repository "app", its design a link to a folder outside it, and a page in another folder outside it, which no link in the repository reaches,',
      () {
        late DecisionWorld world;
        late Teammate coordinator;
        late String other;

        setUpAll(() async {
          world = await DecisionWorld.start(sessionBuilder);
          final repository = await gitRepository(name: 'app');
          coordinator = await world.coordinatorInRepository(repository);
          final linked = await folderOutside();
          await writeIn(linked, 'x/index.html', 'drawn');
          await Link('$repository/design').create(linked);
          other = await folderOutside();
          await writeIn(other, 'page.html', 'away');
        });

        test(
          'when its coordinator opens that page, '
          'then it is refused, as outside its repository (S571).',
          () async {
            final refusal = await world.pages
                .open(
                  coordinator.token,
                  file: '$other/page.html',
                  topic: 'design',
                )
                .then<Object?>((_) => null, onError: (Object error) => error);

            expect(
              (refusal as AgentException?)?.message,
              '$other/page.html is outside your repository: a page is a file '
              'in it',
            );
          },
        );
      },
    );

    group(
      'Given a coordinator in the git repository "app" with plan.html, titled "Café" and written in Latin-1, which isn\'t UTF-8,',
      () {
        late DecisionWorld world;
        late Teammate coordinator;
        late String plan;

        /// The coordinator's page as the app's list has it.
        Future<Page> listed() async =>
            (await untilDone(
              world.pages.watch().first,
              'the app\'s list of pages',
            )).pages!.singleWhere(
              (page) => page.chatId == coordinator.chatId,
            );

        setUp(() async {
          world = await DecisionWorld.start(sessionBuilder);
          final repository = await gitRepository(name: 'app');
          coordinator = await world.coordinatorInRepository(repository);
          plan = '$repository/plan.html';
          await File(plan).writeAsBytes(
            latin1.encode('<title>Café</title><p>The plan</p>'),
          );
        });

        test(
          'when its coordinator opens it as plan, '
          'then the app lists it at v1, without its title.',
          () async {
            await world.pages.open(
              coordinator.token,
              file: plan,
              topic: 'plan',
            );
            final page = await listed();

            expect(
              (page.topic, page.latestVersion, page.title),
              (
                'plan',
                1,
                null,
              ),
            );
          },
        );

        test(
          'when its coordinator opens it as plan, and publishes it, '
          'then the app lists it at v2, without its title.',
          () async {
            await world.pages.open(
              coordinator.token,
              file: plan,
              topic: 'plan',
            );
            await world.pages.publish(coordinator.token, topic: 'plan');
            final page = await listed();

            expect(
              (page.topic, page.latestVersion, page.title),
              (
                'plan',
                2,
                null,
              ),
            );
          },
        );
      },
    );
  }, rollbackDatabase: RollbackDatabase.disabled);
}

/// A scratch folder outside every repository, gone with the group or test
/// that made it (mechanics only).
Future<String> folderOutside() async {
  final folder = await Directory('/dev/shm').createTemp('outside.');
  addTearDown(() => folder.delete(recursive: true));
  return folder.path;
}
