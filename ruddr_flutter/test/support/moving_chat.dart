import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_client/ruddr_client.dart' as wire;
import 'package:ruddr_flutter/src/backend/fake_backend.dart' show FakeAgents;
import 'package:ruddr_flutter/src/model/thread.dart';
import 'package:ruddr_flutter/src/shell/info_run.dart' show InfoLineRow;
import 'package:ruddr_flutter/src/shell/pause.dart' show HeldLine;
import 'package:ruddr_flutter/src/shell/thread_view.dart';

import 'app.dart';
import 'fake_api.dart';
import 'motion.dart';
import 'retry_fix.dart';
import 'transcript.dart';
import 'wire_fixtures.dart';

/// Retry fix as its server tells it moving to another agent (S650), the
/// lines and the rows each in the order the server's own run told them
/// (A525): the chat opens on [kind], at rest or at work, with the lines
/// given, on a server that runs all four agents, and its window's clock at
/// 15:59:10 on 2026-11-06.
class MovingChat {
  MovingChat({
    required wire.AgentKind kind,
    required wire.AgentState state,
    required List<wire.ChatItem> lines,
    int? coordinator,
  }) : _transcript = Transcript(lines),
       _row = retryFixRow(
         kind: kind,
         status: statusOf(state),
       ).copyWith(coordinatorChatId: coordinator) {
    api.agentDescriptors = [
      for (final agent in FakeAgents.registry.all) wireDescriptorOf(agent),
    ];
  }

  final Transcript _transcript;
  wire.ChatListRow _row;

  FakeApi get api => _transcript.api;

  /// Opens the chat, in a window started anew.
  Future<void> open(WidgetTester tester) => openRetryFix(
    tester,
    api,
    clock: drawingClock(DateTime.utc(2026, 11, 6, 15, 59, 10).toLocal()),
    row: _row,
  );

  Future<void> _rows(
    WidgetTester tester,
    wire.ChatListRow Function(wire.ChatListRow row) change,
  ) async {
    _row = change(_row);
    api.send(
      wire.ChatListEvent(kind: wire.ChatListEventKind.changed, row: _row),
    );
    await deliver(tester);
  }

  /// [kind] is picked to take the chat over with its next message.
  Future<void> picks(WidgetTester tester, wire.AgentKind kind) => _rows(
    tester,
    (row) => row.copyWith(nextAgent: wire.NextAgent(agentKind: kind)),
  );

  /// Its agent goes to [state].
  Future<void> goesTo(WidgetTester tester, wire.AgentState state) =>
      _rows(tester, (row) => row.copyWith(status: statusOf(state)));

  /// The server tells [items], and those [gone] going, in one event. One it
  /// keeps for the agent picked to take the chat over moves the chat, which
  /// its row says from then until that agent is in.
  Future<void> tells(
    WidgetTester tester, {
    List<wire.ChatItem> items = const [],
    List<String> gone = const [],
  }) async {
    _transcript.tell(items: items, gone: gone);
    await deliver(tester);
    if (_row.nextAgent != null && items.any((item) => item.held)) {
      await _rows(tester, (row) => row.copyWith(handsOver: true));
    }
  }

  /// The window's connection drops, and the server is back once it has
  /// written [items], those [gone] waiting no more, the chat with [on] at
  /// rest.
  Future<void> dropsAndComesBack(
    WidgetTester tester, {
    required wire.AgentKind on,
    List<wire.ChatItem> items = const [],
    List<String> gone = const [],
  }) async {
    await _transcript.restarts(tester, items: items, gone: gone);
    await _rows(
      tester,
      (row) => on == row.agentKind
          ? row
          : row.copyWith(
              agentKind: on,
              agentId: 't9',
              nextAgent: null,
              handsOver: false,
            ),
    );
    await goesTo(tester, wire.AgentState.idle);
  }

  /// The server tells the chat's turn again whole, as it does once the
  /// chat's transcript is another agent's.
  Future<void> tellsItsTurnAgain(WidgetTester tester) async {
    api.chats[retryFix.value]!.last.add(
      wire.ChatEvent(kind: wire.ChatEventKind.transcriptSwitched),
    );
    await deliver(tester);
  }

  /// The server says that what one of the chat's agents wrote starts to be
  /// deleted [at].
  Future<void> tellsItsHistoryGoes(WidgetTester tester, DateTime at) async {
    api.chats[retryFix.value]!.last.add(
      wire.ChatEvent(
        kind: wire.ChatEventKind.historyExpiry,
        historyExpiresAt: at,
      ),
    );
    await deliver(tester);
  }

  /// The first agent's terminal ends, and the row names [to], picked for
  /// it, its launch on its way.
  Future<void> leavesItsAgentFor(WidgetTester tester, wire.AgentKind to) async {
    await _rows(tester, (row) => row.copyWith(pausing: true));
    await _rows(tester, (row) => row.copyWith(agentId: null, status: null));
    await _rows(
      tester,
      (row) => row.copyWith(
        nextAgent: null,
        pausing: false,
        pausedAt: DateTime.utc(2026, 11, 6, 15, 59, 20),
      ),
    );
    await _rows(tester, (row) => row.copyWith(agentKind: to));
    await _rows(tester, (row) => row.copyWith(pausedAt: null));
  }

  /// The next agent is on its terminal, [line] parting the two, and then
  /// ready.
  Future<void> comesIn(WidgetTester tester, wire.ChatItem line) async {
    await tells(tester, items: [line]);
    await _rows(tester, (row) => row.copyWith(agentId: 't9'));
    await _rows(tester, (row) => row.copyWith(handsOver: false));
    await goesTo(tester, wire.AgentState.idle);
  }

  /// The next agent takes the message the server [kept] for it, [line] its
  /// own.
  Future<void> takes(
    WidgetTester tester, {
    required String kept,
    required wire.ChatItem line,
  }) async {
    await goesTo(tester, wire.AgentState.working);
    await tells(tester, items: [line]);
    await tells(tester, gone: [kept]);
  }

  /// What the chat shows once what moves rests, [live], then as it opens
  /// again in a window started anew on the same server.
  Future<({List<String> live, List<String> openedAgain})> liveThenOpenedAgain(
    WidgetTester tester,
  ) async {
    await settle(tester);
    final live = shownIn(tester);
    await tester.pumpWidget(const SizedBox());
    await open(tester);
    return (live: live, openedAgain: shownIn(tester));
  }
}

/// Your [words] the server keeps for the chat's next agent, as [id], at
/// [second] past 15:59 on 2026-11-06.
wire.ChatItem kept(String id, String words, {required int second}) =>
    yours(id, words, second: second, queued: true).copyWith(held: true);

/// The line of a move [from] one agent [to] another, at [second] past
/// 15:59 on 2026-11-06.
wire.ChatItem moved(
  String id, {
  required wire.AgentKind from,
  required wire.AgentKind to,
  required int second,
}) => _line(id, wire.ChatItemKind.switchedAgent, second).copyWith(
  agentSwitch: wire.AgentSwitch(from: from, to: to),
);

/// The chat's coordinator's [words], as it sent them, at [second] past 15:59
/// on 2026-11-06.
wire.ChatItem fromCoordinator(String id, String words, {required int second}) =>
    _line(
      id,
      wire.ChatItemKind.fromAgent,
      second,
    ).copyWith(text: words, fromTerminal: 't8', fromName: 'coordinator');

/// The agent's call of [words], which [runs] still or ended, at [second]
/// past 15:59 on 2026-11-06.
wire.ChatItem command(
  String id,
  String words, {
  required int second,
  bool runs = true,
}) => _line(
  id,
  wire.ChatItemKind.toolCall,
  second,
).copyWith(toolName: 'Bash', toolSummary: words, running: runs);

/// The line of a usage limit that ran out [on] a subscription, at [second]
/// past 15:59 on 2026-11-06.
wire.ChatItem limitOut(String id, {required String on, required int second}) =>
    _line(
      id,
      wire.ChatItemKind.limitReached,
      second,
    ).copyWith(subscriptionLine: wire.SubscriptionLine(subscription: on));

wire.ChatItem _line(String id, wire.ChatItemKind kind, int second) =>
    wire.ChatItem(
      id: id,
      kind: kind,
      truncated: false,
      running: false,
      queued: false,
      at: DateTime.utc(2026, 11, 6, 15, 59, second),
    );

/// What the open chat's thread shows from its top down: the words of each
/// bubble, yours and its agent's, and the lines of its moves, of what other
/// agents sent it, of where its agent was blocked and of a limit that ran
/// out. A reply folded away among an agent's steps is none of them.
List<String> shownIn(WidgetTester tester) {
  final pieces = <({double top, String words})>[];
  void add(Element element, String words) => pieces.add((
    top: tester
        .getTopLeft(find.byElementPredicate((each) => each == element))
        .dy,
    words: words,
  ));
  for (final element
      in find
          .descendant(
            of: find.byType(ThreadView),
            matching: find.byType(BubbleView),
          )
          .evaluate()) {
    final bubble = (element.widget as BubbleView).bubble;
    add(
      element,
      [
        for (final block in bubble.blocks)
          if (block case YourMessage(:final text) || AgentMessage(:final text))
            text,
      ].join(' '),
    );
  }
  for (final element
      in find
          .descendant(
            of: find.byType(ThreadView),
            matching: find.byType(InfoLineRow),
          )
          .evaluate()) {
    final what = (element.widget as InfoLineRow).what;
    if (['Switched from ', 'From '].any(what.startsWith) ||
        what.contains(' limit ran out ')) {
      add(element, what);
    }
  }
  pieces.sort((a, b) => a.top.compareTo(b.top));
  return [for (final piece in pieces) piece.words];
}

/// What the lines under the messages the server keeps say, each part of
/// them, their Cancel too.
List<String> underKept(WidgetTester tester) => [
  for (final line in tester.widgetList<Text>(
    find.descendant(of: find.byType(HeldLine), matching: find.byType(Text)),
  ))
    ?switch (line) {
      Text(:final data?) => data,
      Text(textSpan: TextSpan(:final text?, :final children)) => [
        text,
        for (final part in children ?? const <InlineSpan>[])
          if (part case TextSpan(:final text?)) text,
      ].join(),
      _ => null,
    },
];
