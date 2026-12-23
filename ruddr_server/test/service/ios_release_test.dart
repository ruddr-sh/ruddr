import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:test/test.dart';

import '../hc/support/waits.dart';
import '../support/release_checkout.dart';
import '../support/scratch_files.dart';

/// The iPhone app's release for the App Store (S577;
/// ruddr_flutter/ios/release.sh), run on a scratch checkout with made-up
/// keys, whose flutter and xcrun are stand-ins that say when they ran. On a
/// Mac, its keychain, its profiles and the signatures it checks are real.
/// The user it runs for is made up too, with a scratch home, a login keychain
/// and a list of searched keychains there: nothing of the Mac's own user is
/// read or changed.
void main() {
  group(
    'Given a keys folder with everything but ruddr-push-app-store.mobileprovision,',
    () {
      late String root;

      setUpAll(() async {
        root = await _checkout('ios-release-no-profile', flutter: 'exit 0\n');
        await writeFiles('$root/keys', {
          'apple-distribution.cer': 'made up',
          'apple-distribution.key': 'made up',
          'ruddr-app-store.mobileprovision': 'made up',
          'GoogleService-Info.plist': 'made up',
        });
        await _run('chmod', ['700', '$root/keys']);
      });

      group('when the release runs,', () {
        late ProcessResult released;

        setUpAll(() async {
          released = await _release(root, number: '2388');
        });

        test('then it is refused, naming that profile.', () {
          expect(
            (released.exitCode, released.stderr),
            (
              1,
              'release.sh: $root/keys lacks ruddr-push-app-store.mobileprovision; nothing changed.\n',
            ),
          );
        });

        test('then it made no folder and no build.', () {
          expect(
            (
              Directory('$root/out').existsSync(),
              File('$root/flutter-ran').existsSync(),
            ),
            (false, false),
          );
        });
      });
    },
  );

  group(
    'Given a keys folder whose app-store-connect.properties names the key MADEUP1234, with no AuthKey_MADEUP1234.p8,',
    () {
      late String root;

      setUpAll(() async {
        root = await _checkout('ios-release-no-api-key', flutter: 'exit 0\n');
        await writeFiles('$root/keys', {
          'apple-distribution.cer': 'made up',
          'apple-distribution.key': 'made up',
          'ruddr-app-store.mobileprovision': 'made up',
          'ruddr-push-app-store.mobileprovision': 'made up',
          'GoogleService-Info.plist': 'made up',
          'app-store-connect.properties':
              'keyId=MADEUP1234\nissuerId=made-up-issuer\n',
        });
        await _run('chmod', ['700', '$root/keys']);
      });

      group('when the release runs with --upload,', () {
        late ProcessResult released;

        setUpAll(() async {
          released = await _release(root, number: '2388', upload: true);
        });

        test('then it is refused, naming that key\'s file.', () {
          expect(
            (released.exitCode, released.stderr),
            (
              1,
              'release.sh: $root/keys lacks AuthKey_MADEUP1234.p8; nothing changed.\n',
            ),
          );
        });

        test('then it made no folder and no build.', () {
          expect(
            (
              Directory('$root/out').existsSync(),
              File('$root/flutter-ran').existsSync(),
            ),
            (false, false),
          );
        });
      });
    },
  );

  group('Given a keys folder that others can read,', () {
    late String root;

    setUp(() async {
      root = await _checkout('ios-release-open-keys', flutter: 'exit 0\n');
      await writeFiles('$root/keys', {'apple-distribution.key': 'made up'});
      await _run('chmod', ['755', '$root/keys']);
    });

    test(
      'when the release runs, '
      'then it is refused, saying how to close the folder.',
      () async {
        final released = await _release(root, number: '2388');

        expect(
          (released.exitCode, released.stderr),
          (
            1,
            'release.sh: others can read $root/keys: chmod 700 it; nothing changed.\n',
          ),
        );
      },
    );
  });

  group("Given a checkout whose changelog's newest release is 0.319.3,", () {
    late String root;

    setUpAll(() async {
      root = await _checkout('ios-release-older', flutter: 'exit 0\n');
      await writeFiles('$root/keys', {
        'apple-distribution.cer': 'made up',
        'apple-distribution.key': 'made up',
        'ruddr-app-store.mobileprovision': 'made up',
        'ruddr-push-app-store.mobileprovision': 'made up',
        'GoogleService-Info.plist': 'made up',
      });
      await _run('chmod', ['700', '$root/keys']);
    });

    group('when the release runs for version 1.0.0,', () {
      late ProcessResult released;

      setUpAll(() async {
        released = await _release(root, version: '1.0.0', number: '2388');
      });

      test('then it fails at its changes step, naming both versions.', () {
        expect(
          (released.exitCode, textAt('$root/out/failed')),
          (
            1,
            "changes: the changelog's newest release is 0.319.3, not 1.0.0\n",
          ),
        );
      });

      test('then nothing was built.', () {
        expect(File('$root/flutter-ran').existsSync(), isFalse);
      });
    });
  });

  group(
    'Given a Mac that searches one keychain, login, and a build that fails,',
    () {
      late String root;

      setUpAll(() async {
        root = await _checkout(
          'ios-release-build-fails',
          flutter: 'exit 1\n',
        );
        await _makeKeys('$root/keys');
        await _searchLoginAlone(root);
      });

      group('when the release runs,', () {
        late ProcessResult released;
        late List<String> searched;

        setUpAll(() async {
          released = await _release(root, number: '2388');
          searched = await _searchedKeychains(root);
        });

        test('then it fails at its build step, saying so.', () {
          expect(
            (released.exitCode, textAt('$root/out/failed')),
            (1, 'build: flutter build ipa failed\n'),
          );
        });

        test('then the build could sign with one keychain, not login.', () {
          final [made] = _searchedByTheBuild(root);

          expect(made, isNot('$root/home/login.keychain-db'));
        });

        test('then that keychain is gone.', () {
          final [made] = _searchedByTheBuild(root);

          expect(File(made).existsSync(), isFalse);
        });

        test('then you searched login alone, as it built and after.', () {
          expect(
            (_searchedByYouAtBuild(root).join(), searched.join()),
            ('$root/home/login.keychain-db', '$root/home/login.keychain-db'),
          );
        });

        test('then the two profiles the build signed with are gone.', () {
          final (:folder, :names) = _profilesAtBuild(root);

          expect((names.length, Directory(folder).existsSync()), (2, false));
        });

        test('then Xcode has no profile more of yours.', () {
          expect(Directory('$root/home/$_profiles').existsSync(), isFalse);
        });

        test('then there is neither Ruddr.ipa nor done.', () {
          expect(_handedOut(root), (ipa: false, done: false));
        });
      });
    },
    testOn: 'mac-os',
  );

  group(
    'Given a Mac that searches one keychain, login, and a build that is still running,',
    () {
      late String root;

      setUpAll(() async {
        root = await _checkout(
          'ios-release-stopped',
          flutter: 'echo building\nexec sleep 600\n',
        );
        await _makeKeys('$root/keys');
        await _searchLoginAlone(root);
      });

      group('when the release is stopped with Ctrl+C,', () {
        late int exitCode;
        late List<String> searched;

        setUpAll(() async {
          // A group of its own, as a terminal gives a command, so that
          // Ctrl+C's signal reaches the release and its build, and nothing
          // of this test's.
          final release = await Process.start(
            '/usr/bin/perl',
            [
              '-e',
              r'setpgrp; exec @ARGV',
              '$root/ruddr_flutter/ios/release.sh',
              ..._arguments(root, number: '2388'),
            ],
            environment: _environment(root),
            includeParentEnvironment: false,
          );
          final building = Completer<void>();
          release.stdout
              .transform(utf8.decoder)
              .transform(const LineSplitter())
              .where((line) => line == 'building')
              .listen((_) => building.complete());
          release.stderr.listen((_) {});
          await untilDone(building.future, 'the build to start');
          await _run('kill', ['-INT', '-${release.pid}']);
          exitCode = await untilDone(release.exitCode, 'the release to end');
          searched = await _searchedKeychains(root);
        });

        test('then it fails at its build step, saying it was stopped.', () {
          expect(
            (exitCode, textAt('$root/out/failed')),
            (1, 'build: it was stopped\n'),
          );
        });

        test('then the build could sign with one keychain, not login.', () {
          final [made] = _searchedByTheBuild(root);

          expect(made, isNot('$root/home/login.keychain-db'));
        });

        test('then that keychain is gone.', () {
          final [made] = _searchedByTheBuild(root);

          expect(File(made).existsSync(), isFalse);
        });

        test('then you searched login alone, as it built and after.', () {
          expect(
            (_searchedByYouAtBuild(root).join(), searched.join()),
            ('$root/home/login.keychain-db', '$root/home/login.keychain-db'),
          );
        });

        test('then the two profiles the build signed with are gone.', () {
          final (:folder, :names) = _profilesAtBuild(root);

          expect((names.length, Directory(folder).existsSync()), (2, false));
        });

        test('then Xcode has no profile more of yours.', () {
          expect(Directory('$root/home/$_profiles').existsSync(), isFalse);
        });
      });
    },
    testOn: 'mac-os',
  );

  group(
    'Given a build of the app that is signed as the App Store takes it, and a keychain that cannot be deleted after it,',
    () {
      late String root;
      late String made;

      setUpAll(() async {
        root = await _checkout(
          'ios-release-keychain-stays',
          flutter:
              '${_exports(archs: '-arch arm64', app: (signer: _theCertificate, number: '2388', entitlements: '$_appGroup$_pushAtProduction'), extension: (signer: _theCertificate, number: '2388', entitlements: _appGroup))}'
              'chflags uchg "\$(security list-keychains -d user | tr -d \' "\')"\n',
        );
        await _makeKeys('$root/keys');
        await _searchLoginAlone(root);
      });

      tearDownAll(() async {
        await _run('chflags', ['nouchg', made]);
        await File(made).parent.delete(recursive: true);
      });

      group('when the release runs with --upload,', () {
        late ProcessResult released;

        setUpAll(() async {
          released = await _release(root, number: '2388', upload: true);
          [made] = _searchedByTheBuild(root);
        });

        test('then it fails at its build step, saying what to delete.', () {
          // security names it by its real path, and mktemp by the link /var.
          final folder = File(made).parent.path.replaceFirst('/private', '');

          expect(
            (released.exitCode, textAt('$root/out/failed')),
            (
              1,
              'build: the run\'s keychain may still be there: delete $folder\n',
            ),
          );
        });

        test('then nothing went to Apple.', () {
          expect(File('$root/xcrun-ran').existsSync(), isFalse);
        });

        test('then there is neither Ruddr.ipa nor done.', () {
          expect(_handedOut(root), (ipa: false, done: false));
        });
      });
    },
    testOn: 'mac-os',
  );

  group(
    'Given a build of the app that is signed as the App Store takes it,',
    () {
      late String root;

      setUpAll(() async {
        root = await _checkout(
          'ios-release-ends-well',
          flutter: _exports(
            archs: '-arch arm64',
            app: (
              signer: _theCertificate,
              number: '2388',
              entitlements: '$_appGroup$_pushAtProduction',
            ),
            extension: (
              signer: _theCertificate,
              number: '2388',
              entitlements: _appGroup,
            ),
          ),
        );
        await _makeKeys('$root/keys');
        await _searchLoginAlone(root);
      });

      group('when the release runs without --upload,', () {
        late ProcessResult released;

        setUpAll(() async {
          released = await _release(root, number: '2388');
        });

        test('then it ends well, with Ruddr.ipa and its digest in done.', () {
          final digest = Process.runSync('shasum', [
            '-a',
            '256',
            '$root/out/Ruddr.ipa',
          ]).stdout.toString().split(' ').first;

          expect(
            (
              released.exitCode,
              textAt('$root/out/failed'),
              textAt('$root/out/done'),
            ),
            (0, null, '$digest  Ruddr.ipa\n'),
          );
        });

        test('then nothing went to Apple.', () {
          expect(File('$root/xcrun-ran').existsSync(), isFalse);
        });

        test(
          'then the app was told its version, its number and its commit.',
          () {
            expect(
              textAt('$root/flutter-ran'),
              contains(
                ' --dart-define=RUDDR_VERSION=0.319.3'
                ' --dart-define=RUDDR_BUILD_NUMBER=2388'
                ' --dart-define=RUDDR_BUILD=${headOf(root)}\n',
              ),
            );
          },
        );
      });
    },
    testOn: 'mac-os',
  );

  group(
    'Given a build of the app that is signed as the App Store takes it, and an Apple that takes it,',
    () {
      late String root;

      setUpAll(() async {
        root = await _checkout(
          'ios-release-uploads',
          flutter: _exports(
            archs: '-arch arm64',
            app: (
              signer: _theCertificate,
              number: '2388',
              entitlements: '$_appGroup$_pushAtProduction',
            ),
            extension: (
              signer: _theCertificate,
              number: '2388',
              entitlements: _appGroup,
            ),
          ),
          apple: 'echo \'{"success-message":"No errors uploading"}\'\n',
        );
        await _makeKeys('$root/keys');
        await _searchLoginAlone(root);
      });

      group('when the release runs with --upload,', () {
        late ProcessResult released;

        setUpAll(() async {
          released = await _release(root, number: '2388', upload: true);
        });

        test('then it ends well, with Ruddr.ipa and done.', () {
          expect(
            (released.exitCode, textAt('$root/out/failed'), _handedOut(root)),
            (0, null, (ipa: true, done: true)),
          );
        });

        test('then Apple\'s tool uploaded the app once.', () {
          expect(
            textAt('$root/xcrun-ran'),
            'altool --upload-package $root/out/app/Ruddr.ipa\n',
          );
        });

        test('then it says what Apple answered.', () {
          expect(
            released.stdout,
            contains('{"success-message":"No errors uploading"}\n'),
          );
        });

        test('then apple.json holds what Apple answered.', () {
          expect(
            textAt('$root/out/apple.json'),
            '{"success-message":"No errors uploading"}\n',
          );
        });
      });
    },
    testOn: 'mac-os',
  );

  group(
    'Given a build of the app that is signed as the App Store takes it, and an Apple that refuses it,',
    () {
      late String root;

      setUpAll(() async {
        root = await _checkout(
          'ios-release-refused',
          flutter: _exports(
            archs: '-arch arm64',
            app: (
              signer: _theCertificate,
              number: '2388',
              entitlements: '$_appGroup$_pushAtProduction',
            ),
            extension: (
              signer: _theCertificate,
              number: '2388',
              entitlements: _appGroup,
            ),
          ),
          apple: 'echo \'{"product-errors":[]}\'\nexit 1\n',
        );
        await _makeKeys('$root/keys');
        await _searchLoginAlone(root);
      });

      group('when the release runs with --upload,', () {
        late ProcessResult released;

        setUpAll(() async {
          released = await _release(root, number: '2388', upload: true);
        });

        test(
          'then it fails at its upload step, saying where Apple\'s answer is.',
          () {
            expect(
              (released.exitCode, textAt('$root/out/failed')),
              (
                1,
                'upload: Apple\'s tool exited 1; apple.json and apple.log say why\n',
              ),
            );
          },
        );

        test('then there is neither Ruddr.ipa nor done.', () {
          expect(_handedOut(root), (ipa: false, done: false));
        });
      });
    },
    testOn: 'mac-os',
  );

  group(
    'Given a build whose push extension is not in the App Group,',
    () {
      late String root;

      setUpAll(() async {
        root = await _checkout(
          'ios-release-no-group',
          flutter: _exports(
            archs: '-arch arm64',
            app: (
              signer: _theCertificate,
              number: '2388',
              entitlements: '$_appGroup$_pushAtProduction',
            ),
            extension: (
              signer: _theCertificate,
              number: '2388',
              entitlements: '',
            ),
          ),
        );
        await _makeKeys('$root/keys');
        await _searchLoginAlone(root);
      });

      group('when the release runs with --upload,', () {
        late ProcessResult released;

        setUpAll(() async {
          released = await _release(root, number: '2388', upload: true);
        });

        test('then it fails at its check step, naming the extension.', () {
          expect(
            (released.exitCode, textAt('$root/out/failed')),
            (
              1,
              'check: Runner.app/PlugIns/RuddrPush.appex: not in the App Group group.sh.ruddr.app\n',
            ),
          );
        });

        test('then nothing went to Apple.', () {
          expect(File('$root/xcrun-ran').existsSync(), isFalse);
        });

        test('then there is neither Ruddr.ipa nor done.', () {
          expect(_handedOut(root), (ipa: false, done: false));
        });
      });
    },
    testOn: 'mac-os',
  );

  group(
    'Given a build whose push is at development,',
    () {
      late String root;

      setUpAll(() async {
        root = await _checkout(
          'ios-release-development',
          flutter: _exports(
            archs: '-arch arm64',
            app: (
              signer: _theCertificate,
              number: '2388',
              entitlements:
                  '$_appGroup<key>aps-environment</key><string>development</string>',
            ),
            extension: (
              signer: _theCertificate,
              number: '2388',
              entitlements: _appGroup,
            ),
          ),
        );
        await _makeKeys('$root/keys');
        await _searchLoginAlone(root);
      });

      group('when the release runs with --upload,', () {
        late ProcessResult released;

        setUpAll(() async {
          released = await _release(root, number: '2388', upload: true);
        });

        test('then it fails at its check step, naming the app.', () {
          expect(
            (released.exitCode, textAt('$root/out/failed')),
            (
              1,
              'check: Runner.app: its push is at development, not production\n',
            ),
          );
        });

        test('then nothing went to Apple.', () {
          expect(File('$root/xcrun-ran').existsSync(), isFalse);
        });
      });
    },
    testOn: 'mac-os',
  );

  group(
    'Given a build signed ad hoc, a debugger allowed in the app,',
    () {
      late String root;

      setUp(() async {
        root = await _checkout(
          'ios-release-ad-hoc',
          flutter: _exports(
            archs: '-arch arm64',
            app: (
              signer: '-',
              number: '2388',
              entitlements:
                  '$_appGroup$_pushAtProduction<key>get-task-allow</key><true/>',
            ),
            extension: (
              signer: '-',
              number: '2388',
              entitlements: _appGroup,
            ),
          ),
        );
        await _makeKeys('$root/keys');
        await _searchLoginAlone(root);
      });

      test(
        'when the release runs, '
        'then it fails at its check step, naming the app\'s signer and get-task-allow.',
        () async {
          final released = await _release(root, number: '2388');

          expect(
            (released.exitCode, textAt('$root/out/failed')),
            (
              1,
              'check: Runner.app: not signed by the distribution certificate; get-task-allow\n',
            ),
          );
        },
      );
    },
    testOn: 'mac-os',
  );

  group(
    'Given a build numbered 2387,',
    () {
      late String root;

      setUp(() async {
        root = await _checkout(
          'ios-release-number',
          flutter: _exports(
            archs: '-arch arm64',
            app: (
              signer: _theCertificate,
              number: '2387',
              entitlements: '$_appGroup$_pushAtProduction',
            ),
            extension: (
              signer: _theCertificate,
              number: '2387',
              entitlements: _appGroup,
            ),
          ),
        );
        await _makeKeys('$root/keys');
        await _searchLoginAlone(root);
      });

      test(
        'when the release runs for number 2388, '
        'then it fails at its check step, naming both numbers.',
        () async {
          final released = await _release(root, number: '2388');

          expect(
            (released.exitCode, textAt('$root/out/failed')),
            (1, 'check: Runner.app: its build number is 2387, not 2388\n'),
          );
        },
      );
    },
    testOn: 'mac-os',
  );

  group(
    'Given a build whose push extension alone is numbered 2387, signed ad hoc and open to a debugger,',
    () {
      late String root;

      setUp(() async {
        root = await _checkout(
          'ios-release-extension',
          flutter: _exports(
            archs: '-arch arm64',
            app: (
              signer: _theCertificate,
              number: '2388',
              entitlements: '$_appGroup$_pushAtProduction',
            ),
            extension: (
              signer: '-',
              number: '2387',
              entitlements: '$_appGroup<key>get-task-allow</key><true/>',
            ),
          ),
        );
        await _makeKeys('$root/keys');
        await _searchLoginAlone(root);
      });

      test(
        'when the release runs for number 2388, '
        'then it fails at its check step, naming all three of the extension.',
        () async {
          final released = await _release(root, number: '2388');

          expect(
            (released.exitCode, textAt('$root/out/failed')),
            (
              1,
              'check: Runner.app/PlugIns/RuddrPush.appex: its build number is 2387, not 2388; not signed by the distribution certificate; get-task-allow\n',
            ),
          );
        },
      );
    },
    testOn: 'mac-os',
  );

  group(
    'Given a build whose programs run on Intel too,',
    () {
      late String root;

      setUp(() async {
        root = await _checkout(
          'ios-release-intel',
          flutter: _exports(
            archs: '-arch arm64 -arch x86_64',
            app: (
              signer: _theCertificate,
              number: '2388',
              entitlements: '$_appGroup$_pushAtProduction',
            ),
            extension: (
              signer: _theCertificate,
              number: '2388',
              entitlements: _appGroup,
            ),
          ),
        );
        await _makeKeys('$root/keys');
        await _searchLoginAlone(root);
      });

      test(
        'when the release runs, '
        'then it fails at its check step, naming the first program built for more than arm64.',
        () async {
          final released = await _release(root, number: '2388');

          expect(
            (released.exitCode, textAt('$root/out/failed')),
            (
              1,
              'check: Runner.app/PlugIns/RuddrPush.appex/RuddrPush: built for x86_64 arm64, not arm64 alone\n',
            ),
          );
        },
      );
    },
    testOn: 'mac-os',
  );
}

/// A scratch checkout, named for [prefix], as release.sh reaches it, its
/// changelog's newest release 0.319.3 ([cutRelease]): the iPhone project's
/// scripts as they are here; a flutter that says what it was asked, in
/// `flutter-ran`, with the keychains it searches, those its user does and the
/// profiles it reads, then runs [flutter], a script, in the app's folder;
/// and an xcrun that says what it was asked first, in `xcrun-ran`, then runs
/// [apple].
Future<String> _checkout(
  String prefix, {
  required String flutter,
  String apple = 'exit 1\n',
}) async {
  final root = await Directory(await newScratch(prefix)).resolveSymbolicLinks();
  await writeFiles(
    root,
    {
      for (final path in [
        'ios/release.sh',
        'ios/check_signed.sh',
        'tool/release_steps.sh',
      ])
        'ruddr_flutter/$path': await File(
          '../ruddr_flutter/$path',
        ).readAsString(),
      'tools/flutter':
          '#!/bin/sh\n'
          'echo "\$*" > "$root/flutter-ran"\n'
          'security list-keychains -d user > "$root/searched-by-the-build"\n'
          'env -u CFFIXED_USER_HOME HOME="$root/home" security list-keychains -d user > "$root/searched-by-you"\n'
          'ls -d "\$HOME/$_profiles"/* > "$root/profiles-at-build"\n'
          '$flutter',
      'tools/xcrun':
          '#!/bin/sh\n'
          'echo "\$1 \$2 \$3" >> "$root/xcrun-ran"\n'
          '$apple',
      // What's new, which the build carries, goes here.
      'ruddr_flutter/assets/.keep': '',
      // Where a home keeps its list of searched keychains.
      'home/Library/Preferences/.keep': '',
    },
    runnable: {
      'ruddr_flutter/ios/release.sh',
      'ruddr_flutter/ios/check_signed.sh',
      'tools/flutter',
      'tools/xcrun',
    },
  );
  await File(
    '../ruddr_flutter/ios/AppleWWDRCAG3.cer',
  ).copy('$root/ruddr_flutter/ios/AppleWWDRCAG3.cer');
  await cutRelease(root, version: '0.319.3', tools: '$root/tools');
  return root;
}

/// Where Xcode reads provisioning profiles, in a home.
const _profiles = 'Library/Developer/Xcode/UserData/Provisioning Profiles';

/// Made-up keys in [folder], private, as release.sh takes them: a
/// distribution certificate signed by its own key, a profile each for the
/// app and its extension, of team ABCDE12345, signed by it too, and App
/// Store Connect's.
Future<void> _makeKeys(String folder) async {
  await writeFiles(folder, {
    'certificate.cnf':
        '[req]\n'
        'distinguished_name = name\n'
        'x509_extensions = signing\n'
        'prompt = no\n'
        '[name]\n'
        'CN = Apple Distribution: Made Up (ABCDE12345)\n'
        '[signing]\n'
        'keyUsage = critical, digitalSignature\n'
        'extendedKeyUsage = critical, codeSigning\n',
    'app.plist': _profile('11111111-1111-1111-1111-111111111111'),
    'push.plist': _profile('22222222-2222-2222-2222-222222222222'),
    'GoogleService-Info.plist': 'made up',
    'app-store-connect.properties':
        'keyId=MADEUP1234\nissuerId=made-up-issuer\n',
    'AuthKey_MADEUP1234.p8': 'made up',
  });
  await _run('chmod', ['700', folder]);
  await _run('/usr/bin/openssl', [
    'req', '-x509', '-newkey', 'rsa:2048', '-nodes', '-days', '2', //
    '-config', '$folder/certificate.cnf',
    '-keyout', '$folder/apple-distribution.key',
    '-out', '$folder/certificate.pem',
  ]);
  await _run('/usr/bin/openssl', [
    'x509', '-in', '$folder/certificate.pem', '-outform', 'der', //
    '-out', '$folder/apple-distribution.cer',
  ]);
  for (final (plist, profile) in [
    ('app.plist', 'ruddr-app-store.mobileprovision'),
    ('push.plist', 'ruddr-push-app-store.mobileprovision'),
  ]) {
    await _run('/usr/bin/openssl', [
      'smime', '-sign', '-nodetach', '-binary', '-outform', 'der', //
      '-signer', '$folder/certificate.pem',
      '-inkey', '$folder/apple-distribution.key',
      '-in', '$folder/$plist', '-out', '$folder/$profile',
    ]);
  }
}

/// What a provisioning profile of team ABCDE12345 says of itself.
String _profile(String uuid) => _plist(
  '<key>UUID</key><string>$uuid</string>'
  '<key>TeamIdentifier</key><array><string>ABCDE12345</string></array>',
);

/// A plist holding [entries].
String _plist(String entries) =>
    '<?xml version="1.0" encoding="UTF-8"?>\n'
    '<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">\n'
    '<plist version="1.0"><dict>$entries</dict></plist>\n';

/// Makes [root]'s home one that searches a login keychain of its own, and
/// no other.
Future<void> _searchLoginAlone(String root) async {
  final login = '$root/home/login.keychain-db';
  for (final arguments in [
    ['create-keychain', '-p', 'made up', login],
    ['list-keychains', '-d', 'user', '-s', login],
  ]) {
    await _run(
      'security',
      arguments,
      environment: {'HOME': '$root/home'},
    );
  }
}

/// The keychains [root]'s home searches now.
Future<List<String>> _searchedKeychains(String root) async {
  final listed = await Process.run(
    'security',
    ['list-keychains', '-d', 'user'],
    environment: {'HOME': '$root/home'},
  );
  return _paths(listed.stdout as String);
}

/// The keychains the build searched, those it could sign with.
List<String> _searchedByTheBuild(String root) =>
    _paths(File('$root/searched-by-the-build').readAsStringSync());

/// The keychains [root]'s home searched as the build ran.
List<String> _searchedByYouAtBuild(String root) =>
    _paths(File('$root/searched-by-you').readAsStringSync());

/// The paths security lists, each in quotes on a line of its own.
List<String> _paths(String listed) => [
  for (final line in const LineSplitter().convert(listed))
    line.trim().replaceAll('"', ''),
];

/// The profiles Xcode could read as the build ran, and their folder.
({String folder, List<String> names}) _profilesAtBuild(String root) {
  final files = File('$root/profiles-at-build').readAsLinesSync();
  return (
    folder: File(files.first).parent.path,
    names: [for (final file in files) file.split('/').last],
  );
}

/// Whether [root]'s release handed out the app, and said so.
({bool ipa, bool done}) _handedOut(String root) => (
  ipa: File('$root/out/Ruddr.ipa').existsSync(),
  done: File('$root/out/done').existsSync(),
);

/// The signer release.sh names to Xcode, its own certificate's.
const _theCertificate = r'$FLUTTER_XCODE_CODE_SIGN_IDENTITY';

/// The entitlement of Ruddr's App Group.
const _appGroup =
    '<key>com.apple.security.application-groups</key>'
    '<array><string>group.sh.ruddr.app</string></array>';

/// The entitlement of a push from the App Store's servers.
const _pushAtProduction =
    '<key>aps-environment</key><string>production</string>';

/// How a bundle is numbered and signed: its build number, its signer, and
/// its entitlements' entries.
typedef _Signed = ({String signer, String number, String entitlements});

/// A build that exports Ruddr's ipa where flutter does: the [app] and its push
/// [extension], version 0.319.3, each with a program clang builds for [archs].
String _exports({
  required String archs,
  required _Signed app,
  required _Signed extension,
}) =>
    '''
set -e
mkdir -p build/ios/ipa
cd build/ios
rm -rf Payload
echo 'int main(void) { return 0; }' > main.c
bundle() {
  mkdir -p "\$1"
  cat > "\$1/Info.plist" << PLIST
${_plist('<key>CFBundleIdentifier</key><string>\$2</string>'
    '<key>CFBundleExecutable</key><string>\$3</string>'
    '<key>CFBundleShortVersionString</key><string>0.319.3</string>'
    '<key>CFBundleVersion</key><string>\$4</string>')}PLIST
  /usr/bin/clang $archs main.c -o "\$1/\$3"
}
bundle Payload/Runner.app sh.ruddr.app Runner ${app.number}
bundle Payload/Runner.app/PlugIns/RuddrPush.appex sh.ruddr.app.push RuddrPush ${extension.number}
cat > app.entitlements << 'PLIST'
${_plist(app.entitlements)}PLIST
cat > extension.entitlements << 'PLIST'
${_plist(extension.entitlements)}PLIST
codesign --force --sign "${extension.signer}" --entitlements extension.entitlements \\
  Payload/Runner.app/PlugIns/RuddrPush.appex
codesign --force --sign "${app.signer}" --entitlements app.entitlements \\
  Payload/Runner.app
ditto -c -k --keepParent Payload ipa/ruddr_flutter.ipa
''';

/// release.sh's arguments for [root]: its keys, into `<root>/out`, [version]
/// with build [number].
List<String> _arguments(
  String root, {
  required String number,
  String version = '0.319.3',
}) => [
  '$root/keys',
  '$root/out',
  '--build-name=$version',
  '--build-number=$number',
];

/// Its environment: [root]'s home, and the stand-ins first on PATH.
Map<String, String> _environment(String root) => {
  'PATH': '$root/tools:/usr/bin:/bin:/usr/sbin:/sbin',
  'HOME': '$root/home',
};

/// Runs [root]'s release.sh for [version], build [number].
Future<ProcessResult> _release(
  String root, {
  required String number,
  String version = '0.319.3',
  bool upload = false,
}) => Process.run(
  '$root/ruddr_flutter/ios/release.sh',
  [
    ..._arguments(root, number: number, version: version),
    if (upload) '--upload',
  ],
  environment: _environment(root),
  includeParentEnvironment: false,
);

/// Runs [executable] with [arguments], failing the setup when it fails.
Future<void> _run(
  String executable,
  List<String> arguments, {
  Map<String, String>? environment,
}) async {
  final ran = await Process.run(
    executable,
    arguments,
    environment: environment,
  );
  if (ran.exitCode != 0) {
    throw StateError('$executable ${arguments.join(' ')}: ${ran.stderr}');
  }
}
