import 'dart:io';

import 'package:fake_async/fake_async.dart';
import 'package:ruddr_server/src/machine/app_gone.dart';
import 'package:test/test.dart';

import '../support/scratch_files.dart';

/// Ruddr's server goes with the Mac app it came in (A539; platform.md,
/// *macOS*): once that app is gone from where the server started for a
/// minute, in the Trash or deleted, its agents end, its command and its job
/// go, and it stops. An update that takes the app away for a moment never
/// counts, nor does an app you moved.
void main() {
  group('Given a server that watches its app, in Applications,', () {
    const applications = '/Applications/Ruddr.app';

    /// Where the bundle the server started from is, none once it's deleted.
    late String? bundle;

    /// The paths something is at.
    late Set<String> there;

    /// How many times the server was told its app is gone.
    late int told;

    setUp(() {
      bundle = applications;
      there = {applications};
      told = 0;
    });

    /// Watches the app as [during] moves it, by the clock it's given.
    void watching(void Function(FakeAsync clock) during) => fakeAsync((clock) {
      final gone = AppGone(
        app: applications,
        exists: (path) => there.contains(path),
        standsAt: () => bundle,
      )..watch(() => told++);
      during(clock);
      gone.close();
    });

    /// Moves the bundle to [path], or deletes it.
    void moves(String? path) {
      there.remove(bundle);
      bundle = path;
      if (path != null) there.add(path);
    }

    test('when the app is put in the Trash for a minute, '
        'then the server is told once.', () {
      watching((clock) {
        moves('/Users/ana/.Trash/Ruddr.app');
        clock.elapse(const Duration(minutes: 5));
      });

      expect(told, 1);
    });

    test('when the app has been in the Trash for 50 s, '
        "then the server isn't told yet.", () {
      watching((clock) {
        moves('/Users/ana/.Trash/Ruddr.app');
        clock.elapse(const Duration(seconds: 50));
      });

      expect(told, 0);
    });

    test('when the app is deleted for a minute, '
        'then the server is told once.', () {
      watching((clock) {
        moves(null);
        clock.elapse(const Duration(minutes: 1));
      });

      expect(told, 1);
    });

    test(
      "when an update sets the app aside for 40 s, and puts the next in its place, "
      "then the server isn't told.",
      () {
        watching((clock) {
          moves(null);
          clock.elapse(const Duration(seconds: 40));
          there.add(applications);
          clock.elapse(const Duration(minutes: 5));
        });

        expect(told, 0);
      },
    );

    test('when the app is away for 40 s twice, back for 10 s between, '
        "then the server isn't told.", () {
      watching((clock) {
        moves('/Users/ana/.Trash/Ruddr.app');
        clock.elapse(const Duration(seconds: 40));
        moves(applications);
        clock.elapse(const Duration(seconds: 10));
        moves('/Users/ana/.Trash/Ruddr.app');
        clock.elapse(const Duration(seconds: 40));
      });

      expect(told, 0);
    });

    test('when the app is moved to another folder, '
        "then the server isn't told.", () {
      watching((clock) {
        moves('/Users/ana/Tools/Ruddr.app');
        clock.elapse(const Duration(hours: 1));
      });

      expect(told, 0);
    });

    test(
      'when the app is moved to another folder, and put in the Trash from there for a minute, '
      'then the server is told once.',
      () {
        watching((clock) {
          moves('/Users/ana/Tools/Ruddr.app');
          clock.elapse(const Duration(hours: 1));
          moves("/Users/ana/.Trash/Ruddr 2.app");
          clock.elapse(const Duration(minutes: 1));
        });

        expect(told, 1);
      },
    );

    test("when the app is put in another disk's Trash for a minute, "
        'then the server is told once.', () {
      watching((clock) {
        moves('/Volumes/Tide/.Trashes/501/Ruddr.app');
        clock.elapse(const Duration(minutes: 1));
      });

      expect(told, 1);
    });
  });

  test(
    'Given a server that started from an app in the Trash, as at a login after it was put there, '
    'when a minute passes, '
    'then the server is told once that its app is gone.',
    () {
      const trashed = '/Users/ana/.Trash/Ruddr.app';
      var told = 0;

      fakeAsync((clock) {
        AppGone(
          app: trashed,
          exists: (path) => path == trashed,
          standsAt: () => trashed,
        ).watch(() => told++);
        clock.elapse(const Duration(minutes: 1));
      });

      expect(told, 1);
    },
  );

  group(
    'Given a server whose app is gone, its command in ~/.local/bin beside hc,',
    () {
      late Directory home;
      late File cli;
      late File hc;
      late List<String> done;
      late List<String> said;

      setUp(() async {
        home = Directory(await newScratch('app-gone'));
        cli = await File(
          '${home.path}/.local/bin/ruddr',
        ).create(recursive: true);
        hc = await File('${home.path}/.local/bin/hc').create();
        done = [];
        said = [];
      });

      test(
        'when it leaves with the app, '
        'then its agents end first, then its command goes, then it stops, and launchd lets go of it last.',
        () async {
          await leaveWithApp(
            stopAgents: () async =>
                done.add('agents, command ${cli.existsSync()}'),
            cli: cli.path,
            stop: () async => done.add('stop, command ${cli.existsSync()}'),
            letGo: () async => done.add('launchd'),
            log: said.add,
          );

          expect(done, [
            'agents, command true',
            'stop, command false',
            'launchd',
          ]);
        },
      );

      test('when it leaves with the app, '
          'then hc stays.', () async {
        await leaveWithApp(
          stopAgents: () async {},
          cli: cli.path,
          stop: () async {},
          letGo: () async {},
          log: said.add,
        );

        expect(hc.existsSync(), isTrue);
      });

      test("when it leaves with the app and its agents can't be ended, "
          'then the log says why, and it stops all the same.', () async {
        await leaveWithApp(
          stopAgents: () async => throw StateError("hc's core is gone"),
          cli: cli.path,
          stop: () async => done.add('stop'),
          letGo: () async => done.add('launchd'),
          log: said.add,
        );

        expect(done, ['stop', 'launchd']);
        expect(said, [
          "ending the agents failed: Bad state: hc's core is gone",
        ]);
      });
    },
  );

  test('Given a folder a Mac holds open, '
      'when it is renamed, '
      'then it is found at its new path.', () async {
    final scratch = Directory(await newScratch('open-folder'));
    final real = await scratch.resolveSymbolicLinks();
    final folder = await Directory('$real/Ruddr.app').create();
    final open = OpenFolder.at(folder.path);

    await folder.rename('$real/Ruddr moved.app');

    expect(open?.path, '$real/Ruddr moved.app');
  }, testOn: 'mac-os');
}
