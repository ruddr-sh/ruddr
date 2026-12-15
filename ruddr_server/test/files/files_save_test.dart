import 'dart:io';

import 'package:ruddr_server/src/generated/protocol.dart';
import 'package:ruddr_server/src/services.dart';
import 'package:test/test.dart';

import '../decisions/support/decision_world.dart';
import '../integration/test_tools/serverpod_test_tools.dart';
import '../reviews/support/review_repos.dart';
import '../reviews/support/work_records.dart';
import '../team/support/team_support.dart';
import 'support/files_world.dart';
import '../support/sessions.dart';

/// docs/notes.md: its heading, a paragraph and a list of two items.
const notes =
    '# Notes\n'
    '\n'
    'The sled brakes on ice.\n'
    '\n'
    '- Grip first.\n'
    '- Speed after.\n';

/// Your change of line 3 of docs/notes.md to "The sled brakes on snow.".
final onSnow = MarkdownChange(
  from: 3,
  to: 3,
  lines: ['The sled brakes on snow.'],
);

/// A Markdown file in Files saves the blocks you edited as a page does
/// (S408; docs.md, A Markdown file in Files): its text as you opened it
/// stands for the version you edited; it's written in the folder you
/// picked, one save of it at a time; and the chat working there is told at
/// its agent's rest: the one whose agent last wrote there, else the latest
/// that started there. A file in no chat's folder is written, and no chat
/// told (the coordinator's answer on S408).
void main() {
  withServerpod('Files\' save of a Markdown file', (sessionBuilder, endpoints) {
    group(
      'Given app holding docs/notes.md, and its one chat, started in app, whose agent wrote nothing there and rests,',
      () {
        late DecisionWorld world;
        late String app;
        late Teammate chat;

        setUp(() async {
          world = await DecisionWorld.start(sessionBuilder, typesNotes: true);
          RuddrServices.files = await world.files();
          addTearDown(() => RuddrServices.files = null);
          app = await gitRepository(name: 'app');
          await commitChanges(
            app,
            'docs: Lay the notes out',
            branch: 'main',
            at: '2026-11-20T08:00:00Z',
            files: {'docs/notes.md': notes},
          );
          chat = await world.coordinatorInRepository(app);
          await world.resting(chat, session: 's408-notes');
        });

        test(
          'when you save line 3 of docs/notes.md, as you opened it, as "The sled brakes on snow.", '
          'then the file holds your line 3, and the save no version.',
          () async {
            final saved = await endpoints.files.save(
              asOwner(sessionBuilder),
              world.chats.agents.chat(chat.chatId)!.projectId!,
              app,
              'docs/notes.md',
              notes,
              [onSnow],
            );

            expect(
              [
                saved.version,
                await File('$app/docs/notes.md').readAsString(),
              ],
              [null, notes.replaceFirst('on ice.', 'on snow.')],
            );
          },
        );

        test(
          'when you save line 3 of docs/notes.md, as you opened it, as "The sled brakes on snow.", '
          'then its agent is told, in a <ruddr-watch> message, the file and line 3, old and new.',
          () async {
            await endpoints.files.save(
              asOwner(sessionBuilder),
              world.chats.agents.chat(chat.chatId)!.projectId!,
              app,
              'docs/notes.md',
              notes,
              [onSnow],
            );

            expect(
              await world.nextWatch(chat),
              'the owner saved $app/docs/notes.md where they read it in '
              'Files:\n'
              '  line 3, now line 3:\n'
              '  - The sled brakes on ice.\n'
              '  + The sled brakes on snow.',
            );
          },
        );
      },
    );

    group(
      'Given app holding docs/notes.md, and a chat started in app whose agent wrote app/docs/notes.md there,',
      () {
        late FilesWorld world;
        late String app;
        late Teammate writer;

        setUp(() async {
          world = await FilesWorld.start(sessionBuilder);
          RuddrServices.files = world.files;
          addTearDown(() => RuddrServices.files = null);
          app = await gitRepository();
          await commitChanges(
            app,
            'docs: Lay the notes out',
            branch: 'main',
            at: '2026-11-20T08:00:00Z',
            files: {'docs/notes.md': notes},
          );
          writer = await world.chatIn(app);
          await world.chats.recordFor(writer.agent, [
            claudeWrite(
              '$app/docs/notes.md',
              cwd: app,
              at: DateTime.utc(2026, 11, 20, 9),
            ),
          ], session: 'writer-session');
        });

        test(
          'when its agent has since added "Status: draft." as its line 2, and you save line 3, as you opened it, as "The sled brakes on snow.", '
          'then the file holds its agent\'s line 2, and your line where line 3 went, its line 4.',
          () async {
            await File('$app/docs/notes.md').writeAsString(
              notes.replaceFirst('# Notes\n', '# Notes\nStatus: draft.\n'),
            );
            await endpoints.files.save(
              asOwner(sessionBuilder),
              world.projectOf(writer),
              app,
              'docs/notes.md',
              notes,
              [onSnow],
            );

            expect(
              await File('$app/docs/notes.md').readAsString(),
              '# Notes\n'
              'Status: draft.\n'
              '\n'
              'The sled brakes on snow.\n'
              '\n'
              '- Grip first.\n'
              '- Speed after.\n',
            );
          },
        );

        test(
          'when you save line 3 as "The sled brakes on snow." and, at once, line 6 as "- Speed last.", each from docs/notes.md as you opened it, '
          'then each save saves its change, and the file holds both.',
          () async {
            final saves = await Future.wait([
              endpoints.files.save(
                asOwner(sessionBuilder),
                world.projectOf(writer),
                app,
                'docs/notes.md',
                notes,
                [onSnow],
              ),
              endpoints.files.save(
                asOwner(sessionBuilder),
                world.projectOf(writer),
                app,
                'docs/notes.md',
                notes,
                [
                  MarkdownChange(from: 6, to: 6, lines: ['- Speed last.']),
                ],
              ),
            ]);

            expect(
              [
                for (final save in saves) save.saved.length,
                await File('$app/docs/notes.md').readAsString(),
              ],
              [
                1,
                1,
                notes
                    .replaceFirst('on ice.', 'on snow.')
                    .replaceFirst('Speed after.', 'Speed last.'),
              ],
            );
          },
        );

        test(
          'when docs/notes.md is "# Notes", a blank line and "On ice.", its lines ending in "\\r\\n" but its last, and you save its line 3, as you opened it, as "On snow.", '
          'then the file ends with "On snow.", as it ended with "On ice.".',
          () async {
            const opened = '# Notes\r\n\r\nOn ice.';
            await File('$app/docs/notes.md').writeAsString(opened);
            await endpoints.files.save(
              asOwner(sessionBuilder),
              world.projectOf(writer),
              app,
              'docs/notes.md',
              opened,
              [
                MarkdownChange(from: 3, to: 3, lines: ['On snow.']),
              ],
            );

            expect(
              await File('$app/docs/notes.md').readAsString(),
              '# Notes\r\n\r\nOn snow.',
            );
          },
        );
      },
    );

    group(
      'Given app holding docs/notes.md, a chat started in app, and app-quiet, a worktree of app beside it on branch quiet that no chat works in,',
      () {
        late FilesWorld world;
        late String quiet;
        late Teammate chat;

        setUpAll(() async {
          world = await FilesWorld.start(sessionBuilder);
          RuddrServices.files = world.files;
          addTearDown(() => RuddrServices.files = null);
          final app = await gitRepository();
          await commitChanges(
            app,
            'docs: Lay the notes out',
            branch: 'main',
            at: '2026-11-20T08:00:00Z',
            files: {'docs/notes.md': notes},
          );
          quiet = '${Directory(app).parent.path}/app-quiet';
          await gitIn(app, ['worktree', 'add', '-q', '-b', 'quiet', quiet]);
          chat = await world.chatIn(app);
        });

        group(
          'when you save line 3 of app-quiet\'s docs/notes.md, as you opened it, as "The sled brakes on snow.",',
          () {
            setUpAll(() async {
              await endpoints.files.save(
                asOwner(sessionBuilder),
                world.projectOf(chat),
                quiet,
                'docs/notes.md',
                notes,
                [onSnow],
              );
            });

            test('then app-quiet\'s file holds your line 3.', () async {
              expect(
                await File('$quiet/docs/notes.md').readAsString(),
                notes.replaceFirst('on ice.', 'on snow.'),
              );
            });

            test('then no line is kept for the chat in app.', () async {
              expect(
                await SaveLine.db.find(
                  sessionBuilder.build(),
                  where: (t) => t.chatId.equals(chat.chatId),
                ),
                isEmpty,
              );
            });
          },
        );
      },
    );
  }, rollbackDatabase: RollbackDatabase.disabled);
}
