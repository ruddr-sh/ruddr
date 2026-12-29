import 'dart:async';

import 'package:flutter/widgets.dart' show Size;
import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_flutter/src/backend/backend.dart' show Refused;
import 'package:ruddr_flutter/src/backend/fake_backend.dart';
import 'package:ruddr_flutter/src/model/chat.dart';
import 'package:ruddr_flutter/src/phone/pair_with_pc.dart' show tryDemoProvider;

import '../support/first_minutes.dart';
import '../support/links.dart';
import '../support/motion.dart' show eachFrame, motionLimit, stepsEachFrameTo;
import 'first_minutes_test.dart'
    show
        antigravityMissing,
        claudeMissing,
        grokMissing,
        newChatOn,
        pickOnWindows,
        programs,
        signInToCodex,
        topOf,
        windows;

// The agent a first start finds signed out is a start, not a rule (L559;
// startup.md, *The first minutes*; design page 104): under its Sign in,
// Another agent brings the four tiles, one that's here going to its own
// Sign in, the others installing. A PC, a Mac and a Linux say the same but
// for the tiles' sentence, which names WSL on Windows alone.

/// Windows, a Mac and Linux, each in a run of its own.
final onEachDesktop = TargetPlatformVariant.desktop();

/// What the stop asks and what it offers to press, without the sentence
/// between them.
List<String> asksAndOffers(WidgetTester tester) {
  final says = firstSays(tester);
  return [says.first, ...says.skip(2)];
}

/// The agents' stop, over its four tiles.
const asksWhichAgent = ['Which agent do you use?', ...programs];

/// The sign-in of the agent named [program], over what it offers.
List<String> asksToSignInTo(String program) => [
  'Sign in to $program',
  'Sign in',
  'Another agent',
];

/// Clicks the view's button saying [words], and lets it move.
Future<void> click(WidgetTester tester, String words) async {
  await tester.tap(firstButton(words));
  await letItMove(tester);
}

/// Clicks [program]'s tile, and lets it move.
Future<void> clickTile(WidgetTester tester, String program) async {
  await tester.tap(tileOf(program));
  await letItMove(tester);
}

void main() {
  group(
    'Given a first start, its server answering with hc and Codex here, Codex signed out, the other agents missing,',
    () {
      late FakeBackend backend;
      late OpenedLinks links;

      setUp(() {
        backend = notAnsweringYet();
        links = OpenedLinks();
      });

      /// Opens the window at Codex's sign-in, Codex alone here.
      Future<void> startAtCodex(WidgetTester tester) async {
        await startFirst(tester, backend, overrides: [links.override]);
        await answerWith(
          tester,
          backend,
          readingWith(
            missing: [claudeMissing, antigravityMissing, grokMissing],
            signedOut: [AgentKind.codex],
          ),
        );
        await letItMove(tester);
      }

      testWidgets(
        'when Another agent is clicked, '
        "then it asks which agent you use, over the four tiles, Codex's among them.",
        (tester) async {
          await startAtCodex(tester);

          await click(tester, 'Another agent');

          expect(asksAndOffers(tester), asksWhichAgent);
        },
        variant: onEachDesktop,
      );

      testWidgets('when Another agent is clicked, then Antigravity CLI, '
          'then the server adds agy, its tile saying Installing….', (
        tester,
      ) async {
        await startAtCodex(tester);

        await click(tester, 'Another agent');
        await clickTile(tester, 'Antigravity CLI');

        expect(
          [backend.added, tileSays(tester, 'Antigravity CLI')],
          [
            ['agy'],
            'Installing…',
          ],
        );
      }, variant: onEachDesktop);

      testWidgets(
        'when Another agent is clicked, then Antigravity CLI, and it goes in, '
        'then it asks to sign in to Antigravity CLI, the agent you picked.',
        (tester) async {
          await startAtCodex(tester);

          await click(tester, 'Another agent');
          await clickTile(tester, 'Antigravity CLI');
          backend.addEnded();
          await letItMove(tester);

          expect(asksAndOffers(tester), asksToSignInTo('Antigravity CLI'));
        },
        variant: onEachDesktop,
      );

      testWidgets('when Another agent is clicked, then Codex, '
          'then it asks to sign in to Codex again, nothing installed.', (
        tester,
      ) async {
        await startAtCodex(tester);

        await click(tester, 'Another agent');
        await clickTile(tester, 'Codex');

        expect(
          [asksAndOffers(tester), backend.added],
          [asksToSignInTo('Codex'), isEmpty],
        );
      }, variant: onEachDesktop);

      testWidgets('when Sign in is clicked, then Cancel, then Another agent, '
          'then it asks which agent you use, over the four tiles.', (
        tester,
      ) async {
        await startAtCodex(tester);

        await click(tester, 'Sign in');
        await click(tester, 'Cancel');
        await click(tester, 'Another agent');

        expect(asksAndOffers(tester), asksWhichAgent);
      }, variant: onEachDesktop);

      testWidgets(
        "when Another agent is clicked, then Antigravity CLI, and its installer fails, npm ERR! code ETIMEDOUT, "
        "then it says Antigravity CLI couldn't be installed, in its installer's words, over the four tiles and Try again.",
        (tester) async {
          await startAtCodex(tester);

          await click(tester, 'Another agent');
          await clickTile(tester, 'Antigravity CLI');
          backend.addEnded(failed: 'npm ERR! code ETIMEDOUT');
          await letItMove(tester);

          expect(firstSays(tester), [
            'Which agent do you use?',
            "Antigravity CLI couldn't be installed · npm ERR! code ETIMEDOUT.",
            ...programs,
            'Try again',
          ]);
        },
        variant: windows,
      );

      testWidgets(
        "when Antigravity CLI, picked by Another agent, fails to install, Codex is clicked, and Another agent again, "
        'then the four tiles stand afresh, the failure said no more.',
        (tester) async {
          await startAtCodex(tester);
          await click(tester, 'Another agent');
          await clickTile(tester, 'Antigravity CLI');
          backend.addEnded(failed: 'npm ERR! code ETIMEDOUT');
          await letItMove(tester);

          await clickTile(tester, 'Codex');
          await click(tester, 'Another agent');

          expect(firstSays(tester), pickOnWindows);
        },
        variant: windows,
      );

      testWidgets(
        "when the server refuses Codex's sign-in, Another agent is clicked, and Codex, "
        'then its sign-in stands afresh, the refusal said no more.',
        (tester) async {
          backend.agentSignInRefusal = const Refused(
            "Codex's login page didn't answer.",
          );
          await startAtCodex(tester);

          await click(tester, 'Sign in');
          await click(tester, 'Another agent');
          await clickTile(tester, 'Codex');

          expect(firstSays(tester), signInToCodex);
        },
        variant: windows,
      );

      testWidgets(
        'when Another agent is clicked, '
        "then the tiles' words come down into their place, as an earlier stop's.",
        (tester) async {
          await startAtCodex(tester);

          await tester.tap(firstButton('Another agent'));
          final seen = await eachFrame(
            tester,
            motionLimit,
            () => topOf(tester, 'Which agent do you use?'),
          );
          final place = topOf(tester, 'Which agent do you use?');

          expect([seen, seen.first < place], [stepsEachFrameTo(place), isTrue]);
        },
        variant: windows,
      );
    },
  );

  group(
    'Given a first start, its server answering with hc, Claude Code and Codex here, both signed out, the other agents missing,',
    () {
      late FakeBackend backend;
      late OpenedLinks links;

      setUp(() {
        backend = notAnsweringYet();
        links = OpenedLinks();
      });

      /// What the server reads of this machine: Claude Code and Codex
      /// here, the login of neither.
      Future<void> tellBothSignedOut(WidgetTester tester) async {
        await answerWith(
          tester,
          backend,
          readingWith(
            missing: [antigravityMissing, grokMissing],
            signedOut: [AgentKind.claude, AgentKind.codex],
          ),
        );
        await letItMove(tester);
      }

      /// Opens the window at Claude Code's sign-in, the first of the two.
      Future<void> startAtClaude(WidgetTester tester) async {
        await startFirst(tester, backend, overrides: [links.override]);
        await tellBothSignedOut(tester);
      }

      testWidgets('when Another agent is clicked, then Codex, '
          'then it asks to sign in to Codex, nothing installed.', (
        tester,
      ) async {
        await startAtClaude(tester);

        await click(tester, 'Another agent');
        await clickTile(tester, 'Codex');

        expect(
          [asksAndOffers(tester), backend.added],
          [asksToSignInTo('Codex'), isEmpty],
        );
      }, variant: onEachDesktop);

      testWidgets(
        'when Codex is picked by Another agent, and the machine tells its state again, '
        'then it still asks to sign in to Codex.',
        (tester) async {
          await startAtClaude(tester);

          await click(tester, 'Another agent');
          await clickTile(tester, 'Codex');
          await tellBothSignedOut(tester);

          expect(asksAndOffers(tester), asksToSignInTo('Codex'));
        },
        variant: onEachDesktop,
      );

      testWidgets(
        'when Codex is picked by Another agent, then Claude Code by Another agent again, '
        'then it asks to sign in to Claude Code.',
        (tester) async {
          await startAtClaude(tester);

          await click(tester, 'Another agent');
          await clickTile(tester, 'Codex');
          await click(tester, 'Another agent');
          await clickTile(tester, 'Claude Code');

          expect(asksAndOffers(tester), asksToSignInTo('Claude Code'));
        },
        variant: onEachDesktop,
      );

      testWidgets('when Codex is picked by Another agent, and signed in, '
          'then a new chat opens on Codex.', (tester) async {
        await startAtClaude(tester);

        await click(tester, 'Another agent');
        await clickTile(tester, 'Codex');
        await click(tester, 'Sign in');
        backend.agentSignedIn(AgentKind.codex);
        await letItMove(tester);

        expect(newChatOn(tester), AgentKind.codex);
      }, variant: windows);

      testWidgets(
        "when Claude Code's sign-in is cancelled, Codex is picked, then Claude Code again and Sign in clicked, while the server still ends the first, and it ends, "
        "then your browser opens at Claude Code's page again, Sign in, in your browser… and Cancel standing.",
        (tester) async {
          final cancelEnds = Completer<void>();
          backend.agentSignInCancelHeld = cancelEnds.future;
          await startAtClaude(tester);

          await click(tester, 'Sign in');
          await click(tester, 'Cancel');
          await click(tester, 'Another agent');
          await clickTile(tester, 'Codex');
          await click(tester, 'Another agent');
          await clickTile(tester, 'Claude Code');
          await click(tester, 'Sign in');
          cancelEnds.complete();
          await letItMove(tester);

          expect(
            [
              [for (final (link, _) in links.opened) link.toString()],
              asksAndOffers(tester),
            ],
            [
              [
                FakeBackend.agentSignInLinkOf(AgentKind.claude),
                FakeBackend.agentSignInLinkOf(AgentKind.claude),
              ],
              ['Sign in to Claude Code', 'Sign in, in your browser…', 'Cancel'],
            ],
          );
        },
        variant: windows,
      );
    },
  );

  testWidgets(
    "Given Windows' first start at Grok Build's sign-in, its two kinds of account to pick from, the other agents missing but Codex, signed out too, "
    'when Another agent is clicked, then Codex, '
    'then it asks to sign in to Codex.',
    (tester) async {
      final backend = notAnsweringYet();
      await startFirst(tester, backend);
      await answerWith(
        tester,
        backend,
        readingWith(
          missing: [claudeMissing, antigravityMissing],
          signedOut: [AgentKind.codex, grok],
          signInWays: grokWays,
        ),
      );
      await letItMove(tester);
      await click(tester, 'Another agent');
      await clickTile(tester, 'Grok Build');

      await click(tester, 'Another agent');
      await clickTile(tester, 'Codex');

      expect(firstSays(tester), signInToCodex);
    },
    variant: windows,
  );

  testWidgets(
    "Given Windows' first start in a window 400 by 800, the phone's frame, with Try a demo, Codex here and signed out, the other agents missing, "
    'when the window opens, '
    'then a click reaches Sign in, Another agent and Try a demo.',
    (tester) async {
      final backend = FakeBackend(described: FakeAgents.registry)
        ..machine = readingWith(
          missing: [claudeMissing, antigravityMissing, grokMissing],
          signedOut: [AgentKind.codex],
        );

      await startFirst(
        tester,
        backend,
        window: const Size(400, 800),
        overrides: [tryDemoProvider.overrideWithValue(() {})],
      );
      await letItMove(tester);

      expect(
        [
          for (final words in ['Sign in', 'Another agent', 'Try a demo'])
            if (firstButton(words).hitTestable().evaluate().isNotEmpty) words,
        ],
        ['Sign in', 'Another agent', 'Try a demo'],
      );
    },
    variant: windows,
  );
}
