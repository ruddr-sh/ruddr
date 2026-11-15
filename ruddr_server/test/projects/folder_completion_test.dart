import 'dart:io';

import 'package:ruddr_server/src/projects/project_service.dart';
import 'package:test/test.dart';

import 'support/folders.dart';

/// Another folder… (S106; agents.md, A project of your own): the folders
/// under what you type, completing as you type, a few dozen at most, the
/// hidden ones only once their dot is typed. Read from scratch folders;
/// no database, since a completion reads none.
void main() {
  group(
    'Given a home holding the folders "Codes", "Codex", "Documents", ".cache" and ".config", a file "Contacts.txt", and a folder "many" holding the 40 folders "f00" to "f39",',
    () {
      late String home;
      late ProjectService projects;

      setUpAll(() async {
        home = await scratchFolder('home');
        for (final name in [
          'Codes',
          'Codex',
          'Documents',
          '.cache',
          '.config',
        ]) {
          await Directory('$home/$name').create();
        }
        await File('$home/Contacts.txt').writeAsString('');
        for (var n = 0; n < 40; n++) {
          await Directory(
            '$home/many/f${n.toString().padLeft(2, '0')}',
          ).create(recursive: true);
        }
        projects = ProjectService(
          withSession: <T>(_) => throw StateError('no database'),
          home: home,
        );
      });

      test(
        'when "~/Co" is completed, '
        'then it answers "~/Codes" and "~/Codex", the file left out.',
        () async {
          expect(await projects.complete('~/Co'), ['~/Codes', '~/Codex']);
        },
      );

      test(
        'when "~/" is completed, '
        'then it answers its folders by name, the hidden ones left out.',
        () async {
          expect(await projects.complete('~/'), [
            '~/Codes',
            '~/Codex',
            '~/Documents',
            '~/many',
          ]);
        },
      );

      test(
        'when "~/." is completed, '
        'then it answers the hidden folders.',
        () async {
          expect(await projects.complete('~/.'), ['~/.cache', '~/.config']);
        },
      );

      test(
        'when "~" is completed, '
        'then it answers as "~/" does.',
        () async {
          expect(await projects.complete('~'), [
            '~/Codes',
            '~/Codex',
            '~/Documents',
            '~/many',
          ]);
        },
      );

      test(
        'when the absolute path of its "many/" is completed, '
        'then it answers its first 30 folders by name, "f00" to "f29", written absolute.',
        () async {
          expect(await projects.complete('$home/many/'), [
            for (var n = 0; n < 30; n++)
              '$home/many/f${n.toString().padLeft(2, '0')}',
          ]);
        },
      );

      test(
        'when the relative path "Codes" is completed, '
        'then it answers none.',
        () async {
          expect(await projects.complete('Codes'), isEmpty);
        },
      );

      test(
        'when "~/missing/", a folder the home doesn\'t hold, is completed, '
        'then it answers none.',
        () async {
          expect(await projects.complete('~/missing/'), isEmpty);
        },
      );
    },
  );
}
