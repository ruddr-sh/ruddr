import 'package:ruddr_server/src/agents/outside_sessions.dart';
import 'package:ruddr_server/src/generated/protocol.dart';
import 'package:ruddr_server/src/machine/folder_paths.dart';
import 'package:test/test.dart';

import 'support/outside_homes.dart';

/// A session's folder as its agent names it, against the one the server
/// asks of (S271; platform.md, macOS: paths normalised the same way on
/// both sides): each side read by the machine's rule (FolderPaths).
void main() {
  const session = '0b0e5d9c-1111-4a1a-8a1a-000000000001';

  group(
    'Given Claude\'s session kept under /tmp/sled\'s folder, its transcript naming /private/tmp/Sled, as a Mac\'s system names it,',
    () {
      late OutsideHomes homes;

      setUpAll(() async {
        homes = await OutsideHomes.create();
        await homes.claudeSession(
          session,
          cwd: '/private/tmp/Sled',
          directoryOf: '/tmp/sled',
        );
      });

      test(
        'when a server on a Mac, its disk telling no case apart, lists /tmp/sled\'s sessions for Claude, '
        'then the session comes in.',
        () async {
          final outside = OutsideSessions(
            homes: {AgentKind.claude: homes.claude},
            paths: const FolderPaths(macOS: true, caseBlind: true),
          );

          final sessions = await outside.list(
            AgentKind.claude,
            '/tmp/sled',
            held: (_) => const {},
          );

          expect(sessions.map((found) => found.id), [session]);
        },
      );

      test(
        'when a server on Linux lists /tmp/sled\'s sessions for Claude, '
        'then none comes in.',
        () async {
          final outside = OutsideSessions(
            homes: {AgentKind.claude: homes.claude},
            paths: FolderPaths.exact,
          );

          final sessions = await outside.list(
            AgentKind.claude,
            '/tmp/sled',
            held: (_) => const {},
          );

          expect(sessions, isEmpty);
        },
      );
    },
  );
}
