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
import '../server_clock.dart';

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
/// - **When each printed** (S393; terminal/p5 D, p8 A): each that runs has
///   its output watched with hc's `terminal.wait` ([HcGateway.watchOutput]),
///   from its start or the server's until it ends or goes, never an
///   agent's. It's printing from a print until it printed nothing for
///   [quiet], and when it last printed is a label of its own
///   ([printedLabel]), so a restart lists it as it was until it prints
///   again. One that printed since you last looked at it, while no view is
///   open on it, is unseen: its dot. One you leave as it's printing is
///   watched for its next print besides ([_watchNextPrint]), as its watch
///   tells only when it starts and stops: its dot comes with that print,
///   told once however much it prints on (L621).
/// - **Ended with its chat:** archiving or deleting the team's chat stops
///   and removes its terminals. Pause all leaves them, as they aren't
///   agents.
/// - **What it left running ends with it** (S628): a tab's ×, and its
///   chat's archive or delete, end what was started in it too, detached
///   or not, as hc did up to 0.1.18 ([AgentService.leftovers]).
final class ChatTerminals {
  ChatTerminals({
    required this.agents,
    this.shell = LoginShell.bash,
    Duration? stopWait,
    this.quiet = const Duration(seconds: 5),
    DateTime Function()? now,
    void Function(String message)? log,
  }) : stopWait = stopWait ?? const Duration(seconds: 5),
       _now = now ?? serverNow,
       _log = log ?? ((_) {});

  /// The chats, their teams and folders, and the hc they run in, the
  /// agents' own, with the sizer of the views open on its terminals.
  final AgentService agents;

  /// Your login shell, which each terminal runs.
  final LoginShell shell;

  /// How long a terminal's shell is given to end, once stopped, before its
  /// terminal is removed.
  final Duration stopWait;

  /// How long a terminal prints nothing before it's no longer printing,
  /// hc_client's own by default.
  final Duration quiet;

  final DateTime Function() _now;
  final void Function(String message) _log;

  /// The label that keeps when you last looked at a terminal, in
  /// milliseconds since the epoch, by the server's clock.
  static const seenLabel = 'ruddr.seen';

  /// The label that keeps when a terminal last printed (S393), in
  /// milliseconds since the epoch, as its output's watch saw it.
  static const printedLabel = 'ruddr.printed';

  final _follows = <StreamSubscription<Object?>>[];

  /// The watch of each running terminal of yours' output, by address.
  final _outputs = <String, HcOutputWatch>{};

  /// The watch for the next print of each terminal of yours that was
  /// printing as you left it, by address, until that print
  /// ([_watchNextPrint]).
  final _nextPrints = <String, HcOutputWatch>{};

  /// Whether each terminal this server watched is printing, and when it
  /// last printed, as its watch last told; [printedLabel] keeps the time.
  final _printed = <String, ({bool printing, int atMs})>{};

  /// When this server last marked each terminal seen, ms since the epoch:
  /// hc keeps it ([seenLabel]), told again once it's back when it was away
  /// as it was set ([_keepInHc]).
  final _seenMs = <String, int>{};

  /// How many views are open on each terminal, by address: you're looking
  /// at it while one is.
  final _viewing = <String, int>{};

  /// Told each time what this server knows of a terminal before hc does
  /// changes: whether it's printing and when it printed, when it was seen,
  /// or a view opened or closed on it.
  final _known = StreamController<void>.broadcast();

  var _closed = false;

  HcGateway get gateway => agents.gateway;

  /// Follows the chats: once the server's state is whole, each team's chat
  /// archived or deleted ends its terminals. Watches each running terminal
  /// of yours' output, as hc tells them, from now on.
  void start() {
    _follows.add(
      gateway.changes.listen((change) {
        if (change is HcResync) _keepInHc();
        if (switch (change) {
          HcResync() => true,
          HcAdded(:final terminal) ||
          HcChanged(:final terminal) ||
          HcRemoved(:final terminal) => _teamIdOf(terminal) != null,
        }) {
          _watchOutputs();
        }
      }),
    );
    if (gateway.synced) _watchOutputs();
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

  /// Stops following the chats and watching the terminals' output. The
  /// terminals run on in hc.
  Future<void> close() async {
    _closed = true;
    for (final follow in _follows) {
      await follow.cancel();
    }
    _follows.clear();
    final watches = [..._outputs.values, ..._nextPrints.values];
    _outputs.clear();
    _nextPrints.clear();
    for (final watch in watches) {
      await watch.cancel();
    }
    await _known.close();
  }

  /// Watches the output of each terminal of yours that runs, as hc tells
  /// them now, and ends the watch of each that ended or went, with what it
  /// saw last ([_endOutput]).
  void _watchOutputs() {
    if (_closed) return;
    final running = {
      for (final terminal in gateway.terminals.values)
        if (terminal.live && _teamIdOf(terminal) != null) terminal.address,
    };
    for (final address in [..._outputs.keys]) {
      if (!running.contains(address)) _endOutput(address);
    }
    _printed.removeWhere(
      (address, _) => !gateway.terminals.containsKey(address),
    );
    _seenMs.removeWhere(
      (address, _) => !gateway.terminals.containsKey(address),
    );
    for (final address in running) {
      if (_outputs.containsKey(address)) continue;
      final HcOutputWatch watch;
      try {
        watch = gateway.watchOutput(address, quiet: quiet);
      } on StateError {
        // Its gateway stopped, as the server does.
        return;
      }
      _outputs[address] = watch;
      watch.changes.listen(
        (change) => switch (change) {
          HcPrinting(:final atMs) => _keepPrinted(address, true, atMs),
          HcQuiet(:final lastOutputMs) => _keepQuiet(address, lastOutputMs),
        },
      );
    }
  }

  /// Watches for the next print of the terminal at [address], whose last
  /// view closed, where it's printing: its output's own watch tells nothing
  /// more until it turns quiet, and what it prints from now on is unseen
  /// (L621). That print is kept, and its watch ends with it, or before it
  /// once the terminal turns quiet or ends, or a view opens on it.
  void _watchNextPrint(String address) {
    _endNextPrint(address);
    if (_closed || !(_outputs[address]?.printing ?? false)) return;
    final HcOutputWatch watch;
    try {
      watch = gateway.watchOutput(address, quiet: quiet);
    } on StateError {
      // Its gateway stopped, as the server does.
      return;
    }
    _nextPrints[address] = watch;
    watch.changes.listen((change) {
      if (change case HcPrinting(:final atMs)) {
        _endNextPrint(address);
        // It came after you left, even in that same millisecond.
        final seen = _seenMs[address];
        _keepPrinted(
          address,
          true,
          seen == null || atMs > seen ? atMs : seen + 1,
        );
      }
    });
  }

  /// Ends the watch for the next print of the terminal at [address], if any
  /// ([_watchNextPrint]).
  void _endNextPrint(String address) {
    if (_nextPrints.remove(address) case final watch?) {
      unawaited(watch.cancel());
    }
  }

  /// Keeps that the terminal at [address] is no longer printing, and that
  /// it printed last at [lastMs], as its output's watch saw it, or at the
  /// print kept since, whichever came later ([_watchNextPrint]).
  void _keepQuiet(String address, int lastMs) {
    _endNextPrint(address);
    _keepPrinted(address, false, _later(_printed[address]?.atMs, lastMs)!);
  }

  /// Ends the watch of the output of the terminal at [address], which
  /// ended or went: one that ended while printing, as its watch saw it,
  /// printed last when its watch last saw it print.
  void _endOutput(String address) {
    _endNextPrint(address);
    final watch = _outputs.remove(address);
    if (watch == null) return;
    unawaited(watch.cancel());
    if (_printed[address] case (
      printing: true,
      atMs: _,
    ) when gateway.terminals.containsKey(address)) {
      _keepQuiet(address, watch.lastOutputMs!);
    }
  }

  /// Keeps whether the terminal at [address] is [printing], and that it
  /// printed last at [atMs], ms since the epoch: told to the lists now,
  /// and its time kept in hc ([printedLabel]).
  void _keepPrinted(String address, bool printing, int atMs) {
    _printed[address] = (printing: printing, atMs: atMs);
    _tellKnown();
    unawaited(
      _label(address, {printedLabel: '$atMs'}, 'keep when $address printed'),
    );
  }

  /// Tells hc what this server keeps of its terminals of yours that hc
  /// doesn't hold, as when hc was away as it was set: when each was last
  /// seen ([seenLabel]) and when it last printed ([printedLabel]). Never
  /// throws: what fails is logged.
  void _keepInHc() {
    for (final terminal in gateway.terminals.values) {
      if (_teamIdOf(terminal) == null) continue;
      final address = terminal.address;
      final labels = terminal.labels;
      final keep = {
        if (_seenMs[address] case final seen?
            when seen > (int.tryParse(labels[seenLabel] ?? '') ?? -1))
          seenLabel: '$seen',
        if (_printed[address] case (
          atMs: final printed,
          printing: _,
        ) when '$printed' != labels[printedLabel])
          printedLabel: '$printed',
      };
      if (keep.isNotEmpty) {
        unawaited(_label(address, keep, 'keep what $address showed'));
      }
    }
  }

  /// Tells the lists what this server knows of a terminal changed.
  void _tellKnown() {
    if (!_known.isClosed) _known.add(null);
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
      throw agentErrorOf(error, whose: 'its') ?? error;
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
  /// for every device, and while it's open you're looking at it: what it
  /// prints then isn't unseen (S393; terminal.md, its dot says one printed
  /// while you weren't looking).
  ///
  /// Fails with [AgentException]: `notFound` for an address that isn't a
  /// terminal of yours; `unavailable` while hc isn't connected, or once its
  /// connection goes.
  Stream<TerminalEvent> view(String address, Stream<TerminalView> view) async* {
    await agents.untilRead();
    final terminal = _ownOf(address);
    _viewing.update(address, (open) => open + 1, ifAbsent: () => 1);
    _endNextPrint(address);
    await _seen(address);
    try {
      if (terminal.live) {
        yield* watchTerminal(
          gateway,
          address,
          view: view,
          sizes: agents.terminalSizes,
          readers: false,
          failure: (error) => agentErrorOf(error, whose: 'its') ?? error,
        );
      } else {
        yield* _lastScreen(terminal);
      }
    } finally {
      final left = _viewing.update(address, (open) => open - 1) == 0;
      if (left) _viewing.remove(address);
      // Its view closed and its seen time together, as one change.
      unawaited(_seen(address));
      if (left) _watchNextPrint(address);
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
      await gateway.closeTerminal(
        address,
        within: stopWait,
        leftovers: agents.leftovers,
      );
    } on Object catch (error) {
      throw agentErrorOf(error, whose: 'its') ?? error;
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
    StreamSubscription<void>? known;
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
        // A terminal that started or stopped printing, or that a view
        // opened or closed on.
        known = _known.stream.listen((_) => tell());
        tell();
      },
      onCancel: () async {
        cancelled = true;
        await changes?.cancel();
        await chats?.cancel();
        await known?.cancel();
      },
    );
    return out.stream;
  }

  /// [terminal], of team [team]'s chat, as the app lists it: when it last
  /// printed as its watch told, else as hc keeps it from before, and when
  /// it was seen, the later of as this server marked it and as hc keeps
  /// it.
  ChatTerminal _viewOf(HcTerminal terminal, int team) {
    final address = terminal.address;
    final printed = _printed[address];
    final seenAt = _at(
      _later(_seenMs[address], int.tryParse(terminal.labels[seenLabel] ?? '')),
    );
    final printedAt = _at(
      printed?.atMs ?? int.tryParse(terminal.labels[printedLabel] ?? ''),
    );
    return ChatTerminal(
      address: address,
      chatId: team,
      name: _nameOf(terminal),
      running: terminal.live,
      startedAt: _at(terminal.createdMs)!,
      endedAt: terminal.live ? null : _at(terminal.finishedMs),
      seenAt: seenAt,
      printing: printed?.printing ?? false,
      printedAt: printedAt,
      unseen:
          printedAt != null &&
          (seenAt == null || printedAt.isAfter(seenAt)) &&
          !_viewing.containsKey(address),
    );
  }

  /// What runs in [terminal]: its title, else its command's name.
  static String _nameOf(HcTerminal terminal) {
    final title = terminal.title.trim();
    if (title.isNotEmpty) return title;
    return terminal.argv.isEmpty ? '' : terminal.argv.first.split('/').last;
  }

  static int? _later(int? a, int? b) =>
      a == null || (b != null && b > a) ? b : a;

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
      throw agentErrorOf(error, whose: 'its') ?? error;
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

  /// Marks the terminal at [address] seen now: told to the lists at once,
  /// with whatever else changed with it, and kept in hc ([seenLabel]).
  /// Never throws: what fails is logged, and hc is told it once it's back
  /// ([_keepInHc]).
  Future<void> _seen(String address) {
    final seen = _seenMs[address] = _now().millisecondsSinceEpoch;
    _tellKnown();
    return _label(address, {seenLabel: '$seen'}, 'mark $address seen');
  }

  /// Sets [labels] on the terminal at [address], to [what]. Never throws:
  /// what fails is logged.
  Future<void> _label(
    String address,
    Map<String, String> labels,
    String what,
  ) async {
    try {
      await gateway.label(address, labels);
    } on Object catch (error) {
      _log('could not $what: $error');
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
        await gateway.closeTerminal(
          address,
          within: stopWait,
          leftovers: agents.leftovers,
        );
        _log('ended $address: chat $chatId was $why');
      } on Object catch (error) {
        _log('could not end $address as chat $chatId was $why: $error');
      }
    }
  }
}
