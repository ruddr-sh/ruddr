import 'dart:io';

import 'package:ruddr_client/paired_key.dart';
import 'package:ruddr_client/ruddr_client.dart' show Client;
import 'package:test/test.dart';

import '../chats/support/link_lines.dart' show claudeToolUse;
import '../hc/support/fake_core.dart';
import '../hc/support/waits.dart';
import '../team/support/team_support.dart';
import '../server_start_test.dart' show StartedServer;
import '../support/scratch_files.dart';
import 'support/fixtures.dart';

/// What the server read of a chat's record is kept after its answer, a moment
/// later (S828): a stop within that moment, as an update's, keeps it too. Runs
/// the compiled server, on a fake hc.
void main() {
  test(
    'Given a server with a project and a chat whose agent has just edited lib/harbor.dart in its folder, '
    'when you ask who wrote that file, and the server is stopped as it answers, that edit not kept yet, '
    'then it ends by itself, and its folder keeps what the chat\'s record told of that edit.',
    () async {
      final repository = await gitRepository(name: 'harbor');
      final record = '${await newScratch('readings-kept')}/claude.jsonl';
      await writeLines(record, []);
      final core = await FakeHcCore.start();
      addTearDown(core.stop);
      final first = await StartedServer.start(
        entrypoint: 'test/fixtures/with_a_project.dart',
        environment: {
          'PROJECT_FOLDER': repository,
          'HELD_TRANSCRIPT': record,
          'HC_SOCKET': core.socketPath,
          'RUDDR_SHELL': '/bin/sh',
        },
      );
      addTearDown(first.stop);
      final made = File('${first.folder}/project');
      await until(made.existsSync, what: 'the project');
      final project = int.parse(made.readAsStringSync());
      // The chat was put in beside it once it had read its chats: started
      // again, it has it among them.
      final server = await first.restarted();
      addTearDown(server.stop);
      final app = Client('http://127.0.0.1:${server.port}/')
        ..authKeyProvider = PairedKey(await server.appToken);
      addTearDown(app.close);
      await appendLines(record, [
        claudeToolUse('toolu_1', 'Edit', {
          'file_path': '$repository/lib/harbor.dart',
          'old_string': 'a',
          'new_string': 'b',
        }, DateTime.now()),
      ]);

      final writer = await app.files.writer(
        project,
        repository,
        'lib/harbor.dart',
      );
      if (writer == null) throw StateError('no chat wrote it');
      final kept = File('${server.folder}/work/$writer.json');
      final keptBefore =
          kept.existsSync() &&
          kept.readAsStringSync().contains('$repository/lib/harbor.dart');
      await server.stopProcess();

      expect(
        [keptBefore, await server.ended, kept.readAsStringSync()],
        [false, 0, contains('$repository/lib/harbor.dart')],
      );
    },
  );
}
