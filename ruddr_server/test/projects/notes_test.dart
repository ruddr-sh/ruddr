import 'dart:async';

import 'package:ruddr_server/src/generated/protocol.dart';
import 'package:ruddr_server/src/projects/project_service.dart';
import 'package:ruddr_server/src/services.dart';
import 'package:serverpod/serverpod.dart' show Session;
import 'package:test/test.dart';

import '../hc/support/waits.dart' show untilDone;
import '../integration/test_tools/serverpod_test_tools.dart';
import '../team/support/team_support.dart' show agentError, failureOf;
import 'support/folders.dart';
import '../support/sessions.dart';

// The database is the file's, so each scenario's notes have ids of their own.
void main() {
  withServerpod('Notes', (builder, endpoints) {
    /// The projects and their notes, started, with one project made of a
    /// scratch folder [name]. Returns the service and that project's id.
    Future<(ProjectService, int)> projectNamed(String name) async {
      final projects = ProjectService(
        withSession: <T>(action) => action(builder.build()),
      );
      await projects.start();
      return (
        projects,
        (await projects.projectFor(await scratchFolder(name)))!,
      );
    }

    NoteView note(String id, int projectId, String title, {String? text}) =>
        NoteView(id: id, projectId: projectId, title: title, text: text ?? '');

    group('Given a project with notes "First" then "Second" saved,', () {
      const first = '0b7f6a1e-2c3d-4e5f-8a9b-0c1d2e3f4a01';
      const second = '1c8a7b2f-3d4e-4f60-9b0c-1d2e3f4a5b01';
      late ProjectService projects;
      late int projectId;

      setUpAll(() async {
        (projects, projectId) = await projectNamed('listed');
        await projects.save(note(first, projectId, 'First'));
        await projects.save(note(second, projectId, 'Second'));
      });

      test(
        'when you list them, '
        'then the last updated comes first.',
        () async {
          final listed = await projects.notes(projectId);

          expect([for (final n in listed) n.title], ['Second', 'First']);
        },
      );
    });

    group('Given a project with notes "First" then "Second" saved,', () {
      const first = '0b7f6a1e-2c3d-4e5f-8a9b-0c1d2e3f4a02';
      const second = '1c8a7b2f-3d4e-4f60-9b0c-1d2e3f4a5b02';
      late ProjectService projects;
      late int projectId;

      setUpAll(() async {
        (projects, projectId) = await projectNamed('resaved');
        await projects.save(note(first, projectId, 'First'));
        await projects.save(note(second, projectId, 'Second'));
      });

      group('when "First" is saved again as "First, again",', () {
        late List<NoteView> listed;

        setUpAll(() async {
          await projects.save(note(first, projectId, 'First, again'));
          listed = await projects.notes(projectId);
        });

        test('then it overwrites the note, and comes first.', () {
          expect(
            [for (final n in listed) (n.id, n.title)],
            [(first, 'First, again'), (second, 'Second')],
          );
        });
      });
    });

    group('Given a project,', () {
      late ProjectService projects;
      late int projectId;

      setUpAll(() async {
        (projects, projectId) = await projectNamed('timed');
      });

      test(
        'when a note is saved with a time of its own, '
        'then it keeps the server\'s.',
        () async {
          final before = DateTime.now().toUtc();
          final saved = await projects.save(
            note(
              '0b7f6a1e-2c3d-4e5f-8a9b-0c1d2e3f4a03',
              projectId,
              'Timed',
            ).copyWith(updatedAt: DateTime.utc(2001)),
          );

          // On disk to the millisecond.
          expect(
            saved.updatedAt!.millisecondsSinceEpoch,
            greaterThanOrEqualTo(before.millisecondsSinceEpoch),
          );
        },
      );
    });

    group('Given a project whose note "Gone" was deleted,', () {
      const gone = '0b7f6a1e-2c3d-4e5f-8a9b-0c1d2e3f4a04';
      late ProjectService projects;
      late int projectId;

      setUpAll(() async {
        (projects, projectId) = await projectNamed('deleted');
        await projects.save(note(gone, projectId, 'Gone', text: 'Words'));
        await projects.delete(gone);
      });

      group('when another device saves it again,', () {
        late Object? failure;
        late List<NoteView> listed;
        late List<Note> stored;

        setUpAll(() async {
          failure = await failureOf(
            () => projects.save(note(gone, projectId, 'Back')),
          );
          listed = await projects.notes(projectId);
          stored = await Note.db.find(
            builder.build(),
            where: (t) => t.uuid.equals(gone),
          );
        });

        test('then the save is refused as gone.', () {
          expect(
            failure,
            agentError(AgentErrorKind.gone, 'note $gone was deleted'),
          );
        });

        test('then the list doesn\'t show it.', () {
          expect(listed, isEmpty);
        });

        test('then only its id stays on disk, without its words.', () {
          expect(
            [for (final n in stored) (n.title, n.text, n.deletedAt != null)],
            [('', '', true)],
          );
        });
      });
    });

    group('Given a project,', () {
      late ProjectService projects;
      late int projectId;

      setUpAll(() async {
        (projects, projectId) = await projectNamed('refused');
      });

      test(
        'when a note is saved with an id that is no UUID v4, '
        'then the save is refused as invalid.',
        () async {
          final failure = await failureOf(
            () => projects.save(note('note-1', projectId, 'Bad')),
          );

          expect(
            failure,
            agentError(
              AgentErrorKind.invalid,
              'a note\'s id is a UUID v4, not note-1',
            ),
          );
        },
      );

      test(
        'when a note is saved to a project there is none of, '
        'then the save is refused as not found.',
        () async {
          final failure = await failureOf(
            () => projects.save(
              note('1c8a7b2f-3d4e-4f60-9b0c-1d2e3f4a5b05', 1000000, 'Lost'),
            ),
          );

          expect(
            failure,
            agentError(AgentErrorKind.notFound, 'no project 1000000'),
          );
        },
      );

      test(
        'when a note no one saved is deleted, '
        'then it is refused as not found.',
        () async {
          const never = '2d9b8c30-4e5f-4071-8c1d-2e3f4a5b6c05';

          final failure = await failureOf(() => projects.delete(never));

          expect(
            failure,
            agentError(AgentErrorKind.notFound, 'no note $never'),
          );
        },
      );
    });

    group('Given two projects, the first with note "Mine",', () {
      const mine = '0b7f6a1e-2c3d-4e5f-8a9b-0c1d2e3f4a06';
      late ProjectService projects;
      late int first;
      late int other;

      setUpAll(() async {
        (projects, first) = await projectNamed('mine');
        other = (await projects.projectFor(await scratchFolder('theirs')))!;
        await projects.save(note(mine, first, 'Mine'));
      });

      test(
        'when it is saved into the second, '
        'then the save is refused: a note stays in its project.',
        () async {
          final failure = await failureOf(
            () => projects.save(note(mine, other, 'Moved')),
          );

          expect(
            failure,
            agentError(
              AgentErrorKind.invalid,
              'note $mine is project $first\'s',
            ),
          );
        },
      );
    });

    group(
      'Given a project with notes "Kept" and "Dropped", the second deleted, served,',
      () {
        late int projectId;

        setUpAll(() async {
          final ProjectService projects;
          (projects, projectId) = await projectNamed('counted');
          await projects.save(
            note('0b7f6a1e-2c3d-4e5f-8a9b-0c1d2e3f4a07', projectId, 'Kept'),
          );
          const dropped = '1c8a7b2f-3d4e-4f60-9b0c-1d2e3f4a5b07';
          await projects.save(note(dropped, projectId, 'Dropped'));
          await projects.delete(dropped);
          RuddrServices.projects = projects;
          addTearDown(() => RuddrServices.projects = null);
        });

        test(
          'when the app lists the projects, '
          'then that project counts one note.',
          () async {
            final listed = await endpoints.projects.list(asOwner(builder));

            expect(listed.singleWhere((p) => p.id == projectId).notes, 1);
          },
        );

        test(
          'when the app lists that project\'s notes, '
          'then it gets "Kept" alone.',
          () async {
            final listed = await endpoints.notes.list(
              asOwner(builder),
              projectId,
            );

            expect([for (final n in listed) n.title], ['Kept']);
          },
        );
      },
    );

    group(
      'Given a project kept on disk, served, and the server still reading its projects,',
      () {
        late Project kept;
        late Completer<void> release;
        late Future<void> starting;

        setUpAll(() async {
          kept = await Project.db.insertRow(
            builder.build(),
            Project(
              name: 'kept',
              folder: await scratchFolder('kept'),
              palette: ProjectPalette.teal,
              createdAt: DateTime.now().toUtc(),
            ),
          );
          release = Completer<void>();
          addTearDown(() {
            if (!release.isCompleted) release.complete();
          });
          final reading = Completer<void>();
          final projects = ProjectService(
            withSession: <T>(Future<T> Function(Session) action) async {
              if (T == _typeOf<List<Project>>() && !reading.isCompleted) {
                reading.complete();
                await release.future;
              }
              return action(builder.build());
            },
          );
          RuddrServices.projects = projects;
          addTearDown(() => RuddrServices.projects = null);
          starting = projects.start();
          await untilDone(reading.future, 'the server\'s read of its projects');
        });

        group('when the app lists its notes before that read ends,', () {
          late Object? outcome;

          setUpAll(() async {
            final requested = endpoints.notes
                .list(asOwner(builder), kept.id!)
                .then<Object?>((notes) => notes, onError: (Object e) => e);
            release.complete();
            await starting;
            outcome = await requested;
          });

          test('then it gets them, none, rather than a refusal.', () {
            expect(
              outcome,
              isA<List<NoteView>>().having((n) => n, 'notes', isEmpty),
            );
          });
        });
      },
    );

    group('Given a project,', () {
      late ProjectService projects;
      late int projectId;

      setUpAll(() async {
        (projects, projectId) = await projectNamed('raced');
      });

      test(
        'when two devices save one new note at once, '
        'then it is one note, the last save\'s.',
        () async {
          const raced = '0b7f6a1e-2c3d-4e5f-8a9b-0c1d2e3f4a08';
          await Future.wait([
            projects.save(note(raced, projectId, 'Phone')),
            projects.save(note(raced, projectId, 'Desk')),
          ]);

          expect(
            [for (final n in await projects.notes(projectId)) n.title],
            ['Desk'],
          );
        },
      );
    });
  }, rollbackDatabase: RollbackDatabase.disabled);
}

Type _typeOf<T>() => T;
