import 'dart:async';

import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart' show RichText;
import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_flutter/src/backend/fake_backend.dart';
import 'package:ruddr_flutter/src/model/files.dart';
import 'package:ruddr_flutter/src/model/highlight.dart';
import 'package:ruddr_flutter/src/model/review.dart';
import 'package:ruddr_flutter/src/shell/files_state.dart';
import 'package:ruddr_flutter/src/shell/files_view.dart';
import 'package:ruddr_flutter/src/shell/review_code.dart'
    show ReviewPeek, ReviewPeekLine;
import 'package:ruddr_flutter/src/theme/highlight.dart' show codeColorOf;
import 'package:ruddr_flutter/src/theme/palette.dart';

import '../support/code_cursor.dart' show pathSegment;
import '../support/calls.dart' show containerOf;
import '../support/files_fixtures.dart';
import '../support/fixtures.dart';
import '../support/motion.dart' show midMotion, moving;
import '../support/pages.dart';
import '../support/reviews.dart'
    show colourOf, decorationOf, wordIn, wordStyleOf;
import '../support/side_lines.dart' show mouseCursor;
import '../support/system.dart' show setReducedMotion;
import '../support/work_fixtures.dart';
import 'files_test.dart' show restOn, showKestrelFiles;

// Code as an editor shows it (A129; review/p1 A): every file coloured by
// its grammar in its first frame, names in their kinds' colours once its
// language's server reads them, Ctrl+hover showing a name as a link and
// reading its definition ahead, and folders and files at once.

/// kestrel's pubspec.yaml, as the fixtures make it up.
const pubspecPath = 'ruddr_flutter/pubspec.yaml';
const pubspecText = 'name: ruddr_flutter\n# The app.\nversion: 1.0.0+1\n';

/// A Python script of kestrel's, made up: its first line, which defines
/// build, and its second, which returns a string.
const buildPath = 'tool/build.py';
const buildLine = 'def build(name):';
const buildReturn = '    return "x" + name';
const buildText = '$buildLine\n$buildReturn\n';

/// A long Dart file of kestrel's, made up (A134): 7,963 lines, longer than
/// the window's thread colours at once, and its line [n].
const longPath = 'lib/src/long_file.dart';
String longLine(int n) => 'final value$n = $n; // line $n';
final longText = [for (var n = 1; n <= 7963; n++) longLine(n)].join('\n');

/// socket_path.dart's line 5, which reads the socket from the environment.
const socketLine = "  final socket = environment['HC_SOCKET'];";

/// gateway.dart's line 3, which calls hcSocketPath.
const gatewayCall = 'final socket = hcSocketPath(environment);';

/// Where hcSocketPath, called on gateway.dart's line 3, is defined: line 4
/// of socket_path.dart.
final hcSocketPathDefined = {
  (worktree: CodeFiles.kestrel, path: CodeFiles.gateway, line: 3, start: 15): [
    (
      path: CodeFiles.socketPath,
      side: CodeSide.head,
      line: 4,
      start: 7,
      length: 12,
      text: 'String hcSocketPath(Map<String, String> environment) {',
    ),
  ],
};

/// Code's inks in the theme the window draws in.
CodeInks inksOf(WidgetTester tester) =>
    Palette.of(tester.element(filesCode)).codeInks;

/// Opens the file at [path] in kestrel's Files, then pumps frame by frame,
/// no more than a second's, until its line reading [line] is drawn.
Future<void> openUntilDrawn(
  WidgetTester tester,
  String path,
  String line,
) async {
  containerOf(tester)
      .read(
        filesPlaceProvider((project: Projects.kestrel.id, chat: null)).notifier,
      )
      .openFile(path);
  for (var frame = 0; frame < 60; frame++) {
    if (filesLineText(line).evaluate().isNotEmpty) return;
    await tester.pump(const Duration(milliseconds: 16));
  }
}

void main() {
  group(
    "Given kestrel's Files on the desktop, its pubspec.yaml among its files,",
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
              path: pubspecPath,
              full: '${CodeFiles.kestrel}/$pubspecPath',
              size: pubspecText.length,
              text: pubspecText,
              hash: CodeFiles.hashOf(pubspecText),
            ),
          ],
        ),
      );

      testWidgets(
        'when pubspec.yaml opens, '
        "then the first frame that draws it draws its key name in the tags' ink and its value in the values'.",
        (tester) async {
          await showKestrelFiles(tester, backend);

          await openUntilDrawn(tester, pubspecPath, 'name: ruddr_flutter');

          final inks = inksOf(tester);
          expect(
            [
              colourOf(tester, filesLineText('name: ruddr_flutter'), 'name'),
              colourOf(
                tester,
                filesLineText('name: ruddr_flutter'),
                'ruddr_flutter',
              ),
            ],
            [inks.tag, inks.value],
          );
        },
      );
    },
  );

  group(
    "Given kestrel's Files on the desktop, its tool/build.py among its files, which Python's server has read nothing of,",
    () {
      late FakeBackend backend;

      setUp(
        () => backend = CodeFiles.backend(
          chats: CodeWork.chats,
          worktrees: CodeFiles.worktrees,
          files: [
            ...CodeFiles.files,
            CodeFiles.inLanguage('python', buildPath, buildText),
          ],
        ),
      );

      testWidgets(
        'when tool/build.py opens, '
        "then the first frame that draws it draws its def in the keywords' ink and its string in the strings', as a Dart file's grammar colours it.",
        (tester) async {
          await showKestrelFiles(tester, backend);

          await openUntilDrawn(tester, buildPath, buildLine);

          final inks = inksOf(tester);
          expect(
            [
              colourOf(tester, filesLineText(buildLine), 'def'),
              colourOf(tester, filesLineText(buildReturn), '"x"'),
            ],
            [inks.keyword, inks.string],
          );
        },
      );
    },
  );

  group(
    "Given kestrel's Files on the desktop, Dart's server reading socket_path.dart's line 5, socket a variable and environment a parameter,",
    () {
      late FakeBackend backend;

      setUp(
        () => backend = CodeFiles.backend(
          chats: CodeWork.chats,
          worktrees: CodeFiles.worktrees,
          files: CodeFiles.files,
          tokens: {
            (CodeFiles.kestrel, CodeFiles.socketPath): {
              ...CodeFiles.socketPathTokens,
              5: const [
                CodeToken(2, 5, CodeKind.keyword),
                CodeToken(8, 6, CodeKind.variable),
                CodeToken(17, 11, CodeKind.parameter),
              ],
            },
          },
        ),
      );

      testWidgets(
        "when socket_path.dart opens and Dart's server's tokens come, "
        "then line 5 draws socket and environment in the variables' ink, and line 4 hcSocketPath in the functions' and String in the types'.",
        (tester) async {
          await showKestrelFiles(tester, backend);

          await openFileInFiles(tester, CodeFiles.socketPath);

          const line4 =
              'String hcSocketPath(Map<String, String> environment) {';
          final inks = inksOf(tester);
          expect(
            [
              colourOf(tester, filesLineText(socketLine), 'socket'),
              colourOf(tester, filesLineText(socketLine), 'environment'),
              colourOf(tester, filesLineText(line4), 'hcSocketPath'),
              colourOf(tester, filesLineText(line4), 'String'),
            ],
            [inks.variable, inks.variable, inks.function, inks.type],
          );
        },
      );
    },
  );

  group(
    "Given kestrel's Files on the desktop, Dart's server still reading socket_path.dart,",
    () {
      late FakeBackend backend;

      setUp(() {
        backend = CodeFiles.backend(
          chats: CodeWork.chats,
          worktrees: CodeFiles.worktrees,
          files: CodeFiles.files,
        );
        backend.filesTokensHeld[(CodeFiles.kestrel, CodeFiles.socketPath)] =
            Completer<void>().future;
      });

      testWidgets(
        'when socket_path.dart opens, '
        "then line 5 draws its keyword final in the keywords' ink as Dart's grammar reads it, and environment in code's own ink.",
        (tester) async {
          await showKestrelFiles(tester, backend);

          await openFileInFiles(tester, CodeFiles.socketPath);

          final inks = inksOf(tester);
          expect(
            [
              colourOf(tester, filesLineText(socketLine), 'final'),
              colourOf(tester, filesLineText(socketLine), 'environment'),
            ],
            [inks.keyword, inks.ink],
          );
        },
      );
    },
  );

  group(
    "Given kestrel's Files on the desktop, where hcSocketPath, called in gateway.dart, is defined in socket_path.dart,",
    () {
      late FakeBackend backend;

      setUp(
        () => backend = CodeFiles.backend(
          chats: CodeWork.chats,
          worktrees: CodeFiles.worktrees,
          files: CodeFiles.files,
          definitions: hcSocketPathDefined,
        ),
      );

      testWidgets(
        'when gateway.dart opens, the pointer rests on hcSocketPath and Ctrl goes down, '
        "then hcSocketPath is underlined in the link's ink.",
        (tester) async {
          await showKestrelFiles(tester, backend);
          await openFileInFiles(tester, CodeFiles.gateway);
          final mouse = await restOn(tester, gatewayCall, 'hcSocketPath');
          addTearDown(mouse.removePointer);

          await tester.sendKeyDownEvent(LogicalKeyboardKey.controlLeft);
          await letPageSettle(tester);

          expect(
            (
              decoration: decorationOf(
                tester,
                filesLineText(gatewayCall),
                'hcSocketPath',
              ),
              colour: colourOf(
                tester,
                filesLineText(gatewayCall),
                'hcSocketPath',
              ),
            ),
            (decoration: TextDecoration.underline, colour: inksOf(tester).link),
          );
          await tester.sendKeyUpEvent(LogicalKeyboardKey.controlLeft);
        },
      );

      testWidgets(
        'when gateway.dart opens, the pointer rests on hcSocketPath and Ctrl goes down, '
        "then midway through its motion hcSocketPath's colour is neither the functions' ink any more nor the link's yet.",
        (tester) async {
          await showKestrelFiles(tester, backend);
          await openFileInFiles(tester, CodeFiles.gateway);
          final mouse = await restOn(tester, gatewayCall, 'hcSocketPath');
          addTearDown(mouse.removePointer);

          await tester.sendKeyDownEvent(LogicalKeyboardKey.controlLeft);
          await tester.pump();
          await tester.pump(midMotion);

          final inks = inksOf(tester);
          expect(
            colourOf(tester, filesLineText(gatewayCall), 'hcSocketPath'),
            isNot(anyOf(inks.function, inks.link)),
          );
          await tester.sendKeyUpEvent(LogicalKeyboardKey.controlLeft);
        },
      );

      testWidgets(
        'when gateway.dart opens, the pointer rests on hcSocketPath, Ctrl goes down and up, and down again midway through the link fading back, '
        "then hcSocketPath's colour goes on from where the fade had it, back to the link's ink.",
        (tester) async {
          await showKestrelFiles(tester, backend);
          await openFileInFiles(tester, CodeFiles.gateway);
          final mouse = await restOn(tester, gatewayCall, 'hcSocketPath');
          addTearDown(mouse.removePointer);
          await tester.sendKeyDownEvent(LogicalKeyboardKey.controlLeft);
          await letPageSettle(tester);
          await tester.sendKeyUpEvent(LogicalKeyboardKey.controlLeft);
          await tester.pump();
          await tester.pump(midMotion);
          final fading = colourOf(
            tester,
            filesLineText(gatewayCall),
            'hcSocketPath',
          );

          await tester.sendKeyDownEvent(LogicalKeyboardKey.controlLeft);
          await tester.pump();
          final again = colourOf(
            tester,
            filesLineText(gatewayCall),
            'hcSocketPath',
          );
          await letPageSettle(tester);
          final settled = colourOf(
            tester,
            filesLineText(gatewayCall),
            'hcSocketPath',
          );
          await tester.sendKeyUpEvent(LogicalKeyboardKey.controlLeft);

          expect(
            (again: again, settled: settled),
            (again: fading, settled: inksOf(tester).link),
          );
        },
      );

      testWidgets(
        'when reduced motion is on, gateway.dart opens, the pointer rests on hcSocketPath and Ctrl goes down, '
        "then the next frame draws hcSocketPath underlined in the link's ink, and nothing moves.",
        (tester) async {
          setReducedMotion(tester);
          await showKestrelFiles(tester, backend);
          await openFileInFiles(tester, CodeFiles.gateway);
          final mouse = await restOn(tester, gatewayCall, 'hcSocketPath');
          addTearDown(mouse.removePointer);

          await tester.sendKeyDownEvent(LogicalKeyboardKey.controlLeft);
          await tester.pump();

          expect(
            (
              decoration: decorationOf(
                tester,
                filesLineText(gatewayCall),
                'hcSocketPath',
              ),
              colour: colourOf(
                tester,
                filesLineText(gatewayCall),
                'hcSocketPath',
              ),
              moving: moving(tester),
            ),
            (
              decoration: TextDecoration.underline,
              colour: inksOf(tester).link,
              moving: false,
            ),
          );
          await tester.sendKeyUpEvent(LogicalKeyboardKey.controlLeft);
        },
      );

      testWidgets(
        'when gateway.dart opens, the pointer rests on hcSocketPath and Ctrl goes down, '
        "then the pointer is a link's hand.",
        (tester) async {
          await showKestrelFiles(tester, backend);
          await openFileInFiles(tester, CodeFiles.gateway);
          final mouse = await restOn(tester, gatewayCall, 'hcSocketPath');
          addTearDown(mouse.removePointer);

          await tester.sendKeyDownEvent(LogicalKeyboardKey.controlLeft);
          await tester.pump();

          expect(mouseCursor, SystemMouseCursors.click);
          await tester.sendKeyUpEvent(LogicalKeyboardKey.controlLeft);
        },
      );

      testWidgets(
        'when gateway.dart opens, the pointer rests on hcSocketPath and Ctrl goes down, '
        "then hcSocketPath's definition and socket_path.dart are read ahead of a click.",
        (tester) async {
          await showKestrelFiles(tester, backend);
          await openFileInFiles(tester, CodeFiles.gateway);
          final mouse = await restOn(tester, gatewayCall, 'hcSocketPath');
          addTearDown(mouse.removePointer);

          await tester.sendKeyDownEvent(LogicalKeyboardKey.controlLeft);
          await letPageSettle(tester);

          expect(
            (
              definitions: backend.filesDefinitionsAsked.length,
              read: backend.filesAsked.last,
            ),
            (definitions: 1, read: (CodeFiles.kestrel, CodeFiles.socketPath)),
          );
          await tester.sendKeyUpEvent(LogicalKeyboardKey.controlLeft);
        },
      );

      testWidgets(
        'when gateway.dart opens, the pointer rests on hcSocketPath, Ctrl goes down and hcSocketPath is clicked, '
        'then its definition opens with no call more than those read ahead.',
        (tester) async {
          await showKestrelFiles(tester, backend);
          await openFileInFiles(tester, CodeFiles.gateway);
          final mouse = await restOn(tester, gatewayCall, 'hcSocketPath');
          addTearDown(mouse.removePointer);
          await tester.sendKeyDownEvent(LogicalKeyboardKey.controlLeft);
          await letPageSettle(tester);
          final asked = (
            definitions: backend.filesDefinitionsAsked.length,
            files: backend.filesAsked.length,
          );

          await mouse.down(
            wordIn(tester, filesLineText(gatewayCall), 'hcSocketPath'),
          );
          await mouse.up();
          await tester.sendKeyUpEvent(LogicalKeyboardKey.controlLeft);
          await letPageSettle(tester);

          expect(
            (
              peek: filesDefinitionLines(tester).contains(
                '@4 String hcSocketPath(Map<String, String> environment) {',
              ),
              definitions: backend.filesDefinitionsAsked.length,
              files: backend.filesAsked.length,
            ),
            (peek: true, definitions: asked.definitions, files: asked.files),
          );
        },
      );

      testWidgets(
        "when gateway.dart opens, hcSocketPath is clicked with Ctrl held, and the code's head is clicked on its path, "
        'then its definition folds away.',
        (tester) async {
          await showKestrelFiles(tester, backend);
          await openFileInFiles(tester, CodeFiles.gateway);
          await tester.sendKeyDownEvent(LogicalKeyboardKey.controlLeft);
          await tester.tapAt(
            wordIn(tester, filesLineText(gatewayCall), 'hcSocketPath'),
          );
          await tester.sendKeyUpEvent(LogicalKeyboardKey.controlLeft);
          await letPageSettle(tester);
          final shown = inFilesCode(find.byType(ReviewPeek)).evaluate().length;

          await tester.tap(inFilesCode(pathSegment('gateway.dart')));
          await letPageSettle(tester);

          expect(
            (
              shown: shown,
              definition: inFilesCode(
                find.byType(ReviewPeek),
              ).evaluate().length,
            ),
            (shown: 1, definition: 0),
          );
        },
      );

      testWidgets(
        'when gateway.dart opens, the pointer rests on hcSocketPath, and Ctrl goes down and up again, '
        "then hcSocketPath is no longer the link, drawn in its own colour again and underlined in it, as the name under the pointer (review.md, Round 6's Under the pointer).",
        (tester) async {
          await showKestrelFiles(tester, backend);
          await openFileInFiles(tester, CodeFiles.gateway);
          final mouse = await restOn(tester, gatewayCall, 'hcSocketPath');
          addTearDown(mouse.removePointer);

          await tester.sendKeyDownEvent(LogicalKeyboardKey.controlLeft);
          await letPageSettle(tester);
          await tester.sendKeyUpEvent(LogicalKeyboardKey.controlLeft);
          await letPageSettle(tester);

          final style = wordStyleOf(
            tester,
            filesLineText(gatewayCall),
            'hcSocketPath',
          );
          final own = codeColorOf(
            CodeKind.method,
            Palette.of(tester.element(filesCode)),
          );
          expect(
            (
              ink: style.color,
              decoration: style.decoration,
              underline: style.decorationColor,
            ),
            (ink: own, decoration: TextDecoration.underline, underline: own),
          );
        },
      );

      testWidgets(
        'when gateway.dart opens and the pointer comes onto hcSocketPath, '
        'then the next frame draws hcSocketPath underlined in its own colour, on a ground of its own.',
        (tester) async {
          await showKestrelFiles(tester, backend);
          await openFileInFiles(tester, CodeFiles.gateway);

          final mouse = await restOn(tester, gatewayCall, 'hcSocketPath');
          addTearDown(mouse.removePointer);
          await tester.pump();

          final style = wordStyleOf(
            tester,
            filesLineText(gatewayCall),
            'hcSocketPath',
          );
          final own = codeColorOf(
            CodeKind.method,
            Palette.of(tester.element(filesCode)),
          );
          expect(
            (
              ink: style.color,
              decoration: style.decoration,
              underline: style.decorationColor,
              ground: style.backgroundColor != null,
            ),
            (
              ink: own,
              decoration: TextDecoration.underline,
              underline: own,
              ground: true,
            ),
          );
        },
      );
    },
  );

  group(
    "Given kestrel's Files on the desktop, Dart's server reading gateway.dart's line 3 with socket a variable,",
    () {
      late FakeBackend backend;

      setUp(() {
        backend = CodeFiles.backend(
          chats: CodeWork.chats,
          worktrees: CodeFiles.worktrees,
          files: CodeFiles.files,
          tokens: {
            (CodeFiles.kestrel, CodeFiles.gateway): const {
              3: [
                CodeToken(0, 5, CodeKind.keyword),
                CodeToken(6, 6, CodeKind.variable),
                CodeToken(15, 12, CodeKind.method),
              ],
            },
          },
        );
      });

      testWidgets(
        'when gateway.dart opens while the server still reads it, the pointer rests on socket, Ctrl goes down, and its tokens come, '
        "then socket is underlined in the link's ink, and its definition is read ahead.",
        (tester) async {
          // Made in the test's own time, as its frames are, so that letting
          // it go runs in that time.
          final tokensHeld = Completer<void>();
          backend.filesTokensHeld[(CodeFiles.kestrel, CodeFiles.gateway)] =
              tokensHeld.future;
          await showKestrelFiles(tester, backend);
          await openFileInFiles(tester, CodeFiles.gateway);
          final mouse = await restOn(tester, gatewayCall, 'socket');
          addTearDown(mouse.removePointer);
          await tester.sendKeyDownEvent(LogicalKeyboardKey.controlLeft);
          await tester.pump();

          tokensHeld.complete();
          await letPageSettle(tester);

          expect(
            (
              decoration: decorationOf(
                tester,
                filesLineText(gatewayCall),
                'socket',
              ),
              colour: colourOf(tester, filesLineText(gatewayCall), 'socket'),
              asked: backend.filesDefinitionsAsked.length,
            ),
            (
              decoration: TextDecoration.underline,
              colour: inksOf(tester).link,
              asked: 1,
            ),
          );
          await tester.sendKeyUpEvent(LogicalKeyboardKey.controlLeft);
        },
      );
    },
  );

  group("Given kestrel's Files on the desktop, its tree shown,", () {
    late FakeBackend backend;

    setUp(
      () => backend = CodeFiles.backend(
        chats: CodeWork.chats,
        worktrees: CodeFiles.worktrees,
        files: CodeFiles.files,
      ),
    );

    testWidgets(
      'when ruddr_server is clicked, '
      'then its folders show in the next frame, with no call to the server.',
      (tester) async {
        await showKestrelFiles(tester, backend);
        final watched = backend.filesTreesWatched.length;

        await tester.tap(find.widgetWithText(FilesRow, 'ruddr_server'));
        await tester.pump();

        expect(
          (
            rows: filesRows(tester).join(' / '),
            watched: backend.filesTreesWatched.length,
            read: backend.filesAsked.length,
          ),
          (
            rows:
                'design / docs / ruddr_client / ruddr_flutter / ruddr_server / '
                'hooks / lib / test',
            watched: watched,
            read: 0,
          ),
        );
      },
    );

    testWidgets("when a file comes at kestrel's top, "
        'then the tree lists it.', (tester) async {
      await showKestrelFiles(tester, backend);

      backend.tellFile(CodeFiles.dart('README.md', '# kestrel\n'));
      await letPageSettle(tester);

      expect(filesRows(tester), contains('README.md'));
    });
  });

  group(
    "Given kestrel's Files on the desktop, socket_path.dart read once before gateway.dart opened,",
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
        "when socket_path.dart opens again, its read held on the server's side, "
        "then it shows at once, its keywords in the keywords' ink.",
        (tester) async {
          await showKestrelFiles(tester, backend);
          await openFileInFiles(tester, CodeFiles.socketPath);
          await openFileInFiles(tester, CodeFiles.gateway);
          backend.filesHeld[(CodeFiles.kestrel, CodeFiles.socketPath)] =
              Completer<void>().future;

          containerOf(tester)
              .read(
                filesPlaceProvider((
                  project: Projects.kestrel.id,
                  chat: null,
                )).notifier,
              )
              .openFile(CodeFiles.socketPath);
          await tester.pump();

          expect(
            colourOf(tester, filesLineText(socketLine), 'final'),
            inksOf(tester).keyword,
          );
        },
      );
    },
  );

  group(
    "Given kestrel's Files on the desktop, its long_file.dart of 7,963 lines among its files,",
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
        'when long_file.dart opens, '
        "then the first frame that draws it draws its text in code's own ink, before its colours.",
        (tester) async {
          await showKestrelFiles(tester, backend);

          await openUntilDrawn(tester, longPath, longLine(1));

          expect(
            colourOf(tester, filesLineText(longLine(1)), 'final'),
            inksOf(tester).ink,
          );
        },
      );

      testWidgets(
        'when long_file.dart opens and the frame after the first that draws it passes, '
        "then its line 1 draws its keyword final in the keywords' ink.",
        (tester) async {
          await showKestrelFiles(tester, backend);

          await openUntilDrawn(tester, longPath, longLine(1));
          await tester.pump();

          expect(
            colourOf(tester, filesLineText(longLine(1)), 'final'),
            inksOf(tester).keyword,
          );
        },
      );
    },
  );

  group(
    "Given kestrel's Files on the desktop, where hcSocketPath, called in gateway.dart, is defined on line 4,000 of long_file.dart, not opened yet,",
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
          definitions: {
            (
              worktree: CodeFiles.kestrel,
              path: CodeFiles.gateway,
              line: 3,
              start: 15,
            ): [
              (
                path: longPath,
                side: CodeSide.head,
                line: 4000,
                start: 6,
                length: 9,
                text: longLine(4000),
              ),
            ],
          },
        ),
      );

      testWidgets(
        'when gateway.dart opens and hcSocketPath is clicked with Ctrl held, '
        "then the definition's line 4,000 draws its keyword final in the keywords' ink.",
        (tester) async {
          await showKestrelFiles(tester, backend);
          await openFileInFiles(tester, CodeFiles.gateway);
          final mouse = await restOn(tester, gatewayCall, 'hcSocketPath');
          addTearDown(mouse.removePointer);

          await tester.sendKeyDownEvent(LogicalKeyboardKey.controlLeft);
          await letPageSettle(tester);
          await mouse.down(
            wordIn(tester, filesLineText(gatewayCall), 'hcSocketPath'),
          );
          await mouse.up();
          await tester.sendKeyUpEvent(LogicalKeyboardKey.controlLeft);
          await letPageSettle(tester);

          final defined = inFilesCode(
            find.descendant(
              of: find.byWidgetPredicate(
                (widget) => widget is ReviewPeekLine && widget.number == 4000,
              ),
              matching: find.byWidgetPredicate(
                (widget) =>
                    widget is RichText &&
                    widget.text.toPlainText() == longLine(4000),
              ),
            ),
          );
          expect(colourOf(tester, defined, 'final'), inksOf(tester).keyword);
        },
      );
    },
  );
}
