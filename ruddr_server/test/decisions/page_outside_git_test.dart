import 'package:test/test.dart';

import '../integration/test_tools/serverpod_test_tools.dart';
import '../team/support/team_support.dart';
import 'support/decision_world.dart';

/// A page of a chat whose folder is in no git repository (S355; agents.md,
/// Chats with no project): its folder stands for the repository, its
/// page's path from it, and `ruddr page new` writes in its `.ruddr/pages/`,
/// as in a repository's top. The chat and the page are made up.
void main() {
  withServerpod(
    'A page outside git',
    (sessionBuilder, _) {
      group(
        'Given a coordinator in the folder demo, outside git, in a project of its own,',
        () {
          late DecisionWorld world;
          late Teammate demo;
          late String folder;

          setUpAll(() async {
            world = await DecisionWorld.start(sessionBuilder);
            demo = await world.coordinatorOf('demo');
            folder = world.chats.agents.chat(demo.chatId)!.cwd;
          });

          group(
            'when its agent starts the page plan from the kit, and opens it,',
            () {
              late String written;
              late String opened;
              late String file;

              setUpAll(() async {
                written = await world.decisions.pages.create(
                  demo.token,
                  topic: 'plan',
                );
                opened = await world.decisions.pages.open(
                  demo.token,
                  file: written,
                  topic: 'plan',
                );
                file = (await world.pageRowsOf(demo)).single.file;
              });

              test(
                'then the kit\'s page is plan.html in .ruddr/pages/ of its folder.',
                () {
                  expect(written, '$folder/.ruddr/pages/plan.html');
                },
              );

              test(
                'then it\'s plan\'s page at v1, its file named from its folder.',
                () {
                  expect(
                    [opened, file],
                    ['plan · page · v1', '.ruddr/pages/plan.html'],
                  );
                },
              );
            },
          );
        },
      );
    },
    rollbackDatabase: RollbackDatabase.disabled,
  );
}
