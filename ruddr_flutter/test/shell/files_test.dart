import 'dart:async';

import 'package:flutter/gestures.dart';
import 'package:flutter/widgets.dart' show EditableText;
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_flutter/src/backend/fake_backend.dart';
import 'package:ruddr_flutter/src/model/chat.dart';
import 'package:ruddr_flutter/src/model/files.dart';
import 'package:ruddr_flutter/src/model/review.dart';
import 'package:ruddr_flutter/src/model/thread.dart';
import 'package:ruddr_flutter/src/shell/file_threads.dart';
import 'package:ruddr_flutter/src/shell/files_state.dart';
import 'package:ruddr_flutter/src/shell/files_view.dart';
import 'package:ruddr_flutter/src/shell/on_its_way.dart'
    show OnItsWayFace, OnItsWayLine, WaitFace, WaitsFor, onItsWayAfter;
import 'package:ruddr_flutter/src/shell/project_work.dart';
import 'package:ruddr_flutter/src/shell/review_code.dart';
import 'package:ruddr_flutter/src/shell/window_frame.dart' show WindowFrame;
import 'package:ruddr_flutter/src/theme/motion.dart';
import 'package:ruddr_flutter/src/widgets/chips.dart';
import 'package:ruddr_flutter/src/widgets/popover.dart';
import 'package:url_launcher/url_launcher.dart' show LaunchMode;

import '../support/code_cursor.dart' show caretIn, pathBarIn;
import '../support/app.dart' show FakeFrame, deliver;
import '../support/calls.dart' show containerOf;
import '../support/decision_panel.dart' show foldShown;
import '../support/files_fixtures.dart';
import '../support/fixtures.dart';
import '../support/keys.dart' show findTip;
import '../support/links.dart';
import '../support/mentions.dart' show linesListed;
import '../support/motion.dart';
import '../support/pages.dart';
import '../support/reviews.dart' show theHover, wordIn;
import '../support/semantics.dart';
import '../support/system.dart';
import '../support/threads.dart' show boxFieldIn, cardOf, pressUpIn, textIn;
import '../support/work_fixtures.dart';
import 'project_code_test.dart' show openCode;

// Code's Files (A118; review.md, *Round 3*, Files; round 3 of design page
// 4, `#d-files`): the tree of the worktree you pick, every worktree in the
// picker, Ruddr's own and the checks folded; Find first, by a file's name
// or by words in all; a file in the review's code view, a hover and F12's
// peek; and a note on any lines, a thread of the chat that answers it.

/// The file the drawing reads, and the rows of kestrel's tree on its way.
const socketPathRows = ['ruddr_server', 'lib', 'hc', 'socket_path.dart'];

/// Opens kestrel's Code on its Files, on [backend], in a window of [frame]
/// when given, as where the desktop's keys are, Up's.
Future<void> showKestrelFiles(
  WidgetTester tester,
  FakeBackend backend, {
  OpenedLinks? links,
  WindowFrame? frame,
}) async {
  await startOnKestrel(
    tester,
    backend,
    frame: frame,
    overrides: [?links?.override],
  );
  await openCode(tester);
  await showFiles(tester);
}

/// [label], Work or Files, in kestrel's Code's switch.
Finder codeSwitchTo(String label) =>
    find.descendant(of: find.byType(CodeSwitch), matching: find.text(label));

/// Clicks the line of Files' code reading [text] with Ctrl held, on the first
/// [on] in it, which names nothing, as its grammar reads its names (A129),
/// and stands in sight beside the margin, and waits out what it moves.
Future<void> ctrlClickLine(
  WidgetTester tester,
  String text, {
  String on = '(',
}) async {
  await tester.sendKeyDownEvent(LogicalKeyboardKey.controlLeft);
  await tester.tapAt(wordIn(tester, filesLineText(text), on));
  await tester.sendKeyUpEvent(LogicalKeyboardKey.controlLeft);
  await letPageSettle(tester);
}

/// A mouse resting on [word] of Files' code's line reading [text], from
/// nowhere.
Future<TestGesture> restOn(
  WidgetTester tester,
  String text,
  String word,
) async {
  final mouse = await tester.createGesture(kind: PointerDeviceKind.mouse);
  await mouse.addPointer(location: Offset.zero);
  await mouse.moveTo(wordIn(tester, filesLineText(text), word));
  return mouse;
}

void main() {
  readsSemantics();

  group(
    "Given kestrel's Files on the desktop: kestrel on projects, where Design pages works, the Optimizer's worktree, Ruddr's review of A117 and a member's check folded under kestrel, and your note on socket_path.dart 7–13,",
    () {
      late FakeBackend backend;

      setUp(
        () => backend = CodeFiles.backend(
          chats: CodeWork.chats,
          worktrees: CodeFiles.worktrees,
          files: CodeFiles.files,
          notes: [CodeFiles.macNote],
          said: {
            CodeFiles.macNote.id: <ThreadItem>[CodeFiles.macNoteWords],
          },
          hovers: {
            (
              worktree: CodeFiles.kestrel,
              path: CodeFiles.socketPath,
              line: 9,
              start: 10,
            ): '`StateError(String message)`\n\nThe operation was not '
                'allowed by the current state of the object.',
          },
          definitions: {
            (
              worktree: CodeFiles.kestrel,
              path: CodeFiles.gateway,
              line: 3,
              start: 15,
            ): [
              (
                path: CodeFiles.socketPath,
                side: CodeSide.head,
                line: 4,
                start: 7,
                length: 12,
                text: 'String hcSocketPath(Map<String, String> environment) {',
              ),
            ],
          },
        ),
      );

      testWidgets(
        'when socket_path.dart is opened, '
        "then its code is drawn by the review's own code view, the one a review's changes are drawn by (A273; review.md, *Round 5*: one code view).",
        (tester) async {
          await showKestrelFiles(tester, backend);

          await openFileInFiles(tester, CodeFiles.socketPath);

          expect(inFilesCode(find.byType(ReviewCode)), findsOneWidget);
        },
      );

      testWidgets(
        'when Files shows, '
        'then a screen reader hears the picker as Worktree, kestrel on projects (A629).',
        (tester) async {
          await showKestrelFiles(tester, backend);

          expect(
            heardOf(
              tester,
              find.descendant(
                of: worktreeChip,
                matching: find.text('kestrel · projects'),
              ),
            ).name,
            'Worktree\nkestrel · projects',
          );
        },
      );

      testWidgets(
        'when Files shows, '
        "then Code's head picks kestrel on projects, and its tree lists kestrel's top folders.",
        (tester) async {
          await showKestrelFiles(tester, backend);

          expect(
            (
              picked: tester.widget<HeaderChip>(worktreeChip).label,
              rows: filesRows(tester).join(' / '),
            ),
            (
              picked: 'kestrel · projects',
              rows:
                  'design / docs / ruddr_client / ruddr_flutter / ruddr_server',
            ),
          );
        },
      );

      testWidgets(
        'when its picker opens, '
        "then it lists kestrel with its 2 more folded under it, and the Optimizer's worktree after them.",
        (tester) async {
          await showKestrelFiles(tester, backend);

          await tester.tap(worktreeChip);
          await letPageSettle(tester);

          expect(
            menuItems(tester).join(' / '),
            'kestrel projects / 2 more / kestrel-optimizer measure-tokens',
          );
        },
      );

      testWidgets(
        "when its picker's 2 more is clicked, "
        "then Ruddr's review of A117 and the member's check show under kestrel, detached.",
        (tester) async {
          await showKestrelFiles(tester, backend);
          await tester.tap(worktreeChip);
          await letPageSettle(tester);

          await tester.tap(find.text('2 more'));
          await letPageSettle(tester);

          expect(
            menuItems(tester).join(' / '),
            'kestrel projects / 2 more / review-a117 detached / '
            'a117-check detached / kestrel-optimizer measure-tokens',
          );
        },
      );

      testWidgets(
        'when kestrel-optimizer is picked, '
        "then the chip says it, and the tree reads the Optimizer's worktree.",
        (tester) async {
          await showKestrelFiles(tester, backend);
          await tester.tap(worktreeChip);
          await letPageSettle(tester);

          await tester.tap(find.text('kestrel-optimizer'));
          await letPageSettle(tester);

          expect(
            (
              picked: tester.widget<HeaderChip>(worktreeChip).label,
              rows: filesRows(tester).join(' / '),
            ),
            (
              picked: 'kestrel-optimizer · measure-tokens',
              rows: 'ruddr_server',
            ),
          );
        },
      );

      testWidgets('when ruddr_server and its lib are opened in the tree, '
          'then lib/src stands as one row, its folders under it.', (
        tester,
      ) async {
        await showKestrelFiles(tester, backend);

        await openInTree(tester, ['ruddr_server', 'lib']);

        expect(
          filesRows(tester).join(' / '),
          'design / docs / ruddr_client / ruddr_flutter / ruddr_server / '
          'hooks / lib/src / agents / chats / hc / machine / units / test',
        );
      });

      testWidgets('when ruddr_server and its lib are opened in the tree, '
          "then ruddr_server's line closes on test, and lib/src's on units.", (
        tester,
      ) async {
        await showKestrelFiles(tester, backend);

        await openInTree(tester, ['ruddr_server', 'lib']);

        expect(filesLines(tester), [
          'design',
          'docs',
          'ruddr_client',
          'ruddr_flutter',
          'ruddr_server',
          'hooks runs',
          'lib/src runs',
          'agents runs runs',
          'chats runs runs',
          'hc runs runs',
          'machine runs runs',
          'units runs closes',
          'test closes',
        ]);
      });

      testWidgets(
        'when socket_path.dart is opened from the tree, '
        "then the code's head reads its path alone, with no count of its lines and no language, over its lines (A298).",
        (tester) async {
          await showKestrelFiles(tester, backend);

          await openInTree(tester, socketPathRows);

          expect(
            (
              head: [
                pathBarIn(tester).join('/'),
                for (final text in ['17 lines', 'Dart · its language server'])
                  inFilesCode(find.text(text)).evaluate().length,
              ].join(' '),
              line: filesLineText(
                'String hcSocketPath(Map<String, String> environment) {',
              ).evaluate().length,
            ),
            (head: '${CodeFiles.socketPath} 0 0', line: 1),
          );
        },
      );

      testWidgets(
        'when socket_path.dart is opened from the tree, '
        "then your note's card stands level with line 7, where its lines start.",
        (tester) async {
          await showKestrelFiles(tester, backend);

          await openInTree(tester, socketPathRows);

          final card = noteCard;
          final line7 = filesLineText(
            "  final runtime = environment['XDG_RUNTIME_DIR'];",
          );
          expect(
            (tester.getTopLeft(card).dy - tester.getTopLeft(line7).dy)
                .abs()
                .round(),
            0,
          );
        },
      );

      testWidgets(
        "when socket_path.dart is opened, its note's card clicked, your reply Check both platforms first. queued in its thread, and Up pressed in the card's empty box, "
        'then the box holds your reply.',
        (tester) async {
          await showKestrelFiles(tester, backend, frame: FakeFrame());
          await openInTree(tester, socketPathRows);
          await tester.tap(find.text('No XDG_RUNTIME_DIR on a Mac'));
          await letPageSettle(tester);
          backend.writeToThread(CodeFiles.macNote.id, [
            YourMessage(
              id: 'live:reply',
              at: CodeWork.now,
              text: 'Check both platforms first.',
              queued: true,
            ),
          ]);
          await deliver(tester);
          await letPageSettle(tester);
          final field = boxFieldIn(cardOf(CodeFiles.macNote));

          await pressUpIn(tester, field);

          expect(textIn(tester, field), 'Check both platforms first.');
        },
      );

      testWidgets(
        "when socket_path.dart is opened and its note's card clicked, "
        'then lines 7 to 13 are ringed.',
        (tester) async {
          await showKestrelFiles(tester, backend);
          await openInTree(tester, socketPathRows);

          await tester.tap(find.text('No XDG_RUNTIME_DIR on a Mac'));
          await letPageSettle(tester);

          expect(
            [
              for (final row in tester.widgetList<ReviewLineRow>(
                inFilesCode(find.byType(ReviewLineRow)),
              ))
                if (row.ringed != null) row.row.line.newLine,
            ].join(' '),
            '7 8 9 10 11 12 13',
          );
        },
      );

      testWidgets(
        "when socket_path.dart is opened and its note's card clicked, "
        'then the card reads its topic, its lines, your words and that Design pages answers: it works in this folder.',
        (tester) async {
          await showKestrelFiles(tester, backend);
          await openInTree(tester, socketPathRows);

          await tester.tap(find.text('No XDG_RUNTIME_DIR on a Mac'));
          await letPageSettle(tester);

          final card = noteCard;
          expect(
            [
              for (final text in [
                'On “socket_path.dart 7–13”',
                'On a Mac this throws: there’s no XDG_RUNTIME_DIR. Can hc '
                    'tell us where its socket is?',
                'Design pages',
                'answers: it works in this folder',
              ])
                find
                    .descendant(
                      of: card,
                      matching: find.text(text, findRichText: true),
                    )
                    .evaluate()
                    .length,
            ].join(' '),
            '1 1 1 1',
          );
        },
      );

      testWidgets('when gate is typed in Find, '
          'then it lists gateway.dart by its name, in its folder.', (
        tester,
      ) async {
        await showKestrelFiles(tester, backend);

        await findInFiles(tester, 'gate');

        expect(
          filesRows(tester).join(' / '),
          'gateway.dart ruddr_server/lib/src/hc/',
        );
      });

      testWidgets(
        'when XDG_RUNTIME_DIR is typed in Find, '
        'then it lists the lines of socket_path.dart that hold it, under the file.',
        (tester) async {
          await showKestrelFiles(tester, backend);

          await findInFiles(tester, 'XDG_RUNTIME_DIR');

          expect(
            filesRows(tester).join(' / '),
            'socket_path.dart ruddr_server/lib/src/hc/ / '
            '2 /// `HC_SOCKET` when set, else '
            '`\$XDG_RUNTIME_DIR/herdr-core/<HC_SESSION>.sock` / '
            "7 final runtime = environment['XDG_RUNTIME_DIR']; / "
            "10 'XDG_RUNTIME_DIR is not set, so the hc socket is unknown: '",
          );
        },
      );

      testWidgets("when Find's line 10 of socket_path.dart is clicked, "
          "then the file opens, Open in VS Code's tip saying line 10.", (
        tester,
      ) async {
        await showKestrelFiles(tester, backend);
        await findInFiles(tester, 'XDG_RUNTIME_DIR');

        await tester.tap(find.textContaining('is not set', findRichText: true));
        await letPageSettle(tester);

        expect(
          (
            open: containerOf(
              tester,
            ).read(filesPlaceProvider(FilesOf(Projects.kestrel.id))).file,
            tip: findTip('Open in VS Code, at line 10').evaluate().length,
          ),
          (open: CodeFiles.socketPath, tip: 1),
        );
      });

      testWidgets("when Find's line 10 of socket_path.dart is clicked, "
          'then the cursor stands at the start of its line 10 (L723).', (
        tester,
      ) async {
        await showKestrelFiles(tester, backend);
        await findInFiles(tester, 'XDG_RUNTIME_DIR');

        await tester.tap(
          find.textContaining('is not set', findRichText: true),
          kind: PointerDeviceKind.mouse,
        );
        await letPageSettle(tester);

        expect(caretIn(tester, filesCode), (
          line:
              "      'XDG_RUNTIME_DIR is not set, so the hc socket is unknown: '",
          offset: 0,
        ));
      });

      testWidgets(
        'when the pointer rests on StateError on line 9 for the hover delay, '
        'then what Dart says of it shows under it.',
        (tester) async {
          await showKestrelFiles(tester, backend);
          await openInTree(tester, socketPathRows);

          final mouse = await restOn(
            tester,
            '    throw StateError(',
            'StateError',
          );
          await tester.pump(Motion.hoverDelay);
          await letPageSettle(tester);
          final said = find
              .descendant(
                of: theHover,
                matching: find.textContaining(
                  'not allowed by the current state',
                  findRichText: true,
                ),
              )
              .evaluate()
              .length;
          await mouse.removePointer();

          expect(said, 1);
        },
      );

      testWidgets(
        'when F12 is pressed resting on hcSocketPath in gateway.dart, '
        'then its definition opens in place, socket_path.dart around its line 4.',
        (tester) async {
          await showKestrelFiles(tester, backend);
          await openInTree(tester, [
            'ruddr_server',
            'lib',
            'hc',
            'gateway.dart',
          ]);
          // The code takes the keys once clicked.
          await tester.tap(filesLineText("import 'socket_path.dart';"));

          final mouse = await restOn(
            tester,
            'final socket = hcSocketPath(environment);',
            'hcSocketPath',
          );
          await tester.sendKeyEvent(LogicalKeyboardKey.f12);
          await letPageSettle(tester);
          await mouse.removePointer();

          expect(
            filesDefinitionLines(tester).take(5).join(' / '),
            [
              '1 /// The socket of the core the `hc` CLI would reach from '
                  '[environment]:',
              '2 /// `HC_SOCKET` when set, else '
                  '`\$XDG_RUNTIME_DIR/herdr-core/<HC_SESSION>.sock`',
              '3 /// with the session `default` (SPEC §7.1).',
              '@4 String hcSocketPath(Map<String, String> environment) {',
              "5 final socket = environment['HC_SOCKET'];",
            ].join(' / '),
          );
        },
      );
    },
  );

  group(
    "Given kestrel's Files on the desktop with socket_path.dart open, no note on it, Design pages working in kestrel,",
    () {
      late FakeBackend backend;

      setUp(
        () => backend = CodeFiles.backend(
          chats: CodeWork.chats,
          worktrees: CodeFiles.worktrees,
          files: CodeFiles.files,
        ),
      );

      testWidgets(
        'when line 4 is clicked with Ctrl held, '
        "then a new note's card opens on socket_path.dart 4, Design pages answering, as it works here.",
        (tester) async {
          await showKestrelFiles(tester, backend);
          await openInTree(tester, socketPathRows);

          await ctrlClickLine(
            tester,
            'String hcSocketPath(Map<String, String> environment) {',
          );

          final card = newNoteCard;
          expect(
            [
              for (final text in [
                'On “socket_path.dart 4”',
                'Design pages',
                'answers: it works in this folder',
              ])
                find
                    .descendant(
                      of: card,
                      matching: find.text(text, findRichText: true),
                    )
                    .evaluate()
                    .length,
            ].join(' '),
            '1 1 1',
          );
        },
      );

      testWidgets('when line 4 is clicked with Ctrl held, '
          'then midway the margin is sliding in from the window’s end.', (
        tester,
      ) async {
        await showKestrelFiles(tester, backend);
        await openInTree(tester, socketPathRows);
        final code = tester.getRect(filesCode);

        await tester.sendKeyDownEvent(LogicalKeyboardKey.controlLeft);
        await tester.tap(
          filesLineText(
            'String hcSocketPath(Map<String, String> environment) {',
          ),
        );
        await tester.sendKeyUpEvent(LogicalKeyboardKey.controlLeft);
        await tester.pump();
        await tester.pump(midMotion);
        final midway = tester.getRect(filesMargin).left;
        await letPageSettle(tester);

        expect(
          midway,
          inExclusiveRange(tester.getRect(filesMargin).left, code.right),
        );
      });

      testWidgets(
        'when a note on line 4 is written and sent with Send, '
        "then it goes to Design pages, kestrel's chat that answers there, as a thread on socket_path.dart 4, its card in the margin.",
        (tester) async {
          await showKestrelFiles(tester, backend);
          await openInTree(tester, socketPathRows);
          await ctrlClickLine(
            tester,
            'String hcSocketPath(Map<String, String> environment) {',
          );

          await tester.enterText(newNoteBox, 'Name the session here too.');
          await tester.pump();
          await tester.tap(
            find.descendant(
              of: newNoteCard,
              matching: find.bySemanticsLabel('Send'),
            ),
          );
          await letPageSettle(tester);

          expect(
            (
              sent: backend.filesNotes
                  .map(
                    (note) =>
                        '${note.path} ${note.first}–${note.last} ${note.chat} '
                        '${note.text}',
                  )
                  .join(),
              card: find
                  .descendant(
                    of: noteCard,
                    matching: find.text('Name the session here too.'),
                  )
                  .evaluate()
                  .length,
            ),
            (
              sent:
                  '${CodeFiles.socketPath} 4–4 ${CodeWork.designPages.id} '
                  'Name the session here too.',
              card: 1,
            ),
          );
        },
      );

      testWidgets(
        'when a note on line 4 is sent with Send, Work is clicked before the server takes it, and Files again once it has, '
        'then nothing failed, and a new note on line 4 starts with an empty box.',
        (tester) async {
          final taken = Completer<void>();
          backend.filesNotedAfter = taken.future;
          await showKestrelFiles(tester, backend);
          await openInTree(tester, socketPathRows);
          await ctrlClickLine(
            tester,
            'String hcSocketPath(Map<String, String> environment) {',
          );
          await tester.enterText(newNoteBox, 'Name the session here too.');
          await tester.pump();
          await tester.tap(
            find.descendant(
              of: newNoteCard,
              matching: find.bySemanticsLabel('Send'),
            ),
          );
          await tester.pump();

          await tester.tap(codeSwitchTo('Work'));
          await letPageSettle(tester);
          taken.complete();
          await letPageSettle(tester);
          final failed = tester.takeException();
          await tester.tap(codeSwitchTo('Files'));
          await letPageSettle(tester);
          await ctrlClickLine(
            tester,
            'String hcSocketPath(Map<String, String> environment) {',
          );

          expect(
            (
              failed: failed,
              sent: backend.filesNotes.length,
              box: tester.widget<EditableText>(newNoteBox).controller.text,
            ),
            (failed: null, sent: 1, box: ''),
          );
        },
      );

      testWidgets(
        'when Optimizer is picked to answer a note on line 4 and it is sent with Send, '
        'then it goes to Optimizer.',
        (tester) async {
          await showKestrelFiles(tester, backend);
          await openInTree(tester, socketPathRows);
          await ctrlClickLine(
            tester,
            'String hcSocketPath(Map<String, String> environment) {',
          );

          await tester.tap(
            find.descendant(
              of: newNoteCard,
              matching: find.byType(AnswersLine),
            ),
          );
          await letPageSettle(tester);
          await tester.tap(find.widgetWithText(MenuItem, 'Optimizer'));
          await letPageSettle(tester);
          await tester.enterText(newNoteBox, 'Name the session here too.');
          await tester.pump();
          await tester.tap(
            find.descendant(
              of: newNoteCard,
              matching: find.bySemanticsLabel('Send'),
            ),
          );
          await letPageSettle(tester);

          expect(
            backend.filesNotes.map((note) => note.chat).join(),
            '${CodeWork.optimizer.id}',
          );
        },
      );
    },
  );

  group(
    "Given kestrel's Files on the desktop with socket_path.dart open, Design pages answering in kestrel, app-implementer in its team,",
    () {
      late FakeBackend backend;

      setUp(
        () => backend = CodeFiles.backend(
          chats: [
            CodeWork.designPages.copyWith(
              members: [
                Member(chat: CodeWork.implementer.id, name: 'app-implementer'),
              ],
            ),
            CodeWork.implementer,
            CodeWork.optimizer,
          ],
          worktrees: CodeFiles.worktrees,
          files: CodeFiles.files,
        ),
      );

      testWidgets(
        'when @ is typed in a new note on line 4, '
        "then its list offers Design pages first, by its chat's name, under This chat's team (L372; L539).",
        (tester) async {
          await showKestrelFiles(tester, backend);
          await openFileInFiles(tester, CodeFiles.socketPath);
          await ctrlClickLine(
            tester,
            'String hcSocketPath(Map<String, String> environment) {',
          );

          await tester.enterText(newNoteBox, '@');
          await letPageSettle(tester);

          expect(
            linesListed(tester).take(2).join(' / '),
            ["THIS CHAT'S TEAM", 'Design pages'].join(' / '),
          );
        },
      );
    },
  );

  group(
    "Given kestrel's Files on the desktop, its main worktree kestrel at a detached HEAD, which the server holds as its own check,",
    () {
      late FakeBackend backend;

      setUp(
        () => backend = CodeFiles.backend(
          chats: CodeWork.chats,
          worktrees: [
            const FilesWorktree(
              path: CodeFiles.kestrel,
              name: 'kestrel',
              main: true,
              kind: FilesWorktreeKind.check,
              within: CodeFiles.kestrel,
            ),
          ],
          files: CodeFiles.files,
        ),
      );

      testWidgets('when its picker opens, '
          'then it lists kestrel, detached, to pick.', (tester) async {
        await showKestrelFiles(tester, backend);

        await tester.tap(worktreeChip);
        await letPageSettle(tester);

        expect(menuItems(tester).join(' / '), 'kestrel detached');
      });
    },
  );

  group(
    "Given kestrel's Files on the desktop, kestrel on projects, Ruddr's review of A117 folded under it, and a member's check sitting in that review,",
    () {
      late FakeBackend backend;

      setUp(
        () => backend = CodeFiles.backend(
          chats: CodeWork.chats,
          worktrees: [
            FilesWorktree(
              path: CodeFiles.kestrel,
              name: 'kestrel',
              branch: 'projects',
              main: true,
              chats: [CodeWork.designPages.id],
              answers: CodeWork.designPages.id,
            ),
            const FilesWorktree(
              path: CodeFiles.review,
              name: 'review-a117',
              kind: FilesWorktreeKind.ruddr,
              within: CodeFiles.kestrel,
            ),
            const FilesWorktree(
              path: '${CodeFiles.review}/.ruddr/scratch/a117-check',
              name: 'a117-check',
              kind: FilesWorktreeKind.check,
              within: CodeFiles.review,
            ),
          ],
          files: CodeFiles.files,
        ),
      );

      testWidgets("when its picker's 2 more is clicked, "
          "then the review and the member's check both show under kestrel.", (
        tester,
      ) async {
        await showKestrelFiles(tester, backend);
        await tester.tap(worktreeChip);
        await letPageSettle(tester);

        await tester.tap(find.text('2 more'));
        await letPageSettle(tester);

        expect(
          menuItems(tester).join(' / '),
          'kestrel projects / 2 more / review-a117 detached / '
          'a117-check detached',
        );
      });
    },
  );

  group(
    "Given kestrel's Code on the desktop, Work showing: kestrel on projects, docs holding SPEC.md, and Ruddr's review of A117 and a member's check folded under kestrel,",
    () {
      late FakeBackend backend;

      setUp(
        () => backend = CodeFiles.backend(
          chats: CodeWork.chats,
          worktrees: CodeFiles.worktrees,
          files: CodeFiles.files,
        ),
      );

      testWidgets("when Files is clicked in Code's switch, "
          'then midway Files is fading in, and it ends whole.', (tester) async {
        await startOnKestrel(tester, backend);
        await openCode(tester);

        await tester.tap(codeSwitchTo('Files'));
        await tester.pump();
        await tester.pump(midMotion);
        final midway = opacityOf(tester, find.byType(ProjectFiles));
        await letPageSettle(tester);

        expect(
          (
            partly: midway > 0 && midway < 1,
            whole: opacityOf(tester, find.byType(ProjectFiles)),
          ),
          (partly: true, whole: 1.0),
        );
      });

      testWidgets(
        "when Files shows and its picker's 2 more is clicked, "
        "then midway review-a117's row is partly open, and whole by motion.md's limit.",
        (tester) async {
          await startOnKestrel(tester, backend);
          await openCode(tester);
          await showFiles(tester);
          await tester.tap(worktreeChip);
          await letPageSettle(tester);

          await tester.tap(find.text('2 more'));
          await tester.pump();
          await tester.pump(midMotion);
          final row = find.widgetWithText(MenuItem, 'review-a117');
          final midway = foldShown(tester, row);
          await tester.pump(motionLimit - midMotion);
          final atLimit = foldShown(tester, row);
          await letPageSettle(tester);

          expect(
            (partly: midway > 0 && midway < atLimit, atLimit: atLimit),
            (partly: true, atLimit: foldShown(tester, row)),
          );
        },
      );

      testWidgets(
        'when Files shows and docs is clicked in its tree, '
        "then midway, once docs' rows come, ruddr_client's row is gliding down as SPEC.md opens in above it.",
        (tester) async {
          await startOnKestrel(tester, backend);
          await openCode(tester);
          await showFiles(tester);
          final from = tester
              .getTopLeft(find.widgetWithText(FilesRow, 'ruddr_client'))
              .dy;

          await tester.tap(find.widgetWithText(FilesRow, 'docs'));
          await deliver(tester);
          await tester.pump(midMotion);
          final midway = tester
              .getTopLeft(find.widgetWithText(FilesRow, 'ruddr_client'))
              .dy;
          await letPageSettle(tester);
          final to = tester
              .getTopLeft(find.widgetWithText(FilesRow, 'ruddr_client'))
              .dy;

          expect(midway, inExclusiveRange(from, to));
        },
      );
    },
  );

  group(
    "Given reduced motion, and kestrel's Code on the desktop, Work showing: kestrel on projects, docs holding SPEC.md, and Ruddr's review of A117 and a member's check folded under kestrel,",
    () {
      late FakeBackend backend;

      setUp(
        () => backend = CodeFiles.backend(
          chats: CodeWork.chats,
          worktrees: CodeFiles.worktrees,
          files: CodeFiles.files,
        ),
      );

      testWidgets(
        "when Files is clicked in Code's switch, "
        'then the next frame shows Files whole, Work gone, and nothing moves.',
        (tester) async {
          setReducedMotion(tester);
          await startOnKestrel(tester, backend);
          await openCode(tester);

          await tester.tap(codeSwitchTo('Files'));
          await tester.pump();

          expect(
            (
              files: opacityOf(tester, find.byType(ProjectFiles)),
              work: find.byType(ProjectWork).evaluate().length,
              moving: moving(tester),
            ),
            (files: 1.0, work: 0, moving: false),
          );
        },
      );

      testWidgets(
        "when Files shows and its picker's 2 more is clicked, "
        "then the next frame shows review-a117's row whole, and nothing moves.",
        (tester) async {
          setReducedMotion(tester);
          await startOnKestrel(tester, backend);
          await openCode(tester);
          await showFiles(tester);
          await tester.tap(worktreeChip);
          await letPageSettle(tester);

          await tester.tap(find.text('2 more'));
          await tester.pump();
          final row = find.widgetWithText(MenuItem, 'review-a117');
          final shown = (shown: foldShown(tester, row), moving: moving(tester));
          await letPageSettle(tester);

          expect(shown, (shown: foldShown(tester, row), moving: false));
        },
      );

      testWidgets(
        'when Files shows and docs is clicked in its tree, '
        "then the frame that brings docs' rows shows SPEC.md under docs, ruddr_client's row where it stays, and nothing moves.",
        (tester) async {
          setReducedMotion(tester);
          await startOnKestrel(tester, backend);
          await openCode(tester);
          await showFiles(tester);

          await tester.tap(find.widgetWithText(FilesRow, 'docs'));
          await deliver(tester);
          final shown = (
            rows: filesRows(tester).join(' / '),
            top: tester
                .getTopLeft(find.widgetWithText(FilesRow, 'ruddr_client'))
                .dy,
            moving: moving(tester),
          );
          await letPageSettle(tester);

          expect(shown, (
            rows:
                'design / docs / SPEC.md / ruddr_client / ruddr_flutter / '
                'ruddr_server',
            top: tester
                .getTopLeft(find.widgetWithText(FilesRow, 'ruddr_client'))
                .dy,
            moving: false,
          ));
        },
      );
    },
  );

  group(
    "Given kestrel's Files on the desktop with Ruddr's review of A117 picked, where no chat works, and its socket_path.dart open,",
    () {
      late FakeBackend backend;

      setUp(
        () => backend = CodeFiles.backend(
          chats: CodeWork.chats,
          worktrees: CodeFiles.worktrees,
          files: [
            CodeFiles.dart(
              CodeFiles.socketPath,
              CodeFiles.socketPathText,
              worktree: CodeFiles.review,
            ),
          ],
        ),
      );

      testWidgets(
        'when a note on line 4 is written and sent with Send, '
        'then nothing goes, its card asking you to pick the chat that answers.',
        (tester) async {
          await showKestrelFiles(tester, backend);
          containerOf(tester)
              .read(filesPlaceProvider(FilesOf(Projects.kestrel.id)).notifier)
              .pick(CodeFiles.review);
          await letPageSettle(tester);
          await openFileInFiles(tester, CodeFiles.socketPath);
          await ctrlClickLine(
            tester,
            'String hcSocketPath(Map<String, String> environment) {',
          );

          await tester.enterText(newNoteBox, 'Who reads this?');
          await tester.pump();
          await tester.tap(
            find.descendant(
              of: newNoteCard,
              matching: find.bySemanticsLabel('Send'),
            ),
          );
          await letPageSettle(tester);

          expect(
            (
              sent: backend.filesNotes.length,
              asks: find
                  .descendant(
                    of: newNoteCard,
                    matching: find.text('Choose which chat answers'),
                  )
                  .evaluate()
                  .length,
            ),
            (sent: 0, asks: 1),
          );
        },
      );
    },
  );

  group(
    "Given kestrel's Files on the desktop, its socket_path.dart served from WSL's Ubuntu and open,",
    () {
      late FakeBackend backend;
      late OpenedLinks links;

      setUp(() {
        links = OpenedLinks();
        backend = CodeFiles.backend(
          chats: CodeWork.chats,
          worktrees: CodeFiles.worktrees,
          files: [
            CodeFiles.dart(
              CodeFiles.socketPath,
              CodeFiles.socketPathText,
              wslDistro: 'Ubuntu',
            ),
          ],
        );
      });

      testWidgets('when its line 7 is clicked and Open in VS Code is pressed, '
          'then VS Code opens it through WSL at line 7.', (tester) async {
        await showKestrelFiles(tester, backend, links: links);
        await openFileInFiles(tester, CodeFiles.socketPath);

        await tester.tap(
          filesLineText("  final runtime = environment['XDG_RUNTIME_DIR'];"),
        );
        await tester.pump();
        await tester.tap(find.bySemanticsLabel('Open in VS Code'));
        await letPageSettle(tester);

        expect(links.opened, [
          (
            Uri.parse(
              'vscode://vscode-remote/wsl+Ubuntu/home/you/code/'
              'kestrel/ruddr_server/lib/src/hc/socket_path.dart:7',
            ),
            LaunchMode.externalApplication,
          ),
        ]);
      });
    },
  );

  group(
    "Given kestrel's Files on the desktop, its socket_path.dart served on this machine and open,",
    () {
      late FakeBackend backend;
      late OpenedLinks links;

      setUp(() {
        links = OpenedLinks();
        backend = CodeFiles.backend(
          chats: CodeWork.chats,
          worktrees: CodeFiles.worktrees,
          files: [
            CodeFiles.dart(CodeFiles.socketPath, CodeFiles.socketPathText),
          ],
        );
      });

      testWidgets('when Open in VS Code is pressed, '
          'then VS Code opens its file at line 1.', (tester) async {
        await showKestrelFiles(tester, backend, links: links);
        await openFileInFiles(tester, CodeFiles.socketPath);

        await tester.tap(find.bySemanticsLabel('Open in VS Code'));
        await letPageSettle(tester);

        expect(links.opened, [
          (
            Uri.parse(
              'vscode://file/home/you/code/kestrel/ruddr_server/lib/'
              'src/hc/socket_path.dart:1',
            ),
            LaunchMode.externalApplication,
          ),
        ]);
      });
    },
  );

  testWidgets(
    "Given kestrel's Files on the desktop, kestrel a folder in no git repository, listed as its folder alone, of no branch, "
    'when Files shows, '
    "then Code's head has no worktree picker, and its tree lists kestrel's top folders (S212).",
    (tester) async {
      final backend = CodeFiles.backend(
        chats: CodeWork.chats,
        projects: Projects.allKestrelInNoRepository,
        worktrees: const [
          FilesWorktree(path: CodeFiles.kestrel, name: 'kestrel', main: true),
        ],
        files: CodeFiles.files,
      );

      await showKestrelFiles(tester, backend);

      expect(
        (
          pickers: worktreeChip.evaluate().length,
          rows: filesRows(tester).join(' / '),
        ),
        (
          pickers: 0,
          rows: 'design / docs / ruddr_client / ruddr_flutter / ruddr_server',
        ),
      );
    },
  );

  testWidgets(
    "Given kestrel's Files on the desktop, the server holding its read of gateway.dart, "
    'when gateway.dart opens and its read has held a while, '
    "then Ruddr's face stands at its size across the middle of where its code will come, over \"Reading gateway.dart…\", and no line of what's on its way stands.",
    (tester) async {
      final backend = CodeFiles.backend(
        chats: CodeWork.chats,
        worktrees: CodeFiles.worktrees,
        files: CodeFiles.files,
      );
      final held = Completer<void>();
      addTearDown(() => held.isCompleted ? null : held.complete());
      backend.filesHeld[(CodeFiles.kestrel, CodeFiles.gateway)] = held.future;
      await showKestrelFiles(tester, backend);

      containerOf(tester)
          .read(filesPlaceProvider(FilesOf(Projects.kestrel.id)).notifier)
          .openFile(CodeFiles.gateway);
      await tester.pump();
      await tester.pump(onItsWayAfter);

      final face = inFilesCode(find.byType(OnItsWayFace));
      final place = tester.getRect(
        find.ancestor(of: face, matching: find.byType(WaitsFor)).first,
      );
      expect(
        (
          size: tester
              .widget<WaitFace>(
                find.descendant(of: face, matching: find.byType(WaitFace)),
              )
              .size,
          across:
              (tester
                          .getCenter(
                            find.descendant(
                              of: face,
                              matching: find.byType(WaitFace),
                            ),
                          )
                          .dx -
                      place.center.dx)
                  .abs() <
              1,
          says: find
              .descendant(
                of: face,
                matching: find.text('Reading gateway.dart…'),
              )
              .evaluate()
              .length,
          lines: inFilesCode(find.byType(OnItsWayLine)).evaluate().length,
        ),
        (
          size: OnItsWayFace.sizeOn(phone: false),
          across: true,
          says: 1,
          lines: 0,
        ),
      );
    },
  );

  group(
    "Given kestrel's Files on the desktop, the server holding its read of gateway.dart,",
    () {
      late FakeBackend backend;

      setUp(() {
        backend = CodeFiles.backend(
          chats: CodeWork.chats,
          worktrees: CodeFiles.worktrees,
          files: CodeFiles.files,
        );
      });

      testWidgets(
        'when gateway.dart opens and its read has held a while, '
        "then no line of its code stands in Files' code (review.md, *Round 6*'s *A file opening*).",
        (tester) async {
          final held = Completer<void>();
          addTearDown(() => held.isCompleted ? null : held.complete());
          backend.filesHeld[(CodeFiles.kestrel, CodeFiles.gateway)] =
              held.future;
          await showKestrelFiles(tester, backend);

          containerOf(tester)
              .read(filesPlaceProvider(FilesOf(Projects.kestrel.id)).notifier)
              .openFile(CodeFiles.gateway);
          await tester.pump();
          await tester.pump(onItsWayAfter);

          expect(inFilesCode(find.byType(ReviewLineRow)).evaluate(), isEmpty);
        },
      );

      testWidgets(
        'when gateway.dart opens, its read holds until its face shows, and then it comes, '
        'then its first line fades in once, a step each frame from faded to whole.',
        (tester) async {
          final held = Completer<void>();
          addTearDown(() => held.isCompleted ? null : held.complete());
          backend.filesHeld[(CodeFiles.kestrel, CodeFiles.gateway)] =
              held.future;
          await showKestrelFiles(tester, backend);
          containerOf(tester)
              .read(filesPlaceProvider(FilesOf(Projects.kestrel.id)).notifier)
              .openFile(CodeFiles.gateway);
          await tester.pump();
          await tester.pump(onItsWayAfter);

          held.complete();
          await tester.pump();
          await tester.pump();
          final seen = await eachFrame(
            tester,
            motionLimit,
            () =>
                opacityOf(tester, filesLineText("import 'socket_path.dart';")),
          );

          expect(seen, stepsEachFrameTo(1));
        },
      );
    },
  );
}
