// A653's probe: what the app spends while it's left open and its agents work,
// for each message of the two streams that never rest, the chats' models and
// their rows, by its kind. It is the app over the wire, a chat at rest open in
// it, thirty of its other chats at work, each message made up at a likely
// size. For each count of chats and each length of turn, with the window shown
// and hidden, it says per message: its size, the wall time to decode it, the
// time the app took to lay it in its stores, the time the frame after it took,
// how many frames were made, and the bytes held after them, all in this debug
// build.
// `none` is the same time with nothing coming. `back` is the window opened
// again after an hour away, in which the chats at work each wrote a turn: its
// first frame, and how long all of it takes to come in. Times and sizes only.
//
// It draws in the tests' wide font, in which the rail's head runs over: its
// tests end red for that alone, once their figures are written.
//
//   flutter test --enable-vmservice tool/probes/a653_left_open_probe.dart
//
// `--dart-define=OUT=<file>` writes them there too, a line of JSON each.
//
// vm_service comes with integration_test, and only this probe asks it.
// ignore_for_file: depend_on_referenced_packages
import 'dart:async';
import 'dart:convert';
import 'dart:developer' show Service;
import 'dart:io';
import 'dart:isolate';

import 'package:flutter/scheduler.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_client/ruddr_client.dart' as wire;
import 'package:ruddr_flutter/src/backend/server_backend.dart';
import 'package:ruddr_flutter/src/model/chat.dart' show ChatId;
import 'package:vm_service/vm_service.dart' show VmService;
import 'package:vm_service/vm_service_io.dart';

import '../../test/support/app.dart';
import '../../test/support/fake_api.dart';
import '../../test/support/phone.dart' show setWindowSize;

const _out = String.fromEnvironment('OUT');

/// How many chats are at work, and how many messages of each kind are
/// measured, after as many to warm up.
const _working = 30;
const _messages = 150;

final _start = DateTime.utc(2026, 11, 6, 14);

/// Line [n] of [chat]: every third an agent's words, the rest its calls.
wire.ChatItem _line(int chat, int n) => wire.ChatItem(
  id: 'c$chat-$n',
  kind: n % 3 == 0
      ? wire.ChatItemKind.assistantText
      : wire.ChatItemKind.toolCall,
  text: n % 3 == 0 ? List.filled(30, 'Berth $n is free.').join(' ') : null,
  toolName: n % 3 == 0 ? null : 'Bash',
  toolSummary: n % 3 == 0 ? null : 'dart test part $n',
  toolCallId: n % 3 == 0 ? null : 'k$chat-$n',
  truncated: false,
  running: false,
  queued: false,
  at: _start.add(Duration(seconds: n)),
);

wire.ChatTurn _turn(int chat, int lines, {int from = 0}) => wire.ChatTurn(
  items: [for (var n = from; n < from + lines; n++) _line(chat, n)],
  before: 'cursor',
);

wire.ChatMap _map(int stretches, {int first = 0}) => wire.ChatMap(
  first: first,
  stretches: [
    for (var n = first; n < first + stretches; n++)
      wire.MapStretch(
        cursor: base64Encode(List.filled(110, n % 256)),
        from: _start.subtract(Duration(minutes: 10 * (900 - n))),
        to: _start.subtract(Duration(minutes: 10 * (900 - n) - 9)),
        messages: 4,
        runs: 3,
        lines: 1,
      ),
  ],
  days: [],
);

wire.StateBlockView _block(int n, int version) => wire.StateBlockView(
  block: 's$n',
  title: 'S$n · Count the berths of quay $n',
  members: [],
  lines: [
    wire.StateLine(
      version: version,
      text: 'In review, its $version. round read by the harbor master',
      at: _start.add(Duration(minutes: version)),
    ),
  ],
  changedAt: _start.add(Duration(minutes: version)),
  thread: [],
);

wire.ChatThread _thread(int chat, int n, int replies) => wire.ChatThread(
  chatId: chat,
  number: n,
  topic: 'Where does quay $n end',
  byAgent: false,
  openedAt: _start.add(Duration(minutes: n)),
  replies: replies,
  lastAt: _start.add(Duration(minutes: n + replies)),
  lastByAgent: true,
);

wire.ChatModel _model(int chat, int turn) => wire.ChatModel(
  chatId: chat,
  turn: _turn(chat, turn),
  decisions: [],
  pages: [],
  draft: wire.ChatDraft(text: '', at: _start, version: 0),
  map: _map(300),
  state: wire.ChatState(
    blocks: [for (var n = 0; n < 12; n++) _block(n, 1)],
    units: [],
  ),
  threads: [for (var n = 1; n <= 12; n++) _thread(chat, n, 2)],
);

wire.ChatListRow _row(int chat, int n) => wire.ChatListRow(
  chatId: chat,
  name: 'Berth $chat',
  projectId: 5,
  avatarSeed: 'a${chat.toRadixString(16).padLeft(3, '0')}',
  cwd: '/srv/code/harbor',
  agentKind: wire.AgentKind.claude,
  agentId: 't$chat',
  status: chat > 1 && chat <= _working + 1
      ? wire.AgentStatusView(
          state: wire.AgentState.working,
          word: 'working',
          since: _start,
        )
      : null,
  pendingApprovals: [],
  latestMessage: 'Berth $n is free until the tide turns.',
  latestMessageAt: _start.add(Duration(seconds: n)),
  latestLineAt: _start.add(Duration(seconds: n)),
  createdAt: _start.subtract(Duration(days: chat)),
);

wire.ChatModelEvent _event(
  wire.ChatModelEventKind kind,
  int chat, {
  List<wire.ChatItem>? items,
  wire.ChatTurn? turn,
  wire.ChatMap? map,
  wire.StateEvent? state,
  List<wire.ChatThread>? threads,
  String? screen,
}) => wire.ChatModelEvent(
  kind: kind,
  chatId: chat,
  items: items,
  turn: turn,
  map: map,
  stateChange: state,
  threads: threads,
  screenText: screen,
);

/// A server whose chats' models and rows the probe tells itself.
final class _Told extends FakeApi {
  /// The openings of the chats' models, in order.
  final openings = <StreamController<wire.ChatModelEvent>>[];

  /// The opening that counts now.
  StreamController<wire.ChatModelEvent> get telling => openings.last;

  @override
  Stream<wire.ChatModelEvent> watchModels(
    wire.ChatView? view, {
    bool cards = false,
    List<wire.HeldChat>? holds,
    int? shows,
  }) {
    openings.add(StreamController<wire.ChatModelEvent>());
    return telling.stream;
  }
}

/// The bytes this isolate holds.
class _Heap {
  _Heap(this._vm, this._isolate);

  final VmService _vm;
  final String _isolate;

  static Future<_Heap?> connect() async {
    final info = await Service.controlWebServer(enable: true);
    final uri = info.serverWebSocketUri;
    final isolate = Service.getIsolateId(Isolate.current);
    if (uri == null || isolate == null) return null;
    return _Heap(await vmServiceConnectUri('$uri'), isolate);
  }

  /// What it holds now, what nothing reaches any more gone first.
  Future<int?> held() async {
    final profile = await _vm.getAllocationProfile(_isolate, gc: true);
    return profile.memoryUsage?.heapUsage;
  }
}

/// The app started with [chats] chats, each with a turn of [turn] lines, its
/// first open.
Future<_Told> _started(
  WidgetTester tester, {
  required int chats,
  required int turn,
}) async {
  final api = _Told();
  setWindowSize(tester, const Size(1280, 800));
  await pumpApp(tester, backend: ServerBackend(api));
  api.lists.last.add(
    wire.ChatListEvent(
      kind: wire.ChatListEventKind.snapshot,
      rows: [for (var chat = 1; chat <= chats; chat++) _row(chat, 0)],
    ),
  );
  api.telling.add(
    wire.ChatModelEvent(
      kind: wire.ChatModelEventKind.listed,
      chatIds: [for (var chat = 1; chat <= chats; chat++) chat],
    ),
  );
  for (var chat = 1; chat <= chats; chat++) {
    api.telling.add(
      wire.ChatModelEvent(
        kind: wire.ChatModelEventKind.model,
        chatId: chat,
        model: _model(chat, turn),
      ),
    );
  }
  Future<void> second() async {
    for (var n = 0; n < 20; n++) {
      await tester.pump(const Duration(milliseconds: 50));
    }
  }

  await second();
  openChat(tester, const ChatId(1));
  await second();
  return api;
}

/// The app with [chats] chats, each with a turn of [turn] lines, its first
/// open, its window [hidden] or shown: what each kind of message costs it.
Future<void> _measure(
  WidgetTester tester, {
  required int chats,
  required int turn,
  required bool hidden,
}) async {
  final api = await _started(tester, chats: chats, turn: turn);
  if (hidden) await _away(tester, const Duration(minutes: 10));

  final heap = await tester.runAsync(_Heap.connect);
  var frames = 0;
  SchedulerBinding.instance.addPersistentFrameCallback((_) => frames++);
  var told = turn;

  // One message of [kind], the [n]th, for [chat].
  final kinds = <String, Object? Function(int chat, int n)>{
    'none': (_, _) => null,
    'items': (chat, n) =>
        _event(wire.ChatModelEventKind.items, chat, items: [_line(chat, n)]),
    'screen': (chat, n) => _event(
      wire.ChatModelEventKind.screen,
      chat,
      screen: [
        for (var line = 0; line < 50; line++)
          'Berth ${n + line} of quay $line, free until the tide turns',
      ].join('\n'),
    ),
    'state': (chat, n) => _event(
      wire.ChatModelEventKind.state,
      chat,
      state: wire.StateEvent(
        kind: wire.StateEventKind.changed,
        block: _block(n % 12, n),
      ),
    ),
    'threads': (chat, n) => _event(
      wire.ChatModelEventKind.threads,
      chat,
      threads: [for (var each = 1; each <= 12; each++) _thread(chat, each, n)],
    ),
    'map': (chat, n) =>
        _event(wire.ChatModelEventKind.map, chat, map: _map(1, first: 299)),
    'row': (chat, n) => wire.ChatListEvent(
      kind: wire.ChatListEventKind.changed,
      row: _row(chat, n),
    ),
    'turn': (chat, n) => _event(
      wire.ChatModelEventKind.turn,
      chat,
      turn: _turn(chat, 40, from: n),
    ),
  };
  for (final MapEntry(key: kind, value: made) in kinds.entries) {
    Future<Map<String, Object?>> run() async {
      final decode = Stopwatch(), stores = Stopwatch(), drawn = Stopwatch();
      var size = 0;
      frames = 0;
      for (var n = 0; n < _messages; n++) {
        final sent = switch (made(2 + n % _working, ++told)) {
          final wire.SerializableModel message => jsonEncode(message),
          _ => null,
        };
        if (sent != null) {
          size += sent.length;
          decode.start();
          final json = jsonDecode(sent) as Map<String, dynamic>;
          final row = kind == 'row' ? wire.ChatListEvent.fromJson(json) : null;
          final event = row == null ? wire.ChatModelEvent.fromJson(json) : null;
          decode.stop();
          stores.start();
          if (event != null) api.telling.add(event);
          if (row != null) api.lists.last.add(row);
          await tester.idle();
          stores.stop();
        }
        drawn.start();
        await tester.pump(const Duration(milliseconds: 33));
        drawn.stop();
      }
      final held = await tester.runAsync(() async => heap?.held());
      return {
        'bytes': size ~/ _messages,
        'decodeUs': decode.elapsedMicroseconds ~/ _messages,
        'storesUs': stores.elapsedMicroseconds ~/ _messages,
        'frameUs': drawn.elapsedMicroseconds ~/ _messages,
        'frames': frames,
        'held': held,
      };
    }

    await run();
    final line = jsonEncode({
      'chats': chats,
      'turn': turn,
      'hidden': hidden,
      'kind': kind,
      ...await run(),
    });
    // ignore: avoid_print
    print('A653 $line');
    if (_out.isNotEmpty) {
      File(_out).writeAsStringSync('$line\n', mode: FileMode.append);
    }
  }
  if (hidden) _back(tester);
}

/// Minimises the window for [time].
Future<void> _away(WidgetTester tester, Duration time) async {
  [
    AppLifecycleState.inactive,
    AppLifecycleState.hidden,
  ].forEach(tester.binding.handleAppLifecycleStateChanged);
  await tester.pump(time);
}

/// Opens the window again.
void _back(WidgetTester tester) => [
  AppLifecycleState.inactive,
  AppLifecycleState.resumed,
].forEach(tester.binding.handleAppLifecycleStateChanged);

/// The window opened again after an hour away: its first frame, then each
/// chat at work come whole with a turn of [turn] lines, the rest as held.
Future<void> _comeBack(
  WidgetTester tester, {
  required int chats,
  required int turn,
}) async {
  final api = await _started(tester, chats: chats, turn: turn);
  await _away(tester, const Duration(hours: 1));
  final first = Stopwatch()..start();
  _back(tester);
  await tester.pump();
  first.stop();
  final sent = [
    for (var chat = 1; chat <= chats; chat++)
      jsonEncode(
        chat > 1 && chat <= _working + 1
            ? wire.ChatModelEvent(
                kind: wire.ChatModelEventKind.model,
                chatId: chat,
                model: _model(chat, turn),
              )
            : wire.ChatModelEvent(
                kind: wire.ChatModelEventKind.held,
                chatId: chat,
                caughtUp: true,
              ),
      ),
  ];
  api.telling.add(
    wire.ChatModelEvent(
      kind: wire.ChatModelEventKind.listed,
      chatIds: [for (var chat = 1; chat <= chats; chat++) chat],
    ),
  );
  final all = Stopwatch()..start();
  for (final message in sent) {
    api.telling.add(
      wire.ChatModelEvent.fromJson(jsonDecode(message) as Map<String, dynamic>),
    );
    await tester.idle();
  }
  await tester.pump();
  all.stop();
  final line = jsonEncode({
    'chats': chats,
    'turn': turn,
    'kind': 'back',
    'firstFrameUs': first.elapsedMicroseconds,
    'allUs': all.elapsedMicroseconds,
    'bytes': sent.fold(0, (bytes, message) => bytes + message.length),
  });
  // ignore: avoid_print
  print('A653 $line');
  if (_out.isNotEmpty) {
    File(_out).writeAsStringSync('$line\n', mode: FileMode.append);
  }
}

void main() {
  testWidgets('31 chats, shown', (tester) async {
    await _measure(tester, chats: 31, turn: 50, hidden: false);
  });

  testWidgets('110 chats, shown', (tester) async {
    await _measure(tester, chats: 110, turn: 50, hidden: false);
  });

  testWidgets('400 chats, shown', (tester) async {
    await _measure(tester, chats: 400, turn: 50, hidden: false);
  });

  testWidgets('110 chats, each turn 1,500 lines long, shown', (tester) async {
    await _measure(tester, chats: 110, turn: 1500, hidden: false);
  });

  testWidgets('110 chats, back after an hour', (tester) async {
    await _comeBack(tester, chats: 110, turn: 200);
  });

  testWidgets('110 chats, hidden', (tester) async {
    await _measure(tester, chats: 110, turn: 50, hidden: true);
  });
}
