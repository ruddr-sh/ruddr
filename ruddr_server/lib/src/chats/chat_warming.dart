import 'dart:async';

import '../generated/protocol.dart';
import '../timing/call_timing.dart';
import '../transcripts/transcript_service.dart';
import 'chat_list.dart';

/// The kept chats (S151, S154; chat.md, An active chat opens at once).
/// Every chat but an archived one keeps its current turn
/// ([TranscriptService.keepsNewest]), and its model holds its map. As the
/// server starts, it builds each kept chat's turn and map in the
/// background, the most recently active first; then it reads again each
/// kept turn let go while its chat is still kept
/// ([TranscriptService.keptStale]), and the turn of a chat taken out of
/// the archive. An archived chat's turn is let go at once.
final class ChatWarming {
  ChatWarming({
    required this.list,
    required this.transcripts,
    Future<void> Function()? pace,
    void Function(String message)? log,
  }) : _pace = pace ?? spare,
       _log = log ?? ((_) {});

  final ChatList list;
  final TranscriptService transcripts;

  /// What the warming waits for before each chat: [spare] unless given.
  final Future<void> Function() _pace;
  final void Function(String message) _log;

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

  /// The server's spare time (S155): a turn of the event loop, then no
  /// call working ([CallTiming.idle]), so what the server was asked
  /// meanwhile goes first, and nothing the warming builds goes ahead of a
  /// call.
  static Future<void> spare() async {
    await Future<void>.delayed(Duration.zero);
    await CallTiming.idle;
  }

  /// Whether chat [chatId] keeps its current turn (S151): every chat but
  /// an archived one.
  bool isKept(int chatId) {
    final row = list.rowOf(chatId);
    return row != null && row.archivedAt == null;
  }

  /// Once the rows have read their transcripts' ends, builds the current
  /// turn and the map of each chat kept then, the most recently active
  /// first, one at a time, each after a turn of the event loop: in the
  /// background, so the start never waits for it, and a request never
  /// waits behind it. A chat asked for before its turn reads its own, as
  /// any request does, which its turn then finds kept. Then reads again,
  /// one at a time too, what [TranscriptService.keptStale] tells and the
  /// chats taken out of the archive; and lets go of a chat's turn as it's
  /// archived.
  void start() {
    _subscriptions
      ..add(transcripts.keptStale.listen(_readAgain))
      ..add(list.changes.listen(_onRow));
    unawaited(_warm().whenComplete(_warmed.complete));
  }

  Future<void> _warm() async {
    await list.summarized;
    final kept = [
      for (final row in list.rows)
        if (isKept(row.chatId)) row.chatId,
    ];
    for (final row in list.rows) {
      if (row.archivedAt != null) _archived.add(row.chatId);
    }
    for (final chatId in kept) {
      await _pace();
      if (_closed) return;
      try {
        await transcripts.page(chatId);
        await transcripts.map(chatId);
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

  Future<void> close() async {
    _closed = true;
    for (final subscription in _subscriptions) {
      await subscription.cancel();
    }
  }
}
