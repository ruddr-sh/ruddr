import 'dart:async';

import '../decisions/decision_service.dart';
import '../generated/protocol.dart';
import '../transcripts/transcript_service.dart';
import 'chat_list.dart';

/// The kept chats and the active ones (S140, S151; chat.md, An active
/// chat opens at once). Every chat but an archived one keeps its current
/// turn ([TranscriptService.keepsNewest]); an active one, working, waiting
/// on you or run in the last hour, keeps its map too. As the server
/// starts, it builds each kept chat's turn in the background, the most
/// recently active first, and each active chat's map; then it reads again
/// each kept turn let go while its chat is still kept
/// ([TranscriptService.keptStale]), and the turn of a chat taken out of
/// the archive. An archived chat's turn is let go at once.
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
  final _subscriptions = <StreamSubscription<Object?>>[];
  var _closed = false;

  /// The chats whose turn is to be read again, in the order they came.
  final _again = <int>{};
  var _readingAgain = false;

  /// The chats archived as the rows last told.
  final _archived = <int>{};

  /// Done once the warming has built what it builds.
  Future<void> get warmed => _warmed.future;
  final _warmed = Completer<void>();

  static Future<void> _yield() => Future<void>.delayed(Duration.zero);

  /// Whether chat [chatId] keeps its current turn (S151): every chat but
  /// an archived one.
  bool isKept(int chatId) {
    final row = list.rowOf(chatId);
    return row != null && row.archivedAt == null;
  }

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
  /// transcripts' ends, builds the current turn of each chat kept then,
  /// and the map of each active then, the most recently active first, one
  /// at a time, each after a turn of the event loop: in the background, so
  /// the start never waits for it, and a request never waits behind it. A
  /// chat opened before its turn reads its own, as any request does, which
  /// its turn then finds kept. Then reads again, one at a time too, what
  /// [TranscriptService.keptStale] tells and the chats taken out of the
  /// archive; and lets go of a chat's turn as it's archived.
  void start() {
    _subscriptions
      ..add(transcripts.keptStale.listen(_readAgain))
      ..add(list.changes.listen(_onRow));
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
    final kept = [
      for (final row in list.rows)
        if (isKept(row.chatId))
          (chatId: row.chatId, active: isActive(row.chatId)),
    ];
    for (final row in list.rows) {
      if (row.archivedAt != null) _archived.add(row.chatId);
    }
    for (final (:chatId, :active) in kept) {
      await _pace();
      if (_closed) return;
      try {
        await transcripts.page(chatId);
        if (active) await transcripts.map(chatId);
      } on Object catch (error) {
        _log('could not warm chat $chatId: $error');
      }
    }
    final turns = transcripts.keptTurns.values;
    _log(
      'kept the turns of ${turns.length} chats: '
      '${turns.fold(0, (sum, turn) => sum + turn.pages)} pages, '
      '${turns.fold(0, (sum, turn) => sum + turn.items)} items',
    );
  }

  /// Reads chat [chatId]'s turn again, after the start's warming and what
  /// came before it, one at a time.
  void _readAgain(int chatId) {
    if (_closed) return;
    _again.add(chatId);
    if (_readingAgain) return;
    _readingAgain = true;
    unawaited(() async {
      try {
        await _warmed.future;
        while (_again.isNotEmpty && !_closed) {
          final next = _again.first;
          _again.remove(next);
          await _pace();
          if (_closed || !isKept(next)) continue;
          try {
            await transcripts.page(next);
          } on Object catch (error) {
            _log('could not keep chat $next\'s turn: $error');
          }
        }
      } finally {
        _readingAgain = false;
      }
    }());
  }

  /// A row as it is now: one archived lets go of its turn at once; one
  /// taken out of the archive has it read again.
  void _onRow(ChatListEvent event) {
    final row = event.row;
    if (event.kind == ChatListEventKind.removed) {
      transcripts.letGoUnkept();
    } else if (row == null) {
      return;
    } else if (row.archivedAt != null) {
      if (_archived.add(row.chatId)) transcripts.letGoUnkept();
    } else if (_archived.remove(row.chatId)) {
      _readAgain(row.chatId);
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
    for (final subscription in _subscriptions) {
      await subscription.cancel();
    }
  }
}
