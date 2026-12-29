import 'dart:io';

import 'package:ruddr_client/line_marks.dart';
import 'package:ruddr_server/src/generated/protocol.dart';
import 'package:test/test.dart';

import '../integration/test_tools/serverpod_test_tools.dart';
import '../reviews/support/review_repos.dart';
import '../team/support/team_support.dart';
import 'support/files_world.dart';

/// A note on a file's lines stays on those lines, whatever its agent writes
/// meanwhile (A617): as it goes, and as the file is read later.
void main() {
  withServerpod(
    'Files\' notes as their file changes',
    (sessionBuilder, _) {
      /// lib/sled.sled as you read it: "return 1" on lines 2 and 5.
      const sled =
          'fn brake {\n'
          '  return 1\n'
          '}\n'
          'fn slow {\n'
          '  return 1\n'
          '}\n';

      /// What a note on [lines] of a file that read [text] says it's on.
      FilesNoted noted(List<String> lines, {required String text}) =>
          FilesNoted(
            lines: lines,
            marks: lineMarksOf(text.trimRight().split('\n')),
          );

      group(
        'Given line 5 of app\'s lib/sled.sled, "  return 1", as you read it, which line 2 reads too, and a chat started in app,',
        () {
          late FilesWorld world;
          late String app;
          late Teammate chat;
          late int projectId;

          /// Your note on that line, "Why 1?", sent to the chat.
          Future<ChatThread> note() => world.files.note(
            projectId,
            app,
            'lib/sled.sled',
            5,
            5,
            'Why 1?',
            chatId: chat.chatId,
            noted: noted(['  return 1'], text: sled),
          );

          /// What the chat's agent is told of the note's place.
          String told() => world
              .typedInto(chat)
              .singleWhere((text) => text.startsWith('[thread '))
              .split('\n')
              .skip(2)
              .join('\n');

          setUp(() async {
            world = await FilesWorld.start(sessionBuilder);
            app = await gitRepository();
            await commitChanges(
              app,
              'chore: Lay the sled out',
              branch: 'main',
              at: '2026-11-20T08:00:00Z',
              files: {'lib/sled.sled': sled},
            );
            chat = await world.chatIn(app);
            projectId = world.projectOf(chat);
          });

          test(
            'when its agent writes two lines at its top, and your note goes, '
            'then it\'s on line 7, and its agent is given line 7.',
            () async {
              await File('$app/lib/sled.sled').writeAsString('\n\n$sled');

              final thread = await note();

              expect(
                (thread.firstLine, thread.lastLine, told()),
                (7, 7, 'on lib/sled.sled:7 in $app:\n  7 |   return 1'),
              );
            },
          );

          test(
            'when its agent takes the first function out, and your note goes, '
            'then it\'s on line 2, and its agent is given line 2.',
            () async {
              await File(
                '$app/lib/sled.sled',
              ).writeAsString('fn slow {\n  return 1\n}\n');

              final thread = await note();

              expect(
                (thread.firstLine, thread.lastLine, told()),
                (2, 2, 'on lib/sled.sled:2 in $app:\n  2 |   return 1'),
              );
            },
          );

          test(
            'when its agent rewrites that line, and your note goes, '
            'then it\'s on line 5 as you read it, and its agent is told it changed since, never given line 2.',
            () async {
              await File('$app/lib/sled.sled').writeAsString(
                'fn brake {\n  return 1\n}\nfn slow {\n  return grip\n}\n',
              );

              final thread = await note();

              expect(
                (thread.firstLine, thread.lastLine, told()),
                (
                  5,
                  5,
                  'on lib/sled.sled:5 in $app, as read when this was noted, and '
                      'changed since:\n  5 |   return 1',
                ),
              );
            },
          );

          test(
            'when its agent deletes the file, and your note goes, '
            'then its agent is given the line as you read it, and told it changed since.',
            () async {
              await File('$app/lib/sled.sled').delete();

              await note();

              expect(
                told(),
                'on lib/sled.sled:5 in $app, as read when this was noted, and '
                'changed since:\n  5 |   return 1',
              );
            },
          );

          test(
            'when its agent writes two lines at its top, and a note on line 5 comes from an app that sends its number alone, '
            'then it\'s on line 5 as the file stands, "}", as it was before.',
            () async {
              await File('$app/lib/sled.sled').writeAsString('\n\n$sled');

              final thread = await world.files.note(
                projectId,
                app,
                'lib/sled.sled',
                5,
                5,
                'Why 1?',
                chatId: chat.chatId,
              );

              expect(
                (thread.firstLine, told()),
                (5, 'on lib/sled.sled:5 in $app:\n  5 | }'),
              );
            },
          );
        },
      );

      group(
        'Given your note on line 5 of app\'s lib/sled.sled, "  return 1", which line 2 reads too, in a chat\'s thread,',
        () {
          late FilesWorld world;
          late String app;
          late int projectId;
          late ChatThread thread;

          /// Where the file as it's read now says its threads stand.
          Future<List<Object?>> standing() async => [
            for (final each in (await world.files.file(
              projectId,
              app,
              'lib/sled.sled',
            )).notes!)
              (each.thread, each.first, each.last, each.were?.join('\n')),
          ];

          setUp(() async {
            world = await FilesWorld.start(sessionBuilder);
            app = await gitRepository();
            await commitChanges(
              app,
              'chore: Lay the sled out',
              branch: 'main',
              at: '2026-11-20T08:00:00Z',
              files: {'lib/sled.sled': sled, 'lib/ice.sled': sled},
            );
            final chat = await world.chatIn(app);
            projectId = world.projectOf(chat);
            await world.files.note(
              projectId,
              app,
              'lib/ice.sled',
              1,
              1,
              'And here?',
              chatId: chat.chatId,
            );
            thread = await world.files.note(
              projectId,
              app,
              'lib/sled.sled',
              5,
              5,
              'Why 1?',
              chatId: chat.chatId,
              noted: noted(['  return 1'], text: sled),
            );
          });

          test('when the file is read as it was, '
              'then its thread alone stands there, on line 5.', () async {
            expect(await standing(), [(thread.id, 5, 5, null)]);
          });

          test(
            'when its agent writes two lines at its top, and the file is read, '
            'then its thread stands on line 7.',
            () async {
              await File('$app/lib/sled.sled').writeAsString('\n\n$sled');

              expect(await standing(), [(thread.id, 7, 7, null)]);
            },
          );

          test(
            'when its agent rewrites that line, and the file is read, '
            'then its thread is outdated, with the line as it was.',
            () async {
              await File('$app/lib/sled.sled').writeAsString(
                'fn brake {\n  return 1\n}\nfn slow {\n  return grip\n}\n',
              );

              expect(await standing(), [(thread.id, null, null, '  return 1')]);
            },
          );

          test(
            'when a note goes on line 2 of the same text, and one on "fn brake {" once its agent wrote two lines at its top, and it writes one more before the file is read, '
            'then the three stand on lines 8, 5 and 4, each on its own.',
            () async {
              final file = File('$app/lib/sled.sled');
              Future<ChatThread> note(
                int line,
                String reads, {
                required String text,
              }) => world.files.note(
                projectId,
                app,
                'lib/sled.sled',
                line,
                line,
                'And this?',
                chatId: thread.chatId,
                noted: noted([reads], text: text),
              );

              final second = await note(2, '  return 1', text: sled);
              await file.writeAsString('\n\n$sled');
              final brake = await note(3, 'fn brake {', text: '\n\n$sled');
              await file.writeAsString('// The sled\n\n\n$sled');

              expect(await standing(), [
                (thread.id, 8, 8, null),
                (second.id, 5, 5, null),
                (brake.id, 4, 4, null),
              ]);
            },
          );
        },
      );
    },
    rollbackDatabase: RollbackDatabase.disabled,
  );
}
