@Tags(['android'])
@Timeout(Duration(minutes: 30))
library;

import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

import '../support/android_builds.dart';

// The Android app's builds for Google Play and the phone (A377), as
// `flutter build apk` and `flutter build appbundle` make them, from a
// scratch upload key made by android/upload_key.sh and a made-up Firebase
// project's json, never yours: `flutter test --tags android --run-skipped
// test/android`. Each when is one Gradle build of this package, for arm64
// alone, its APK or bundle copied out before the next, run by its first
// test (once), as a cold one can outlast a setUpAll. Run them alone in
// their checkout: a `flutter test` or `flutter pub get` beside them writes
// the plugins' registrant again mid-build.

void main() {
  group('Given an upload key made by upload_key.sh, '
      'and a google-services.json with a client for sh.ruddr.app,', () {
    late String scratch;
    late String key;
    late String json;

    setUpAll(() async {
      scratch = (await Directory.systemTemp.createTemp('android.')).path;
      addTearDown(() => Directory(scratch).delete(recursive: true));
      key = '$scratch/key/upload.jks';
      final made = await runUploadKey(
        home: scratch,
        arguments: [key],
        named: null,
      );
      if (made.exit != 0) throw StateError('no key: ${made.output}');
      json = '$scratch/google-services.json';
      File(json).writeAsStringSync(
        jsonEncode({
          'project_info': {
            'project_number': '111122223333',
            'project_id': 'atlas-push',
          },
          'client': [
            {
              'client_info': {
                'mobilesdk_app_id': '1:111122223333:android:atlas0001',
                'android_client_info': {'package_name': 'sh.ruddr.app'},
              },
              'api_key': [
                {'current_key': 'atlas-made-up-key'},
              ],
            },
          ],
        }),
      );
    });

    group('when the release APK is built,', () {
      late Built built;
      late String id;
      late Signer signer;
      late String upload;
      late Map<String, String> firebase;

      setUp(
        once(() async {
          built = await buildAndroid(
            ['apk', '--release'],
            uploadKey: key,
            googleServices: json,
            artifact: 'build/app/outputs/flutter-apk/app-release.apk',
            into: scratch,
          );
          final apk =
              built.artifact ??
              (throw StateError('no APK: ${built.ran.output}'));
          id = await idOf(apk);
          signer = await signerOf(apk);
          upload = await certificateOf(key);
          firebase = await firebaseOf(apk);
        }),
      );

      test(
        'then it builds, with no word of a missing key or a missing push.',
        () {
          expect(built.ran.exit, 0);
          expect(
            built.ran.output,
            allOf(isNot(contains('No upload key')), isNot(contains('no push'))),
          );
        },
      );

      test('then its id is sh.ruddr.app.', () {
        expect(id, 'sh.ruddr.app');
      });

      test("then it is signed with the upload key's certificate.", () {
        expect(signer.sha256, upload);
      });

      test(
        "then it holds the four Firebase resources of the json's client for sh.ruddr.app.",
        () {
          expect(firebase, {
            'google_app_id': '1:111122223333:android:atlas0001',
            'google_api_key': 'atlas-made-up-key',
            'gcm_defaultSenderId': '111122223333',
            'project_id': 'atlas-push',
          });
        },
      );
    });

    group("when the store's bundle is built,", () {
      late Built built;
      late String signer;
      late String upload;

      setUp(
        once(() async {
          built = await buildAndroid(
            ['appbundle', '--release'],
            uploadKey: key,
            googleServices: json,
            artifact: 'build/app/outputs/bundle/release/app-release.aab',
            into: scratch,
          );
          final aab =
              built.artifact ??
              (throw StateError('no bundle: ${built.ran.output}'));
          signer = await bundleSignerOf(aab);
          upload = await certificateOf(key);
        }),
      );

      test("then it is signed with the upload key's certificate.", () {
        expect(signer, upload);
      });
    });
  });

  group('Given no upload key at the path RUDDR_UPLOAD_KEY names, '
      "and a google-services.json whose one client is another app's,", () {
    late String scratch;
    late String key;
    late String json;

    setUpAll(() async {
      scratch = (await Directory.systemTemp.createTemp('android.')).path;
      addTearDown(() => Directory(scratch).delete(recursive: true));
      key = '$scratch/key/upload.jks';
      json = '$scratch/google-services.json';
      File(json).writeAsStringSync(
        jsonEncode({
          'project_info': {
            'project_number': '444455556666',
            'project_id': 'harbor-push',
          },
          'client': [
            {
              'client_info': {
                'mobilesdk_app_id': '1:444455556666:android:harbor01',
                'android_client_info': {'package_name': 'com.example.harbor'},
              },
              'api_key': [
                {'current_key': 'harbor-made-up-key'},
              ],
            },
          ],
        }),
      );
    });

    group('when the release APK is built,', () {
      late Built built;
      late Signer signer;
      late Map<String, String> firebase;

      setUp(
        once(() async {
          built = await buildAndroid(
            ['apk', '--release'],
            uploadKey: key,
            googleServices: json,
            artifact: 'build/app/outputs/flutter-apk/app-release.apk',
            into: scratch,
          );
          final apk =
              built.artifact ??
              (throw StateError('no APK: ${built.ran.output}'));
          signer = await signerOf(apk);
          firebase = await firebaseOf(apk);
        }),
      );

      test('then it builds, saying it is signed with the debug key.', () {
        expect(built.ran.exit, 0);
        expect(
          built.ran.output,
          contains(
            'No upload key at $key, its passwords in '
            '$scratch/key/upload.properties: '
            'this release build is signed with the debug key.',
          ),
        );
      });

      test("then it is signed with the debug key's certificate.", () {
        expect(signer.dn, 'C=US, O=Android, CN=Android Debug');
      });

      test(
        'then it says the json has no client for sh.ruddr.app, so no push.',
        () {
          expect(
            built.ran.output,
            contains(
              '$json has no client for sh.ruddr.app: '
              'this release build has no push.',
            ),
          );
        },
      );

      test('then it holds none of the Firebase resources.', () {
        expect(firebase, isEmpty);
      });
    });

    group("when the store's bundle is built,", () {
      late Built built;

      setUp(
        once(() async {
          built = await buildAndroid(
            ['appbundle', '--release'],
            uploadKey: key,
            googleServices: json,
            artifact: 'build/app/outputs/bundle/release/app-release.aab',
            into: scratch,
          );
        }),
      );

      test(
        'then it fails, saying where the upload key goes, and makes no bundle.',
        () {
          expect((built.ran.exit == 0, built.artifact), (false, null));
          expect(
            built.ran.output,
            contains(
              "Google Play's bundle is signed with the upload key, "
              'and there is none at $key, its passwords in '
              '$scratch/key/upload.properties: '
              'make it with android/upload_key.sh, '
              'or name another with RUDDR_UPLOAD_KEY.',
            ),
          );
        },
      );
    });

    group('when the debug APK is built,', () {
      late Built built;
      late String id;

      setUp(
        once(() async {
          built = await buildAndroid(
            ['apk', '--debug'],
            uploadKey: key,
            googleServices: json,
            artifact: 'build/app/outputs/flutter-apk/app-debug.apk',
            into: scratch,
          );
          final apk =
              built.artifact ??
              (throw StateError('no APK: ${built.ran.output}'));
          id = await idOf(apk);
        }),
      );

      test('then its id is sh.ruddr.app.debug.', () {
        expect(id, 'sh.ruddr.app.debug');
      });
    });

    group('when the profile APK is built,', () {
      late Built built;
      late String id;

      setUp(
        once(() async {
          built = await buildAndroid(
            ['apk', '--profile'],
            uploadKey: key,
            googleServices: json,
            artifact: 'build/app/outputs/flutter-apk/app-profile.apk',
            into: scratch,
          );
          final apk =
              built.artifact ??
              (throw StateError('no APK: ${built.ran.output}'));
          id = await idOf(apk);
        }),
      );

      test(
        'then its id is sh.ruddr.app.debug, as the debug build\'s is (A329).',
        () {
          expect(id, 'sh.ruddr.app.debug');
        },
      );
    });
  });

  group(
    'Given RUDDR_UPLOAD_KEY naming a key by a relative path, keys/atlas.jks,',
    () {
      late String scratch;

      setUpAll(() async {
        scratch = (await Directory.systemTemp.createTemp('android.')).path;
        addTearDown(() => Directory(scratch).delete(recursive: true));
      });

      group('when the release APK is built,', () {
        late Built built;

        setUp(
          once(() async {
            built = await buildAndroid(
              ['apk', '--release'],
              uploadKey: 'keys/atlas.jks',
              googleServices: '$scratch/google-services.json',
              artifact: 'build/app/outputs/flutter-apk/app-release.apk',
              into: scratch,
            );
          }),
        );

        test("then it fails, saying the path isn't whole, and makes no APK.", () {
          expect((built.ran.exit == 0, built.artifact), (false, null));
          expect(
            built.ran.output,
            contains(
              "RUDDR_UPLOAD_KEY names keys/atlas.jks, which isn't a whole path: "
              'name the keystore from /, as android/upload_key.sh takes it.',
            ),
          );
        });
      });
    },
  );
}
