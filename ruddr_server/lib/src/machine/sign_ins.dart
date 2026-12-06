import 'dart:async';
import 'dart:io';

import 'package:hc_client/hc_client.dart';

import '../agents/agent_programs.dart';
import '../agents/credential_files.dart' show onlyYours;
import '../agents/launch_recipe.dart';
import '../agents/live_terminal.dart';
import '../agents/server_hc.dart';
import '../generated/protocol.dart';
import 'login_folders.dart';
import 'subscriptions.dart';

/// A new subscription signed in from Ruddr (S351; subscriptions.md, One
/// machine for every agent), for an agent whose subscriptions are login
/// files Ruddr can sign in (AgentProgram.signInFlags), as Grok's: its
/// program's login runs in a terminal of hc's that the app shows you, its
/// credential variable naming the login file in a new folder of
/// [folders], and the subscription is kept with that file once its program
/// reads the file logged in ([loggedIn]), as `grok whoami` does.
///
/// - **It ends** when its program ends, as once you signed in, or when its
///   view closes: its terminal is stopped and removed, and its login read
///   then.
/// - **Nothing is kept before:** a sign-in whose login doesn't read in
///   leaves no file behind, its whole folder gone with its locks and its
///   sign-in page.
/// - **Its terminal is recorded** in its folder, by hc's address and when
///   hc made it, until its subscription is kept, so a start after a server
///   that stopped mid-sign-in closes that terminal alone ([sweep]), never
///   one by its name, its labels or its command. One its end couldn't stop,
///   as with hc away, keeps its folder and its record until hc is back,
///   then goes as [sweep]'s do.
/// - **Its terminal is the server's own,** labelled `app=ruddr` and with
///   [LaunchRecipe.signInLabel] in place of a chat's: no fleet, chat count
///   or Providers' row holds it.
final class SignIns {
  SignIns({
    required this.gateway,
    required this.subscriptions,
    required this.folders,
    required this.loggedIn,
    required this.sizes,
    this.paths = const LaunchPaths(),
    Duration? stopWait,
    void Function(String message)? log,
  }) : stopWait = stopWait ?? const Duration(seconds: 5),
       _log = log ?? ((_) {});

  /// The hc its terminals run in, the chats' own.
  final HcGateway gateway;

  /// The subscriptions a sign-in keeps its subscription in.
  final Subscriptions subscriptions;

  /// Where each sign-in's folder is made.
  final LoginFolders folders;

  /// Whether [kind]'s program reads the login in [file] logged in, as its
  /// `grok whoami` does under `GROK_AUTH_PATH` (ProviderAccounts.loggedIn);
  /// null when it couldn't tell.
  final Future<bool?> Function(AgentKind kind, {String? file}) loggedIn;

  /// The sizes of the views open on the terminals, the chats' own: a
  /// sign-in's view sizes and types into its terminal as a chat's does.
  final TerminalSizes sizes;

  /// What each sign-in's launch goes through: the login shell, so its
  /// program is found where your profile puts it.
  final LaunchPaths paths;

  /// How long a stopped sign-in's program is given to end before its
  /// terminal is removed.
  final Duration stopWait;

  final void Function(String message) _log;

  /// The names signing in now, each with its agent, in lower case.
  final _signing = <(AgentKind, String)>{};

  /// Each sign-in's end under way.
  final _ends = <Future<void>>{};

  /// The terminals of the folders [sweep] found, which it closes once hc
  /// tells its terminals, by folder.
  final _left = <String, ({String address, int createdMs})>{};

  StreamSubscription<HcChange>? _watch;
  Future<void>? _closing;

  /// Signs [kind]'s new subscription [name] in, in a terminal [view] shows,
  /// sizes and types into, as a chat's live terminal's does
  /// (watchTerminal): its events, as it streams them, until its program
  /// ends. The stream ends once its login was read: done when the
  /// subscription is kept, and with [AgentException] `invalid` when its
  /// login didn't read in, nothing kept. Cancelling it ends the sign-in, as
  /// its view closing does.
  ///
  /// Fails before any terminal opens with [AgentException]: `invalid` for
  /// an agent Ruddr can't sign in, no name, Main's, one of [kind]'s kept or
  /// signing in; `unavailable` when hc couldn't start it, as with hc
  /// away; `failed` when its folder couldn't be made.
  Stream<TerminalEvent> signIn(
    AgentKind kind,
    String name,
    Stream<TerminalView> view,
  ) async* {
    final signIn = await _open(kind, name);
    var watched = false;
    try {
      yield* watchTerminal(
        gateway,
        signIn.address,
        view: view,
        sizes: sizes,
        failure: (error) => agentErrorOf(error) ?? error,
      );
      watched = true;
    } finally {
      // Its view closed: it ends as it does once its program ends.
      if (!watched) unawaited(_end(signIn).catchError((Object _) {}));
    }
    await _end(signIn);
  }

  /// Removes, once the subscriptions were read ([Subscriptions.read]),
  /// each folder of [folders] that none of them holds its login file in: a
  /// sign-in's a server stopped before it ended. One whose sign-in's
  /// terminal is recorded goes once hc told its terminals, after that
  /// terminal is stopped and removed, the one at its address that hc made
  /// when its record says, and no other. A read that found none kept
  /// removes only those, a first sign-in's: a folder with no sign-in
  /// recorded in it stays, as its subscription's row may be what's
  /// missing (the 12:23 ruling). A read that failed removes none. Never
  /// throws: what fails is logged.
  Future<void> sweep() async {
    if (!subscriptions.read) {
      _log('the subscriptions weren\'t read: no login folder is removed');
      return;
    }
    final kept = subscriptions.all;
    final held = {
      for (final row in kept)
        if (row.loginFile case final file?)
          ?folders.holding(row.agentKind, file),
    };
    for (final program in agentPrograms) {
      if (program.signInFlags == null) continue;
      try {
        for (final folder in await folders.left(program.kind, held)) {
          if (await folders.recorded(folder) case final terminal?) {
            _left[folder] = terminal;
          } else if (kept.isEmpty) {
            _log(
              'no subscription was read: $folder, with no sign-in recorded '
              'in it, stays',
            );
          } else {
            await _drop(folder);
          }
        }
      } on FileSystemException catch (error) {
        _log('${program.name}\'s login folders couldn\'t be read: $error');
      }
    }
    if (_left.isEmpty) return;
    if (gateway.synced) {
      unawaited(_closeLeft());
      return;
    }
    _closeAtResync();
  }

  /// Closes the terminals [_left] holds once hc next tells its terminals
  /// again, unless that's armed already or the sign-ins close.
  void _closeAtResync() {
    if (_watch != null || _closing != null) return;
    _watch = gateway.changes.listen((change) {
      if (change is! HcResync) return;
      unawaited(_watch?.cancel());
      _watch = null;
      unawaited(_closeLeft());
    });
  }

  /// Starts no sign-in from now, and stops waiting for hc to close the
  /// terminals [sweep] found: done once each sign-in's end under way is.
  /// A sign-in whose program still runs keeps its terminal and its folder,
  /// for the next start's [sweep].
  Future<void> close() => _closing ??= () async {
    await _watch?.cancel();
    // Each one's outcome is its stream's, or its log's.
    await Future.wait([
      for (final end in _ends) end.catchError((Object _) {}),
    ]);
  }();

  /// [signIn]'s start: its name taken for it, its folder made, its terminal
  /// run there and recorded.
  Future<_SignIn> _open(AgentKind kind, String name) async {
    final program = programOf(kind);
    final flags = program?.signInFlags;
    final variable = program?.credentialVariable;
    if (program == null ||
        !program.credentialIsFile ||
        flags == null ||
        variable == null) {
      throw _invalid(
        '${program?.name ?? kind.name}\'s subscriptions can\'t be signed in '
        'from Ruddr',
      );
    }
    if (_closing != null) {
      throw AgentException(
        kind: AgentErrorKind.unavailable,
        message: 'the server is stopping',
      );
    }
    final named = name.trim();
    if (named.isEmpty) throw _invalid('a subscription needs a name');
    final key = (kind, named.toLowerCase());
    if (subscriptions.taken(kind, named)) {
      throw _invalid('there is a subscription named $named already');
    }
    if (!_signing.add(key)) throw _invalid('$named is signing in already');
    String? folder;
    try {
      try {
        folder = await folders.make(kind);
      } on FileSystemException catch (error) {
        throw AgentException(
          kind: AgentErrorKind.failed,
          message: '$named\'s folder couldn\'t be made: ${error.message}',
        );
      }
      final file = program.loginFileIn(folder)!;
      final HcTerminal terminal;
      try {
        terminal = await gateway.run(
          argv: [...paths.shell.exec, program.command, ...flags],
          cwd: folder,
          env: {variable: file},
          labels: {
            ...ServerHc.filter,
            LaunchRecipe.signInLabel: folder.split('/').last,
          },
        );
      } on Object catch (error) {
        throw agentErrorOf(error) ?? error;
      }
      final signIn = _SignIn(
        kind,
        named,
        folder,
        file,
        terminal.address,
        terminal.createdMs,
      );
      try {
        await folders.record(folder, terminal);
      } on FileSystemException catch (error) {
        // Its terminal goes as it ends: a start after a stop before then
        // leaves it running.
        _log('$named\'s sign-in terminal couldn\'t be recorded: $error');
      }
      _log('${program.name}\'s $named signs in at ${terminal.address}');
      return signIn;
    } on Object {
      _signing.remove(key);
      if (folder != null) await _drop(folder);
      rethrow;
    }
  }

  /// Ends [signIn], once: its terminal stopped and removed, then its login
  /// read, its subscription kept when it reads in, and its folder gone
  /// otherwise. A terminal it couldn't stop, as with hc away, keeps its
  /// folder and its record, and goes once hc tells its terminals again
  /// ([_closeLeft]), nothing kept.
  ///
  /// Throws [AgentException] `invalid` when its login didn't read in, or
  /// its terminal couldn't be stopped, and what keeping it threw.
  Future<void> _end(_SignIn signIn) {
    if (signIn.ended case final ended?) return ended;
    final ended = signIn.ended = () async {
      try {
        final program = programOf(signIn.kind)!;
        if (!await _stop(signIn.address)) {
          _left[signIn.folder] = (
            address: signIn.address,
            createdMs: signIn.createdMs,
          );
          _closeAtResync();
          throw _invalid(
            '${program.name}\'s sign-in didn\'t finish: nothing was kept',
          );
        }
        if (!await _readsIn(signIn)) {
          _log('${program.name}\'s ${signIn.name} didn\'t sign in');
          await _drop(signIn.folder);
          throw _invalid(
            '${program.name}\'s sign-in didn\'t finish: nothing was kept',
          );
        }
        try {
          await onlyYours('600', signIn.file);
          await folders.forget(signIn.folder);
          await subscriptions.addLogin(signIn.kind, signIn.name, signIn.file);
        } on Object {
          await _drop(signIn.folder);
          rethrow;
        }
      } finally {
        _signing.remove((signIn.kind, signIn.name.toLowerCase()));
      }
    }();
    _ends.add(ended);
    unawaited(
      ended.then((_) {}, onError: (Object _) {}).whenComplete(() {
        _ends.remove(ended);
      }),
    );
    return ended;
  }

  /// Whether [signIn]'s program reads its login file logged in: false for
  /// no file, or a read that failed, why in the log.
  Future<bool> _readsIn(_SignIn signIn) async {
    try {
      return await File(signIn.file).exists() &&
          await loggedIn(signIn.kind, file: signIn.file) == true;
    } on Object catch (error) {
      _log('${signIn.name}\'s login couldn\'t be read: $error');
      return false;
    }
  }

  /// Stops and removes each terminal [_left] holds, of those hc holds now,
  /// the one hc made when its record says, then removes its folder. One it
  /// couldn't stop stays for hc's next telling of its terminals.
  Future<void> _closeLeft() async {
    final left = {..._left};
    _left.clear();
    for (final MapEntry(key: folder, value: recorded) in left.entries) {
      final terminal = gateway.terminals[recorded.address];
      if (terminal != null && terminal.createdMs == recorded.createdMs) {
        _log('stopping ${recorded.address}, a sign-in left unfinished');
        if (!await _stop(recorded.address)) {
          _left[folder] = recorded;
          continue;
        }
      }
      await _drop(folder);
    }
    if (_left.isNotEmpty) _closeAtResync();
  }

  /// Stops the terminal at [address] and removes it, as Stop ends a chat's
  /// ([TerminalEnd.endTerminal]), or removes it once it ended: whether it's
  /// gone, true for one hc no longer holds. Never throws: what fails is
  /// logged.
  Future<bool> _stop(String address) async {
    try {
      final terminal = await gateway.get(address);
      if (terminal.live) {
        await gateway.endTerminal(address, within: stopWait);
      } else {
        await gateway.rm(address);
      }
      return true;
    } on HcException catch (error) {
      if (error.kind == 'not_found') return true;
      _log('the sign-in $address couldn\'t be stopped: $error');
    } on Object catch (error) {
      _log('the sign-in $address couldn\'t be stopped: $error');
    }
    return false;
  }

  /// Removes [folder]. Never throws: what fails is logged.
  Future<void> _drop(String folder) async {
    try {
      await folders.drop(folder);
    } on FileSystemException catch (error) {
      _log('the login folder $folder couldn\'t be removed: $error');
    }
  }

  static AgentException _invalid(String message) =>
      AgentException(kind: AgentErrorKind.invalid, message: message);
}

/// A sign-in under way ([SignIns.signIn]).
final class _SignIn {
  _SignIn(
    this.kind,
    this.name,
    this.folder,
    this.file,
    this.address,
    this.createdMs,
  );

  final AgentKind kind;
  final String name;

  /// Its folder, and the login file its program writes there.
  final String folder;
  final String file;

  /// Its terminal's address, and when hc made it.
  final String address;
  final int createdMs;

  /// Its end, once it started ([SignIns._end]).
  Future<void>? ended;
}
