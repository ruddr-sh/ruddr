import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_flutter/src/backend/fake_backend.dart';
import 'package:ruddr_flutter/src/shell/chat_threads.dart' show ThreadCard;
import 'package:ruddr_flutter/src/shell/decision_thread.dart' show NoteEditBox;
import 'package:ruddr_flutter/src/shell/decisions_state.dart'
    show PageNoteShows;
import 'package:ruddr_flutter/src/shell/thread_view.dart' show ThreadNote;
import 'package:ruddr_flutter/src/widgets/rested_row.dart';

import '../support/app.dart';
import '../support/ask_once.dart' show inQuestion, question;
import '../support/decision_fixtures.dart';
import '../support/decision_panel.dart';
import '../support/files_fixtures.dart';
import '../support/fixtures.dart';
import '../support/key_stops.dart';
import '../support/links.dart';
import '../support/machine.dart';
import '../support/machine_fixtures.dart';
import '../support/motion.dart' show drawnOpacityOf;
import '../support/page_fixtures.dart';
import '../support/pages.dart';
import '../support/pair_phone.dart';
import '../support/pull_checks.dart';
import '../support/pull_requests.dart';
import '../support/reviews.dart';
import '../support/same_threads.dart';
import '../support/semantics.dart';
import '../support/templates.dart' show iconButtonSaying;
import 'decision_thread_note_test.dart' show entryOf, noted, p8With, replied;
import 'edits_go_with_notes_test.dart' show clickEdit;
import 'files_test.dart' show showKestrelFiles;
import 'page_margin_test.dart' show webWith;
import 'page_notes_test.dart' show waitingBackend, waitingNoteOf;
import 'paired_phones_test.dart'
    show halfPastTwo, iPhone, inPhones, pcOnWiFi, pixel;
import 'providers_subscriptions_test.dart' show claudeHead;
import 'team_lines_test.dart' show clipboardOf;

// → from a row that can't be pressed itself, on the desktop, goes to what only a
// rest shows on it (navigation.md, *Tab reaches every button*; A696): a note's
// Copy in a decision's, a page's and a file's thread, a check's buttons, a
// collaborator's ✕, a paired phone's Unpair and a subscription's Remove. The
// rule itself is in ../widgets/key_stops_test.dart, a phone's checks in
// ../phone/keys_in_rows_test.dart.

/// The row that [finder] stands in, which can't be pressed itself.
Finder rowOf(Finder finder) =>
    find.ancestor(of: finder, matching: find.byType(RestedRow)).first;

void main() {
  readsSemantics();

  testWidgets(
    "Given P8 in the panel, your note in its thread and its agent's reply under it, "
    'when Tab comes in its thread, → is pressed and then Enter, '
    "then it came on the reply, the newest, went to its Copy, and copied the reply's words.",
    (tester) async {
      await showDecision(
        tester,
        p8With([
          noted('n1', 20, 'Which one keeps the chat in sight?', version: 1),
          replied('r1', 31, 'Docked keeps it in sight.'),
        ]),
        DecisionsPage.p8.id,
      );
      final copied = clipboardOf(tester);

      final onReply = await tabIntoThreadOf(
        tester,
        entryOf('Docked keeps it in sight.'),
      );
      final reached = await rightBy(tester, 1);
      await pressOn(tester, LogicalKeyboardKey.enter);

      expect(onReply, isTrue);
      expect(reached, ['Copy']);
      expect(copied, ['Docked keeps it in sight.']);
    },
  );

  testWidgets(
    'Given n4 whole beside the decisions page, it and your write under it waiting for Send notes, '
    'when Tab comes in its thread and → is pressed three times, '
    'then it came on your write, the newest, and goes to its Copy, its Edit and its Delete.',
    (tester) async {
      await startWithPage(tester, waitingBackend(), webWith());
      await openPageExpanded(tester, shows: const PageNoteShows('n4'));

      final onWrite = await tabIntoThreadOf(
        tester,
        waitingNoteOf(PagesPage.n4More.words!),
      );
      final reached = await rightBy(tester, 3);

      expect(onWrite, isTrue);
      expect(reached, ['Copy', 'Edit', 'Delete']);
    },
  );

  testWidgets(
    'Given n4 whole beside the decisions page, your write under it that waits for Send notes open in its box, '
    'when Tab is pressed in that box, '
    'then the keyboard is on its Send.',
    (tester) async {
      await startWithPage(
        tester,
        waitingBackend(),
        webWith(),
        frame: FakeFrame(),
      );
      await openPageExpanded(tester, shows: const PageNoteShows('n4'));
      await clickEdit(tester, await mouseIn(tester), PagesPage.n4More.words!);

      final reached = await tab(tester);

      expect(reached, ['Send']);
      expect(isAt(tester, find.byType(NoteEditBox)), isTrue);
    },
  );

  testWidgets(
    'Given a thread on a line of a file its agent answered, whole beside the file, '
    'when Tab comes in it and → is pressed, '
    'then it came on the answer, the newest, and goes to its Copy.',
    (tester) async {
      await showKestrelFiles(
        tester,
        fileWith([(words: 'Is this path short?', stands: Stands.waiting)]),
      );
      await openFileInFiles(tester, CodeFiles.socketPath);
      await tester.tap(find.byType(ThreadCard));
      await letPageSettle(tester);

      final onAnswer = await tabIntoThreadOf(
        tester,
        find.byType(ThreadNote).last,
      );
      final reached = await rightBy(tester, 1);

      expect(onAnswer, isTrue);
      expect(reached, ['Copy']);
    },
  );

  testWidgets(
    "Given PR #212's checks, the keyboard on the failed one's row, "
    'when → is pressed twice, then Enter, '
    'then it goes to Ask an agent and Open on GitHub, which opens it there.',
    (tester) async {
      final links = OpenedLinks();
      await startWithReview(
        tester,
        MadeChecks.backend(MadeChecks.drawn),
        overrides: [links.override],
      );
      await openReviewExpanded(tester);
      await openChecks(tester);
      await goToRow(tester, checkLine(MadeChecks.failedName));

      final reached = await rightBy(tester, 2);
      await pressOn(tester, LogicalKeyboardKey.enter);

      expect(reached, ['Ask an agent', 'Open on GitHub']);
      expect(
        [for (final (link, _) in links.opened) '$link'],
        [MadeChecks.failedUrl],
      );
    },
  );

  testWidgets(
    "Given harbor's Collaborators list, the keyboard on tolsen's row, "
    'when → is pressed, then Enter, '
    'then it goes to its ✕, tolsen leaves the list, and the keyboard is on the one in its place.',
    (tester) async {
      await startOnHarbor(
        tester,
        HarborPulls.backend(HarborPulls.all, collaborators: HarborPulls.listed),
      );
      await openCollaborators(tester);
      await goToRow(tester, collaboratorRow('tolsen'));

      final reached = await rightBy(tester, 1);
      await pressOn(tester, LogicalKeyboardKey.enter);
      await waitOut(tester);

      expect(reached, ['Remove tolsen from collaborators']);
      expect(collaboratorRow('tolsen'), findsNothing);
      expect(isOnWhole(tester, collaboratorRow('mira-k')), isTrue);
    },
  );

  group(
    'Given a Pixel 9 and an iPhone paired with this PC, Pair a phone open, the keyboard on the Pixel 9,',
    () {
      Future<void> show(WidgetTester tester) async {
        final clock = halfPastTwo();
        await startPairing(
          tester,
          FakeBackend(chats: [ChatState.search], clock: clock)
            ..pairs([pixel, iPhone]),
          clock: clock,
          network: pcOnWiFi,
        );
        await openPairPhone(tester);
        await goToRow(tester, rowOf(inPhones(find.text('Pixel 9'))));
      }

      testWidgets('when → is pressed, '
          'then it goes to its Unpair, which shows.', (tester) async {
        await show(tester);

        final reached = await rightBy(tester, 1);

        expect(reached, ['Unpair Pixel 9']);
        expect(drawnOpacityOf(tester, iconButtonSaying('Unpair Pixel 9')), 1);
      });

      testWidgets(
        'when → is pressed, Enter, and then Escape as it asks whether to unpair it, '
        'then the keyboard is on its Unpair again, which shows still.',
        (tester) async {
          await show(tester);
          await rightBy(tester, 1);

          await pressOn(tester, LogicalKeyboardKey.enter);
          final asked = inQuestion(
            find.text('Unpair Pixel 9?'),
          ).evaluate().length;
          await pressOn(tester, LogicalKeyboardKey.escape);

          expect((asked, question.evaluate().length), (1, 0));
          expect(keysOn(tester), 'Unpair Pixel 9');
          expect(drawnOpacityOf(tester, iconButtonSaying('Unpair Pixel 9')), 1);
        },
      );
    },
  );

  testWidgets(
    "Given Claude's two subscriptions each opened in Providers, the keyboard on Second's head, "
    'when → is pressed twice, '
    'then it goes past its plan to its Remove, which shows.',
    (tester) async {
      await showDesktop(tester, FakeBackend(machine: PlansDrawn.machineWith()));
      await openProvidersPanel(tester, claudeMark);
      await tapInProviders(tester, claudeHead);
      await goToRow(tester, rowOf(inProvidersPanel(find.text('Second'))));

      final reached = await rightBy(tester, 2);

      expect(reached.last, 'Remove Second');
      expect(drawnOpacityOf(tester, iconButtonSaying('Remove Second')), 1);
    },
  );

  testWidgets(
    "Given Claude's windows in Providers, the keyboard on the week's row, "
    'when → is pressed, '
    'then it goes to its eye, which shows.',
    (tester) async {
      await showDesktop(
        tester,
        FakeBackend(machine: SubscriptionsDrawn.machine),
      );
      await openProvidersPanel(tester, claudeMark);
      final week = rowOf(inProvidersPanel(find.text('Week')).first);
      await goToRow(tester, week);

      final reached = await rightBy(tester, 1);

      const eye = 'Hide from the status bar';
      expect(reached, [eye]);
      expect(
        drawnOpacityOf(
          tester,
          find.descendant(of: week, matching: iconButtonSaying(eye)),
        ),
        1,
      );
    },
  );
}
