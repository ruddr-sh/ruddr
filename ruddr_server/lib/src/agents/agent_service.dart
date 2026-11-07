import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:serverpod/serverpod.dart';

import '../generated/protocol.dart';
import '../hc/errors.dart';
import '../hc/gateway.dart';
import '../hc/mirror.dart';
import '../hc/terminal.dart';
import 'agent_views.dart';
import 'launch_recipe.dart';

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
    DateTime Function()? now,
    void Function(String message)? log,
  }) : _now = now ?? DateTime.now,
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

  /// Opens the database sessions for the chat rows.
  final WithSession withSession;
  final DateTime Function() _now;
  final void Function(String message) _log;
  final _chats = <int, Chat>{};
  final _views = <String, AgentView>{};
  final _fleet = StreamController<FleetEvent>.broadcast(sync: true);
  final _readiness = <String, Timer>{};
  final _sendTurns = <String, int>{};
  final _strangers = <String>{};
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
    await gateway.stop();
    await _fleet.close();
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

  /// The turn the last message to [agentId] went in at (SPEC §9.6).
  int? sendTurn(String agentId) => _sendTurns[agentId];

  /// Creates the chat row and starts its agent (§8). Returns once hc runs it;
  /// readiness follows on the fleet.
  Future<AgentView> launch(LaunchRequest request) async {
    if (request.kind == AgentKind.unknown) {
      throw AgentException(
        kind: AgentErrorKind.invalid,
        message: 'unknown agent kind',
      );
    }
    if (!request.cwd.startsWith('/') || !Directory(request.cwd).existsSync()) {
      throw AgentException(
        kind: AgentErrorKind.invalid,
        message: 'no folder at ${request.cwd}',
      );
    }
    final chat = await withSession(
      (session) => Chat.db.insertRow(
        session,
        Chat(agentKind: request.kind, cwd: request.cwd, createdAt: _now()),
      ),
    );
    _chats[chat.id!] = chat;
    final recipe = LaunchRecipe.forAgent(
      kind: request.kind,
      chatId: chat.id!,
      hooksDirectory: hooksDirectory,
      model: request.model,
      task: request.task,
    );
    final HcTerminal terminal;
    try {
      terminal = await _hc(
        () => gateway.run(
          argv: recipe.argv,
          cwd: request.cwd,
          env: recipe.env,
          labels: recipe.labels,
        ),
      );
    } catch (_) {
      _chats.remove(chat.id);
      await withSession((session) => Chat.db.deleteRow(session, chat));
      rethrow;
    }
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
        );
  }

  /// Sends [text] straight in, whatever the agent is doing (D11), or with
  /// [interrupt], stops its turn first (§9.6). hc refuses a blocked agent.
  Future<void> send(
    String agentId,
    String text, {
    bool interrupt = false,
  }) async {
    _agent(agentId);
    if (interrupt) {
      await _hc(() => gateway.interrupt(agentId));
      await _untilNotWorking(agentId);
    }
    final sent = await _hc(() => gateway.send(agentId, text));
    _sendTurns[agentId] = sent.turn;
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
    } on HcException catch (error) {
      throw AgentException(
        kind: switch (error.kind) {
          'blocked' => AgentErrorKind.blocked,
          'finished' => AgentErrorKind.stopped,
          'not_found' => AgentErrorKind.notFound,
          'invalid_params' || 'spawn_failed' => AgentErrorKind.invalid,
          _ => AgentErrorKind.failed,
        },
        message: error.message,
      );
    } on HcUnavailableException catch (error) {
      throw AgentException(
        kind: AgentErrorKind.unavailable,
        message: error.message,
      );
    } on HcProtocolException catch (error) {
      throw AgentException(kind: AgentErrorKind.failed, message: error.message);
    }
  }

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
    _watchReadiness(terminal);
    return agentViewOf(
      terminal,
      chatId: chatId,
      now: _now(),
      attentionAfter: attentionAfter,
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
  void _endGoneChats(Map<String, HcTerminal> terminals) {
    for (final chat in _chats.values.toList()) {
      final address = chat.hcAddress;
      if (chat.endedAt != null || address == null) continue;
      final terminal = terminals[address];
      if (terminal == null || !terminal.live) _endChat(chat.id);
    }
  }

  void _endChat(int? chatId) {
    final chat = _chats[chatId];
    if (chat == null || chat.endedAt != null) return;
    final ended = chat.copyWith(endedAt: _now());
    _chats[chatId!] = ended;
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
