@Tags(['here'])
library;

import 'dart:io';

import 'package:test/test.dart';

import '../support/scratch_files.dart';
import 'support/sdk_registry.dart';

/// Cursor's SDK fetched onto a disk that fills (S575): the tool, which
/// fetches as the server does, in a mount namespace of its own, whose
/// folder is a disk as small as the test makes it.
void main() {
  group(
    'Given a lock of zod, 400 KB unpacked, and a folder on a disk of 2 MB with 200 KB free,',
    () {
      late String root;
      late SdkRegistry registry;

      setUpAll(() async {
        root = await newScratch('grok-sdk-disk');
        final zod = packed({
          'one.js': 'a' * 100000,
          'two.js': 'b' * 100000,
          'three.js': 'c' * 200000,
        });
        registry = await SdkRegistry.start()
          ..gives('zod', zod);
        await writeFiles(root, {
          'grok/package-lock.json': registry.locks({'zod': zod}),
        });
        await Directory('$root/sdk').create();
      });

      group(
        'when it\'s fetched, then again once the disk has room,',
        () {
          late List<String> said;

          setUpAll(() async {
            // A file fills the disk but 200 KB, and goes before the second.
            const script = r'''
mount -t tmpfs -o size=2m tmpfs "$ROOT/sdk" || exit 70
head -c 1800K /dev/zero > "$ROOT/sdk/.filler"
fetch() {
  dart run tool/grok_sdk.dart --lock "$ROOT/grok/package-lock.json" --into "$ROOT/sdk" 2>&1 >/dev/null |
    grep "didn't come"
}
files() { echo "files: $(cd "$ROOT/sdk" && find . -type f ! -name '.*' -printf '%f\n' | sort | tr '\n' ' ')"; }
fetch
files
rm "$ROOT/sdk/.filler"
fetch
files
''';
            final ran = await Process.run(
              'unshare',
              ['-Urm', 'bash', '-c', script],
              environment: {'ROOT': root},
            );
            if (ran.exitCode != 0) {
              throw StateError('${ran.exitCode}: ${ran.stderr}${ran.stdout}');
            }
            said = [
              for (final line in (ran.stdout as String).trim().split('\n'))
                line.trim(),
            ];
          });

          test(
            'then the first says the disk is full and leaves nothing, and the second brings it whole.',
            () {
              expect(said, [
                allOf(
                  startsWith('Cursor\'s SDK didn\'t come: '),
                  endsWith('No space left on device'),
                ),
                'files:',
                'files: one.js sdk.mjs three.js two.js',
              ]);
            },
          );
        },
      );
    },
  );
}
