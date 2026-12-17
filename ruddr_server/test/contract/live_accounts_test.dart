import 'dart:io';

import 'package:test/test.dart';

import '../../tool/live/accounts.dart';
import '../../tool/live/agents.dart';
import '../support/executables.dart' show writeExecutable;

/// A live run's account reads of Antigravity (S259, round 2): every agy
/// the run starts runs in a home whose update it checked just now, as
/// AGENTS.md (hc) holds a probe's agy to, so none updates its CLI: the
/// read of a logged-out account too, in its home of no login, its login's
/// own reads, the same two ways (S384: its `usage`), and its models list
/// (L274). Grok's (S505): its reads and its models list, and no check of a
/// token, which it never takes: its subscriptions are login files it
/// checks its own way (S319).
void main() {
  test(
    'Given a stand-in agy that notes whether its home\'s update was checked, and lists one model, and a logged-in home of the run\'s whose update was, '
    'when the live run records Antigravity\'s account reads, '
    'then its usage read and its login read, each logged in and logged out, and its models list each run in a home whose update was checked.',
    () async {
      final scratch = await Directory.systemTemp.createTemp('live-accounts.');
      addTearDown(() => scratch.delete(recursive: true));
      final noted = '${scratch.path}/noted';
      final agy = writeExecutable(
        '${scratch.path}/bin/agy',
        '#!/bin/sh\n'
            'if [ -f "\$HOME/.gemini/antigravity-cli/last_check.timestamp" ]; then\n'
            '  echo checked >> \'$noted\'\n'
            'else\n'
            '  echo unchecked >> \'$noted\'\n'
            'fi\n'
            'if [ "\$1" = models ]; then\n'
            '  printf \'gemini-4-hydrogen-low\\tHydrogen (low)\\n\'\n'
            '  exit 0\n'
            'fi\n'
            'echo \'{"status":"SUCCESS","command":{"name":"usage","data":{"groups":[]}}}\'\n',
      );
      final home = '${scratch.path}/logged-in';
      antigravityChecked(home);

      await recordAccounts(
        LiveAgent.antigravity,
        '${scratch.path}/out',
        cli: agy.path,
        exports: {'HOME': home},
        note: (_) {},
      );

      expect(await File(noted).readAsLines(), [
        'checked',
        'checked',
        'checked',
        'checked',
        'checked',
      ]);
    },
  );

  test(
    'Given a stand-in grok that answers its usage, its whoami and its models list, one model, its model cache written in its home as it lists them, '
    'when the live run records Grok\'s account reads, '
    'then it records its usage read and its login read, each logged in and logged out, and its models list with its cache, and no check of a token (S505).',
    () async {
      final scratch = await Directory.systemTemp.createTemp('live-accounts.');
      addTearDown(() => scratch.delete(recursive: true));
      final grok = writeExecutable(
        '${scratch.path}/bin/grok',
        '#!/bin/sh\n'
            'case "\$1" in\n'
            '  models)\n'
            '    mkdir -p "\$GROK_HOME/agent-host"\n'
            '    echo \'{"models":{"0001":{"name":"grok-4.7","clientDisplayName":"Grok 4.7","parameterDefinitions":[]}}}\' > "\$GROK_HOME/agent-host/models_cache.json"\n'
            '    printf \'Available models:\\n  * grok-4.7 (default)\\n\'\n'
            '    ;;\n'
            '  whoami) echo \'{"isAuthenticated":true}\' ;;\n'
            '  usage) echo \'{}\' ;;\n'
            'esac\n',
      );
      final out = '${scratch.path}/out';

      await recordAccounts(
        LiveAgent.grok,
        out,
        cli: grok.path,
        note: (_) {},
      );

      expect(
        [
          for (final file in Directory(out).listSync(recursive: true))
            if (file is File && !file.path.contains('/models-home/'))
              file.path.substring(out.length + 1),
        ]..sort(),
        [
          'login_logged_in.jsonl',
          'login_logged_out.jsonl',
          'models.jsonl',
          'models/agent-host/models_cache.json',
          'usage_logged_in.jsonl',
          'usage_logged_out.jsonl',
        ],
      );
    },
  );
}
