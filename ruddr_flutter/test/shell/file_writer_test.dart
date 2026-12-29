import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_flutter/src/backend/fake_backend.dart';
import 'package:ruddr_flutter/src/model/chat_thread.dart';

import '../support/files_fixtures.dart';
import '../support/pages.dart' show letPageSettle;
import '../support/semantics.dart';
import '../support/work_fixtures.dart';
import 'file_note_on_its_way_test.dart'
    show cardReads, line4, openNoteOnLine4, pickToAnswer, send;
import 'files_test.dart' show ctrlClickLine, socketPathRows;
import 'project_code_test.dart' show openCode;

// Whose a new note on a file is (S792; review.md, *Files reads the
// repository*): the chat that last wrote that file, whoever wrote last in
// its folder, named in the box before you send.

/// kestrel's socket_path.dart, as the server names it.
const socketPath = (CodeFiles.kestrel, CodeFiles.socketPath);

/// Opens a new note on line 4 of kestrel's socket_path.dart on [backend],
/// whose connection drops as Files asks who last wrote the file.
Future<void> openNoteAsConnectionDrops(
  WidgetTester tester,
  FakeBackend backend,
) async {
  final answer = Completer<void>();
  backend.filesWriterAfter = answer.future;
  await openNoteOnLine4(tester, backend);
  backend.loseServer(after: const Duration(seconds: 4));
  answer.completeError(TimeoutException('The connection dropped.'));
  await letPageSettle(tester);
}

/// The connection of [backend] is back, its server answering again.
Future<void> connectionIsBack(WidgetTester tester, FakeBackend backend) async {
  backend
    ..filesWriterAfter = null
    ..reachServer();
  await letPageSettle(tester);
}

/// kestrel's Files, where Design pages wrote last, with [notes] on them.
FakeBackend kestrelFiles({List<ChatThread> notes = const []}) =>
    CodeFiles.backend(
      chats: CodeWork.chats,
      worktrees: CodeFiles.worktrees,
      files: CodeFiles.files,
      notes: notes,
    );

void main() {
  readsSemantics();

  group(
    "Given kestrel, where Design pages wrote last, and its socket_path.dart, which Optimizer last wrote,",
    () {
      late FakeBackend backend;

      setUp(
        () =>
            backend = kestrelFiles()
              ..filesWriters[socketPath] = CodeWork.optimizer.id,
      );

      testWidgets('when a new note opens on its line 4, '
          'then its card names Optimizer, before you send.', (tester) async {
        await openNoteOnLine4(tester, backend);

        expect(
          cardReads(tester).answers,
          'Optimizer answers: it works in this folder',
        );
      });

      testWidgets('when a note on its line 4 is written and sent, '
          'then it goes to Optimizer.', (tester) async {
        await openNoteOnLine4(tester, backend);

        await send(tester, 'Why here?');

        expect(
          [for (final note in backend.filesNotes) note.chat],
          [CodeWork.optimizer.id],
        );
      });

      testWidgets(
        'when Design pages is picked to answer a note on its line 4, and it is sent, '
        'then it goes to Design pages.',
        (tester) async {
          await openNoteOnLine4(tester, backend);
          await pickToAnswer(tester, 'Design pages');

          await send(tester, 'Why here?');

          expect(
            [for (final note in backend.filesNotes) note.chat],
            [CodeWork.designPages.id],
          );
        },
      );

      testWidgets(
        'when the connection drops as a new note on its line 4 asks who wrote it, '
        'then its card names nobody, and asks for no pick.',
        (tester) async {
          await openNoteAsConnectionDrops(tester, backend);

          expect(cardReads(tester).answers, '');
        },
      );

      testWidgets(
        'when the connection drops as a new note on its line 4 asks who wrote it, and is then back, '
        'then its card names Optimizer.',
        (tester) async {
          await openNoteAsConnectionDrops(tester, backend);
          await connectionIsBack(tester, backend);

          expect(
            cardReads(tester).answers,
            'Optimizer answers: it works in this folder',
          );
        },
      );
    },
  );

  testWidgets(
    "Given a new note open on kestrel's socket_path.dart, its card naming Optimizer, and Brief the last to write the file since, "
    'when the note is sent with nobody picked, '
    'then it goes to Brief.',
    (tester) async {
      final backend = kestrelFiles()
        ..filesWriters[socketPath] = CodeWork.optimizer.id;
      await openNoteOnLine4(tester, backend);
      backend.filesWriters[socketPath] = CodeWork.brief.id;

      await send(tester, 'Why here?');

      expect(
        [for (final note in backend.filesNotes) note.chat],
        [CodeWork.brief.id],
      );
    },
  );

  testWidgets(
    "Given a new note open on kestrel's socket_path.dart, its card naming Optimizer, which wrote the file after Brief, "
    'when Optimizer is archived, '
    'then its card names Brief.',
    (tester) async {
      final backend = kestrelFiles()
        ..filesWriters[socketPath] = CodeWork.optimizer.id;
      await openNoteOnLine4(tester, backend);

      backend.filesWriters[socketPath] = CodeWork.brief.id;
      await backend.archive(CodeWork.optimizer.id);
      await letPageSettle(tester);

      expect(
        cardReads(tester).answers,
        'Brief answers: it works in this folder',
      );
    },
  );

  testWidgets(
    "Given kestrel, where Design pages wrote last, and its socket_path.dart, which no chat wrote, "
    'when a note on its line 4 is written and sent, '
    'then nothing goes, its card asking you to pick the chat that answers.',
    (tester) async {
      final backend = kestrelFiles()..filesWriters[socketPath] = null;
      await openNoteOnLine4(tester, backend);

      await send(tester, 'Why here?');

      expect(
        [backend.filesNotes.length, cardReads(tester).answers],
        [0, 'Choose which chat answers'],
      );
    },
  );

  group(
    "Given kestrel, where Design pages wrote last, its socket_path.dart, which Optimizer last wrote, and a server slow to say so,",
    () {
      late FakeBackend backend;
      late Completer<void> says;

      setUp(() {
        // Synced, as it's made outside the test's clock.
        says = Completer<void>.sync();
        backend = kestrelFiles()
          ..filesWriters[socketPath] = CodeWork.optimizer.id
          ..filesWriterAfter = says.future;
      });

      testWidgets('when a new note opens on its line 4 before the server says, '
          'then its card names nobody yet, and asks for no pick.', (
        tester,
      ) async {
        await openNoteOnLine4(tester, backend);

        expect(cardReads(tester).answers, '');
      });

      testWidgets(
        'when a note on its line 4 is written and sent before the server says, '
        'then it goes to Optimizer.',
        (tester) async {
          await openNoteOnLine4(tester, backend);

          await send(tester, 'Why here?');

          expect(
            [for (final note in backend.filesNotes) note.chat],
            [CodeWork.optimizer.id],
          );
        },
      );

      testWidgets(
        'when a new note opens on its line 4, and the server then says, '
        'then its card names Optimizer where it stood, as tall as it was.',
        (tester) async {
          await openNoteOnLine4(tester, backend);
          final before = tester.getRect(newNoteCard);

          says.complete();
          await letPageSettle(tester);

          expect(
            [cardReads(tester).answers, tester.getRect(newNoteCard)],
            ['Optimizer answers: it works in this folder', before],
          );
        },
      );
    },
  );

  testWidgets(
    'Given a server from before it could say who last wrote a file, and kestrel, where Design pages wrote last, '
    "when a new note opens on its socket_path.dart's line 4, "
    'then its card names Design pages, as it did.',
    (tester) async {
      final backend = kestrelFiles()
        ..filesWriters[socketPath] = CodeWork.optimizer.id
        ..tellsFilesWriters = false;

      await openNoteOnLine4(tester, backend);

      expect(
        cardReads(tester).answers,
        'Design pages answers: it works in this folder',
      );
    },
  );

  testWidgets(
    "Given a note on kestrel's socket_path.dart that Design pages answers, as it wrote last in kestrel, and the file last written by Optimizer, "
    "when the file is opened and the note's card clicked, "
    'then the card says Design pages answers, as one you named.',
    (tester) async {
      final backend = kestrelFiles(notes: [CodeFiles.macNote])
        ..filesWriters[socketPath] = CodeWork.optimizer.id;
      await startOnKestrel(tester, backend);
      await openCode(tester);
      await showFiles(tester);
      await openInTree(tester, socketPathRows);

      await tester.tap(find.text('No XDG_RUNTIME_DIR on a Mac'));
      await letPageSettle(tester);

      expect(
        [
          for (final words in ['answers', 'answers: it works in this folder'])
            find
                .descendant(of: noteCard, matching: find.text(words))
                .evaluate()
                .length,
        ],
        [1, 0],
      );
    },
  );

  testWidgets(
    "Given a new note open on line 4 of kestrel's gateway.dart, which Design pages last wrote, "
    "when socket_path.dart, which Optimizer last wrote, is opened and its line 4 noted, "
    'then the new card names Optimizer.',
    (tester) async {
      final backend = kestrelFiles()
        ..filesWriters[(CodeFiles.kestrel, CodeFiles.gateway)] =
            CodeWork.designPages.id
        ..filesWriters[socketPath] = CodeWork.optimizer.id;
      await startOnKestrel(tester, backend);
      await openCode(tester);
      await showFiles(tester);
      await openInTree(tester, [
        ...socketPathRows.take(socketPathRows.length - 1),
        'gateway.dart',
      ]);
      await ctrlClickLine(tester, 'final socket = hcSocketPath(environment);');

      await openInTree(tester, ['socket_path.dart']);
      await ctrlClickLine(tester, line4);

      expect(
        cardReads(tester).answers,
        'Optimizer answers: it works in this folder',
      );
    },
  );
}
