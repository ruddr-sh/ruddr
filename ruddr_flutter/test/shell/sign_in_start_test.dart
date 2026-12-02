import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_flutter/src/backend/fake_backend.dart';
import 'package:ruddr_flutter/src/shell/sign_in_start.dart';
import 'package:ruddr_flutter/src/shell/wsl.dart';

import '../support/machine.dart';
import '../support/machine_fixtures.dart';
import '../support/registry.dart';
import '../support/wsl.dart';

// The app's entry in Windows' Startup apps (platform.md, *The app sets up
// its own server*; A195): written as its window starts, with its own path
// and the distro its server last named, rewritten as the server names
// another, and its switch there left as you set it. The registry is the
// tests' own, in memory: none writes the owner's Run key.

void main() {
  group(
    r'Given the app installed at C:\Users\you\AppData\Local\ruddr\ruddr.exe,',
    () {
      late MemoryRegistry registry;
      late SignInStart entry;

      setUp(() {
        registry = MemoryRegistry();
        entry = SignInStart(
          registry: registry,
          executable: r'C:\Users\you\AppData\Local\ruddr\ruddr.exe',
        );
      });

      test(
        'when it writes its entry for Debian, the distro its server last named, '
        'then its entry in the Run key runs it with --sign-in-start for Debian.',
        () {
          entry.keep('Debian');

          expect(
            registry.valueOf(runKey, 'Ruddr'),
            r'"C:\Users\you\AppData\Local\ruddr\ruddr.exe" --sign-in-start --distro Debian',
          );
        },
      );

      test(
        'when it writes its entry with no distro its server named yet, '
        "then its entry in the Run key runs it with --sign-in-start for WSL's default.",
        () {
          entry.keep(null);

          expect(
            registry.valueOf(runKey, 'Ruddr'),
            r'"C:\Users\you\AppData\Local\ruddr\ruddr.exe" --sign-in-start',
          );
        },
      );
    },
  );

  group(
    r'Given its entry switched off in Startup apps, naming the app at C:\Users\you\old\ruddr.exe for Ubuntu,',
    () {
      late MemoryRegistry registry;

      setUp(() {
        registry = MemoryRegistry()
          ..seed(
            runKey,
            'Ruddr',
            r'"C:\Users\you\old\ruddr.exe" --sign-in-start --distro Ubuntu',
          )
          ..seed(switchesKey, 'Ruddr', switchedOff);
      });

      group(
        r'when the app, updated to C:\Users\you\new\ruddr.exe, writes its entry for Ubuntu,',
        () {
          setUp(() {
            SignInStart(
              registry: registry,
              executable: r'C:\Users\you\new\ruddr.exe',
            ).keep('Ubuntu');
          });

          test('then its entry runs the app at its new path.', () {
            expect(
              registry.valueOf(runKey, 'Ruddr'),
              r'"C:\Users\you\new\ruddr.exe" --sign-in-start --distro Ubuntu',
            );
          });

          test('then its switch stays off.', () {
            expect(registry.valueOf(switchesKey, 'Ruddr'), switchedOff);
          });
        },
      );
    },
  );

  test('Given a registry that refuses every write, '
      'when the app writes its entry, '
      'then it goes on, with no failure.', () {
    final registry = MemoryRegistry(refuses: true);
    Object? failed;

    try {
      SignInStart(
        registry: registry,
        executable: r'C:\Users\you\AppData\Local\ruddr\ruddr.exe',
      ).keep('Debian');
    } catch (error) {
      failed = error;
    }

    expect(failed, isNull);
  });

  testWidgets(
    r'Given the app at C:\Users\you\AppData\Local\ruddr\ruddr.exe, Debian kept as the distro its server last named, and no entry in the Run key, '
    'when its window starts on Windows, '
    'then its entry runs the app with --sign-in-start for Debian.',
    (tester) async {
      final registry = MemoryRegistry();

      await showDesktop(
        tester,
        FakeBackend(machine: MachinePage.drawn),
        overrides: [
          wslProvider.overrideWithValue(FakeWsl(running: {'Debian'})),
          wslDistroAtStartProvider.overrideWithValue('Debian'),
          signInStartProvider.overrideWithValue(
            SignInStart(
              registry: registry,
              executable: r'C:\Users\you\AppData\Local\ruddr\ruddr.exe',
            ),
          ),
        ],
      );

      expect(
        registry.valueOf(runKey, 'Ruddr'),
        r'"C:\Users\you\AppData\Local\ruddr\ruddr.exe" --sign-in-start --distro Debian',
      );
    },
  );

  group(
    r'Given the window on Windows, the app at C:\Users\you\AppData\Local\ruddr\ruddr.exe, its entry for Ubuntu, kept as the distro its server last named,',
    () {
      late MemoryRegistry registry;
      late FakeBackend backend;

      setUp(() {
        registry = MemoryRegistry()
          ..seed(
            runKey,
            'Ruddr',
            r'"C:\Users\you\AppData\Local\ruddr\ruddr.exe" --sign-in-start --distro Ubuntu',
          );
        backend = FakeBackend(
          machine: MachinePage.drawn.copyWith(wslDistro: 'Debian'),
        );
      });

      testWidgets('when the window reads its machine, naming Debian, '
          'then its entry runs the app for Debian.', (tester) async {
        await showDesktop(
          tester,
          backend,
          overrides: [
            wslProvider.overrideWithValue(FakeWsl(running: {'Debian'})),
            wslFileProvider.overrideWithValue(KeptWsl()),
            wslDistroAtStartProvider.overrideWithValue('Ubuntu'),
            signInStartProvider.overrideWithValue(
              SignInStart(
                registry: registry,
                executable: r'C:\Users\you\AppData\Local\ruddr\ruddr.exe',
              ),
            ),
          ],
        );

        expect(
          registry.valueOf(runKey, 'Ruddr'),
          r'"C:\Users\you\AppData\Local\ruddr\ruddr.exe" --sign-in-start --distro Debian',
        );
      });
    },
  );
}
