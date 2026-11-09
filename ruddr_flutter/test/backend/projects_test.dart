import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_client/ruddr_client.dart' as wire;
import 'package:ruddr_flutter/src/backend/backend.dart';
import 'package:ruddr_flutter/src/backend/server_backend.dart';
import 'package:ruddr_flutter/src/model/chat.dart';
import 'package:ruddr_flutter/src/model/project.dart';

import '../support/fake_api.dart';
import '../support/heard.dart';
import '../support/wire_fixtures.dart';
import 'server_backend_test.dart' show backendOver, searchRow, snapshotOf;

/// pebble_sync as the server lists it: project 5, purple, with [notes].
wire.ProjectView pebbleSyncView({
  String name = 'pebble_sync',
  int notes = 0,
}) => wire.ProjectView(
  id: 5,
  name: name,
  folder: '/home/you/code/pebble_sync',
  palette: wire.ProjectPalette.purple,
  notes: notes,
);

/// Larch as the server lists it: project 1, warm.
wire.ProjectView larchView() => wire.ProjectView(
  id: 1,
  name: 'Larch',
  folder: '/home/you/code/Larch',
  palette: wire.ProjectPalette.warm,
  notes: 0,
);

/// Retry fix's row, in pebble_sync.
wire.ChatListRow retryFixInPebbleSync() =>
    retryFixRow().copyWith(projectId: 5);

/// A note of pebble_sync's, as the app writes it.
Note retryNote() => const Note(
  id: '0b6f3c1e-8f2a-4d7b-9c55-3e1a2b4c6d70',
  project: ProjectId(5),
  title: 'Retry window',
  text: 'Three tries, a minute apart.',
);

void main() {
  group('Given the server listing pebble_sync in purple, as project 5,', () {
    late FakeApi api;
    late Heard<List<Chat>> lists;

    setUp(() {
      api = FakeApi()..projectViews = [pebbleSyncView()];
      lists = Heard(backendOver(api).watchChats());
    });

    test("when Retry fix's row comes in project 5, "
        'then its chat is in pebble_sync, in purple.', () async {
      api.send(snapshotOf([retryFixInPebbleSync()]));
      final listed = await lists.next;

      expect(
        (listed.single.project, listed.single.palette),
        ('pebble_sync', ProjectPalette.purple),
      );
    });
  });

  group('Given the server slow to list its projects,', () {
    late FakeApi api;
    late Heard<List<Chat>> lists;

    setUp(() {
      api = FakeApi()
        ..projectViews = [pebbleSyncView()]
        ..holdProjects = Completer();
      lists = Heard(backendOver(api).watchChats());
    });

    test(
      "when the rows' snapshot comes, "
      'then the app lists no chat until the projects come, so that none shows in colours it then loses.',
      () async {
        final first = lists.next;
        api.send(snapshotOf([retryFixInPebbleSync()]));
        await api.projectsAsked;
        api.holdProjects!.complete();
        final listed = await first;

        expect(listed.single.palette, ProjectPalette.purple);
      },
    );

    test(
      "when the rows' snapshot comes, and then the projects, "
      'then the app lists the chats once, in their colours, as every chat listed again.',
      () async {
        api.send(snapshotOf([retryFixInPebbleSync()]));
        await api.projectsAsked;

        api.holdProjects!.complete();
        await lists.next;

        expect(
          (
            (lists.said.single as ChatListing).resync,
            lists.said.single.single.palette,
          ),
          (true, ProjectPalette.purple),
        );
      },
    );
  });

  group('Given the server failing to list its projects,', () {
    late FakeApi api;
    late Heard<List<Chat>> lists;

    setUp(() {
      api = FakeApi()..projectsRefusal = const wire.WebSocketClosedException();
      lists = Heard(backendOver(api).watchChats());
    });

    test(
      "when the rows' snapshot comes, "
      'then the app lists the chats anyway, named after their folders, in teal.',
      () async {
        api.send(snapshotOf([retryFixInPebbleSync()]));
        final listed = await lists.next;

        expect(
          (listed.single.project, listed.single.palette),
          ('pebble_sync', ProjectPalette.teal),
        );
      },
    );
  });

  group('Given Retry fix listed in pebble_sync,', () {
    late FakeApi api;
    late Heard<List<Chat>> lists;

    setUp(() async {
      api = FakeApi()..projectViews = [pebbleSyncView()];
      lists = Heard(backendOver(api).watchChats());
      api.send(snapshotOf([retryFixInPebbleSync()]));
      await lists.next;
    });

    test(
      'when Search comes in Larch, a project the server lists only now, '
      'then the app asks for the projects again, and Search shows in warm.',
      () async {
        api
          ..projectViews = [larchView(), pebbleSyncView()]
          ..holdProjects = Completer();

        // Search shows at once, and again once the projects come.
        final asItComes = lists.next;
        api.send(
          wire.ChatListEvent(
            kind: wire.ChatListEventKind.added,
            row: searchRow().copyWith(projectId: 1),
          ),
        );
        await asItComes;
        final relisted = lists.next;
        api.holdProjects!.complete();
        final listed = await relisted;

        final search = listed.singleWhere((chat) => chat.name == 'Search');
        expect(
          (search.project, search.palette),
          ('Larch', ProjectPalette.warm),
        );
      },
    );

    test(
      "when Search comes in a project the server doesn't list, and then changes, "
      'then the app asks for the projects about it once.',
      () async {
        final asItComes = lists.next;
        api.send(
          wire.ChatListEvent(
            kind: wire.ChatListEventKind.added,
            row: searchRow().copyWith(projectId: 1),
          ),
        );
        await asItComes;

        final asItChanges = lists.next;
        api.send(
          wire.ChatListEvent(
            kind: wire.ChatListEventKind.changed,
            row: searchRow(agentId: 't9').copyWith(projectId: 1),
          ),
        );
        await asItChanges;

        expect(api.projectListings, 2);
      },
    );

    test(
      'when the connection drops and the server lists anew, pebble_sync renamed meanwhile, '
      'then Retry fix shows in its new name.',
      () async {
        api
          ..projectViews = [pebbleSyncView(name: 'sync')]
          ..holdProjects = Completer();

        final reopened = api.listOpened;
        await api.close();
        await reopened;
        // Retry fix shows at once, and again once the projects come.
        final asListedAnew = lists.next;
        api.send(snapshotOf([retryFixInPebbleSync()]));
        await asListedAnew;
        final relisted = lists.next;
        api.holdProjects!.complete();
        final listed = await relisted;

        expect(listed.single.project, 'sync');
      },
    );
  });

  group('Given the server listing Larch and then pebble_sync,', () {
    late FakeApi api;

    setUp(() {
      api = FakeApi()..projectViews = [larchView(), pebbleSyncView()];
    });

    test('when the app follows the projects, '
        'then it has them in the order they were made.', () async {
      final projects = await Heard(backendOver(api).watchProjects()).next;

      expect(projects.map((project) => project.name), [
        'Larch',
        'pebble_sync',
      ]);
    });
  });

  group('Given pebble_sync with no notes, followed by the app,', () {
    late FakeApi api;
    late ServerBackend backend;
    late Heard<List<Project>> projects;

    setUp(() async {
      api = FakeApi()..projectViews = [pebbleSyncView()];
      backend = backendOver(api);
      projects = Heard(backend.watchProjects());
      await projects.next;
    });

    test('when a note is saved in it, '
        'then the server has the note, by its id, title and text.', () async {
      await backend.saveNote(retryNote());

      expect(api.calls, [
        [
          'saveNote',
          '0b6f3c1e-8f2a-4d7b-9c55-3e1a2b4c6d70',
          5,
          'Retry window',
          'Three tries, a minute apart.',
        ],
      ]);
    });

    test('when a note is saved in it, '
        "then the note comes back dated by the server's time.", () async {
      final saved = await backend.saveNote(retryNote());

      expect(
        saved,
        retryNote().copyWith(updatedAt: DateTime.utc(2026, 11, 9, 14, 5)),
      );
    });

    test(
      'when a note is saved in it, '
      'then the app lists the projects again, pebble_sync counting it.',
      () async {
        api.projectViews = [pebbleSyncView(notes: 1)];

        final relisted = projects.next;
        await backend.saveNote(retryNote());
        final listed = await relisted;

        expect(listed.single.notes, 1);
      },
    );
  });

  group('Given pebble_sync with one note, followed by the app,', () {
    late FakeApi api;
    late ServerBackend backend;
    late Heard<List<Project>> projects;

    setUp(() async {
      api = FakeApi()
        ..projectViews = [pebbleSyncView(notes: 1)]
        ..noteViews[5] = [
          wire.NoteView(
            id: '0b6f3c1e-8f2a-4d7b-9c55-3e1a2b4c6d70',
            projectId: 5,
            title: 'Retry window',
            text: 'Three tries, a minute apart.',
            updatedAt: DateTime.utc(2026, 11, 6, 10),
          ),
        ];
      backend = backendOver(api);
      projects = Heard(backend.watchProjects());
      await projects.next;
    });

    test('when its notes are read, '
        'then the app has the note as the server keeps it.', () async {
      final notes = await backend.notes(const ProjectId(5));

      expect(notes, [
        retryNote().copyWith(updatedAt: DateTime.utc(2026, 11, 6, 10)),
      ]);
    });

    test('when its note is deleted, '
        'then the server deletes it by its id.', () async {
      await backend.deleteNote('0b6f3c1e-8f2a-4d7b-9c55-3e1a2b4c6d70');

      expect(api.calls, [
        ['deleteNote', '0b6f3c1e-8f2a-4d7b-9c55-3e1a2b4c6d70'],
      ]);
    });

    test(
      'when its note is deleted, '
      'then the app lists the projects again, pebble_sync counting none.',
      () async {
        api.projectViews = [pebbleSyncView()];

        final relisted = projects.next;
        await backend.deleteNote('0b6f3c1e-8f2a-4d7b-9c55-3e1a2b4c6d70');
        final listed = await relisted;

        expect(listed.single.notes, 0);
      },
    );
  });
}
