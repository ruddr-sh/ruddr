import 'package:ruddr_server/src/generated/protocol.dart';
import 'package:test/test.dart';

import '../hc/support/waits.dart';
import '../integration/test_tools/serverpod_test_tools.dart';
import '../team/support/team_support.dart';
import 'support/state_world.dart';

/// A flag is a note an agent left (S150; flags.md): `ruddr state flag`
/// files it in its chat's project's Notes, naming the chat and the unit it
/// came from, and its chat's state keeps the same flag. Taking it out of
/// either place takes it out of both. The flags standing before S150 come
/// into Notes as they stood, with no dot; those taken out stay out.
void main() {
  withServerpod('A flag in its project\'s Notes', (sessionBuilder, endpoints) {
    group(
      'Given a coordinator named "Ruddr Coordinator", on the rail,',
      () {
        late StateWorld world;
        late Teammate coordinator;

        setUpAll(() async {
          world = await StateWorld.start(
            sessionBuilder,
            clock: DateTime(2026, 11, 20, 9),
          );
          coordinator = await world.coordinatorOf('flagged');
          await world.chats.agents.rename(
            coordinator.chatId,
            'Ruddr Coordinator',
          );
          final rail = world.rail();
          await until(
            () => rail.rowOf(coordinator.chatId)?.name == 'Ruddr Coordinator',
          );
        });

        group(
          'when it flags f-l179 "Your own edits in an agent\'s review" with "They show as the agent\'s own",',
          () {
            late List<NoteView> notes;

            setUpAll(() async {
              await world.state.flag(
                coordinator.token,
                'f-l179',
                'Your own edits in an agent\'s review',
                'They show as the agent\'s own',
              );
              notes = await world.notesOf(coordinator);
            });

            test(
              'then its project\'s Notes hold the flag, its title and line as the note\'s, at the flag\'s time.',
              () {
                expect(
                  [
                    for (final note in notes)
                      (note.title, note.text, note.updatedAt),
                  ],
                  [
                    (
                      'Your own edits in an agent\'s review',
                      'They show as the agent\'s own',
                      DateTime(2026, 11, 20, 9).toUtc(),
                    ),
                  ],
                );
              },
            );

            test(
              'then the note names the chat as the rail does, and unit L179 from the flag\'s id.',
              () {
                final by = notes.single.by!;
                expect(
                  (by.chatId, by.name, by.unit),
                  (coordinator.chatId, 'Ruddr Coordinator', 'L179'),
                );
              },
            );
          },
        );
      },
    );

    group('Given a coordinator that flagged ci "Windows CI is slow",', () {
      late StateWorld world;
      late Teammate coordinator;

      setUpAll(() async {
        world = await StateWorld.start(
          sessionBuilder,
          clock: DateTime(2026, 11, 20, 9),
        );
        coordinator = await world.coordinatorOf('reflagged');
        await world.state.flag(
          coordinator.token,
          'ci',
          'Windows CI is slow',
          'Since Monday',
        );
      });

      group(
        'when it flags ci again at 10:00 as "Windows CI is slower" with "Twice as slow since today",',
        () {
          late List<NoteView> notes;

          setUpAll(() async {
            world.clock = DateTime(2026, 11, 20, 10);
            await world.state.flag(
              coordinator.token,
              'ci',
              'Windows CI is slower',
              'Twice as slow since today',
            );
            notes = await world.notesOf(coordinator);
          });

          test(
            'then its one note takes the new words and time, naming no unit for an id with none.',
            () {
              expect(
                [
                  for (final note in notes)
                    (note.title, note.text, note.updatedAt, note.by?.unit),
                ],
                [
                  (
                    'Windows CI is slower',
                    'Twice as slow since today',
                    DateTime(2026, 11, 20, 10).toUtc(),
                    null,
                  ),
                ],
              );
            },
          );
        },
      );
    });

    group('Given a coordinator that flagged ci, filed in Notes,', () {
      late StateWorld world;
      late Teammate coordinator;

      setUpAll(() async {
        world = await StateWorld.start(
          sessionBuilder,
          clock: DateTime(2026, 11, 20, 9),
        );
        coordinator = await world.coordinatorOf('dropped');
        await world.state.flag(
          coordinator.token,
          'ci',
          'Windows CI is slow',
          'Since Monday',
        );
      });

      group('when its agent takes ci out of its chat\'s state,', () {
        late List<NoteView> before;
        late List<NoteView> after;

        setUpAll(() async {
          before = await world.notesOf(coordinator);
          await world.state.drop(coordinator.token, 'ci', null);
          after = await world.notesOf(coordinator);
        });

        test('then its note, filed before, is gone from Notes.', () {
          expect(
            [
              [for (final note in before) note.title],
              after,
            ],
            [
              ['Windows CI is slow'],
              isEmpty,
            ],
          );
        });
      });
    });

    group('Given a coordinator that flagged ci, filed in Notes,', () {
      late StateWorld world;
      late Teammate coordinator;

      setUpAll(() async {
        world = await StateWorld.start(
          sessionBuilder,
          clock: DateTime(2026, 11, 20, 9),
        );
        coordinator = await world.coordinatorOf('deleted');
        await world.state.flag(
          coordinator.token,
          'ci',
          'Windows CI is slow',
          'Since Monday',
        );
      });

      group('when you delete its note in Notes,', () {
        late StateBlockView flag;
        late String shown;
        late List<NoteView> notes;

        setUpAll(() async {
          final note = (await world.notesOf(coordinator)).single;
          world.clock = DateTime(2026, 11, 20, 9, 30);
          await world.projects.delete(note.id);
          flag = await world.viewOf(coordinator, 'ci');
          shown = await world.state.show(coordinator.token);
          notes = await world.notesOf(coordinator);
        });

        test(
          'then the chat\'s state has ci out of its panel at that time, its history kept with no line added.',
          () {
            expect(
              [flag.droppedAt, for (final line in flag.lines) line.text],
              [DateTime(2026, 11, 20, 9, 30).toUtc(), 'Since Monday'],
            );
          },
        );

        test('then its agent\'s state show no longer lists it.', () {
          expect(shown, isNot(contains('flag: ci')));
        });

        test('then the note is gone from Notes.', () {
          expect(notes, isEmpty);
        });
      });
    });

    group('Given a coordinator whose flag ci was taken out,', () {
      late StateWorld world;
      late Teammate coordinator;
      late String before;

      setUpAll(() async {
        world = await StateWorld.start(
          sessionBuilder,
          clock: DateTime(2026, 11, 20, 9),
        );
        coordinator = await world.coordinatorOf('returned');
        await world.state.flag(
          coordinator.token,
          'ci',
          'Windows CI is slow',
          'Since Monday',
        );
        before = (await world.notesOf(coordinator)).single.id;
        await world.state.drop(coordinator.token, 'ci', null);
      });

      group('when it flags ci again with "Slower again",', () {
        late List<NoteView> notes;

        setUpAll(() async {
          await world.state.flag(
            coordinator.token,
            'ci',
            'Windows CI is slow',
            'Slower again',
          );
          notes = await world.notesOf(coordinator);
        });

        test('then Notes hold it again as a new note.', () {
          expect(
            [for (final note in notes) (note.text, note.id == before)],
            [('Slower again', false)],
          );
        });
      });
    });

    group(
      'Given a server from before S150 whose coordinator flagged f-a1 at 08:00 and took out its flag f-b2, beside your note saved at 08:30,',
      () {
        const yours = '0b7f6a1e-2c3d-4e5f-8a9b-0c1d2e3f4a50';
        late StateWorld world;
        late Teammate coordinator;

        setUpAll(() async {
          world = await StateWorld.start(
            sessionBuilder,
            clock: DateTime(2026, 11, 20, 8),
            filesFlags: false,
          );
          coordinator = await world.coordinatorOf('migrated');
          await world.state.flag(
            coordinator.token,
            'f-a1',
            'Stood',
            'It stands',
          );
          await world.state.flag(
            coordinator.token,
            'f-b2',
            'Taken out',
            'It went',
          );
          await world.state.drop(coordinator.token, 'f-b2', null);
          world.clock = DateTime(2026, 11, 20, 8, 30);
          await world.projects.save(
            NoteView(
              id: yours,
              projectId: world.projectOf(coordinator),
              title: 'Mine',
              text: '',
            ),
          );
        });

        group('when the server starts with S150 at 09:00,', () {
          late List<NoteView> notes;
          late ProjectView project;

          setUpAll(() async {
            await world.restart(
              at: DateTime(2026, 11, 20, 9),
              filesFlags: true,
            );
            notes = await world.notesOf(coordinator);
            project = await world.projectViewOf(coordinator);
          });

          test(
            'then Notes hold f-a1 as it stood, at its time, with its chat and unit, after yours, and not f-b2.',
            () {
              expect(
                [
                  for (final note in notes)
                    (
                      note.title,
                      note.text,
                      note.updatedAt,
                      note.by?.chatId,
                      note.by?.unit,
                    ),
                ],
                [
                  (
                    'Mine',
                    '',
                    DateTime(2026, 11, 20, 8, 30).toUtc(),
                    null,
                    null,
                  ),
                  (
                    'Stood',
                    'It stands',
                    DateTime(2026, 11, 20, 8).toUtc(),
                    coordinator.chatId,
                    'A1',
                  ),
                ],
              );
            },
          );

          test(
            'then its project\'s flags count as seen at the start, so f-a1 comes with no dot.',
            () {
              expect(project.flagsSeenAt, DateTime(2026, 11, 20, 9).toUtc());
            },
          );
        });
      },
    );

    group(
      'Given a flag ci filed in Notes and since taken out of its chat\'s state by a server from before S150,',
      () {
        late StateWorld world;
        late Teammate coordinator;

        setUpAll(() async {
          world = await StateWorld.start(
            sessionBuilder,
            clock: DateTime(2026, 11, 20, 9),
          );
          coordinator = await world.coordinatorOf('left');
          await world.state.flag(
            coordinator.token,
            'ci',
            'Windows CI is slow',
            'Since Monday',
          );
          await world.restart(filesFlags: false);
          await world.state.drop(coordinator.token, 'ci', null);
        });

        group('when the server starts with S150 again,', () {
          late List<NoteView> before;
          late List<NoteView> after;

          setUpAll(() async {
            before = await world.notesOf(coordinator);
            await world.restart(filesFlags: true);
            after = await world.notesOf(coordinator);
          });

          test('then the note left standing goes from Notes.', () {
            expect(
              [
                [for (final note in before) note.title],
                after,
              ],
              [
                ['Windows CI is slow'],
                isEmpty,
              ],
            );
          });
        });
      },
    );

    group(
      'Given a flag ci filed in Notes at 09:00 as "Old title" with "Old line", whose next write at 10:00, "New title" with "New line", stopped before its state row was kept,',
      () {
        late StateWorld world;
        late Teammate coordinator;
        late Object? stopped;
        var stopping = false;

        setUpAll(() async {
          world = await StateWorld.start(
            sessionBuilder,
            clock: DateTime(2026, 11, 20, 9),
            stateSessions: <T>(action) async {
              if (stopping && T == StateBlock) {
                stopping = false;
                throw StateError('the server stopped');
              }
              return action(sessionBuilder.build());
            },
          );
          coordinator = await world.coordinatorOf('stopped');
          await world.state.flag(
            coordinator.token,
            'ci',
            'Old title',
            'Old line',
          );
          world.clock = DateTime(2026, 11, 20, 10);
          stopping = true;
          stopped = await failureOf(
            () => world.state.flag(
              coordinator.token,
              'ci',
              'New title',
              'New line',
            ),
          );
        });

        group('when the server starts again at 11:00,', () {
          late List<NoteView> notes;

          setUpAll(() async {
            await world.restart(at: DateTime(2026, 11, 20, 11));
            notes = await world.notesOf(coordinator);
          });

          test(
            'then the write that stopped had failed as the server stopped.',
            () {
              expect(
                stopped,
                isA<StateError>().having(
                  (error) => error.message,
                  'message',
                  'the server stopped',
                ),
              );
            },
          );

          test(
            'then its note takes the version its chat\'s state kept, at its time.',
            () {
              expect(
                [
                  for (final note in notes)
                    (note.title, note.text, note.updatedAt),
                ],
                [('New title', 'New line', DateTime(2026, 11, 20, 10).toUtc())],
              );
            },
          );
        });
      },
    );

    group(
      'Given a server that filed the flags standing from before S150,',
      () {
        late StateWorld world;
        late Teammate coordinator;

        setUpAll(() async {
          world = await StateWorld.start(
            sessionBuilder,
            clock: DateTime(2026, 11, 20, 8),
            filesFlags: false,
          );
          coordinator = await world.coordinatorOf('twice');
          await world.state.flag(
            coordinator.token,
            'f-a1',
            'Stood',
            'It stands',
          );
          await world.restart(at: DateTime(2026, 11, 20, 9), filesFlags: true);
        });

        group('when the server starts again,', () {
          late List<NoteView> notes;

          setUpAll(() async {
            await world.restart(at: DateTime(2026, 11, 20, 10));
            notes = await world.notesOf(coordinator);
          });

          test('then Notes still hold one note of the flag.', () {
            expect([for (final note in notes) note.title], ['Stood']);
          });
        });
      },
    );
    // Its agents' records take hc's word as it comes, on writes of their
    // own beside the test's (S168), as the other state tests have it.
  }, rollbackDatabase: RollbackDatabase.disabled);
}
