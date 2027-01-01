import 'package:flutter/foundation.dart' show precisionErrorTolerance;
import 'package:flutter/gestures.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_flutter/src/backend/fake_backend.dart';
import 'package:ruddr_flutter/src/material.dart';
import 'package:ruddr_flutter/src/model/chat.dart';
import 'package:ruddr_flutter/src/model/project.dart';
import 'package:ruddr_flutter/src/shell/chat_list.dart';
import 'package:ruddr_flutter/src/shell/composer.dart';
import 'package:ruddr_flutter/src/shell/kept_boxes.dart';
import 'package:ruddr_flutter/src/shell/open_chat.dart';
import 'package:ruddr_flutter/src/shell/project_view.dart';
import 'package:ruddr_flutter/src/shell/quick_note.dart';
import 'package:ruddr_flutter/src/shell/rail_state.dart';
import 'package:ruddr_flutter/src/shell/status_bar.dart';
import 'package:ruddr_flutter/src/theme/palette.dart';
import 'package:ruddr_flutter/src/widgets/chips.dart';
import 'package:ruddr_flutter/src/widgets/glyph.dart';
import 'package:ruddr_flutter/src/widgets/popover.dart';
import 'package:ruddr_flutter/src/widgets/tip.dart' show Tip;
import 'package:ruddr_flutter/src/widgets/toast.dart';

import '../support/app.dart';
import '../support/calls.dart' show containerOf;
import '../support/captures.dart';
import '../support/fixtures.dart';
import '../support/motion.dart';
import '../support/phone.dart';
import '../support/system.dart';
import '../support/buttons.dart';
import '../support/templates.dart' show buttonSaying;
import 'formatted_composer_test.dart' show Look, charsOfSpan, looksOf;

/// The page's chats at rest, every project, and kestrel's three notes.
FakeBackend notesBackend() => FakeBackend(
  chats: ChatState.atRest,
  projects: ProjectState.projects,
  notes: {Projects.kestrel.id: NotesState.notes},
);

/// Starts the app on [backend] in a desktop window as large as a drawing,
/// and opens [chat] in it, as its row does.
Future<void> startWith(
  WidgetTester tester,
  FakeBackend backend, {
  ChatId? chat,
}) async {
  setDesktopDrawingSize(tester);
  await pumpApp(tester, backend: backend, frame: FakeFrame());
  await deliver(tester);
  if (chat != null) await showChat(tester, chat);
}

/// What the note dialog's corner holds.
Finder inCorner(Finder finder) =>
    find.descendant(of: find.byKey(QuickNoteCorner.panelKey), matching: finder);

/// The note dialog, by its head.
Finder get noteDialog => inCorner(find.text('New note'));

/// The dialog's title's field, then its box's.
Finder get titleField => inCorner(find.byType(EditableText)).first;
Finder get noteBox => inCorner(find.byType(EditableText)).last;

/// The ground the dialog and its notification stand on.
Finder get cornerGround => inCorner(find.byType(ToastFrame));

/// The chip that names the project the note files into.
Finder get projectChip => inCorner(find.byType(HeaderChip));

/// The notification of a note kept in [project].
Finder keptIn(Project project) =>
    inCorner(find.text("Kept in ${project.name}'s Notes"));

/// Whether [field] has the keys.
bool hasKeys(WidgetTester tester, Finder field) =>
    tester.widget<EditableText>(field).focusNode.hasFocus;

/// What the window's zoom draws a point of the status bar as, which the
/// dialog's growth is told apart from.
double zoomOf(WidgetTester tester) =>
    tester.getRect(find.byType(StatusBar)).height /
    tester.getSize(find.byType(StatusBar)).height;

/// How far the dialog's ground has grown from its place, of its whole.
double growthOf(WidgetTester tester) =>
    tester.getRect(cornerGround).height /
    tester.getSize(cornerGround).height /
    zoomOf(tester);

/// Presses Ctrl+Shift+N, wherever the keys are.
Future<void> pressNewNote(WidgetTester tester) async {
  await tester.sendKeyDownEvent(LogicalKeyboardKey.controlLeft);
  await tester.sendKeyDownEvent(LogicalKeyboardKey.shiftLeft);
  await tester.sendKeyEvent(LogicalKeyboardKey.keyN);
  await tester.sendKeyUpEvent(LogicalKeyboardKey.shiftLeft);
  await tester.sendKeyUpEvent(LogicalKeyboardKey.controlLeft);
}

/// Opens the note dialog with Ctrl+Shift+N, and waits out its growth.
Future<void> openNoteDialog(WidgetTester tester) async {
  await pressNewNote(tester);
  await settle(tester);
}

/// Writes [text] in the dialog's box, and [title] in its title first when
/// given.
Future<void> writeNote(
  WidgetTester tester,
  String text, {
  String? title,
}) async {
  if (title != null) await tester.enterText(titleField, title);
  await tester.enterText(noteBox, text);
  await tester.pump();
}

/// Writes [count] lines in the dialog's box, as an input method sends
/// them: [oneAtATime], each after the last, or all at once; the caret after
/// the last, each time; and waits out what they move.
Future<void> typeLines(
  WidgetTester tester,
  int count, {
  required bool oneAtATime,
}) async {
  await tester.showKeyboard(noteBox);
  for (var lines = oneAtATime ? 1 : count; lines <= count; lines++) {
    final text = [for (var line = 0; line < lines; line++) 'Line $line'];
    tester.testTextInput.updateEditingValue(
      TextEditingValue(
        text: text.join('\n'),
        selection: TextSelection.collapsed(offset: text.join('\n').length),
      ),
    );
    await tester.pump();
    await settle(tester);
  }
}

/// Where the caret stands in the dialog's box, in the window.
Rect caretOf(WidgetTester tester) {
  final box = tester.state<EditableTextState>(noteBox);
  final field = box.renderEditable;
  final caret = field.getLocalRectForCaret(
    TextPosition(offset: box.widget.controller.text.length),
  );
  return Rect.fromPoints(
    field.localToGlobal(caret.topLeft),
    field.localToGlobal(caret.bottomRight),
  );
}

/// Where the last line written stands in the dialog's box, in the window:
/// its words' own height, as the box draws them.
Rect lastLineOf(WidgetTester tester) {
  final box = tester.state<EditableTextState>(noteBox);
  final text = box.widget.controller.text;
  final field = box.renderEditable;
  final line = field
      .getBoxesForSelection(
        TextSelection(
          baseOffset: text.lastIndexOf('\n') + 1,
          extentOffset: text.length,
        ),
      )
      .map((each) => each.toRect())
      .reduce((all, each) => all.expandToInclude(each));
  return Rect.fromPoints(
    field.localToGlobal(line.topLeft),
    field.localToGlobal(line.bottomRight),
  );
}

/// Whether a click at [point] lands on the words in the dialog's box: on
/// them in sight, not cut off by an edge nor under something else.
bool wordsAt(WidgetTester tester, Offset point) {
  final words = tester.state<EditableTextState>(noteBox).renderEditable;
  return tester
      .hitTestOnBinding(point)
      .path
      .any((entry) => entry.target == words);
}

/// Clicks Keep, and waits out the fold into the notification and the save.
Future<void> keepNote(WidgetTester tester) async {
  await tester.tap(inCorner(find.text('Keep')));
  await settle(tester);
}

/// [project]'s notes as the server has them, by title and text.
Future<List<(String, String)>> notesOn(
  FakeBackend backend,
  Project project,
) async => [
  for (final note in await backend.notes(project.id)) (note.title, note.text),
];

void main() {
  group('Given Retry fix open on the desktop, in pebble_sync,', () {
    late FakeBackend backend;

    setUp(() => backend = notesBackend());

    testWidgets('when Ctrl+Shift+N is pressed, '
        'then its Keep stands on the ink with round ends, as Send.', (
      tester,
    ) async {
      await startWith(tester, backend, chat: ChatState.retryFix.id);

      await openNoteDialog(tester);

      final keep = inCorner(buttonSaying('Keep'));
      expect(faceOf(tester, keep), inkFace(paletteOf(tester, keep)));
    });

    testWidgets('when Ctrl+Shift+N is pressed, '
        'then the note dialog shows, its box taking the keys.', (tester) async {
      await startWith(tester, backend, chat: ChatState.retryFix.id);

      await openNoteDialog(tester);

      expect(
        (dialog: noteDialog.evaluate().length, keys: hasKeys(tester, noteBox)),
        (dialog: 1, keys: true),
      );
    });

    testWidgets(
      'when its composer has the keys and Ctrl+Shift+N is pressed, '
      'then the note dialog shows, its box taking the keys and the composer nothing.',
      (tester) async {
        await startWith(tester, backend, chat: ChatState.retryFix.id);
        await tester.tap(composerField);
        await tester.pump();

        await pressNewNote(tester);
        await settle(tester);

        expect(
          (
            dialog: noteDialog.evaluate().length,
            keys: hasKeys(tester, noteBox),
            composer: tester
                .widget<EditableText>(composerField)
                .controller
                .text,
          ),
          (dialog: 1, keys: true, composer: ''),
        );
      },
    );

    testWidgets('when the note dialog opens, '
        'then its chip names pebble_sync.', (tester) async {
      await startWith(tester, backend, chat: ChatState.retryFix.id);

      await openNoteDialog(tester);

      expect(tester.widget<HeaderChip>(projectChip).label, 'pebble_sync');
    });

    testWidgets(
      'when the note dialog is open and the composer is clicked and written in, '
      'then the composer holds the words, the dialog still open.',
      (tester) async {
        await startWith(tester, backend, chat: ChatState.retryFix.id);
        await openNoteDialog(tester);

        await tester.tap(composerField);
        await tester.pump();
        await tester.enterText(composerField, 'Still here');
        await tester.pump();

        expect(
          (
            composer: tester
                .widget<EditableText>(composerField)
                .controller
                .text,
            dialog: noteDialog.evaluate().length,
          ),
          (composer: 'Still here', dialog: 1),
        );
      },
    );

    testWidgets("when the note dialog is open and Search's row is clicked, "
        'then Search opens, the dialog still open.', (tester) async {
      await startWith(tester, backend, chat: ChatState.retryFix.id);
      await openNoteDialog(tester);

      await tester.tap(
        find.byWidgetPredicate(
          (widget) =>
              widget is ChatRow && widget.chat.id == ChatState.search.id,
        ),
      );
      await settle(tester);

      expect(
        (
          open: containerOf(tester).read(openChatIdProvider),
          dialog: noteDialog.evaluate().length,
        ),
        (open: ChatState.search.id, dialog: 1),
      );
    });

    testWidgets('when the note dialog opens, '
        'then nothing is dimmed, no barrier standing over the window.', (
      tester,
    ) async {
      await startWith(tester, backend, chat: ChatState.retryFix.id);
      final barriers = find.byType(ModalBarrier).evaluate().length;

      await openNoteDialog(tester);

      expect(find.byType(ModalBarrier).evaluate().length, barriers);
    });

    testWidgets("when the dialog's box is written with a word between **, "
        'then it draws the word bold, as every message box does.', (
      tester,
    ) async {
      await startWith(tester, backend, chat: ChatState.retryFix.id);
      await openNoteDialog(tester);

      await writeNote(tester, 'Ship **B** first');

      final drawn = tester.state<EditableTextState>(noteBox).renderEditable;
      expect(
        looksOf(
          charsOfSpan(drawn.text!),
          muted: Palette.of(tester.element(noteBox)).ink4,
        )[Look.bold],
        [(7, 'B')],
      );
    });

    testWidgets(
      "when words are written in the dialog's box and Enter is pressed, "
      'then the dialog stays open, nothing kept.',
      (tester) async {
        await startWith(tester, backend, chat: ChatState.retryFix.id);
        await openNoteDialog(tester);
        await writeNote(tester, 'Check the reconnect path');

        await tester.sendKeyEvent(LogicalKeyboardKey.enter);
        await settle(tester);
        final kept = await notesOn(backend, Projects.pebbleSync);

        expect(
          (dialog: noteDialog.evaluate().length, kept: kept.length),
          (dialog: 1, kept: 0),
        );
      },
    );

    testWidgets(
      'when a title and words are written in the dialog and Keep is clicked, '
      "then pebble_sync's notes hold the note.",
      (tester) async {
        await startWith(tester, backend, chat: ChatState.retryFix.id);
        await openNoteDialog(tester);
        await writeNote(
          tester,
          'The retry chip should read the last try.',
          title: 'Retry chip',
        );

        await keepNote(tester);

        expect(await notesOn(backend, Projects.pebbleSync), [
          ('Retry chip', 'The retry chip should read the last try.'),
        ]);
      },
    );

    testWidgets(
      "when words are written in the dialog's box and Ctrl+Enter is pressed, "
      "then pebble_sync's notes hold the note, untitled.",
      (tester) async {
        await startWith(tester, backend, chat: ChatState.retryFix.id);
        await openNoteDialog(tester);
        await writeNote(tester, 'Check the reconnect path too.');

        await ctrlEnter(tester);
        await settle(tester);

        expect(await notesOn(backend, Projects.pebbleSync), [
          ('', 'Check the reconnect path too.'),
        ]);
      },
    );

    testWidgets("when the dialog's chip picks kestrel and the note is kept, "
        "then kestrel's notes hold the note.", (tester) async {
      await startWith(tester, backend, chat: ChatState.retryFix.id);
      await openNoteDialog(tester);
      await tester.tap(projectChip);
      await settle(tester);
      await tester.tap(find.widgetWithText(MenuItem, 'kestrel'));
      await settle(tester);
      await writeNote(tester, 'Draw the quick note.');

      await keepNote(tester);

      expect((await notesOn(backend, Projects.kestrel)).first, (
        '',
        'Draw the quick note.',
      ));
    });

    testWidgets(
      'when a note is kept, '
      "then its notification says it was kept in pebble_sync's Notes, with its first words.",
      (tester) async {
        await startWith(tester, backend, chat: ChatState.retryFix.id);
        await openNoteDialog(tester);
        await writeNote(
          tester,
          'The retry chip should read the last try, not the last error.',
        );

        await keepNote(tester);

        expect(
          (
            kept: keptIn(Projects.pebbleSync).evaluate().length,
            words: inCorner(
              find.text(
                'The retry chip should read the last try, not the last error.',
              ),
            ).evaluate().length,
            dialog: noteDialog.evaluate().length,
          ),
          (kept: 1, words: 1, dialog: 0),
        );
      },
    );

    testWidgets("when a note is kept and its notification's Open is clicked, "
        "then pebble_sync's Notes shows, the note open in it.", (tester) async {
      await startWith(tester, backend, chat: ChatState.retryFix.id);
      await openNoteDialog(tester);
      await writeNote(tester, 'Read the last try.', title: 'Retry chip');
      await keepNote(tester);

      await tester.tap(inCorner(find.text('Open')));
      await settle(tester);

      final note = find.byWidgetPredicate(
        (widget) => widget is NoteCard && widget.note.title == 'Retry chip',
      );
      expect(
        (
          page: containerOf(tester).read(openPageProvider)?.$2,
          project: containerOf(tester).read(openPageProvider)?.$1.id,
          open: tester.widget<NoteCard>(note).open,
          kept: keptIn(Projects.pebbleSync).evaluate().length,
        ),
        (
          page: ProjectPage.notes,
          project: Projects.pebbleSync.id,
          open: true,
          kept: 0,
        ),
      );
    });

    testWidgets('when a note is kept and its 6 s pass, '
        'then by motion.md\'s limit after them its notification is gone.', (
      tester,
    ) async {
      await startWith(tester, backend, chat: ChatState.retryFix.id);
      await openNoteDialog(tester);
      await writeNote(tester, 'Read the last try.');
      await keepNote(tester);

      await tester.pump(toastStays);
      await tester.pump();
      final moved = await settle(tester);

      expect(
        (
          inTime: moved <= motionLimit,
          kept: keptIn(Projects.pebbleSync).evaluate().length,
        ),
        (inTime: true, kept: 0),
      );
    });

    testWidgets(
      'when a note is kept and the pointer rests on its notification past its 6 s, '
      'then the notification still shows.',
      (tester) async {
        await startWith(tester, backend, chat: ChatState.retryFix.id);
        await openNoteDialog(tester);
        await writeNote(tester, 'Read the last try.');
        await keepNote(tester);
        final mouse = await tester.createGesture(kind: PointerDeviceKind.mouse);
        await mouse.addPointer(location: Offset.zero);
        addTearDown(mouse.removePointer);

        await mouse.moveTo(tester.getCenter(keptIn(Projects.pebbleSync)));
        await tester.pump(toastStays + motionLimit);
        await tester.pump();

        expect(keptIn(Projects.pebbleSync), findsOneWidget);
      },
    );

    testWidgets(
      'when words are written in the dialog, × is clicked and the dialog opens again, '
      'then its box holds the words.',
      (tester) async {
        await startWith(tester, backend, chat: ChatState.retryFix.id);
        await openNoteDialog(tester);
        await writeNote(tester, 'Half a thought');

        await tester.tap(inCorner(findGlyph(Glyphs.x)));
        await settle(tester);
        final closed = noteDialog.evaluate().length;
        await openNoteDialog(tester);

        expect(
          (
            closed: closed,
            words: tester.widget<EditableText>(noteBox).controller.text,
          ),
          (closed: 0, words: 'Half a thought'),
        );
      },
    );

    testWidgets(
      'when a title and words are written in the dialog, Escape is pressed and the dialog opens again, '
      'then it holds the title and the words.',
      (tester) async {
        await startWith(tester, backend, chat: ChatState.retryFix.id);
        await openNoteDialog(tester);
        await writeNote(tester, 'Half a thought', title: 'Later');

        await tester.sendKeyEvent(LogicalKeyboardKey.escape);
        await settle(tester);
        final closed = noteDialog.evaluate().length;
        await openNoteDialog(tester);

        expect(
          (
            closed: closed,
            title: tester.widget<EditableText>(titleField).controller.text,
            words: tester.widget<EditableText>(noteBox).controller.text,
          ),
          (closed: 0, title: 'Later', words: 'Half a thought'),
        );
      },
    );

    testWidgets(
      'when the note dialog is open, the composer is clicked and Ctrl+Shift+N is pressed, '
      "then the dialog's box takes the keys again.",
      (tester) async {
        await startWith(tester, backend, chat: ChatState.retryFix.id);
        await openNoteDialog(tester);
        await tester.tap(composerField);
        await tester.pump();

        await pressNewNote(tester);
        await tester.pump();

        expect(
          (box: hasKeys(tester, noteBox), dialog: noteDialog.evaluate().length),
          (box: true, dialog: 1),
        );
      },
    );

    testWidgets(
      "when the dialog's box holds a word an input method is still composing and Ctrl+Enter is pressed, "
      'then the dialog stays open, nothing kept.',
      (tester) async {
        await startWith(tester, backend, chat: ChatState.retryFix.id);
        await openNoteDialog(tester);
        await tester.showKeyboard(noteBox);
        tester.testTextInput.updateEditingValue(
          const TextEditingValue(
            text: 'unfinished',
            selection: TextSelection.collapsed(offset: 10),
            composing: TextRange(start: 0, end: 10),
          ),
        );
        await tester.pump();

        await ctrlEnter(tester);
        await settle(tester);
        final kept = await notesOn(backend, Projects.pebbleSync);

        expect(
          (dialog: noteDialog.evaluate().length, kept: kept.length),
          (dialog: 1, kept: 0),
        );
      },
    );

    testWidgets(
      "when a title is written in the dialog's title and Ctrl+Enter is pressed there, "
      "then pebble_sync's notes hold the note, by its title alone.",
      (tester) async {
        await startWith(tester, backend, chat: ChatState.retryFix.id);
        await openNoteDialog(tester);
        await tester.enterText(titleField, 'Retry chip');

        await ctrlEnter(tester);
        await settle(tester);

        expect(await notesOn(backend, Projects.pebbleSync), [
          ('Retry chip', ''),
        ]);
      },
    );

    testWidgets(
      'when a note is kept and the dialog opens again while its notification shows, '
      "then the kept note's words no longer wait among the boxes' words.",
      (tester) async {
        await startWith(tester, backend, chat: ChatState.retryFix.id);
        await openNoteDialog(tester);
        await writeNote(tester, 'Already kept');
        await keepNote(tester);

        await openNoteDialog(tester);
        await tester.pump(toastStays + motionLimit);
        await settle(tester);

        expect(
          containerOf(tester)
              .read(composerDraftsProvider)
              .entries
              .where(
                (each) => switch (each.key) {
                  PlaceBox(:final place) => place.key.startsWith('note:'),
                  _ => false,
                },
              )
              .map((each) => each.value)
              .where((words) => words.isNotEmpty),
          isEmpty,
        );
      },
    );

    testWidgets(
      "when ten lines are written in the dialog's box and the window is shortened to 480 tall, "
      'then the dialog fits over the bar, Keep in reach.',
      (tester) async {
        await startWith(tester, backend, chat: ChatState.retryFix.id);
        await openNoteDialog(tester);
        await writeNote(
          tester,
          List.generate(10, (line) => 'Line $line').join('\n'),
        );
        await settle(tester);

        setWindowSize(tester, const Size(1280, 480));
        await settle(tester);

        expect(
          (
            overflow: tester.takeException(),
            keep: inCorner(find.text('Keep')).hitTestable().evaluate().length,
          ),
          (overflow: null, keep: 1),
        );
      },
    );

    testWidgets(
      "when the window is 480 tall and ten lines are written in the dialog's box one at a time, "
      'then the line written last stands whole in sight in the box.',
      (tester) async {
        await startWith(tester, backend, chat: ChatState.retryFix.id);
        setWindowSize(tester, const Size(1280, 480));
        await settle(tester);
        await openNoteDialog(tester);

        await typeLines(tester, 10, oneAtATime: true);

        final line = lastLineOf(tester);
        expect(
          (
            top: wordsAt(tester, line.topCenter + const Offset(0, .5)),
            foot: wordsAt(tester, line.bottomCenter - const Offset(0, .5)),
          ),
          (top: true, foot: true),
        );
      },
    );

    testWidgets(
      "when the window is 480 tall and ten lines are written in the dialog's box at once, "
      'then the line written last stands whole in sight in the box.',
      (tester) async {
        await startWith(tester, backend, chat: ChatState.retryFix.id);
        setWindowSize(tester, const Size(1280, 480));
        await settle(tester);
        await openNoteDialog(tester);

        await typeLines(tester, 10, oneAtATime: false);

        final line = lastLineOf(tester);
        expect(
          (
            top: wordsAt(tester, line.topCenter + const Offset(0, .5)),
            foot: wordsAt(tester, line.bottomCenter - const Offset(0, .5)),
          ),
          (top: true, foot: true),
        );
      },
    );

    testWidgets(
      "when the system's text is at 120%, the window 480 tall and ten lines are written in the dialog's box at once, "
      'then the line written last stands whole in sight in the box.',
      (tester) async {
        tester.platformDispatcher.textScaleFactorTestValue = 1.2;
        addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
        await startWith(tester, backend, chat: ChatState.retryFix.id);
        setWindowSize(tester, const Size(1280, 480));
        await settle(tester);
        await openNoteDialog(tester);

        await typeLines(tester, 10, oneAtATime: false);

        final line = lastLineOf(tester);
        expect(
          (
            top: wordsAt(tester, line.topCenter + const Offset(0, .5)),
            foot: wordsAt(tester, line.bottomCenter - const Offset(0, .5)),
          ),
          (top: true, foot: true),
        );
      },
    );

    testWidgets(
      "when the window is 480 tall, ten lines are written in the dialog's box and Keep is clicked, "
      'then as the dialog starts folding it stands as it stood, no taller.',
      (tester) async {
        await startWith(tester, backend, chat: ChatState.retryFix.id);
        setWindowSize(tester, const Size(1280, 480));
        await settle(tester);
        await openNoteDialog(tester);
        await typeLines(tester, 10, oneAtATime: false);
        final stood = tester.getRect(cornerGround);

        await tester.tap(inCorner(find.text('Keep')));
        await tester.pump();
        final folding = tester.getRect(
          find.ancestor(of: noteDialog, matching: find.byType(ToastFrame)),
        );

        expect(
          (height: folding.height, corner: folding.bottomRight),
          (height: stood.height, corner: stood.bottomRight),
        );
      },
    );

    testWidgets(
      "when words are written in the dialog, the window is narrowed to the phone's width and widened again and Ctrl+Shift+N is pressed, "
      'then the dialog shows with its words.',
      (tester) async {
        await startWith(tester, backend, chat: ChatState.retryFix.id);
        await openNoteDialog(tester);
        await writeNote(tester, 'Still writing');

        setWindowSize(tester, const Size(500, 800));
        await settle(tester);
        setWindowSize(tester, desktopDrawing);
        await settle(tester);
        await pressNewNote(tester);
        await settle(tester);

        expect(
          (
            dialog: noteDialog.evaluate().length,
            words: tester.widget<EditableText>(noteBox).controller.text,
          ),
          (dialog: 1, words: 'Still writing'),
        );
      },
    );
  });

  group('Given Retry fix open on the desktop,', () {
    late FakeBackend backend;

    setUp(() => backend = notesBackend());

    testWidgets(
      'when Ctrl+Shift+N is pressed, '
      "then by motion.md's limit the dialog stands whole, still, over the status bar's end (panels/p1 A; design page 67, rule 1).",
      (tester) async {
        await startWith(tester, backend, chat: ChatState.retryFix.id);

        await pressNewNote(tester);
        await tester.pump();
        await tester.pump(motionLimit);

        final ground = tester.getRect(cornerGround);
        final bar = tester.getRect(find.byType(StatusBar));
        expect(
          (
            still: !moving(tester),
            whole: (growthOf(tester) - 1).abs() < 1e-9,
            overTheBar: ground.bottom < bar.top,
            atItsEnd: ground.center.dx > bar.center.dx,
          ),
          (still: true, whole: true, overTheBar: true, atItsEnd: true),
        );
      },
    );

    testWidgets(
      'when Ctrl+Shift+N is pressed, '
      "then from the first frame the dialog stands at its full size under the bar's top edge, below where it comes to rest over the bar (panels/p1 A; design page 67, rule 1).",
      (tester) async {
        await startWith(tester, backend, chat: ChatState.retryFix.id);

        await pressNewNote(tester);
        await tester.pump();
        final first = tester.getRect(cornerGround);
        await tester.pump(motionLimit);
        final rest = tester.getRect(cornerGround);

        final edge = tester.getRect(find.byType(StatusBar)).top;
        expect(
          first.size,
          within(distance: precisionErrorTolerance, from: rest.size),
        );
        expect(first.top, greaterThanOrEqualTo(edge - precisionErrorTolerance));
        expect(rest.bottom, lessThan(edge));
      },
    );

    testWidgets(
      'when Ctrl+Shift+N is pressed, '
      'then the dialog rises frame by frame until it rests over the bar within the motion limit (panels/p1 A; design page 67, rule 1).',
      (tester) async {
        await startWith(tester, backend, chat: ChatState.retryFix.id);

        await pressNewNote(tester);
        await tester.pump();
        final tops = [
          tester.getRect(cornerGround).top,
          ...await eachFrame(
            tester,
            motionLimit,
            () => tester.getRect(cornerGround).top,
          ),
        ];
        await tester.pump(motionLimit);
        final rest = tester.getRect(cornerGround).top;

        expect(tops, stepsEachFrameTo(rest));
      },
    );

    testWidgets(
      'when Ctrl+Shift+N is pressed, '
      'then the dialog is drawn at the opacity it rests at in each frame of its rise (panels/p1 A; design page 67, rule 1).',
      (tester) async {
        await startWith(tester, backend, chat: ChatState.retryFix.id);

        await pressNewNote(tester);
        await tester.pump();
        final opacities = [
          drawnOpacityOf(tester, cornerGround),
          ...await eachFrame(
            tester,
            motionLimit,
            () => drawnOpacityOf(tester, cornerGround),
          ),
        ];
        await tester.pump(motionLimit);
        final rest = drawnOpacityOf(tester, cornerGround);

        expect(opacities, everyElement(rest));
      },
    );

    testWidgets(
      'when Ctrl+Shift+N is pressed, '
      "then nothing of the dialog is drawn under the bar's top edge on its way up (panels/p1 A; design page 67, rule 1).",
      (tester) async {
        await startWith(tester, backend, chat: ChatState.retryFix.id);

        await pressNewNote(tester);
        await tester.pump();
        final cuts = [
          uncutOf(tester, cornerGround).bottom,
          ...await eachFrame(
            tester,
            motionLimit,
            () => uncutOf(tester, cornerGround).bottom,
          ),
        ];

        expect(
          cuts,
          everyElement(
            lessThanOrEqualTo(
              tester.getRect(find.byType(StatusBar)).top +
                  precisionErrorTolerance,
            ),
          ),
        );
      },
    );

    testWidgets(
      'when the note dialog is open and × is clicked, '
      "then it sinks into the bar at its full size and opacity, nothing of it drawn under the bar's top edge, and is gone within the motion limit (panels/p1 A; design page 67, rule 1).",
      (tester) async {
        await startWith(tester, backend, chat: ChatState.retryFix.id);
        await openNoteDialog(tester);
        final open = tester.getRect(cornerGround);
        final openOpacity = drawnOpacityOf(tester, cornerGround);

        await tester.tap(inCorner(findGlyph(Glyphs.x)));
        await tester.pump();
        await tester.pump(midMotion);
        final sinking = tester.getRect(cornerGround);
        final sinkingOpacity = drawnOpacityOf(tester, cornerGround);
        final cut = uncutOf(tester, cornerGround).bottom;
        await tester.pump(motionLimit - midMotion);

        final edge = tester.getRect(find.byType(StatusBar)).top;
        expect(
          sinking.size,
          within(distance: precisionErrorTolerance, from: open.size),
        );
        expect(sinkingOpacity, openOpacity);
        expect(sinking.top, inExclusiveRange(open.top, edge));
        expect(cut, lessThanOrEqualTo(edge + precisionErrorTolerance));
        expect(cornerGround, findsNothing);
      },
    );

    testWidgets('when the note dialog is open and × is clicked, '
        "then by motion.md's limit it is gone.", (tester) async {
      await startWith(tester, backend, chat: ChatState.retryFix.id);
      await openNoteDialog(tester);

      await tester.tap(inCorner(findGlyph(Glyphs.x)));
      await tester.pump();
      final moved = await settle(tester);

      expect(
        (inTime: moved <= motionLimit, ground: cornerGround.evaluate().length),
        (inTime: true, ground: 0),
      );
    });

    testWidgets(
      'when a note is kept, '
      'then halfway the dialog folds into its corner, drawn smaller than it stood, as its notification fades in.',
      (tester) async {
        await startWith(tester, backend, chat: ChatState.retryFix.id);
        await openNoteDialog(tester);
        await writeNote(tester, 'Read the last try.');

        await tester.tap(inCorner(find.text('Keep')));
        await tester.pump();
        await tester.pump(midMotion);

        final dialog = find.ancestor(
          of: noteDialog,
          matching: find.byType(ToastFrame),
        );
        final folded =
            tester.getRect(dialog).height /
            tester.getSize(dialog).height /
            zoomOf(tester);
        final notification = opacityOf(tester, keptIn(Projects.pebbleSync));
        expect(
          (
            folding: folded > 0 && folded < 1,
            fadingIn: notification > 0 && notification < 1,
          ),
          (folding: true, fadingIn: true),
        );
      },
    );

    testWidgets(
      'when a note is kept, '
      "then by motion.md's limit its notification stands where the dialog stood, at its bottom right.",
      (tester) async {
        await startWith(tester, backend, chat: ChatState.retryFix.id);
        await openNoteDialog(tester);
        await writeNote(tester, 'Read the last try.');
        final dialog = tester.getRect(cornerGround);

        await tester.tap(inCorner(find.text('Keep')));
        await tester.pump();
        final moved = await settle(tester);

        final notification = tester.getRect(cornerGround);
        expect(
          (
            inTime: moved <= motionLimit,
            corner: (notification.bottomRight - dialog.bottomRight).distance,
            narrower: notification.width < dialog.width,
          ),
          (inTime: true, corner: 0.0, narrower: true),
        );
      },
    );

    testWidgets('when a note is kept and its 6 s pass, '
        'then halfway through its fade the notification shows in part.', (
      tester,
    ) async {
      await startWith(tester, backend, chat: ChatState.retryFix.id);
      await openNoteDialog(tester);
      await writeNote(tester, 'Read the last try.');
      await keepNote(tester);

      await tester.pump(toastStays);
      await tester.pump();
      await tester.pump(midMotion);

      expect(
        opacityOf(tester, keptIn(Projects.pebbleSync)),
        inExclusiveRange(0, 1),
      );
    });
  });

  testWidgets(
    'Given Retry fix open on the desktop, '
    'when the window shows, '
    "then its status bar holds no New note button (the owner's n15 on design page 97).",
    (tester) async {
      await startWith(tester, notesBackend(), chat: ChatState.retryFix.id);

      expect(
        find.descendant(
          of: find.byType(StatusBar),
          matching: find.byWidgetPredicate(
            (widget) =>
                widget is Tip && (widget.tip?.startsWith('New note') ?? false),
          ),
        ),
        findsNothing,
      );
    },
  );

  group(
    'Given the system turns animations off, and Retry fix open on the desktop,',
    () {
      late FakeBackend backend;

      setUp(() => backend = notesBackend());

      testWidgets(
        'when Ctrl+Shift+N is pressed, '
        'then in one frame the dialog stands whole where it rests (panels/p1 A; design page 67, rule 1).',
        (tester) async {
          setReducedMotion(tester);
          await startWith(tester, backend, chat: ChatState.retryFix.id);

          await pressNewNote(tester);
          await tester.pump();
          final first = tester.getRect(cornerGround);
          await tester.pump(motionLimit);
          final rest = tester.getRect(cornerGround);

          expect(first, rest);
        },
      );

      testWidgets(
        'when the note dialog is open and × is clicked, '
        'then in one frame it is gone (panels/p1 A; design page 67, rule 1).',
        (tester) async {
          setReducedMotion(tester);
          await startWith(tester, backend, chat: ChatState.retryFix.id);
          await openNoteDialog(tester);

          await tester.tap(inCorner(findGlyph(Glyphs.x)));
          await tester.pump();

          expect(cornerGround, findsNothing);
        },
      );

      testWidgets(
        'when a note is kept, '
        'then in one frame its notification stands in its place, the dialog gone.',
        (tester) async {
          setReducedMotion(tester);
          await startWith(tester, backend, chat: ChatState.retryFix.id);
          await openNoteDialog(tester);
          await writeNote(tester, 'Read the last try.');

          await tester.tap(inCorner(find.text('Keep')));
          await tester.pump();

          expect(
            (
              kept: opacityOf(tester, keptIn(Projects.pebbleSync)),
              dialog: noteDialog.evaluate().length,
            ),
            (kept: 1.0, dialog: 0),
          );
        },
      );
    },
  );

  testWidgets("Given Projects showing kestrel's Notes on the desktop, "
      'when the note dialog opens, '
      'then its chip names kestrel.', (tester) async {
    await startWith(tester, notesBackend());
    await showProject(tester, Projects.kestrel.id, page: ProjectPage.notes);

    await openNoteDialog(tester);

    expect(tester.widget<HeaderChip>(projectChip).label, 'kestrel');
  });

  testWidgets(
    'Given Search opened on the desktop and closed again, no chat open, '
    'when the note dialog opens, '
    'then its chip names Larch, the project used last.',
    (tester) async {
      await startWith(tester, notesBackend(), chat: ChatState.search.id);
      containerOf(tester).read(openChatIdProvider.notifier).close();
      await settle(tester);

      await openNoteDialog(tester);

      expect(tester.widget<HeaderChip>(projectChip).label, 'Larch');
    },
  );

  testWidgets(
    'Given the app started on the desktop with no chat open, '
    'when the note dialog opens, '
    'then its chip names pebble_sync, the project of the chat at the top of the rail.',
    (tester) async {
      await startWith(tester, notesBackend());

      await openNoteDialog(tester);

      expect(tester.widget<HeaderChip>(projectChip).label, 'pebble_sync');
    },
  );

  testWidgets(
    "Given Retry fix open in a desktop window as narrow as the phone's frame, "
    'when Ctrl+Shift+N is pressed, '
    'then the note dialog opens, its box holding the keys.',
    (tester) async {
      await startWith(tester, notesBackend(), chat: ChatState.retryFix.id);
      setWindowSize(tester, const Size(500, 800));
      await settle(tester);

      await pressNewNote(tester);
      await settle(tester);

      expect(
        (
          dialog: noteDialog.evaluate().length,
          keys: tester.widget<EditableText>(noteBox).focusNode.hasFocus,
        ),
        (dialog: 1, keys: true),
      );
    },
  );

  group('Given the app on the phone,', () {
    testWidgets('when Ctrl+Shift+N is pressed, '
        'then no note dialog shows, and there is no note button.', (
      tester,
    ) async {
      setPhoneDrawingSize(tester);
      await pumpApp(tester, backend: notesBackend());
      await deliver(tester);

      await pressNewNote(tester);
      await settle(tester);

      expect(
        (
          dialog: find.text('New note').evaluate().length,
          button: find.byType(QuickNoteCorner).evaluate().length,
        ),
        (dialog: 0, button: 0),
      );
    });
  });
}
