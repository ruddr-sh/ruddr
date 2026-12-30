import 'dart:io';

import 'package:ruddr_server/src/generated/protocol.dart';
import 'package:test/test.dart';

import '../integration/test_tools/serverpod_test_tools.dart';
import '../projects/support/folders.dart';
import '../team/support/team_support.dart';
import 'support/found_look.dart';
import 'support/found_world.dart';

/// Bring in, where your home is a repository of your dotfiles (S831): a
/// session in a folder of your home stands by that folder, whose project it
/// would make, never as your home's.
void main() {
  withServerpod('Sessions found in your home', (sessionBuilder, _) {
    group(
      'Given your home a git repository, a session in it, and one in its folder "notes",',
      () {
        late String home;
        late FoundWorld world;

        setUpAll(() async {
          home = await scratchFolder('home');
          await gitInit(home);
          await Directory('$home/notes').create();
          world = await FoundWorld.start(sessionBuilder, home: home);
          await world.homes.claudeSession(
            '5831a000-0000-4a1a-8a1a-000000000001',
            cwd: home,
            at: DateTime.utc(2026, 11, 19, 9),
          );
          await world.homes.claudeSession(
            '5831a000-0000-4a1a-8a1a-000000000002',
            cwd: '$home/notes',
            at: DateTime.utc(2026, 11, 19, 10),
          );
        });

        group('when Bring in lists them,', () {
          late List<FoundRepository> listed;

          setUpAll(() async => listed = await world.found.look());

          test('then each stands by its own folder.', () {
            expect(
              [for (final each in listed) (each.name, each.folder)],
              [('notes', '$home/notes'), ('home', home)],
            );
          });
        });
      },
    );
  });
}
