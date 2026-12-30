import 'dart:async';
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_client/ruddr_client.dart' as wire;
import 'package:ruddr_flutter/src/model/picture.dart';
import 'package:ruddr_flutter/src/backend/backend.dart';
import 'package:ruddr_flutter/src/backend/server_backend.dart';
import 'package:ruddr_flutter/src/model/chat.dart';
import 'package:ruddr_flutter/src/model/project.dart';
import 'package:ruddr_flutter/src/model/thread.dart';

import '../support/fake_api.dart';
import '../support/heard.dart';
import '../support/wire_fixtures.dart';
import 'server_backend_test.dart' show backendOver, searchRow, snapshotOf;

/// pebble_sync as the server lists it: project 5, purple, with [notes].
wire.ProjectView pebbleSyncView({String name = 'pebble_sync', int notes = 0}) =>
    wire.ProjectView(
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
wire.ChatListRow retryFixInPebbleSync() => retryFixRow().copyWith(projectId: 5);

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

      expect(projects.map((project) => project.name), ['Larch', 'pebble_sync']);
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
      'when a note is saved whole in it, as to a server from before A608, which tells no count, '
      'then the app lists the projects again, pebble_sync counting it.',
      () async {
        api.projectViews = [pebbleSyncView(notes: 1)];

        await backend.saveNote(retryNote());
        await pumpEventQueue();

        expect(projects.said.last.single.notes, 1);
      },
    );

    test(
      "when a note's title is written in it and the server tells its count, "
      'then pebble_sync counts it, the projects read once, as they opened (A608).',
      () async {
        final read = api.projectListings;
        await backend.setNoteTitle(
          '0b6f3c1e-8f2a-4d7b-9c55-3e1a2b4c6d70',
          const ProjectId(5),
          'Retry window',
        );
        await api.tellProjects(
          wire.ProjectEvent(
            kind: wire.ProjectEventKind.changed,
            project: pebbleSyncView(notes: 1),
          ),
        );

        expect(
          (
            notes: projects.said.last.single.notes,
            readAgain: api.projectListings - read,
          ),
          (notes: 1, readAgain: 0),
        );
      },
    );
  });

  group(
    'Given pebble_sync with no notes, followed by the app, and a picture search.png,',
    () {
      late FakeApi api;
      late ServerBackend backend;
      final picture = YourImage(
        name: 'search.png',
        bytes: Uint8List.fromList([0x89, 0x50, 0x4E, 0x47, 1, 2]),
      );
      const kept = '20261106T143200.000Z-pasted-1432.png';

      setUp(() async {
        api = FakeApi()..projectViews = [pebbleSyncView()];
        backend = backendOver(api);
      });

      group(
        'when a note is saved naming a kept image followed by the new picture,',
        () {
          late Note saved;

          setUp(() async {
            saved = await backend.saveNote(
              retryNote().copyWith(
                text: 'Before [image 1], after [image 2]',
                images: [const NoteImage.kept(kept), NoteImage.added(picture)],
              ),
            );
          });

          test(
            'then the server gets the kept one by its id, an empty one for the picture, and its bytes.',
            () {
              expect(api.calls.last.skip(5), [kept, '']);
              expect(
                [
                  for (final images in api.savedNoteImages)
                    [for (final image in images) image.name],
                ],
                [
                  ['search.png'],
                ],
              );
              expect(
                [
                  for (final images in api.savedNoteImages)
                    for (final image in images)
                      image.bytes.buffer.asUint8List(
                        image.bytes.offsetInBytes,
                        image.bytes.lengthInBytes,
                      ),
                ],
                [picture.bytes],
              );
            },
          );

          test(
            'then the note comes back with each by its id, the picture with its bytes still.',
            () {
              expect(
                [for (final image in saved.images) (image.id, image.image)],
                [(kept, null), ('20261109T140500.000Z-search.png', picture)],
              );
            },
          );
        },
      );

      test("when a note's image is read, "
          "then the app gets its bytes from the note's.", () async {
        api.noteImages[(retryNote().id, kept)] = ByteData.sublistView(
          picture.bytes,
        );

        final read = await backend.readPicture(kept, InNote(retryNote().id));

        expect(read.bytes, picture.bytes);
      });
    },
  );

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
      'when its note is deleted on a server from before A608, which tells no count, '
      'then the app lists the projects again, pebble_sync counting none.',
      () async {
        api.projectViews = [pebbleSyncView()];

        await backend.deleteNote('0b6f3c1e-8f2a-4d7b-9c55-3e1a2b4c6d70');
        await pumpEventQueue();

        expect(projects.said.last.single.notes, 0);
      },
    );

    test(
      'when its note is posted as an issue on a server from before A608, which tells no count, '
      'then the app lists the projects again, pebble_sync counting none.',
      () async {
        api.projectViews = [pebbleSyncView()];

        await backend.postIssue(
          '0b6f3c1e-8f2a-4d7b-9c55-3e1a2b4c6d70',
          title: 'Retry window',
          body: 'Three tries, a minute apart.',
        );
        await pumpEventQueue();

        expect(projects.said.last.single.notes, 0);
      },
    );

    test('when its note is posted as an issue, '
        'then the server posts its title and text.', () async {
      await backend.postIssue(
        '0b6f3c1e-8f2a-4d7b-9c55-3e1a2b4c6d70',
        title: 'Retry window',
        body: 'Three tries, a minute apart.',
      );

      expect(api.calls, [
        [
          'postIssue',
          '0b6f3c1e-8f2a-4d7b-9c55-3e1a2b4c6d70',
          'Retry window',
          'Three tries, a minute apart.',
        ],
      ]);
    });

    test(
      'when its note is posted as an issue, holding a picture, and the server keeps it, '
      'then the server is told that it holds one, and the app that it stays (A618).',
      () async {
        api.posted = wire.PostedIssue(
          number: 12,
          url: 'https://github.com/acme/app/issues/12',
          noteStays: true,
        );

        final posted = await backend.postIssue(
          '0b6f3c1e-8f2a-4d7b-9c55-3e1a2b4c6d70',
          title: 'Retry window',
          body: 'Three tries, a minute apart.',
          holdsPictures: true,
        );

        expect(
          (told: api.calls.single.last, stays: posted.noteStays),
          (told: 'holds pictures', stays: true),
        );
      },
    );

    test('when its note is posted as an issue, '
        'then the app has the issue GitHub made.', () async {
      final posted = await backend.postIssue(
        '0b6f3c1e-8f2a-4d7b-9c55-3e1a2b4c6d70',
        title: 'Retry window',
        body: 'Three tries, a minute apart.',
      );

      expect(
        posted,
        PostedIssue(
          number: 12,
          url: Uri.parse('https://github.com/acme/app/issues/12'),
        ),
      );
    });

    test('when its note is posted as an issue and GitHub refuses it, '
        "then the app is refused in GitHub's words.", () async {
      api.postRefusal = 'GitHub refused it: issues are off';

      final posting = backend.postIssue(
        '0b6f3c1e-8f2a-4d7b-9c55-3e1a2b4c6d70',
        title: 'Retry window',
        body: 'Three tries, a minute apart.',
      );

      await expectLater(
        posting,
        throwsA(
          isA<Refused>().having(
            (refused) => refused.reason,
            'reason',
            'GitHub refused it: issues are off.',
          ),
        ),
      );
    });
  });
}
