@Tags(['server'])
@Timeout(Duration(minutes: 3))
library;

import 'dart:ui' show Brightness, Size;

import 'package:flutter_test/flutter_test.dart';

import '../shell/first_minutes_test.dart' show windows;
import '../support/captures.dart';
import '../support/first_minutes.dart';
import '../support/first_start.dart';
import '../support/links.dart';
import '../support/system.dart';

// A first start's stops captured from the server it reaches (A459;
// design page 104, *The first minutes*), at 1280 × 800, light and dark:
// Ruddr's while hc goes in, the agents' tiles, an install that failed and
// one under way, Codex's sign-in, its wait in your browser, and the new
// chat it ends on; and Grok Build's two kinds of account. Every installer
// and agent is a stand-in of the test's ([FirstStart]).

void main() {
  testWidgets(
    "Given Windows' first start on a computer with no hc and no agent, hc's and Codex's installers waiting, Codex's failing first as curl does with no network, and the light theme, "
    'when Codex goes from its tile to a new chat, each stop captured, '
    'then each capture is the size of a desktop drawing.',
    (tester) async {
      setSystemBrightness(tester, Brightness.light);
      final world = (await tester.runAsync(FirstStart.make))!;
      addTearDown(world.stop);
      await tester.runAsync(() async {
        await world.installerWaits('hc');
        await world.installerFails(
          'codex',
          'curl: (6) Could not resolve host: chatgpt.com',
        );
        await world.startServer();
      });
      final links = OpenedLinks();
      final app = await openAppOn(
        tester,
        world.server,
        overrides: [links.override],
      );

      final sizes = <Size>[];
      Future<void> capture(String stop) async {
        await letItMove(tester);
        sizes.add(await captureWindow(tester, 'first-start-$stop.windows'));
      }

      await app.waitFor(tester, "hc's install", () => world.installs('hc'));
      await capture('ruddr');
      await tester.runAsync(() => world.letInstall('hc'));
      await app.waitFor(tester, "the agents' tiles", () => inView('Codex'));
      await capture('agent');
      await tester.tap(tileOf('Codex'));
      await app.waitFor(tester, 'Try again', () => inView('Try again'));
      await capture('agent-failed');
      await tester.runAsync(() => world.installerWaits('codex'));
      await tester.tap(firstButton('Try again'));
      await app.waitFor(
        tester,
        "Codex's install",
        () => world.installs('codex'),
      );
      await capture('agent-installing');
      await tester.runAsync(() => world.letInstall('codex'));
      await app.waitFor(tester, 'Sign in', () => inView('Sign in'));
      await capture('sign-in');
      await tester.tap(firstButton('Sign in'));
      await app.waitFor(tester, "Codex's page", () => links.opened.isNotEmpty);
      await capture('sign-in-waiting');
      await tester.runAsync(() => world.signsInOnPage(StandIn.codex));
      await app.waitFor(tester, 'a new chat', () => newChatOpen(tester));
      await capture('chat');

      expect(sizes, List.filled(7, desktopDrawing));
      await app.close(tester);
    },
    variant: windows,
  );

  testWidgets(
    "Given Windows' first start on a computer with no hc and no agent, hc's and Codex's installers waiting, Codex's failing first as curl does with no network, and the dark theme, "
    'when Codex goes from its tile to a new chat, each stop captured, '
    'then each capture is the size of a desktop drawing.',
    (tester) async {
      setSystemBrightness(tester, Brightness.dark);
      final world = (await tester.runAsync(FirstStart.make))!;
      addTearDown(world.stop);
      await tester.runAsync(() async {
        await world.installerWaits('hc');
        await world.installerFails(
          'codex',
          'curl: (6) Could not resolve host: chatgpt.com',
        );
        await world.startServer();
      });
      final links = OpenedLinks();
      final app = await openAppOn(
        tester,
        world.server,
        overrides: [links.override],
      );

      final sizes = <Size>[];
      Future<void> capture(String stop) async {
        await letItMove(tester);
        sizes.add(
          await captureWindow(tester, 'first-start-$stop.windows.dark'),
        );
      }

      await app.waitFor(tester, "hc's install", () => world.installs('hc'));
      await capture('ruddr');
      await tester.runAsync(() => world.letInstall('hc'));
      await app.waitFor(tester, "the agents' tiles", () => inView('Codex'));
      await capture('agent');
      await tester.tap(tileOf('Codex'));
      await app.waitFor(tester, 'Try again', () => inView('Try again'));
      await capture('agent-failed');
      await tester.runAsync(() => world.installerWaits('codex'));
      await tester.tap(firstButton('Try again'));
      await app.waitFor(
        tester,
        "Codex's install",
        () => world.installs('codex'),
      );
      await capture('agent-installing');
      await tester.runAsync(() => world.letInstall('codex'));
      await app.waitFor(tester, 'Sign in', () => inView('Sign in'));
      await capture('sign-in');
      await tester.tap(firstButton('Sign in'));
      await app.waitFor(tester, "Codex's page", () => links.opened.isNotEmpty);
      await capture('sign-in-waiting');
      await tester.runAsync(() => world.signsInOnPage(StandIn.codex));
      await app.waitFor(tester, 'a new chat', () => newChatOpen(tester));
      await capture('chat');

      expect(sizes, List.filled(7, desktopDrawing));
      await app.close(tester);
    },
    variant: windows,
  );

  testWidgets(
    "Given Windows' first start on a computer with hc and Grok Build, Grok Build signed out, and the light theme, "
    "when Grok Build's sign-in shows and the window is captured, "
    'then the capture is the size of a desktop drawing.',
    (tester) async {
      setSystemBrightness(tester, Brightness.light);
      final world = (await tester.runAsync(FirstStart.make))!;
      addTearDown(world.stop);
      await tester.runAsync(() async {
        await world.hasHc();
        await world.has(StandIn.grok, signedIn: false);
        await world.startServer();
      });
      final app = await openAppOn(tester, world.server);

      await app.waitFor(
        tester,
        'Cursor account',
        () => inView('Cursor account'),
      );
      await letItMove(tester);
      final size = await captureWindow(
        tester,
        'first-start-sign-in-grok.windows',
      );

      expect(size, desktopDrawing);
      await app.close(tester);
    },
    variant: windows,
  );

  testWidgets(
    "Given Windows' first start on a computer with hc and Grok Build, Grok Build signed out, and the dark theme, "
    "when Grok Build's sign-in shows and the window is captured, "
    'then the capture is the size of a desktop drawing.',
    (tester) async {
      setSystemBrightness(tester, Brightness.dark);
      final world = (await tester.runAsync(FirstStart.make))!;
      addTearDown(world.stop);
      await tester.runAsync(() async {
        await world.hasHc();
        await world.has(StandIn.grok, signedIn: false);
        await world.startServer();
      });
      final app = await openAppOn(tester, world.server);

      await app.waitFor(
        tester,
        'Cursor account',
        () => inView('Cursor account'),
      );
      await letItMove(tester);
      final size = await captureWindow(
        tester,
        'first-start-sign-in-grok.windows.dark',
      );

      expect(size, desktopDrawing);
      await app.close(tester);
    },
    variant: windows,
  );
}
