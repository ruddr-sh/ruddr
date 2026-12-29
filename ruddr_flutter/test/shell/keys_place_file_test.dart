import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/misc.dart' show Override;
import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_flutter/src/backend/fake_backend.dart';
import 'package:ruddr_flutter/src/model/chat_thread.dart';
import 'package:ruddr_flutter/src/phone/file_screen.dart';
import 'package:ruddr_flutter/src/shell/chat_composer.dart';
import 'package:ruddr_flutter/src/shell/code_wrap.dart';
import 'package:ruddr_flutter/src/shell/files_state.dart';

import '../support/app.dart';
import '../support/calls.dart' show containerOf;
import '../support/files_fixtures.dart';
import '../support/fixtures.dart' show Projects;
import '../support/images.dart' show GivenImages, pasteWithCtrlV, searchScreen;
import '../support/keys.dart';
import '../support/keys_place.dart';
import '../support/pages.dart' show letPageSettle;
import '../support/phone.dart' show setWindowSize;
import '../support/work_fixtures.dart';
import 'code_door_test.dart' show openCodeDoor, showDoorsFiles;
import 'file_note_on_its_way_test.dart'
    show cardReads, pickToAnswer, titleOfNote;
import 'files_test.dart' show ctrlClickLine;
import 'projects_rail_test.dart' show showView;

/// Where you write in the chat.
final _chatField = find.descendant(
  of: find.byType(ChatComposer),
  matching: find.byType(EditableText),
);

/// Your note on lines 7 to 13 of kestrel's socket_path.dart, a thread of
/// Brief's.
final _note = ChatThread(
  id: const ChatThreadId(51),
  chat: CodeWork.brief.id,
  number: 3,
  topic: 'No XDG_RUNTIME_DIR on a Mac',
  openedAt: DateTime(2026, 11, 19, 15, 41),
  lastAt: DateTime(2026, 11, 19, 15, 41),
  yoursIn: true,
  lines: (
    folder: CodeFiles.kestrel,
    path: CodeFiles.socketPath,
    first: 7,
    last: 13,
  ),
);

FakeBackend _backend({List<ChatThread> notes = const []}) => CodeFiles.backend(
  chats: CodeWork.chats,
  worktrees: CodeFiles.worktrees,
  files: CodeFiles.files,
  work: CodeWork.rows,
  notes: notes,
  said: {
    for (final note in notes) note.id: [CodeFiles.macNoteWords],
  },
);

/// Opens Brief's Code door on its Files, beside it, in a window 1280 wide,
/// on [backend].
Future<void> _showFilesBeside(
  WidgetTester tester,
  FakeBackend backend, {
  List<Override> overrides = const [],
}) async {
  await startOnKestrel(
    tester,
    backend,
    frame: FakeFrame(),
    overrides: overrides,
  );
  setWindowSize(tester, besideWindow);
  await openCodeDoor(tester, CodeWork.brief.id);
  await showDoorsFiles(tester);
}

/// Opens socket_path.dart there, as its row in the tree does.
Future<void> _openFile(WidgetTester tester) async {
  containerOf(tester)
      .read(
        filesPlaceProvider(
          FilesOf(Projects.kestrel.id, chat: CodeWork.brief.id),
        ).notifier,
      )
      .openFile(CodeFiles.socketPath);
  await letPageSettle(tester);
}

/// Whether long lines wrap, which Alt+Z turns off and on from the code.
bool _wraps(WidgetTester tester) => containerOf(tester).read(codeWrapsProvider);

void main() {
  testWidgets('Given Files beside a chat, with the keys in no box, '
      'when a file opens in it and Alt+Z is pressed, '
      'then its long lines no longer wrap.', (tester) async {
    await _showFilesBeside(tester, _backend());

    await _openFile(tester);
    await pressKey(tester, LogicalKeyboardKey.keyZ, alt: true);

    expect(_wraps(tester), isFalse);
  });

  testWidgets('Given a message begun in a chat beside its Files, '
      'when a file opens in them, '
      'then the keys and your cursor stay in your message.', (tester) async {
    await _showFilesBeside(tester, _backend());
    await writeIn(tester, _chatField, 'Draw the rail', cursor: 4);

    await _openFile(tester);

    expect(boxWithKeys(tester), (
      of: BoxOf.chat,
      words: 'Draw the rail',
      cursor: 4,
    ));
  });

  testWidgets(
    'Given a message begun in a chat beside a file, with your cursor after its first word, '
    "when Projects is shown over the chat, then Chats again, "
    "then the keys and your cursor are in your message, not in the file's code.",
    (tester) async {
      await _showFilesBeside(tester, _backend());
      await _openFile(tester);
      await showView(tester, 'Chats');
      await writeIn(tester, _chatField, 'Draw the rail', cursor: 4);

      await showView(tester, 'Projects');
      await showView(tester, 'Chats');

      expect(boxWithKeys(tester), (
        of: BoxOf.chat,
        words: 'Draw the rail',
        cursor: 4,
      ));
    },
  );

  testWidgets(
    'Given a file open beside its chat, with the keys in its code, '
    "when the window narrows to a phone's width and widens back, and Alt+Z is pressed at once, "
    'then the file stands beside its chat, and its long lines no longer wrap.',
    (tester) async {
      await _showFilesBeside(tester, _backend());
      await _openFile(tester);

      await resizeTo(tester, narrowWindow);
      await letPageSettle(tester);
      final own = find.byType(FilesFileScreen).evaluate().length;
      await resizeNow(tester, besideWindow);
      await pressKey(tester, LogicalKeyboardKey.keyZ, alt: true);
      await letPageSettle(tester);

      expect(
        (
          own: own,
          code: filesCode.evaluate().length,
          chat: _chatField.hitTestable().evaluate().length,
          wraps: _wraps(tester),
        ),
        (own: 1, code: 1, chat: 1, wraps: false),
      );
    },
  );

  testWidgets(
    'Given a note begun on a file beside its chat, '
    "when the window narrows to a phone's width and Enter is pressed at once, "
    'then the file stands in front, and nothing goes to the chat.',
    (tester) async {
      final backend = _backend();
      await _showFilesBeside(tester, backend);
      await _openFile(tester);
      await ctrlClickLine(
        tester,
        'String hcSocketPath(Map<String, String> environment) {',
      );
      await writeIn(tester, newNoteBox, 'Name the session', cursor: 4);

      await resizeNow(tester, narrowWindow);
      await pressKey(tester, LogicalKeyboardKey.enter);
      await letPageSettle(tester);

      expect(find.byType(FilesFileScreen), findsOneWidget);
      expect(backend.sent, isEmpty);
    },
  );

  group(
    "Given a reply begun in a thread on a file's lines beside its chat, with your cursor after its first word,",
    () {
      late FakeBackend backend;

      setUp(() => backend = _backend(notes: [_note]));

      Future<void> begin(WidgetTester tester) async {
        await _showFilesBeside(tester, backend);
        await _openFile(tester);
        await tester.tap(noteCard);
        await letPageSettle(tester);
        await writeIn(
          tester,
          find.descendant(of: noteCard, matching: find.byType(EditableText)),
          'Ask it of hc',
          cursor: 3,
        );
      }

      testWidgets(
        "when the window narrows to a phone's width, "
        'then the file stands in front, the keys and your cursor in your reply.',
        (tester) async {
          await begin(tester);

          await resizeTo(tester, narrowWindow);
          await letPageSettle(tester);

          expect(find.byType(FilesFileScreen), findsOneWidget);
          expect(boxWithKeys(tester), (
            of: BoxOf.thread,
            words: 'Ask it of hc',
            cursor: 3,
          ));
        },
      );

      testWidgets(
        "when the window narrows to a phone's width and Enter is pressed at once, "
        'then your reply goes to the thread, and nothing to the chat.',
        (tester) async {
          await begin(tester);

          await resizeNow(tester, narrowWindow);
          await pressKey(tester, LogicalKeyboardKey.enter);
          await letPageSettle(tester);

          expect(backend.threadWrites, [(_note.id, 'Ask it of hc')]);
          expect(backend.sent, isEmpty);
        },
      );

      testWidgets(
        "when the window narrows to a phone's width and widens back, "
        'then the file stands beside its chat, the keys and your cursor in your reply.',
        (tester) async {
          await begin(tester);

          await resizeTo(tester, narrowWindow);
          await letPageSettle(tester);
          await resizeTo(tester, besideWindow);
          await letPageSettle(tester);

          expect(_chatField.hitTestable(), findsOneWidget);
          expect(boxWithKeys(tester), (
            of: BoxOf.thread,
            words: 'Ask it of hc',
            cursor: 3,
          ));
        },
      );
    },
  );

  group(
    "Given a note begun on a file's line beside its chat, titled, Optimizer picked to answer it, a picture and your cursor after its first word,",
    () {
      Future<void> begin(WidgetTester tester) async {
        await _showFilesBeside(
          tester,
          _backend(),
          overrides: [GivenImages(clipboard: searchScreen()).override],
        );
        await _openFile(tester);
        await ctrlClickLine(
          tester,
          'String hcSocketPath(Map<String, String> environment) {',
        );
        await pickToAnswer(tester, 'Optimizer');
        await tester.enterText(titleOfNote, 'The name');
        await writeIn(tester, newNoteBox, 'Name the session', cursor: 4);
        await pasteWithCtrlV(tester);
      }

      testWidgets(
        "when the window narrows to a phone's width and you type on, "
        'then your note is open with its title and Optimizer to answer it, what you typed at your cursor.',
        (tester) async {
          await begin(tester);

          await resizeTo(tester, narrowWindow);
          await letPageSettle(tester);
          await typeWord(tester, 'only ');

          expect(
            (box: boxDrawnWithKeys(tester), card: cardReads(tester)),
            (
              box: (of: BoxOf.fileNote, draws: 'Name <1> only the session'),
              card: (title: 'The name', answers: 'Optimizer answers'),
            ),
          );
        },
      );

      testWidgets(
        "when the window narrows to a phone's width, widens back and you type on, "
        'then your note is open with its title and Optimizer to answer it, what you typed at your cursor.',
        (tester) async {
          await begin(tester);

          await resizeTo(tester, narrowWindow);
          await letPageSettle(tester);
          await resizeTo(tester, besideWindow);
          await letPageSettle(tester);
          await typeWord(tester, 'only ');

          expect(
            (box: boxDrawnWithKeys(tester), card: cardReads(tester)),
            (
              box: (of: BoxOf.fileNote, draws: 'Name <1> only the session'),
              card: (title: 'The name', answers: 'Optimizer answers'),
            ),
          );
        },
      );

      testWidgets(
        'when the window narrows to half a screen and you type on, '
        'then your note is open with its title and Optimizer to answer it, what you typed at your cursor.',
        (tester) async {
          await begin(tester);

          await resizeTo(tester, halfWindow);
          await letPageSettle(tester);
          await typeWord(tester, 'only ');

          expect(
            (box: boxDrawnWithKeys(tester), card: cardReads(tester)),
            (
              box: (of: BoxOf.fileNote, draws: 'Name <1> only the session'),
              card: (title: 'The name', answers: 'Optimizer answers'),
            ),
          );
        },
      );
    },
  );
}
