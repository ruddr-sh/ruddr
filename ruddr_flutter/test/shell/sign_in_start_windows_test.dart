@TestOn('windows')
library;

import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_flutter/src/shell/sign_in_start.dart';

import '../support/registry.dart' show switchedOff;
import '../support/windows_registry.dart';

// The app's entry as Windows' own registry keeps it (A195), written through
// dart:ffi into a scratch key of the test's own under HKEY_CURRENT_USER,
// never the owner's Run key, and removed after: on Windows alone.

void main() {
  /// The test's scratch key, in place of `Software\Microsoft\Windows\
  /// CurrentVersion`.
  final root = 'Software\\ruddr-tests-a195-$pid';

  tearDownAll(() {
    deleteKey(root);
  });

  group("Given a scratch key's Startup apps switch for Ruddr set off,", () {
    setUpAll(() {
      seedBytes('$root\\Explorer\\StartupApproved\\Run', 'Ruddr', switchedOff);
    });

    group(
      r'when the app at C:\Users\Zoë Ana\AppData\Local\ruddr\ruddr.exe writes its entry there for Debian,',
      () {
        late Object? entry;
        late Object? switched;

        setUpAll(() {
          SignInStart(
            registry: WindowsRegistry(),
            executable: r'C:\Users\Zoë Ana\AppData\Local\ruddr\ruddr.exe',
            root: root,
          ).keep('Debian');
          entry = registryValueOf('$root\\Run', 'Ruddr');
          switched = registryValueOf(
            '$root\\Explorer\\StartupApproved\\Run',
            'Ruddr',
          );
        });

        test('then its Run key holds the entry, its path whole.', () {
          expect(
            entry,
            r'"C:\Users\Zoë Ana\AppData\Local\ruddr\ruddr.exe" --sign-in-start --distro Debian',
          );
        });

        test('then its switch stays off.', () {
          expect(switched, switchedOff);
        });
      },
    );
  });
}
