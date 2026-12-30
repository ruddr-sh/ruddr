import 'package:ruddr_server/src/generated/protocol.dart';
import 'package:test/test.dart';

import '../integration/test_tools/serverpod_test_tools.dart';
import '../projects/support/no_projects.dart';
import 'support/house_world.dart';

/// Your housekeeping of a project you're done with, done by an agent on your
/// ask (S837; SPEC §20): `ruddr project archive`, `reopen` and `delete` do
/// what the app's Archive, Reopen and Delete do, and never delete the
/// caller's own project.
void main() {
  withServerpod(
    'Your housekeeping: a project you\'re done with',
    (builder, _) {
      group(
        'Given project books with a coordinator in it, idle, and project ledger beside it,',
        () {
          late HouseWorld world;
          late String token;
          late AgentView lead;
          late int ledger;

          setUp(() async {
            await noProjects(builder);
            world = await HouseWorld.start(builder, project: 'books');
            lead = await world.coordinator('s837-lead');
            token = world.tokenOf(lead);
            final made = await world.rename.projects.make(
              '${world.rename.parent}/ledger',
              name: 'ledger',
              makeFolder: true,
            );
            ledger = made.id;
          });

          Future<List<String>> names() async => [
            for (final project in await world.rename.projects.list())
              project.name,
          ];

          test('when the coordinator archives ledger, '
              'then the call prints that it did.', () async {
            expect(
              await world.house.archiveProject(token, 'ledger'),
              'project $ledger · archived',
            );
          });

          test('when the coordinator archives ledger, '
              'then its chat holds one line of it.', () async {
            await world.house.archiveProject(token, 'ledger');

            expect(await world.houseLinesOf(lead.chatId), [
              (ChatItemKind.archivedProject, 'ledger', null, null),
            ]);
          });

          test('when the coordinator archives ledger twice, '
              'then the second call prints that nothing changed.', () async {
            await world.house.archiveProject(token, 'ledger');

            expect(
              await world.house.archiveProject(token, 'ledger'),
              'project $ledger · unchanged',
            );
          });

          test('when the coordinator archives ledger and reopens it, '
              'then the call prints that it\'s back.', () async {
            await world.house.archiveProject(token, 'ledger');

            expect(
              await world.house.reopenProject(token, 'ledger'),
              'project $ledger · reopened',
            );
          });

          test('when the coordinator deletes ledger, '
              'then books alone is left.', () async {
            await world.house.deleteProject(token, 'ledger');

            expect(await names(), ['books']);
          });

          test('when the coordinator deletes books, its own chat\'s, '
              'then it\'s refused, leaving that to you.', () async {
            final refused = await world.house
                .deleteProject(token, 'books')
                .then<String?>(
                  (_) => null,
                  onError: (Object error) => (error as AgentException).message,
                );

            expect(
              refused,
              'books is your own chat\'s project: the owner deletes it from the '
              'project\'s menu',
            );
          });
        },
      );
    },
    rollbackDatabase: RollbackDatabase.disabled,
  );
}
