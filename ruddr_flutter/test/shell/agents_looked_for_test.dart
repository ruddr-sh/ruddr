import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_flutter/src/backend/backend.dart' show Refused;
import 'package:ruddr_flutter/src/backend/fake_backend.dart';
import 'package:ruddr_flutter/src/model/chat.dart';
import 'package:ruddr_flutter/src/model/machine.dart';
import 'package:ruddr_flutter/src/shell/first_minutes.dart';

import '../support/app.dart';
import '../support/first_minutes.dart';
import '../support/motion.dart' show eachFrame, motionLimit, stepsEachFrameTo;
import 'agent_card_test.dart' show openAgents;
import 'first_minutes_test.dart'
    show
        antigravityMissing,
        claudeMissing,
        everyAgentMissing,
        grokMissing,
        newChatOn,
        opacityOf,
        programs;
import 'one_agent_test.dart' show offered, openNewChat, pcWith;

// An agent you install, remove or sign in to yourself is seen while Ruddr
// runs (S864; startup.md, *The first minutes*): the app has the server look
// for the agents every few seconds while the first minutes stand on one, and
// as a new chat opens; and one that couldn't say whether you're signed in is
// asked again, never taken for signed out.

/// Windows, a Mac and Linux, each in a run of its own.
final onEachDesktop = TargetPlatformVariant.desktop();

/// A machine with no agent.
final noAgent = readingWith(missing: everyAgentMissing);

/// The machine once Codex alone is there, [signedOut] or not, and [unread]
/// what it's told as while it didn't say so itself.
Machine withCodex({bool signedOut = false, AgentSignInUnread? unread}) =>
    readingWith(
      missing: [claudeMissing, antigravityMissing, grokMissing],
      signedOut: [if (signedOut) AgentKind.codex],
      signInUnread: [?unread],
    );

/// Lets the next look for the agents come, and what it finds show.
Future<void> letItLook(WidgetTester tester) async {
  await tester.pump(FirstMinutesView.lookEvery);
  await letItMove(tester);
}

/// Clicks the view's button saying [words], and lets it move.
Future<void> click(WidgetTester tester, String words) async {
  await tester.tap(firstButton(words));
  await letItMove(tester);
}

void main() {
  group(
    'Given a first start on a machine with no agent, asking which you use,',
    () {
      late FakeBackend backend;

      setUp(() => backend = notAnsweringYet());

      /// Opens the window at the four tiles.
      Future<void> startAtTiles(WidgetTester tester) async {
        await startFirst(tester, backend);
        await answerWith(tester, backend, noAgent);
        await letItMove(tester);
      }

      testWidgets('when you install Codex yourself and sign in to it, '
          'then a new chat opens on Codex by itself.', (tester) async {
        await startAtTiles(tester);

        backend.agentsFound = (_) => withCodex();
        await letItLook(tester);

        expect(newChatOn(tester), AgentKind.codex);
      }, variant: onEachDesktop);

      testWidgets(
        "when you install Codex yourself, and it says you're signed out, "
        'then it asks to sign in to Codex.',
        (tester) async {
          await startAtTiles(tester);

          backend.agentsFound = (_) => withCodex(signedOut: true);
          await letItLook(tester);

          expect(firstSays(tester).first, 'Sign in to Codex');
        },
        variant: onEachDesktop,
      );

      testWidgets(
        "when you install Codex yourself, and it hasn't said yet whether you're signed in, "
        'then the four tiles stand.',
        (tester) async {
          await startAtTiles(tester);

          backend.agentsFound = (_) =>
              withCodex(unread: const AgentSignInUnread(AgentKind.codex));
          await letItLook(tester);

          expect(
            [firstSays(tester).first, ...firstSays(tester).skip(2)],
            ['Which agent do you use?', ...programs],
          );
        },
        variant: onEachDesktop,
      );

      testWidgets(
        'when the server is asked to look and fails, and then finds Codex, '
        'then a new chat opens on Codex.',
        (tester) async {
          await startAtTiles(tester);
          backend.agentsFound = (_) => throw const Refused('out of reach');
          await letItLook(tester);

          backend.agentsFound = (_) => withCodex();
          await letItLook(tester);

          expect(newChatOn(tester), AgentKind.codex);
        },
        variant: onEachDesktop,
      );
    },
  );

  testWidgets("Given a first start asking to sign in to Codex, "
      'when you remove Codex, '
      'then it asks which agent you use, over the four tiles.', (tester) async {
    final backend = notAnsweringYet();
    await startFirst(tester, backend);
    await answerWith(tester, backend, withCodex(signedOut: true));
    await letItMove(tester);

    backend.agentsFound = (_) => noAgent;
    await letItLook(tester);

    expect(
      [firstSays(tester).first, ...firstSays(tester).skip(2)],
      ['Which agent do you use?', ...programs],
    );
  }, variant: onEachDesktop);

  testWidgets('Given a first start that went on to a new chat on Codex, '
      'when a minute passes, '
      'then the server is asked to look no more.', (tester) async {
    final backend = notAnsweringYet();
    await startFirst(tester, backend);
    await answerWith(tester, backend, withCodex(signedOut: true));
    await letItMove(tester);
    backend.agentSignedIn(AgentKind.codex);
    await letItMove(tester);
    final before = backend.agentLooks;

    await tester.pump(const Duration(minutes: 1));

    expect(backend.agentLooks, before);
  }, variant: onEachDesktop);

  group(
    "Given a first start on a machine with Codex alone, which didn't say whether you're signed in, as it took too long to answer,",
    () {
      late FakeBackend backend;

      setUp(() => backend = notAnsweringYet());

      Future<void> start(WidgetTester tester) async {
        await startFirst(tester, backend);
        await answerWith(
          tester,
          backend,
          withCodex(
            unread: const AgentSignInUnread(
              AgentKind.codex,
              why: 'it took too long to answer',
            ),
          ),
        );
        await letItMove(tester);
      }

      testWidgets(
        'when it stands there, '
        "then it says so and why, with Try again and Another agent, and asks for no sign-in.",
        (tester) async {
          await start(tester);

          expect(firstSays(tester), [
            'Codex',
            "Codex didn't say whether you're signed in: it took too long to "
                'answer.',
            'Try again',
            'Another agent',
          ]);
        },
        variant: onEachDesktop,
      );

      testWidgets('when Try again is clicked, '
          'then Codex is asked, Asking Codex… in its place.', (tester) async {
        final held = Completer<void>();
        addTearDown(held.complete);
        backend.signInReadHeld = held.future;
        await start(tester);

        await click(tester, 'Try again');

        expect(
          [backend.signInsRead.single.name, ...firstSays(tester).skip(2)],
          ['codex', 'Asking Codex…'],
        );
      }, variant: onEachDesktop);

      testWidgets(
        "when Try again is clicked, and Codex answers that you're in, "
        'then a new chat opens on Codex.',
        (tester) async {
          backend.signInRead = (_) => withCodex();
          await start(tester);

          await click(tester, 'Try again');

          expect(newChatOn(tester), AgentKind.codex);
        },
        variant: onEachDesktop,
      );

      testWidgets(
        "when Try again is clicked, and Codex answers that you're out, "
        'then it asks to sign in to Codex.',
        (tester) async {
          backend.signInRead = (_) => withCodex(signedOut: true);
          await start(tester);

          await click(tester, 'Try again');

          expect(firstSays(tester).first, 'Sign in to Codex');
        },
        variant: onEachDesktop,
      );

      testWidgets("when Try again is clicked, and it can't be asked again, "
          'then Try again stands once more.', (tester) async {
        await start(tester);

        await click(tester, 'Try again');

        expect(firstSays(tester).skip(2), ['Try again', 'Another agent']);
      }, variant: onEachDesktop);

      testWidgets('when Another agent is clicked, '
          'then it asks which agent you use, over the four tiles.', (
        tester,
      ) async {
        await start(tester);

        await click(tester, 'Another agent');

        expect(
          [firstSays(tester).first, ...firstSays(tester).skip(2)],
          ['Which agent do you use?', ...programs],
        );
      }, variant: onEachDesktop);
    },
  );

  testWidgets(
    "Given a first start on a machine with Codex alone, which didn't say whether you're signed in, "
    "when Codex says that you're out, "
    "then its sign-in's words fade in, as another view's do.",
    (tester) async {
      final backend = notAnsweringYet();
      await startFirst(tester, backend);
      await answerWith(
        tester,
        backend,
        withCodex(
          unread: const AgentSignInUnread(
            AgentKind.codex,
            why: 'it took too long to answer',
          ),
        ),
      );
      await letItMove(tester);

      backend.machine = withCodex(signedOut: true);
      await deliver(tester);
      final comes = await eachFrame(
        tester,
        motionLimit,
        () => opacityOf(tester, 'Sign in to Codex'),
      );

      expect(comes, stepsEachFrameTo(1));
    },
    variant: onEachDesktop,
  );

  testWidgets(
    "Given a first start on a machine with Claude and Codex, signed in to both, "
    "when Codex says so, and Claude didn't answer in its time, "
    'then a new chat opens on Claude, the first of the two.',
    (tester) async {
      final backend = notAnsweringYet();
      await startFirst(tester, backend);

      await answerWith(
        tester,
        backend,
        readingWith(
          missing: [antigravityMissing, grokMissing],
          signInUnread: const [
            AgentSignInUnread(
              AgentKind.claude,
              why: 'it took too long to answer',
            ),
          ],
        ),
      );
      await letItMove(tester);

      expect(newChatOn(tester), AgentKind.claude);
    },
    variant: onEachDesktop,
  );

  testWidgets(
    'Given a PC with Codex alone, and you installed Claude since, '
    'when a new chat opens, and its Agent row, '
    'then Claude drops down beside Codex, and the chat stands on it, the first of the two.',
    (tester) async {
      final backend = pcWith({AgentKind.codex});
      await pumpApp(tester, backend: backend);
      backend.agentsFound = (machine) {
        backend.describe(
          FakeAgents.on(here: {AgentKind.claude, AgentKind.codex}),
        );
        return machine;
      };

      await openNewChat(tester);
      await openAgents(tester);

      expect(offered(tester), 'Claude ✓, Codex');
    },
  );
}
