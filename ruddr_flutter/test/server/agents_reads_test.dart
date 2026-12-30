@Tags(['server'])
library;

import 'dart:async';
import 'dart:io';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_client/ruddr_client.dart' as wire;
import 'package:ruddr_flutter/src/backend/backend.dart';
import 'package:ruddr_flutter/src/backend/server_api.dart';
import 'package:ruddr_flutter/src/backend/server_backend.dart';
import 'package:ruddr_flutter/src/model/agents.dart';
import 'package:ruddr_flutter/src/model/chat.dart';
import 'package:ruddr_flutter/src/shell/box_lists.dart';

import '../support/fake_agents.dart';
import '../support/scratch_core.dart';
import '../support/started_server.dart';

/// How long the server and its agents get for what a test waits on.
const _patience = Duration(seconds: 30);

/// The server's endpoints, keeping when each read of its agents' registry
/// began and ended, when each of the app's watches here, the rail's rows,
/// the projects and the box's lists, heard the server, and how many times
/// the server ended the box's lists. With [tellsAgents] false, the server
/// answers for the rail's rows as one from before A621, which knows nothing of
/// the agents ahead of them: it isn't asked for them.
class _CountingApi extends ClientApi {
  _CountingApi.at(super.uri, {required this.tellsAgents}) : super.at();

  final bool tellsAgents;

  final _clock = Stopwatch()..start();

  /// Each read of the agents, in order: when it began, and when it ended,
  /// null while it's under way.
  final reads = <({Duration began, Duration? ended})>[];

  /// When each watch heard the server, by its name, in order.
  final heard = <String, List<Duration>>{};
  var listsEnded = 0;
  final _heard = StreamController<void>.broadcast();

  /// Now, by this API's clock.
  Duration get now => _clock.elapsed;

  @override
  Future<List<wire.AgentDescriptor>> descriptors() {
    final began = now;
    final at = reads.length;
    reads.add((began: began, ended: null));
    return super.descriptors().whenComplete(() {
      reads[at] = (began: began, ended: now);
      _heard.add(null);
    });
  }

  @override
  Stream<wire.ChatListEvent> watchList() => _hearing(
    'rows',
    tellsAgents ? super.watchList() : streams.chats.watchList(),
  );

  @override
  Stream<wire.ProjectEvent> watchProjects() =>
      _hearing('projects', super.watchProjects());

  @override
  Stream<wire.ShortcutsEvent> watchShortcuts(int chatId) => _hearing(
    'lists',
    super.watchShortcuts(chatId),
    ended: () => listsEnded++,
  );

  Stream<T> _hearing<T>(
    String watch,
    Stream<T> events, {
    void Function()? ended,
  }) => events.transform(
    StreamTransformer.fromHandlers(
      handleData: (event, sink) {
        (heard[watch] ??= []).add(now);
        _heard.add(null);
        sink.add(event);
      },
      handleDone: (sink) {
        ended?.call();
        sink.close();
      },
    ),
  );

  /// When [watch] first heard the server since [since], once it did.
  Future<Duration> heardSince(String watch, Duration since) async {
    Duration? first() => heard[watch]?.where((at) => at > since).firstOrNull;
    if (first() case final at?) return at;
    await _heard.stream.firstWhere((_) => first() != null).timeout(_patience);
    return first()!;
  }

  /// Once no read of the agents is under way.
  Future<void> readsSettled() async {
    bool settled() => reads.every((read) => read.ended != null);
    if (settled()) return;
    await _heard.stream.firstWhere((_) => settled()).timeout(_patience);
  }

  @override
  void close() {
    unawaited(_heard.close());
    super.close();
  }
}

/// The app over a real server on a free port, over a scratch core whose
/// fake Claude lists [commands], paired with it as a desktop, its agents
/// read, with chat [chat] started in it, ready, and its box watching its
/// lists: `flutter test --tags server --run-skipped`. A watch of the app's
/// that ends opens again [reopensAfter] it did. With [tellsAgents] false,
/// it's a server from before A621 ([_CountingApi]). It stops with the group
/// that started it.
final class _AppOnServer {
  _AppOnServer._(this.server, this.api, this.backend, this.app, this.chat);

  final StartedServer server;
  final _CountingApi api;
  final ServerBackend backend;
  final ProviderContainer app;
  final ChatId chat;

  static Future<_AppOnServer> start({
    required List<String> commands,
    required Duration reopensAfter,
    required bool tellsAgents,
  }) async {
    // flutter_test answers every HTTP request with 400 so that widget tests
    // reach no network; these reach a real server, on the loopback.
    final previousHttpOverrides = HttpOverrides.current;
    HttpOverrides.global = null;
    addTearDown(() => HttpOverrides.global = previousHttpOverrides);
    final core = await ScratchCore.start();
    addTearDown(core.stop);
    await installFakeClaude(core, commands: commands);
    final server = await StartedServer.start(core: core);
    addTearDown(server.stop);
    final api = _CountingApi.at(
      Uri.parse('http://127.0.0.1:${server.port}/'),
      tellsAgents: tellsAgents,
    );
    addTearDown(api.close);
    final backend = ServerBackend(api, wait: (_) => reopensAfter);
    await pairAsDesktop(api);
    final app = ProviderContainer(
      overrides: [backendProvider.overrideWithValue(backend)],
    );
    addTearDown(app.dispose);
    // The rail's rows first, as the app's window opens.
    app.listen(chatsProvider, (_, _) {});
    app.listen(agentsProvider, (_, _) {});
    await app.read(agentsProvider.future).timeout(_patience);
    final folder = await Directory('${core.home}/search').create();
    final chat = await backend.launch(
      kind: AgentKind.claude,
      folder: folder.path,
      task: 'Next: the empty state for Search.',
      seed: 'as56',
    );
    final world = _AppOnServer._(server, api, backend, app, chat);
    await world.listedUntil(
      (each) => each.agentId != null && each.word == 'idle',
    );
    app.listen(shortcutsProvider(ChatListsFor(chat)), (_, _) {});
    await api.heardSince('lists', Duration.zero);
    return world;
  }

  /// The chat once [holds] says so of it, as the rail lists it.
  Future<void> listedUntil(bool Function(Chat chat) holds) async {
    bool shows(AsyncValue<List<Chat>> chats) =>
        chats.value?.any((each) => each.id == chat && holds(each)) ?? false;
    if (shows(app.read(chatsProvider))) return;
    final shown = Completer<void>();
    final listening = app.listen(chatsProvider, (_, chats) {
      if (shows(chats) && !shown.isCompleted) shown.complete();
    });
    try {
      await shown.future.timeout(_patience);
    } finally {
      listening.close();
    }
  }
}

void main() {
  group(
    'Given the app paired with a server whose Claude lists compact, opening a watch that ends again at once, a chat started in it, its agents read, and its box told its lists,',
    () {
      late _AppOnServer world;

      setUpAll(() async {
        world = await _AppOnServer.start(
          commands: ['compact'],
          reopensAfter: Duration.zero,
          tellsAgents: true,
        );
      });

      group(
        'when you turn its auto-compact the other way and back five times, each turn listed back,',
        () {
          late int readBefore;

          setUpAll(() async {
            readBefore = world.api.reads.length;
            var on = world.app
                .read(chatsProvider)
                .value!
                .singleWhere((chat) => chat.id == world.chat)
                .autoCompact;
            for (var turn = 0; turn < 10; turn++) {
              on = !on;
              final listed = on;
              await world.backend.setAutoCompact(world.chat, on: listed);
              await world.listedUntil((chat) => chat.autoCompact == listed);
            }
          });

          test('then the app asked for no agents again.', () {
            expect(world.api.reads.length, readBefore);
          });

          test('then the box\'s lists stayed open on the server.', () {
            expect(world.api.listsEnded, 0);
          });
        },
      );
    },
  );

  group(
    'Given the app paired with a server from before A621 whose Claude lists compact, opening a watch that ends again after 200 ms, a chat started in it, its agents read, and its box told its lists,',
    () {
      late _AppOnServer world;

      setUpAll(() async {
        world = await _AppOnServer.start(
          commands: ['compact'],
          reopensAfter: const Duration(milliseconds: 200),
          tellsAgents: false,
        );
      });

      group(
        'when the server restarts, and the rail\'s rows, the projects and the box\'s lists each hear it back,',
        () {
          // How many of the app's watches heard the server back, when the
          // last of these three did, and the reads of the agents since the
          // restart.
          late int back;
          late Duration lastBack;
          late List<({Duration began, Duration? ended})> reads;

          setUpAll(() async {
            final before = world.backend.reach.heardAgain.value;
            final restarted = world.api.now;
            await world.server.restart();
            final backs = [
              for (final watch in ['rows', 'projects', 'lists'])
                await world.api.heardSince(watch, restarted),
            ];
            await world.app.read(agentsProvider.future).timeout(_patience);
            await world.api.readsSettled();
            back = world.backend.reach.heardAgain.value - before;
            lastBack = backs.reduce((a, b) => a > b ? a : b);
            reads = [
              for (final read in world.api.reads)
                if (read.began > restarted) read,
            ];
          });

          test(
            'then the app read the agents as the last of them came back, a read begun then or under way (A376).',
            () {
              expect(
                reads.any(
                  (read) =>
                      read.began >= lastBack ||
                      (read.began <= lastBack && read.ended! >= lastBack),
                ),
                isTrue,
              );
            },
          );

          test(
            'then it read them once at most for each of its watches that heard the server back, a read under way taking those that came back meanwhile (A376).',
            () {
              expect(reads.length, inInclusiveRange(1, back));
            },
          );
        },
      );
    },
  );

  group(
    'Given the app paired with a server that tells its agents ahead of its chats, a chat started in it, and its box told its lists,',
    () {
      late _AppOnServer world;

      setUpAll(() async {
        world = await _AppOnServer.start(
          commands: ['compact'],
          reopensAfter: const Duration(milliseconds: 200),
          tellsAgents: true,
        );
      });

      group(
        "when the server restarts, and the rail's rows, the projects and the box's lists each hear it back,",
        () {
          late Agents before;
          late Agents after;
          late int readSince;

          setUpAll(() async {
            Future<Agents> read() =>
                world.app.read(agentsProvider.future).timeout(_patience);
            before = await read();
            final restarted = world.api.now;
            await world.server.restart();
            for (final watch in ['rows', 'projects', 'lists']) {
              await world.api.heardSince(watch, restarted);
            }
            after = await read();
            readSince = world.api.reads
                .where((read) => read.began > restarted)
                .length;
          });

          test('then the app asked for no agents (A621).', () {
            expect(readSince, 0);
          });

          test('then its agents are as they were.', () {
            expect(after, before);
          });
        },
      );
    },
  );

  test('Given a server from before A621 on a computer with no hc yet, '
      'when an app opens on it, '
      'then it has the agents, no list of chats come yet.', () async {
    final previousHttpOverrides = HttpOverrides.current;
    HttpOverrides.global = null;
    addTearDown(() => HttpOverrides.global = previousHttpOverrides);
    final core = await ScratchCore.silent();
    addTearDown(core.stop);
    final server = await StartedServer.start(core: core);
    addTearDown(server.stop);
    final api = _CountingApi.at(
      Uri.parse('http://127.0.0.1:${server.port}/'),
      tellsAgents: false,
    );
    addTearDown(api.close);
    await pairAsDesktop(api);
    final app = ProviderContainer(
      overrides: [backendProvider.overrideWithValue(ServerBackend(api))],
    );
    addTearDown(app.dispose);

    app.listen(chatsProvider, (_, _) {});
    app.listen(agentsProvider, (_, _) {});
    final agents = await app.read(agentsProvider.future).timeout(_patience);

    expect(
      (
        chats: app.read(chatsProvider).hasValue,
        claude: agents.all.any((agent) => agent.kind == AgentKind.claude),
      ),
      (chats: false, claude: true),
    );
  });

  test('Given a server, '
      "when an app follows its chats naming what the server doesn't know, as a later app does, "
      'then they come first, as for an app from before A621.', () async {
    final previousHttpOverrides = HttpOverrides.current;
    HttpOverrides.global = null;
    addTearDown(() => HttpOverrides.global = previousHttpOverrides);
    final core = await ScratchCore.start();
    addTearDown(core.stop);
    final server = await StartedServer.start(core: core);
    addTearDown(server.stop);
    final api = ClientApi.at(Uri.parse('http://127.0.0.1:${server.port}/'));
    addTearDown(api.close);
    await pairAsDesktop(api);

    final Stream<wire.ChatListEvent> chats = api.streams
        .callStreamingServerEndpoint<
          Stream<wire.ChatListEvent>,
          wire.ChatListEvent
        >('chats', 'watchList', {'later': true}, {});
    final first = await chats.first.timeout(_patience);

    expect((first.kind, first.agents), (wire.ChatListEventKind.snapshot, null));
  });
}
