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
/// (L274).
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
}
