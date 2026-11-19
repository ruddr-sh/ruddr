import 'dart:io';

import 'package:ruddr_server/src/generated/protocol.dart';
import 'package:ruddr_server/src/loopback.dart';
import 'package:ruddr_server/src/projects/project_service.dart';
import 'package:test/test.dart';

import 'chats/support/chat_world.dart' show scratchGit;
import 'integration/test_tools/serverpod_test_tools.dart';
import 'projects/support/folders.dart';
import 'team/support/team_support.dart';

/// The server's loopback overrides (`onLoopbackOnly`), which the server's
/// endpoints run under, leave `dart:io`'s async file-type checks answering
/// as they do outside them (S127): New project takes a real folder.
void main() {
  group(
    'Given a scratch folder holding a folder "lib", a file "notes.md", a link "latest" to the file, and nothing at "missing",',
    () {
      late String root;

      setUpAll(() async {
        root = (await Directory('/dev/shm').createTemp('loopback.')).path;
        addTearDown(() => Directory(root).delete(recursive: true));
        await Directory('$root/lib').create();
        await File('$root/notes.md').writeAsString('# Notes\n');
        await Link('$root/latest').create('$root/notes.md');
      });

      group(
        'when the async file-type checks ask after each of them, inside onLoopbackOnly and outside it,',
        () {
          late _Answers inside;
          late _Answers outside;

          setUpAll(() async {
            const names = ['lib', 'notes.md', 'latest', 'missing'];
            outside = await _answersIn(root, names);
            inside = await onLoopbackOnly(() => _answersIn(root, names));
          });

          test(
            'then FileSystemEntity.isDirectory answers true for the folder alone, inside as outside.',
            () {
              const answers = {
                'lib': true,
                'notes.md': false,
                'latest': false,
                'missing': false,
              };

              expect(
                {'inside': inside.isDirectory, 'outside': outside.isDirectory},
                {'inside': answers, 'outside': answers},
              );
            },
          );

          test(
            'then FileSystemEntity.isFile answers true for the file and the link to it, inside as outside.',
            () {
              const answers = {
                'lib': false,
                'notes.md': true,
                'latest': true,
                'missing': false,
              };

              expect(
                {'inside': inside.isFile, 'outside': outside.isFile},
                {'inside': answers, 'outside': answers},
              );
            },
          );

          test(
            'then FileSystemEntity.isLink answers true for the link alone, inside as outside.',
            () {
              const answers = {
                'lib': false,
                'notes.md': false,
                'latest': true,
                'missing': false,
              };

              expect(
                {'inside': inside.isLink, 'outside': outside.isLink},
                {'inside': answers, 'outside': answers},
              );
            },
          );

          test(
            'then FileSystemEntity.type, following links, answers directory, file, file and notFound, inside as outside.',
            () {
              const answers = {
                'lib': FileSystemEntityType.directory,
                'notes.md': FileSystemEntityType.file,
                'latest': FileSystemEntityType.file,
                'missing': FileSystemEntityType.notFound,
              };

              expect(
                {'inside': inside.type, 'outside': outside.type},
                {'inside': answers, 'outside': answers},
              );
            },
          );

          test(
            'then FileSystemEntity.type, not following links, answers directory, file, link and notFound, inside as outside.',
            () {
              const answers = {
                'lib': FileSystemEntityType.directory,
                'notes.md': FileSystemEntityType.file,
                'latest': FileSystemEntityType.link,
                'missing': FileSystemEntityType.notFound,
              };

              expect(
                {
                  'inside': inside.typeNotFollowing,
                  'outside': outside.typeNotFollowing,
                },
                {'inside': answers, 'outside': answers},
              );
            },
          );

          test(
            'then Link.exists answers true for the link alone, inside as outside.',
            () {
              const answers = {
                'lib': false,
                'notes.md': false,
                'latest': true,
                'missing': false,
              };

              expect(
                {'inside': inside.linkExists, 'outside': outside.linkExists},
                {'inside': answers, 'outside': answers},
              );
            },
          );
        },
      );
    },
  );

  withServerpod('New project on the loopback', (builder, _) {
    group('Given a folder "weather_app" outside git, of no project,', () {
      late ProjectService projects;
      late String folder;

      setUp(() async {
        projects = ProjectService(
          withSession: <T>(action) => action(builder.build()),
          environment: scratchGit,
        );
        await projects.start();
        folder = await scratchFolder('weather_app');
      });

      test(
        'when New project makes a project of it named "Weather" inside onLoopbackOnly, as the server runs it, '
        'then it answers a project of the folder, named "Weather".',
        () async {
          final made = await onLoopbackOnly(
            () => projects.make(folder, name: 'Weather'),
          );

          expect((made.folder, made.name), (folder, 'Weather'));
        },
      );

      test(
        'when New project is asked inside onLoopbackOnly for a folder "missing" beside it, which isn\'t there, '
        'then it is refused as not found.',
        () async {
          final missing = '${Directory(folder).parent.path}/missing';

          await expectLater(
            onLoopbackOnly(() => projects.make(missing, name: 'missing')),
            throwsA(
              agentError(AgentErrorKind.notFound, 'no folder at $missing'),
            ),
          );
        },
      );
    });
  });
}

/// What each async file-type check answered, by the name it asked after.
typedef _Answers = ({
  Map<String, bool> isDirectory,
  Map<String, bool> isFile,
  Map<String, bool> isLink,
  Map<String, FileSystemEntityType> type,
  Map<String, FileSystemEntityType> typeNotFollowing,
  Map<String, bool> linkExists,
});

/// What each async file-type check answers for each of [names] in [root].
Future<_Answers> _answersIn(String root, List<String> names) async => (
  isDirectory: {
    for (final name in names)
      name: await FileSystemEntity.isDirectory('$root/$name'),
  },
  isFile: {
    for (final name in names)
      name: await FileSystemEntity.isFile('$root/$name'),
  },
  isLink: {
    for (final name in names)
      name: await FileSystemEntity.isLink('$root/$name'),
  },
  type: {
    for (final name in names) name: await FileSystemEntity.type('$root/$name'),
  },
  typeNotFollowing: {
    for (final name in names)
      name: await FileSystemEntity.type('$root/$name', followLinks: false),
  },
  linkExists: {
    for (final name in names) name: await Link('$root/$name').exists(),
  },
);
