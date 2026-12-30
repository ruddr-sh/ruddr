import 'dart:io';

import 'package:ruddr_server/src/pages/page_pictures.dart';
import 'package:test/test.dart';

import 'support/app_letters.dart';

/// A picture's browser profile that a server stopped mid-picture left, as
/// an install stops it (S93): the next server's first picture removes it,
/// and keeps one a server still running owns.
void main() {
  group(
    'Given a home folder holding a picture\'s profile left by a server that has ended, and one of a server still running,',
    () {
      late Directory home;
      late String ended;
      late String running;

      setUpAll(() async {
        home = await Directory.systemTemp.createTemp('home.');
        addTearDown(() => home.delete(recursive: true));
        final gone = await Process.start('true', const []);
        await gone.exitCode;
        final alive = await Process.start('sleep', const ['60']);
        addTearDown(() async {
          alive.kill();
          await alive.exitCode;
        });
        ended = 'ruddr-chromium-${gone.pid}-left';
        running = 'ruddr-chromium-${alive.pid}-in-use';
        await Directory('${home.path}/$ended').create();
        await Directory('${home.path}/$running').create();
      });

      group('when a version is pictured,', () {
        late List<String> left;

        setUpAll(() async {
          await Directory('${home.path}/v1/files').create(recursive: true);
          await File(
            '${home.path}/v1/files/index.html',
          ).writeAsString('<title>After</title>');
          final pictures = PagePictures(
            chromium: '${home.path}/no-chromium',
            home: home.path,
            letters: appLetters,
          );
          await pictures.of('${home.path}/v1', 'index.html', dark: false);
          await pictures.close();
          left = [
            for (final entry in home.listSync())
              if (entry.path.contains('/ruddr-chromium-'))
                entry.path.substring(entry.path.lastIndexOf('/') + 1),
          ];
        });

        test(
          'then the ended server\'s profile is gone, and the running one\'s stays.',
          () {
            expect(left, [running]);
          },
        );
      });
    },
  );
}
