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

  group('Given an app installed on Linux,', () {
    late File started;

    /// Installs one that writes down how it was started, then [does], in the
    /// shell's words.
    Future<InstalledApp> install({required String does}) async {
      started = File('${folder.path}/started');
      final app = File('${folder.path}/ruddr')
        ..writeAsStringSync(
          '#!/bin/sh\n'
          'printf "%s\\n" "\$@" > "${started.path}.new"\n'
          'mv "${started.path}.new" "${started.path}"\n'
          '$does\n',
        );
      await Process.run('chmod', ['+x', app.path]);
      return InstalledApp(app.path);
    }

    /// Has Reopen start [app] with [args]: once it has written down how it was
    /// started.
    Future<StartingApp> start(InstalledApp app, List<String> args) async {
      final written = folder.watch().firstWhere(
        (event) =>
            event is FileSystemMoveEvent && event.destination == started.path,
      );
      final starting = (await app.start(args))!;
      addTearDown(starting.end);
      await written.timeout(_soon);
      return starting;
    }

    test('when Reopen starts it to chat 5, '
        "then it is told to take the running one's place, "
        'and to say that it is up, before the view.', () async {
      final app = await install(does: 'exit 0');

      await start(app, ['--chat=5']);

      expect(started.readAsLinesSync(), [
        InstalledApp.replaces,
        startsWith(InstalledApp.saysUp),
        '--chat=5',
      ]);
    }, testOn: 'linux');

    test('when Reopen starts it to chat 5, '
        'then the view it opens to is chat 5 alone.', () async {
      final app = await install(does: 'exit 0');

      await start(app, ['--chat=5']);

      // The runner keeps the first.
      final given = started.readAsLinesSync().skip(1).toList();
      expect(viewIn(given), ['--chat=5']);
    }, testOn: 'linux');

    test('when Reopen starts it and it says that it is up, '
        'then the running one hears it.', () async {
      final app = await install(does: 'exec sleep 60');

      final starting = await start(app, const []);
      unawaited(InstalledApp.tellUp(started.readAsLinesSync()));
      final heard = await starting.up.then((_) => true).timeout(_soon);

      expect(heard, isTrue);
    }, testOn: 'linux');

    test('when Reopen starts it and it ends by itself, '
        'then the running one hears it.', () async {
      final app = await install(does: 'exit 1');

      final starting = await start(app, const []);
      final heard = await starting.ended.then((_) => true).timeout(_soon);

      expect(heard, isTrue);
    }, testOn: 'linux');

    test('when Reopen starts it and the running one ends it, '
        'then it has gone.', () async {
      final app = await install(does: 'exec sleep 60');

      final starting = await start(app, const []);
      starting.end();
      final gone = await starting.ended.then((_) => true).timeout(_soon);

      expect(gone, isTrue);
    }, testOn: 'linux');
  });

  test('Given an app that you started yourself, '
      'when it starts, '
      "then it takes no other's place.", () {
    final takes = InstalledApp.takesPlace(['--chat=5']);

    expect(takes, isFalse);
  });
}

/// How long what a program does may take, on a machine with much to do.
const _soon = Duration(seconds: 20);
