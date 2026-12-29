import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_flutter/src/backend/fake_backend.dart';
import 'package:ruddr_flutter/src/model/box_draft.dart';
import 'package:ruddr_flutter/src/model/project.dart';
import 'package:ruddr_flutter/src/shell/notes_state.dart';
import 'package:ruddr_flutter/src/shell/project_view.dart';
import 'package:ruddr_flutter/src/shell/projects_rail.dart';
import 'package:ruddr_flutter/src/shell/rail_state.dart';
import 'package:ruddr_flutter/src/theme/palette.dart';
import 'package:ruddr_flutter/src/widgets/toast.dart';

import '../support/app.dart';
import '../support/captures.dart';
import '../support/fixtures.dart';
import '../support/motion.dart';
import 'copy_test.dart' show aMouse, click;
import 'formatted_composer_test.dart' show Look, charsOfSpan, looksOf;
import 'team_lines_test.dart' show clipboardOf;
import '../support/keys.dart' show findTip;
import '../support/semantics.dart';

/// A backend with every chat at rest and kestrel's three notes.
FakeBackend kestrelsNotes() => FakeBackend(
  chats: ChatState.atRest,
  projects: ProjectState.projects,
  notes: {Projects.kestrel.id: NotesState.notes},
);

/// kestrel's three notes on a server the app can't reach to save them, until
/// it [reaches] it again.
class UnreachableNotes extends FakeBackend {
  UnreachableNotes()
    : super(
        chats: ChatState.atRest,
        projects: ProjectState.projects,
        notes: {Projects.kestrel.id: NotesState.notes},
      );

  /// Whether a change of a note reaches the server.
  var reaches = false;

  @override
  Future<Note> takesNoteChange(
    String note,
    Future<Note> Function() change,
  ) async {
    if (!reaches) throw StateError("the server can't be reached");
    return change();
  }
}

/// A save [UnreachableNotes] refused, as the app reports it.
final refusal = isA<StateError>().having(
  (error) => error.message,
  'message',
  "the server can't be reached",
);

/// Runs [action] with what the app reports kept for the test, instead of
/// failing it, and returns it: a refused save is reported.
Future<List<Object>> reportedWhile(Future<void> Function() action) async {
  final reported = <Object>[];
  final report = FlutterError.onError;
  FlutterError.onError = (details) => reported.add(details.exception);
  try {
    await action();
  } finally {
    FlutterError.onError = report;
  }
  return reported;
}

/// The titles of the notes Notes lists, top to bottom.
List<String> titles(WidgetTester tester) => [
  for (final card in tester.widgetList<NoteCard>(find.byType(NoteCard)))
    card.note.title,
];

/// The card of the note titled [title].
Finder noteCard(String title) => find.byWidgetPredicate(
  (widget) => widget is NoteCard && widget.note.title == title,
);

/// The title's field, then the text's, of the note [card] finds.
Finder titleField(Finder card) =>
    find.descendant(of: card, matching: find.byType(EditableText)).first;
Finder textField(Finder card) =>
    find.descendant(of: card, matching: find.byType(EditableText)).last;

/// The Copy, then the Delete, of the note [card] finds, by their tips.
Finder copyIn(Finder card) =>
    find.descendant(of: card, matching: findTip('Copy'));
Finder deleteIn(Finder card) =>
    find.descendant(of: card, matching: findTip('Delete'));

/// The day the note [card] finds shows, which reads [day].
Finder dayIn(Finder card, String day) =>
    find.descendant(of: card, matching: find.text(day));

/// How much of [card]'s Copy, of its Delete and of its day, which reads
/// [day], shows, through their fades.
List<double> actionsShown(WidgetTester tester, Finder card, String day) => [
  opacityOf(tester, copyIn(card)),
  opacityOf(tester, deleteIn(card)),
  opacityOf(tester, dayIn(card, day)),
];

/// How much of [card] shows as it opens in or folds away.
double cardShown(WidgetTester tester, Finder card) => tester
    .getSize(
      find.ancestor(of: card, matching: find.bySubtype<SizeTransition>()).first,
    )
    .height;

/// What a screen reader says Notes holds, in the rail.
String notesCount(WidgetTester tester) => tester
    .getSemantics(
      find.descendant(
        of: find.byType(ProjectViews),
        matching: find.text('Notes'),
      ),
    )
    .value;

/// Clicks somewhere on Notes away from every note: its heading.
Future<void> clickAway(WidgetTester tester) async {
  await tester.tap(find.text('Recently updated'));
  await settle(tester);
}

void main() {
  readsSemantics();

  group("Given kestrel's three notes,", () {
    testWidgets('when its Notes opens, '
        'then they read the last updated first.', (tester) async {
      setDesktopDrawingSize(tester);
      await pumpApp(tester, backend: kestrelsNotes());

      await showProject(tester, Projects.kestrel.id, page: ProjectPage.notes);

      expect(titles(tester), [
        'Native fidelity through the emulator',
        'Where the reviews page goes',
        'Threads that fork and fold back',
      ]);
    });

    testWidgets('when its Notes opens, '
        'then each shows the day it was last updated.', (tester) async {
      setDesktopDrawingSize(tester);
      await pumpApp(tester, backend: kestrelsNotes());

      await showProject(tester, Projects.kestrel.id, page: ProjectPage.notes);

      expect(
        find.descendant(
          of: noteCard('Where the reviews page goes'),
          matching: find.text('Nov 5'),
        ),
        findsOneWidget,
      );
    });

    testWidgets('when its Notes opens, '
        'then no note shows its Copy or Delete.', (tester) async {
      setDesktopDrawingSize(tester);
      await pumpApp(tester, backend: kestrelsNotes());

      await showProject(tester, Projects.kestrel.id, page: ProjectPage.notes);

      expect([
        for (final note in NotesState.notes) ...[
          opacityOf(tester, copyIn(noteCard(note.title))),
          opacityOf(tester, deleteIn(noteCard(note.title))),
        ],
      ], everyElement(0));
    });
  });

  group("Given kestrel's three notes, open on its Notes,", () {
    testWidgets(
      "when Where the reviews page goes's text is written with a word between **, "
      'then its text draws the word bold, as every message box does.',
      (tester) async {
        setDesktopDrawingSize(tester);
        await pumpApp(tester, backend: kestrelsNotes());
        await showProject(tester, Projects.kestrel.id, page: ProjectPage.notes);
        final card = noteCard('Where the reviews page goes');

        await tester.tap(textField(card));
        await settle(tester);
        await tester.enterText(textField(card), 'Ship **B** first');
        await tester.pump();

        final field = textField(card);
        final drawn = tester.state<EditableTextState>(field).renderEditable;
        expect(
          looksOf(
            charsOfSpan(drawn.text!),
            muted: Palette.of(tester.element(field)).ink4,
          )[Look.bold],
          [(7, 'B')],
        );
      },
    );

    testWidgets("when you click Notes' +, "
        'then an empty note opens at the top, its title taking the focus.', (
      tester,
    ) async {
      setDesktopDrawingSize(tester);
      await pumpApp(tester, backend: kestrelsNotes());
      await showProject(tester, Projects.kestrel.id, page: ProjectPage.notes);

      await tester.tap(notesPlus);
      await settle(tester);

      final first = find.byType(NoteCard).first;
      expect(tester.widget<NoteCard>(first).note.isEmpty, isTrue);
      expect(
        tester.widget<EditableText>(titleField(first)).focusNode.hasFocus,
        isTrue,
      );
    });

    testWidgets("when you click Notes' +, "
        'then midway it is opening in at the top.', (tester) async {
      setDesktopDrawingSize(tester);
      await pumpApp(tester, backend: kestrelsNotes());
      await showProject(tester, Projects.kestrel.id, page: ProjectPage.notes);

      await tester.tap(notesPlus);
      await tester.pump();
      await tester.pump(midMotion);
      final opening = cardShown(tester, find.byType(NoteCard).first);
      await settle(tester);

      expect(
        opening,
        inExclusiveRange(0, cardShown(tester, find.byType(NoteCard).first)),
      );
    });

    testWidgets("when you click Notes' + and write its title, "
        'then nothing is saved while you write.', (tester) async {
      setDesktopDrawingSize(tester);
      final backend = kestrelsNotes();
      await pumpApp(tester, backend: backend);
      await showProject(tester, Projects.kestrel.id, page: ProjectPage.notes);

      await tester.tap(notesPlus);
      await settle(tester);
      await tester.enterText(
        titleField(find.byType(NoteCard).first),
        'Archive old chats',
      );
      await tester.pump();

      expect(backend.savedNotes, isEmpty);
    });

    testWidgets("when you click Notes' +, write its title and stop, "
        'then a moment later it is saved, with its title.', (tester) async {
      setDesktopDrawingSize(tester);
      final backend = kestrelsNotes();
      await pumpApp(tester, backend: backend);
      await showProject(tester, Projects.kestrel.id, page: ProjectPage.notes);

      await tester.tap(notesPlus);
      await settle(tester);
      await tester.enterText(
        titleField(find.byType(NoteCard).first),
        'Archive old chats',
      );
      await tester.pump(NotesNotifier.saveAfter);
      await tester.pump();

      expect(
        [
          for (final note in backend.savedNotes)
            (note.project, note.title, note.text),
        ],
        [(Projects.kestrel.id, 'Archive old chats', '')],
      );
    });

    testWidgets("when you click Notes' +, write its title and stop, "
        'then Notes still counts none, nothing in it waiting on you.', (
      tester,
    ) async {
      setDesktopDrawingSize(tester);
      await pumpApp(tester, backend: kestrelsNotes());
      await showProject(tester, Projects.kestrel.id, page: ProjectPage.notes);

      await tester.tap(notesPlus);
      await settle(tester);
      await tester.enterText(
        titleField(find.byType(NoteCard).first),
        'Archive old chats',
      );
      await tester.pump(NotesNotifier.saveAfter);
      await settle(tester);

      expect(notesCount(tester), '');
    });

    testWidgets("when you click Notes' + and then away from it, "
        'then it goes, unsaved.', (tester) async {
      setDesktopDrawingSize(tester);
      final backend = kestrelsNotes();
      await pumpApp(tester, backend: backend);
      await showProject(tester, Projects.kestrel.id, page: ProjectPage.notes);

      await tester.tap(notesPlus);
      await settle(tester);
      await clickAway(tester);

      expect(find.byType(NoteCard), findsNWidgets(3));
      expect(backend.savedNotes, isEmpty);
    });

    testWidgets('when the pointer rests over the second note, '
        'then its Copy and Delete show in its day\'s place.', (tester) async {
      setDesktopDrawingSize(tester);
      await pumpApp(tester, backend: kestrelsNotes());
      await showProject(tester, Projects.kestrel.id, page: ProjectPage.notes);
      final note = noteCard('Where the reviews page goes');
      final mouse = await aMouse(tester);

      await mouse.moveTo(tester.getCenter(note));
      await settle(tester);

      expect(actionsShown(tester, note, 'Nov 5'), [1, 1, 0]);
    });

    testWidgets('when the pointer rests over the second note, '
        'then its title and day stay where they were.', (tester) async {
      setDesktopDrawingSize(tester);
      await pumpApp(tester, backend: kestrelsNotes());
      await showProject(tester, Projects.kestrel.id, page: ProjectPage.notes);
      final note = noteCard('Where the reviews page goes');
      final mouse = await aMouse(tester);
      final before = [
        tester.getRect(titleField(note)),
        tester.getRect(dayIn(note, 'Nov 5')),
      ];

      await mouse.moveTo(tester.getCenter(note));
      await settle(tester);

      expect([
        tester.getRect(titleField(note)),
        tester.getRect(dayIn(note, 'Nov 5')),
      ], before);
    });

    testWidgets('when the pointer leaves the second note, '
        'then its day shows again in place of its Copy and Delete.', (
      tester,
    ) async {
      setDesktopDrawingSize(tester);
      await pumpApp(tester, backend: kestrelsNotes());
      await showProject(tester, Projects.kestrel.id, page: ProjectPage.notes);
      final note = noteCard('Where the reviews page goes');
      final mouse = await aMouse(tester);

      await mouse.moveTo(tester.getCenter(note));
      await settle(tester);
      await mouse.moveTo(Offset.zero);
      await settle(tester);

      expect(actionsShown(tester, note, 'Nov 5'), [0, 0, 1]);
    });

    testWidgets('when the pointer comes over the second note, '
        'then midway its Copy and Delete are fading in.', (tester) async {
      setDesktopDrawingSize(tester);
      await pumpApp(tester, backend: kestrelsNotes());
      await showProject(tester, Projects.kestrel.id, page: ProjectPage.notes);
      final note = noteCard('Where the reviews page goes');
      final mouse = await aMouse(tester);

      await mouse.moveTo(tester.getCenter(note));
      await tester.pump();
      await tester.pump(midMotion);

      expect(
        actionsShown(tester, note, 'Nov 5').take(2),
        everyElement(inExclusiveRange(0, 1)),
      );
    });

    testWidgets('when the pointer comes over the second note, '
        'then its Copy and Delete show whole within the limit.', (
      tester,
    ) async {
      setDesktopDrawingSize(tester);
      await pumpApp(tester, backend: kestrelsNotes());
      await showProject(tester, Projects.kestrel.id, page: ProjectPage.notes);
      final note = noteCard('Where the reviews page goes');
      final mouse = await aMouse(tester);

      await mouse.moveTo(tester.getCenter(note));
      await tester.pump();
      final moved = await settle(tester);

      expect(moved, lessThanOrEqualTo(motionLimit));
      expect(actionsShown(tester, note, 'Nov 5').take(2), [1, 1]);
    });

    testWidgets(
      'when you touch the second note where its Delete shows under the pointer, '
      'then the note opens, its title taking the focus.',
      (tester) async {
        setDesktopDrawingSize(tester);
        await pumpApp(tester, backend: kestrelsNotes());
        await showProject(tester, Projects.kestrel.id, page: ProjectPage.notes);
        final note = noteCard('Where the reviews page goes');

        await tester.tapAt(tester.getCenter(deleteIn(note)));
        await settle(tester);

        expect(
          tester.widget<EditableText>(titleField(note)).focusNode.hasFocus,
          isTrue,
        );
      },
    );

    testWidgets(
      'when the pointer rests over the first note and you click its Copy, '
      'then the clipboard holds its title, a blank line and its text.',
      (tester) async {
        setDesktopDrawingSize(tester);
        await pumpApp(tester, backend: kestrelsNotes());
        await showProject(tester, Projects.kestrel.id, page: ProjectPage.notes);
        final note = noteCard('Native fidelity through the emulator');
        final copied = clipboardOf(tester);
        final mouse = await aMouse(tester);

        await mouse.moveTo(tester.getCenter(note));
        await settle(tester);
        await click(tester, mouse, copyIn(note));
        await settle(tester);

        expect(copied, [
          'Native fidelity through the emulator\n'
              '\n'
              'If Flutter web falls short on a real Larch screen, show the '
              "Android emulator's own screen stream instead. It needs gigabytes "
              'of RAM.',
        ]);
      },
    );

    testWidgets(
      'when the pointer rests over the second note and you click its Copy, '
      'then the note stays closed, its title without the focus.',
      (tester) async {
        setDesktopDrawingSize(tester);
        await pumpApp(tester, backend: kestrelsNotes());
        await showProject(tester, Projects.kestrel.id, page: ProjectPage.notes);
        final note = noteCard('Where the reviews page goes');
        clipboardOf(tester);
        final mouse = await aMouse(tester);

        await mouse.moveTo(tester.getCenter(note));
        await settle(tester);
        await click(tester, mouse, copyIn(note));
        await settle(tester);

        expect(
          tester.widget<EditableText>(titleField(note)).focusNode.hasFocus,
          isFalse,
        );
      },
    );

    testWidgets(
      'when the pointer rests over the second note and you click its Delete, and its toast goes, '
      'then the server forgets it.',
      (tester) async {
        setDesktopDrawingSize(tester);
        final backend = kestrelsNotes();
        await pumpApp(tester, backend: backend);
        await showProject(tester, Projects.kestrel.id, page: ProjectPage.notes);
        final note = noteCard('Where the reviews page goes');
        final mouse = await aMouse(tester);

        await mouse.moveTo(tester.getCenter(note));
        await settle(tester);
        await click(tester, mouse, deleteIn(note));
        await settle(tester);
        await tester.pump(toastStays);
        await settle(tester);

        expect(backend.deletedNotes, [NotesState.reviews.id]);
      },
    );

    testWidgets("when you click Notes' +, write its title and click its Copy, "
        'then the clipboard holds its title alone.', (tester) async {
      setDesktopDrawingSize(tester);
      await pumpApp(tester, backend: kestrelsNotes());
      await showProject(tester, Projects.kestrel.id, page: ProjectPage.notes);
      final copied = clipboardOf(tester);

      await tester.tap(notesPlus);
      await settle(tester);
      final note = find.byType(NoteCard).first;
      await tester.enterText(titleField(note), 'Archive old chats');
      await tester.pump();
      await tester.tap(copyIn(note));
      await settle(tester);

      expect(copied, ['Archive old chats']);
    });

    testWidgets('when you open the first note, '
        'then its Copy and Delete show in its day\'s place.', (tester) async {
      setDesktopDrawingSize(tester);
      await pumpApp(tester, backend: kestrelsNotes());
      await showProject(tester, Projects.kestrel.id, page: ProjectPage.notes);
      final note = noteCard('Native fidelity through the emulator');

      await tester.tap(textField(note));
      await settle(tester);

      expect(actionsShown(tester, note, 'Nov 6'), [1, 1, 0]);
    });

    testWidgets('when you open the first note and press Escape, '
        'then it closes, its day back in place of its Copy and Delete.', (
      tester,
    ) async {
      setDesktopDrawingSize(tester);
      await pumpApp(tester, backend: kestrelsNotes());
      await showProject(tester, Projects.kestrel.id, page: ProjectPage.notes);
      final note = noteCard('Native fidelity through the emulator');

      await tester.tap(textField(note));
      await settle(tester);
      await tester.sendKeyEvent(LogicalKeyboardKey.escape);
      await settle(tester);

      expect(actionsShown(tester, note, 'Nov 6'), [0, 0, 1]);
    });

    testWidgets('when you change the first note\'s text and click away, '
        'then it is saved at once, with its new text.', (tester) async {
      setDesktopDrawingSize(tester);
      final backend = kestrelsNotes();
      await pumpApp(tester, backend: backend);
      await showProject(tester, Projects.kestrel.id, page: ProjectPage.notes);
      final note = noteCard('Native fidelity through the emulator');

      await tester.tap(textField(note));
      await settle(tester);
      await tester.enterText(textField(note), 'Try the emulator first.');
      await clickAway(tester);

      expect(
        [for (final note in backend.savedNotes) (note.id, note.text)],
        [(NotesState.emulator.id, 'Try the emulator first.')],
      );
    });

    testWidgets(
      "when you change the first note's text to two paragraphs between blank lines and click away, "
      'then it is saved without the blank lines at its start and end, its paragraphs as written.',
      (tester) async {
        setDesktopDrawingSize(tester);
        final backend = kestrelsNotes();
        await pumpApp(tester, backend: backend);
        await showProject(tester, Projects.kestrel.id, page: ProjectPage.notes);
        final note = noteCard('Native fidelity through the emulator');

        await tester.tap(textField(note));
        await settle(tester);
        await tester.enterText(
          textField(note),
          '\n\n  Try the emulator first.\n\nThen the phone.\n\n',
        );
        await clickAway(tester);

        expect(
          [for (final note in backend.savedNotes) (note.id, note.text)],
          [
            (
              NotesState.emulator.id,
              'Try the emulator first.\n\nThen the phone.',
            ),
          ],
        );
      },
    );

    testWidgets(
      "when you change the first note's text to two paragraphs between blank lines and click away, "
      'then its box holds them without the blank lines at its start and end.',
      (tester) async {
        setDesktopDrawingSize(tester);
        await pumpApp(tester, backend: kestrelsNotes());
        await showProject(tester, Projects.kestrel.id, page: ProjectPage.notes);
        final note = noteCard('Native fidelity through the emulator');

        await tester.tap(textField(note));
        await settle(tester);
        await tester.enterText(
          textField(note),
          '\n\n  Try the emulator first.\n\nThen the phone.\n\n',
        );
        await clickAway(tester);

        expect(
          tester.widget<EditableText>(textField(note)).controller.text,
          'Try the emulator first.\n\nThen the phone.',
        );
      },
    );

    testWidgets('when you change the second note\'s text and a moment passes, '
        'then it stays second while it is open, though updated last.', (
      tester,
    ) async {
      setDesktopDrawingSize(tester);
      final backend = kestrelsNotes();
      await pumpApp(tester, backend: backend);
      await showProject(tester, Projects.kestrel.id, page: ProjectPage.notes);
      final note = noteCard('Where the reviews page goes');

      await tester.tap(textField(note));
      await settle(tester);
      await tester.enterText(textField(note), 'Decided: no page.');
      await tester.pump(NotesNotifier.saveAfter);
      await settle(tester);

      expect(backend.savedNotes, hasLength(1));
      expect(titles(tester)[1], 'Where the reviews page goes');
    });

    testWidgets('when you change the second note\'s text and click away, '
        'then it moves to the top, updated last.', (tester) async {
      setDesktopDrawingSize(tester);
      await pumpApp(tester, backend: kestrelsNotes());
      await showProject(tester, Projects.kestrel.id, page: ProjectPage.notes);
      final note = noteCard('Where the reviews page goes');

      await tester.tap(textField(note));
      await settle(tester);
      await tester.enterText(textField(note), 'Decided: no page.');
      await clickAway(tester);

      expect(titles(tester), [
        'Where the reviews page goes',
        'Native fidelity through the emulator',
        'Threads that fork and fold back',
      ]);
    });

    testWidgets('when you open the first note and click Delete, '
        'then midway it is folding away.', (tester) async {
      setDesktopDrawingSize(tester);
      await pumpApp(tester, backend: kestrelsNotes());
      await showProject(tester, Projects.kestrel.id, page: ProjectPage.notes);
      final note = noteCard('Native fidelity through the emulator');

      await tester.tap(textField(note));
      await settle(tester);
      final open = cardShown(tester, note);
      await tester.tap(deleteIn(note));
      await tester.pump();
      await tester.pump(midMotion);
      final folding = cardShown(tester, note);
      await settle(tester);

      expect(folding, inExclusiveRange(0, open));
      expect(note, findsNothing);
    });

    testWidgets('when you open the first note and click Delete, '
        'and its toast goes, '
        'then the server forgets it.', (tester) async {
      setDesktopDrawingSize(tester);
      final backend = kestrelsNotes();
      await pumpApp(tester, backend: backend);
      await showProject(tester, Projects.kestrel.id, page: ProjectPage.notes);
      final note = noteCard('Native fidelity through the emulator');

      await tester.tap(textField(note));
      await settle(tester);
      await tester.tap(deleteIn(note));
      await settle(tester);
      await tester.pump(toastStays);
      await settle(tester);

      expect(backend.deletedNotes, [NotesState.emulator.id]);
    });

    testWidgets(
      'when you open the first note and click Delete, and its toast goes, '
      'then Notes still counts none, nothing in it waiting on you.',
      (tester) async {
        setDesktopDrawingSize(tester);
        await pumpApp(tester, backend: kestrelsNotes());
        await showProject(tester, Projects.kestrel.id, page: ProjectPage.notes);
        final note = noteCard('Native fidelity through the emulator');

        await tester.tap(textField(note));
        await settle(tester);
        await tester.tap(deleteIn(note));
        await settle(tester);
        await tester.pump(toastStays);
        await settle(tester);

        expect(notesCount(tester), '');
      },
    );
  });

  testWidgets(
    "Given kestrel's first note changed while the server can't be reached, its save refused, "
    'when you leave Notes, its save refused again as it goes, and come back, '
    'then the note shows your text.',
    (tester) async {
      setDesktopDrawingSize(tester);
      await pumpApp(tester, backend: UnreachableNotes());
      await showProject(tester, Projects.kestrel.id, page: ProjectPage.notes);
      final note = noteCard('Native fidelity through the emulator');
      await tester.enterText(textField(note), 'Try the emulator first.');
      final refused = await reportedWhile(() async {
        await tester.pump(NotesNotifier.saveAfter);
        await tester.pump();
      });

      final refusedAgain = await reportedWhile(() async {
        await showChat(tester, ChatState.search.id);
        await showProject(tester, Projects.kestrel.id, page: ProjectPage.notes);
      });

      expect(refused, [refusal]);
      expect(refusedAgain, allOf(isNotEmpty, everyElement(refusal)));
      expect(
        tester.widget<EditableText>(textField(note)).controller.text,
        'Try the emulator first.',
      );
    },
  );

  testWidgets(
    "Given kestrel's first note changed and closed while the server can't be reached, its save refused, "
    'when you leave Notes once the server can be reached, '
    'then the server has your text.',
    (tester) async {
      setDesktopDrawingSize(tester);
      final backend = UnreachableNotes();
      await pumpApp(tester, backend: backend);
      await showProject(tester, Projects.kestrel.id, page: ProjectPage.notes);
      final note = noteCard('Native fidelity through the emulator');
      await tester.tap(textField(note));
      await settle(tester);
      await tester.enterText(textField(note), 'Try the emulator first.');
      final refused = await reportedWhile(() => clickAway(tester));

      backend.reaches = true;
      await showChat(tester, ChatState.search.id);

      expect(refused, [refusal]);
      expect(
        [for (final note in backend.savedNotes) (note.id, note.text)],
        [(NotesState.emulator.id, 'Try the emulator first.')],
      );
    },
  );

  testWidgets(
    "Given kestrel's Overview open, and a note saved on kestrel from another device meanwhile, "
    'when you open its Notes, '
    'then the note shows first.',
    (tester) async {
      setDesktopDrawingSize(tester);
      final backend = kestrelsNotes();
      await pumpApp(tester, backend: backend);
      await showProject(tester, Projects.kestrel.id);
      await backend.saveNote(
        const Note(
          id: '9d3e1f2a-4b5c-4d6e-8f70-a1b2c3d4e5f6',
          project: ProjectId(3),
          title: 'From the phone',
          text: 'Written away from the desk.',
        ),
      );

      await showProject(tester, Projects.kestrel.id, page: ProjectPage.notes);

      expect(titles(tester).first, 'From the phone');
    },
  );

  testWidgets("Given kestrel's three notes, and its Overview open in Projects, "
      'when you click Notes, '
      'then the frame its notes come in shows them whole, none opening in.', (
    tester,
  ) async {
    setDesktopDrawingSize(tester);
    await pumpApp(tester, backend: kestrelsNotes());
    await showProject(tester, Projects.kestrel.id);

    await tester.tap(
      find.descendant(
        of: find.byType(ProjectViews),
        matching: find.text('Notes'),
      ),
    );
    await tester.pump();
    await tester.pump();

    final fold = tester.widget<SizeTransition>(
      find
          .ancestor(
            of: find.byType(NoteCard).first,
            matching: find.bySubtype<SizeTransition>(),
          )
          .first,
    );
    expect(fold.sizeFactor.value, 1);
  });

  testWidgets(
    "Given kestrel's Notes open on the desktop, your caret after Once chats in a note's words, "
    'when a line is added to them on your phone, '
    'then the desktop shows it, your caret where it was.',
    (tester) async {
      final reviews = NotesState.reviews;
      setDesktopDrawingSize(tester);
      final backend = kestrelsNotes();
      await pumpApp(tester, backend: backend);
      await showProject(tester, Projects.kestrel.id, page: ProjectPage.notes);
      await tester.tap(textField(noteCard(reviews.title)));
      await settle(tester);
      await tester.showKeyboard(textField(noteCard(reviews.title)));
      final words =
          tester
              .widget<EditableText>(textField(noteCard(reviews.title)))
              .controller
            ..selection = TextSelection.collapsed(offset: 'Once chats'.length);

      await backend.setNoteWords(
        reviews.id,
        reviews.project,
        BoxDraft(text: '${reviews.text}\nIt does.'),
      );
      await deliver(tester);
      await settle(tester);

      expect(
        (words.text, words.selection),
        (
          '${reviews.text}\nIt does.',
          TextSelection.collapsed(offset: 'Once chats'.length),
        ),
      );
    },
  );

  testWidgets(
    "Given kestrel's Notes open on the desktop, your caret after Where in the title Where the reviews page goes, "
    'when its title becomes Where the reviews page goes now on your phone, '
    'then the desktop shows that, your caret where it was.',
    (tester) async {
      final reviews = NotesState.reviews;
      setDesktopDrawingSize(tester);
      final backend = kestrelsNotes();
      await pumpApp(tester, backend: backend);
      await showProject(tester, Projects.kestrel.id, page: ProjectPage.notes);
      await tester.tap(titleField(noteCard(reviews.title)));
      await settle(tester);
      await tester.showKeyboard(titleField(noteCard(reviews.title)));
      final title =
          tester
              .widget<EditableText>(titleField(noteCard(reviews.title)))
              .controller
            ..selection = TextSelection.collapsed(offset: 'Where'.length);

      await backend.setNoteTitle(
        reviews.id,
        reviews.project,
        'Where the reviews page goes now',
      );
      await deliver(tester);
      await settle(tester);

      expect(
        (title.text, title.selection),
        (
          'Where the reviews page goes now',
          TextSelection.collapsed(offset: 'Where'.length),
        ),
      );
    },
  );
}
