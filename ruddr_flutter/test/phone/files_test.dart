import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/misc.dart' show Override;
import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_flutter/src/backend/fake_backend.dart';
import 'package:ruddr_flutter/src/model/files.dart';
import 'package:ruddr_flutter/src/model/thread.dart';
import 'package:ruddr_flutter/src/phone/file_screen.dart';
import 'package:ruddr_flutter/src/shell/page_pane.dart' show PagePhoneBar;
import 'package:ruddr_flutter/src/shell/page_web.dart' show PageWeb;
import 'package:ruddr_flutter/src/shell/files_state.dart'
    show FilesOf, filesPlaceProvider;
import 'package:ruddr_flutter/src/shell/files_view.dart' show FilesRow;
import 'package:ruddr_flutter/src/shell/review_code.dart';
import 'package:ruddr_flutter/src/theme/palette.dart';
import 'package:ruddr_flutter/src/widgets/chips.dart';

import '../shell/files_editor_test.dart' show longLine, longPath, longText;
import '../shell/projects_rail_test.dart' show projectView;
import '../support/app.dart' show deliver;
import '../support/calls.dart' show containerOf;
import '../support/fixtures.dart' show Projects;
import '../support/reviews.dart' show colourOf, lineTextReading;
import '../support/files_fixtures.dart';
import '../support/pages.dart';
import '../support/selection.dart' show longPressAt;
import '../support/semantics.dart';
import '../support/threads.dart' show boxFieldIn, cardOf;
import '../support/work_fixtures.dart';

// Code's Files on the phone (A118; round 3 of design page 4, `#p-pwork`,
// `#p-file`): Code's switch, the picker and Find over the tree; a file on
// its own screen, read in full, a long press on its lines starting a note
// in the sheet, Back going back to the tree.

/// The phone's file screen, and what [finder] finds in it.
Finder get fileScreen => find.byType(FilesFileScreen);
Finder inFileScreen(Finder finder) =>
    find.descendant(of: fileScreen, matching: finder);

/// The sheet of the file's screen, and what [finder] finds in it.
Finder get fileSheet => inFileScreen(find.bySemanticsLabel("The page's sheet"));
Finder inFileSheet(Finder finder) =>
    find.descendant(of: fileSheet, matching: finder);

/// Opens kestrel's Code on the phone, on [backend], its pages on [web], and
/// taps Files in its switch.
Future<void> showFilesOnPhone(
  WidgetTester tester,
  FakeBackend backend, {
  PageWeb? web,
  List<Override> overrides = const [],
}) async {
  await startOnKestrelPhone(tester, backend, web: web, overrides: overrides);
  await tester.tap(projectView('Code'));
  await letPageSettle(tester);
  await tester.tap(find.text('Files'));
  await letPageSettle(tester);
}

void main() {
  readsSemantics();

  group(
    "Given kestrel's Files on the phone: kestrel on projects, where Design pages works, and your note on socket_path.dart 7–13,",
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
        ),
      );

      testWidgets("when Files is tapped in Code's switch, "
          "then the picker says kestrel on projects, over kestrel's tree.", (
        tester,
      ) async {
        await startOnKestrelPhone(tester, backend);
        await tester.tap(projectView('Code'));
        await letPageSettle(tester);

        await tester.tap(find.text('Files'));
        await letPageSettle(tester);

        expect(
          (
            picked: tester.widget<HeaderChip>(worktreeChip).label,
            rows: filesRows(tester).join(' / '),
          ),
          (
            picked: 'kestrel · projects',
            rows: 'design / docs / ruddr_client / ruddr_flutter / ruddr_server',
          ),
        );
      });

      testWidgets(
        "when Files is tapped in Code's switch, "
        'then a screen reader hears the picker as Worktree, kestrel on projects (A629).',
        (tester) async {
          await showFilesOnPhone(tester, backend);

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
        'when socket_path.dart is tapped in the tree, '
        'then its screen names it over kestrel on projects and its folder, Threads counting its one note.',
        (tester) async {
          await showFilesOnPhone(tester, backend);

          await openInTree(tester, [
            'ruddr_server',
            'lib',
            'hc',
            'socket_path.dart',
          ]);

          final bar = inFileScreen(find.byType(PagePhoneBar));
          expect(
            [
              for (final text in [
                'socket_path.dart',
                'kestrel · projects · ruddr_server/lib/src/hc',
                '1',
              ])
                find
                    .descendant(of: bar, matching: find.text(text))
                    .evaluate()
                    .length,
            ].join(' '),
            '1 1 1',
          );
        },
      );

      testWidgets(
        "when socket_path.dart's line 4 is long pressed, "
        'then the sheet holds a new note on socket_path.dart 4 that Design pages answers: it works in this folder.',
        (tester) async {
          await showFilesOnPhone(tester, backend);
          await openInTree(tester, [
            'ruddr_server',
            'lib',
            'hc',
            'socket_path.dart',
          ]);

          await tester.longPress(
            inFileScreen(
              lineTextReading(
                'String hcSocketPath(Map<String, String> environment) {',
              ),
            ),
          );
          await letPageSettle(tester);

          expect(
            [
              for (final text in [
                'On “socket_path.dart 4”',
                'Design pages',
                'answers: it works in this folder',
              ])
                inFileSheet(
                  find.text(text, findRichText: true),
                ).evaluate().length,
            ].join(' '),
            '1 1 1',
          );
        },
      );

      testWidgets(
        "when Optimizer has last written socket_path.dart, and its line 4 is long pressed, "
        'then the sheet holds a new note that Optimizer answers: it works in this folder.',
        (tester) async {
          backend.filesWriters[(CodeFiles.kestrel, CodeFiles.socketPath)] =
              CodeWork.optimizer.id;
          await showFilesOnPhone(tester, backend);
          await openInTree(tester, [
            'ruddr_server',
            'lib',
            'hc',
            'socket_path.dart',
          ]);

          await tester.longPress(
            inFileScreen(
              lineTextReading(
                'String hcSocketPath(Map<String, String> environment) {',
              ),
            ),
          );
          await letPageSettle(tester);

          expect(
            [
              for (final text in [
                'Optimizer',
                'answers: it works in this folder',
              ])
                inFileSheet(find.text(text)).evaluate().length,
            ],
            [1, 1],
          );
        },
      );

      testWidgets(
        "when a note on socket_path.dart's line 4 is written and sent, "
        "then it goes to Design pages, the chat that answers in kestrel, on socket_path.dart 4.",
        (tester) async {
          await showFilesOnPhone(tester, backend);
          await openInTree(tester, [
            'ruddr_server',
            'lib',
            'hc',
            'socket_path.dart',
          ]);
          await tester.longPress(
            inFileScreen(
              lineTextReading(
                'String hcSocketPath(Map<String, String> environment) {',
              ),
            ),
          );
          await letPageSettle(tester);

          await tester.enterText(
            inFileSheet(find.byType(EditableText)).last,
            'Name the session here too.',
          );
          await tester.pump();
          await tester.tap(inFileSheet(find.bySemanticsLabel('Send')));
          await letPageSettle(tester);

          expect(
            backend.filesNotes
                .map(
                  (note) =>
                      '${note.path} ${note.first}–${note.last} ${note.chat} '
                      '${note.text}',
                )
                .join(),
            '${CodeFiles.socketPath} 4–4 ${CodeWork.designPages.id} '
            'Name the session here too.',
          );
        },
      );

      testWidgets(
        "when socket_path.dart is opened, its note opened from line 7, your reply Check both platforms first. queued in its thread, and the reply held until it is a long press, "
        "then the sheet's box holds it, and has the keys, before the touch lifts.",
        (tester) async {
          await showFilesOnPhone(tester, backend);
          await openInTree(tester, [
            'ruddr_server',
            'lib',
            'hc',
            'socket_path.dart',
          ]);
          await tester.tap(
            inFileScreen(
              find.byWidgetPredicate(
                (widget) =>
                    widget is ReviewPhoneLine && widget.row.line.newLine == 7,
              ),
            ),
          );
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
          final card = cardOf(CodeFiles.macNote);

          final touch = await longPressAt(
            tester,
            tester.getTopLeft(
                  find.descendant(
                    of: card,
                    matching: find.text('Check both platforms first.'),
                  ),
                ) +
                const Offset(8, 8),
          );
          await deliver(tester);
          final field = tester.widget<EditableText>(boxFieldIn(card));
          final held = (
            text: field.controller.text,
            keys: field.focusNode.hasFocus,
          );
          await touch.up();

          expect(held, (text: 'Check both platforms first.', keys: true));
        },
      );

      testWidgets("when Back is pressed on socket_path.dart's screen, "
          'then the tree comes back, the file closed.', (tester) async {
        await showFilesOnPhone(tester, backend);
        await openInTree(tester, [
          'ruddr_server',
          'lib',
          'hc',
          'socket_path.dart',
        ]);

        await tester.binding.handlePopRoute();
        await letPageSettle(tester);

        expect(
          (
            screen: fileScreen.evaluate().length,
            tree: filesTree.evaluate().length,
            lines: find.byType(ReviewPhoneCode).evaluate().length,
          ),
          (screen: 0, tree: 1, lines: 0),
        );
      });
    },
  );

  group(
    "Given kestrel's Files on the phone, its lib/long.dart of 100 lines, needle alone on line 90,",
    () {
      late FakeBackend backend;

      setUp(
        () => backend = CodeFiles.backend(
          chats: CodeWork.chats,
          worktrees: CodeFiles.worktrees,
          files: [
            CodeFiles.dart(
              'lib/long.dart',
              [
                for (var line = 1; line <= 100; line++)
                  line == 90
                      ? 'final needle = 90;'
                      : 'final value$line = $line;',
              ].join('\n'),
            ),
          ],
        ),
      );

      testWidgets('when needle is found and its line tapped, '
          "then the file's screen shows line 90.", (tester) async {
        await showFilesOnPhone(tester, backend);

        await findInFiles(tester, 'needle');
        await tester.tap(find.widgetWithText(FilesRow, 'final needle = 90;'));
        await letPageSettle(tester);

        expect(
          inFileScreen(
            find.text('final needle = 90;', findRichText: true).hitTestable(),
          ).evaluate().length,
          1,
        );
      });
    },
  );

  group(
    "Given kestrel's Files on the phone, its long_file.dart of 7,963 lines among its files,",
    () {
      late FakeBackend backend;

      setUp(
        () => backend = CodeFiles.backend(
          chats: CodeWork.chats,
          worktrees: CodeFiles.worktrees,
          files: [
            ...CodeFiles.files,
            FilesFile(
              worktree: CodeFiles.kestrel,
              path: longPath,
              full: '${CodeFiles.kestrel}/$longPath',
              size: longText.length,
              text: longText,
              hash: CodeFiles.hashOf(longText),
            ),
          ],
        ),
      );

      testWidgets(
        'when long_file.dart opens and the frame after the first that draws it passes, '
        "then its line 1 draws its keyword final in the keywords' ink.",
        (tester) async {
          await showFilesOnPhone(tester, backend);
          final line = inFileScreen(lineTextReading(longLine(1)));

          containerOf(tester)
              .read(filesPlaceProvider(FilesOf(Projects.kestrel.id)).notifier)
              .openFile(longPath);
          for (var frame = 0; frame < 60; frame++) {
            if (line.evaluate().isNotEmpty) break;
            await tester.pump(const Duration(milliseconds: 16));
          }
          await tester.pump();

          expect(
            colourOf(tester, line, 'final'),
            Palette.of(tester.element(fileScreen)).codeInks.keyword,
          );
        },
      );
    },
  );
}
