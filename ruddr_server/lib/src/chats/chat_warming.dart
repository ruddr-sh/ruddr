import 'dart:async';

import '../generated/protocol.dart';
import '../reads_aside.dart' show CouldNot, untilReadsOver;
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
/// the archive, and fills each kept turn again as the view a fill fills
/// moves ([TranscriptService.fillsStale]). An archived chat's turn is let
/// go at once.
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

  /// What the warming waits for before each chat, after the start's reads
  /// and each open's ([_turn]): [spare] unless given.
  final Future<void> Function() _pace;
  final void Function(String message) _log;

  final _subscriptions = <StreamSubscription<Object?>>[];
  var _closed = false;

  /// The chats whose turn is to be read again, or filled again (S521), in
  /// the order they came.
  final _again = <int, ({bool read, bool fill})>{};
  var _readingAgain = false;

  /// Done once each chat whose turn it was told to read again, or fill
  /// again, is: at once with none.
  Future<void> get caughtUp => _caughtUp?.future ?? Future<void>.value();
  Completer<void>? _caughtUp;

  /// The chats archived as the rows last told.
  final _archived = <int>{};

  /// The chats in a coordinator's team as the rows last told, whose turns
  /// keep no fill ([fills]).
  final _members = <int>{};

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

  /// Its turn for its next chat (S520): once none of the start's reads
  /// waits or runs, nor a device's open's, nor a device's stream's builds
  /// of the chats' models, which keep each turn they read (S715;
  /// StartReads.idle), then at its pace, and again while one came
  /// meanwhile.
  Future<void> _turn() async {
    do {
      await list.startReads.idle;
      await _pace();
    } while (!list.startReads.isIdle);
  }

  /// Whether chat [chatId] keeps its current turn (S151): every chat but
  /// an archived one.
  bool isKept(int chatId) {
    final row = list.rowOf(chatId);
    return row != null && row.archivedAt == null;
  }

  /// Whether chat [chatId]'s kept turn keeps its fill, the history above
  /// it that fills the devices' view (A170): a kept chat's but a team
  /// member's, which reads its own as it opens (the owner, 2026-11-27,
  /// 22:40: "We can skip pre-loading team members and only load them when
  /// opened, since this will be pretty rare").
  bool fills(int chatId) {
    final row = list.rowOf(chatId);
    return row != null &&
        row.archivedAt == null &&
        row.coordinatorChatId == null;
  }

  /// Once the rows have read their transcripts' ends, builds the current
  /// turn and the map of each chat kept then, the most recently active
  /// first, one at a time, each turn whole ([TranscriptService.keptWhole])
  /// and each behind the start's reads, each device's open and its
  /// stream's builds (S520, S715; StartReads.idle), so that no two read
  /// beside each other, then after a turn of the event loop: in the
  /// background, so the start never waits for it, and a request never
  /// waits behind it. A chat asked for before its turn reads its own, as
  /// any request does, which its turn then finds kept. Then reads again,
  /// one at a time too, what [TranscriptService.keptStale] tells and the
  /// chats taken out of the archive; keeps each kept chat's map as its
  /// tail reads; and lets go of a chat's turn as it's archived. Fills
  /// again, in the same turns, each kept turn
  /// [TranscriptService.fillsStale] tells, as the view a fill fills moved
  /// ([TranscriptService.refill]).
  void start() {
    _subscriptions
      ..add(transcripts.keptStale.listen(_readAgain))
      ..add(transcripts.fillsStale.listen(_fillAgain))
      ..add(transcripts.newestItems.listen((told) => _keepMap(told.chatId)))
      ..add(list.changes.listen(_onRow));
    untilReadsOver(_warm().whenComplete(_warmed.complete));
  }

  Future<void> _warm() async {
    await list.summarized;
    final kept = [
      for (final row in list.rows)
        if (isKept(row.chatId)) row.chatId,
    ];
    for (final row in list.rows) {
      if (row.archivedAt != null) _archived.add(row.chatId);
      if (row.coordinatorChatId != null) _members.add(row.chatId);
    }
    for (final chatId in kept) {
      await _turn();
      if (_closed) return;
      try {
        await transcripts.page(chatId);
        // Its pages older than its newest and its fill too, so no two
        // chats' reads of them run at once (S519).
        await transcripts.keptWhole(chatId);
        await transcripts.map(chatId);
      } on Object catch (error) {
        _log.couldNot('warm chat $chatId', error);
      }
    }
    final turns = transcripts.keptTurns.values;
    final fills = transcripts.fillReads.values;
    _log(
      'kept the turns of ${turns.length} chats: '
      '${turns.fold(0, (sum, turn) => sum + turn.pages)} pages, '
      '${turns.fold(0, (sum, turn) => sum + turn.items)} items; '
      'their fills read ${fills.fold(0, (sum, reads) => sum + reads)} pages '
      'for ${fills.length} chats',
    );
  }

  /// Reads chat [chatId]'s turn again, after the start's warming and what
  /// came before it, one at a time.
  void _readAgain(int chatId) => _queue(chatId, read: true);

  /// Fills chat [chatId]'s kept turn again for the view a fill fills now
  /// (S521; [TranscriptService.refill]), with the turns read again, one at
  /// a time: never every chat's at once.
  void _fillAgain(int chatId) => _queue(chatId, fill: true);

  void _queue(int chatId, {bool read = false, bool fill = false}) {
    if (_closed) return;
    final was = _again[chatId];
    _again[chatId] = (
      read: read || (was?.read ?? false),
      fill: fill || (was?.fill ?? false),
    );
    if (_readingAgain) return;
    _readingAgain = true;
    final caughtUp = _caughtUp = Completer<void>();
    unawaited(() async {
      try {
        await _warmed.future;
        while (_again.isNotEmpty && !_closed) {
          final MapEntry(key: next, value: (:read, :fill)) =
              _again.entries.first;
          _again.remove(next);
          await _turn();
          if (_closed || !isKept(next)) continue;
          try {
            if (read) {
              await transcripts.page(next);
              await transcripts.keptWhole(next);
            }
            if (fill) await transcripts.refill(next);
          } on Object catch (error) {
            _log.couldNot('keep chat $next\'s turn', error);
          }
        }
      } finally {
        _readingAgain = false;
        caughtUp.complete();
      }
    }());
  }

  /// The chats whose map is to be kept for what their tail read, in the
  /// order they came, each with how many reads of its map had begun as
  /// it last read ([TranscriptService.mapReadsBegun]).
  final _mapsToKeep = <int, int>{};
  var _keepingMaps = false;

  /// Done once each chat whose map it was told to keep, as its tail read,
  /// is: at once with none.
  Future<void> get mapsCaughtUp =>
      _mapsCaughtUp?.future ?? Future<void>.value();
  Completer<void>? _mapsCaughtUp;

  /// Keeps chat [chatId]'s map as its tail reads (S519): what its
  /// transcript gained is cut onto it and kept, after the start's warming
  /// and one chat at a time, each at the server's pace, so that a start
  /// after a stop mid-turn finds it current, whether a device held the
  /// chat or not. One whose map a read began on since its tail read, as a
  /// device's model's, holds it already.
  void _keepMap(int chatId) {
    if (_closed) return;
    _mapsToKeep[chatId] = transcripts.mapReadsBegun(chatId);
    if (_keepingMaps) return;
    _keepingMaps = true;
    final caughtUp = _mapsCaughtUp = Completer<void>();
    unawaited(() async {
      try {
        await _warmed.future;
        while (_mapsToKeep.isNotEmpty && !_closed) {
          final MapEntry(key: next, value: begun) = _mapsToKeep.entries.first;
          _mapsToKeep.remove(next);
          await _turn();
          if (_closed ||
              !isKept(next) ||
              transcripts.mapReadsBegun(next) > begun) {
            continue;
          }
          try {
            await transcripts.mapRead(next);
          } on Object catch (error) {
            _log.couldNot('keep chat $next\'s map', error);
          }
        }
      } finally {
        _keepingMaps = false;
        caughtUp.complete();
      }
    }());
  }

  /// A row as it is now: one archived lets go of its turn at once; one
  /// taken out of the archive has it read again; one that joined or left
  /// a coordinator's team has its kept turn read again, its fill with it
  /// or without, which the chat's model takes as its turn (A170).
  void _onRow(ChatListEvent event) {
    final row = event.row;
    if (event.kind == ChatListEventKind.removed) {
      transcripts.letGoUnkept();
      return;
    }
    if (row == null) return;
    if (row.archivedAt != null) {
      if (_archived.add(row.chatId)) transcripts.letGoUnkept();
    } else if (_archived.remove(row.chatId)) {
      _readAgain(row.chatId);
    }
    final moved = row.coordinatorChatId != null
        ? _members.add(row.chatId)
        : _members.remove(row.chatId);
    if (moved) transcripts.fillMoved(row.chatId);
  }

  Future<void> close() async {
    _closed = true;
    for (final subscription in _subscriptions) {
      await subscription.cancel();
    }
  }
}
