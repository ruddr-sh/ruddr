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

  group('Given a scratch key with a value in it,', () {
    setUpAll(() {
      WindowsRegistry().write('$root\\Lxss\\InstallStatus', '', 'Feature');
    });

    test('when it is looked for, '
        'then it is there (A465).', () {
      final there = WindowsRegistry().has('$root\\Lxss\\InstallStatus');

      expect(there, isTrue);
    });

    test('when one beside it that nobody made is looked for, '
        "then it isn't there (A465).", () {
      final there = WindowsRegistry().has('$root\\Lxss\\Other');

      expect(there, isFalse);
    });
  });

  test("Given Windows' own services under HKEY_LOCAL_MACHINE, "
      'when the key of its task scheduler is looked for there, '
      'then it is there (A465).', () {
    final there = WindowsRegistry().has(
      r'SYSTEM\CurrentControlSet\Services\Schedule',
      ofMachine: true,
    );

    expect(there, isTrue);
  });
}
