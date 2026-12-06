import 'dart:io';

import 'package:test/test.dart';

import '../hc/support/waits.dart';
import '../support/scratch_files.dart';

/// tool/grok_sdk.sh on a machine with neither flock nor sha256sum, as an
/// older Mac (S308): calls still go one at a time, under a lock that's a
/// link to its holder's pid, which a call frees when that holder is gone,
/// and the SDK's stamp is its lock's SHA-256, as shasum gives it.
void main() {
  group(
    'Given a machine with neither flock nor sha256sum, as an older Mac, and the SDK of Grok\'s reader not installed,',
    () {
      late String root;
      late String package;

      setUpAll(() async {
        root = await newScratch('grok-sdk');
        package = await _machineWithoutFlock(root);
      });

      group(
        'when two calls run together, the second while the first installs,',
        () {
          late List<int> exits;

          setUpAll(() async {
            final first = await _call(root, package);
            await until(() => textAt('$root/logs/npm.log') != null);
            final second = await _call(root, package);
            // The second waits on the lock, or, with none, installs too.
            await until(
              () =>
                  textAt('$root/logs/sleep.log') != null ||
                  textAt('$root/logs/npm.log')!.split('\n').length > 2,
            );
            await File('$root/logs/go').writeAsString('');
            exits = await Future.wait([first.exitCode, second.exitCode]);
          });

          test('then npm installs once.', () {
            expect(textAt('$root/logs/npm.log'), _install);
          });

          test('then both calls end well.', () {
            expect(exits, [0, 0]);
          });

          test('then the SDK\'s stamp is its lock\'s SHA-256.', () {
            expect(
              textAt('$package/grok/node_modules/.ruddr-lock'),
              '${hashOf(_lock)}\n',
            );
          });

          test('then the lock is gone.', () {
            expect(
              FileSystemEntity.typeSync(
                '$package/grok/.install.lock.holder',
                followLinks: false,
              ),
              FileSystemEntityType.notFound,
            );
          });
        },
      );
    },
  );

  group(
    'Given a machine with neither flock nor sha256sum, the SDK of Grok\'s reader not installed, and the lock left by a call that\'s gone,',
    () {
      late String root;
      late String package;

      setUpAll(() async {
        root = await newScratch('grok-sdk');
        package = await _machineWithoutFlock(root);
        final gone = await Process.start('true', const []);
        await gone.exitCode;
        await Link(
          '$package/grok/.install.lock.holder',
        ).create('${gone.pid}');
        await File('$root/logs/go').writeAsString('');
      });

      group('when a call runs,', () {
        late int exit;

        setUpAll(() async {
          exit = await (await _call(root, package)).exitCode;
        });

        test('then npm installs.', () {
          expect(textAt('$root/logs/npm.log'), _install);
        });

        test('then it ends well.', () {
          expect(exit, 0);
        });
      });
    },
  );
}

/// The lock of the SDK Grok's reader runs on.
const _lock = '{"lockfileVersion": 3}\n';

/// npm's install, as npm.log says it.
const _install =
    'ci --prefer-offline --omit=optional --ignore-scripts --no-audit --no-fund\n';

/// A machine in [root] with the tools the script runs, and no others:
/// neither flock nor sha256sum. Its npm, which logs each install in
/// `logs/npm.log`, installs once `logs/go` is there, and its sleep says in
/// `logs/sleep.log` when a call waits on the lock. Returns the package the
/// script is in, with [_lock] its SDK's lock.
Future<String> _machineWithoutFlock(String root) async {
  final package = '$root/ruddr_server';
  await writeFiles(
    package,
    {
      'tool/grok_sdk.sh': await File('tool/grok_sdk.sh').readAsString(),
      'grok/package-lock.json': _lock,
    },
    runnable: {'tool/grok_sdk.sh'},
  );
  await Directory('$root/tools').create();
  for (final tool in [
    'cat',
    'cut',
    'dirname',
    'ln',
    'mkdir',
    'readlink',
    'rm',
    'shasum',
  ]) {
    await Link('$root/tools/$tool').create('/usr/bin/$tool');
  }
  await writeFiles(
    '$root/tools',
    {
      'npm':
          '#!/bin/sh\n'
          'printf "%s\\n" "\$*" >> "\$LOGS/npm.log"\n'
          'while [ ! -e "\$LOGS/go" ]; do /bin/sleep 0.05; done\n'
          'mkdir -p node_modules/@cursor/sdk\n',
      'sleep':
          '#!/bin/sh\n'
          'printf "waited\\n" >> "\$LOGS/sleep.log"\n'
          'exec /bin/sleep 0.05\n',
    },
    runnable: {'npm', 'sleep'},
  );
  await Directory('$root/logs').create();
  return package;
}

/// Starts [package]'s tool/grok_sdk.sh on [root]'s machine.
Future<Process> _call(String root, String package) => Process.start(
  '$package/tool/grok_sdk.sh',
  const [],
  environment: {
    'PATH': '$root/tools',
    'HOME': '$root/home',
    'LOGS': '$root/logs',
  },
  includeParentEnvironment: false,
);
