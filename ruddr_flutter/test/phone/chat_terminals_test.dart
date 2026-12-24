import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_flutter/src/backend/fake_backend.dart';
import 'package:ruddr_flutter/src/model/chat.dart' show AgentKind, ChatId;
import 'package:ruddr_flutter/src/model/live_terminal.dart';
import 'package:ruddr_flutter/src/phone/emergency_screen.dart'
    show PhoneTerminal;
import 'package:ruddr_flutter/src/shell/chat_doors.dart' show DoorsRow;

import '../support/app.dart';
import '../support/chat_menu.dart' show chooseInChatMenu;
import '../support/chat_terminals.dart';
import '../support/fixtures.dart';
import '../support/motion.dart';
import '../support/semantics.dart';
import '../support/terminal.dart';

// A chat's own terminals on the phone (A257; terminal.md, *A chat's own
// terminals*; design page 38 v10, section 7's C and Open): Terminals in
// the head's doors row, with its dot, a chat with no other door getting
// the row for it; a tap raises them as the phone's sheet from the foot,
// their tabs in its head and the keys the phone's keyboard lacks at its
// foot, and a swipe down folds it.

/// The terminal of yours that shows in the sheet.
Finder get sheetTerminal =>
    find.descendant(of: terminalsSheet, matching: find.byType(PhoneTerminal));

/// The key of the sheet's keys row reading [label].
Finder sheetKey(String label) =>
    find.descendant(of: terminalsSheet, matching: find.text(label));

void main() {
  readsSemantics();

  group(
    'Given Search, with no other door, and two terminals of yours, flutter run, then bash, which printed while hidden, on the phone,',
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

      testWidgets('when Search shows, '
          'then its doors row stands with Terminals in it (terminal/p6 C).', (
        tester,
      ) async {
        await startPhoneOnTerminals(tester, backend, chat: ChatState.search.id);

        expect(
          find.descendant(of: find.byType(DoorsRow), matching: terminalsDoor),
          findsOneWidget,
        );
      });

      testWidgets('when Search shows, '
          'then its Terminals is dotted (terminal/p6 C).', (tester) async {
        final semantics = tester.ensureSemantics();
        await startPhoneOnTerminals(tester, backend, chat: ChatState.search.id);

        expect(
          find.bySemanticsLabel('Terminals, one printed while hidden'),
          findsOneWidget,
        );
        semantics.dispose();
      });

      testWidgets(
        'when you tap Terminals, '
        'then they rise as a sheet, its tabs flutter run and bash (terminal/p6 C).',
        (tester) async {
          await startPhoneOnTerminals(
            tester,
            backend,
            chat: ChatState.search.id,
          );

          await openTerminals(tester);

          expect(terminalsSheet, findsOneWidget);
          expect(tabsRead(tester), ['flutter run', 'bash']);
        },
      );

      testWidgets(
        'when you tap Terminals, then swipe its sheet down by its tabs, '
        'then the sheet folds (terminal/p6 C).',
        (tester) async {
          await startPhoneOnTerminals(
            tester,
            backend,
            chat: ChatState.search.id,
          );
          await openTerminals(tester);

          await tester.drag(tabOf('bash'), const Offset(0, 400));
          await settle(tester);

          expect(terminalsSheet, findsNothing);
        },
      );

      testWidgets('when you tap Terminals, then drag down in its terminal, '
          'then the sheet stays.', (tester) async {
        await startPhoneOnTerminals(tester, backend, chat: ChatState.search.id);
        await openTerminals(tester);

        await tester.drag(sheetTerminal, const Offset(0, 400));
        await settle(tester);

        expect(terminalsSheet, findsOneWidget);
      });

      testWidgets('when you tap Terminals, then the sheet\'s Esc, '
          'then Esc goes to flutter run\'s shell.', (tester) async {
        await startPhoneOnTerminals(tester, backend, chat: ChatState.search.id);
        await openTerminals(tester);

        await tester.tap(sheetKey('Esc'));
        await tester.pump();

        expect(backend.typedInYours('t-run'), keyBytes.esc);
      });

      testWidgets(
        'when you tap Terminals, then flutter run\'s ×, '
        'then flutter run ends, and bash shows in its place (A257\'s answer 3).',
        (tester) async {
          await startPhoneOnTerminals(
            tester,
            backend,
            chat: ChatState.search.id,
          );
          await openTerminals(tester);

          await tester.tap(endOf('flutter run'));
          await deliver(tester);
          await settle(tester);

          expect(backend.endedTerminals, ['t-run']);
          expect(tabsRead(tester), ['bash']);
          expect(backend.watchingYours['t-bash'], 1);
        },
      );

      testWidgets(
        'when you tap Terminals, then outside its sheet, '
        'then the sheet still shows its tabs and flutter run as it goes down.',
        (tester) async {
          await startPhoneOnTerminals(
            tester,
            backend,
            chat: ChatState.search.id,
          );
          await openTerminals(tester);

          await tester.tapAt(const Offset(200, 20));
          await untilGoingDown(tester, terminalsSheet);

          expect(tabsRead(tester), ['flutter run', 'bash']);
          expect(sheetTerminal, findsOneWidget);
        },
      );

      testWidgets("when you tap Terminals, then bash's tab, "
          "then bash's tab loses its dot.", (tester) async {
        final semantics = tester.ensureSemantics();
        await startPhoneOnTerminals(tester, backend, chat: ChatState.search.id);
        await openTerminals(tester);

        await tester.tap(tabOf('bash'));
        await deliver(tester);
        await settle(tester);

        expect(
          find.bySemanticsLabel('bash, printed while hidden'),
          findsNothing,
        );
        semantics.dispose();
      });

      testWidgets(
        "when you tap Terminals, then bash's tab, then swipe the sheet down, "
        'then Terminals in the doors row loses its dot.',
        (tester) async {
          final semantics = tester.ensureSemantics();
          await startPhoneOnTerminals(
            tester,
            backend,
            chat: ChatState.search.id,
          );
          await openTerminals(tester);

          await tester.tap(tabOf('bash'));
          await deliver(tester);
          await settle(tester);
          await tester.drag(tabOf('bash'), const Offset(0, 400));
          await settle(tester);

          expect(
            (
              door: terminalsDoor.evaluate().length,
              dotted: find
                  .bySemanticsLabel('Terminals, one printed while hidden')
                  .evaluate()
                  .length,
            ),
            (door: 1, dotted: 0),
          );
          semantics.dispose();
        },
      );

      testWidgets('when you tap Terminals, then into flutter run, '
          'then the keys note says your keys go to it, with no box to tap.', (
        tester,
      ) async {
        await startPhoneOnTerminals(tester, backend, chat: ChatState.search.id);
        await openTerminals(tester);

        await tester.tap(sheetTerminal);
        await settle(tester);

        expect(
          find.descendant(
            of: terminalsSheet,
            matching: find.text('Your keys go to the terminal as you type.'),
          ),
          findsOneWidget,
        );
      });
    },
  );

  group(
    "Given Search's team with its Reviewer, and a terminal of yours, flutter run, started from Search, on the phone,",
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

      testWidgets(
        "when Search shows and you tap its Terminals, then flutter run's ×, "
        'then the sheet still shows flutter run as it goes down.',
        (tester) async {
          await startPhoneOnTerminals(
            tester,
            backend,
            chat: ChatState.search.id,
          );
          await openTerminals(tester);

          await tester.tap(endOf('flutter run'));
          await untilGoingDown(tester, terminalsSheet);

          expect(backend.endedTerminals, ['t-run']);
          expect(tabsRead(tester), ['flutter run']);
          expect(sheetTerminal, findsOneWidget);
        },
      );

      testWidgets("when Reviewer's chat shows and you tap its Terminals, "
          "then its sheet's tab reads flutter run (terminal/p7 B).", (
        tester,
      ) async {
        await startPhoneOnTerminals(tester, backend, chat: const ChatId(20));

        await openTerminals(tester);

        expect(tabsRead(tester), ['flutter run']);
      });
    },
  );

  group('Given Search with no terminal of yours, on the phone,', () {
    late FakeBackend backend;

    setUp(() => backend = FakeBackend(chats: ChatState.chats));

    testWidgets('when Search shows, '
        'then it has no doors row (terminal/p6 C).', (tester) async {
      await startPhoneOnTerminals(tester, backend, chat: ChatState.search.id);

      expect(find.byType(DoorsRow), findsNothing);
    });

    testWidgets('when you pick New terminal in its ⋮, '
        'then a terminal starts in Search, its sheet risen on it.', (
      tester,
    ) async {
      await startPhoneOnTerminals(tester, backend, chat: ChatState.search.id);

      await chooseInChatMenu(tester, 'New terminal');
      await deliver(tester);
      await settle(tester);

      expect(terminalsSheet, findsOneWidget);
      expect(tabsRead(tester), ['bash']);
    });
  });
}
