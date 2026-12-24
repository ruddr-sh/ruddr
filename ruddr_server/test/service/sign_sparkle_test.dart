import 'dart:io';

import 'package:test/test.dart';

import '../support/scratch_files.dart';

/// The Mac app's build phase "Sign Sparkle" (A409;
/// ruddr_flutter/macos/sign_sparkle.sh), run as Xcode runs it once it put
/// the framework in the app, with a codesign that notes what it's asked:
/// Apple notarizes the app only when each program in it is the Developer
/// ID's.
void main() {
  group("Given Sparkle's framework in an app, as Xcode puts it there,", () {
    late String app;

    setUp(() async {
      app = await _appWithSparkle();
    });

    group(
      'when a build signed by "Developer ID Application: Example (ABCDE12345)", with the hardened runtime and --timestamp, signs it,',
      () {
        setUp(() async {
          await _signSparkle(app, {
            'EXPANDED_CODE_SIGN_IDENTITY':
                'Developer ID Application: Example (ABCDE12345)',
            'ENABLE_HARDENED_RUNTIME': 'YES',
            'OTHER_CODE_SIGN_FLAGS': '--timestamp',
          });
        });

        test(
          'then its two programs are signed as the app is, then the framework that holds them.',
          () {
            const as =
                '--force --sign Developer ID Application: Example (ABCDE12345) --options runtime --timestamp';

            expect(
              textAt('$app/codesign-asked'),
              '$as $app/Frameworks/Sparkle.framework/Versions/Current/Autoupdate\n'
              '$as $app/Frameworks/Sparkle.framework/Versions/Current/Updater.app\n'
              '$as $app/Frameworks/Sparkle.framework\n',
            );
          },
        );

        test(
          "then the services for an app in a sandbox, which Ruddr isn't in, are gone.",
          () {
            expect(
              [
                for (final entry in Directory(
                  '$app/Frameworks/Sparkle.framework',
                ).listSync(recursive: true, followLinks: false))
                  if (entry.path.contains('XPCServices')) entry.path,
              ],
              isEmpty,
            );
          },
        );
      },
    );

    test(
      'when a build signed ad hoc, with no hardened runtime, signs it, '
      'then each is signed ad hoc, with nothing more.',
      () async {
        await _signSparkle(app, {
          'EXPANDED_CODE_SIGN_IDENTITY': '-',
          'ENABLE_HARDENED_RUNTIME': 'NO',
          'OTHER_CODE_SIGN_FLAGS': '',
        });

        expect(
          textAt('$app/codesign-asked'),
          '--force --sign - $app/Frameworks/Sparkle.framework/Versions/Current/Autoupdate\n'
          '--force --sign - $app/Frameworks/Sparkle.framework/Versions/Current/Updater.app\n'
          '--force --sign - $app/Frameworks/Sparkle.framework\n',
        );
      },
    );
  });
}

/// A scratch folder with Sparkle's framework in `Frameworks`, laid out as
/// its release is, its programs a line each; and in `tools`, a codesign
/// that notes in `codesign-asked` what it's asked.
Future<String> _appWithSparkle() async {
  final app = await newScratch('sign-sparkle');
  await writeFiles('$app/Frameworks/Sparkle.framework/Versions/B', {
    'Sparkle': 'the library\n',
    'Autoupdate': 'a program\n',
    'Updater.app/Contents/MacOS/Updater': 'a program\n',
    'XPCServices/Installer.xpc/Contents/MacOS/Installer': 'a program\n',
    'XPCServices/Downloader.xpc/Contents/MacOS/Downloader': 'a program\n',
  });
  final framework = '$app/Frameworks/Sparkle.framework';
  await Link('$framework/Versions/Current').create('B');
  for (final name in ['Sparkle', 'Autoupdate', 'Updater.app', 'XPCServices']) {
    await Link('$framework/$name').create('Versions/Current/$name');
  }
  await writeFiles(
    '$app/tools',
    {'codesign': '#!/bin/sh\necho "\$*" >> "$app/codesign-asked"\n'},
    runnable: {'codesign'},
  );
  return app;
}

/// Runs the phase on [app], with Xcode's [signing] settings; it has to end
/// well.
Future<void> _signSparkle(String app, Map<String, String> signing) async {
  final result = await Process.run(
    '../ruddr_flutter/macos/sign_sparkle.sh',
    const [],
    environment: {
      'PATH': '$app/tools:/usr/bin:/bin',
      'TARGET_BUILD_DIR': app,
      'FRAMEWORKS_FOLDER_PATH': 'Frameworks',
      ...signing,
    },
    includeParentEnvironment: false,
  );
  if (result.exitCode != 0) throw StateError('${result.stderr}');
}
