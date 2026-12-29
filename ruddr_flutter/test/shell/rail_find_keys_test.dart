import 'dart:ui' show PointerDeviceKind;

import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_flutter/src/backend/fake_backend.dart';
import 'package:ruddr_flutter/src/shell/chat_area.dart' show ChatArea;
import 'package:ruddr_flutter/src/shell/chat_terminals.dart'
    show TerminalsShows;
import 'package:ruddr_flutter/src/shell/code_wrap.dart' show codeWrapsProvider;
import 'package:ruddr_flutter/src/shell/decisions_state.dart';
import 'package:ruddr_flutter/src/shell/files_state.dart';
import 'package:ruddr_flutter/src/shell/open_chat.dart';

import '../support/app.dart';
import '../support/calls.dart' show containerOf;
import '../support/chat_terminals.dart' show yourTerminal;
import '../support/decision_fixtures.dart' show DecisionsPage;
import '../support/files_fixtures.dart';
import '../support/fixtures.dart' show Projects;
import '../support/keys.dart';
import '../support/keys_place.dart';
import '../support/motion.dart';
import '../support/page_fixtures.dart';
import '../support/pages.dart';
import '../support/phone.dart' show setWindowSize;
import '../support/rail_find.dart';
import '../support/terminal.dart';
import '../support/work_fixtures.dart';
import 'code_door_test.dart' show openCodeDoor, showDoorsFiles;
import 'keys_place_test.dart' show chatField, startTerminal;
import 'window_keys_test.dart' show withAllDoors;

// The rail's Find only borrows the keys (L687, by A565's rule): what had
// them, a terminal, a box or a file's code, has them again as Escape or ×
// closes it.

/// What your terminals were typed, and what stands in the chat's box.
({String terminal, String message}) _typed(
  WidgetTester tester,
  FakeBackend backend,
) => (
  terminal: backend.yourTyped.keys.map(backend.typedInYours).join(),
  message: tester.widget<EditableText>(chatField).controller.text,
);

/// Clicks the magnifier with the mouse that clicked before it, a tap's own:
/// [clickRailGlass] would bring a second one to the window.
Future<void> _clickGlass(WidgetTester tester) async {
  await tester.tap(railGlass, kind: PointerDeviceKind.mouse);
  await settle(tester);
}

/// Whether long lines wrap, which Alt+Z turns off and on from the code.
bool _wraps(WidgetTester tester) => containerOf(tester).read(codeWrapsProvider);

void main() {
  group(
    'Given a message begun in a chat, and pwd typed in a terminal of yours beside it,',
    () {
      late FakeBackend backend;

      setUp(() => backend = withAllDoors());

      Future<void> begin(WidgetTester tester) async {
        await startTerminal(tester, backend);
        await writeIn(tester, chatField, 'Draw the rail', cursor: 4);
        await clickIntoTerminal(
          tester,
          yourTerminal,
          kind: PointerDeviceKind.mouse,
        );
        await typeWord(tester, 'pwd');
      }

      testWidgets(
        'when the magnifier is clicked, Find closed by Escape, and ls is typed, '
        'then the terminal gets ls, and no Escape.',
        (tester) async {
          await begin(tester);

          await _clickGlass(tester);
          await pressAndSettle(tester, LogicalKeyboardKey.escape);
          await typeWord(tester, 'ls');

          expect(railFind, findsNothing);
          expect(_typed(tester, backend), (
            terminal: 'pwdls',
            message: 'Draw the rail',
          ));
        },
      );

      testWidgets(
        'when the magnifier is clicked, Find closed by its ×, and ls is typed, '
        'then the terminal gets ls.',
        (tester) async {
          await begin(tester);

          await _clickGlass(tester);
          await tester.tap(closeRailFind, kind: PointerDeviceKind.mouse);
          await settle(tester);
          await typeWord(tester, 'ls');

          expect(railFind, findsNothing);
          expect(_typed(tester, backend), (
            terminal: 'pwdls',
            message: 'Draw the rail',
          ));
        },
      );

      testWidgets(
        'when the magnifier is clicked, then the message box, Find closed by its ×, and ls is typed, '
        'then the message gets ls.',
        (tester) async {
          await begin(tester);

          await _clickGlass(tester);
          await tester.tap(chatField, kind: PointerDeviceKind.mouse);
          await settle(tester);
          await tester.tap(closeRailFind, kind: PointerDeviceKind.mouse);
          await settle(tester);
          await typeWord(tester, 'ls');

          expect(railFind, findsNothing);
          expect(_typed(tester, backend).terminal, 'pwd');
          expect(_typed(tester, backend).message, contains('ls'));
        },
      );

      testWidgets(
        'when the magnifier is clicked, the terminal ends, Find is closed by Escape, and ls is typed, '
        'then the message gets ls.',
        (tester) async {
          await begin(tester);

          await _clickGlass(tester);
          await backend.endChatTerminal(backend.chatTerminals.last.address);
          await deliver(tester);
          await settle(tester);
          await pressAndSettle(tester, LogicalKeyboardKey.escape);
          await typeWord(tester, 'ls');

          expect(find.byType(TerminalsShows), findsNothing);
          expect(_typed(tester, backend).message, 'Drawls the rail');
        },
      );

      testWidgets(
        'when the magnifier is clicked, Brief is found and opened by Enter, and ls is typed, '
        "then Brief's box gets ls, and the terminal nothing.",
        (tester) async {
          await begin(tester);

          await _clickGlass(tester);
          await typeInRailFind(tester, 'brief');
          await pressAndSettle(tester, LogicalKeyboardKey.enter);
          await typeWord(tester, 'ls');

          expect(
            containerOf(tester).read(openChatIdProvider),
            DecisionsPage.brief.id,
          );
          expect(_typed(tester, backend), (terminal: 'pwd', message: 'ls'));
        },
      );
    },
  );

  testWidgets(
    'Given a message begun in a chat, the cursor after its first word, '
    'when Ctrl+K opens Find, Escape closes it, and ing is typed, '
    'then the message goes on where the cursor was.',
    (tester) async {
      final backend = withAllDoors();
      await startWithPage(
        tester,
        backend,
        FakePageWeb(),
        frame: FakeFrame(),
        size: besideWindow,
      );
      await writeIn(tester, chatField, 'Draw the rail', cursor: 4);

      await pressFindChat(tester);
      await pressAndSettle(tester, LogicalKeyboardKey.escape);
      await typeWord(tester, 'ing');

      expect(railFind, findsNothing);
      expect(boxWithKeys(tester), (
        of: BoxOf.chat,
        words: 'Drawing the rail',
        cursor: 7,
      ));
    },
  );

  testWidgets(
    "Given a note begun on a page's question beside its chat, the cursor after its first word, "
    'when Ctrl+K opens Find, Escape closes it, and ing is typed, '
    'then the note goes on where the cursor was.',
    (tester) async {
      await startWithPage(
        tester,
        PagesPage.backend(questions: [PagesPage.p9]),
        FakePageWeb(),
        frame: FakeFrame(),
        size: besideWindow,
      );
      await openPageIn(tester, shows: PageQuestionShows(PagesPage.p9.id));
      await writeIn(
        tester,
        inPage(find.byType(EditableText)),
        'Keep the thumb',
        cursor: 4,
      );

      await pressFindChat(tester);
      await pressAndSettle(tester, LogicalKeyboardKey.escape);
      await typeWord(tester, 'ing');

      expect(railFind, findsNothing);
      expect(boxWithKeys(tester), (
        of: BoxOf.page,
        words: 'Keeping the thumb',
        cursor: 7,
      ));
    },
  );

  testWidgets(
    'Given a file open beside its chat, the keys in its code, its long lines wrapped, '
    'when Ctrl+K opens Find, Escape closes it, and Alt+Z is pressed, '
    'then its long lines no longer wrap.',
    (tester) async {
      await startOnKestrel(
        tester,
        CodeFiles.backend(
          chats: CodeWork.chats,
          worktrees: CodeFiles.worktrees,
          files: CodeFiles.files,
          work: CodeWork.rows,
        ),
        frame: FakeFrame(),
      );
      setWindowSize(tester, besideWindow);
      await openCodeDoor(tester, CodeWork.brief.id);
      await showDoorsFiles(tester);
      containerOf(tester)
          .read(
            filesPlaceProvider(
              FilesOf(Projects.kestrel.id, chat: CodeWork.brief.id),
            ).notifier,
          )
          .openFile(CodeFiles.socketPath);
      await letPageSettle(tester);

      await pressFindChat(tester);
      await pressAndSettle(tester, LogicalKeyboardKey.escape);
      await pressKey(tester, LogicalKeyboardKey.keyZ, alt: true);

      expect(railFind, findsNothing);
      expect(_wraps(tester), isFalse);
    },
  );

  testWidgets('Given a message begun in a chat, and its thread clicked since, '
      'when the magnifier is clicked and Escape closes Find, '
      'then the keys are in no box.', (tester) async {
    await startWithPage(
      tester,
      withAllDoors(),
      FakePageWeb(),
      frame: FakeFrame(),
      size: besideWindow,
    );
    await writeIn(tester, chatField, 'Draw the rail', cursor: 4);
    await tester.tapAt(
      tester.getCenter(find.byType(ChatArea)),
      kind: PointerDeviceKind.mouse,
    );
    await settle(tester);

    await _clickGlass(tester);
    await pressAndSettle(tester, LogicalKeyboardKey.escape);

    expect(railFind, findsNothing);
    expect(boxWithKeys(tester), isNull);
  });
}
