import 'dart:async';
import 'dart:convert';

import 'package:serverpod/serverpod.dart';

import '../generated/protocol.dart';
import '../machine/disk_writes.dart';
import '../refusals.dart';
import '../tells_in_order.dart';
import '../transcripts/chat_tail.dart' show TailLoopStop;
import '../transcripts/goal_book.dart' show goalClearCommand, goalNotice;
import '../chats/box_drafts.dart' show BoxSend;
import '../transcripts/transcript_place.dart';
import 'agent_service.dart' show WithSession;

/// Keeps the call of yours under way as taken by its id, with its [answer]
/// as JSON, null where the same id again needs none ([SendOnce.call]): in
/// [db]'s transaction [tx], with what the call itself writes there, or by
/// itself, once the call is done.
typedef KeepsCall =
    Future<void> Function({String? answer, Session? db, Transaction? tx});

/// Each message of yours the app sends with its id, typed once, and its
/// fate the server's to say (S301, S307; startup.md, *A message is on its
/// way until a caught-up server confirms or refuses it*). The ids are kept
/// in the database ([SentMessage]), so a restart forgets none, for [keep],
/// each with its fate:
///
/// - **saved**, once the server took it, with what it gives its agent
///   ([SendAttempt.save]), before it goes: a start types again each one
///   its server stopped before it was handed on ([unsent], [retype]), in
///   order, before its chat is caught up ([retyping]). It's handed on
///   once its record's form is stored, as hc is asked to type it, or once
///   it's held for its agent ([writesOf]): from there its record's ask, or
///   what the server holds, takes it in;
/// - **typed**, once its own line in its agent's transcript proved it
///   (S296's proof): the chat item that line became ([typed]), which
///   carries its id ([withSendId]); for one that stops its chat's loop
///   (S531; [SentMessage.stopsLoop]), drawn nowhere, and the loop's stop
///   its agent makes in the turn it opened or went into drawn by you
///   ([loopStopped]; [SentMessage.stopLine]);
/// - **refused**, with why: nothing went, and the next send of its id
///   goes as a first. So is one held that you canceled ([writesOf]);
/// - **none**, once its agent's box still held it as the server stopped
///   watching it go in (S335; [leftInBox]): it never went in, so the app
///   says Not sent, and the next send of its id goes as a first, pressing
///   Enter alone while the box still holds it ([SendAttempt.leftInBox]).
///
/// A send of an id saved or typed types nothing, and is answered as the
/// first was; one that comes while a start types its chat's waits for
/// that.
///
/// The server's own `/loop` that sets a chat's loop at its own pace again
/// on a resume is kept here too, by an id of the server's (S532;
/// [loopSetAgain]): its line, proved typed as a send's, draws as the loop
/// set again, Ruddr's. So is its own `/goal resume` that puts a goal its
/// agent's end paused back going (S541; [goalResumed]): its line, its
/// goal's step resumed, draws with no actor.
final class SendOnce {
  SendOnce({
    required this.withSession,
    required this.now,
    this.keep = const Duration(days: 1),
  });

  final WithSession withSession;

  /// What it tells time by.
  final DateTime Function() now;

  /// How long an id is kept.
  final Duration keep;

  /// The last send of each id going, which the next of that id waits for.
  final _going = <String, Future<void>>{};

  /// Each chat a start types again, until it did ([unsent], [retype]).
  final _retyping = <int, Completer<void>>{};

  /// The send id of each chat item its own line proved typed, by the
  /// item's id ([typed]).
  final _sendOfItem = <String, String>{};

  /// The ids of the sends that stop their chat's loop (S531;
  /// [SentMessage.stopsLoop]).
  final _loopStops = <String>{};

  /// The Stop each agent's line of a loop's stop answers, by the line's
  /// item's id (S531; [SentMessage.stopLine]).
  final _stopOfLine = <String, String>{};

  /// Each agent's line of a loop's stop whose message of yours no line
  /// proved a send's yet, by that message's item's id ([loopStopped]).
  final _stopAfter = <String, String>{};

  /// The writes of [_stopOfLine] under way, which [close] waits for.
  final _stopWrites = <Future<void>>{};

  /// The ids of the server's own `/loop`s that set their chat's loop at its
  /// own pace again on a resume (S532; [SentMessage.setsLoopAgain]).
  final _loopsAgain = <String>{};

  /// The ids of the server's own `/goal resume`s that put their chat's
  /// goal back going on a resume (S541; [goalResumed]), known by the start
  /// of the id the server gave each ([goalAgain]).
  final _goalsAgain = <String>{};

  /// The start of the id of each of the server's own `/goal resume`s
  /// (S541; [goalResumed]): a send whose id starts so is one, kept as long
  /// as its chat, as a loop set again is.
  static const goalAgain = 'goal-again-';

  /// What a send that clears its chat's goal gives its agent
  /// ([SentMessage.given]). Its line's id tells it from the clear Codex
  /// writes itself (S534; [goalClearCommand]), so its record is kept as long
  /// as its chat.
  static final _givesClear = jsonEncode(
    const SendGiven(text: goalClearCommand).toJson(),
  );

  final _retypes = TellsInOrder<int>();
  final _typings = TellsInOrder<({int chatId, String item, String sendId})>();

  /// The line that came late for each send that stood with none (S752), by
  /// the send's id ([drawnNow]).
  final _lateLines = <String, String>{};

  /// Each chat's sends that went in with no line that draws them (S752), in
  /// the order they did ([unseen]).
  final _unseen = <int, List<UnseenSend>>{};

  /// The sends [start] found saved that never went.
  var _saved = const <SentMessage>[];

  /// The sends [start] found left in their agent's box, never typed since
  /// (S335).
  var _left = const <SentMessage>[];

  /// What each send [start] found saved and not yet proved typed gives its
  /// agent, by its id ([untypedGivens]).
  var _untyped = const <String, SendGiven>{};

  /// Whether the server stops ([stop]).
  var _stopping = false;

  /// The server stops: a send its stop breaks off is no refusal, and stays
  /// as it was saved, for its next start to type again.
  void stop() => _stopping = true;

  /// Lets go of the ids older than [keep] whose fate is final: typed,
  /// its item proving it, or refused. Each other stays however old, its
  /// fate saved (S307, the coordinator's ruling on round 3): one saved and
  /// never handed on, which the next start types ([unsent]), one the
  /// server holds for its agent, and one handed on that no line proves
  /// yet; and one that stops its chat's loop (S531), or sets it again
  /// (S532), or clears its goal (S534), or that no line draws (S752), as
  /// long as its chat, which its line draws by. Then reads those
  /// kept: the items their lines became, and the sends to type again.
  Future<void> start() async {
    final before = now().toUtc().subtract(keep);
    final kept = await withSession((session) async {
      await DiskWrites.atStart(() async {
        await TakenCall.db.deleteWhere(session, where: (t) => t.at < before);
        await SentMessage.db.deleteWhere(
          session,
          where: (t) =>
              (t.at < before) &
              t.stopsLoop.equals(false) &
              t.setsLoopAgain.equals(false) &
              t.unseenAt.equals(null) &
              t.sendId.notLike('$goalAgain%') &
              t.given.notEquals(_givesClear) &
              (t.typedItem.notEquals(null) |
                  t.refused.notEquals(null) |
                  t.canceled.equals(true)),
        );
      });
      return SentMessage.db.find(
        session,
        orderByList: (t) => [t.at, t.id],
      );
    });
    for (final row in kept) {
      if (row.typedItem case final item?) _sendOfItem[item] = row.sendId;
      if (row.stopsLoop) _loopStops.add(row.sendId);
      if (row.stopLine case final line? when row.stopsLoop) {
        _stopOfLine[line] = row.sendId;
      }
      if (row.setsLoopAgain) _loopsAgain.add(row.sendId);
      if (_unseenIn(row) case final send?) _stand(row.chatId, send);
      if (row.sendId.startsWith(goalAgain)) _goalsAgain.add(row.sendId);
    }
    _saved = [
      for (final row in kept)
        if (row.given != null &&
            !row.handed &&
            row.typedItem == null &&
            row.refused == null &&
            !row.canceled)
          row,
    ];
    _left = [
      for (final row in kept)
        // One whose Send again was refused too: its box holds it still.
        if (row.leftInBox &&
            row.given != null &&
            row.typedItem == null &&
            !row.canceled)
          row,
    ];
    _untyped = {
      for (final row in kept)
        if (row.typedItem == null && row.refused == null && !row.canceled)
          row.sendId: ?SendGiven.of(row),
    };
  }

  /// What each send [start] found saved gives its agent, by its id, while
  /// no line proved it typed, once: what a start knows its open turn ask
  /// by again, in the form a line is read in now (S340).
  Map<String, SendGiven> untypedGivens() {
    final untyped = _untyped;
    _untyped = const {};
    return untyped;
  }

  /// The sends [start] found left in their agent's box (S335; [leftInBox]),
  /// never typed since, oldest first, once: what the server reads back to
  /// refuse what would join them.
  List<SentMessage> leftInBoxes() {
    final left = _left;
    _left = const [];
    return left;
  }

  /// The sends [start] found saved that were never handed on, to their
  /// agent's lane nor to what the server holds for it, by chat, each
  /// chat's in the order they came. Each such chat is [retyping] from here
  /// until [retype] typed them.
  Map<int, List<SentMessage>> unsent() {
    final unsent = <int, List<SentMessage>>{};
    for (final row in _saved) {
      (unsent[row.chatId] ??= []).add(row);
    }
    _saved = const [];
    for (final chatId in unsent.keys) {
      _retyping[chatId] ??= Completer<void>();
    }
    return unsent;
  }

  /// Types chat [chatId]'s [rows] again through [give], which answers
  /// whether each waits, one at a time, in order, as a send of each one's
  /// id would ([send]), with what it saved ([SendGiven.of]). A send of one
  /// of their ids meanwhile waits for it, and so does each send of the
  /// chat. One that [byHand] says you sent again by hand is, refused, kept
  /// taken, as then ([send]). Then the chat is no longer [retyping].
  Future<void> retype(
    int chatId,
    List<SentMessage> rows,
    Future<bool> Function(SendGiven given, SendAttempt attempt) give, {
    required bool Function(String sendId) byHand,
  }) async {
    _retyping[chatId] ??= Completer<void>();
    _retypes.add(chatId);
    try {
      for (final row in rows) {
        if (_stopping) break;
        final given = SendGiven.of(row);
        if (given == null) continue;
        try {
          await once(
            row.sendId,
            () => _sendSaved(
              row,
              (attempt) => give(given, attempt),
              waitsOf: (waits) => waits,
              byHand: byHand(row.sendId),
            ),
          );
        } on Object {
          // Kept refused, or as it went: the next goes all the same.
        }
      }
    } finally {
      _retyping.remove(chatId)?.complete();
      if (!_retypes.isClosed) _retypes.add(chatId);
    }
  }

  /// Leaves the sends [unsent] found as they were saved, typed by no
  /// [retype], for the next start: no chat waits for them.
  void leaveUnsent() {
    final left = _retyping.keys.toList();
    for (final chatId in left) {
      _retyping.remove(chatId)?.complete();
      if (!_retypes.isClosed) _retypes.add(chatId);
    }
  }

  /// Whether a start types chat [chatId]'s sends again now ([retype]): it
  /// isn't caught up with it until it did.
  bool retyping(int chatId) => _retyping.containsKey(chatId);

  /// Each chat that starts or ends [retyping].
  Stream<int> get retypes => _retypes.stream;

  /// Whether the send [sendId] is under way now, its answer yet to come: a
  /// send of its id waits for it ([send]). None with no id.
  bool isGoing(String? sendId) => _going.containsKey(sendId);

  /// Whether the send [sendId] stops its chat's loop (S531;
  /// [SentMessage.stopsLoop]), which draws nothing ([withSendId]).
  bool stopsLoop(String sendId) => _loopStops.contains(sendId);

  /// Each send whose own line proved it typed, as it does ([typed]).
  Stream<({int chatId, String item, String sendId})> get typings =>
      _typings.stream;

  /// [item] with the id the app sent it with when its own line proved a
  /// send typed ([typed]); else as it is. A Stop of a loop's (S531;
  /// [SentMessage.stopsLoop]) draws nothing, neither your message nor a
  /// line: the record says so, never its words. The loop's stop its agent
  /// made in the turn that Stop opened or went into is the one line,
  /// by you, with the Stop's id ([loopStopped]); any other stays its agent's.
  /// The server's own `/loop` that set its chat's loop again (S532;
  /// [loopSetAgain]) is the loop set again, with its words, Ruddr's, and
  /// no id of the app's. Its own `/goal resume` (S541; [goalResumed]) is
  /// its goal's step resumed, by no one: Ruddr's, never yours.
  ChatItem? withSendId(ChatItem item) =>
      switch ((_sendOfItem[item.id], _stopOfLine[item.id])) {
        (final sendId?, _) when _loopsAgain.contains(sendId) => goalNotice(
          id: item.id,
          at: item.at,
          line: GoalLine(step: GoalStep.setAgain, loop: true),
          words: item.text,
        ),
        (final sendId?, _) when _goalsAgain.contains(sendId) => goalNotice(
          id: item.id,
          at: item.at,
          line: GoalLine(step: GoalStep.resumed, loop: false),
        ),
        (final sendId?, _) when _loopStops.contains(sendId) => null,
        (_, final stop?) => item.copyWith(
          goalLine: item.goalLine?.copyWith(by: GoalActor.you),
          sendId: stop,
        ),
        (final sendId?, _) when item.sendId != sendId => item.copyWith(
          sendId: sendId,
        ),
        _ => item,
      };

  /// The loop's stop [stop] its agent made ([TailLoopStop]; S531): one in the
  /// turn [yours], a Stop of yours, opened or went into answers it, and is kept
  /// on its record ([SentMessage.stopLine]), so a restart draws it so too. One
  /// whose message no line proved a send's yet waits for that proof ([typed]).
  /// Read back, it's told so again (S869), and changes nothing.
  void loopStopped({required String yours, required String stop}) {
    switch (_sendOfItem[yours]) {
      case final sendId?:
        _answered(sendId, stop);
      case null:
        _stopAfter[yours] = stop;
    }
  }

  /// Whether send [sendId] is a Stop of yours whose loop's stop no line has
  /// told yet ([loopStopped]).
  bool awaitsStop(String? sendId) =>
      _loopStops.contains(sendId) && !_stopOfLine.containsValue(sendId);

  /// The loop's stop [line], its agent's, made in the turn the send
  /// [sendId] opened or went into: kept as that Stop's, where it is one.
  void _answered(String sendId, String line) {
    if (!_loopStops.contains(sendId) || _stopOfLine.containsKey(line)) return;
    _stopOfLine[line] = sendId;
    final write = _keepStopLine(sendId, line);
    _stopWrites.add(write);
    unawaited(write.whenComplete(() => _stopWrites.remove(write)));
  }

  /// Keeps [line] on send [sendId]'s record ([SentMessage.stopLine]).
  Future<void> _keepStopLine(String sendId, String line) async {
    try {
      await withSession(
        (session) => SentMessage.db.updateWhere(
          session,
          columnValues: (t) => [t.stopLine(line)],
          where: (t) => t.sendId.equals(sendId),
          noReturn: true,
        ),
      );
    } on Object {
      // Unkept, it draws so until the server stops.
    }
  }

  /// What became of the message the app sent with [sendId], as kept once
  /// the server stopped watching it go in, if it watches it now
  /// ([watching]): a message left in its agent's box is none then. Its
  /// record is written before the server's memory has it, so nothing it
  /// tells next may lag behind this answer (S781): one typed is known by its
  /// line from here ([_proven]), and one refused is told once its send is
  /// over, which takes back what it changed, as the thread it started.
  Future<SendFate> fateOf(String sendId) async {
    await _watched[sendId];
    var row = await _rowOf(sendId);
    while (row?.refused != null) {
      final going = _going[sendId];
      if (going == null) break;
      await going;
      row = await _rowOf(sendId);
    }
    if (row case SentMessage(:final chatId, typedItem: final item?)) {
      // One with no line that draws it stands in its chat from here too
      // (S752): what the app reads next holds it.
      if (_unseenIn(row) case final send? when !isSends(item)) {
        _stand(chatId, send);
      }
      _proven(chatId, sendId, item);
    }
    return switch (row) {
      null => SendFate(kind: SendFateKind.none),
      SentMessage(:final typedItem?) => SendFate(
        kind: SendFateKind.typed,
        chatItemId: typedItem,
      ),
      SentMessage(canceled: true) => SendFate(kind: SendFateKind.canceled),
      SentMessage(:final refused?) => SendFate(
        kind: SendFateKind.refused,
        reason: refused,
      ),
      SentMessage(leftInBox: true) => SendFate(kind: SendFateKind.none),
      _ => SendFate(kind: SendFateKind.saved),
    };
  }

  /// The record of the send [sendId]; null for none.
  Future<SentMessage?> _rowOf(String sendId) => withSession(
    (session) => SentMessage.db.findFirstRow(
      session,
      where: (t) => t.sendId.equals(sendId),
    ),
  );

  /// Sends chat [chatId]'s message through [first], once for [sendId]: a
  /// send of an id saved or typed before answers what [again] makes of its
  /// record, and types nothing; one refused, or left in its agent's box
  /// ([leftInBox]), goes as a first. With no id,
  /// it sends as ever. A send of a chat a start types again waits for it
  /// ([retype]). [first] saves what it gives its agent once it took it
  /// ([SendAttempt.save]), and tells whether the message may have been
  /// typed. [waitsOf] says whether an answer waits, kept for the next of
  /// its id. One you send again [byHand], as it stands Not sent though it
  /// was taken (S766), goes as a first, with what it saved then
  /// ([SendAttempt.given]); refused, it stands there still, and its id
  /// stays taken: neither the app's own try again nor a start types it.
  Future<T> send<T>(
    String? sendId,
    int chatId,
    Future<T> Function(SendAttempt attempt) first, {
    required FutureOr<T> Function(SentMessage sent) again,
    bool? Function(T answer)? waitsOf,
    bool stopsLoop = false,
    bool byHand = false,
  }) async {
    if (sendId == null) return first(SendAttempt());
    if (stopsLoop) _loopStops.add(sendId);
    // What a start types again of its chat goes first.
    for (
      var retyping = _retyping[chatId];
      retyping != null;
      retyping = _retyping[chatId]
    ) {
      await retyping.future;
    }
    return once(sendId, () async {
      final kept = await withSession(
        (session) => SentMessage.db.findFirstRow(
          session,
          where: (t) => t.sendId.equals(sendId),
        ),
      );
      if (!byHand && kept != null && _wasTaken(kept)) return await again(kept);
      return _sendSaved(
        kept ??
            SentMessage(
              sendId: sendId,
              chatId: chatId,
              at: now().toUtc(),
              stopsLoop: stopsLoop,
            ),
        first,
        stored: kept != null,
        waitsOf: waitsOf,
        byHand: byHand,
      );
    });
  }

  /// The latest draft each chat's sends took, by its number, as their records
  /// keep it (S802; [SentMessage.draftVersion]).
  Future<Map<int, int>> draftsTaken() async {
    final taken = <int, int>{};
    for (final row in await withSession(
      (session) => SentMessage.db.find(
        session,
        where: (t) => t.draftVersion.notEquals(null),
      ),
    )) {
      if (!_wasTaken(row)) continue;
      taken.update(
        row.chatId,
        (last) => last > row.draftVersion! ? last : row.draftVersion!,
        ifAbsent: () => row.draftVersion!,
      );
    }
    return taken;
  }

  /// Whether what the app sent as [sendId] was kept (S802): a message, the
  /// start of a chat you still have, or a call of yours.
  static Future<bool> keeps(Session session, String sendId) async {
    final sent = await SentMessage.db.findFirstRow(
      session,
      where: (t) => t.sendId.equals(sendId),
    );
    if (sent != null) return _wasTaken(sent);
    return await Chat.db.count(
              session,
              where: (t) => t.sendId.equals(sendId) & t.deletedAt.equals(null),
            ) >
            0 ||
        await TakenCall.db.count(
              session,
              where: (t) => t.sendId.equals(sendId),
            ) >
            0;
  }

  /// Whether [kept], a send's record, says it was taken: saved, typed, or,
  /// from before S307, kept as it went. A send of its id again types
  /// nothing.
  static bool _wasTaken(SentMessage kept) =>
      kept.refused == null && !kept.canceled && !kept.leftInBox;

  /// Does [first], a call of yours that gives no agent a message, once for
  /// [sendId] (S714; [TakenCall]): a call of an id taken before does
  /// nothing, and is answered by [again], given what the first kept. [first]
  /// keeps the id once it's done, by [KeepsCall]: one that throws before,
  /// or never does, leaves the next of its id to go as a first. With no id,
  /// it's done as ever.
  Future<T> call<T>(
    String? sendId,
    Future<T> Function(KeepsCall taken) first, {
    required FutureOr<T> Function(String? answer) again,
  }) {
    if (sendId == null) return first(({answer, db, tx}) async {});
    return once(sendId, () async {
      final kept = await withSession(
        (session) => TakenCall.db.findFirstRow(
          session,
          where: (t) => t.sendId.equals(sendId),
        ),
      );
      if (kept != null) return await again(kept.answer);
      return first(({answer, db, tx}) async {
        final row = TakenCall(
          sendId: sendId,
          at: now().toUtc(),
          answer: answer,
        );
        if (db != null) {
          await TakenCall.db.insertRow(db, row, transaction: tx);
          return;
        }
        try {
          await withSession((session) => TakenCall.db.insertRow(session, row));
        } on Object {
          // It's done all the same: unkept, the next of its id goes too.
        }
      });
    });
  }

  /// Keeps chat [chatId]'s `/loop` that sets its loop at its own pace
  /// again on a resume, the server's own, as Claude drops that loop on one
  /// (S532; goals.md, A resume brings each back as it ran), as a send of a
  /// new id of the server's, which it gives: handed on as its record's ask
  /// types it, its own line proves it typed, as a send's does, and draws as
  /// the loop set again ([withSendId]). It gives nothing a start would type
  /// again, and the app asks no fate of it.
  Future<String> loopSetAgain(int chatId) async {
    final sendId = 'loop-again-${const Uuid().v4()}';
    _loopsAgain.add(sendId);
    await _keep(
      SentMessage(
        sendId: sendId,
        chatId: chatId,
        at: now().toUtc(),
        setsLoopAgain: true,
      ),
      (t) => [t.setsLoopAgain],
    );
    return sendId;
  }

  /// Keeps chat [chatId]'s `/goal resume` that puts its goal, active as its
  /// agent's process ended, back going on a resume, the server's own, as
  /// Grok pauses that goal as its process ends (S541; goals.md, A resume
  /// brings each back as it ran), as a send of a new id of the server's,
  /// [goalAgain] and a uuid, which it gives: handed on as its record's ask
  /// types it, its goal's step resumed proves it typed (S529, D2), as a
  /// send's line does, and draws with no actor ([withSendId]). It gives
  /// nothing a start would type again, and the app asks no fate of it.
  Future<String> goalResumed(int chatId) async {
    final sendId = '$goalAgain${const Uuid().v4()}';
    _goalsAgain.add(sendId);
    await _keep(
      SentMessage(sendId: sendId, chatId: chatId, at: now().toUtc()),
      (t) => [t.at],
    );
    return sendId;
  }

  /// Whether a Stop of yours of chat [chatId]'s loop (S531;
  /// [SentMessage.stopsLoop]), sent at or after [since], when its loop was
  /// set, was proved typed, as its own send's record keeps it: that loop
  /// is yours to have stopped, whether or not its agent wrote its stop, as
  /// a resumed one that no longer held it writes none (S532; goals/p1 A),
  /// so a resume sets it again no more ([loopSetAgain]).
  Future<bool> loopStoppedSince(int chatId, DateTime since) async {
    final stop = await withSession(
      (session) => SentMessage.db.findFirstRow(
        session,
        where: (t) =>
            t.chatId.equals(chatId) &
            t.stopsLoop.equals(true) &
            t.typedItem.notEquals(null) &
            (t.at >= since.toUtc()),
      ),
    );
    return stop != null;
  }

  /// Runs [body] as the send of [sendId] going: after the one before it,
  /// and before the next. A launch goes through it too, its chat's row
  /// keeping its id where a message's record would (S629; Chat.sendId).
  Future<T> once<T>(String sendId, Future<T> Function() body) async {
    final before = _going[sendId] ?? Future<void>.value();
    final done = Completer<void>();
    _going[sendId] = done.future;
    try {
      await before;
      if (BoxSend.keeping(sendId) case final marked?) await marked;
      return await body();
    } finally {
      if (identical(_going[sendId], done.future)) {
        unawaited(_going.remove(sendId));
      }
      done.complete();
    }
  }

  /// Sends [row]'s message through [first], with an attempt that saves it
  /// as [row] ([SendAttempt.save]): refused with nothing gone, it's kept
  /// refused, with why; one whose answer was lost stays as it was saved.
  /// A [stored] row is the database's already; one that isn't is kept
  /// once its answer came, saved or not, as a send from before S307 kept
  /// one. [waitsOf] says whether an answer waits, kept with it. One sent
  /// again [byHand] is kept as taken, never refused ([send]).
  Future<T> _sendSaved<T>(
    SentMessage row,
    Future<T> Function(SendAttempt attempt) first, {
    bool stored = true,
    bool? Function(T answer)? waitsOf,
    bool byHand = false,
  }) async {
    var saved = row;
    var kept = stored;
    late final SendAttempt attempt;
    attempt = SendAttempt(
      sendId: row.sendId,
      given: SendGiven.of(row),
      leftInBox: row.leftInBox,
      stopping: () => _stopping,
      save: (given, {db, tx}) async {
        saved = await _keep(
          saved.copyWith(
            given: jsonEncode(given.toJson()),
            handed: false,
            typedItem: null,
            refused: null,
            leftInBox: false,
            canceled: false,
            draftVersion: attempt.fromDraft,
          ),
          (t) => [
            t.given,
            t.draftVersion,
            t.handed,
            t.typedItem,
            t.refused,
            t.leftInBox,
            t.canceled,
          ],
          db: db,
          tx: tx,
        );
        kept = true;
      },
    );
    final T answer;
    try {
      answer = await first(attempt);
    } on Object catch (error) {
      // Refused, nothing went: kept refused, and the next of its id goes
      // as a first, or, its agent's box holding it since the send before
      // (S335), as that one's Send again still: typed as a first, it would
      // join itself there. One whose answer was lost keeps its record, typed or
      // not: a send of it again types nothing. One the server's stop broke
      // off once saved stays as it was: a start types it again.
      if (attempt.wentNowhere) {
        try {
          await _keep(
            saved.copyWith(
              handed: byHand || saved.handed,
              refused: byHand ? null : whyOf(error),
              leftInBox: !byHand && attempt.leftInBox,
            ),
            (t) => [t.handed, t.refused, t.leftInBox],
          );
        } on Object {
          // Unkept, it's as never received: the next of its id goes too.
        }
      }
      rethrow;
    }
    final waits = waitsOf?.call(answer) ?? false;
    if (waits || !kept) {
      await _keep(saved.copyWith(waits: waits ? true : null), (t) => [t.waits]);
    }
    return answer;
  }

  /// Stores [row] as its id's record: inserted, or, in the one it had, its
  /// [columns] alone, so what its record's store wrote meanwhile stays
  /// ([writesOf]): in [db]'s transaction [tx] when given.
  Future<SentMessage> _keep(
    SentMessage row,
    List<Column> Function(SentMessageTable t) columns, {
    Session? db,
    Transaction? tx,
  }) async {
    Future<SentMessage> keep(Session session) async =>
        await SentMessage.db.upsertRow(
          session,
          row.copyWith(id: null),
          conflictColumns: (t) => [t.sendId],
          updateColumns: columns,
          transaction: tx,
        ) ??
        row;
    return db == null ? withSession(keep) : keep(db);
  }

  /// Why [error] refused a send of yours, in its words for you (S839), whole,
  /// as they're kept with no time beside them ([saysWhole]), else in its own.
  static String whyOf(Object error) => switch (error) {
    AgentException(:final says?, :final at) => saysWhole(says, at),
    AgentException(:final message) => message,
    _ => '$error',
  };

  /// Why [error] refused a send of an agent's, in the words it has for one.
  static String agentsWhyOf(Object error) => switch (error) {
    AgentException(:final message) => message,
    _ => '$error',
  };

  /// Writes, in [tx], or by itself where it's the one thing written, what
  /// became of sends (S307), with what tells it:
  /// [handed], the send handed on, as its turn ask's form is stored for hc
  /// to type it, or as it's held for its agent; [typed], the sends their
  /// own lines proved, each with its item; [refused], those held that
  /// never went in, each with why; [canceled], the one held you canceled
  /// before it went in (S335); and [leftInBox],
  /// the one its agent's box still held as the server stopped watching it
  /// go in (S335), unless a line proved it typed; and [unseen], those of
  /// [chatId] that went in with no line that draws them (S752). None for
  /// nothing to write.
  static Future<void> Function(Session db, Transaction? tx)? writesOf({
    String? handed,
    List<({String sendId, String item})> typed = const [],
    List<({String sendId, String why})> refused = const [],
    String? canceled,
    String? leftInBox,
    int? chatId,
    List<UnseenSend> unseen = const [],
  }) {
    if (handed == null &&
        typed.isEmpty &&
        refused.isEmpty &&
        canceled == null &&
        leftInBox == null &&
        unseen.isEmpty) {
      return null;
    }
    return (db, tx) async {
      if (handed != null) {
        await SentMessage.db.updateWhere(
          db,
          columnValues: (t) => [t.handed(true)],
          where: (t) => t.sendId.equals(handed),
          transaction: tx,
          noReturn: true,
        );
      }
      // Typed, it's in its agent's box no more (S335).
      for (final (:sendId, :item) in typed) {
        await SentMessage.db.updateWhere(
          db,
          columnValues: (t) => [
            t.typedItem(item),
            t.leftInBox(false),
            t.unseenAt(null),
            t.unseenAfter(null),
          ],
          where: (t) => t.sendId.equals(sendId),
          transaction: tx,
          noReturn: true,
        );
      }
      // One no send's record holds yet, as a new chat's first message, has
      // its own from here.
      for (final (:sendId, :at, :text, :after) in unseen) {
        await SentMessage.db.upsertRow(
          db,
          SentMessage(
            sendId: sendId,
            chatId: chatId!,
            at: at.toUtc(),
            given: jsonEncode(SendGiven(text: text).toJson()),
            typedItem: unseenItem(sendId),
            unseenAt: at.toUtc(),
            unseenAfter: after?.toString(),
          ),
          conflictColumns: (t) => [t.sendId],
          updateColumns: (t) => [
            t.given,
            t.typedItem,
            t.unseenAt,
            t.unseenAfter,
            t.leftInBox,
          ],
          transaction: tx,
        );
      }
      for (final (:sendId, :why) in refused) {
        await SentMessage.db.updateWhere(
          db,
          columnValues: (t) => [t.refused(why)],
          where: (t) => t.sendId.equals(sendId) & t.typedItem.equals(null),
          transaction: tx,
          noReturn: true,
        );
      }
      if (canceled != null) {
        await SentMessage.db.updateWhere(
          db,
          columnValues: (t) => [t.canceled(true)],
          where: (t) => t.sendId.equals(canceled) & t.typedItem.equals(null),
          transaction: tx,
          noReturn: true,
        );
      }
      if (leftInBox != null) {
        await SentMessage.db.updateWhere(
          db,
          columnValues: (t) => [t.leftInBox(true)],
          where: (t) => t.sendId.equals(leftInBox) & t.typedItem.equals(null),
          transaction: tx,
          noReturn: true,
        );
      }
    };
  }

  /// Chat [chatId]'s send [sendId], left in its agent's box (S335), typed
  /// since by its own [item], as its Enter pressed in its terminal sent it, or
  /// one that stood with no line, its own come late (S752): kept typed, and so
  /// told ([typed]), so a send of its id again types nothing.
  Future<void> lineTyped(int chatId, String sendId, String item) async {
    // Its own from now, before it's written: read again meanwhile, as a read
    // back and the live tail may both read it, it's no other's (S752).
    _drawnBy(chatId, sendId, item);
    await withSession(
      (session) =>
          writesOf(typed: [(sendId: sendId, item: item)])!(session, null),
    );
    typed(chatId, sendId, item);
  }

  /// Keeps the send [sendId] left in its agent's box (S335; [writesOf]):
  /// its fate is none from here, unless a line proved it typed.
  Future<void> leftInBox(String sendId) => withSession(
    (session) => writesOf(leftInBox: sendId)!(session, null),
  );

  /// Has [fateOf] [sendId] wait for [watch], the server watching its
  /// message go in (S335): what it comes to is its fate's, as one left in
  /// its agent's box is none, whenever the app asks within it.
  void watching(String sendId, Future<void> watch) {
    final watched = watch.then<void>((_) {}, onError: (Object _) {});
    _watched[sendId] = watched;
    unawaited(
      watched.whenComplete(() {
        if (identical(_watched[sendId], watched)) _watched.remove(sendId);
      }),
    );
  }

  /// The watch of each send going in now, by its id ([watching]).
  final _watched = <String, Future<void>>{};

  /// Chat [chatId]'s send [sendId] is typed, its own line chat item [item],
  /// as the store of its record or of what the server held wrote it
  /// ([writesOf]).
  void typed(int chatId, String sendId, String item) {
    _proven(chatId, sendId, item);
    if (!_typings.isClosed) {
      _typings.add((chatId: chatId, item: item, sendId: sendId));
    }
  }

  /// Knows [item] as chat [chatId]'s send [sendId]'s own line from here, and
  /// the loop's stop its agent made after it, where that send is a Stop, as
  /// its answer.
  void _proven(int chatId, String sendId, String item) {
    _drawnBy(chatId, sendId, item);
    if (_stopAfter.remove(item) case final line?) _answered(sendId, line);
  }

  /// Chat [chatId]'s send [sendId] is drawn by [item], and stands no more once
  /// that's a line of its own.
  void _drawnBy(int chatId, String sendId, String item) {
    _sendOfItem[item] = sendId;
    if (item == unseenItem(sendId)) return;
    final stand = _unseen[chatId];
    final stood = stand?.length ?? 0;
    stand?.removeWhere((it) => it.sendId == sendId);
    if (stood > (stand?.length ?? 0)) _lateLines[sendId] = item;
  }

  /// An id for a message of yours the app gave none, as a new chat's first,
  /// that went in with no line that draws it (S752).
  static String newId() => 'unseen-${const Uuid().v4()}';

  /// The chat item that draws the send [sendId] once it went in with no line
  /// that does (S752).
  static String unseenItem(String sendId) => '$_unseenAs$sendId';

  static const _unseenAs = 'sent:';

  /// Whether chat item [item] stands for a send that went in with no line that
  /// draws it ([unseenItem]).
  static bool isUnseenItem(String item) => item.startsWith(_unseenAs);

  /// The chat item that draws now the message that [item] drew: its own line,
  /// for one that stood with none and whose line came since (S752, S805), here
  /// or under a server before; any other, [item] itself.
  Future<String> drawnNow(String item) async {
    if (!isUnseenItem(item)) return item;
    final sendId = item.substring(_unseenAs.length);
    return _lateLines[sendId] ?? (await _rowOf(sendId))?.typedItem ?? item;
  }

  /// Chat [chatId]'s [send] went in with no line that draws it (S752), as
  /// the store of its record or of what the server held wrote it
  /// ([writesOf]): the server draws it from here, until a line of its own
  /// comes ([typed]).
  void wentInUnseen(int chatId, UnseenSend send) => _stand(chatId, send);

  /// What [row] keeps of a send that went in with no line that draws it
  /// (S752); null for any other.
  static UnseenSend? _unseenIn(SentMessage row) =>
      switch ((row.unseenAt, SendGiven.of(row))) {
        (final at?, final given?) => (
          sendId: row.sendId,
          at: at,
          text: given.text,
          after: TranscriptPlace.parse(row.unseenAfter),
        ),
        _ => null,
      };

  void _stand(int chatId, UnseenSend send) {
    _sendOfItem[unseenItem(send.sendId)] = send.sendId;
    final stand = _unseen[chatId] ??= [];
    if (stand.any((it) => it.sendId == send.sendId)) return;
    stand
      ..add(send)
      ..sort((a, b) => a.at.compareTo(b.at));
  }

  /// Chat [chatId]'s sends that went in with no line that draws them (S752),
  /// oldest first.
  List<UnseenSend> unseenOf(int chatId) => _unseen[chatId] ?? const [];

  /// Those of [unseenOf] chat [chatId] whose own line may come yet, late
  /// ([UnseenSend.after]), oldest first.
  List<UnseenSend> awaitingLine(int chatId) => [
    for (final it in unseenOf(chatId))
      if (it.after != null) it,
  ];

  /// The chats with a send that awaits its line ([awaitingLine]).
  List<int> get chatsAwaitingLine => [
    for (final chatId in _unseen.keys)
      if (awaitingLine(chatId).isNotEmpty) chatId,
  ];

  /// Chat [chatId]'s [sends] that stand with no line of theirs (S752) await
  /// none any more, as a line of a later message shows none comes: from now
  /// here, then on their records, so a restart awaits none either.
  Future<void> lineless(int chatId, Set<String> sends) async {
    final stand = _unseen[chatId] ?? const <UnseenSend>[];
    for (final (index, it) in stand.indexed) {
      if (!sends.contains(it.sendId)) continue;
      stand[index] = (
        sendId: it.sendId,
        at: it.at,
        text: it.text,
        after: null,
      );
    }
    await withSession(
      (session) => SentMessage.db.updateWhere(
        session,
        columnValues: (t) => [t.unseenAfter(null)],
        where: (t) => t.sendId.inSet(sends),
        noReturn: true,
      ),
    );
  }

  /// Whether chat item [item] is a send's own line, or stands for one.
  bool isSends(String item) => _sendOfItem.containsKey(item);

  /// Lets go of chat [chatId]'s, as it's deleted.
  void forget(int chatId) => _unseen.remove(chatId);

  /// Lets go of what waits on it: a chat a start would type again types
  /// nothing more.
  Future<void> close() async {
    _stopping = true;
    await Future.wait(List.of(_stopWrites));
    leaveUnsent();
    await _retypes.close();
    await _typings.close();
  }
}

/// A send that went in [at] with no line in its agent's transcript that draws
/// it (S752; [SentMessage.unseenAt]): its [sendId], its [text] as it was typed,
/// and the place its line may come [after] yet, late, as on a slow disk; null
/// once none can ([SentMessage.unseenAfter]).
typedef UnseenSend = ({
  String sendId,
  DateTime at,
  String text,
  TranscriptPlace? after,
});

/// What a message of yours gives its agent, as the server saved it once
/// it took it (S307; [SentMessage.given]): your words as you wrote them,
/// what the server put ahead of them and after them ([before], [after];
/// S409), its [chips], in your words, and the paths of its [images] saved
/// in the chat's folder.
final class SendGiven {
  const SendGiven({
    required this.text,
    this.before = '',
    this.after = '',
    this.chips = const [],
    this.images = const [],
  });

  final String text;

  /// What the server put ahead of [text], never your words, as a thread's
  /// tag: none for one saved before S409, whose [text] held it.
  final String before;

  /// What the server added after [text], never your words, as a
  /// thread's sends add the words it's on: none for one saved before S409.
  final String after;
  final List<MessageChip> chips;
  final List<String> images;

  Map<String, Object?> toJson() => {
    'text': text,
    if (before.isNotEmpty) 'before': before,
    if (after.isNotEmpty) 'after': after,
    if (chips.isNotEmpty) 'chips': [for (final chip in chips) chip.toJson()],
    if (images.isNotEmpty) 'images': images,
  };

  /// What [row] saved; null for none, or one that can't be read.
  static SendGiven? of(SentMessage row) {
    final given = row.given;
    if (given == null) return null;
    try {
      final json = (jsonDecode(given) as Map).cast<String, Object?>();
      return SendGiven(
        text: json['text']! as String,
        before: json['before'] as String? ?? '',
        after: json['after'] as String? ?? '',
        chips: [
          for (final chip in (json['chips'] as List?) ?? const <Object?>[])
            MessageChip.fromJson((chip! as Map).cast()),
        ],
        images: [...?(json['images'] as List?)?.cast<String>()],
      );
    } on Object {
      return null;
    }
  }
}

/// A write in a transaction under way, [tx] of [db].
typedef WriteWithin = Future<void> Function(Session db, Transaction tx);

/// One send of a message of yours, as far as the server can tell whether
/// it reached its agent (S301; [SendOnce]).
final class SendAttempt {
  SendAttempt({
    this.sendId,
    this.given,
    this.leftInBox = false,
    this._save,
    this._stopping,
  });

  /// The id the app sent it with; null for none.
  final String? sendId;

  /// What the send of its id before gave its agent, as it was saved; null
  /// for none.
  final SendGiven? given;

  /// The number of its chat's draft as it's taken, which it empties (S802;
  /// [SentMessage.draftVersion]); null for one that empties none.
  int? fromDraft;

  /// Whether the send of its id before was left in its agent's box (S335;
  /// [SendOnce.leftInBox]): this one, its Send again, presses Enter alone
  /// while the box still holds it.
  final bool leftInBox;

  /// What saves it ([save]), in a transaction of [db]'s when given; and
  /// whether the server stops.
  final Future<void> Function(SendGiven given, {Session? db, Transaction? tx})?
  _save;
  final bool Function()? _stopping;

  /// What the server writes as it takes this send, before it goes (S600):
  /// a thread's rows, as your words in it are its last from here. It runs
  /// once nothing but its agent's move or hc can refuse the send, and
  /// writes the send's own record, passed to it, in its transaction, so a
  /// start finds both or neither: none for a send with no id, which keeps
  /// no record.
  Future<void> Function(WriteWithin? record)? taking;

  /// Whether [save] saved it.
  var _saved = false;

  /// Saves [given], what it gives its agent, once the server took it
  /// (S307): before it goes, so a start types it again when its server
  /// stopped first; with what the server writes as it takes it ([taking]).
  /// Nothing for a send with no id and none of that.
  Future<void> save(SendGiven given) async {
    final save = _save;
    if (taking case final taking?) {
      await taking(
        save == null ? null : (db, tx) => save(given, db: db, tx: tx),
      );
    } else {
      await save?.call(given);
    }
    _saved = save != null;
  }

  /// Whether the server's stop broke it off once it was saved, before hc
  /// may have typed it, and with no answer from hc: the next start types
  /// it again, from what it saved ([SendOnce.unsent]), so what it gave
  /// stays, its images and the thread it opened again alike.
  bool get typesAgain =>
      _saved && !mayHaveGone && !refusedByHc && (_stopping?.call() ?? false);

  /// Whether it went nowhere, and goes nowhere later: hc refused it, even
  /// as the server stops (the coordinator's ruling on round 3), or the ask
  /// never left the server, and no start types it again ([typesAgain]).
  /// What it changed goes back.
  bool get wentNowhere => !mayHaveGone && !typesAgain;

  /// Whether hc may have typed it: true from the moment the server asks hc
  /// to, until hc refuses it or the ask never left the server. A send that
  /// fails with this false went nowhere.
  bool mayHaveGone = false;

  /// Whether hc answered it with a refusal: a fate final whatever the
  /// server does next.
  bool refusedByHc = false;
}
