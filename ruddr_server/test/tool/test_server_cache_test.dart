import 'dart:async';
import 'dart:io';

import 'package:test/test.dart';

import '../hc/support/waits.dart';
import 'support/build_project.dart';

void main() {
  late BuildProject project;

  setUp(() async {
    project = await BuildProject.create();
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

  group(
    'Given a server and a fixture of it that servers.dart holds in one program,',
    () {
      setUp(() async {
        await project.source('first');
        await project.servers(fixture: 'with_a_sled', part: 'sled');
      });

      group('when two tests ask for one each,', () {
        late String server;
        late String fixture;

        setUp(() async {
          (server, fixture) = await (
            project.build(target: 'bin/main.dart'),
            project.build(target: 'test/fixtures/with_a_sled.dart'),
          ).wait;
        });

        test('then each runs by its own name.', () async {
          expect(
            [await project.run(server), await project.run(fixture)],
            ['first|sdk-one|main', 'first|sdk-one|with_a_sled'],
          );
        });

        test('then they were compiled once (S821).', () async {
          expect(await project.builds(), ['sdk-one']);
        });
      });
    },
  );

  group(
    'Given a cached server and a fixture of it in one program, no test having started either for two hours but one that starts the fixture now,',
    () {
      setUp(() async {
        await project.source('first');
        await project.servers(fixture: 'with_a_sled', part: 'sled');
        await project.file('bin/other.dart').writeAsString('void main() {}\n');
        await project.build(target: 'bin/main.dart');
        final fixture = await project.build(
          target: 'test/fixtures/with_a_sled.dart',
        );
        final now = DateTime.now();
        await project.noneStartedSince(now.subtract(const Duration(hours: 2)));
        await project.startedAt(fixture, now);
      });

      test(
        'when a test asks for another program, and then one for the server, '
        'then the server isn\'t compiled again.',
        () async {
          await project.build(target: 'bin/other.dart');
          final other = await project.builds();
          await project.build(target: 'bin/main.dart');

          expect(await project.builds(), other);
        },
      );
    },
  );

  group(
    'Given a cached fixture whose own import, a file beside it, then changes,',
    () {
      setUp(() async {
        await project.source('first');
        await project.servers(fixture: 'with_a_sled', part: 'sled');
        await project.build(target: 'test/fixtures/with_a_sled.dart');
        await project
            .file('test/fixtures/sled.dart')
            .writeAsString('const runners = 2;\n');
      });

      test(
        'when another test asks for the fixture, '
        'then it\'s compiled again.',
        () async {
          await project.build(target: 'test/fixtures/with_a_sled.dart');

          expect(await project.builds(), ['sdk-one', 'sdk-one']);
        },
      );
    },
  );
}
