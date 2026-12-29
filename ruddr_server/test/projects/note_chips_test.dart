import 'package:ruddr_server/src/generated/protocol.dart';
import 'package:ruddr_server/src/projects/project_service.dart';
import 'package:ruddr_server/src/services.dart';
import 'package:test/test.dart';

import '../chats/support/picks.dart';
import '../integration/test_tools/serverpod_test_tools.dart';
import '../support/sessions.dart';
import 'support/folders.dart';

/// What you pick in a quick note is kept with it, as you picked it, so that
/// the message it's sent to an agent in names it in that agent's own form
/// (S757; shortcuts.md, What the agent gets). The database is the file's, so
/// each scenario's note has an id of its own.
void main() {
  withServerpod('What you pick in a quick note', (builder, endpoints) {
    group(
      'Given the note "Use test on docs/my notes.md" of a project, the skill and the file picked,',
      () {
        late String id;
        late int projectId;
        var made = 0;

        /// The note as the app saves it with [text], naming [chips]
        /// (mechanics only).
        NoteView note(String text, {List<MessageChip>? chips}) => NoteView(
          id: id,
          projectId: projectId,
          title: 'Notes',
          text: text,
          chips: chips,
        );

        setUp(() async {
          final projects = ProjectService(
            withSession: <T>(action) => action(builder.build()),
          );
          await projects.start();
          RuddrServices.projects = projects;
          addTearDown(() => RuddrServices.projects = null);
          projectId = (await projects.projectFor(await scratchFolder('app')))!;
          id = '0b7f6a1e-2c3d-4e5f-8a9b-0c1d2e3f5c0${made++}';
          const words = 'Use test on docs/my notes.md';
          await endpoints.notes.save(
            asOwner(builder),
            note(
              words,
              chips: [
                skillPicked(words, 'test'),
                filePicked(words, 'docs/my notes.md'),
              ],
            ),
          );
        });

        test(
          'when a device reads the project\'s notes, '
          'then the note names both where they stand.',
          () async {
            final read = await endpoints.notes.list(
              asOwner(builder),
              projectId,
            );

            expect(_picksOf(read.single), [
              '4-8 skill test',
              '12-28 file docs/my notes.md',
            ]);
          },
        );

        test(
          'when an app that names no picks saves it again with the same text, '
          'then the note keeps both.',
          () async {
            final saved = await endpoints.notes.save(
              asOwner(builder),
              note('Use test on docs/my notes.md'),
            );

            expect(_picksOf(saved), [
              '4-8 skill test',
              '12-28 file docs/my notes.md',
            ]);
          },
        );

        test(
          'when an app that names no picks saves it as "Use the test", '
          'then the note keeps neither.',
          () async {
            final saved = await endpoints.notes.save(
              asOwner(builder),
              note('Use the test'),
            );

            expect(_picksOf(saved), isEmpty);
          },
        );
      },
    );
  }, rollbackDatabase: RollbackDatabase.disabled);
}

/// [note]'s picks, as `start-end kind value` each, in order.
List<String> _picksOf(NoteView note) => [
  for (final chip in note.chips ?? const <MessageChip>[])
    '${chip.start}-${chip.end} ${chip.kind.name} ${chip.value}',
];
