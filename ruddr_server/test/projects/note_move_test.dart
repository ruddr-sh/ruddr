import 'dart:typed_data';

import 'package:ruddr_server/src/chats/chat_images.dart';
import 'package:ruddr_server/src/generated/protocol.dart';
import 'package:ruddr_server/src/projects/project_service.dart';
import 'package:ruddr_server/src/services.dart';
import 'package:test/test.dart';

import '../decisions/support/decision_world.dart' show pngBytes, pngImage;
import '../hc/support/waits.dart';
import '../integration/test_tools/serverpod_test_tools.dart';
import '../support/sessions.dart';
import '../team/support/team_support.dart' show agentError, failureOf;
import 'support/folders.dart';

/// A note moves to another project (S501): as it stands, its id, title,
/// words, pictures, author and time kept, in one call, `notes.move`. Its
/// pictures stay in its own folder, which its id names (L114), and
/// `projects.watch` tells both projects with their notes' counts, so every
/// device's lists follow. A save still never moves a note. The database is
/// the file's, so each scenario's notes have ids of their own.
void main() {
  withServerpod('A note moved', (builder, endpoints) {
    /// The projects and their notes, started over the pictures kept in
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

    /// [projects]' stream, its events kept as they come and cancelled at
    /// the test's end, once its snapshot came.
    Future<List<ProjectEvent>> watching(ProjectService projects) async {
      final events = <ProjectEvent>[];
      final subscription = projects.watch().listen(events.add);
      addTearDown(subscription.cancel);
      await until(() => events.isNotEmpty, what: 'the projects\' snapshot');
      return events;
    }

    /// Each project [events] told changed, as its id and its notes' count.
    List<(int, int)> changedIn(List<ProjectEvent> events) => [
      for (final event in events)
        if (event.kind == ProjectEventKind.changed)
          (event.project!.id, event.project!.notes),
    ];

    /// A note's id of the file's own, a UUID v4, a new one each call: each
    /// scenario's setup saves its note anew, in the file's database.
    var made = 0;
    String newNoteId() =>
        '2a9c8d3e-4f50-4a61-8b7c-9d0e1f2a3b${(++made).toString().padLeft(2, '0')}';

    /// The bytes of [data].
    List<int> bytesOf(ByteData data) =>
        data.buffer.asUint8List(data.offsetInBytes, data.lengthInBytes);

    group(
      'Given two projects, serverpod and ruddr, serverpod with chat 7\'s flag "Retry chip", l179 of unit L179, carrying two pictures, served,',
      () {
        late String id;
        late ProjectService projects;
        late int serverpod;
        late int ruddr;
        late NoteView saved;

        setUp(() async {
          id = newNoteId();
          projects = await serving(await scratchFolder('images'));
          serverpod = (await projects.projectFor(
            await scratchFolder('serverpod'),
          ))!;
          ruddr = (await projects.projectFor(await scratchFolder('ruddr')))!;
          await endpoints.notes.save(
            asOwner(builder),
            NoteView(
              id: id,
              projectId: serverpod,
              title: 'Retry chip',
              text: 'Red [image 1] then grey [image 2]',
              images: ['', ''],
            ),
            images: [pngImage('red.png'), pngImage('grey.png')],
          );
          final row = await Note.db.findFirstRow(
            builder.build(),
            where: (t) => t.uuid.equals(id),
          );
          await Note.db.updateRow(
            builder.build(),
            row!.copyWith(byChatId: 7, byBlock: 'l179', byUnit: 'L179'),
          );
          saved = (await endpoints.notes.list(
            asOwner(builder),
            serverpod,
          )).single;
        });

        group('when the app moves it to ruddr,', () {
          late List<ProjectEvent> events;
          late NoteView moved;
          late List<NoteView> inRuddr;
          late List<NoteView> inServerpod;
          late List<List<int>> pictures;
          late Note row;
          late List<ProjectView> listedAfter;

          setUp(() async {
            events = await watching(projects);
            moved = await endpoints.notes.move(asOwner(builder), id, ruddr);
            row = (await Note.db.findFirstRow(
              builder.build(),
              where: (t) => t.uuid.equals(id),
            ))!;
            listedAfter = await projects.list();
            await until(
              () => changedIn(events).length == 2,
              what: 'both projects told changed',
            );
            inRuddr = await endpoints.notes.list(asOwner(builder), ruddr);
            inServerpod = await endpoints.notes.list(
              asOwner(builder),
              serverpod,
            );
            pictures = [
              for (final picture in moved.images!)
                bytesOf(
                  await endpoints.notes.image(asOwner(builder), id, picture),
                ),
            ];
          });

          test(
            'then it answers with the note as it was saved, its project ruddr.',
            () {
              expect(
                moved.toJson(),
                saved.copyWith(projectId: ruddr, rev: saved.rev! + 1).toJson(),
              );
            },
          );

          test('then it keeps its flag\'s chat, block and unit.', () {
            expect(
              (moved.by?.chatId, moved.by?.unit, row.byChatId, row.byBlock),
              (7, 'L179', 7, 'l179'),
            );
          });

          test('then ruddr\'s notes hold it, with its two pictures.', () {
            expect(
              [
                for (final note in inRuddr)
                  [note.id, note.title, ...?note.images],
              ],
              [
                [id, 'Retry chip', ...saved.images!],
              ],
            );
          });

          test('then serverpod\'s notes no longer hold it.', () {
            expect(inServerpod, isEmpty);
          });

          test('then its pictures\' bytes read by their ids, as before.', () {
            expect(pictures, [pngBytes('red.png'), pngBytes('grey.png')]);
          });

          test(
            'then projects.watch tells serverpod with no note, then ruddr with one.',
            () {
              expect(changedIn(events), [(serverpod, 0), (ruddr, 1)]);
            },
          );

          test(
            'then projects.watch tells both when a note last moved, the same time, which a later list of the projects gives too.',
            () {
              final told = {
                for (final event in events)
                  if (event.kind == ProjectEventKind.changed)
                    event.project!.notesMovedAt,
              };
              final listed = {
                for (final project in listedAfter)
                  if (project.id == serverpod || project.id == ruddr)
                    project.notesMovedAt,
              };

              expect(told, hasLength(1));
              expect(told.single, isNotNull);
              expect(listed, told);
            },
          );
        });

        group('when the app moves it to ruddr, '
            'and sends that move again, its answer lost,', () {
          late List<ProjectEvent> events;
          late NoteView again;
          late List<NoteView> inRuddr;

          setUp(() async {
            events = await watching(projects);
            await endpoints.notes.move(asOwner(builder), id, ruddr);
            again = await endpoints.notes.move(asOwner(builder), id, ruddr);
            inRuddr = await endpoints.notes.list(asOwner(builder), ruddr);
          });

          test('then the second answers with the note in ruddr.', () {
            expect(
              again.toJson(),
              saved.copyWith(projectId: ruddr, rev: saved.rev! + 1).toJson(),
            );
          });

          test('then ruddr\'s notes hold it once.', () {
            expect([for (final note in inRuddr) note.id], [id]);
          });

          test('then projects.watch tells the two projects once each.', () {
            expect(changedIn(events), [(serverpod, 0), (ruddr, 1)]);
          });
        });

        test(
          'when the app moves it to ruddr, '
          'and another device, still showing serverpod\'s Notes, saves it there, '
          'then the save is refused: a save never moves a note.',
          () async {
            await endpoints.notes.move(asOwner(builder), id, ruddr);

            final failure = await failureOf(
              () => endpoints.notes.save(
                asOwner(builder),
                saved.copyWith(text: 'Grey now'),
              ),
            );

            expect(
              failure,
              agentError(
                AgentErrorKind.invalid,
                'note $id is project $ruddr\'s',
              ),
            );
          },
        );

        test(
          'when the app moves it to a project there is no more, '
          'then the move is refused as not found, and it stays in serverpod.',
          () async {
            final gone = ruddr + 1000;

            final failure = await failureOf(
              () => endpoints.notes.move(asOwner(builder), id, gone),
            );
            final inServerpod = await endpoints.notes.list(
              asOwner(builder),
              serverpod,
            );

            expect(
              failure,
              agentError(AgentErrorKind.notFound, 'no project $gone'),
            );
            expect([for (final note in inServerpod) note.id], [id]);
          },
        );

        test(
          'when it is deleted, and another device moves it to ruddr, '
          'then the move is refused as gone.',
          () async {
            await endpoints.notes.delete(asOwner(builder), id);

            final failure = await failureOf(
              () => endpoints.notes.move(asOwner(builder), id, ruddr),
            );

            expect(
              failure,
              agentError(AgentErrorKind.gone, 'note $id was deleted'),
            );
          },
        );
      },
    );
  }, rollbackDatabase: RollbackDatabase.disabled);
}
