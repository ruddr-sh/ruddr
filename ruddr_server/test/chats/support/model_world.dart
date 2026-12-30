import 'dart:async';
import 'dart:io';

import 'package:pool/pool.dart';
import 'package:ruddr_server/src/chats/chat_goals.dart';
import 'package:ruddr_server/src/chats/chat_marks.dart';
import 'package:ruddr_server/src/chats/chat_models.dart';
import 'package:ruddr_server/src/chats/row_reads.dart';
import 'package:ruddr_server/src/chats/chat_views.dart';
import 'package:ruddr_server/src/generated/protocol.dart';
import 'package:ruddr_server/src/pairing/pairing.dart';
import 'package:ruddr_server/src/github/github_client.dart';
import 'package:ruddr_server/src/roles/roles.dart';
import 'package:ruddr_server/src/state/state_service.dart';
import 'package:ruddr_server/src/threads/thread_service.dart';
import 'package:ruddr_server/src/timing/call_times.dart';
import 'package:ruddr_server/src/transcripts/adapter.dart';
import 'package:ruddr_server/src/transcripts/chat_map.dart';
import 'package:ruddr_server/src/transcripts/pager.dart';
import 'package:test/test.dart';

import '../../decisions/support/decision_world.dart';
import '../../hc/support/waits.dart' as waits;
import '../../integration/test_tools/serverpod_test_tools.dart';
import '../../team/support/team_support.dart';
import '../../transcripts/support/fixtures.dart' show scratchFolder;
import '../../transcripts/support/large_transcripts.dart' show writeTurns;
import 'chat_world.dart';

/// The chats' models as `run` wires them (S154), on a decision world whose
/// chats' pages take their decisions' and pages' cards and lines, with the
/// chats' threads and state beside them. Stopped after the test or group
/// that started it.
final class ModelWorld {
  ModelWorld._(
    this.world,
    this.threads,
    this.state,
    this.models,
    this.pairing,
    this._threadsFolder,
    this.logLines,
    this._home,
    this.goals,
  );

  /// Starts the services, their decisions' clock [now] and their state's
  /// [stateNow] when given, their decisions' and their state's files read
  /// within [files], the server's one bound (S352), when given, as `run`
  /// shares one, else each its own, the chats' pages read by what [pager]
  /// makes when given, each read of a chat's recorded lines waiting for
  /// [recordedLinesWait], given that chat's id, first when given, and
  /// running through [recordedLinesRead] when given (S522), its
  /// team's [roles] when given, its chats' maps kept by [maps] when given,
  /// each model a device's stream builds keeping its time in [times] when
  /// given (S342), its start's reads [startReadsAtOnce] at a time and each
  /// taken once [startPace] says, each device's stream's models built
  /// [buildsAtOnce] at a time, each taken once [buildPace] says (S520),
  /// each chat's goal and loop read when [readsGoals], as `run` reads
  /// them (S531), its rows' reads kept in [reads]
  /// and its transcripts' scans kept with [keepsScans], as [ChatWorld]'s,
  /// a read of an agent's screen waiting up to [screenWait],
  /// its decisions running [git], its chats in no project in [home] when
  /// given (S353), its chats' warming, once started, waiting for
  /// [warmingPace] before each chat when given; after [after], stopped, as
  /// a server started again on the hc, the rows, the data, its marks' key
  /// among it (S819), and the home it left. With [keepsViews], the devices'
  /// views a fill fills are kept in its data across a restart, as `run`
  /// keeps them (A170). Its decisions
  /// follow git once started, as `run` sets them off once its list is
  /// ready; with [follows] false, they wait for the test to (S545). Its
  /// decisions read [github] when given, a project's PRs read again every
  /// [pullEvery], their git with [gitEnvironment] beside the scratch git's,
  /// and with [typesNotes], what they give a chat is typed into its agent,
  /// as [DecisionWorld.start]'s (S567).
  static Future<ModelWorld> start(
    TestSessionBuilder sessionBuilder, {
    ModelWorld? after,
    DateTime Function()? now,
    DateTime Function()? stateNow,
    Pool? files,
    TranscriptPager Function(TranscriptAdapter adapter)? pager,
    Future<void> Function(int chatId)? recordedLinesWait,
    Future<List<ChatItem>> Function(
      int chatId,
      Future<List<ChatItem>> Function() read,
    )?
    recordedLinesRead,
    Roles? roles,
    MapKeeper? maps,
    Future<void>? Function(int chatId)? tailPace,
    int? startReadsAtOnce,
    Future<void> Function()? startPace,
    int? buildsAtOnce,
    Future<void> Function()? buildPace,
    Future<void>? Function({required bool page, required int id})? recordPace,
    RowReads? reads,
    bool keepsScans = false,
    CallTimes? times,
    Duration screenWait = const Duration(seconds: 2),
    String git = 'git',
    String? home,
    Future<void> Function()? warmingPace,
    bool keepsViews = false,
    bool readsGoals = false,
    bool follows = true,
    GitHubClient? github,
    Duration? pullEvery,
    Map<String, String> gitEnvironment = const {},
    bool typesNotes = false,
  }) async {
    final threadsFolder = after?._threadsFolder ?? (await scratchFolder()).path;
    final serverHome = after?._home ?? home;
    late final ThreadService threads;
    final world = await DecisionWorld.start(
      sessionBuilder,
      now: now,
      files: files,
      core: after?.chats.core,
      terminals: after?.chats.terminals,
      directory: after?.world.directory,
      pager: pager,
      recordedLinesWait: recordedLinesWait,
      recordedLinesRead: recordedLinesRead,
      roles: roles,
      maps: maps,
      tailPace: tailPace,
      startReadsAtOnce: startReadsAtOnce,
      startPace: startPace,
      reads: reads,
      keepsScans: keepsScans,
      git: git,
      home: serverHome,
      warmingPace: warmingPace,
      follows: follows,
      github: github,
      pullEvery: pullEvery,
      gitEnvironment: gitEnvironment,
      typesNotes: typesNotes,
      // Before the rows' tails, as `run` starts them.
      beforeRows: (chats) async {
        threads = ThreadService(
          directory: threadsFolder,
          withSession: chats.withSession,
          agents: chats.agents,
          transcripts: chats.transcripts,
          team: chats.team,
          list: chats.list,
        );
        await threads.start();
      },
    );
    final state = StateService(
      directory: world.directory,
      withSession: world.chats.withSession,
      team: world.chats.team,
      agents: world.chats.agents,
      decisions: world.decisions,
      rowOf: world.chats.list.rowOf,
      now: stateNow,
      files: files,
    );
    await state.start();
    // The devices' views each listed chat's fill fills (A170), as `run`
    // has them.
    final views = ChatViews(
      path: keepsViews ? '${world.directory}/views.json' : null,
    );
    world.chats.transcripts.fillView = () => views.view;
    views.moved.listen((_) => world.chats.transcripts.fillsMoved());
    final pairing = Pairing(withSession: world.chats.withSession);
    pairing.unpaired.listen((_) => views.unpaired());
    final logLines = <String>[];
    // Each chat's goal and loop, as `run` reads them (S531).
    final goals = readsGoals
        ? (ChatGoals(
            read: world.chats.transcripts.goals,
            log: logLines.add,
          )..follow(world.chats.list.tailEvents))
        : null;
    final models = ChatModels(
      agents: world.chats.agents,
      list: world.chats.list,
      transcripts: world.chats.transcripts,
      decisions: world.decisions,
      threads: threads,
      state: state,
      views: views,
      times: times,
      screenWait: screenWait,
      buildsAtOnce: buildsAtOnce,
      buildPace: buildPace,
      goals: goals,
      recordPace: recordPace,
      marksKey: await MarkMaker.keyAt(world.directory, log: logLines.add),
      log: logLines.add,
    )..start();
    final started = ModelWorld._(
      world,
      threads,
      state,
      models,
      pairing,
      threadsFolder,
      logLines,
      serverHome,
      goals,
    );
    addTearDown(started.close);
    return started;
  }

  /// The decisions, their pages, and the chats under them.
  final DecisionWorld world;
  final ThreadService threads;
  final StateService state;
  final ChatModels models;

  /// The apps that answer as you, unpaired together (Pairing.reset).
  final Pairing pairing;
  final String _threadsFolder;

  /// What the chats' models logged.
  final List<String> logLines;
  final String? _home;

  /// Each chat's goal and loop, when it reads them.
  final ChatGoals? goals;

  ChatWorld get chats => world.chats;

  var _closed = false;

  /// Stops this server's services; the rows, the data and hc stay.
  Future<void> close() async {
    if (_closed) return;
    _closed = true;
    await models.close();
    await goals?.close();
    await state.close();
    await threads.close();
    await world.stopDecisions();
    await chats.close();
  }

  /// A device's stream of the models, what it tells kept in order from
  /// its first event, [view] the device's largest view of a chat when
  /// given (A170), the paired app [app]'s when given, which takes the
  /// records of the pages of history that app reads (chat-open/p1 A);
  /// cancelled after the test or group that opened it. With [cards], its
  /// app takes each record as its card reads it, then what moved of it
  /// (S527), else whole, as an app from before; with [holdsNone], a page
  /// no chat holds too, as an app since S567 asks.
  ModelStream watch({
    ChatView? view,
    int? app,
    bool cards = false,
    bool holdsNone = false,
  }) => ModelStream(
    models.watch(view: view, app: app, cards: cards, holdsNone: holdsNone),
  );

  /// Chat [chatId]'s model as [stream]'s device holds it once its turn
  /// came kept whole (S519): a chat's turn first kept after a start comes
  /// with its newest page alone, then again with its pages older than it
  /// and its fill, which the device takes in its place. One kept for
  /// another view, or before any device told one, is served as it stands
  /// while the warming, once started, fills it again behind it for the
  /// view now (S521), and comes again filled.
  Future<ChatModel> wholeModelOf(ModelStream stream, int chatId) async {
    await stream.modelOf(chatId);
    // Kept, its newest page at least, then whole, then filled again for
    // the view now.
    await chats.transcripts.turn(chatId);
    await chats.transcripts.keptWhole(chatId);
    await chats.warming.caughtUp;
    final whole = [
      for (final item in (await chats.transcripts.turn(chatId)).turn.items)
        item.id,
    ];
    bool holdsWhole() {
      final held = stream.heldTurnOf(chatId)?.items ?? const <ChatItem>[];
      return held.length >= whole.length &&
          [
            for (final (index, item) in held.take(whole.length).indexed)
              item.id == whole[index],
          ].every((same) => same);
    }

    await stream.until(
      (_) => holdsWhole(),
      what: 'chat $chatId\'s turn kept whole',
    );
    return stream
        .heldModelOf(chatId)!
        .copyWith(
          turn: stream.heldTurnOf(chatId),
        );
  }

  /// [chat]'s agent at rest, as hc tells it, once its record has it: one
  /// still starting isn't archived (S168).
  Future<void> rests(Teammate chat) async {
    chats.terminals.status(chat.agent.id, 'idle');
    await chats.agents.until(
      chat.chatId,
      (record) => record.liveTerminal?.status.name == 'idle',
    );
  }

  /// A coordinator [name] in a project of its own, or in the git
  /// repository [repository]'s when given, its record holding [lines] once
  /// its rail has read them, waited for until its row's latest message is
  /// [last].
  Future<Teammate> chatWith(
    String name,
    List<String> lines, {
    required String last,
    String? repository,
  }) async {
    final chat = repository == null
        ? await world.coordinatorOf(name)
        : await world.coordinatorInRepository(repository);
    await world.recordFor(chat, lines, session: '$name-session');
    await waits.until(
      () => chats.list.rowOf(chat.chatId)?.latestMessage == last,
      what: 'chat $name\'s row to read "$last"',
    );
    return chat;
  }
}

/// [world]'s chats, one for each of [count] made-up transcripts, the
/// first made the least recently active: each labelled with its
/// transcript, its row read through it, in order.
Future<List<int>> chatsOf(ModelWorld world, int count) async {
  final folder = await Directory.systemTemp.createTemp('build-order.');
  addTearDown(() => folder.delete(recursive: true));
  final ids = <int>[];
  for (var n = 0; n < count; n++) {
    final path = '${folder.path}/chat-$n.jsonl';
    await writeTurns(
      path,
      turns: 1,
      endedAgo: Duration(minutes: count - n),
    );
    final agent = await world.chats.launch();
    await world.chats.labelSession(
      agent.id,
      sessionId: 'order-$n',
      path: path,
    );
    await world.chats.readThrough(agent.chatId, path);
    ids.add(agent.chatId);
  }
  return ids;
}

/// What one device's stream of the models told, in order.
final class ModelStream {
  ModelStream(Stream<ChatModelEvent> stream) {
    _subscription = stream.listen(events.add, onError: errors.add);
    addTearDown(cancel);
  }

  late final StreamSubscription<ChatModelEvent> _subscription;

  /// Every event it told, in order.
  final events = <ChatModelEvent>[];

  /// What it failed with.
  final errors = <Object>[];

  Future<void> cancel() => _subscription.cancel();

  /// Waits until [condition] holds of what it told.
  Future<void> until(
    bool Function(List<ChatModelEvent> events) condition, {
    String? what,
  }) => waits.until(() => condition(events), what: what);

  /// Chat [chatId]'s model as the device holds it once every part its
  /// latest named on its way came (chat-open/p1 A), waited for
  /// ([heldModelOf]).
  Future<ChatModel> modelOf(int chatId) async {
    await until(
      (_) => heldModelOf(chatId) != null,
      what: 'chat $chatId\'s model whole',
    );
    return heldModelOf(chatId)!;
  }

  /// Chat [chatId]'s latest model with each part it named on its way as it
  /// came, as the device holds it once all came (chat-open/p1 A); null
  /// before.
  ChatModel? heldModelOf(int chatId) {
    final latest = _latest(chatId);
    if (latest == null || !latest.whole) return null;
    var model = events[latest.at].model!;
    for (final event in [for (final at in latest.parts) events[at]]) {
      model = switch (event.kind) {
        ChatModelEventKind.map => model.copyWith(map: event.map),
        ChatModelEventKind.state => model.copyWith(
          state: ChatState(
            blocks: event.stateChange!.blocks!,
            seenAt: event.stateChange!.seenAt,
            units: event.stateChange!.units!,
            earlierUnits: event.stateChange!.earlierUnits,
            lands: event.stateChange!.lands,
            closedAt: event.stateChange!.closedAt,
          ),
        ),
        ChatModelEventKind.threads => model.copyWith(threads: event.threads),
        ChatModelEventKind.screen => model.copyWith(
          screenText: event.screenText,
        ),
        ChatModelEventKind.historyExpiry => model.copyWith(
          historyExpiresAt: event.historyExpiresAt,
        ),
        ChatModelEventKind.decision => model.copyWith(
          decisions: [
            for (final held in model.decisions)
              if (held.decision.id != event.decision!.decision.id) held,
            event.decision!,
          ],
        ),
        ChatModelEventKind.page => model.copyWith(
          pages: [
            for (final held in model.pages)
              if (held.page.id != event.page!.page.id) held,
            event.page!,
          ],
        ),
        _ => model,
      };
    }
    return model.copyWith(follows: const []);
  }

  /// Chat [chatId]'s turn as the device holds it: the one told after its
  /// latest model, which the device takes in its place, else that model's
  /// own; null before its model is held ([heldModelOf]).
  ChatTurn? heldTurnOf(int chatId) {
    final model = heldModelOf(chatId);
    if (model == null) return null;
    return [
          for (final event in after(chatId))
            if (event.kind == ChatModelEventKind.turn) ?event.turn,
        ].lastOrNull ??
        model.turn;
  }

  /// Chat [chatId]'s latest model as it told it, sent once its turn's
  /// items were read, naming the parts on their way (chat-open/p1 A),
  /// waited for.
  Future<ChatModel> modelSentOf(int chatId) async {
    await until(
      (events) => events.any((event) => event.model?.chatId == chatId),
      what: 'chat $chatId\'s model',
    );
    return events.lastWhere((event) => event.model?.chatId == chatId).model!;
  }

  /// What it told of chat [chatId] after its latest model, in order, but
  /// what brought the parts that model named on their way.
  List<ChatModelEvent> after(int chatId) {
    final latest = _latest(chatId);
    return [
      for (final (at, event) in events.indexed.skip((latest?.at ?? -1) + 1))
        if (event.chatId == chatId && !(latest?.parts.contains(at) ?? false))
          event,
    ];
  }

  /// Chat [chatId]'s latest model's place among the events, those after it
  /// that brought the parts it named on their way (chat-open/p1 A), their
  /// first of each kind, its records' and the `follows` that shrank them,
  /// and whether all came; null before its first model.
  ({int at, List<int> parts, bool whole})? _latest(int chatId) {
    final at = events.lastIndexWhere((event) => event.model?.chatId == chatId);
    if (at < 0) return null;
    final onWay = {...?events[at].model!.follows};
    final kinds = {
      ChatModelPart.map: ChatModelEventKind.map,
      ChatModelPart.state: ChatModelEventKind.state,
      ChatModelPart.threads: ChatModelEventKind.threads,
      ChatModelPart.screen: ChatModelEventKind.screen,
      ChatModelPart.historyExpiry: ChatModelEventKind.historyExpiry,
    };
    final came = <ChatModelEventKind>{};
    final parts = <int>[];
    for (var next = at + 1; next < events.length && onWay.isNotEmpty; next++) {
      final event = events[next];
      if (event.chatId != chatId) continue;
      final kind = event.kind;
      if (kind == ChatModelEventKind.follows &&
          event.before == null &&
          event.fillKey == null) {
        parts.add(next);
        onWay.retainAll(event.follows!);
      } else if ((kind == ChatModelEventKind.decision ||
              kind == ChatModelEventKind.page) &&
          onWay.contains(ChatModelPart.records)) {
        parts.add(next);
      } else if (kinds.entries.any(
            (part) => part.value == kind && onWay.contains(part.key),
          ) &&
          came.add(kind)) {
        parts.add(next);
      }
    }
    return (at: at, parts: parts, whole: onWay.isEmpty);
  }
}

/// The items of chat [chatId]'s history read back from [rest]'s cursor,
/// a page at a time, to the page that holds the line at the place the
/// rest begins at, by its run, oldest first.
Future<List<ChatItem>> readBack(
  ModelWorld world,
  int chatId,
  ChatItem rest,
) async {
  final pages = <List<ChatItem>>[];
  String? before = rest.wholeAt;
  while (before != null) {
    final history = await world.models.historyBefore(chatId, before);
    pages.insert(0, history.items);
    if (history.items.any(
      (item) => item.runId == rest.runId && item.runAt == rest.runAt,
    )) {
      break;
    }
    before = history.before;
  }
  return [for (final page in pages) ...page];
}
