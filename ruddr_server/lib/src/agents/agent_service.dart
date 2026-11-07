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
import 'screen_keys.dart';

/// A message held for [agentId] until hc takes it ([held]), or one that went
/// ([goneId]): taken by hc, or dropped with its agent.
typedef HeldChange = ({String agentId, ChatItem? held, String? goneId});

/// A key pressed in [agentId]'s terminal, as the information line the chat
/// it belonged to then, [chatId], shows (SPEC §12.3).
typedef KeyPress = ({String agentId, int chatId, ChatItem line});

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
    this.interruptWait = const Duration(seconds: 10),
    this.stopWait = const Duration(seconds: 10),
    this.heldRetry = const Duration(milliseconds: 500),
    this.runTimeout = const Duration(seconds: 60),
    this.dialogAfter = defaultDialogAfter,
    this.movedPastAfter = defaultMovedPastAfter,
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

  /// How long Interrupt and send waits for the turn to stop before sending.
  /// The message goes in after it either way (D11).
  final Duration interruptWait;

  /// How long Stop waits for the program to end before removing it.
  final Duration stopWait;

  /// How often a held message is offered to hc again (§9.6).
  final Duration heldRetry;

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
  final _sendTurns = <String, int>{};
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
  final _held = <String, List<ChatItem>>{};
  final _heldTimers = <String, Timer>{};
  final _offering = <String>{};

  /// Each agent's latest send, which the next one waits for.
  final _sending = <String, Completer<void>>{};
  final _heldChanges = StreamController<HeldChange>.broadcast(sync: true);
  final _keyPresses = StreamController<KeyPress>.broadcast(sync: true);

  /// Counts the key presses, so each line's id is its own even when the
  /// clock steps back.
  var _keySequence = 0;
  var _lastHeldMs = 0;
  var _lastHeldCount = 0;
  StreamSubscription<HcChange>? _changes;

  /// Loads the chat rows and starts following hc.
  Future<void> start() async {
    final chats = await withSession((session) => Chat.db.find(session));
    for (final chat in chats) {
      _chats[chat.id!] = chat;
    }
    _changes = gateway.changes.listen(_onChange);
    gateway.start();
  }

  /// Stops following hc, and ends the fleet streams.
  Future<void> close() async {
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
    for (final agentId in _held.keys.toList()) {
      _dropHeld(agentId);
    }
    await gateway.stop();
    await _fleet.close();
    await _keyPresses.close();
    await _chatChanges.close();
  }

  /// The fleet now, then every change, and a fresh snapshot after each hc
  /// resync.
  Stream<FleetEvent> watchFleet() {
    StreamSubscription<FleetEvent>? changes;
    late final StreamController<FleetEvent> controller;
    controller = StreamController<FleetEvent>(
      onListen: () {
        controller.add(_snapshot());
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

  /// The fleet's agent of [chatId], or null when it has none now.
  AgentView? agentOf(int chatId) =>
      _views.values.where((view) => view.chatId == chatId).firstOrNull;

  /// The messages held for [agentId] until hc takes them, oldest first,
  /// drawn as queued (§9.6).
  List<ChatItem> held(String agentId) =>
      List.unmodifiable(_held[agentId] ?? const <ChatItem>[]);

  /// Each message as it is held, and as it goes.
  Stream<HeldChange> get heldChanges => _heldChanges.stream;

  /// Each key the screen view pressed, as it went in; live only, since the
  /// transcript doesn't hold it.
  Stream<KeyPress> get keyPresses => _keyPresses.stream;

  void _announce(Chat chat) {
    if (!_chatChanges.isClosed) _chatChanges.add(chat);
  }

  /// Each chat row as it changes outside the fleet: kept by a launch whose
  /// answer hc lost, given its terminal, or ended (§12.3).
  Stream<Chat> get chatChanges => _chatChanges.stream;

  /// The turn the last message to [agentId] went in at (SPEC §9.6).
  int? sendTurn(String agentId) => _sendTurns[agentId];

  /// Creates the chat row and starts its agent (§8). Returns once hc runs it;
  /// readiness follows on the fleet.
  ///
  /// The folder is absolute, or starts with `~`, the server's [home]; one
  /// that doesn't exist is refused as invalid. The chat keeps the request's
  /// avatar seed, or one drawn here when it has none (§12.2).
  ///
  /// Only hc's refusal removes the chat row (§12.3). When its answer is
  /// lost, hc may have run the agent: the row stays, and the launch returns
  /// the agent hc already reported, or fails naming the chat its agent will
  /// join.
  Future<AgentView> launch(LaunchRequest request) async {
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
    final chat = await withSession(
      (session) => Chat.db.insertRow(
        session,
        Chat(
          agentKind: request.kind,
          cwd: cwd,
          createdAt: _now(),
          avatarSeed: switch (request.avatarSeed) {
            final seed? when seed.isNotEmpty => seed,
            _ => _drawSeed(),
          },
        ),
      ),
    );
    _chats[chat.id!] = chat;
    _launching.add(chat.id!);
    final recipe = LaunchRecipe.forAgent(
      kind: request.kind,
      chatId: chat.id!,
      hooksDirectory: hooksDirectory,
      model: request.model,
      task: request.task,
    );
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
        _chats.remove(chat.id);
        await withSession((session) => Chat.db.deleteRow(session, chat));
        throw _agentError(error) ?? error;
      }
      return await _lost(chat.id!, error);
    }
    _launching.remove(chat.id);
    // Only the address: the terminal may have ended already, and its end
    // writes endedAt on its own.
    await withSession(
      (session) => Chat.db.updateRow(
        session,
        chat.copyWith(hcAddress: terminal.address),
        columns: (t) => [t.hcAddress],
      ),
    );
    _chats[chat.id!] = _chats[chat.id!]!.copyWith(hcAddress: terminal.address);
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
    final chat = _chats[chatId];
    if (chatId == null ||
        chat == null ||
        chat.hcAddress != null ||
        _launching.contains(chatId) ||
        !_adopting.add(chatId)) {
      return;
    }
    try {
      final revived = chat.endedAt != null && terminal.live;
      try {
        await withSession(
          (session) => Chat.db.updateRow(
            session,
            chat.copyWith(
              hcAddress: terminal.address,
              endedAt: revived ? null : chat.endedAt,
            ),
            columns: (t) => [t.hcAddress, if (revived) t.endedAt],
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

  /// Sends [text] straight in, whatever the agent is doing (D11), or with
  /// [interrupt], stops its turn first (§9.6). hc refuses a blocked agent.
  ///
  /// While hc refuses to type because the agent's launch hasn't settled,
  /// the message waits here, held and drawn as queued, and goes in once hc
  /// takes it; later messages wait behind it, in order.
  ///
  /// An agent's messages go in in the order they were sent: a send waits
  /// until the earlier ones are typed or held (§9.6).
  Future<void> send(
    String agentId,
    String text, {
    bool interrupt = false,
  }) async {
    _agent(agentId);
    final earlier = _sending[agentId];
    final mine = _sending[agentId] = Completer<void>();
    try {
      if (earlier != null) await earlier.future;
      _agent(agentId);
      if (interrupt) {
        await _hc(() => gateway.interrupt(agentId));
        await _untilNotWorking(agentId);
      }
      if (_held[agentId]?.isNotEmpty ?? false) return _hold(agentId, text);
      await _hc(() async {
        try {
          final sent = await gateway.send(agentId, text);
          _sendTurns[agentId] = sent.turn;
        } on HcException catch (error) {
          if (error.kind != 'unavailable') rethrow;
          _hold(agentId, text);
        }
      });
    } finally {
      mine.complete();
      if (identical(_sending[agentId], mine)) _sending.remove(agentId);
    }
  }

  void _hold(String agentId, String text) {
    final now = _now().toUtc();
    final ms = now.millisecondsSinceEpoch;
    _lastHeldCount = ms == _lastHeldMs ? _lastHeldCount + 1 : 0;
    _lastHeldMs = ms;
    final item = ChatItem(
      id: _lastHeldCount == 0 ? 'q:held:$ms' : 'q:held:$ms:$_lastHeldCount',
      kind: ChatItemKind.userText,
      text: text,
      truncated: false,
      running: false,
      queued: true,
      at: now,
    );
    (_held[agentId] ??= []).add(item);
    _heldChanges.add((agentId: agentId, held: item, goneId: null));
    _heldTimers[agentId] ??= Timer.periodic(
      heldRetry,
      (_) => _offerHeld(agentId),
    );
  }

  /// Offers [agentId]'s held messages to hc, oldest first, until it refuses
  /// one again.
  ///
  /// Each goes in at most once (§9.6): only hc's refusals keep it held.
  /// When hc's answer is lost, hc may have typed it already, so it counts
  /// as typed and leaves the queue; the transcript shows whether it went
  /// in.
  Future<void> _offerHeld(String agentId) async {
    if (!_offering.add(agentId)) return;
    try {
      while (true) {
        final queue = _held[agentId];
        if (queue == null || queue.isEmpty || !_views.containsKey(agentId)) {
          return _dropHeld(agentId);
        }
        // Without a connection nothing is sent: offered again later.
        if (!gateway.connected) return;
        final item = queue.first;
        try {
          final sent = await gateway.send(agentId, item.text!);
          _sendTurns[agentId] = sent.turn;
        } on HcException catch (error) {
          // Still starting, or blocked on a card: offered again later.
          if (error.kind == 'unavailable' || error.kind == 'blocked') return;
          _log('hc refused a held message for $agentId: $error');
          return _dropHeld(agentId);
        } on HcUnavailableException catch (error) {
          _log('lost hc\'s answer to a held message for $agentId: $error');
        } on HcProtocolException catch (error) {
          _log('lost hc\'s answer to a held message for $agentId: $error');
        }
        if (_held[agentId] != queue) return;
        queue.removeAt(0);
        _heldChanges.add((agentId: agentId, held: null, goneId: item.id));
      }
    } finally {
      _offering.remove(agentId);
    }
  }

  /// Lets go of [agentId]'s held messages, telling the chats they went.
  void _dropHeld(String agentId) {
    _heldTimers.remove(agentId)?.cancel();
    for (final item in _held.remove(agentId) ?? const <ChatItem>[]) {
      _heldChanges.add((agentId: agentId, held: null, goneId: item.id));
    }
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
  /// have, `stopped` for one whose terminal has finished, `invalid` for a
  /// key hc can't press.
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
    final now = _now().toUtc();
    _keyPresses.add((
      agentId: agentId,
      chatId: agent.chatId,
      line: ChatItem(
        id: 'key:${now.millisecondsSinceEpoch}:${_keySequence++}',
        kind: ChatItemKind.notice,
        text: 'You pressed ${press.shown}',
        truncated: false,
        running: false,
        queued: false,
        at: now,
      ),
    ));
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

  AgentView _agent(String agentId) =>
      _views[agentId] ??
      (throw AgentException(
        kind: AgentErrorKind.notFound,
        message: 'no agent $agentId',
      ));

  Future<void> _untilNotWorking(String agentId) async {
    bool working() => gateway.terminals[agentId]?.status?.state == 'working';
    if (!working()) return;
    try {
      await gateway.changes
          .firstWhere((_) => !working())
          .timeout(interruptWait);
    } on TimeoutException {
      // Still working: the message goes in anyway, read at its next step.
    } on StateError {
      // The gateway stopped; the send reports it.
    }
  }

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
          if (view != null) _views[terminal.address] = view;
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
    if (before != null && _same(before, view)) return;
    _views[terminal.address] = view;
    _fleet.add(
      FleetEvent(
        kind: before == null ? FleetEventKind.added : FleetEventKind.changed,
        agent: view,
      ),
    );
  }

  /// Takes [address] out of the fleet, telling the apps if it was in it.
  void _drop(String address) {
    _readiness.remove(address)?.cancel();
    _dialogs.remove(address)?.timer.cancel();
    _dropHeld(address);
    _sendTurns.remove(address);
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

  void _endChat(int? chatId) {
    final chat = _chats[chatId];
    if (chat == null || chat.endedAt != null) return;
    final ended = chat.copyWith(endedAt: _now());
    _chats[chatId!] = ended;
    _announce(ended);
    unawaited(
      withSession(
        // Only the end: a launch may still be writing the address.
        (session) =>
            Chat.db.updateRow(session, ended, columns: (t) => [t.endedAt]),
      ).then<void>(
        (_) {},
        onError: (Object error) {
          _log('could not mark chat $chatId ended: $error');
        },
      ),
    );
  }

  FleetEvent _snapshot() => FleetEvent(
    kind: FleetEventKind.snapshot,
    agents: _views.values.toList(),
  );

  static bool _same(AgentView a, AgentView b) =>
      jsonEncode(a.toJson()) == jsonEncode(b.toJson());
}
