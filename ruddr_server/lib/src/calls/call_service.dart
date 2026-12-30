import 'dart:async';

import 'package:ruddr_client/call_words.dart' as words;
import 'package:ruddr_client/interruption_words.dart' as said;
import 'package:ruddr_client/message_words.dart' show ChatNames;
import 'package:serverpod/serverpod.dart'
    show ColumnOrderingOperations, ColumnSelections;

import '../agents/agent_machine.dart' show ForYouKind;
import '../agents/agent_programs.dart' show programOf;
import '../agents/agent_service.dart';
import '../agents/agent_views.dart' show noStatusWords;
import '../chats/chat_list.dart';
import '../decisions/decision_service.dart';
import '../generated/protocol.dart';
import '../projects/project_service.dart';
import '../server_clock.dart';
import '../team/member_asks.dart';
import '../threads/thread_service.dart';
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

/// How long an app has to say it showed a toast, before it goes on to where
/// you are without it (S834): its line may have gone with nothing said, as a
/// phone's in a tunnel.
const confirmsWithin = Duration(seconds: 10);

/// How long a start waits for the apps to come back before it calls (S834):
/// each opens its streams again within 4 s of the server listening (SPEC
/// §12.4), and says where it is.
const comesBackWithin = Duration(seconds: 6);

/// How long after [tries] in a row that couldn't leave a push goes again
/// (S834): 15 s, doubling to a minute, where it stays.
Duration pushesAgainAfter(int tries) =>
    Duration(seconds: tries >= 2 ? 60 : 15 << tries);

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
///   with none, or a progress note alone, calls nothing. One that answered
///   in a side thread names it, and says its words there (S834).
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
/// A call is owed until a device has shown it (S834; [_Owed]), which its row
/// keeps ([Call.owed]), so that a start takes up what a stop left:
///
/// ```text
/// made ─▶ owed ─▶ in front: a toast ─▶ an app says it showed it ─▶ shown
///          ▲          │ none does within [confirmsWithin]
///          │          ▼
///          │      goes where you are, without those
///          │          │
///          │      behind: a push ─▶ it left ───────────────────▶ shown
///          │          │ it couldn't: no way to the cloud, Google busy
///          └──────────┘ again, as [pushesAgain] says
/// ```
///
/// One that no device got, the desktop away and no phone to push to, is owed
/// still: it goes again as an app that can show it says where it is.
///
/// It's owed no more, and goes nowhere, once what it's about waits for you
/// no more ([_stillWaits]). A start holds its calls for [comesBack], for the
/// apps to say where they are again. An app from before S834 tells nothing
/// of what it shows, and what it's sent counts as shown, as it did.
///
/// One an app showed to nobody comes back (S838), as its place says once
/// you've left with no key, click or touch since ([AppPlace.unseen]), while
/// what it's about still waits for you: a question, a check, a reply, an
/// Allow? or a stop, never a turn that only finished. A desktop's is owed
/// again, and goes where you are then, as one made then would ([_passOn]),
/// unless another app has it, or a phone does or did. A phone's stands there
/// as its own silent notification, and rings nowhere: its gone goes there as
/// to one its push reached ([_standsOn]).
///
/// A pushed call's gone (S112) goes to each device its push reached once
/// nothing it stands for waits for you (S874), wherever that happened, as
/// Needs you drops it: its decision or check settled, withdrawn, or
/// waiting on its agent with your answer or note; a reply's read too; its
/// Allow? answered or gone; its stop over; its finished turn's chat seen
/// since it called. Its row keeps those devices until then ([Call.pushedTo]),
/// so a restart in between still tells them. A call never pushed sends
/// none. By the same rule, an app hears on its stream which of the calls it
/// asks about have gone (A643; [AppPlace.asks]): its notifications, and what
/// it showed with nobody there. It hears at once of those gone before it
/// asked, as after a restart or a drop of either, and then of each as it
/// goes.
final class CallService {
  CallService({
    required this.withSession,
    required this.agents,
    required this.list,
    required this.decisions,
    required this.transcripts,
    this.projects,
    this.asks,
    this.threads,
    this.push,
    this.gone,
    this.phonesOf,
    this.fresh = const Duration(seconds: 90),
    this.comesBack = comesBackWithin,
    this.pushesAgain = pushesAgainAfter,
    DateTime Function()? now,
    Timer Function(Duration after, void Function() then)? timer,
    void Function(String message)? log,
  }) : _now = now ?? serverNow,
       _timer = timer ?? Timer.new,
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

  /// The chats' side threads, which say whose answer a turn's was, and its
  /// words there (S834); without them, each is its chat's.
  final ThreadService? threads;

  /// Pushes a call, by its row's id, to the phones ([FcmSender.push]) with
  /// its words and the day they name, but to those of the ids in `but`, which
  /// it reached already; what came of it. None without it.
  final Future<Pushed> Function(
    int call,
    PushData data,
    PushWords? words, {
    SaidDay? day,
    Set<int> but,
  })?
  push;

  /// Tells the devices of the ids given, those a call's push reached, that
  /// it's gone ([FcmSender.gone]); none without it.
  final Future<void> Function(int call, PushData data, List<int> reached)? gone;

  /// The ids of the devices that the paired app of the id given registered to
  /// be pushed to, whose gones reach it (S838); none without it.
  final Future<List<int>> Function(int app)? phonesOf;

  /// How long an app's place stands after it sent it.
  final Duration fresh;

  /// How long a start holds its calls for the apps to come back.
  final Duration comesBack;

  /// How long after so many tries in a row that couldn't leave a push goes
  /// again.
  final Duration Function(int tries) pushesAgain;

  final DateTime Function() _now;
  final Timer Function(Duration after, void Function() then) _timer;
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
  final _told = <int, ({DateTime at, bool failed, bool earlier})>{};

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

  /// The calls that went out as another, by that one's id, in the order they
  /// were made (S874; [Call.sentAs]).
  final _sentAs = <int, List<Call>>{};

  /// The calls pushed whose gone hasn't gone, by id (S112): those whose
  /// rows keep the devices their pushes reached, and those being pushed.
  final _pushed = <int, Call>{};

  /// The calls no device has shown yet, by id, in the order they were made
  /// (S834).
  final _owed = <int, _Owed>{};

  /// Those whose push couldn't leave, the oldest first.
  final _unsent = <_Owed>[];

  /// The calls a phone showed, or that stand there silently, by id, since the
  /// server started (S838): none of them rings there after.
  final _onPhones = <int>{};

  /// Runs out as the next of [_unsent] goes again, after [_tries] in a row
  /// that couldn't leave.
  Timer? _again;
  var _tries = 0;

  /// Whether the apps had their time to come back since the start.
  var _back = false;
  Timer? _comingBack;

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
        if (call.sentAs case final sent?) (_sentAs[sent] ??= []).add(call);
        if (call.pushedTo?.isNotEmpty ?? false) _pushed[call.id!] = call;
        if (call.owed ?? false) _owed[call.id!] = _Owed(call);
      }
      _read = true;
      _awaitTheApps();
    } on Object {
      await _unfollow();
      rethrow;
    } finally {
      reading.complete();
    }
  }

  /// Has the calls that a start makes, and those a stop left owed, wait
  /// [comesBack] for the apps to say where they are (S834), and for what
  /// tells whether they still wait for you.
  void _awaitTheApps() {
    final backBy = Completer<void>();
    if (comesBack == Duration.zero) {
      _back = true;
      backBy.complete();
    } else {
      _comingBack = _timer(comesBack, backBy.complete);
    }
    unawaited(
      Future.wait([_listed.future, _decided.future, backBy.future]).then(
        (_) => _queue(() async {
          _back = true;
          for (final owed in [..._owed.values]) {
            if (!owed.went) await _goAgain(owed);
          }
          // Those a phone said stand there, or an app asked about, before
          // this told if they wait.
          _goneWhere((_) => true);
        }),
      ),
    );
  }

  /// Done once the first snapshots came, and the checks of what was read
  /// so far, and the calls, pushes and gones they made, are: what waits for
  /// its time, as a toast to be confirmed, aside.
  Future<void> get settled async {
    await Future.wait([_listed.future, _decided.future]);
    while (true) {
      final checking = _checking;
      final pushes = _pushes;
      await checking;
      await pushes;
      if (identical(checking, _checking) && identical(pushes, _pushes)) return;
    }
  }

  /// Stops following, and ends every app's stream, once the pushes and
  /// gones made go.
  Future<void> close() async {
    _closed = true;
    await _unfollow();
    await _checking;
    await _pushes;
    // After them, as a check or a push under way sets one of its own (S930);
    // what one of these brings meanwhile checks nothing ([_queue]).
    _comingBack?.cancel();
    _again?.cancel();
    for (final owed in _owed.values) {
      owed.confirming?.cancel();
    }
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
  /// older than [fresh] or whose stream has closed does. No snapshot: first,
  /// that this server hears which of them the app showed (S834), which its
  /// places tell from then on ([AppPlace.shown]). It's the paired app [app],
  /// where it's known.
  Stream<CallEvent> watch(Stream<AppPlace> places, {int? app}) {
    final controller = StreamController<CallEvent>();
    final watcher = _Watcher(controller, app);
    controller
      ..onListen = () {
        if (_closed) {
          unawaited(controller.close());
          return;
        }
        _watchers.add(watcher);
        watcher.add(
          CallEvent(kind: CallEventKind.hearsShown, tellsGone: true),
        );
        watcher.following = places.listen(
          (place) {
            final toldUnseen = watcher.place?.unseen ?? const <int>[];
            final asked = watcher.place?.asks ?? const <int>[];
            watcher
              ..place = place
              ..placedAt = _now();
            final shown = place.shown ?? const <int>[];
            final unseen = place.unseen ?? const <int>[];
            if (!watcher.onDesktop) {
              _onPhones
                ..addAll(shown)
                ..addAll(unseen);
            }
            for (final call in shown) {
              if (_owed[call] case final owed?) _shown(owed);
            }
            for (final call in unseen) {
              if (toldUnseen.contains(call)) continue;
              _queue(
                () => watcher.onDesktop
                    ? _passOn(call, watcher)
                    : _standsOn(call, watcher),
              );
            }
            final asks = place.asks ?? const <int>[];
            watcher.asked.removeWhere((id, _) => !asks.contains(id));
            for (final call in asks) {
              if (!asked.contains(call)) _queue(() => _ask(call, watcher));
            }
            _giveUngot(watcher);
          },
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

  /// Whether this start read what tells of a [type] of call: the decisions,
  /// or the rows as hc's first snapshot has them.
  bool _tellsOf(CallType type) => switch (type) {
    CallType.decision || CallType.reply => _decided.isCompleted,
    _ => _rowsRead,
  };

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
      _seenEnd[chatId] = end;
      final told = _told.remove(chatId);
      final live = told?.at.isAtSameMomentAs(end) ?? false;
      // An earlier turn's, read late (S873): your words since are the turn's
      // that goes on, so whose it was is read back.
      final earlier = live && told!.earlier;
      final readBack = first || earlier || _unsure.remove(chatId);
      if (live) _heard[chatId] = end;
      final cut = live && told!.failed;
      if (cut || (first && !live)) _unsure.add(chatId);
      // A failure's end leaves your words to the turn it cut short.
      final yours =
          !earlier && (cut ? _yours.contains(chatId) : _yours.remove(chatId));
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
            items.any(isYours)) {
      _yours.add(told.chatId);
    }
    if (told.event case TailTurnFinished(
      :final at,
      :final failed,
      :final earlier,
    )) {
      _told[told.chatId] = (at: at, failed: failed, earlier: earlier);
    }
  }

  void _onDecisions(DecisionEvent event) {
    final rows = [...?event.decisions, ?event.decision];
    for (final row in rows) {
      _decisions[row.id!] = row;
    }
    final snapshot = event.kind == DecisionEventKind.snapshot;
    final starts = snapshot && !_decided.isCompleted;
    final ids = {for (final row in rows) row.id!};
    // One after the first says what's left as a project was deleted (S837):
    // the calls of those gone go.
    if (snapshot) {
      final gone = _decisions.keys.toSet().difference(ids);
      gone.forEach(_decisions.remove);
      ids.addAll(gone);
    }
    _queue(() async {
      _goneWhere(
        (call) => _standsFor(call).any(
          (each) =>
              (each.type == CallType.decision || each.type == CallType.reply) &&
              ids.contains(each.decisionId),
        ),
      );
      await _callAll([
        for (final row in rows) ?_decisionDue(row.id!),
        // At each start, what a reply left that may not have called.
        if (starts)
          for (final row in rows)
            for (final entry in await decisions.entriesOf(row.id!))
              ?_replyDue(row.id!, entry),
      ]);
    });
    if (starts) _decided.complete();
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
        (call) => row == null
            // Of a chat deleted, all that's about it (A643).
            ? _standsFor(call).any((each) => _chatOf(each) == chatId)
            : call.chatId == chatId &&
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

  /// Why [row]'s agent stopped, as a member's line says it, and, from a
  /// capital, a stop's call to you (S834).
  Future<String> _stopWords(ChatListRow row) async {
    // What Ruddr tried to resume for so long, then left to you (S146), as its
    // card says it.
    if (row.interruption case Interruption(
      :final cause,
      :final since,
      :final asleepMs,
      :final model,
      waitsForYouSince: final until?,
    )) {
      return said.gaveUpWords(
        switch (cause) {
          InterruptionCause.connection => said.InterruptionCause.connection,
          InterruptionCause.capacity => said.InterruptionCause.capacity,
          InterruptionCause.usageLimit => said.InterruptionCause.usageLimit,
          InterruptionCause.login => said.InterruptionCause.login,
          InterruptionCause.restart => said.InterruptionCause.restart,
          InterruptionCause.notInPlan => said.InterruptionCause.notInPlan,
          InterruptionCause.unknown || null => said.InterruptionCause.other,
        },
        agent: programOf(row.agentKind)?.name ?? row.agentKind.name,
        model: model,
        // The time the computer slept isn't time it was tried (S866).
        since: since?.add(Duration(milliseconds: asleepMs ?? 0)),
        until: until,
      );
    }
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
    ), thread: await threads?.answeredIn(chatId, place));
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
  /// start: its row first, then where it goes. A turn's answer in a side
  /// thread names that [thread] (S834).
  Future<void> _call(CallItem item, {int? thread}) async {
    if (await _keep(item, thread: thread) case final row?) await _send(row);
  }

  /// Makes the calls of [items], due in one check, as [_call] does, but
  /// those of one page's questions, and of replies on them (S52): each
  /// keeps its own row, and they go out as one call, naming the earliest
  /// opened, which stands until none of them waits (S874; [_standsFor]). A
  /// reply's call stands for its decision's own, due with it, as at a start
  /// after both came (S76).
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
      group.sort((a, b) {
        final byDecision = a.decisionId!.compareTo(b.decisionId!);
        if (byDecision != 0) return byDecision;
        // A question before a reply on it.
        return (a.type == CallType.decision ? 0 : 1).compareTo(
          b.type == CallType.decision ? 0 : 1,
        );
      });
      Call? sent;
      for (final item in group) {
        // The one that goes out is owed, and stands for the rest (S834).
        final kept = await _keep(item, sentAs: sent?.id);
        sent ??= kept;
      }
      if (sent != null) await _send(sent);
    }
  }

  /// Keeps [item]'s call row unless it was made, or came before the first
  /// start; returns the row, or null for none. Its event for you is
  /// written first, at [CallItem.at], however its call shows after
  /// (S211). It's owed from then until a device has shown it (S834), unless
  /// it went out as another, [sentAs] by its id, which stands for it (S874).
  Future<Call?> _keep(CallItem item, {int? sentAs, int? thread}) async {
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
            owed: sentAs == null ? true : null,
            threadId: thread,
            sentAs: sentAs,
          ),
        ),
      );
    } on Object catch (error) {
      _log(
        'could not keep chat ${item.chatId}\'s ${item.type.name} call: $error',
      );
      return null;
    }
    if (sentAs != null) (_sentAs[sentAs] ??= []).add(row);
    return row;
  }

  /// Sends [row]'s call where you are; as the server starts, once the apps
  /// had their time to come back (S834).
  Future<void> _send(Call row) async {
    final owed = _owed[row.id!] = _Owed(row);
    if (_back) await _go(owed);
  }

  /// Sends [owed] again, where you are now, unless a device has shown it, or
  /// what it's about waits for you no more. Whether it's being pushed.
  Future<bool> _goAgain(_Owed owed) async {
    if (!identical(_owed[owed.row.id], owed)) return false;
    if (_stillWaits(owed.row) != false) return _go(owed);
    _shown(owed);
    return false;
  }

  /// Passes call [id] on, which desktop [left] showed to nobody, as it says
  /// now that you've left its PC (S838): owed again, it goes where you are, as
  /// one made now would. None for one that's owed still, that another app
  /// has, that a phone rang for or showed, or whose item waits for you no
  /// more.
  Future<void> _passOn(int id, _Watcher left) async {
    if (_owed.containsKey(id) || _onPhones.contains(id)) return;
    final now = _now();
    final held = _watchers.any(
      (watcher) =>
          !identical(watcher, left) &&
          watcher.stands(now, fresh) &&
          (watcher.place?.shown?.contains(id) ?? false),
    );
    if (held) return;
    final row = await _rowOf(id);
    if (row == null || !_comesBackFor(row.type)) return;
    if (row.pushedTo?.isNotEmpty ?? false) return;
    // Before the apps are back from a start, what tells whether it still
    // waits may not be read: it goes then, if it does ([_awaitTheApps]).
    if (_back && _stillWaits(row) == false) return;
    final again = row.copyWith(owed: true);
    final owed = _owed[id] = _Owed(again);
    _inTurn(
      'keep that a call is owed again',
      () => _update(again, columns: (t) => [t.owed]),
    );
    if (_back) await _go(owed);
  }

  /// Keeps that call [id] stands as the silent notification of [phone], whose
  /// app showed it to nobody (S838): shown, and gone from there as from a
  /// phone its push reached, once its item waits for you no more.
  Future<void> _standsOn(int id, _Watcher phone) async {
    if (_owed[id] case final owed?) _shown(owed);
    final app = phone.app;
    final devices = app == null ? null : await phonesOf?.call(app);
    if (devices == null || devices.isEmpty) return;
    _inTurn('keep the phone a call stands on', () async {
      final row = await _rowOf(id);
      if (row == null || !_comesBackFor(row.type)) return;
      final kept = row.copyWith(
        pushedTo: {...?row.pushedTo, ...devices}.toList(),
      );
      await _update(kept, columns: (t) => [t.pushedTo]);
      _pushed[id] = kept;
      if (_back) _goneWhere((call) => call.id == id);
    });
  }

  /// Takes up that [app] asks about call [id] (A643): it's told at once that
  /// it has gone, where it has, as soon as this start read what tells; else as
  /// it goes ([_goneWhere]). It hears nothing of one this server doesn't know.
  Future<void> _ask(int id, _Watcher app) async {
    final row = await _rowOf(id);
    if (row == null || !(app.place?.asks?.contains(id) ?? false)) return;
    app.asked[id] = row;
    if (_tellsOf(row.type)) _goneWhere((call) => call.id == id);
  }

  /// Whether a call of [type] that an app showed to nobody comes back (S838):
  /// one that waits for you, where a turn that finished only tells you.
  static bool _comesBackFor(CallType type) => switch (type) {
    CallType.decision ||
    CallType.reply ||
    CallType.approval ||
    CallType.stopped => true,
    CallType.finished ||
    CallType.review ||
    CallType.github ||
    CallType.disk ||
    CallType.unknown => false,
  };

  Future<Call?> _rowOf(int id) =>
      withSession((session) => Call.db.findById(session, id));

  /// Whether an app at [place] shows [call] of itself: one of its threads
  /// stands there ([AppPlace.reads]; A674), or, for one that doesn't tell,
  /// its chat does.
  bool _reads(AppPlace place, Call call) => switch (place.reads) {
    final reads? =>
      words
          .threadsOfCall(
            chat: call.chatId,
            thread: call.threadId,
            decisions: [
              for (final each in _standsFor(call)) ?each.decisionId,
            ],
          )
          .any(reads.contains),
    null => place.chatId == call.chatId,
  };

  /// Sends [owed] where it goes, decided once for all the apps, but those
  /// that said nothing of its toast. Whether it's being pushed.
  Future<bool> _go(_Owed owed) async {
    owed.went = true;
    final row = owed.row;
    final now = _now();
    final front = [
      for (final watcher in _watchers)
        if (!owed.silent.contains(watcher) && watcher.inFront(now, fresh))
          watcher,
    ];
    final reading = [
      for (final watcher in front)
        if (_reads(watcher.place!, row)) watcher,
    ];
    if (front.isNotEmpty) {
      final told = reading.isEmpty ? front : reading;
      // One that doesn't tell what it shows, or whose notification of it
      // stands, has it.
      final has = told.any(
        (watcher) => !watcher.tellsShown || owed.notified.contains(watcher),
      );
      // One in front on its chat shows nothing: it says it has it.
      if (reading.isEmpty || !has) {
        final event = CallEvent(
          kind: CallEventKind.call,
          call: await _viewOf(row, CallShow.toast),
        );
        for (final watcher in told) {
          if (!owed.notified.contains(watcher)) watcher.add(event);
        }
      }
      if (has) {
        _shown(owed);
        return false;
      }
      owed.silent.addAll(told);
      owed.confirming = _timer(
        confirmsWithin,
        () => _queue(() => _goAgain(owed)),
      );
      return false;
    }
    final view = await _viewOf(row, CallShow.notification);
    final event = CallEvent(kind: CallEventKind.call, call: view);
    for (final watcher in _watchers) {
      // A phone's push stands for it.
      if (watcher.onDesktop && owed.notified.add(watcher)) watcher.add(event);
    }
    final push = this.push;
    if (push == null) {
      _went(owed);
      return false;
    }
    _pushed[row.id!] = row;
    _inTurn('push', () => _push(owed, push, view));
    return true;
  }

  /// Pushes [owed] with the words of its [view], in its turn, and keeps the
  /// devices it reached: owed still where it couldn't leave, and going again (S834).
  Future<void> _push(
    _Owed owed,
    Future<Pushed> Function(
      int,
      PushData,
      PushWords?, {
      SaidDay? day,
      Set<int> but,
    })
    push,
    CallView view,
  ) async {
    final id = owed.row.id!;
    // An app said it showed it meanwhile.
    if (!identical(_owed[id], owed)) return;
    final (:reached, owed: unsent) = await push(
      id,
      // What its words name, which its tap opens.
      (
        type: view.type,
        chatId: view.chatId,
        decisionId: view.decisionId,
        approvalId: view.approvalId,
        threadId: view.threadId,
      ),
      _wordsOf(view),
      day: view.titleDay,
      but: owed.reached,
    );
    owed.reached.addAll(reached);
    if (owed.reached.isEmpty && !unsent) _pushed.remove(id);
    if (reached.isNotEmpty) {
      await _update(
        owed.row.copyWith(pushedTo: [...owed.reached]),
        columns: (t) => [t.pushedTo],
      );
    }
    if (unsent) {
      // One an app showed while it went isn't.
      if (identical(_owed[id], owed)) {
        _unsent
          ..add(owed)
          ..sort((a, b) => a.row.id!.compareTo(b.row.id!));
      }
      if (_unsent.isNotEmpty) {
        _again ??= _timer(pushesAgain(_tries++), () {
          _again = null;
          _queue(_pushAgain);
        });
      }
      return;
    }
    _went(owed);
    // The way is back: those that couldn't leave go now.
    _tries = 0;
    if (_unsent.isNotEmpty) _queue(_pushAgain);
  }

  /// Sends the first of those whose push couldn't leave that still waits for
  /// you: the rest follow as it leaves ([_push]).
  Future<void> _pushAgain() async {
    while (_unsent.isNotEmpty) {
      if (await _goAgain(_unsent.removeAt(0))) return;
    }
  }

  /// [owed] went to each phone and each desktop there: shown, unless none got
  /// it, with no phone to push to and no desktop there.
  void _went(_Owed owed) {
    final now = _now();
    final got =
        owed.reached.isNotEmpty ||
        owed.notified.any(
          (watcher) =>
              _watchers.contains(watcher) && watcher.stands(now, fresh),
        );
    if (got) return _shown(owed);
    owed.ungot = true;
  }

  /// Sends those no device got where you are now, the oldest first, as
  /// [watcher], which can show them, says where it is: a desktop, or an app in
  /// front.
  void _giveUngot(_Watcher watcher) {
    if (!watcher.onDesktop && !watcher.inFront(_now(), fresh)) return;
    for (final owed in _owed.values) {
      if (!owed.ungot ||
          (!watcher.onDesktop && owed.silent.contains(watcher))) {
        continue;
      }
      owed.ungot = false;
      _queue(() => _goAgain(owed));
    }
  }

  /// [owed] is owed no more: a device has shown it, or it waits for you no
  /// more.
  void _shown(_Owed owed) {
    final id = owed.row.id!;
    if (!identical(_owed[id], owed)) return;
    _owed.remove(id);
    _unsent.remove(owed);
    owed.confirming?.cancel();
    _inTurn(
      'keep that a call was shown',
      () => _update(owed.row.copyWith(owed: null), columns: (t) => [t.owed]),
    );
  }

  Future<void> _update(
    Call row, {
    required ColumnSelections<CallTable> columns,
  }) => withSession(
    (session) => Call.db.updateRow(session, row, columns: columns),
  );

  /// Tells the devices each pushed call [of] picks reached that it's gone,
  /// and the apps that ask about it (A643), once what it's about no longer
  /// waits for you ([_stillWaits]): each once, after its push.
  void _goneWhere(bool Function(Call call) of) {
    for (final call in _pushed.values.where(of).toList()) {
      if (_stillWaits(call) != false) continue;
      _pushed.remove(call.id);
      _inTurn('tell a ${call.type.name} call gone', () => _tellGone(call));
    }
    for (final watcher in _watchers) {
      watcher.tellGone([
        for (final MapEntry(key: id, value: call) in watcher.asked.entries)
          if (of(call) && _stillWaits(call) == false) id,
      ]);
    }
  }

  /// What [call], as it went out, stands for (S874): its own item, then each
  /// that went out as it, its page's other questions due with it.
  List<Call> _standsFor(Call call) => [call, ...?_sentAs[call.id]];

  /// Whether anything [call] stands for still waits for you ([_waits]): what
  /// every way of taking it down asks, a phone's gone as an app's. Null while
  /// nothing that waits is known, and nothing tells of one.
  bool? _stillWaits(Call call) {
    final waits = {for (final each in _standsFor(call)) _waits(each)};
    return waits.contains(true)
        ? true
        : waits.contains(null)
        ? null
        : false;
  }

  /// What [call] names as it goes out (S874): the first that waits of those it
  /// stands for, its own item once none does.
  Call _namedBy(Call call) => _standsFor(
    call,
  ).firstWhere((each) => _waits(each) ?? false, orElse: () => call);

  /// The chat what [call] itself is about is in now: its decision's own,
  /// which another chat that opens its page takes with it (S52), else the one
  /// that called.
  int _chatOf(Call call) => _decisions[call.decisionId]?.chatId ?? call.chatId;

  /// Whether what [call] itself is about still waits for you, as
  /// Needs you or Not blocking would list it: its decision open and on
  /// you, a reply's unseen too; its Allow? pending; its stop the one that
  /// needs you now; its finished turn's chat not seen since it called; and
  /// its chat not deleted. Null when nothing tells, as for a review's or the
  /// inbox's.
  bool? _waits(Call call) {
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
    final row = list.rowOf(_chatOf(call));
    // Before the rows are read, none says that its chat is there.
    final deleted = _rowsRead && row == null;
    return switch (call.type) {
      CallType.decision => onYou && !deleted,
      CallType.reply => onYou && !deleted && decision.replyUnseen,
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
    final kept = await _rowOf(call.id!);
    final reached = kept?.pushedTo;
    if (kept == null || reached == null) return;
    final gone = this.gone;
    if (gone != null && reached.isNotEmpty) {
      await gone(kept.id!, _dataOf(kept), reached);
    }
    await _update(kept.copyWith(pushedTo: null), columns: (t) => [t.pushedTo]);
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

  /// What [row]'s gone carries: its type and its own item's ids, though its
  /// push named another it stands for ([_namedBy]).
  static PushData _dataOf(Call row) => (
    type: row.type,
    chatId: row.chatId,
    decisionId: row.decisionId,
    approvalId: row.approvalId,
    threadId: row.threadId,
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

  /// [row] as an app shows it, [showAs], its words read now: those of the
  /// first that waits of what it stands for ([_namedBy]), with the rest beside
  /// it.
  Future<CallView> _viewOf(Call row, CallShow? showAs) async {
    final listed = list.rowOf(row.chatId);
    final chat = agents.chat(row.chatId);
    final named = _namedBy(row);
    final decision = switch (named.decisionId) {
      final id? => _decisions[id],
      null => null,
    };
    final title = await _titleOf(named, listed, decision);
    final also = [
      for (final each in _standsFor(row))
        if (each.id != named.id)
          CallNamed(type: each.type, decisionId: each.decisionId!),
    ];
    return CallView(
      id: row.id!,
      type: named.type,
      chatId: row.chatId,
      decisionId: named.decisionId,
      also: also.isEmpty ? null : also,
      approvalId: row.approvalId,
      threadId: row.threadId,
      at: row.at,
      showAs: showAs,
      chatName: listed?.name ?? chat?.name,
      avatarSeed: listed?.avatarSeed ?? chat?.avatarSeed ?? 'chat',
      projectName: await _projectNameOf(listed?.projectId ?? chat?.projectId),
      decisionKind: decision?.kind,
      title: title,
      titleChats: _chatsNumberedIn(title),
      titleDay: decision?.day,
    );
  }

  /// [row]'s title, as its view says it ([CallView.title]): its first
  /// line, from [listed], its chat's row, or [decision].
  Future<String?> _titleOf(
    Call row,
    ChatListRow? listed,
    Decision? decision,
  ) async => _lineOf(switch (row.type) {
    CallType.decision || CallType.reply => decision?.question,
    CallType.approval => switch (listed?.pendingApprovals
        .where((approval) => approval.id == row.approvalId)
        .firstOrNull) {
      final approval? when approval.summary.isNotEmpty => approval.summary,
      final approval? => approval.tool,
      null => null,
    },
    // Its message alone once it's over, as calls.read may read it then.
    CallType.stopped => switch (listed) {
      final listed? when _stopOf(listed) != null => _fromCapital(
        await _stopWords(listed),
      ),
      _ => listed?.status?.message,
    },
    // The agent's words in the side thread it answered in (S834).
    CallType.finished when row.threadId != null => await threads?.saidIn(
      row.threadId!,
    ),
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

  static String _fromCapital(String words) =>
      '${words.substring(0, 1).toUpperCase()}${words.substring(1)}';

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

/// A call no device has shown yet (S834), and where it went.
final class _Owed {
  _Owed(this.row) : reached = {...?row.pushedTo};

  final Call row;

  /// Whether it went anywhere since the server started.
  var went = false;

  /// Whether it went and no device got it.
  var ungot = false;

  /// The apps told to toast it that haven't said they did.
  final silent = <_Watcher>{};

  /// Runs out as those had their time to say so.
  Timer? confirming;

  /// The desktops its notification went to.
  final notified = <_Watcher>{};

  /// The devices its push reached, by id.
  final Set<int> reached;
}

/// An app watching the calls, and where it said it is.
final class _Watcher {
  _Watcher(this._controller, this.app);

  final StreamController<CallEvent> _controller;

  /// The paired app it is, by its id; null for one that isn't known.
  final int? app;
  StreamSubscription<AppPlace>? following;
  AppPlace? place;
  DateTime? placedAt;

  /// The calls it asks about that haven't gone, by id (A643).
  final asked = <int, Call>{};

  /// Whether its places' stream has ended.
  var ended = false;

  /// Whether it tells which calls it has shown (S834).
  bool get tellsShown => place?.shown != null;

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

  /// Whether it's in front at [now]: its place says so, and still stands.
  bool inFront(DateTime now, Duration fresh) =>
      (place?.front ?? false) && stands(now, fresh);

  /// Whether its place still stands at [now]: sent within [fresh], its
  /// stream still open.
  bool stands(DateTime now, Duration fresh) {
    final at = placedAt;
    return !ended && at != null && now.difference(at) <= fresh;
  }

  void add(CallEvent event) {
    if (!_controller.isClosed) _controller.add(event);
  }

  /// Tells it that calls [ids], which it asked about, have gone, once.
  void tellGone(List<int> ids) {
    if (ids.isEmpty) return;
    ids.forEach(asked.remove);
    add(CallEvent(kind: CallEventKind.gone, gone: ids));
  }

  Future<void> close() async {
    await following?.cancel();
    await _controller.close();
  }
}
