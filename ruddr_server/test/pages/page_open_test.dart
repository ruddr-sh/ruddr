import 'dart:convert';
import 'dart:io';

import 'package:ruddr_server/src/generated/protocol.dart';
import 'package:test/test.dart';

import '../decisions/support/decision_world.dart';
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
            listed = (await world.pages.watch().first).pages!.single;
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
  }, rollbackDatabase: RollbackDatabase.disabled);
}
