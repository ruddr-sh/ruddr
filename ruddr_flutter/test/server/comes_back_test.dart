@Tags(['server'])
library;

import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_client/ruddr_client.dart' as wire;
import 'package:ruddr_flutter/src/backend/backend.dart';
import 'package:ruddr_flutter/src/backend/server_api.dart';
import 'package:ruddr_flutter/src/backend/server_backend.dart';
import 'package:ruddr_flutter/src/model/chat.dart';
import 'package:ruddr_flutter/src/model/chat_model.dart';
import 'package:ruddr_flutter/src/model/thread.dart';
import 'package:ruddr_flutter/src/shell/chat_models.dart';
import 'package:ruddr_flutter/src/shell/thread_state.dart';

import '../support/fake_agents.dart';
import '../support/scratch_core.dart';
import '../support/started_server.dart';

// The app back on the server's own stream of chats (A460; S643): what the
// server says stands, the window keeps, and what it tells again, it takes.
// The rows of both sides' tables are each side's own tests'
// (ruddr_server/test/chats/chat_marks_test.dart;
// test/shell/chats_held_test.dart).

/// How long the server and its agents get for what a test waits on.
const patience = Duration(seconds: 30);

/// The server's endpoints, keeping what each opening of the chats' models
/// told, whose connection [drops], and stays away until [away] completes.
class DroppingApi extends ClientApi {
  DroppingApi.at(super.uri) : super.at();

  /// What each opening of the chats' models told, in order.
  final openings = <List<wire.ChatModelEvent>>[];
  final _heard = StreamController<void>.broadcast();
  final _opens = StreamController<void>.broadcast();
  StreamController<wire.ChatModelEvent>? _through;
  StreamSubscription<wire.ChatModelEvent>? _open;

  /// While set, the next opening goes to the server once it completes.
  Completer<void>? away;

  @override
  Stream<wire.ChatModelEvent> watchModels(
    wire.ChatView? view, {
    bool cards = false,
    List<wire.HeldChat>? holds,
    int? shows,
  }) {
    final told = <wire.ChatModelEvent>[];
    openings.add(told);
    _opens.add(null);
    final through = _through = StreamController<wire.ChatModelEvent>();
    Future<void> opens() async {
      await away?.future.timeout(patience);
      _open = super
          .watchModels(view, cards: cards, holds: holds, shows: shows)
          .listen(
            (event) {
              told.add(event);
              through.add(event);
              _heard.add(null);
            },
            onError: through.addError,
            onDone: through.close,
          );
    }

    unawaited(opens());
    through.onCancel = () => _open?.cancel();
    return through.stream;
  }

  /// The connection of the chats' models goes, and the window asks for it
  /// again, which waits until [away] completes.
  Future<void> drops() async {
    away = Completer();
    final again = _opens.stream.first.timeout(patience);
    await _open?.cancel();
    await _through?.close();
    await again;
  }

  /// Waits until the latest opening told every one of [chats] and each of
  /// its parts, then lets the window take them.
  Future<void> caughtUp(Iterable<ChatId> chats) async {
    bool isIn(ChatId chat) =>
        openings.last
            .where((event) => event.chatId == chat.value)
            .map((event) => event.model?.follows ?? event.follows)
            .nonNulls
            .lastOrNull
            ?.isEmpty ??
        false;
    while (!chats.every(isIn)) {
      await _heard.stream.first.timeout(patience);
    }
    await pumpEventQueue();
  }

  /// The latest opening's first word on [chat].
  wire.ChatModelEventKind answerFor(ChatId chat) =>
      openings.last.firstWhere((event) => event.chatId == chat.value).kind;
}

void main() {
  late ScratchCore core;
  late StartedServer server;
  late String? token;
  late ServerBackend starts;
  late Stream<List<Chat>> lists;
  late List<Chat> listed;
  late ChatId atlas;
  late ChatId harbor;

  /// Waits until the rail lists [chat] as [holds] says.
  Future<void> listedAs(ChatId chat, bool Function(Chat chat) holds) async {
    bool shows(List<Chat> chats) =>
        chats.any((each) => each.id == chat && holds(each));
    if (!shows(listed)) await lists.firstWhere(shows).timeout(patience);
  }

  /// The agent of the chat in folder [name] writes [message], known as [id]
  /// and of [type], in its transcript, as Claude does.
  Future<void> writes(
    String name, {
    required String type,
    required String id,
    required Object message,
  }) async {
    final transcript = File(
      await File('${core.home}/$name/transcript.path').readAsString(),
    );
    final line = jsonEncode({
      'isSidechain': false,
      'type': type,
      'uuid': id,
      'timestamp': DateTime.now().toUtc().toIso8601String(),
      'message': message,
    });
    await transcript.writeAsString('$line\n', mode: FileMode.append);
  }

  /// Starts a chat in the scratch home's folder [name] with "Hello.", once
  /// its agent rests, ready, and took it.
  Future<ChatId> startReady(String name) async {
    final folder = await Directory('${core.home}/$name').create();
    final chat = await starts.launch(
      kind: AgentKind.claude,
      folder: folder.path,
      task: 'Hello.',
      seed: 'as56',
    );
    await listedAs(chat, (each) => each.agentId != null && each.word == 'idle');
    await writes(
      name,
      type: 'user',
      id: 'hello-$name',
      message: {'content': 'Hello.'},
    );
    return chat;
  }

  /// The agent of [chat], in folder [name], replies [text], and the server
  /// has read it.
  Future<void> replies(ChatId chat, String name, String text) async {
    await writes(
      name,
      type: 'assistant',
      id: '$name $text',
      message: {
        'id': '$name $text',
        'content': [
          {'type': 'text', 'text': text},
        ],
      },
    );
    await listedAs(chat, (each) => each.latest == text);
  }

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
    final api = ClientApi.at(Uri.parse('http://127.0.0.1:${server.port}/'));
    addTearDown(api.close);
    starts = ServerBackend(api, wait: (_) => const Duration(milliseconds: 200));
    // A server's first pairing is one app's, which both connections are.
    token = (await api.claimPairing(wire.DevicePlatform.linux, null)).token;
    api.pairedToken = token;
    lists = starts.watchChats().asBroadcastStream(
      onCancel: (subscription) => subscription.cancel(),
    );
    final listening = lists.listen((chats) => listed = chats);
    addTearDown(listening.cancel);
    listed = await lists.first.timeout(patience);
    atlas = await startReady('atlas');
    harbor = await startReady('harbor');
  });

  group(
    "Given a window holding atlas and harbor, two chats of a real server's, each with a reply, its connection dropped,",
    () {
      late DroppingApi api;
      late ProviderContainer window;
      late Map<ChatId, ChatModel> held;

      setUp(() async {
        await replies(atlas, 'atlas', 'Drawn at ${DateTime.now()}.');
        await replies(harbor, 'harbor', 'Docked at ${DateTime.now()}.');
        api = DroppingApi.at(Uri.parse('http://127.0.0.1:${server.port}/'))
          ..pairedToken = token;
        addTearDown(api.close);
        window = ProviderContainer(
          overrides: [
            backendProvider.overrideWithValue(
              ServerBackend(
                api,
                wait: (_) => const Duration(milliseconds: 200),
              ),
            ),
          ],
        );
        addTearDown(window.dispose);
        window.listen(chatModelsProvider, (_, _) {});
        await api.caughtUp([atlas, harbor]);
        held = window.read(chatModelsProvider);
        await api.drops();
      });

      test(
        'when it comes back, '
        'then the server says both stand, and the window holds the turns it held.',
        () async {
          api.away!.complete();
          await api.caughtUp([atlas, harbor]);

          final now = window.read(chatModelsProvider);
          expect(
            [
              api.answerFor(atlas),
              api.answerFor(harbor),
              now[atlas]!.turn,
              now[harbor]!.turn,
            ],
            [
              wire.ChatModelEventKind.held,
              wire.ChatModelEventKind.held,
              same(held[atlas]!.turn),
              same(held[harbor]!.turn),
            ],
          );
        },
      );

      test(
        'when atlas\'s agent replies "Built." meanwhile, and it comes back, '
        'then atlas is told again, ending with "Built.", and harbor stands.',
        () async {
          await replies(atlas, 'atlas', 'Built.');
          api.away!.complete();
          await api.caughtUp([atlas, harbor]);

          final now = window.read(chatModelsProvider);
          expect(
            [
              api.answerFor(atlas),
              api.answerFor(harbor),
              now[atlas]!.turn.items.whereType<AgentMessage>().last.text,
              now[harbor]!.turn,
            ],
            [
              wire.ChatModelEventKind.model,
              wire.ChatModelEventKind.held,
              'Built.',
              same(held[harbor]!.turn),
            ],
          );
        },
      );

      test(
        'when the server starts anew, and it comes back, '
        'then the server says both stand, and the window holds the messages it held (S819).',
        () async {
          await server.restart();
          api.away!.complete();
          await api.caughtUp([atlas, harbor]);

          final now = window.read(chatModelsProvider);
          expect(
            [
              api.answerFor(atlas),
              api.answerFor(harbor),
              now[atlas]!.turn.items,
              now[harbor]!.turn.items,
            ],
            [
              wire.ChatModelEventKind.held,
              wire.ChatModelEventKind.held,
              held[atlas]!.turn.items,
              held[harbor]!.turn.items,
            ],
          );
        },
      );

      test(
        'when atlas is opened, its agent replies "Shipped." meanwhile, the server starts anew, and it comes back, '
        'then its thread ends with "Shipped.".',
        () async {
          window.listen(threadProvider(atlas), (_, _) {});
          await replies(atlas, 'atlas', 'Shipped.');
          await server.restart();
          api.away!.complete();
          await api.caughtUp([atlas, harbor]);

          expect(
            window
                .read(threadProvider(atlas))
                .items
                .whereType<AgentMessage>()
                .last
                .text,
            'Shipped.',
          );
        },
      );
    },
  );
}
