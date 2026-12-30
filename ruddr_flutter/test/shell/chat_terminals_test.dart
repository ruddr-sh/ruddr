import 'dart:ui' show Tristate;

import 'package:flutter/semantics.dart' show SemanticsAction, SemanticsRole;
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_flutter/src/backend/backend.dart' show Refused;
import 'package:ruddr_flutter/src/backend/fake_backend.dart';
import 'package:ruddr_flutter/src/model/chat.dart';
import 'package:ruddr_flutter/src/model/live_terminal.dart';
import 'package:ruddr_flutter/src/shell.dart';
import 'package:ruddr_flutter/src/shell/chat_area.dart';
import 'package:ruddr_flutter/src/shell/chat_menu.dart';
import 'package:ruddr_flutter/src/shell/chat_terminals.dart';
import 'package:ruddr_flutter/src/shell/composer.dart' show MessageBox;
import 'package:ruddr_flutter/src/shell/decisions_state.dart';
import 'package:ruddr_flutter/src/shell/reopen.dart'
    show reopenArgs, startViewOf;
import 'package:ruddr_flutter/src/shell/screen_view.dart';
import 'package:ruddr_flutter/src/shell/side_panel.dart';
import 'package:ruddr_flutter/src/shell/side_widths.dart';

import '../support/app.dart';
import '../support/chat_terminals.dart';
import '../support/fixtures.dart';
import '../support/keys.dart';
import '../support/motion.dart';
import '../support/chat_menu.dart' show inMenuToast, menuItem;
import '../support/page_fixtures.dart' show PagesPage;
import '../support/pages.dart' show doorTipOf, doorTo, pagesList;
import '../support/semantics.dart';
import '../support/terminal.dart';
import 'warm_chat_test.dart' show panelOf, previewOf, restOn, rowOf;

// A chat's own terminals on the desktop (A257; terminal.md, *A chat's own
// terminals*; design page 38 v10, section 5's D): a door before ⋯ in the
// chat's head, dotted while one printed hidden, opening the side panel with
// their tabs in its head, the chat keeping its least beside it; + and
// Ctrl+Shift+` start another, a tab's × ends one, and each is the agent's
// terminal view, reused, its keys its own once a click takes them.

/// The view of the terminal of yours that shows.
Finder get yourView => yourTerminal;

/// The dot in the tab of the terminal named [name].
Finder dotOf(String name) => find.descendant(
  of: find.ancestor(of: tabOf(name), matching: find.byType(Row)).first,
  matching: find.descendant(
    of: find.byType(PrintedDot),
    matching: find.byType(Container),
  ),
);

/// Lets a terminal the server just started come to its tab and its view.
Future<void> letStart(WidgetTester tester) async {
  await deliver(tester);
  await settle(tester);
}

void main() {
  readsSemantics();

  group(
    'Given Search with two terminals of yours, flutter run, then bash, which printed while hidden,',
    () {
      late FakeBackend backend;

      setUp(() {
        backend = FakeBackend(chats: ChatState.chats)
          ..addChatTerminal(
            ChatTerminal(
              address: 't-run',
              chat: ChatState.search.id,
              name: 'flutter run',
              startedAt: DateTime(2026, 12, 7, 13, 58),
            ),
          )
          ..addChatTerminal(
            ChatTerminal(
              address: 't-bash',
              chat: ChatState.search.id,
              name: 'bash',
              startedAt: DateTime(2026, 12, 7, 14, 2),
              unseen: true,
            ),
          );
      });

      testWidgets(
        'when Search shows, '
        'then its head has Terminals before ⋯, named in its tip (terminal/p5 D).',
        (tester) async {
          await startOnTerminals(tester, backend, chat: ChatState.search.id);

          expect(doorTipOf(PanelKind.terminals, 'Terminals'), findsOneWidget);
          expect(
            tester.getRect(terminalsDoor).right,
            lessThan(tester.getRect(find.byType(ChatMenuButton)).left),
          );
        },
      );

      testWidgets('when Search shows, '
          'then its Terminals is dotted (terminal/p5 D).', (tester) async {
        final semantics = tester.ensureSemantics();
        await startOnTerminals(tester, backend, chat: ChatState.search.id);

        expect(
          find.bySemanticsLabel('Terminals, one printed while hidden'),
          findsOneWidget,
        );
        semantics.dispose();
      });

      testWidgets(
        'when you click Terminals, '
        'then the side panel opens beside Search, which keeps its least (terminal/p5 D).',
        (tester) async {
          await startOnTerminals(tester, backend, chat: ChatState.search.id);

          await openTerminals(tester);

          final chat = tester.getRect(find.byType(ChatArea));
          final panel = tester.getRect(find.byType(SidePanelView));
          expect(chat.width, closeTo(SideWidths.chatLeast * Shell.zoom, 1));
          expect(panel.left, closeTo(chat.right, 1));
        },
      );

      testWidgets(
        'when you click Terminals, '
        'then its tabs read flutter run and bash, bash dotted (terminal/p5 D).',
        (tester) async {
          final semantics = tester.ensureSemantics();
          await startOnTerminals(tester, backend, chat: ChatState.search.id);

          await openTerminals(tester);

          expect(tabsRead(tester), ['flutter run', 'bash']);
          expect(
            find.bySemanticsLabel('bash, printed while hidden'),
            findsOneWidget,
          );
          semantics.dispose();
        },
      );

      testWidgets('when you click Terminals, '
          'then flutter run shows in its terminal view, watched.', (
        tester,
      ) async {
        backend.yourScreens['t-run'] = 'Flutter run key commands.';
        await startOnTerminals(tester, backend, chat: ChatState.search.id);

        await openTerminals(tester);

        expect(
          terminalText(tester, yourView),
          contains('Flutter run key commands.'),
        );
        expect(backend.watchingYours['t-run'], 1);
      });

      testWidgets(
        "when you click Terminals, then bash's tab and Terminals again, "
        'then the side panel closes (A793).',
        (tester) async {
          await startOnTerminals(tester, backend, chat: ChatState.search.id);
          await openTerminals(tester);

          await tester.tap(tabOf('bash'));
          await deliver(tester);
          await settle(tester);
          await openTerminals(tester);

          expect(find.byType(SidePanelView), findsNothing);
          expect(backend.endedTerminals, isEmpty);
        },
      );

      testWidgets('when a screen reader opens the bash tab, '
          'then bash is the selected tab.', (tester) async {
        final semantics = tester.ensureSemantics();
        try {
          await startOnTerminals(tester, backend, chat: ChatState.search.id);
          await openTerminals(tester);

          final tab = screenReaderNodes().singleWhere(
            (node) => node.label == 'bash, printed while hidden',
          );
          tab.owner!.performAction(tab.id, SemanticsAction.tap);
          await deliver(tester);
          await settle(tester);

          final selected = screenReaderNodes().singleWhere(
            (node) => node.role == SemanticsRole.tab && node.label == 'bash',
          );
          expect(selected.flagsCollection.isSelected, Tristate.isTrue);
        } finally {
          semantics.dispose();
        }
      });

      testWidgets('when you click Terminals, then bash\'s tab, '
          'then bash shows, and its dot goes from its tab and the door.', (
        tester,
      ) async {
        final semantics = tester.ensureSemantics();
        await startOnTerminals(tester, backend, chat: ChatState.search.id);
        await openTerminals(tester);

        await tester.tap(tabOf('bash'));
        await deliver(tester);
        await settle(tester);

        expect(backend.watchingYours['t-bash'], 1);
        expect(
          find.bySemanticsLabel(RegExp('printed while hidden')),
          findsNothing,
        );
        semantics.dispose();
      });

      testWidgets('when you click Terminals, then bash\'s tab, '
          'then bash\'s dot fades out a step each frame.', (tester) async {
        await startOnTerminals(tester, backend, chat: ChatState.search.id);
        await openTerminals(tester);

        await tester.tap(tabOf('bash'));
        await tester.pump();
        final fading = await eachFrame(
          tester,
          motionLimit,
          () => drawnOpacityOf(tester, dotOf('bash')),
        );

        expect(fading, stepsEachFrameTo(0));
      });

      testWidgets(
        'when you click Terminals, then +, '
        'then a terminal starts in Search, its tab after bash, showing (terminal/p5 D).',
        (tester) async {
          backend.startedName = 'zsh';
          await startOnTerminals(tester, backend, chat: ChatState.search.id);
          await openTerminals(tester);

          await tester.tap(newTerminalButton);
          await letStart(tester);

          expect(backend.startedTerminals, [ChatState.search.id]);
          expect(tabsRead(tester), ['flutter run', 'bash', 'zsh']);
          expect(backend.watchingYours[backend.chatTerminals.last.address], 1);
        },
      );

      testWidgets(
        'when you click Terminals, then bash\'s ×, '
        'then bash ends, and flutter run stays, showing (A257\'s answer 3).',
        (tester) async {
          await startOnTerminals(tester, backend, chat: ChatState.search.id);
          await openTerminals(tester);
          final mouse = await mouseIn(tester);

          await mouse.moveTo(tester.getCenter(tabOf('bash')));
          await tester.pump();
          await tester.tap(endOf('bash'));
          await deliver(tester);
          await settle(tester);

          expect(backend.endedTerminals, ['t-bash']);
          expect(tabsRead(tester), ['flutter run']);
          expect(backend.watchingYours['t-run'], 1);
        },
      );

      testWidgets('when you click Terminals, then flutter run\'s ×, '
          'then bash shows in its place (A257\'s answer 3).', (tester) async {
        await startOnTerminals(tester, backend, chat: ChatState.search.id);
        await openTerminals(tester);
        final mouse = await mouseIn(tester);

        await mouse.moveTo(tester.getCenter(tabOf('flutter run')));
        await tester.pump();
        await tester.tap(endOf('flutter run'));
        await deliver(tester);
        await settle(tester);

        expect(tabsRead(tester), ['bash']);
        expect(backend.watchingYours['t-bash'], 1);
      });

      testWidgets(
        'when you press Ctrl+Shift+` and type ls, '
        'then a terminal starts in Search, the panel shows it, and ls goes to it (terminal/p5 D).',
        (tester) async {
          backend.startedName = 'zsh';
          await startOnTerminals(tester, backend, chat: ChatState.search.id);

          await pressKey(
            tester,
            LogicalKeyboardKey.backquote,
            ctrl: true,
            shift: true,
          );
          await letStart(tester);
          await tester.sendKeyEvent(LogicalKeyboardKey.keyL);
          await tester.sendKeyEvent(LogicalKeyboardKey.keyS);
          await tester.pump();

          expect(backend.startedTerminals, [ChatState.search.id]);
          expect(tabsRead(tester), ['flutter run', 'bash', 'zsh']);
          expect(
            backend.typedInYours(backend.chatTerminals.last.address),
            'ls',
          );
        },
      );

      testWidgets(
        'when you click Terminals, click into flutter run and press Ctrl+D, '
        'then Ctrl+D goes to its shell (A257\'s answer 2).',
        (tester) async {
          await startOnTerminals(tester, backend, chat: ChatState.search.id);
          await openTerminals(tester);

          await clickIntoTerminal(tester, yourView);
          await pressKey(tester, LogicalKeyboardKey.keyD, ctrl: true);
          await tester.pump();

          expect(backend.typedInYours('t-run'), '\x04');
        },
      );

      testWidgets(
        'when you click Terminals, click into flutter run and press Ctrl+C with nothing selected, '
        'then Ctrl+C goes to its shell, with no question (A257\'s answer 1).',
        (tester) async {
          await startOnTerminals(tester, backend, chat: ChatState.search.id);
          await openTerminals(tester);

          await clickIntoTerminal(tester, yourView);
          await pressKey(tester, LogicalKeyboardKey.keyC, ctrl: true);
          await tester.pump();

          expect(backend.typedInYours('t-run'), keyBytes.ctrlC);
          expect(find.byType(AskCtrlC), findsNothing);
        },
      );

      testWidgets(
        'when you click Terminals, click into flutter run and press Ctrl+`, '
        'then the keys go back to Search\'s box.',
        (tester) async {
          await startOnTerminals(tester, backend, chat: ChatState.search.id);
          await openTerminals(tester);

          await clickIntoTerminal(tester, yourView);
          await pressKey(tester, LogicalKeyboardKey.backquote, ctrl: true);
          await tester.pump();

          expect(backend.typedInYours('t-run'), isEmpty);
          expect(
            tester
                .widget<EditableText>(
                  find.descendant(
                    of: find.byType(MessageBox),
                    matching: find.byType(EditableText),
                  ),
                )
                .focusNode
                .hasFocus,
            isTrue,
          );
        },
      );
    },
  );

  group('Given Search with no terminal of yours,', () {
    late FakeBackend backend;

    setUp(() {
      backend = FakeBackend(chats: ChatState.chats);
    });

    testWidgets('when Search shows, '
        'then its head has no Terminals (terminal/p5 D).', (tester) async {
      await startOnTerminals(tester, backend, chat: ChatState.search.id);

      expect(terminalsDoor, findsNothing);
    });

    testWidgets(
      'when you pick New terminal in its ⋯, '
      'then a terminal starts in Search, and Terminals stands with its panel showing it (terminal/p5 D).',
      (tester) async {
        await startOnTerminals(tester, backend, chat: ChatState.search.id);

        await tester.tap(find.byType(ChatMenuButton));
        await settle(tester);
        await tester.tap(menuItem('New terminal'));
        await letStart(tester);

        expect(backend.startedTerminals, [ChatState.search.id]);
        expect(terminalsDoor, findsOneWidget);
        expect(tabsRead(tester), ['bash']);
      },
    );
  });

  group('Given Search with one terminal of yours, flutter run,', () {
    late FakeBackend backend;

    setUp(() {
      backend = FakeBackend(chats: ChatState.chats)
        ..addChatTerminal(
          ChatTerminal(
            address: 't-run',
            chat: ChatState.search.id,
            name: 'flutter run',
            startedAt: DateTime(2026, 12, 7, 13, 58),
          ),
        );
    });

    testWidgets('when you click Terminals, then flutter run\'s ×, '
        'then the panel closes and Terminals goes (A257\'s answer 3).', (
      tester,
    ) async {
      await startOnTerminals(tester, backend, chat: ChatState.search.id);
      await openTerminals(tester);
      final mouse = await mouseIn(tester);

      await mouse.moveTo(tester.getCenter(tabOf('flutter run')));
      await tester.pump();
      await tester.tap(endOf('flutter run'));
      await deliver(tester);
      await settle(tester);

      expect(find.byType(SidePanelView), findsNothing);
      expect(terminalsDoor, findsNothing);
    });
  });

  group(
    'Given Search\'s team with its Reviewer, and a terminal of yours, flutter run, started from Search,',
    () {
      late FakeBackend backend;

      setUp(() {
        final reviewer = TeamState.member(
          id: 20,
          name: 'Reviewer',
          of: ChatState.search,
          kind: AgentKind.codex,
          seed: 'ab7c',
        );
        backend =
            FakeBackend(
              chats: [
                for (final chat in ChatState.chats)
                  chat.id == ChatState.search.id
                      ? TeamState.teamOf(chat, [reviewer])
                      : chat,
                reviewer,
              ],
            )..addChatTerminal(
              ChatTerminal(
                address: 't-run',
                chat: ChatState.search.id,
                name: 'flutter run',
                startedAt: DateTime(2026, 12, 7, 13, 58),
              ),
            );
      });

      testWidgets('when Reviewer\'s chat shows and you click its Terminals, '
          'then its tab reads flutter run (terminal/p7 B).', (tester) async {
        await startOnTerminals(tester, backend, chat: const ChatId(20));

        await openTerminals(tester);

        expect(tabsRead(tester), ['flutter run']);
      });
    },
  );

  group(
    'Given Search with one terminal of yours, dev server, which printed while hidden, and a server that lists a terminal it starts after its answer,',
    () {
      late FakeBackend backend;

      setUp(() {
        backend = FakeBackend(chats: ChatState.chats)
          ..listsStartedLater = true
          ..addChatTerminal(
            ChatTerminal(
              address: 't-dev',
              chat: ChatState.search.id,
              name: 'dev server',
              startedAt: DateTime(2026, 12, 7, 14, 2),
              unseen: true,
            ),
          );
      });

      testWidgets(
        'when you press Ctrl+Shift+` and the server then lists the bash it started, '
        'then the panel shows bash, and dev server stays printed while hidden.',
        (tester) async {
          await startOnTerminals(tester, backend, chat: ChatState.search.id);

          await pressKey(
            tester,
            LogicalKeyboardKey.backquote,
            ctrl: true,
            shift: true,
          );
          await letStart(tester);
          backend.listStarted();
          await letStart(tester);

          expect(
            (
              bash: backend.watchingYours[backend.chatTerminals.last.address],
              devUnseen: backend.chatTerminals.first.unseen,
            ),
            (bash: 1, devUnseen: true),
          );
        },
      );

      testWidgets(
        'when you press Ctrl+Shift+` and the server lists the bash it started only 6 s later, '
        'then the panel shows bash, and dev server stays printed while hidden.',
        (tester) async {
          await startOnTerminals(tester, backend, chat: ChatState.search.id);

          await pressKey(
            tester,
            LogicalKeyboardKey.backquote,
            ctrl: true,
            shift: true,
          );
          await letStart(tester);
          await tester.pump(const Duration(seconds: 6));
          await settle(tester);
          backend.listStarted();
          await letStart(tester);

          expect(
            (
              bash: backend.watchingYours[backend.chatTerminals.last.address],
              devUnseen: backend.chatTerminals.first.unseen,
            ),
            (bash: 1, devUnseen: true),
          );
        },
      );
    },
  );

  group(
    'Given Search with one terminal of yours, bash, its panel left open on it, and Retry fix open since,',
    () {
      late FakeBackend backend;

      setUp(() {
        backend = FakeBackend(chats: ChatState.chats)
          ..addChatTerminal(
            ChatTerminal(
              address: 't-bash',
              chat: ChatState.search.id,
              name: 'bash',
              startedAt: DateTime(2026, 12, 7, 14, 2),
            ),
          );
      });

      testWidgets(
        "when bash prints, and you rest on Search's row with Ctrl held, "
        'then Search warms with its panel, and bash stays printed while hidden.',
        (tester) async {
          await startOnTerminals(tester, backend, chat: ChatState.search.id);
          await openTerminals(tester);
          await showChat(tester, ChatState.retryFix.id);
          await settle(tester);
          final mouse = await mouseIn(tester);

          backend.printOnChatTerminal('t-bash', 'Ready.');
          await tester.sendKeyDownEvent(LogicalKeyboardKey.controlLeft);
          await restOn(tester, mouse, ChatState.search.id);
          final warmed = panelOf(ChatState.search.id).evaluate().length;
          final unseen = backend.chatTerminals.single.unseen;
          await tester.sendKeyUpEvent(LogicalKeyboardKey.controlLeft);
          await settle(tester);

          expect((warmed: warmed, unseen: unseen), (warmed: 1, unseen: true));
        },
      );

      testWidgets(
        'when bash ends on another device, and you click Search from its preview, with Ctrl held, '
        'then Search opens with neither its panel nor Terminals.',
        (tester) async {
          await startOnTerminals(tester, backend, chat: ChatState.search.id);
          await openTerminals(tester);
          await showChat(tester, ChatState.retryFix.id);
          await settle(tester);
          final mouse = await mouseIn(tester);

          await backend.endChatTerminal('t-bash');
          await deliver(tester);
          await settle(tester);
          await tester.sendKeyDownEvent(LogicalKeyboardKey.controlLeft);
          await previewOf(tester, mouse, ChatState.search.id);
          await mouse.down(tester.getCenter(rowOf(ChatState.search.id)));
          await mouse.up();
          await tester.sendKeyUpEvent(LogicalKeyboardKey.controlLeft);
          await settle(tester);

          expect(
            (
              search: inChatArea('Search').evaluate().isNotEmpty,
              door: terminalsDoor.evaluate().length,
              panel: find.byType(SidePanelView).evaluate().length,
            ),
            (search: true, door: 0, panel: 0),
          );
        },
      );
    },
  );

  group(
    "Given Design pages with its page and one terminal of yours, bash, its panel on Pages after Terminals,",
    () {
      late FakeBackend backend;

      setUp(() {
        backend = PagesPage.backend()
          ..addChatTerminal(
            ChatTerminal(
              address: 't-bash',
              chat: PagesPage.chat.id,
              name: 'bash',
              startedAt: DateTime(2026, 12, 7, 14, 2),
            ),
          );
      });

      testWidgets('when bash ends on another device, '
          'then Pages stays open.', (tester) async {
        await startOnTerminals(tester, backend, chat: PagesPage.chat.id);
        await openTerminals(tester);
        await tester.tap(doorTo(PanelKind.pages));
        await settle(tester);

        await backend.endChatTerminal('t-bash');
        await deliver(tester);
        await settle(tester);

        expect(pagesList.hitTestable(), findsOneWidget);
      });
    },
  );

  group(
    'Given Search with one terminal of yours, bash, and a server that refuses to end it while hc is out of reach,',
    () {
      late FakeBackend backend;

      setUp(() {
        backend = FakeBackend(chats: ChatState.chats)
          ..endTerminalRefusal = const Refused(
            'hc is unavailable.',
            passes: true,
          )
          ..addChatTerminal(
            ChatTerminal(
              address: 't-bash',
              chat: ChatState.search.id,
              name: 'bash',
              startedAt: DateTime(2026, 12, 7, 14, 2),
            ),
          );
      });

      testWidgets(
        "when you click Terminals, then bash's ×, "
        "then bash's tab and the panel stay, and the chat's toast says why, in the server's words.",
        (tester) async {
          await startOnTerminals(tester, backend, chat: ChatState.search.id);
          await openTerminals(tester);
          final mouse = await mouseIn(tester);

          await mouse.moveTo(tester.getCenter(tabOf('bash')));
          await tester.pump();
          await tester.tap(endOf('bash'));
          await deliver(tester);
          final failure = tester.takeException();
          await settle(tester);

          expect(
            (
              refused: failure is Refused,
              tab: tabOf('bash').evaluate().length,
              panel: find.byType(SidePanelView).evaluate().length,
              why: inMenuToast(
                find.text('hc is unavailable.'),
              ).evaluate().length,
            ),
            (refused: true, tab: 1, panel: 1, why: 1),
          );
        },
      );
    },
  );

  group('Given Search with one terminal of yours, bash,', () {
    late FakeBackend backend;

    setUp(() {
      backend = FakeBackend(chats: ChatState.chats)
        ..addChatTerminal(
          ChatTerminal(
            address: 't-bash',
            chat: ChatState.search.id,
            name: 'bash',
            startedAt: DateTime(2026, 12, 7, 14, 2),
          ),
        );
    });

    testWidgets("when you click Terminals, then the panel's Expand, "
        'then the panel has the window, bash in it (terminal/p5 D).', (
      tester,
    ) async {
      await startOnTerminals(tester, backend, chat: ChatState.search.id);
      await openTerminals(tester);

      await tester.tap(
        find.descendant(
          of: find.byType(SidePanelView),
          matching: find.bySemanticsLabel('Expand'),
        ),
      );
      await settle(tester);

      expect(
        (
          panel: tester.getRect(find.byType(SidePanelView)).width,
          bash: backend.watchingYours['t-bash'],
        ),
        (panel: tester.getRect(find.byType(WindowBody)).width, bash: 1),
      );
    });
  });

  test("Given Search's panel on its terminals, given the window, showing bash, "
      'when Reopen hands it to the new window, '
      'then the new window holds it, given the window, showing bash.', () {
    final search = ChatState.search.id;
    final panel = SidePanel(
      kind: PanelKind.terminals,
      terminalsOf: search,
      expanded: true,
    );

    final reopened = startViewOf(
      reopenArgs(chat: search, panel: panel, terminals: {search: 't-bash'}),
    );

    expect(
      (
        shows: reopened.panels[search as Object?]?.terminalsShown,
        expanded: reopened.panels[search as Object?]?.expanded,
        tab: reopened.terminals[search],
      ),
      (shows: search, expanded: true, tab: 't-bash'),
    );
  });
}
