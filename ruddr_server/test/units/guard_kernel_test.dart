import 'dart:convert';
import 'dart:io';

import 'package:test/test.dart';

import '../hc/support/waits.dart';
import '../projects/support/folders.dart';
import '../support/executables.dart' show writeExecutable;
import '../support/scratch_files.dart';
import 'support/guard_runs.dart';

/// A guarded `flutter test` whose temporary files are in memory keeps
/// Flutter's kernel there too (S760; guarded-test.sh, `kernel_to_memory`):
/// it starts from the one the tree's last run with its defines used, runs
/// the sources as they are now, and as it ends by itself the tree takes its
/// own only where it has none of its defines or a much smaller one. It
/// reads a settings folder of its own, which stands in for yours, and a run
/// that builds an app, or whose files are on disk, is as before. Each runs
/// this checkout's guard in a scratch folder, over a home and a folder in
/// memory of its own, with a stand-in for Flutter that takes its build
/// folder from its settings, keeps its kernel and reads git's settings as
/// Flutter and git do ([_flutter]).
void main() {
  group(
    'Given the app atlas, never tested yet, Flutter\'s settings with enable-web on, git\'s settings naming harbor, and a folder in memory,',
    () {
      late String folder;
      late String memory;

      setUpAll(() async {
        folder = await newScratch('guard-kernel');
        memory = await scratchFolder('memory');
        await _atlasIn(folder);
        await writeFiles(folder, {
          'home/.config/flutter/settings': '{\n  "enable-web": true\n}\n',
          'home/.config/git/config': 'harbor',
        });
      });

      group('when its `flutter test` of the tide is guarded,', () {
        late GuardRun run;

        setUpAll(() async {
          run = await _guarded(folder, memory, [
            'flutter',
            'test',
            'test/tide_test.dart',
          ]);
          await run.ended;
        });

        test('then Flutter writes its kernel in the folder in memory.', () {
          expect(_said(run, 'kernel'), startsWith('$memory/guarded-test-'));
        });

        test('then Flutter starts from no kernel.', () {
          expect(_said(run, 'started from'), 'none');
        });

        test(
          'then Flutter reads your settings as they are, but for the build folder.',
          () {
            expect(jsonDecode(_said(run, 'settings')!), {
              'enable-web': true,
              'build-dir': startsWith('build/guarded-test-run.'),
            });
          },
        );

        test('then git reads your own settings.', () {
          expect(_said(run, 'git'), 'harbor');
        });

        test(
          'then the run is told where Flutter\'s settings are otherwise.',
          () {
            expect(_said(run, 'otherwise'), '$folder/home/.config/flutter');
          },
        );

        test('then your settings of Flutter stay as they were.', () {
          expect(
            File('$folder/home/.config/flutter/settings').readAsStringSync(),
            '{\n  "enable-web": true\n}\n',
          );
        });

        test('then the tree has that kernel once it ended.', () {
          expect(_kernels(folder), {'app': 'for test/tide_test.dart'});
        });

        test('then the tree\'s build folder holds no link of its own.', () {
          expect(_linksIn('$folder/atlas/build'), isEmpty);
        });

        test('then nothing of it is left in memory.', () {
          expect(
            Directory(memory).listSync(recursive: true).whereType<File>(),
            isEmpty,
          );
        });
      });
    },
  );

  group(
    'Given the app atlas, whose tide is high, with the kernel its last run made for the harbor\'s test,',
    () {
      late String folder;
      late String memory;

      setUp(() async {
        folder = await newScratch('guard-kernel');
        memory = await scratchFolder('memory');
        await _atlasIn(folder);
        await writeFiles(folder, {'atlas/lib/tide.dart': 'high'});
        final last = await _guarded(folder, memory, [
          'flutter',
          'test',
          'test/harbor_test.dart',
        ]);
        await last.ended;
      });

      test(
        'when its `flutter test` of the tide is guarded, '
        'then Flutter starts from the harbor\'s kernel, which the tree still has.',
        () async {
          final run = await _guarded(folder, memory, [
            'flutter',
            'test',
            'test/tide_test.dart',
          ]);
          await run.ended;

          expect(
            [_said(run, 'started from'), _kernels(folder)],
            [
              'for test/harbor_test.dart',
              {'app': 'for test/harbor_test.dart'},
            ],
          );
        },
      );

      test(
        'when its tide is low from then on and its `flutter test` of the tide is guarded, '
        'then the test runs on the low tide.',
        () async {
          await writeFiles(folder, {'atlas/lib/tide.dart': 'low'});
          final run = await _guarded(folder, memory, [
            'flutter',
            'test',
            'test/tide_test.dart',
          ]);
          await run.ended;

          expect(_said(run, 'tide'), 'low');
        },
      );

      test(
        'when its `flutter test` of the whole app, whose kernel is ten times as big, is guarded, '
        'then the tree has that kernel in the harbor\'s place.',
        () async {
          final run = await _guarded(folder, memory, [
            'flutter',
            'test',
            'test/whole_app_test.dart',
          ]);
          await run.ended;

          expect(_kernels(folder), {'app': 'for test/whole_app_test.dart'});
        },
      );
    },
  );

  group(
    'Given the app atlas, tested with no defines, then with `--dart-define captures`, then with `--dart-define=beta`,',
    () {
      late String folder;
      late String memory;

      setUp(() async {
        folder = await newScratch('guard-kernel');
        memory = await scratchFolder('memory');
        await _atlasIn(folder);
        final plain = await _guarded(folder, memory, [
          'flutter',
          'test',
          'test/harbor_test.dart',
        ]);
        await plain.ended;
        final captures = await _guarded(folder, memory, [
          'flutter',
          'test',
          '--dart-define',
          'captures',
          'test/light_test.dart',
        ]);
        await captures.ended;
        final beta = await _guarded(folder, memory, [
          'flutter',
          'test',
          '--dart-define=beta',
          'test/quay_test.dart',
        ]);
        await beta.ended;
      });

      test(
        'when its `flutter test` with no defines is guarded, '
        'then Flutter starts from the kernel of its run with none.',
        () async {
          final run = await _guarded(folder, memory, [
            'flutter',
            'test',
            'test/tide_test.dart',
          ]);
          await run.ended;

          expect(_said(run, 'started from'), 'for test/harbor_test.dart');
        },
      );

      test(
        'when its `flutter test` with `--dart-define captures` is guarded, '
        'then Flutter starts from the kernel of its run with those.',
        () async {
          final run = await _guarded(folder, memory, [
            'flutter',
            'test',
            '--dart-define',
            'captures',
            'test/tide_test.dart',
          ]);
          await run.ended;

          expect(_said(run, 'started from'), 'for test/light_test.dart');
        },
      );

      test(
        'when its `flutter test` with `--dart-define=nightly`, never tested, is guarded, '
        'then Flutter starts from no kernel, and the tree has one for each.',
        () async {
          final run = await _guarded(folder, memory, [
            'flutter',
            'test',
            '--dart-define=nightly',
            'test/tide_test.dart',
          ]);
          await run.ended;

          expect(
            [_said(run, 'started from'), _kernels(folder)],
            [
              'none',
              {
                'app': 'for test/harbor_test.dart',
                'captures': 'for test/light_test.dart',
                'beta': 'for test/quay_test.dart',
                'nightly': 'for test/tide_test.dart',
              },
            ],
          );
        },
      );
    },
  );

  group(
    'Given a clean checkout of the app atlas, and a Flutter that writes the tests\' assets where they read them, in the project\'s build folder, as 3.44 does,',
    () {
      late String folder;

      setUp(() async {
        folder = await newScratch('guard-kernel');
        await _atlasIn(folder, assetsIn: 'build');
        await writeFiles(folder, {'atlas/assets/chart': 'the harbor\'s'});
      });

      test('when its `flutter test` is guarded with its files in memory, '
          'then the test reads the app\'s chart.', () async {
        final run = await _guarded(folder, await scratchFolder('memory'), [
          'flutter',
          'test',
          'test/tide_test.dart',
        ]);
        await run.ended;

        expect(_said(run, 'chart'), 'the harbor\'s');
      });

      test('when its `flutter test` is guarded with its files on disk, '
          'then the test reads the app\'s chart.', () async {
        final run = await _guarded(
          folder,
          await scratchFolder('memory'),
          ['flutter', 'test', 'test/tide_test.dart'],
          temporary: await newScratch(
            'guard-kernel',
            parent: Directory('/var/tmp'),
          ),
        );
        await run.ended;

        expect(_said(run, 'chart'), 'the harbor\'s');
      });
    },
  );

  group(
    'Given a clean checkout of the app atlas, and a Flutter that writes the tests\' assets in the build folder of its settings, though they read them in the project\'s, as 3.50 does,',
    () {
      late String folder;

      setUp(() async {
        folder = await newScratch('guard-kernel');
        await _atlasIn(folder, assetsIn: r'$build');
        await writeFiles(folder, {'atlas/assets/chart': 'the harbor\'s'});
      });

      test('when its `flutter test` is guarded with its files in memory, '
          'then the test reads the app\'s chart.', () async {
        final run = await _guarded(folder, await scratchFolder('memory'), [
          'flutter',
          'test',
          'test/tide_test.dart',
        ]);
        await run.ended;

        expect(_said(run, 'chart'), 'the harbor\'s');
      });

      test('when its `flutter test` is guarded with its files on disk, '
          'then the test reads the app\'s chart.', () async {
        final run = await _guarded(
          folder,
          await scratchFolder('memory'),
          ['flutter', 'test', 'test/tide_test.dart'],
          temporary: await newScratch(
            'guard-kernel',
            parent: Directory('/var/tmp'),
          ),
        );
        await run.ended;

        expect(_said(run, 'chart'), 'the harbor\'s');
      });
    },
  );

  test(
    'Given the app atlas, whose build folder holds the links of a run whose guard was killed outright, '
    'when its `flutter test` is guarded, '
    'then they are gone.',
    () async {
      final folder = await newScratch('guard-kernel');
      final memory = await scratchFolder('memory');
      await _atlasIn(folder);
      final ended = await Process.run('true', []);
      final gone = 'guarded-test-run.${ended.pid}.aBc123';
      await Link('$folder/atlas/build/$gone').create('.', recursive: true);
      await Link(
        '$folder/atlas/build/test_cache/build/$gone',
      ).create('$memory/$gone/build', recursive: true);

      final run = await _guarded(folder, memory, [
        'flutter',
        'test',
        'test/tide_test.dart',
      ]);
      await run.ended;

      expect(_linksIn('$folder/atlas/build'), isEmpty);
    },
  );

  group('Given the app atlas, never tested yet,', () {
    late String folder;
    late String memory;

    setUp(() async {
      folder = await newScratch('guard-kernel');
      memory = await scratchFolder('memory');
      await _atlasIn(folder);
    });

    test('when a `flutter test` whose test fails is guarded, '
        'then it fails, and the tree has its kernel.', () async {
      final run = await _guarded(folder, memory, [
        'flutter',
        'test',
        'test/failing_test.dart',
      ]);
      final exit = await run.ended;

      expect(
        [exit, _kernels(folder)],
        [
          1,
          {'app': 'for test/failing_test.dart'},
        ],
      );
    });

    test('when its guard is stopped once its `flutter test` made a kernel, '
        'then the tree has none.', () async {
      final run = await _guarded(folder, memory, [
        'flutter',
        'test',
        'test/endless_test.dart',
      ]);
      await until(
        () => File(run.log).existsSync() && _said(run, 'kernel') != null,
        what: 'the kernel of the endless test',
      );
      await run.stop();

      expect(_kernels(folder), <String, String>{});
    });

    test('when its `flutter build` is guarded, '
        'then the app is in the tree\'s build folder.', () async {
      final run = await _guarded(folder, memory, ['flutter', 'build', 'apk']);
      await run.ended;

      expect(_said(run, 'app'), '$folder/atlas/build/app.apk');
    });

    test(
      'when its `flutter test` on an emulator is guarded, '
      'then Flutter writes its kernel in the tree\'s build folder.',
      () async {
        final run = await _guarded(folder, memory, [
          'flutter',
          'test',
          '-d',
          'emulator-5554',
          'test/tide_test.dart',
        ]);
        await run.ended;

        expect(_said(run, 'kernel'), startsWith('$folder/atlas/build/'));
      },
    );

    test(
      'when its `flutter test` of an integration test is guarded, '
      'then Flutter writes its kernel in the tree\'s build folder.',
      () async {
        final run = await _guarded(folder, memory, [
          'flutter',
          'test',
          'integration_test/tide_test.dart',
        ]);
        await run.ended;

        expect(_said(run, 'kernel'), startsWith('$folder/atlas/build/'));
      },
    );

    test(
      'when its `flutter test` is guarded with its temporary files on disk, '
      'then Flutter writes its kernel in the tree\'s build folder.',
      () async {
        final disk = await Directory('/var/tmp').createTemp('guard-kernel.');
        addTearDown(() => disk.delete(recursive: true));

        final run = await _guarded(folder, memory, [
          'flutter',
          'test',
          'test/tide_test.dart',
        ], temporary: disk.path);
        await run.ended;

        expect(_said(run, 'kernel'), startsWith('$folder/atlas/build/'));
      },
    );
  });
}

/// Makes [folder]'s app, `atlas`, a home, `home`, with no settings, and the
/// stand-in for Flutter, on a PATH of its own, `bin`, which writes a test's
/// assets in [assetsIn], a folder of the project's as its script names it.
Future<void> _atlasIn(String folder, {String assetsIn = 'build'}) async {
  for (final made in ['atlas', 'home/.config', 'bin']) {
    await Directory('$folder/$made').create(recursive: true);
  }
  writeExecutable(
    '$folder/bin/flutter',
    _flutter.replaceAll('ASSETS_IN', assetsIn),
  );
}

/// Guards [command], at once, in [folder]'s app, with [folder]'s home, no
/// XDG_CONFIG_HOME, and its temporary files in [memory], or in [temporary]
/// when it's given.
Future<GuardRun> _guarded(
  String folder,
  String memory,
  List<String> command, {
  String temporary = '',
}) => GuardRun.start(
  folder,
  {
    'GUARD_PROFILE': 'small',
    'MAX_MEMORY': '256M',
    'MAX_CPUS': '1',
    'GUARD_WAIT': '0',
    'MIN_AVAILABLE_MB': '0',
    'MIN_DISK_MB': '0',
    'SAMPLE_SECONDS': '1',
    'GUARD_MEMORY': memory,
    'GUARD_TMP_ROOT': temporary,
    'HOME': '$folder/home',
    'XDG_CONFIG_HOME': '',
  },
  command,
  at: '$folder/atlas',
  path: '$folder/bin:${Platform.environment['PATH']}',
);

/// What [run]'s stand-in for Flutter said of [what], after `<what>: `.
String? _said(GuardRun run, String what) {
  for (final line in run.logLines) {
    if (line.startsWith('$what: ')) return line.substring(what.length + 2);
  }
  return null;
}

/// The kernels [folder]'s app keeps in its tree, each by its defines, with
/// the test it was compiled for.
Map<String, String> _kernels(String folder) {
  final kept = Directory('$folder/atlas/build/test_cache/build');
  return {
    if (kept.existsSync())
      for (final kernel in kept.listSync().whereType<File>())
        kernel.uri.pathSegments.last.replaceFirst('.cache.dill.track.dill', ''):
            kernel.readAsLinesSync().first,
  };
}

/// The links in [folder], in every folder of it.
List<String> _linksIn(String folder) => [
  for (final entry in Directory(
    folder,
  ).listSync(recursive: true, followLinks: false))
    if (entry is Link) entry.path,
];

/// Flutter as far as its build folder goes, by its 3.44 tool and its
/// compiler: it takes its settings from XDG_CONFIG_HOME, else from
/// ~/.config/flutter, and its build folder from their `build-dir`, relative
/// to the project, else `build`. A test's kernel is there, in
/// `test_cache/<build folder>`, named by its defines, `app` with none; it
/// holds the test it was compiled for and the app's tide, and a whole app's
/// is ten times as big. The compiler loads the kernel by its path made
/// short, but compares the sources only where it finds it by the path as it
/// is, else it runs the kernel's own; Flutter makes that path's folders as
/// it writes a kernel, never before. It writes the test's assets anew, in
/// [_atlasIn]'s folder, and the test reads its chart in `build` whatever the
/// settings say, as each Flutter's test does. A build makes `app.apk` in the build
/// folder. It says what it read and wrote, the tide its test ran on, and
/// what git would read. A test named failing fails, and one named endless
/// goes on till it's stopped.
const _flutter = r'''
#!/bin/bash
settings=${XDG_CONFIG_HOME:-$HOME/.config/flutter}/settings
build=$(sed -n 's/.*"build-dir": *"\([^"]*\)".*/\1/p' "$settings" 2>/dev/null)
build=${build:-build}
echo "settings: $(tr '\n' ' ' < "$settings" 2>/dev/null)"
echo "git: $(cat "${XDG_CONFIG_HOME:-$HOME/.config}/git/config" 2>/dev/null)"
echo "otherwise: $GUARD_FLUTTER_SETTINGS"
if [ "$1" = build ]; then
  mkdir -p "$PWD/$build" && echo app > "$PWD/$build/app.apk"
  echo "app: $(realpath "$PWD/$build/app.apk")"
  exit
fi
name=app
before=
for word; do
  case $before$word in --dart-define*) name=${word#--dart-define=} ;; esac
  case $word in *.dart) test=$word ;; esac
  before=
  [ "$word" = --dart-define ] && before=$word
done
kernel=$PWD/$build/test_cache/$build/$name.cache.dill.track.dill
short=$(realpath -ms "$kernel")
tide=$(cat lib/tide.dart 2>/dev/null)
echo "started from: $(head -1 "$short" 2>/dev/null || echo none)"
if [ -e "$short" ] && ! [ -e "$kernel" ]; then tide=$(sed -n 2p "$short"); fi
echo "tide: $tide"
mkdir -p "$PWD/$build/test_cache"
mkdir -p "$PWD/$build/test_cache/$build"
size=1000
case $test in *whole_app*) size=10000 ;; esac
printf 'for %s\n%s\n%*s\n' "$test" "$tide" "$size" '' > "$kernel"
echo "kernel: $(realpath "$kernel")"
rm -rf "$PWD/ASSETS_IN/unit_test_assets"
mkdir -p "$PWD/ASSETS_IN/unit_test_assets"
cp assets/* "$PWD/ASSETS_IN/unit_test_assets/" 2>/dev/null
echo "chart: $(cat build/unit_test_assets/chart 2>/dev/null)"
case $test in
  *failing*) exit 1 ;;
  *endless*) exec tail -f /dev/null ;;
esac
''';
