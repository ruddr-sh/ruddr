import 'dart:async';

import '../decisions/decision_service.dart';
import '../generated/protocol.dart';
import '../transcripts/transcript_service.dart';
import 'chat_list.dart';

/// The active chats (S140; chat.md, An active chat opens at once): each
/// that's working, waits on you, or ran in the last hour. Their newest
/// pages are kept ([TranscriptService.keepsNewest]), and as the server
/// starts, it builds their newest pages and their maps in the background.
///
/// A chat waits on you with an Allow?, a stop, its agent blocked on what
/// no Allow? answers, or a decision of its that waits for you, as Needs
/// you counts them. One archived is never active.
final class ChatWarming {
  ChatWarming({
    required this.list,
    required this.transcripts,
    this.decisions,
    DateTime Function()? now,
    Future<void> Function()? pace,
    void Function(String message)? log,
  }) : _now = now ?? DateTime.now,
       _pace = pace ?? _yield,
       _log = log ?? ((_) {});

  final ChatList list;
  final TranscriptService transcripts;

  /// The decisions, whose waiting on you makes their chat active; none
  /// without it.
  final DecisionService? decisions;

  final DateTime Function() _now;

  /// What the warming waits for before each chat: a turn of the event
  /// loop, so what the server was asked meanwhile goes first.
  final Future<void> Function() _pace;
  final void Function(String message) _log;

  /// How long after its latest line a chat is still active.
  static const recent = Duration(hours: 1);

  /// The decisions that wait on you, and the chat of each.
  final _onYou = <int, int>{};
  StreamSubscription<DecisionEvent>? _decisions;
  var _closed = false;

  /// Done once the warming has built what it builds.
  Future<void> get warmed => _warmed.future;
  final _warmed = Completer<void>();

  static Future<void> _yield() => Future<void>.delayed(Duration.zero);

  /// Whether chat [chatId] is active now.
  bool isActive(int chatId) {
    final row = list.rowOf(chatId);
    if (row == null || row.archivedAt != null) return false;
    final lineAt = row.latestLineAt;
    return row.status?.state == AgentState.working ||
        row.pendingApprovals.isNotEmpty ||
        row.stopped != null ||
        row.status?.state == AgentState.blocked ||
        _onYou.containsValue(chatId) ||
        (lineAt != null && _now().difference(lineAt) < recent);
  }

  /// Follows the decisions, then, once the rows have read their
  /// transcripts' ends, builds the newest page and the map of each chat
  /// active then, the most recently active first, one at a time, each
  /// after a turn of the event loop: in the background, so the start never
  /// waits for it, and a request never waits behind it. A chat opened
  /// before its turn reads its own, as any request does, which its turn
  /// then finds kept.
  void start() {
    if (decisions case final decisions?) {
      _decisions = decisions.watch().listen(
        _onDecisions,
        // Without them, a decision makes no chat active.
        onError: (Object error) {
          _log('could not read the decisions: $error');
          if (!_decisionsRead.isCompleted) _decisionsRead.complete();
        },
      );
    }
    unawaited(_warm().whenComplete(_warmed.complete));
  }

  Future<void> _warm() async {
    await list.summarized;
    if (decisions != null) await _decisionsRead.future;
    final active = [
      for (final row in list.rows)
        if (isActive(row.chatId)) row.chatId,
    ];
    for (final chatId in active) {
      await _pace();
      if (_closed) return;
      try {
        await transcripts.page(chatId);
        await transcripts.map(chatId);
      } on Object catch (error) {
        _log('could not warm chat $chatId: $error');
      }
    }
  }

  /// Done once the decisions' first snapshot came, or they failed.
  final _decisionsRead = Completer<void>();

  void _onDecisions(DecisionEvent event) {
    for (final decision in [...?event.decisions, ?event.decision]) {
      final id = decision.id;
      if (id == null) continue;
      if (decision.state == DecisionState.waiting &&
          decision.waitsOn != DecisionWaitsOn.agent) {
        _onYou[id] = decision.chatId;
      } else {
        _onYou.remove(id);
      }
    }
    if (event.kind == DecisionEventKind.snapshot &&
        !_decisionsRead.isCompleted) {
      _decisionsRead.complete();
    }
  }

  Future<void> close() async {
    _closed = true;
    if (!_decisionsRead.isCompleted) _decisionsRead.complete();
    await _decisions?.cancel();
  }
}
