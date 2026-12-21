@Tags(['android'])
@Timeout(Duration(minutes: 3))
library;

import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

import '../support/android_builds.dart';

// The app's id Flutter's own tool takes before the Android app is built
// (A329, A377): an integration test on a fresh checkout stops and
// uninstalls that id as it ends, so it must be the test build's. Read by
// flutter_tools from this SDK's sources, as Flutter reads the Gradle file's
// text: `flutter test --tags android --run-skipped test/android`.

void main() {
  group('Given a copy of the Android project with no APK built,', () {
    late String scratch;

    setUp(() async {
      scratch = (await Directory.systemTemp.createTemp('android-id.')).path;
      addTearDown(() => Directory(scratch).delete(recursive: true));
      copyAndroidProject(to: '$scratch/project');
    });

    test("when Flutter's tool reads the app's id, "
        'then it is the test build\'s, sh.ruddr.app.debug.', () async {
      final read = await idBeforeABuild(
        project: '$scratch/project',
        scratch: scratch,
      );

      expect(read.exit, 0, reason: read.output);
      expect(read.output.trim().split('\n').last, 'id: sh.ruddr.app.debug');
    });
  });
}
