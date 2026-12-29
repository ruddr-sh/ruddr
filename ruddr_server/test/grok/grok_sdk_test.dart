import 'dart:async';
import 'dart:io';

import 'package:archive/archive.dart' show ArchiveFile;
import 'package:ruddr_server/src/agents/agent_versions.dart';
import 'package:ruddr_server/src/generated/protocol.dart' show AgentKind;
import 'package:ruddr_server/src/grok/grok_sdk.dart';
import 'package:ruddr_server/src/grok/grok_sdk_here.dart';
import 'package:ruddr_server/src/machine/data_fill.dart';
import 'package:test/test.dart';

import '../chats/support/fake_clock.dart';
import '../chats/support/installed_programs.dart';
import '../hc/support/waits.dart';
import '../support/executables.dart' show writeExecutable;
import '../support/scratch_files.dart';
import 'support/sdk_registry.dart';

/// Cursor's SDK, which Grok's reader runs on, fetched from npm by the server
/// on the machine that has Grok (S575; other-agents.md, grok/p2 B): what a
/// lock names, checked before it's unpacked, whole or not at all, once for
/// each lock. Each against a registry of the test's own on loopback, never
/// npm's.
void main() {
  /// The packages of a lock: the SDK, one it needs, and one of its native
  /// programs, which the lock marks optional.
  final sdkPackage = packed({
    'package.json': '{"name": "@cursor/sdk"}',
    'dist/index.js': 'export const Agent = 1;',
  });
  final zodPackage = packed({'index.js': 'zod'});
  final nativePackage = packed({'bin/agent': 'a program'});

  group(
    'Given a registry with @cursor/sdk, zod and @cursor/sdk-linux-x64, and a lock of the three, the last optional,',
    () {
      late SdkRegistry registry;
      late String root;
      late String lock;

      setUp(() async {
        registry = await SdkRegistry.start()
          ..gives('@cursor/sdk', sdkPackage)
          ..gives('zod', zodPackage)
          ..gives('@cursor/sdk-linux-x64', nativePackage);
        root = await newScratch('grok-sdk');
        lock = registry.locks(
          {
            '@cursor/sdk': sdkPackage,
            'zod': zodPackage,
            '@cursor/sdk-linux-x64': nativePackage,
          },
          optional: {'@cursor/sdk-linux-x64'},
        );
        await writeFiles(root, {'grok/package-lock.json': lock});
      });

      GrokSdk sdk({
        Duration answersWithin = const Duration(seconds: 30),
        FakeClock? clock,
      }) {
        final sdk = GrokSdk(
          lock: '$root/grok/package-lock.json',
          folder: '$root/sdk',
          answersWithin: answersWithin,
          timer: clock?.timer,
          log: printOnFailure,
        );
        addTearDown(sdk.close);
        return sdk;
      }

      /// What the folder holds once the lock's SDK came whole.
      Map<String, String> whole() => {
        for (final MapEntry(key: path, value: text) in {
          'node_modules/@cursor/sdk/package.json': '{"name": "@cursor/sdk"}',
          'node_modules/@cursor/sdk/dist/index.js': 'export const Agent = 1;',
          'node_modules/zod/index.js': 'zod',
          'sdk.mjs': 'export * from \'@cursor/sdk\';\n',
        }.entries)
          '${hashOf(lock)}/$path': text,
      };

      test(
        'when the SDK is asked for, '
        'then @cursor/sdk and zod are fetched once each, never the optional one, into a folder named by the lock\'s hash.',
        () async {
          final at = await sdk().get();

          expect(
            {
              'at': at,
              'asked': registry.asked,
              'files': sdkFilesIn('$root/sdk'),
            },
            {
              'at': '$root/sdk/${hashOf(lock)}',
              'asked': ['@cursor/sdk', 'zod'],
              'files': whole(),
            },
          );
        },
      );

      test(
        'when two readers ask for the SDK at once, '
        'then both get it from one fetch.',
        () async {
          final shared = sdk();

          final (first, second) = await (shared.get(), shared.get()).wait;

          expect(
            {
              'at': [first, second],
              'asked': registry.asked,
            },
            {
              'at': [
                '$root/sdk/${hashOf(lock)}',
                '$root/sdk/${hashOf(lock)}',
              ],
              'asked': ['@cursor/sdk', 'zod'],
            },
          );
        },
      );

      test(
        'when two programs ask for it in the same folder at once, as two test files do, '
        'then both get it from one fetch.',
        () async {
          Future<ProcessResult> program() => Process.run('dart', [
            'run',
            'tool/grok_sdk.dart',
            ...['--lock', '$root/grok/package-lock.json'],
            ...['--into', '$root/sdk'],
          ]);

          final (first, second) = await (program(), program()).wait;

          expect(
            {
              'said': [first.stdout, second.stdout],
              'asked': registry.asked,
            },
            {
              'said': [
                '$root/sdk/${hashOf(lock)}\n',
                '$root/sdk/${hashOf(lock)}\n',
              ],
              'asked': ['@cursor/sdk', 'zod'],
            },
            reason: '${first.stderr}\n${second.stderr}',
          );
        },
      );

      test(
        'when zod\'s bytes aren\'t those the lock\'s integrity names, '
        'then the SDK is refused, saying so, with nothing in its folder.',
        () async {
          registry.gives('zod', packed({'index.js': 'not zod'}));
          final checked = sdk();

          final failed = await failureOf(checked.get);

          expect(
            {
              'failed': failed,
              'kept': '${checked.failure}',
              'files': sdkFilesIn('$root/sdk'),
            },
            {
              'failed':
                  'zod\'s bytes aren\'t those its integrity in the lock names',
              'kept':
                  'zod\'s bytes aren\'t those its integrity in the lock names',
              'files': <String, String>{},
            },
          );
        },
      );

      group('when the connection drops halfway through zod,', () {
        late GrokSdk cut;
        late String? failed;
        late Map<String, String> left;

        setUp(() async {
          registry.cutsOnce('zod');
          cut = sdk();
          failed = await failureOf(cut.get);
          left = sdkFilesIn('$root/sdk');
        });

        test('then the try fails, saying so, with nothing in its folder.', () {
          expect(
            [failed, left],
            [
              startsWith('zod didn\'t come whole from ${registry.authority}: '),
              isEmpty,
            ],
          );
        });

        group('and it\'s asked for again,', () {
          setUp(() => cut.get());

          test('then it comes whole.', () {
            expect(
              [cut.failure, sdkFilesIn('$root/sdk')],
              [null, whole()],
            );
          });
        });
      });

      group('when the registry never answers for @cursor/sdk,', () {
        late GrokSdk silent;
        late String? failed;
        late Map<String, String> left;

        setUp(() async {
          addTearDown(registry.holdsOnce('@cursor/sdk'));
          silent = sdk(answersWithin: const Duration(milliseconds: 300));
          failed = await failureOf(silent.get);
          left = sdkFilesIn('$root/sdk');
        });

        test('then the try fails, saying so, with nothing in its folder.', () {
          expect(
            (failed, left.length),
            (
              '${registry.authority} didn\'t answer for @cursor/sdk within 300 ms',
              0,
            ),
          );
        });
      });

      test(
        'when the server stops halfway through zod, '
        'then nothing is left in its folder.',
        () async {
          addTearDown(registry.holdsOnce('zod'));
          final stopped = sdk();
          final failing = failureOf(stopped.get);
          await until(
            () => registry.asked.contains('zod'),
            what: 'zod to be asked for',
          );

          await stopped.close();
          await failing;

          expect(sdkFilesIn('$root/sdk'), isEmpty);
        },
      );

      test(
        'when a try was killed halfway, leaving its half folder, and the SDK is asked for, '
        'then it comes whole, the half gone.',
        () async {
          await writeFiles('$root/sdk/${hashOf(lock)}.part', {
            'node_modules/zod/index.js': 'zo',
          });

          await sdk().get();

          expect(sdkFilesIn('$root/sdk'), whole());
        },
      );

      group('when the registry answers 503 three times, then gives it,', () {
        late FakeClock clock;
        late GrokSdk retried;
        late List<Duration> pauses;

        setUp(() async {
          clock = FakeClock(DateTime.utc(2026, 12, 22, 9));
          for (var i = 0; i < 3; i++) {
            registry.refusesOnce('@cursor/sdk', 503);
          }
          retried = sdk(clock: clock);
          pauses = [];

          retried.start();
          for (var failures = 1; failures <= 3; failures++) {
            await until(
              () => clock.waiting.isNotEmpty,
              what: 'the next try to wait',
            );
            final next = clock.waiting.single;
            pauses.add(next.difference(clock.now()));
            clock.moveTo(next);
          }
          await until(() => retried.ready != null, what: 'the SDK');
        });

        test('then it comes by itself, asked for four times.', () {
          expect(
            {
              'asked': registry.asked.where((name) => name != 'zod').length,
              'files': sdkFilesIn('$root/sdk'),
            },
            {'asked': 4, 'files': whole()},
          );
        });

        test(
          'then each pause before a try was longer than the one before.',
          () {
            expect(
              [pauses[1] > pauses[0], pauses[2] > pauses[1]],
              [true, true],
            );
          },
        );
      });

      test(
        'when a try failed and a read asks for it before the next, '
        'then it comes at once.',
        () async {
          final clock = FakeClock(DateTime.utc(2026, 12, 22, 9));
          registry.refusesOnce('@cursor/sdk', 503);
          final asked = sdk(clock: clock)..start();
          await until(
            () => clock.waiting.isNotEmpty,
            what: 'the next try to wait',
          );

          await asked.get();

          expect(sdkFilesIn('$root/sdk'), whole());
        },
      );
    },
  );

  group(
    'Given a registry whose zod is as its lock names it, but names a file outside its folder,',
    () {
      late String root;
      late SdkRegistry registry;

      setUp(() async {
        registry = await SdkRegistry.start();
        root = await newScratch('grok-sdk-outside');
      });

      /// Asks for the SDK of a lock of [zod] alone; how it failed, and each
      /// file the scratch folder holds but the lock.
      Future<Map<String, Object?>> fetches(List<int> zod) async {
        registry.gives('zod', zod);
        await writeFiles(root, {
          'grok/package-lock.json': registry.locks({'zod': zod}),
        });
        final sdk = GrokSdk(
          lock: '$root/grok/package-lock.json',
          folder: '$root/sdk',
        );
        addTearDown(sdk.close);
        final failed = await failureOf(sdk.get);
        return {
          'failed': failed,
          'files': sdkFilesIn(
            root,
          ).keys.where((path) => path != 'grok/package-lock.json').toList(),
        };
      }

      test(
        'when that file is package/../../../../outside.js, '
        'then the SDK is refused, naming it, and nothing is written.',
        () async {
          final ran = await fetches(
            packed({'index.js': 'zod', '../../../../outside.js': 'out'}),
          );

          expect(ran, {
            'failed':
                'zod names a path outside its folder, '
                'package/../../../../outside.js',
            'files': <String>[],
          });
        },
      );

      test(
        'when that file is an absolute path\'s, '
        'then the SDK is refused, naming it, and nothing is written.',
        () async {
          final ran = await fetches(
            packed(
              {'index.js': 'zod'},
              also: [ArchiveFile.string('$root/outside.js', 'out')],
            ),
          );

          expect(ran, {
            'failed': 'zod names a path outside its folder, $root/outside.js',
            'files': <String>[],
          });
        },
      );

      test(
        'when it reaches that file by a link, package/away, to the folder above, and package/away/outside.js, '
        'then the SDK is refused, naming the link, and nothing is written.',
        () async {
          final ran = await fetches(
            packed(
              {'index.js': 'zod'},
              also: [
                ArchiveFile.symlink('package/away', '../../../..'),
                ArchiveFile.string('package/away/outside.js', 'out'),
              ],
            ),
          );

          expect(ran, {
            'failed': 'zod holds a link or a device, package/away',
            'files': <String>[],
          });
        },
      );
    },
  );

  group(
    'Given a data folder filled from Ruddr\'s build b1, whose lock names zod 1, and its SDK fetched there,',
    () {
      late SdkRegistry registry;
      late String root;
      late String first;
      late GrokSdk sdk;

      /// The build [name], whose lock names [zod].
      Future<void> build(String name, List<int> zod) => writeFiles(root, {
        '$name/config/changes.json': changesOf(name),
        '$name/grok/reader.mjs': '// $name\n',
        '$name/grok/package-lock.json': registry.locks({'zod': zod}),
      });

      /// Fills the data folder from build [name], as the server it carries
      /// does as it starts.
      Future<void> fill(String name) => DataFill(
        from: '$root/$name',
        to: '$root/data',
        cli: '$root/home/.local/bin/ruddr',
      ).fill();

      GrokSdk server() {
        final sdk = GrokSdk(
          lock: '$root/data/grok/package-lock.json',
          folder: '$root/data/grok-sdk',
          clearsOld: true,
          log: printOnFailure,
        );
        addTearDown(sdk.close);
        return sdk;
      }

      setUp(() async {
        root = await newScratch('grok-sdk-update');
        final zod = packed({'index.js': 'zod 1'});
        registry = await SdkRegistry.start()
          ..gives('zod', zod);
        await build('b1', zod);
        await fill('b1');
        first = await server().get();
        registry.asked.clear();
      });

      test(
        'when b2, whose lock is the same, fills it and its server starts, '
        'then the SDK is here at once, the registry asked for nothing.',
        () async {
          await build('b2', packed({'index.js': 'zod 1'}));
          await fill('b2');

          final sdk = server()..start();

          expect(
            {
              'reader': textAt('$root/data/grok/reader.mjs'),
              'ready': sdk.ready,
              'asked': registry.asked,
            },
            {'reader': '// b2\n', 'ready': first, 'asked': <String>[]},
          );
        },
      );

      group(
        'when b2, whose lock names zod 2, fills it as a session is read, and its SDK is asked for,',
        () {
          late void Function() ended;
          late String second;

          setUp(() async {
            sdk = server();
            ended = sdk.reading(first);
            final zod = packed({'index.js': 'zod 2'});
            registry.gives('zod', zod);
            await build('b2', zod);
            await fill('b2');
            second = await sdk.get();
          });

          test('then its own is fetched, in a folder beside the first.', () {
            expect(
              {
                'asked': registry.asked,
                'second': textAt('$second/node_modules/zod/index.js'),
              },
              {
                'asked': ['zod'],
                'second': 'zod 2',
              },
            );
          });

          test('then the one the session is read by stays.', () {
            expect(textAt('$first/node_modules/zod/index.js'), 'zod 1');
          });

          group('and that session\'s reader ends,', () {
            setUp(() async {
              ended();
              await until(
                () => !Directory(first).existsSync(),
                what: 'the first SDK to go',
              );
            });

            test('then the second alone is left.', () {
              expect(
                {
                  for (final entry in Directory(
                    '$root/data/grok-sdk',
                  ).listSync())
                    if (entry is Directory) entry.path,
                },
                {second},
              );
            });
          });
        },
      );
    },
  );

  group(
    'Given a registry with zod, a lock of it alone, and a machine with no SDK,',
    () {
      late SdkRegistry registry;
      late String root;
      late GrokSdk sdk;
      late InstalledPrograms programs;
      late AgentVersions versions;

      setUp(() async {
        registry = await SdkRegistry.start()
          ..gives('zod', zodPackage);
        root = await newScratch('grok-sdk-machine');
        await writeFiles(root, {
          'grok/package-lock.json': registry.locks({'zod': zodPackage}),
        });
        sdk = GrokSdk(
          lock: '$root/grok/package-lock.json',
          folder: '$root/sdk',
          log: printOnFailure,
        );
        addTearDown(sdk.close);
        programs = InstalledPrograms(
          claude: '2.1.330 (Claude Code)',
          codex: null,
        );
        versions = AgentVersions(run: programs.run);
        addTearDown(versions.close);
      });

      test(
        'when the server starts with Claude Code alone installed, '
        'then the registry is asked for nothing, and nothing is missing.',
        () async {
          sdk.follow(versions, home: '$root/home/.grok');
          await versions.read();

          expect(
            {
              'claude': versions.installed(AgentKind.claude),
              'wanted': sdk.wanted,
              'asked': registry.asked,
              'gap': sdk.gap,
            },
            {
              'claude': '2.1.330',
              'wanted': false,
              'asked': <String>[],
              'gap': null,
            },
          );
        },
      );

      test(
        'when the server starts with Grok\'s Node in its home, '
        'then the SDK comes, asked for by no read.',
        () async {
          writeExecutable(
            '$root/home/.grok/runtime/r1/node/bin/node',
            '#!/bin/sh\n',
          );

          sdk.follow(versions, home: '$root/home/.grok');
          await until(() => sdk.ready != null, what: 'the SDK');

          expect(registry.asked, ['zod']);
        },
      );

      test(
        'when Grok is installed as the server runs, and the versions are read again, '
        'then the SDK comes, asked for by no read.',
        () async {
          sdk.follow(versions, home: '$root/home/.grok');
          await versions.read();
          programs.grok = 'grok 2.0.21';

          await versions.read();
          await until(() => sdk.ready != null, what: 'the SDK');

          expect(registry.asked, ['zod']);
        },
      );

      group('when Grok is here and the SDK is on its way,', () {
        late void Function() letGo;

        setUp(() {
          letGo = registry.holdsOnce('zod');
          addTearDown(letGo);
          sdk.start();
        });

        test('then the machine lacks it, saying it\'s on its way.', () {
          expect(
            (sdk.gap?.what, sdk.gap?.words),
            (
              'cursor-sdk',
              'Grok\'s chats can\'t be read yet: Cursor\'s SDK, which reads them, is on its way from npm.',
            ),
          );
        });

        group('and it came,', () {
          setUp(() async {
            letGo();
            await until(() => sdk.ready != null, what: 'the SDK');
          });

          test('then the machine lacks nothing.', () {
            expect(sdk.gap, isNull);
          });
        });
      });

      test(
        'when Grok is here and the registry answers 503, '
        'then the machine lacks the SDK, saying why and that it\'s tried again.',
        () async {
          registry.refusesOnce('zod', 503);
          sdk.start();
          await until(() => sdk.failure != null, what: 'the try to fail');

          expect(
            (sdk.gap?.what, sdk.gap?.words),
            (
              'cursor-sdk',
              'Grok\'s chats can\'t be read: Cursor\'s SDK, which reads them, didn\'t come from npm: ${registry.authority} answered 503 for zod. Ruddr tries again automatically, and as soon as a Grok chat is read.',
            ),
          );
        },
      );
    },
  );
}
