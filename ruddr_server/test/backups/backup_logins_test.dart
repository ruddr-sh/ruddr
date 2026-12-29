import 'dart:io';

import 'package:ruddr_server/src/backups/backups.dart';
import 'package:ruddr_server/src/generated/protocol.dart' show AgentKind;
import 'package:ruddr_server/src/machine/libc.dart' show chmod;
import 'package:ruddr_server/src/machine/login_folders.dart';
import 'package:sqlite3/sqlite3.dart' show sqlite3;
import 'package:test/test.dart';

import 'support/backup_world.dart';

/// A backup holds your subscriptions' login files, yours alone to read, so one
/// brought back on a new disk needs no sign-in again (S802).
void main() {
  group(
    'Given a data folder with the login files of Codex\'s Second and Grok\'s Third, each in a folder yours alone, Codex\'s with a link to Main\'s config,',
    () {
      const codex = 'logins/codex/0123456789abcdef';
      const grok = 'logins/grok/fedcba9876543210';
      late String data;

      setUpAll(() async {
        data = await scratchFolder('data');
        final db = sqlite3.open('$data/ruddr.db');
        try {
          final latest = (await File(
            'migrations/migration_registry.txt',
          ).readAsLines()).lastWhere((line) => line.trim().isNotEmpty);
          db.execute(
            await File('migrations/$latest/definition.sql').readAsString(),
          );
          db.execute(
            'INSERT INTO claude_subscription '
            '(agentKind, name, token, addedAt, loginFile) VALUES (?, ?, ?, ?, ?)',
            ['codex', 'Second', '', 1797600000000, '$data/$codex/auth.json'],
          );
          db.execute(
            'INSERT INTO claude_subscription '
            '(agentKind, name, token, addedAt, loginFile) VALUES (?, ?, ?, ?, ?)',
            ['grok', 'Third', '', 1797600000000, '$data/$grok/auth.json'],
          );
        } finally {
          db.close();
        }
        await writeFiles(data, {
          '$codex/auth.json': '{"made":"codex"}',
          '$grok/auth.json': '{"made":"grok"}',
        });
        await Link('$data/$codex/config.toml').create('/main/config.toml');
        for (final folder in ['logins', codex, grok]) {
          chmod('$data/$folder', 0x1c0);
        }
        for (final folder in [codex, grok]) {
          chmod('$data/$folder/auth.json', 0x180);
        }
      });

      group('when its backup is brought back on a new disk,', () {
        late ProcessResult ran;
        late List<String> loginContents;
        late List<int> rights;
        late String configTarget;
        late List<bool> canReadLogin;

        setUpAll(() async {
          final archive = await Backups(
            dataFolder: data,
            database: '$data/ruddr.db',
            folder: () => scratchFolder('backups'),
          ).take();
          await File('$data/$codex/auth.json').delete();
          await File('$data/$grok/auth.json').delete();
          final restored = await scratchFolder('new-disk');
          await writeFiles(restored, {
            'bundle/bin/main': 'a server',
            // It knows no service, and answers.
            'systemctl': '#!/bin/sh\n[ "\$2" = show-environment ]\n',
          });
          chmod('$restored/bundle/bin/main', 0x1ed);
          chmod('$restored/systemctl', 0x1ed);
          await File('tool/restore.sh').copy('$restored/restore.sh');
          ran = await Process.run(
            'sh',
            ['$restored/restore.sh', archive!],
            environment: {'SYSTEMCTL': '$restored/systemctl'},
          );
          if (ran.exitCode != 0) return;

          loginContents = [
            File('$restored/$codex/auth.json').readAsStringSync(),
            File('$restored/$grok/auth.json').readAsStringSync(),
          ];
          rights = [
            for (final path in [
              'logins',
              codex,
              '$codex/auth.json',
              grok,
              '$grok/auth.json',
            ])
              FileStat.statSync('$restored/$path').mode & 0x1ff,
          ];
          configTarget = Link('$restored/$codex/config.toml').targetSync();
          // A start reads each row's login where the data folder is now.
          final [codexLogin, grokLogin] = rowsOf(
            '$restored/ruddr.db',
            'claude_subscription',
            'loginFile',
          );
          final logins = LoginFolders('$restored/logins');
          canReadLogin = [
            File(logins.here(AgentKind.codex, codexLogin)).existsSync(),
            File(logins.here(AgentKind.grok, grokLogin)).existsSync(),
          ];
        });

        test('then it\'s brought back.', () {
          expect(ran.exitCode, 0, reason: '${ran.stderr}');
        });

        test('then each login file is where it was, as it was.', () {
          expect(loginContents, ['{"made":"codex"}', '{"made":"grok"}']);
        });

        test('then you alone can read them, or open their folders.', () {
          expect(rights, [0x1c0, 0x1c0, 0x180, 0x1c0, 0x180]);
        });

        test('then Codex\'s folder links Main\'s config still.', () {
          expect(configTarget, '/main/config.toml');
        });

        test('then both subscriptions have a login file they can read.', () {
          expect(canReadLogin, [true, true]);
        });
      });
    },
  );
}
