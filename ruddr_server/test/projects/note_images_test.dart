import 'dart:io';
import 'dart:typed_data';

import 'package:ruddr_server/src/chats/chat_images.dart';
import 'package:ruddr_server/src/generated/protocol.dart';
import 'package:ruddr_server/src/projects/project_service.dart';
import 'package:ruddr_server/src/services.dart';
import 'package:test/test.dart';

import '../decisions/support/decision_world.dart' show pngBytes, pngImage;
import '../integration/test_tools/serverpod_test_tools.dart';
import '../team/support/team_support.dart' show agentError, failureOf;
import 'support/folders.dart';
import '../support/picture_ids.dart';
import '../support/sessions.dart';

/// The id of the picture of [name] a note was just saved with, whenever that
/// was: a time, then its bytes' key and its name.
Matcher _idOf(String name) => allOf(
  matches(r'^\d{8}T\d{6}\.\d{3}Z-'),
  endsWith(pictureId('Z', name, pngBytes(name))),
);

/// The images a note's text carries (L114): kept as a message's are (S72),
/// in the note's own folder, `images/notes/<note>/`, a note having no chat;
/// named in the note by their ids, in its markers' order; served by
/// `notes.image`; one a save leaves out leaves the disk, and a deleted
/// note's go with it. The database is the file's, so each scenario's notes
/// have ids of their own.
void main() {
  withServerpod('Your notes\' images', (builder, endpoints) {
    /// The projects and their notes, started over the images kept in
    /// [images], as the server starts them, served.
    Future<ProjectService> serving(String images) async {
      final projects = ProjectService(
        withSession: <T>(action) => action(builder.build()),
        images: ChatImages(directory: images),
      );
      await projects.start();
      RuddrServices.projects = projects;
      addTearDown(() => RuddrServices.projects = null);
      return projects;
    }

    /// The files in note [id]'s folder of the images kept in [images], by
    /// name; none when it isn't there.
    List<String> filesOf(String images, String id) {
      final folder = Directory('$images/notes/$id');
      if (!folder.existsSync()) return const [];
      return [
        for (final file in folder.listSync()) file.uri.pathSegments.last,
      ]..sort();
    }

    NoteView note(
      String id,
      int projectId,
      String text, {
      List<String>? images,
    }) => NoteView(
      id: id,
      projectId: projectId,
      title: 'Retry chip',
      text: text,
      images: images,
    );

    group('Given a project, served,', () {
      const id = '0b7f6a1e-2c3d-4e5f-8a9b-0c1d2e3f4b01';
      late String images;
      late int projectId;

      setUpAll(() async {
        images = await scratchFolder('images');
        final projects = await serving(images);
        projectId = (await projects.projectFor(await scratchFolder('kept')))!;
      });

      group('when the app saves a note whose text carries a pasted image,', () {
        late NoteView saved;

        setUpAll(() async {
          saved = await endpoints.notes.save(
            asOwner(builder),
            note(id, projectId, 'It stays red [image 1]', images: ['']),
            images: [pngImage('pasted-1432.png')],
          );
        });

        test('then the note it gets back names the image by its id.', () {
          expect(saved.images, [
            _idOf('pasted-1432.png'),
          ]);
        });

        test('then the image is kept in the note\'s own folder.', () {
          expect(filesOf(images, id), saved.images);
        });

        group('and the server restarts,', () {
          late List<NoteView> listed;
          late ByteData bytes;

          setUpAll(() async {
            await serving(images);
            listed = await endpoints.notes.list(asOwner(builder), projectId);
            bytes = await endpoints.notes.image(
              asOwner(builder),
              id,
              listed.single.images!.single,
            );
          });

          test('then the note comes back with its image and its text.', () {
            expect(
              [
                for (final n in listed) [n.text, ...?n.images],
              ],
              [
                ['It stays red [image 1]', ...saved.images!],
              ],
            );
          });

          test('then the app reads the image\'s bytes by its id.', () {
            expect(
              bytes.buffer.asUint8List(
                bytes.offsetInBytes,
                bytes.lengthInBytes,
              ),
              pngBytes('pasted-1432.png'),
            );
          });
        });
      });
    });

    group('Given a note saved with two images,', () {
      const id = '0b7f6a1e-2c3d-4e5f-8a9b-0c1d2e3f4b02';
      late String images;
      late ProjectService projects;
      late int projectId;
      late List<String> kept;

      setUpAll(() async {
        images = await scratchFolder('images');
        projects = await serving(images);
        projectId = (await projects.projectFor(await scratchFolder('two')))!;
        kept = (await projects.save(
          note(
            id,
            projectId,
            'Before [image 1], after [image 2]',
            images: ['', ''],
          ),
          images: [pngImage('before.png'), pngImage('after.png')],
        )).images!;
      });

      group(
        'when it is saved with the first one\'s marker gone and a new one after it,',
        () {
          late NoteView saved;

          setUpAll(() async {
            saved = await projects.save(
              note(
                id,
                projectId,
                'After [image 1], [image 2]',
                images: [kept.last, ''],
              ),
              images: [pngImage('again.png')],
            );
          });

          test('then it names the one kept, then the new one.', () {
            expect(saved.images, [
              kept.last,
              _idOf('again.png'),
            ]);
          });

          test('then the one left out has left the disk.', () {
            expect(filesOf(images, id), [...saved.images!]..sort());
          });
        },
      );
    });

    group('Given a note saved with an image,', () {
      const id = '0b7f6a1e-2c3d-4e5f-8a9b-0c1d2e3f4b03';
      late String images;
      late ProjectService projects;
      late String image;

      setUpAll(() async {
        images = await scratchFolder('images');
        projects = await serving(images);
        final projectId = (await projects.projectFor(
          await scratchFolder('deleted'),
        ))!;
        image = (await projects.save(
          note(id, projectId, '[image 1]', images: ['']),
          images: [pngImage('pasted-0900.png')],
        )).images!.single;
      });

      group('when it is deleted,', () {
        late Object? read;
        late List<Note> stored;

        setUpAll(() async {
          await endpoints.notes.delete(asOwner(builder), id);
          read = await failureOf(
            () => endpoints.notes.image(asOwner(builder), id, image),
          );
          stored = await Note.db.find(
            builder.build(),
            where: (t) => t.uuid.equals(id),
          );
        });

        test('then its folder has gone with it.', () {
          expect(Directory('$images/notes/$id').existsSync(), isFalse);
        });

        test('then its image is no longer served.', () {
          expect(
            read,
            agentError(AgentErrorKind.notFound, 'no image $image in note $id'),
          );
        });

        test('then its row names no image.', () {
          expect([for (final n in stored) n.images], [null]);
        });
      });
    });

    test(
      'Given a deleted note whose image stayed on the disk, as a stop left it, beside a kept note with an image, '
      'when the server starts, '
      'then the deleted note\'s folder is gone, and the kept one\'s stays (S802).',
      () async {
        const deleted = '0b7f6a1e-2c3d-4e5f-8a9b-0c1d2e3f4b08';
        const kept = '0b7f6a1e-2c3d-4e5f-8a9b-0c1d2e3f4b09';
        final images = await scratchFolder('images');
        final projects = await serving(images);
        final projectId = (await projects.projectFor(
          await scratchFolder('swept'),
        ))!;
        for (final id in [deleted, kept]) {
          await projects.save(
            note(id, projectId, '[image 1]', images: ['']),
            images: [pngImage('one.png')],
          );
        }
        await projects.delete(deleted);
        await File('$images/notes/$deleted/one.png').create(recursive: true);

        await serving(images);

        expect(
          (filesOf(images, deleted).length, filesOf(images, kept).length),
          (0, 1),
        );
      },
    );

    group('Given a project, served,', () {
      late String images;
      late ProjectService projects;
      late int projectId;

      setUpAll(() async {
        images = await scratchFolder('images');
        projects = await serving(images);
        projectId = (await projects.projectFor(
          await scratchFolder('refused'),
        ))!;
      });

      test(
        'when a note names one new image and carries two, '
        'then the save is refused, and nothing is kept.',
        () async {
          const id = '0b7f6a1e-2c3d-4e5f-8a9b-0c1d2e3f4b04';

          final failure = await failureOf(
            () => projects.save(
              note(id, projectId, '[image 1]', images: ['']),
              images: [pngImage('one.png'), pngImage('two.png')],
            ),
          );

          expect(
            failure,
            agentError(
              AgentErrorKind.invalid,
              'note $id names 1 new images and carries 2',
            ),
          );
          expect(filesOf(images, id), isEmpty);
          expect(await projects.notes(projectId), isEmpty);
        },
      );

      test(
        'when a note names an image by what is no image\'s id, '
        'then the save is refused as invalid.',
        () async {
          final failure = await failureOf(
            () => projects.save(
              note(
                '0b7f6a1e-2c3d-4e5f-8a9b-0c1d2e3f4b05',
                projectId,
                '[image 1]',
                images: ['../17/20261111T150000.000Z-pasted-1432.png'],
              ),
            ),
          );

          expect(
            failure,
            agentError(
              AgentErrorKind.invalid,
              '../17/20261111T150000.000Z-pasted-1432.png is no image\'s id',
            ),
          );
        },
      );

      test(
        'when the app asks for chat 17\'s image by the note id "../17", '
        'then it is refused as not found.',
        () async {
          File('$images/17/20261111T150000.000Z-pasted-1432.png')
            ..createSync(recursive: true)
            ..writeAsBytesSync(pngBytes('chat'));

          final failure = await failureOf(
            () => endpoints.notes.image(
              asOwner(builder),
              '../17',
              '20261111T150000.000Z-pasted-1432.png',
            ),
          );

          expect(
            failure,
            agentError(
              AgentErrorKind.notFound,
              'no image 20261111T150000.000Z-pasted-1432.png in note ../17',
            ),
          );
        },
      );
    });

    group('Given a note deleted on another device,', () {
      const id = '0b7f6a1e-2c3d-4e5f-8a9b-0c1d2e3f4b06';
      late String images;
      late ProjectService projects;
      late int projectId;

      setUpAll(() async {
        images = await scratchFolder('images');
        projects = await serving(images);
        projectId = (await projects.projectFor(await scratchFolder('gone')))!;
        await projects.save(note(id, projectId, 'Words'));
        await projects.delete(id);
      });

      test(
        'when this one saves it with a new image, '
        'then the save is refused as gone, and the image isn\'t kept.',
        () async {
          final failure = await failureOf(
            () => projects.save(
              note(id, projectId, 'Words [image 1]', images: ['']),
              images: [pngImage('late.png')],
            ),
          );

          expect(
            failure,
            agentError(AgentErrorKind.gone, 'note $id was deleted'),
          );
          expect(filesOf(images, id), isEmpty);
        },
      );
    });
  }, rollbackDatabase: RollbackDatabase.disabled);
}
