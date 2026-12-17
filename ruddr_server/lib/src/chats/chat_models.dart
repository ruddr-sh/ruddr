import 'dart:async';

import '../agents/agent_service.dart';
import '../approvals/approval_lines.dart';
import '../decisions/decision_service.dart';
import '../generated/protocol.dart';
import '../serial.dart';
import '../state/state_service.dart';
import '../threads/thread_service.dart';
import '../timing/call_times.dart';
import '../timing/call_timing.dart';
import '../timing/model_build.dart';
import '../transcripts/chat_map.dart' show MapRead;
import '../transcripts/chat_tail.dart';
import '../transcripts/entry.dart' show RunningCalls;
import '../transcripts/page_lead.dart'
    show OpenRun, RunStamper, isRuddrs, noRun, runOfLead;
import '../transcripts/transcript_service.dart';
import '../transcripts/whole_at.dart';
import 'auto_resume.dart' show heldForLostConnection;
import 'chat_list.dart';
import 'chat_streams.dart' show attentionOf, mapChange;
import 'chat_views.dart';
import 'history_expiry.dart';

/// Every listed chat as it stands (S154; chats.watchModels), for each
/// device to draw a chat whole in its first frame: one stream per device,
/// of every chat not archived, each chat's model whole first, then only
/// what changes.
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
    this.screenWait = const Duration(seconds: 2),
    void Function(String message)? log,
  }) : _log = log ?? ((_) {});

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

  /// How long a read of an agent's screen waits before it goes without.
  final Duration screenWait;

  final void Function(String message) _log;

  /// How many characters of an item's text, summary or result a model
  /// sends, a bubble's aside; `chat.item` reads the rest.
  static const cutAt = modelCutAt;

  /// What moved, as each device's stream takes it.
  final _facts = StreamController<_Fact>.broadcast(sync: true);
  final _clients = <_Client>{};
  final _subscriptions = <StreamSubscription<Object?>>[];
  var _closed = false;

  /// How many devices' streams opened since it started, as each one's
  /// builds name their stream (S342).
  var _opened = 0;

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
  final _decisionReads = <int, _Reads<ChatDecision?>>{};
  final _pageReads = <int, _Reads<ChatPageState?>>{};

  /// Each listed chat's history's date, followed while it's listed.
  final _expiries = <int, Future<HistoryFollow?>>{};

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
  /// once its sources started.
  void start() {
    _subscriptions
      ..add(list.changes.listen(_onRow))
      ..add(list.tailEvents.listen(_onTail))
      ..add(
        transcripts.newestItems.listen(
          (told) => _items(
            told.chatId,
            // A run of tries' line stands for what each try draws (S244).
            [
              for (final item in told.event.items)
                if (!heldForLostConnection(agents, told.chatId, item)) item,
            ],
            removed: told.event.removedIds,
            pulled: told.event.pulledIds,
            told: told.told,
            ended: told.event.ended,
          ),
        ),
      )
      ..add(agents.liveLines.listen((live) => _items(live.chatId, [live.line])))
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
    if (threads case final threads?) {
      _subscriptions
        ..add(
          threads.chatLines.listen(
            (recorded) => _items(recorded.chatId, [recorded.line]),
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
  }

  Future<void> close() async {
    _closed = true;
    for (final client in [..._clients]) {
      client._close();
    }
    for (final subscription in _subscriptions) {
      await subscription.cancel();
    }
    _subscriptions.clear();
    for (final follow in _expiries.values) {
      await (await follow.catchError((Object _) => null))?.close();
    }
    _expiries.clear();
    await _facts.close();
  }

  /// Every chat not archived as it stands, then what changes, as
  /// `chats.watchModels` streams it: `listed` first, the chats the most
  /// recently active first; then each one's model whole, each begun in that
  /// order and told once it's built, none waiting for another chat's
  /// (S347); then each change of a chat, in the order it happens. No event
  /// of a chat comes before its model, and none of it after it went
  /// (`gone`). While the server starts, the stream waits for the chats'
  /// rows; if the server stops first, it ends with no error, for the app to
  /// open it again.
  /// [view], the device's largest view of a chat, joins the views each
  /// chat's fill fills while the stream is open (A170; [ChatViews]).
  Stream<ChatModelEvent> watch({ChatView? view}) {
    late final StreamController<ChatModelEvent> controller;
    _Client? client;
    Object? device;
    var cancelled = false;
    controller = StreamController<ChatModelEvent>(
      onListen: () async {
        // What it waits for the server before it begins, its models'
        // first part (S342).
        final opening = Stopwatch()..start();
        if (view != null) device = views?.heard(view);
        try {
          if (!agents.isLoaded) await agents.loaded;
          await list.ready;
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
        client = _Client(
          this,
          controller,
          device: ModelBuild.deviceOf(view?.form),
          stream: ++_opened,
        )..begin(ready: opening.elapsed);
      },
      onCancel: () async {
        cancelled = true;
        if (device case final device?) views?.left(device);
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
        (throw AgentException(
          kind: AgentErrorKind.notFound,
          message: 'chat $chatId\'s line there holds that item no longer',
        ));
  }

  /// Chat [chatId]'s model whole, as `chat.model` gives it (S154): built
  /// as a device's stream builds one, read once, for a chat the stream
  /// doesn't list, as an archived one. Nothing of it follows, and nothing
  /// is kept for it.
  ///
  /// Throws [AgentException] `notFound` for a chat this server doesn't
  /// have.
  Future<ChatModel> model(int chatId) async {
    if (!agents.isLoaded) await agents.loaded;
    if (agents.chat(chatId) == null) {
      throw AgentException(
        kind: AgentErrorKind.notFound,
        message: 'no chat $chatId',
      );
    }
    return _modelOf(chatId, _Told(), follows: false);
  }

  /// The page of chat [chatId]'s history ending at the cursor [before],
  /// above its current turn, as `chat.history` gives it (S154): its items
  /// cut as a model's are, and the decisions and pages its cards and lines
  /// hold, each as it stands, a page's questions among the decisions.
  ///
  /// Throws [AgentException]: `notFound` for a chat this server doesn't
  /// have, `invalid` for a cursor it didn't make.
  Future<ChatHistory> historyBefore(int chatId, String before) async {
    if (!agents.isLoaded) await agents.loaded;
    if (agents.chat(chatId) == null) {
      throw AgentException(
        kind: AgentErrorKind.notFound,
        message: 'no chat $chatId',
      );
    }
    final ChatPage page;
    try {
      page = await transcripts.page(chatId, before: before);
    } on FormatException catch (error) {
      throw AgentException(
        kind: AgentErrorKind.invalid,
        message: 'not a page cursor of chat $chatId: ${error.message}',
      );
    }
    return _historyOf(page);
  }

  /// The history above chat [chatId]'s turn that fills the devices' view
  /// (A170), as `chat.fill` gives it for the fill [key] names: a member's,
  /// whose model leaves it out, read now; its items cut as a model's are,
  /// with the decisions and pages they hold, as [historyBefore]'s, and the
  /// key it filled for ([ChatHistory.fillKey]). A key that isn't the one
  /// the server issues now is answered at once with none, and that key.
  ///
  /// Throws [AgentException] `notFound` for a chat this server doesn't
  /// have.
  Future<ChatHistory> fill(int chatId, String key) async {
    if (!agents.isLoaded) await agents.loaded;
    if (agents.chat(chatId) == null) {
      throw AgentException(
        kind: AgentErrorKind.notFound,
        message: 'no chat $chatId',
      );
    }
    final filled = await transcripts.fillOf(chatId, key);
    return (await _historyOf(filled.page)).copyWith(fillKey: filled.key);
  }

  /// [page] as a history sends it: its items cut, with the decisions and
  /// pages they hold, each as it stands: its pages read at once, then
  /// their questions with its decisions in one read ([_decisionsOf]).
  Future<ChatHistory> _historyOf(ChatPage page) async {
    final refs = _refsIn(page.items);
    final pages = <ChatPageState>[];
    final decisionIds = {...refs.decisions};
    for (final read in await Future.wait([
      for (final pageId in refs.pages) _pageOf(pageId),
    ])) {
      if (read.value case final page?) {
        pages.add(page);
        decisionIds.addAll(page.questions);
      }
    }
    final decisions = await _decisionsOf(decisionIds);
    return ChatHistory(
      items: [for (final item in page.items) cut(item)],
      before: page.before,
      lead: page.lead,
      decisions: [
        for (final decisionId in decisionIds) ?decisions[decisionId]!.value,
      ],
      pages: pages,
    );
  }

  /// Chat [chatId]'s map, one read for all who ask at once, after the one
  /// under way (S119): what a chat's stream tells of it too.
  Future<ChatMap> readMap(int chatId) async =>
      (await _mapsOf(chatId).next()).value.map;

  /// Chat [chatId]'s map's reads, each with how it went (S342).
  _Reads<({ChatMap map, MapRead read, Duration took})> _mapsOf(int chatId) =>
      _maps[chatId] ??= _Reads(() => transcripts.mapRead(chatId), this);

  /// [item] as a model and a history send it (S154): any but a bubble
  /// with a text, a summary or a result over [cutAt] characters, cut to
  /// them, the whole length of the longest said, for `chat.item` to read
  /// it whole by its [ChatItem.wholeAt] as it opens; any other whole, as
  /// one no transcript's line holds, which nothing could read whole.
  static ChatItem cut(ChatItem item) {
    if (item.wholeAt == null || !modelCuts(item)) return item;
    return item.copyWith(
      text: _cutText(item.text),
      toolSummary: _cutText(item.toolSummary),
      result: _cutText(item.result),
      wholeLength: longestOf(item),
    );
  }

  /// [text]'s first [cutAt] characters, never between the halves of a
  /// character outside the BMP; null for none.
  static String? _cutText(String? text) {
    if (text == null || text.length <= cutAt) return text;
    final code = text.codeUnitAt(cutAt - 1);
    return text.substring(
      0,
      code >= 0xD800 && code <= 0xDBFF ? cutAt - 1 : cutAt,
    );
  }

  // What each device's stream reads as it builds a model, and as its
  // chats move.

  /// Chat [chatId]'s model as it stands, and what [told] then holds of it;
  /// [follows] for a device's stream, which follows what moves of it, its
  /// parts timed on [clock] when given (S342). Its parts are read at once,
  /// each in its own time (S352): its records once its turn's items are
  /// in, the others from the start, each holding what it read as it
  /// began, as the changes after it say. It comes once the slowest is in.
  Future<ChatModel> _modelOf(
    int chatId,
    _Told told, {
    bool follows = true,
    _BuildClock? clock,
  }) async {
    final first = () async {
      final turn = await _timed(clock, BuildPart.turn, () => _turnOf(chatId));
      told
        ..serial = turn.value.serial
        ..tailUpTo = turn.value.told
        ..seqs[_Kind.turn] = turn.seq
        ..modelIds = {for (final item in turn.value.turn.items) item.id};
      final records = await _timed(
        clock,
        BuildPart.records,
        () => _recordsOf(chatId, told, turn.value.turn.items),
      );
      return (turn: turn, records: records);
    }();
    final maps = _timed(clock, BuildPart.map, () => _mapsOf(chatId).next());
    final states = _timed(clock, BuildPart.state, () => _stateOf(chatId));
    final threadses = _timed(
      clock,
      BuildPart.threads,
      () => _threadsOf(chatId),
    );
    final screens = _timed(clock, BuildPart.screen, () => _screenOf(chatId));
    final expiries = _timed(
      clock,
      BuildPart.history,
      () => _expiryOf(chatId, follows: follows),
    );
    // Each awaited below in turn: one that fails before another is
    // awaited fails the build there, none left unheard.
    for (final part in <Future<Object?>>[
      first,
      maps,
      states,
      threadses,
      screens,
      expiries,
    ]) {
      part.ignore();
    }
    final (:turn, records: (:pages, :decisions)) = await first;
    final map = await maps;
    clock?.mapRead(map.value.read, map.value.took);
    told
      ..map = map.value.map
      ..seqs[_Kind.map] = map.seq;
    final state = await states;
    told.stateUpTo = state.told;
    final threads = await threadses;
    told.seqs[_Kind.threads] = threads.seq;
    final screen = await screens;
    told.seqs[_Kind.screen] = screen.seq;
    final expiry = await expiries;
    told.seqs[_Kind.history] = expiry.seq;
    final draft = agents.draftOf(chatId);
    told.seqs[_Kind.draft] = ++_seq;
    final answered =
        this.decisions?.answeredIn(chatId) ?? const <AnsweredThread>[];
    told.seqs[_Kind.answered] = ++_seq;
    return ChatModel(
      chatId: chatId,
      turn: turn.value.turn,
      decisions: decisions,
      pages: pages,
      draft:
          draft ?? ChatDraft(text: '', at: DateTime.now().toUtc(), version: 0),
      map: map.value.map,
      state: state.state,
      threads: threads.value,
      answeredThreads: answered,
      screenText: screen.value,
      historyExpiresAt: expiry.value,
      caughtUp: list.caughtUp(chatId),
    );
  }

  /// [read], a model's [part], timed on [clock] when given (S342).
  static Future<T> _timed<T>(
    _BuildClock? clock,
    BuildPart part,
    Future<T> Function() read,
  ) => clock == null ? read() : clock.timed(part, read);

  /// The pages and decisions chat [chatId]'s model holds as they stand,
  /// [items] its turn's, and what [told] then holds of them.
  Future<({List<ChatPageState> pages, List<ChatDecision> decisions})>
  _recordsOf(int chatId, _Told told, List<ChatItem> items) async {
    // Held from here on, so what moves of them meanwhile waits for the
    // model, as no older than what it holds: the turn's, then every other
    // page the chat holds that its agent hasn't dropped (S166).
    final refs = _refsIn(items);
    final held = await this.decisions?.pages.heldBy(chatId) ?? const <int>[];
    told
      ..decisions.addAll(refs.decisions)
      ..pages.addAll(refs.pages)
      ..own.addAll(held);
    // Its pages read at once, then their questions with the turn's
    // decisions in one read, whose linked commits git reads once (S352).
    final pageIds = [
      ...{...refs.pages, ...held},
    ];
    final read = await Future.wait([
      for (final pageId in pageIds) _pageOf(pageId),
    ]);
    final pages = <ChatPageState>[];
    for (final (at, pageId) in pageIds.indexed) {
      final page = read[at];
      told.pageSeqs[pageId] = page.seq;
      // One that left the chat before its read stays only as the turn's.
      told.ownIf(chatId, pageId, page.value, read: true);
      if (page.value case final page? when told.holdsPage(pageId)) {
        pages.add(page);
        told.decisions.addAll(page.questions);
      }
    }
    final decisionIds = [...told.decisions];
    final standing = await _decisionsOf(decisionIds);
    final decisions = <ChatDecision>[];
    for (final decisionId in decisionIds) {
      final decision = standing[decisionId]!;
      told.decisionSeqs[decisionId] = decision.seq;
      if (decision.value case final decision?) decisions.add(decision);
    }
    return (pages: pages, decisions: decisions);
  }

  /// Chat [chatId]'s turn whole as a model sends it: as the transcripts
  /// keep it, its items cut, then the messages queued now, as a chat's
  /// stream's resync brought them: a session coming in, its agent's own
  /// queue, and what the server holds for it (§8.5, §9.4, §21).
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
          for (final item in turn.items) cut(item),
          ...(_stampers[chatId]?.take(queued) ?? queued),
        ],
      ),
      serial: read.value.serial,
      told: read.value.told,
    ), read.seq);
  }

  Future<_Seen<ChatDecision?>> _decisionOf(int decisionId) {
    final decisions = this.decisions;
    if (decisions == null) return Future.value(_Seen(null, ++_seq));
    return (_decisionReads[decisionId] ??= _Reads(
      () => decisions.standing(decisionId),
      this,
    )).next();
  }

  /// Decisions [decisionIds] as they stand, by id, each read as
  /// [_decisionOf] reads one, one read of a decision under way at a time
  /// (SPEC §12.5), the log saying when one is: one whose next read waits
  /// already takes it, as [_Reads.next] has it; the others are read
  /// together, in one read ([DecisionService.standingOf]; S352) once the
  /// reads of them under way are done, whose linked commits git reads
  /// once, and which each one's reads asked meanwhile wait for, as for one
  /// of its own.
  Future<Map<int, _Seen<ChatDecision?>>> _decisionsOf(
    Iterable<int> decisionIds,
  ) async {
    final decisions = this.decisions;
    if (decisions == null) {
      return {
        for (final id in {...decisionIds}) id: _Seen(null, ++_seq),
      };
    }
    final reads = {
      for (final id in decisionIds)
        id: _decisionReads[id] ??= _Reads(() => decisions.standing(id), this),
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
    // Those whose next read waits already take it; the others are read
    // together once the reads of them under way are done.
    final together = [
      for (final MapEntry(key: id, value: read) in reads.entries)
        if (!read.waits) id,
    ];
    final under = [for (final id in together) reads[id]!.settled];
    Future<Map<int, ChatDecision?>>? all;
    Future<ChatDecision?> readOf(int id) async => (await (all ??= () async {
      await Future.wait(under);
      return decisions.standingOf(together);
    }()))[id];
    final seen = {
      for (final MapEntry(key: id, value: one) in reads.entries)
        id: one.waits ? one.next() : one.nextWith(() => readOf(id)),
    };
    return {
      for (final MapEntry(key: id, value: read) in seen.entries) id: await read,
    };
  }

  Future<_Seen<ChatPageState?>> _pageOf(int pageId) {
    final decisions = this.decisions;
    if (decisions == null) return Future.value(_Seen(null, ++_seq));
    return (_pageReads[pageId] ??= _Reads(
      () => decisions.pages.standing(pageId),
      this,
    )).next();
  }

  /// Chat [chatId]'s state as its model holds it, with how many of the
  /// state's changes were told before it.
  Future<({ChatState state, int told})> _stateOf(int chatId) async =>
      await state?.stateOf(chatId) ??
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
        _log('could not read chat $chatId\'s history: $error');
        return _Seen(null, seq);
      }
    }
    final follow = await (_expiries[chatId] ??= () async {
      try {
        final follow = await history.follow(chatId);
        _subscriptions.add(
          follow.moves.listen((at) => _part(chatId, _Kind.history, ++_seq, at)),
        );
        return follow;
      } on Object catch (error) {
        _log('could not follow chat $chatId\'s history: $error');
        return null;
      }
    }());
    return _Seen(follow?.current, ++_seq);
  }

  /// Whether [standing] is a page chat [chatId] holds, which its agent
  /// hasn't dropped (S166).
  static bool _isOwn(int chatId, ChatPageState? standing) =>
      standing != null &&
      standing.page.chatId == chatId &&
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
  /// its turn no longer holds goes nowhere.
  void _onTyped(({int chatId, String item, String sendId}) typed) {
    final chatId = typed.chatId;
    if (!_wanted(chatId)) return;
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
        _log('could not tell chat $chatId\'s typed send: $error');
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
            _log('could not read chat $chatId\'s map: $error'),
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
            _log('could not read chat ${kept.chatId}\'s turn: $error'),
      ),
    );
  }

  void _onDecision(int decisionId) {
    final row = decisions?.rowOf(decisionId);
    final asks = row == null ? null : decisions!.pages.pageAsking(row);
    final held = _clients.any((client) => client.holdsDecision(decisionId));
    final asked =
        asks != null && _clients.any((client) => client.holdsPage(asks));
    if (!held && !asked) return;
    unawaited(
      _decisionOf(decisionId).then(
        (decision) {
          _publish(_DecisionMoved(decisionId, decision.seq, decision.value));
          // A new question of a page a turn holds moves the page too.
          if (asked) _onPage(asks);
        },
        onError: (Object error) =>
            _log('could not read decision $decisionId: $error'),
      ),
    );
  }

  void _onPage(int pageId) {
    // One a turn holds, or one a listed chat holds now, its card in the
    // turn or not (S166).
    final row = decisions?.pages.rowOf(pageId);
    final owned = row != null && row.droppedAt == null && _wanted(row.chatId);
    if (!owned && !_clients.any((client) => client.holdsPage(pageId))) return;
    unawaited(
      _pageOf(pageId).then(
        (page) => _publish(_PageMoved(pageId, page.seq, page.value)),
        onError: (Object error) => _log('could not read page $pageId: $error'),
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
          approval.kind == ApprovalKind.dialog && !was.containsKey(approval.id),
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
  });

  final ChatModels models;
  final StreamController<ChatModelEvent> controller;

  /// Its device's form, as its view told it, and its number among the
  /// streams opened, as its builds' times name them (S342).
  final String? device;
  final int stream;

  /// How many models it told.
  var _modeled = 0;

  /// Each chat this stream tells of, as it told it.
  final told = <int, _Told>{};

  StreamSubscription<_Fact>? _facts;

  /// The steps of what it tells of each chat, by the chat, one at a time,
  /// in the order they came (S347): its model's build, then what came for
  /// it, then its going. A chat's steps never wait for another's, so each
  /// model is told once it's built, whatever another's build costs.
  final _steps = KeyedSerial<int>();
  var _ended = false;

  bool holdsDecision(int decisionId) =>
      told.values.any((chat) => chat.decisions.contains(decisionId));

  bool holdsPage(int pageId) =>
      told.values.any((chat) => chat.holdsPage(pageId));

  /// Tells the chats listed now, then begins each one's model, the most
  /// recently active first, each in its chat's steps, following what moves
  /// from now on; [ready], what the stream waited for the server before, is
  /// each one's first part (S342).
  void begin({Duration ready = Duration.zero}) {
    models._clients.add(this);
    _facts = models._facts.stream.listen(_onFact, onDone: _close);
    final listed = [
      for (final row in models.list.rows)
        if (row.archivedAt == null) row.chatId,
    ];
    models._listed.addAll(listed);
    for (final chatId in listed) {
      told[chatId] = _Told()..clock = _BuildClock(ready: ready);
    }
    _add(ChatModelEvent(kind: ChatModelEventKind.listed, chatIds: listed));
    for (final chatId in listed) {
      _buildOnce(chatId);
    }
  }

  /// Builds chat [chatId]'s model in its steps, once its live tail follows
  /// its transcript or settles not to (S301; startup.md, *What the app shows
  /// stays until the server has it whole again*): one whose tail is
  /// opening waits for it, never holding up the others' models, and the
  /// app keeps the one it held meanwhile.
  void _buildOnce(int chatId) {
    final chat = told[chatId];
    if (chat == null) return;
    final clock = chat.clock ??= _BuildClock();
    if (models.list.opening(chatId)) {
      chat.deferred = true;
      clock.waitsForTail();
      return;
    }
    chat.deferred = false;
    clock.queued();
    _step(chatId, () => _build(chatId));
  }

  /// Ends the stream's following: a step under way is let go, never
  /// waited for, as one may wait on a service that stopped.
  Future<void> end() async {
    _ended = true;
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

  void _add(ChatModelEvent event) {
    if (!_ended && !controller.isClosed) controller.add(event);
  }

  /// Runs [step] of chat [chatId]'s after its steps before it.
  void _step(int chatId, Future<void> Function() step) => unawaited(
    _steps.run(chatId, () async {
      if (_ended) return;
      try {
        await step();
      } on Object catch (error) {
        models._log('could not tell a chat\'s model: $error');
      }
    }),
  );

  /// Builds chat [chatId]'s model and tells it, its time kept with its
  /// parts' (S342), then what came for it meanwhile; one that went
  /// meanwhile tells it went.
  Future<void> _build(int chatId) async {
    final chat = told[chatId];
    if (chat == null) return;
    final clock = chat.clock?..begins();
    final ChatModel model;
    try {
      model = await models._modelOf(chatId, chat, clock: clock);
    } on Object catch (error) {
      models._log('could not build chat $chatId\'s model: $error');
      if (identical(told[chatId], chat)) {
        told.remove(chatId);
        _add(ChatModelEvent(kind: ChatModelEventKind.gone, chatId: chatId));
      }
      return;
    }
    if (!identical(told[chatId], chat)) return;
    _add(
      ChatModelEvent(
        kind: ChatModelEventKind.model,
        chatId: chatId,
        model: model,
      ),
    );
    _modeled++;
    if (clock != null) {
      models.times?.recordBuild(
        clock.built(model, device: device, stream: stream, place: _modeled),
      );
    }
    chat
      ..modeled = true
      ..caughtUp = model.caughtUp
      ..clock = null;
    final waiting = [...chat.waiting];
    chat.waiting.clear();
    for (final fact in waiting) {
      if (!identical(told[chatId], chat)) return;
      await _apply(chatId, chat, fact);
    }
    // What came after it is past what it holds.
    chat.modelIds = null;
  }

  void _onFact(_Fact fact) {
    switch (fact) {
      case _Listing(:final chatId, :final listed):
        if (listed) {
          if (told.containsKey(chatId)) return;
          told[chatId] = _Told();
          _buildOnce(chatId);
        } else if (told.remove(chatId) != null) {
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
        if (told[chatId]?.deferred ?? false) {
          _buildOnce(chatId);
        } else {
          _toChat(chatId, fact);
        }
      case _DecisionMoved():
        for (final MapEntry(key: chatId, value: chat) in told.entries) {
          if (_concerns(chat, fact)) _toChat(chatId, fact);
        }
      case _PageMoved(:final pageId, :final standing):
        for (final MapEntry(key: chatId, value: chat) in told.entries) {
          if (chat.holdsPage(pageId) || ChatModels._isOwn(chatId, standing)) {
            _toChat(chatId, fact);
          }
        }
    }
  }

  /// Whether [moved] is of [chat]'s model: a decision it holds, or a new
  /// question of a page it holds.
  bool _concerns(_Told chat, _DecisionMoved moved) {
    if (chat.decisions.contains(moved.decisionId)) return true;
    final standing = moved.standing;
    if (standing == null) return false;
    final asks = models.decisions?.pages.pageAsking(standing.decision);
    return asks != null && chat.holdsPage(asks);
  }

  /// [fact] for chat [chatId]: told in its turn once its model went, kept
  /// till then.
  void _toChat(int chatId, _Fact fact) {
    final chat = told[chatId];
    if (chat == null) return;
    if (!chat.modeled) {
      chat.waiting.add(fact);
      return;
    }
    _step(chatId, () async {
      if (identical(told[chatId], chat)) await _apply(chatId, chat, fact);
    });
  }

  /// Tells chat [chatId] [fact], none older than what [chat] holds: the
  /// decisions and pages its items or turn hold newly first.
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
        await _holdNew(chatId, chat, ChatModels._refsIn(items));
        _add(
          ChatModelEvent(
            kind: ChatModelEventKind.items,
            chatId: chatId,
            // A live line, which no read gave out, with its send's id
            // ([TranscriptService.withSendId]).
            items: [
              for (final item in items)
                models.agents.sendOnce.withSendId(ChatModels.cut(item)),
            ],
            removedIds: removed,
            pulledIds: pulled,
          ),
        );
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
        if (told != null && told > chat.tailUpTo) chat.tailUpTo = told;
        if (serial != null && serial == chat.serial) return;
        chat.serial = serial;
        final turn = value! as ChatTurn;
        final refs = ChatModels._refsIn(turn.items);
        // The turn's decisions and pages are exactly its own: those it no
        // longer holds go with the old one.
        chat.decisions.retainAll(refs.decisions);
        chat.pages.retainAll(refs.pages);
        await _holdNew(chatId, chat, refs);
        _add(
          ChatModelEvent(
            kind: ChatModelEventKind.turn,
            chatId: chatId,
            turn: turn,
          ),
        );
      case _Part(kind: _Kind.map, :final seq, :final value):
        chat.seqs[_Kind.map] = seq;
        final now = value! as ChatMap;
        final change = switch (chat.map) {
          final before? => mapChange(before, now),
          null => now,
        };
        chat.map = now;
        if (change != null) {
          _add(
            ChatModelEvent(
              kind: ChatModelEventKind.map,
              chatId: chatId,
              map: change,
            ),
          );
        }
      case _Part(:final kind, :final seq, :final value):
        chat.seqs[kind] = seq;
        _add(switch (kind) {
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
          _Kind.turn || _Kind.map => throw StateError('told above'),
        });
      case _DecisionMoved(:final decisionId, :final seq, :final standing):
        if (!_concerns(chat, fact) ||
            seq <= (chat.decisionSeqs[decisionId] ?? -1)) {
          return;
        }
        chat.decisionSeqs[decisionId] = seq;
        if (standing == null) return;
        chat.decisions.add(decisionId);
        _add(
          ChatModelEvent(
            kind: ChatModelEventKind.decision,
            chatId: chatId,
            decision: standing,
          ),
        );
      case _PageMoved(:final pageId, :final seq, :final standing):
        if ((!chat.holdsPage(pageId) && !ChatModels._isOwn(chatId, standing)) ||
            seq <= (chat.pageSeqs[pageId] ?? -1)) {
          return;
        }
        chat.pageSeqs[pageId] = seq;
        if (standing == null) return;
        // One the chat came to hold is told as one it holds; one that left
        // it, dropped or taken by another, is told once more, its row
        // saying so, and is followed no more unless the turn holds it.
        chat.ownIf(chatId, pageId, standing);
        await _holdNew(chatId, chat, (
          decisions: standing.questions.toSet(),
          pages: const {},
        ));
        _add(
          ChatModelEvent(
            kind: ChatModelEventKind.page,
            chatId: chatId,
            page: standing,
          ),
        );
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
      case _Listing():
    }
  }

  /// Tells chat [chatId] each of [refs] [chat] doesn't hold yet, as it
  /// stands, and holds it: a page's questions before the page.
  Future<void> _holdNew(
    int chatId,
    _Told chat,
    ({Set<int> decisions, Set<int> pages}) refs,
  ) async {
    final decisions = {...refs.decisions};
    final pages = <ChatPageState>[];
    for (final pageId in refs.pages) {
      // One the model holds already, as the chat's own, went before.
      final held = chat.holdsPage(pageId);
      chat.pages.add(pageId);
      if (held) continue;
      final page = await models._pageOf(pageId);
      chat.pageSeqs[pageId] = page.seq;
      chat.ownIf(chatId, pageId, page.value);
      if (page.value case final page?) {
        pages.add(page);
        decisions.addAll(page.questions);
      }
    }
    final added = [
      for (final decisionId in decisions)
        if (chat.decisions.add(decisionId)) decisionId,
    ];
    // In one read, whose linked commits git reads once (S352).
    final standing = await models._decisionsOf(added);
    for (final decisionId in added) {
      final decision = standing[decisionId]!;
      chat.decisionSeqs[decisionId] = decision.seq;
      if (decision.value case final decision?) {
        _add(
          ChatModelEvent(
            kind: ChatModelEventKind.decision,
            chatId: chatId,
            decision: decision,
          ),
        );
      }
    }
    for (final page in pages) {
      _add(
        ChatModelEvent(
          kind: ChatModelEventKind.page,
          chatId: chatId,
          page: page,
        ),
      );
    }
  }
}

/// What a device's stream told of one chat.
final class _Told {
  /// Whether its model went; till then, what comes for it waits here.
  var modeled = false;
  final waiting = <_Fact>[];

  /// Whether its model waits for its live tail to open (S301).
  var deferred = false;

  /// Its model's build's clock, from when its stream wanted it to its model
  /// told (S342).
  _BuildClock? clock;

  /// Whether the server was caught up with it, as told (S301).
  bool? caughtUp;

  /// The number of the kept turn it told, null for one read with none.
  int? serial;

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

  /// The map it told, which a change is told against.
  ChatMap? map;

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
    ChatPageState? standing, {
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
}

/// What moved, as the streams take it.
sealed class _Fact {
  const _Fact();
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
}

enum _Kind { turn, map, draft, threads, screen, history, answered }

/// A change of a chat's state, as its stream tells it: a block with its
/// newest line alone, one gone, the seen mark or a unit.
final class _StateChange extends _Fact {
  const _StateChange(this.chatId, this.event, this.told);

  final int chatId;
  final StateEvent event;

  /// Its number among the state's changes.
  final int told;
}

/// A decision as it stands now, the [seq]th read; null for one gone.
final class _DecisionMoved extends _Fact {
  const _DecisionMoved(this.decisionId, this.seq, this.standing);

  final int decisionId;
  final int seq;
  final ChatDecision? standing;
}

/// A page as it stands now, the [seq]th read; null for one gone.
final class _PageMoved extends _Fact {
  const _PageMoved(this.pageId, this.seq, this.standing);

  final int pageId;
  final int seq;
  final ChatPageState? standing;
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
        _add(BuildPart.lock, waits.of(CallPart.lock));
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

  /// The build that told [model], [place]th on [device]'s [stream].
  ModelBuild built(
    ChatModel model, {
    required String? device,
    required int stream,
    required int place,
  }) => ModelBuild(
    chatId: model.chatId,
    device: device,
    stream: stream,
    place: place,
    took: ready + _watch.elapsed,
    parts: {
      for (final part in BuildPart.values)
        part: part == BuildPart.ready ? ready : _parts[part] ?? Duration.zero,
    },
    map: map,
    items: model.turn.items.length,
    decisions: model.decisions.length,
    pages: model.pages.length,
    stretches: model.map.stretches.length,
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
