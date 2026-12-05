import 'dart:convert';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_flutter/src/theme/theme.dart';
import 'package:ruddr_flutter/src/widgets/zoom.dart';

import 'captures.dart';
import 'chromium.dart';
import 'system.dart';

// A capture says where it came from (L302; fidelity/p1 A): beside each
// `<name>.png`, a `<name>.json` with the commit the run stands at, whether
// its tree had changes, the test that drew it, its size, pixel ratio and
// theme, which `ruddr page check` draws its As built at.

/// The record written beside the capture [name] in [folder].
Map<String, Object?> recordOf(Directory folder, String name) =>
    jsonDecode(File('${folder.path}/$name.json').readAsStringSync())
        as Map<String, Object?>;

/// The commit this checkout stands at, as git reads it.
String headCommit() =>
    (Process.runSync('git', ['rev-parse', 'HEAD']).stdout as String).trim();

/// Whether this checkout's tree has changes, as git reads it.
bool treeChanged() =>
    (Process.runSync('git', ['status', '--porcelain']).stdout as String)
        .isNotEmpty;

/// Shows the app's themes, light and dark, following the system's, over
/// nothing but their ground.
Widget themedApp() => MaterialApp(
  theme: AppTheme.light,
  darkTheme: AppTheme.dark,
  home: const Scaffold(),
);

void main() {
  group('Given a run that names a captures folder,', () {
    late Directory folder;

    setUp(() {
      folder = Directory.systemTemp.createTempSync('ruddr-captures-');
      capturesFolder = folder.path;
    });

    tearDown(() {
      capturesFolder = capturesDir;
      folder.deleteSync(recursive: true);
    });

    testWidgets(
      "when a widget test captures the app at 640 by 400 points and 2 pixels a point in the system's light theme as record-light, "
      "then the record beside it holds the run's commit, the test's full name, that size, ratio and theme.",
      (tester) async {
        tester.view.physicalSize = const Size(1280, 800);
        tester.view.devicePixelRatio = 2;
        addTearDown(tester.view.reset);
        setSystemBrightness(tester, Brightness.light);
        await tester.pumpWidget(themedApp());

        await captureWindow(tester, 'record-light');

        expect(recordOf(folder, 'record-light'), {
          'commit': headCommit(),
          'changed': treeChanged(),
          'test':
              'Given a run that names a captures folder, '
              "when a widget test captures the app at 640 by 400 points and 2 pixels a point in the system's light theme as record-light, "
              "then the record beside it holds the run's commit, the test's full name, that size, ratio and theme.",
          'width': 640,
          'height': 400,
          'pixelRatio': 2,
          'theme': 'light',
        });
      },
    );

    testWidgets(
      "when a widget test captures the app at 500 by 300 points and 1 pixel a point in the system's dark theme as record-dark, "
      "then the record beside it holds the run's commit, the test's full name, that size, ratio and theme.",
      (tester) async {
        tester.view.physicalSize = const Size(500, 300);
        tester.view.devicePixelRatio = 1;
        addTearDown(tester.view.reset);
        setSystemBrightness(tester, Brightness.dark);
        await tester.pumpWidget(themedApp());

        await captureWindow(tester, 'record-dark');

        expect(recordOf(folder, 'record-dark'), {
          'commit': headCommit(),
          'changed': treeChanged(),
          'test':
              'Given a run that names a captures folder, '
              "when a widget test captures the app at 500 by 300 points and 1 pixel a point in the system's dark theme as record-dark, "
              "then the record beside it holds the run's commit, the test's full name, that size, ratio and theme.",
          'width': 500,
          'height': 300,
          'pixelRatio': 1,
          'theme': 'dark',
        });
      },
    );

    testWidgets(
      "when a widget test captures the app drawn 1.1 times its points, as a desktop's window draws them, in a window of 1100 by 660 pixels at 1 pixel a point as record-zoomed, "
      'then the record beside it holds the app\'s own points, 1000 by 600, at 1.1 pixels each.',
      (tester) async {
        tester.view.physicalSize = const Size(1100, 660);
        tester.view.devicePixelRatio = 1;
        addTearDown(tester.view.reset);
        setSystemBrightness(tester, Brightness.light);
        await tester.pumpWidget(Zoom(factor: 1.1, child: themedApp()));

        await captureWindow(tester, 'record-zoomed');

        final record = recordOf(folder, 'record-zoomed');
        expect(
          [record['width'], record['height'], record['pixelRatio']],
          [closeTo(1000, 1e-9), closeTo(600, 1e-9), 1.1],
        );
      },
    );

    testWidgets(
      'when a widget test captures, alone, a box of 200 by 100 points in the app drawn 1.1 times its points at 1 pixel a point as record-box, '
      'then the record beside it holds the box\'s 200 by 100 points at 1.1 pixels each.',
      (tester) async {
        tester.view.physicalSize = const Size(800, 600);
        tester.view.devicePixelRatio = 1;
        addTearDown(tester.view.reset);
        setSystemBrightness(tester, Brightness.dark);
        await tester.pumpWidget(
          const Zoom(
            factor: 1.1,
            child: Align(
              alignment: Alignment.topLeft,
              child: ColoredBox(
                key: ValueKey('box'),
                color: Color(0xFF3366FF),
                child: SizedBox(width: 200, height: 100),
              ),
            ),
          ),
        );

        await captureElement(
          tester,
          find.byKey(const ValueKey('box')),
          'record-box',
        );

        final record = recordOf(folder, 'record-box');
        expect(
          [record['width'], record['height'], record['pixelRatio']],
          [closeTo(200, 1e-9), closeTo(100, 1e-9), 1.1],
        );
      },
    );

    test(
      "when a Chromium test captures a light page's corner at 32 by 24 CSS pixels and 2 pixels a CSS pixel as record-page-light, "
      "then the record beside it holds the run's commit, the test's full name, that size, ratio and theme.",
      () async {
        final chromium = await Chromium.start(pixelRatio: 2);
        addTearDown(chromium.close);
        final page = await chromium.show(
          '<!doctype html><body style="background:#336699"></body>',
          size: const Size(64, 48),
        );

        await capturePage(
          page,
          'record-page-light',
          const Rect.fromLTWH(0, 0, 32, 24),
        );

        expect(recordOf(folder, 'record-page-light'), {
          'commit': headCommit(),
          'changed': treeChanged(),
          'test':
              'Given a run that names a captures folder, '
              "when a Chromium test captures a light page's corner at 32 by 24 CSS pixels and 2 pixels a CSS pixel as record-page-light, "
              "then the record beside it holds the run's commit, the test's full name, that size, ratio and theme.",
          'width': 32,
          'height': 24,
          'pixelRatio': 2,
          'theme': 'light',
        });
      },
    );

    test(
      "when a Chromium test captures a dark page's corner at 20 by 10 CSS pixels and 1 pixel a CSS pixel as record-page-dark, "
      "then the record beside it holds the run's commit, the test's full name, that size, ratio and theme.",
      () async {
        final chromium = await Chromium.start(pixelRatio: 1);
        addTearDown(chromium.close);
        final page = await chromium.show(
          '<!doctype html><body style="background:#336699"></body>',
          size: const Size(64, 48),
          dark: true,
        );

        await capturePage(
          page,
          'record-page-dark',
          const Rect.fromLTWH(0, 0, 20, 10),
        );

        expect(recordOf(folder, 'record-page-dark'), {
          'commit': headCommit(),
          'changed': treeChanged(),
          'test':
              'Given a run that names a captures folder, '
              "when a Chromium test captures a dark page's corner at 20 by 10 CSS pixels and 1 pixel a CSS pixel as record-page-dark, "
              "then the record beside it holds the run's commit, the test's full name, that size, ratio and theme.",
          'width': 20,
          'height': 10,
          'pixelRatio': 1,
          'theme': 'dark',
        });
      },
    );
  });
}
