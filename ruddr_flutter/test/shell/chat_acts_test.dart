import 'dart:async';

import 'package:clock/clock.dart';
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_flutter/src/backend/acts.dart' show Acts;
import 'package:ruddr_flutter/src/backend/backend.dart' show Refused;
import 'package:ruddr_flutter/src/backend/fake_backend.dart';
import 'package:ruddr_flutter/src/model/chat.dart';
import 'package:ruddr_flutter/src/shell/chat_area.dart';
import 'package:ruddr_flutter/src/shell/chat_list.dart';
import 'package:ruddr_flutter/src/shell/chat_name.dart';
import 'package:ruddr_flutter/src/model/thread.dart'
    show Compaction, CompactionCause;
import 'package:ruddr_flutter/src/shell/composer.dart' show Composer;
import 'package:ruddr_flutter/src/widgets/buttons.dart';
import 'package:ruddr_flutter/src/widgets/popover.dart' show MenuItem;
import 'package:ruddr_flutter/src/widgets/toggle_switch.dart' show ToggleSwitch;

import '../support/agents_page_fixtures.dart';
import '../support/app.dart';
import '../support/chat_menu.dart';
import '../support/fixtures.dart';
import '../support/motion.dart';
import '../support/semantics.dart';
import '../support/limits_fixtures.dart';
import '../support/picker_fixtures.dart';
import 'agent_card_test.dart' as card;
import 'attention_test.dart' show threadButton;
import 'chat_menu_test.dart' show chooseOnTriagesRow;
import 'pause_test.dart' show pauseButton, pauseIn, teamPausedAt;
import 'pause_strip_test.dart' show inStripRow, openStripAt;
import 'chat_role_test.dart' show yourRoles;
import 'compaction_test.dart' show openAt, openDonut, ruleOn, withSearch;
import 'subscription_pick_test.dart' as subscriptions;

// What you do to a chat shows on its row as you do it (A426): its name, a
// pause, Archive, Delete, Start fresh and an Allow? answered stand
// wherever the chat is read, in the frame of the press, the server held a
// second; its answer only confirms them, a refusal takes them back where
// they stood, and one whose answer was lost says On its way past its wait.

/// The list's row of [chat].
Finder rowOfChat(ChatId chat) => find.byWidgetPredicate(
  (widget) => widget is ChatRow && widget.chat.id == chat,
);

/// Whether the list's row of [chat] draws [text], in its words.
bool rowSays(ChatId chat, String text) => find
    .descendant(
      of: rowOfChat(chat),
      matching: find.textContaining(text, findRichText: true),
    )
    .evaluate()
    .isNotEmpty;

/// The name the open chat's header shows.
String headerName(WidgetTester tester) => tester
    .widget<Text>(
      find.descendant(of: find.byType(ChatName), matching: find.byType(Text)),
    )
    .data!;

/// Clicks the open chat's name, [name], in its header, types [typed] in
/// its field and presses Enter, then draws the frame after.
Future<void> renameInHeader(
  WidgetTester tester, {
  required String name,
  required String typed,
}) async {
  await tester.tap(
    find.descendant(of: find.byType(ChatName), matching: find.text(name)),
  );
  await tester.pump();
  await tester.enterText(
    find.descendant(
      of: find.byType(ChatName),
      matching: find.byType(EditableText),
    ),
    typed,
  );
  await tester.sendKeyEvent(LogicalKeyboardKey.enter);
  await tester.pump();
}

/// Opens Triage's row's menu and chooses [item] in it, then draws the
/// frame after its click.
Future<void> chooseOnTriage(WidgetTester tester, String item) async {
  await rightClick(tester, railRowOf('Triage'));
  await settle(tester);
  await tester.ensureVisible(menuItem(item));
  await tester.pump();
  await tester.tap(menuItem(item));
  await tester.pump();
}

/// Chooses Delete… on Triage's row, and Delete in its sheet, then draws the
/// frame after the click.
Future<void> deleteTriage(WidgetTester tester) async {
  await chooseOnTriagesRow(tester, 'Delete…');
  await tester.tap(inDeleteSheet(find.text('Delete')));
  await tester.pump();
}

/// Chooses [item] in the open chat's ⋯, then draws the frame after.
Future<void> chooseInOpenChat(WidgetTester tester, String item) async {
  await tester.tap(headerMenu);
  await settle(tester);
  await tester.tap(menuItem(item));
  await tester.pump();
}

/// Whether the archived chats' foot at the list's end counts [count].
bool archivedCount(String count) => find
    .descendant(of: archivedFoot, matching: find.text(count))
    .evaluate()
    .isNotEmpty;

/// Lets the server's answer come once [held] lets it go.
Future<void> letAnswer(WidgetTester tester, Completer<void> held) async {
  held.complete();
  await deliver(tester);
  await settle(tester);
}

/// Drops the connection under what [held] holds, and lets [Acts.wait]
/// pass.
Future<void> loseAndWait(WidgetTester tester, Completer<void> held) async {
  held.completeError(StateError('Connection closed'));
  await deliver(tester);
  await tester.pump(Acts.wait);
  await tester.pump();
}

/// Most of a second, short of the one the server holds an act.
const nearlyHeld = Duration(milliseconds: 900);

/// The header's Pause or Resume as it stands, the one coming in while the
/// old one fades.
IconButtonGhost shownPause(WidgetTester tester) =>
    tester.widgetList<IconButtonGhost>(pauseButton).last;

void main() {
  readsSemantics();

  group(
    'Given Search open on the desktop, the server holding what you do to a chat,',
    () {
      late FakeBackend backend;

      setUp(() {
        backend = FakeBackend(
          chats: ChatState.atRest,
          threads: {ChatState.search.id: ChatState.searchThread},
        );
      });

      Future<void> open(WidgetTester tester) async {
        await pumpApp(tester, backend: backend);
        await showChat(tester, ChatState.search.id);
      }

      testWidgets(
        'when Search is renamed Search empty state in its header, '
        "then in the frame you keep it the list's row reads Search empty state, as the header does.",
        (tester) async {
          holdChatActs(backend);
          await open(tester);

          await renameInHeader(
            tester,
            name: 'Search',
            typed: 'Search empty state',
          );

          expect(
            (
              row: rowSays(ChatState.search.id, 'Search empty state'),
              header: headerName(tester),
            ),
            (row: true, header: 'Search empty state'),
          );
        },
      );

      testWidgets(
        'when Search is renamed Search empty state in its header and 0.9 s pass, '
        "then the list's row still reads Search empty state.",
        (tester) async {
          holdChatActs(backend);
          await open(tester);
          await renameInHeader(
            tester,
            name: 'Search',
            typed: 'Search empty state',
          );

          await tester.pump(nearlyHeld);

          expect(rowSays(ChatState.search.id, 'Search empty state'), isTrue);
        },
      );

      testWidgets(
        'when Search is renamed Search empty state in its header and the server takes it, '
        "then the list's row reads Search empty state, as the server named it.",
        (tester) async {
          final held = holdChatActs(backend);
          await open(tester);
          await renameInHeader(
            tester,
            name: 'Search',
            typed: 'Search empty state',
          );

          await letAnswer(tester, held);

          expect(
            (
              row: rowSays(ChatState.search.id, 'Search empty state'),
              asked: backend.renamed.single.$2,
            ),
            (row: true, asked: 'Search empty state'),
          );
        },
      );

      testWidgets(
        'when Search is renamed Search empty state in its header and the server refuses it, '
        "then the list's row and the header read Search again, and the chat's toast says why.",
        (tester) async {
          final held = holdChatActs(backend);
          backend.chatActRefusal = const Refused('That name is taken.');
          await open(tester);
          await renameInHeader(
            tester,
            name: 'Search',
            typed: 'Search empty state',
          );

          await letAnswer(tester, held);

          expect(
            (
              row: rowSays(ChatState.search.id, 'Search empty state'),
              header: headerName(tester),
              toast: inMenuToast(
                find.text('That name is taken.'),
              ).evaluate().length,
            ),
            (row: false, header: 'Search', toast: 1),
          );
        },
      );

      testWidgets(
        'when Search is renamed Search empty state in its header, the connection drops before the server answers, and 10 s pass, '
        "then the list's row reads Search empty state, saying On its way in its time's place (A426's answer 1).",
        (tester) async {
          final held = holdChatActs(backend);
          await open(tester);
          await renameInHeader(
            tester,
            name: 'Search',
            typed: 'Search empty state',
          );

          await loseAndWait(tester, held);

          expect(
            (
              name: rowSays(ChatState.search.id, 'Search empty state'),
              late: rowSays(ChatState.search.id, 'On its way'),
            ),
            (name: true, late: true),
          );
        },
      );
    },
  );

  testWidgets(
    'Given Search open on the desktop, the server holding what you do to a chat, '
    'when Search is renamed Search empty state in its header, and its agent goes to work as the server tells it, '
    'then its row reads Search empty state, at work: what the server tells stands, but for the name you set.',
    (tester) async {
      final backend = FakeBackend(
        chats: ChatState.atRest,
        threads: {ChatState.search.id: ChatState.searchThread},
      );
      holdChatActs(backend);
      await pumpApp(tester, backend: backend);
      await showChat(tester, ChatState.search.id);
      await renameInHeader(tester, name: 'Search', typed: 'Search empty state');

      backend.chats = [
        for (final chat in backend.chats)
          chat.id == ChatState.search.id
              ? chat.copyWith(state: AgentState.working, word: 'working')
              : chat,
      ];
      await deliver(tester);

      final row = tester.widget<ChatRow>(rowOfChat(ChatState.search.id)).chat;
      expect((row.name, row.state), ('Search empty state', AgentState.working));
    },
  );

  testWidgets(
    'Given Search open on the desktop at rest with its team, the server holding what you do to a chat, and refusing its renames, '
    'when Search is renamed Search empty state and paused, and the server answers both, '
    'then its header reads Search and Resume Search: the refused rename goes, and the pause stands.',
    (tester) async {
      final now = DateTime(2026, 11, 6, 15, 12);
      final backend = FakeBackend(
        chats: PauseOneState.atRest,
        clock: drawingClock(now),
      )..chatActRefusal = const Refused('That name is taken.');
      final held = holdChatActs(backend);
      await pumpApp(tester, backend: backend, clock: drawingClock(now));
      await showChat(tester, PauseOneState.search.id);
      await renameInHeader(tester, name: 'Search', typed: 'Search empty state');
      await tester.tap(pauseButton);
      await tester.pump();

      await letAnswer(tester, held);

      expect(
        (name: headerName(tester), pause: pauseIn(tester).label),
        (name: 'Search', pause: 'Resume Search'),
      );
    },
  );

  group(
    'Given Search open on the desktop at rest with its team, the server holding what you do to a chat,',
    () {
      late FakeBackend backend;
      final now = DateTime(2026, 11, 6, 15, 12);

      setUp(() {
        backend = FakeBackend(
          chats: PauseOneState.atRest,
          clock: drawingClock(now),
        );
      });

      Future<void> open(WidgetTester tester) async {
        await pumpApp(tester, backend: backend, clock: drawingClock(now));
        await showChat(tester, PauseOneState.search.id);
      }

      Future<void> clickPause(WidgetTester tester) async {
        await tester.tap(pauseButton);
        await tester.pump();
      }

      testWidgets(
        'when Pause is clicked, '
        'then in the frame you click it its header reads Pausing Search, taking no click.',
        (tester) async {
          holdChatActs(backend);
          await open(tester);

          await clickPause(tester);

          expect(
            (shownPause(tester).label, shownPause(tester).onPressed),
            ('Pausing Search', null),
          );
        },
      );

      testWidgets('when Pause is clicked and 0.9 s pass, '
          'then its header still reads Pausing Search.', (tester) async {
        holdChatActs(backend);
        await open(tester);
        await clickPause(tester);

        await tester.pump(nearlyHeld);

        expect(pauseIn(tester).label, 'Pausing Search');
      });

      testWidgets('when Pause is clicked and the server takes it, '
          'then its header reads Resume Search, as Search paused.', (
        tester,
      ) async {
        final held = holdChatActs(backend);
        await open(tester);
        await clickPause(tester);

        await letAnswer(tester, held);

        expect(pauseIn(tester).label, 'Resume Search');
      });

      testWidgets(
        'when Pause is clicked and the server refuses it, '
        "then its header reads Pause Search again, and the chat's toast says why, the refusal reported.",
        (tester) async {
          final held = holdChatActs(backend);
          backend.chatMenuRefusal = const Refused('Search is moving.');
          await open(tester);
          await clickPause(tester);

          await letAnswer(tester, held);
          final reported = tester.takeException();

          expect(
            (
              label: pauseIn(tester).label,
              toast: inMenuToast(
                find.text('Search is moving.'),
              ).evaluate().length,
              reported: '$reported',
            ),
            (
              label: 'Pause Search',
              toast: 1,
              reported: 'Refused: Search is moving.',
            ),
          );
        },
      );

      testWidgets(
        'when Pause is clicked, the connection drops before the server answers, and 10 s pass, '
        "then its header still reads Pausing Search, its row saying On its way in its time's place, the dropped connection reported.",
        (tester) async {
          final held = holdChatActs(backend);
          await open(tester);
          await clickPause(tester);

          await loseAndWait(tester, held);
          final reported = tester.takeException();

          expect(
            (
              label: pauseIn(tester).label,
              late: rowSays(PauseOneState.search.id, 'On its way'),
              reported: '$reported',
            ),
            (
              label: 'Pausing Search',
              late: true,
              reported: 'Bad state: Connection closed',
            ),
          );
        },
      );
    },
  );

  testWidgets(
    'Given Search open on the desktop at rest, its server answering a pause before its row says it pauses, '
    'when Pause is clicked and the server answers, '
    'then its header still reads Pausing Search, where it read Pause a moment late (pause.dart).',
    (tester) async {
      final now = DateTime(2026, 11, 6, 15, 12);
      final backend = _AnswersPausesFirst(
        chats: PauseOneState.atRest,
        clock: drawingClock(now),
      );
      await pumpApp(tester, backend: backend, clock: drawingClock(now));
      await showChat(tester, PauseOneState.search.id);

      await tester.tap(pauseButton);
      await deliver(tester);
      await settle(tester);

      expect(pauseIn(tester).label, 'Pausing Search');
    },
  );

  group(
    "Given design page 17's chats on the desktop, the server holding what you do to a chat,",
    () {
      late FakeBackend backend;

      setUp(() => backend = AgentsPage.backend());

      Future<void> open(WidgetTester tester) =>
          showAgentsPage(tester, backend, chat: ChatState.designPages.id);

      testWidgets(
        "when Archive is chosen on Triage's row, "
        'then in the frame you choose it Triage leaves the list, the archived at its foot counting 4.',
        (tester) async {
          holdChatActs(backend);
          await open(tester);

          await chooseOnTriage(tester, 'Archive');
          await settle(tester);

          expect(
            (
              rows: railRowOf('Triage').evaluate().length,
              archived: archivedCount('4'),
            ),
            (rows: 0, archived: true),
          );
        },
      );

      testWidgets("when Archive is chosen on Triage's row and 0.9 s pass, "
          'then Triage stays out of the list.', (tester) async {
        holdChatActs(backend);
        await open(tester);
        await chooseOnTriage(tester, 'Archive');

        await tester.pump(nearlyHeld);

        expect(railRowOf('Triage'), findsNothing);
      });

      testWidgets(
        "when Archive is chosen on Triage's row and the server takes it, "
        'then Triage stays out of the list, the archived at its foot counting 4.',
        (tester) async {
          final held = holdChatActs(backend);
          await open(tester);
          await chooseOnTriage(tester, 'Archive');

          await letAnswer(tester, held);

          expect(
            (
              rows: railRowOf('Triage').evaluate().length,
              archived: archivedCount('4'),
            ),
            (rows: 0, archived: true),
          );
        },
      );

      testWidgets(
        "when Archive is chosen on Triage's row and the server refuses it, "
        "then Triage's row comes back in the list, and the chat's toast says why, the refusal reported.",
        (tester) async {
          final held = holdChatActs(backend);
          backend.chatMenuRefusal = const Refused('Triage is moving.');
          await open(tester);
          await chooseOnTriage(tester, 'Archive');

          await letAnswer(tester, held);
          final reported = tester.takeException();

          expect(
            (
              rows: railRowOf('Triage').evaluate().length,
              toast: inMenuToast(
                find.text('Triage is moving.'),
              ).evaluate().length,
              reported: '$reported',
            ),
            (rows: 1, toast: 1, reported: 'Refused: Triage is moving.'),
          );
        },
      );

      testWidgets(
        "when Archive is chosen on Triage's row, the connection drops before the server answers, and 10 s pass, "
        "then Triage stays out of the list until the server tells it again (A426's answer 1), the dropped connection reported.",
        (tester) async {
          final held = holdChatActs(backend);
          await open(tester);
          await chooseOnTriage(tester, 'Archive');

          await loseAndWait(tester, held);
          final reported = tester.takeException();

          expect(
            (
              rows: railRowOf('Triage').evaluate().length,
              reported: '$reported',
            ),
            (rows: 0, reported: 'Bad state: Connection closed'),
          );
        },
      );

      testWidgets(
        "when the server lists every chat again, then Archive is chosen on Triage's row and the server refuses it, "
        'then the app asks what the server runs no more than the listing made it ask, as nothing reached the server again.',
        (tester) async {
          final held = holdChatActs(backend);
          backend.chatMenuRefusal = const Refused('Triage is moving.');
          await open(tester);
          backend.relist(backend.chats);
          await deliver(tester);
          final asked = backend.serverAsked;

          await chooseOnTriage(tester, 'Archive');
          await letAnswer(tester, held);
          final reported = tester.takeException();

          expect(
            (asked: backend.serverAsked - asked, reported: '$reported'),
            (asked: 0, reported: 'Refused: Triage is moving.'),
          );
        },
      );

      testWidgets(
        "when Delete… is chosen on Triage's row and Delete in its sheet, "
        'then in the frame you click it Triage leaves the list.',
        (tester) async {
          holdChatActs(backend);
          await open(tester);

          await deleteTriage(tester);
          await settle(tester);

          expect(railRowOf('Triage'), findsNothing);
        },
      );

      testWidgets(
        "when Delete… is chosen on Triage's row, Delete in its sheet, and 0.9 s pass, "
        'then Triage stays out of the list.',
        (tester) async {
          holdChatActs(backend);
          await open(tester);
          await deleteTriage(tester);

          await tester.pump(nearlyHeld);

          expect(railRowOf('Triage'), findsNothing);
        },
      );

      testWidgets(
        "when Delete… is chosen on Triage's row, Delete in its sheet, and the server takes it, "
        'then Triage stays out of the list, the server having deleted it.',
        (tester) async {
          final held = holdChatActs(backend);
          await open(tester);
          await deleteTriage(tester);

          await letAnswer(tester, held);

          expect(
            (
              rows: railRowOf('Triage').evaluate().length,
              kept: backend.chats.any(
                (chat) => chat.id == AgentsPage.triage.id,
              ),
            ),
            (rows: 0, kept: false),
          );
        },
      );

      testWidgets(
        "when Delete… is chosen on Triage's row, Delete in its sheet, and the server refuses it, "
        "then Triage's row comes back in the list, and the chat's toast says why, the refusal reported.",
        (tester) async {
          final held = holdChatActs(backend);
          backend.chatMenuRefusal = const Refused('Triage is moving.');
          await open(tester);
          await deleteTriage(tester);

          await letAnswer(tester, held);
          final reported = tester.takeException();

          expect(
            (
              rows: railRowOf('Triage').evaluate().length,
              toast: inMenuToast(
                find.text('Triage is moving.'),
              ).evaluate().length,
              reported: '$reported',
            ),
            (rows: 1, toast: 1, reported: 'Refused: Triage is moving.'),
          );
        },
      );

      testWidgets(
        "when Delete… is chosen on Triage's row, Delete in its sheet, the connection drops before the server answers, and 10 s pass, "
        "then Triage stays out of the list until the server tells it again (A426's answer 1), the dropped connection reported.",
        (tester) async {
          final held = holdChatActs(backend);
          await open(tester);
          await deleteTriage(tester);

          await loseAndWait(tester, held);
          final reported = tester.takeException();

          expect(
            (
              rows: railRowOf('Triage').evaluate().length,
              reported: '$reported',
            ),
            (rows: 0, reported: 'Bad state: Connection closed'),
          );
        },
      );
    },
  );

  group(
    "Given design page 17's chats on the desktop, Triage open, the server holding what you do to a chat,",
    () {
      late FakeBackend backend;

      setUp(() => backend = AgentsPage.backend());

      Future<void> open(WidgetTester tester) =>
          showAgentsPage(tester, backend, chat: AgentsPage.triage.id);

      /// How many lines of Triage's thread read [words].
      int threadSays(String words) => find
          .descendant(of: find.byType(ChatArea), matching: find.text(words))
          .evaluate()
          .length;

      testWidgets(
        "when Start fresh is chosen in its ⋯ and its menu has closed, "
        "then its thread ends in Starting fresh…, as its row's line reads.",
        (tester) async {
          holdChatActs(backend);
          await open(tester);

          await chooseInOpenChat(tester, 'Start fresh');
          await settle(tester);

          expect(
            (
              thread: threadSays('Starting fresh…'),
              row: rowSays(AgentsPage.triage.id, 'Starting fresh…'),
            ),
            (thread: 1, row: true),
          );
        },
      );

      testWidgets("when Start fresh is chosen in its ⋯ and 0.9 s pass, "
          'then its thread still ends in Starting fresh….', (tester) async {
        holdChatActs(backend);
        await open(tester);
        await chooseInOpenChat(tester, 'Start fresh');

        await tester.pump(nearlyHeld);

        expect(threadSays('Starting fresh…'), 1);
      });

      testWidgets(
        "when Start fresh is chosen in its ⋯ and the server takes it, "
        'then Starting fresh… gives its place to the line where it started fresh, at 14:31, a new session, and its toast says Triage started fresh.',
        (tester) async {
          final held = holdChatActs(backend);
          await open(tester);
          await chooseInOpenChat(tester, 'Start fresh');

          await letAnswer(tester, held);

          expect(
            (
              starting: threadSays('Starting fresh…'),
              line: threadSays('Started fresh at 14:31 · a new session'),
              toast: inFreshToast(
                find.text('Triage started fresh'),
              ).evaluate().length,
            ),
            (starting: 0, line: 1, toast: 1),
          );
        },
      );

      testWidgets(
        "when Start fresh is chosen in its ⋯ and the server refuses it, "
        "then Starting fresh… goes, and the chat's toast says why, the refusal reported.",
        (tester) async {
          final held = holdChatActs(backend);
          backend.chatMenuRefusal = const Refused(
            "Triage's agent has reported no session yet.",
          );
          await open(tester);
          await chooseInOpenChat(tester, 'Start fresh');

          await letAnswer(tester, held);
          final reported = tester.takeException();

          expect(
            (
              starting: threadSays('Starting fresh…'),
              toast: inMenuToast(
                find.text("Triage's agent has reported no session yet."),
              ).evaluate().length,
              reported: '$reported',
            ),
            (
              starting: 0,
              toast: 1,
              reported: "Refused: Triage's agent has reported no session yet.",
            ),
          );
        },
      );

      testWidgets(
        "when Start fresh is chosen in its ⋯, the connection drops before the server answers, and 10 s pass, "
        "then its thread still ends in Starting fresh…, its row saying On its way in its time's place, the dropped connection reported.",
        (tester) async {
          final held = holdChatActs(backend);
          await open(tester);
          await chooseInOpenChat(tester, 'Start fresh');

          await loseAndWait(tester, held);
          final reported = tester.takeException();

          expect(
            (
              starting: threadSays('Starting fresh…'),
              late: rowSays(AgentsPage.triage.id, 'On its way'),
              reported: '$reported',
            ),
            (starting: 1, late: true, reported: 'Bad state: Connection closed'),
          );
        },
      );

      testWidgets(
        "when Start fresh is chosen in its ⋯, the connection drops before the server answers, and the server lists every chat and every chat's model again without it, "
        'then Starting fresh… goes from its thread and its row, nothing of it on its way, the dropped connection reported.',
        (tester) async {
          final held = holdChatActs(backend);
          await open(tester);
          await chooseInOpenChat(tester, 'Start fresh');
          await loseAndWait(tester, held);
          final reported = tester.takeException();
          backend.chatActsAfter = null;

          backend.relist(backend.chats);
          await backend.dropModels();
          await deliver(tester);
          await settle(tester);

          expect(
            (
              thread: threadSays('Starting fresh…'),
              row: rowSays(AgentsPage.triage.id, 'Starting fresh…'),
              late: rowSays(AgentsPage.triage.id, 'On its way'),
              reported: '$reported',
            ),
            (
              thread: 0,
              row: false,
              late: false,
              reported: 'Bad state: Connection closed',
            ),
          );
        },
      );

      group("its agent's shells running,", () {
        setUp(() => backend.shellsRunning.add(AgentsPage.triage.id));

        testWidgets(
          "when Start fresh is chosen in its ⋯ and the server answers that it waits for them, "
          "then Starting fresh… goes from its thread and its row, and the chat's toast says Triage starts fresh once its shells end (A426's answer 2 of round 1).",
          (tester) async {
            final held = holdChatActs(backend);
            await open(tester);
            await chooseInOpenChat(tester, 'Start fresh');

            await letAnswer(tester, held);

            expect(
              (
                thread: threadSays('Starting fresh…'),
                row: rowSays(AgentsPage.triage.id, 'Starting fresh…'),
                toast: inMenuToast(
                  find.text('Triage starts fresh once its shells end'),
                ).evaluate().length,
              ),
              (thread: 0, row: false, toast: 1),
            );
          },
        );
      });
    },
  );

  group(
    "Given Retry fix's Allow? open on the desktop, the server holding what you do to a chat,",
    () {
      late FakeBackend backend;

      setUp(() {
        backend = FakeBackend(
          chats: FailedState.atRest(FailedState.asking),
          threads: {ChatState.retryFix.id: FailedState.thread},
        );
      });

      Future<void> open(WidgetTester tester) async {
        await pumpApp(
          tester,
          backend: backend,
          clock: Clock.fixed(FailedState.askedAt),
        );
        await showChat(tester, ChatState.retryFix.id);
      }

      Future<void> tapThen(WidgetTester tester, String button) async {
        await tester.tap(threadButton(button));
        await tester.pump();
      }

      /// How Retry fix's row reads in the list: under Needs you or not.
      RowReads readsOf(WidgetTester tester) =>
          tester.widget<ChatRow>(rowOfChat(ChatState.retryFix.id)).reads;

      testWidgets(
        'when Allow is tapped, '
        "then in the frame you tap it Retry fix's row stands under Needs you no more.",
        (tester) async {
          holdChatActs(backend);
          await open(tester);

          await tapThen(tester, 'Allow');

          expect(readsOf(tester), isNot(RowReads.needs));
        },
      );

      testWidgets('when Allow is tapped and its card has moved, '
          'then its card is gone while the server holds the answer.', (
        tester,
      ) async {
        holdChatActs(backend);
        await open(tester);
        await tapThen(tester, 'Allow');

        await settle(tester);

        expect(threadButton('Allow'), findsNothing);
      });

      testWidgets('when Deny is tapped and its card has moved, '
          'then its card is gone while the server holds the answer.', (
        tester,
      ) async {
        holdChatActs(backend);
        await open(tester);
        await tapThen(tester, 'Deny');

        await settle(tester);

        expect(threadButton('Deny'), findsNothing);
      });

      testWidgets('when Allow is tapped and 0.9 s pass, '
          'then its card stays gone.', (tester) async {
        holdChatActs(backend);
        await open(tester);
        await tapThen(tester, 'Allow');

        await tester.pump(nearlyHeld);

        expect(threadButton('Allow'), findsNothing);
      });

      testWidgets('when Deny is tapped and the server takes it, '
          'then its card stays gone, the server given one Deny.', (
        tester,
      ) async {
        final held = holdChatActs(backend);
        await open(tester);
        await tapThen(tester, 'Deny');

        await letAnswer(tester, held);

        expect(
          (
            card: threadButton('Deny').evaluate().length,
            answered: backend.answered.join(),
          ),
          (card: 0, answered: [('push', false)].join()),
        );
      });

      testWidgets(
        'when Allow is tapped and the server refuses it, '
        "then its card comes back, its Allow taking a tap, and the chat's toast says why, the refusal reported (A426's answer 3).",
        (tester) async {
          final held = holdChatActs(backend);
          backend.chatActRefusal = const Refused('The agent asks no more.');
          await open(tester);
          await tapThen(tester, 'Allow');

          await letAnswer(tester, held);
          final reported = tester.takeException();

          expect(
            (
              allow:
                  tester
                      .widget<Button>(
                        find.ancestor(
                          of: threadButton('Allow'),
                          matching: find.byType(Button),
                        ),
                      )
                      .onPressed !=
                  null,
              toast: inMenuToast(
                find.text('The agent asks no more.'),
              ).evaluate().length,
              reported: '$reported',
            ),
            (
              allow: true,
              toast: 1,
              reported: 'Refused: The agent asks no more.',
            ),
          );
        },
      );

      testWidgets(
        'when Allow is tapped, the connection drops before the server answers, and 10 s pass, '
        "then its card stays gone, its row saying On its way in its time's place, the dropped connection reported.",
        (tester) async {
          final held = holdChatActs(backend);
          await open(tester);
          await tapThen(tester, 'Allow');

          await loseAndWait(tester, held);
          final reported = tester.takeException();

          expect(
            (
              card: threadButton('Allow').evaluate().length,
              late: rowSays(ChatState.retryFix.id, 'On its way'),
              reported: '$reported',
            ),
            (card: 0, late: true, reported: 'Bad state: Connection closed'),
          );
        },
      );
    },
  );

  group(
    'Given Design pages open at work on Opus · max on the desktop, its card open, the server holding what you do to a chat,',
    () {
      late FakeBackend backend;

      setUp(() => backend = PickerPage.backend(PickerPage.working));

      Future<void> openTheCard(WidgetTester tester) async {
        await card.openDesignPages(tester, backend);
        await card.openCard(tester);
      }

      Future<void> pickHigh(WidgetTester tester) async {
        await tester.tap(card.tabOf('high'));
        await tester.pump();
      }

      testWidgets('when high is picked in its card, '
          'then in the frame you pick it its card marks high.', (tester) async {
        holdChatActs(backend);
        await openTheCard(tester);

        await pickHigh(tester);

        expect(card.rowsOf(tester).last.chosen, 'high');
      });

      testWidgets(
        'when high is picked in its card and its motion ends, '
        "then its avatar wears the ring of a pick that waits, while the server holds it.",
        (tester) async {
          holdChatActs(backend);
          await openTheCard(tester);
          await pickHigh(tester);

          await settle(tester);

          expect(card.ringOf(tester), 1);
        },
      );

      testWidgets('when high is picked in its card and 0.9 s pass, '
          'then its card still marks high.', (tester) async {
        holdChatActs(backend);
        await openTheCard(tester);
        await pickHigh(tester);

        await tester.pump(nearlyHeld);

        expect(card.rowsOf(tester).last.chosen, 'high');
      });

      testWidgets('when high is picked in its card and the server takes it, '
          'then its card marks high, the pick waiting for its turn\'s end.', (
        tester,
      ) async {
        final held = holdChatActs(backend);
        await openTheCard(tester);
        await pickHigh(tester);

        await letAnswer(tester, held);

        expect(
          (
            chosen: card.rowsOf(tester).last.chosen,
            waits: backend.chats
                .singleWhere((chat) => chat.id == PickerPage.designPages.id)
                .pick
                ?.effort,
          ),
          (chosen: 'high', waits: 'high'),
        );
      });

      testWidgets('when high is picked in its card and the server refuses it, '
          'then its card marks max again, and the refusal is reported.', (
        tester,
      ) async {
        final held = holdChatActs(backend);
        backend.chatActRefusal = const Refused('Opus takes no high now.');
        await openTheCard(tester);
        await pickHigh(tester);

        await letAnswer(tester, held);
        final refusal = tester.takeException();

        expect(
          (
            chosen: card.rowsOf(tester).last.chosen,
            refused: refusal is Refused ? refusal.reason : refusal,
          ),
          (chosen: 'max', refused: 'Opus takes no high now.'),
        );
      });

      testWidgets(
        'when high is picked in its card, the connection drops before the server answers, and 10 s pass, '
        "then its card still marks high, its row saying On its way in its time's place, the dropped connection reported.",
        (tester) async {
          final held = holdChatActs(backend);
          await openTheCard(tester);
          await pickHigh(tester);

          await loseAndWait(tester, held);
          final reported = tester.takeException();

          expect(
            (
              chosen: card.rowsOf(tester).last.chosen,
              late: rowSays(PickerPage.designPages.id, 'On its way'),
              reported: '$reported',
            ),
            (
              chosen: 'high',
              late: true,
              reported: 'Bad state: Connection closed',
            ),
          );
        },
      );
    },
  );

  group(
    'Given Design pages on Second, Main and Second with room, on the desktop, its card open, the server holding what you do to a chat,',
    () {
      late FakeBackend backend;

      setUp(
        () => backend = LimitsPin.backend(
          LimitsPin.designPagesOn('Second'),
          subscriptions: [LimitsPin.main, LimitsPin.second],
        ),
      );

      Future<void> openTheCard(WidgetTester tester) async {
        await subscriptions.openOn(tester, backend, PickerPage.designPages.id);
        await card.openCard(tester);
      }

      Future<void> clickPin(WidgetTester tester) async {
        await tester.tap(subscriptions.pinButton);
        await tester.pump();
      }

      testWidgets('when its pin is clicked on its card, '
          'then in the frame you click it its pin is on.', (tester) async {
        holdChatActs(backend);
        await openTheCard(tester);

        await clickPin(tester);

        expect(subscriptions.pinOn(tester), isTrue);
      });

      testWidgets('when its pin is clicked on its card and 0.9 s pass, '
          'then its pin is still on.', (tester) async {
        holdChatActs(backend);
        await openTheCard(tester);
        await clickPin(tester);

        await tester.pump(nearlyHeld);

        expect(subscriptions.pinOn(tester), isTrue);
      });

      testWidgets(
        'when its pin is clicked on its card and the server takes it, '
        "then its pin is on, and its foot says each of Second's limits waits for its reset.",
        (tester) async {
          final held = holdChatActs(backend);
          await openTheCard(tester);
          await clickPin(tester);

          await letAnswer(tester, held);

          expect(
            (
              on: subscriptions.pinOn(tester),
              foot: subscriptions.footOf(tester),
            ),
            (
              on: true,
              foot:
                  "Pinned to Second: each of Second's limits waits for its reset.",
            ),
          );
        },
      );

      testWidgets(
        'when its pin is clicked on its card and the server refuses it, '
        'then its pin is off again, and the refusal is reported.',
        (tester) async {
          final held = holdChatActs(backend);
          backend.chatActRefusal = const Refused('Second is gone.');
          await openTheCard(tester);
          await clickPin(tester);

          await letAnswer(tester, held);
          final refusal = tester.takeException();

          expect(
            (
              on: subscriptions.pinOn(tester),
              refused: refusal is Refused ? refusal.reason : refusal,
            ),
            (on: false, refused: 'Second is gone.'),
          );
        },
      );

      testWidgets(
        'when its pin is clicked on its card, the connection drops before the server answers, and 10 s pass, '
        "then its pin is still on, its row saying On its way in its time's place, the dropped connection reported.",
        (tester) async {
          final held = holdChatActs(backend);
          await openTheCard(tester);
          await clickPin(tester);

          await loseAndWait(tester, held);
          final reported = tester.takeException();

          expect(
            (
              on: subscriptions.pinOn(tester),
              late: rowSays(PickerPage.designPages.id, 'On its way'),
              reported: '$reported',
            ),
            (on: true, late: true, reported: 'Bad state: Connection closed'),
          );
        },
      );

      Future<void> clickMain(WidgetTester tester) async {
        await tester.tap(subscriptions.subscriptionTab('Main'));
        await tester.pump();
      }

      testWidgets('when Main is clicked on its card, '
          'then in the frame you click it its card marks Main.', (
        tester,
      ) async {
        holdChatActs(backend);
        await openTheCard(tester);

        await clickMain(tester);

        expect(subscriptions.subscriptionTabs(tester).chosen, 'Main');
      });

      testWidgets('when Main is clicked on its card and 0.9 s pass, '
          'then its card still marks Main.', (tester) async {
        holdChatActs(backend);
        await openTheCard(tester);
        await clickMain(tester);

        await tester.pump(nearlyHeld);

        expect(subscriptions.subscriptionTabs(tester).chosen, 'Main');
      });

      testWidgets('when Main is clicked on its card and the server takes it, '
          'then its card marks Main, the move waiting for its next rest.', (
        tester,
      ) async {
        final held = holdChatActs(backend);
        await openTheCard(tester);
        await clickMain(tester);

        await letAnswer(tester, held);

        expect(
          (
            chosen: subscriptions.subscriptionTabs(tester).chosen,
            waits: backend.chats
                .singleWhere((chat) => chat.id == PickerPage.designPages.id)
                .subscriptionPick,
          ),
          (chosen: 'Main', waits: 'Main'),
        );
      });

      testWidgets('when Main is clicked on its card and the server refuses it, '
          'then its card marks Second again, and the refusal is reported.', (
        tester,
      ) async {
        final held = holdChatActs(backend);
        backend.chatActRefusal = const Refused('Main is gone.');
        await openTheCard(tester);
        await clickMain(tester);

        await letAnswer(tester, held);
        final reported = tester.takeException();

        expect(
          (
            chosen: subscriptions.subscriptionTabs(tester).chosen,
            reported: '$reported',
          ),
          (chosen: 'Second', reported: 'Refused: Main is gone.'),
        );
      });

      testWidgets(
        'when Main is clicked on its card, the connection drops before the server answers, and 10 s pass, '
        "then its card still marks Main, its row saying On its way in its time's place, the dropped connection reported.",
        (tester) async {
          final held = holdChatActs(backend);
          await openTheCard(tester);
          await clickMain(tester);

          await loseAndWait(tester, held);
          final reported = tester.takeException();

          expect(
            (
              chosen: subscriptions.subscriptionTabs(tester).chosen,
              late: rowSays(PickerPage.designPages.id, 'On its way'),
              reported: '$reported',
            ),
            (
              chosen: 'Main',
              late: true,
              reported: 'Bad state: Connection closed',
            ),
          );
        },
      );
    },
  );

  group(
    'Given Search and its team paused at 15:10, open on the desktop, the server holding what you do to a chat,',
    () {
      late FakeBackend backend;
      final now = DateTime(2026, 11, 6, 15, 12);

      setUp(() {
        backend = FakeBackend(
          chats: teamPausedAt(DateTime(2026, 11, 6, 15, 10)),
          clock: drawingClock(now),
        );
      });

      Future<void> open(WidgetTester tester) async {
        await pumpApp(tester, backend: backend, clock: drawingClock(now));
        await showChat(tester, PauseOneState.search.id);
      }

      Future<void> clickResume(WidgetTester tester) async {
        await tester.tap(pauseButton);
        await tester.pump();
      }

      testWidgets(
        'when Resume is clicked, '
        'then in the frame you click it its header reads Resuming Search, taking no click.',
        (tester) async {
          holdChatActs(backend);
          await open(tester);

          await clickResume(tester);

          expect(
            (shownPause(tester).label, shownPause(tester).onPressed),
            ('Resuming Search', null),
          );
        },
      );

      testWidgets('when Resume is clicked and 0.9 s pass, '
          'then its header still reads Resuming Search.', (tester) async {
        holdChatActs(backend);
        await open(tester);
        await clickResume(tester);

        await tester.pump(nearlyHeld);

        expect(pauseIn(tester).label, 'Resuming Search');
      });

      testWidgets('when Resume is clicked and the server takes it, '
          'then its header reads Pause Search, as Search is up.', (
        tester,
      ) async {
        final held = holdChatActs(backend);
        await open(tester);
        await clickResume(tester);

        await letAnswer(tester, held);

        expect(pauseIn(tester).label, 'Pause Search');
      });

      testWidgets(
        'when Resume is clicked and the server refuses it, '
        "then its header reads Resume Search again, and the chat's toast says why, the refusal reported.",
        (tester) async {
          final held = holdChatActs(backend);
          backend.chatMenuRefusal = const Refused('Search is moving.');
          await open(tester);
          await clickResume(tester);

          await letAnswer(tester, held);
          final reported = tester.takeException();

          expect(
            (
              label: pauseIn(tester).label,
              toast: inMenuToast(
                find.text('Search is moving.'),
              ).evaluate().length,
              reported: '$reported',
            ),
            (
              label: 'Resume Search',
              toast: 1,
              reported: 'Refused: Search is moving.',
            ),
          );
        },
      );

      testWidgets(
        'when Resume is clicked, the connection drops before the server answers, and 10 s pass, '
        "then its header still reads Resuming Search, its row saying On its way in its time's place, the dropped connection reported.",
        (tester) async {
          final held = holdChatActs(backend);
          await open(tester);
          await clickResume(tester);

          await loseAndWait(tester, held);
          final reported = tester.takeException();

          expect(
            (
              label: pauseIn(tester).label,
              late: rowSays(PauseOneState.search.id, 'On its way'),
              reported: '$reported',
            ),
            (
              label: 'Resuming Search',
              late: true,
              reported: 'Bad state: Connection closed',
            ),
          );
        },
      );
    },
  );

  group(
    'Given Search open on the desktop at rest with its team, its strip open, its prototyper and implementer at rest, its reviewer paused, the server holding what you do to a chat,',
    () {
      late FakeBackend backend;
      final now = DateTime(2026, 11, 6, 15, 12);

      setUp(() {
        backend = FakeBackend(
          chats: PauseOneState.atRest,
          clock: drawingClock(now),
        );
      });

      Future<void> openTheStrip(WidgetTester tester) =>
          openStripAt(tester, backend, now: now, chat: PauseOneState.search.id);

      testWidgets(
        'when Pause is clicked, '
        "then in the frame you click it its prototyper and implementer read pausing in its strip, as the server marks them, and its reviewer still reads paused (A426's answer 1 of round 1).",
        (tester) async {
          holdChatActs(backend);
          await openTheStrip(tester);

          await tester.tap(pauseButton);
          await tester.pump();

          expect(
            (
              prototyper: inStripRow('prototyper', 'pausing').evaluate().length,
              implementer: inStripRow(
                'implementer',
                'pausing',
              ).evaluate().length,
              reviewer: inStripRow('reviewer', 'paused').evaluate().length,
            ),
            (prototyper: 1, implementer: 1, reviewer: 1),
          );
        },
      );

      testWidgets(
        'when Pause is clicked and the server refuses it, '
        'then its prototyper and implementer read idle again in its strip, the refusal reported.',
        (tester) async {
          final held = holdChatActs(backend);
          backend.chatMenuRefusal = const Refused('Search is moving.');
          await openTheStrip(tester);
          await tester.tap(pauseButton);
          await tester.pump();

          await letAnswer(tester, held);
          final reported = tester.takeException();

          expect(
            (
              prototyper: inStripRow('prototyper', 'idle').evaluate().length,
              implementer: inStripRow('implementer', 'idle').evaluate().length,
              reported: '$reported',
            ),
            (
              prototyper: 1,
              implementer: 1,
              reported: 'Refused: Search is moving.',
            ),
          );
        },
      );
    },
  );

  group(
    "Given Design pages at work, kestrel's coordinator, with your roles coordinator, implementer and reviewer, on the desktop, its card open, the server holding what you do to a chat,",
    () {
      late FakeBackend backend;

      setUp(
        () =>
            backend = PickerPage.backend(PickerPage.working)
              ..roleFiles = yourRoles,
      );

      Future<void> openTheCard(WidgetTester tester) async {
        await card.openDesignPages(tester, backend);
        await card.openCard(tester);
      }

      Future<void> giveReviewer(WidgetTester tester) async {
        await card.openRoles(tester);
        await tester.tap(
          find.descendant(
            of: card.roleMenu,
            matching: find.widgetWithText(MenuItem, 'Reviewer'),
          ),
        );
        await tester.pump();
      }

      testWidgets('when Reviewer is picked from its roles, '
          'then in the frame you pick it its Role row reads Reviewer.', (
        tester,
      ) async {
        holdChatActs(backend);
        await openTheCard(tester);

        await giveReviewer(tester);

        expect(card.roleValueOf(tester), 'Reviewer');
      });

      testWidgets('when Reviewer is picked from its roles and 0.9 s pass, '
          'then its Role row still reads Reviewer.', (tester) async {
        holdChatActs(backend);
        await openTheCard(tester);
        await giveReviewer(tester);

        await tester.pump(nearlyHeld);

        expect(card.roleValueOf(tester), 'Reviewer');
      });

      testWidgets(
        'when Reviewer is picked from its roles and the server takes it, '
        'then its Role row reads Reviewer, the role waiting for its agent to relaunch in it.',
        (tester) async {
          final held = holdChatActs(backend);
          await openTheCard(tester);
          await giveReviewer(tester);

          await letAnswer(tester, held);

          expect(
            (
              role: card.roleValueOf(tester),
              waits: backend.chats
                  .singleWhere((chat) => chat.id == PickerPage.designPages.id)
                  .takesRole
                  ?.role,
            ),
            (role: 'Reviewer', waits: 'reviewer'),
          );
        },
      );

      testWidgets(
        'when Reviewer is picked from its roles and the server refuses it, '
        'then its Role row reads Coordinator again, and the refusal is reported.',
        (tester) async {
          final held = holdChatActs(backend);
          backend.roleRefusals.add('Reviewer is taken.');
          await openTheCard(tester);
          await giveReviewer(tester);

          await letAnswer(tester, held);
          final reported = tester.takeException();

          expect(
            (role: card.roleValueOf(tester), reported: '$reported'),
            (role: 'Coordinator', reported: 'Refused: Reviewer is taken.'),
          );
        },
      );

      testWidgets(
        'when Reviewer is picked from its roles, the connection drops before the server answers, and 10 s pass, '
        "then its Role row still reads Reviewer, its row saying On its way in its time's place, the dropped connection reported.",
        (tester) async {
          final held = holdChatActs(backend);
          await openTheCard(tester);
          await giveReviewer(tester);

          await loseAndWait(tester, held);
          final reported = tester.takeException();

          expect(
            (
              role: card.roleValueOf(tester),
              late: rowSays(PickerPage.designPages.id, 'On its way'),
              reported: '$reported',
            ),
            (
              role: 'Reviewer',
              late: true,
              reported: 'Bad state: Connection closed',
            ),
          );
        },
      );
    },
  );

  group(
    "Given Search compacted by the idle rule from 212k to 31k of Claude's 600k window at 15:20, its idle rule on, and the clock at 15:21, on the desktop, its context's popover open, the server holding what you do to a chat,",
    () {
      late FakeBackend backend;
      final now = DateTime(2026, 11, 6, 15, 21);

      setUp(() {
        final search = CompactionState.searchAtRest(
          tokens: 31200,
          window: 600000,
          ended: DateTime(2026, 11, 6, 15, 20),
          warmUntil: DateTime(2026, 11, 6, 16, 20),
          autoCompact: true,
        );
        backend = withSearch(
          search,
          CompactionState.threadEndingIn(
            Compaction(
              id: 'compaction-1',
              at: DateTime(2026, 11, 6, 15, 20),
              cause: CompactionCause.idle,
              before: 212000,
              after: 31200,
            ),
          ),
        );
      });

      Future<void> openThePopover(WidgetTester tester) async {
        await openAt(tester, backend, now: now, chat: ChatState.search.id);
        await openDonut(tester);
      }

      Future<void> clickTheRule(WidgetTester tester) async {
        await tester.tap(find.byType(ToggleSwitch));
        await tester.pump();
      }

      testWidgets('when Compact when idle is clicked, '
          'then in the frame you click it it is off.', (tester) async {
        holdChatActs(backend);
        await openThePopover(tester);

        await clickTheRule(tester);

        expect(ruleOn(tester), isFalse);
      });

      testWidgets('when Compact when idle is clicked and 0.9 s pass, '
          'then it is still off.', (tester) async {
        holdChatActs(backend);
        await openThePopover(tester);
        await clickTheRule(tester);

        await tester.pump(nearlyHeld);

        expect(ruleOn(tester), isFalse);
      });

      testWidgets('when Compact when idle is clicked and the server takes it, '
          "then it is off, as Search's row says.", (tester) async {
        final held = holdChatActs(backend);
        await openThePopover(tester);
        await clickTheRule(tester);

        await letAnswer(tester, held);

        expect(
          (
            on: ruleOn(tester),
            row: backend.chats
                .singleWhere((chat) => chat.id == ChatState.search.id)
                .autoCompact,
          ),
          (on: false, row: false),
        );
      });

      testWidgets(
        'when Compact when idle is clicked and the server refuses it, '
        'then it is on again, and the refusal is reported.',
        (tester) async {
          final held = holdChatActs(backend);
          backend.chatActRefusal = const Refused('Search is compacting.');
          await openThePopover(tester);
          await clickTheRule(tester);

          await letAnswer(tester, held);
          final reported = tester.takeException();

          expect(
            (on: ruleOn(tester), reported: '$reported'),
            (on: true, reported: 'Refused: Search is compacting.'),
          );
        },
      );

      testWidgets(
        'when Compact when idle is clicked, the connection drops before the server answers, and 10 s pass, '
        "then it is still off, Search's row saying On its way in its time's place, the dropped connection reported.",
        (tester) async {
          final held = holdChatActs(backend);
          await openThePopover(tester);
          await clickTheRule(tester);

          await loseAndWait(tester, held);
          final reported = tester.takeException();

          expect(
            (
              on: ruleOn(tester),
              late: rowSays(ChatState.search.id, 'On its way'),
              reported: '$reported',
            ),
            (on: false, late: true, reported: 'Bad state: Connection closed'),
          );
        },
      );
    },
  );

  group(
    "Given design page 17's chats on the desktop, Retry backoff open, archived 10 minutes ago, the server holding what you do to a chat,",
    () {
      late FakeBackend backend;

      setUp(() => backend = AgentsPage.backend());

      Future<void> open(WidgetTester tester) =>
          showAgentsPage(tester, backend, chat: AgentsPage.retryBackoff.id);

      Future<void> clickReopen(WidgetTester tester) async {
        await tester.tap(
          find.descendant(of: archivedBar, matching: find.text('Reopen')),
        );
        await tester.pump();
      }

      testWidgets(
        'when Reopen is clicked at its foot, '
        'then in the frame you click it the archived at the list\'s foot count 2.',
        (tester) async {
          holdChatActs(backend);
          await open(tester);

          await clickReopen(tester);

          expect(archivedCount('2'), isTrue);
        },
      );

      testWidgets('when Reopen is clicked at its foot and 0.9 s pass, '
          'then the archived still count 2.', (tester) async {
        holdChatActs(backend);
        await open(tester);
        await clickReopen(tester);

        await tester.pump(nearlyHeld);

        expect(archivedCount('2'), isTrue);
      });

      testWidgets(
        'when Reopen is clicked at its foot and the server takes it, '
        'then the archived count 2, and the composer stands at its foot in place of Reopen.',
        (tester) async {
          final held = holdChatActs(backend);
          await open(tester);
          await clickReopen(tester);

          await letAnswer(tester, held);

          expect(
            (
              archived: archivedCount('2'),
              bar: archivedBar.evaluate().length,
              composer: find.byType(Composer).evaluate().length,
            ),
            (archived: true, bar: 0, composer: 1),
          );
        },
      );

      testWidgets(
        'when Reopen is clicked at its foot and the server refuses it, '
        "then the archived count 3 again, and the chat's toast says why, the refusal reported.",
        (tester) async {
          final held = holdChatActs(backend);
          backend.chatMenuRefusal = const Refused('Retry backoff is moving.');
          await open(tester);
          await clickReopen(tester);

          await letAnswer(tester, held);
          final reported = tester.takeException();

          expect(
            (
              archived: archivedCount('3'),
              toast: inMenuToast(
                find.text('Retry backoff is moving.'),
              ).evaluate().length,
              reported: '$reported',
            ),
            (
              archived: true,
              toast: 1,
              reported: 'Refused: Retry backoff is moving.',
            ),
          );
        },
      );

      testWidgets(
        'when Reopen is clicked at its foot, the connection drops before the server answers, and 10 s pass, '
        "then the archived still count 2, its row saying On its way in its time's place, the dropped connection reported.",
        (tester) async {
          final held = holdChatActs(backend);
          await open(tester);
          await clickReopen(tester);

          await loseAndWait(tester, held);
          final reported = tester.takeException();

          expect(
            (
              archived: archivedCount('2'),
              late: rowSays(AgentsPage.retryBackoff.id, 'On its way'),
              reported: '$reported',
            ),
            (
              archived: true,
              late: true,
              reported: 'Bad state: Connection closed',
            ),
          );
        },
      );
    },
  );
}

/// A backend that answers a pause before its row says the agent pauses,
/// which it never does here, as a server whose rows lag behind its answers.
class _AnswersPausesFirst extends FakeBackend {
  _AnswersPausesFirst({super.chats, super.clock});

  @override
  Future<void> pause(ChatId chat) async => pauses.add(chat);
}
