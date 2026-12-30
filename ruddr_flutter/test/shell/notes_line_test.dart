import 'dart:async';

import 'package:flutter/services.dart' show LogicalKeyboardKey;
import 'package:flutter/widgets.dart' show EditableText;
import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_flutter/src/backend/backend.dart' show Refused;
import 'package:ruddr_flutter/src/backend/fake_backend.dart';
import 'package:ruddr_flutter/src/model/page.dart';
import 'package:ruddr_flutter/src/model/pull_request.dart' show issueNotePath;
import 'package:ruddr_flutter/src/model/review.dart' show notesGoLine;
import 'package:ruddr_flutter/src/shell/agent_card.dart' show NewChatCard;
import 'package:ruddr_flutter/src/shell/ask_agent.dart' show notesLineHint;
import 'package:ruddr_flutter/src/shell/composer.dart' show neverReached;
import 'package:ruddr_flutter/src/shell/draft_sync.dart' show draftPause;

import '../support/ask_fields.dart';
import '../support/begun.dart' show heldIn;
import '../support/fixtures.dart';
import '../support/issue_threads.dart';
import '../support/issues.dart';
import '../support/keys.dart' show pressKey;
import '../support/motion.dart';
import '../support/pull_asks.dart';
import '../support/pull_requests.dart'
    show buttonIn, issueGlance, startOnHarbor;
import '../support/review_fixtures.dart' show ReviewPage;

// The line that goes after your notes as they go with an ask is yours to
// change, or to take away (A675; github.md, *The box holds the ask*): a second
// field in the ask's box, kept with the review, or with the issue.

/// PR #5602's address, which the message names after the ask.
const _url = 'https://github.com/harbor-dev/harbor/pull/5602';

/// What Ask an agent's box starts from for PR #5602.
const _ask =
    'Review #5602: read its change, then leave your notes on its lines.';

/// The line's field in Ask an agent's sheet.
Finder get _line => lineFieldIn(askSheet);

/// The line's field in Start's sheet.
Finder get _startLine => lineFieldIn(startSheet);

/// PR #5602's review with [thread] on it, as its page has it.
AgentPageView _with(List<PageEntry> thread) =>
    AgentPageView(page: HarborAsk.page, version: 0, file: '', thread: thread);

/// Another note of yours on the picker, [words].
PageEntry _noteSaying(String words) => PageEntry(
  kind: PageEntryKind.note,
  at: ReviewPage.note.at,
  id: 'n9',
  note: 'n9',
  words: words,
  version: 0,
  path: ReviewPage.note.path,
  text: ReviewPage.note.text,
  address: ReviewPage.note.address,
);

/// harbor's issues on a server that has your note "Which berth hits it?" on
/// #6150, no chat on the issue, as an Undo of its Start leaves them.
Future<FakeBackend> _noted() async {
  final backend = HarborIssues.backend();
  final page = await backend.openIssue(MadeUp.harbor.id, number);
  return backend..tellPage(
    page.id,
    AgentPageView(
      page: page.id,
      version: 1,
      file: '',
      thread: [
        PageEntry(
          kind: PageEntryKind.note,
          at: HarborIssues.drawnAt,
          id: 'n1',
          note: 'n1',
          words: 'Which berth hits it?',
          version: 1,
          path: issueNotePath,
          text: issueNotePath,
          address: '',
        ),
      ],
    ),
  );
}

void main() {
  group(
    "Given PR #5602's review no chat holds, your note on its picker waiting, on the desktop,",
    () {
      late FakeBackend backend;

      setUp(() => backend = HarborAsk.backend(thread: [HarborAsk.note]));

      testWidgets(
        'when Ask an agent on its row is clicked, Fix what each note says. is written over its line and Docs pass clicked, '
        'then Docs pass is sent your line after your note.',
        (tester) async {
          await startOnHarbor(tester, backend);
          await askFromRow(tester, 5602);
          await writeIn(tester, _line, 'Fix what each note says.');

          await clickInSheet(tester, 'Docs pass');

          expect(backend.sent.last, (
            MadeUp.docsPass.id,
            '$_ask\n\n$_url\n\n${HarborAsk.note.words}\n\n'
                'Fix what each note says.',
          ));
        },
      );

      testWidgets(
        'when Ask an agent on its row is clicked, Fix what each note says. is written over its line, New reviewer clicked and Start reviewer clicked, '
        'then the reviewer starts with your line after your note.',
        (tester) async {
          await startOnHarbor(tester, backend);
          await askFromRow(tester, 5602);
          await writeIn(tester, _line, 'Fix what each note says.');
          await clickInSheet(tester, 'New reviewer');

          await clickInSheet(tester, 'Start reviewer');

          expect(
            backend.launched.single.$3,
            '$_ask\n\n$_url\n\n${HarborAsk.note.words}\n\n'
            'Fix what each note says.',
          );
        },
      );

      testWidgets(
        'when Ask an agent on its row is clicked, its line is emptied, '
        'then its place says What to do with your notes.',
        (tester) async {
          await startOnHarbor(tester, backend);
          await askFromRow(tester, 5602);

          await writeIn(tester, _line, '');

          expect(
            (
              line: heldIn(tester, _line),
              says: inAskSheet(find.text(notesLineHint)).evaluate().length,
            ),
            (line: '', says: 1),
          );
        },
      );

      testWidgets(
        'when Ask an agent on its row is clicked, its line is emptied and Docs pass clicked, '
        'then nothing goes after your note.',
        (tester) async {
          await startOnHarbor(tester, backend);
          await askFromRow(tester, 5602);
          await writeIn(tester, _line, '');

          await clickInSheet(tester, 'Docs pass');

          expect(backend.sent.last, (
            MadeUp.docsPass.id,
            '$_ask\n\n$_url\n\n${HarborAsk.note.words}',
          ));
        },
      );

      testWidgets(
        'when Ask an agent on its row is clicked, its line is emptied, the sheet closed and opened again, '
        'then its line is still empty.',
        (tester) async {
          await startOnHarbor(tester, backend);
          await askFromRow(tester, 5602);
          await writeIn(tester, _line, '');
          await pressKey(tester, LogicalKeyboardKey.escape);
          await settle(tester);

          await askFromRow(tester, 5602);

          expect(heldIn(tester, _line), '');
        },
      );

      testWidgets(
        'when Ask an agent on its row is clicked, Fix what each note says. is written over its line and the sheet closed, '
        'then the review keeps it on the server.',
        (tester) async {
          await startOnHarbor(tester, backend);
          await askFromRow(tester, 5602);
          await writeIn(tester, _line, 'Fix what each note says.');

          await pressKey(tester, LogicalKeyboardKey.escape);
          await settle(tester);
          await tester.pump(draftPause);

          expect(backend.notesLinesSet, [
            (HarborAsk.page, 'Fix what each note says.'),
          ]);
        },
      );

      testWidgets(
        'when Ask an agent on its row is clicked, your phone changes its line to Fix what each note says., '
        'then the sheet shows it.',
        (tester) async {
          await startOnHarbor(tester, backend);
          await askFromRow(tester, 5602);

          await backend.setNotesLine(
            HarborAsk.page,
            'Fix what each note says.',
          );
          await settle(tester);

          expect(heldIn(tester, _line), 'Fix what each note says.');
        },
      );

      testWidgets(
        'when Ask an agent on its row is clicked, Fix what each note says. is written over its line, your note deleted and another written, '
        'then its line is back as you left it.',
        (tester) async {
          await startOnHarbor(tester, backend);
          await askFromRow(tester, 5602);
          await writeIn(tester, _line, 'Fix what each note says.');
          backend.tellPage(HarborAsk.page, _with(const []));
          await settle(tester);
          final without = _line.evaluate().length;

          backend.tellPage(
            HarborAsk.page,
            _with([_noteSaying('Name the port.')]),
          );
          await settle(tester);

          expect(
            (without: without, line: heldIn(tester, _line)),
            (without: 0, line: 'Fix what each note says.'),
          );
        },
      );

      testWidgets(
        'when Ask an agent on its row is clicked, an ask of four lines is written, taller than its box at the least, and your last note deleted, '
        'then its line folds away, the box closing up with it.',
        (tester) async {
          double boxTall() =>
              tester.getTopLeft(inAskSheet(find.text('New reviewer'))).dy -
              tester.getTopLeft(askFieldIn(askSheet)).dy;
          await startOnHarbor(tester, backend);
          await askFromRow(tester, 5602);
          await writeIn(
            tester,
            askFieldIn(askSheet),
            'Read its change.\nLeave your notes.\nName each port.\nSay what fits.',
          );
          final before = boxTall();

          backend.tellPage(HarborAsk.page, _with(const []));
          await tester.pump();
          await tester.pump();
          await tester.pump(midMotion);
          final halfway = boxTall();
          await tester.pump(motionLimit);
          final after = boxTall();

          expect(before, greaterThan(halfway));
          expect(halfway, greaterThan(after));
        },
      );

      testWidgets('when Ask an agent on its row is clicked, '
          "then its line is dimmer than the ask, as it's the app's.", (
        tester,
      ) async {
        await startOnHarbor(tester, backend);

        await askFromRow(tester, 5602);

        expect(
          (line: heldIn(tester, _line), inInk: _inkOf(tester, _line)),
          (line: notesGoLine, inInk: false),
        );
      });

      testWidgets(
        'when Ask an agent on its row is clicked, Fix what each note says. is written over its line, '
        "then it stands in the ask's ink.",
        (tester) async {
          await startOnHarbor(tester, backend);
          await askFromRow(tester, 5602);

          await writeIn(tester, _line, 'Fix what each note says.');

          expect(_inkOf(tester, _line), isTrue);
        },
      );

      testWidgets(
        'when Ask an agent on its row is clicked, Down is pressed on the last of two lines of the ask, '
        'then the caret goes on to the line.',
        (tester) async {
          await startOnHarbor(tester, backend);
          await askFromRow(tester, 5602);
          await writeIn(
            tester,
            askFieldIn(askSheet),
            'Read its change.\nLeave your notes.',
          );

          await pressKey(tester, LogicalKeyboardKey.arrowDown);
          await settle(tester);

          expect(caretIn(tester, _line), isTrue);
        },
      );

      testWidgets(
        'when Ask an agent on its row is clicked, Up and then Down are pressed on the last of two lines of the ask, '
        'then the caret is still in the ask.',
        (tester) async {
          await startOnHarbor(tester, backend);
          await askFromRow(tester, 5602);
          await writeIn(
            tester,
            askFieldIn(askSheet),
            'Read its change.\nLeave your notes.',
          );

          await pressKey(tester, LogicalKeyboardKey.arrowUp);
          await pressKey(tester, LogicalKeyboardKey.arrowDown);
          await settle(tester);

          expect(caretIn(tester, askFieldIn(askSheet)), isTrue);
        },
      );

      testWidgets(
        "when Ask an agent on its row is clicked, Down is pressed on the ask's last line and then Up, "
        'then the caret is back on it.',
        (tester) async {
          await startOnHarbor(tester, backend);
          await askFromRow(tester, 5602);
          await writeIn(tester, askFieldIn(askSheet), 'Read its change.');

          await pressKey(tester, LogicalKeyboardKey.arrowDown);
          await settle(tester);
          final below = caretIn(tester, _line);
          await pressKey(tester, LogicalKeyboardKey.arrowUp);
          await settle(tester);

          expect(
            (below: below, back: caretIn(tester, askFieldIn(askSheet))),
            (below: true, back: true),
          );
        },
      );

      testWidgets(
        'when Ask an agent on its row is clicked, Escape is pressed in its line, '
        'then the sheet closes.',
        (tester) async {
          await startOnHarbor(tester, backend);
          await askFromRow(tester, 5602);
          await tester.tap(_line);
          await settle(tester);

          await pressKey(tester, LogicalKeyboardKey.escape);
          await settle(tester);

          expect(askSheet, findsNothing);
        },
      );

      testWidgets(
        'when Ask an agent on its row is clicked and Tab pressed in the ask, '
        'then the caret goes on to its line.',
        (tester) async {
          await startOnHarbor(tester, backend);
          await askFromRow(tester, 5602);
          await tester.tap(askFieldIn(askSheet));
          await settle(tester);

          await pressKey(tester, LogicalKeyboardKey.tab);
          await settle(tester);

          expect(caretIn(tester, _line), isTrue);
        },
      );

      testWidgets(
        'when Ask an agent on its row is clicked, and Tab and then Enter pressed in its line, '
        "then New reviewer's card opens, the next that Tab comes on (A675).",
        (tester) async {
          await startOnHarbor(tester, backend);
          await askFromRow(tester, 5602);
          await tester.tap(_line);
          await settle(tester);

          await pressKey(tester, LogicalKeyboardKey.tab);
          await settle(tester);
          await pressKey(tester, LogicalKeyboardKey.enter);
          await settle(tester);

          expect(inAskSheet(find.byType(NewChatCard)), findsOneWidget);
        },
      );

      testWidgets(
        'when Ask an agent on its row is clicked, New reviewer is clicked and Enter pressed in its line, '
        'then the reviewer starts, as from the ask.',
        (tester) async {
          await startOnHarbor(tester, backend);
          await askFromRow(tester, 5602);
          await clickInSheet(tester, 'New reviewer');
          await tester.tap(_line);
          await settle(tester);

          await pressKey(tester, LogicalKeyboardKey.enter);
          await settle(tester);

          expect(backend.reviewersStarted, hasLength(1));
        },
      );

      testWidgets(
        'when Ask an agent on its row is clicked, Fix what each note says. is written over its line, the server refuses to keep it and Docs pass is clicked, '
        'then nothing goes, the box saying why, your line still there.',
        (tester) async {
          await startOnHarbor(tester, backend);
          await askFromRow(tester, 5602);
          backend.pageActFailure = const Refused('The disk is full.');
          await tester.enterText(_line, 'Fix what each note says.');
          await tester.pump();

          await tester.tap(inAskSheet(find.text('Docs pass')));
          await tester.pump();
          await tester.pump();

          expect(
            (
              given: backend.reviewsGiven.length,
              says: inAskSheet(
                find.text('Not sent · The disk is full.'),
              ).evaluate().length,
              line: heldIn(tester, _line),
            ),
            (given: 0, says: 1, line: 'Fix what each note says.'),
          );
        },
      );

      testWidgets(
        "when Ask an agent on its row is clicked, its line is emptied, the server's answer still to come past the pause, and Docs pass clicked, "
        'then Docs pass is sent nothing till the server has it, then your note with nothing after it.',
        (tester) async {
          final answers = Completer<void>();
          backend.pageActsAfter = answers.future;
          await startOnHarbor(tester, backend);
          await askFromRow(tester, 5602);
          await writeIn(tester, _line, '');
          await tester.pump(draftPause);

          await clickInSheet(tester, 'Docs pass');
          final before = backend.reviewsGiven.length;
          answers.complete();
          await settle(tester);

          expect(
            (before: before, sent: backend.sent.last.$2),
            (before: 0, sent: '$_ask\n\n$_url\n\n${HarborAsk.note.words}'),
          );
        },
      );

      testWidgets(
        "when Ask an agent on its row is clicked, its line is emptied, the server's answers lost past the pause, and Docs pass clicked as they still are, "
        'then nothing goes, the box saying it never reached your PC.',
        (tester) async {
          await startOnHarbor(tester, backend);
          await askFromRow(tester, 5602);
          backend.pageActFailure = TimeoutException('lost');
          await writeIn(tester, _line, '');
          await tester.pump(draftPause);

          await clickInSheet(tester, 'Docs pass');
          tester.takeException();
          final said = (
            given: backend.reviewsGiven.length,
            says: inAskSheet(
              find.text('Not sent · $neverReached'),
            ).evaluate().length,
          );
          await _reached(tester, backend);

          expect(said, (given: 0, says: 1));
        },
      );

      testWidgets(
        "when Ask an agent on its row is clicked, its line is emptied, the server's answers lost past the pause, and Docs pass clicked once it answers again, "
        'then your note goes with nothing after it.',
        (tester) async {
          await startOnHarbor(tester, backend);
          await askFromRow(tester, 5602);
          backend.pageActFailure = TimeoutException('lost');
          await writeIn(tester, _line, '');
          await tester.pump(draftPause);
          backend.pageActFailure = null;

          await clickInSheet(tester, 'Docs pass');
          final sent = backend.sent.last.$2;
          await _reached(tester, backend);

          expect(sent, '$_ask\n\n$_url\n\n${HarborAsk.note.words}');
        },
      );

      testWidgets(
        "when Ask an agent on its row is clicked, Fix one. is written over its line, the server's answers lost, and Fix two. written over it once it answers again, "
        'then the review keeps Fix two., whatever goes again.',
        (tester) async {
          await startOnHarbor(tester, backend);
          await askFromRow(tester, 5602);
          backend.pageActFailure = TimeoutException('lost');
          await writeIn(tester, _line, 'Fix one.');
          await tester.pump(draftPause);
          backend.pageActFailure = null;

          await writeIn(tester, _line, 'Fix two.');
          await tester.pump(draftPause);
          await _reached(tester, backend);

          expect(
            {for (final (_, line) in backend.notesLinesSet) line},
            {'Fix two.'},
          );
        },
      );

      testWidgets(
        'when Ask an agent on its row is clicked, Fix what each note says. is written over its line and the server refuses it past the pause, '
        'then your words stay, the toast saying why.',
        (tester) async {
          await startOnHarbor(tester, backend);
          await askFromRow(tester, 5602);
          backend.pageActFailure = const Refused('The disk is full.');

          await writeIn(tester, _line, 'Fix what each note says.');
          await tester.pump(draftPause);
          await settle(tester);

          expect(
            (
              line: heldIn(tester, _line),
              says: find.text('The disk is full.').evaluate().length,
            ),
            (line: 'Fix what each note says.', says: 1),
          );
        },
      );

      testWidgets(
        'when Ask an agent on its row is clicked, Fix what each note says. is written over its line, the server refuses it past the pause and Docs pass is clicked, '
        'then nothing goes, the box saying why.',
        (tester) async {
          await startOnHarbor(tester, backend);
          await askFromRow(tester, 5602);
          backend.pageActFailure = const Refused('The disk is full.');
          await writeIn(tester, _line, 'Fix what each note says.');
          await tester.pump(draftPause);

          await clickInSheet(tester, 'Docs pass');

          expect(
            (
              given: backend.reviewsGiven.length,
              says: inAskSheet(
                find.text('Not sent · The disk is full.'),
              ).evaluate().length,
            ),
            (given: 0, says: 1),
          );
        },
      );

      testWidgets(
        'when Ask an agent on its row is clicked, its line is changed and put back, and your phone then changes it to Fix what each note says., '
        'then the sheet shows it.',
        (tester) async {
          await startOnHarbor(tester, backend);
          await askFromRow(tester, 5602);
          await tester.enterText(_line, 'Fix one.');
          await tester.enterText(_line, notesGoLine);
          await tester.pump(draftPause);
          await settle(tester);

          await backend.setNotesLine(
            HarborAsk.page,
            'Fix what each note says.',
          );
          await settle(tester);

          expect(heldIn(tester, _line), 'Fix what each note says.');
        },
      );
    },
  );

  testWidgets(
    "Given PR #5602's review held by Docs pass, your note on its picker waiting, "
    "when Fix what each note says. is written over the line in Ask an agent's sheet and Docs pass clicked, "
    'then Docs pass is sent your line after your note.',
    (tester) async {
      final backend = HarborAsk.backend(
        thread: [HarborAsk.note],
        heldBy: MadeUp.docsPass.id,
      );
      await startOnHarbor(tester, backend);
      await askFromRow(tester, 5602);
      await writeIn(tester, _line, 'Fix what each note says.');

      await clickInSheet(tester, 'Docs pass');

      expect(backend.sent.last, (
        MadeUp.docsPass.id,
        '$_ask\n\n$_url\n\n${HarborAsk.note.words}\n\n'
            'Fix what each note says.',
      ));
    },
  );

  group(
    "Given PR #5602's review no chat holds, your note on its picker waiting, on a server that takes no line of yours,",
    () {
      late FakeBackend backend;

      setUp(
        () =>
            backend = HarborAsk.backend(thread: [HarborAsk.note])
              ..takesNotesLine = false,
      );

      testWidgets("when Ask an agent's sheet opens, "
          "then the app's line stands under the ask, the ask its one field.", (
        tester,
      ) async {
        await startOnHarbor(tester, backend);

        await askFromRow(tester, 5602);

        expect(
          (
            line: inAskSheet(find.text(notesGoLine)).evaluate().length,
            fields: inAskSheet(find.byType(EditableText)).evaluate().length,
          ),
          (line: 1, fields: 1),
        );
      });

      testWidgets("when Ask an agent's sheet opens and Docs pass is clicked, "
          'then Docs pass is given the review, the server asked for no line.', (
        tester,
      ) async {
        await startOnHarbor(tester, backend);
        await askFromRow(tester, 5602);

        await clickInSheet(tester, 'Docs pass');

        expect(
          (
            given: backend.reviewsGiven.length,
            lines: backend.notesLinesSet.length,
          ),
          (given: 1, lines: 0),
        );
      });
    },
  );

  group(
    "Given harbor's #6150 with your note Which berth hits it? on it, no chat on the issue, opened in the Issues' place,",
    () {
      testWidgets(
        'when Fix what each note says. is written over the line in its Start and Release notes clicked, '
        'then Release notes is sent your line after your note.',
        (tester) async {
          final backend = await _noted();
          await openLocalDatabase(tester, backend);
          await clickStartInHead(tester);
          await writeIn(tester, _startLine, 'Fix what each note says.');

          await clickInStart(tester, HarborAsk.releaseNotes.name);

          expect(
            backend.sent.last.$2,
            endsWith('\n\nWhich berth hits it?\n\nFix what each note says.'),
          );
        },
      );

      testWidgets(
        'when the line in its Start is emptied, New coordinator clicked and Start coordinator clicked, '
        'then the coordinator starts with nothing after your note.',
        (tester) async {
          final backend = await _noted();
          await openLocalDatabase(tester, backend);
          await clickStartInHead(tester);
          await writeIn(tester, _startLine, '');
          await clickInStart(tester, 'New coordinator');

          await clickInStart(tester, 'Start coordinator');

          expect(
            backend.launched.single.$3,
            endsWith('\n\nWhich berth hits it?'),
          );
        },
      );
    },
  );

  group("Given harbor's #6150 with no note of yours and no chat on it,", () {
    late FakeBackend backend;

    setUp(() => backend = HarborIssues.backend());

    testWidgets('when its Start is clicked, '
        'then its sheet has no line on your notes.', (tester) async {
      await openLocalDatabase(tester, backend);

      await clickStartInHead(tester);

      expect(_startLine, findsNothing);
    });

    testWidgets(
      'when your first note is sent from its box and Fix what each note says. written over the line in the Start that asks who answers, '
      'then the issue keeps your line.',
      (tester) async {
        await openLocalDatabase(tester, backend);
        await sendNoteInBox(tester, 'Which berth hits it?');

        await writeIn(tester, _startLine, 'Fix what each note says.');
        await tester.pump(draftPause);

        expect(backend.notesLinesSet, [
          (FakeBackend.issuePageOf(number), 'Fix what each note says.'),
        ]);
      },
    );

    testWidgets(
      'when your first note is sent from its box at a glance, never opened before, '
      'then the Start that asks who answers has the line after it.',
      (tester) async {
        await glanceLocalDatabase(tester, backend);

        await sendNoteInGlance(tester, 'Which berth hits it?');

        expect(heldIn(tester, _startLine), notesGoLine);
      },
    );

    testWidgets(
      'when Fix what each note says. is written over the line after your first note, the Start closed and opened anew from its box, '
      'then its line is as you left it.',
      (tester) async {
        await openLocalDatabase(tester, backend);
        await sendNoteInBox(tester, 'Which berth hits it?');
        await writeIn(tester, _startLine, 'Fix what each note says.');
        await pressKey(tester, LogicalKeyboardKey.escape);
        await settle(tester);

        await sendNoteInBox(tester, 'Which berth hits it?');

        expect(heldIn(tester, _startLine), 'Fix what each note says.');
      },
    );
  });

  testWidgets(
    "Given harbor's #6150 at a glance, your note Which berth hits it? waiting on it and your line Fix what each note says. kept with it, "
    'when its Start is clicked, '
    'then the sheet holds your line.',
    (tester) async {
      final backend = await _noted();
      await backend.setNotesLine(
        FakeBackend.issuePageOf(number),
        'Fix what each note says.',
      );
      await glanceLocalDatabase(tester, backend);

      await tester.tap(buttonIn(issueGlance, 'Start'));
      await settle(tester);

      expect(heldIn(tester, _startLine), 'Fix what each note says.');
    },
  );
}

/// The server answers again, and what waited to go again has gone.
Future<void> _reached(WidgetTester tester, FakeBackend backend) async {
  backend.pageActFailure = null;
  await tester.pump(const Duration(minutes: 1));
  await settle(tester);
}

/// Whether [field]'s words stand in the ask's own ink.
bool _inkOf(WidgetTester tester, Finder field) =>
    tester.widget<EditableText>(field).style.color ==
    tester.widget<EditableText>(askFieldIn(askSheet)).style.color;
