import 'package:ruddr_server/src/files/files_service.dart';
import 'package:ruddr_server/src/generated/protocol.dart';
import 'package:test/test.dart';

import '../integration/test_tools/serverpod_test_tools.dart';
import '../team/support/team_support.dart';
import 'support/team_reviews.dart';
import 'support/unit_world.dart';

/// A unit's kept report opens from the words that name it (S794; state.md,
/// An item's history): Files reads the folder of a team's reports among its
/// project's worktrees, folded with Ruddr's own, so its item's line, or any
/// words of a chat that name one, open it as they open any file; and it
/// never writes one, which stays as it was handed in.
void main() {
  withServerpod('A unit\'s report in Files', (sessionBuilder, _) {
    group(
      'Given Payments, a coordinator in the project app, whose S79 reported "# Starts", its line on its item linking to its report,',
      () {
        late FilesService files;
        late Teammate coordinator;
        late int projectId;
        late String folder;
        late String line;

        setUpAll(() async {
          final UnitWorld world;
          final Teammate implementer;
          final Teammate reviewer;
          (:world, :coordinator, :implementer, :reviewer) = await teamNamed(
            sessionBuilder,
            'Payments',
            settings: quietTeam,
          );
          await world.units.add(
            coordinator.token,
            member: 'server-implementer',
            brief: briefOf('S79', 'How long a start takes'),
            item: 'starts',
          );
          await world.watchWith(implementer, 'unit S79 is yours');
          await world.units.done(
            implementer.token,
            'S79',
            null,
            '',
            report: await world.reportSaying('# Starts\n\n2.1 s.\n'),
          );
          await world.endTurn(implementer);
          await world.watchWith(reviewer, 'unit S79 to review');
          await world.units.pass(reviewer.token, 'S79');
          files = await world.files();
          projectId = world.chats.agents.chat(coordinator.chatId)!.projectId!;
          folder = '${world.directory}/units/${coordinator.chatId}/reports';
          line = world.itemLineOf(coordinator, 'starts')!;
        });

        group('when the app asks which file its line\'s link names,', () {
          late List<NamedFile> named;

          setUpAll(() async {
            final link = RegExp(r'\]\((.+)\)$').firstMatch(line)![1]!;
            named = await files.named(coordinator.chatId, [
              NamedText(words: [link], at: DateTime.utc(2026, 12, 26)),
            ]);
          });

          test(
            'then it\'s the kept report, in the team\'s folder of them.',
            () {
              final place = named.single.files.single;
              expect(
                (place.projectId, place.worktree, place.path),
                (projectId, folder, 'S79.r1.md'),
              );
            },
          );
        });

        group('when Files lists the project\'s worktrees,', () {
          late FilesWorktree reports;

          setUpAll(() async {
            reports = (await files.worktrees(projectId)).last;
          });

          test(
            'then the team\'s reports come last, named by whose they are, folded with Ruddr\'s own.',
            () {
              expect(
                (reports.path, reports.name, reports.branch, reports.kind),
                (folder, 'reports', 'Payments', FilesWorktreeKind.ruddr),
              );
            },
          );

          test('then a note on one\'s lines goes to its coordinator.', () {
            expect(reports.answers, coordinator.chatId);
          });
        });

        group('when Files opens it,', () {
          late FilesFile file;
          late List<FilesEntry> tree;

          setUpAll(() async {
            file = await files.file(projectId, folder, 'S79.r1.md');
            tree = await files.tree(projectId, folder, '');
          });

          test('then it reads as it was handed in.', () {
            expect(file.text, '# Starts\n\n2.1 s.\n');
          });

          test('then its tree holds the team\'s reports alone.', () {
            expect([for (final entry in tree) entry.path], ['S79.r1.md']);
          });
        });

        test(
          'when a change to it is saved, '
          'then it\'s refused, as a report stays as it was handed in.',
          () async {
            final opened = (await files.file(
              projectId,
              folder,
              'S79.r1.md',
            )).hash!;

            final refused = await failureOf(
              () => files.save(projectId, folder, 'S79.r1.md', opened, [
                MarkdownChange(from: 3, to: 3, lines: ['1.9 s.']),
              ]),
            );

            expect(
              refused,
              agentError(
                AgentErrorKind.invalid,
                'S79.r1.md is a report as its unit handed it in: Files reads '
                'it, and leaves it as it is',
              ),
            );
          },
        );
      },
    );
  }, rollbackDatabase: RollbackDatabase.disabled);
}
