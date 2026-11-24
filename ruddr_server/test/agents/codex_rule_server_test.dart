@Timeout(Duration(minutes: 3))
library;

import 'dart:io';

import 'package:test/test.dart';

import '../server_start_test.dart' show StartedServer;

/// Ruddr's own rules for a Codex member's `ruddr unit` verbs and its
/// sends (S107, L161),
/// `rules/ruddr.rules` in Codex's home, written by the server as it
/// starts, beside the owner's rules.
void main() {
  group(
    'Given a scratch CODEX_HOME whose rules folder holds the owner\'s team.rules and no ruddr.rules,',
    () {
      late Directory codexHome;

      setUpAll(() async {
        codexHome = await Directory.systemTemp.createTemp('codex.');
        addTearDown(() => codexHome.delete(recursive: true));
        await Directory('${codexHome.path}/rules').create();
        await File('${codexHome.path}/rules/team.rules').writeAsString(
          'prefix_rule(pattern=["python3", "team.py", "mail"], '
          'decision="allow")\n',
        );
      });

      group('when the server starts,', () {
        late String rule;
        late String team;

        setUpAll(() async {
          final server = await StartedServer.start(
            environment: {'CODEX_HOME': codexHome.path},
          );
          addTearDown(server.stop);
          rule = await File(
            '${codexHome.path}/rules/ruddr.rules',
          ).readAsString();
          team = await File(
            '${codexHome.path}/rules/team.rules',
          ).readAsString();
        });

        test(
          'then ruddr.rules holds the members\' rules, for next, show, done, ask, findings and pass, and for agent send to any target.',
          () {
            expect(
              rule,
              'prefix_rule(pattern=["ruddr", "unit", '
              '["next", "show", "done", "ask", "findings", "pass"]], '
              'decision="allow")\n'
              'prefix_rule(pattern=["ruddr", "agent", "send"], '
              'decision="allow")\n',
            );
          },
        );

        test('then team.rules is as it was.', () {
          expect(
            team,
            'prefix_rule(pattern=["python3", "team.py", "mail"], '
            'decision="allow")\n',
          );
        });
      });
    },
  );

  group(
    'Given a scratch CODEX_HOME whose ruddr.rules holds launch 25\'s three rules, `ruddr agent compact`\'s among them, as an install before S175 left it,',
    () {
      late Directory codexHome;

      setUpAll(() async {
        codexHome = await Directory.systemTemp.createTemp('codex.');
        addTearDown(() => codexHome.delete(recursive: true));
        await Directory('${codexHome.path}/rules').create();
        await File('${codexHome.path}/rules/ruddr.rules').writeAsString(
          'prefix_rule(pattern=["ruddr", "unit", '
          '["next", "show", "done", "ask", "findings", "pass"]], '
          'decision="allow")\n'
          'prefix_rule(pattern=["ruddr", "agent", "send"], '
          'decision="allow")\n'
          'prefix_rule(pattern=["ruddr", "agent", "compact"], '
          'decision="allow")\n',
        );
      });

      test(
        'when the server starts, '
        'then ruddr.rules holds the unit\'s rule and the send\'s alone, with none for `ruddr agent compact`.',
        () async {
          final server = await StartedServer.start(
            environment: {'CODEX_HOME': codexHome.path},
          );
          addTearDown(server.stop);

          final rule = await File(
            '${codexHome.path}/rules/ruddr.rules',
          ).readAsString();

          expect(
            rule,
            'prefix_rule(pattern=["ruddr", "unit", '
            '["next", "show", "done", "ask", "findings", "pass"]], '
            'decision="allow")\n'
            'prefix_rule(pattern=["ruddr", "agent", "send"], '
            'decision="allow")\n',
          );
        },
      );
    },
  );

  test(
    'Given a scratch HOME and no CODEX_HOME, '
    'when the server starts, '
    'then ~/.codex/rules/ruddr.rules under that HOME holds the members\' rules.',
    () async {
      final server = await StartedServer.start();
      addTearDown(server.stop);

      final rule = await File(
        '${server.home}/.codex/rules/ruddr.rules',
      ).readAsString();

      expect(
        rule,
        'prefix_rule(pattern=["ruddr", "unit", '
        '["next", "show", "done", "ask", "findings", "pass"]], '
        'decision="allow")\n'
        'prefix_rule(pattern=["ruddr", "agent", "send"], '
        'decision="allow")\n',
      );
    },
  );
}
