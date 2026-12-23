import 'dart:async';
import 'dart:io';
import 'dart:math';

import 'package:hc_client/hc_client.dart';

import '../agents/agent_programs.dart';
import '../agents/credential_files.dart';
import '../agents/launch_recipe.dart';
import '../agents/server_hc.dart';
import '../generated/protocol.dart';
import '../team/tokens.dart';
import 'machine_service.dart' show MachineService;
import 'subscriptions.dart';

/// Claude's subscriptions other than Main, each read with no message
/// (S223; subscriptions.md, Each subscription's windows): a hidden
/// terminal on its token runs its agent with Ruddr's status line drawn
/// again every few seconds (AccountPart.windowsFlags), and nothing typed
/// into it. Claude's own request as it starts brings the account's
/// windows to its next line, which its hook sends the server
/// (`hooks/statusline.sh`), which labels its terminal with them, where the
/// machine takes them as any status line's (MachineService). The terminal
/// is stopped and removed at its first label with windows, or once [wait]
/// passed with none.
///
/// - **Hidden:** labelled the server's (`app=ruddr`), its agent's and its
///   subscription's, so the machine reads its label, with
///   [LaunchRecipe.readLabel] in place of a chat's: no fleet, chat count
///   or Providers' row of chats holds it. That label's value is the
///   read's own key, which no other read, of this server or one before
///   it, shares.
/// - **Its own voice** (S664): a token made for the read alone, in its
///   terminal's RUDDR_TOKEN as a chat's launch has its chat's, which its
///   status line's hook sends with each line. The server takes a line by it
///   from the read's own terminal while the read is under way, and by no
///   other ([takes]); it's no chat's, so nothing else is.
/// - **The subscription's token** goes in a file of [credentials] that its
///   launch's shell reads into its process and removes
///   (LoginShell.credential), never in its command line or hc's records;
///   the file goes as the read ends, should its shell not have run.
/// - **At most once each [every]** for a subscription, counted from each
///   read's start, whether it read windows or not; a read whose run hc
///   didn't answer counts as none.
/// - **Only its own reads run:** from [start] on, each read's terminal hc
///   shows that's no read under way here is stopped and removed as hc
///   shows it, at each connect too: one a server before left, or one whose
///   run went unanswered as hc's connection went.
/// - **In [folder],** the server's own, through your login shell in its
///   form, given the full paths a chat's launch is given ([paths]; S267),
///   so its status line's hook finds the CLI and the server: its owner's
///   paths, `XDG_DATA_HOME` among them, as Claude installs itself there.
///   Claude saves no session of a run sent no message (S223's probe).
final class TokenReads {
  TokenReads({
    required this.gateway,
    required this.subscriptions,
    required this.hooksDirectory,
    required this.folder,
    required this.credentials,
    this.paths = const LaunchPaths(),
    Duration? every,
    Duration? wait,
    Duration? stopWait,
    Random? random,
    DateTime Function()? now,
    void Function(String message)? log,
  }) : every = every ?? const Duration(minutes: 30),
       wait = wait ?? const Duration(minutes: 1),
       stopWait = stopWait ?? const Duration(seconds: 5),
       _random = random ?? Random.secure(),
       _now = now ?? DateTime.now,
       _log = log ?? ((_) {});

  /// The hc the reads' terminals run in, the chats' own.
  final HcGateway gateway;

  /// The subscriptions whose tokens it reads with.
  final Subscriptions subscriptions;

  /// The hooks' folder, whose status line its terminals run.
  final String hooksDirectory;

  /// The folder its terminals run in.
  final String folder;

  /// Where each read's token's file is written.
  final CredentialFiles credentials;

  /// What each read's launch is given, as a chat's is (S267): the login
  /// shell it goes through, and the full paths of the server, the CLI and
  /// hc. Bash's alone by default, for a test's.
  final LaunchPaths paths;

  /// How often a subscription is read at most.
  final Duration every;

  /// How long a read waits for a label with windows before it stops.
  final Duration wait;

  /// How long a stopped read's program is given to end before its
  /// terminal is removed.
  final Duration stopWait;

  final Random _random;
  final DateTime Function() _now;
  final void Function(String message) _log;

  /// This run's part of each read's key: the time it was made, so no
  /// read of a server before shares one.
  final _run = DateTime.now().microsecondsSinceEpoch.toRadixString(36);

  /// How many reads this run started, the last part of each one's key.
  var _count = 0;

  /// When each subscription's latest read started, by its id.
  final _started = <int, DateTime>{};

  /// The secret of each read under way's token, as a chat's row keeps its
  /// own ([newTokenSecret]), by the read's key, its terminal's
  /// [LaunchRecipe.readLabel].
  final _live = <String, String>{};

  /// Each read under way, until its terminal is stopped and its file gone.
  final _reads = <Future<void>>{};

  /// Each stop under way, by its terminal's address.
  final _stops = <String, Future<void>>{};

  /// What hc shows, from [start] on.
  StreamSubscription<HcChange>? _watch;

  /// Ends each read under way at once ([close]).
  final _closing = Completer<void>();

  /// Stops, now and as hc shows them from now on, its snapshot at each
  /// connect among them, each read's terminal that's no read under way
  /// here: one a server before left running, an idle agent that would
  /// hold its memory until hc ends, or one whose run's answer hc's
  /// connection lost.
  void start() {
    if (_watch != null || _closing.isCompleted) return;
    _watch = gateway.changes.listen((change) {
      switch (change) {
        case HcAdded(:final terminal) || HcChanged(:final terminal):
          _leftOver(terminal);
        case HcResync(:final terminals):
          terminals.values.forEach(_leftOver);
        case HcRemoved():
          break;
      }
    });
    [...gateway.terminals.values].forEach(_leftOver);
  }

  /// Reads subscription [id]'s windows with no message, unless one of its
  /// reads started within [every], it isn't kept, or the reads closed.
  /// Completes once the read ended, its terminal stopped and removed; at
  /// once for none. Never throws: what fails is logged.
  Future<void> read(int id) {
    final row = subscriptions.ofAgent(tokenAgent, id);
    final now = _now();
    final last = _started[id];
    if (_closing.isCompleted ||
        row == null ||
        (last != null && now.difference(last) < every)) {
      return Future.value();
    }
    _started[id] = now;
    final read = _read(row, started: now);
    _reads.add(read);
    unawaited(read.whenComplete(() => _reads.remove(read)));
    return read;
  }

  /// Whether [token] is the one the read under way in [terminal] was
  /// given, by which its status line's hook speaks (S664): false for
  /// another terminal, a read's or not, and once the read ended.
  bool takes(String token, HcTerminal terminal) {
    final secret = _live[terminal.labels[LaunchRecipe.readLabel]];
    return secret != null && isTokenOf(token, secret);
  }

  /// Ends each read under way, its terminal stopped and removed, and
  /// starts none from now.
  Future<void> close() async {
    if (!_closing.isCompleted) _closing.complete();
    await _watch?.cancel();
    await Future.wait([..._reads]);
    await Future.wait([..._stops.values]);
  }

  /// [read]'s read of [row], which started at [started].
  Future<void> _read(
    AgentSubscription row, {
    required DateTime started,
  }) async {
    final program = programOf(tokenAgent);
    final flags = program?.account?.windowsFlags;
    final variable = program?.credentialVariable;
    if (program == null || flags == null || variable == null) return;
    final id = row.id!;
    final key = '$id.$_run.${_count++}';
    final String file;
    try {
      await Directory(folder).create(recursive: true);
      file = await credentials.write('read-$id', row.token);
    } on Object catch (error) {
      _log('subscription ${row.name} couldn\'t be read: $error');
      return;
    }
    final secret = _live[key] = newTokenSecret(_random);
    // Its terminal, by its key, its label coming before hc's answer to its
    // run, or in place of one hc's connection lost.
    String? address;
    final ended = Completer<bool>();
    void look(HcTerminal terminal) {
      if (ended.isCompleted || terminal.labels[LaunchRecipe.readLabel] != key) {
        return;
      }
      address ??= terminal.address;
      final label = terminal.labels[MachineService.limitsLabel];
      if (program.usageOfLimits(label) != null) {
        ended.complete(true);
      } else if (!terminal.live) {
        ended.complete(false);
      }
    }

    final watch = gateway.changes.listen((change) {
      switch (change) {
        case HcAdded(:final terminal) || HcChanged(:final terminal):
          look(terminal);
        case HcResync(:final terminals):
          terminals.values.forEach(look);
          if (address case final known?
              when terminals[known] == null && !ended.isCompleted) {
            ended.complete(false);
          }
        case HcRemoved(:final terminal):
          if (terminal.address == address && !ended.isCompleted) {
            ended.complete(false);
          }
      }
    });
    try {
      try {
        look(
          await gateway.run(
            argv: [
              ...paths.shell.credential(variable, reached: paths.reached),
              file,
              program.command,
              ...flags,
            ],
            cwd: folder,
            env: {
              'RUDDR_AGENT': '1',
              'RUDDR_HOOKS': hooksDirectory,
              'RUDDR_TOKEN': newToken(_random, secret),
              ...paths.env,
            },
            labels: {
              'app': 'ruddr',
              'ruddr.agent': program.kind.name,
              LaunchRecipe.subscriptionLabel: '$id',
              LaunchRecipe.readLabel: key,
            },
          ),
        );
      } on Object catch (error) {
        // No read, as far as hc answered: the next one isn't held back.
        if (_started[id] == started) _started.remove(id);
        _log('subscription ${row.name} couldn\'t be read: $error');
        return;
      }
      final timer = Timer(wait, () {
        if (!ended.isCompleted) ended.complete(false);
      });
      final read = await Future.any([
        ended.future,
        _closing.future.then((_) => false),
      ]);
      timer.cancel();
      if (!read && !_closing.isCompleted) {
        _log(
          'subscription ${row.name} showed no windows within '
          '${wait.inSeconds} s',
        );
      }
    } finally {
      _live.remove(key);
      await watch.cancel();
      // Its terminal, and any other of its key hc holds now; one hc shows
      // later is stopped as it shows it ([start]).
      await Future.wait([
        for (final terminal in [...gateway.terminals.values])
          if (terminal.labels[LaunchRecipe.readLabel] == key)
            _stop(terminal.address),
      ]);
      try {
        await credentials.drop(file);
      } on FileSystemException catch (error) {
        _log('a read\'s token file couldn\'t be removed: ${error.message}');
      }
    }
  }

  /// Stops [terminal] when it's a read's that's none under way here.
  void _leftOver(HcTerminal terminal) {
    final key = terminal.labels[LaunchRecipe.readLabel];
    if (key == null || _live.containsKey(key)) return;
    unawaited(_stop(terminal.address));
  }

  /// Stops the read at [address], as Stop ends a chat's terminal
  /// ([TerminalEnd.endTerminal]), or removes it once it ended: the stop
  /// already under way for it, if any. Nothing for one hc no longer holds.
  Future<void> _stop(String address) {
    final under = _stops[address];
    if (under != null) return under;
    final stop = _end(address);
    _stops[address] = stop;
    unawaited(stop.whenComplete(() => _stops.remove(address)));
    return stop;
  }

  /// [_stop]'s stop of [address]. Never throws: what fails is logged, and
  /// tried again as hc next shows it.
  Future<void> _end(String address) async {
    final terminal = gateway.terminals[address];
    if (terminal == null) return;
    try {
      if (terminal.live) {
        await gateway.endTerminal(address, within: stopWait);
      } else {
        await gateway.rm(address);
      }
    } on HcException catch (error) {
      // Gone already: nothing is left of it.
      if (error.kind != 'not_found') {
        _log('the read $address couldn\'t be stopped: $error');
      }
    } on Object catch (error) {
      _log('the read $address couldn\'t be stopped: $error');
    }
  }
}
