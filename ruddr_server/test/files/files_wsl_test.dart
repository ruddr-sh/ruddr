import 'package:test/test.dart';

import '../integration/test_tools/serverpod_test_tools.dart';
import '../reviews/support/review_repos.dart';
import '../team/support/team_support.dart';
import 'support/files_world.dart';

/// A file Files reads names the WSL distro the server runs in (S141), for
/// Open in VS Code on Windows, `vscode://vscode-remote/wsl+<distro>…`;
/// none outside WSL.
void main() {
  withServerpod('Files in WSL', (sessionBuilder, _) {
    group(
      'Given app, its commit on main holding README.md, "Sled", read by Files on a server in WSL\'s distro "Ubuntu-24.04",',
      () {
        late FilesWorld world;
        late String app;
        late int projectId;

        setUpAll(() async {
          world = await FilesWorld.start(
            sessionBuilder,
            wslDistro: 'Ubuntu-24.04',
          );
          app = await gitRepository();
          await commitChanges(
            app,
            'docs: Name the sled',
            branch: 'main',
            at: '2026-11-20T08:00:00Z',
            files: {'README.md': 'Sled\n'},
          );
          projectId = world.projectOf(await world.chatIn(app));
        });

        test(
          'when the app reads README.md, '
          'then it names the distro "Ubuntu-24.04" with its full path, for Open in VS Code.',
          () async {
            final file = await world.files.file(projectId, app, 'README.md');

            expect(
              [file.wslDistro, file.full],
              ['Ubuntu-24.04', '$app/README.md'],
            );
          },
        );
      },
    );

    group(
      'Given app, its commit on main holding README.md, "Sled", read by Files on a server outside WSL, with no distro,',
      () {
        late FilesWorld world;
        late String app;
        late int projectId;

        setUpAll(() async {
          world = await FilesWorld.start(sessionBuilder, wslDistro: null);
          app = await gitRepository();
          await commitChanges(
            app,
            'docs: Name the sled',
            branch: 'main',
            at: '2026-11-20T08:00:00Z',
            files: {'README.md': 'Sled\n'},
          );
          projectId = world.projectOf(await world.chatIn(app));
        });

        test(
          'when the app reads README.md, '
          'then it names no distro.',
          () async {
            final file = await world.files.file(projectId, app, 'README.md');

            expect(file.wslDistro, isNull);
          },
        );
      },
    );
    // Its chat's record takes hc's word as it comes, on writes of its own
    // beside the test's (S168), as the other Files tests have it.
  }, rollbackDatabase: RollbackDatabase.disabled);
}
