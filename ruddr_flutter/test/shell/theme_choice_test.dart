import 'dart:io';

import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_flutter/src/backend/fake_backend.dart';
import 'package:ruddr_flutter/src/material.dart';
import 'package:ruddr_flutter/src/phone/home.dart' show Home;
import 'package:ruddr_flutter/src/shell/theme_choice.dart';
import 'package:ruddr_flutter/src/widgets/glyph.dart';

import '../support/app.dart' show FakeFrame, deliver, pumpApp;
import '../support/captures.dart' show setDesktopDrawingSize;
import '../support/chat_menu.dart' show inMenuToast, menuToast;
import '../support/files_fixtures.dart';
import '../support/keys.dart';
import '../support/machine.dart';
import '../support/machine_fixtures.dart';
import '../support/motion.dart';
import '../support/page_fixtures.dart';
import '../support/pages.dart';
import '../support/read_page.dart' show drawnPage;
import '../support/system.dart';
import 'files_markdown_test.dart' show filesBackend, threadsDoc;
import 'head_beside_page_test.dart' show openBeside;
import 'new_page_test.dart' show drift, transactions;
import 'site_clicks_test.dart' show glanceAtTransactions, surfaceAt;
import 'window_keys_test.dart' show clickComposer, narrowTo500;

// Ctrl+Shift+L turns the theme (navigation.md, *Ctrl+Shift+L turns the
// theme*; A371): Auto, which follows the system, then Light, then Dark,
// and Auto again; the app's toast says which, by the kit's sun or moon, in
// either frame (L766); the choice is the device's, and pages and sites take
// it too. The phone keeps following the system.

/// Starts the desktop's window, its machine read, the device keeping
/// [kept] as its theme, as the window before left it.
Future<void> startDesktopKeeping(
  WidgetTester tester, {
  required ThemeChoice kept,
}) => showDesktop(
  tester,
  FakeBackend(machine: MachinePage.drawn),
  overrides: [themeChoiceAtStartProvider.overrideWithValue(kept)],
);

/// Presses Ctrl+Shift+L [times] times, and waits out each turn's fade.
Future<void> pressThemeKey(WidgetTester tester, {required int times}) async {
  for (var turn = 0; turn < times; turn++) {
    await pressKey(tester, LogicalKeyboardKey.keyL, ctrl: true, shift: true);
    await tester.pump();
    await tester.pump(motionLimit);
  }
}

/// Turns the system's theme to [brightness], and waits out the app's fade.
Future<void> turnSystem(WidgetTester tester, Brightness brightness) async {
  setSystemBrightness(tester, brightness);
  await tester.pump();
  await tester.pump(motionLimit);
}

/// The theme the window draws, as its status bar takes it.
Brightness drawnTheme(WidgetTester tester) =>
    Theme.of(tester.element(statusBar)).brightness;

/// What the app's toast says, its head and the icon before it.
({String head, GlyphData? glyph}) toastSays(WidgetTester tester) {
  final head = tester.widget<Text>(inMenuToast(find.byType(Text)));
  final glyph = inMenuToast(find.byType(Glyph));
  return (
    head: head.data!,
    glyph: glyph.evaluate().isEmpty ? null : tester.widget<Glyph>(glyph).data,
  );
}

void main() {
  group('Given the desktop under a dark system, its theme Auto,', () {
    testWidgets('when Ctrl+Shift+L is pressed, '
        'then the window draws the light theme.', (tester) async {
      setSystemBrightness(tester, Brightness.dark);
      await startDesktopKeeping(tester, kept: ThemeChoice.auto);

      await pressThemeKey(tester, times: 1);

      expect(drawnTheme(tester), Brightness.light);
    });

    testWidgets(
      'when Ctrl+Shift+L is pressed twice and the system turns light, '
      'then the window still draws the dark theme.',
      (tester) async {
        setSystemBrightness(tester, Brightness.dark);
        await startDesktopKeeping(tester, kept: ThemeChoice.auto);

        await pressThemeKey(tester, times: 2);
        await turnSystem(tester, Brightness.light);

        expect(drawnTheme(tester), Brightness.dark);
      },
    );

    testWidgets(
      'when Ctrl+Shift+L is pressed three times and the system turns light, '
      'then the window draws the light theme, following the system again.',
      (tester) async {
        setSystemBrightness(tester, Brightness.dark);
        await startDesktopKeeping(tester, kept: ThemeChoice.auto);

        await pressThemeKey(tester, times: 3);
        await turnSystem(tester, Brightness.light);

        expect(drawnTheme(tester), Brightness.light);
      },
    );

    testWidgets('when Ctrl+Shift+L is pressed, '
        'then the toast says "Light theme", by the sun.', (tester) async {
      setSystemBrightness(tester, Brightness.dark);
      await startDesktopKeeping(tester, kept: ThemeChoice.auto);

      await pressThemeKey(tester, times: 1);

      expect(toastSays(tester), (head: 'Light theme', glyph: Glyphs.sun));
    });

    testWidgets('when Ctrl+Shift+L is pressed twice, '
        'then the toast says "Dark theme" alone, by the moon.', (tester) async {
      setSystemBrightness(tester, Brightness.dark);
      await startDesktopKeeping(tester, kept: ThemeChoice.auto);

      await pressThemeKey(tester, times: 2);

      expect(toastSays(tester), (head: 'Dark theme', glyph: Glyphs.moon));
    });

    testWidgets(
      'when Ctrl+Shift+L is pressed three times, '
      'then the toast says "Theme follows the system", by the moon of the dark theme it draws.',
      (tester) async {
        setSystemBrightness(tester, Brightness.dark);
        await startDesktopKeeping(tester, kept: ThemeChoice.auto);

        await pressThemeKey(tester, times: 3);

        expect(toastSays(tester), (
          head: 'Theme follows the system',
          glyph: Glyphs.moon,
        ));
      },
    );

    testWidgets('when Ctrl+Shift+L is pressed, '
        'then the toast stands at the bottom right, over the status bar.', (
      tester,
    ) async {
      setSystemBrightness(tester, Brightness.dark);
      await startDesktopKeeping(tester, kept: ThemeChoice.auto);

      await pressThemeKey(tester, times: 1);

      final said = tester.getRect(menuToast);
      final bar = tester.getRect(statusBar);
      expect(said.left, greaterThan(bar.center.dx));
      expect(said.right, lessThan(bar.right));
      expect(said.bottom, lessThan(bar.top));
      expect(said.top, greaterThan(bar.top / 2));
    });

    testWidgets('when Ctrl+Shift+L is pressed, '
        'then the foot says no theme.', (tester) async {
      setSystemBrightness(tester, Brightness.dark);
      await startDesktopKeeping(tester, kept: ThemeChoice.auto);

      await pressThemeKey(tester, times: 1);

      expect(onBar(find.text('Light theme')), findsNothing);
    });
  });

  testWidgets('Given the device keeping the dark theme, under a light system, '
      'when the window starts, '
      'then it draws the dark theme.', (tester) async {
    setSystemBrightness(tester, Brightness.light);

    await startDesktopKeeping(tester, kept: ThemeChoice.dark);

    expect(drawnTheme(tester), Brightness.dark);
  });

  testWidgets(
    'Given the desktop with the server out of reach, under a dark system, its theme Auto, '
    'when Ctrl+Shift+L is pressed and the foot\'s "Can\'t reach the server" is clicked, '
    'then the server is tried at once, its words still the button that tries again (loading.md, *Out of reach*).',
    (tester) async {
      setSystemBrightness(tester, Brightness.dark);
      final backend = FakeBackend(machine: MachinePage.drawn);
      await showDesktop(tester, backend, window: const Size(1800, 900));
      backend.loseServer(after: const Duration(seconds: 10));
      await deliver(tester);

      await pressThemeKey(tester, times: 1);
      await tester.tap(onBar(find.text("Can't reach the server")));
      await tester.pump();

      expect(backend.tryNows, 1);
    },
  );

  testWidgets(
    'Given the desktop with the server out of reach, under a dark system, its theme Auto, '
    'when Ctrl+Shift+L is pressed, '
    'then the toast says "Light theme", and the foot still says "Can\'t reach the server".',
    (tester) async {
      setSystemBrightness(tester, Brightness.dark);
      final backend = FakeBackend(machine: MachinePage.drawn);
      await showDesktop(tester, backend, window: const Size(1800, 900));
      backend.loseServer(after: const Duration(seconds: 10));
      await deliver(tester);

      await pressThemeKey(tester, times: 1);

      expect(toastSays(tester).head, 'Light theme');
      expect(onBar(find.text("Can't reach the server")), findsOneWidget);
    },
  );

  testWidgets(
    "Given the desktop's window narrowed to the phone's frame on Home, under a dark system, its theme Auto, "
    'when Ctrl+Shift+L is pressed, '
    'then the toast says "Light theme", by the sun (the coordinator on A371, B).',
    (tester) async {
      setSystemBrightness(tester, Brightness.dark);
      await startDesktopKeeping(tester, kept: ThemeChoice.auto);
      await narrowTo500(tester);

      await pressThemeKey(tester, times: 1);

      expect(toastSays(tester), (head: 'Light theme', glyph: Glyphs.sun));
    },
  );

  testWidgets(
    "Given the desktop's window narrowed to the phone's frame on Home, the device keeping the light theme, "
    'when Ctrl+Shift+L is pressed, '
    'then the toast says "Dark theme", by the moon.',
    (tester) async {
      await startDesktopKeeping(tester, kept: ThemeChoice.light);
      await narrowTo500(tester);

      await pressThemeKey(tester, times: 1);

      expect(toastSays(tester), (head: 'Dark theme', glyph: Glyphs.moon));
    },
  );

  testWidgets(
    "Given Design pages open in the desktop's window narrowed to the phone's frame, its composer holding the keys, under a dark system, the device keeping the dark theme, "
    'when Ctrl+Shift+L is pressed, '
    'then the toast says "Theme follows the system", by the moon of the dark theme it still draws (the coordinator on A371, B).',
    (tester) async {
      setSystemBrightness(tester, Brightness.dark);
      await startWithPage(
        tester,
        PagesPage.backend(),
        FakePageWeb(),
        frame: FakeFrame(),
        overrides: [
          themeChoiceAtStartProvider.overrideWithValue(ThemeChoice.dark),
        ],
      );
      await narrowTo500(tester);
      await clickComposer(tester);

      await pressThemeKey(tester, times: 1);

      expect(toastSays(tester), (
        head: 'Theme follows the system',
        glyph: Glyphs.moon,
      ));
    },
  );

  testWidgets(
    'Given an Android screen as big as a desktop window, under a dark system, '
    'when Ctrl+Shift+L is pressed, '
    'then it still draws the dark theme, as the phone follows the system.',
    (tester) async {
      setSystemBrightness(tester, Brightness.dark);
      setDesktopDrawingSize(tester);
      await pumpApp(
        tester,
        backend: FakeBackend(machine: MachinePage.drawn),
        onPhone: true,
      );
      await deliver(tester);

      await pressThemeKey(tester, times: 1);

      final home = tester.element(find.byType(Home));
      expect(Theme.of(home).brightness, Brightness.dark);
    },
  );

  testWidgets(
    "Given Design pages' page open in its panel under a light system, its theme Auto, "
    'when Ctrl+Shift+L is pressed twice, '
    "then the page's view draws it in the dark scheme.",
    (tester) async {
      setSystemBrightness(tester, Brightness.light);
      final web = FakePageWeb();
      await startWithPage(
        tester,
        PagesPage.backend(),
        web,
        overrides: [
          themeChoiceAtStartProvider.overrideWithValue(ThemeChoice.auto),
        ],
      );
      await openPageIn(tester);

      await pressThemeKey(tester, times: 2);

      expect(web.shown.schemes.last, Brightness.dark);
    },
  );

  testWidgets(
    "Given the device keeping the dark theme under a light system, and Design pages with the artifact's line, "
    "when the artifact's site opens in the panel, "
    "then the site's view draws it in the dark scheme.",
    (tester) async {
      setSystemBrightness(tester, Brightness.light);
      final web = siteWeb();
      await startWithPage(
        tester,
        artifactBackend(),
        web,
        overrides: [
          themeChoiceAtStartProvider.overrideWithValue(ThemeChoice.dark),
        ],
      );

      await openLink(tester, ClaudeArtifact.url);

      expect(web.sites.single.schemes.last, Brightness.dark);
    },
  );

  testWidgets(
    "Given drift's site open in Design pages' panel under a light system, its theme Auto, "
    'when Ctrl+Shift+L is pressed twice, '
    "then drift's view draws it in the dark scheme.",
    (tester) async {
      setSystemBrightness(tester, Brightness.light);
      final web = await openBeside(
        tester,
        [drift],
        overrides: [
          themeChoiceAtStartProvider.overrideWithValue(ThemeChoice.auto),
        ],
      );

      await pressThemeKey(tester, times: 2);

      expect(surfaceAt(web, drift).schemes.last, Brightness.dark);
    },
  );

  testWidgets(
    "Given a Glance of drift's transactions page over drift, under a light system, its theme Auto, "
    'when Ctrl+Shift+L is pressed twice, '
    "then the Glance's view draws it in the dark scheme.",
    (tester) async {
      setSystemBrightness(tester, Brightness.light);
      final web = await openBeside(
        tester,
        [drift],
        overrides: [
          themeChoiceAtStartProvider.overrideWithValue(ThemeChoice.auto),
        ],
      );
      await glanceAtTransactions(tester, web);

      await pressThemeKey(tester, times: 2);

      expect(surfaceAt(web, transactions).schemes.last, Brightness.dark);
    },
  );

  testWidgets(
    "Given kestrel's Files reading docs/features/threads.md as its page, under a light system, its theme Auto, "
    'when Ctrl+Shift+L is pressed twice, '
    'then its page is drawn in the dark theme.',
    (tester) async {
      setSystemBrightness(tester, Brightness.light);
      await showFilesOn(tester, filesBackend([threadsDoc]), FakePageWeb());
      await openFileInFiles(tester, CodeFiles.threadsDoc);

      await pressThemeKey(tester, times: 2);

      expect(Theme.of(tester.element(drawnPage)).brightness, Brightness.dark);
    },
  );

  group('Given a folder this device keeps its theme in,', () {
    late Directory folder;
    late ThemeChoiceFile kept;

    setUp(() {
      folder = Directory.systemTemp.createTempSync('theme.');
      kept = ThemeChoiceFile(File('${folder.path}/theme.json'));
    });

    tearDown(() {
      folder.deleteSync(recursive: true);
    });

    test('when a window starts from what it keeps, nothing kept yet, '
        'then the window starts on Auto.', () async {
      final window = ProviderContainer(overrides: await keptTheme(kept));
      addTearDown(window.dispose);

      final theme = window.read(themeChoiceProvider);

      expect(theme, ThemeChoice.auto);
    });

    test(
      'when one window turns the theme twice and the next starts from what it keeps, '
      'then the next window starts on Dark.',
      () async {
        final first = ProviderContainer(overrides: await keptTheme(kept));
        first.read(themeChoiceProvider.notifier)
          ..turn()
          ..turn();
        await first.read(themeChoiceProvider.notifier).kept();
        first.dispose();
        final next = ProviderContainer(overrides: await keptTheme(kept));
        addTearDown(next.dispose);

        final theme = next.read(themeChoiceProvider);

        expect(theme, ThemeChoice.dark);
      },
    );
  });
}
