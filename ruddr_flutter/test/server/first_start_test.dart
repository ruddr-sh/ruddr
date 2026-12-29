@Tags(['server'])
library;

import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_flutter/src/model/chat.dart';
import 'package:ruddr_flutter/src/shell/bring_in_view.dart' show BringInView;
import 'package:url_launcher/url_launcher.dart' show LaunchMode;

import '../shell/first_minutes_test.dart'
    show newChatOn, programs, signInToCodex, windows;
import '../support/first_minutes.dart';
import '../support/first_start.dart';
import '../support/links.dart';

// A first start on a computer, through the app's real backend and the
// server it reaches (A459; startup.md, *The first minutes*; release/p2 B):
// hc goes in by itself, the agent you pick goes in with its maker's
// installer and signs in in your browser, and a new chat opens on it, or
// Bring in on your running agents. Every installer and every agent is a
// stand-in of the test's ([FirstStart]), and the view's own words are its
// tests' on the fake (first_minutes_test.dart).

void main() {
  testWidgets(
    "Given Windows' first start on a computer with no hc and no agent, its installers each putting its own in place, "
    "when Claude Code is picked, Sign in clicked, and you sign in on Claude's page in your browser, "
    "then a new chat opens on Claude, your browser having opened Claude's page.",
    (tester) async {
      final world = (await tester.runAsync(FirstStart.make))!;
      addTearDown(world.stop);
      await tester.runAsync(world.startServer);
      final links = OpenedLinks();
      final app = await openAppOn(
        tester,
        world.server,
        overrides: [links.override],
      );

      await app.waitFor(
        tester,
        "the agents' tiles",
        () => inView('Claude Code'),
      );
      await tester.tap(tileOf('Claude Code'));
      await app.waitFor(tester, 'Sign in', () => inView('Sign in'));
      await tester.tap(firstButton('Sign in'));
      await app.waitFor(tester, "Claude's page", () => links.opened.isNotEmpty);
      await tester.runAsync(() => world.signsInOnPage(StandIn.claude));
      await app.waitFor(tester, 'a new chat', () => newChatOpen(tester));

      expect(
        [newChatOn(tester), links.opened],
        [
          AgentKind.claude,
          [(Uri.parse(StandIn.claude.page), LaunchMode.externalApplication)],
        ],
      );
      await app.close(tester);
    },
    variant: windows,
  );

  testWidgets(
    "Given Windows' first start on a computer with no hc and no agent, its installers each putting its own in place, "
    "when Codex is picked, Sign in clicked, and you sign in on Codex's page in your browser, "
    "then a new chat opens on Codex, your browser having opened Codex's page.",
    (tester) async {
      final world = (await tester.runAsync(FirstStart.make))!;
      addTearDown(world.stop);
      await tester.runAsync(world.startServer);
      final links = OpenedLinks();
      final app = await openAppOn(
        tester,
        world.server,
        overrides: [links.override],
      );

      await app.waitFor(tester, "the agents' tiles", () => inView('Codex'));
      await tester.tap(tileOf('Codex'));
      await app.waitFor(tester, 'Sign in', () => inView('Sign in'));
      await tester.tap(firstButton('Sign in'));
      await app.waitFor(tester, "Codex's page", () => links.opened.isNotEmpty);
      await tester.runAsync(() => world.signsInOnPage(StandIn.codex));
      await app.waitFor(tester, 'a new chat', () => newChatOpen(tester));

      expect(
        [newChatOn(tester), links.opened],
        [
          AgentKind.codex,
          [(Uri.parse(StandIn.codex.page), LaunchMode.externalApplication)],
        ],
      );
      await app.close(tester);
    },
    variant: windows,
  );

  testWidgets(
    "Given Windows' first start on a computer with no hc and no agent, its installers each putting its own in place, "
    "when Antigravity CLI is picked, Sign in clicked, and you sign in on Antigravity's page in your browser, "
    "then a new chat opens on Antigravity, your browser having opened Antigravity's page.",
    (tester) async {
      final world = (await tester.runAsync(FirstStart.make))!;
      addTearDown(world.stop);
      await tester.runAsync(world.startServer);
      final links = OpenedLinks();
      final app = await openAppOn(
        tester,
        world.server,
        overrides: [links.override],
      );

      await app.waitFor(
        tester,
        "the agents' tiles",
        () => inView('Antigravity CLI'),
      );
      await tester.tap(tileOf('Antigravity CLI'));
      await app.waitFor(tester, 'Sign in', () => inView('Sign in'));
      await tester.tap(firstButton('Sign in'));
      await app.waitFor(
        tester,
        "Antigravity's page",
        () => links.opened.isNotEmpty,
      );
      await tester.runAsync(() => world.signsInOnPage(StandIn.antigravity));
      await app.waitFor(tester, 'a new chat', () => newChatOpen(tester));

      expect(
        [newChatOn(tester), links.opened],
        [
          antigravity,
          [
            (
              Uri.parse(StandIn.antigravity.page),
              LaunchMode.externalApplication,
            ),
          ],
        ],
      );
      await app.close(tester);
    },
    variant: windows,
  );

  testWidgets(
    "Given Windows' first start on a computer with no hc and no agent, its installers each putting its own in place, "
    "when Grok Build is picked, Grok account clicked, and you sign in on Grok's page in your browser, "
    "then a new chat opens on Grok Build, its login signed in with Grok, and your browser having opened Grok's page.",
    (tester) async {
      final world = (await tester.runAsync(FirstStart.make))!;
      addTearDown(world.stop);
      await tester.runAsync(world.startServer);
      final links = OpenedLinks();
      final app = await openAppOn(
        tester,
        world.server,
        overrides: [links.override],
      );

      await app.waitFor(
        tester,
        "the agents' tiles",
        () => inView('Grok Build'),
      );
      await tester.tap(tileOf('Grok Build'));
      await app.waitFor(tester, 'Grok account', () => inView('Grok account'));
      await tester.tap(firstButton('Grok account'));
      await app.waitFor(tester, "Grok's page", () => links.opened.isNotEmpty);
      await tester.runAsync(() => world.signsInOnPage(StandIn.grok));
      await app.waitFor(tester, 'a new chat', () => newChatOpen(tester));

      expect(
        [newChatOn(tester), world.grokPicked, links.opened],
        [
          grok,
          'Sign in with Grok',
          [(Uri.parse(StandIn.grok.page), LaunchMode.externalApplication)],
        ],
      );
      await app.close(tester);
    },
    variant: windows,
  );

  testWidgets(
    "Given Windows' first start on a computer with hc and Grok Build, Grok Build signed out, "
    "when Cursor account is clicked, and you sign in on Grok's page in your browser, "
    'then a new chat opens on Grok Build, its login signed in with Grok Build, the Cursor account.',
    (tester) async {
      final world = (await tester.runAsync(FirstStart.make))!;
      addTearDown(world.stop);
      await tester.runAsync(() async {
        await world.hasHc();
        await world.has(StandIn.grok, signedIn: false);
        await world.startServer();
      });
      final links = OpenedLinks();
      final app = await openAppOn(
        tester,
        world.server,
        overrides: [links.override],
      );

      await app.waitFor(
        tester,
        'Cursor account',
        () => inView('Cursor account'),
      );
      await tester.tap(firstButton('Cursor account'));
      await app.waitFor(tester, "Grok's page", () => links.opened.isNotEmpty);
      await tester.runAsync(() => world.signsInOnPage(StandIn.grok));
      await app.waitFor(tester, 'a new chat', () => newChatOpen(tester));

      expect(
        (chat: newChatOn(tester), picked: world.grokPicked),
        (chat: grok, picked: 'Sign in with Grok Build'),
      );
      await app.close(tester);
    },
    variant: windows,
  );

  testWidgets(
    "Given Windows' first start on a computer with no hc and no agent, its installers' list naming none for Codex, "
    'when Codex is picked, '
    "then it says Codex couldn't be installed, in the server's words, with Try again.",
    (tester) async {
      final world = (await tester.runAsync(FirstStart.make))!;
      addTearDown(world.stop);
      await tester.runAsync(() => world.startServer(unlisted: {'codex'}));
      final app = await openAppOn(tester, world.server);

      await app.waitFor(tester, "the agents' tiles", () => inView('Codex'));
      await tester.tap(tileOf('Codex'));
      await app.waitFor(tester, 'Try again', () => inView('Try again'));
      await letItMove(tester);

      expect(firstSays(tester), [
        'Which agent do you use?',
        "Codex couldn't be installed · Codex's maker gives no installer Ruddr "
            'runs on Linux: install it in a terminal of yours.',
        ...programs,
        'Try again',
      ]);
      await app.close(tester);
    },
    variant: windows,
  );

  testWidgets(
    "Given Windows' first start on a computer with no hc and no agent, Codex's installer failing as curl does with no network, curl: (6) Could not resolve host: chatgpt.com, "
    'when Codex is picked, '
    "then it says Codex couldn't be installed, as its installer failed, and what to do, with Try again.",
    (tester) async {
      final world = (await tester.runAsync(FirstStart.make))!;
      addTearDown(world.stop);
      await tester.runAsync(() async {
        await world.installerFails(
          'codex',
          'curl: (6) Could not resolve host: chatgpt.com',
        );
        await world.startServer();
      });
      final app = await openAppOn(tester, world.server);

      await app.waitFor(tester, "the agents' tiles", () => inView('Codex'));
      await tester.tap(tileOf('Codex'));
      await app.waitFor(tester, 'Try again', () => inView('Try again'));
      await letItMove(tester);

      expect(firstSays(tester), [
        'Which agent do you use?',
        "Codex couldn't be installed · Its installer failed. Install it in a "
            'terminal, and Ruddr finds it.',
        ...programs,
        'Try again',
      ]);
      await app.close(tester);
    },
    variant: windows,
  );

  testWidgets(
    "Given Windows' first start on a computer with no hc and no agent, Codex's installer failing as curl does with no network, "
    'when Codex is picked, its installer fails, its network comes back, and Try again is clicked, '
    'then it asks to sign in to Codex.',
    (tester) async {
      final world = (await tester.runAsync(FirstStart.make))!;
      addTearDown(world.stop);
      await tester.runAsync(() async {
        await world.installerFails(
          'codex',
          'curl: (6) Could not resolve host: chatgpt.com',
        );
        await world.startServer();
      });
      final app = await openAppOn(tester, world.server);

      await app.waitFor(tester, "the agents' tiles", () => inView('Codex'));
      await tester.tap(tileOf('Codex'));
      await app.waitFor(tester, 'Try again', () => inView('Try again'));
      await tester.runAsync(() => world.installerWorks('codex'));
      await tester.tap(firstButton('Try again'));
      await app.waitFor(tester, 'Sign in', () => inView('Sign in'));
      await letItMove(tester);

      expect(firstSays(tester), signInToCodex);
      await app.close(tester);
    },
    variant: windows,
  );

  testWidgets(
    "Given Windows' first start on a computer with no hc and no agent, Codex's installer failing as curl does with no network, curl: (6) Could not resolve host: chatgpt.com, "
    'when Codex is picked, its installer fails, and Try again is clicked, its installer failing again, '
    "then it says Codex couldn't be installed, as its installer failed, and what to do, with Try again.",
    (tester) async {
      final world = (await tester.runAsync(FirstStart.make))!;
      addTearDown(world.stop);
      await tester.runAsync(() async {
        await world.installerFails(
          'codex',
          'curl: (6) Could not resolve host: chatgpt.com',
        );
        await world.startServer();
      });
      final app = await openAppOn(tester, world.server);

      await app.waitFor(tester, "the agents' tiles", () => inView('Codex'));
      await tester.tap(tileOf('Codex'));
      await app.waitFor(tester, 'Try again', () => inView('Try again'));
      await tester.tap(firstButton('Try again'));
      await app.waitFor(
        tester,
        'Try again, after Installing…',
        () => inView('Try again') && !inView('Installing…'),
      );
      await letItMove(tester);

      expect(firstSays(tester), [
        'Which agent do you use?',
        "Codex couldn't be installed · Its installer failed. Install it in a "
            'terminal, and Ruddr finds it.',
        ...programs,
        'Try again',
      ]);
      await app.close(tester);
    },
    variant: windows,
  );

  testWidgets(
    "Given Windows' first start on a computer with hc and Codex, Codex signed out, "
    'when Sign in is clicked, then Cancel once your browser opened, '
    'then Sign in stands again, Codex still signed out.',
    (tester) async {
      final world = (await tester.runAsync(FirstStart.make))!;
      addTearDown(world.stop);
      await tester.runAsync(() async {
        await world.hasHc();
        await world.has(StandIn.codex, signedIn: false);
        await world.startServer();
      });
      final links = OpenedLinks();
      final app = await openAppOn(
        tester,
        world.server,
        overrides: [links.override],
      );

      await app.waitFor(tester, 'Sign in', () => inView('Sign in'));
      await tester.tap(firstButton('Sign in'));
      await app.waitFor(tester, "Codex's page", () => links.opened.isNotEmpty);
      await tester.tap(firstButton('Cancel'));
      await app.waitFor(tester, 'Sign in again', () => inView('Sign in'));
      await letItMove(tester);

      expect(
        [firstSays(tester), world.signedIn(StandIn.codex)],
        [signInToCodex, false],
      );
      await app.close(tester);
    },
    variant: windows,
  );

  testWidgets(
    "Given Windows' first start on a computer with hc and Codex, Codex signed out, "
    "when Sign in is clicked, then Cancel once your browser opened, then Sign in again, and you sign in on Codex's page, "
    'then a new chat opens on Codex.',
    (tester) async {
      final world = (await tester.runAsync(FirstStart.make))!;
      addTearDown(world.stop);
      await tester.runAsync(() async {
        await world.hasHc();
        await world.has(StandIn.codex, signedIn: false);
        await world.startServer();
      });
      final links = OpenedLinks();
      final app = await openAppOn(
        tester,
        world.server,
        overrides: [links.override],
      );

      await app.waitFor(tester, 'Sign in', () => inView('Sign in'));
      await tester.tap(firstButton('Sign in'));
      await app.waitFor(tester, "Codex's page", () => links.opened.isNotEmpty);
      await tester.tap(firstButton('Cancel'));
      await app.waitFor(tester, 'Sign in again', () => inView('Sign in'));
      await tester.tap(firstButton('Sign in'));
      await app.waitFor(
        tester,
        "Codex's page again",
        () => links.opened.length == 2,
      );
      await tester.runAsync(() => world.signsInOnPage(StandIn.codex));
      await app.waitFor(tester, 'a new chat', () => newChatOpen(tester));

      expect(newChatOn(tester), AgentKind.codex);
      await app.close(tester);
    },
    variant: windows,
  );

  testWidgets(
    "Given Windows' first start on a computer with hc and Codex, Codex signed out, "
    "when Sign in is clicked, the server restarts while Codex's sign-in waits in your browser, Sign in is clicked again once it's back, and you sign in on Codex's page, "
    'then a new chat opens on Codex.',
    (tester) async {
      final world = (await tester.runAsync(FirstStart.make))!;
      addTearDown(world.stop);
      await tester.runAsync(() async {
        await world.hasHc();
        await world.has(StandIn.codex, signedIn: false);
        await world.startServer();
      });
      final links = OpenedLinks();
      final app = await openAppOn(
        tester,
        world.server,
        overrides: [links.override],
      );

      await app.waitFor(tester, 'Sign in', () => inView('Sign in'));
      await tester.tap(firstButton('Sign in'));
      await app.waitFor(tester, "Codex's page", () => links.opened.isNotEmpty);
      await tester.runAsync(world.server.restart);
      await app.waitFor(tester, 'Sign in again', () => inView('Sign in'));
      await tester.tap(firstButton('Sign in'));
      await app.waitFor(
        tester,
        "Codex's page again",
        () => links.opened.length == 2,
      );
      await tester.runAsync(() => world.signsInOnPage(StandIn.codex));
      await app.waitFor(tester, 'a new chat', () => newChatOpen(tester));

      expect(newChatOn(tester), AgentKind.codex);
      await app.close(tester);
    },
    variant: windows,
  );

  testWidgets(
    "Given Windows' first start on a computer with hc and Codex, Codex signed in already, "
    'when the window opens, '
    'then a new chat opens on Codex, with nothing pressed.',
    (tester) async {
      final world = (await tester.runAsync(FirstStart.make))!;
      addTearDown(world.stop);
      await tester.runAsync(() async {
        await world.hasHc();
        await world.has(StandIn.codex, signedIn: true);
        await world.startServer();
      });

      final app = await openAppOn(tester, world.server);
      await app.waitFor(tester, 'a new chat', () => newChatOpen(tester));

      expect(newChatOn(tester), AgentKind.codex);
      await app.close(tester);
    },
    variant: windows,
  );

  testWidgets(
    "Given Windows' first start on a computer with hc and Claude, Claude signed in, and a session of Claude's running in harbor, "
    'when the window opens, '
    'then Bring in shows your running agents, in place of a new chat.',
    (tester) async {
      final world = (await tester.runAsync(FirstStart.make))!;
      addTearDown(world.stop);
      await tester.runAsync(() async {
        await world.hasHc();
        await world.has(StandIn.claude, signedIn: true);
        await world.claudeRuns(
          folder: 'harbor',
          firstMessage: 'Next: the empty state for Search.',
        );
        await world.startServer();
      });

      final app = await openAppOn(tester, world.server);
      await app.waitFor(
        tester,
        'Bring in',
        () => find.byType(BringInView).evaluate().isNotEmpty,
      );

      expect(
        (
          bringIn: find.byType(BringInView).evaluate().length,
          chat: newChatOn(tester),
        ),
        (bringIn: 1, chat: null),
      );
      await app.close(tester);
    },
    variant: windows,
  );
}
