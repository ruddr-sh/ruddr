import 'dart:io';

import 'package:ruddr_client/paired_key.dart';
import 'package:ruddr_client/ruddr_client.dart'
    show ChatLinks, Client, ServerpodClientException;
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

  group(
    'Given a server with two chats, your app open on it, long reads of their records under way, and the links you ask of one waiting for them,',
    () {
      late StartedServer server;
      late Future<ChatLinks> links;

      setUpAll(() async {
        final core = await FakeHcCore.start();
        addTearDown(core.stop);
        final first = await StartedServer.start(
          entrypoint: 'test/fixtures/with_long_reads_under_way.dart',
          environment: {
            'HC_SOCKET': core.socketPath,
            'RUDDR_SHELL': '/bin/sh',
          },
        );
        addTearDown(first.stop);
        await until(
          File('${first.folder}/made').existsSync,
          what: 'the two chats',
        );
        final token = await first.appToken;
        server = await first.restarted();
        addTearDown(server.stop);
        final app = Client('http://127.0.0.1:${server.port}/')
          ..authKeyProvider = PairedKey(token);
        addTearDown(app.close);
        app.chats
            .watchModels(null)
            .listen(
              (_) {},
              onError: (Object _) {
                /* The stop ends it. */
              },
            );
        final waiting = File('${server.folder}/waiting');
        await until(
          () =>
              waiting.existsSync() && int.parse(waiting.readAsStringSync()) > 1,
          what: 'the reads of both chats to wait for their turn',
        );
        var ended = false;
        links = app.chat.links(1).whenComplete(() => ended = true);
        links.ignore();
        // Answered since, so the links are under way there.
        await app.agents.descriptors();
        if (ended) throw StateError('the links ended before the stop');
      });

      group('when it is stopped,', () {
        late List<String> said;
        late Object? answered;

        setUpAll(() async {
          final answer = links.then<Object?>(
            (links) => links,
            onError: (Object error) => error,
          );
          await server.stopProcess();
          answered = await untilDone(answer, 'the links to end');
          said = server.output.split('\n');
        });

        test(
          'then its log says once that its reads under way end there (S968).',
          () {
            expect(
              said.where(
                (line) => line.contains('its reads under way end here'),
              ),
              hasLength(1),
            );
          },
        );

        test(
          'then it says of no chat, and of no call, that it could not be read (S968).',
          () {
            expect(
              said.where((line) => line.contains('no more is read')),
              isEmpty,
            );
          },
        );

        test(
          'then what you asked fails, and is answered with no links (S968).',
          () {
            expect(answered, isA<ServerpodClientException>());
          },
        );
      });
    },
  );
}
