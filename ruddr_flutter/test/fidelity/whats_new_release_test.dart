import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_flutter/src/shell/changes_state.dart';

import '../support/captures.dart';
import '../support/motion.dart';
import '../support/phone.dart';
import '../support/release_fixtures.dart';
import 'whats_new_test.dart' show startOnDesktop, startOnPhone;

// Design page 107's What's new and Changes of a release, beside its
// drawings (A411): What's new after an update (`new-a`), its rest open
// (`new-more`) and Changes (`new-all`), and the phone's (`phone-a`,
// `phone-more`, `phone-all`).

/// Page 107's releases, as a device that ran the first two starts on 1.1.0.
Future<KnownChanges> _updated(TargetPlatform platform) => startedAs(
  'b110',
  carries: [...PageReleases.v110, ...PageReleases.v101, ...PageReleases.v100],
  ran: {
    'b101': [...PageReleases.v101, ...PageReleases.v100],
  },
  platform: platform,
);

/// Presses [words] in the sheet, and lets it grow.
Future<void> _press(WidgetTester tester, String words) async {
  await tester.tap(inSheet(words));
  await settle(tester);
}

void main() {
  group('Given a desktop updated from 1.0.1 to 1.1.0, What\'s new showing,', () {
    late KnownChanges changes;

    setUp(() async => changes = await _updated(TargetPlatform.windows));

    testWidgets('when the window is captured in the light theme, '
        'then the capture is the size of a desktop drawing.', (tester) async {
      await startOnDesktop(tester, Brightness.light, changes);

      final size = await captureWindow(tester, 'changes.release.light');

      expect(size, desktopDrawing);
    });

    testWidgets('when the window is captured in the dark theme, '
        'then the capture is the size of a desktop drawing.', (tester) async {
      await startOnDesktop(tester, Brightness.dark, changes);

      final size = await captureWindow(tester, 'changes.release.dark');

      expect(size, desktopDrawing);
    });

    testWidgets(
      'when the rest is opened and the window is captured in the light theme, '
      'then the capture is the size of a desktop drawing.',
      (tester) async {
        await startOnDesktop(tester, Brightness.light, changes);
        await _press(tester, '74 smaller changes');

        final size = await captureWindow(tester, 'changes.release-more.light');

        expect(size, desktopDrawing);
      },
    );

    testWidgets(
      'when the rest is opened and the window is captured in the dark theme, '
      'then the capture is the size of a desktop drawing.',
      (tester) async {
        await startOnDesktop(tester, Brightness.dark, changes);
        await _press(tester, '74 smaller changes');

        final size = await captureWindow(tester, 'changes.release-more.dark');

        expect(size, desktopDrawing);
      },
    );

    testWidgets(
      'when All changes is opened and the window is captured in the light theme, '
      'then the capture is the size of a desktop drawing.',
      (tester) async {
        await startOnDesktop(tester, Brightness.light, changes);
        await _press(tester, 'All changes');

        final size = await captureWindow(tester, 'changes.release-all.light');

        expect(size, desktopDrawing);
      },
    );

    testWidgets(
      'when All changes is opened and the window is captured in the dark theme, '
      'then the capture is the size of a desktop drawing.',
      (tester) async {
        await startOnDesktop(tester, Brightness.dark, changes);
        await _press(tester, 'All changes');

        final size = await captureWindow(tester, 'changes.release-all.dark');

        expect(size, desktopDrawing);
      },
    );
  });

  group('Given a phone updated from 1.0.1 to 1.1.0, What\'s new showing,', () {
    late KnownChanges changes;

    setUp(() async => changes = await _updated(TargetPlatform.android));

    testWidgets('when the screen is captured in the light theme, '
        'then the capture is the size of a phone drawing.', (tester) async {
      await startOnPhone(tester, Brightness.light, changes);

      final size = await captureWindow(tester, 'changes.phone-release.light');

      expect(size, phoneDrawing);
    });

    testWidgets('when the screen is captured in the dark theme, '
        'then the capture is the size of a phone drawing.', (tester) async {
      await startOnPhone(tester, Brightness.dark, changes);

      final size = await captureWindow(tester, 'changes.phone-release.dark');

      expect(size, phoneDrawing);
    });

    testWidgets(
      'when the rest is opened and the screen is captured in the light theme, '
      'then the capture is the size of a phone drawing.',
      (tester) async {
        await startOnPhone(tester, Brightness.light, changes);
        await _press(tester, '75 smaller changes');

        final size = await captureWindow(
          tester,
          'changes.phone-release-more.light',
        );

        expect(size, phoneDrawing);
      },
    );

    testWidgets(
      'when the rest is opened and the screen is captured in the dark theme, '
      'then the capture is the size of a phone drawing.',
      (tester) async {
        await startOnPhone(tester, Brightness.dark, changes);
        await _press(tester, '75 smaller changes');

        final size = await captureWindow(
          tester,
          'changes.phone-release-more.dark',
        );

        expect(size, phoneDrawing);
      },
    );

    testWidgets(
      'when All changes is opened and the screen is captured in the light theme, '
      'then the capture is the size of a phone drawing.',
      (tester) async {
        await startOnPhone(tester, Brightness.light, changes);
        await _press(tester, 'All changes');

        final size = await captureWindow(
          tester,
          'changes.phone-release-all.light',
        );

        expect(size, phoneDrawing);
      },
    );

    testWidgets(
      'when All changes is opened and the screen is captured in the dark theme, '
      'then the capture is the size of a phone drawing.',
      (tester) async {
        await startOnPhone(tester, Brightness.dark, changes);
        await _press(tester, 'All changes');

        final size = await captureWindow(
          tester,
          'changes.phone-release-all.dark',
        );

        expect(size, phoneDrawing);
      },
    );
  });
}
