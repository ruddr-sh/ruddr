import 'dart:convert';
import 'dart:io';

import 'package:ruddr_server/src/generated/protocol.dart';
import 'package:test/test.dart';

import '../transcripts/support/fixtures.dart' show scratchFolder;
import 'support/outside_homes.dart';

/// Whether a session holds something, as its agent's store tells it (S770):
/// what a chat goes back to, or begins again.
void main() {
  const session = '11111111-2222-4333-8444-555555555770';

  group('Given a Claude home,', () {
    late OutsideHomes homes;
    late String folder;

    setUp(() async {
      homes = await OutsideHomes.create();
      folder = await homes.folder('atlas');
    });

    test(
      'when a session with a message in its transcript is asked of, '
      'then it holds something.',
      () async {
        await homes.claudeSession(session, cwd: folder);

        final holds = await homes.sessions.holds(
          AgentKind.claude,
          folder,
          session,
        );

        expect(holds, isTrue);
      },
    );

    test(
      'when a session with no file is asked of, as one Claude has just named, '
      'then it holds nothing.',
      () async {
        final holds = await homes.sessions.holds(
          AgentKind.claude,
          folder,
          session,
          path: '${homes.claude}/projects/atlas/$session.jsonl',
        );

        expect(holds, isFalse);
      },
    );

    test(
      'when a session whose file names it and nothing more is asked of, '
      'then it holds nothing.',
      () async {
        final file = File('${(await scratchFolder()).path}/$session.jsonl');
        await file.writeAsString(
          '${jsonEncode({'type': 'custom-title', 'customTitle': 'Parser work', 'sessionId': session})}\n',
        );

        final holds = await homes.sessions.holds(
          AgentKind.claude,
          folder,
          session,
          path: file.path,
        );

        expect(holds, isFalse);
      },
    );

    test(
      'when a session is asked of whose transcript\'s first megabyte has no message, and which goes on past it, '
      'then it holds something.',
      () async {
        final file = File('${(await scratchFolder()).path}/$session.jsonl');
        final title = jsonEncode({
          'type': 'custom-title',
          'customTitle': 'Parser work ' * 100,
          'sessionId': session,
        });
        await file.writeAsString('$title\n' * 1000);

        final holds = await homes.sessions.holds(
          AgentKind.claude,
          folder,
          session,
          path: file.path,
        );

        expect(holds, isTrue);
      },
    );

    test(
      'when a session is asked of whose file is under another folder than its agent said, '
      'then it holds something.',
      () async {
        await homes.claudeSession(
          session,
          cwd: folder,
          directoryOf: '/srv/harbor',
        );

        final holds = await homes.sessions.holds(
          AgentKind.claude,
          folder,
          session,
          path: '${homes.claude}/projects/atlas/$session.jsonl',
        );

        expect(holds, isTrue);
      },
    );

    test(
      'when a session is asked of whose transcript can\'t be read, '
      'then it can\'t be told.',
      () async {
        // A folder where its file should be: there, and no file to read.
        final path = '${(await scratchFolder()).path}/$session.jsonl';
        await Directory(path).create();

        final holds = await homes.sessions.holds(
          AgentKind.claude,
          folder,
          session,
          path: path,
        );

        expect(holds, isNull);
      },
    );
  });

  test(
    'Given homes with no agent of Antigravity\'s, '
    'when a session of its is asked of, '
    'then it can\'t be told.',
    () async {
      final homes = await OutsideHomes.create();

      final holds = await homes.sessions.holds(
        AgentKind.antigravity,
        '/srv/atlas',
        session,
      );

      expect(holds, isNull);
    },
  );
}
