import 'dart:io';

import 'package:ruddr_server/src/chats/box_drafts.dart' show DraftTyped;
import 'package:ruddr_server/src/chats/chat_images.dart';
import 'package:ruddr_server/src/generated/protocol.dart';
import 'package:ruddr_server/src/projects/project_service.dart';
import 'package:serverpod/serverpod.dart' show Session, Uuid;
import 'package:test/test.dart';

import '../decisions/support/decision_world.dart' show pngImage;
import '../integration/test_tools/serverpod_test_tools.dart';
import '../team/support/team_support.dart' show agentError, failureOf;
import 'support/folders.dart';

// A note's change says what changed and nothing else (A608): its title, its
// words, a picture put in or taken out. Each is put on the note as it stands,
// so that what two devices do to it at once all stands, and of two titles, or
// of two devices' words, the one typed last. The database is the file's, so
// each test's note has an id of its own.

/// [hour]:[minute] on the day of these tests.
DateTime at(int hour, [int minute = 0]) =>
    DateTime.utc(2026, 12, 27, hour, minute);

/// A server's notes, by a clock the test sets.
final class NotesWorld {
  NotesWorld._(this.projects, this._images, this.kestrel, this.basalt);

  static DateTime _now = at(9);

  static Future<NotesWorld> started(
    Future<T> Function<T>(Future<T> Function(Session session) action) session,
  ) async {
    _now = at(9);
    final images = await scratchFolder('images');
    final projects = ProjectService(
      withSession: session,
      images: ChatImages(directory: images),
      now: () => _now,
    );
    await projects.start();
    return NotesWorld._(
      projects,
      images,
      (await projects.projectFor(await scratchFolder('kestrel')))!,
      (await projects.projectFor(await scratchFolder('basalt')))!,
    );
  }

  final ProjectService projects;
  final String _images;
  final int kestrel;
  final int basalt;

  /// It's [now].
  void its(DateTime now) => _now = now;

  /// What a device held since [typed], over revision [over], as it says it now,
  /// and which of its writes it is, [write], where it counts them.
  DraftTyped held(DateTime typed, {required int? over, DraftWrite? write}) =>
      (ago: _now.difference(typed), over: over, write: write);

  /// The note [id] as project [projectId] lists it.
  Future<NoteView> noteIn(int projectId, String id) async =>
      (await projects.notes(projectId)).singleWhere((note) => note.id == id);

  /// How many pictures note [id] has on the disk.
  int filesOf(String id) {
    final folder = Directory('$_images/notes/$id');
    return folder.existsSync() ? folder.listSync().length : 0;
  }
}

void main() {
  withServerpod('A note\'s changes', (builder, endpoints) {
    Future<NotesWorld> started() => NotesWorld.started(
      <T>(action) => action(builder.build()),
    );

    /// kestrel's note [id], Belt, its words Like this: Soon., saved at 9:00.
    Future<NoteView> belt(NotesWorld world, String id) => world.projects.save(
      NoteView(
        id: id,
        projectId: world.kestrel,
        title: 'Belt',
        text: 'Like this: Soon.',
      ),
    );

    group(
      'Given the note Belt, a phone and a PC that both know it, and no connection on either,',
      () {
        late String id;
        late NotesWorld world;
        late int known;

        setUp(() async {
          id = const Uuid().v4();
          world = await started();
          known = (await belt(world, id)).rev!;
        });

        test(
          'when the title is typed on the phone and then the words on the PC, and the phone is back first, '
          'then both stand.',
          () async {
            world.its(at(11));
            await world.projects.setTitle(
              id,
              world.kestrel,
              'Drive belt',
              typed: world.held(at(10), over: known),
            );
            await world.projects.setWords(
              id,
              world.kestrel,
              'It slips.',
              typed: world.held(at(10, 1), over: known),
            );

            final note = await world.noteIn(world.kestrel, id);
            expect((note.title, note.text), ('Drive belt', 'It slips.'));
          },
        );

        test(
          'when the title is typed on the phone and then the words on the PC, and the PC is back first, '
          'then both stand.',
          () async {
            world.its(at(11));
            await world.projects.setWords(
              id,
              world.kestrel,
              'It slips.',
              typed: world.held(at(10, 1), over: known),
            );
            await world.projects.setTitle(
              id,
              world.kestrel,
              'Drive belt',
              typed: world.held(at(10), over: known),
            );

            final note = await world.noteIn(world.kestrel, id);
            expect((note.title, note.text), ('Drive belt', 'It slips.'));
          },
        );

        test(
          'when the phone types a title at 10:00 and words at 10:02, the PC both at 10:01, and the PC is back first, '
          "then the PC's title and the phone's words stand.",
          () async {
            world.its(at(11));
            await world.projects.setTitle(
              id,
              world.kestrel,
              'PC title',
              typed: world.held(at(10, 1), over: known),
            );
            await world.projects.setWords(
              id,
              world.kestrel,
              'PC words.',
              typed: world.held(at(10, 1), over: known),
            );
            await world.projects.setTitle(
              id,
              world.kestrel,
              'Phone title',
              typed: world.held(at(10), over: known),
            );
            await world.projects.setWords(
              id,
              world.kestrel,
              'Phone words.',
              typed: world.held(at(10, 2), over: known),
            );

            final note = await world.noteIn(world.kestrel, id);
            expect((note.title, note.text), ('PC title', 'Phone words.'));
          },
        );
      },
    );

    group('Given the note Belt, its title typed again at 10:00,', () {
      late String id;
      late NotesWorld world;
      late int before;
      late int since;

      setUp(() async {
        id = const Uuid().v4();
        world = await started();
        before = (await belt(world, id)).rev!;
        world.its(at(10));
        since = (await world.projects.setTitle(
          id,
          world.kestrel,
          'Drive belt',
        )).rev!;
        world.its(at(11));
      });

      test(
        'when a device that knew it brings a title typed at 9:30 by its clock, '
        'then that one stands.',
        () async {
          final note = await world.projects.setTitle(
            id,
            world.kestrel,
            'The belt',
            typed: world.held(at(9, 30), over: since),
          );

          expect(note.title, 'The belt');
        },
      );

      group('when a device that did not brings one typed at 9:30,', () {
        late NoteView note;

        setUp(() async {
          note = await world.projects.setTitle(
            id,
            world.kestrel,
            'The belt',
            typed: world.held(at(9, 30), over: before),
          );
        });

        test('then the title stays.', () {
          expect(note.title, 'Drive belt');
        });

        test('then it is no change of the note.', () {
          expect(note.rev, since);
        });
      });

      test('when a device that did not know it brings words typed at 9:30, '
          'then those stand.', () async {
        final note = await world.projects.setWords(
          id,
          world.kestrel,
          'It slips.',
          typed: world.held(at(9, 30), over: before),
        );

        expect(note.text, 'It slips.');
      });
    });

    group(
      'Given the note Belt, "Drive" and then "Drive belt" typed as its title on the phone, "It" and then "It slips." as its words, the first of each held by a network that went silent,',
      () {
        late String id;
        late NotesWorld world;
        late int known;

        /// The phone's write numbered [count] by its own count.
        DraftWrite phones(int count) =>
            DraftWrite(device: 'phone', count: count);

        setUp(() async {
          id = const Uuid().v4();
          world = await started();
          known = (await belt(world, id)).rev!;
          world.its(at(11));
        });

        test(
          'when the first of each comes, the server restarts, and the last of each comes, '
          'then the note is titled Drive belt and says It slips..',
          () async {
            await world.projects.setTitle(
              id,
              world.kestrel,
              'Drive',
              typed: (ago: null, over: null, write: phones(1)),
            );
            await world.projects.setWords(
              id,
              world.kestrel,
              'It',
              typed: (ago: null, over: null, write: phones(2)),
            );
            final again = await started();
            again.its(at(11, 1));
            await again.projects.setTitle(
              id,
              world.kestrel,
              'Drive belt',
              typed: again.held(at(10), over: known, write: phones(3)),
            );
            await again.projects.setWords(
              id,
              world.kestrel,
              'It slips.',
              typed: again.held(at(10), over: known, write: phones(4)),
            );

            final note = await again.noteIn(world.kestrel, id);
            expect((note.title, note.text), ('Drive belt', 'It slips.'));
          },
        );

        test(
          'when the last of each comes, and then the first of each, '
          'then the note is titled Drive belt and says It slips..',
          () async {
            await world.projects.setTitle(
              id,
              world.kestrel,
              'Drive belt',
              typed: world.held(at(10), over: known, write: phones(3)),
            );
            await world.projects.setWords(
              id,
              world.kestrel,
              'It slips.',
              typed: world.held(at(10), over: known, write: phones(4)),
            );
            await world.projects.setTitle(
              id,
              world.kestrel,
              'Drive',
              typed: (ago: null, over: null, write: phones(1)),
            );
            await world.projects.setWords(
              id,
              world.kestrel,
              'It',
              typed: (ago: null, over: null, write: phones(2)),
            );

            final note = await world.noteIn(world.kestrel, id);
            expect((note.title, note.text), ('Drive belt', 'It slips.'));
          },
        );
      },
    );

    group(
      'Given the note Belt, a photo on its way to it from the phone, after Like this:,',
      () {
        late String id;
        late NotesWorld world;

        setUp(() async {
          id = const Uuid().v4();
          world = await started();
          await belt(world, id);
        });

        Future<NoteView> photoArrives() => world.projects.addPicture(
          id,
          world.kestrel,
          'photo',
          pngImage('belt.png'),
          after: 'Like this:',
        );

        test('when it arrives, '
            'then it stands there, and no word moved.', () async {
          final note = await photoArrives();

          expect(note.text, 'Like this:[image 1] Soon.');
        });

        test('when the PC writes more after it, and it arrives, '
            'then it stands there in the new words.', () async {
          await world.projects.setWords(
            id,
            world.kestrel,
            'Like this: Soon. Or never.',
          );
          final note = await photoArrives();

          expect(note.text, 'Like this:[image 1] Soon. Or never.');
        });

        test(
          'when the PC writes other words, and it arrives, '
          'then it stands after them.',
          () async {
            await world.projects.setWords(id, world.kestrel, 'It slips.');
            final note = await photoArrives();

            expect(note.text, 'It slips.[image 1]');
          },
        );

        test(
          'when it arrives, and the PC, which never heard of it, writes other words, '
          'then the note has those words and the photo.',
          () async {
            await photoArrives();
            final note = await world.projects.setWords(
              id,
              world.kestrel,
              'It slips.',
            );

            expect(note.text, 'It slips.[image 1]');
          },
        );

        test(
          'when it arrives, and the phone writes words before it, '
          'then it stands where the phone shows it.',
          () async {
            await photoArrives();
            final note = await world.projects.setWords(
              id,
              world.kestrel,
              'Look, like this: Soon.',
              places: [NotePlace(placement: 'photo', at: 16)],
            );

            expect(note.text, 'Look, like this:[image 1] Soon.');
          },
        );

        test('when the PC changes the title, and it arrives, '
            'then both stand.', () async {
          await world.projects.setTitle(id, world.kestrel, 'Drive belt');
          final note = await photoArrives();

          expect(
            (note.title, note.text),
            ('Drive belt', 'Like this:[image 1] Soon.'),
          );
        });

        test('when the PC moves the note, and it arrives, '
            'then it is in the note where that is now.', () async {
          await world.projects.move(id, world.basalt);
          await photoArrives();

          final note = await world.noteIn(world.basalt, id);
          expect(note.text, 'Like this:[image 1] Soon.');
        });

        test('when the PC deletes the note, and it arrives, '
            'then it is refused, and nothing of it is kept.', () async {
          await world.projects.delete(id);
          final error = await failureOf(photoArrives);

          expect(
            error,
            agentError(AgentErrorKind.gone, 'note $id was deleted'),
          );
          expect(world.filesOf(id), 0);
        });

        test('when it arrives twice, its first answer lost, '
            'then the note has it once.', () async {
          await photoArrives();
          final note = await photoArrives();

          expect(note.placements, ['photo']);
          expect(world.filesOf(id), 1);
        });
      },
    );

    group('Given the note Belt with one photo in it twice,', () {
      late String id;
      late NotesWorld world;

      setUp(() async {
        id = const Uuid().v4();
        world = await started();
        await belt(world, id);
        await world.projects.addPicture(
          id,
          world.kestrel,
          'first',
          pngImage('belt.png'),
          after: 'Like this:',
        );
        await world.projects.addPicture(
          id,
          world.kestrel,
          'second',
          pngImage('belt.png'),
          after: 'Like this: Soon.',
        );
      });

      group('when the first is taken out,', () {
        late NoteView note;

        setUp(() async => note = await world.projects.takePicture(id, 'first'));

        test('then the second stands where it was.', () {
          expect(
            [note.text, note.placements],
            [
              'Like this: Soon.[image 1]',
              ['second'],
            ],
          );
        });

        test('then its picture is still served.', () async {
          final bytes = await world.projects.image(id, note.images!.single);

          expect(bytes.lengthInBytes, greaterThan(0));
        });
      });

      test(
        'when the first is taken out, and a device that still shows it writes words, '
        'then it does not come back.',
        () async {
          await world.projects.takePicture(id, 'first');
          final note = await world.projects.setWords(
            id,
            world.kestrel,
            'It slips.',
            places: [
              NotePlace(placement: 'first', at: 0),
              NotePlace(placement: 'second', at: 9),
            ],
          );

          expect(
            [note.text, note.placements],
            [
              'It slips.[image 1]',
              ['second'],
            ],
          );
        },
      );

      test('when both are taken out, '
          'then nothing of it is on the disk.', () async {
        await world.projects.takePicture(id, 'first');
        await world.projects.takePicture(id, 'second');

        expect(world.filesOf(id), 0);
      });
    });

    group('Given no note yet, on a new one of the phone\'s in kestrel,', () {
      late String id;
      late NotesWorld world;

      setUp(() async {
        id = const Uuid().v4();
        world = await started();
        world.its(at(11));
      });

      test('when its photo arrives, with no title and no words, '
          'then kestrel has the note with the photo.', () async {
        await world.projects.addPicture(
          id,
          world.kestrel,
          'photo',
          pngImage('belt.png'),
          after: '',
        );

        final note = await world.noteIn(world.kestrel, id);
        expect((note.title, note.text), ('', '[image 1]'));
      });

      test(
        'when it brings the words it held since 10:00 after the title typed now, '
        'then the note has both.',
        () async {
          await world.projects.setTitle(id, world.kestrel, 'Belt');
          final note = await world.projects.setWords(
            id,
            world.kestrel,
            'It slips.',
            typed: world.held(at(10), over: null),
          );

          expect((note.title, note.text), ('Belt', 'It slips.'));
        },
      );

      test(
        'when words erased at 10:02 come after the title, and then those the PC typed at 10:01, '
        'then the note has no words.',
        () async {
          await world.projects.setTitle(id, world.kestrel, 'Belt');
          await world.projects.setWords(
            id,
            world.kestrel,
            '',
            typed: world.held(at(10, 2), over: null),
          );
          final note = await world.projects.setWords(
            id,
            world.kestrel,
            'It slips.',
            typed: world.held(at(10, 1), over: null),
          );

          expect((note.title, note.text), ('Belt', ''));
        },
      );
    });

    group('Given a note from before A608, last saved at 9:00,', () {
      late String id;
      late NotesWorld world;
      late int known;

      setUp(() async {
        id = const Uuid().v4();
        world = await started();
        await Note.db.insertRow(
          builder.build(),
          Note(
            uuid: id,
            projectId: world.kestrel,
            title: 'Belt',
            text: 'Like this: Soon.',
            updatedAt: at(9),
          ),
        );
        known = (await world.noteIn(world.kestrel, id)).rev!;
      });

      /// Two devices held words over what they knew of it, one's typed at 10:00
      /// and the other's at 10:01, and the older ones come first.
      Future<NoteView> bothCome() async {
        world.its(at(11));
        await world.projects.setWords(
          id,
          world.kestrel,
          'Typed first.',
          typed: world.held(at(10), over: known),
        );
        return world.projects.setWords(
          id,
          world.kestrel,
          'Typed last.',
          typed: world.held(at(10, 1), over: known),
        );
      }

      test(
        'when a photo arrives at 10:02, and then the words two devices typed at 10:00 and 10:01, '
        'then the last typed stand.',
        () async {
          world.its(at(10, 2));
          await world.projects.addPicture(
            id,
            world.kestrel,
            'photo',
            pngImage('belt.png'),
            after: 'Like this:',
          );
          final note = await bothCome();

          expect(note.text, 'Typed last.[image 1]');
        },
      );

      test(
        'when an older app saves its title at 10:02, and then come the words two devices typed at 10:00 and 10:01, '
        'then the last typed stand.',
        () async {
          world.its(at(10, 2));
          await world.projects.save(
            NoteView(
              id: id,
              projectId: world.kestrel,
              title: 'Drive belt',
              text: 'Like this: Soon.',
            ),
          );
          final note = await bothCome();

          expect((note.title, note.text), ('Drive belt', 'Typed last.'));
        },
      );
    });

    group('Given the note Belt, read on a device,', () {
      late String id;
      late NotesWorld world;
      late int known;

      setUp(() async {
        id = const Uuid().v4();
        world = await started();
        known = (await belt(world, id)).rev!;
      });

      test('when it is moved, '
          'then it is one change on.', () async {
        final moved = await world.projects.move(id, world.basalt);

        expect(moved.rev, greaterThan(known));
      });

      test(
        'when it is moved, and the device then brings a title it held since before, '
        'then that one stands.',
        () async {
          await world.projects.move(id, world.basalt);
          world.its(at(11));
          final note = await world.projects.setTitle(
            id,
            world.kestrel,
            'Drive belt',
            typed: world.held(at(10), over: known),
          );

          expect(note.title, 'Drive belt');
        },
      );
    });

    group('Given the note "Use test" with the skill test picked,', () {
      late String id;
      final skill = MessageChip(
        kind: MessageChipKind.skill,
        start: 4,
        end: 8,
        value: 'test',
      );
      final file = MessageChip(
        kind: MessageChipKind.file,
        start: 4,
        end: 8,
        value: 'docs/test',
      );
      late NotesWorld world;
      late int known;

      setUp(() async {
        id = const Uuid().v4();
        world = await started();
        known = (await world.projects.setWords(
          id,
          world.kestrel,
          'Use test',
          chips: [skill],
        )).rev!;
      });

      /// What a device that knew only the skill typed at 9:30 comes at 11:00.
      Future<NoteView> olderComes() {
        world.its(at(11));
        return world.projects.setWords(
          id,
          world.kestrel,
          'Use nothing',
          typed: world.held(at(9, 30), over: known),
        );
      }

      Future<NoteView> olderAppSaves(List<MessageChip>? chips) {
        world.its(at(10));
        return world.projects.save(
          NoteView(
            id: id,
            projectId: world.kestrel,
            title: '',
            text: 'Use test',
            chips: chips,
          ),
        );
      }

      test(
        'when an older app picks the file at 10:00 over the same words, and words typed at 9:30 come after, '
        'then the file stays picked.',
        () async {
          await olderAppSaves([file]);
          final note = await olderComes();

          expect(
            (note.text, note.chips!.single.value),
            ('Use test', 'docs/test'),
          );
        },
      );

      test(
        'when an older app that names no picks saves the same words, '
        'then the skill stays picked.',
        () async {
          final note = await olderAppSaves(null);

          expect(note.chips!.single.value, 'test');
        },
      );

      test(
        'when an older app that names no picks saves the same words at 10:00, and words typed at 9:30 come after, '
        'then those stand.',
        () async {
          await olderAppSaves(null);
          final note = await olderComes();

          expect(note.text, 'Use nothing');
        },
      );

      test('when a photo arrives before the skill, '
          'then the skill stands where its word does.', () async {
        final note = await world.projects.addPicture(
          id,
          world.kestrel,
          'photo',
          pngImage('belt.png'),
          after: 'Use ',
        );

        final chip = note.chips!.single;
        expect(note.text.substring(chip.start, chip.end), 'test');
      });
    });

    group('Given the note Belt with a photo, and an older app beside,', () {
      late String id;
      late NotesWorld world;
      late NoteView kept;

      setUp(() async {
        id = const Uuid().v4();
        world = await started();
        await belt(world, id);
        kept = await world.projects.addPicture(
          id,
          world.kestrel,
          'photo',
          pngImage('belt.png'),
          after: 'Like this:',
        );
      });

      Future<NoteView> olderAppSaves() => world.projects.save(
        NoteView(
          id: id,
          projectId: world.kestrel,
          title: 'Belt',
          text: 'It slips [image 1].',
          images: kept.images,
        ),
      );

      test('when that saves the note with other words, '
          'then the photo is still the one it was.', () async {
        final note = await olderAppSaves();

        expect(note.placements, ['photo']);
      });

      test('when that saves it, and a second photo arrives, '
          'then the note has both.', () async {
        await olderAppSaves();
        final note = await world.projects.addPicture(
          id,
          world.kestrel,
          'dial',
          pngImage('dial.png'),
          after: 'It slips .',
        );

        expect(
          [note.text, note.placements],
          [
            'It slips [image 1].[image 2]',
            ['photo', 'dial'],
          ],
        );
      });
    });

    group('Given the note Belt, and a device that watches the projects,', () {
      late String id;
      late NotesWorld world;
      late List<ProjectView> told;

      setUp(() async {
        id = const Uuid().v4();
        world = await started();
        await belt(world, id);
        told = [];
        final watching = world.projects.watch().listen((event) {
          if (event.kind == ProjectEventKind.changed) told.add(event.project!);
        });
        addTearDown(watching.cancel);
        // Its snapshot comes in the projects' own turn, before what follows.
        await world.projects.setColor(world.basalt, '#7a5bd3');
        await pumpEventQueue();
        told.clear();
      });

      test(
        'when its title and then its words change, '
        "then the device is told of kestrel's notes each time, the second later.",
        () async {
          await world.projects.setTitle(id, world.kestrel, 'Drive belt');
          await world.projects.setWords(id, world.kestrel, 'It slips.');
          await pumpEventQueue();

          expect(
            [for (final each in told) each.id],
            [
              world.kestrel,
              world.kestrel,
            ],
          );
          expect(
            told.last.notesMovedAt!.isAfter(told.first.notesMovedAt!),
            isTrue,
          );
        },
      );

      test('when its title is saved as it stands, '
          'then the device is told nothing.', () async {
        await world.projects.setTitle(id, world.kestrel, 'Belt');
        await pumpEventQueue();

        expect(told, isEmpty);
      });

      test('when it is deleted, '
          "then the device is told of kestrel's notes, one fewer.", () async {
        final before = (await world.projects.list())
            .singleWhere((project) => project.id == world.kestrel)
            .notes;

        await world.projects.delete(id);
        await pumpEventQueue();

        expect(
          [for (final each in told) (each.id, each.notes)],
          [(world.kestrel, before - 1)],
        );
      });
    });
  });
}
