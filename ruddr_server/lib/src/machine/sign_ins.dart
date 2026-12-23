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
import 'login_shell.dart';
import 'provider_accounts.dart' show LoginStatus;
import 'subscriptions.dart';

/// A new subscription signed in from Ruddr (S351; subscriptions.md, One
/// machine for every agent, and Grok's subscriptions), for an agent whose
/// subscriptions are login files Ruddr can sign in
/// (AgentProgram.signInFlags), as Grok's and Codex's: its program's login
/// runs in a terminal of hc's that the app shows you, on the login file in
/// a new folder of [folders] (AgentProgram.loginEnvironment), as
/// `GROK_AUTH_PATH` names Grok's and `CODEX_HOME` the home that holds
/// Codex's, and the subscription is kept with that file once its program
/// reads the file logged in ([status]), as `grok whoami` and Codex's
/// `account/read` do, named by the account it names, its email (S411,
/// S572; grok-subs/p2 A: nothing is asked).
///
/// - **One at a time** for each agent: another's start while one is open
///   is refused.
/// - **An account kept already,** Main's or another's, isn't kept again:
///   its folder goes with no sign-out, which would sign that one out too.
///
/// - **It ends** when its program ends, as once you signed in: its
///   terminal is removed, and its login read then.
/// - **Cancel ends it,** as its view closing before its subscription is
///   kept does, its program running or its login being read: its terminal
///   is stopped and removed, and nothing is kept, its folder gone, even
///   with a login its program wrote already (subscriptions.md, *Grok's
///   subscriptions*; grok-subs/p1 A).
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
    required this.status,
    required this.sizes,
    this.paths = const LaunchPaths(),
    this.homes = const {},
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

  /// The status of [kind]'s login in [file], Main's for none, as its
  /// program reads it, as its `grok whoami` does under `GROK_AUTH_PATH`
  /// (ProviderAccounts.loginStatus): whether it's logged in, and as which
  /// account; null when there's no program that reads it.
  ///
  /// Throws AccountException when the read fails.
  final Future<LoginStatus?> Function(AgentKind kind, {String? file}) status;

  /// The sizes of the views open on the terminals, the chats' own: a
  /// sign-in's view sizes and types into its terminal as a chat's does.
  final TerminalSizes sizes;

  /// What each sign-in's launch goes through: the login shell, so its
  /// program is found where your profile puts it, and which sets its new
  /// login's variables again once your profile ran (LoginShell.keeping),
  /// so a profile that exports `CODEX_HOME` signs in no other login.
  final LaunchPaths paths;

  /// Each agent's Main's home, as the server found it (ThisMachine.homes),
  /// which a new subscription shares (AgentProgram.loginEnvironment,
  /// AgentProgram.readyLogin).
  final Map<AgentKind, String> homes;

  /// How long a stopped sign-in's program is given to end before its
  /// terminal is removed.
  final Duration stopWait;

  final void Function(String message) _log;

  /// The agents signing one in now.
  final _signing = <AgentKind>{};

  /// Each sign-in's end under way.
  final _ends = <Future<void>>{};

  /// The terminals of the folders [sweep] found, which it closes once hc
  /// tells its terminals, by folder.
  final _left = <String, ({String address, int createdMs})>{};

  StreamSubscription<HcChange>? _watch;
  Future<void>? _closing;

  /// Signs a new subscription of [kind]'s in, in a terminal [view] shows,
  /// sizes and types into, as a chat's live terminal's does
  /// (watchTerminal): its events, as it streams them, until its program
  /// ends. The stream ends once its login was read: done when the
  /// subscription is kept, named by its account; with [AgentException]
  /// `invalid` when its login didn't read in, or its account is kept
  /// already, nothing kept. Cancelling it before its subscription is kept,
  /// as its view closing does, while its program runs or its login is
  /// read, is Cancel's: the sign-in ends, and nothing is kept. Its view
  /// sizes it as a terminal of yours does, with no word of the agents'
  /// readers, which never read it.
  ///
  /// Fails before any terminal opens with [AgentException]: `invalid` for
  /// an agent Ruddr can't sign in, or one signing in already;
  /// `unavailable` when hc couldn't start it, as with hc away; `failed`
  /// when its folder couldn't be made.
  Stream<TerminalEvent> signIn(
    AgentKind kind,
    Stream<TerminalView> view,
  ) async* {
    final signIn = await _open(kind);
    try {
      yield* watchTerminal(
        gateway,
        signIn.address,
        view: view,
        sizes: sizes,
        readers: false,
        failure: (error) => agentErrorOf(error) ?? error,
      );
      yield* _ending(signIn);
    } finally {
      // Its view closed while its program ran.
      _cancel(signIn);
    }
  }

  /// [signIn]'s end once its program ended ([_end]): its login read and
  /// kept, as a stream with no events, so its view's close cancels it as
  /// the close comes, while its login is read, until it's kept. An await in
  /// [signIn]'s generator would hear the close only once the end was over.
  Stream<TerminalEvent> _ending(_SignIn signIn) {
    late final StreamController<TerminalEvent> ending;
    ending = StreamController(
      onListen: () => _end(signIn).then(
        (_) => ending.close(),
        onError: (Object error, StackTrace stack) {
          ending.addError(error, stack);
          return ending.close();
        },
      ),
      onCancel: () => _cancel(signIn),
    );
    return ending.stream;
  }

  /// Cancel's end of [signIn], as its view closes before it's kept: it
  /// ends keeping nothing ([_end]), the end under way's if its login is
  /// being read. One whose end is over is left as it ended.
  void _cancel(_SignIn signIn) {
    if (signIn.over) return;
    signIn.cancelled = true;
    unawaited(_end(signIn).catchError((Object _) {}));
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

  /// [signIn]'s start: its agent's turn taken, its folder made, its
  /// terminal run there and recorded.
  Future<_SignIn> _open(AgentKind kind) async {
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
    if (!_signing.add(kind)) {
      throw _invalid('${program.name} is signing in already');
    }
    String? folder;
    try {
      try {
        folder = await folders.make(kind);
      } on FileSystemException catch (error) {
        throw AgentException(
          kind: AgentErrorKind.failed,
          message:
              '${program.name}\'s login folder couldn\'t be made: '
              '${error.message}',
        );
      }
      final file = program.loginFileIn(folder)!;
      final home = homes[kind];
      await program.readyLogin(file, home: home, log: _log);
      final login = program.loginEnvironment(file, home: home);
      final HcTerminal terminal;
      try {
        terminal = await gateway.run(
          argv: [
            ...paths.shell.keeping(login.keys),
            program.command,
            ...flags,
          ],
          cwd: folder,
          env: LoginShell.keptEnvironment(login),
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
        _log('$folder\'s sign-in terminal couldn\'t be recorded: $error');
      }
      _log('${program.name} signs in at ${terminal.address}, in $folder');
      return signIn;
    } on Object {
      _signing.remove(kind);
      if (folder != null) await _drop(folder);
      rethrow;
    }
  }

  /// Ends [signIn], once: its terminal stopped and removed, then its login
  /// read, its subscription kept when it reads in, named by its account,
  /// and its folder gone otherwise, or when its account is kept already.
  /// One Cancel ended ([_SignIn.cancelled]) before it's kept keeps
  /// nothing, its folder gone, unread if Cancel came first. A terminal it
  /// couldn't stop, as with hc away, keeps its folder and its record, and
  /// goes once hc tells its terminals again ([_closeLeft]), nothing kept.
  ///
  /// Throws [AgentException] `invalid` when its login didn't read in, its
  /// account is kept already, or its terminal couldn't be stopped, and
  /// what keeping it threw.
  Future<void> _end(_SignIn signIn) {
    if (signIn.ended case final ended?) return ended;
    final ended = signIn.ended = () async {
      Future<void> cancelled() async {
        _log('${signIn.folder}\'s sign-in was cancelled');
        await _drop(signIn.folder);
      }

      try {
        final program = programOf(signIn.kind)!;
        if (!await _stop(signIn.address)) {
          _left[signIn.folder] = (
            address: signIn.address,
            createdMs: signIn.createdMs,
          );
          _closeAtResync();
          throw _invalid('${program.name}\'s sign-in didn\'t finish');
        }
        if (signIn.cancelled) return await cancelled();
        final account = await _accountOf(signIn);
        if (account == null) {
          _log('${signIn.folder} didn\'t sign in');
          await _drop(signIn.folder);
          throw _invalid('${program.name}\'s sign-in didn\'t finish');
        }
        if (await _kept(signIn.kind, account)) {
          // Its folder goes with no sign-out, which would sign out the one
          // kept too.
          _log('${signIn.folder} signed in as an account kept already');
          await _drop(signIn.folder);
          throw _invalid('$account is added already');
        }
        // Cancel ends it until here, while its login was read; from here
        // it's kept.
        if (signIn.cancelled) return await cancelled();
        try {
          await onlyYours('600', signIn.file);
          await folders.forget(signIn.folder);
          await subscriptions.addLogin(signIn.kind, account, signIn.file);
        } on Object {
          await _drop(signIn.folder);
          rethrow;
        }
      } finally {
        signIn.over = true;
        _signing.remove(signIn.kind);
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

  /// The account [signIn]'s program reads its login file logged in as:
  /// null for no file, one logged out, one whose account it doesn't name,
  /// or a read that failed, why in the log.
  Future<String?> _accountOf(_SignIn signIn) async {
    try {
      if (!await File(signIn.file).exists()) return null;
      final read = await status(signIn.kind, file: signIn.file);
      if (read == null || !read.loggedIn) return null;
      if (read.account == null) {
        _log('${signIn.folder}\'s login names no account');
      }
      return read.account;
    } on Object catch (error) {
      _log('${signIn.folder}\'s login couldn\'t be read: $error');
      return null;
    }
  }

  /// Whether [kind]'s subscription of [account] is kept, case aside: one
  /// named by it, or Main or another whose login reads as it. A login
  /// that couldn't be read isn't, why in the log.
  Future<bool> _kept(AgentKind kind, String account) async {
    if (subscriptions.taken(kind, account)) return true;
    final lower = account.toLowerCase();
    Future<bool> readsAs(String? file) async {
      try {
        final read = await status(kind, file: file);
        return read?.account?.toLowerCase() == lower;
      } on Object catch (error) {
        _log('${file ?? 'Main'}\'s login couldn\'t be read: $error');
        return false;
      }
    }

    final reads = await Future.wait([
      readsAs(null),
      for (final row in subscriptions.of(kind))
        if (row.loginFile case final file?) readsAs(file),
    ]);
    return reads.contains(true);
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

  /// Stops the terminal at [address] and removes it, as Stop ends a chat's,
  /// or removes it once it ended ([TerminalEnd.closeTerminal]): whether
  /// it's gone, true for one hc no longer holds. Never throws: what fails
  /// is logged.
  Future<bool> _stop(String address) async {
    try {
      await gateway.closeTerminal(address, within: stopWait);
      return true;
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
  _SignIn(this.kind, this.folder, this.file, this.address, this.createdMs);

  final AgentKind kind;

  /// Its folder, and the login file its program writes there.
  final String folder;
  final String file;

  /// Its terminal's address, and when hc made it.
  final String address;
  final int createdMs;

  /// Its end, once it started ([SignIns._end]).
  Future<void>? ended;

  /// Whether its end is over, its subscription kept or not.
  bool over = false;

  /// Whether Cancel ended it, its view closing before it was kept.
  bool cancelled = false;
}
