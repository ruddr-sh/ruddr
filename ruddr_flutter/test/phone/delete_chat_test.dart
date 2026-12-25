import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_flutter/src/backend/fake_backend.dart';
import 'package:ruddr_flutter/src/phone/chat_screen.dart';
import 'package:ruddr_flutter/src/shell/chat_list.dart' show ChatRow;

import '../support/agents_page_fixtures.dart';
import '../support/ask_once.dart';
import '../support/chat_menu.dart';
import '../support/fixtures.dart' show MadeUp;
import '../support/motion.dart';
import '../support/semantics.dart';
import '../support/tide_routines.dart';
import 'state_today_test.dart' show pressBack;

// A chat's Delete on the phone (L538; phone.md, *Unpair*): Delete… in its
// ⋮ asks at the screen's centre, over the whole screen dimmed, as
// everything that can't be undone does there, with the words of Delete's
// sheet on the desktop and its Delete. Cancel, Back and a tap outside it
// leave the chat as it was.

/// What stands of the open chat: whether Delete's question shows, whether
/// the chat's screen does, and how many chats the server was asked to
/// delete.
({bool asks, bool open, int deletes}) chatStands(FakeBackend backend) => (
  asks: question.evaluate().isNotEmpty,
  open: find.byType(ChatScreen).evaluate().isNotEmpty,
  deletes: backend.deletes.length,
);

void main() {
  readsSemantics();

  group("Given design page 17's chats on the phone, Triage open,", () {
    late FakeBackend backend;

    setUp(() {
      backend = AgentsPage.backend();
    });

    Future<void> openTriage(WidgetTester tester) =>
        showAgentsPageOnPhone(tester, backend, chat: AgentsPage.triage.id);

    testWidgets(
      'when Delete… is chosen in its ⋮, '
      "then it asks to delete Triage at the screen's centre, over the whole screen dimmed, with what Ruddr forgets and that its session stays Codex's, Triage still open.",
      (tester) async {
        await openTriage(tester);

        await chooseInChatMenu(tester, 'Delete…');

        expect(
          {
            'words': questionWords(tester),
            'centred': questionOffCentre(tester).distance < 1,
            'dimmed': screenDimmed(tester),
            'now': chatStands(backend),
          },
          {
            'words': [
              'Delete Triage?',
              'Ruddr forgets the chat: its messages here, its name and its '
                  'avatar. Its pages and decisions stay with Basalt upkeep.',
              "Its session stays Codex's, where it ran, and Bring in can "
                  'find it again.',
              'Cancel',
              'Delete',
            ],
            'centred': true,
            'dimmed': true,
            'now': (asks: true, open: true, deletes: 0),
          },
        );
      },
    );

    testWidgets('when Delete… is chosen in its ⋮ and Delete in its question, '
        'then the question goes and the server is asked to delete Triage.', (
      tester,
    ) async {
      await openTriage(tester);
      await chooseInChatMenu(tester, 'Delete…');

      await tester.tap(inQuestion(find.text('Delete')));
      await settle(tester);

      expect(
        {'asks': question.evaluate().isNotEmpty, 'deletes': backend.deletes},
        {
          'asks': false,
          'deletes': [AgentsPage.triage.id],
        },
      );
    });

    testWidgets('when Delete… is chosen in its ⋮ and Delete in its question, '
        "then Home's list shows, without Triage.", (tester) async {
      await openTriage(tester);
      await chooseInChatMenu(tester, 'Delete…');

      await tester.tap(inQuestion(find.text('Delete')));
      await settle(tester);

      expect(
        (
          open: find.byType(ChatScreen).evaluate().length,
          list: find.byType(ChatRow).hitTestable().evaluate().isNotEmpty,
          triage: find.text('Triage').evaluate().length,
        ),
        (open: 0, list: true, triage: 0),
      );
    });

    testWidgets('when Delete… is chosen in its ⋮ and Cancel in its question, '
        'then the question goes, Triage still open.', (tester) async {
      await openTriage(tester);
      await chooseInChatMenu(tester, 'Delete…');

      await tester.tap(inQuestion(find.text('Cancel')));
      await settle(tester);

      expect(chatStands(backend), (asks: false, open: true, deletes: 0));
    });

    testWidgets('when Delete… is chosen in its ⋮ and then Back, '
        'then the question goes, Triage still open.', (tester) async {
      await openTriage(tester);
      await chooseInChatMenu(tester, 'Delete…');

      await pressBack(tester);

      expect(chatStands(backend), (asks: false, open: true, deletes: 0));
    });

    testWidgets(
      'when Delete… is chosen in its ⋮ and then the dimmed screen outside the question, '
      'then the question goes, Triage still open.',
      (tester) async {
        await openTriage(tester);
        await chooseInChatMenu(tester, 'Delete…');

        await tester.tapAt(
          tester.getRect(questionBox).bottomCenter + const Offset(0, 40),
        );
        await settle(tester);

        expect(chatStands(backend), (asks: false, open: true, deletes: 0));
      },
    );

    testWidgets(
      'when Delete… is chosen in its ⋮, Cancel in its question, and Delete… again, '
      "then it asks to delete Triage again at the screen's centre.",
      (tester) async {
        await openTriage(tester);
        await chooseInChatMenu(tester, 'Delete…');
        await tester.tap(inQuestion(find.text('Cancel')));
        await settle(tester);

        await chooseInChatMenu(tester, 'Delete…');

        expect(
          (
            title: inQuestion(find.text('Delete Triage?')).evaluate().length,
            centred: questionOffCentre(tester).distance < 1,
          ),
          (title: 1, centred: true),
        );
      },
    );
  });

  testWidgets('Given Ship 2.1 open on the phone, with a routine, Tide report, '
      'when Delete… is chosen in its ⋮, '
      'then the question says that its routine, Tide report, goes with it.', (
    tester,
  ) async {
    await showAgentsPageOnPhone(
      tester,
      FakeBackend(chats: MadeUp.chats, routines: [TideRoutines.report]),
      chat: MadeUp.ship.id,
    );

    await chooseInChatMenu(tester, 'Delete…');

    expect(
      questionWords(tester)[1],
      'Ruddr forgets the chat: its messages here, its name and its avatar. '
      'Its routine, Tide report, goes with it. '
      'Its pages and decisions stay with tide.',
    );
  });
}
