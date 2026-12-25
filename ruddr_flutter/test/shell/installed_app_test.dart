import 'dart:async';
import 'dart:io';

import 'package:ruddr_flutter/src/shell/reopen.dart';
import 'package:flutter_test/flutter_test.dart';

/// The app installed in [folder], as `main` finds it from its executable.
InstalledApp appIn(Directory folder) =>
    InstalledApp('${folder.path}${Platform.pathSeparator}ruddr.exe');

/// The `ruddr.build` beside the app installed in [folder].
File buildFileIn(Directory folder) =>
    File('${folder.path}${Platform.pathSeparator}ruddr.build');

void main() {
  late Directory folder;

  setUp(() async {
    folder = await Directory.systemTemp.createTemp('ruddr-install');
  });

  tearDown(() => folder.delete(recursive: true));

  group('Given an app installed with its ruddr.build naming b1,', () {
    setUp(() => buildFileIn(folder).writeAsStringSync('b1\n'));

    test('when its build is read, '
        'then it is b1, without its line end.', () async {
      final build = await appIn(folder).build.first;

      expect(build, 'b1');
    });

    test('when b2 is installed over it, as the install puts it in place, '
        'then the build it names next is b2.', () async {
      final builds = StreamIterator(appIn(folder).build);
      // b1, read once the folder is watched.
      await builds.moveNext();

      buildFileIn(folder).renameSync('${buildFileIn(folder).path}.old');
      buildFileIn(folder).writeAsStringSync('b2\n');
      String? next;
      while (next == null && await builds.moveNext()) {
        if (builds.current != 'b1') next = builds.current;
      }
      await builds.cancel();

      expect(next, 'b2');
    });
  });

  test('Given an app installed with no ruddr.build, as a build of your own, '
      'when its build is read, '
      'then it names none.', () async {
    final build = await appIn(folder).build.first;

    expect(build, isNull);
  });

  test(
    'Given an app installed on Linux that writes down how it was started, '
    'when Reopen starts it to chat 5, '
    'then it is told to take the running one\'s place, before the view.',
    () async {
      final started = File('${folder.path}/started');
      final app = File('${folder.path}/ruddr')
        ..writeAsStringSync(
          '#!/bin/sh\n'
          'printf "%s\\n" "\$@" > "${started.path}.new"\n'
          'mv "${started.path}.new" "${started.path}"\n',
        );
      await Process.run('chmod', ['+x', app.path]);
      final written = folder
          .watch()
          .firstWhere(
            (event) =>
                event is FileSystemMoveEvent &&
                event.destination == started.path,
          )
          .timeout(const Duration(seconds: 20));

      await InstalledApp(app.path).start(['--chat=5']);
      await written;

      expect(started.readAsLinesSync(), [InstalledApp.replaces, '--chat=5']);
    },
    testOn: 'linux',
  );
}
