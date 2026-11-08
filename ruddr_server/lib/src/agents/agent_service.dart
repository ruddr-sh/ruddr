import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:math';

import 'package:serverpod/serverpod.dart';

import '../approvals/pending_approvals.dart';
import '../generated/protocol.dart';
import '../hc/errors.dart';
import '../hc/gateway.dart';
import '../hc/mirror.dart';
import '../hc/terminal.dart';
import 'agent_views.dart';
import 'launch_recipe.dart';
import 'outside_sessions.dart';
import 'screen_keys.dart';

/// An information line that only the live tail brings, for the watchers of
/// [chatId] (SPEC §12.3): a key pressed in [agentId]'s terminal, in the chat
/// the agent belonged to then, a first task that didn't go in, or a session
/// coming in that waits to stop where it runs (§8.5), with no agent yet.
/// Its id starts with `live:`.
typedef LiveLine = ({String? agentId, int chatId, ChatItem line});

/// Runs [action] with a database session, and closes it if it opened one.
typedef WithSession =
    Future<T> Function<T>(
      Future<T> Function(Session session) action,
    );

/// The chats' agents (SPEC §5.3, §8, §9.6): launch, send, interrupt and stop
/// through hc, the chat rows, and the fleet as the apps see it.
///
/// The fleet is the gateway's mirror, less the terminals whose
/// `command.chat` names no chat row: those are logged and left alone.
final class AgentService {
  AgentService({
    required this.gateway,
    required this.hooksDirectory,
    required this.withSession,
    this.attentionAfter = const Duration(seconds: 20),
    this.stopWait = const Duration(seconds: 10),
    this.firstTaskRetry = const Duration(milliseconds: 250),
    this.runTimeout = const Duration(seconds: 60),
    this.dialogAfter = defaultDialogAfter,
    this.movedPastAfter = defaultMovedPastAfter,
    this.outside,
    this.sessionPoll = const Duration(milliseconds: 500),
    String? home,
    DateTime Function()? now,
    void Function(String message)? log,
  }) : home = home ?? Platform.environment['HOME'],
       _now = now ?? DateTime.now,
       _log = log ?? ((_) {});

  final HcGateway gateway;

  /// The hook scripts' folder, an absolute path (SPEC §8.4).
  final String hooksDirectory;

  /// With no status this long after launch, an agent has stopped (§8.3).
  final Duration attentionAfter;

  /// How long Stop waits for the program to end before removing it.
  final Duration stopWait;

  /// How soon a launch's first task is typed again while hc says the
  /// launch is still starting, until [attentionAfter] has passed (§8.3).
  final Duration firstTaskRetry;

  /// How long a launch waits for hc's answer to `terminal.run`.
  final Duration runTimeout;

  /// How long hc must report Claude blocked on a permission with no ask
  /// before the fleet shows its own dialog (§10, [dialogFrom]).
  final Duration dialogAfter;

  /// How long an agent must have been out of `blocked`, with no ack, for
  /// an ask to be one it moved past (§10, [askMovedPast]).
  final Duration movedPastAfter;

  /// The server's home, which a leading `~` in a launch's folder names.
  final String? home;

  /// The sessions that ran outside the app, which can come in (§8.5); none
  /// without it.
  final OutsideSessions? outside;

  /// How often a session coming in is looked at while it runs outside.
  final Duration sessionPoll;

  /// Opens the database sessions for the chat rows.
  final WithSession withSession;
  final DateTime Function() _now;
  final void Function(String message) _log;
  final _random = Random();
  final _chats = <int, Chat>{};
  final _views = <String, AgentView>{};
  final _fleet = StreamController<FleetEvent>.broadcast(sync: true);
  final _readiness = <String, Timer>{};
  final _dialogs = <String, ({DateTime at, Timer timer})>{};
  final _strangers = <String>{};

  /// The chats whose launch waits for hc's answer.
  final _launching = <int>{};

  /// The chats whose launch lost hc's answer, each waiting for its
  /// terminal until its timer ends it (§12.3).
  final _unclaimed = <int, Timer>{};

  /// The chats whose terminal's address is being written to their row.
  final _adopting = <int>{};

  /// Each chat row as it changes outside the fleet: kept by a launch hc
  /// lost the answer to, given its terminal, or ended.
  final _chatChanges = StreamController<Chat>.broadcast(sync: true);

  /// Each chat's first task, typed once its agent is ready (§8.3). It stays
  /// with a chat a lost launch kept until its terminal joins it and is
  /// ready, or the chat ends.
  final _firstTasks = <int, String>{};
  final _liveLines = StreamController<LiveLine>.broadcast(sync: true);

  /// Counts the live lines, so each line's id is its own even when the
  /// clock steps back.
  var _liveSequence = 0;

  /// The sessions coming in whose chat row isn't written yet: from then on
  /// the row holds each, on disk (§8.5).
  final _bringing = <String>{};

  /// The line each chat coming in shows while its session stops outside.
  final _waiting = <int, ChatItem>{};

  /// Each chat's end while it is written to its row.
  final _endWrites = <int, Future<void>>{};

  /// The chat rows [start] reads, which the server can serve before:
  /// [loaded] waits for them.
  final _loaded = Completer<void>()..future.ignore();
  var _isLoaded = false;
  var _closed = false;
  StreamSubscription<HcChange>? _changes;

  /// Completes once [start] has read the chat rows: until then [chat] and
  /// [chats] know none of them, as while the server starts. Fails with the
  /// read's error, or as `unavailable` when the service closes first.
  Future<void> get loaded => _loaded.future;

  /// Whether [start] has read the chat rows.
  bool get isLoaded => _isLoaded;

  /// Loads the chat rows and starts following hc.
  Future<void> start() async {
    final List<Chat> chats;
    try {
      chats = await withSession((session) => Chat.db.find(session));
    } on Object catch (error, stack) {
      if (!_loaded.isCompleted) _loaded.completeError(error, stack);
      rethrow;
    }
    for (final chat in chats) {
      _chats[chat.id!] = chat;
    }
    _isLoaded = true;
    if (!_loaded.isCompleted) _loaded.complete();
    // Closed while it read: nothing more starts.
    if (_closed) return;
    _changes = gateway.changes.listen(_onChange);
    gateway.start();
  }

  /// Stops following hc, and ends the fleet streams.
  Future<void> close() async {
    _closed = true;
    if (!_loaded.isCompleted) {
      _loaded.completeError(
        AgentException(
          kind: AgentErrorKind.unavailable,
          message: 'the server stopped before it read its chats',
        ),
      );
    }
    await _changes?.cancel();
    for (final timer in _readiness.values) {
      timer.cancel();
    }
    for (final dialog in _dialogs.values) {
      dialog.timer.cancel();
    }
    for (final timer in _unclaimed.values) {
      timer.cancel();
    }
    _unclaimed.clear();
    _firstTasks.clear();
    await gateway.stop();
    await _fleet.close();
    await _liveLines.close();
    await _chatChanges.close();
  }

  /// The fleet now, then every change, and a fresh snapshot after each hc
  /// resync. Before hc's first snapshot, as while the server starts, the
  /// stream begins with that one: the fleet then isn't known to be empty.
  /// If the server stops first, the stream ends with no error.
  Stream<FleetEvent> watchFleet() {
    StreamSubscription<FleetEvent>? changes;
    late final StreamController<FleetEvent> controller;
    controller = StreamController<FleetEvent>(
      onListen: () {
        // The first resync's snapshot goes to every watcher on _fleet.
        if (gateway.synced) controller.add(_snapshot());
        changes = _fleet.stream.listen(
          controller.add,
          onDone: controller.close,
        );
      },
      onCancel: () => changes?.cancel(),
    );
    return controller.stream;
  }

  /// The agents in the fleet now, by hc address.
  Map<String, AgentView> get agents => Map.unmodifiable(_views);

  /// The chat row [chatId], or null when it is not one of this server's.
  Chat? chat(int chatId) => _chats[chatId];

  /// Every chat row of this server, by id.
  Map<int, Chat> get chats => Map.unmodifiable(_chats);

  /// The chat whose agent ran in hc terminal [terminal] at [at], or null
  /// when that terminal wasn't one of the app's (SPEC §9.4): the chat its
  /// `command.chat` label names, else the newest chat whose row names the
  /// terminal. Either was created by [at]: an address hc gives again, after
  /// its state is wiped, never names an older message's sender.
  int? chatAt(String terminal, DateTime at) {
    bool created(Chat? chat) => chat != null && !chat.createdAt.isAfter(at);
    final labelled = switch (gateway.terminals[terminal]) {
      final HcTerminal found => chatIdOf(found),
      null => null,
    };
    if (labelled != null && created(_chats[labelled])) return labelled;
    Chat? newest;
    for (final chat in _chats.values) {
      if (chat.hcAddress != terminal || !created(chat)) continue;
      if (newest == null || chat.createdAt.isAfter(newest.createdAt)) {
        newest = chat;
      }
    }
    return newest?.id;
  }

  /// The fleet's agent of [chatId], or null when it has none now.
  AgentView? agentOf(int chatId) =>
      _views.values.where((view) => view.chatId == chatId).firstOrNull;

  /// Each line only the live tail brings, since the transcript doesn't hold
  /// it: a key the screen view pressed, as it went in, a first task that
  /// didn't go in (§12.3), and a session coming in that waits to stop
  /// outside, or didn't come in (§8.5).
  Stream<LiveLine> get liveLines => _liveLines.stream;

  /// The line a chat bringing a session in shows in its `resync` (§8.5):
  /// while the session stops outside, that it waits; once the chat ended
  /// before its agent ran, as after a restart during the wait, that the
  /// session can be brought in again. Null for any other chat, and for one
  /// whose launch hc has yet to answer, which hc may still run.
  ChatItem? bringLine(int chatId) {
    final waiting = _waiting[chatId];
    if (waiting != null) return waiting;
    final chat = _chats[chatId];
    // Its launch may still run: it holds the session yet.
    if (chat?.launchUnanswered ?? false) return null;
    final endedAt = chat?.endedAt;
    if (chat?.sessionId == null || chat?.hcAddress != null || endedAt == null) {
      return null;
    }
    return ChatItem(
      id: 'live:bring:$chatId:ended',
      kind: ChatItemKind.notice,
      text:
          'Bringing this session in didn\'t finish: it can be brought in '
          'again',
      truncated: false,
      running: false,
      queued: false,
      at: endedAt.toUtc(),
    );
  }

  void _announce(Chat chat) {
    if (!_chatChanges.isClosed) _chatChanges.add(chat);
  }

  /// Each chat row as it changes outside the fleet: kept by a launch whose
  /// answer hc lost, given its terminal, or ended (§12.3).
  Stream<Chat> get chatChanges => _chatChanges.stream;

  /// Creates the chat row and starts its agent (§8). Returns once hc runs it;
  /// readiness follows on the fleet.
  ///
  /// The folder is absolute, or starts with `~`, the server's [home]; one
  /// that doesn't exist is refused as invalid. The chat keeps the request's
  /// avatar seed, or one drawn here when it has none (§12.2).
  ///
  /// With a session, the agent resumes it (§8.5): one of the folder's that
  /// no chat holds, with no first message. Refused: a session a chat holds
  /// (`invalid`), one whose transcript isn't in the folder (`notFound`),
  /// and a Claude session that runs, or may (`running`), unless the request
  /// asks to stop it. Then the chat exists at once, says it waits, and the
  /// session's process ends once its record says it's idle, before the
  /// launch. The chat is named after the session's first message.
  ///
  /// Only hc's refusal removes the chat row (§12.3). When its answer is
  /// lost, hc may have run the agent: the row stays, and the launch returns
  /// the agent hc already reported, or fails naming the chat its agent will
  /// join. While the server starts, it waits for the chat rows and hc's
  /// first snapshot, so a session a chat holds is never taken for a free
  /// one and no process is signalled before both are read; it fails as
  /// `unavailable` when hc's first try gives no snapshot.
  Future<AgentView> launch(LaunchRequest request) async {
    await _readBoth();
    if (request.kind == AgentKind.unknown) {
      throw AgentException(
        kind: AgentErrorKind.invalid,
        message: 'unknown agent kind',
      );
    }
    final cwd = _folderOf(request.cwd);
    if (!cwd.startsWith('/') || !Directory(cwd).existsSync()) {
      throw AgentException(
        kind: AgentErrorKind.invalid,
        message: 'no folder at $cwd',
      );
    }
    final session = request.session;
    final stop = request.stop ?? false;
    if (session == null && stop) {
      throw AgentException(
        kind: AgentErrorKind.invalid,
        message: 'stop is for a session coming in: name the session',
      );
    }
    final coming = session == null
        ? null
        : await _toBringIn(request, cwd, session);
    final Chat chat;
    try {
      chat = await withSession(
        (db) => Chat.db.insertRow(
          db,
          Chat(
            agentKind: request.kind,
            cwd: cwd,
            createdAt: _now(),
            avatarSeed: switch (request.avatarSeed) {
              final seed? when seed.isNotEmpty => seed,
              _ => _drawSeed(),
            },
            name: coming?.found.firstMessage,
            // The hold on the session, on disk from here (§8.5).
            sessionId: session,
          ),
        ),
      );
    } finally {
      if (session != null) _bringing.remove(session);
    }
    _chats[chat.id!] = chat;
    _launching.add(chat.id!);
    final running = coming?.run;
    if (running != null) {
      // The chat exists from the request on, while its session stops.
      _announce(chat);
      try {
        await _stopOutside(chat.id!, session!, running);
      } on Object catch (error) {
        _launching.remove(chat.id);
        await _didNotComeIn(chat.id!, error);
        throw _agentError(error) ?? error;
      }
    }
    final recipe = LaunchRecipe.forAgent(
      kind: request.kind,
      chatId: chat.id!,
      hooksDirectory: hooksDirectory,
      model: _given(request.model),
      effort: _given(request.effort),
      session: session,
    );
    // The first task goes in once the agent is ready, not in argv (§8.3).
    if (request.task case final task? when task.isNotEmpty) {
      _firstTasks[chat.id!] = task;
    }
    if (session != null) {
      // From here until hc answers, the row holds the session whatever the
      // chat's end: a lost answer, or a restart while the launch waits,
      // leaves hc free to run it still (§8.5).
      try {
        await _setUnanswered(chat.id!, true);
      } on Object catch (error) {
        _launching.remove(chat.id);
        _firstTasks.remove(chat.id);
        if (running != null) {
          await _didNotComeIn(chat.id!, error);
        } else {
          _chats.remove(chat.id);
          await withSession((db) => Chat.db.deleteRow(db, chat));
        }
        rethrow;
      }
    }
    // A label that came while the server looked, read with nothing awaited
    // before the launch: never two agents on one session (§8.5).
    final labelled = session == null ? null : _labelHolderOf(session);
    if (labelled != null) {
      _launching.remove(chat.id);
      final error = AgentException(
        kind: AgentErrorKind.invalid,
        message: 'session $session is $labelled',
      );
      if (running != null) {
        // It never ran: the hold ends with the chat.
        await _setUnanswered(chat.id!, false);
        await _didNotComeIn(chat.id!, error);
      } else {
        _chats.remove(chat.id);
        await withSession((db) => Chat.db.deleteRow(db, chat));
      }
      throw error;
    }
    final HcTerminal terminal;
    try {
      terminal = await gateway.run(
        argv: recipe.argv,
        cwd: cwd,
        env: recipe.env,
        labels: recipe.labels,
        timeout: runTimeout,
      );
    } on Object catch (error) {
      _launching.remove(chat.id);
      if (_refused(error)) {
        _firstTasks.remove(chat.id);
        if (running != null) {
          // Shown since the request, and its session stopped outside: it
          // stays, ended, and hc's refusal ends its hold.
          await _setUnanswered(chat.id!, false);
          await _didNotComeIn(chat.id!, error);
        } else {
          _chats.remove(chat.id);
          await withSession((db) => Chat.db.deleteRow(db, chat));
        }
        throw _agentError(error) ?? error;
      }
      return await _lost(chat.id!, error);
    }
    _launching.remove(chat.id);
    // Only the address: the terminal may have ended already, and its end
    // writes endedAt on its own.
    await withSession(
      (db) => Chat.db.updateRow(
        db,
        chat.copyWith(hcAddress: terminal.address, launchUnanswered: false),
        columns: (t) => [t.hcAddress, t.launchUnanswered],
      ),
    );
    _chats[chat.id!] = _chats[chat.id!]!.copyWith(
      hcAddress: terminal.address,
      launchUnanswered: false,
    );
    return _views[terminal.address] ??
        agentViewOf(
          terminal,
          chatId: chat.id!,
          now: _now(),
          attentionAfter: attentionAfter,
          dialogAfter: dialogAfter,
          movedPastAfter: movedPastAfter,
        );
  }

  /// Writes to [chatId]'s row whether hc has yet to answer its launch.
  /// A failed write to clear it is logged: the hold stays, the safe way.
  Future<void> _setUnanswered(int chatId, bool unanswered) async {
    final chat = _chats[chatId];
    if (chat == null) return;
    try {
      await withSession(
        (db) => Chat.db.updateRow(
          db,
          chat.copyWith(launchUnanswered: unanswered),
          columns: (t) => [t.launchUnanswered],
        ),
      );
    } on Object catch (error) {
      if (unanswered) rethrow;
      _log('could not clear chat $chatId\'s unanswered launch: $error');
      return;
    }
    _chats[chatId] = _chats[chatId]!.copyWith(launchUnanswered: unanswered);
  }

  /// Waits for what tells who holds a session (§8.5): the chat rows, and
  /// hc's first snapshot, whose labels a terminal got while the server was
  /// away. Throws [AgentException] `unavailable` when the server stops
  /// first, or when hc's first try gave no snapshot: none reaches it.
  Future<void> _readBoth() async {
    if (!_isLoaded) await loaded;
    if (gateway.synced) return;
    if (!await gateway.firstTry && !gateway.synced) {
      throw AgentException(
        kind: AgentErrorKind.unavailable,
        message: 'hc hasn\'t told this server its terminals yet',
      );
    }
  }

  /// [value], or null when it is empty.
  static String? _given(String? value) =>
      value == null || value.isEmpty ? null : value;

  /// The checks of a session coming in (§8.5), which hold it from here:
  /// its transcript in [cwd], and, for Claude, whether it runs.
  Future<({FoundSession found, ClaudeRun? run})> _toBringIn(
    LaunchRequest request,
    String cwd,
    String session,
  ) async {
    AgentException refused(AgentErrorKind kind, String message) =>
        AgentException(kind: kind, message: message);
    final outside = this.outside;
    if (outside == null) {
      throw refused(
        AgentErrorKind.invalid,
        'this server reads no agent\'s sessions',
      );
    }
    if (request.task case final task? when task.isNotEmpty) {
      throw refused(
        AgentErrorKind.invalid,
        'a session comes in without a first message',
      );
    }
    if (!OutsideSessions.sessionIdPattern.hasMatch(session)) {
      throw refused(AgentErrorKind.invalid, 'not a session id: $session');
    }
    final kind = request.kind;
    if (kind == AgentKind.codex && (request.stop ?? false)) {
      throw refused(
        AgentErrorKind.invalid,
        'Codex keeps no record of a running session: stop it where it '
        'runs, then bring it in',
      );
    }
    if (_bringing.contains(session)) {
      throw refused(
        AgentErrorKind.invalid,
        'session $session is coming in already',
      );
    }
    _bringing.add(session);
    try {
      final holder = await _holderOf(session);
      if (holder != null) {
        throw refused(AgentErrorKind.invalid, 'session $session is $holder');
      }
      final found = await outside.find(kind, cwd, session);
      if (found == null) {
        throw refused(AgentErrorKind.notFound, 'no session $session in $cwd');
      }
      if (kind != AgentKind.claude) return (found: found, run: null);
      final run = (await outside.claudeRuns()).of(session);
      switch (run.state) {
        case SessionState.notRunning:
          return (found: found, run: null);
        case SessionState.runningIdle || SessionState.runningBusy
            when request.stop ?? false:
          return (found: found, run: run);
        case SessionState.runningIdle || SessionState.runningBusy:
          final doing = run.state == SessionState.runningIdle ? 'idle' : 'busy';
          throw refused(
            AgentErrorKind.running,
            'session $session runs in process ${run.pid}, $doing: stop it '
            'there, or bring it in with stop',
          );
        case SessionState.unknown:
          throw refused(
            AgentErrorKind.running,
            'can\'t tell whether session $session runs: '
            '${run.unknownBecause}',
          );
      }
    } on Object {
      _bringing.remove(session);
      rethrow;
    }
  }

  /// What holds [session] (§8.5), as "chat 12's", or null: a terminal of
  /// the app labelled with it, a chat whose row brings it in, or a chat's
  /// transcript row.
  Future<String?> _holderOf(String session) async {
    final held = _labelHolderOf(session) ?? _chatHolderOf(session);
    if (held != null) return held;
    final row = await withSession(
      (db) => ChatTranscript.db.findFirstRow(
        db,
        where: (t) => t.sessionId.equals(session),
      ),
    );
    return row == null ? null : 'chat ${row.chatId}\'s';
  }

  /// The app's terminal labelled with [session], as its holder, or null:
  /// read from the mirror, with nothing awaited.
  String? _labelHolderOf(String session) {
    for (final terminal in gateway.terminals.values) {
      if (!terminal.labels.containsKey('command.s.$session')) continue;
      final chatId = chatIdOf(terminal);
      return _chats.containsKey(chatId)
          ? 'chat $chatId\'s'
          : 'running in the app\'s terminal ${terminal.address}';
    }
    return null;
  }

  /// The chat whose row brings [session] in and still holds it, as its
  /// holder, or null: "coming in already" while that chat's launch hasn't
  /// had hc's answer, as while the session stops outside.
  String? _chatHolderOf(String session) {
    for (final chat in _chats.values) {
      if (chat.sessionId != session || !_holds(chat)) continue;
      return _launching.contains(chat.id)
          ? 'coming in already'
          : 'chat ${chat.id}\'s';
    }
    return null;
  }

  /// Whether [chat] holds the session its row names: until it ends, and
  /// after, once its agent ran; one that ended before its agent ran, as a
  /// failed stop or a restart during the wait leaves it, holds it no more,
  /// unless hc reports a terminal for it, or hc has yet to answer its
  /// launch and may still run it ([Chat.launchUnanswered]), across
  /// restarts too.
  bool _holds(Chat chat) =>
      chat.endedAt == null ||
      chat.hcAddress != null ||
      chat.launchUnanswered ||
      _reportedFor(chat.id!) != null;

  /// The sessions no chat holds, of [kind] in [folder] (§8.5): the newest
  /// first, at most 20, each with its first message and when it was last
  /// written, and for Claude whether it runs.
  ///
  /// Throws [AgentException] `invalid` for an unknown kind, a folder that
  /// isn't there, or a server that reads no agent's sessions. While the
  /// server starts, it waits for the chat rows and hc's first snapshot, and
  /// fails as `unavailable` when hc's first try gives none.
  Future<List<AgentSession>> sessions(AgentKind kind, String folder) async {
    await _readBoth();
    final outside = this.outside;
    final cwd = _folderOf(folder);
    if (kind == AgentKind.unknown ||
        outside == null ||
        !cwd.startsWith('/') ||
        !Directory(cwd).existsSync()) {
      throw AgentException(
        kind: AgentErrorKind.invalid,
        message: switch (kind) {
          AgentKind.unknown => 'unknown agent kind',
          _ when outside == null => 'this server reads no agent\'s sessions',
          _ => 'no folder at $cwd',
        },
      );
    }
    final held = {
      ..._bringing,
      for (final chat in _chats.values)
        if (chat.sessionId case final session? when _holds(chat)) session,
      for (final terminal in gateway.terminals.values)
        for (final label in terminal.labels.keys)
          if (label.startsWith('command.s.'))
            label.substring('command.s.'.length),
      for (final row in await withSession((db) => ChatTranscript.db.find(db)))
        row.sessionId,
    };
    return outside.list(kind, cwd, held: held.contains);
  }

  /// Stops [session] where it runs, as [run] first found it (§8.5): once
  /// its record says it's idle, ends the process the record names, and
  /// waits for it to go. Only that process, only while it is the one the
  /// record names, and only while the record, read at once before the
  /// signal, says it's idle; the terminal it ran in stays.
  Future<void> _stopOutside(int chatId, String session, ClaudeRun run) async {
    final outside = this.outside!;
    _waiting[chatId] = _tell(
      null,
      chatId,
      'bring',
      run.state == SessionState.runningBusy
          ? 'This session runs outside the app: it comes in here once its '
                'turn there ends'
          : 'This session runs outside the app: it stops there, then comes '
                'in here',
    );
    try {
      while (true) {
        if (_closed) {
          throw AgentException(
            kind: AgentErrorKind.unavailable,
            message: 'the server stopped while session $session ran outside',
          );
        }
        // What the record says now, never what it said before an await.
        final now = (await outside.claudeRuns()).of(session);
        switch (now.state) {
          case SessionState.notRunning:
            return;
          case SessionState.unknown:
            throw AgentException(
              kind: AgentErrorKind.running,
              message:
                  'can\'t tell whether session $session runs: '
                  '${now.unknownBecause}',
            );
          case SessionState.runningBusy:
            await Future<void>.delayed(sessionPoll);
          case SessionState.runningIdle:
            final pid = now.pid!;
            final procStart = now.procStart!;
            // Read again with nothing awaited before the signal: a turn
            // that started since keeps its process.
            if (!outside.idleNow(pid, session, procStart)) continue;
            _log('ending process $pid, which runs session $session');
            Process.killPid(pid, ProcessSignal.sigterm);
            final deadline = _now().add(stopWait);
            while (outside.startOf(pid) == procStart) {
              if (!_now().isBefore(deadline)) {
                throw AgentException(
                  kind: AgentErrorKind.running,
                  message:
                      'process $pid, which runs session $session, didn\'t '
                      'end within ${stopWait.inSeconds} s',
                );
              }
              await Future<void>.delayed(const Duration(milliseconds: 50));
            }
        }
      }
    } finally {
      _waiting.remove(chatId);
    }
  }

  /// Ends [chatId], whose session didn't come in for [error], telling its
  /// watchers why.
  Future<void> _didNotComeIn(int chatId, Object error) async {
    final reason = switch (error) {
      AgentException(:final message) => message,
      _ => _agentError(error)?.message ?? '$error',
    };
    _log('chat $chatId\'s session didn\'t come in: $reason');
    // Its line and the launch's failure come once the row says it ended.
    await _ended(chatId);
    _tell(null, chatId, 'bring', 'The session didn\'t come in: $reason');
  }

  /// Whether hc refused a launch, so it ran nothing: an error answer, or a
  /// call that never left the server.
  static bool _refused(Object error) =>
      error is HcException || (error is HcUnavailableException && !error.sent);

  /// A launch of [chatId] whose answer from hc was lost with [error] (a
  /// timeout, a dropped connection): hc may have run it, so the chat row
  /// stays (§12.3). Its agent when hc already reported its terminal; else
  /// the terminal joins it when hc reports it, and the chat ends when none
  /// has come [attentionAfter] from now, as an agent that never reports.
  Future<AgentView> _lost(int chatId, Object error) async {
    final terminal = _reportedFor(chatId);
    if (terminal != null) {
      await _adopt(terminal);
      final view =
          _views[terminal.address] ??
          agentViewOf(
            terminal,
            chatId: chatId,
            now: _now(),
            attentionAfter: attentionAfter,
            dialogAfter: dialogAfter,
            movedPastAfter: movedPastAfter,
          );
      _log(
        'hc\'s answer to chat $chatId\'s launch was lost ($error), but it '
        'reported ${terminal.address}',
      );
      return view;
    }
    _unclaimed.remove(chatId)?.cancel();
    _unclaimed[chatId] = Timer(attentionAfter, () {
      _unclaimed.remove(chatId);
      if (_chats[chatId]?.hcAddress == null && _reportedFor(chatId) == null) {
        _endChat(chatId);
      }
    });
    _announce(_chats[chatId]!);
    final cause = _agentError(error);
    throw AgentException(
      kind: cause?.kind ?? AgentErrorKind.failed,
      message:
          'hc\'s answer to the launch was lost (${cause?.message ?? error}); '
          'chat $chatId stays, and its agent joins it once hc reports it',
    );
  }

  /// The terminal hc reported for [chatId] by its `command.chat` label, a
  /// live one first.
  HcTerminal? _reportedFor(int chatId) {
    final reported = [
      for (final terminal in gateway.terminals.values)
        if (chatIdOf(terminal) == chatId) terminal,
    ];
    return reported.where((terminal) => terminal.live).firstOrNull ??
        reported.firstOrNull;
  }

  /// Gives [terminal] to the chat its `command.chat` names when that chat
  /// has no terminal yet: a launch whose answer hc lost (§12.3). A chat
  /// that ended waiting for it comes back with a live one. The address is
  /// the chat's only once the row holds it: a failed write leaves the chat
  /// as it was, for the next report of the terminal to try again.
  /// Completes once the row holds it, or the write failed.
  Future<void> _adopt(HcTerminal terminal) async {
    final chatId = chatIdOf(terminal);
    final before = _chats[chatId];
    if (chatId == null ||
        before == null ||
        before.hcAddress != null ||
        _launching.contains(chatId) ||
        !_adopting.add(chatId)) {
      return;
    }
    try {
      // An end being written lands first, so its write never follows this
      // one's; then the chat as it is.
      if (_endWrites[chatId] case final ending?) await ending;
      final chat = _chats[chatId];
      if (chat == null || chat.hcAddress != null) return;
      final revived = chat.endedAt != null && terminal.live;
      try {
        await withSession(
          (session) => Chat.db.updateRow(
            session,
            chat.copyWith(
              hcAddress: terminal.address,
              endedAt: revived ? null : chat.endedAt,
              launchUnanswered: false,
            ),
            columns: (t) => [
              t.hcAddress,
              t.launchUnanswered,
              if (revived) t.endedAt,
            ],
          ),
        );
      } on Object catch (error) {
        _log('could not give ${terminal.address} to chat $chatId: $error');
        return;
      }
      final current = _chats[chatId];
      if (current == null || current.hcAddress != null) return;
      _unclaimed.remove(chatId)?.cancel();
      _chats[chatId] = current.copyWith(
        hcAddress: terminal.address,
        endedAt: revived ? null : current.endedAt,
        launchUnanswered: false,
      );
      _announce(_chats[chatId]!);
      // A terminal that ended meanwhile ends the chat again: the row's end
      // may have been cleared by the write.
      if (!(gateway.terminals[terminal.address]?.live ?? false)) {
        _chats[chatId] = _chats[chatId]!.copyWith(endedAt: null);
        _endChat(chatId);
      }
    } finally {
      _adopting.remove(chatId);
    }
  }

  /// [folder] with a leading `~` read as the server's [home], as a shell
  /// reads it; any other folder as it is.
  String _folderOf(String folder) {
    final home = this.home;
    if (home == null || !(folder == '~' || folder.startsWith('~/'))) {
      return folder;
    }
    final base = home.length > 1 && home.endsWith('/')
        ? home.substring(0, home.length - 1)
        : home;
    final rest = folder.substring(1);
    return base == '/' && rest.isNotEmpty ? rest : '$base$rest';
  }

  /// A new avatar's seed, drawn at random as the app draws one: `a` and
  /// three letters or digits.
  String _drawSeed() {
    const digits = '0123456789abcdefghijklmnopqrstuvwxyz';
    return 'a${[for (var i = 0; i < 3; i++) digits[_random.nextInt(digits.length)]].join()}';
  }

  /// Types [text] into the agent at once (`terminal.send`), whatever it is
  /// doing (D11): Claude Code and Codex queue what arrives mid-turn
  /// themselves, and the transcript shows their queue (§9.6). With
  /// [interrupt], presses the agent's stop key first, then types at once.
  ///
  /// The server keeps no queue: a send hc refuses, for a blocked agent or a
  /// launch still starting, is not sent, and fails with hc's reason.
  Future<void> send(
    String agentId,
    String text, {
    bool interrupt = false,
  }) async {
    _agent(agentId);
    if (interrupt) await _hc(() => gateway.interrupt(agentId));
    await _hc(() => gateway.send(agentId, text));
  }

  /// The agent's screen as text, and when it was read, for the screen view
  /// (SPEC §12.3), which asks every second while it's open.
  Future<ScreenView> screen(String agentId) async {
    _agent(agentId);
    final screen = await _hc(() => gateway.read(agentId));
    return ScreenView(text: screen.text, readAt: _now().toUtc());
  }

  /// Presses one [key] in the agent's terminal (`terminal.keys`): a
  /// character, or `enter`, `esc`, `tab`, `shift+tab`, `backspace`, `up`,
  /// `down`, `left`, `right` or `ctrl+c` (SPEC §12.3). The watchers of the
  /// chat the agent belongs to get it as an information line.
  ///
  /// Throws [AgentException]: `notFound` for an agent this server doesn't
  /// have (`unavailable` before hc first told it its terminals), `stopped`
  /// for one whose terminal has finished, `invalid` for a key hc can't
  /// press.
  Future<void> keys(String agentId, String key) async {
    final agent = _agent(agentId);
    final press = pressOf(key);
    if (press == null) {
      throw AgentException(
        kind: AgentErrorKind.invalid,
        message: 'hc can\'t press "$key"',
      );
    }
    if (!agent.live) {
      throw AgentException(
        kind: AgentErrorKind.stopped,
        message: '$agentId has finished',
      );
    }
    await _hc(() => gateway.keys(agentId, [press.hc]));
    _tell(agentId, agent.chatId, 'key', 'You pressed ${press.shown}');
  }

  /// Tells [chatId]'s watchers [text] about [agentId], as an information
  /// line only the live tail brings (§12.3), its id `live:`, [what], and
  /// when. Returns the line.
  ChatItem _tell(String? agentId, int chatId, String what, String text) {
    final now = _now().toUtc();
    final line = ChatItem(
      id: 'live:$what:${now.millisecondsSinceEpoch}:${_liveSequence++}',
      kind: ChatItemKind.notice,
      text: text,
      truncated: false,
      running: false,
      queued: false,
      at: now,
    );
    if (!_liveLines.isClosed) {
      _liveLines.add((agentId: agentId, chatId: chatId, line: line));
    }
    return line;
  }

  /// Presses the agent's stop key (`terminal.interrupt`).
  Future<void> interrupt(String agentId) async {
    _agent(agentId);
    await _hc(() => gateway.interrupt(agentId));
  }

  /// Ends the agent's program and removes its terminal; its chat row stays.
  Future<void> stop(String agentId) async {
    _agent(agentId);
    var terminal = await _hc(() => gateway.kill(agentId));
    final deadline = _now().add(stopWait);
    while (terminal.live && _now().isBefore(deadline)) {
      await Future<void>.delayed(const Duration(milliseconds: 100));
      terminal = await _hc(() => gateway.get(agentId));
    }
    await _hc(() => gateway.rm(agentId));
  }

  /// [agentId]'s view. Throws [AgentException]: `unavailable` until hc
  /// first told the server its terminals, as while the server starts, then
  /// `notFound` for an agent this server doesn't have.
  AgentView _agent(String agentId) =>
      _views[agentId] ??
      (throw gateway.synced
          ? AgentException(
              kind: AgentErrorKind.notFound,
              message: 'no agent $agentId',
            )
          : AgentException(
              kind: AgentErrorKind.unavailable,
              message: 'hc hasn\'t told this server its terminals yet',
            ));

  /// Runs an hc call, turning hc's errors into [AgentException]s.
  Future<T> _hc<T>(Future<T> Function() call) async {
    try {
      return await call();
    } on Object catch (error) {
      throw _agentError(error) ?? error;
    }
  }

  /// The [AgentException] for hc's [error], or null for an error of another
  /// kind.
  static AgentException? _agentError(Object error) => switch (error) {
    HcException() => AgentException(
      kind: switch (error.kind) {
        'blocked' => AgentErrorKind.blocked,
        'finished' => AgentErrorKind.stopped,
        'not_found' => AgentErrorKind.notFound,
        'invalid_params' || 'spawn_failed' => AgentErrorKind.invalid,
        _ => AgentErrorKind.failed,
      },
      message: error.message,
    ),
    HcUnavailableException() => AgentException(
      kind: AgentErrorKind.unavailable,
      message: error.message,
    ),
    HcProtocolException() => AgentException(
      kind: AgentErrorKind.failed,
      message: error.message,
    ),
    _ => null,
  };

  void _onChange(HcChange change) {
    switch (change) {
      case HcResync(:final terminals):
        _views.clear();
        for (final terminal in terminals.values) {
          final view = _viewOf(terminal);
          if (view == null) continue;
          _views[terminal.address] = view;
          _typeFirstTask(terminal);
        }
        _endGoneChats(terminals);
        _fleet.add(_snapshot());
      case HcAdded(:final terminal) || HcChanged(:final terminal):
        _update(terminal);
        if (!terminal.live) _endChat(chatIdOf(terminal));
      case HcRemoved(:final terminal):
        _drop(terminal.address);
        _endChat(chatIdOf(terminal));
    }
  }

  /// Puts [terminal]'s view in the fleet, telling the apps if it changed.
  void _update(HcTerminal terminal) {
    final view = _viewOf(terminal);
    if (view == null) {
      // No longer one of ours, as when its command.chat names no chat here.
      _drop(terminal.address);
      return;
    }
    final before = _views[terminal.address];
    _views[terminal.address] = view;
    _typeFirstTask(terminal);
    if (before != null && _same(before, view)) return;
    _fleet.add(
      FleetEvent(
        kind: before == null ? FleetEventKind.added : FleetEventKind.changed,
        agent: view,
      ),
    );
  }

  /// Types the first task of [terminal]'s chat once its agent is ready:
  /// its first `idle` (§8.3), while it is the chat's agent in the fleet.
  /// While hc says the launch is still starting, it tries again every
  /// [firstTaskRetry], for up to [attentionAfter]. Any other refusal ends
  /// it, and so does a lost answer, since hc may have typed it; either way
  /// the chat's watchers are told. A terminal that stops being the chat's
  /// agent between tries leaves the task with the chat.
  void _typeFirstTask(HcTerminal terminal) {
    final chatId = chatIdOf(terminal);
    final address = terminal.address;
    if (chatId == null ||
        !_firstTasks.containsKey(chatId) ||
        !_isAgentOf(address, chatId)) {
      return;
    }
    if (!terminal.live) {
      _log('chat $chatId\'s agent ended before its first task went in');
      _firstTasks.remove(chatId);
      return;
    }
    if (terminal.status?.state != 'idle') return;
    final task = _firstTasks.remove(chatId)!;
    final until = _now().add(attentionAfter);
    unawaited(() async {
      while (true) {
        try {
          await gateway.send(address, task);
          return;
        } on HcException catch (error) {
          if (error.kind != 'unavailable' || !_now().isBefore(until)) {
            _log('hc refused chat $chatId\'s first task: $error');
            _tell(
              address,
              chatId,
              'task',
              'Your first message didn\'t go in: ${error.message}',
            );
            return;
          }
        } on Object catch (error) {
          if (error is HcUnavailableException && !error.sent) {
            _log('could not reach hc with chat $chatId\'s first task: $error');
            _tell(
              address,
              chatId,
              'task',
              'Your first message didn\'t go in: ${error.message}',
            );
          } else {
            _log('lost hc\'s answer to chat $chatId\'s first task: $error');
            _tell(
              address,
              chatId,
              'task',
              'Your first message may not have gone in: its answer was lost',
            );
          }
          return;
        }
        await Future<void>.delayed(firstTaskRetry);
        if (!(gateway.terminals[address]?.live ?? false)) {
          _log('chat $chatId\'s agent ended before its first task went in');
          return;
        }
        if (!_isAgentOf(address, chatId)) {
          _firstTasks.putIfAbsent(chatId, () => task);
          return;
        }
      }
    }());
  }

  /// Whether [address] is [chatId]'s agent in the fleet: its view names the
  /// chat, and the chat's row names no other terminal.
  bool _isAgentOf(String address, int chatId) {
    if (_views[address]?.chatId != chatId) return false;
    final owner = _chats[chatId]?.hcAddress;
    return owner == null || owner == address;
  }

  /// Takes [address] out of the fleet, telling the apps if it was in it.
  void _drop(String address) {
    _readiness.remove(address)?.cancel();
    _dialogs.remove(address)?.timer.cancel();
    if (_views.remove(address) != null) {
      _fleet.add(FleetEvent(kind: FleetEventKind.removed, agentId: address));
    }
  }

  AgentView? _viewOf(HcTerminal terminal) {
    final chatId = chatIdOf(terminal);
    if (chatId == null || !_chats.containsKey(chatId)) {
      if (_strangers.add(terminal.address)) {
        _log(
          '${terminal.address} carries app=command but no chat of this '
          'server (command.chat=${terminal.labels['command.chat']}); '
          'leaving it out of the fleet',
        );
      }
      return null;
    }
    unawaited(_adopt(terminal));
    _watchReadiness(terminal);
    _watchDialog(terminal);
    return agentViewOf(
      terminal,
      chatId: chatId,
      now: _now(),
      attentionAfter: attentionAfter,
      dialogAfter: dialogAfter,
      movedPastAfter: movedPastAfter,
    );
  }

  /// Rechecks [terminal] when its approvals change with time alone: Claude's
  /// own dialog showing, or an ask the agent moved past going (§10).
  void _watchDialog(HcTerminal terminal) {
    final address = terminal.address;
    final at = approvalsChangeAt(
      terminal,
      now: _now(),
      dialogAfter: dialogAfter,
      movedPastAfter: movedPastAfter,
    );
    if (at == null) {
      _dialogs.remove(address)?.timer.cancel();
      return;
    }
    if (_dialogs[address]?.at == at) return;
    _dialogs.remove(address)?.timer.cancel();
    final due = at.difference(_now()) + const Duration(milliseconds: 1);
    _dialogs[address] = (
      at: at,
      timer: Timer(due, () {
        _dialogs.remove(address);
        final now = gateway.terminals[address];
        if (now != null) _update(now);
      }),
    );
  }

  /// Rechecks [terminal] when its time to report a status runs out (§8.3).
  void _watchReadiness(HcTerminal terminal) {
    final address = terminal.address;
    final due = readyBy(terminal, attentionAfter).difference(_now());
    if (!terminal.live || terminal.reported || due.isNegative) {
      _readiness.remove(address)?.cancel();
      return;
    }
    if (_readiness.containsKey(address)) return;
    _readiness[address] = Timer(due + const Duration(milliseconds: 1), () {
      _readiness.remove(address);
      final now = gateway.terminals[address];
      if (now != null) _update(now);
    });
  }

  /// Ends the chats whose terminal is gone or finished, as found in a
  /// snapshot: they ended while the server was away.
  ///
  /// A chat whose launch lost hc's answer has no address: its terminal
  /// would have joined it from this snapshot, so it ended too, unless it is
  /// still within its wait.
  void _endGoneChats(Map<String, HcTerminal> terminals) {
    for (final chat in _chats.values.toList()) {
      final address = chat.hcAddress;
      if (chat.endedAt != null) continue;
      if (address == null) {
        final waiting =
            _launching.contains(chat.id) || _unclaimed.containsKey(chat.id);
        final reported = terminals.values.any(
          (terminal) => chatIdOf(terminal) == chat.id,
        );
        if (!waiting && !reported) _endChat(chat.id);
        continue;
      }
      final terminal = terminals[address];
      if (terminal == null || !terminal.live) _endChat(chat.id);
    }
  }

  void _endChat(int? chatId) => unawaited(_ended(chatId));

  /// Ends [chatId] once its row says so: the end is written first, and
  /// only then shows, to every reader (§12.3). Completes then; at once for
  /// a chat that isn't one or has ended, and with the write already going
  /// for one ending. A failed write is logged, and the end shows anyway:
  /// the chat's agent is gone.
  Future<void> _ended(int? chatId) {
    final chat = _chats[chatId];
    if (chat == null) return Future.value();
    if (_endWrites[chatId] case final writing?) return writing;
    if (chat.endedAt != null) return Future.value();
    // A chat whose terminal ended never types its first task; one a lost
    // launch kept may still get its terminal (§12.3), and keeps it.
    if (chat.hcAddress != null) _firstTasks.remove(chatId);
    final at = _now();
    final written =
        withSession(
              // Only the end: a launch may still be writing the address.
              (session) => Chat.db.updateRow(
                session,
                chat.copyWith(endedAt: at),
                columns: (t) => [t.endedAt],
              ),
            )
            .then<void>(
              (_) {},
              onError: (Object error) {
                _log('could not mark chat $chatId ended: $error');
              },
            )
            .whenComplete(() {
              _endWrites.remove(chatId);
              final current = _chats[chatId];
              if (current == null || current.endedAt != null) return;
              final ended = current.copyWith(endedAt: at);
              _chats[chatId!] = ended;
              _announce(ended);
            });
    _endWrites[chatId!] = written;
    return written;
  }

  FleetEvent _snapshot() => FleetEvent(
    kind: FleetEventKind.snapshot,
    agents: _views.values.toList(),
  );

  static bool _same(AgentView a, AgentView b) =>
      jsonEncode(a.toJson()) == jsonEncode(b.toJson());
}
