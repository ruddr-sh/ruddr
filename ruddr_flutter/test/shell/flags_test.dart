import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_flutter/src/backend/fake_backend.dart';
import 'package:ruddr_flutter/src/model/project.dart';
import 'package:ruddr_flutter/src/model/state.dart';
import 'package:ruddr_flutter/src/shell/rail_state.dart';

import '../support/app.dart';
import '../support/captures.dart' show setDesktopDrawingSize;
import '../support/phone.dart' show setPhoneDrawingSize;
import '../support/fixtures.dart';
import '../support/motion.dart';
import 'note_undo_test.dart' show openKestrelsNotes;
import 'notes_find_test.dart' show inFind, typeInFind;
import 'notes_test.dart' show titles;

// Flags are retired (state-r3/p4 A; flags.md): a project's Notes holds your
// notes alone, with no Flags fold under them, on the desktop and the phone.

/// Design pages' flag of 16:12, from L186, filed before the flags retired.
final busyFlag = Note(
  id: 'f1',
  project: Projects.kestrel.id,
  title: 'A busy chat redraws as it opens',
  text:
      'A chat that wrote more than a page while it was closed opens on the '
      "page the app kept, then redraws from the server's newest page.",
  updatedAt: DateTime(2026, 11, 20, 16, 12),
  by: NoteBy(ChatState.designPages.id, unit: 'L186'),
);

/// The chats at rest, with kestrel's three notes and Design pages' flag, as
/// a server that still had it would give it, filed in its state.
FakeBackend kestrelsNotesAndAFlag() => FakeBackend(
  chats: ChatState.atRest,
  projects: ProjectState.projects,
  notes: {
    Projects.kestrel.id: [...NotesState.notes, busyFlag],
  },
  states: {
    ChatState.designPages.id: StateView(
      blocks: [
        StateBlock(
          id: busyFlag.id,
          title: busyFlag.title,
          kind: StateKind.flag,
          changedAt: busyFlag.updatedAt!,
          lines: [
            StateLine(version: 1, text: busyFlag.text, at: busyFlag.updatedAt!),
          ],
        ),
      ],
    ),
  },
);

void main() {
  testWidgets("Given kestrel's three notes and Design pages' flag, "
      'when its Notes opens, '
      'then your three notes show alone, with no Flags fold (state-r3/p4 A).', (
    tester,
  ) async {
    setDesktopDrawingSize(tester);
    await pumpApp(tester, backend: kestrelsNotesAndAFlag());

    await showProject(tester, Projects.kestrel.id, page: ProjectPage.notes);
    await settle(tester);

    expect(
      (
        titles: titles(tester).join(' · '),
        flags: find.text('FLAGS').evaluate().length,
      ),
      (
        titles:
            'Native fidelity through the emulator · '
            'Where the reviews page goes · '
            'Threads that fork and fold back',
        flags: 0,
      ),
    );
  });

  testWidgets(
    "Given kestrel's three notes and Design pages' flag, on the phone, "
    'when its Notes opens, '
    'then your three notes show alone, with no Flags fold (state-r3/p4 A).',
    (tester) async {
      setPhoneDrawingSize(tester);
      await pumpApp(tester, backend: kestrelsNotesAndAFlag());

      await showProject(tester, Projects.kestrel.id, page: ProjectPage.notes);
      await settle(tester);

      expect(
        (
          titles: titles(tester).join(' · '),
          flags: find.text('FLAGS').evaluate().length,
        ),
        (
          titles:
              'Native fidelity through the emulator · '
              'Where the reviews page goes · '
              'Threads that fork and fold back',
          flags: 0,
        ),
      );
    },
  );

  testWidgets(
    "Given kestrel's three notes and Design pages' flag, open on its Notes, "
    "when Find looks for the flag's title, "
    'then no note shows, and Find counts 0 found (state-r3/p4 A).',
    (tester) async {
      await openKestrelsNotes(tester, kestrelsNotesAndAFlag());

      await typeInFind(tester, busyFlag.title);

      expect(
        (
          titles: titles(tester).join(' · '),
          found: inFind(find.text('0 found')).evaluate().length,
        ),
        (titles: '', found: 1),
      );
    },
  );
}
