import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_flutter/src/backend/fake_backend.dart';
import 'package:ruddr_flutter/src/model/chat.dart';
import 'package:ruddr_flutter/src/model/project.dart';

import '../support/fixtures.dart';

void main() {
  test(
    'Given chats of pebble_sync and Larch, and no projects set, '
    'when the projects are followed, '
    'then they are Larch and pebble_sync, in the order they were made.',
    () async {
      final backend = FakeBackend(
        chats: [ChatState.retryFix, ChatState.search],
      );

      final projects = await backend.watchProjects().first;

      expect(projects, [Projects.larch, Projects.pebbleSync]);
    },
  );

  test(
    'Given the five projects, '
    'when a chat starts in a folder no project holds, '
    'then a project named after the folder joins the end, in teal.',
    () async {
      final backend = FakeBackend(
        chats: ChatState.atRest,
        folders: {'/scratch/ruddr_site'},
      );

      await backend.launch(
        kind: AgentKind.claude,
        folder: '/scratch/ruddr_site',
        task: 'Draft the landing page.',
        seed: 'as56',
      );

      expect(
        backend.projects.last,
        const Project(
          id: ProjectId(6),
          name: 'ruddr_site',
          folder: '/scratch/ruddr_site',
          palette: ProjectPalette.teal,
        ),
      );
    },
  );

  test("Given the five projects, "
      "when a chat starts in herdr's folder, "
      'then its chat is in herdr, in its colours.', () async {
    final backend = FakeBackend(chats: ChatState.atRest);

    final id = await backend.launch(
      kind: AgentKind.claude,
      folder: Projects.herdr.folder,
      task: 'Draw the next page.',
      seed: 'as56',
    );

    final chat = (await backend.watchChats().first).singleWhere(
      (chat) => chat.id == id,
    );
    expect(
      (chat.project, chat.projectId, chat.palette),
      ('herdr', Projects.herdr.id, ProjectPalette.teal),
    );
  });

  group("Given herdr's three notes,", () {
    late FakeBackend backend;

    setUp(() {
      backend = FakeBackend(
        chats: ChatState.atRest,
        projects: ProjectState.projects,
        notes: {Projects.herdr.id: NotesState.notes},
      );
    });

    test('when a new note is saved on herdr, '
        'then herdr counts four.', () async {
      await backend.saveNote(
        Note.newOn(Projects.herdr.id).copyWith(title: 'Archive'),
      );

      expect(
        backend.projects.singleWhere((p) => p.id == Projects.herdr.id).notes,
        4,
      );
    });

    test('when one is deleted, '
        'then herdr counts two.', () async {
      await backend.deleteNote(NotesState.forks.id);

      expect(
        backend.projects.singleWhere((p) => p.id == Projects.herdr.id).notes,
        2,
      );
    });

    test(
      'when one is deleted and then saved, as by a write still on its way, '
      'then the save is refused, as the server refuses one deleted.',
      () async {
        await backend.deleteNote(NotesState.forks.id);

        Object? refusal;
        try {
          await backend.saveNote(NotesState.forks.copyWith(text: 'Late.'));
        } on StateError catch (error) {
          refusal = error;
        }

        expect(refusal, isStateError);
      },
    );
  });
}
