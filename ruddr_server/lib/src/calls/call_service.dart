import 'dart:async';

import 'package:ruddr_client/call_words.dart' as words;
import 'package:ruddr_client/message_words.dart' show ChatNames;
import 'package:serverpod/serverpod.dart' show ColumnOrderingOperations;

import '../agents/agent_machine.dart' show ForYouKind;
import '../agents/agent_service.dart';
import '../agents/agent_views.dart' show noStatusWords;
import '../chats/chat_list.dart';
import '../decisions/decision_service.dart';
import '../generated/protocol.dart';
import '../projects/project_service.dart';
import '../server_clock.dart';
import '../team/member_asks.dart';
import '../transcripts/adapter.dart';
import '../transcripts/chat_tail.dart';
import '../transcripts/pager.dart';
import '../transcripts/transcript_place.dart';
import '../transcripts/transcript_service.dart';
import 'fcm_sender.dart';
import 'your_turn.dart';

/// What calls once (S51's rule): an item of its [type] in chat [chatId],
/// named by [item] within the type, its [moment], when it began, and [at],
/// when it came to wait on you, its event for you's time (S211). What
/// began before the server first made calls never calls.
typedef CallItem = ({
  CallType type,
  String item,
  int chatId,
  int? decisionId,
  String? approvalId,
  DateTime moment,
  DateTime at,
});

/// The calls (S51; SPEC §24): what needs you, told once per item, to the
/// apps where you are.
///
/// Each kind is a condition, checked whenever what the server reads
/// changes, and at each start: the rail's rows, and the decisions and their
/// threads. An item that meets its
/// condition and has no `call` row calls then, its row written before
/// anything goes out, so a restart catches up on what came while the
/// server was down and never calls twice; what came before the first
/// start (`call_since`) never calls.
///
/// - `approval`: an Allow? card is pending, Claude's own dialog's
///   included; its stop is the same item.
/// - A member's Allow? or stop goes to its coordinator first (S55): it
///   calls once forwarded, or at once while its coordinator isn't running,
///   with the server's reason as its forward ([asks]).
/// - `stopped`: a stop that Needs you shows on its own, each time one
///   starts: an error, no status, a block no Allow? answers (as the app's
///   rail derives it), or an exit the program made itself other than code
///   0. An end hc reports `killed` is someone's stop and never calls.
/// - `decision`: a decision that waits, or any check, once its agent waits
///   on it: its transcript marked a turn's end since it opened, or the agent
///   working no more. One that waits on
///   its agent, which you answered or wrote on meanwhile, doesn't, nor one
///   a reply already called for: one move calls you once (S76).
/// - `reply`: a reply to your note on a decision that waits (its entry
///   marked `calls`).
/// - `finished`: a turn you started or wrote into, ended with its answer
///   while none of its chat's members is at work (S211: your turn's event),
///   judged when the server reads its end; only a chat's newest end
///   counts. Your words are kept as they come in: what you send through
///   the server, and, outside a team's members, your lines as the chat's
///   tail reads them; a member's first task is its coordinator's. Its
///   answer is the agent's words after yours in that turn, as the row's
///   answeredAt reads it (S82), which an interrupt ends unanswered: a turn
///   with none, or a progress note alone, calls nothing.
///
/// Each call writes its event for you as its row is kept, whether or not
/// it rings, and wherever it shows (S211; shell.md, One event for you):
/// its chat's record keeps it, its row's news moves to it and its dot
/// reads it, so a call never comes from a row left where it stood.
///
/// Where it goes is decided once for all the apps, from the places they
/// report ([watch]): nowhere when one in front reads its chat; else, with
/// any in front, a toast on each of those alone; else a push to each phone
/// and a notification on each desktop. A place counts as in front only
/// while it's [fresh] and its stream is open.
///
/// A pushed call's gone (S112) goes to each device its push reached once
/// what it's about no longer waits for you, wherever that happened, as
/// Needs you drops it: its decision or check settled, withdrawn, or
/// waiting on its agent with your answer or note; a reply's read too; its
/// Allow? answered or gone; its stop over; its finished turn's chat seen
/// since it called. Its row keeps those devices until then ([Call.pushedTo]),
/// so a restart in between still tells them. A call never pushed sends
/// none.
final class CallService {
  CallService({
    required this.withSession,
    required this.agents,
    required this.list,
    required this.decisions,
    required this.transcripts,
    this.projects,
    this.asks,
    this.push,
    this.gone,
    this.fresh = const Duration(seconds: 90),
    DateTime Function()? now,
    void Function(String message)? log,
  }) : _now = now ?? serverNow,
       _log = log ?? ((_) {});

  final WithSession withSession;
  final AgentService agents;

  /// The rail's rows: each chat's agent, its stop, its Allow? cards, its
  /// turn's end and its members.
  final ChatList list;
  final DecisionService decisions;

  /// The chats' transcripts, which tell whose turn ended.
  final TranscriptService transcripts;

  /// The projects whose names the calls carry; none without it.
  final ProjectService? projects;

  /// The members' asks (S55), which reach their coordinators first;
  /// without it, a member's Allow? and stop call as anyone's do.
  final MemberAsks? asks;

  /// Pushes a call, by its row's id, to the phones ([FcmSender.push]) with
  /// its words, giving the ids of the devices it reached; none without it.
  final Future<List<int>> Function(int call, PushData data, PushWords? words)?
  push;

  /// Tells the devices of the ids given, those a call's push reached, that
  /// it's gone ([FcmSender.gone]); none without it.
  final Future<void> Function(int call, PushData data, List<int> reached)? gone;

  /// How long an app's place stands after it sent it.
  final Duration fresh;

  final DateTime Function() _now;
  final void Function(String message) _log;

  /// When the server first made calls.
  late DateTime _since;

  /// The items called, by [_key]: what the `call` rows hold.
  final _made = <String>{};

  /// The decisions a reply called for, by id: its call stands for theirs.
  final _replied = <int>{};

  /// The decisions' rows, by id, as their stream tells them.
  final _decisions = <int, Decision>{};

  /// Each chat's turn end seen last, as its row has it.
  final _seenEnd = <int, DateTime>{};

  /// The chats your words came into since the turn end seen last: what you
  /// sent through the server, and, outside a team's members, your lines as
  /// their tail reads them. A member's first task, the launch's, is none.
  final _yours = <int>{};

  /// Each chat's turn end its tail told last, and whether a failure gave
  /// it (S146).
  final _told = <int, ({DateTime at, bool failed})>{};

  /// Each chat's newest turn's end its tail told as it came: what it brings
  /// you comes after all you saw and heard by then (S674;
  /// AgentService.eventAt).
  final _heard = <int, DateTime>{};

  /// The chats whose last end seen may not end their turn under way: one a
  /// failure gave it, which Ruddr's resume goes on from, whoever's the turn
  /// was (team/p29 A), or one a start read and its tail didn't tell, which
  /// may be such a one. Whose the next end's turn is is read back from the
  /// transcript, past it, as a start's first end's is.
  final _unsure = <int>{};
  final _watchers = <_Watcher>{};
  final _subscriptions = <StreamSubscription<Object?>>[];
  var _checking = Future<void>.value();
  var _closed = false;

  /// The calls pushed whose gone hasn't gone, by id (S112): those whose
  /// rows keep the devices their pushes reached, and those being pushed.
  final _pushed = <int, Call>{};

  /// The pushes and the gones, one at a time in the order the checks made
  /// them, so that a gone comes after its push, and before a push of the
  /// same item after it.
  var _pushes = Future<void>.value();

  /// Whether the rows' first snapshot came, after hc's: before it, a row
  /// may not show its Allow? cards or its stop yet, so none is gone.
  var _rowsRead = false;

  /// Whether the rows' and the decisions' first snapshots came, and their
  /// checks were queued.
  final _listed = Completer<void>();
  final _decided = Completer<void>();

  /// Whether [start] read the calls made and the first start's time: no
  /// check runs before it did, nor after a start that couldn't (S343).
  var _read = false;

  /// Follows what the conditions read, then reads the calls made and
  /// keeps the first start's time: each condition is checked as its
  /// snapshot comes, once those reads are done. It follows first, as it's
  /// called (S343): a chat's tail tells what it reads as it opens, and
  /// keeps none of it for a listener that comes later, so the server opens
  /// the tails only once this has begun. A start whose reads fail follows
  /// no more, and checks nothing it heard: with no calls made read, it
  /// would make each again.
  Future<void> start() async {
    // Each check waits for the reads, which the conditions' checks need.
    final reading = Completer<void>();
    _checking = reading.future;
    _subscriptions
      ..add(decisions.watch().listen(_onDecisions))
      ..add(decisions.entries.listen(_onEntry))
      // Each change as it's made, from the rows as hc's first snapshot
      // has them, once the records heard it.
      ..add(list.changes.listen(_onRows))
      ..add(list.tailEvents.listen(_onTail))
      ..add(agents.yoursIn.listen(_yours.add));
    unawaited(
      list.watchList().first.then(_onRows, onError: (Object _) {}).whenComplete(
        () {
          if (!_listed.isCompleted) _listed.complete();
        },
      ),
    );
    try {
      _since = await withSession((session) async {
        final kept = await CallSince.db.findFirstRow(session);
        if (kept != null) return kept.at;
        final first = CallSince(at: _now().toUtc());
        return (await CallSince.db.insertRow(session, first)).at;
      });
      final made = await withSession((session) => Call.db.find(session));
      _made.addAll([for (final call in made) _key(call.type, call.item)]);
      _replied.addAll([
        for (final call in made)
          if (call.type == CallType.reply) ?call.decisionId,
      ]);
      for (final call in made) {
        if (call.pushedTo?.isNotEmpty ?? false) _pushed[call.id!] = call;
      }
      _read = true;
    } on Object {
      await _unfollow();
      rethrow;
    } finally {
      reading.complete();
    }
  }

  /// Done once the first snapshots came, and the checks of what was read
  /// so far, and the calls, pushes and gones they made, are.
  Future<void> get settled async {
    await Future.wait([_listed.future, _decided.future]);
    await _checking;
    await _pushes;
  }

  /// Stops following, and ends every app's stream, once the pushes and
  /// gones made go.
  Future<void> close() async {
    _closed = true;
    await _unfollow();
    await _checking;
    await _pushes;
    for (final watcher in _watchers.toList()) {
      await watcher.close();
    }
    _watchers.clear();
  }

  /// Where the apps watching now said they are, the latest of each; none
  /// for one that hasn't said.
  List<AppPlace> get places => [
    for (final watcher in _watchers) ?watcher.place,
  ];

  /// The calls an app gets while it watches (calls.watch), from [places],
  /// where it is: none before it sends one, which counts as behind, as one
  /// older than [fresh] or whose stream has closed does. No snapshot.
  Stream<CallEvent> watch(Stream<AppPlace> places) {
    final controller = StreamController<CallEvent>();
    final watcher = _Watcher(controller);
    controller
      ..onListen = () {
        if (_closed) {
          unawaited(controller.close());
          return;
        }
        _watchers.add(watcher);
        watcher.following = places.listen(
          (place) => watcher
            ..place = place
            ..placedAt = _now(),
          onError: (Object _) => watcher.ended = true,
          onDone: () => watcher.ended = true,
        );
      }
      ..onCancel = () async {
        _watchers.remove(watcher);
        await watcher.following?.cancel();
      };
    return controller.stream;
  }

  /// The newest call of [type] on chat [chatId], of [decisionId] or
  /// [approvalId] when its push named one (calls.read); null for none. An
  /// Android phone's Ruddr from before A576 asks it for its notification's
  /// words; one since shows those its push carries ([_wordsOf]).
  Future<CallView?> read(
    int chatId,
    CallType type, {
    int? decisionId,
    String? approvalId,
  }) async {
    final row = await withSession(
      (session) => Call.db.findFirstRow(
        session,
        where: (t) =>
            t.chatId.equals(chatId) &
            t.type.equals(type) &
            t.decisionId.equals(decisionId) &
            t.approvalId.equals(approvalId),
        orderBy: (t) => t.id.desc(),
      ),
    );
    return row == null ? null : _viewOf(row, null);
  }

  void _onRows(ChatListEvent event) {
    if (event.kind == ChatListEventKind.snapshot) {
      _rowsRead = true;
    } else if (!list.isReady) {
      // Its first rows are the list's snapshot, once the records heard
      // hc's first one (S213; AgentMachine.stopIdentityOf): a change
      // before it is in that snapshot, and acts with it.
      return;
    }
    // A chat deleted: what its pushed calls were about went with it.
    if (event.kind == ChatListEventKind.removed) {
      if (event.chatId case final chatId?) _queue(() => _checkChat(chatId));
    }
    for (final row in [...?event.rows, ?event.row]) {
      final chatId = row.chatId;
      _queue(() => _checkChat(chatId));
      // A turn's end takes the words that came before it, as it's read.
      final end = row.lastTurnEndedAt;
      if (end == null || _seenEnd[chatId] == end) continue;
      final first = !_seenEnd.containsKey(chatId);
      final readBack = first || _unsure.remove(chatId);
      _seenEnd[chatId] = end;
      final told = _told.remove(chatId);
      final live = told?.at.isAtSameMomentAs(end) ?? false;
      if (live) _heard[chatId] = end;
      final cut = live && told!.failed;
      if (cut || (first && !live)) _unsure.add(chatId);
      // A failure's end leaves your words to the turn it cut short.
      final yours = cut ? _yours.contains(chatId) : _yours.remove(chatId);
      // Read with its end, in the same change of the row (S82).
      final answered = row.answeredAt?.isAtSameMomentAs(end) ?? false;
      _queue(
        () => _judgeTurn(
          chatId,
          end,
          yours: yours,
          readBack: readBack,
          answered: answered,
          heard: live,
          place: list.endPlaceOf(chatId),
        ),
      );
    }
  }

  /// Keeps that your words came into chat [chatId], from its tail's
  /// [event], and where a failure ended its turn; a member's words are
  /// known from what you send it alone.
  void _onTail(({int chatId, TailEvent event}) told) {
    if (told.event case TailItems(:final items)
        when agents.chat(told.chatId)?.coordinatorChatId == null &&
            items.any((item) => item.kind == ChatItemKind.userText)) {
      _yours.add(told.chatId);
    }
    if (told.event case TailTurnFinished(:final at, :final failed)) {
      _told[told.chatId] = (at: at, failed: failed);
    }
  }

  void _onDecisions(DecisionEvent event) {
    final rows = [...?event.decisions, ?event.decision];
    for (final row in rows) {
      _decisions[row.id!] = row;
    }
    final snapshot = event.kind == DecisionEventKind.snapshot;
    final ids = {for (final row in rows) row.id!};
    _queue(() async {
      _goneWhere(
        (call) =>
            (call.type == CallType.decision || call.type == CallType.reply) &&
            ids.contains(call.decisionId),
      );
      await _callAll([
        for (final row in rows) ?_decisionDue(row.id!),
        // At each start, what a reply left that may not have called.
        if (snapshot)
          for (final row in rows)
            for (final entry in await decisions.entriesOf(row.id!))
              ?_replyDue(row.id!, entry),
      ]);
    });
    if (snapshot && !_decided.isCompleted) _decided.complete();
  }

  void _onEntry(({int decisionId, DecisionEntry entry}) told) => _queue(
    () => _callAll([?_replyDue(told.decisionId, told.entry)]),
  );

  /// Stops following what the conditions read, and lets [settled] go.
  Future<void> _unfollow() async {
    if (!_listed.isCompleted) _listed.complete();
    if (!_decided.isCompleted) _decided.complete();
    for (final subscription in _subscriptions) {
      await subscription.cancel();
    }
    _subscriptions.clear();
  }

  /// Runs [check] after the checks before it, one at a time, once [start]
  /// read the calls made.
  void _queue(Future<void> Function() check) {
    _checking = _checking.then((_) async {
      if (_closed || !_read) return;
      try {
        await check();
      } on Object catch (error) {
        _log('could not check the calls: $error');
      }
    });
  }

  /// Checks chat [chatId]'s Allow? cards, its stop, its decisions and its
  /// turn's end; a coordinator's, its members' asks too, which its own
  /// state sends to you while it isn't running. Its pushed calls' gones go
  /// first, before a push of the same item, as a stop's next.
  Future<void> _checkChat(int chatId) async {
    final row = list.rowOf(chatId);
    if (_rowsRead) {
      _goneWhere(
        (call) =>
            call.chatId == chatId &&
            (call.type == CallType.approval ||
                call.type == CallType.stopped ||
                call.type == CallType.finished),
      );
    }
    if (row == null) return;
    final items = <({CallItem item, String what})>[
      for (final approval in row.pendingApprovals)
        (
          item: (
            type: CallType.approval,
            item: approval.id,
            chatId: chatId,
            decisionId: null,
            approvalId: approval.id,
            moment: approval.requestedAt,
            at: approval.requestedAt,
          ),
          what: approval.summary.isEmpty
              ? approval.tool
              : '${approval.tool}: ${approval.summary}',
        ),
      if (_stopOf(row) case final stop?)
        (item: stop, what: await _stopWords(row)),
    ];
    final coordinator = row.coordinatorChatId;
    final asks = this.asks;
    if (coordinator == null || asks == null) {
      for (final (:item, what: _) in items) {
        await _call(item);
      }
    } else {
      await _checkAsks(asks, chatId, coordinator, items);
    }
    await _checkDecisionsOf(chatId);
    for (final member in row.members ?? const <TeamMember>[]) {
      _queue(() => _checkChat(member.chatId));
    }
  }

  /// Member [chatId]'s items, [items], as S55 has them: each its
  /// coordinator's, [coordinator]'s, until forwarded, and yours at once
  /// with the server's reason while the coordinator isn't running, unless
  /// its line went in. A forwarded one calls as anyone's does.
  Future<void> _checkAsks(
    MemberAsks asks,
    int chatId,
    int coordinator,
    List<({CallItem item, String what})> items,
  ) async {
    await asks.see(chatId, coordinator, [
      for (final (:item, :what) in items)
        (
          type: item.type,
          item: item.item,
          approvalId: item.approvalId,
          what: what,
        ),
    ]);
    final away = _awayReason(coordinator);
    for (final (:item, what: _) in items) {
      final ask = asks.of(item.type, item.item);
      if (ask == null) continue;
      if (ask.forward == null && ask.toldAt == null && away != null) {
        await asks.forward(ask, away);
      }
      // Forwarded, it comes to you then (S211).
      if (asks.of(item.type, item.item) case MemberAsk(
        forward: _?,
        :final forwardedAt,
      )) {
        await _call(switch (forwardedAt) {
          final forwarded? when forwarded.isAfter(item.at) => (
            type: item.type,
            item: item.item,
            chatId: item.chatId,
            decisionId: item.decisionId,
            approvalId: item.approvalId,
            moment: item.moment,
            at: forwarded.toUtc(),
          ),
          _ => item,
        });
      }
    }
  }

  /// Why coordinator [chatId] can't take its members' asks: paused or
  /// pausing, or with no live terminal; null while it runs, or rests with no
  /// process, and before hc first told its terminals.
  String? _awayReason(int chatId) {
    if (!agents.gateway.synced) return null;
    final row = list.rowOf(chatId);
    // At rest with no process, a member's ask starts it (S783).
    if (row?.asleep ?? false) return null;
    if (row != null && (row.pausedAt != null || (row.pausing ?? false))) {
      return 'Its coordinator is paused';
    }
    final agentId = row?.agentId;
    final terminal = agentId == null ? null : agents.gateway.terminals[agentId];
    if (terminal == null || !terminal.live) {
      return 'Its coordinator isn\'t running';
    }
    return null;
  }

  /// Why [row]'s agent stopped, as a member's line says it.
  Future<String> _stopWords(ChatListRow row) async {
    if (await agents.whyNotBack(row.chatId) case final why?) return why;
    final words = switch (row.stopped) {
      AgentStop.error => 'an error',
      AgentStop.exited => 'its program exited',
      AgentStop.noStatus => noStatusWords(agents.startLimit),
      _ => switch (row.status?.blockKind) {
        final kind? => 'blocked on a $kind',
        null => 'blocked',
      },
    };
    final message = row.status?.message?.trim();
    return message == null || message.isEmpty ? words : '$words: $message';
  }

  /// [row]'s stop as an item, when it's one that calls: one that needs
  /// you, each episode its own (ChatList.stopNeedingYou), from when it
  /// began, else now.
  CallItem? _stopOf(ChatListRow row) {
    if (list.stopNeedingYou(row) case (:final item, :final at)) {
      final began = at ?? _now().toUtc();
      return (
        type: CallType.stopped,
        item: '${row.chatId}:$item',
        chatId: row.chatId,
        decisionId: null,
        approvalId: null,
        moment: began,
        at: began,
      );
    }
    return null;
  }

  Future<void> _checkDecisionsOf(int chatId) => _callAll([
    for (final row in _decisions.values.toList())
      if (row.chatId == chatId) ?_decisionDue(row.id!),
  ]);

  /// Decision [decisionId]'s call once its agent waits on it, when it
  /// waits for you or is a check; null before then, while it waits on its
  /// agent, as one you answered or wrote on does, and once a reply on it
  /// called, which stands for it: one move calls you once (S76). It came
  /// to wait on you as its agent's turn ended (S211; decision/Q1 of S211:
  /// its event, the one, is then, never at its open).
  CallItem? _decisionDue(int decisionId) {
    final row = _decisions[decisionId];
    final opened = row?.openedAt;
    if (row == null || opened == null) return null;
    final open =
        row.state == DecisionState.waiting ||
        (row.kind == DecisionKind.check &&
            row.state == DecisionState.notBlocking);
    // Answered, by your answer that waits with its page's notes too
    // (S136), it waits on no one of you.
    if (!open ||
        row.waitsOn == DecisionWaitsOn.agent ||
        row.answered != null ||
        _replied.contains(decisionId)) {
      return null;
    }
    final ended = _endedSince(
      row.chatId,
      opened,
      TranscriptPlace.parse(row.openedIn),
    );
    if (ended == null) return null;
    return (
      type: CallType.decision,
      item: '$decisionId',
      chatId: row.chatId,
      decisionId: decisionId,
      approvalId: null,
      moment: opened,
      at: ended,
    );
  }

  /// The turn's end of chat [chatId]'s agent past what came [at], its
  /// transcript's mark, while its agent isn't at work now; else null. By
  /// their places in it, where the transcript was read to [place] then
  /// (S674), else, for what a server before S674 wrote, by their dates.
  DateTime? _endedSince(int chatId, DateTime at, TranscriptPlace? place) {
    final row = list.rowOf(chatId);
    if (row == null) return null;
    // A turn under way goes on, as one that ran `ruddr decision wait`: at
    // work as its machine knows it, a command left running aside (S211).
    if (agents.atWorkOf(chatId)) return null;
    // Its transcript's end marker, never hc's done or idle alone (§9.6).
    final ended = row.lastTurnEndedAt;
    if (ended == null) return null;
    final past = place == null
        ? null
        : list.endedPast(chatId, (place: place, at: at));
    if (!(past ?? !ended.isBefore(at))) return null;
    return _heard[chatId] == ended ? agents.eventAt(chatId, ended) : ended;
  }

  /// [entry] of decision [decisionId]'s thread's call, when it's a reply
  /// that calls; else null.
  CallItem? _replyDue(int decisionId, DecisionEntry entry) {
    final row = _decisions[decisionId];
    if (row == null ||
        entry.kind != DecisionEntryKind.reply ||
        entry.calls != true) {
      return null;
    }
    return (
      type: CallType.reply,
      item: '$decisionId:${entry.id}',
      chatId: row.chatId,
      decisionId: decisionId,
      approvalId: null,
      moment: entry.at,
      at: entry.at,
    );
  }

  /// Judges chat [chatId]'s newest turn end, [end], once each: it calls
  /// when it was [yours], your words having come in since the end before,
  /// it [answered] you, and none of the chat's members is at work now, as
  /// its machine knows it (S211). One its tail told as it came, [heard],
  /// came since the first start and is an event for you now, however it's
  /// dated (S674; AgentService.eventAt). The [first] end a start sees is
  /// read back for your words too. One said outside Ruddr, its line at
  /// [place], is read already, and calls nothing (S737;
  /// AgentService.saidElsewhere).
  Future<void> _judgeTurn(
    int chatId,
    DateTime end, {
    required bool yours,
    required bool readBack,
    required bool answered,
    required bool heard,
    required TranscriptPlace? place,
  }) async {
    final row = list.rowOf(chatId);
    final item = '$chatId:${end.microsecondsSinceEpoch}';
    if (row == null ||
        !answered ||
        agents.saidElsewhere(chatId, end, place: place) ||
        _made.contains(_key(CallType.finished, item)) ||
        (!heard && end.isBefore(_since))) {
      return;
    }
    final working = [
      for (final member in row.members ?? const <TeamMember>[])
        if (agents.atWorkOf(member.chatId)) member,
    ];
    if (working.isNotEmpty) return;
    if (!yours && !(readBack && await _readYoursBack(row, end))) return;
    await _call((
      type: CallType.finished,
      item: item,
      chatId: chatId,
      decisionId: null,
      approvalId: null,
      moment: heard ? _now().toUtc() : end,
      at: heard ? agents.eventAt(chatId, end) : end,
    ));
  }

  /// Whether the turn that ended at [end] in [row]'s chat was yours, read
  /// back from its transcript's end: for the first end a start sees, whose
  /// words came before it, and for the end after one that may not end its
  /// turn ([_unsure]). Never a member's, whose launch's task reads as
  /// yours.
  Future<bool> _readYoursBack(ChatListRow row, DateTime end) async {
    if (row.coordinatorChatId != null) return false;
    final files = [
      for (final transcript in await transcripts.transcriptsOf(row.chatId))
        TranscriptFile(
          key: transcript.sessionId,
          path: transcript.path,
          // Read by the agent that wrote it (S648).
          agent: transcript.writtenBy(row.agentKind),
        ),
    ];
    return yourTurnEndingAt(
      files,
      adapterFor(row.agentKind),
      end,
      adapterOf: eachOnce(adapterFor),
    );
  }

  /// Makes [item]'s call unless it was made, or came before the first
  /// start: its row first, then where it goes.
  Future<void> _call(CallItem item) async {
    if (await _keep(item) case final row?) await _send(row);
  }

  /// Makes the calls of [items], due in one check, as [_call] does, but
  /// those of one page's questions, and of replies on them (S52): each
  /// keeps its own row, and they go out as one call, naming the earliest
  /// opened. A reply's call stands for its decision's own, due with it, as
  /// at a start after both came (S76).
  Future<void> _callAll(List<CallItem> due) async {
    final replied = {
      for (final item in due)
        if (item.type == CallType.reply) item.decisionId,
    };
    final items = [
      for (final item in due)
        if (item.type != CallType.decision ||
            !replied.contains(item.decisionId))
          item,
    ];
    final byPage = <String, List<CallItem>>{};
    for (final item in items) {
      final row = switch (item.decisionId) {
        final id? => _decisions[id],
        null => null,
      };
      if (row != null && DecisionService.isOnPage(row)) {
        (byPage['${row.projectId}/${row.topic}'] ??= []).add(item);
      } else {
        await _call(item);
      }
    }
    for (final group in byPage.values) {
      final kept =
          [
            for (final item in group) ?await _keep(item),
          ]..sort((a, b) {
            final byDecision = a.decisionId!.compareTo(b.decisionId!);
            if (byDecision != 0) return byDecision;
            // A question before a reply on it.
            return (a.type == CallType.decision ? 0 : 1).compareTo(
              b.type == CallType.decision ? 0 : 1,
            );
          });
      if (kept.isNotEmpty) await _send(kept.first);
    }
  }

  /// Keeps [item]'s call row unless it was made, or came before the first
  /// start; returns the row, or null for none. Its event for you is
  /// written first, at [CallItem.at], however its call shows after
  /// (S211).
  Future<Call?> _keep(CallItem item) async {
    final key = _key(item.type, item.item);
    if (_made.contains(key) || item.moment.isBefore(_since)) return null;
    _made.add(key);
    if (_eventOf(item.type) case final kind?) {
      await agents.forYou(item.chatId, kind, item.at);
    }
    if (item.type == CallType.reply) _replied.add(item.decisionId!);
    final Call row;
    try {
      row = await withSession(
        (session) => Call.db.insertRow(
          session,
          Call(
            type: item.type,
            item: item.item,
            chatId: item.chatId,
            decisionId: item.decisionId,
            approvalId: item.approvalId,
            at: _now().toUtc(),
          ),
        ),
      );
    } on Object catch (error) {
      _log(
        'could not keep chat ${item.chatId}\'s ${item.type.name} call: $error',
      );
      return null;
    }
    return row;
  }

  /// Sends [row]'s call where it goes, decided once for all the apps.
  Future<void> _send(Call row) async {
    final now = _now();
    final front = [
      for (final watcher in _watchers)
        if (watcher.inFront(now, fresh)) watcher,
    ];
    if (front.any((watcher) => watcher.place!.chatId == row.chatId)) return;
    if (front.isNotEmpty) {
      final event = CallEvent(
        kind: CallEventKind.call,
        call: await _viewOf(row, CallShow.toast),
      );
      for (final watcher in front) {
        watcher.add(event);
      }
      return;
    }
    final view = await _viewOf(row, CallShow.notification);
    final event = CallEvent(kind: CallEventKind.call, call: view);
    for (final watcher in _watchers) {
      // A phone's push stands for it.
      if (watcher.onDesktop) watcher.add(event);
    }
    final push = this.push;
    if (push != null) {
      _pushed[row.id!] = row;
      _inTurn('push', () async {
        final reached = await push(row.id!, _dataOf(row), _wordsOf(view));
        if (reached.isEmpty) {
          _pushed.remove(row.id);
          return;
        }
        await withSession(
          (session) => Call.db.updateRow(
            session,
            row.copyWith(pushedTo: reached),
            columns: (t) => [t.pushedTo],
          ),
        );
      });
    }
  }

  /// Tells the devices each pushed call [of] picks reached that it's gone,
  /// once what it's about no longer waits for you ([_stillWaits]): each
  /// once, after its push.
  void _goneWhere(bool Function(Call call) of) {
    for (final call in _pushed.values.where(of).toList()) {
      if (_stillWaits(call) != false) continue;
      _pushed.remove(call.id);
      _inTurn('tell a ${call.type.name} call gone', () => _tellGone(call));
    }
  }

  /// Whether what pushed call [call] is about still waits for you, as
  /// Needs you or Not blocking would list it: its decision open and on
  /// you, a reply's unseen too; its Allow? pending; its stop the one that
  /// needs you now; its finished turn's chat not seen since it called.
  /// Null when nothing tells, as for a review's or the inbox's.
  bool? _stillWaits(Call call) {
    final decision = switch (call.decisionId) {
      final id? => _decisions[id],
      null => null,
    };
    final onYou =
        decision != null &&
        (decision.state == DecisionState.waiting ||
            decision.state == DecisionState.notBlocking) &&
        decision.waitsOn != DecisionWaitsOn.agent &&
        // Your answer that waits with its page's notes (S136) answered it.
        decision.answered == null;
    final row = list.rowOf(call.chatId);
    return switch (call.type) {
      CallType.decision => onYou,
      CallType.reply => onYou && decision.replyUnseen,
      CallType.approval =>
        row?.pendingApprovals.any(
              (approval) => approval.id == call.approvalId,
            ) ??
            false,
      CallType.stopped => row != null && _stopOf(row)?.item == call.item,
      CallType.finished => switch (row) {
        null => false,
        ChatListRow(:final seenAt?) => seenAt.isBefore(call.at),
        _ => true,
      },
      CallType.review ||
      CallType.github ||
      CallType.disk ||
      CallType.unknown => null,
    };
  }

  /// Sends [call]'s gone to the devices its row keeps, then forgets them.
  Future<void> _tellGone(Call call) async {
    final kept = await withSession(
      (session) => Call.db.findById(session, call.id!),
    );
    final reached = kept?.pushedTo;
    if (kept == null || reached == null) return;
    final gone = this.gone;
    if (gone != null && reached.isNotEmpty) {
      await gone(kept.id!, _dataOf(kept), reached);
    }
    await withSession(
      (session) => Call.db.updateRow(
        session,
        kept.copyWith(pushedTo: null),
        columns: (t) => [t.pushedTo],
      ),
    );
  }

  /// Runs [step] after the pushes and gones before it, logging what
  /// it could not [what].
  void _inTurn(String what, Future<void> Function() step) {
    _pushes = _pushes.then((_) async {
      try {
        await step();
      } on Object catch (error) {
        _log('could not $what: $error');
      }
    });
  }

  /// What [row]'s push, and its gone, carry: its type and ids.
  static PushData _dataOf(Call row) => (
    type: row.type,
    chatId: row.chatId,
    decisionId: row.decisionId,
    approvalId: row.approvalId,
  );

  /// What [view]'s push says of it, as a desktop's notification of it does
  /// (A386), and all the phone's shows (the app's `pushedWords`): its chat
  /// and its kind over its title, each chat its title numbers by the name
  /// the view gives it; none for a type the app doesn't know.
  static PushWords? _wordsOf(CallView view) {
    final type = switch (view.type) {
      CallType.decision => words.CallType.decision,
      CallType.finished => words.CallType.finished,
      CallType.approval => words.CallType.approval,
      CallType.stopped => words.CallType.stopped,
      CallType.reply => words.CallType.reply,
      CallType.review => words.CallType.review,
      CallType.github => words.CallType.github,
      // The disk's, of no chat, isn't one of these (DiskTroubles).
      CallType.disk || CallType.unknown => null,
    };
    if (type == null) return null;
    final decision = switch (view.decisionKind) {
      DecisionKind.one => words.DecisionKind.one,
      DecisionKind.several => words.DecisionKind.several,
      DecisionKind.check => words.DecisionKind.check,
      DecisionKind.unknown || null => null,
    };
    return (
      heading: words.headingOf(
        type,
        decision: decision,
        chatName: words.callChatNameOf(view.chatName),
      ),
      title: words.notifiedTitleOf(
        type,
        view.title,
        chats: ChatNames.byNumber(view.titleChats ?? const {}),
      ),
    );
  }

  /// [row] as an app shows it, [showAs], its words read now.
  Future<CallView> _viewOf(Call row, CallShow? showAs) async {
    final listed = list.rowOf(row.chatId);
    final chat = agents.chat(row.chatId);
    final decision = switch (row.decisionId) {
      final id? => _decisions[id],
      null => null,
    };
    final title = _titleOf(row, listed, decision);
    return CallView(
      id: row.id!,
      type: row.type,
      chatId: row.chatId,
      decisionId: row.decisionId,
      approvalId: row.approvalId,
      at: row.at,
      showAs: showAs,
      chatName: listed?.name ?? chat?.name,
      avatarSeed: listed?.avatarSeed ?? chat?.avatarSeed ?? 'chat',
      projectName: await _projectNameOf(listed?.projectId ?? chat?.projectId),
      decisionKind: decision?.kind,
      title: title,
      titleChats: _chatsNumberedIn(title),
    );
  }

  /// [row]'s title, as its view says it ([CallView.title]): its first
  /// line, from [listed], its chat's row, or [decision].
  static String? _titleOf(
    Call row,
    ChatListRow? listed,
    Decision? decision,
  ) => _lineOf(switch (row.type) {
    CallType.decision || CallType.reply => decision?.question,
    CallType.approval => switch (listed?.pendingApprovals
        .where((approval) => approval.id == row.approvalId)
        .firstOrNull) {
      final approval? when approval.summary.isNotEmpty => approval.summary,
      final approval? => approval.tool,
      null => null,
    },
    CallType.stopped => listed?.status?.message,
    // The newer of its last message and its headline, as the rail
    // shows it.
    CallType.finished => switch (listed) {
      ChatListRow(
        :final headline?,
        :final headlineAt?,
        :final latestMessageAt,
      )
          when latestMessageAt == null || headlineAt.isAfter(latestMessageAt) =>
        headline,
      _ => listed?.latestMessage,
    },
    _ => null,
  });

  /// The names of the chats [title] numbers (S376; [CallView.titleChats]):
  /// each number in it that's a listed chat's, by that number, as the rail
  /// names it ([ChatList.shownNameOf]), a member by its name in its team,
  /// null for one with no name yet, which the app names as its rail does
  /// (chatNameOf); null for none.
  Map<int, String?>? _chatsNumberedIn(String? title) {
    final named = <int, String?>{
      for (final match in _number.allMatches(title ?? ''))
        if (int.parse(match[0]!) case final number
            when list.rowOf(number) != null)
          number: list.shownNameOf(number),
    };
    return named.isEmpty ? null : named;
  }

  /// A number of a title, as long as an int keeps.
  static final _number = RegExp('[0-9]{1,15}');

  Future<String?> _projectNameOf(int? projectId) async {
    final projects = this.projects;
    if (projectId == null || projects == null) return null;
    try {
      return (await projects.list())
          .where((project) => project.id == projectId)
          .firstOrNull
          ?.name;
    } on Object catch (error) {
      _log('could not read project $projectId\'s name: $error');
      return null;
    }
  }

  /// [text]'s first line that has any, at most 200 characters, counted
  /// and cut as code points, so a cut never splits one in two halves: an
  /// emoji's lone half is no Unicode, and an iPhone opens no note that
  /// holds one (S557).
  static String? _lineOf(String? text) {
    final line = text
        ?.split('\n')
        .map((line) => line.trim())
        .where((line) => line.isNotEmpty)
        .firstOrNull;
    if (line == null) return null;
    final characters = line.runes;
    return characters.length <= 200
        ? line
        : '${String.fromCharCodes(characters.take(199))}…';
  }

  static String _key(CallType type, String item) => '${type.name} $item';

  /// The event for you a call of [type] writes (S211); none for a kind
  /// these checks never make.
  static ForYouKind? _eventOf(CallType type) => switch (type) {
    CallType.finished => ForYouKind.answer,
    CallType.approval => ForYouKind.allow,
    CallType.stopped => ForYouKind.stop,
    CallType.decision => ForYouKind.decision,
    CallType.reply => ForYouKind.reply,
    CallType.review ||
    CallType.github ||
    CallType.disk ||
    CallType.unknown => null,
  };
}

/// An app watching the calls, and where it said it is.
final class _Watcher {
  _Watcher(this._controller);

  final StreamController<CallEvent> _controller;
  StreamSubscription<AppPlace>? following;
  AppPlace? place;
  DateTime? placedAt;

  /// Whether its places' stream has ended.
  var ended = false;

  /// Whether its place is a desktop's, which shows a call's notification
  /// itself (SPEC §24): Windows, macOS or Linux. A phone's push stands for
  /// one on Android or iOS, and an app on a platform this server doesn't
  /// know gets none, as before it knew macOS, Linux and iOS (S272).
  bool get onDesktop => switch (place?.platform) {
    DevicePlatform.windows ||
    DevicePlatform.macOS ||
    DevicePlatform.linux => true,
    DevicePlatform.android ||
    DevicePlatform.iOS ||
    DevicePlatform.unknown ||
    null => false,
  };

  /// Whether it's in front at [now]: its place says so, sent within
  /// [fresh], its stream still open.
  bool inFront(DateTime now, Duration fresh) {
    final at = placedAt;
    return (place?.front ?? false) &&
        !ended &&
        at != null &&
        now.difference(at) <= fresh;
  }

  void add(CallEvent event) {
    if (!_controller.isClosed) _controller.add(event);
  }

  Future<void> close() async {
    await following?.cancel();
    await _controller.close();
  }
}
