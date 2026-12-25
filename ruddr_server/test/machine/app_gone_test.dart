import 'dart:async';
import 'dart:io';

import 'package:fake_async/fake_async.dart';
import 'package:ruddr_server/src/machine/app_gone.dart';
import 'package:test/test.dart';

import '../support/executables.dart';
import '../support/scratch_files.dart';

/// Ruddr's server goes with the Mac app it came in (A539; platform.md,
/// *macOS*): once that app is gone from where the server started for a
/// minute, in the Trash or deleted, its agents end, its command and its job
/// go, and it stops. An update that takes the app away for a moment never
/// counts, nor does an app you moved.
///
/// So does one that the app on Windows or Linux put in, by the name it gave
/// it (A554): the Windows package's folder must be gone, and Windows say that
/// it has no such package; Linux's folder must be gone from where it was held
/// open. What can't be told never counts.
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
            forgetBoot: () async {},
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
          forgetBoot: () async {},
          letGo: () async {},
          log: said.add,
        );

        expect(hc.existsSync(), isTrue);
      });

      test(
        'when it leaves with the app, '
        'then it forgets its boot once it stopped, before its service goes.',
        () async {
          await leaveWithApp(
            stopAgents: () async {},
            cli: cli.path,
            stop: () async => done.add('stop'),
            forgetBoot: () async => done.add('boot'),
            letGo: () async => done.add('service'),
            log: said.add,
          );

          expect(done, ['stop', 'boot', 'service']);
        },
      );

      test("when it leaves with the app and its agents can't be ended, "
          'then the log says why, and it stops all the same.', () async {
        await leaveWithApp(
          stopAgents: () async => throw StateError("hc's core is gone"),
          cli: cli.path,
          stop: () async => done.add('stop'),
          forgetBoot: () async {},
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
  group('Given a folder Linux holds open,', () {
    late String scratch;
    late Directory folder;
    late OpenFolder? open;

    setUp(() async {
      scratch = await Directory(
        await newScratch('open-folder'),
      ).resolveSymbolicLinks();
      folder = await Directory('$scratch/ruddr-app').create();
      open = OpenFolder.at(folder.path);
    });

    test('when it is renamed, '
        'then it is found at its new path.', () async {
      await folder.rename('$scratch/tools');

      expect(open?.path, '$scratch/tools');
    });

    test('when it is deleted, '
        'then it is nowhere.', () async {
      await folder.delete();

      expect((open == null, open?.path), (false, null));
    });
  }, testOn: 'linux');

  group("Given a server that watches Linux's app, in ~/.local/share,", () {
    const app = '/home/ana/.local/share/ruddr-app';

    /// How many times the server is told its app is gone, with its folder
    /// moved to [path] for a minute.
    int toldWithAppAt(String path) {
      var told = 0;
      fakeAsync((clock) {
        AppGone(
          app: app,
          exists: (at) => at == path,
          standsAt: () => path,
        ).watch(() => told++);
        clock.elapse(const Duration(minutes: 1));
      });
      return told;
    }

    test('when its folder is put in the Trash for a minute, '
        'then the server is told once.', () {
      final told = toldWithAppAt(
        '/home/ana/.local/share/Trash/files/ruddr-app',
      );

      expect(told, 1);
    });

    test("when its folder is put in another disk's Trash for a minute, "
        'then the server is told once.', () {
      final told = toldWithAppAt('/media/tide/.Trash-1000/files/ruddr-app');

      expect(told, 1);
    });

    test('when its folder is moved to another place for a minute, '
        "then the server isn't told.", () {
      final told = toldWithAppAt('/home/ana/tools/ruddr-app');

      expect(told, 0);
    });
  });

  group("Given a server whose app Windows hasn't a folder for any more,", () {
    /// How many times the server is told its app is gone in an hour, with
    /// Windows' answers from [says].
    int toldWhile(Future<bool> Function() says) {
      var told = 0;
      fakeAsync((clock) {
        AppGone(
          app: 'Tide.Ruddr_0a1b2c3d4e5f6',
          exists: (_) => false,
          standsAt: () => null,
          isSure: says,
        ).watch(() => told++);
        clock.elapse(const Duration(hours: 1));
      });
      return told;
    }

    test('when Windows says for an hour that it still has the package, '
        "then the server isn't told.", () {
      final told = toldWhile(() async => false);

      expect(told, 0);
    });

    test("when Windows can't be asked for an hour, "
        "then the server isn't told.", () {
      final told = toldWhile(() async => throw const FileSystemException());

      expect(told, 0);
    });
  });

  group("Given Windows with Ruddr's package, and the server its app put in,", () {
    const family = 'Tide.Ruddr_0a1b2c3d4e5f6';
    late Directory local;
    late Directory package;

    setUp(() async {
      local = Directory(await newScratch('local-app-data'));
      package = await Directory(
        '${local.path}/Packages/$family',
      ).create(recursive: true);
      await Directory('${local.path}/Packages/Other_0a1b2c3d4e5f6').create();
    });

    test(
      'when Ruddr is uninstalled, and Windows says nothing at first, then that it has it still, then that it has none, '
      'then the server is told only by the third answer.',
      () async {
        final answers = [null, true, false];
        final asked = <String>[];
        final told = Completer<int>();
        final gone = AppGone.named(
          'windows:$family',
          onWsl: true,
          localAppData: () async => local.path,
          hasPackage: (family) async {
            asked.add(family);
            return answers[asked.length - 1];
          },
          every: const Duration(milliseconds: 1),
        );
        addTearDown(() => gone?.close());
        await package.delete();

        gone!.watch(() => told.complete(asked.length));

        expect(await told.future.timeout(const Duration(seconds: 30)), 3);
        expect(asked.toSet(), {family});
      },
    );

    test("when Windows' folders can't be found until the third ask, "
        'and Ruddr is uninstalled by then, '
        'then the server is told after that ask.', () async {
      var asks = 0;
      final told = Completer<int>();
      final gone = AppGone.named(
        'windows:$family',
        onWsl: true,
        localAppData: () async => ++asks < 3 ? null : local.path,
        hasPackage: (_) async => false,
        every: const Duration(milliseconds: 1),
      );
      addTearDown(() => gone?.close());
      await package.delete();

      gone!.watch(() => told.complete(asks));

      expect(await told.future.timeout(const Duration(seconds: 30)), 3);
    });
  });

  group('Given a folder that holds the app,', () {
    late String holder;

    setUp(() async {
      holder = await newScratch('holder');
      await Directory('$holder/ruddr-app').create();
    });

    test('when it is looked for, '
        'then it may be there.', () async {
      expect(await AppGone.mayBeAt('$holder/ruddr-app'), isTrue);
    });

    test('when it is deleted and looked for, '
        "then it isn't there.", () async {
      await Directory('$holder/ruddr-app').delete();

      expect(await AppGone.mayBeAt('$holder/ruddr-app'), isFalse);
    });

    test('when it is moved to a drive that is away, a link left in its place, '
        'and looked for, '
        'then it may be there.', () async {
      await Directory('$holder/ruddr-app').delete();
      await Link('$holder/ruddr-app').create('$holder/drive-away/ruddr-app');

      expect(await AppGone.mayBeAt('$holder/ruddr-app'), isTrue);
    });

    test(
      "when the folder that holds it can't be read, as on a drive that is away, "
      'and it is looked for, '
      'then it may be there.',
      () async {
        expect(await AppGone.mayBeAt('$holder/away/ruddr-app'), isTrue);
      },
    );
  });

  group('Given a server in WSL,', () {
    test('when its unit names no app, as one put in by hand, '
        'then it goes with none.', () {
      expect(AppGone.named(null, onWsl: true), isNull);
    });

    test('when its unit names an app that has no name of its own, '
        'then it goes with none.', () {
      expect(AppGone.named('', onWsl: true), isNull);
    });

    test("when its unit names a family that isn't one of Windows', "
        'then it goes with none.', () {
      expect(AppGone.named("windows:Tide'; exit", onWsl: true), isNull);
    });
  });

  test('Given a server on a Linux with no Windows beside it, '
      "when its unit names a Windows package, "
      'then it goes with none.', () {
    expect(
      AppGone.named('windows:Tide.Ruddr_0a1b2c3d4e5f6', onWsl: false),
      isNull,
    );
  });

  test(
    'Given a server installed beside its database in a data folder XDG_DATA_HOME names, a dollar and a percent sign in its path, '
    'when it has systemd uninstall it, '
    'then the database alone stays there.',
    () async {
      final root = await newScratch('uninstall');
      final data = '$root/a \$HOME 100%';
      await writeFiles('$data/ruddr', {
        'bundle/bin/main': 'server',
        'config/models.yaml': 'models',
        'ruddr.db': 'chats',
      });
      copyExecutable('tool/uninstall.sh', '$data/ruddr/uninstall.sh');
      // What systemd-run does with these, but for the service of its own.
      writeExecutable('$root/bin/systemd-run', r'''
#!/bin/sh
while [ "$1" != /bin/sh ]; do
  case $1 in
    --working-directory=*) cd "${1#*=}" ;;
    --setenv=*) export "${1#*=}" ;;
  esac
  shift
done
exec "$@"
''');

      await uninstallService(
        '$data/ruddr',
        environment: {
          'PATH': '$root/bin:/usr/bin:/bin',
          'HOME': '$root/home',
          'XDG_CONFIG_HOME': '$root/config',
          'XDG_DATA_HOME': data,
        },
      );

      expect(
        [
          for (final kept in Directory('$data/ruddr').listSync())
            kept.path.split('/').last,
        ],
        ['ruddr.db'],
      );
    },
    testOn: 'linux',
  );
}
