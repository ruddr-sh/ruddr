import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:ruddr_client/paired_key.dart';
import 'package:ruddr_client/ruddr_client.dart';
import 'package:test/test.dart' show addTearDown;

import '../../agents/support/fake_terminals.dart';
import '../../hc/support/fake_core.dart';
import '../../hc/support/waits.dart';
import '../../server_start_test.dart' show StartedServer;
import '../../support/answering_disk.dart';
import '../../support/scratch_files.dart' show newScratch;
import '../../team/support/team_support.dart' show tokenOf;

/// The compiled server on a disk a test has answer as it says
/// ([AnsweringDisk]), with your app connected and [chat], of the kind
/// [start] is given, its agent at work and its record on that disk (S749). It
/// all stops after the group that started it.
final class DiskWorld {
  DiskWorld._(this.disk, this._core, this._terminals);

  final AnsweringDisk disk;
  final FakeHcCore _core;
  final FakeTerminals _terminals;
  late StartedServer server;
  late String _appToken;
  late Client app;
  late DiskChat chat;
  var _chats = 0;

  int get chatId => chat.chatId;

  /// What the machine's stream told your app of the disk, in order, each
  /// change once.
  final told = <DiskTrouble?>[];

  /// The streams your app keeps that ended on the server running now, each
  /// with why, by its call's name.
  Map<String, String> streamsEnded = {};

  static Future<DiskWorld> start({AgentKind kind = AgentKind.claude}) async {
    final core = await FakeHcCore.start();
    addTearDown(core.stop);
    final terminals = FakeTerminals(core);
    terminals.onRun = (address) => terminals.status(address, 'idle');
    final world = DiskWorld._(await AnsweringDisk.make(), core, terminals);
    final programs = await newScratch('no-programs');
    world.server = await StartedServer.start(
      environment: {
        ...world.disk.environment,
        'HC_SOCKET': core.socketPath,
        // The server runs none of this machine's for its models.
        'RUDDR_CODEX': '$programs/codex',
      },
    );
    addTearDown(() => world.server.stop());
    // What it said, told by a wait that runs out.
    tellOnTimeout(world, () => world.server.output);
    addTearDown(() => forgetOnTimeout(world));
    await until(() => core.connections > 0, what: 'the server on hc');
    world._appToken = await world.server.appToken;
    await world._connects();
    world.chat = await world.launches(kind: kind);
    return world;
  }

  Future<void> _connects() async {
    app = Client('http://127.0.0.1:${server.port}/')
      ..authKeyProvider = PairedKey(_appToken);
    final client = app;
    addTearDown(client.close);
    var first = true;
    final watch = client.machine.watch().listen((event) {
      final trouble = event.machine?.diskTrouble;
      if (first || trouble?.kind != told.lastOrNull?.kind) told.add(trouble);
      first = false;
    }, onError: (Object _) {});
    addTearDown(watch.cancel);
    final ended = streamsEnded = {};
    final untold = <String>{};
    void keeps(String call, Stream<Object?> stream, {bool tellsFirst = true}) {
      if (tellsFirst) untold.add(call);
      final kept = stream.listen(
        (_) => untold.remove(call),
        onError: (Object error) => ended[call] = '$error',
        onDone: () => ended[call] ??= 'done',
      );
      addTearDown(kept.cancel);
    }

    keeps('agents.watchFleet', client.agents.watchFleet());
    // One that tells nothing till a call comes.
    final place = StreamController<AppPlace>();
    addTearDown(place.close);
    keeps('calls.watch', client.calls.watch(place.stream), tellsFirst: false);
    keeps('chats.watchList', client.chats.watchList());
    keeps('chats.watchModels', client.chats.watchModels(null));
    keeps('decisions.watch', client.decisions.watch());
    keeps('pages.watch', client.pages.watch());
    keeps('projects.watch', client.projects.watch());
    await until(
      () => untold.isEmpty || ended.isNotEmpty,
      what: 'the first event of each stream',
    );
    await until(() => !first, what: 'the machine\'s first reading');
  }

  /// A chat of its own, its agent of [kind] at work on your message.
  Future<DiskChat> launches({AgentKind kind = AgentKind.claude}) async {
    final work = await Directory('${server.home}/work').create(recursive: true);
    final launched = await app.agents.launch(
      LaunchRequest(kind: kind, cwd: work.path),
    );
    final session = '5b0f4a55-0c11-4a1a-8a1a-${'${++_chats}'.padLeft(12, '0')}';
    final chat = DiskChat._(
      this,
      chatId: launched.chatId,
      terminal: launched.id,
      token: tokenOf(_core, launched.chatId),
      record: File('${work.path}/$session.jsonl'),
    );
    const task = 'Find why it does not start on a Mac';
    await chat._writes(switch (kind) {
      AgentKind.codex => {
        'type': 'event_msg',
        'payload': {
          'type': 'item_completed',
          'item': {
            'type': 'UserMessage',
            'id': 'u1',
            'content': [
              {'text': task},
            ],
          },
        },
      },
      _ => {
        'type': 'user',
        'uuid': 'u1',
        'message': {'content': task},
      },
    });
    _terminals.label(chat.terminal, {
      'ruddr.session': session,
      'ruddr.transcript': chat._record.path,
      'ruddr.source': 'startup',
      'ruddr.s.$session': jsonEncode({
        'path': chat._record.path,
        'source': 'startup',
        'at': DateTime.now().millisecondsSinceEpoch,
      }),
    });
    chat.works();
    await until(
      () async => (await chat.thread()).isNotEmpty,
      what: 'your message in the chat',
    );
    return chat;
  }

  /// Your message to [chat]: "sent", or what the server refused it with.
  Future<String> sends(String text) =>
      answerOf(() => app.agents.sendToChat(chatId, text));

  Future<void> endsItsTurn(String words) => chat.endsItsTurn(words);

  Future<void> recordTakes(String words) => chat.recordTakes(words);

  Future<List<ChatItem>> thread() => chat.thread();

  /// Waits until the machine's stream tells that [kind] is wrong with the
  /// disk, or that nothing is, for null.
  Future<void> untilTold(DiskTroubleKind? kind) => until(
    () => told.isNotEmpty && told.last?.kind == kind,
    what: 'your app told ${kind?.name ?? 'that nothing is wrong'}',
  );

  /// The server ends by itself, to be started again as its service does: by
  /// what it ended with, any but 0.
  Future<int> serverEnds() => server.ended;

  /// The server starts again in its folder, its disk as it is, and your app
  /// connects anew.
  Future<void> serverRestarts() async {
    told.clear();
    server = await server.restarted();
    await _connects();
  }
}

/// What the server answers [call] with: "sent", or what it refused it with.
Future<String> answerOf(Future<Object?> Function() call) => call().then(
  (_) => 'sent',
  onError: (Object error) => switch (error) {
    AgentException(:final kind, :final message) => '${kind.name}: $message',
    _ => '$error',
  },
);

/// One of a [DiskWorld]'s chats, and its agent (mechanics only).
final class DiskChat {
  DiskChat._(
    this._world, {
    required this.chatId,
    required this.terminal,
    required this.token,
    required this._record,
  });

  final DiskWorld _world;
  final int chatId;

  /// Its agent's terminal, and the token it calls the server with.
  final String terminal;
  final String token;
  final File _record;

  Future<void> _writes(Map<String, Object?> line) => _record.writeAsString(
    '${jsonEncode({'timestamp': DateTime.now().toUtc().toIso8601String(), ...line})}\n',
    mode: FileMode.append,
  );

  /// What [call] gives its agent's own client.
  Future<T> asks<T>(Future<T> Function(Client client) call) async {
    final client = Client('http://127.0.0.1:${_world.server.port}/')
      ..authKeyProvider = PairedKey(token);
    try {
      return await call(client);
    } finally {
      client.close();
    }
  }

  /// Its agent ends its turn with [words], as its Stop hook tells the
  /// server, its record holding none of it.
  Future<void> endsItsTurn(String words) async {
    await asks(
      (client) => client.hooks.stop(
        token,
        jsonEncode({
          'hook_event_name': 'Stop',
          'stop_hook_active': false,
          'last_assistant_message': words,
        }),
      ),
    );
    rests();
  }

  /// Its agent is at work, waits on your Allow?, or rests with nothing more,
  /// as hc tells it.
  void works() => _world._terminals.status(terminal, 'working');
  void waitsOnYou() => _world._terminals.status(terminal, 'blocked');
  void rests() => _world._terminals.status(terminal, 'idle');

  /// Its agent's record takes [words], at last, dated as it said them.
  Future<void> recordTakes(String words) => _writes({
    'type': 'assistant',
    'uuid': 'a1',
    'message': {
      'id': 'msg_1',
      'content': [
        {'type': 'text', 'text': words},
      ],
    },
  });

  /// Its agent's record says it wrote [path].
  Future<void> recordWrote(String path) async {
    await _writes({
      'type': 'assistant',
      'uuid': 'a2',
      'message': {
        'id': 'msg_2',
        'content': [
          {
            'type': 'tool_use',
            'id': 'toolu_1',
            'name': 'Write',
            'input': {'file_path': path, 'content': 'dock\n'},
          },
        ],
      },
    });
    await _writes({
      'type': 'user',
      'uuid': 'u2',
      'message': {
        'content': [
          {'type': 'tool_result', 'tool_use_id': 'toolu_1', 'content': 'ok'},
        ],
      },
    });
  }

  /// It as your app reads it.
  Future<List<ChatItem>> thread() async =>
      (await _world.app.chat.page(chatId)).items;

  /// The lines in it of a disk that took no writes.
  Future<List<ChatItem>> outages() async => [
    for (final item in await thread())
      if (item.kind == ChatItemKind.diskOutage) item,
  ];
}
