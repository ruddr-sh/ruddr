import 'dart:async';
import 'dart:convert';
import 'dart:typed_data';

import 'package:hc_client/hc_client.dart';

import '../agents/agent_moves.dart' show AgentMovedEvent;
import '../agents/agent_service.dart';
import '../agents/launch_recipe.dart';
import '../agents/live_terminal.dart';
import '../agents/server_hc.dart';
import '../generated/protocol.dart';
import '../machine/login_shell.dart';
import '../projects/repositories.dart';

/// A chat's own terminals (S378; terminal.md, *A chat's own terminals*,
/// terminal/p5 D, p7 B, p8 A): login shells of yours in hc, started from a
/// chat, listed with what hc reports of them, and watched and typed into
/// as an agent's live terminal is.
///
/// - **A team's:** each is its team's, labelled with the team's chat
///   ([LaunchRecipe.terminalLabel]), the coordinator's, whichever of the
///   team's chats started it, and runs in that chat's folder: one door's
///   terminals share one folder, and each of the team's chats lists them.
/// - **What hc reports of it, alone:** its title, else its command; whether
///   it runs; when it started and when it ended. Ruddr reads nothing on its
///   screen, so no reader needs its width.
/// - **Kept in hc:** the list is the gateway's mirror's, read by the
///   labels, so a restart of the server or of hc lists them again. When you
///   last looked at one is a label of its own ([seenLabel]), so every
///   device reads the same.
/// - **Ended with its chat:** archiving or deleting the team's chat stops
///   and removes its terminals. Pause all leaves them, as they aren't
///   agents.
final class ChatTerminals {
  ChatTerminals({
    required this.agents,
    this.shell = LoginShell.bash,
    Duration? stopWait,
    DateTime Function()? now,
    void Function(String message)? log,
  }) : stopWait = stopWait ?? const Duration(seconds: 5),
       _now = now ?? DateTime.now,
       _log = log ?? ((_) {});

  /// The chats, their teams and folders, and the hc they run in, the
  /// agents' own, with the sizer of the views open on its terminals.
  final AgentService agents;

  /// Your login shell, which each terminal runs.
  final LoginShell shell;

  /// How long a terminal's shell is given to end, once stopped, before its
  /// terminal is removed.
  final Duration stopWait;

  final DateTime Function() _now;
  final void Function(String message) _log;

  /// The label that keeps when you last looked at a terminal, in
  /// milliseconds since the epoch, by the server's clock.
  static const seenLabel = 'ruddr.seen';

  final _follows = <StreamSubscription<Object?>>[];

  HcGateway get gateway => agents.gateway;

  /// Follows the chats: once the server's state is whole, each team's chat
  /// archived or deleted ends its terminals.
  void start() {
    _follows
      ..add(
        agents.followWhole<AgentMovedEvent>(agents.moved, (event) {
          if (!event.before.archived && event.moved.record.archived) {
            unawaited(_endAllOf(event.chatId, 'archived'));
          }
        }),
      )
      ..add(
        agents.followWhole<ChatChange>(agents.chatChanges, (change) {
          if (change.gone) unawaited(_endAllOf(change.chat.id!, 'deleted'));
        }),
      );
  }

  /// Stops following the chats. The terminals run on in hc.
  Future<void> close() async {
    for (final follow in _follows) {
      await follow.cancel();
    }
    _follows.clear();
  }

  /// Starts a terminal of yours for chat [chatId]'s team: your login shell,
  /// in the team's chat's folder, labelled with that chat. Returns it as
  /// hc started it.
  ///
  /// Throws [AgentException]: `notFound` for a chat this server doesn't
  /// have; `unavailable` before hc told this server its terminals, or when
  /// hc couldn't start it, as with hc away.
  Future<ChatTerminal> open(int chatId) async {
    await agents.untilRead();
    final team = _teamOf(chatId);
    final HcTerminal terminal;
    try {
      terminal = await gateway.run(
        argv: shell.interactive,
        cwd: Repositories.withHome(team.cwd, agents.home),
        labels: {
          ...ServerHc.filter,
          LaunchRecipe.terminalLabel: '${team.id}',
        },
      );
    } on Object catch (error) {
      throw agentErrorOf(error) ?? error;
    }
    _log('chat ${team.id} started ${terminal.address}');
    return _viewOf(terminal, team.id!);
  }

  /// Chat [chatId]'s terminals, its team's, as hc reports them: all of
  /// them first, then all of them again each time that changes, once the
  /// chats are read and hc told this server its terminals, and again after
  /// each time hc tells them anew. A member's chat lists its coordinator's;
  /// its team is read as each list is, so one detached lists its own from
  /// then on (SPEC §8.5), and one that went lists none.
  ///
  /// Fails with [AgentException] `notFound` for a chat this server doesn't
  /// have.
  Stream<TerminalsEvent> watch(int chatId) => _watch(() async {
    await agents.loaded;
    _teamOf(chatId);
    return (int each) => each == _teamIdNow(chatId);
  });

  /// Project [projectId]'s terminals, every chat's of it, by chat, as
  /// [watch] gives a chat's: a chat with none has none listed.
  Stream<TerminalsEvent> watchProject(int projectId) => _watch(() async {
    await agents.loaded;
    return (int team) => agents.chat(team)?.projectId == projectId;
  });

  /// The terminal of yours at [address], watched and typed into as an
  /// agent's live terminal is ([watchTerminal]): sized to the narrowest
  /// view open on it, [view]'s among them, and typed into through that one
  /// sizer, never narrow, as no reader watches it. One whose shell ended
  /// gives its last screen, hc's screen and history as text at its last
  /// size, then its end. Opening it, and closing it, marks it seen then,
  /// for every device.
  ///
  /// Fails with [AgentException]: `notFound` for an address that isn't a
  /// terminal of yours; `unavailable` while hc isn't connected, or once its
  /// connection goes.
  Stream<TerminalEvent> view(String address, Stream<TerminalView> view) async* {
    await agents.untilRead();
    final terminal = _ownOf(address);
    await _seen(address);
    try {
      if (terminal.live) {
        yield* watchTerminal(
          gateway,
          address,
          view: view,
          sizes: agents.terminalSizes,
          readers: false,
          failure: (error) => agentErrorOf(error) ?? error,
        );
      } else {
        yield* _lastScreen(terminal);
      }
    } finally {
      unawaited(_seen(address));
    }
  }

  /// A tab's ×: stops the terminal of yours at [address] and removes it
  /// from hc, or removes it once its shell ended.
  ///
  /// Throws [AgentException]: `notFound` for an address that isn't a
  /// terminal of yours; `unavailable` with hc away; what else hc refuses,
  /// as its own.
  Future<void> end(String address) async {
    await agents.untilRead();
    _ownOf(address);
    try {
      await gateway.closeTerminal(address, within: stopWait, now: _now);
    } on Object catch (error) {
      throw agentErrorOf(error) ?? error;
    }
    _log('ended $address');
  }

  /// The team's chat of chat [chatId]: its coordinator's, else its own.
  ///
  /// Throws [AgentException] `notFound` for a chat this server doesn't
  /// have.
  Chat _teamOf(int chatId) {
    final chat = agents.chat(chatId);
    if (chat == null) {
      throw AgentException(
        kind: AgentErrorKind.notFound,
        message: 'no chat $chatId',
      );
    }
    return agents.chat(chat.coordinatorChatId ?? chatId) ?? chat;
  }

  /// The id of chat [chatId]'s team's chat now ([_teamOf]); null for a
  /// chat this server no longer has.
  int? _teamIdNow(int chatId) =>
      agents.chat(chatId) == null ? null : _teamOf(chatId).id;

  /// The terminal of yours at [address], as hc reports it now.
  ///
  /// Throws [AgentException] `notFound` for any other.
  HcTerminal _ownOf(String address) {
    final terminal = gateway.terminals[address];
    if (terminal == null || _teamIdOf(terminal) == null) {
      throw AgentException(
        kind: AgentErrorKind.notFound,
        message: 'no terminal of yours at $address',
      );
    }
    return terminal;
  }

  /// The id of [terminal]'s team's chat, for a terminal of yours; null for
  /// any other.
  static int? _teamIdOf(HcTerminal terminal) =>
      int.tryParse(terminal.labels[LaunchRecipe.terminalLabel] ?? '');

  /// The terminals of the teams [whose] holds, as hc reports them now: by
  /// chat, each chat's oldest first.
  List<ChatTerminal> _listOf(bool Function(int team) whose) => [
    for (final terminal in gateway.terminals.values)
      if (_teamIdOf(terminal) case final team? when whose(team))
        _viewOf(terminal, team),
  ]..sort(_order);

  static int _order(ChatTerminal a, ChatTerminal b) {
    final chat = a.chatId.compareTo(b.chatId);
    if (chat != 0) return chat;
    final started = a.startedAt.compareTo(b.startedAt);
    return started != 0 ? started : a.address.compareTo(b.address);
  }

  /// The terminals of the teams the scope it resolves to holds: all of
  /// them once hc told them, then again each time one of them changes or
  /// hc tells them anew, unless they stand as last told.
  Stream<TerminalsEvent> _watch(
    Future<bool Function(int team)> Function() scope,
  ) {
    late final StreamController<TerminalsEvent> out;
    StreamSubscription<HcChange>? changes;
    StreamSubscription<ChatChange>? chats;
    var cancelled = false;
    String? told;
    bool Function(int team)? whose;

    void tell() {
      final scoped = whose;
      if (scoped == null || !gateway.synced || out.isClosed) return;
      final terminals = _listOf(scoped);
      final now = jsonEncode([for (final it in terminals) it.toJson()]);
      if (now == told) return;
      out.add(
        TerminalsEvent(
          kind: told == null
              ? TerminalsEventKind.snapshot
              : TerminalsEventKind.changed,
          terminals: terminals,
        ),
      );
      told = now;
    }

    out = StreamController<TerminalsEvent>(
      onListen: () async {
        try {
          whose = await scope();
        } on Object catch (error, stack) {
          if (!cancelled) {
            out.addError(error, stack);
            await out.close();
          }
          return;
        }
        if (cancelled) return;
        changes = gateway.changes.listen((change) {
          if (switch (change) {
            HcResync() => true,
            HcAdded(:final terminal) ||
            HcChanged(:final terminal) ||
            HcRemoved(:final terminal) => _teamIdOf(terminal) != null,
          }) {
            tell();
          }
        });
        // A chat that moved to another project, or went.
        chats = agents.chatChanges.listen((_) => tell());
        tell();
      },
      onCancel: () async {
        cancelled = true;
        await changes?.cancel();
        await chats?.cancel();
      },
    );
    return out.stream;
  }

  /// [terminal], of team [team]'s chat, as the app lists it.
  ChatTerminal _viewOf(HcTerminal terminal, int team) => ChatTerminal(
    address: terminal.address,
    chatId: team,
    name: _nameOf(terminal),
    running: terminal.live,
    startedAt: _at(terminal.createdMs)!,
    endedAt: terminal.live ? null : _at(terminal.finishedMs),
    seenAt: _at(int.tryParse(terminal.labels[seenLabel] ?? '')),
  );

  /// What runs in [terminal]: its title, else its command's name.
  static String _nameOf(HcTerminal terminal) {
    final title = terminal.title.trim();
    if (title.isNotEmpty) return title;
    return terminal.argv.isEmpty ? '' : terminal.argv.first.split('/').last;
  }

  static DateTime? _at(int? ms) =>
      ms == null ? null : DateTime.fromMillisecondsSinceEpoch(ms, isUtc: true);

  /// The last screen of [terminal], whose shell ended: its size, its
  /// screen and history as hc keeps them, as text, and its end.
  Stream<TerminalEvent> _lastScreen(HcTerminal terminal) async* {
    final address = terminal.address;
    final ({String text, int cols, int rows}) last;
    try {
      last = await _readLast(address);
    } on Object catch (error) {
      throw agentErrorOf(error) ?? error;
    }
    yield TerminalEvent(
      kind: TerminalEventKind.size,
      cols: last.cols,
      rows: last.rows,
      narrow: false,
    );
    yield TerminalEvent(
      kind: TerminalEventKind.output,
      bytes: ByteData.sublistView(
        Uint8List.fromList(utf8.encode(last.text.replaceAll('\n', '\r\n'))),
      ),
    );
    yield TerminalEvent(
      kind: TerminalEventKind.ended,
      reason: terminal.reason,
      exitCode: terminal.exitCode,
    );
  }

  /// The screen and history of the terminal at [address], as text, with
  /// its size, as hc keeps them.
  Future<({String text, int cols, int rows})> _readLast(String address) async {
    final screen = await gateway.read(address, lines: terminalHistory);
    final record = await gateway.call('terminal.get', {'terminal': address});
    final fields = record is Map ? record : const {};
    return (
      text: screen.text,
      cols: fields['cols'] is int ? fields['cols'] as int : 0,
      rows: fields['rows'] is int ? fields['rows'] as int : 0,
    );
  }

  /// Marks the terminal at [address] seen now. Never throws: what fails is
  /// logged.
  Future<void> _seen(String address) async {
    try {
      await gateway.label(address, {
        seenLabel: '${_now().millisecondsSinceEpoch}',
      });
    } on Object catch (error) {
      _log('could not mark $address seen: $error');
    }
  }

  /// Stops and removes each terminal of chat [chatId]'s, as it [why].
  /// Never throws: what fails is logged.
  Future<void> _endAllOf(int chatId, String why) async {
    final own = [
      for (final terminal in gateway.terminals.values)
        if (_teamIdOf(terminal) == chatId) terminal.address,
    ];
    for (final address in own) {
      try {
        await gateway.closeTerminal(address, within: stopWait, now: _now);
        _log('ended $address: chat $chatId was $why');
      } on Object catch (error) {
        _log('could not end $address as chat $chatId was $why: $error');
      }
    }
  }
}
