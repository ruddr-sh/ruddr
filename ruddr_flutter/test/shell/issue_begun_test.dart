import 'dart:async';

import 'package:flutter/widgets.dart' show EditableText;
import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_flutter/src/backend/fake_backend.dart';
import 'package:ruddr_flutter/src/model/review.dart' show ReviewBox;
import 'package:ruddr_flutter/src/shell/draft_sync.dart' show draftPause;
import 'package:ruddr_flutter/src/shell/issue_glance.dart' show IssueBox;
import 'package:ruddr_flutter/src/shell/kept_sends.dart' show keptAfter;
import 'package:ruddr_flutter/src/shell/page_pane.dart' show BoxSwitch;

import '../support/app.dart' show deliver;
import '../support/cut_off.dart';
import '../support/fixtures.dart';
import '../support/handed_view.dart' show closeRuddr;
import '../support/issue_threads.dart';
import '../support/issues.dart';
import '../support/motion.dart';
import '../support/phone_issues.dart'
    show boxSheet, openBox, openLocalDatabaseOnPhone;
import '../support/pull_asks.dart' show HarborAsk;
import '../support/pull_requests.dart' show inIssue;
import '../support/semantics.dart' show readsSemantics;

// What you begin in an issue's box with no connection (A622; chat.md, *Your
// draft follows you*): it's there as any other box's is, after a quit too, on
// the side you wrote it on, and a note that waited takes no words but its own.

/// Waits until this device keeps what you typed, the server out of its reach.
Future<void> untilKept(WidgetTester tester) async {
  await tester.pump(draftPause);
  await tester.pump(keptAfter);
  await deliver(tester);
}

/// Waits until what this device kept is written, the server there.
Future<void> untilWritten(WidgetTester tester) async {
  await tester.pump(draftPause);
  await deliver(tester);
  await settle(tester);
}

void main() {
  // The phone's box at rest is found by its name.
  readsSemantics();

  group(
    "Given harbor's #6150 in no chat, \"On it.\" typed on its box's Note with the connection gone, and Ruddr quit,",
    () {
      late CutOff backend;
      late SendsOnDevice sends;

      setUp(() {
        backend = cutOffHarbor();
        sends = SendsOnDevice();
      });

      Future<void> open(WidgetTester tester) => openLocalDatabase(
        tester,
        backend,
        overrides: cutOffStart(backend, sends: sends),
      );

      Future<void> typeAndQuit(WidgetTester tester) async {
        await open(tester);
        backend.goAway();
        await deliver(tester);
        await turnBoxTo(tester, BoxSwitch.noteLabel);
        await writeInBox(tester, 'On it.');
        await untilKept(tester);
        await closeRuddr(tester);
      }

      testWidgets(
        'when Ruddr opens it again with the connection back, '
        'then its box holds "On it." on Note, and so does the server, this device keeping nothing.',
        (tester) async {
          await typeAndQuit(tester);
          backend.comeBack();

          await open(tester);
          await untilWritten(tester);

          expect(
            (
              box: boxShows(tester),
              server: backend.issueDraftsWritten.lastOrNull,
              device: sends.holds,
            ),
            (
              box: (on: ReviewBox.note, words: 'On it.'),
              server: (MadeUp.harbor.id, number, 'On it.', true),
              device: null,
            ),
          );
        },
      );

      testWidgets(
        'when Ruddr opens it again with the connection still gone, and it comes back, '
        'then its box holds "On it." on Note, and so does the server.',
        (tester) async {
          await typeAndQuit(tester);

          await open(tester);
          await untilKept(tester);
          await comeBack(tester, backend);
          await untilWritten(tester);

          expect(
            (
              box: boxShows(tester),
              server: backend.issueDraftsWritten.lastOrNull,
            ),
            (
              box: (on: ReviewBox.note, words: 'On it.'),
              server: (MadeUp.harbor.id, number, 'On it.', true),
            ),
          );
        },
      );

      testWidgets(
        'when Ruddr opens on the list with the connection back, and your phone opens the issue, '
        "then your phone's box holds \"On it.\".",
        (tester) async {
          await typeAndQuit(tester);
          backend.comeBack();
          await startOnIssues(
            tester,
            backend,
            overrides: cutOffStart(backend, sends: sends),
          );
          await untilWritten(tester);
          await closeRuddr(tester);

          await openLocalDatabaseOnPhone(tester, backend);
          await openBox(tester);

          expect(wordsOnPhone(tester), 'On it.');
        },
      );
    },
  );

  testWidgets(
    "Given harbor's #6150, which Release notes works on, \"On it.\" typed on its box's Comment with the connection gone, and Ruddr quit, "
    'when Ruddr opens it again with the connection back, '
    'then its box holds "On it." on Comment, and so does the server.',
    (tester) async {
      final backend = cutOffHarbor()
        ..tellIssue(
          MadeUp.harbor.id,
          HarborIssues.localDatabaseGlance.answeredBy(
            HarborAsk.releaseNotes.id,
          ),
        );
      final sends = SendsOnDevice();
      Future<void> open() => openLocalDatabase(
        tester,
        backend,
        overrides: cutOffStart(backend, sends: sends),
      );
      await open();
      backend.goAway();
      await deliver(tester);
      await turnBoxTo(tester, BoxSwitch.commentLabel);
      await writeInBox(tester, 'On it.');
      await untilKept(tester);
      await closeRuddr(tester);
      backend.comeBack();

      await open();
      await untilWritten(tester);

      expect(
        (box: boxShows(tester), server: backend.issueDraftsWritten.lastOrNull),
        (
          box: (on: ReviewBox.comment, words: 'On it.'),
          server: (MadeUp.harbor.id, number, 'On it.', false),
        ),
      );
    },
  );

  testWidgets(
    "Given harbor's #6150 on your phone, \"On it.\" typed in its box with the connection gone, and Ruddr ended, "
    'when Ruddr opens it again there with the connection back, '
    'then its box holds "On it.".',
    (tester) async {
      final backend = cutOffHarbor();
      final sends = SendsOnDevice();
      Future<void> open() => openLocalDatabaseOnPhone(
        tester,
        backend,
        overrides: cutOffStart(backend, sends: sends),
      );
      await open();
      await openBox(tester);
      backend.goAway();
      await deliver(tester);
      await tester.enterText(
        find.descendant(of: boxSheet, matching: find.byType(EditableText)),
        'On it.',
      );
      await untilKept(tester);
      await closeRuddr(tester);
      backend.comeBack();

      await open();
      await untilWritten(tester);
      await openBox(tester);

      expect(wordsOnPhone(tester), 'On it.');
    },
  );

  testWidgets(
    "Given harbor's #6150, which Release notes works on, \"Why May?\" sent from its box as a note, then \"And June?\" begun there, with the connection gone, and Ruddr quit, "
    'when Ruddr opens it again with the connection back, '
    'then the server has the one note, and its box holds "And June?".',
    (tester) async {
      final sends = SendsOnDevice();
      final backend = cutOffHarbor()
        ..tellIssue(
          MadeUp.harbor.id,
          HarborIssues.localDatabaseGlance.answeredBy(
            HarborAsk.releaseNotes.id,
          ),
        );
      Future<void> open() => openLocalDatabase(
        tester,
        backend,
        overrides: cutOffStart(backend, sends: sends),
      );
      await open();
      backend
        ..goAway()
        ..sendsUnreached = true;
      await deliver(tester);
      await sendNoteInBox(tester, 'Why May?');
      await writeInBox(tester, 'And June?');
      await untilKept(tester);
      await closeRuddr(tester);
      backend
        ..sendsUnreached = false
        ..comeBack();

      await open();
      await untilWritten(tester);

      expect(
        (
          notes: [for (final note in threadOf(backend)) note.words].join(', '),
          box: boxShows(tester),
          server: backend.issueDraftsWritten.lastOrNull,
        ),
        (
          notes: 'Why May?',
          box: (on: ReviewBox.note, words: 'And June?'),
          server: (MadeUp.harbor.id, number, 'And June?', true),
        ),
      );
    },
  );

  group("Given harbor's #6150, which Release notes works on,", () {
    late FakeBackend backend;
    late SendsOnDevice sends;

    setUp(() {
      backend = backendOn(chat: HarborAsk.releaseNotes.id);
      sends = SendsOnDevice();
    });

    testWidgets(
      'when you send "Why May?" from its box as a note, and "It moves to June.", written there on your phone as it goes, reaches the server before it, '
      "then the server has the note, and its box holds your phone's words (the coordinator on A622, round 2).",
      (tester) async {
        await openLocalDatabase(
          tester,
          backend,
          overrides: cutOffStart(backend, sends: sends),
        );
        await turnBoxTo(tester, BoxSwitch.noteLabel);
        await writeInBox(tester, 'Why May?');
        await untilWritten(tester);
        final arrives = Completer<void>();
        backend.notedAfter = arrives.future;
        await sendNoteInBox(tester, 'Why May?');

        await backend.setIssueDraft(
          MadeUp.harbor.id,
          number,
          'It moves to June.',
        );
        arrives.complete();
        await untilWritten(tester);

        expect(
          (
            notes: [
              for (final note in threadOf(backend)) note.words,
            ].join(', '),
            box: boxShows(tester),
          ),
          (
            notes: 'Why May?',
            box: (on: ReviewBox.comment, words: 'It moves to June.'),
          ),
        );
      },
    );

    testWidgets(
      'when you send "Why May?" from its box as a note before the answer to its save comes, and "It moves to June." is written there on your phone before that answer, '
      "then the server has the note, and its box holds your phone's words (the coordinator on S832, round 1).",
      (tester) async {
        await openLocalDatabase(
          tester,
          backend,
          overrides: cutOffStart(backend, sends: sends),
        );
        await turnBoxTo(tester, BoxSwitch.noteLabel);
        final answers = Completer<void>();
        backend.issueDraftsWait.add(answers.future);
        await writeInBox(tester, 'Why May?');
        await tester.pump(draftPause);
        await deliver(tester);
        final saved = backend.issueDraftsWritten.lastOrNull?.$3;
        await tester.tap(inIssue(find.text(IssueBox.sendNoteLabel)));
        await settle(tester);

        await backend.setIssueDraft(
          MadeUp.harbor.id,
          number,
          'It moves to June.',
        );
        await deliver(tester);
        final sentBefore = threadOf(backend).length;
        answers.complete();
        await untilWritten(tester);

        expect(
          (
            saved: saved,
            sentBefore: sentBefore,
            notes: [
              for (final note in threadOf(backend)) note.words,
            ].join(', '),
            box: boxShows(tester),
          ),
          (
            saved: 'Why May?',
            sentBefore: 0,
            notes: 'Why May?',
            box: (on: ReviewBox.comment, words: 'It moves to June.'),
          ),
        );
      },
    );

    testWidgets(
      'when "It moves to June." is written in its box on your phone as you type "Why May?" there, and you send that as a note before it\'s saved, '
      "then the server has the note, and its box holds your phone's words (the coordinator on S832, round 1).",
      (tester) async {
        await openLocalDatabase(
          tester,
          backend,
          overrides: cutOffStart(backend, sends: sends),
        );
        await turnBoxTo(tester, BoxSwitch.noteLabel);
        await writeInBox(tester, 'Why May?');
        await backend.setIssueDraft(
          MadeUp.harbor.id,
          number,
          'It moves to June.',
        );
        await deliver(tester);
        final here = boxShows(tester).words;

        await tester.tap(inIssue(find.text(IssueBox.sendNoteLabel)));
        await settle(tester);
        await untilWritten(tester);

        expect(
          (
            here: here,
            notes: [
              for (final note in threadOf(backend)) note.words,
            ].join(', '),
            box: boxShows(tester),
          ),
          (
            here: 'Why May?',
            notes: 'Why May?',
            box: (on: ReviewBox.comment, words: 'It moves to June.'),
          ),
        );
      },
    );

    testWidgets(
      'when your note "Why May?" waits for the connection, your phone writes "And June?" in its box meanwhile, and the connection comes back, '
      'then the server has the note, and the box holds "And June?" still.',
      (tester) async {
        await openLocalDatabase(
          tester,
          backend,
          overrides: cutOffStart(backend, sends: sends),
        );
        cutOff(backend);
        await sendNoteInBox(tester, 'Why May?');
        await tester.pump(keptAfter);

        await backend.setIssueDraft(
          MadeUp.harbor.id,
          number,
          'And June?',
          note: true,
        );
        reachAgain(backend);
        await untilWritten(tester);

        expect(
          (
            notes: [
              for (final note in threadOf(backend)) note.words,
            ].join(', '),
            box: boxShows(tester).words,
          ),
          (notes: 'Why May?', box: 'And June?'),
        );
      },
    );

    testWidgets(
      'when your note "Why May?" waits for the connection, you quit, and Ruddr opens on the list as the server refuses it, '
      "then the server keeps it in the issue's box, once, on Note.",
      (tester) async {
        await openLocalDatabase(
          tester,
          backend,
          overrides: cutOffStart(backend, sends: sends),
        );
        cutOff(backend);
        await sendNoteInBox(tester, 'Why May?');
        await tester.pump(keptAfter);
        await closeRuddr(tester);
        backend.pageRefusals[FakeBackend.issuePageOf(number)] =
            'the chat is archived';
        reachAgain(backend);

        await startOnIssues(
          tester,
          backend,
          overrides: cutOffStart(backend, sends: sends),
        );
        await untilWritten(tester);

        expect(backend.issueDraftsWritten.lastOrNull, (
          MadeUp.harbor.id,
          number,
          'Why May?',
          true,
        ));
      },
    );
  });

  group(
    "Given harbor's #6150 in no chat, \"On it.\" on its box's Comment, as the server has it,",
    () {
      late CutOff backend;
      late SendsOnDevice sends;

      setUp(() {
        backend = cutOffHarbor();
        sends = SendsOnDevice();
      });

      Future<void> open(WidgetTester tester) => openLocalDatabase(
        tester,
        backend,
        overrides: cutOffStart(backend, sends: sends),
      );

      Future<void> openWithOnIt(WidgetTester tester) async {
        await open(tester);
        await turnBoxTo(tester, BoxSwitch.commentLabel);
        await writeInBox(tester, 'On it.');
        await untilWritten(tester);
      }

      testWidgets('when you turn the box to Note and type nothing more, '
          'then the server has it on Note.', (tester) async {
        await openWithOnIt(tester);

        await turnBoxTo(tester, BoxSwitch.noteLabel);
        await untilWritten(tester);

        expect(backend.issueDraftsWritten.lastOrNull, (
          MadeUp.harbor.id,
          number,
          'On it.',
          true,
        ));
      });

      testWidgets(
        'when you turn the box to Note with the connection gone, quit, and open Ruddr again with it back, '
        'then the box holds "On it." on Note, and so does the server.',
        (tester) async {
          await openWithOnIt(tester);

          backend.goAway();
          await deliver(tester);
          await turnBoxTo(tester, BoxSwitch.noteLabel);
          await untilKept(tester);
          await closeRuddr(tester);
          backend.comeBack();
          await open(tester);
          await untilWritten(tester);

          expect(
            (
              box: boxShows(tester),
              server: backend.issueDraftsWritten.lastOrNull,
            ),
            (
              box: (on: ReviewBox.note, words: 'On it.'),
              server: (MadeUp.harbor.id, number, 'On it.', true),
            ),
          );
        },
      );
    },
  );

  group(
    "Given harbor's #6150, which Release notes works on, \"Why May?\" on its box's Note, as the server has it, sent with the connection gone,",
    () {
      late CutOff backend;
      late SendsOnDevice sends;

      setUp(() {
        backend = cutOffHarbor()
          ..tellIssue(
            MadeUp.harbor.id,
            HarborIssues.localDatabaseGlance.answeredBy(
              HarborAsk.releaseNotes.id,
            ),
          );
        sends = SendsOnDevice();
      });

      Future<void> sendWithNoConnection(WidgetTester tester) async {
        await openLocalDatabase(
          tester,
          backend,
          overrides: cutOffStart(backend, sends: sends),
        );
        await turnBoxTo(tester, BoxSwitch.noteLabel);
        await writeInBox(tester, 'Why May?');
        await untilWritten(tester);
        backend
          ..goAway()
          ..sendsUnreached = true;
        await deliver(tester);
        await sendNoteInBox(tester, 'Why May?');
        await tester.pump(keptAfter);
      }

      Future<void> opensOnTheList(WidgetTester tester) async {
        backend
          ..sendsUnreached = false
          ..comeBack();
        await startOnIssues(
          tester,
          backend,
          overrides: cutOffStart(backend, sends: sends),
        );
        await untilWritten(tester);
      }

      testWidgets(
        'when you quit, and Ruddr opens on the list with the connection back, '
        "then the server has the note, and nothing in the issue's box.",
        (tester) async {
          await sendWithNoConnection(tester);

          await closeRuddr(tester);
          await opensOnTheList(tester);

          expect(
            (
              notes: [
                for (final note in threadOf(backend)) note.words,
              ].join(', '),
              box: backend.issueDraftsWritten.lastOrNull?.$3,
            ),
            (notes: 'Why May?', box: ''),
          );
        },
      );

      testWidgets(
        'when "It moves to June.", typed on Comment on your phone before you sent the note, reaches the server first, you quit, and Ruddr opens on the list with the connection back, '
        "then the server has the note, and the issue's box holds your phone's words, on Comment (the coordinator on A622, round 2).",
        (tester) async {
          await sendWithNoConnection(tester);

          await closeRuddr(tester);
          backend.comeBack();
          await backend.setIssueDraft(
            MadeUp.harbor.id,
            number,
            'It moves to June.',
            typed: (ago: const Duration(minutes: 1), over: 1, write: null),
          );
          await opensOnTheList(tester);
          await openLocalDatabase(
            tester,
            backend,
            overrides: cutOffStart(backend, sends: sends),
          );

          expect(
            (
              notes: [
                for (final note in threadOf(backend)) note.words,
              ].join(', '),
              box: boxShows(tester),
            ),
            (
              notes: 'Why May?',
              box: (on: ReviewBox.comment, words: 'It moves to June.'),
            ),
          );
        },
      );

      testWidgets(
        'when you quit, Ruddr opens on the list with the connection back, which goes again as the note\'s words leave the box, and comes back once "It moves to June." is written on Comment on your phone, '
        "then the issue's box holds your phone's words (the coordinator on A622, round 2).",
        (tester) async {
          await sendWithNoConnection(tester);

          await closeRuddr(tester);
          final leaves = backend.holdNextDraft();
          await opensOnTheList(tester);
          final left = leaves.reached.isCompleted;
          await backend.setIssueDraft(
            MadeUp.harbor.id,
            number,
            'It moves to June.',
          );
          backend.goAway();
          await deliver(tester);
          await tester.pump(keptAfter);
          backend.comeBack();
          await untilWritten(tester);
          await openLocalDatabase(
            tester,
            backend,
            overrides: cutOffStart(backend, sends: sends),
          );

          expect(
            (left, boxShows(tester)),
            (true, (on: ReviewBox.comment, words: 'It moves to June.')),
          );
        },
      );

      testWidgets(
        'when you begin "It moves to June." on Comment, quit, and Ruddr opens with the connection back as the server refuses the note, '
        "then the issue's box holds both, on Note, your agent's words never up for Post.",
        (tester) async {
          await sendWithNoConnection(tester);

          await turnBoxTo(tester, BoxSwitch.commentLabel);
          await writeInBox(tester, 'It moves to June.');
          await untilKept(tester);
          await closeRuddr(tester);
          backend.pageRefusals[FakeBackend.issuePageOf(number)] =
              'the chat is archived';
          await opensOnTheList(tester);

          expect(backend.issueDraftsWritten.lastOrNull, (
            MadeUp.harbor.id,
            number,
            'Why May?\n\nIt moves to June.',
            true,
          ));
        },
      );
    },
  );
}

/// What the issue's box holds, in its sheet on the phone.
String wordsOnPhone(WidgetTester tester) => tester
    .widget<EditableText>(
      find.descendant(of: boxSheet, matching: find.byType(EditableText)),
    )
    .controller
    .text;
