import 'dart:convert';

import 'package:flutter/gestures.dart' show kDoubleTapTimeout;
import 'dart:async';

import 'package:clock/clock.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_flutter/src/demo/demo_backend.dart';
import 'package:ruddr_flutter/src/demo/demo_terminal.dart';
import 'package:ruddr_flutter/src/demo/demo_world.dart';
import 'package:ruddr_flutter/src/model/chat.dart' show ChatId;
import 'package:ruddr_flutter/src/model/live_terminal.dart';
import 'package:ruddr_flutter/src/model/role.dart';
import 'package:ruddr_flutter/src/model/thread.dart' show ToolCall;
import 'package:ruddr_flutter/src/phone/emergency_screen.dart'
    show EmergencyScreen;
import 'package:ruddr_flutter/src/shell/chat_menu.dart' show ChatMenuButton;
import 'package:ruddr_flutter/src/shell/agent_card.dart'
    show RoleValue, RunsOnCard;
import 'package:ruddr_flutter/src/shell/chat_terminals.dart'
    show TerminalsSheet;
import 'package:ruddr_flutter/src/shell/live_terminal.dart'
    show hasLiveTerminal;
import 'package:ruddr_flutter/src/shell/role_menu.dart' show RoleMenuPanel;

import '../support/app.dart' show sendFromComposer, showChat, tapPlus;
import '../support/chat_menu.dart' show menuItem, menuOf;
import '../support/templates.dart' show buttonSaying, inTeamSheet, itemSaying;
import '../support/terminal.dart';
import '../support/threads.dart' show iconNamed;
import 'demo_root_test.dart'
    show letBeats, leaveTheDemo, letTheDemoMove, openOnPairing, tryTheDemo;

// The demo's terminals (A399; phone.md, *A demo*): every chat's agent's
// own, which opens on its last command and what it printed, and each New
// terminal of yours, on its prompt in its chat's folder. What you type
// shows, and Enter gives the prompt back: ls lists the project's made-up
// files, git status says its branch and what isn't committed on it, clear
// clears, and anything else says that the demo runs nothing. An agent at work
// as the demo opens stands on the command its chat says it runs (A651).

/// The agent's terminal on the phone's screen.
Finder get agentTerminal => find.byType(EmergencyScreen);

/// The sheet of your terminals.
Finder get yourTerminals => find.byType(TerminalsSheet);

/// Opens the demo on Home, then [chat] over it.
Future<void> openInTheDemo(WidgetTester tester, ChatId chat) async {
  await openOnPairing(tester);
  await tryTheDemo(tester);
  await showChat(tester, chat);
}

/// Taps the open chat's ⋮, then its menu's [item], and lets what it opens
/// come.
Future<void> chooseInItsMenu(WidgetTester tester, String item) async {
  await tester.tap(
    find.descendant(
      of: find.byType(ChatMenuButton),
      matching: iconNamed('More'),
    ),
  );
  await letTheDemoMove(tester);
  await tester.tap(menuItem(item));
  await letTheDemoMove(tester);
}

/// Taps into the terminal [view] shows, which brings the keyboard up for
/// it, then types [text] on the keyboard, with no Enter.
Future<void> typeOnto(WidgetTester tester, Finder view, String text) async {
  await tester.tapAt(terminalShows(tester, view).center);
  await tester.pump(kDoubleTapTimeout);
  // The keyboard's field keeps two spaces before what you type, as the
  // phone's keys read a Backspace from them.
  tester.testTextInput.enterText('  $text');
  await tester.pump();
}

/// Types [line] into the terminal [view] shows, as [typeOnto] does, and the
/// keyboard's Enter, and lets what the terminal prints draw.
Future<void> typeIn(WidgetTester tester, Finder view, String line) async {
  await typeOnto(tester, view, line);
  await tester.testTextInput.receiveAction(TextInputAction.done);
  await letTheDemoMove(tester);
}

/// Types [typed] into [chat]'s agent's terminal in [demo], from a view 80
/// by 24, and lets go of it once it printed [printed].
Future<void> typeIntoAgents(
  DemoBackend demo,
  ChatId chat,
  String typed, {
  required String printed,
}) async {
  final keys = StreamController<TerminalViewEvent>();
  final shown = Completer<void>();
  final watch = demo.terminal(chat, keys.stream).listen((event) {
    if (event case TerminalOutput(
      :final bytes,
    ) when utf8.decode(bytes).contains(printed) && !shown.isCompleted) {
      shown.complete();
    }
  });
  keys
    ..add(const TerminalViewSized(cols: 80, rows: 24))
    ..add(TerminalTyped(utf8.encode(typed)));
  await shown.future.timeout(const Duration(minutes: 1));
  await watch.cancel();
  await keys.close();
}

/// What [chat]'s agent's terminal in [demo] opens on, as a view 80 by 24
/// reads it first.
Future<String> agentsOpensOn(DemoBackend demo, ChatId chat) async {
  final first = await demo
      .terminal(chat, Stream.value(const TerminalViewSized(cols: 80, rows: 24)))
      .take(2)
      .toList()
      .timeout(const Duration(minutes: 1));
  return utf8
      .decode((first.last as TerminalOutput).bytes)
      .replaceAll('\r\n', '\n');
}

void main() {
  group(
    "Given an Android phone that holds no token, in the demo, Search's chat open,",
    () {
      testWidgets(
        "when Agent's terminal is chosen in its menu, "
        "then its agent's terminal shows its last command, npm test -- search, what it printed, and its prompt in harbor's folder.",
        (tester) async {
          await openInTheDemo(tester, DemoWorld.searchId);

          await chooseInItsMenu(tester, "Agent's terminal");

          expect(
            terminalText(tester, agentTerminal),
            '/work/harbor \$ npm test -- search\n'
            'PASS  test/search/match.test.ts\n'
            'Tests: 12 passed, 12 total\n'
            '/work/harbor \$',
          );
        },
      );

      testWidgets('when New terminal is chosen in its menu, '
          "then a terminal of yours opens on its prompt in harbor's folder.", (
        tester,
      ) async {
        await openInTheDemo(tester, DemoWorld.searchId);

        await chooseInItsMenu(tester, 'New terminal');

        expect(terminalText(tester, yourTerminals), '/work/harbor \$');
      });
    },
  );

  group(
    "Given an Android phone that holds no token, in the demo, Search's New terminal open,",
    () {
      testWidgets(
        'when ls is typed, and Enter, '
        "then it shows ls after the prompt, harbor's made-up files under it, and the prompt again.",
        (tester) async {
          await openInTheDemo(tester, DemoWorld.searchId);
          await chooseInItsMenu(tester, 'New terminal');

          await typeIn(tester, yourTerminals, 'ls');

          expect(
            terminalText(tester, yourTerminals),
            '/work/harbor \$ ls\n'
            'README.md  docs  package.json  src  test\n'
            '/work/harbor \$',
          );
        },
      );

      testWidgets('when git status is typed, and Enter, '
          'then it says the tree is clean, and gives the prompt back.', (
        tester,
      ) async {
        await openInTheDemo(tester, DemoWorld.searchId);
        await chooseInItsMenu(tester, 'New terminal');

        await typeIn(tester, yourTerminals, 'git status');

        expect(
          terminalText(tester, yourTerminals),
          '/work/harbor \$ git status\n'
          'On branch search-every-word\n'
          'nothing to commit, working tree clean\n'
          '/work/harbor \$',
        );
      });

      testWidgets(
        'when ls and Enter are typed, and after them clear and Enter, '
        'then it shows its prompt alone.',
        (tester) async {
          await openInTheDemo(tester, DemoWorld.searchId);
          await chooseInItsMenu(tester, 'New terminal');

          await typeIn(tester, yourTerminals, 'ls');
          await typeIn(tester, yourTerminals, 'clear');

          expect(terminalText(tester, yourTerminals), '/work/harbor \$');
        },
      );

      testWidgets('when npm start is typed, and Enter, '
          'then it says the demo runs no commands, and gives the prompt back.', (
        tester,
      ) async {
        await openInTheDemo(tester, DemoWorld.searchId);
        await chooseInItsMenu(tester, 'New terminal');

        await typeIn(tester, yourTerminals, 'npm start');

        expect(
          terminalText(tester, yourTerminals),
          '/work/harbor \$ npm start\n'
          'The demo runs no commands. Paired with your PC, this terminal runs them.\n'
          '/work/harbor \$',
        );
      });
    },
  );

  testWidgets(
    "Given an Android phone that holds no token, in the demo, Search's agent's terminal open, "
    'when git status is typed, and Enter, '
    'then it says the tree is clean under what its agent ran, and gives the prompt back.',
    (tester) async {
      await openInTheDemo(tester, DemoWorld.searchId);
      await chooseInItsMenu(tester, "Agent's terminal");

      await typeIn(tester, agentTerminal, 'git status');

      expect(
        terminalText(tester, agentTerminal),
        '/work/harbor \$ npm test -- search\n'
        'PASS  test/search/match.test.ts\n'
        'Tests: 12 passed, 12 total\n'
        '/work/harbor \$ git status\n'
        'On branch search-every-word\n'
        'nothing to commit, working tree clean\n'
        '/work/harbor \$',
      );
    },
  );

  testWidgets(
    "Given an Android phone that holds no token, in the demo, Onboarding's reviewer's chat open, "
    "when Agent's terminal is chosen in its menu, "
    "then its agent's terminal shows git diff main -- src/layers and what it printed, then the sed its chat says it is at work on, with no prompt after it.",
    (tester) async {
      await openInTheDemo(tester, DemoWorld.reviewerId);

      await chooseInItsMenu(tester, "Agent's terminal");

      expect(
        terminalText(tester, agentTerminal),
        '/work/atlas \$ git diff main -- src/layers\n'
        'diff --git a/src/layers/samples.ts b/src/layers/samples.ts\n'
        'new file mode 100644\n'
        '+export const samples = [roads, rivers, towns];\n'
        "/work/atlas \$ sed -n '1,120p' src/layers/samples.ts",
      );
    },
  );

  testWidgets(
    "Given an Android phone that holds no token, in the demo, git status typed into Search's agent's terminal, "
    "when Back, Start fresh and Agent's terminal are chosen, "
    "then its fresh agent's terminal opens on its prompt alone, as that agent ran nothing yet.",
    (tester) async {
      await openInTheDemo(tester, DemoWorld.searchId);
      await chooseInItsMenu(tester, "Agent's terminal");
      await typeIn(tester, agentTerminal, 'git status');
      await tester.binding.handlePopRoute();
      await letTheDemoMove(tester);

      await chooseInItsMenu(tester, 'Start fresh');
      await chooseInItsMenu(tester, "Agent's terminal");

      expect(terminalText(tester, agentTerminal), '/work/harbor \$');
    },
  );

  testWidgets(
    "Given an Android phone that holds no token, in the demo, a message sent to Search, "
    "when Start fresh is chosen as its agent thinks, its turn's beats pass, and Agent's terminal is chosen, "
    "then its fresh agent's terminal opens on its prompt alone, the old turn's command never run in it.",
    (tester) async {
      await openInTheDemo(tester, DemoWorld.searchId);
      await sendFromComposer(tester, 'Run the lint on the search code.');

      await chooseInItsMenu(tester, 'Start fresh');
      await letBeats(tester, 3);
      await chooseInItsMenu(tester, "Agent's terminal");

      expect(terminalText(tester, agentTerminal), '/work/harbor \$');
    },
  );

  testWidgets(
    "Given an Android phone that holds no token, in the demo, git status typed into Search's agent's terminal, then Start fresh, and ls typed into its fresh agent's, "
    "when Back and Undo are tapped, and Agent's terminal is chosen, "
    'then the terminal of the session Undo put back stands as it was, with git status, none of the fresh one\'s ls in it.',
    (tester) async {
      await openInTheDemo(tester, DemoWorld.searchId);
      await chooseInItsMenu(tester, "Agent's terminal");
      await typeIn(tester, agentTerminal, 'git status');
      await tester.binding.handlePopRoute();
      await letTheDemoMove(tester);
      await chooseInItsMenu(tester, 'Start fresh');
      await chooseInItsMenu(tester, "Agent's terminal");
      await typeIn(tester, agentTerminal, 'ls');

      await tester.binding.handlePopRoute();
      await letTheDemoMove(tester);
      await tester.tap(find.text('Undo'));
      await letTheDemoMove(tester);
      await chooseInItsMenu(tester, "Agent's terminal");

      expect(
        terminalText(tester, agentTerminal),
        '/work/harbor \$ npm test -- search\n'
        'PASS  test/search/match.test.ts\n'
        'Tests: 12 passed, 12 total\n'
        '/work/harbor \$ git status\n'
        'On branch search-every-word\n'
        'nothing to commit, working tree clean\n'
        '/work/harbor \$',
      );
    },
  );

  testWidgets(
    "Given an Android phone that holds no token, in the demo, a message sent to Search's fresh agent, "
    "when Undo is tapped as that agent thinks, the turn's beats pass, and Agent's terminal is chosen, "
    "then the terminal of the session Undo put back opens on its last command, the undone turn's never run in it.",
    (tester) async {
      await openInTheDemo(tester, DemoWorld.searchId);
      await chooseInItsMenu(tester, 'Start fresh');
      await sendFromComposer(tester, 'Run the lint on the search code.');

      await tester.tap(find.text('Undo'));
      await letTheDemoMove(tester);
      await letBeats(tester, 4);
      await chooseInItsMenu(tester, "Agent's terminal");

      expect(
        terminalText(tester, agentTerminal),
        '/work/harbor \$ npm test -- search\n'
        'PASS  test/search/match.test.ts\n'
        'Tests: 12 passed, 12 total\n'
        '/work/harbor \$',
      );
    },
  );

  testWidgets(
    "Given an Android phone that holds no token, in the demo, git status typed into the terminal of Search's fresh agent, "
    "when Back and Undo are tapped, then Start fresh and Agent's terminal chosen, "
    "then the new fresh agent's terminal opens on its prompt alone, as it ran nothing yet.",
    (tester) async {
      await openInTheDemo(tester, DemoWorld.searchId);
      await chooseInItsMenu(tester, 'Start fresh');
      await chooseInItsMenu(tester, "Agent's terminal");
      await typeIn(tester, agentTerminal, 'git status');

      await tester.binding.handlePopRoute();
      await letTheDemoMove(tester);
      await tester.tap(find.text('Undo'));
      await letTheDemoMove(tester);
      await chooseInItsMenu(tester, 'Start fresh');
      await chooseInItsMenu(tester, "Agent's terminal");

      expect(terminalText(tester, agentTerminal), '/work/harbor \$');
    },
  );

  testWidgets(
    "Given an Android phone that holds no token, in the demo, Search's chat open, "
    "when a message is sent, its turn runs to its reply, and Agent's terminal is chosen, "
    "then its agent's terminal opens on the command that turn ran, npm run lint -- src/search, and what it printed.",
    (tester) async {
      await openInTheDemo(tester, DemoWorld.searchId);

      await sendFromComposer(tester, 'Run the lint on the search code.');
      await letBeats(tester, 3);
      await chooseInItsMenu(tester, "Agent's terminal");

      expect(
        terminalText(tester, agentTerminal),
        '/work/harbor \$ npm run lint -- src/search\n'
        '0 problems in src/search\n'
        '/work/harbor \$',
      );
    },
  );

  testWidgets(
    "Given an Android phone that holds no token, in the demo, a message sent to Search, its agent's terminal open, "
    'when its turn runs to its reply, '
    'then the terminal shows the command it ran, npm run lint -- src/search, and what it printed, under its last.',
    (tester) async {
      await openInTheDemo(tester, DemoWorld.searchId);
      await sendFromComposer(tester, 'Run the lint on the search code.');
      await chooseInItsMenu(tester, "Agent's terminal");

      await letBeats(tester, 3);

      expect(
        terminalText(tester, agentTerminal),
        '/work/harbor \$ npm test -- search\n'
        'PASS  test/search/match.test.ts\n'
        'Tests: 12 passed, 12 total\n'
        '/work/harbor \$ npm run lint -- src/search\n'
        '0 problems in src/search\n'
        '/work/harbor \$',
      );
    },
  );

  group(
    "Given an Android phone that holds no token, in the demo, a message sent to Search, its agent's terminal open,",
    () {
      testWidgets(
        'when git st is typed, its turn runs to its reply, and atus and Enter are typed, '
        'then the command it ran stands above your line, and git status runs whole.',
        (tester) async {
          await openInTheDemo(tester, DemoWorld.searchId);
          await sendFromComposer(tester, 'Run the lint on the search code.');
          await chooseInItsMenu(tester, "Agent's terminal");

          await typeOnto(tester, agentTerminal, 'git st');
          await letBeats(tester, 3);
          await typeIn(tester, agentTerminal, 'atus');

          expect(
            terminalText(tester, agentTerminal),
            '/work/harbor \$ npm test -- search\n'
            'PASS  test/search/match.test.ts\n'
            'Tests: 12 passed, 12 total\n'
            '/work/harbor \$ npm run lint -- src/search\n'
            '0 problems in src/search\n'
            '/work/harbor \$ git status\n'
            'On branch search-every-word\n'
            'nothing to commit, working tree clean\n'
            '/work/harbor \$',
          );
        },
      );

      testWidgets(
        'when a line too long for one row of the screen is typed, and its turn runs to its reply, '
        'then that line stands once, whole, under the command it ran.',
        (tester) async {
          const long =
              'git log --oneline --decorate --graph --all -- src/search/match.ts src/search/index.ts';
          await openInTheDemo(tester, DemoWorld.searchId);
          await sendFromComposer(tester, 'Run the lint on the search code.');
          await chooseInItsMenu(tester, "Agent's terminal");

          await typeOnto(tester, agentTerminal, long);
          await letBeats(tester, 3);

          expect(
            terminalText(tester, agentTerminal),
            '/work/harbor \$ npm test -- search\n'
            'PASS  test/search/match.test.ts\n'
            'Tests: 12 passed, 12 total\n'
            '/work/harbor \$ npm run lint -- src/search\n'
            '0 problems in src/search\n'
            '/work/harbor \$ $long',
          );
        },
      );
    },
  );

  testWidgets(
    "Given an Android phone that holds no token, in the demo, ls typed into Search's agent's terminal, "
    "when Leave is tapped, Try a demo again, and Agent's terminal chosen in Search's menu, "
    'then its terminal starts afresh, on its last command and its prompt.',
    (tester) async {
      await openInTheDemo(tester, DemoWorld.searchId);
      await chooseInItsMenu(tester, "Agent's terminal");
      await typeIn(tester, agentTerminal, 'ls');
      await tester.binding.handlePopRoute();
      await letTheDemoMove(tester);
      await tester.binding.handlePopRoute();
      await letTheDemoMove(tester);

      await leaveTheDemo(tester);
      await tryTheDemo(tester);
      await showChat(tester, DemoWorld.searchId);
      await chooseInItsMenu(tester, "Agent's terminal");

      expect(
        terminalText(tester, agentTerminal),
        '/work/harbor \$ npm test -- search\n'
        'PASS  test/search/match.test.ts\n'
        'Tests: 12 passed, 12 total\n'
        '/work/harbor \$',
      );
    },
  );

  testWidgets('Given an Android phone that holds no token, in the demo, '
      "when each of its chats' menus is opened, "
      "then each offers Agent's terminal.", (tester) async {
    await openOnPairing(tester);
    await tryTheDemo(tester);

    final offered = <String, bool>{};
    for (final (name, chat) in [
      ('Map tiles', DemoWorld.mapTilesId),
      ('Docs pass', DemoWorld.docsPassId),
      ('Release notes', DemoWorld.releaseNotesId),
      ('Onboarding', DemoWorld.onboardingId),
      ('Search', DemoWorld.searchId),
      ('Pricing table', DemoWorld.pricingTableId),
      ("Onboarding's implementer", DemoWorld.implementerId),
      ("Onboarding's reviewer", DemoWorld.reviewerId),
    ]) {
      await showChat(tester, chat);
      await tester.tap(
        find.descendant(
          of: find.byType(ChatMenuButton),
          matching: iconNamed('More'),
        ),
      );
      await letTheDemoMove(tester);
      offered[name] = menuOf(tester).split(', ').contains("Agent's terminal");
      await tester.binding.handlePopRoute();
      await letTheDemoMove(tester);
    }

    expect(offered, {
      'Map tiles': true,
      'Docs pass': true,
      'Release notes': true,
      'Onboarding': true,
      'Search': true,
      'Pricing table': true,
      "Onboarding's implementer": true,
      "Onboarding's reviewer": true,
    });
  });

  testWidgets(
    "Given an Android phone that holds no token, in the demo, Empty's New team open from New chat's Role, "
    "when Start the team is tapped, a beat passes, and Agent's terminal is chosen in its coordinator's menu, "
    "then the coordinator's agent's terminal opens on its prompt in the team's folder.",
    (tester) async {
      await openOnPairing(tester);
      await tryTheDemo(tester);
      await tapPlus(tester);
      await letTheDemoMove(tester);
      await tester.tap(
        find.descendant(
          of: find.byType(RunsOnCard),
          matching: find.byType(RoleValue),
        ),
      );
      await letTheDemoMove(tester);
      final empty = find.descendant(
        of: find.byType(RoleMenuPanel),
        matching: itemSaying('Empty'),
      );
      await tester.ensureVisible(empty);
      await tester.tap(empty);
      await letTheDemoMove(tester);

      await tester.tap(inTeamSheet(buttonSaying('Start the team')));
      await letTheDemoMove(tester);
      await letBeats(tester, 1);
      await chooseInItsMenu(tester, "Agent's terminal");

      expect(terminalText(tester, agentTerminal), '/work/atlas \$');
    },
  );

  testWidgets('Given the demo, '
      'when a team of a coordinator and an implementer is started in atlas, and a beat passes, '
      "then each of its chats has its agent's terminal.", (tester) async {
    // Made in the test's own zone, whose clock its beat's timers run on.
    final demo = DemoBackend();
    addTearDown(demo.end);

    final lead = await demo.startTeam(
      DemoWorld.atlas.folder,
      const TeamTemplate(
        name: 'atlas-team',
        coordinator: TeamAgent(role: 'coordinator'),
        members: [TeamAgent(role: 'implementer')],
      ),
    );
    await tester.pump(DemoBackend.beat);

    expect(
      (
        coordinator: hasLiveTerminal(
          demo.chats.singleWhere((chat) => chat.id == lead),
        ),
        implementer: hasLiveTerminal(
          demo.chats.singleWhere((chat) => chat.coordinator == lead),
        ),
      ),
      (coordinator: true, implementer: true),
    );
  });

  group('Given the demo,', () {
    late DemoBackend demo;

    setUp(() {
      demo = DemoBackend();
      addTearDown(demo.end);
    });

    test(
      'when a terminal of yours is started from Search, and Search archived and reopened, '
      'then Search lists no terminal of yours.',
      () async {
        await demo.startChatTerminal(DemoWorld.searchId);
        await demo.archive(DemoWorld.searchId);
        await demo.reopen(DemoWorld.searchId);
        final listed = await demo
            .watchChatTerminals(DemoWorld.searchId)
            .first
            .timeout(const Duration(minutes: 1));

        expect(listed, isEmpty);
      },
    );

    test('when a terminal of yours is started from Search, and Search deleted, '
        'then the demo holds no terminal of yours.', () async {
      await demo.startChatTerminal(DemoWorld.searchId);
      await demo.deleteChat(DemoWorld.searchId);

      expect(demo.chatTerminals, isEmpty);
    });

    test(
      "when Search is started fresh, git status typed into its agent's terminal, and Search started fresh again, "
      "then its agent's terminal opens on its prompt alone.",
      () async {
        await demo.startFresh(DemoWorld.searchId);
        await typeIntoAgents(
          demo,
          DemoWorld.searchId,
          'git status\r',
          printed: 'working tree clean',
        );
        await demo.startFresh(DemoWorld.searchId);
        final opensOn = await agentsOpensOn(demo, DemoWorld.searchId);

        expect(opensOn, '/work/harbor \$ ');
      },
    );

    test(
      "when Search is paused and resumed, git status typed into its agent's terminal, and Search paused and resumed again, "
      "then its agent's terminal opens on its prompt alone.",
      () async {
        await demo.pause(DemoWorld.searchId);
        await demo.resume(DemoWorld.searchId);
        await typeIntoAgents(
          demo,
          DemoWorld.searchId,
          'git status\r',
          printed: 'working tree clean',
        );
        await demo.pause(DemoWorld.searchId);
        await demo.resume(DemoWorld.searchId);
        final opensOn = await agentsOpensOn(demo, DemoWorld.searchId);

        expect(opensOn, '/work/harbor \$ ');
      },
    );

    test(
      "when Search is archived and reopened, git status typed into its agent's terminal, and Search archived and reopened again, "
      "then its agent's terminal opens on its prompt alone.",
      () async {
        await demo.archive(DemoWorld.searchId);
        await demo.reopen(DemoWorld.searchId);
        await typeIntoAgents(
          demo,
          DemoWorld.searchId,
          'git status\r',
          printed: 'working tree clean',
        );
        await demo.archive(DemoWorld.searchId);
        await demo.reopen(DemoWorld.searchId);
        final opensOn = await agentsOpensOn(demo, DemoWorld.searchId);

        expect(opensOn, '/work/harbor \$ ');
      },
    );
  });

  test(
    'Given the demo at noon, a terminal of yours started from Search, its view open, '
    'when git status is typed in it at 12:05, '
    "then harbor's terminals say it printed last at 12:05.",
    () async {
      var now = DateTime.utc(2026, 12, 21, 12);
      final demo = DemoBackend(clock: Clock(() => now));
      addTearDown(demo.end);
      final terminal = await demo.startChatTerminal(DemoWorld.searchId);
      final keys = StreamController<TerminalViewEvent>();
      final printed = Completer<void>();
      final watch = demo.chatTerminal(terminal.address, keys.stream).listen((
        event,
      ) {
        if (event case TerminalOutput(
          :final bytes,
        ) when utf8.decode(bytes).contains('working tree clean')) {
          printed.complete();
        }
      });
      addTearDown(() async {
        await watch.cancel();
        await keys.close();
      });
      keys.add(const TerminalViewSized(cols: 80, rows: 24));

      now = DateTime.utc(2026, 12, 21, 12, 5);
      keys.add(TerminalTyped(utf8.encode('git status\r')));
      await printed.future.timeout(const Duration(minutes: 1));
      final listed = await demo
          .watchProjectTerminals(DemoWorld.harbor.id)
          .first
          .timeout(const Duration(minutes: 1));

      expect(listed.single.printedAt, DateTime.utc(2026, 12, 21, 12, 5));
    },
  );

  group('Given a shell of the demo\'s in harbor\'s folder,', () {
    late DemoShell shell;

    setUp(() => shell = DemoShell(folder: DemoWorld.harbor.folder));

    test('when lz, Backspace, s and Enter are typed, '
        "then it lists harbor's made-up files, as ls does.", () {
      shell
        ..take(utf8.encode('lz'))
        ..take(utf8.encode(keyBytes.backspace))
        ..take(utf8.encode('s${keyBytes.enter}'));

      expect(
        shell.screen,
        '/work/harbor \$ lz\b \bs\n'
        'README.md  docs  package.json  src  test\n'
        '/work/harbor \$ ',
      );
    });

    test('when ls, Ctrl+C and Enter are typed, '
        'then the line went, and Enter gives the prompt alone.', () {
      shell
        ..take(utf8.encode('ls'))
        ..take(utf8.encode(keyBytes.ctrlC))
        ..take(utf8.encode(keyBytes.enter));

      expect(
        shell.screen,
        '/work/harbor \$ ls^C\n'
        '/work/harbor \$ \n'
        '/work/harbor \$ ',
      );
    });

    test('when ↑, ← and → are pressed, '
        'then it prints nothing.', () {
      final printed = [
        shell.take(utf8.encode(keyBytes.up)),
        shell.take(utf8.encode(keyBytes.left)),
        shell.take(utf8.encode(keyBytes.right)),
      ];

      expect(printed, ['', '', '']);
    });

    test('when Esc alone, then ls and Enter are typed, '
        "then it lists harbor's made-up files, as ls does.", () {
      shell
        ..take(utf8.encode(keyBytes.esc))
        ..take(utf8.encode('ls${keyBytes.enter}'));

      expect(
        shell.screen,
        '/work/harbor \$ ls\n'
        'README.md  docs  package.json  src  test\n'
        '/work/harbor \$ ',
      );
    });

    test(
      'when its agent runs npm run lint -- src/search, printing 0 problems in src/search, '
      'then it shows the command after its prompt, what it printed, and its prompt again.',
      () {
        shell.ran((
          command: 'npm run lint -- src/search',
          printed: '0 problems in src/search',
        ));

        expect(
          shell.screen,
          '/work/harbor \$ npm run lint -- src/search\n'
          '0 problems in src/search\n'
          '/work/harbor \$ ',
        );
      },
    );

    test('when its agent starts npm run lint, '
        'then it stands on the command, with no prompt under it.', () {
      shell.runs('npm run lint');

      expect(shell.screen, '/work/harbor \$ npm run lint\n');
    });

    test(
      'when its agent starts npm run lint, gi is typed, and the command ends, printing 0 problems, '
      'then the command stands once, what it printed under it, and gi after the prompt.',
      () {
        shell
          ..runs('npm run lint')
          ..take(utf8.encode('gi'))
          ..ran((command: 'npm run lint', printed: '0 problems'));

        expect(
          shell.screen,
          '/work/harbor \$ npm run lint\n'
          '0 problems\n'
          '/work/harbor \$ gi',
        );
      },
    );

    test(
      'when gi is typed, and its agent runs git status, printing nothing of its own, '
      'then the run stands with what the shell answers to it, and gi stays under it, after the prompt (L705).',
      () {
        shell
          ..take(utf8.encode('gi'))
          ..ran((command: 'git status', printed: null));

        expect(
          shell.screen,
          '/work/harbor \$ git status\n'
          'On branch search-every-word\n'
          'nothing to commit, working tree clean\n'
          '/work/harbor \$ gi',
        );
      },
    );

    test(
      'when ls and Enter then lz are typed, its agent runs git status, and Backspace, s and Enter are typed, '
      "then the run stands above your second ls, which lists harbor's made-up files as the first did.",
      () {
        shell
          ..take(utf8.encode('ls${keyBytes.enter}lz'))
          ..ran((command: 'git status', printed: null))
          ..take(utf8.encode(keyBytes.backspace))
          ..take(utf8.encode('s${keyBytes.enter}'));

        expect(
          shell.screen,
          '/work/harbor \$ ls\n'
          'README.md  docs  package.json  src  test\n'
          '/work/harbor \$ git status\n'
          'On branch search-every-word\n'
          'nothing to commit, working tree clean\n'
          '/work/harbor \$ lz\b \bs\n'
          'README.md  docs  package.json  src  test\n'
          '/work/harbor \$ ',
        );
      },
    );

    test('when ls is typed with a carriage return and a line feed after it, '
        'then it runs once.', () {
      shell.take(utf8.encode('ls\r\n'));

      expect(
        shell.screen,
        '/work/harbor \$ ls\n'
        'README.md  docs  package.json  src  test\n'
        '/work/harbor \$ ',
      );
    });
  });

  group("Given a shell of the demo's in atlas's folder,", () {
    late DemoShell shell;

    setUp(() => shell = DemoShell(folder: DemoWorld.atlas.folder));

    test(
      "when git status is typed, and Enter, "
      "then it says the branch its chats work on, Map tiles' change and the files they added.",
      () {
        shell.take(utf8.encode('git status${keyBytes.enter}'));

        expect(
          shell.screen,
          '/work/atlas \$ git status\n'
          'On branch welcome-flow\n'
          'Changes not staged for commit:\n'
          '  modified:   src/tiles/cache.ts\n'
          'Untracked files:\n'
          '  docs/welcome.html\n'
          '  src/app/sign-up-hint.tsx\n'
          '  src/layers/samples.ts\n'
          '  test/layers/samples.test.ts\n'
          '/work/atlas \$ ',
        );
      },
    );

    test('when ls docs is typed, and Enter, '
        'then it lists the files in docs.', () {
      shell.take(utf8.encode('ls docs${keyBytes.enter}'));

      expect(
        shell.screen,
        '/work/atlas \$ ls docs\n'
        'getting-started.md  welcome.html\n'
        '/work/atlas \$ ',
      );
    });
  });

  group(
    "Given a shell of the demo's at work on npm test in atlas's folder,",
    () {
      late DemoShell shell;

      setUp(
        () => shell = DemoShell(
          folder: DemoWorld.atlas.folder,
          running: 'npm test',
        ),
      );

      test('when ls is typed, and Enter, '
          'then it says that its agent is at work, and gives no prompt.', () {
        shell.take(utf8.encode('ls${keyBytes.enter}'));

        expect(
          shell.screen,
          '/work/atlas \$ npm test\n'
          'ls\n'
          '${DemoShell.atWork}\n',
        );
      });

      test('when l is typed, and the command ends, '
          'then its prompt comes back with l after it.', () {
        shell
          ..take(utf8.encode('l'))
          ..ended();

        expect(
          shell.screen,
          '/work/atlas \$ npm test\n'
          '/work/atlas \$ l',
        );
      });
    },
  );

  group(
    "Given the demo opened at 14:31 on 21 December 2026, Release notes' agent's terminal showing its last command,",
    () {
      final at = DateTime(2026, 12, 21, 14, 31);
      late DemoBackend demo;

      // A test that reads it while its agent's turn goes on ends it itself, as
      // the tester looks for what is left to run before any teardown.
      setUp(() {
        demo = DemoBackend(clock: Clock.fixed(at));
        addTearDown(demo.end);
        final watch = demo
            .terminal(
              DemoWorld.releaseNotesId,
              Stream.value(const TerminalViewSized(cols: 80, rows: 24)),
            )
            .listen((_) {});
        addTearDown(watch.cancel);
      });

      testWidgets(
        'when its decision is answered A, and its agent starts to settle it, '
        'then the terminal stands on the settle, with no prompt under it.',
        (tester) async {
          await demo.answerDecision(
            DemoWorld.releaseNotesLayoutId,
            version: 1,
            options: const ['A'],
          );

          await tester.pump(DemoBackend.beat);
          demo.end();

          expect(
            demo.screens[DemoWorld.releaseNotesId],
            '/work/tide \$ git log --oneline v2.3..HEAD | wc -l\n'
            '12\n'
            '/work/tide \$ ruddr decision settle release-notes/p1 A\n',
          );
        },
      );

      testWidgets(
        'when its decision is answered A, and its agent has settled it, '
        'then what the settle printed stands under it, and the prompt after.',
        (tester) async {
          await demo.answerDecision(
            DemoWorld.releaseNotesLayoutId,
            version: 1,
            options: const ['A'],
          );

          await tester.pump(DemoBackend.beat);
          await tester.pump(DemoBackend.beat);
          demo.end();

          expect(
            demo.screens[DemoWorld.releaseNotesId],
            '/work/tide \$ git log --oneline v2.3..HEAD | wc -l\n'
            '12\n'
            '/work/tide \$ ruddr decision settle release-notes/p1 A\n'
            'release-notes/p1 · settled on A\n'
            '/work/tide \$ ',
          );
        },
      );

      testWidgets(
        'when its decision is answered A, and Start fresh comes as its agent settles it, '
        "then the fresh agent's terminal opens on its prompt.",
        (tester) async {
          await demo.answerDecision(
            DemoWorld.releaseNotesLayoutId,
            version: 1,
            options: const ['A'],
          );
          await tester.pump(DemoBackend.beat);

          await demo.startFresh(DemoWorld.releaseNotesId);
          final opened = await agentsOpensOn(demo, DemoWorld.releaseNotesId);

          expect(opened, '/work/tide \$ ');
        },
      );
    },
  );

  group(
    'Given the demo opened at 14:31 on 21 December 2026, Docs pass at work on its setup guide,',
    () {
      final at = DateTime(2026, 12, 21, 14, 31);

      testWidgets("when Docs pass's agent's terminal opens, "
          'then it stands on the command its chat says it runs.', (
        tester,
      ) async {
        final demo = DemoBackend(clock: Clock.fixed(at));
        addTearDown(demo.end);

        final opened = await agentsOpensOn(demo, DemoWorld.docsPassId);

        final running = demo
            .itemsOf(DemoWorld.docsPassId)
            .whereType<ToolCall>()
            .singleWhere((call) => call.running);
        expect(
          opened,
          '/work/harbor \$ ls docs\n'
          'changes.md  faq.md  setup.md  usage.md\n'
          '/work/harbor \$ ${running.summary}\n',
        );
      });

      testWidgets(
        "when a message ends that turn, and its agent's terminal opens, "
        'then its prompt stands under the command.',
        (tester) async {
          final demo = DemoBackend(clock: Clock.fixed(at));
          addTearDown(demo.end);
          await demo.send(DemoWorld.docsPassId, 'What is left?');
          await tester.pump(DemoBackend.beat);

          final opened = await agentsOpensOn(demo, DemoWorld.docsPassId);
          demo.end();

          expect(
            opened,
            "/work/harbor \$ sed -n '1,160p' docs/setup.md\n"
            '/work/harbor \$ ',
          );
        },
      );

      testWidgets(
        "when Docs pass has mended the guide, and git status is typed in harbor's terminal, "
        'then it names the guide as changed.',
        (tester) async {
          final demo = DemoBackend(clock: Clock.fixed(at));
          addTearDown(demo.end);
          await demo.send(DemoWorld.docsPassId, 'Mend the guide.');
          for (var beat = 0; beat < 8; beat++) {
            await tester.pump(DemoBackend.beat);
          }
          final yours = await demo.startChatTerminal(DemoWorld.searchId);
          final keys = StreamController<TerminalViewEvent>();
          addTearDown(keys.close);
          final watch = demo
              .chatTerminal(yours.address, keys.stream)
              .listen((_) {});
          addTearDown(watch.cancel);

          keys
            ..add(const TerminalViewSized(cols: 80, rows: 24))
            ..add(TerminalTyped(utf8.encode('git status\r')));
          await tester.pump();

          expect(
            demo.yourScreens[yours.address],
            '/work/harbor \$ git status\n'
            'On branch search-every-word\n'
            'Changes not staged for commit:\n'
            '  modified:   docs/setup.md\n'
            '/work/harbor \$ ',
          );
        },
      );
    },
  );
}
