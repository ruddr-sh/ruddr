@Tags(['server'])
@Timeout(Duration(minutes: 4))
library;

import 'dart:async';
import 'dart:io';

import 'package:command_client/command_client.dart' as wire;
import 'package:command_flutter/src/backend/server_api.dart';
import 'package:command_flutter/src/backend/server_backend.dart';
import 'package:command_flutter/src/model/chat.dart';
import 'package:command_flutter/src/model/thread.dart';
import 'package:flutter_test/flutter_test.dart';

import '../support/fake_agents.dart';
import '../support/scratch_core.dart';
import '../support/started_server.dart';

/// How long the server and its agents get for what a test waits on.
const patience = Duration(seconds: 30);

/// The server's endpoints, counting how often the rail's rows were opened.
class CountingApi extends ClientApi {
  CountingApi.at(super.uri) : super.at();

  var listOpenings = 0;

  @override
  Stream<wire.ChatListEvent> watchList() {
    listOpenings++;
    return super.watchList();
  }
}

/// The app's backend over a real server on a free port, over a scratch hc
/// core whose login shells find a fake Claude: `flutter test --tags server
/// --run-skipped`.
void main() {
  late ScratchCore core;
  late StartedServer server;
  late CountingApi api;
  late ServerBackend backend;
  late Stream<List<Chat>> lists;
  late List<Chat> listed;

  setUpAll(() async {
    // flutter_test answers every HTTP request with 400 so that widget tests
    // reach no network; these reach a real server, on the loopback.
    final previousHttpOverrides = HttpOverrides.current;
    HttpOverrides.global = null;
    addTearDown(() => HttpOverrides.global = previousHttpOverrides);
    core = await ScratchCore.start();
    addTearDown(core.stop);
    await installFakeClaude(core);
    server = await StartedServer.start(
      port: await freeLoopbackPort(),
      core: core,
    );
    addTearDown(server.stop);
    api = CountingApi.at(Uri.parse('http://127.0.0.1:${server.port}/'));
    addTearDown(api.client.close);
    backend = ServerBackend(
      api,
      wait: (_) => const Duration(milliseconds: 200),
    );
    lists = backend.watchChats().asBroadcastStream(
      onCancel: (subscription) => subscription.cancel(),
    );
    final listening = lists.listen((chats) => listed = chats);
    addTearDown(listening.cancel);
    listed = await lists.first.timeout(patience);
  });

  /// A folder of the scratch home for one chat, named [name].
  Future<String> folderFor(String name) async =>
      (await Directory('${core.home}/$name').create()).path;

  /// The chat [chat] once [holds] says so of it, as the rail lists it.
  Future<Chat> listedUntil(ChatId chat, bool Function(Chat chat) holds) {
    bool shows(List<Chat> chats) =>
        chats.any((each) => each.id == chat && holds(each));
    Chat of(List<Chat> chats) => chats.firstWhere((each) => each.id == chat);
    if (shows(listed)) return Future.value(of(listed));
    return lists.firstWhere(shows).timeout(patience).then(of);
  }

  /// Starts a chat in [folder] with [task], once its agent rests, ready.
  Future<ChatId> startReady(
    String folder,
    String task, {
    required String seed,
  }) async {
    final chat = await backend.launch(
      kind: AgentKind.claude,
      folder: folder,
      task: task,
      seed: seed,
    );
    await listedUntil(
      chat,
      (each) => each.agentId != null && each.word == 'idle',
    );
    return chat;
  }

  group(
    'Given the server on a free port over a scratch core with a fake Claude, '
    'when you start a chat with a task,',
    () {
      late String folder;
      late Chat chat;

      setUpAll(() async {
        folder = await folderFor('start');
        chat = await listedUntil(
          await startReady(
            folder,
            'Next: the empty state for Search.',
            seed: 'as56',
          ),
          (_) => true,
        );
      });

      test('then the rail lists it as a New chat, untitled.', () {
        expect((chat.name, chat.titled), ('New chat', false));
      });

      test('then its avatar is drawn from the seed it started with.', () {
        expect(chat.avatarSeed, 'as56');
      });

      test('then it works in its folder, whose name is its project.', () {
        expect((chat.folder, chat.project), (folder, 'start'));
      });

      test('then its agent, ready, rests.', () {
        expect(chat.state, AgentState.idle);
      });
    },
  );

  test(
    'Given the server on a free port over a scratch core with a fake Claude, '
    'when you start a chat in ~, '
    'then it works in the server\'s home.',
    () async {
      final started = await backend.launch(
        kind: AgentKind.claude,
        folder: '~',
        task: 'Next: the empty state for Search.',
        seed: 'as56',
      );

      final chat = await listedUntil(started, (each) => each.folder != null);

      expect(chat.folder, core.home);
    },
  );

  test(
    'Given the server on a free port over a scratch core with a fake Claude, '
    'when you send a message to a chat\'s agent, '
    'then its screen shows the agent got it.',
    () async {
      final chat = await startReady(
        await folderFor('send'),
        'Hello.',
        seed: 'as56',
      );

      await backend.send(chat, 'Both widths, please.');

      final deadline = DateTime.now().add(patience);
      var screen = '';
      while (DateTime.now().isBefore(deadline) &&
          !screen.contains('got: Both widths, please.')) {
        screen = (await backend.screen(chat)).text;
        await Future<void>.delayed(const Duration(milliseconds: 200));
      }
      expect(screen, contains('got: Both widths, please.'));
    },
  );

  test(
    'Given the server on a free port over a scratch core with a fake Claude, '
    'when you press Esc in a chat\'s screen, '
    'then its thread shows the press.',
    () async {
      final chat = await startReady(
        await folderFor('keys'),
        'Hello.',
        seed: 'as56',
      );
      final changes = backend
          .watchThread(chat)
          .asBroadcastStream(onCancel: (subscription) => subscription.cancel());
      final pressed = changes
          .expand((change) => change.items.whereType<Notice>())
          .first
          .timeout(patience);
      await changes.first.timeout(patience);

      await backend.keys(chat, 'esc');

      expect((await pressed).text, 'You pressed Esc');
    },
  );

  group(
    'Given the server on a free port over a scratch core with a fake Claude, '
    'when the agent writes its title and a reply,',
    () {
      late ChatId chat;
      late Chat titled;
      late ThreadPage page;

      setUpAll(() async {
        final folder = await folderFor('reply');
        chat = await startReady(
          folder,
          'Next: the empty state for Search.',
          seed: 'as56',
        );
        final transcript = File(
          await File('$folder/transcript.path').readAsString(),
        );
        await transcript.writeAsString(
          '{"type":"ai-title","aiTitle":"Search: empty state"}\n'
          '{"isSidechain":false,"message":{"id":"msg_1","content":'
          '[{"type":"text","text":"Two layouts are ready."}]},'
          '"type":"assistant","uuid":"reply-1",'
          '"timestamp":"2026-11-06T14:29:00.000Z"}\n',
          mode: FileMode.append,
        );
        titled = await listedUntil(chat, (each) => each.titled);
        page = await backend.page(chat);
      });

      test('then the rail lists the chat by its title.', () {
        expect(titled.name, 'Search: empty state');
      });

      test('then its newest page holds the reply.', () {
        expect(page.items.whereType<AgentMessage>().map((item) => item.text), [
          'Two layouts are ready.',
        ]);
      });
    },
  );

  group(
    'Given the server on a free port over a scratch core with a fake Claude, '
    'when the server stops and comes back,',
    () {
      late ChatId chat;
      late Chat back;
      late ThreadChange startedOver;

      setUpAll(() async {
        chat = await startReady(
          await folderFor('restart'),
          'Hello.',
          seed: 'as56',
        );
        final changes = backend
            .watchThread(chat)
            .asBroadcastStream(
              onCancel: (subscription) => subscription.cancel(),
            );
        final listening = changes.listen((_) {});
        addTearDown(listening.cancel);
        await changes.first.timeout(patience);
        final again = changes
            .firstWhere((change) => change.resync)
            .timeout(patience);
        final openings = api.listOpenings;
        final relisted = lists
            .firstWhere(
              (chats) =>
                  api.listOpenings > openings &&
                  chats.any((each) => each.id == chat),
            )
            .timeout(patience);

        await server.restart();

        startedOver = await again;
        back = (await relisted).firstWhere((each) => each.id == chat);
      });

      test('then the rail lists the chat again, its agent still in it.', () {
        expect(back.agentId, isNotNull);
      });

      test('then its thread starts over and reads its newest page again.', () {
        expect(startedOver.reread, isTrue);
      });
    },
  );
}
