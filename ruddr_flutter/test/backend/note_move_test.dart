import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_client/ruddr_client.dart' as wire;
import 'package:ruddr_flutter/src/backend/backend.dart';
import 'package:ruddr_flutter/src/backend/server_backend.dart';
import 'package:ruddr_flutter/src/model/project.dart';
import 'package:ruddr_flutter/src/shell/notes_state.dart';

import '../support/fake_api.dart';
import '../support/heard.dart';
import 'projects_test.dart' show larchView, pebbleSyncView;
import 'server_backend_test.dart' show backendOver;

// A note moved on another device (S501): the server's stream tells both
// projects with their counts and when a note last moved, which the app
// shows, newer than its last listing of them, and its open Notes read
// again, whatever their counts.

/// pebble_sync's note "Move this note", which a phone moves to Larch.
final original = wire.NoteView(
  id: 'ab947f44-a42b-488a-8775-306d07a6b618',
  projectId: 5,
  title: 'Move this note',
  text: 'Details for Larch',
);

/// pebble_sync's note "Another note", which a phone saves there.
final another = wire.NoteView(
  id: 'ab947f44-a42b-488a-8775-306d07a6b619',
  projectId: 5,
  title: 'Another note',
  text: 'Details for pebble_sync',
);

/// The titles of the notes [notes] shows.
List<String> titlesIn(Notes notes) => [
  for (final note in notes.notes) note.title,
];

void main() {
  group(
    'Given pebble_sync counting one note and Larch none, as the server listed them and its stream told them, followed by the app,',
    () {
      late FakeApi api;
      late Heard<List<Project>> projects;

      setUp(() async {
        api = FakeApi()..projectViews = [pebbleSyncView(notes: 1), larchView()];
        projects = Heard(backendOver(api).watchProjects());
        await projects.next;
        await api.tellProjects(
          wire.ProjectEvent(
            kind: wire.ProjectEventKind.snapshot,
            projects: api.projectViews,
          ),
        );
      });

      test(
        'when the stream tells pebble_sync with no note, then Larch with one, as a move does, '
        'then the app counts pebble_sync none and Larch one.',
        () async {
          await api.tellProjects(
            wire.ProjectEvent(
              kind: wire.ProjectEventKind.changed,
              project: pebbleSyncView(),
            ),
          );
          await api.tellProjects(
            wire.ProjectEvent(
              kind: wire.ProjectEventKind.changed,
              project: larchView().copyWith(notes: 1),
            ),
          );

          expect(
            {
              for (final project in projects.said.last)
                project.name: project.notes,
            },
            {'pebble_sync': 0, 'Larch': 1},
          );
        },
      );
    },
  );

  group(
    'Given pebble_sync\'s note "Move this note" counted, listed and told, and its Notes and Larch\'s open on the app,',
    () {
      late FakeApi api;
      late ProviderSubscription<Notes> source;
      late ProviderSubscription<Notes> destination;

      setUp(() async {
        api = FakeApi()
          ..projectViews = [pebbleSyncView(notes: 1), larchView()]
          ..noteViews[5] = [original];
        final container = ProviderContainer(
          overrides: [backendProvider.overrideWithValue(ServerBackend(api))],
        );
        addTearDown(container.dispose);
        source = container.listen(notesProvider(const ProjectId(5)), (_, _) {});
        destination = container.listen(
          notesProvider(const ProjectId(1)),
          (_, _) {},
        );
        await pumpEventQueue();
        await api.tellProjects(
          wire.ProjectEvent(
            kind: wire.ProjectEventKind.snapshot,
            projects: api.projectViews,
          ),
        );
      });

      test(
        'when a phone saves "Another note" there, and moves "Move this note" to Larch, the stream telling pebble_sync still with one note, '
        'then pebble_sync\'s Notes show "Another note" alone, and Larch\'s "Move this note".',
        () async {
          final movedAt = DateTime.utc(2026, 12, 16, 22);
          api.noteViews[5] = [another];
          api.noteViews[1] = [original.copyWith(projectId: 1)];
          await api.tellProjects(
            wire.ProjectEvent(
              kind: wire.ProjectEventKind.changed,
              project: pebbleSyncView(notes: 1).copyWith(notesMovedAt: movedAt),
            ),
          );
          await api.tellProjects(
            wire.ProjectEvent(
              kind: wire.ProjectEventKind.changed,
              project: larchView().copyWith(notes: 1, notesMovedAt: movedAt),
            ),
          );

          expect(
            [titlesIn(source.read()), titlesIn(destination.read())],
            [
              ['Another note'],
              ['Move this note'],
            ],
          );
        },
      );
    },
  );
}
