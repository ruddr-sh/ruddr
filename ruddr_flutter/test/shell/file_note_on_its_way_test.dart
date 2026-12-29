import 'dart:async';

import 'package:flutter/services.dart' show LogicalKeyboardKey;
import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/misc.dart' show Override;
import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_flutter/src/backend/fake_backend.dart';
import 'package:ruddr_flutter/src/shell/chat_threads.dart' show NewThreadTitle;
import 'package:ruddr_flutter/src/shell/composer.dart' show MessageBox;
import 'package:ruddr_flutter/src/shell/file_threads.dart' show AnswersLine;
import 'package:ruddr_flutter/src/widgets/pending_dim.dart';
import 'package:ruddr_flutter/src/widgets/popover.dart' show MenuItem;

import '../support/app.dart' show ctrlEnter, deliver;
import '../support/files_fixtures.dart';
import '../support/pages.dart' show letPageSettle;
import '../support/semantics.dart';
import '../support/work_fixtures.dart';
import 'answer_lost_test.dart' show builds, loseNextAnswer;
import 'files_test.dart' show ctrlClickLine, socketPathRows;
import 'page_notes_test.dart' show drawnAt;
import 'project_code_test.dart' show openCode;

// A note on a file goes as a page's note does (A499; A338): drawn on its
// way in its box's place, dimmed, until the server takes it; an answer
// lost on the way goes again under its id, which the server takes once, so
// that it's never written twice.

/// Lines 4 and 9 of kestrel's socket_path.dart.
const line4 = 'String hcSocketPath(Map<String, String> environment) {';
const line9 = '    throw StateError(';

const words = 'Name the session here too.';

/// Opens kestrel's socket_path.dart in Files on [backend], with
/// [overrides], and a new note on its line 4.
Future<void> openNoteOnLine4(
  WidgetTester tester,
  FakeBackend backend, {
  List<Override> overrides = const [],
}) async {
  await startOnKestrel(tester, backend, overrides: overrides);
  await openCode(tester);
  await showFiles(tester);
  await openInTree(tester, socketPathRows);
  await ctrlClickLine(tester, line4);
}

/// Writes [words] in the new note's box and presses Ctrl+Enter, and waits
/// out what that moves.
Future<void> send(WidgetTester tester, String words) async {
  await tester.enterText(newNoteBox, words);
  await tester.pump();
  await ctrlEnter(tester);
  await deliver(tester);
  await letPageSettle(tester);
}

/// Picks [name] to answer the new note, from who answers it at its foot.
Future<void> pickToAnswer(WidgetTester tester, String name) async {
  await tester.tap(
    find.descendant(of: newNoteCard, matching: find.byType(AnswersLine)),
  );
  await letPageSettle(tester);
  await tester.tap(find.widgetWithText(MenuItem, name));
  await letPageSettle(tester);
}

/// The new note's title's field.
Finder get titleOfNote => find.descendant(
  of: find.descendant(of: newNoteCard, matching: find.byType(NewThreadTitle)),
  matching: find.byType(EditableText),
);

/// The new note's title, and who answers it, as its card reads.
({String title, String answers}) cardReads(WidgetTester tester) => (
  title: tester.widget<EditableText>(titleOfNote).controller.text,
  answers: [
    for (final text in tester.widgetList<Text>(
      find.descendant(
        of: find.descendant(
          of: newNoteCard,
          matching: find.byType(AnswersLine),
        ),
        matching: find.byType(Text),
      ),
    ))
      text.data ?? '',
  ].join(' '),
);

/// The new note's card's own [words], once they left its box.
Finder inCard(String words) => find.descendant(
  of: newNoteCard,
  matching: find.textContaining(words, findRichText: true),
);

/// The topics of the threads on files' lines the server holds.
List<String> fileThreads(FakeBackend backend) => [
  for (final thread in backend.threadsOf(CodeWork.designPages.id))
    if (thread.lines != null) thread.topic,
];

void main() {
  readsSemantics();

  testWidgets(
    "Given a note on line 4 of kestrel's socket_path.dart sent for Optimizer to answer, "
    'when another is sent on line 9, '
    'then it goes to Design pages, which works there.',
    (tester) async {
      final backend = CodeFiles.backend(
        chats: CodeWork.chats,
        worktrees: CodeFiles.worktrees,
        files: CodeFiles.files,
      );
      await openNoteOnLine4(tester, backend);
      await pickToAnswer(tester, 'Optimizer');
      await send(tester, words);

      await ctrlClickLine(tester, line9);
      await letPageSettle(tester);
      await send(tester, 'And here.');

      expect(
        [for (final note in backend.filesNotes) note.chat],
        [CodeWork.optimizer.id, CodeWork.designPages.id],
      );
    },
  );

  testWidgets(
    "Given a new note on line 4 of kestrel's socket_path.dart titled Sessions, Optimizer picked to answer it, and its server refusing it, "
    'when it is sent, '
    'then its card reads Sessions, and that Optimizer answers.',
    (tester) async {
      final backend = CodeFiles.backend(
        chats: CodeWork.chats,
        worktrees: CodeFiles.worktrees,
        files: CodeFiles.files,
      )..threadRefusal = 'the chat is archived';
      await openNoteOnLine4(tester, backend);
      await pickToAnswer(tester, 'Optimizer');
      await tester.enterText(titleOfNote, 'Sessions');
      await tester.pump();

      await send(tester, words);

      expect(cardReads(tester), (
        title: 'Sessions',
        answers: 'Optimizer answers',
      ));
    },
  );

  group(
    "Given a new note open on line 4 of kestrel's socket_path.dart, and its server slow to take it,",
    () {
      late FakeBackend backend;
      late Completer<void> takes;

      setUp(() {
        // Synced, as it's made outside the test's clock.
        takes = Completer<void>.sync();
        backend = CodeFiles.backend(
          chats: CodeWork.chats,
          worktrees: CodeFiles.worktrees,
          files: CodeFiles.files,
        )..filesNotedAfter = takes.future;
      });

      testWidgets(
        'when it is written and sent, '
        "then its words stand in its card in its box's place, dimmed as on their way.",
        (tester) async {
          await openNoteOnLine4(tester, backend);

          await send(tester, words);

          expect(
            [
              drawnAt(tester, inCard(words)),
              find
                  .descendant(
                    of: newNoteCard,
                    matching: find.byType(MessageBox),
                  )
                  .evaluate()
                  .length,
            ],
            [PendingDim.dim, 0],
          );
        },
      );

      testWidgets(
        'when it is titled Sessions, Optimizer picked to answer it, and it is sent, '
        'then its card still reads Sessions, and that Optimizer answers.',
        (tester) async {
          await openNoteOnLine4(tester, backend);
          await pickToAnswer(tester, 'Optimizer');
          await tester.enterText(titleOfNote, 'Sessions');
          await tester.pump();

          await send(tester, words);

          expect(cardReads(tester), (
            title: 'Sessions',
            answers: 'Optimizer answers',
          ));
        },
      );

      testWidgets(
        'when it is titled Sessions, Optimizer picked to answer it, it is sent, and another opened on line 9, '
        "then line 9's has no title, and that Design pages answers.",
        (tester) async {
          await openNoteOnLine4(tester, backend);
          await pickToAnswer(tester, 'Optimizer');
          await tester.enterText(titleOfNote, 'Sessions');
          await tester.pump();
          await send(tester, words);

          await ctrlClickLine(tester, line9);
          await letPageSettle(tester);

          expect(cardReads(tester), (
            title: '',
            answers: 'Design pages answers: it works in this folder',
          ));
        },
      );

      testWidgets('when it is written and sent, and Escape pressed, '
          'then its card is gone.', (tester) async {
        await openNoteOnLine4(tester, backend);
        await send(tester, words);

        await tester.sendKeyEvent(LogicalKeyboardKey.escape);
        await letPageSettle(tester);

        expect(newNoteCard, findsNothing);
      });

      testWidgets(
        'when it is written and sent, another opened on line 9 and written, and the server then takes the first, '
        "then line 9's stays open, its box holding its words.",
        (tester) async {
          await openNoteOnLine4(tester, backend);
          await send(tester, words);
          await ctrlClickLine(tester, line9);
          await tester.enterText(newNoteBox, 'And here.');
          await tester.pump();

          takes.complete();
          await deliver(tester);
          await letPageSettle(tester);

          expect(
            [
              fileThreads(backend),
              tester.widget<EditableText>(newNoteBox).controller.text,
            ],
            [
              [words],
              'And here.',
            ],
          );
        },
      );
    },
  );

  testWidgets(
    "Given a new note open on line 4 of kestrel's socket_path.dart, the server at the app's build, and its answer to the next note lost past the app's wait, "
    'when it is written and sent, and the server then takes it, '
    'then it went again under its id, and the server holds the one note, its card closed.',
    (tester) async {
      final backend = CodeFiles.backend(
        chats: CodeWork.chats,
        worktrees: CodeFiles.worktrees,
        files: CodeFiles.files,
      );
      final takes = loseNextAnswer(backend);
      await openNoteOnLine4(
        tester,
        backend,
        overrides: builds(backend, app: 1300, server: 1300),
      );

      await send(tester, words);
      takes.complete();
      await deliver(tester);
      await letPageSettle(tester);

      expect(
        [
          backend.noteSendIds.length,
          backend.noteSendIds.toSet().length,
          fileThreads(backend),
          newNoteCard.evaluate().length,
        ],
        [
          2,
          1,
          [words],
          0,
        ],
      );
    },
  );
}
