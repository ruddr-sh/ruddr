import 'dart:async';

import 'package:ruddr_client/cli_answer.dart';

import '../agents/agent_service.dart';
import '../approvals/approval_lines.dart';
import '../decisions/decision_service.dart';
import '../decisions/held_page.dart';
import '../generated/protocol.dart';
import '../one_line.dart';
import '../reads_aside.dart' show CouldNot;
import '../refusals.dart';
import '../serial.dart';
import '../server_clock.dart';
import '../state/state_service.dart';
import '../tells_in_order.dart';
import '../threads/thread_service.dart';
import '../timing/call_times.dart';
import '../timing/call_timing.dart';
import '../timing/model_build.dart';
import '../transcripts/chat_map.dart' show MapRead;
import '../transcripts/chat_tail.dart';
import '../transcripts/entry.dart' show RunningCalls;
import '../transcripts/goal_book.dart' show GoalStand;
import '../transcripts/page_lead.dart'
    show OpenRun, RunStamper, isRuddrs, noRun, runOfLead;
import '../transcripts/transcript_service.dart';
import '../transcripts/whole_at.dart';
import 'auto_resume.dart' show heldFromLive;
import 'chat_goals.dart';
import 'chat_list.dart';
import 'chat_marks.dart';
import 'start_reads.dart';
import 'chat_streams.dart' show attentionOf, mapChange;
import 'chat_views.dart';
import 'history_expiry.dart';
import 'record_cards.dart';

/// Every listed chat as it stands (S154; chats.watchModels), for each
/// device to draw a chat in its first frame: one stream per device, of
/// every chat not archived, each chat's model first, sent as soon as its
/// turn's items are read, each other part of it after it as it's read
/// (chat-open/p1 A), then only what changes.
///
/// A model is built from the stores as they stand, never kept apart from
/// them: its turn from the turn the transcripts keep (S151), its
/// decisions, pages and state from theirs, its draft from its chat's row,
/// its map from the map kept (S119), its threads from theirs. What changes
/// is followed once for every device: the rail's tails' lines, the
/// records' lines, and one read of what moved a change, shared, its map's
/// included; each device's stream tells it what that read gives, as no
/// older than what it told. Each model a device's stream builds keeps its
/// time, with its parts', among the calls' (S342; [times]).
final class ChatModels {
  ChatModels({
    required this.agents,
    required this.list,
    required this.transcripts,
    this.decisions,
    this.threads,
    this.state,
    this.history,
    this.approvalLines,
    this.views,
    this.times,
    this.goals,
    this.screenWait = const Duration(seconds: 2),
    this.buildsAtOnce,
    this.buildPace,
    this.recordPace,
    String? marksKey,
    void Function(String message)? log,
  }) : _markKey = marksKey ?? MarkMaker.newKey(),
       _log = log ?? ((_) {});

  final AgentService agents;
  final ChatList list;
  final TranscriptService transcripts;

  /// The decisions and the pages, whose cards and lines a turn holds;
  /// without them, a model holds none.
  final DecisionService? decisions;

  /// The chats' threads; without them, a model has none.
  final ThreadService? threads;

  /// The chats' states; without it, a model's is empty.
  final StateService? state;

  /// When Claude deletes each chat's history (§9.1); without it, a model
  /// says nothing of it.
  final HistoryExpiry? history;

  /// The lines of the Allow?s that went (S31), each its chat's as it goes;
  /// without it, none.
  final ApprovalLines? approvalLines;

  /// The devices' largest views of a chat, which each chat's fill fills
  /// (A170); without them, none told is kept.
  final ChatViews? views;

  /// Where each model a device's stream builds keeps its time, with its
  /// parts' (S342; [ModelBuild]); without it, none is kept.
  final CallTimes? times;

  /// Each chat's goal and loop as they stand (S531): a model carries them
  /// as last read, a read of them begun as it's built, and each change
  /// comes as a `goal` event; without them, a model has neither.
  final ChatGoals? goals;

  /// How long a read of an agent's screen waits before it goes without.
  final Duration screenWait;

  /// How many models each device's stream builds at once,
  /// [StartReads.fewAtOnce] unless a test gives how many, and what a test's
  /// stream waits for before each is taken (S520, S715;
  /// [_Client._builds]).
  final int? buildsAtOnce;
  final Future<void> Function()? buildPace;

  /// What a test's streams' read of a decision or, with [page], of a page
  /// waits for first, given its id (S527). The services hold each record,
  /// so a read reads none of its files: it waits only for the writes given
  /// before it, the commits the server reads as it starts, or a review's
  /// first read, which a test holds through this.
  final Future<void>? Function({required bool page, required int id})?
  recordPace;

  final void Function(String message) _log;

  /// How many characters of an item's text, summary or result a model
  /// sends, a bubble's aside; `chat.item` reads the rest.
  static const cutAt = modelCutAt;

  /// What moved, as each device's stream takes it.
  final _facts = TellsInOrder<_Fact>();
  final _clients = <_Client>{};
  final _subscriptions = <StreamSubscription<Object?>>[];
  var _closed = false;

  /// How many devices' streams opened since it started, as each one's
  /// builds name their stream (S342).
  var _opened = 0;

  /// What the marks its streams give are made with (S643; [MarkMaker]): the
  /// server's own, kept with its data ([MarkMaker.keyAt]; S819), so that an
  /// app that comes back after a restart gets what changed alone; without
  /// one, its own since it started.
  final String _markKey;

  /// The digests of what it sends of what the server keeps, which the marks
  /// of every device's stream share (S820).
  final _digests = KeptDigests(sent: cut);

  /// Counts the reads that complete, so that a device's stream tells
  /// none older than what it told.
  var _seq = 0;

  /// The chats not archived, as the rows last told.
  final _listed = <int>{};

  /// The reads under way, and the one waiting behind each, by what they
  /// read.
  final _turns = <int, _Reads<({ChatTurn turn, int? serial, int told})>>{};
  final _maps = <int, _Reads<({ChatMap map, MapRead read, Duration took})>>{};
  final _screens = <int, _Reads<String?>>{};

  /// A decision's, as its card reads it, without its commits, and whole,
  /// with them, as `chat.model` and an app from before take it: apart, so
  /// that no card waits for a read of its commits (S545).
  final _decisionReads = <int, _Reads<ChatDecision?>>{};
  final _wholeReads = <int, _Reads<ChatDecision?>>{};
  final _pageReads = <int, _Reads<HeldPage?>>{};

  /// Each listed chat's history's date, followed while it's listed.
  final _expiries = <int, Future<HistoryFollow?>>{};

  /// Where each decision and page a stream holds, or that's on its way to
  /// one, last moved among the reads ([_seq]), as [_onDecision] and
  /// [_onPage] heard it, so that a record that moves as it's read reaches
  /// the device once, at its latest (chat-open/p1 A): a read of it begun
  /// before its last move leaves it to the read that move asked for
  /// ([_Told.superseded]), and one told since that move is told no more
  /// ([_Told.holdsLatest]).
  final _decisionMoved = <int, int>{};
  final _pageMoved = <int, int>{};

  /// What stamps each chat's live lines with their runs (S238), from the
  /// latest turn read, while a device holds the chat, as its pages will
  /// hold them ([_LiveRuns]).
  final _stampers = <int, _LiveRuns>{};

  /// Each chat's Allow?s pending as the fleet last told, and the block that
  /// needs you outside them; and the chat of each agent.
  final _shown = <int, Map<String, ApprovalRequest>>{};
  final _attention = <int, String?>{};
  final _chatOfAgent = <String, int>{};

  /// Follows what changes in the chats, once for every device. Call it
  /// before the rows' tails open, whose first words a device's stream waits
  /// for ([_Client._buildOnce]): each stream begins only from here on (S991).
  void start() {
    if (_following.isCompleted) return;
    _subscriptions
      ..add(list.changes.listen(_onRow))
      ..add(list.tailEvents.listen(_onTail))
      ..add(
        transcripts.newestItems.listen(
          (told) => _items(
            told.chatId,
            // A run of tries' line stands for what each try draws (S244),
            // and a limit's line for the agent's error of it (S549).
            [
              for (final item in told.event.items)
                if (!heldFromLive(
                  agents,
                  told.chatId,
                  item,
                  unasked: list.unasked(told.chatId),
                ))
                  item,
            ],
            removed: told.event.removedIds,
            pulled: told.event.pulledIds,
            told: told.told,
            ended: told.event.ended,
          ),
        ),
      )
      ..add(
        agents.liveLines.listen(
          // One put back takes the place of what it was (S934).
          (live) => _items(
            live.chatId,
            [live.line],
            removed: [?live.line.was],
            pulled: [?live.line.was],
          ),
        ),
      )
      ..addAll([
        for (final gone in [agents.heldGone, agents.linesGone])
          gone.listen(
            (gone) => _items(gone.chatId, const [], removed: [gone.id]),
          ),
      ])
      ..add(
        agents.draftChanges.listen(
          (change) => _part(change.chatId, _Kind.draft, ++_seq, change.draft),
        ),
      )
      ..add(transcripts.turnKept.listen(_onTurnKept))
      ..add(transcripts.historiesIn.listen(_mapMoved))
      ..add(agents.watchFleet().listen(_onFleet))
      ..add(list.tailMoves.listen((chatId) => _publish(_TailMoved(chatId))))
      ..add(agents.sendOnce.typings.listen(_onTyped));
    if (decisions case final decisions?) {
      _subscriptions
        ..add(
          decisions.chatLines.listen(
            (recorded) => _items(recorded.chatId, [recorded.line]),
          ),
        )
        // An issue's card goes with Undo (A688).
        ..add(
          decisions.linesGone.listen(
            (gone) => _items(gone.chatId, const [], removed: [gone.id]),
          ),
        )
        ..add(decisions.moved.listen(_onDecision))
        ..add(decisions.pages.moved.listen(_onPage))
        // The threads where its agent answered you (S356).
        ..add(
          decisions.answeredMoved.listen((chatId) {
            if (!_wanted(chatId)) return;
            _part(
              chatId,
              _Kind.answered,
              ++_seq,
              decisions.answeredIn(chatId),
            );
          }),
        );
    }
    // Its goal and loop, as each changes (S531).
    if (goals case final goals?) {
      _subscriptions.add(
        goals.moved.listen((chatId) {
          if (!_wanted(chatId)) return;
          _part(chatId, _Kind.goal, ++_seq, goals.standOf(chatId));
        }),
      );
    }
    if (threads case final threads?) {
      _subscriptions
        ..add(
          threads.chatLines.listen(
            (recorded) => _items(recorded.chatId, [recorded.line]),
          ),
        )
        // A thread taken back takes its line with it (S600).
        ..add(
          threads.linesGone.listen(
            (gone) => _items(gone.chatId, const [], removed: [gone.id]),
          ),
        )
        ..add(
          threads.moved.listen((chatId) {
            if (!_wanted(chatId)) return;
            _part(chatId, _Kind.threads, ++_seq, threads.threadsOf(chatId));
          }),
        );
    }
    if (state case final state?) {
      _subscriptions.add(
        state.changes.listen((told) {
          if (_wanted(told.chatId)) {
            _publish(_StateChange(told.chatId, told.event, told.told));
          }
        }),
      );
    }
    unawaited(
      list.ready.then((_) {
        for (final row in list.rows) {
          if (row.archivedAt == null) _listed.add(row.chatId);
        }
      }),
    );
    _following.complete();
  }

  /// Done once it follows what changes ([start]), or closed first.
  final _following = Completer<void>();

  Future<void> close() async {
    _closed = true;
    if (!_following.isCompleted) _following.complete();
    for (final client in [..._clients]) {
      client._close();
    }
    // Taken out before any is waited for: a history that comes to be followed
    // meanwhile ends itself ([_expiryOf]; S930).
    final subscriptions = [..._subscriptions];
    _subscriptions.clear();
    for (final subscription in subscriptions) {
      await subscription.cancel();
    }
    final expiries = [..._expiries.values];
    _expiries.clear();
    for (final follow in expiries) {
      await (await follow.catchError((Object _) => null))?.close();
    }
    await _facts.close();
  }

  /// Every chat not archived as it stands, then what changes, as
  /// `chats.watchModels` streams it: `listed` first, the chats the most
  /// recently active first; then each one's model, each begun in that
  /// order and told once its turn's items are read, none waiting for
  /// another chat's (S347), each part of it still on its way after it, as
  /// it's read, and a `follows` each time those on their way shrink
  /// (chat-open/p1 A); then each change of a chat, in the order it happens.
  /// The maps go last, once every chat listed as it began has its model, in
  /// the order the models went: only an open chat's scrollbar draws one,
  /// and a slow network brings the chats sooner without them (S617).
  /// No event of a chat comes before its model, and none of it after it
  /// went (`gone`). While the server starts, the stream waits for the
  /// chats' rows, and for what changes in them to be followed ([start]): a
  /// change told before then is one it reads. If the server stops first, it
  /// ends with no error, for the app to open it again.
  /// [view], the device's largest view of a chat, joins the views each
  /// chat's fill fills while the stream is open (A170; [ChatViews]).
  /// [app], the paired app whose stream it is (Pairing.appOf), takes the
  /// records of the pages of history that app reads ([historyBefore]).
  /// With [cards], it takes each decision and page as its card reads it,
  /// then what moved of it (S527; chat-open/p2 A; RecordCards), a page's
  /// settled questions left out but for those its turn or its history names
  /// ([HeldPage.counted]; S1007), else each
  /// whole, as an app from before does, each decision read so apart
  /// ([_wholeReads]; S545). A page no chat holds is on it only with
  /// [holdsNone] ([shows]).
  /// With [holds], its app takes marks ([ChatMark]; S643) and names the
  /// chats it holds already, by the mark each came with: of a chat it
  /// names, read as any other, only what isn't as the app holds it comes,
  /// `held` in its model's place when its turn, its decisions and its pages
  /// are. An app from before names nothing, and takes no mark.
  /// With [recentUnits], a coordinator's state holds its team's units of the
  /// last day alone (S924; [StateService.stateOf]).
  /// [shows] is the chat its app opens on, whose reads and model go first from
  /// the start (S840; [StartReads.opensOn]): the app tells it seen once it's
  /// drawn, as any other.
  Stream<ChatModelEvent> watch({
    ChatView? view,
    int? app,
    bool cards = false,
    bool holdsNone = false,
    List<HeldChat>? holds,
    bool recentUnits = false,
    int? shows,
  }) {
    late final StreamController<ChatModelEvent> controller;
    _Client? client;
    Object? device;
    int? showing;
    var cancelled = false;
    controller = StreamController<ChatModelEvent>(
      onListen: () async {
        // What it waits for the server before it begins, its models'
        // first part (S342).
        final opening = Stopwatch()..start();
        if (view != null) device = views?.heard(view);
        if (shows != null) {
          showing = list.startReads.show(shows, device: app);
        }
        try {
          if (!agents.isLoaded) await agents.loaded;
          await list.ready;
          await _following.future;
        } on AgentException {
          // The server stopped before it read the rows.
          if (!cancelled) await controller.close();
          return;
        } on Object catch (error, stack) {
          if (!cancelled) {
            controller.addError(error, stack);
            await controller.close();
          }
          return;
        }
        if (cancelled) return;
        if (!list.isReady || _closed) {
          await controller.close();
          return;
        }
        client =
            _Client(
              this,
              controller,
              device: ModelBuild.deviceOf(view?.form),
              stream: ++_opened,
              app: app,
              cards: cards,
              holdsNone: holdsNone,
              recentUnits: recentUnits,
              marks: holds == null
                  ? null
                  : MarkMaker(
                      key: _markKey,
                      view: view,
                      cards: cards,
                      digests: _digests,
                    ),
            )..begin(
              ready: opening.elapsed,
              holds: {
                for (final chat in holds ?? <HeldChat>[]) chat.chatId: chat,
              },
              shows: shows,
            );
      },
      onCancel: () async {
        cancelled = true;
        if (device case final device?) views?.left(device);
        // One that never began has no order of its own to let go of what it
        // showed, and leaves what another of its device's shows since.
        if (client == null && shows != null && showing != null) {
          list.startReads.hide(shows, device: app, place: showing);
        }
        await client?.end();
      },
    );
    return controller.stream;
  }

  /// The item of chat [chatId] that [wholeAt] names whole (S154): one its
  /// model or its history sent cut, read as it's opened from its line
  /// alone, as `chat.item` gives it.
  ///
  /// Throws [AgentException]: `notFound` for a chat this server doesn't
  /// have, or a line that no longer holds the item; `invalid` for a place
  /// this server didn't write, or one in another chat's transcript.
  Future<ChatItem> item(int chatId, String wholeAt) async {
    if (!agents.isLoaded) await agents.loaded;
    if (agents.chat(chatId) == null) {
      throw AgentException(
        kind: AgentErrorKind.notFound,
        message: 'no chat $chatId',
      );
    }
    final ChatItem? item;
    try {
      item = await transcripts.item(chatId, wholeAt);
    } on FormatException catch (error) {
      throw AgentException(
        kind: AgentErrorKind.invalid,
        message:
            'not where an item of chat $chatId reads whole: '
            '${error.message}',
      );
    }
    return item ??
        (throw refusal(
          AgentErrorKind.notFound,
          'chat $chatId\'s line there holds that item no longer',
          says: 'This is no longer in the chat.',
        ));
  }

  /// Chat [chatId]'s message [itemId] whole, by its item's id, as
  /// `chat.message` gives it (A626), found as a thread's start finds the
  /// one it's on ([TranscriptService.messageAt]).
  ///
  /// Throws [AgentException] `notFound` for a chat this server doesn't have,
  /// or no such message in it.
  Future<ChatItem> message(int chatId, String itemId) async {
    if (!agents.isLoaded) await agents.loaded;
    return await transcripts.message(chatId, itemId) ??
        (throw AgentException(
          kind: AgentErrorKind.notFound,
          message: 'no message $itemId in chat $chatId',
        ));
  }

  /// Chat [chatId]'s model whole, as `chat.model` gives it (S154): read
  /// as a device's stream reads one, once, for a chat the stream doesn't
  /// list, as an archived one, or hasn't brought yet (A455), and sent once
  /// every part is in, none on its way, as no stream brings them
  /// (chat-open/p1 A). Nothing of it follows, and nothing is kept for it.
  /// With [cards], each decision and page comes as its card reads it, as
  /// on a stream that names cards ([watch]), else whole.
  ///
  /// A page no chat holds is in it only with [holdsNone] ([shows]), and with
  /// [recentUnits], its state holds its team's units of the last day alone,
  /// as [watch] has them.
  ///
  /// With [messagesFirstTo], the paired app that asks, which opens the chat, its
  /// reads and its team's go before the other chats' as the server starts
  /// (S840). Where that app's stream holds the
  /// chat, it's sent once its messages are read, on its own call, which
  /// waits for nothing that the stream has sent before it (S728): every
  /// other part comes with the stream's own copy. That copy may have been
  /// read before this answer and come after it, so each such stream says,
  /// by the answer's key, when it holds all that the answer does
  /// ([_Client.catchUp]).
  ///
  /// Throws [AgentException] `notFound` for a chat this server doesn't
  /// have.
  Future<ChatModel> model(
    int chatId, {
    bool cards = false,
    bool holdsNone = false,
    bool recentUnits = false,
    int? messagesFirstTo,
  }) async {
    if (!agents.isLoaded) await agents.loaded;
    if (agents.chat(chatId) == null) {
      throw AgentException(
        kind: AgentErrorKind.notFound,
        message: 'no chat $chatId',
      );
    }
    // Its app opens it, and says so once it's drawn (S840).
    if (messagesFirstTo case final app?) {
      list.startReads.show(chatId, device: app);
    }
    if (_streamsOf(chatId, messagesFirstTo).isNotEmpty) {
      final read = await _turnOf(chatId);
      final streams = _streamsOf(chatId, messagesFirstTo);
      // With none left, as its stream dropped meanwhile, no other part would
      // come: it's read whole.
      if (streams.isNotEmpty) {
        for (final client in streams) {
          client.catchUp(chatId, read);
        }
        return _modelOf(chatId, read, _Told())
          ..follows = [
            for (final part in ChatModelPart.values)
              if (part != ChatModelPart.unknown) part,
          ]
          ..answerKey = _answerKeyOf(read);
      }
    }
    return _ModelReads(
      this,
      chatId,
      _Told(),
      forStream: false,
      recentUnits: recentUnits,
    ).whole(cards: cards, holdsNone: holdsNone);
  }

  /// The streams of [app], the paired app, that hold chat [chatId]; none for
  /// no app.
  List<_Client> _streamsOf(int chatId, int? app) => [
    for (final client in _clients)
      if (app != null && client.app == app && client.told.containsKey(chatId))
        client,
  ];

  /// The key of an answer whose messages are [read]'s ([ChatModel.answerKey]):
  /// its place among the reads.
  static String _answerKeyOf(_Seen<Object?> read) => '${read.seq}';

  /// Chat [chatId]'s model of [turn], its turn as read, its draft and the
  /// threads where its agent answered you as they stand, none of its other
  /// parts in yet, and [told] what it holds. With [held], its app holds the
  /// turn, which isn't sent, and stays as it was read.
  ChatModel _modelOf(
    int chatId,
    _Seen<({ChatTurn turn, int? serial, int told})> turn,
    _Told told, {
    bool held = false,
  }) {
    told
      ..serial = turn.value.serial
      ..top = _Told.topOf(turn.value.turn)
      ..tailUpTo = turn.value.told
      ..seqs[_Kind.turn] = turn.seq
      ..modelIds = {for (final item in turn.value.turn.items) item.id};
    final draft = agents.draftOf(chatId);
    told.seqs[_Kind.draft] = ++_seq;
    final answered = decisions?.answeredIn(chatId) ?? const <AnsweredThread>[];
    told.seqs[_Kind.answered] = ++_seq;
    // Its goal and loop as last read, read again now (S531).
    final goals = this.goals;
    final stand = goals?.standOf(chatId);
    told.seqs[_Kind.goal] = ++_seq;
    if (goals != null) unawaited(goals.readNow(chatId));
    return ChatModel(
      chatId: chatId,
      turn: held ? turn.value.turn : _sent(turn.value.turn),
      decisions: const [],
      pages: const [],
      draft: draft ?? ChatDraft(text: '', at: serverNow().toUtc(), version: 0),
      map: ChatMap(first: 0, stretches: const [], days: const []),
      state: ChatState(blocks: const [], units: const []),
      threads: const [],
      answeredThreads: answered,
      caughtUp: list.caughtUp(chatId),
      goal: stand?.goal,
      loop: stand?.loop,
    );
  }

  /// The page of chat [chatId]'s history ending at the cursor [before],
  /// above its current turn, as `chat.history` gives it (S154): its items
  /// cut as a model's are, sent as soon as they're read, and the decisions
  /// and pages its cards and lines hold, each as it stands, a page's
  /// questions among the decisions, as [_historyOf] brings them for [app],
  /// the paired app that read it, a page no chat holds among them only
  /// with [holdsNone] ([shows]). With [pieces], as long as what the
  /// thread draws of it fills the devices' view (S598;
  /// TranscriptService.page).
  ///
  /// Throws [AgentException]: `notFound` for a chat this server doesn't
  /// have, `invalid` for a cursor it didn't make.
  Future<ChatHistory> historyBefore(
    int chatId,
    String before, {
    int? app,
    bool pieces = false,
    bool holdsNone = false,
  }) async {
    if (!agents.isLoaded) await agents.loaded;
    if (agents.chat(chatId) == null) {
      throw AgentException(
        kind: AgentErrorKind.notFound,
        message: 'no chat $chatId',
      );
    }
    final ChatPage page;
    try {
      page = await transcripts.page(chatId, before: before, pieces: pieces);
    } on FormatException catch (error) {
      throw AgentException(
        kind: AgentErrorKind.invalid,
        message: 'not a page cursor of chat $chatId: ${error.message}',
      );
    }
    return _historyOf(
      chatId,
      page,
      app: app,
      before: before,
      holdsNone: holdsNone,
    );
  }

  /// The history above chat [chatId]'s turn that fills the devices' view
  /// (A170), as `chat.fill` gives it for the fill [key] names: a member's,
  /// whose model leaves it out, read now; its items cut as a model's are,
  /// with the decisions and pages they hold, as [historyBefore]'s, and the
  /// key it filled for ([ChatHistory.fillKey]). A key that isn't the one
  /// the server issues now is answered at once with none, and that key.
  /// Its records come as a history page's do, for [app], keyed by [key]
  /// (chat-open/p1 A), a page no chat holds among them only with
  /// [holdsNone] ([shows]).
  ///
  /// Throws [AgentException] `notFound` for a chat this server doesn't
  /// have.
  Future<ChatHistory> fill(
    int chatId,
    String key, {
    int? app,
    bool holdsNone = false,
  }) async {
    if (!agents.isLoaded) await agents.loaded;
    if (agents.chat(chatId) == null) {
      throw AgentException(
        kind: AgentErrorKind.notFound,
        message: 'no chat $chatId',
      );
    }
    final filled = await transcripts.fillOf(chatId, key);
    return (await _historyOf(
      chatId,
      filled.page,
      app: app,
      fillKey: key,
      holdsNone: holdsNone,
    )).copyWith(fillKey: filled.key);
  }

  /// [page] of chat [chatId] as a history sends it, its items cut, with
  /// the decisions and pages they hold, each as it stands. Sent as soon as
  /// its items are read when a stream of [app], the paired app that read
  /// it, holds the chat (chat-open/p1 A): each of its records comes after
  /// it on each such stream, as it's read, then a `follows` keyed by
  /// [before] or [fillKey], the cursor or the key its call took
  /// ([_Client.bringPage]). With none, as for a chat no stream lists, it
  /// holds them ([_recordsRead]), a page no chat holds only with
  /// [holdsNone] ([shows]).
  Future<ChatHistory> _historyOf(
    int chatId,
    ChatPage page, {
    required int? app,
    String? before,
    String? fillKey,
    bool holdsNone = false,
  }) async {
    final refs = _refsIn(page.items);
    final history = ChatHistory(
      items: [for (final item in page.items) cut(item)],
      before: page.before,
      lead: page.lead,
      decisions: const [],
      pages: const [],
      follows: const [],
    );
    if (refs.decisions.isEmpty && refs.pages.isEmpty) return history;
    final streams = _streamsOf(chatId, app);
    if (streams.isEmpty) {
      final records = await _recordsRead(refs.pages, refs.decisions);
      return history.copyWith(
        decisions: [
          for (final (_, decision) in records.decisions) ?decision.value,
        ],
        pages: [
          for (final (_, page) in records.pages)
            if (page.value case final page?
                when shows(page, holdsNone: holdsNone))
              ?page.whole,
        ],
      );
    }
    for (final client in streams) {
      client.bringPage(chatId, refs, before: before, fillKey: fillKey);
    }
    return history.copyWith(follows: const [ChatModelPart.records]);
  }

  /// Pages [pageIds] and decisions [decisionIds] as they stand, each with
  /// its read's place, and the questions of each page [asks] takes, of all
  /// of them when none is given ([HeldPage.questionsFor]): whole, for what
  /// no stream brings them to, each decision with its commits
  /// ([_wholeReads]), or with [cards], each as its card reads it
  /// ([RecordCards], [HeldPage.card]). Each is read whatever the others
  /// wait for, a page's questions once it is, and told as it's read: a page
  /// to [asks], a decision to [decided].
  Future<_Records> _recordsRead(
    Iterable<int> pageIds,
    Iterable<int> decisionIds, {
    bool Function(int pageId, HeldPage page)? asks,
    void Function(ChatDecision decision)? decided,
    bool cards = false,
  }) async {
    final decisions = <int, Future<_Seen<ChatDecision?>>>{};
    void read(Iterable<int> ids) {
      final begun = _decisionsOf({
        for (final id in ids)
          if (!decisions.containsKey(id)) id,
      }, whole: !cards);
      for (final MapEntry(key: id, value: one) in begun.entries) {
        // One that fails before it's awaited fails it there.
        decisions[id] = one.then((seen) {
          if (seen.value case final decision?) decided?.call(decision);
          return seen;
        })..ignore();
      }
    }

    read(decisionIds);
    final questions = <int, List<int>>{};
    final pages = await Future.wait([
      for (final pageId in pageIds)
        _pageOf(pageId).then((seen) {
          if (seen.value case final page?
              when asks == null || asks(pageId, page)) {
            read(questions[pageId] = page.questionsFor(cards: cards));
          }
          return (pageId, seen);
        }),
    ]);
    // In the pages' order, whichever was read first.
    final asked = {
      ...decisionIds,
      for (final (pageId, _) in pages) ...?questions[pageId],
    };
    return _Records(
      pages: pages,
      decisions: await Future.wait([
        for (final id in asked) decisions[id]!.then((seen) => (id, seen)),
      ]),
    );
  }

  /// Chat [chatId]'s map as its agent goes on, one read for all who ask at
  /// once, after the one under way (S119): what a chat's stream tells of it
  /// too.
  Future<ChatMap> readMap(int chatId) async =>
      (await _mapsOf(chatId).next()).value.map;

  /// Chat [chatId]'s map as a device opens it
  /// ([TranscriptService.mapOpens]).
  Future<_Seen<({ChatMap map, MapRead read, Duration took})>> _openedMap(
    int chatId,
  ) {
    transcripts.mapOpens(chatId);
    return _mapsOf(chatId).next();
  }

  /// Chat [chatId]'s map's reads, each with how it went (S342).
  _Reads<({ChatMap map, MapRead read, Duration took})> _mapsOf(int chatId) =>
      _maps[chatId] ??= _Reads(() => transcripts.mapRead(chatId), this);

  /// [item] as a model and a history send it (S154): any but a bubble
  /// with a text, a summary or a result over [cutAt] characters, cut to
  /// them, the whole length of the longest said, for `chat.item` to read
  /// it whole by its [ChatItem.wholeAt] as it opens; any other whole, as
  /// one no transcript's line holds, which nothing could read whole. Of a
  /// tool's output, its result's text or what a call holds of its own, only
  /// the lines the app reads go, and none without them, however short it is
  /// (S615; `cliAnswerOf`): the app draws nothing else of it.
  static ChatItem cut(ChatItem item) {
    final sent = switch (item) {
      ChatItem(kind: ChatItemKind.toolResult) => item.copyWith(
        text: item.result,
        result: null,
      ),
      ChatItem(:final result?) => item.copyWith(result: cliAnswerOf(result)),
      _ => item,
    };
    if (item.wholeAt == null || !modelCuts(item)) return sent;
    return sent.copyWith(
      text: _cutText(sent.text),
      toolSummary: _cutText(sent.toolSummary),
      result: _cutText(sent.result),
      wholeLength: longestOf(item),
    );
  }

  /// As much of [text] as [cutAt] holds, by whole characters; null for none.
  static String? _cutText(String? text) =>
      text == null ? null : startWithin(text, cutAt);

  // What each device's stream reads as it builds a model, and as its
  // chats move.

  /// A turn of the loop, before each build and each few maps (S820): what's
  /// held is read with none, so that chat after chat would be told in one
  /// go, and an ask, or an agent's line, wait for them all.
  static Future<void> _givesWay() => Future<void>.delayed(Duration.zero);

  /// [read], a model's [part], timed on [clock] when given (S342).
  static Future<T> _timed<T>(
    _BuildClock? clock,
    BuildPart part,
    Future<T> Function() read,
  ) => clock == null ? read() : clock.timed(part, read);

  /// The pages and decisions chat [chatId]'s model holds as they stand,
  /// [items] its turn's, as [told] holds them, whole: the turn's, then
  /// every other page the chat holds that its agent hasn't dropped (S166),
  /// and their questions.
  Future<_Records> _recordsOf(
    int chatId,
    _Told told,
    List<ChatItem> items, {
    required bool cards,
  }) async {
    final refs = _refsIn(items);
    told
      ..decisions.addAll(refs.decisions)
      ..pages.addAll(refs.pages);
    final held = await decisions?.pages.heldBy(chatId) ?? const <int>[];
    return _recordsRead(
      {...refs.pages, ...held},
      refs.decisions,
      asks: (pageId, page) {
        told.ownIf(chatId, pageId, page);
        if (!told.holdsPage(pageId)) return false;
        told.decisions.addAll(page.questionsFor(cards: cards));
        return true;
      },
      cards: cards,
    );
  }

  /// Chat [chatId]'s turn whole, as the transcripts keep it, then the
  /// messages queued now, as a chat's stream's resync brought them: a
  /// session coming in, its agent's own queue, and what the server holds
  /// for it (§8.5, §9.4, §21). Its items are cut as it's sent alone
  /// ([_sent]), so that one its app holds as it stands costs a comparison
  /// (S820).
  Future<_Seen<({ChatTurn turn, int? serial, int told})>> _turnOf(
    int chatId,
  ) async {
    final read = await (_turns[chatId] ??= _Reads(() async {
      final read = await transcripts.turn(chatId);
      // Its live lines take their runs' places on from it (S238): set as
      // it's read, before any line told after it, for a device's stream
      // alone: `chat.model`'s one read follows nothing.
      if (_wanted(chatId)) {
        _stampers[chatId] = _LiveRuns(read.turn);
      }
      return read;
    }, this)).next();
    final turn = read.value.turn;
    final queued = [
      ?agents.bringLine(chatId),
      ...transcripts.queuedOf(chatId),
      ...agents.heldOf(chatId),
    ];
    return _Seen((
      turn: turn.copyWith(
        items: [
          ...turn.items,
          ...(_stampers[chatId]?.take(queued) ?? queued),
        ],
      ),
      serial: read.value.serial,
      told: read.value.told,
    ), read.seq);
  }

  /// [turn], as [_turnOf] reads it, as it's sent: its items cut (S154).
  static ChatTurn _sent(ChatTurn turn) =>
      turn.copyWith(items: [for (final item in turn.items) cut(item)]);

  /// Chat [chatId]'s turn once it's kept whole (S519): as the server
  /// starts, it's kept with its newest page alone first, its pages older
  /// than that and its fill read after it.
  Future<_Seen<({ChatTurn turn, int? serial, int told})>> _wholeTurnOf(
    int chatId,
  ) async {
    await transcripts.keptWhole(chatId);
    return _turnOf(chatId);
  }

  Future<_Seen<ChatDecision?>> _decisionOf(
    int decisionId, {
    required bool whole,
  }) {
    final decisions = this.decisions;
    if (decisions == null) return Future.value(_Seen(null, ++_seq));
    return _readsOf(decisions, decisionId, whole: whole).next();
  }

  /// Decision [decisionId]'s reads, [whole] or as its card reads it
  /// ([_decisionReads]).
  _Reads<ChatDecision?> _readsOf(
    DecisionService decisions,
    int decisionId, {
    required bool whole,
  }) => (whole ? _wholeReads : _decisionReads)[decisionId] ??= _Reads(
    () => _standingOf(decisions, decisionId, whole: whole),
    this,
  );

  /// Decision [decisionId] as [decisions] hold it, once [recordPace] says:
  /// [whole], with its commits, which it waits for while they're read, else
  /// as its card reads it, without them, waiting for no read of them (S545;
  /// chat-open/p2 A).
  Future<ChatDecision?> _standingOf(
    DecisionService decisions,
    int decisionId, {
    required bool whole,
  }) async {
    await recordPace?.call(page: false, id: decisionId);
    return decisions.standing(decisionId, commits: whole);
  }

  /// Decisions [decisionIds] as they stand, by id, each read as
  /// [_decisionOf] reads one, [whole] or not, and given as it's read,
  /// whatever the others wait for (chat-open/p1 A), one read of a decision
  /// under way at a time in each (SPEC §12.5), the log saying when one is:
  /// one whose next read waits already takes it, as [_Reads.next] has it,
  /// and one whose read is under way begins once that read is done. Each is held by the decisions
  /// (S527; [DecisionService.standing]), so a read reads none of its files.
  Map<int, Future<_Seen<ChatDecision?>>> _decisionsOf(
    Iterable<int> decisionIds, {
    required bool whole,
  }) {
    final decisions = this.decisions;
    if (decisions == null) {
      return {
        for (final id in decisionIds) id: Future.value(_Seen(null, ++_seq)),
      };
    }
    final reads = {
      for (final id in decisionIds) id: _readsOf(decisions, id, whole: whole),
    };
    final busy = [
      for (final MapEntry(key: id, value: read) in reads.entries)
        if (!read.idle) id,
    ];
    if (busy.isNotEmpty) {
      _log(
        busy.length == 1
            ? 'decision ${busy.single} waits for the read of it under way'
            : 'decisions ${busy.join(', ')} wait for the reads of them under '
                  'way',
      );
    }
    return {
      for (final MapEntry(key: id, value: one) in reads.entries)
        id: one.waits
            ? one.next()
            : one.nextWith(() => _standingOf(decisions, id, whole: whole)),
    };
  }

  Future<_Seen<HeldPage?>> _pageOf(int pageId) {
    final decisions = this.decisions;
    if (decisions == null) return Future.value(_Seen(null, ++_seq));
    return (_pageReads[pageId] ??= _Reads(() async {
      await recordPace?.call(page: true, id: pageId);
      return decisions.pages.standing(pageId);
    }, this)).next();
  }

  /// Chat [chatId]'s state as its model holds it, with how many of the
  /// state's changes were told before it; with [recentUnits], its team's
  /// units of the last day alone.
  Future<({ChatState state, int told})> _stateOf(
    int chatId, {
    required bool recentUnits,
  }) async =>
      await state?.stateOf(chatId, recentUnits: recentUnits) ??
      (state: ChatState(blocks: [], units: []), told: 0);

  Future<_Seen<List<ChatThread>>> _threadsOf(int chatId) async {
    final threads = this.threads;
    if (threads == null) return _Seen(const [], ++_seq);
    await threads.ready;
    return _Seen(threads.threadsOf(chatId), ++_seq);
  }

  /// What chat [chatId]'s agent's screen shows while it blocks on what no
  /// card answers, or on Claude's own dialog; null otherwise.
  Future<_Seen<String?>> _screenOf(int chatId) {
    if (_showing(chatId) == null) return Future.value(_Seen(null, ++_seq));
    return (_screens[chatId] ??= _Reads(() async {
      // One that waited for another to end reads only if it still shows,
      // and what it read stands only while it does.
      final agent = _showing(chatId);
      if (agent == null) return null;
      try {
        final read = await agents.gateway.read(agent.id).timeout(screenWait);
        return _showing(chatId) == null ? null : read.text;
      } on Object {
        return null;
      }
    }, this)).next();
  }

  /// Chat [chatId]'s agent while its screen shows ([_screenOf]); null
  /// for none, or while it doesn't.
  AgentView? _showing(int chatId) {
    final agent = agents.agentOf(chatId);
    if (agent == null) return null;
    final shows =
        attentionOf(agent) != null ||
        agent.pendingApprovals.any(
          (approval) => approval.kind == ApprovalKind.dialog,
        );
    return shows ? agent : null;
  }

  /// When Claude starts deleting chat [chatId]'s history now, followed
  /// while it's listed; read once without following it unless [follows].
  Future<_Seen<DateTime?>> _expiryOf(int chatId, {bool follows = true}) async {
    final history = this.history;
    if (history == null) return _Seen(null, ++_seq);
    if (!follows && !_expiries.containsKey(chatId)) {
      final seq = ++_seq;
      try {
        return _Seen(await history.of(chatId), seq);
      } on Object catch (error) {
        _log.couldNot('read chat $chatId\'s history', error);
        return _Seen(null, seq);
      }
    }
    final follow = await (_expiries[chatId] ??= () async {
      try {
        final follow = await history.follow(chatId);
        if (_closed) {
          await follow.close();
          return follow;
        }
        _subscriptions.add(
          follow.moves.listen((at) => _part(chatId, _Kind.history, ++_seq, at)),
        );
        return follow;
      } on Object catch (error) {
        _log.couldNot('follow chat $chatId\'s history', error);
        return null;
      }
    }());
    return _Seen(follow?.current, ++_seq);
  }

  /// Whether decision [decisionId], [standing] as read, is of [chat]'s
  /// model: one it holds, or a new question of a page it holds, which with
  /// [cards] its page counts ([HeldPage.counted]): one settled while the app
  /// held it not comes once it's open again.
  bool _concerns(
    _Told chat,
    int decisionId,
    ChatDecision? standing, {
    required bool cards,
  }) {
    if (chat.decisions.contains(decisionId)) return true;
    final decisions = this.decisions;
    if (standing == null || decisions == null) return false;
    final asks = decisions.pages.pageAsking(standing.decision);
    return asks != null &&
        chat.holdsPage(asks) &&
        (!cards || decisions.isCounted(standing.decision));
  }

  /// Whether [page] goes to an app, as a stream, a model or a history
  /// sends it: a review no chat holds (S567; [PageHolder]) goes only to an
  /// app since S567, which asks for one with [holdsNone]. An app before it
  /// reads [Page.chatId] as a chat's, and is sent none: what it holds of
  /// one stands as it was last told, and a model or a history it reads
  /// after holds none, as of a page deleted. An issue's page (S591) goes to
  /// none: no card or line of a chat draws it, and an app before it would
  /// read its kind as a file's.
  static bool shows(HeldPage page, {required bool holdsNone}) =>
      page.page.kind != PageKind.issue &&
      (holdsNone || page.page.holder != null);

  /// Whether [standing] is a page chat [chatId] holds, which its agent
  /// hasn't dropped (S166).
  static bool _isOwn(int chatId, HeldPage? standing) =>
      standing != null &&
      standing.page.holder == chatId &&
      standing.page.droppedAt == null;

  /// The decisions and pages whose cards and lines [items] hold.
  static ({Set<int> decisions, Set<int> pages}) _refsIn(List<ChatItem> items) {
    final decisions = <int>{};
    final pages = <int>{};
    for (final item in items) {
      if (item.kind == ChatItemKind.decisionCard ||
          item.kind == ChatItemKind.decisionLine) {
        if (item.decisionId case final id?) decisions.add(id);
      } else if (item.kind == ChatItemKind.pageCard ||
          item.kind == ChatItemKind.pageLine) {
        if (item.pageId case final id?) pages.add(id);
      }
    }
    return (decisions: decisions, pages: pages);
  }

  // What moves, followed once for every device.

  /// Whether a device's stream holds chat [chatId]'s model, or builds it.
  bool _wanted(int chatId) =>
      _clients.any((client) => client.told.containsKey(chatId));

  void _publish(_Fact fact) {
    if (!_facts.isClosed) _facts.add(fact);
  }

  void _part(
    int chatId,
    _Kind kind,
    int seq,
    Object? value, {
    int? serial,
    int? told,
  }) => _publish(_Part(chatId, kind, seq, value, serial: serial, told: told));

  /// Chat [typed.chatId]'s line [typed.item], told already, proved the
  /// app's send typed (S307): its turn's item goes again, in its place,
  /// with the id the app sent it with, for the app to pair it by. An item
  /// its turn no longer holds goes nowhere. A loop's Stop draws nothing
  /// (S531; SendOnce.withSendId): the line its tail told before its send
  /// was proved, as your message, goes.
  void _onTyped(({int chatId, String item, String sendId}) typed) {
    final chatId = typed.chatId;
    if (!_wanted(chatId)) return;
    if (agents.sendOnce.stopsLoop(typed.sendId)) {
      _items(chatId, const [], removed: [typed.item]);
      return;
    }
    unawaited(() async {
      try {
        // The turn as its transcripts keep it, its line's run and place
        // as the tail told them.
        final turn = await transcripts.turn(chatId);
        final item = turn.turn.items
            .where((item) => item.id == typed.item)
            .firstOrNull;
        if (item == null) return;
        _publish(_Items(chatId, [item], const [], const [], again: true));
      } on Object catch (error) {
        _log.couldNot('tell chat $chatId\'s typed send', error);
      }
    }());
  }

  /// [items] of chat [chatId], and those [removed] and [pulled]; then its
  /// map, read again, as they may have moved it.
  void _items(
    int chatId,
    List<ChatItem> items, {
    List<String> removed = const [],
    List<String> pulled = const [],
    int? told,
    List<ChatItem> ended = const [],
  }) {
    // The calls that stopped (S279): the chat's own, each in its place as
    // its turn holds it; and its threads', which its turn leaves out, each
    // settled where a device holds it ([_Told.endOf]).
    _publish(
      _Items(
        chatId,
        _stampedLive(chatId, [
          ...items,
          for (final call in ended)
            if (call.threadId == null) call,
        ], removed: removed),
        removed,
        pulled,
        told: told,
        threadEnds: [
          for (final call in ended)
            if (call.threadId != null) call,
        ],
      ),
    );
    _mapMoved(chatId);
  }

  /// [items], chat [chatId]'s live lines, its tail's or Ruddr's own, each
  /// line of a run with its run and its place there as its pages will hold
  /// it (S238; [_LiveRuns]), after those the lines
  /// told before them whose places they moved; those [removed] go. As they
  /// came while no device holds the chat, whose stamper goes till its next
  /// turn is read.
  List<ChatItem> _stampedLive(
    int chatId,
    List<ChatItem> items, {
    required List<String> removed,
  }) {
    if (!_wanted(chatId)) {
      _stampers.remove(chatId);
      return items;
    }
    final runs = _stampers[chatId];
    if (runs == null) return items;
    runs.remove(removed);
    return runs.take(items);
  }

  /// Lets go of the stampers of the chats no device holds now (S238).
  void _letGoStampers() =>
      _stampers.removeWhere((chatId, _) => !_wanted(chatId));

  void _mapMoved(int chatId) {
    if (!_wanted(chatId)) return;
    unawaited(
      _mapsOf(chatId).next().then(
        (map) => _part(chatId, _Kind.map, map.seq, map.value.map),
        onError: (Object error) =>
            _log.couldNot('read chat $chatId\'s map', error),
      ),
    );
  }

  void _onRow(ChatListEvent event) {
    final row = event.row;
    final chatId = event.chatId ?? row?.chatId;
    if (chatId == null) return;
    final listed =
        event.kind != ChatListEventKind.removed &&
        row != null &&
        row.archivedAt == null;
    if (listed ? _listed.add(chatId) : _listed.remove(chatId)) {
      if (!listed) {
        _stampers.remove(chatId);
        unawaited(_expiries.remove(chatId)?.then((follow) => follow?.close()));
      }
      _publish(_Listing(chatId, listed: listed));
    }
  }

  void _onTail(({int chatId, TailEvent event}) told) {
    switch (told.event) {
      // Its items come numbered as its kept turn takes them
      // ([TranscriptService.newestItems]).
      case TailSwitched():
        _mapMoved(told.chatId);
      default:
    }
  }

  void _onTurnKept(({int chatId, int serial}) kept) {
    if (!_wanted(kept.chatId)) return;
    unawaited(
      _turnOf(kept.chatId).then(
        (turn) => _part(
          kept.chatId,
          _Kind.turn,
          turn.seq,
          turn.value.turn,
          serial: turn.value.serial,
          told: turn.value.told,
        ),
        onError: (Object error) =>
            _log.couldNot('read chat ${kept.chatId}\'s turn', error),
      ),
    );
  }

  /// Decision [decisionId] moved: read again, in each way a stream holds
  /// it, whole or as its card reads it, apart (S545), each told to the
  /// streams that take it so once read.
  void _onDecision(int decisionId) {
    final row = decisions?.rowOf(decisionId);
    final asks = row == null ? null : decisions!.pages.pageAsking(row);
    final reads = [
      for (final whole in const [false, true])
        if (_heldAs(decisionId, asks, whole: whole) case final asked?)
          (whole: whole, asked: asked),
    ];
    if (reads.isEmpty) return;
    final moved = _decisionMoved[decisionId] = ++_seq;
    for (final (:whole, :asked) in reads) {
      unawaited(
        _decisionOf(decisionId, whole: whole).then(
          (decision) {
            _publish(
              _DecisionMoved(
                decisionId,
                decision.seq,
                decision.value,
                whole: whole,
              ),
            );
            // A new question of a page a turn holds moves the page too.
            if (asked) _onPage(asks!);
          },
          onError: (Object error) {
            _log('could not read decision $decisionId: $error');
            // Gone, for one on its way that waits for it.
            _publish(_DecisionMoved(decisionId, moved, null, whole: whole));
          },
        ),
      );
    }
  }

  /// Whether a stream that takes decisions [whole], or as their cards
  /// read them, holds decision [decisionId], or page [asks], which asks
  /// it: null for neither, else whether it holds the page.
  bool? _heldAs(int decisionId, int? asks, {required bool whole}) {
    final clients = [
      for (final client in _clients)
        if (client.cards != whole) client,
    ];
    final asked =
        asks != null && clients.any((client) => client.holdsPage(asks));
    if (asked) return true;
    return clients.any((client) => client.holdsDecision(decisionId))
        ? false
        : null;
  }

  void _onPage(int pageId) {
    // One a turn holds, or one a listed chat holds now, its card in the
    // turn or not (S166).
    final row = decisions?.pages.rowOf(pageId);
    final owned = switch (row?.holder) {
      final chatId? => row!.droppedAt == null && _wanted(chatId),
      null => false,
    };
    if (!owned && !_clients.any((client) => client.holdsPage(pageId))) return;
    final moved = _pageMoved[pageId] = ++_seq;
    unawaited(
      _pageOf(pageId).then(
        (page) => _publish(_PageMoved(pageId, page.seq, page.value)),
        onError: (Object error) {
          _log('could not read page $pageId: $error');
          // Gone, for one on its way that waits for it.
          _publish(_PageMoved(pageId, moved, null));
        },
      ),
    );
  }

  /// The fleet as it changes: each chat's Allow?s that went bring their
  /// lines (S31), and its screen's text comes as it blocks on what no card
  /// answers or on Claude's own dialog, and goes once neither holds.
  void _onFleet(FleetEvent event) {
    switch (event.kind) {
      case FleetEventKind.snapshot:
        final now = {
          for (final agent in event.agents ?? const <AgentView>[])
            agent.chatId: agent,
        };
        for (final chatId in {..._shown.keys, ...now.keys}) {
          _fleetMoved(chatId, now[chatId]);
        }
      case FleetEventKind.added || FleetEventKind.changed:
        final agent = event.agent;
        if (agent == null) return;
        // An agent that moved to another chat is gone from its first.
        final was = _chatOfAgent[agent.id];
        if (was != null && was != agent.chatId) _fleetMoved(was, null);
        _fleetMoved(agent.chatId, agent);
      case FleetEventKind.removed:
        final was = _chatOfAgent[event.agentId];
        if (was != null) _fleetMoved(was, null);
      default:
    }
  }

  void _fleetMoved(int chatId, AgentView? agent) {
    if (agent != null) {
      _chatOfAgent[agent.id] = chatId;
    } else {
      _chatOfAgent.removeWhere((_, chat) => chat == chatId);
    }
    final now = {
      for (final approval in agent?.pendingApprovals ?? <ApprovalRequest>[])
        approval.id: approval,
    };
    final was = _shown[chatId] ?? const <String, ApprovalRequest>{};
    _shown[chatId] = now;
    for (final id in was.keys) {
      if (now.containsKey(id)) continue;
      switch (approvalLines?.wentLine(chatId, id)) {
        case final ChatItem line:
          _items(chatId, [line]);
        // A dialog's that went as its key went, once that key ends (S499).
        case final Future<ChatItem?> ending:
          unawaited(
            ending.then((line) {
              if (line != null) _items(chatId, [line]);
            }),
          );
        case null:
      }
    }
    bool dialog(Map<String, ApprovalRequest> approvals) => approvals.values.any(
      (approval) => approval.kind == ApprovalKind.dialog,
    );
    final newDialog = now.values.any(
      (approval) =>
          approval.kind == ApprovalKind.dialog &&
          was[approval.id]?.kind != ApprovalKind.dialog,
    );
    final attention = attentionOf(agent);
    final before = _attention[chatId];
    _attention[chatId] = attention;
    if (!_wanted(chatId)) return;
    if ((attention != null && attention != before) || newDialog) {
      unawaited(
        _screenOf(chatId).then(
          (screen) => _part(chatId, _Kind.screen, screen.seq, screen.value),
        ),
      );
    } else if (attention == null &&
        !dialog(now) &&
        (before != null || dialog(was))) {
      _part(chatId, _Kind.screen, ++_seq, null);
    }
  }
}

/// One device's stream of the chats' models.
final class _Client {
  _Client(
    this.models,
    this.controller, {
    required this.device,
    required this.stream,
    required this.app,
    required this.cards,
    required this.holdsNone,
    required this.recentUnits,
    required this.marks,
  });

  final ChatModels models;
  final StreamController<ChatModelEvent> controller;

  /// Its device's form, as its view told it, and its number among the
  /// streams opened, as its builds' times name them (S342).
  final String? device;
  final int stream;

  /// The paired app whose stream it is, which takes the records of the
  /// pages of history that app reads (chat-open/p1 A); null for none.
  final int? app;

  /// Whether its app takes each decision and page as its card reads it,
  /// then what moved of it (S527; chat-open/p2 A): else each whole, as it
  /// moves too, as an app from before takes them.
  final bool cards;

  /// Whether its app takes a page no chat holds (S567; [ChatModels.shows]).
  final bool holdsNone;

  /// Whether its app takes a state's units of the last day alone, and reads
  /// the week's others itself (S924): else all of them, as an app from
  /// before does.
  final bool recentUnits;

  /// What makes the marks its app takes of what it holds (S643;
  /// [ChatMark]); null for an app that takes none, as one from before.
  final MarkMaker? marks;

  /// How many models it told.
  var _modeled = 0;

  /// Each chat this stream tells of, as it told it.
  final told = <int, _Told>{};

  StreamSubscription<_Fact>? _facts;

  /// The steps of what it tells of each chat, by the chat, one at a time,
  /// in the order they came (S347): its model's build, then what came for
  /// it, then its going. A chat's steps never wait for another's, so each
  /// model is told once it's built, whatever another's build costs.
  final _steps = KeyedSerial<int>('chat steps');

  /// Its models' builds, in the start's order (S520; StartReads.alike): the
  /// chat its device shows first, the others' held back until its model is
  /// told, its tail's opening waited for, then the most recently active
  /// chat's, a few at a time. A chat shown while it builds goes before
  /// every build not begun.
  /// Made as it begins, and closed as it ends: the last of its device's
  /// to end lets go of the chat that device shows (StartReads.close).
  late final StartReads _builds;

  /// The chats it listed as it began whose models are still to go: while
  /// one is, each map waits (S617; [_heldMaps]).
  final _awaited = <int>{};

  /// Each chat whose model went while others were awaited, in the order
  /// they went, with its map as last read, null while it's read: they go
  /// once every model did, as only an open chat's scrollbar draws them.
  final _heldMaps = <int, _Part?>{};
  var _ended = false;
  var _began = false;

  /// Whether a chat of it holds decision [decisionId], or it's on its way
  /// to one, as to a page of history.
  bool holdsDecision(int decisionId) => told.values.any(
    (chat) =>
        chat.decisions.contains(decisionId) || chat.awaitsDecision(decisionId),
  );

  /// Whether a chat of it holds page [pageId], or it's on its way to one.
  bool holdsPage(int pageId) => told.values.any(
    (chat) => chat.holdsPage(pageId) || chat.awaitsPage(pageId),
  );

  /// Tells the chats listed now, then begins each one's model, in its
  /// builds' order ([_builds]), each in its chat's steps, following what
  /// moves from now on; [ready], what the stream waited for the server
  /// before, is each one's first part (S342); [holds], the chats its app
  /// holds already, by their ids (S643), one listed no more let be; [shows],
  /// the one it opens on (S840).
  void begin({
    Duration ready = Duration.zero,
    Map<int, HeldChat> holds = const {},
    int? shows,
  }) {
    _builds = models.list.startReads.alike(
      device: app,
      atOnce: models.buildsAtOnce,
      pace: models.buildPace ?? ChatModels._givesWay,
    );
    // Another stream of its device's, open still, let go of what it showed.
    if (shows != null) models.list.startReads.opensOn(shows, device: app);
    _began = true;
    models._clients.add(this);
    _facts = models._facts.stream.listen(_onFact, onDone: _close);
    final listed = [
      for (final row in models.list.rows)
        if (row.archivedAt == null) row.chatId,
    ];
    models._listed.addAll(listed);
    for (final chatId in listed) {
      final chat = told[chatId] = _Told()..clock = _BuildClock(ready: ready);
      if (holds[chatId]?.mark case final mark?) {
        chat
          ..named = ChatMark.read(mark)
          ..markTold = mark;
      }
    }
    _awaited.addAll(listed);
    _add(ChatModelEvent(kind: ChatModelEventKind.listed, chatIds: listed));
    for (final chatId in listed) {
      _buildOnce(chatId);
    }
  }

  /// Builds chat [chatId]'s model in its steps, in its builds' order, once
  /// its live tail follows its transcript or settles not to (S301;
  /// startup.md, *What the app shows stays until the server has it whole
  /// again*): one whose tail is opening waits for it, never holding up the
  /// others' models unless it's the chat its device shows (S520), and the
  /// app keeps the one it held meanwhile. One whose turn is as its app
  /// holds it, its records being compared ([_standing]; S643), takes none of
  /// the builds at once.
  void _buildOnce(int chatId) {
    final chat = told[chatId];
    if (chat == null) return;
    final clock = chat.clock ??= _BuildClock();
    if (models.list.opening(chatId)) {
      chat.deferred = true;
      clock.waitsForTail();
    } else {
      clock.queued();
    }
    _step(
      chatId,
      () async {
        final compares = Completer<void>();
        Future<void>? building;
        await _builds.run(chatId, () {
          if (_ended || !identical(told[chatId], chat)) return Future.value();
          final built = building = _build(chatId, compares: compares.complete);
          return Future.any([built, compares.future]);
        }, ready: chat.deferred ? chat.tailOpened.future : null);
        await building;
      },
    );
  }

  /// [chat]'s tail opened or settled not to: its build waits no more.
  static void _tailOpened(_Told chat) {
    if (!chat.deferred) return;
    chat.deferred = false;
    chat.clock?.queued();
    chat.tailOpened.complete();
  }

  /// Ends the stream's following: a step under way is let go, never
  /// waited for, as one may wait on a service that stopped.
  Future<void> end() async {
    _ended = true;
    if (_began) _builds.close();
    for (final chat in told.values) {
      _tailOpened(chat);
    }
    models._clients.remove(this);
    models._letGoStampers();
    await _facts?.cancel();
  }

  /// Ends the stream as the server stops, with no error, for the app to
  /// open it again.
  void _close() {
    unawaited(end());
    if (!controller.isClosed) unawaited(controller.close());
  }

  /// Tells [event], with its chat's mark once it moved (S643): a change of
  /// what the app holds ends the mark of the part it changes, unless it's
  /// the first the app hears of that part, which it [brings], marked as it
  /// was sent.
  void _add(ChatModelEvent event, {bool brings = false}) {
    if (_ended || controller.isClosed) return;
    final chat = told[event.chatId];
    if (marks != null && chat != null) {
      if (!brings) chat.changed(event.kind);
      final mark = chat.mark.text;
      if (mark != chat.markTold) event.mark = chat.markTold = mark;
    }
    controller.add(event);
  }

  /// The mark of [fact], a part of chat [chatId]'s model as read, alone; null
  /// for one no mark holds, and for an app that takes none.
  ChatMark? _markOf(int chatId, _Fact fact) => switch (fact) {
    _Part(kind: _Kind.map, :final value) => marks?.map(
      chatId,
      value! as ChatMap,
    ),
    _Part(kind: _Kind.threads, :final value) => marks?.threads(
      chatId,
      value! as List<ChatThread>,
    ),
    _StateRead(:final state) => marks?.state(chatId, state),
    _ => null,
  };

  /// Runs [step] of chat [chatId]'s after its steps before it.
  void _step(int chatId, Future<void> Function() step) => unawaited(
    _steps.run(chatId, () async {
      if (_ended) return;
      try {
        await step();
      } on Object catch (error) {
        models._log.couldNot('tell a chat\'s model', error);
      }
    }),
  );

  /// Builds chat [chatId]'s model and tells it once its turn is read
  /// (chat-open/p1 A), then what came for it meanwhile; each part still on
  /// its way as soon as it's read, whatever its chat's steps wait for, its
  /// records each on its own ([_modelRecords]). Its time is kept with its
  /// parts' once all are in (S342). One that went meanwhile tells it went,
  /// as one whose read fails does ([_fail]).
  /// One its app named, whose turn and records are as the app holds them
  /// ([_standing]; S643), is told by `held` in its model's place, and what
  /// comes after it is as after its model; [compares] is told once its turn
  /// is, as its records' reads begin.
  Future<void> _build(
    int chatId, {
    required void Function() compares,
  }) async {
    final chat = told[chatId];
    if (chat == null) return;
    final clock = chat.clock?..begins();
    final reads = _ModelReads(
      models,
      chatId,
      chat,
      recentUnits: recentUnits,
      clock: clock,
    );
    final _Records? standing;
    final ChatModel model;
    final List<ChatModelPart> asHeld;
    final ChatTurn turn;
    try {
      standing = await _standing(chatId, chat, reads, compares);
      (:model, :asHeld) = await reads.sent(
        held: standing != null,
        mapWaits: () => _awaited.isNotEmpty,
        markOf: (fact) => _markOf(chatId, fact),
      );
      turn = (await reads.turn).value.turn;
    } on Object catch (error) {
      _fail(chatId, chat, error);
      return;
    }
    if (!identical(told[chatId], chat)) return;
    final records = _Coming.model();
    if (standing != null) {
      _holdsRecords(chatId, chat, standing, records);
      _add(
        ChatModelEvent(
          kind: ChatModelEventKind.held,
          chatId: chatId,
          draft: model.draft,
          answeredThreads: model.answeredThreads,
          goal: model.goal,
          loop: model.loop,
          screenText: model.screenText,
          historyExpiresAt: model.historyExpiresAt,
          caughtUp: model.caughtUp,
          follows: model.follows,
          asHeld: asHeld.isEmpty ? null : asHeld,
        ),
      );
    } else {
      if (marks case final marks?) {
        final read = chat.turnRead ?? marks.turn(chatId, turn);
        chat.sent = (turn: read.turn, foot: read.foot, records: {});
      }
      _add(
        ChatModelEvent(
          kind: ChatModelEventKind.model,
          chatId: chatId,
          model: model,
          asHeld: asHeld.isEmpty ? null : asHeld,
        ),
      );
    }
    final place = ++_modeled;
    chat
      ..modeled = true
      ..caughtUp = model.caughtUp
      ..clock = null;
    if (_awaited.isNotEmpty && chat.follows.contains(ChatModelPart.map)) {
      _heldMaps[chatId] = null;
    }
    _awaitsNoMore(chatId);
    final read = Future.wait([
      for (final part in chat.following)
        if (reads.parts[part]?.read case final read?)
          read.then((fact) {
            if (identical(told[chatId], chat)) _tellPart(chatId, chat, fact);
          }),
      if (standing == null)
        ChatModels._timed(
          clock,
          BuildPart.records,
          () => _modelRecords(chatId, chat, records, model.turn.items),
        ),
    ], eagerError: true);
    unawaited(
      read.then((_) {
        if (clock == null) return;
        void whole() => models.times?.recordBuild(
          reads.built(
            clock,
            model,
            records,
            device: device,
            stream: stream,
            place: place,
          ),
        );
        // A record that moved as it was read is still on its way.
        _isIn(chatId, chat) ? whole() : chat.onWhole = whole;
      }, onError: (Object error) => _fail(chatId, chat, error)),
    );
    for (final begin in chat.onModel) {
      begin();
    }
    chat.onModel.clear();
    final waiting = [...chat.waiting];
    chat.waiting.clear();
    for (final fact in waiting) {
      if (!identical(told[chatId], chat)) return;
      await _apply(chatId, chat, fact);
    }
    // What came after it is past what it holds.
    chat.modelIds = null;
  }

  /// The records of chat [chatId]'s model, as read, when its app holds them
  /// and its turn as they stand, by the mark it gave (S643); null when it
  /// doesn't, told as soon as one differs, its turn first, which [reads]
  /// reads, or when anything moves in the chat before they're read. So its
  /// model waits for no more than it did, but in one case: a turn that ends as
  /// the app's does and isn't the app's may be kept with its newest page alone
  /// yet, as the server starts (S519), so it's compared again once it's kept
  /// whole (S819), its model waiting for that. One that went on since is told
  /// at once. No other chat waits for these reads, as none does for a model's
  /// records: [compares] is told before they begin, and the maps held for
  /// every chat's answer wait for this one's no more, as its app draws what it
  /// holds of it. [chat] holds each record from before it's read, so that what
  /// moves of it meanwhile is told after.
  Future<_Records?> _standing(
    int chatId,
    _Told chat,
    _ModelReads reads,
    void Function() compares,
  ) async {
    final marks = this.marks;
    final named = chat.named.turn;
    if (marks == null || named == null) return null;
    // Its turn as read, which each compare is of.
    Future<ChatTurn> read() async {
      final (:turn, :serial, told: _) = (await reads.turn).value;
      chat
        ..turnRead = marks.turn(chatId, turn)
        ..serial = serial
        ..top = _Told.topOf(turn);
      return turn;
    }

    var turn = await read();
    if (chat.turnRead!.foot != named.foot) return null;
    final moves = chat.moves = Completer<void>();
    compares();
    _awaitsNoMore(chatId);
    if (chat.turnRead!.turn != named.turn) {
      chat.awaitsWhole = true;
      final whole = models._wholeTurnOf(chatId);
      final came = await Future.any([
        whole.then((_) => true),
        moves.future.then((_) => false),
      ]);
      chat.awaitsWhole = false;
      if (came) {
        reads.turn = whole;
        turn = await read();
      }
      if (chat.turnRead!.turn != named.turn) {
        chat.moves = null;
        return null;
      }
    }
    final stood = <String>{};
    // One that isn't as the app holds it is a move like any other.
    void compare(Object card) {
      if (chat.moves != moves) return;
      final mark = marks.record(chatId, card);
      named.records.contains(mark) ? stood.add(mark) : chat.moved();
    }

    final refs = ChatModels._refsIn(turn.items);
    chat
      ..decisions.addAll(refs.decisions)
      ..pages.addAll(refs.pages);
    final records = await Future.any<_Records?>([
      ChatModels._timed(reads.clock, BuildPart.records, () async {
        final own = await models.decisions?.pages.heldBy(chatId);
        if (chat.moves == moves) chat.own.addAll(own ?? const []);
        return models._recordsRead(
          {...refs.pages, ...?own},
          refs.decisions,
          cards: cards,
          asks: (pageId, page) {
            // Its model went without them, and brings its own.
            if (chat.moves != moves) return false;
            final sent = page.sent(cards: cards);
            if (sent == null) return false;
            chat.ownIf(chatId, pageId, page);
            if (!chat.holdsPage(pageId)) return false;
            chat.decisions.addAll(page.questionsFor(cards: cards));
            compare(sent);
            return true;
          },
          decided: (decision) =>
              compare(cards ? RecordCards.decision(decision) : decision),
        );
      }),
      moves.future.then((_) => null),
    ]);
    chat.moves = null;
    // One the app holds and the chat no longer does differs too.
    return stood.length == named.records.length ? records : null;
  }

  /// [chat]'s app holds [records], its model's, as they stand (S643): what
  /// moves of each is told from here on, as had they come, counted in
  /// [coming] as those of its model.
  void _holdsRecords(
    int chatId,
    _Told chat,
    _Records records,
    _Coming coming,
  ) {
    chat.mark = ChatMark(turn: chat.named.turn).holding(chat.mark);
    for (final (id, decision) in records.decisions) {
      chat.decisionSeqs[id] = decision.seq;
      if (decision.value case final standing?) {
        coming.decisionsIn++;
        if (cards) chat.cards.decision(standing, again: true);
      }
    }
    for (final (id, page) in records.pages) {
      chat
        ..pageSeqs[id] = page.seq
        ..ownIf(chatId, id, page.value, read: true);
      if (page.value case final standing? when chat.holdsPage(id)) {
        coming.pagesIn++;
        if (cards) chat.cards.page(standing, again: true);
      }
    }
  }

  /// Brings chat [chatId]'s model's records, [coming], to its stream, as
  /// [chat] holds them (chat-open/p1 A): the decisions and pages its turn's
  /// [items] hold, then every other page the chat holds that its agent
  /// hasn't dropped (S166), and their questions. Each is held from before
  /// it's read, so that what moves of it meanwhile is told too. Done once
  /// each was read.
  Future<void> _modelRecords(
    int chatId,
    _Told chat,
    _Coming coming,
    List<ChatItem> items,
  ) async {
    final refs = ChatModels._refsIn(items);
    chat
      ..coming.add(coming)
      ..decisions.addAll(refs.decisions)
      ..pages.addAll(refs.pages);
    final turns = _bring(
      chatId,
      chat,
      coming,
      pages: refs.pages,
      decisions: refs.decisions,
    );
    final held = await models.decisions?.pages.heldBy(chatId) ?? const <int>[];
    chat.own.addAll(held);
    final others = _bring(chatId, chat, coming, pages: held);
    coming.listed = true;
    _recordsSettled(chatId, chat);
    await Future.wait([turns, others]);
  }

  /// Brings the records of a page of chat [chatId]'s history, the decisions
  /// and pages [refs] and the pages' questions, to this stream, each as
  /// it's read, then the `follows` that ends them, keyed by [before] or
  /// [fillKey], as its call took them (chat-open/p1 A): after the chat's
  /// model, for one still building.
  void bringPage(
    int chatId,
    ({Set<int> decisions, Set<int> pages}) refs, {
    required String? before,
    required String? fillKey,
  }) {
    final chat = told[chatId];
    if (chat == null) return;
    final coming = _Coming.page(before: before, fillKey: fillKey);
    void begin() {
      chat.coming.add(coming);
      unawaited(
        _bring(
          chatId,
          chat,
          coming,
          pages: refs.pages,
          decisions: refs.decisions,
        ),
      );
    }

    chat.modeled ? begin() : chat.onModel.add(begin);
  }

  /// Has this stream's copy of chat [chatId] hold all that `chat.model`
  /// answered its app with first, its messages as [read] (S728), then says
  /// so, by the answer's key: after its model, for one still building, and
  /// after all that moved in the chat before the answer, so that the copy
  /// that takes the answer's place never lacks a message it had.
  void catchUp(
    int chatId,
    _Seen<({ChatTurn turn, int? serial, int told})> read,
  ) {
    // The copy holds it already when it's of the same kept turn: its tail
    // told it the rest. Else it comes whole.
    _toChat(
      chatId,
      _Part(
        chatId,
        _Kind.turn,
        read.seq,
        read.value.turn,
        serial: read.value.serial,
        told: read.value.told,
      ),
    );
    _toChat(chatId, _CaughtUp(chatId, ChatModels._answerKeyOf(read)));
  }

  /// Reads [pages] and [decisions] for [coming], each once, and tells each
  /// as it's read ([_recordIn]). Done once each was read, with the
  /// questions of its pages. One that can't be read ends the chat on this
  /// stream for its model's ([_fail]); for an event's or a page of
  /// history's, it comes no more.
  Future<void> _bring(
    int chatId,
    _Told chat,
    _Coming coming, {
    Iterable<int> pages = const [],
    Iterable<int> decisions = const [],
  }) {
    final asked = [
      for (final decisionId in decisions)
        if (coming.asked.decisions.add(decisionId)) decisionId,
    ];
    final shown = [
      for (final pageId in pages)
        if (coming.asked.pages.add(pageId)) pageId,
    ];
    coming.decisions.addAll(asked);
    coming.pages.addAll(shown);
    void unread(Object error, Set<int> ids, int id) {
      if (coming.isModel) return _fail(chatId, chat, error);
      models._log(
        coming.isEvent
            ? 'could not read a record new to chat $chatId: $error'
            : 'could not read a record of a page of chat $chatId\'s '
                  'history: $error',
      );
      ids.remove(id);
      if (identical(told[chatId], chat)) _recordsSettled(chatId, chat);
    }

    return Future.wait([
      for (final MapEntry(key: id, value: read)
          in models._decisionsOf(asked, whole: !cards).entries)
        read.then(
          (read) => _recordIn(
            chatId,
            chat,
            _DecisionMoved(id, read.seq, read.value, whole: !cards),
          ),
          onError: (Object error) => unread(error, coming.decisions, id),
        ),
      for (final id in shown)
        models
            ._pageOf(id)
            .then(
              (read) => _recordIn(
                chatId,
                chat,
                _PageMoved(id, read.seq, read.value),
              ),
              onError: (Object error) => unread(error, coming.pages, id),
            ),
    ]);
  }

  /// Tells chat [chatId] [record], a decision or a page as it stands, its
  /// read or its move's, at its latest alone: one that moved since its read
  /// began is left to the read that move asked for, on its way till then,
  /// and one [chat] holds at its latest is told no more. A model's page,
  /// or a page of history's, waits for its own questions on their way,
  /// which it's read with; an event's goes before them (S523). One on its
  /// way is told as it's read, outside its chat's steps, whatever they wait
  /// for (chat-open/p1 A). Returns the reads of the questions it asks; null
  /// for none.
  Future<void>? _recordIn(int chatId, _Told chat, _Fact record) {
    if (!identical(told[chatId], chat)) return null;
    Future<void>? questions;
    switch (record) {
      case _DecisionMoved(:final decisionId, :final seq, :final standing):
        final moved = models._decisionMoved[decisionId];
        if (_Told.superseded(seq, moved: moved)) return null;
        // One on its way comes as its card whole (S527).
        final coming = chat.awaitsDecision(decisionId);
        if (models._concerns(chat, decisionId, standing, cards: cards)) {
          if (!_Told.holdsLatest(
            seq,
            told: chat.decisionSeqs[decisionId],
            moved: moved,
          )) {
            if (standing != null) chat.decisions.add(decisionId);
            _tellDecision(chatId, chat, record, whole: coming);
          }
        } else if (coming) {
          _tellDecision(chatId, chat, record, whole: true);
        }
        chat.decisionIn(decisionId, held: standing != null);
      case _PageMoved(:final pageId, :final seq, :final standing):
        if (_Told.superseded(seq, moved: models._pageMoved[pageId])) {
          return null;
        }
        final comings = [
          for (final each in chat.coming)
            if (each.pages.contains(pageId)) each,
        ];
        chat.ownIf(
          chatId,
          pageId,
          standing,
          read: comings.any((each) => each.isModel),
        );
        final held = chat.holdsPage(pageId);
        final takes = [
          for (final each in comings)
            if (held || !each.isModel) each,
        ];
        // Gone, or one that left the chat before its read.
        if (standing == null || takes.isEmpty) {
          chat.pageIn(pageId, held: false);
          if (!held) chat.cards.forgetPage(pageId);
        } else {
          final asked = standing.questionsFor(cards: cards);
          if (held) chat.decisions.addAll(asked);
          questions = Future.wait([
            for (final each in takes)
              _bring(chatId, chat, each, decisions: asked),
          ]);
          // An event's goes as soon as it's read, its questions after it,
          // on their way with its records (S523), though a model or a page
          // of history takes it too; a model's alone, or a page of
          // history's, waits for them ([_recordsSettled]).
          if (takes.any((each) => each.isEvent)) {
            if (!held ||
                !_Told.holdsLatest(
                  seq,
                  told: chat.pageSeqs[pageId],
                  moved: models._pageMoved[pageId],
                )) {
              _tellPage(chatId, chat, record, whole: true);
            }
            chat.pageIn(pageId, held: true);
          } else {
            chat.parked[pageId] = record;
          }
        }
      default:
        throw StateError('no record: $record');
    }
    _recordsSettled(chatId, chat);
    return questions;
  }

  /// Tells chat [chatId]'s pages whose questions on their way are all in,
  /// then says of each of its model and its pages of history whose records
  /// are all in that they are: the model's `follows` without them, or the
  /// `follows` that page's call keyed (chat-open/p1 A).
  void _recordsSettled(int chatId, _Told chat) {
    for (final page in [...chat.parked.values]) {
      if (page.standing!.questions.any(chat.awaitsDecision)) continue;
      final pageId = page.pageId;
      chat.parked.remove(pageId);
      final moved = models._pageMoved[pageId];
      // Its move's read tells it.
      if (_Told.superseded(page.seq, moved: moved)) continue;
      if (!chat.holdsPage(pageId) ||
          !_Told.holdsLatest(
            page.seq,
            told: chat.pageSeqs[pageId],
            moved: moved,
          )) {
        _tellPage(chatId, chat, page, whole: true);
      }
      chat.pageIn(pageId, held: true);
    }
    for (final coming in [...chat.coming]) {
      if (!coming.isIn) continue;
      chat.coming.remove(coming);
      if (coming.isModel || coming.isEvent) {
        if (!chat.coming.any((each) => each.isModel || each.isEvent)) {
          _arrived(chatId, chat, ChatModelPart.records);
        }
        continue;
      }
      _add(
        ChatModelEvent(
          kind: ChatModelEventKind.follows,
          chatId: chatId,
          follows: const [],
          before: coming.before,
          fillKey: coming.fillKey,
        ),
      );
    }
  }

  /// Tells chat [chatId] decision [record], as it stands; nothing of one
  /// gone. To a stream that takes cards (S527; chat-open/p2 A), as its
  /// card, for one it holds not yet or that comes [whole], on its way to
  /// it; else what moved of it since it was told, nothing when nothing
  /// did. One its model brings is marked with its turn (S643); any other
  /// changes what its app holds.
  void _tellDecision(
    int chatId,
    _Told chat,
    _DecisionMoved record, {
    bool whole = false,
  }) {
    chat.decisionSeqs[record.decisionId] = record.seq;
    final standing = record.standing;
    if (standing == null) {
      chat.cards.forgetDecision(record.decisionId);
      return;
    }
    final brings = chat.coming.any(
      (each) => each.isModel && each.decisions.contains(record.decisionId),
    );
    final name = _Told.decisionName(record.decisionId);
    if (!cards) {
      if (brings) _sentRecord(chatId, chat, name, standing);
      _add(
        ChatModelEvent(
          kind: ChatModelEventKind.decision,
          chatId: chatId,
          decision: standing,
        ),
        brings: brings,
      );
      return;
    }
    final (:card, :move) = chat.cards.decision(standing, again: whole);
    if (card != null) {
      if (brings) _sentRecord(chatId, chat, name, card);
      _add(
        ChatModelEvent(
          kind: ChatModelEventKind.decision,
          chatId: chatId,
          decision: card,
        ),
        brings: brings,
      );
    } else if (move != null) {
      _add(
        ChatModelEvent(
          kind: ChatModelEventKind.decisionMoved,
          chatId: chatId,
          decisionMove: move,
        ),
      );
    }
  }

  /// Chat [chatId]'s model's record [name] goes as [card] has it: marked
  /// with its turn once all are in ([_Told.sent]; S643).
  void _sentRecord(int chatId, _Told chat, String name, Object card) {
    if ((marks, chat.sent) case (final marks?, final sent?)) {
      sent.records[name] = marks.record(chatId, card);
    }
  }

  /// Tells chat [chatId] page [record], as it stands; nothing of one gone.
  /// One that moved names in [follows] what's on its way after it, the
  /// questions [chat] holds newly among them (S523). To a stream that
  /// takes cards, as its card or what moved of it, as [_tellDecision]
  /// tells a decision; with [follows], though nothing of it moved. One its
  /// model brings is marked as a decision is.
  void _tellPage(
    int chatId,
    _Told chat,
    _PageMoved record, {
    List<ChatModelPart>? follows,
    bool whole = false,
  }) {
    chat.pageSeqs[record.pageId] = record.seq;
    final standing = record.standing;
    if (standing == null || !ChatModels.shows(standing, holdsNone: holdsNone)) {
      return;
    }
    final brings = chat.coming.any(
      (each) => each.isModel && each.pages.contains(record.pageId),
    );
    final name = _Told.pageName(record.pageId);
    if (!cards) {
      final page = standing.whole;
      if (page == null) return;
      if (brings) _sentRecord(chatId, chat, name, page);
      _add(
        ChatModelEvent(
          kind: ChatModelEventKind.page,
          chatId: chatId,
          page: page,
          follows: follows,
        ),
        brings: brings,
      );
      return;
    }
    final (:card, :move) = chat.cards.page(standing, again: whole);
    if (card != null) {
      if (brings) _sentRecord(chatId, chat, name, card);
      _add(
        ChatModelEvent(
          kind: ChatModelEventKind.page,
          chatId: chatId,
          page: card,
          follows: follows,
        ),
        brings: brings,
      );
    } else if (move != null || follows != null) {
      _add(
        ChatModelEvent(
          kind: ChatModelEventKind.pageMoved,
          chatId: chatId,
          pageMove: move ?? ChatPageMove(pageId: record.pageId),
          follows: follows,
        ),
      );
    }
  }

  /// Chat [chatId]'s model as [chat] holds it couldn't be read, [error]
  /// says why: in its steps, it goes, as one the stream holds no longer.
  void _fail(int chatId, _Told chat, Object error) {
    models._log.couldNot('build chat $chatId\'s model', error);
    _step(chatId, () async {
      if (!identical(told[chatId], chat)) return;
      told.remove(chatId);
      _add(ChatModelEvent(kind: ChatModelEventKind.gone, chatId: chatId));
      _awaitsNoMore(chatId, gone: true);
    });
  }

  /// Chat [chatId]'s model went, or, [gone], never does: the last of those
  /// awaited lets the maps held go, in the order their models went (S617).
  void _awaitsNoMore(int chatId, {bool gone = false}) {
    if (gone) _heldMaps.remove(chatId);
    if (!_awaited.remove(chatId) || _awaited.isNotEmpty) return;
    final held = [
      for (final MapEntry(key: chatId, value: map) in _heldMaps.entries)
        if ((told[chatId], map) case (final chat?, final map?))
          (chatId, chat, map),
    ];
    _heldMaps.clear();
    unawaited(_tellHeld(held));
  }

  /// Tells each of [maps] to the chat its stream held it for, a few at a
  /// time, giving way between (S820): each is encoded as it goes. One whose
  /// chat went meanwhile goes nowhere, though it came back.
  Future<void> _tellHeld(List<(int, _Told, _Part)> maps) async {
    final since = Stopwatch()..start();
    for (final (chatId, chat, map) in maps) {
      if (since.elapsed >= _slice) {
        await ChatModels._givesWay();
        since.reset();
      }
      if (_ended) return;
      if (identical(told[chatId], chat)) _tellPart(chatId, chat, map);
    }
  }

  /// How long the maps held go one after another before others go first.
  static const _slice = Duration(milliseconds: 8);

  /// Whether every part of chat [chatId]'s model is in, its map read though
  /// it's held ([_heldMaps]).
  bool _isIn(int chatId, _Told chat) => chat.follows.every(
    (part) => part == ChatModelPart.map && _heldMaps[chatId] != null,
  );

  /// [part] of chat [chatId]'s model came, as [chat] holds it: one its
  /// model named on its way is on its way no longer, and the stream tells
  /// those still on their way (chat-open/p1 A), and, [asHeld], that its app
  /// holds it as it stands (S643). Its records in, its turn is marked, as
  /// both were sent, unless either changed since.
  void _arrived(
    int chatId,
    _Told chat,
    ChatModelPart part, {
    bool asHeld = false,
  }) {
    if (!chat.follows.remove(part)) return;
    if (chat.sent case final sent? when part == ChatModelPart.records) {
      chat
        ..sent = null
        ..mark = chat.mark.holding(
          ChatMark(
            turn: (
              turn: sent.turn,
              foot: sent.foot,
              records: {...sent.records.values},
            ),
          ),
        );
    }
    _add(
      ChatModelEvent(
        kind: ChatModelEventKind.follows,
        chatId: chatId,
        follows: chat.following,
        asHeld: asHeld ? [part] : null,
      ),
    );
    _wholeIfIn(chatId, chat);
  }

  void _wholeIfIn(int chatId, _Told chat) {
    if (!_isIn(chatId, chat)) return;
    chat.onWhole?.call();
    chat.onWhole = null;
  }

  void _onFact(_Fact fact) {
    // A decision read in the other way is the other streams' (S545).
    if (fact case _DecisionMoved(:final whole) when whole == cards) return;
    switch (fact) {
      case _Listing(:final chatId, :final listed):
        if (listed) {
          if (told.containsKey(chatId)) return;
          told[chatId] = _Told();
          _buildOnce(chatId);
        } else if (told.remove(chatId) case final gone?) {
          // Its build, waiting for its tail, waits no more: it builds none,
          // nor does it wait for its records.
          _tailOpened(gone);
          gone.moved();
          _awaitsNoMore(chatId, gone: true);
          _step(chatId, () async {
            if (told.containsKey(chatId)) return;
            _add(ChatModelEvent(kind: ChatModelEventKind.gone, chatId: chatId));
          });
        }
      case _Items(:final chatId) ||
          _Part(:final chatId) ||
          _StateChange(:final chatId):
        _toChat(chatId, fact);
      // A tail that opened lets a model waiting for it be built; one built
      // hears whether the server is caught up with its chat now (S301).
      case _TailMoved(:final chatId):
        if (told[chatId] case final chat? when chat.deferred) {
          if (!models.list.opening(chatId)) _tailOpened(chat);
        } else {
          _toChat(chatId, fact);
        }
      case _DecisionMoved(:final decisionId, :final standing):
        for (final MapEntry(key: chatId, value: chat) in told.entries) {
          if (models._concerns(chat, decisionId, standing, cards: cards) ||
              chat.awaitsDecision(decisionId)) {
            _toChat(chatId, fact);
          }
        }
      case _PageMoved(:final pageId, :final standing):
        for (final MapEntry(key: chatId, value: chat) in told.entries) {
          if (chat.holdsPage(pageId) ||
              chat.awaitsPage(pageId) ||
              ChatModels._isOwn(chatId, standing)) {
            _toChat(chatId, fact);
          }
        }
      // A stream's own, told to its chat as it's read, or once it holds what
      // an answer did.
      case _StateRead() || _CaughtUp():
    }
  }

  /// [fact] for chat [chatId]: told in its turn once its model went, kept
  /// till then; one that moved a record on its way, as it comes
  /// ([_recordIn]).
  void _toChat(int chatId, _Fact fact) {
    final chat = told[chatId];
    if (chat == null) return;
    if (!chat.modeled) {
      chat.waiting.add(fact);
      // Its model goes now.
      if (chat.isMovedBy(fact)) chat.moved();
      return;
    }
    if (switch (fact) {
      _DecisionMoved(:final decisionId) => chat.awaitsDecision(decisionId),
      _PageMoved(:final pageId) => chat.awaitsPage(pageId),
      _ => false,
    }) {
      unawaited(_recordIn(chatId, chat, fact) ?? Future<void>.value());
      return;
    }
    _step(chatId, () async {
      if (identical(told[chatId], chat)) await _apply(chatId, chat, fact);
    });
  }

  /// Tells chat [chatId] [fact], none older than what [chat] holds: a
  /// turn, its new items or a page as soon as it's read, the decisions
  /// and pages it holds newly after it, each as it's read (S523;
  /// chat-open/p1 A).
  Future<void> _apply(int chatId, _Told chat, _Fact fact) async {
    switch (fact) {
      case _TailMoved():
        final caughtUp = models.list.caughtUp(chatId);
        if (chat.caughtUp == caughtUp) return;
        chat.caughtUp = caughtUp;
        _add(
          ChatModelEvent(
            kind: ChatModelEventKind.caughtUp,
            chatId: chatId,
            caughtUp: caughtUp,
          ),
        );
      // Its tail's items its model or turn holds, and the records' lines its
      // model holds, never go twice.
      case _Items(:final told?) when told <= chat.tailUpTo:
        return;
      case _Items(
        :final removed,
        :final pulled,
        :final told,
        :final threadEnds,
        :final again,
      ):
        // One told again goes in place of the one the model holds.
        final ids = told == null && !again ? chat.modelIds : null;
        removed.forEach(chat.threadCalls.remove);
        final stopped = {for (final call in threadEnds) call.id};
        final items = [
          for (final item in fact.items)
            if (ids == null || !ids.contains(item.id))
              chat.toldOf(item, stopped: stopped.contains(item.id)),
          for (final call in threadEnds) ?chat.endOf(call),
        ];
        if (items.isEmpty && removed.isEmpty && pulled.isEmpty) return;
        final records = _newRecords(chat, ChatModels._refsIn(items));
        _add(
          ChatModelEvent(
            kind: ChatModelEventKind.items,
            chatId: chatId,
            // A live line, which no read gave out, with its send's id, or
            // none of a loop's Stop (S531; SendOnce.withSendId).
            items: [
              for (final item in items)
                ?models.agents.sendOnce.withSendId(ChatModels.cut(item)),
            ],
            removedIds: removed,
            pulledIds: pulled,
            follows: records == null ? null : chat.following,
          ),
        );
        _bringNew(chatId, chat, records);
      case _Part(:final kind, :final seq) when seq <= (chat.seqs[kind] ?? -1):
        return;
      case _Part(
        kind: _Kind.turn,
        :final seq,
        :final value,
        :final serial,
        :final told,
      ):
        chat.seqs[_Kind.turn] = seq;
        final turn = value! as ChatTurn;
        if (chat.holdsTurn(serial, turn)) return;
        if (told != null && told > chat.tailUpTo) chat.tailUpTo = told;
        chat
          ..serial = serial
          ..top = _Told.topOf(turn);
        final refs = ChatModels._refsIn(turn.items);
        // The turn's decisions and pages are exactly its own: those it no
        // longer holds go with the old one.
        chat.decisions.retainAll(refs.decisions);
        chat.pages.retainAll(refs.pages);
        // What the app lets go of with the old turn comes whole again.
        chat.cards.keep(chat.decisions, chat.holdsPage);
        final records = _newRecords(chat, refs);
        _add(
          ChatModelEvent(
            kind: ChatModelEventKind.turn,
            chatId: chatId,
            turn: ChatModels._sent(turn),
            follows: chat.following,
          ),
        );
        _bringNew(chatId, chat, records);
      case _Part() || _StateChange() || _StateRead():
        _tellPart(chatId, chat, fact);
      case _DecisionMoved():
        unawaited(_recordIn(chatId, chat, fact) ?? Future<void>.value());
      // One on its way since it moved.
      case _PageMoved(:final pageId) when chat.awaitsPage(pageId):
        unawaited(_recordIn(chatId, chat, fact) ?? Future<void>.value());
      case _PageMoved(:final pageId, :final seq, :final standing):
        final moved = models._pageMoved[pageId];
        if ((!chat.holdsPage(pageId) && !ChatModels._isOwn(chatId, standing)) ||
            _Told.superseded(seq, moved: moved) ||
            _Told.holdsLatest(
              seq,
              told: chat.pageSeqs[pageId],
              moved: moved,
            )) {
          return;
        }
        chat.pageSeqs[pageId] = seq;
        if (standing == null) return;
        // One the chat came to hold is told as one it holds, its card whole
        // (S527); one that left it, dropped or taken by another, is told
        // once more, its row saying so, and is followed no more unless the
        // turn holds it.
        final held = chat.holdsPage(pageId);
        chat.ownIf(chatId, pageId, standing);
        final records = _newRecords(chat, (
          decisions: standing.questionsFor(cards: cards).toSet(),
          pages: const {},
        ));
        _tellPage(
          chatId,
          chat,
          fact,
          follows: records == null ? null : chat.following,
          whole: !held,
        );
        if (!chat.holdsPage(pageId)) chat.cards.forgetPage(pageId);
        _bringNew(chatId, chat, records);
      case _CaughtUp(:final answerKey):
        _add(
          ChatModelEvent(
            kind: ChatModelEventKind.follows,
            chatId: chatId,
            follows: chat.following,
            answerKey: answerKey,
          ),
        );
      case _Listing():
    }
  }

  /// Tells chat [chatId] [fact], a part of its model as it's read, or as it
  /// changes, or a change of its state, none older than what [chat] holds.
  /// A part on its way is marked as it goes (S643), or goes no more, when
  /// its app holds it as it stands, which the stream says ([_arrived]).
  void _tellPart(int chatId, _Told chat, _Fact fact) {
    final waits =
        fact is _Part &&
        fact.kind == _Kind.map &&
        _heldMaps.containsKey(chatId);
    if (fact case _Part(:final kind, :final seq)
        when seq <= (chat.seqs[kind] ?? -1) ||
            (waits && seq <= (_heldMaps[chatId]?.seq ?? -1))) {
      return;
    }
    final first = chat.follows.contains(fact.part);
    // A map that waits is marked as it goes, but for one its app may hold,
    // which waits for none.
    final mark = first && !(waits && chat.named.map == null)
        ? _markOf(chatId, fact)
        : null;
    if (mark != null && chat.named.holds(mark)) {
      if (waits) _heldMaps.remove(chatId);
      chat.takes(fact, mark: mark);
      _arrived(chatId, chat, fact.part!, asHeld: true);
      _tellHeldStates(chatId, chat);
      return;
    }
    switch (fact) {
      // Held till every model went, the latest read alone (S617).
      case _Part(kind: _Kind.map) when waits:
        _heldMaps[chatId] = fact;
        _wholeIfIn(chatId, chat);
      case _Part(kind: _Kind.map, :final value):
        final now = value! as ChatMap;
        // As the first, for a model that named it on its way: whole, or
        // what it grew by, for an app that holds it till then (S643).
        final change = switch (chat.map) {
          final before? => mapChange(before, now),
          null => marks?.grown(chatId, now, chat.named.map) ?? now,
        };
        chat.takes(fact, mark: mark);
        if (change != null) {
          _add(
            ChatModelEvent(
              kind: ChatModelEventKind.map,
              chatId: chatId,
              map: change,
            ),
            brings: first,
          );
        }
        _arrived(chatId, chat, ChatModelPart.map);
      case _Part(:final kind, :final value):
        chat.takes(fact, mark: mark);
        _add(brings: first, switch (kind) {
          _Kind.draft => ChatModelEvent(
            kind: ChatModelEventKind.draft,
            chatId: chatId,
            draft: value as ChatDraft?,
          ),
          _Kind.threads => ChatModelEvent(
            kind: ChatModelEventKind.threads,
            chatId: chatId,
            threads: value as List<ChatThread>?,
          ),
          _Kind.screen => ChatModelEvent(
            kind: ChatModelEventKind.screen,
            chatId: chatId,
            screenText: value as String?,
          ),
          _Kind.history => ChatModelEvent(
            kind: ChatModelEventKind.historyExpiry,
            chatId: chatId,
            historyExpiresAt: value as DateTime?,
          ),
          _Kind.answered => ChatModelEvent(
            kind: ChatModelEventKind.answered,
            chatId: chatId,
            answeredThreads: value as List<AnsweredThread>?,
          ),
          _Kind.goal => ChatModelEvent(
            kind: ChatModelEventKind.goal,
            chatId: chatId,
            goal: (value as GoalStand?)?.goal,
            loop: value?.loop,
          ),
          _Kind.turn || _Kind.map => throw StateError('told above'),
        });
        if (kind.part case final part?) _arrived(chatId, chat, part);
      // One told while its state is on its way waits for it, as it may
      // be told after the read the state comes from.
      case _StateChange() when chat.follows.contains(ChatModelPart.state):
        chat.heldStates.add(fact);
      case _StateChange(:final told) when told <= chat.stateUpTo:
        return;
      case _StateChange(:final event):
        _add(
          ChatModelEvent(
            kind: ChatModelEventKind.state,
            chatId: chatId,
            stateChange: event,
          ),
        );
      // Its model's state, whole, as state.watch's snapshot tells one
      // (chat-open/p1 A), then the changes told after its read.
      case _StateRead(:final state):
        chat.takes(fact, mark: mark);
        _add(
          brings: true,
          ChatModelEvent(
            kind: ChatModelEventKind.state,
            chatId: chatId,
            stateChange: StateEvent(
              kind: StateEventKind.snapshot,
              blocks: state.blocks,
              seenAt: state.seenAt,
              units: state.units,
              earlierUnits: state.earlierUnits,
              lands: state.lands,
              closedAt: state.closedAt,
            ),
          ),
        );
        _arrived(chatId, chat, ChatModelPart.state);
        _tellHeldStates(chatId, chat);
      default:
        throw StateError('no part: $fact');
    }
  }

  /// Tells chat [chatId] the changes of its state told while it was on its
  /// way, once it's in; none while it isn't.
  void _tellHeldStates(int chatId, _Told chat) {
    if (chat.follows.contains(ChatModelPart.state)) return;
    final held = [...chat.heldStates];
    chat.heldStates.clear();
    for (final change in held) {
      _tellPart(chatId, chat, change);
    }
  }

  /// The records of [refs], those of a turn, of its new items or of a
  /// page's questions, that [chat] holds not yet, which it holds from now,
  /// on their way to it after the event that holds them (S523;
  /// chat-open/p1 A): its model names its records on their way till each
  /// is in. Null for none.
  ({_Coming coming, List<int> decisions, List<int> pages})? _newRecords(
    _Told chat,
    ({Set<int> decisions, Set<int> pages}) refs,
  ) {
    // One the model holds already, as the chat's own, went before.
    final pages = [
      for (final pageId in refs.pages)
        if (!chat.holdsPage(pageId)) pageId,
    ];
    chat.pages.addAll(refs.pages);
    final decisions = [
      for (final decisionId in refs.decisions)
        if (chat.decisions.add(decisionId)) decisionId,
    ];
    if (pages.isEmpty && decisions.isEmpty) return null;
    final coming = _Coming.event();
    chat
      ..coming.add(coming)
      ..follows.add(ChatModelPart.records);
    return (coming: coming, decisions: decisions, pages: pages);
  }

  /// Reads [records], an event's new ones ([_newRecords]), after it,
  /// outside its chat's steps, and tells each as it's read.
  void _bringNew(
    int chatId,
    _Told chat,
    ({_Coming coming, List<int> decisions, List<int> pages})? records,
  ) {
    if (records case (:final coming, :final decisions, :final pages)) {
      unawaited(
        _bring(chatId, chat, coming, pages: pages, decisions: decisions),
      );
    }
  }
}

/// The records of a chat's model, of an event that holds them newly (a
/// turn, its new items or a page that moved), or of a page of its
/// history, on their way to a device's stream (chat-open/p1 A; S523): each
/// till it's told at its latest, or found gone.
final class _Coming {
  /// Its model's, whose pages are still being listed.
  _Coming.model()
    : isModel = true,
      isEvent = false,
      listed = false,
      before = null,
      fillKey = null;

  /// Those an event holds newly, a turn, its new items or a page that
  /// moved, which its model names on their way as its own (S523).
  _Coming.event()
    : isModel = false,
      isEvent = true,
      listed = true,
      before = null,
      fillKey = null;

  /// Those of a page of its history, read with the cursor [before] or for
  /// the fill [fillKey].
  _Coming.page({required this.before, required this.fillKey})
    : isModel = false,
      isEvent = false,
      listed = true;

  final bool isModel;
  final bool isEvent;
  final String? before;
  final String? fillKey;

  /// Whether each of its pages was asked for.
  bool listed;

  /// The decisions and the pages still on their way.
  final decisions = <int>{};
  final pages = <int>{};

  /// Each decision and page asked for it, none read for it twice.
  final ({Set<int> decisions, Set<int> pages}) asked = (
    decisions: {},
    pages: {},
  );

  /// How many of its decisions and pages came, but those gone.
  var decisionsIn = 0;
  var pagesIn = 0;

  /// Whether none is on its way.
  bool get isIn => listed && decisions.isEmpty && pages.isEmpty;
}

/// Where a turn begins, as a stream told it ([_Told.topOf]).
typedef _TurnTop = ({String? first, String? before, String? fillKey});

/// What a device's stream told of one chat.
final class _Told {
  /// Whether its model went; till then, what comes for it waits here.
  var modeled = false;
  final waiting = <_Fact>[];

  /// Whether its model waits for its live tail to open (S301), and done
  /// once it did or settled not to.
  var deferred = false;
  final tailOpened = Completer<void>();

  /// Its model's build's clock, from when its stream wanted it to its model
  /// told (S342).
  _BuildClock? clock;

  /// Whether the server was caught up with it, as told (S301).
  bool? caughtUp;

  /// The number of the kept turn it told, null for one read with none, and
  /// where what it told of it begins.
  int? serial;
  _TurnTop? top;

  /// Where [turn] begins: its first item, the cursor of the page above it,
  /// and the key of the fill it leaves to read, none for one that holds its
  /// own. A kept turn's fill for another view begins elsewhere, or is read
  /// by another key.
  static _TurnTop topOf(ChatTurn turn) => (
    first: turn.items.firstOrNull?.id,
    before: turn.before,
    fillKey: turn.fillKey,
  );

  /// How many of its tail's items its model or turn holds, and of the
  /// state's changes its model's state does: none of those goes again.
  var tailUpTo = 0;
  var stateUpTo = 0;

  /// The ids of its model's items, till what came for it as it was built
  /// is told: a line of the records it holds never goes twice.
  Set<String>? modelIds;

  /// The calls of the chat's threads it told running (S279), by their ids,
  /// as told: its turn never holds them, as its chat's pages leave its
  /// threads out.
  final threadCalls = <String, ChatItem>{};

  /// [item], one of its tail's items, as it goes to it: a call of a thread
  /// that stopped as it came, [stopped], whole and no longer running, as it
  /// holds it now (S279); one still running, as it is, kept till it stops
  /// ([endOf]); each other as it is, its turn holding each of its chat's
  /// own.
  ChatItem toldOf(ChatItem item, {required bool stopped}) {
    if (item.threadId == null) return item;
    if (stopped) {
      threadCalls.remove(item.id);
      return item.copyWith(running: false);
    }
    if (RunningCalls.runs(item)) threadCalls[item.id] = item;
    return item;
  }

  /// [call], a call of a thread that stopped, as it told it, no longer
  /// running; none for one it doesn't hold, which it never told, or told
  /// whole as it stopped ([toldOf]).
  ChatItem? endOf(ChatItem call) =>
      threadCalls.remove(call.id)?.copyWith(running: false);

  /// What its app holds of it, by the mark it gave as its stream opened
  /// (S643): none for a chat it didn't name.
  ChatMark named = ChatMark.none;

  /// What its app holds of it now as it was sent, and that mark as the app
  /// last took it.
  ChatMark mark = ChatMark.none;
  String markTold = '';

  /// Its turn's digests as last read to compare it with [named]'s, and
  /// done once it moves while its app's copy is compared
  /// ([_Client._standing]); null else.
  ({String turn, String foot})? turnRead;
  Completer<void>? moves;

  /// Whether its turn is awaited whole, to compare it with [named]'s
  /// ([_Client._standing]; S819).
  var awaitsWhole = false;

  /// Whether [fact] moves it as its app's copy is compared: not that the
  /// server only caught up with it, which every answer says, nor that the
  /// turn compared is kept whole now, or is told as kept.
  bool isMovedBy(_Fact fact) => switch (fact) {
    _TailMoved() => false,
    _Part(kind: _Kind.turn, :final serial, :final value) =>
      !awaitsWhole && !holdsTurn(serial, value! as ChatTurn),
    _ => true,
  };

  /// Whether the kept turn numbered [serial], [turn] as read, is the one it
  /// holds, from the same place on: a view that moved left what fills it as
  /// it was (S614).
  bool holdsTurn(int? serial, ChatTurn turn) =>
      serial != null && serial == this.serial && topOf(turn) == top;

  /// It moves, goes, or isn't as its app holds it: its records are compared
  /// no more.
  void moved() {
    if (moves case final moves? when !moves.isCompleted) moves.complete();
  }

  /// The digests of the turn its model sent, and of each record told since
  /// by its name, till they're all in, when they're marked together; null
  /// then, once either changed, and for an app that takes no mark.
  ({String turn, String foot, Map<String, String> records})? sent;

  /// The name of a decision and of a page among [sent]'s records.
  static String decisionName(int id) => 'd$id';
  static String pageName(int id) => 'p$id';

  /// An event of [kind] changes what its app holds of it: what it changes
  /// is marked no more ([ChatMark.changedBy]), nor will its turn be once
  /// its records are in.
  void changed(ChatModelEventKind kind) {
    final parts = ChatMark.changedBy(kind);
    if (parts.contains(MarkedPart.turn)) sent = null;
    mark = mark.without(parts);
  }

  /// Holds [fact], a part of its model as read, told or as its app holds it
  /// already: [mark] it, when it's the first.
  void takes(_Fact fact, {ChatMark? mark}) {
    if (mark != null) this.mark = this.mark.holding(mark);
    switch (fact) {
      case _Part(:final kind, :final seq, :final value):
        seqs[kind] = seq;
        if (kind == _Kind.map) map = value! as ChatMap;
      case _StateRead(:final told):
        stateUpTo = told;
      default:
        throw StateError('not a part of a model: $fact');
    }
  }

  /// The map it told, which a change is told against.
  ChatMap? map;

  /// What it told of each decision and page, to a stream that takes
  /// cards (S527): what moves of one it holds is told as what moved.
  final cards = CardsTold();

  /// The decisions and pages its turn holds, as told, a page's questions
  /// among the decisions.
  final decisions = <int>{};
  final pages = <int>{};

  /// The pages the chat holds, which its agent hasn't dropped, as told
  /// (S166): its model holds them, its turn's cards and lines of them or
  /// not.
  final own = <int>{};

  /// Whether its model holds page [pageId]: one its turn holds, or one of
  /// its chat's own.
  bool holdsPage(int pageId) => pages.contains(pageId) || own.contains(pageId);

  /// Holds page [pageId] as the chat's own while [standing], the page as
  /// told, is one chat [chatId] holds undropped; else as the turn's alone.
  /// A page unread holds as it was, unless [read] is its model's, which
  /// holds none it couldn't read.
  void ownIf(
    int chatId,
    int pageId,
    HeldPage? standing, {
    bool read = false,
  }) {
    if (ChatModels._isOwn(chatId, standing)) {
      own.add(pageId);
    } else if (standing != null || read) {
      own.remove(pageId);
    }
  }

  /// Where the reads it told stood, by what they read: none older goes.
  final seqs = <_Kind, int>{};
  final decisionSeqs = <int, int>{};
  final pageSeqs = <int, int>{};

  /// The parts of its model on their way (chat-open/p1 A), as its model
  /// and the `follows` after it named them.
  final follows = <ChatModelPart>{};

  /// [follows], in the order the parts are named.
  List<ChatModelPart> get following => [
    for (final part in ChatModelPart.values)
      if (follows.contains(part)) part,
  ];

  /// What runs once every part of its model is in: its build's time's
  /// record (S342).
  void Function()? onWhole;

  /// What runs once its model went: the reads of the records of its
  /// history's pages asked for before ([_Client.bringPage]).
  final onModel = <void Function()>[];

  /// The changes of its state told while its state was on its way, which
  /// come after it.
  final heldStates = <_StateChange>[];

  /// The records on their way to it (chat-open/p1 A): its model's, and
  /// those of each page of its history its device's app read.
  final coming = <_Coming>[];

  /// The pages on their way that were read, by id, each waiting for its
  /// questions on theirs.
  final parked = <int, _PageMoved>{};

  /// Whether decision [decisionId] is on its way to it.
  bool awaitsDecision(int decisionId) =>
      coming.any((each) => each.decisions.contains(decisionId));

  /// Whether page [pageId] is on its way to it.
  bool awaitsPage(int pageId) =>
      coming.any((each) => each.pages.contains(pageId));

  /// Decision [decisionId] is on its way no more: told at its latest, or,
  /// with no [held], gone.
  void decisionIn(int decisionId, {required bool held}) {
    for (final each in coming) {
      if (each.decisions.remove(decisionId) && held) each.decisionsIn++;
    }
  }

  /// Page [pageId] is on its way no more, as [decisionIn] says.
  void pageIn(int pageId, {required bool held}) {
    for (final each in coming) {
      if (each.pages.remove(pageId) && held) each.pagesIn++;
    }
  }

  /// Whether a read of [seq] of one that last moved at [moved], null for
  /// none heard, began before that move, whose own read tells it
  /// (chat-open/p1 A).
  static bool superseded(int seq, {required int? moved}) =>
      moved != null && seq < moved;

  /// Whether a read of [seq] of one it holds, told at [told] and last moved
  /// at [moved], has nothing newer to tell (chat-open/p1 A): it told it
  /// since that move. Null for none told, or moved.
  static bool holdsLatest(int seq, {required int? told, required int? moved}) =>
      told != null && (seq <= told || (moved ?? -1) < told);
}

/// What moved, as the streams take it.
sealed class _Fact {
  const _Fact();

  /// The part of a model it is, which may come after it (chat-open/p1 A);
  /// null for one a model always holds, and for what's no part.
  ChatModelPart? get part => null;
}

/// A chat whose live tail opened, settled not to, or went (S301).
final class _TailMoved extends _Fact {
  const _TailMoved(this.chatId);

  final int chatId;
}

/// A chat that came to the list, or left it.
final class _Listing extends _Fact {
  const _Listing(this.chatId, {required this.listed});

  final int chatId;
  final bool listed;
}

/// A chat's items, appended or in place of those with their ids, and the
/// ids of those that went or a `popAll` pulled back.
final class _Items extends _Fact {
  const _Items(
    this.chatId,
    this.items,
    this.removed,
    this.pulled, {
    this.told,
    this.threadEnds = const [],
    this.again = false,
  });

  final int chatId;
  final List<ChatItem> items;
  final List<String> removed;
  final List<String> pulled;

  /// The calls of the chat's threads that stopped (S279), each to settle
  /// where a device holds it, or to go whole, ended, with the call itself
  /// when that comes in [items] too.
  final List<ChatItem> threadEnds;

  /// The tail's, its number as its chat's kept turn took it; null for a
  /// line of the server's records.
  final int? told;

  /// Whether they are the turn's own, told again in their place, as one
  /// whose line proved a send typed (S307).
  final bool again;
}

/// What a chat's part reads now, the [seq]th read: its turn, with the
/// number of the kept turn it is, its map, draft, state, threads, screen,
/// history's date or the threads where its agent answered you (S356).
final class _Part extends _Fact {
  const _Part(
    this.chatId,
    this.kind,
    this.seq,
    this.value, {
    this.serial,
    this.told,
  });

  final int chatId;
  final _Kind kind;
  final int seq;
  final Object? value;
  final int? serial;

  /// A turn's: how many of its tail's items it holds.
  final int? told;

  @override
  ChatModelPart? get part => kind.part;
}

enum _Kind {
  turn,
  map,
  draft,
  threads,
  screen,
  history,
  answered,
  goal;

  /// The part of a model it is, which may come after it (chat-open/p1 A);
  /// null for one a model always holds.
  ChatModelPart? get part => switch (this) {
    map => ChatModelPart.map,
    threads => ChatModelPart.threads,
    screen => ChatModelPart.screen,
    history => ChatModelPart.historyExpiry,
    turn || draft || answered || goal => null,
  };
}

/// A change of a chat's state, as its stream tells it: a block with its
/// newest line alone, one gone, the seen mark or a unit.
final class _StateChange extends _Fact {
  const _StateChange(this.chatId, this.event, this.told);

  final int chatId;
  final StateEvent event;

  /// Its number among the state's changes.
  final int told;
}

/// A chat's state whole, as its model's read gave it, and how many of the
/// state's changes were told before it.
final class _StateRead extends _Fact {
  const _StateRead(this.state, this.told);

  final ChatState state;
  final int told;

  @override
  ChatModelPart get part => ChatModelPart.state;
}

/// A stream's copy of a chat holds all that the answer [answerKey] names
/// does ([_Client.catchUp]; S728).
final class _CaughtUp extends _Fact {
  const _CaughtUp(this.chatId, this.answerKey);

  final int chatId;
  final String answerKey;
}

/// The pages and decisions a chat's model, or a page of its history,
/// holds, each as it stood when read, with its read ([_Seen]), as no
/// stream brings them; null for one gone. A page's questions are among the
/// decisions.
final class _Records {
  const _Records({required this.pages, required this.decisions});

  final List<(int, _Seen<HeldPage?>)> pages;
  final List<(int, _Seen<ChatDecision?>)> decisions;
}

/// A decision as it stands now, the [seq]th read; null for one gone.
/// [whole], with its commits, for the streams that take no cards, else as
/// its card reads it, for those that do (S545).
final class _DecisionMoved extends _Fact {
  const _DecisionMoved(
    this.decisionId,
    this.seq,
    this.standing, {
    required this.whole,
  });

  final int decisionId;
  final int seq;
  final ChatDecision? standing;
  final bool whole;
}

/// A page as it stands now, the [seq]th read; null for one gone.
final class _PageMoved extends _Fact {
  const _PageMoved(this.pageId, this.seq, this.standing);

  final int pageId;
  final int seq;
  final HeldPage? standing;
}

/// The clock of one chat's model built for a device's stream (S342), from
/// when its stream wanted it to its model told: its stream's wait for the
/// server as it opened, if it was built then ([ready]), its wait for its
/// live tail to open, if it waited, then its wait behind its chat's steps
/// before it in its stream, each ending where the one before it ended;
/// then its reads, at once (S352), each from its own start to its end.
final class _BuildClock {
  _BuildClock({this.ready = Duration.zero});

  /// Its stream's wait for the server as it opened ([BuildPart.ready]).
  final Duration ready;

  final _watch = Stopwatch()..start();
  final _parts = <BuildPart, Duration>{};

  /// Where its last part before its reads ended.
  var _lapped = Duration.zero;

  /// What its map's part took, from its start to its end, as [mapRead]
  /// splits it.
  var _mapPart = Duration.zero;

  /// Whether it waits for its chat's live tail to open.
  var _waitsForTail = false;

  /// How its map's read went, once read.
  late MapRead map;

  /// Waits for its chat's live tail to open, from where its last part
  /// ended, as it was wanted.
  void waitsForTail() => _waitsForTail = true;

  /// Its build comes in its chat's steps: its wait for its tail ends, if
  /// it waited, and its wait behind those steps begins.
  void queued() {
    if (_waitsForTail) _add(BuildPart.tail, _lap());
    _waitsForTail = false;
  }

  /// Its build begins: its wait behind its chat's steps ends.
  void begins() => _add(BuildPart.queue, _lap());

  /// [read], its [part], timed from its own start (S352), run so that the
  /// recorded lines it reads count as [BuildPart.records] ([BuildTiming]),
  /// and, for [BuildPart.records] itself, its wait on the decisions' lock
  /// as [BuildPart.lock] ([CallTiming], which the lock's Serial tells),
  /// each in timings of the part's own, which what it leaves running after
  /// it never adds to.
  Future<T> timed<T>(BuildPart part, Future<T> Function() read) async {
    final waits = CallTiming();
    final lines = BuildTiming();
    final watch = Stopwatch()..start();
    try {
      return await waits.run(() => lines.run(read));
    } finally {
      final took = watch.elapsed;
      if (part == BuildPart.map) _mapPart = took;
      if (part == BuildPart.records) {
        _add(BuildPart.records, took);
        _add(BuildPart.lock, waits.lock(DecisionService.lockName));
      } else {
        final recorded = lines.lines < took ? lines.lines : took;
        _add(part, took - recorded);
        _add(BuildPart.records, recorded);
      }
    }
  }

  /// Its map's read went as [read], taking [took] of the part that waited
  /// for it, which ended: the rest of that part was its wait for the reads
  /// of the same map before it ([BuildPart.mapWait]).
  void mapRead(MapRead read, Duration took) {
    map = read;
    final waited = _mapPart > took ? _mapPart - took : Duration.zero;
    _add(BuildPart.map, -waited);
    _add(BuildPart.mapWait, waited);
  }

  /// The build of chat [chatId]'s model, [place]th on [device]'s
  /// [stream], whole now: its turn's [items], the [decisions] and [pages]
  /// it holds, and its map's [stretches].
  ModelBuild built(
    int chatId, {
    required String? device,
    required int stream,
    required int place,
    required int items,
    required int decisions,
    required int pages,
    required int stretches,
  }) => ModelBuild(
    chatId: chatId,
    device: device,
    stream: stream,
    place: place,
    took: ready + _watch.elapsed,
    parts: {
      for (final part in BuildPart.values)
        part: part == BuildPart.ready ? ready : _parts[part] ?? Duration.zero,
    },
    map: map,
    items: items,
    decisions: decisions,
    pages: pages,
    stretches: stretches,
  );

  /// Ends the part under way now, begun where the one before it ended, and
  /// gives what it took.
  Duration _lap() {
    final now = _watch.elapsed;
    final took = now - _lapped;
    _lapped = now;
    return took;
  }

  void _add(BuildPart part, Duration took) =>
      _parts[part] = (_parts[part] ?? Duration.zero) + took;
}

/// The reads of one chat's model (S352): its turn, map, state, threads,
/// screen and history's date, begun at once, each in its own time, each
/// holding what it read as it began, as the changes after it say. A
/// device's stream sends its model once its turn is in, with each part read
/// by then, and each other after it as it's read ([sent]; chat-open/p1 A),
/// its records each on its own ([_Client._modelRecords]); `chat.model`
/// sends it whole ([whole]). Each part's read gives the fact a stream tells
/// it by ([_Client._tellPart]).
final class _ModelReads {
  _ModelReads(
    this.models,
    this.chatId,
    this.told, {
    bool forStream = true,
    required bool recentUnits,
    this.clock,
  }) {
    turn = ChatModels._timed(
      clock,
      BuildPart.turn,
      () => models._turnOf(chatId),
    );
    parts = {
      ChatModelPart.map: _PartRead(
        ChatModels._timed(
          clock,
          BuildPart.map,
          () => models._openedMap(chatId),
        ).then((map) {
          clock?.mapRead(map.value.read, map.value.took);
          return _Part(chatId, _Kind.map, map.seq, map.value.map);
        }),
      ),
      ChatModelPart.state: _PartRead(
        ChatModels._timed(
          clock,
          BuildPart.state,
          () => models._stateOf(chatId, recentUnits: recentUnits),
        ).then((read) => _StateRead(read.state, read.told)),
      ),
      ChatModelPart.threads: _PartRead(
        ChatModels._timed(
          clock,
          BuildPart.threads,
          () => models._threadsOf(chatId),
        ).then(
          (threads) => _Part(chatId, _Kind.threads, threads.seq, threads.value),
        ),
      ),
      ChatModelPart.screen: _PartRead(
        ChatModels._timed(
          clock,
          BuildPart.screen,
          () => models._screenOf(chatId),
        ).then(
          (screen) => _Part(chatId, _Kind.screen, screen.seq, screen.value),
        ),
      ),
      ChatModelPart.historyExpiry: _PartRead(
        ChatModels._timed(
          clock,
          BuildPart.history,
          () => models._expiryOf(chatId, follows: forStream),
        ).then(
          (expiry) => _Part(chatId, _Kind.history, expiry.seq, expiry.value),
        ),
      ),
    };
    // Awaited where its model is: one that fails before is heard there.
    turn.ignore();
  }

  final ChatModels models;
  final int chatId;

  /// What the stream holds of the chat, or the read's own for `chat.model`.
  final _Told told;

  /// What times them; null for `chat.model`'s.
  final _BuildClock? clock;

  /// Its turn, as read; read again once it's kept whole, for an app that
  /// may hold it so ([_Client._standing]).
  late Future<_Seen<({ChatTurn turn, int? serial, int told})>> turn;

  /// Each of its parts but its records.
  late final Map<ChatModelPart, _PartRead> parts;

  /// The model once its turn is in, with each part read by then, which
  /// [told] then holds; the others named on their way, in [told] too, its
  /// records among them, and its map, read or not, while [mapWaits] then
  /// (S617). A part that failed by then fails it.
  ///
  /// Those of its parts that [markOf] marks as [told] names them, its app
  /// holds as they stand ([asHeld]; S643): each is left out. When it holds
  /// the turn and its records so too, [held], the model is what `held`
  /// tells of it: its records aren't on their way, and each part that isn't
  /// as its app holds it is, read or not, but those `held` always tells.
  Future<({ChatModel model, List<ChatModelPart> asHeld})> sent({
    required bool held,
    required bool Function() mapWaits,
    required ChatMark? Function(_Fact fact) markOf,
  }) async {
    final model = models._modelOf(chatId, await turn, told, held: held);
    if (!held) told.follows.add(ChatModelPart.records);
    final asHeld = <ChatModelPart>[];
    for (final MapEntry(key: part, value: read) in parts.entries) {
      if (read.error case final error?) {
        Error.throwWithStackTrace(error, read.stack ?? StackTrace.current);
      }
      final waits =
          part == ChatModelPart.map && mapWaits() ||
          held &&
              part != ChatModelPart.screen &&
              part != ChatModelPart.historyExpiry;
      final fact = read.fact;
      final named = told.named != ChatMark.none;
      final mark = fact == null || waits && !named ? null : markOf(fact);
      if (mark != null && told.named.holds(mark)) {
        told.takes(fact!, mark: mark);
        asHeld.add(part);
      } else if (fact != null && !waits) {
        told.takes(fact, mark: mark);
        _fold(model, fact);
      } else {
        told.follows.add(part);
      }
    }
    return (model: model..follows = told.following, asHeld: asHeld);
  }

  /// The model with every part in, none on its way, its records read once
  /// its turn is, whole or, with [cards], as their cards read them. Each
  /// part is awaited in turn: one that fails before another is awaited
  /// fails it there, none left unheard.
  Future<ChatModel> whole({
    required bool cards,
    bool holdsNone = false,
  }) async {
    final turn = await this.turn;
    final model = models._modelOf(chatId, turn, told);
    final reading = models._recordsOf(
      chatId,
      told,
      turn.value.turn.items,
      cards: cards,
    )..ignore();
    for (final read in parts.values) {
      final fact = await read.read;
      told.takes(fact);
      _fold(model, fact);
    }
    final records = await reading;
    return model
      ..decisions = [
        for (final (_, decision) in records.decisions)
          if (decision.value case final held?)
            cards ? RecordCards.decision(held) : held,
      ]
      ..pages = [
        for (final (pageId, page) in records.pages)
          if (page.value case final held?
              when told.holdsPage(pageId) &&
                  ChatModels.shows(held, holdsNone: holdsNone))
            ?held.sent(cards: cards),
      ]
      ..follows = const [];
  }

  /// Puts [fact], one of its parts as read, which [told] took, in [model].
  /// Its own `copyWith` would copy each item of its turn for each.
  static void _fold(ChatModel model, _Fact fact) {
    switch (fact) {
      case _Part(kind: _Kind.map, :final value):
        model.map = value! as ChatMap;
      case _Part(kind: _Kind.threads, :final value):
        model.threads = value! as List<ChatThread>;
      case _Part(kind: _Kind.screen, :final value):
        model.screenText = value as String?;
      case _Part(kind: _Kind.history, :final value):
        model.historyExpiresAt = value as DateTime?;
      case _StateRead(:final state):
        model.state = state;
      default:
        throw StateError('not a part of a model: $fact');
    }
  }

  /// The build of [model], as [sent] gave it, once every part is in, its
  /// [records] too, on [clock]: what it holds counted as its reads gave it.
  ModelBuild built(
    _BuildClock clock,
    ChatModel model,
    _Coming records, {
    required String? device,
    required int stream,
    required int place,
  }) {
    final map = parts[ChatModelPart.map]!.fact as _Part?;
    return clock.built(
      chatId,
      device: device,
      stream: stream,
      place: place,
      items: model.turn.items.length,
      decisions: records.decisionsIn,
      pages: records.pagesIn,
      stretches: (map?.value as ChatMap?)?.stretches.length ?? 0,
    );
  }
}

/// One part's read of a model ([_ModelReads]): the fact it gave, once it
/// did, or how it failed.
final class _PartRead {
  _PartRead(this.read) {
    read.then<void>(
      (fact) => this.fact = fact,
      onError: (Object error, StackTrace stack) {
        this.error = error;
        this.stack = stack;
      },
    );
  }

  final Future<_Fact> read;
  _Fact? fact;
  Object? error;
  StackTrace? stack;
}

/// What a read gave, and where it stands among the reads: the [seq]th to
/// complete.
final class _Seen<T> {
  const _Seen(this.value, this.seq);

  final T value;
  final int seq;
}

/// The reads of one thing, one under way and one waiting behind it at
/// most: a read asked while one is under way waits for it, then reads once
/// for all who asked meanwhile, so that each sees what moved before it
/// asked, and none reads twice.
final class _Reads<T> {
  _Reads(this._read, this._models);

  final Future<T> Function() _read;
  final ChatModels _models;
  Future<_Seen<T>>? _underWay;
  Future<_Seen<T>>? _waiting;

  /// Whether no read is under way, nor waits.
  bool get idle => _underWay == null && _waiting == null;

  /// Whether a read waits behind the one under way: the next one asked
  /// is that one.
  bool get waits => _waiting != null;

  /// Done once the read under way now is, however it ended; at once with
  /// none.
  Future<void> get settled =>
      _underWay?.then<void>((_) {}, onError: (Object _) {}) ??
      Future<void>.value();

  Future<_Seen<T>> next() => nextWith(_read);

  /// The next read, as [next] has it, begun through [read] when one
  /// begins for it: one of many things read together, this among them
  /// (S352), which a read asked meanwhile waits for, as for its own. One
  /// that waits already is taken as it is.
  Future<_Seen<T>> nextWith(Future<T> Function() read) {
    if (_waiting case final waiting?) return waiting;
    final before = _underWay;
    if (before == null) return _begin(read);
    return _waiting = before.then<void>((_) {}, onError: (Object _) {}).then((
      _,
    ) {
      _waiting = null;
      return _begin(read);
    });
  }

  /// Begins a read through [read], numbered as it begins: what moved
  /// after it is numbered after, so that a read under way as it moved,
  /// done later, never goes over it.
  Future<_Seen<T>> _begin(Future<T> Function() read) {
    final seq = ++_models._seq;
    final under = _underWay = () async {
      return _Seen(await read(), seq);
    }();
    unawaited(
      under.then<void>((_) {}, onError: (Object _) {}).whenComplete(() {
        if (identical(_underWay, under)) _underWay = null;
      }),
    );
    return under;
  }
}

/// A chat's live lines' runs (S238), stamped as its pages will stamp them:
/// from its transcript's items alone, its turn's then its tail's, in their
/// order, from where its turn's lead says the run is open. Ruddr's own
/// lines, as each is marked ([isRuddrs]; S242), are none of a run's,
/// whenever they come, but one under a transcript line's id, which carries
/// that line's stamp. A line told again by its id keeps its place; one its
/// tail takes back, or brings anew, has the lines after it told again
/// where their places moved.
final class _LiveRuns {
  _LiveRuns(ChatTurn turn)
    : _run = turn.before == null ? noRun : runOfLead(turn.lead) {
    for (final item in turn.items) {
      // One of Ruddr's lines that carries a stamp stands for a transcript
      // line's place, whose id it has.
      if (!isRuddrs(item) || item.runAt != null) _transcript.add(item);
    }
    _fold();
  }

  final OpenRun? _run;

  /// The transcript's items, in their order, and Ruddr's lines that stand
  /// in a transcript line's place.
  final _transcript = <ChatItem>[];

  /// Each of [_transcript]'s items by its id, stamped as the last fold
  /// placed it.
  var _stamped = <String, ChatItem>{};

  /// Whether a transcript item left [_transcript] since the last fold
  /// ([remove]): the places after it move at the next [take], with or
  /// without items of its own, as a running call its result takes out.
  var _left = false;

  /// [items], the tail's or Ruddr's own lines, each stamped, after the
  /// items told before them whose places the tail's moved, or a transcript
  /// item taken out since, restamped. One of Ruddr's lines carries the
  /// stamp of the transcript line whose id it has, and none for another.
  List<ChatItem> take(List<ChatItem> items) {
    final transcript = [
      for (final item in items)
        if (!isRuddrs(item)) item,
    ];
    final before = _stamped;
    final folds = transcript.isNotEmpty || _left;
    if (folds) {
      for (final item in transcript) {
        final at = _transcript.indexWhere((each) => each.id == item.id);
        if (at < 0) {
          _transcript.add(item);
        } else {
          _transcript[at] = item;
        }
      }
      _fold();
      _left = false;
    }
    final told = {for (final item in transcript) item.id};
    return [
      if (folds)
        for (final MapEntry(key: id, value: item) in _stamped.entries)
          if (!told.contains(id))
            if (before[id] case final was?
                when was.runId != item.runId || was.runAt != item.runAt)
              item,
      for (final item in items)
        if (!isRuddrs(item))
          _stamped[item.id] ?? item
        else if (_stamped[item.id] case final line? when line.runAt != null)
          item.copyWith(runId: line.runId, runAt: line.runAt)
        else
          item,
    ];
  }

  /// Takes the items by [ids] out; a transcript item among them moves the
  /// places after it at the next [take] ([_left]).
  void remove(Iterable<String> ids) {
    final gone = ids.toSet();
    if (gone.isEmpty) return;
    _transcript.removeWhere((item) {
      if (!gone.contains(item.id)) return false;
      if (!isRuddrs(item)) _left = true;
      return true;
    });
    _stamped.removeWhere((id, _) => gone.contains(id));
  }

  void _fold() {
    _stamped = {
      for (final item in RunStamper(_run).stampAll(_transcript)) item.id: item,
    };
  }
}
