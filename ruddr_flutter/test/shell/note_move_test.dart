import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_flutter/src/backend/backend.dart';
import 'package:ruddr_flutter/src/backend/fake_backend.dart';
import 'package:ruddr_flutter/src/model/project.dart';
import 'package:ruddr_flutter/src/shell/notes_state.dart';
import 'package:ruddr_flutter/src/shell/project_choice_menu.dart';
import 'package:ruddr_flutter/src/shell/rail_state.dart' show ProjectPage;
import 'package:ruddr_flutter/src/widgets/popover.dart' show MenuItem;

import '../support/app.dart';
import '../support/fixtures.dart';
import '../support/images.dart';
import '../support/keys.dart' show findTip;
import '../support/motion.dart';
import '../support/notes.dart';
import 'note_images_test.dart'
    show openNotes, picture, pictureId, shotsIn, withPicture;
import 'notes_test.dart' show noteCard, reportedWhile, textField;

// A note moves to another project (S501): Move to another project, among
// its actions beside Copy and Delete, opens the projects but its own, the
// new chat's menu (ProjectChoiceMenu), and a pick moves it there, its
// pictures with it. A note another device moves comes and goes in the
// Notes open here as the two projects' counts change.

/// kestrel's three notes and [withPicture], the server keeping [picture]
/// for it, and counting kestrel's four.
FakeBackend kestrelWithPicture() => FakeBackend(
  chats: ChatState.atRest,
  projects: [
    for (final project in ProjectState.projects)
      project.id == Projects.kestrel.id ? project.withNotes(4) : project,
  ],
  notes: {
    Projects.kestrel.id: [...NotesState.notes, withPicture],
  },
  noteImages: {(withPicture.id, pictureId): picture},
);

/// kestrel's one note, "Retry notes", its words "The existing text", on a
/// server that refuses every save.
final class RefusingSaves extends FakeBackend {
  RefusingSaves()
    : super(
        projects: [
          for (final project in ProjectState.projects)
            project.withNotes(project.id == Projects.kestrel.id ? 1 : 0),
        ],
        notes: {
          Projects.kestrel.id: [retryNotes],
        },
      );

  @override
  Future<Note> takesNoteChange(
    String note,
    Future<Note> Function() change,
  ) async => throw StateError('Save refused');
}

/// kestrel's one note, "Retry notes", on a server that holds its first
/// save's answer, telling [saving] as it does, until [refuse] completes,
/// and then refuses it; the saves after it land.
final class RefusesHeldSave extends FakeBackend {
  RefusesHeldSave()
    : super(
        projects: [
          for (final project in ProjectState.projects)
            project.withNotes(project.id == Projects.kestrel.id ? 1 : 0),
        ],
        notes: {
          Projects.kestrel.id: [retryNotes],
        },
      );

  final saving = Completer<void>();
  final refuse = Completer<void>();

  @override
  Future<Note> takesNoteChange(
    String note,
    Future<Note> Function() change,
  ) async {
    if (saving.isCompleted) return change();
    saving.complete();
    await refuse.future.timeout(const Duration(seconds: 30));
    throw StateError('Autosave refused');
  }
}

/// kestrel's one note, "Retry notes", on a server that moves a note at
/// once, telling both projects, and holds its answer until [release]
/// completes, telling [moving] as it holds it. [changes] holds each note it's
/// given a change of, by its id, in turn.
final class LateMoveAnswer extends FakeBackend {
  LateMoveAnswer()
    : super(
        projects: [
          for (final project in ProjectState.projects)
            project.withNotes(project.id == Projects.kestrel.id ? 1 : 0),
        ],
        notes: {
          Projects.kestrel.id: [retryNotes],
        },
      );

  final moving = Completer<void>();
  final release = Completer<void>();
  final changes = <String>[];

  @override
  Future<Note> moveNote(String id, ProjectId project) async {
    final note = await super.moveNote(id, project);
    moving.complete();
    await release.future.timeout(const Duration(seconds: 30));
    return note;
  }

  @override
  Future<Note> takesNoteChange(String note, Future<Note> Function() change) {
    changes.add(note);
    return change();
  }
}

/// kestrel's one note, "Retry notes", on a server that refuses every move.
final class RefusingMoves extends FakeBackend {
  RefusingMoves()
    : super(
        projects: [
          for (final project in ProjectState.projects)
            project.withNotes(project.id == Projects.kestrel.id ? 1 : 0),
        ],
        notes: {
          Projects.kestrel.id: [retryNotes],
        },
      );

  @override
  Future<Note> moveNote(String id, ProjectId project) async =>
      throw StateError('Move refused');
}

/// kestrel's one note, "Retry notes", on a server whose first read of
/// notes holds its answer, as it read it, until [release] completes, and
/// tells [reading] as it holds it.
final class HeldFirstRead extends FakeBackend {
  HeldFirstRead()
    : super(
        projects: [
          for (final project in ProjectState.projects)
            project.withNotes(project.id == Projects.kestrel.id ? 1 : 0),
        ],
        notes: {
          Projects.kestrel.id: [retryNotes],
        },
      );

  final reading = Completer<void>();
  final release = Completer<void>();

  @override
  Future<List<Note>> notes(ProjectId project) async {
    final read = await super.notes(project);
    if (!reading.isCompleted) {
      reading.complete();
      await release.future.timeout(const Duration(seconds: 30));
    }
    return read;
  }
}

/// kestrel's notes [kestrel], counted, on a server that holds its answer
/// to a move until [release] completes, and tells [moving] as it holds it.
final class SlowMove extends FakeBackend {
  SlowMove(List<Note> kestrel)
    : super(
        projects: [
          for (final project in ProjectState.projects)
            project.withNotes(
              project.id == Projects.kestrel.id ? kestrel.length : 0,
            ),
        ],
        notes: {Projects.kestrel.id: kestrel},
      );

  final moving = Completer<void>();
  final release = Completer<void>();

  @override
  Future<Note> moveNote(String id, ProjectId project) async {
    moving.complete();
    await release.future.timeout(const Duration(seconds: 30));
    return super.moveNote(id, project);
  }
}

/// kestrel's note "Retry notes", saved with its words "The existing text".
final retryNotes = Note(
  id: 'ab947f44-a42b-488a-8775-306d07a6b618',
  project: Projects.kestrel.id,
  title: 'Retry notes',
  text: 'The existing text',
  updatedAt: DateTime(2026, 11, 6, 14, 40),
);

/// The ids of the notes [notes] shows.
List<String> idsIn(Notes notes) => [for (final note in notes.notes) note.id];

/// Move to another project, in the note [card] finds.
Finder moveIn(Finder card) =>
    find.descendant(of: card, matching: findTip('Move to another project'));

/// The projects Move's menu lists, by name, in order.
List<String> menuProjects(WidgetTester tester) => [
  for (final item in tester.widgetList<MenuItem>(
    find.descendant(
      of: find.byType(ProjectChoiceMenu),
      matching: find.byType(MenuItem),
    ),
  ))
    item.label,
];

/// Opens the note [card] finds and clicks its Move to another project.
Future<void> openMove(WidgetTester tester, Finder card) async {
  await tester.tap(textField(card));
  await settle(tester);
  await tester.tap(moveIn(card));
  await settle(tester);
}

/// Picks the project named [name] in Move's menu.
Future<void> pickProject(WidgetTester tester, String name) async {
  await tester.tap(
    find.descendant(
      of: find.byType(ProjectChoiceMenu),
      matching: find.text(name),
    ),
  );
  await settle(tester);
}

void main() {
  group("Given kestrel's notes, one carrying a picture, open on its Notes,", () {
    final card = noteCard("Search's empty state");

    testWidgets('when you open that note and click Move to another project, '
        'then its menu lists every project but kestrel, in their order.', (
      tester,
    ) async {
      await openNotes(tester, kestrelWithPicture());

      await openMove(tester, card);

      expect(menuProjects(tester), [
        'Larch',
        'field_notebook',
        'Basalt upkeep',
        'pebble_sync',
      ]);
    });

    testWidgets(
      'when you move that note to Basalt upkeep from its menu, '
      "then kestrel's Notes no longer show it, and the server keeps it in Basalt upkeep's.",
      (tester) async {
        final backend = kestrelWithPicture();
        await openNotes(tester, backend);

        await openMove(tester, card);
        await pickProject(tester, 'Basalt upkeep');

        final there = [
          for (final note in await backend.notes(Projects.basalt.id)) note.id,
        ];

        expect(card, findsNothing);
        expect(there, [withPicture.id]);
      },
    );

    testWidgets('when you move that note to Basalt upkeep from its menu, '
        "and open Basalt upkeep's Notes, "
        'then they show it with its picture.', (tester) async {
      await openNotes(tester, kestrelWithPicture());
      await openMove(tester, card);
      await pickProject(tester, 'Basalt upkeep');

      await showProject(tester, Projects.basalt.id, page: ProjectPage.notes);

      expect(imageOf(picture, within: shotsIn(card)), findsOneWidget);
    });

    testWidgets('when another device moves that note to Basalt upkeep, '
        "then kestrel's Notes no longer show it, never opened again.", (
      tester,
    ) async {
      final backend = kestrelWithPicture();
      await openNotes(tester, backend);

      await backend.moveNote(withPicture.id, Projects.basalt.id);
      await settle(tester);

      expect(card, findsNothing);
    });
  });

  testWidgets(
    "Given kestrel's note carrying a picture, and Basalt upkeep's Notes open, "
    'when another device moves that note to Basalt upkeep, '
    'then they show it with its picture, never opened again.',
    (tester) async {
      final backend = kestrelWithPicture();
      await openNotes(tester, backend);
      await showProject(tester, Projects.basalt.id, page: ProjectPage.notes);

      await backend.moveNote(withPicture.id, Projects.basalt.id);
      await settle(tester);

      expect(
        imageOf(picture, within: shotsIn(noteCard("Search's empty state"))),
        findsOneWidget,
      );
    },
  );

  group(
    "Given kestrel's note \"Retry notes\" read, and a server refusing saves,",
    () {
      late RefusingSaves backend;
      late ProviderContainer container;

      setUp(() async {
        backend = RefusingSaves();
        container = ProviderContainer(
          overrides: [backendProvider.overrideWithValue(backend)],
        );
        addTearDown(container.dispose);
        container.listen(notesProvider(Projects.kestrel.id), (_, _) {});
        await pumpEventQueue();
      });

      test(
        'when you write "Keep these new words" in it and move it to Basalt upkeep, '
        "then it stays in kestrel's Notes with them, the refused save reported, and the server moves none.",
        () async {
          final notes = container.read(
            notesProvider(Projects.kestrel.id).notifier,
          );
          final reported = await reportedWhile(() async {
            writeWordsIn(container, retryNotes, 'Keep these new words');
            notes.moveTo(retryNotes.id, Projects.basalt.id);
            await pumpEventQueue();
          });
          final shown = container.read(notesProvider(Projects.kestrel.id));
          final there = await backend.notes(Projects.basalt.id);

          expect(reported, [isA<StateError>()]);
          expect(
            [for (final note in shown.notes) note.text],
            ['Keep these new words'],
          );
          expect(there, isEmpty);
        },
      );
    },
  );

  test(
    "Given kestrel's Notes reading its note \"Retry notes\", the server's answer held, "
    'when another device moves it to Basalt upkeep before the answer comes, '
    "then kestrel's Notes don't show it once it comes.",
    () async {
      final backend = HeldFirstRead();
      final container = ProviderContainer(
        overrides: [backendProvider.overrideWithValue(backend)],
      );
      addTearDown(container.dispose);
      final notes = container.listen(
        notesProvider(Projects.kestrel.id),
        (_, _) {},
      );
      await backend.reading.future.timeout(const Duration(seconds: 30));

      await backend.moveNote(retryNotes.id, Projects.basalt.id);
      await pumpEventQueue();
      backend.release.complete();
      await pumpEventQueue();

      expect(idsIn(notes.read()), isEmpty);
    },
  );

  group(
    "Given kestrel's note \"Retry notes\" open on its Notes, and a server holding its move's answer,",
    () {
      final card = noteCard('Retry notes');

      testWidgets(
        'when you move it to Basalt upkeep from its menu, '
        "then it leaves kestrel's Notes before the server answers, so nothing more is written in it there.",
        (tester) async {
          final backend = SlowMove([retryNotes]);
          await openNotes(tester, backend);

          await openMove(tester, card);
          await pickProject(tester, 'Basalt upkeep');
          // What shows while the server holds its answer, which then comes,
          // so nothing waits past the test.
          final moving = backend.moving.isCompleted;
          final shown = card.evaluate().length;
          backend.release.complete();
          await settle(tester);

          expect(moving, isTrue);
          expect(shown, 0);
        },
      );

      testWidgets(
        'when you move it to Basalt upkeep from its menu, and the server answers, '
        "then Basalt upkeep's notes hold it as it was.",
        (tester) async {
          final backend = SlowMove([retryNotes]);
          await openNotes(tester, backend);
          await openMove(tester, card);
          await pickProject(tester, 'Basalt upkeep');

          backend.release.complete();
          await settle(tester);

          final there = await backend.notes(Projects.basalt.id);

          expect(
            [for (final note in there) (note.title, note.text)],
            [('Retry notes', 'The existing text')],
          );
        },
      );
    },
  );

  testWidgets(
    "Given kestrel's note \"Retry notes\" read, its autosave of a new title held by the server, "
    'when you move it to Basalt upkeep and the server then refuses that autosave, '
    "then it stays in kestrel's Notes with that title, the refused save reported, and the server moves none (S501's ruling).",
    (tester) async {
      final backend = RefusesHeldSave();
      final container = ProviderContainer(
        overrides: [backendProvider.overrideWithValue(backend)],
      );
      addTearDown(container.dispose);
      final source = container.listen(
        notesProvider(Projects.kestrel.id),
        (_, _) {},
      );
      await tester.pump();
      final notes = container.read(notesProvider(Projects.kestrel.id).notifier);
      notes.writeTitle(retryNotes.id, 'Title the server has not saved');
      await tester.pump(NotesNotifier.saveAfter);
      await backend.saving.future.timeout(const Duration(seconds: 30));

      final reported = await reportedWhile(() async {
        notes.moveTo(retryNotes.id, Projects.basalt.id);
        backend.refuse.complete();
        await tester.pump();
      });
      final shown = [for (final note in source.read().notes) note.title];
      final there = await backend.notes(Projects.basalt.id);
      container.dispose();

      expect(reported, [isA<StateError>()]);
      expect(shown, ['Title the server has not saved']);
      expect(there, isEmpty);
    },
  );

  group(
    "Given kestrel's Notes open with no note, and a server holding its move's answer,",
    () {
      late SlowMove backend;
      late ProviderSubscription<Notes> source;
      late NotesNotifier notes;

      setUp(() async {
        backend = SlowMove([]);
        final container = ProviderContainer(
          overrides: [backendProvider.overrideWithValue(backend)],
        );
        addTearDown(container.dispose);
        addTearDown(() {
          if (!backend.release.isCompleted) backend.release.complete();
        });
        source = container.listen(
          notesProvider(Projects.kestrel.id),
          (_, _) {},
        );
        await pumpEventQueue();
        notes = container.read(notesProvider(Projects.kestrel.id).notifier);
      });

      test(
        'when you add a note, write its title "Just wrote this note" and move it to Basalt upkeep at once, its first save landing while the move waits, '
        "then kestrel's Notes don't show it (S501's ruling).",
        () async {
          final id = notes.add();
          notes.writeTitle(id, 'Just wrote this note');
          notes.moveTo(id, Projects.basalt.id);
          await backend.moving.future.timeout(const Duration(seconds: 30));
          await pumpEventQueue();

          expect(source.read().notes, isEmpty);
        },
      );

      test(
        'when you add a note, write its title "Just wrote this note" and move it to Basalt upkeep at once, and the server answers the move, '
        "then kestrel's Notes don't show it, and Basalt upkeep's notes hold it (S501's ruling).",
        () async {
          final id = notes.add();
          notes.writeTitle(id, 'Just wrote this note');
          notes.moveTo(id, Projects.basalt.id);
          await backend.moving.future.timeout(const Duration(seconds: 30));
          backend.release.complete();
          await pumpEventQueue();

          final there = await backend.notes(Projects.basalt.id);

          expect(source.read().notes, isEmpty);
          expect(
            [for (final note in there) note.title],
            ['Just wrote this note'],
          );
        },
      );
    },
  );

  test(
    "Given kestrel's note \"Retry notes\" read, and a server refusing moves, "
    'when you write "Keep these new words" in it and move it to Basalt upkeep, '
    "then it comes back in kestrel's Notes with them, saved, and the refused move is reported (S501's ruling).",
    () async {
      final backend = RefusingMoves();
      final container = ProviderContainer(
        overrides: [backendProvider.overrideWithValue(backend)],
      );
      addTearDown(container.dispose);
      final source = container.listen(
        notesProvider(Projects.kestrel.id),
        (_, _) {},
      );
      await pumpEventQueue();
      final notes = container.read(notesProvider(Projects.kestrel.id).notifier);

      final reported = await reportedWhile(() async {
        writeWordsIn(container, retryNotes, 'Keep these new words');
        notes.moveTo(retryNotes.id, Projects.basalt.id);
        await pumpEventQueue();
      });
      final kept = await backend.notes(Projects.kestrel.id);

      expect(reported, [isA<StateError>()]);
      expect(
        [for (final note in source.read().notes) note.text],
        ['Keep these new words'],
      );
      expect([for (final note in kept) note.text], ['Keep these new words']);
    },
  );

  group(
    "Given kestrel's note \"Retry notes\", kestrel's and Basalt upkeep's Notes open, and a server that moves a note at once and holds its answer,",
    () {
      late LateMoveAnswer backend;
      late ProviderContainer container;
      late NotesNotifier kestrel;
      late NotesNotifier basalt;
      late ProviderSubscription<Notes> there;

      setUp(() async {
        backend = LateMoveAnswer();
        container = ProviderContainer(
          overrides: [backendProvider.overrideWithValue(backend)],
        );
        addTearDown(container.dispose);
        addTearDown(() {
          if (!backend.release.isCompleted) backend.release.complete();
        });
        container.listen(notesProvider(Projects.kestrel.id), (_, _) {});
        there = container.listen(notesProvider(Projects.basalt.id), (_, _) {});
        await pumpEventQueue();
        kestrel = container.read(notesProvider(Projects.kestrel.id).notifier);
        basalt = container.read(notesProvider(Projects.basalt.id).notifier);
      });

      test(
        'when you move it to Basalt upkeep, and write "Written in Basalt upkeep" in it there before the move is answered, '
        "then Basalt upkeep's Notes show those words, and the server is given no save of it yet (S501's ruling).",
        () async {
          kestrel.moveTo(retryNotes.id, Projects.basalt.id);
          await backend.moving.future.timeout(const Duration(seconds: 30));
          await pumpEventQueue();
          basalt.open(retryNotes.id);
          writeWordsIn(container, retryNotes, 'Written in Basalt upkeep');
          basalt.leave(retryNotes.id);
          await pumpEventQueue();

          expect(
            [for (final note in there.read().notes) note.text],
            ['Written in Basalt upkeep'],
          );
          expect(backend.changes, isEmpty);
        },
      );

      test(
        'when you move it to Basalt upkeep, write "Written in Basalt upkeep" in it there before the move is answered, and the move is then answered, '
        "then the server keeps those words in Basalt upkeep (S501's ruling).",
        () async {
          kestrel.moveTo(retryNotes.id, Projects.basalt.id);
          await backend.moving.future.timeout(const Duration(seconds: 30));
          await pumpEventQueue();
          basalt.open(retryNotes.id);
          writeWordsIn(container, retryNotes, 'Written in Basalt upkeep');
          basalt.leave(retryNotes.id);
          backend.release.complete();
          await pumpEventQueue();

          final kept = await backend.notes(Projects.basalt.id);

          expect(
            [for (final note in kept) note.text],
            ['Written in Basalt upkeep'],
          );
        },
      );
    },
  );
}
