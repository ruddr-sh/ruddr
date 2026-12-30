@Tags(['server'])
library;

import 'dart:io';

import 'package:ruddr_flutter/src/backend/server_api.dart';
import 'package:ruddr_flutter/src/backend/server_backend.dart';
import 'package:ruddr_flutter/src/model/chat.dart';
import 'package:ruddr_flutter/src/model/chat_model.dart';
import 'package:ruddr_flutter/src/model/thread.dart' show ThreadChange;
import 'package:flutter_test/flutter_test.dart';

import '../support/fake_agents.dart';
import '../support/scratch_core.dart';
import '../support/started_server.dart';

void main() {
  late ScratchCore core;

  setUpAll(() async {
    final overrides = HttpOverrides.current;
    HttpOverrides.global = null;
    addTearDown(() => HttpOverrides.global = overrides);
    core = await ScratchCore.start();
    addTearDown(core.stop);
    await installFakeClaude(core);
  });

  group(
    'Given Claude keeps its transcripts for ten days in a scratch home, and the app paired with its server as a desktop\'s first connection pairs since S269 (0746d9b1),',
    () {
      late ServerBackend backend;

      setUpAll(() async {
        final settings = await File(
          '${core.home}/.claude/settings.json',
        ).create(recursive: true);
        await settings.writeAsString('{"cleanupPeriodDays": 10}');
        final server = await StartedServer.start(core: core);
        addTearDown(server.stop);
        final api = ClientApi.at(Uri.parse('http://127.0.0.1:${server.port}/'));
        addTearDown(api.close);
        backend = ServerBackend(api);
        await pairAsDesktop(api);
      });

      group('when you start a chat and follow its thread,', () {
        late DateTime written;
        late DateTime expires;

        setUpAll(() async {
          const patience = Duration(seconds: 30);
          final folder = await Directory('${core.home}/expiry').create();
          final lists = backend.watchChats().asBroadcastStream(
            onCancel: (subscription) => subscription.cancel(),
          );
          List<Chat> listed = [];
          final watching = lists.listen((chats) => listed = chats);
          addTearDown(watching.cancel);
          await lists.first.timeout(patience);

          final chat = await backend.launch(
            kind: AgentKind.claude,
            folder: folder.path,
            task: 'Hello.',
            seed: 'as56',
          );
          bool ready(List<Chat> chats) => chats.any(
            (each) =>
                each.id == chat && each.agentId != null && each.word == 'idle',
          );
          if (!ready(listed)) await lists.firstWhere(ready).timeout(patience);
          final transcript = File(
            await File('${folder.path}/transcript.path').readAsString(),
          );
          written = await transcript.lastModified();

          expires = await backend
              .watchModels()
              .expand(
                (change) => switch (change) {
                  ChatModelWhole(:final model) when model.chat == chat => [
                    ?model.expiry?.at,
                  ],
                  ChatThreadChanged(
                    chat: final on,
                    change: ThreadChange(:final expiry?),
                  )
                      when on == chat =>
                    [?expiry.at],
                  _ => const <DateTime>[],
                },
              )
              .first
              .timeout(patience);
        });

        test(
          'then its model says history expires ten days after the transcript was written.',
          () {
            expect(
              expires.difference(written.add(const Duration(days: 10))).abs(),
              lessThan(const Duration(seconds: 2)),
            );
          },
        );
      });
    },
  );
}
