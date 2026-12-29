import 'dart:async';

import 'package:flutter/foundation.dart' show TargetPlatform;
import 'package:flutter/rendering.dart' show RenderParagraph;
import 'package:flutter/gestures.dart' show PointerDeviceKind;
import 'package:flutter/services.dart' show LogicalKeyboardKey;
import 'package:flutter/widgets.dart' show RichText;
import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_flutter/src/backend/fake_backend.dart';
import 'package:ruddr_flutter/src/model/named_file.dart';
import 'package:ruddr_flutter/src/model/thread.dart';
import 'package:ruddr_flutter/src/shell/decision_view.dart'
    show BackButtonGhost;
import 'package:ruddr_flutter/src/shell/files_view.dart' show FilesCode;
import 'package:ruddr_flutter/src/shell/info_run.dart' show FileName;
import 'package:ruddr_flutter/src/shell/mentions.dart' show FileChip;
import 'package:ruddr_flutter/src/shell/message_text.dart' show MessageText;
import 'package:ruddr_flutter/src/shell/side_panel.dart' show SidePanelView;
import 'package:url_launcher/url_launcher.dart' show LaunchMode;

import '../support/app.dart';
import '../support/code_cursor.dart' show caretIn, clickWord, numbersInInk;
import '../support/files_fixtures.dart';
import '../support/keys.dart';
import '../support/links.dart';
import '../support/motion.dart';
import '../support/named_files.dart';
import '../support/pages.dart';
import '../support/selection.dart' show clickAt, inBar, rightClick;
import '../support/semantics.dart';
import '../support/threads.dart' show replyCard;
import '../support/work_fixtures.dart';
import 'chat_threads_test.dart' show fieldIn;
import 'code_door_test.dart' show inPanel, openCodeDoor, showDoorsFiles;
import 'files_tree_fold_test.dart' show hcFolders, treeButton;
import 'team_lines_test.dart' show clipboardOf;

// The files an agent names in its words (A529; design page 127's `#desk`):
// each is a chip of its icon and its name, as the server tells it, and opens
// beside the chat, the cursor on its line (L723); its ‹ goes back to the
// file before it, then to what the panel showed.

/// Opens Design pages on the desktop, on [backend].
Future<void> showDesignPages(
  WidgetTester tester,
  FakeBackend backend, {
  OpenedLinks? links,
}) async {
  await startOnKestrel(
    tester,
    backend,
    frame: FakeFrame(),
    overrides: [?links?.override],
  );
  await showChat(tester, NamedFilesPage.chat);
  await letPageSettle(tester);
}

/// Clicks the file's chip that reads [words], and lets what it opens settle.
Future<void> openNamed(WidgetTester tester, String words) async {
  await clickFileChip(tester, words);
  await letPageSettle(tester);
}

/// The same with the mouse, whose press takes the keys from the box you
/// write in, as on a desktop.
Future<void> openNamedByMouse(WidgetTester tester, String words) async {
  await tester.tapAt(
    wordsAt(tester, words).center,
    kind: PointerDeviceKind.mouse,
  );
  await letPageSettle(tester);
}

/// The run's line of the file named [name].
Finder runsFile(String name) => find.byWidgetPredicate(
  (widget) => widget is FileName && widget.name == name,
);

/// The path of the file the panel shows; null for none.
String? fileShown(WidgetTester tester) =>
    find.byType(FilesCode).evaluate().isEmpty
    ? null
    : tester.widget<FilesCode>(find.byType(FilesCode)).path;

/// What the ‹ of the file shown says.
String backSays(WidgetTester tester) => tester
    .widget<BackButtonGhost>(inFilesCode(find.byType(BackButtonGhost)))
    .label;

/// Clicks the ‹ of the file shown, and lets what it moves settle.
Future<void> goBack(WidgetTester tester) async {
  await tester.tap(inFilesCode(find.byType(BackButtonGhost)));
  await letPageSettle(tester);
}

/// Picks the file named [name] in the tree of the file shown, whose folder
/// is open there.
Future<void> pickInTree(WidgetTester tester, String name) async {
  await tester.tap(inPanel(treeButton));
  await letPageSettle(tester);
  await openInTree(tester, [name]);
}

void main() {
  readsSemantics();

  group(
    "Given an answer of Design pages' that names socket_path.dart at its line 9, gateway.dart, a report and a log by a link's words, and XDG_RUNTIME_DIR, which is no file,",
    () {
      late FakeBackend backend;

      setUp(() => backend = NamedFilesPage.backend());

      testWidgets(
        'when Design pages shows, '
        "then each file is a chip of its icon and its name (small-r6/p1 B), a path's and a link's words giving way to it, and XDG_RUNTIME_DIR is none.",
        (tester) async {
          await showDesignPages(tester, backend);

          expect(chipsShown(tester), [
            (icon: CodeFiles.socketPath, name: 'socket_path.dart:9'),
            (icon: CodeFiles.gateway, name: 'gateway.dart'),
            (icon: NamedFilesPage.report, name: 'mac-start.md'),
            (icon: NamedFilesPage.log, name: 'mac.log'),
          ]);
        },
      );

      testWidgets('when the mouse rests on socket_path.dart:9, '
          'then its tip says its path, its line and Click to open.', (
        tester,
      ) async {
        await showDesignPages(tester, backend);

        await restOnWords(tester, 'socket_path.dart:9');

        expect(
          find.text(
            '${CodeFiles.socketPath}:9\nClick to open',
            findRichText: true,
          ),
          findsOneWidget,
        );
      });

      testWidgets('when socket_path.dart:9 is clicked, '
          'then socket_path.dart shows beside the chat.', (tester) async {
        await showDesignPages(tester, backend);

        await openNamed(tester, 'socket_path.dart:9');

        expect(fileShown(tester), CodeFiles.socketPath);
        expect(
          tester.getRect(filesCode).left,
          greaterThan(wordsAt(tester, 'keeps the').right),
        );
      });

      testWidgets('when socket_path.dart:9 is clicked, '
          'then the cursor stands at the start of its line 9 (L723).', (
        tester,
      ) async {
        await showDesignPages(tester, backend);

        await openNamedByMouse(tester, 'socket_path.dart:9');

        expect(caretIn(tester, filesCode), (
          line: '    throw StateError(',
          offset: 0,
        ));
      });

      testWidgets('when socket_path.dart:9 is clicked, '
          "then its line 9's number alone is in ink (L723).", (tester) async {
        await showDesignPages(tester, backend);

        await openNamedByMouse(tester, 'socket_path.dart:9');

        expect(numbersInInk(tester, filesCode), ['9']);
      });

      testWidgets(
        'when socket_path.dart:9 is clicked, a line of it is clicked, and socket_path.dart:9 is clicked again, '
        'then the cursor stands at the start of its line 9 again (L723).',
        (tester) async {
          await showDesignPages(tester, backend);
          await openNamedByMouse(tester, 'socket_path.dart:9');
          await clickWord(
            tester,
            filesCode,
            '  if (runtime == null || runtime.isEmpty) {',
            'runtime',
          );

          await openNamedByMouse(tester, 'socket_path.dart:9');

          expect(caretIn(tester, filesCode), (
            line: '    throw StateError(',
            offset: 0,
          ));
        },
      );

      testWidgets("when mac.log, a link's chip, is clicked, "
          'then the log shows beside the chat.', (tester) async {
        await showDesignPages(tester, backend);

        await openNamed(tester, 'mac.log');

        expect(fileShown(tester), NamedFilesPage.log);
      });

      testWidgets(
        'when socket_path.dart:9 is clicked and then gateway.dart, '
        'then gateway.dart shows in its place, its ‹ saying Back to socket_path.dart.',
        (tester) async {
          await showDesignPages(tester, backend);

          await openNamed(tester, 'socket_path.dart:9');
          await openNamed(tester, 'gateway.dart');

          expect(
            (shown: fileShown(tester), back: backSays(tester)),
            (shown: CodeFiles.gateway, back: 'Back to socket_path.dart'),
          );
        },
      );

      testWidgets(
        'when two files are opened one after the other and ‹ is clicked, '
        'then the first shows again, its ‹ saying Back to Design pages.',
        (tester) async {
          await showDesignPages(tester, backend);
          await openNamed(tester, 'socket_path.dart:9');
          await openNamed(tester, 'gateway.dart');

          await goBack(tester);

          expect(
            (shown: fileShown(tester), back: backSays(tester)),
            (shown: CodeFiles.socketPath, back: 'Back to Design pages'),
          );
        },
      );

      testWidgets(
        'when socket_path.dart:9, gateway.dart and socket_path.dart:9 again are clicked, then ‹, '
        "then gateway.dart shows, its ‹ saying Back to Design pages, socket_path.dart no longer under it.",
        (tester) async {
          await showDesignPages(tester, backend);
          await openNamed(tester, 'socket_path.dart:9');
          await openNamed(tester, 'gateway.dart');
          await openNamed(tester, 'socket_path.dart:9');

          await goBack(tester);

          expect(
            (shown: fileShown(tester), back: backSays(tester)),
            (shown: CodeFiles.gateway, back: 'Back to Design pages'),
          );
        },
      );

      testWidgets('when a file is opened and ‹ is clicked, '
          'then the panel closes.', (tester) async {
        await showDesignPages(tester, backend);
        await openNamed(tester, 'gateway.dart');

        await goBack(tester);

        expect(find.byType(SidePanelView), findsNothing);
      });

      testWidgets('when a file is opened and Escape is pressed, '
          'then the panel closes.', (tester) async {
        await showDesignPages(tester, backend);
        await openNamed(tester, 'gateway.dart');

        await tester.sendKeyEvent(LogicalKeyboardKey.escape);
        await letPageSettle(tester);

        expect(find.byType(SidePanelView), findsNothing);
      });

      testWidgets(
        "when connection.dart is open in the chat's own Files and gateway.dart is clicked, then ‹, "
        'then connection.dart shows again.',
        (tester) async {
          await showDesignPages(tester, backend);
          await openCodeDoor(tester, NamedFilesPage.chat);
          await showDoorsFiles(tester);
          await openInTree(tester, [...hcFolders, 'connection.dart']);
          await openNamed(tester, 'gateway.dart');

          await goBack(tester);

          expect(fileShown(tester), 'ruddr_server/lib/src/hc/connection.dart');
        },
      );

      testWidgets(
        'when gateway.dart is clicked with the chat work open in the panel, '
        'then its ‹ says Back to Code.',
        (tester) async {
          await showDesignPages(tester, backend);
          await openCodeDoor(tester, NamedFilesPage.chat);

          await openNamed(tester, 'gateway.dart');

          expect(backSays(tester), 'Back to Code');
        },
      );

      testWidgets(
        'when socket_path.dart:9 is opened and Open in VS Code is pressed over it, '
        'then VS Code opens it at line 9.',
        (tester) async {
          final links = OpenedLinks();
          await showDesignPages(tester, backend, links: links);
          await openNamed(tester, 'socket_path.dart:9');

          await tester.tap(inPanel(find.bySemanticsLabel('Open in VS Code')));
          await letPageSettle(tester);

          expect(links.opened, [
            (
              Uri.parse(
                'vscode://file${CodeFiles.kestrel}/${CodeFiles.socketPath}:9',
              ),
              LaunchMode.externalApplication,
            ),
          ]);
        },
      );

      testWidgets(
        'when a drag selects from the words before mac-start.md to those after mac.log and Ctrl+C is pressed, '
        'then the words are copied as the agent wrote them.',
        (tester) async {
          await showDesignPages(tester, backend);
          final copied = clipboardOf(tester);

          await dragAcross(tester, 'printed is in', 'beside it');
          await pressKey(tester, LogicalKeyboardKey.keyC, ctrl: true);
          await tester.pump();

          expect(copied, [
            'printed is in ${NamedFilesPage.report}, and the full log beside it',
          ]);
        },
      );

      testWidgets(
        'when printed, a word beside the chips of mac-start.md and mac.log, is clicked three times and Ctrl+C is pressed, '
        'then its whole paragraph is copied as the agent wrote it.',
        (tester) async {
          await showDesignPages(tester, backend);
          final copied = clipboardOf(tester);

          await clickAt(tester, wordsAt(tester, 'printed').center, times: 3);
          await pressKey(tester, LogicalKeyboardKey.keyC, ctrl: true);
          await tester.pump();

          expect(copied, [
            'What each start printed is in ${NamedFilesPage.report}, and the full log beside it.\n',
          ]);
        },
      );

      testWidgets(
        'when printed is clicked three times and a thread is started from the bar that comes, '
        'then the thread is on its whole paragraph as the agent wrote it.',
        variant: const TargetPlatformVariant({TargetPlatform.windows}),
        (tester) async {
          await showDesignPages(tester, backend);

          await clickAt(tester, wordsAt(tester, 'printed').center, times: 3);
          await settle(tester);
          await tester.tap(inBar('Start a thread'));
          await settle(tester);
          await tester.enterText(fieldIn(replyCard), 'Which start was it?');
          await ctrlEnter(tester);
          await settle(tester);

          expect(
            backend.threadsOf(NamedFilesPage.chat).last.words?.text,
            'What each start printed is in ${NamedFilesPage.report}, and the full log beside it.',
          );
        },
      );

      testWidgets(
        'when printed is clicked once and Ctrl+A and Ctrl+C are pressed, '
        'then the answer is copied whole as the agent wrote it.',
        (tester) async {
          await showDesignPages(tester, backend);
          final copied = clipboardOf(tester);

          await clickAt(tester, wordsAt(tester, 'printed').center, times: 1);
          await pressKey(tester, LogicalKeyboardKey.keyA, ctrl: true);
          await pressKey(tester, LogicalKeyboardKey.keyC, ctrl: true);
          await tester.pump();

          // The thread around it is copied too.
          expect(
            copied.single,
            contains(
              "A Mac has no XDG_RUNTIME_DIR, so the socket's path throws at "
              'socket_path.dart:9. gateway.dart keeps the error, and nothing '
              'shows it.\n'
              'What each start printed is in ${NamedFilesPage.report}, and the '
              'full log beside it.\n',
            ),
          );
        },
      );

      testWidgets(
        'when a drag selects from gateway.dart to the words after it and Ctrl+C is pressed, '
        'then the words are copied as written, and no file opens.',
        (tester) async {
          await showDesignPages(tester, backend);
          final copied = clipboardOf(tester);

          await dragAcross(tester, 'gateway.dart', 'keeps');
          await pressKey(tester, LogicalKeyboardKey.keyC, ctrl: true);
          await tester.pump();

          expect(copied, ['gateway.dart keeps']);
          expect(fileShown(tester), isNull);
        },
      );
    },
  );

  group(
    "Given gateway.dart opened from an answer of Design pages' that names socket_path.dart, gateway.dart and a log, and socket_path.dart then picked in the panel's tree,",
    () {
      late FakeBackend backend;

      setUp(() => backend = NamedFilesPage.backend());

      /// Shows Design pages with gateway.dart opened from its answer, and
      /// socket_path.dart picked in its tree.
      Future<void> showPicked(WidgetTester tester) async {
        await showDesignPages(tester, backend);
        await openNamed(tester, 'gateway.dart');
        await pickInTree(tester, 'socket_path.dart');
      }

      testWidgets('when gateway.dart is clicked again, '
          'then it shows, its ‹ saying Back to socket_path.dart.', (
        tester,
      ) async {
        await showPicked(tester);
        final picked = fileShown(tester);

        await openNamed(tester, 'gateway.dart');

        expect(
          (picked: picked, shown: fileShown(tester), back: backSays(tester)),
          (
            picked: CodeFiles.socketPath,
            shown: CodeFiles.gateway,
            back: 'Back to socket_path.dart',
          ),
        );
      });

      testWidgets(
        'when gateway.dart is clicked again and then its ‹, '
        'then socket_path.dart shows again, its ‹ saying Back to Design pages.',
        (tester) async {
          await showPicked(tester);
          await openNamed(tester, 'gateway.dart');

          await goBack(tester);

          expect(
            (shown: fileShown(tester), back: backSays(tester)),
            (shown: CodeFiles.socketPath, back: 'Back to Design pages'),
          );
        },
      );

      testWidgets('when gateway.dart is clicked again and then mac.log, '
          'then the log shows, its ‹ saying Back to gateway.dart.', (
        tester,
      ) async {
        await showPicked(tester);
        await openNamed(tester, 'gateway.dart');

        await openNamed(tester, 'mac.log');

        expect(
          (shown: fileShown(tester), back: backSays(tester)),
          (shown: NamedFilesPage.log, back: 'Back to gateway.dart'),
        );
      });

      testWidgets(
        'when mac.log is clicked, then socket_path.dart:9, then ‹, '
        'then the log shows, its ‹ saying Back to Design pages, socket_path.dart no longer under it.',
        (tester) async {
          await showPicked(tester);
          await openNamed(tester, 'mac.log');
          await openNamed(tester, 'socket_path.dart:9');

          await goBack(tester);

          expect(
            (shown: fileShown(tester), back: backSays(tester)),
            (shown: NamedFilesPage.log, back: 'Back to Design pages'),
          );
        },
      );

      testWidgets(
        'when mac.log is clicked and socket_path.dart picked in its tree too, '
        'then its ‹ says Back to Design pages, past the one it shows already.',
        (tester) async {
          await showPicked(tester);
          await openNamed(tester, 'mac.log');

          await pickInTree(tester, 'socket_path.dart');

          expect(
            (shown: fileShown(tester), back: backSays(tester)),
            (shown: CodeFiles.socketPath, back: 'Back to Design pages'),
          );
        },
      );
    },
  );

  testWidgets(
    "Given an answer of Design pages' that names lines 9 to 12 of socket_path.dart, "
    'when socket_path.dart:9-12 is clicked, '
    'then the cursor stands at the start of its line 9, the first of them (L723).',
    (tester) async {
      await showDesignPages(
        tester,
        NamedFilesPage.backend(
          items: [NamedFilesPage.range],
          named: NamedFilesPage.rangeNamed,
        ),
      );

      await openNamedByMouse(tester, 'socket_path.dart:9-12');

      expect(caretIn(tester, filesCode), (
        line: '    throw StateError(',
        offset: 0,
      ));
    },
  );

  group('Given an answer on its way that names gateway.dart, a chip already,', () {
    late FakeBackend backend;

    /// The answer as its agent wrote [text] of it.
    AgentMessage written(String text) => AgentMessage(
      id: 'written',
      at: DateTime(2026, 11, 6, 15, 32),
      messageId: 'written',
      text: text,
    );

    setUp(
      () => backend = NamedFilesPage.backend(
        items: [written('`gateway.dart` keeps the error.')],
      ),
    );

    testWidgets(
      'when its words change to name socket_path.dart:9 before gateway.dart, '
      'then the server is asked of socket_path.dart:9 alone.',
      (tester) async {
        await showDesignPages(tester, backend);
        final before = backend.filesNamedAsked.length;

        backend.write(NamedFilesPage.chat, [
          written(
            'It throws at `socket_path.dart:9`, and `gateway.dart` keeps the error.',
          ),
        ]);
        await letPageSettle(tester);

        expect(
          [
            for (final (_, texts) in backend.filesNamedAsked.skip(before))
              texts,
          ],
          [
            [
              ['socket_path.dart:9'],
            ],
          ],
        );
      },
    );

    testWidgets(
      'when its words change to name socket_path.dart:9 before gateway.dart, '
      'then each is its chip, in their order.',
      (tester) async {
        await showDesignPages(tester, backend);

        backend.write(NamedFilesPage.chat, [
          written(
            'It throws at `socket_path.dart:9`, and `gateway.dart` keeps the error.',
          ),
        ]);
        await letPageSettle(tester);

        expect(
          [for (final chip in chipsShown(tester)) chip.name],
          ['socket_path.dart:9', 'gateway.dart'],
        );
      },
    );

    testWidgets('when its words change to name no file, '
        'then no chip stands.', (tester) async {
      await showDesignPages(tester, backend);

      backend.write(NamedFilesPage.chat, [
        written('The error is kept, and nothing shows it.'),
      ]);
      await letPageSettle(tester);

      expect(chipsShown(tester), isEmpty);
    });
  });

  group(
    'Given an answer that names socket_path.dart, three files having that name,',
    () {
      late FakeBackend backend;

      setUp(
        () => backend = NamedFilesPage.backend(
          named: {
            'socket_path.dart:9': NamedFile(
              [
                NamedFilesPage.file('ruddr_server/lib/src/hc/socket_path.dart'),
                NamedFilesPage.file(
                  'ruddr_server/lib/src/machine/socket_path.dart',
                ),
                NamedFilesPage.file('ruddr_server/test/hc/socket_path.dart'),
              ],
              first: 9,
              last: 9,
            ),
          },
        ),
      );

      testWidgets('when it is clicked, '
          'then its menu lists each by what tells it apart.', (tester) async {
        await showDesignPages(tester, backend);

        await openNamed(tester, 'socket_path.dart:9');

        expect(menuItems(tester), [
          'hc/socket_path.dart',
          'machine/socket_path.dart',
          'test/hc/socket_path.dart',
        ]);
      });

      testWidgets('when it is clicked and hc/socket_path.dart is picked, '
          'then that file shows beside the chat.', (tester) async {
        await showDesignPages(tester, backend);
        await openNamed(tester, 'socket_path.dart:9');

        await tester.tap(find.text('hc/socket_path.dart'));
        await letPageSettle(tester);

        expect(fileShown(tester), CodeFiles.socketPath);
      });
    },
  );

  group(
    "Given a run of Design pages' that read gateway.dart in kestrel and notes.txt outside your projects,",
    () {
      const gateway = '${CodeFiles.kestrel}/${CodeFiles.gateway}';
      late FakeBackend backend;

      ToolCall read(String id, String path) => ToolCall(
        id: id,
        at: DateTime(2026, 11, 6, 15, 31),
        name: 'Read',
        summary: path,
        files: [path],
      );

      /// Shows Design pages with its run open.
      Future<void> openRun(WidgetTester tester) async {
        await showDesignPages(tester, backend);
        await tester.tap(runsFile('notes.txt'));
        await letPageSettle(tester);
      }

      setUp(
        () => backend = NamedFilesPage.backend(
          items: [
            NamedFilesPage.asked,
            read('read-1', gateway),
            read('read-2', '/tmp/notes.txt'),
            NamedFilesPage.answered,
          ],
          named: {
            gateway: NamedFile([NamedFilesPage.file(CodeFiles.gateway)]),
          },
        ),
      );

      testWidgets("when the run is opened and gateway.dart's line is clicked, "
          'then gateway.dart shows beside the chat, its path not copied.', (
        tester,
      ) async {
        await openRun(tester);
        final copied = clipboardOf(tester);

        await tester.tap(runsFile('gateway.dart'));
        await letPageSettle(tester);

        expect(fileShown(tester), CodeFiles.gateway);
        expect(copied, isEmpty);
      });

      testWidgets(
        "when the run is opened, gateway.dart's line right-clicked and Copy path picked, "
        'then its whole path is copied.',
        (tester) async {
          await openRun(tester);
          final copied = clipboardOf(tester);

          await rightClick(tester, runsFile('gateway.dart'));
          await tester.tap(find.text('Copy path'));
          await letPageSettle(tester);

          expect(copied, [gateway]);
        },
      );

      testWidgets("when the run is opened and notes.txt's line is clicked, "
          'then its path is copied, as before, and no file opens.', (
        tester,
      ) async {
        await openRun(tester);
        final copied = clipboardOf(tester);

        await tester.tap(runsFile('notes.txt').last);
        await letPageSettle(tester);

        expect(copied, ['/tmp/notes.txt']);
        expect(fileShown(tester), isNull);
      });
    },
  );

  testWidgets(
    'Given an answer whose table names gateway.dart in its second column, '
    'when gateway.dart is clicked, '
    'then it shows beside the chat.',
    (tester) async {
      await showDesignPages(
        tester,
        NamedFilesPage.backend(
          items: [
            AgentMessage(
              id: 'table',
              at: DateTime(2026, 11, 6, 15, 32),
              messageId: 'table',
              text:
                  '| What | Where |\n'
                  '|---|---|\n'
                  '| It keeps the error | `gateway.dart` |',
            ),
          ],
        ),
      );

      await openNamed(tester, 'gateway.dart');

      expect(fileShown(tester), CodeFiles.gateway);
    },
  );

  testWidgets(
    'Given an answer that names two files one after the other, the name of each longer than half a line, '
    'when it shows, '
    'then the second chip stands whole on the line under the first.',
    (tester) async {
      final backend = naming([
        '${'tide_' * 12}a.dart',
        '${'tide_' * 12}b.dart',
      ]);

      await showDesignPages(tester, backend);

      final [first, second] = [
        for (final chip in find.byType(FileChip).evaluate())
          tester.getRect(find.byWidget(chip.widget)),
      ];
      expect(second.center.dy, greaterThan(first.bottom));
      expect(
        (left: second.left, size: second.size),
        (left: first.left, size: first.size),
      );
    },
  );

  testWidgets(
    'Given an answer that names a file whose name is longer than a line, '
    'when it shows, '
    "then its chip is cut with … at the line's end.",
    (tester) async {
      final backend = naming(['${'tide_' * 32}a.dart']);

      await showDesignPages(tester, backend);

      final name = tester.renderObject<RenderParagraph>(
        find.descendant(
          of: find.byType(FileChip),
          matching: find.byType(RichText),
        ),
      );
      expect(name.didExceedMaxLines, isTrue);
      expect(
        tester.getRect(find.byType(FileChip)).right,
        lessThan(tester.getRect(find.byType(MessageText)).right + 1),
      );
    },
  );

  testWidgets(
    'Given a thread of 200 answers, each naming a file of its own, '
    'when its chat opens at its foot, '
    "then the server is asked of the last answer's file, and not of the first's.",
    (tester) async {
      final backend = NamedFilesPage.backend(
        items: [
          for (var at = 0; at < 200; at++)
            AgentMessage(
              id: 'long-$at',
              at: DateTime(2026, 11, 6, 9, at),
              messageId: 'long-$at',
              text: 'It is in `step_$at.dart`.\n\nNothing else changed.',
            ),
        ],
      );

      await showDesignPages(tester, backend);

      final asked = {
        for (final (_, texts) in backend.filesNamedAsked)
          for (final words in texts) ...words,
      };
      expect(
        (
          last: asked.contains('step_199.dart'),
          first: asked.contains('step_0.dart'),
        ),
        (last: true, first: false),
      );
    },
  );

  group(
    'Given an answer that names gateway.dart, the server slow to tell,',
    () {
      late FakeBackend backend;
      late Completer<void> tells;

      setUp(() {
        tells = Completer.sync();
        backend = NamedFilesPage.backend()..filesNamedAfter = tells.future;
      });

      testWidgets('when gateway.dart is clicked before the server tells, '
          'then no file opens.', (tester) async {
        await showDesignPages(tester, backend);

        await openNamed(tester, 'gateway.dart');

        expect(fileShown(tester), isNull);
      });
    },
  );
}
