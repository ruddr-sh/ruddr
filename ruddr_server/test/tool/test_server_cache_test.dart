import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:test/test.dart';

import '../hc/support/waits.dart';
import '../support/executables.dart' show writeExecutable;

void main() {
  late _Project project;

  setUp(() async {
    project = await _Project.create();
    addTearDown(project.close);
  });

  group('Given two tests starting from the same sources,', () {
    setUp(() async {
      await project.source('first');
    });

    test(
      'when they request the compiled server together, '
      'then both get the same executable from one successful build.',
      () async {
        final paths = await Future.wait([project.build(), project.build()]);

        expect(paths[0], paths[1]);
        expect(await project.run(paths[0]), 'first|sdk-one');
        expect(await project.builds(), ['sdk-one']);
      },
    );
  });

  group('Given a compiled server whose generated source changes,', () {
    setUp(() async {
      await project.source('first');
      await project.build();
      await project.source('generated-change');
    });

    test(
      'when another test requests its executable, '
      'then it runs the changed generated source.',
      () async {
        final path = await project.build();

        expect(await project.run(path), 'generated-change|sdk-one');
      },
    );
  });

  group(
    'Given a compiled server taking a package from a path beside it, whose source then changes,',
    () {
      setUp(() async {
        await project.source('first');
        await project.pathPackage('package-first');
        await project.build();
        await project.pathPackage('package-second');
      });

      test(
        'when another test requests its executable, '
        'then it runs the package\'s changed source.',
        () async {
          final path = await project.build();

          expect(await project.run(path), 'first+package-second|sdk-one');
        },
      );
    },
  );

  group('Given a server cached by a different Dart SDK,', () {
    setUp(() async {
      await project.source('first');
      await project.build();
    });

    test(
      'when a test requests a build with its selected SDK, '
      'then the executable uses that SDK.',
      () async {
        final path = await project.build(sdk: 'sdk-two');

        expect(await project.run(path), 'first|sdk-two');
      },
    );
  });

  group('Given a test holding its compiled server for a later restart,', () {
    late String first;

    setUp(() async {
      await project.source('first');
      first = await project.build();
    });

    group('when the sources change and another test builds them,', () {
      late bool retained;
      late String current;

      setUp(() async {
        await project.source('second');
        final next = await project.build();
        retained = await File(first).exists();
        current = await project.run(next);
      });

      test('then the earlier test can still start its executable.', () {
        expect(retained, isTrue);
      });

      test('then the later test runs the changed source.', () {
        expect(current, 'second|sdk-one');
      });
    });
  });

  group(
    'Given a cached server and an earlier build no test started for two hours,',
    () {
      late String earlier;

      setUp(() async {
        await project.source('earlier');
        earlier = await project.build();
        await project.source('first');
        await project.build();
        await project.startedAt(
          earlier,
          DateTime.now().subtract(const Duration(hours: 2)),
        );
      });

      test(
        'when another test requests the cached server, '
        'then the earlier build is gone.',
        () async {
          await project.build();

          expect(await File(earlier).exists(), isFalse);
        },
      );
    },
  );

  group(
    'Given a cached server and another request waiting for the build lock,',
    () {
      late Future<String> waiting;

      setUp(() async {
        await project.source('cached');
        await project.build();
        await project.gateLock();
        // The request's sources have no build yet: a request for a cached
        // build gets it without the build lock (S447).
        await project.source('first');
        waiting = project.build();
        await project.atLock();
      });

      test(
        'when the sources change before that request acquires the lock, '
        'then it runs the current source.',
        () async {
          await project.source('second');
          await project.releaseLock();
          final path = await waiting;

          expect(await project.run(path), 'second|sdk-one');
        },
      );
    },
  );

  group('Given a failed compilation that wrote an incomplete bundle,', () {
    late ProcessResult failed;

    setUp(() async {
      await project.source('first');
      await project.file('fail').writeAsString('fail once');
      failed = await project.invoke();
    });

    test(
      'when another test requests the build, '
      'then it gets a complete executable after the failure was reported.',
      () async {
        final path = await project.build();

        expect(failed.exitCode, isNot(0));
        expect(await project.run(path), 'first|sdk-one');
      },
    );
  });

  group('Given a cached server and a build request waiting for the lock,', () {
    late Future<String> waiting;

    setUp(() async {
      await project.source('cached');
      await project.build();
      await project.gateLock();
      // The request's sources have no build yet: a request for a cached
      // build gets it without the build lock (S447).
      await project.source('first');
      waiting = project.build();
      await project.atLock();
    });

    test(
      'when the selected Dart SDK is replaced before the lock is acquired, '
      'then the request runs the newly selected compiler\'s executable.',
      () async {
        // SDK installations can change at a stable path. This compiler's
        // --version and build now both identify sdk-two.
        final compiler = project.file('tools/sdk-one');
        await compiler.writeAsString(
          (await compiler.readAsString()).replaceFirst(
            'sdk = pathlib.Path(sys.argv[0]).name',
            "sdk = 'sdk-two'",
          ),
        );
        await project.releaseLock();
        final path = await waiting;

        expect(await project.run(path), 'first|sdk-two');
      },
    );
  });

  group('Given a compilation that has not yet read the source files,', () {
    late Future<String> building;

    setUp(() async {
      await project.source('first');
      await project.gateCompiler();
      building = project.build();
      await project.atCompiler();
    });

    test(
      'when the source changes during that build and is later restored, '
      'then a later request runs the restored source.',
      () async {
        await project.source('second');
        await project.releaseCompiler();
        await building;
        await project.source('first');
        final path = await project.build();

        expect(await project.run(path), 'first|sdk-one');
      },
    );
  });

  group(
    'Given a cached server and another target\'s build holding the build lock,',
    () {
      setUp(() async {
        await project.source('first');
        await project.file('bin/other.dart').writeAsString('void main() {}\n');
        await project.build();
        await project.gateCompiler();
        final other = project.build(target: 'bin/other.dart');
        addTearDown(() async {
          await project.releaseCompiler();
          await other;
        });
        await project.atCompiler();
      });

      test(
        'when another test requests the cached server, '
        'then it gets it while that build still runs (S447).',
        () async {
          final path = await untilDone(
            project.build(),
            'the cached server while another target builds',
          );

          expect(await project.run(path), 'first|sdk-one');
        },
      );
    },
  );
}

/// A private package plus a compiler double, in a folder of its own beside
/// which a package it takes from a path can go. The real cache script still
/// hashes, locks, publishes and prunes; the compiler records what it read.
class _Project {
  _Project(this.directory);

  final Directory directory;
  final _running = <Process>[];

  File file(String name) => File('${directory.path}/$name');

  static Future<_Project> create() async {
    final root = await Directory.systemTemp.createTemp('cache.');
    final project = _Project(Directory('${root.path}/server'));
    for (final path in ['lib/src/generated', 'bin', 'tool', 'tools']) {
      await Directory(
        '${project.directory.path}/$path',
      ).create(recursive: true);
    }
    await File(
      'tool/test_server.sh',
    ).copy(project.file('tool/test_server.sh').path);
    // The repository's build cache, which the script runs (S486), beside
    // the package as it is in the repository.
    await Directory('${root.path}/tool').create();
    await File(
      '../tool/test_build.sh',
    ).copy('${root.path}/tool/test_build.sh');
    await project.file('bin/main.dart').writeAsString('void main() {}\n');
    await project.file('pubspec.yaml').writeAsString('name: fixture\n');
    await project.file('pubspec.lock').writeAsString('packages: {}\n');
    await project._executable('tools/sdk-one', _compiler);
    await project._executable('tools/sdk-two', _compiler);
    await project._executable('tools/flock', _flock);
    return project;
  }

  Future<void> _executable(String path, String content) async {
    writeExecutable(file(path).path, content);
  }

  Future<void> source(String value) =>
      file('lib/src/generated/marker.dart').writeAsString(value);

  /// Takes the package "package" from the folder beside this one, as the
  /// server takes ruddr_client, its source [value].
  Future<void> pathPackage(String value) async {
    final package = '${directory.parent.path}/package';
    await Directory('$package/lib').create(recursive: true);
    await File('$package/pubspec.yaml').writeAsString('name: package\n');
    await File('$package/lib/marker.dart').writeAsString(value);
    await file('pubspec.lock').writeAsString(_lockTakingPackage);
  }

  /// Runs the script as the tests do, with [target] when given, else with
  /// none, as the app's started_server.dart runs it.
  Future<ProcessResult> invoke({String sdk = 'sdk-one', String? target}) async {
    final process = await Process.start(
      'sh',
      [file('tool/test_server.sh').path, ?target],
      environment: {
        'PATH': '${directory.path}/tools:/usr/bin:/bin',
        'DART_BIN': file('tools/$sdk').path,
        'FIXTURE_ROOT': directory.path,
      },
    );
    _running.add(process);
    final out = process.stdout.transform(utf8.decoder).join();
    final err = process.stderr.transform(utf8.decoder).join();
    final exit = await process.exitCode;
    _running.remove(process);
    return ProcessResult(process.pid, exit, await out, await err);
  }

  Future<String> build({String sdk = 'sdk-one', String? target}) async {
    final result = await invoke(sdk: sdk, target: target);
    if (result.exitCode != 0) throw StateError('${result.stderr}');
    return (result.stdout as String).trim();
  }

  Future<String> run(String executable) async {
    final result = await Process.run(executable, []);
    if (result.exitCode != 0) throw StateError('${result.stderr}');
    return (result.stdout as String).trim();
  }

  Future<List<String>> builds() => file('builds').readAsLines();

  /// Dates the last start of [executable]'s build at [time], in the mark
  /// beside its bundle that every start renews.
  Future<void> startedAt(String executable, DateTime time) => File(
    '${File(executable).parent.parent.parent.path}/used',
  ).setLastModified(time);

  Future<void> gateLock() => file('hold-lock').writeAsString('hold');

  Future<void> atLock() async {
    await _waitFor('at-lock');
  }

  Future<void> _waitFor(String name) async {
    final deadline = DateTime.now().add(hangAfter);
    while (!await file(name).exists()) {
      if (DateTime.now().isAfter(deadline)) {
        throw StateError('The fixture did not reach $name');
      }
      await Future<void>.delayed(const Duration(milliseconds: 5));
    }
  }

  Future<void> releaseLock() async {
    if (await file('hold-lock').exists()) await file('hold-lock').delete();
  }

  Future<void> gateCompiler() => file('hold-compiler').writeAsString('hold');

  Future<void> atCompiler() => _waitFor('at-compiler');

  Future<void> releaseCompiler() async {
    if (await file('hold-compiler').exists()) {
      await file('hold-compiler').delete();
    }
  }

  Future<void> close() async {
    await releaseLock();
    await releaseCompiler();
    for (final process in _running.toList()) {
      process.kill(ProcessSignal.sigkill);
      await process.exitCode;
    }
    await directory.parent.delete(recursive: true);
  }
}

/// The lock of a project taking "package" from the folder beside its own,
/// as `dart pub get` writes it.
const _lockTakingPackage = '''
packages:
  package:
    dependency: "direct main"
    description:
      path: "../package"
      relative: true
    source: path
    version: "0.0.0"
sdks:
  dart: ">=3.12.2 <4.0.0"
''';

const _compiler = r'''#!/usr/bin/python3
import os
import pathlib
import sys
import time

root = pathlib.Path(os.environ['FIXTURE_ROOT'])
sdk = pathlib.Path(sys.argv[0]).name
if sys.argv[1:] == ['--version']:
    print('Dart SDK version: ' + sdk)
    sys.exit(0)

target = sys.argv[sys.argv.index('--target') + 1]
output = pathlib.Path(sys.argv[sys.argv.index('--output') + 1])
executable = output / 'bundle' / 'bin' / pathlib.Path(target).stem
executable.parent.mkdir(parents=True, exist_ok=True)
with (root / 'builds').open('a') as builds:
    builds.write(sdk + '\n')

if (root / 'fail').exists():
    (root / 'fail').unlink()
    executable.write_text('incomplete')
    sys.exit(1)

if (root / 'hold-compiler').exists():
    (root / 'at-compiler').touch()
    while (root / 'hold-compiler').exists():
        time.sleep(0.005)

source = (root / 'lib/src/generated/marker.dart').read_text()
package = root.parent / 'package' / 'lib' / 'marker.dart'
if package.exists():
    source += '+' + package.read_text()
executable.write_text('#!/usr/bin/python3\nprint(' + repr(source + '|' + sdk) + ')\n')
executable.chmod(0o755)
''';

// Observe the request at the build lock's boundary (`flock 9`; the prune
// lock is fd 8) without a timing guess, then delegate to the real lock.
// Only this scratch package sees the wrapper.
const _flock = r'''#!/usr/bin/python3
import os
import pathlib
import sys
import time

root = pathlib.Path(os.environ['FIXTURE_ROOT'])
if sys.argv[1:] == ['9'] and (root / 'hold-lock').exists():
    (root / 'at-lock').touch()
    while (root / 'hold-lock').exists():
        time.sleep(0.005)

os.execv('/usr/bin/flock', ['flock'] + sys.argv[1:])
''';
