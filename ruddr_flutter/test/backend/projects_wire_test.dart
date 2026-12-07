import 'dart:ui';

import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_client/ruddr_client.dart' as wire;
import 'package:ruddr_flutter/src/backend/wire.dart';
import 'package:ruddr_flutter/src/model/chat.dart';
import 'package:ruddr_flutter/src/model/project.dart';

import '../support/wire_fixtures.dart';

void main() {
  test('Given field_notebook as the server lists it, green, with two notes, '
      'when the app reads it, '
      'then it is field_notebook, in its folder, green, with two notes.', () {
    final view = wire.ProjectView(
      id: 2,
      name: 'field_notebook',
      folder: '/home/you/code/field_notebook',
      palette: wire.ProjectPalette.green,
      notes: 2,
    );

    final project = projectOfView(view);

    expect(
      project,
      const Project(
        id: ProjectId(2),
        name: 'field_notebook',
        folder: '/home/you/code/field_notebook',
        palette: ProjectPalette.green,
        notes: 2,
      ),
    );
  });

  test(
    'Given weather_app as the server lists it, its colour picked as #E0773A, '
    'when the app reads it, '
    "then it is drawn in that colour's five shades, not in its palette.",
    () {
      final view = wire.ProjectView(
        id: 6,
        name: 'weather_app',
        folder: '/home/you/code/weather_app',
        palette: wire.ProjectPalette.warm,
        color: '#e0773a',
        notes: 0,
      );

      final project = projectOfView(view);

      expect(project.palette, const ProjectPalette.of(Color(0xFFE0773A)));
    },
  );

  test("Given a project whose colour the app can't read, as #e0773, "
      'when the app reads it, '
      'then it is drawn in its palette.', () {
    final view = wire.ProjectView(
      id: 6,
      name: 'weather_app',
      folder: '/home/you/code/weather_app',
      palette: wire.ProjectPalette.green,
      color: '#e0773',
      notes: 0,
    );

    final project = projectOfView(view);

    expect(project.palette, ProjectPalette.green);
  });

  test('Given orange, '
      'when the app writes it for the server, '
      'then it is #e0773a, in lower case.', () {
    final hex = hexOfColour(const Color(0xFFE0773A));

    expect(hex, '#e0773a');
  });

  test('Given a folder New project offers, as the server lists it, '
      'when the app reads it, '
      'then it is weather_app, in its folder.', () {
    final folder = projectFolderOf(
      wire.ProjectFolder(
        name: 'weather_app',
        folder: '/home/you/code/weather_app',
      ),
    );

    expect(
      folder,
      const ProjectFolder(
        name: 'weather_app',
        folder: '/home/you/code/weather_app',
      ),
    );
  });

  test("Given a project in a palette the app doesn't know yet, "
      'when the app reads it, '
      'then it is teal.', () {
    final view = wire.ProjectView(
      id: 6,
      name: 'ruddr',
      folder: '/home/you/code/ruddr',
      palette: wire.ProjectPalette.unknown,
      notes: 0,
    );

    final project = projectOfView(view);

    expect(project.palette, ProjectPalette.teal);
  });

  test(
    "Given Trip plans' row in no project, in its own folder under No project's, "
    'when the app reads the row, '
    'then its chat is in no project, naming none, in its greys.',
    () {
      final chat = chatOf(
        retryFixRow().copyWith(
          chatId: 12,
          name: 'Trip plans',
          projectId: null,
          cwd: '/home/you/.ruddr/agents/no_project/12',
        ),
      );

      expect(
        (chat.inNoProject, chat.project, chat.projectId, chat.palette),
        (true, '', null, ProjectPalette.noProject),
      );
    },
  );

  test(
    'Given Retry fix\'s row in project 5, which the server lists as pebble_sync in purple, '
    'when the app reads the row, '
    'then its chat is in pebble_sync, in purple.',
    () {
      const pebbleSync = Project(
        id: ProjectId(5),
        name: 'pebble_sync',
        folder: '/home/you/code/pebble_sync',
        palette: ProjectPalette.purple,
      );

      final chat = chatOf(
        retryFixRow().copyWith(projectId: 5),
        project: pebbleSync,
      );

      expect(
        (chat.project, chat.projectId, chat.palette),
        ('pebble_sync', const ProjectId(5), ProjectPalette.purple),
      );
    },
  );

  test(
    "Given Retry fix's row in project 5, which the server hasn't listed yet, "
    'when the app reads the row, '
    "then its chat is named after its folder, in teal, and keeps project 5's id.",
    () {
      final chat = chatOf(retryFixRow().copyWith(projectId: 5));

      expect(
        (chat.project, chat.projectId, chat.palette),
        ('pebble_sync', const ProjectId(5), ProjectPalette.teal),
      );
    },
  );

  test('Given Retry fix\'s row, which the server timed to compact at 16:19, '
      'when the app reads the row, '
      'then its chat compacts at 16:19.', () {
    final row = retryFixRow().copyWith(
      compactsAt: DateTime.utc(2026, 11, 6, 16, 19),
    );

    final chat = chatOf(row);

    expect(chat.compactsAt, DateTime.utc(2026, 11, 6, 16, 19));
  });

  test(
    "Given a note of herdr's as the server sends it, updated on 6 November, "
    'when the app reads it, '
    'then it is that note, of herdr, with its title, its text and its date.',
    () {
      final view = wire.NoteView(
        id: '6f1c2a4e-1b7d-4c39-9a51-0d2e8b7f3c10',
        projectId: 3,
        title: 'Native fidelity through the emulator',
        text: 'Show the emulator\'s own screen stream instead.',
        updatedAt: DateTime.utc(2026, 11, 6, 10),
      );

      final note = noteOfView(view);

      expect(
        note,
        Note(
          id: '6f1c2a4e-1b7d-4c39-9a51-0d2e8b7f3c10',
          project: const ProjectId(3),
          title: 'Native fidelity through the emulator',
          text: 'Show the emulator\'s own screen stream instead.',
          updatedAt: DateTime.utc(2026, 11, 6, 10),
        ),
      );
    },
  );

  test(
    "Given a flag of herdr's as the server sends it, left by chat 7 with L186, "
    'when the app reads it, '
    'then it is a note of herdr that chat 7 flagged with L186.',
    () {
      final view = wire.NoteView(
        id: '9a1c2a4e-1b7d-4c39-9a51-0d2e8b7f3c10',
        projectId: 3,
        title: 'The fold keeps no state across restarts',
        text: 'It opens closed after the app starts again.',
        updatedAt: DateTime.utc(2026, 11, 6, 10),
        by: wire.NoteAuthor(chatId: 7, name: 'Design pages', unit: 'L186'),
      );

      final note = noteOfView(view);

      expect(note.by, const NoteBy(ChatId(7), unit: 'L186'));
    },
  );

  test(
    "Given herdr as the server lists it, its repository acme/herdr on GitHub, "
    'its flags last opened on 6 November, '
    'when the app reads it, '
    'then herdr has that repository and that time.',
    () {
      final view = wire.ProjectView(
        id: 3,
        name: 'herdr',
        folder: '/home/you/code/herdr',
        palette: wire.ProjectPalette.teal,
        notes: 0,
        gitHub: 'acme/herdr',
        flagsSeenAt: DateTime.utc(2026, 11, 6, 10),
      );

      final project = projectOfView(view);

      expect(
        (project.gitHub, project.flagsSeenAt),
        ('acme/herdr', DateTime.utc(2026, 11, 6, 10)),
      );
    },
  );

  test(
    'Given a note of herdr\'s written in the app, last saved on 6 November, '
    'when it goes to the server, '
    'then it carries its id, project, title and text, and no date, as the server dates it.',
    () {
      final note = Note(
        id: '6f1c2a4e-1b7d-4c39-9a51-0d2e8b7f3c10',
        project: const ProjectId(3),
        title: 'Native fidelity through the emulator',
        text: 'Show the emulator\'s own screen stream instead.',
        updatedAt: DateTime.utc(2026, 11, 6, 10),
      );

      final view = viewOfNote(note);

      expect(
        (view.id, view.projectId, view.title, view.text, view.updatedAt),
        (
          '6f1c2a4e-1b7d-4c39-9a51-0d2e8b7f3c10',
          3,
          'Native fidelity through the emulator',
          'Show the emulator\'s own screen stream instead.',
          null,
        ),
      );
    },
  );
}
