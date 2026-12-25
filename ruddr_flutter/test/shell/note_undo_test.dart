import 'dart:async';
import 'dart:ui' show AppExitResponse;

import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_flutter/src/backend/fake_backend.dart';
import 'package:ruddr_flutter/src/shell/note_toast.dart';
import 'package:ruddr_flutter/src/shell/notes_state.dart';
import 'package:ruddr_flutter/src/shell/project_view.dart';
import 'package:ruddr_flutter/src/shell/rail_state.dart';
import 'package:ruddr_flutter/src/widgets/buttons.dart';
import 'package:ruddr_flutter/src/widgets/first_click.dart';
import 'package:ruddr_flutter/src/widgets/toast.dart';

import '../support/app.dart';
import '../support/captures.dart';
import '../support/fixtures.dart';
import '../support/images.dart';
import '../support/motion.dart';
import '../support/phone.dart';
import '../support/phone_decision.dart' show tapAndSettle;
import '../support/system.dart';
import 'note_images_test.dart'
    show notesWithPicture, openNotes, picture, shotsIn;
import 'notes_test.dart'
    show clickAway, kestrelsNotes, noteCard, textField, titleField, titles;
import 'projects_rail_test.dart' show projectView, viewLink;

// A deleted note comes back with Undo, and no note is kept empty (L133): a
// delete takes it out at once and shows the toast whose Undo brings it back
// whole, where it stood, for as long as the toast stays; the server forgets
// it once the toast goes, or as the app closes. A note is never saved
// empty, and one you empty goes as you leave it, as a delete does.

/// The first of kestrel's notes.
final emulator = noteCard('Native fidelity through the emulator');

/// The toast of a note deleted.
Finder get noteToast => find.byType(NoteToastLayer);

/// What [noteToast] reads, top to bottom.
List<String> toastWords(WidgetTester tester) => [
  for (final text in tester.widgetList<Text>(
    find.descendant(of: noteToast, matching: find.byType(Text)),
  ))
    text.data ?? '',
];

/// The toast's Undo.
Finder get undo => find.descendant(of: noteToast, matching: find.text('Undo'));

/// Opens kestrel's Notes on [backend] in a desktop window as large as a
/// drawing.
Future<void> openKestrelsNotes(WidgetTester tester, FakeBackend backend) async {
  setDesktopDrawingSize(tester);
  await pumpApp(tester, backend: backend);
  await showProject(tester, Projects.kestrel.id, page: ProjectPage.notes);
}

/// The Delete of the note [card] finds, on either device.
Finder deleteOf(Finder card) => find.descendant(
  of: card,
  matching: find.byWidgetPredicate(
    (widget) => widget is IconButtonGhost && widget.label == 'Delete',
  ),
);

/// Opens the note [card] finds and clicks its Delete.
Future<void> deleteNote(WidgetTester tester, Finder card) async {
  await tester.tap(textField(card));
  await settle(tester);
  await tester.tap(deleteOf(card));
  await settle(tester);
}

/// Opens the note [card] finds and erases its title and its words.
Future<void> emptyNote(WidgetTester tester, Finder card) async {
  await tester.tap(textField(card));
  await settle(tester);
  await tester.enterText(textField(card), '');
  await tester.enterText(titleField(card), '');
  await tester.pump();
}

/// kestrel's three notes on a server that never answers a delete.
class _DeleteNeverLands extends FakeBackend {
  _DeleteNeverLands()
    : super(
        chats: ChatState.atRest,
        projects: ProjectState.projects,
        notes: {Projects.kestrel.id: NotesState.notes},
      );

  @override
  Future<void> deleteNote(String id) => Completer<void>().future;
}

void main() {
  group("Given kestrel's three notes, open on its Notes,", () {
    testWidgets('when you delete the first, '
        'then its toast reads Note deleted, its title and Undo.', (
      tester,
    ) async {
      await openKestrelsNotes(tester, kestrelsNotes());

      await deleteNote(tester, emulator);

      expect(toastWords(tester), [
        'Note deleted',
        'Native fidelity through the emulator',
        'Undo',
      ]);
    });

    testWidgets('when you delete the first and click Undo, '
        'then the three show again, the first where it stood.', (tester) async {
      await openKestrelsNotes(tester, kestrelsNotes());

      await deleteNote(tester, emulator);
      await tester.tap(undo);
      await settle(tester);

      expect(titles(tester), [
        'Native fidelity through the emulator',
        'Where the reviews page goes',
        'Threads that fork and fold back',
      ]);
    });

    testWidgets('when you delete the first and click Undo, '
        'and the toast\'s time passes, '
        'then the server forgets nothing.', (tester) async {
      final backend = kestrelsNotes();
      await openKestrelsNotes(tester, backend);

      await deleteNote(tester, emulator);
      await tester.tap(undo);
      await settle(tester);
      await tester.pump(toastStays);
      await settle(tester);

      expect(backend.deletedNotes, isEmpty);
    });

    testWidgets('when you delete the first and half its toast\'s time passes, '
        'then the server still keeps it.', (tester) async {
      final backend = kestrelsNotes();
      await openKestrelsNotes(tester, backend);

      await deleteNote(tester, emulator);
      await tester.pump(toastStays ~/ 2);

      expect(backend.deletedNotes, isEmpty);
    });

    testWidgets('when you delete the first and its toast\'s time passes, '
        'then Undo is gone, and so is the note.', (tester) async {
      await openKestrelsNotes(tester, kestrelsNotes());

      await deleteNote(tester, emulator);
      await tester.pump(toastStays);
      await settle(tester);

      expect(undo, findsNothing);
      expect(titles(tester), [
        'Where the reviews page goes',
        'Threads that fork and fold back',
      ]);
    });

    testWidgets(
      'when you delete the first, then the second as its toast shows, '
      'then the server forgets the first at once.',
      (tester) async {
        final backend = kestrelsNotes();
        await openKestrelsNotes(tester, backend);

        await deleteNote(tester, emulator);
        await deleteNote(tester, noteCard('Where the reviews page goes'));

        expect(backend.deletedNotes, [NotesState.emulator.id]);
      },
    );

    testWidgets('when you delete the first and the app is asked to exit, '
        'then the server forgets it before it exits.', (tester) async {
      final backend = kestrelsNotes();
      await openKestrelsNotes(tester, backend);

      await deleteNote(tester, emulator);
      await tester.binding.handleRequestAppExit();

      expect(backend.deletedNotes, [NotesState.emulator.id]);
    });

    testWidgets('when you delete the first and the app is asked to exit, '
        'then it exits.', (tester) async {
      await openKestrelsNotes(tester, kestrelsNotes());

      await deleteNote(tester, emulator);
      final exit = await tester.binding.handleRequestAppExit();

      expect(exit, AppExitResponse.exit);
    });
  });

  testWidgets(
    "Given kestrel's three notes on a server that never answers a delete, the first deleted, "
    'when the app is asked to exit and two seconds pass, '
    'then it exits.',
    (tester) async {
      await openKestrelsNotes(tester, _DeleteNeverLands());
      await deleteNote(tester, emulator);

      AppExitResponse? exit;
      unawaited(tester.binding.handleRequestAppExit().then((it) => exit = it));
      await tester.pump(NotesNotifier.exitWaits);

      expect(exit, AppExitResponse.exit);
    },
  );

  testWidgets("Given kestrel's notes, one carrying a picture, "
      'when you delete it and click Undo, '
      'then it shows the picture under its words again.', (tester) async {
    await openNotes(tester, notesWithPicture());
    final card = noteCard("Search's empty state");

    await deleteNote(tester, card);
    await tester.tap(undo);
    await settle(tester);

    expect(imageOf(picture, within: shotsIn(card)), findsOneWidget);
  });

  group("Given kestrel's first note open, its title and words erased,", () {
    testWidgets('when you click away, '
        'then it goes, its toast showing Undo.', (tester) async {
      await openKestrelsNotes(tester, kestrelsNotes());
      await emptyNote(tester, emulator);

      await clickAway(tester);

      expect((titles(tester).length, undo.evaluate().length), (2, 1));
    });

    testWidgets('when you click away and click Undo, '
        'then it shows again, its title and words as the server kept them.', (
      tester,
    ) async {
      await openKestrelsNotes(tester, kestrelsNotes());
      await emptyNote(tester, emulator);

      await clickAway(tester);
      await tester.tap(undo);
      await settle(tester);

      expect(
        tester.widget<EditableText>(textField(emulator)).controller.text,
        NotesState.emulator.text,
      );
    });

    testWidgets('when you click away and its toast\'s time passes, '
        'then the server forgets it.', (tester) async {
      final backend = kestrelsNotes();
      await openKestrelsNotes(tester, backend);
      await emptyNote(tester, emulator);

      await clickAway(tester);
      await tester.pump(toastStays);
      await settle(tester);

      expect(backend.deletedNotes, [NotesState.emulator.id]);
    });

    testWidgets('when you stop and a moment passes, '
        'then nothing is saved.', (tester) async {
      final backend = kestrelsNotes();
      await openKestrelsNotes(tester, backend);
      await emptyNote(tester, emulator);

      await tester.pump(NotesNotifier.saveAfter);
      await tester.pump();

      expect(backend.savedNotes, isEmpty);
    });
  });

  group("Given kestrel's Notes open, Notes' + clicked,", () {
    testWidgets('when you write a title, erase it and stop, '
        'then a moment later nothing is saved.', (tester) async {
      final backend = kestrelsNotes();
      await openKestrelsNotes(tester, backend);
      await tester.tap(notesPlus);
      await settle(tester);
      final note = find.byType(NoteCard).first;

      await tester.enterText(titleField(note), 'A');
      await tester.enterText(titleField(note), '');
      await tester.pump(NotesNotifier.saveAfter);
      await tester.pump();

      expect(backend.savedNotes, isEmpty);
    });

    testWidgets('when you click away, '
        'then no toast shows.', (tester) async {
      await openKestrelsNotes(tester, kestrelsNotes());
      await tester.tap(notesPlus);
      await settle(tester);

      await clickAway(tester);

      expect(
        find.descendant(of: noteToast, matching: find.byType(ToastFrame)),
        findsNothing,
      );
    });
  });

  group("Given kestrel's Notes open on the phone,", () {
    /// Opens kestrel's Notes from Projects on the phone, with its three notes.
    Future<FakeBackend> openOnPhone(WidgetTester tester) async {
      setPhoneDrawingSize(tester);
      final backend = FakeBackend(
        chats: [ChatState.designPages],
        projects: [Projects.kestrel],
        notes: {Projects.kestrel.id: NotesState.notes},
      );
      await pumpApp(tester, backend: backend);
      await tapAndSettle(tester, viewLink('Projects'));
      await tapAndSettle(tester, projectView('Notes'));
      return backend;
    }

    testWidgets('when you delete the first, '
        'then its toast reads Note deleted, its title and Undo.', (
      tester,
    ) async {
      await openOnPhone(tester);

      await deleteNote(tester, emulator);

      expect(toastWords(tester), [
        'Note deleted',
        'Native fidelity through the emulator',
        'Undo',
      ]);
    });

    testWidgets('when you delete the first and tap Undo, '
        'then the three show again, the first where it stood.', (tester) async {
      await openOnPhone(tester);

      await deleteNote(tester, emulator);
      // Undo comes where you pressed Delete: a tap at once would be its
      // double's (L639).
      await tester.pump(Clicks.within);
      await tester.tap(undo);
      await settle(tester);

      expect(titles(tester), [
        'Native fidelity through the emulator',
        'Where the reviews page goes',
        'Threads that fork and fold back',
      ]);
    });

    testWidgets('when you delete the first and the app leaves the screen, '
        'then the server forgets it.', (tester) async {
      final backend = await openOnPhone(tester);
      addTearDown(() => moveAppTo(tester, AppLifecycleState.resumed));

      await deleteNote(tester, emulator);
      await moveAppTo(tester, AppLifecycleState.hidden);
      await tester.pump();

      expect(backend.deletedNotes, [NotesState.emulator.id]);
    });

    testWidgets(
      'when you delete the first and it is captured in the light theme, '
      "then the capture is the phone's drawing's size.",
      (tester) async {
        setSystemBrightness(tester, Brightness.light);
        await openOnPhone(tester);
        await deleteNote(tester, emulator);

        expect(await captureWindow(tester, 'l133/phone.light'), phoneDrawing);
      },
    );

    testWidgets(
      'when you delete the first and it is captured in the dark theme, '
      "then the capture is the phone's drawing's size.",
      (tester) async {
        setSystemBrightness(tester, Brightness.dark);
        await openOnPhone(tester);
        await deleteNote(tester, emulator);

        expect(await captureWindow(tester, 'l133/phone.dark'), phoneDrawing);
      },
    );
  });

  group(
    "Given kestrel's three notes, open on its Notes, the first deleted,",
    () {
      testWidgets('when it is captured in the light theme, '
          'then the capture is the size of a desktop drawing.', (tester) async {
        setSystemBrightness(tester, Brightness.light);
        await openKestrelsNotes(tester, kestrelsNotes());
        await deleteNote(tester, emulator);

        expect(
          await captureWindow(tester, 'l133/desktop.light'),
          desktopDrawing,
        );
      });

      testWidgets('when it is captured in the dark theme, '
          'then the capture is the size of a desktop drawing.', (tester) async {
        setSystemBrightness(tester, Brightness.dark);
        await openKestrelsNotes(tester, kestrelsNotes());
        await deleteNote(tester, emulator);

        expect(
          await captureWindow(tester, 'l133/desktop.dark'),
          desktopDrawing,
        );
      });
    },
  );
}
