import 'dart:convert';
import 'dart:io';

import 'package:flutter_riverpod/misc.dart' show Override;
import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_flutter/src/backend/fake_backend.dart';
import 'package:ruddr_flutter/src/model/change.dart';
import 'package:ruddr_flutter/src/shell/goes_on_closed.dart' show renewsAfter;
import 'package:ruddr_flutter/src/shell/handed_view.dart';
import 'package:ruddr_flutter/src/shell/next_versions.dart';
import 'package:ruddr_flutter/src/shell/reopen.dart';
import 'package:ruddr_flutter/src/shell/whats_new.dart';
import 'package:ruddr_flutter/src/shell/windows_store.dart';
import 'package:ruddr_flutter/src/theme/motion.dart';

import '../support/app.dart';
import '../support/captures.dart' show setDesktopDrawingSize;
import '../support/clock_icon.dart';
import '../support/fixtures.dart';
import '../support/handed_view.dart' show FakeHandedView, letItRest;
import '../support/local_servers.dart' show reachLoopback;
import '../support/motion.dart';
import '../support/release_fixtures.dart';
import '../support/threads.dart' show restOn;
import '../support/windows_store.dart';

// Ruddr's next versions from the Microsoft Store (A456; platform.md, *How
// people get it*): "Ruddr asks the Store for it and downloads it by itself,
// then Reopen turns gold, as on the others."

/// Finds Reopen, which shows only while it's gold.
final reopen = find.byType(ReopenButton);

/// Starts the window of the app of version [running], as the Store
/// installed it, which asks the Store for its next one from now on. No
/// release's file is in reach, as in any widget test.
Future<void> startFromStore(
  WidgetTester tester, {
  required String running,
  FakeBackend? backend,
  FakeFrame? frame,
  FakeHandedView? handed,
  List<Override> overrides = const [],
}) async {
  final install = StoreInstall(running: running)..lookFromNow();
  setDesktopDrawingSize(tester);
  await pumpApp(
    tester,
    backend: backend,
    frame: frame ?? FakeFrame(),
    overrides: [
      ownBuildProvider.overrideWithValue('b100'),
      handedViewProvider.overrideWithValue(handed),
      installProvider.overrideWith((ref) {
        ref.onDispose(install.close);
        return install;
      }),
      ...overrides,
    ],
  );
}

/// Rests the pointer on Reopen until its tip has opened, when it has one.
Future<void> restOnReopen(WidgetTester tester) async {
  await restOn(tester, reopen);
  await tester.pump(Motion.hoverDelay);
  await settle(tester);
}

/// The app of version [running], as the Store installed it, with no window,
/// once Reopen could open what the Store has for it. Its releases' files are
/// at [releases].
Future<StoreInstall> downloaded(
  WidgetTester tester, {
  required String running,
  required String releases,
}) async {
  final install = StoreInstall(running: running, releases: releases)
    ..lookFromNow();
  await tester.pump(StoreInstall.opensAgainAfter);
  install.close();
  return install;
}

/// Lets the app run until Windows would open it again after an update.
Future<void> runLongEnough(WidgetTester tester) async {
  await tester.pump(StoreInstall.opensAgainAfter);
  await settle(tester);
}

/// Serves [releases] as the newest release's `latest.json`, until the test
/// ends, and gives the address of its files.
Future<String> serveNewest(List<Baked> releases) async {
  reachLoopback();
  final server = await HttpServer.bind(InternetAddress.loopbackIPv4, 0);
  addTearDown(() => server.close(force: true));
  server.listen((request) async {
    if (request.uri.path == '/latest.json') {
      request.response.write(
        jsonEncode({
          'version': releases.first['version'],
          'build': 'b900',
          'buildNumber': 900,
          'changes': releases,
        }),
      );
    } else {
      request.response.statusCode = HttpStatus.notFound;
    }
    await request.response.close();
  });
  return 'http://127.0.0.1:${server.port}';
}

void main() {
  group('Given Ruddr 1.0.0 from the Store, which has 1.1.0,', () {
    late FakeWindowsStore store;

    setUp(() {
      store = FakeWindowsStore(
        TestWidgetsFlutterBinding.ensureInitialized().defaultBinaryMessenger,
        has: '1.1.0.0',
      );
    });

    testWidgets('when it has started and run for a minute, '
        'then 1.1.0 is down, with nothing asked, and Reopen is gold.', (
      tester,
    ) async {
      await startFromStore(tester, running: '1.0.0');
      await runLongEnough(tester);

      expect(store.downloaded, ['1.1.0.0']);
      expect(store.asked, 0);
      expect(reopen, findsOneWidget);
    });

    testWidgets(
      "when it hasn't run for as long as Windows wants to open it again, "
      "then 1.1.0 is down, and Reopen isn't gold yet.",
      (tester) async {
        await startFromStore(tester, running: '1.0.0');
        await tester.pump(StoreInstall.opensAgainAfter ~/ 2);
        await settle(tester);

        expect(store.downloaded, ['1.1.0.0']);
        expect(reopen, findsNothing);
      },
    );

    testWidgets("and its release's file out of reach, "
        'when the pointer rests on its gold Reopen, '
        'then its tip names Ruddr 1.1.0 alone.', (tester) async {
      await startFromStore(tester, running: '1.0.0');
      await runLongEnough(tester);

      await restOnReopen(tester);

      expect(find.text('Reopen brings'), findsOneWidget);
      expect(find.text('Ruddr 1.1.0'), findsOneWidget);
      expect(find.byType(ChangeLine), findsNothing);
    });

    testWidgets(
      "and its release's file out of reach, "
      'when the pointer rests on its gold Reopen, '
      "then its tip is as wide as its words, its right edge under Reopen's.",
      (tester) async {
        await startFromStore(tester, running: '1.0.0');
        await runLongEnough(tester);

        await restOnReopen(tester);

        final tip = tester.getRect(find.byType(ReopenBrings));
        final words = tester
            .getRect(find.text('Reopen brings'))
            .expandToInclude(tester.getRect(find.text('Ruddr 1.1.0')));
        expect(
          tip.right - words.right,
          moreOrLessEquals(words.left - tip.left),
        );
        expect(tip.right, moreOrLessEquals(tester.getRect(reopen).right));
      },
    );

    testWidgets(
      'and Reopen gold, '
      'when it is clicked, '
      'then Windows replaces the app with 1.1.0, with nothing asked, and the view waits for the next start.',
      (tester) async {
        final frame = FakeFrame();
        final handed = FakeHandedView();
        await startFromStore(
          tester,
          running: '1.0.0',
          frame: frame,
          handed: handed,
        );
        await runLongEnough(tester);

        await tester.tap(reopen);
        await tester.pump();

        expect((store.replacedBy, store.asked), ('1.1.0.0', 0));
        expect(handed.kept, isNotNull);
        // Windows opens again only an app that it ended itself.
        expect(frame.calls, isNot(contains(FrameCall.quit)));
      },
    );

    testWidgets('and its window closed by the clock, '
        'when 1.1.0 has waited for a minute, '
        'then Windows replaces the app with it, to open closed too.', (
      tester,
    ) async {
      final frame = ClosingFrame();
      await startFromStore(
        tester,
        running: '1.0.0',
        frame: frame,
        overrides: byTheClock(FakeClockIcon()),
      );
      await settle(tester);
      frame.close();

      await runLongEnough(tester);
      await tester.pump(renewsAfter);
      await tester.pump();

      expect((store.replacedBy, store.opensWith), ('1.1.0.0', '--closed'));
    });

    testWidgets('and Reopen gold, '
        "when it is clicked and 1.1.0 doesn't go in by itself, "
        'then Windows asks you, and replaces the app with it.', (tester) async {
      store.installsQuietly = false;
      await startFromStore(tester, running: '1.0.0');
      await runLongEnough(tester);

      await tester.tap(reopen);
      await tester.pump();

      expect((store.asked, store.replacedBy), (1, '1.1.0.0'));
    });

    testWidgets('and Reopen gold, '
        'when it is clicked and Windows fails to put 1.1.0 in by itself, '
        'then Windows asks you, and replaces the app with it.', (tester) async {
      store.installFails = true;
      await startFromStore(tester, running: '1.0.0');
      await runLongEnough(tester);

      await tester.tap(reopen);
      await tester.pump();

      expect((store.asked, store.replacedBy), (1, '1.1.0.0'));
    });
  });

  group(
    "Given Ruddr 1.0.0 from the Store, which has 1.1.0, and Windows that won't download it by itself,",
    () {
      late FakeWindowsStore store;

      setUp(() {
        store = FakeWindowsStore(
          TestWidgetsFlutterBinding.ensureInitialized().defaultBinaryMessenger,
          has: '1.1.0.0',
          quiet: false,
        );
      });

      testWidgets('when it has started and run for a minute, '
          'then Reopen is gold, with nothing downloaded nor asked.', (
        tester,
      ) async {
        await startFromStore(tester, running: '1.0.0');
        await runLongEnough(tester);

        expect(reopen, findsOneWidget);
        expect(store.downloaded, isEmpty);
        expect(store.asked, 0);
      });

      testWidgets('and its window closed by the clock, '
          'when 1.1.0 has waited for a minute, '
          'then Windows asks you nothing, and 1.1.0 waits for Reopen.', (
        tester,
      ) async {
        final frame = ClosingFrame();
        await startFromStore(
          tester,
          running: '1.0.0',
          frame: frame,
          overrides: byTheClock(FakeClockIcon()),
        );
        await settle(tester);
        frame.close();

        await runLongEnough(tester);
        await tester.pump(renewsAfter);
        await tester.pump();

        expect((store.asked, store.replacedBy), (0, null));
        expect(reopen, findsOneWidget);
      });

      testWidgets('and Reopen gold, '
          'when it is clicked and you allow what Windows asks, '
          'then Windows replaces the app with 1.1.0.', (tester) async {
        await startFromStore(tester, running: '1.0.0');
        await runLongEnough(tester);

        await tester.tap(reopen);
        await tester.pump();

        expect((store.asked, store.replacedBy), (1, '1.1.0.0'));
      });

      testWidgets('and Reopen gold, '
          'when it is clicked and you tell Windows no, '
          'then the window stays, Reopen gold.', (tester) async {
        store.youAllow = false;
        final frame = FakeFrame();
        await startFromStore(tester, running: '1.0.0', frame: frame);
        await runLongEnough(tester);

        await tester.tap(reopen);
        await settle(tester);

        expect(store.asked, 1);
        expect(frame.calls, isNot(contains(FrameCall.quit)));
        expect(reopen, findsOneWidget);
      });

      testWidgets('and Reopen clicked once, with Windows told no, '
          'when Search is opened and rests, '
          'then Search is kept for the next start.', (tester) async {
        store.youAllow = false;
        final handed = FakeHandedView();
        await startFromStore(
          tester,
          running: '1.0.0',
          backend: FakeBackend(chats: ChatState.atRest),
          handed: handed,
        );
        await runLongEnough(tester);
        await tester.tap(reopen);
        await settle(tester);

        await showChat(tester, ChatState.search.id);
        await letItRest(tester);

        expect(handed.kept, ['--chat=${ChatState.search.id.value}']);
      });

      testWidgets('and Reopen clicked once, with Windows told no, '
          'when it is clicked again and you allow it, '
          'then Windows replaces the app with 1.1.0.', (tester) async {
        store.youAllow = false;
        await startFromStore(tester, running: '1.0.0');
        await runLongEnough(tester);
        await tester.tap(reopen);
        await settle(tester);

        store.youAllow = true;
        await tester.tap(reopen);
        await tester.pump();

        expect((store.asked, store.replacedBy), (2, '1.1.0.0'));
      });
    },
  );

  group('Given Ruddr 1.0.0 from the Store, which has nothing newer,', () {
    late FakeWindowsStore store;

    setUp(() {
      store = FakeWindowsStore(
        TestWidgetsFlutterBinding.ensureInitialized().defaultBinaryMessenger,
        has: null,
      );
    });

    testWidgets('when it has started and run for a minute, '
        'then no Reopen shows.', (tester) async {
      await startFromStore(tester, running: '1.0.0');
      await runLongEnough(tester);

      expect(reopen, findsNothing);
    });

    testWidgets('and its first look done, '
        'when 1.1.0 comes to the Store and the next look is due, '
        'then 1.1.0 is down and Reopen is gold.', (tester) async {
      await startFromStore(tester, running: '1.0.0');
      await runLongEnough(tester);

      store.has = '1.1.0.0';
      await tester.pump(NextVersions.every);
      await settle(tester);

      expect(store.downloaded, ['1.1.0.0']);
      expect(reopen, findsOneWidget);
    });
  });

  testWidgets('Given Ruddr 1.0.0 from the Store, which is out of reach, '
      'when it has started and run for a minute, '
      'then no Reopen shows.', (tester) async {
    FakeWindowsStore(
      tester.binding.defaultBinaryMessenger,
      has: '1.1.0.0',
      inReach: false,
    );

    await startFromStore(tester, running: '1.0.0');
    await runLongEnough(tester);

    expect(reopen, findsNothing);
  });

  group(
    "Given Ruddr 1.0.0 from the Store, whose 1.1.0 didn't come down whole at the start,",
    () {
      late FakeWindowsStore store;

      setUp(() {
        store = FakeWindowsStore(
          TestWidgetsFlutterBinding.ensureInitialized().defaultBinaryMessenger,
          has: '1.1.0.0',
          downloads: false,
        );
      });

      testWidgets('when it has run for a minute, '
          'then no Reopen shows.', (tester) async {
        await startFromStore(tester, running: '1.0.0');
        await runLongEnough(tester);

        expect(reopen, findsNothing);
      });

      testWidgets('when the next look is due and it comes whole, '
          'then Reopen is gold.', (tester) async {
        await startFromStore(tester, running: '1.0.0');
        await runLongEnough(tester);

        store.downloads = true;
        await tester.pump(NextVersions.every);
        await settle(tester);

        expect(reopen, findsOneWidget);
      });
    },
  );

  testWidgets(
    "Given Ruddr 1.0.0 from the Store, whose next package names the running one's version, 1.0.0, "
    'when the pointer rests on its gold Reopen, '
    'then no tip opens.',
    (tester) async {
      FakeWindowsStore(tester.binding.defaultBinaryMessenger, has: '1.0.0.0');
      await startFromStore(tester, running: '1.0.0');
      await runLongEnough(tester);

      await restOnReopen(tester);

      expect(find.byType(ReopenBrings), findsNothing);
    },
  );

  group('Given Ruddr 1.0.0 from the Store, which has 1.1.0, down,', () {
    setUp(() {
      FakeWindowsStore(
        TestWidgetsFlutterBinding.ensureInitialized().defaultBinaryMessenger,
        has: '1.1.0.0',
      );
    });

    testWidgets(
      "and 1.2.0 the newest release on GitHub, still in Microsoft's check, "
      'when it reads what Reopen brings, '
      "then it's what 1.1.0 and those before it changed, and nothing of 1.2.0's.",
      (tester) async {
        final at = await tester.runAsync(
          () => serveNewest([
            ...release(
              '1.2.0',
              on: DateTime(2027, 2, 2),
              lines: [entry('feat', 'Shows the tides.')],
            ),
            ...release(
              '1.1.0',
              on: DateTime(2027, 1, 19),
              lines: [entry('feat', 'Shows a map.')],
              rest: [entry('fix', 'Fixes a tile.')],
            ),
            ...release(
              '1.0.0',
              on: DateTime(2027, 1, 5),
              lines: [entry('feat', 'Shows the harbor.')],
            ),
          ]),
        );
        final install = await downloaded(
          tester,
          running: '1.0.0',
          releases: at!,
        );

        final brings = await tester.runAsync(install.changes);

        expect(
          [for (final change in brings!) (change.text, change.release)],
          [
            ('Shows a map.', ReleasePart.line),
            ('Fixes a tile.', ReleasePart.rest),
            ('Shows the harbor.', ReleasePart.line),
          ],
        );
      },
    );

    testWidgets("and a newest release on GitHub that doesn't tell of 1.1.0, "
        'when it reads what Reopen brings, '
        'then it lists nothing.', (tester) async {
      final at = await tester.runAsync(
        () => serveNewest(
          release(
            '1.0.0',
            on: DateTime(2027, 1, 5),
            lines: [entry('feat', 'Shows the harbor.')],
          ),
        ),
      );
      final install = await downloaded(tester, running: '1.0.0', releases: at!);

      final brings = await tester.runAsync(install.changes);

      expect(brings, isEmpty);
    });
  });
}
