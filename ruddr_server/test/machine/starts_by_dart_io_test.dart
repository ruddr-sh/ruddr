import 'dart:io';

import 'package:test/test.dart';

/// What the server starts by dart:io itself, a fork of all it holds, and why
/// each isn't its spawner's to start (S825; L407 §5,
/// docs/probes/l407-process-starts.md). Whatever else it starts, to read
/// what it says, goes through its spawner (`Starts`), so a new start by
/// dart:io belongs there, or here with its reason.
const _byDartIo = {
  // It writes, and no write is lost with a spawner.
  'lib/src/agents/agent_versions.dart: start': [
    'an agent\'s update, in a group of its own',
  ],
  'lib/src/backups/backups.dart: start': ['tar and dd, which write a backup'],
  'lib/src/machine/machine_adds.dart: start': [
    'an installer, in a group of its own',
  ],
  'lib/src/pairing/wifi_certificate.dart: start': [
    'openssl, which writes the certificate',
  ],
  'lib/src/projects/agent_keeps.dart: start': ['a chmod of a file it writes'],
  'lib/src/projects/folder_moves.dart: start': ['a chmod of a file it writes'],
  'lib/src/reviews/review_git.dart: start': [
    'tar, fed a whole tree: the spawner holds no writer back',
  ],

  // It outlives the server, or ends it.
  'lib/src/machine/app_gone.dart: start': [
    'launchctl ends the server',
    'systemd-run ends the server',
  ],
  'lib/src/machine/core_start.dart: start': ['hc\'s core'],
  'lib/src/units/land_runner.dart: start': [
    'the land\'s own command, by its runner, another program',
  ],

  // Its end is told as it ends, whatever still holds its output.
  'lib/src/decisions/head_folders.dart: start': [
    'a project\'s configuring, which can leave a daemon',
  ],
  'lib/src/machine/provider_accounts.dart: start': [
    'an agent\'s own program, asked about its account',
  ],
  'lib/src/units/landing.dart: start': [
    'the detached land runner outlives the server',
    'checker ssh must report its exit while a child holds its output',
  ],
  'lib/src/units/migration_remake.dart: start': [
    'the generator, whose exit tells the server\'s stop',
  ],

  // It runs on beside the server, started once in a while.
  'lib/src/grok/grok_reader.dart: start': ['a session\'s follower'],
  'lib/src/languages/lsp_client.dart: start': ['a language server'],
  'lib/src/machine/awake_holder.dart: start': [
    'caffeinate, what keeps a Mac awake',
  ],
  'lib/src/machine/machine_service.dart: start': ['the PowerShell loop'],
  'lib/src/machine/wsl_hold.dart: start': ['what keeps WSL up'],
  'lib/src/pages/headless_chromium.dart: start': ['Chromium'],

  // It's read at once, where nothing can wait.
  'lib/src/machine/mac_reader.dart: runSync': [
    'ps reads the process start stamp used by the land and session checks',
    'lsof lists the processes with files open in a folder',
  ],
  'lib/src/machine/system_reader.dart: runSync': ['getconf, once'],

  // The spawner itself.
  'lib/src/starts/spawner.dart: start': ['what the server asked it for'],
  'lib/src/starts/starts.dart: start': ['the spawner'],
  'lib/src/starts/starts.dart: run': ['its build, from the sources'],
};

void main() {
  test('Given the server\'s code, '
      'when each start of a program by dart:io is looked for, '
      'then each is one named here with why it isn\'t the spawner\'s.', () {
    final start = RegExp(r'\bProcess\.(start|runSync|run)\b(?!Mode)');
    final found = [
      for (final entry in Directory('lib').listSync(recursive: true))
        if (entry is File &&
            entry.path.endsWith('.dart') &&
            !entry.path.startsWith('lib/src/generated/'))
          for (final line in entry.readAsLinesSync())
            if (!line.trimLeft().startsWith('//'))
              for (final match in start.allMatches(line))
                '${entry.path}: ${match[1]}',
    ];

    expect(
      found,
      unorderedEquals([
        for (final MapEntry(:key, :value) in _byDartIo.entries)
          for (final _ in value) key,
      ]),
    );
  });
}
