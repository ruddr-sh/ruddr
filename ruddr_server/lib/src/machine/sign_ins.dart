import 'dart:async';
import 'dart:io';

import 'package:hc_client/hc_client.dart';

import '../agents/agent_programs.dart';
import '../agents/credential_files.dart' show onlyYours;
import '../agents/launch_recipe.dart';
import '../agents/live_terminal.dart';
import '../agents/server_hc.dart';
import '../generated/protocol.dart';
import '../refusals.dart';
import '../server_clock.dart';
import 'login_folders.dart';
import 'login_shell.dart';
import 'provider_accounts.dart' show AccountException, LoginStatus;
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
///
/// It signs in each agent's own login too, the one the agent keeps for
/// itself, never a subscription's (S580; startup.md, The first minutes),
/// as [signInOwn] says, and reads which agents found here have none in
/// ([signedOut]).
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
    this.own,
    this.opener,
    this.signedIn,
    this.isHere,
    this.onMac = false,
    this.pageWait = const Duration(seconds: 30),
    this.ownWait = const Duration(minutes: 15),
    this.signingEvery = const Duration(seconds: 2),
    this.outEvery = const Duration(seconds: 15),
    this.screenEvery = const Duration(milliseconds: 200),
    DateTime Function()? now,
    void Function(String message)? log,
  }) : stopWait = stopWait ?? const Duration(seconds: 5),
       _now = now ?? serverNow,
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

  /// Where each own sign-in's folder is made ([signInOwn]): its browser,
  /// the address it was given, and its terminal's record; none signs none
  /// in.
  final LoginFolders? own;

  /// The browser of an own sign-in, `hooks/sign-in-page.sh`, which keeps
  /// the address it's given in place of opening it; none signs none in.
  final String? opener;

  /// Whether [kind]'s own login is in now, as its program reads it
  /// (ProviderAccounts.signedIn); null where it isn't read. Throws when
  /// the read fails. None reads none, and [signedOut] stays null.
  final Future<bool?> Function(AgentKind kind)? signedIn;

  /// Whether [kind]'s own program is on this machine now
  /// (MachineAdds.commandOf): only those are read, and signed in.
  final bool Function(AgentKind kind)? isHere;

  /// Whether the server runs on macOS, where an agent may open its own
  /// page itself (AgentProgram.opensOwnPageOnMac).
  final bool onMac;

  /// How long an own sign-in waits for its page's address.
  final Duration pageWait;

  /// How long an own sign-in waits for its login to read in before it
  /// stops.
  final Duration ownWait;

  /// How often an own sign-in's login is read while it waits.
  final Duration signingEvery;

  /// How often the agents signed out are read again, as one may sign in in
  /// a terminal of yours.
  final Duration outEvery;

  /// How often an own sign-in's terminal's screen is read while its menu
  /// or its address is waited for.
  final Duration screenEvery;

  /// Told each time [answers], [signingIn] or [signInWays] changes, so the
  /// machine's readings send it at once. Set by the server.
  void Function()? onChange;

  final DateTime Function() _now;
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

  /// Each agent found here whose own login a read answered, by its kind,
  /// as last read: true in, false out, null for one whose login isn't
  /// read here. One whose every read failed so far isn't in it, so it
  /// never reads as in. Null before the first read.
  Map<AgentKind, bool?>? _read;

  /// Why the last read of each agent's own login failed, for one that isn't
  /// known to be in (S864).
  final _why = <AgentKind, String>{};

  /// The own sign-in under way.
  _OwnSignIn? _ownSignIn;

  /// The last own sign-in's start, done once what it made is ended or
  /// handed on, a terminal hc answered with after a Cancel included
  /// ([_endLate]): a sign-in after it, and the sign-ins' close, start
  /// once it is, so none overlaps its terminal.
  Future<void> _starting = Future<void>.value();

  /// The read of the logins under way, each after the one before.
  Future<void> _reading = Future.value();

  Timer? _again;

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
        failure: (error) => agentErrorOf(error, whose: 'its') ?? error,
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
    if (own case final own?) {
      for (final program in agentPrograms) {
        try {
          for (final folder in await own.left(program.kind, const {})) {
            if (await own.recorded(folder) case final terminal?) {
              _left[folder] = terminal;
            } else {
              await _drop(folder);
            }
          }
        } on FileSystemException catch (error) {
          _log('${program.name}\'s sign-in folders couldn\'t be read: $error');
        }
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
    _again?.cancel();
    // Its terminal and its folder go with it: the next start's sweep
    // finds what an end that failed left.
    if (_ownSignIn case final signIn?) await _endOwn(signIn);
    // A terminal hc answers with as it closes is ended, or recorded for
    // the next start's sweep, before the server goes on stopping.
    await _starting;
    await _reading.catchError((Object _) {});
    // Each one's outcome is its stream's, or its log's.
    await Future.wait([
      for (final end in _ends) end.catchError((Object _) {}),
    ]);
  }();

  /// Whether each agent found here is signed in to its own login, the one it
  /// keeps for itself (S580, S864; Machine.signIns), in the registry's order,
  /// as last read ([readOwn]), in three answers: in, or out, as it said
  /// itself; or not known, as its last read failed, with why, or none
  /// answered yet, as of one found while the server runs. One whose login
  /// isn't read here counts as in. Null before the first read.
  List<AgentSignIn>? get answers => switch (_read) {
    final read? => [
      for (final AgentProgram(:kind) in agentPrograms)
        if (_here(kind))
          if (_why[kind] case final why?)
            AgentSignIn(agent: kind, why: why)
          else if (read.containsKey(kind))
            AgentSignIn(agent: kind, signedIn: read[kind] ?? true)
          else
            AgentSignIn(agent: kind),
    ],
    null => null,
  };

  /// Whether [kind] is signed in to its own login, as [answers] has it; null
  /// while it isn't known, and for one that isn't here.
  bool? isIn(AgentKind kind) =>
      answers?.where((each) => each.agent == kind).firstOrNull?.signedIn;

  /// The agents in [answers] not known to be in, each asked again [outEvery]
  /// after. Machine.signedOut tells an app from before S864 of them; what
  /// goes by who is signed out goes by [answers].
  List<AgentKind>? get signedOut => switch (answers) {
    final answers? => [
      for (final AgentSignIn(:agent, :signedIn) in answers)
        if (signedIn != true) agent,
    ],
    null => null,
  };

  /// Whether [signedOut] is read: once the first read ended, each of its
  /// agents read or failed; at once for sign-ins that read none, and
  /// once they close.
  bool get readOnce => signedIn == null || _read != null || _closing != null;

  /// The agent whose own sign-in waits in your browser ([signInOwn]); null
  /// while none does.
  AgentKind? get signingIn => _ownSignIn?.kind;

  /// The kinds of account each agent in [signedOut] signs in with, for one
  /// that takes more than one, in its login's order
  /// (AgentProgram.signInWays); null before the first read.
  List<AgentSignInWay>? get signInWays => switch (signedOut) {
    final out? => [
      for (final kind in out)
        for (final way in programOf(kind)!.signInWays)
          AgentSignInWay(agent: kind, id: way.id, name: way.name),
    ],
    null => null,
  };

  /// Reads whether the own login of each agent found here is in, [only]
  /// those when given, one read after another: [answers] from then, and
  /// [onChange] told when they changed. One whose read fails stays in where
  /// it was last read so, and isn't known otherwise, with why; one that isn't
  /// here leaves them. The own sign-in under way ends once its agent's login
  /// reads in. Those not known to be in are read again [outEvery] after.
  Future<void> readOwn({Iterable<AgentKind>? only}) {
    final read = _reading.then((_) => _readOwn(only?.toSet()));
    _reading = read.catchError((Object _) {});
    return read;
  }

  Future<void> _readOwn(Set<AgentKind>? only) async {
    final read = signedIn;
    if (read == null || _closing != null) return;
    _again?.cancel();
    final before = _told;
    final answers = {...?_read};
    for (final program in agentPrograms) {
      if (only != null && !only.contains(program.kind)) continue;
      if (!_here(program.kind)) {
        answers.remove(program.kind);
        _why.remove(program.kind);
        continue;
      }
      try {
        answers[program.kind] = await read(program.kind);
        _why.remove(program.kind);
      } on Object catch (error) {
        _log('${program.name}\'s own login couldn\'t be read: $error');
        if (answers[program.kind] != true) {
          _why[program.kind] = switch (error) {
            AccountException(tookTooLong: true) => 'it took too long to answer',
            AccountException(:final message) => message,
            _ => '$error',
          };
        }
      }
    }
    if (_closing != null) return;
    _read = answers;
    if (_ownSignIn case final signIn? when answers[signIn.kind] == true) {
      signIn.signedIn = true;
    }
    final out = signedOut!;
    if (before != _told) _changed();
    if (out.isNotEmpty) {
      _again = Timer(outEvery, () => unawaited(readOwn(only: out)));
    }
  }

  /// What [answers] tells now, in one text, to tell a change by; null before
  /// the first read.
  String? get _told => answers
      ?.map((each) => '${each.agent}: ${each.signedIn} ${each.why}')
      .join('\n');

  /// Signs [kind]'s own login in (S580; startup.md, The first minutes:
  /// "you sign in with your own plan"), by its program's own login
  /// (AgentProgram.ownLoginFlags), in a terminal of hc's no view shows, in
  /// a folder of [own]'s: its PATH has that folder's `bin` first, where
  /// [opener] is `xdg-open` and `open`, and names [opener] in `BROWSER`
  /// too, so the address its login would open in a browser is kept there,
  /// never opened. [way] names the kind of account, for an agent that
  /// takes more than one (AgentProgram.signInWays): its menu's line is
  /// picked by its own words, and Enter typed only once the picked line
  /// reads them. Answers with its page's address, for the app to open in
  /// your browser: the one its login gave [opener], or the one it printed
  /// after its words (AgentProgram.ownLoginPageAfter); null for an agent
  /// that opens its page itself here (AgentProgram.opensOwnPageOnMac).
  /// Nothing of the login's is read but whether it's in: no credential is
  /// read, copied or logged.
  ///
  /// It waits, as [signingIn] says, until its login reads in, which
  /// [signedOut] then says; its program ends; [cancelOwn]; or [ownWait]
  /// passes. Then its terminal is stopped and removed, and its folder goes.
  ///
  /// Throws [AgentException]: `invalid`, in words, for an agent Ruddr
  /// can't sign in so, one not here, one signed in already, a [way] it
  /// doesn't take or none for one that takes more than one, and while
  /// another sign-in waits; `unavailable` when hc couldn't run it, and when
  /// no address came, or its menu read otherwise, in words that name the
  /// command to run in a terminal of yours; `failed` when its folder
  /// couldn't be made.
  Future<String?> signInOwn(AgentKind kind, {String? way}) async {
    final program = programOf(kind);
    final flags = program?.ownLoginFlags;
    final folders = own;
    final opener = this.opener;
    if (program == null ||
        flags == null ||
        folders == null ||
        opener == null ||
        signedIn == null) {
      throw _invalid(
        '${program?.name ?? kind.name} can\'t be signed in from Ruddr',
      );
    }
    if (!_here(kind)) {
      throw _invalid('${program.name} isn\'t on $yourPc: add it first');
    }
    final ways = program.signInWays;
    final picked = ways.where((each) => each.id == way).firstOrNull;
    if (ways.isNotEmpty && picked == null) {
      throw _invalid(
        '${program.name} signs in with '
        '${ways.map((each) => '`${each.id}`, a ${each.name}').join(', or ')}: '
        '${way == null ? 'name one' : '$way isn\'t one of them'}',
      );
    }
    if (ways.isEmpty && way != null) {
      throw _invalid('${program.name} signs in one way: name none');
    }
    // The last one's start ends first, its terminal with it when Cancel
    // ended it before hc answered.
    await _starting;
    if (_closing != null) {
      throw AgentException(
        kind: AgentErrorKind.unavailable,
        message: 'the server is stopping',
      );
    }
    if (_ownSignIn case final other?) {
      throw _invalid(
        '${programOf(other.kind)!.name}\'s sign-in waits in your browser: '
        'cancel it first',
      );
    }
    if (_read?[kind] == true) {
      throw _invalid('${program.name} is signed in already');
    }
    final signIn = _ownSignIn = _OwnSignIn(kind);
    _changed();
    try {
      final start = _startOwn(signIn, program, flags, folders, opener);
      _starting = start.then<void>((_) {}, onError: (Object _) {});
      final terminal = await start;
      // A Cancel as its start ended: its end stopped what the start made.
      if (signIn.over) throw _cancelled(program);
      signIn.watch = _endsOf(signIn, terminal.address);
      _log('${program.name} signs its own login in at ${terminal.address}');
      final String? address;
      if (onMac && program.opensOwnPageOnMac) {
        address = null;
      } else if (program.ownLoginPageAfter case final words?) {
        address = await _pageOnScreen(signIn, program, words, picked);
      } else {
        address = await _pageGiven(
          signIn,
          program,
          '${signIn.folder}/$pageName',
        );
      }
      unawaited(_waitOwn(signIn));
      return address;
    } on Object {
      await _endOwn(signIn);
      if (signIn.cancelled) throw _cancelled(program);
      rethrow;
    }
  }

  /// [signIn]'s start: its folder made, the browser in its `bin`, then its
  /// login run in a terminal of hc's and recorded. Its terminal; throws as
  /// [signInOwn] says. A Cancel ends what it holds as it comes
  /// ([_endOwn]), so what the start makes after it, a folder or a terminal
  /// hc answered with since, the start ends itself, and throws.
  Future<HcTerminal> _startOwn(
    _OwnSignIn signIn,
    AgentProgram program,
    List<String> flags,
    LoginFolders folders,
    String opener,
  ) async {
    final String folder;
    try {
      folder = signIn.folder = await folders.make(signIn.kind);
      if (signIn.over) throw _cancelled(program);
      final bin = await Directory('$folder/bin').create();
      for (final name in const ['xdg-open', 'open']) {
        await Link('${bin.path}/$name').create(opener);
      }
    } on FileSystemException catch (error) {
      throw refusal(
        AgentErrorKind.failed,
        '${program.name}\'s sign-in folder couldn\'t be made: '
        '${error.message}',
        says:
            'Ruddr couldn\'t make a folder for ${program.name}\'s sign-in. Try again.',
      );
    } on AgentException {
      await _drop(signIn.folder!);
      rethrow;
    }
    if (signIn.over) {
      await _drop(folder);
      throw _cancelled(program);
    }
    final HcTerminal terminal;
    signIn.running = true;
    try {
      terminal = await gateway.run(
        // Your profile may export a BROWSER of its own: the sign-in's is
        // set again after it, and the program is reached where the
        // machine found it.
        argv: [
          ...paths.shell.withFirst(
            binVariable,
            setting: const {'BROWSER': browserVariable},
            reached: paths.programReached(signIn.kind),
          ),
          program.command,
          ...flags,
        ],
        cwd: folder,
        env: {
          ...program.ownLoginEnvironment,
          ...paths.programEnv(signIn.kind),
          binVariable: '$folder/bin',
          pageVariable: '$folder/$pageName',
          browserVariable: opener,
          'BROWSER': opener,
        },
        labels: {
          ...ServerHc.filter,
          LaunchRecipe.signInLabel: folder.split('/').last,
        },
      );
    } on Object catch (error) {
      // Its end, if one came meanwhile, left its folder to it.
      if (signIn.over) await _drop(folder);
      throw agentErrorOf(error, whose: 'its') ?? error;
    } finally {
      signIn.running = false;
    }
    signIn
      ..address = terminal.address
      ..createdMs = terminal.createdMs;
    // Recorded first, so a terminal that can't be stopped now is one the
    // next start's sweep finds.
    try {
      await folders.record(folder, terminal);
    } on FileSystemException catch (error) {
      _log('$folder\'s sign-in terminal couldn\'t be recorded: $error');
    }
    if (signIn.over) {
      await _endLate(folder, terminal);
      throw _cancelled(program);
    }
    return terminal;
  }

  /// Ends the terminal hc answered with after its sign-in ended, and its
  /// [folder], as [_endOwn] ends one it holds: one that can't be stopped
  /// stays, its record in its folder, for hc's next word of its terminals
  /// or the next start's sweep.
  Future<void> _endLate(String folder, HcTerminal terminal) async {
    if (await _stop(terminal.address)) return _drop(folder);
    _left[folder] = (address: terminal.address, createdMs: terminal.createdMs);
    _closeAtResync();
  }

  /// The refusal of [program]'s own sign-in that Cancel ended.
  static AgentException _cancelled(AgentProgram program) => AgentException(
    kind: AgentErrorKind.stopped,
    message: '${program.name}\'s sign-in was cancelled',
  );

  /// Stops the own sign-in under way ([signInOwn]), as Cancel does: its
  /// terminal stopped and removed, its folder gone. Done once it is;
  /// nothing when none waits.
  Future<void> cancelOwn() async {
    final signIn = _ownSignIn;
    if (signIn == null) return;
    signIn.cancelled = true;
    _log('${programOf(signIn.kind)!.name}\'s own sign-in was cancelled');
    await _endOwn(signIn);
  }

  /// The variable that names an own sign-in's `bin`, first on its PATH.
  static const binVariable = 'RUDDR_SIGN_IN_BIN';

  /// The variable that names the file [opener] keeps its address in.
  static const pageVariable = 'RUDDR_SIGN_IN_PAGE';

  /// The variable that names [opener], which `BROWSER` is set to again
  /// once your profile has run.
  static const browserVariable = 'RUDDR_SIGN_IN_BROWSER';

  /// That file's name, in its sign-in's folder.
  static const pageName = 'page';

  /// The address [signIn]'s login gave its browser, as [opener] keeps it
  /// in [page], once it does, within [pageWait].
  ///
  /// Throws [AgentException] `unavailable` when none came: its program
  /// ended, it was cancelled, or [pageWait] passed.
  Future<String> _pageGiven(
    _OwnSignIn signIn,
    AgentProgram program,
    String page,
  ) async {
    final waited = Stopwatch()..start();
    while (!signIn.over && waited.elapsed < pageWait) {
      final file = File(page);
      if (await file.exists()) {
        final address = (await file.readAsString()).trim();
        if (_isPage(address)) return address;
        throw _noPage(program, 'gave no page to open');
      }
      if (!_runs(signIn)) break;
      await Future<void>.delayed(screenEvery);
    }
    throw _noPage(program, 'gave no page to open');
  }

  /// The address [signIn]'s login printed on the line after [words] on its
  /// screen, within [pageWait], once its menu's line of [way] is picked by
  /// its own words and Enter typed, for an agent that takes more than one
  /// way (AgentProgram.signInWays): the arrow goes down a line at a time,
  /// as many as its ways but one, until the picked line reads [way]'s
  /// words whole.
  ///
  /// Throws [AgentException] `unavailable` when its menu reads otherwise,
  /// or no address came.
  Future<String> _pageOnScreen(
    _OwnSignIn signIn,
    AgentProgram program,
    String words,
    OwnSignInWay? way,
  ) async {
    final waited = Stopwatch()..start();
    if (way != null) {
      final mark = program.signInMenuMark;
      String? pickedOn(String screen) => [
        for (final line in screen.split('\n'))
          if (line.trimLeft().startsWith(mark))
            line.trimLeft().substring(mark.length).trim(),
      ].lastOrNull;
      String? picked;
      for (var moves = 0; ; moves++) {
        final before = picked;
        picked = null;
        while (picked == null || picked == before) {
          if (signIn.over || !_runs(signIn) || waited.elapsed >= pageWait) {
            throw _noPage(program, 'showed no menu Ruddr knows');
          }
          picked = pickedOn(await _screen(signIn));
          if (picked == null || picked == before) {
            await Future<void>.delayed(screenEvery);
          }
        }
        if (picked == way.line) break;
        if (moves >= program.signInWays.length - 1) {
          throw _noPage(program, 'showed a menu Ruddr doesn\'t know');
        }
        await gateway.keys(signIn.address!, const ['down']);
      }
      await gateway.keys(signIn.address!, const ['enter']);
    }
    while (!signIn.over && waited.elapsed < pageWait) {
      final lines = (await _screen(signIn)).split('\n');
      for (var at = 0; at + 1 < lines.length; at++) {
        if (lines[at].trim() != words) continue;
        final address = lines[at + 1].trim();
        if (_isPage(address)) return address;
      }
      if (!_runs(signIn)) break;
      await Future<void>.delayed(screenEvery);
    }
    throw _noPage(program, 'gave no page to open');
  }

  /// What [signIn]'s terminal shows now, its history too; empty when hc
  /// couldn't read it.
  Future<String> _screen(_OwnSignIn signIn) async {
    try {
      return (await gateway.read(signIn.address!)).text;
    } on Object catch (error) {
      _log('${signIn.address}\'s screen couldn\'t be read: $error');
      return '';
    }
  }

  /// Waits, once [signIn] gave its address, for its login to read in, its
  /// program to end, a cancel, or [ownWait]; then ends it ([_endOwn]) and
  /// reads its agent's login again.
  Future<void> _waitOwn(_OwnSignIn signIn) async {
    // By the wall's clock, as the page it opened ends by its provider's: one
    // the computer slept over is over as it wakes (S866).
    final until = _now().add(ownWait);
    while (!signIn.over && !signIn.signedIn) {
      if (!_runs(signIn)) break;
      if (!_now().isBefore(until)) {
        _log(
          '${programOf(signIn.kind)!.name}\'s own sign-in waited '
          '${ownWait.inMinutes} minutes: it stops',
        );
        break;
      }
      await Future<void>.delayed(signingEvery);
      if (signIn.over) return;
      await readOwn(only: [signIn.kind]);
    }
    if (signIn.over) return;
    await _endOwn(signIn);
    await readOwn(only: [signIn.kind]);
  }

  /// Ends [signIn], once: its terminal stopped and removed, then its folder
  /// gone, and [signingIn] cleared. A terminal it couldn't stop, as with hc
  /// away, keeps its folder and its record, and goes once hc tells its
  /// terminals again ([_closeLeft]).
  Future<void> _endOwn(_OwnSignIn signIn) => signIn.ended ??= () async {
    signIn.over = true;
    await signIn.watch?.cancel();
    try {
      final folder = signIn.folder;
      final address = signIn.address;
      if (address != null && !await _stop(address)) {
        if (folder != null) {
          _left[folder] = (address: address, createdMs: signIn.createdMs!);
          _closeAtResync();
        }
      } else if (folder != null && !signIn.running) {
        // One hc is still to answer keeps its folder for its terminal's
        // end, which the start makes as hc answers ([_endLate]).
        await _drop(folder);
      }
    } finally {
      if (identical(_ownSignIn, signIn)) _ownSignIn = null;
      _changed();
    }
  }();

  /// Whether [signIn]'s program still runs: true until hc tells it ended
  /// ([_endsOf]).
  bool _runs(_OwnSignIn signIn) => !signIn.programEnded;

  /// Follows hc's word of the terminal at [address], [signIn]'s, as it
  /// ran: its program's end, as hc's mirror holds it now or tells it from
  /// now, ends [_runs]. One hc no longer holds after it tells its
  /// terminals again ended too.
  StreamSubscription<HcChange> _endsOf(_OwnSignIn signIn, String address) {
    if (gateway.terminals[address] case final known? when !known.live) {
      signIn.programEnded = true;
    }
    return gateway.changes.listen((change) {
      final ended = switch (change) {
        HcChanged(:final terminal) when terminal.address == address =>
          !terminal.live,
        HcRemoved(:final terminal) => terminal.address == address,
        HcResync(:final terminals) => !(terminals[address]?.live ?? false),
        _ => false,
      };
      if (ended) signIn.programEnded = true;
    });
  }

  /// Whether [kind]'s own program is here now.
  bool _here(AgentKind kind) => isHere?.call(kind) ?? false;

  /// Whether [address] is a page's, one a browser opens.
  static bool _isPage(String address) =>
      Uri.tryParse(address)?.isScheme('https') == true ||
      Uri.tryParse(address)?.isScheme('http') == true;

  /// The refusal of an own sign-in of [program]'s that [what], in words
  /// that name the command to run in a terminal.
  static AgentException _noPage(AgentProgram program, String what) => refusal(
    AgentErrorKind.unavailable,
    '${program.name}\'s sign-in $what',
    says: '${program.name}\'s sign-in didn\'t open. ${program.loginHow}.',
  );

  void _changed() {
    try {
      onChange?.call();
    } on Object catch (error) {
      _log('the machine wasn\'t told of a sign-in: $error');
    }
  }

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
        throw refusal(
          AgentErrorKind.failed,
          '${program.name}\'s sign-in folder couldn\'t be made: '
          '${error.message}',
          says:
              'Ruddr couldn\'t make a folder for ${program.name}\'s sign-in. Try again.',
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
            ...paths.shell.keeping(
              login.keys,
              reached: paths.programReached(kind),
            ),
            program.command,
            ...flags,
          ],
          cwd: folder,
          env: {
            ...LoginShell.keptEnvironment(login),
            ...paths.programEnv(kind),
          },
          labels: {
            ...ServerHc.filter,
            LaunchRecipe.signInLabel: folder.split('/').last,
          },
        );
      } on Object catch (error) {
        throw agentErrorOf(error, whose: 'its') ?? error;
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

  /// Removes [folder], a subscription's or an own sign-in's. Never throws:
  /// what fails is logged.
  Future<void> _drop(String folder) async {
    try {
      await folders.drop(folder);
      await own?.drop(folder);
    } on FileSystemException catch (error) {
      _log('the login folder $folder couldn\'t be removed: $error');
    }
  }

  static AgentException _invalid(String message) =>
      AgentException(kind: AgentErrorKind.invalid, message: message);
}

/// An own sign-in under way ([SignIns.signInOwn]).
final class _OwnSignIn {
  _OwnSignIn(this.kind);

  final AgentKind kind;

  /// Its folder, once made.
  String? folder;

  /// Its terminal's address, and when hc made it, once hc ran it.
  String? address;
  int? createdMs;

  /// Whether hc is asked to run its terminal and hasn't answered yet.
  bool running = false;

  /// Its end, once it started ([SignIns._endOwn]).
  Future<void>? ended;

  /// Whether its end started.
  bool over = false;

  /// Its following of hc's word of its terminal, and whether hc told its
  /// program ended (SignIns._endsOf).
  StreamSubscription<HcChange>? watch;
  bool programEnded = false;

  /// Whether its agent's login read in since it started.
  bool signedIn = false;

  /// Whether Cancel ended it.
  bool cancelled = false;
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
