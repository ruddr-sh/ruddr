import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_flutter/src/backend/fake_backend.dart';
import 'package:ruddr_flutter/src/shell/files_state.dart'
    show filesPlaceProvider;
import 'package:ruddr_flutter/src/shell/files_view.dart' show FilesRow;
import 'package:ruddr_flutter/src/widgets/chips.dart' show HeaderChip;
import 'package:ruddr_flutter/src/widgets/popover.dart' show MenuItem;

import '../support/app.dart';
import '../support/calls.dart' show containerOf;
import '../support/files_fixtures.dart';
import '../support/fixtures.dart' show Projects;
import '../support/pages.dart';
import '../support/work_fixtures.dart';
import 'code_door_test.dart' show openCodeDoor, showDoorsFiles;
import 'project_code_test.dart' show openCode;
import 'reopen_view_test.dart' show clickReopen;

// Reopen hands Files over as you left it (A278; shell.md, *One side
// panel*): wherever Files shows, a project's Code's and a chat's Code
// door's, its worktree, its file, its open folders and its line. A file
// gone since never opens, and Files opens at its worktree.

/// Picks worktree [name] in the picker that shows, and waits out what that
/// moves.
Future<void> pickWorktree(WidgetTester tester, String name) async {
  await tester.tap(worktreeChip);
  await letPageSettle(tester);
  await tester.tap(find.widgetWithText(MenuItem, name));
  await letPageSettle(tester);
}

/// The rows of Files' tree reading [name].
Finder treeRow(String name) => find.widgetWithText(FilesRow, name);

void main() {
  group(
    "Given herdr's worktrees, herdr-optimizer holding notes/manual.txt, 180 lines long, and docs/OPTIMIZER.md beside its socket_path.dart, herdr its own notes/manual.txt, in a desktop window with another build installed,",
    () {
      late FakeBackend backend;
      late FakeInstall install;

      setUp(() {
        backend = CodeWork.backend(
          worktrees: CodeFiles.worktrees,
          files: [
            ...CodeFiles.files,
            CodeFiles.inLanguage(
              '',
              'notes/manual.txt',
              [
                for (var line = 1; line <= 180; line++)
                  'Optimizer manual line $line',
              ].join('\n'),
              worktree: CodeFiles.optimizer,
            ),
            CodeFiles.inLanguage('', 'notes/manual.txt', 'herdr manual\n'),
            CodeFiles.dart(
              'docs/OPTIMIZER.md',
              '# Optimizer\n',
              worktree: CodeFiles.optimizer,
            ),
          ],
        );
        install = FakeInstall(build: 'b2');
      });

      /// Starts the app on herdr, in a window running build b1.
      Future<void> startIt(WidgetTester tester) => startOnHerdr(
        tester,
        backend,
        frame: FakeFrame(),
        overrides: runningBuild('b1', install: install),
      );

      /// Clicks Reopen, and starts the app as it asked, on [server]'s
      /// files, and lets it come up.
      Future<void> reopenOn(WidgetTester tester, FakeBackend server) async {
        final args = await clickReopen(tester, install);
        await startReopened(
          tester,
          args,
          backend: server,
          frame: FakeFrame(),
          web: FakePageWeb(),
        );
      }

      /// Turns the wheel over Files' code to its foot, and clicks its line
      /// reading [text].
      Future<void> clickLineAtFoot(WidgetTester tester, String text) async {
        await turnWheel(tester, tester.getCenter(filesCode), 10000);
        await letPageSettle(tester);
        await tester.tap(filesLineText(text).hitTestable());
        await tester.pump();
      }

      testWidgets(
        "when herdr's Code shows its Files, herdr-optimizer is picked, docs, notes, manual.txt and its line 180 are clicked, Reopen is clicked and the app it starts comes up, "
        "then herdr's Files read herdr-optimizer's manual.txt with its line 180 in view and in front of you, docs open in the tree (A278).",
        (tester) async {
          await startIt(tester);
          await openCode(tester);
          await showFiles(tester);
          await pickWorktree(tester, 'herdr-optimizer');
          await openInTree(tester, ['docs']);
          await openInTree(tester, ['notes', 'manual.txt']);
          await clickLineAtFoot(tester, 'Optimizer manual line 180');

          await reopenOn(tester, backend);

          expect(
            (
              picker: tester.widget<HeaderChip>(worktreeChip).label,
              inView: filesLineText(
                'Optimizer manual line 180',
              ).hitTestable().evaluate().length,
              line: containerOf(tester)
                  .read(
                    filesPlaceProvider((
                      project: Projects.herdr.id,
                      chat: null,
                    )),
                  )
                  .line,
              docs: treeRow('OPTIMIZER.md').evaluate().length,
            ),
            (
              picker: 'herdr-optimizer · measure-tokens',
              inView: 1,
              line: 180,
              docs: 1,
            ),
          );
        },
      );

      testWidgets(
        "when Optimizer's Code door shows its Files, on herdr-optimizer, docs, notes, manual.txt and its line 180 are clicked, Reopen is clicked and the app it starts comes up, "
        "then Optimizer's door reads herdr-optimizer's manual.txt with its line 180 in view and in front of you, docs open in the tree (A278).",
        (tester) async {
          await startIt(tester);
          await openCodeDoor(tester, CodeWork.optimizer.id);
          await showDoorsFiles(tester);
          await openInTree(tester, ['docs']);
          await openInTree(tester, ['notes', 'manual.txt']);
          await clickLineAtFoot(tester, 'Optimizer manual line 180');

          await reopenOn(tester, backend);

          expect(
            (
              inView: filesLineText(
                'Optimizer manual line 180',
              ).hitTestable().evaluate().length,
              line: containerOf(tester)
                  .read(
                    filesPlaceProvider((
                      project: Projects.herdr.id,
                      chat: CodeWork.optimizer.id,
                    )),
                  )
                  .line,
              docs: treeRow('OPTIMIZER.md').evaluate().length,
            ),
            (inView: 1, line: 180, docs: 1),
          );
        },
      );

      testWidgets(
        "when herdr's Code shows its Files, herdr-optimizer is picked and notes and manual.txt clicked, Reopen is clicked and the app it starts comes up on herdr's files without herdr-optimizer's manual.txt, "
        "then herdr's Files read herdr-optimizer with no file open, and nothing says a file couldn't be read (A278).",
        (tester) async {
          await startIt(tester);
          await openCode(tester);
          await showFiles(tester);
          await pickWorktree(tester, 'herdr-optimizer');
          await openInTree(tester, ['notes', 'manual.txt']);
          backend.tellFileGone(CodeFiles.optimizer, 'notes/manual.txt');

          await reopenOn(tester, backend);

          expect(
            (
              picker: tester.widget<HeaderChip>(worktreeChip).label,
              file: filesCode.evaluate().length,
              failed: find.textContaining("Couldn't read").evaluate().length,
            ),
            (picker: 'herdr-optimizer · measure-tokens', file: 0, failed: 0),
          );
        },
      );

      testWidgets(
        "when herdr's Code shows its Files, herdr-optimizer is picked and notes and manual.txt clicked, Reopen is clicked and the app it starts comes up on herdr's files without herdr-optimizer's manual.txt, herdr-optimizer's tree still on its way, "
        "then no file is open, and nothing says a file couldn't be read (A278).",
        (tester) async {
          final tree = Completer<void>();
          addTearDown(tree.complete);
          await startIt(tester);
          await openCode(tester);
          await showFiles(tester);
          await pickWorktree(tester, 'herdr-optimizer');
          await openInTree(tester, ['notes', 'manual.txt']);
          backend.tellFileGone(CodeFiles.optimizer, 'notes/manual.txt');
          backend.filesTreesHeld[CodeFiles.optimizer] = tree.future;

          await reopenOn(tester, backend);

          expect(
            (
              file: filesCode.evaluate().length,
              failed: find.textContaining("Couldn't read").evaluate().length,
            ),
            (file: 0, failed: 0),
          );
        },
      );

      testWidgets(
        "when herdr's Code shows its Files, herdr-optimizer is picked and notes and manual.txt clicked, Reopen is clicked, the app it starts comes up on herdr's files still listing herdr-optimizer's manual.txt, its read slow, and the listing drops it before its read ends, "
        "then herdr's Files read herdr-optimizer with no file open, and nothing says a file couldn't be read (A278).",
        (tester) async {
          final read = Completer<void>();
          await startIt(tester);
          await openCode(tester);
          await showFiles(tester);
          await pickWorktree(tester, 'herdr-optimizer');
          await openInTree(tester, ['notes', 'manual.txt']);
          backend.filesHeld[(CodeFiles.optimizer, 'notes/manual.txt')] =
              read.future;

          await reopenOn(tester, backend);
          backend.tellFileGone(CodeFiles.optimizer, 'notes/manual.txt');
          await letPageSettle(tester);
          read.complete();
          await letPageSettle(tester);

          expect(
            (
              picker: tester.widget<HeaderChip>(worktreeChip).label,
              file: filesCode.evaluate().length,
              failed: find.textContaining("Couldn't read").evaluate().length,
            ),
            (picker: 'herdr-optimizer · measure-tokens', file: 0, failed: 0),
          );
        },
      );

      testWidgets(
        "when herdr's Code shows its Files, herdr-optimizer is picked and notes and manual.txt clicked, Reopen is clicked, the app it starts comes up on herdr's files without herdr-optimizer's manual.txt, herdr-optimizer's tree still on its way, herdr is picked, notes and its own manual.txt clicked, and herdr-optimizer's tree comes, "
        "then herdr's manual.txt stays open (A278).",
        (tester) async {
          final tree = Completer<void>();
          await startIt(tester);
          await openCode(tester);
          await showFiles(tester);
          await pickWorktree(tester, 'herdr-optimizer');
          await openInTree(tester, ['notes', 'manual.txt']);
          backend.tellFileGone(CodeFiles.optimizer, 'notes/manual.txt');
          backend.filesTreesHeld[CodeFiles.optimizer] = tree.future;

          await reopenOn(tester, backend);
          await pickWorktree(tester, 'herdr');
          await openInTree(tester, ['notes', 'manual.txt']);
          tree.complete();
          await letPageSettle(tester);

          expect(filesLineText('herdr manual'), findsOneWidget);
        },
      );
    },
  );
}
