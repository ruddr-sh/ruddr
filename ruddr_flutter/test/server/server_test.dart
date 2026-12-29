@Tags(['server'])
library;

import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:ruddr_client/ruddr_client.dart' as wire;
import 'package:ruddr_flutter/src/backend/server_api.dart';
import 'package:ruddr_flutter/src/backend/backend.dart' show Refused;
import 'package:ruddr_flutter/src/backend/server_backend.dart';
import 'package:ruddr_flutter/src/model/chat.dart';
import 'package:ruddr_flutter/src/model/live_terminal.dart';
import 'package:ruddr_flutter/src/model/role.dart';
import 'package:ruddr_flutter/src/model/thread.dart';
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
/// core whose login shells find a fake Claude, paired with it as the desktop
/// app pairs (S269): `flutter test --tags server --run-skipped`.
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
    server = await StartedServer.start(core: core);
    addTearDown(server.stop);
    api = CountingApi.at(Uri.parse('http://127.0.0.1:${server.port}/'));
    addTearDown(api.close);
    backend = ServerBackend(
      api,
      wait: (_) => const Duration(milliseconds: 200),
    );
    await pairAsDesktop(api);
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
    'Given the server on a free port over a scratch core with a fake Claude, the app paired with it as a desktop\'s first connection pairs since S269 (0746d9b1), '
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
    'Given the server on a free port over a scratch core with a fake Claude, the app paired with it as a desktop\'s first connection pairs since S269 (0746d9b1), '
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
    'Given the server on a free port over a scratch core with a fake Claude, the app paired with it as a desktop\'s first connection pairs since S269 (0746d9b1), '
    'when you send a message to a chat\'s agent, '
    'then its live terminal prints that the agent got it.',
    () async {
      final chat = await startReady(
        await folderFor('send'),
        'Hello.',
        seed: 'as56',
      );
      final view = StreamController<TerminalViewEvent>();
      addTearDown(view.close);
      view.add(const TerminalViewSized(cols: 120, rows: 40));
      final printed = StringBuffer();
      final got = Completer<void>();
      var bytesDrawn = 0;
      final watch = backend.terminal(chat, view.stream).listen((event) {
        if (event case TerminalOutput(:final bytes)) {
          printed.write(utf8.decode(bytes, allowMalformed: true));
          view.add(TerminalDrawn(bytesDrawn += bytes.length));
          if ('$printed'.contains('got: Both widths, please.') &&
              !got.isCompleted) {
            got.complete();
          }
        }
      });
      addTearDown(watch.cancel);

      await backend.send(chat, 'Both widths, please.');
      await got.future.timeout(patience, onTimeout: () {});

      expect('$printed', contains('got: Both widths, please.'));
    },
  );

  group(
    'Given the server on a free port over a scratch core with a fake Claude, the app paired with it as a desktop\'s first connection pairs since S269 (0746d9b1), and roles for a coordinator on Claude and a reviewer on Codex,',
    () {
      setUpAll(() async {
        await server.giveRoles({
          'coordinator':
              '---\nagent: claude\n---\nYou coordinate this chat\'s work.\n',
          'reviewer': '---\nagent: codex\n---\nYou review the change below.\n',
        });
      });

      test(
        'when the app reads its roles, '
        'then they are those two, by name, each yours, as Roles and teams places them since 9659afc1.',
        () async {
          final roles = await backend.roles();

          expect(
            [for (final role in roles) (role.name, role.agent, role.place)],
            [
              ('coordinator', AgentKind.claude, TemplatePlace.yours),
              ('reviewer', AgentKind.codex, TemplatePlace.yours),
            ],
          );
        },
      );

      test(
        'when you start a chat as its coordinator, '
        'then its Claude agent rests, ready, with the coordinator instructions.',
        () async {
          final folder = await folderFor('coordinator');
          final started = await backend.launch(
            kind: AgentKind.claude,
            folder: folder,
            task: 'Next: the empty state for Search.',
            seed: 'as56',
            role: 'coordinator',
          );

          final chat = await listedUntil(
            started,
            (each) => each.agentId != null && each.word == 'idle',
          );

          final arguments = await File('$folder/launch.args').readAsString();
          final argv = arguments.split('\u0000');

          expect(chat.state, AgentState.idle);
          expect(chat.kind, AgentKind.claude);
          expect(
            argv[argv.indexOf('--append-system-prompt') + 1],
            "You coordinate this chat's work.",
          );
        },
      );

      test(
        'when you start its reviewer with Runs on switched to Claude, '
        'then the Claude agent receives the reviewer instructions.',
        () async {
          final folder = await folderFor('reviewer-on-claude');
          final started = await backend.launch(
            kind: AgentKind.claude,
            folder: folder,
            task: 'Review the change below.',
            seed: 'as56',
            role: 'reviewer',
          );
          final chat = await listedUntil(
            started,
            (each) => each.agentId != null && each.word == 'idle',
          );
          final arguments = await File('$folder/launch.args').readAsString();
          final argv = arguments.split('\u0000');

          expect(chat.state, AgentState.idle);
          expect(chat.kind, AgentKind.claude);
          expect(
            argv[argv.indexOf('--append-system-prompt') + 1],
            'You review the change below.',
          );
        },
      );

      test('when you start a chat as a designer, a role it hasn\'t got, '
          'then it is refused in the server\'s words.', () async {
        final start = backend.launch(
          kind: AgentKind.claude,
          folder: await folderFor('designer'),
          task: 'Next: the empty state for Search.',
          seed: 'as56',
          role: 'designer',
        );

        await expectLater(
          start,
          throwsA(
            isA<Refused>().having(
              (refusal) => refusal.reason,
              'reason',
              'no role designer',
            ),
          ),
        );
      });
    },
  );

  group(
    'Given the server on a free port over a scratch core with a fake Claude, the app paired with it as a desktop\'s first connection pairs since S269 (0746d9b1), '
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
    'Given the server on a free port over a scratch core with a fake Claude, the app paired with it as a desktop\'s first connection pairs since S269 (0746d9b1), '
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
