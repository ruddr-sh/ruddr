import 'dart:async';
import 'dart:convert';
import 'dart:io';

import '../agents/agent_programs.dart';
import '../agents/credential_files.dart';
import '../agents/model_part.dart' show ReadModel;
import '../generated/protocol.dart';
import '../process_end.dart';
import '../refusals.dart';
import '../server_clock.dart';
import 'login_shell.dart';
import 'usage_reading.dart';

/// What Reset now came to on an agent's account, as Codex's
/// (AgentCan.resets).
enum UsageReset {
  /// It used one of the account's resets, and its windows started over.
  reset,

  /// The account holds no reset.
  noneLeft,

  /// No window of the account can be reset now; no reset was used.
  nothingToReset,
}

/// What a check of one of Claude's subscriptions' tokens came to (S203):
/// its login took it, or refused it, with the status it answered; or the
/// check couldn't tell (S779). A token's windows come from status lines
/// alone (S223), never its check's turn.
final class TokenCheck {
  /// Its login's answer: it took the token, or [refused] it.
  const TokenCheck({this.refused}) : told = true;

  /// No answer of its login's, as with its program not here, out of reach,
  /// or too slow: the token may be good or bad (S779).
  const TokenCheck.untold() : refused = null, told = false;

  /// The status Claude's login refused the token with, as 401; null when
  /// it took it, or the check couldn't tell.
  final int? refused;

  /// Whether its login answered at all.
  final bool told;
}

/// A login's status as its program reads it, with no model call (S371;
/// agents.md, Auto resume, the login, ahead of time): whether it's logged
/// in, and when its login runs out, where its program says, as Claude's
/// `claude auth status` does.
final class LoginStatus {
  const LoginStatus({required this.loggedIn, this.expiresAt, this.account});

  /// Whether it's logged in.
  final bool loggedIn;

  /// When its login runs out, in UTC; null where its program doesn't say.
  final DateTime? expiresAt;

  /// The account it's logged in as, by its email, as Grok's `whoami` names
  /// it (S411); null where its program doesn't say, and logged out.
  final String? account;
}

/// A read of an account that failed, and why, in words.
final class AccountException implements Exception {
  const AccountException(this.message, {this.tookTooLong = false});

  final String message;

  /// Whether its program didn't answer in the time it had (S864).
  final bool tookTooLong;

  @override
  String toString() => message;
}

/// What an account's read says to its program, and the windows it read.
typedef AccountRead = Future<UsageReading?> Function(AccountTalk talk);

/// What a read of the account a login is signed in as says to its
/// program, and the status it read: whether it's in, and as which account
/// (S572; AccountPart.signedInAs).
typedef AccountName = Future<LoginStatus> Function(AccountTalk talk);

/// Has an account use one of its resets, when it holds one, and reads it
/// again, its times taken from `now`, logging to `log` what fails after
/// the reset (AccountPart.resets). Returns what it came to and the account
/// as last read.
///
/// Throws [AccountException] when a call fails.
typedef AccountReset =
    Future<(UsageReset, UsageReading?)> Function(
      AccountTalk talk,
      DateTime Function() now,
      void Function(String message) log,
    );

/// How an agent's account is read through its own program (S145; S180,
/// part 8; AgentProgram.account): the flags after its program that start
/// the read, what it says to the program, and, for an agent that has them,
/// its resets (AgentCan.resets) and its subscriptions' tokens' check
/// (AgentCan.subscriptions). Claude's is ClaudeAccount, Codex's
/// CodexAccount.
abstract base class AccountPart {
  const AccountPart();

  /// The flags after its program for an account's read.
  List<String> get flags;

  /// The flags after its program for a token's check; null for an agent
  /// without subscriptions.
  List<String>? get checkFlags => null;

  /// The flags after its program for a read of a subscription's windows
  /// with no message (S223; TokenReads): its program in a terminal on the
  /// token, its status line labelling the windows its start brings, as
  /// Claude's does; null for an agent without subscriptions.
  List<String>? get windowsFlags => null;

  /// The read of its windows, each its time taken from [now] as it's asked
  /// for or as its program answers.
  AccountRead readOf(DateTime Function() now);

  /// How its account uses one of its resets (AgentCan.resets), as Codex's
  /// does; null for an account that holds none.
  AccountReset? get resets => null;

  /// Checks the token its program runs under, as one of its turns answers;
  /// never refused for an agent without subscriptions.
  Future<TokenCheck> check(AccountTalk talk) async => const TokenCheck();

  /// The flags after its program for a read of its login's status now,
  /// which starts no session and spends no tokens, as Grok's `whoami`
  /// (S318), Claude's `auth status --json` (S371), Codex's `login status`
  /// and Antigravity's `usage` (S384); null for an agent whose login only
  /// its turns tell.
  List<String>? get loginFlags => null;

  /// Its login's status now, as its program answers [loginFlags]' read:
  /// whether it works, and when it runs out where it says.
  ///
  /// Throws [AccountException] when its answer tells neither.
  Future<LoginStatus> loginStatus(AccountTalk talk) =>
      throw const AccountException('its login is told by its turns alone');

  /// The account its login is signed in as, by its email, as its account's
  /// read answers it ([flags]), for an agent whose [loginStatus] names
  /// none, as Codex's `login status` (S572; subscriptions.md, *Codex's
  /// subscriptions*: a login is named by its account): its app server's
  /// `account/read`. Null for one whose status names it, as Grok's
  /// `whoami`, or that names none.
  AccountName? get signedInAs => null;

  /// The flags after its program for a read of whether its own login, the
  /// one it keeps for itself, is in (S580; Machine.signedOut), as cheap as
  /// its program allows: its [loginFlags]', unless it has a cheaper one of
  /// its own, as Antigravity's `login --status`, which asks no account.
  List<String>? get signedInFlags => loginFlags;

  /// Whether its own login is in, as its program answers [signedInFlags]'
  /// read: [loginStatus]'s, unless it reads its own way.
  ///
  /// Throws [AccountException] when its answer tells neither.
  Future<bool> signedIn(AccountTalk talk) async =>
      (await loginStatus(talk)).loggedIn;

  /// Whether [window], all used, holds the whole subscription it was read
  /// of out until its reset (S319; subscriptions.md, The switch, at the
  /// limit), as Grok's one window, its week or its month, does. Claude's
  /// week and five hours hold it out by their own rule (MachineService),
  /// and no other window does.
  bool holdsAllOut(UsageWindow window) => false;

  /// The window of no kind of its own whose use leaves one of its
  /// subscriptions no room, as a refused pick and its chat's card name it
  /// (S221, S319, S421; Room.weekOutWindow): a limit's of no known window,
  /// which Claude's week holds; Grok's month. A week out is named by its
  /// kind (S414).
  RoomWindow get roomWindow => RoomWindow.week;
}

/// Each agent's account, read through its own program (S145; machine.md,
/// Providers; S180, part 8), as its [AccountPart] says, started for one
/// read and closed after it, in an empty folder of its own:
///
/// - **Claude's:** a headless Claude answers its `get_usage` control
///   request with its five hours, its week and each model's own week
///   (ClaudeAccount).
/// - **Codex's:** its app server answers `account/rateLimits/read` with
///   its windows and how many resets the account holds, and
///   `account/rateLimitResetCredit/consume` uses one of them
///   (CodexAccount).
///
/// A program that ends before it answers, answers with an error, or takes
/// longer than [wait] fails the read. Each read's program is told to end
/// by its input's close, then stopped by its pid as the server stops what
/// it starts ([endProcess]): SIGTERM, then SIGKILL.
/// What reads each vendor's account for the Machine (S145): its windows,
/// and its resets. [ProviderAccounts] reads them through each vendor's
/// own program; a test gives its own windows (S179).
abstract interface class AccountReads {
  /// [vendor]'s windows, as its account gives them now; null when it has
  /// none.
  ///
  /// Throws [AccountException] when the read fails.
  Future<UsageReading?> read(AgentKind vendor);

  /// [vendor]'s windows on its subscription whose login file is [file]
  /// (S319; AgentProgram.credentialIsFile), as its account gives them now;
  /// null when it has none.
  ///
  /// Throws [AccountException] when the read fails.
  Future<UsageReading?> readLogin(AgentKind vendor, String file);

  /// Has [vendor] use one of its account's resets, when it holds one, and
  /// reads the account again.
  Future<(UsageReset, UsageReading?)> reset(AgentKind vendor);

  /// Ends the reads under way.
  Future<void> close();
}

final class ProviderAccounts implements AccountReads {
  /// Reads each agent's account through the command line in [reads], its
  /// program then its part's flags (AccountPart.flags), checks its
  /// subscriptions' tokens through the one in [checks]
  /// (AccountPart.checkFlags), and whether its login works through the one
  /// in [logins] (AccountPart.loginFlags), a subscription's token's through
  /// the one [tokenLogins] makes, its token's file written in
  /// [credentials].
  ///
  /// [claude], [claudeCheck] and [codex] are Claude's and Codex's, by
  /// name, as before S180: S179's contract suite and the tests build it
  /// so.
  ProviderAccounts({
    Map<AgentKind, List<String>> reads = const {},
    Map<AgentKind, List<String>> checks = const {},
    this.logins = const {},
    this.signedIns = const {},
    this.models = const {},
    this.logouts = const {},
    this.tokenLogins = const {},
    this.credentials,
    this.homes = const {},
    this.shell,
    List<String>? claude,
    List<String>? claudeCheck,
    List<String>? codex,
    Duration? wait,
    Directory? under,
    DateTime Function()? now,
    void Function(String message)? log,
  }) : reads = _withOld(reads, {
         AgentKind.claude: ?claude,
         AgentKind.codex: ?codex,
       }),
       checks = _withOld(checks, {AgentKind.claude: ?claudeCheck}),
       wait = wait ?? const Duration(minutes: 1),
       under = under ?? Directory.systemTemp,
       _now = now ?? serverNow,
       _log = log ?? ((_) {});

  /// The command line that reads each agent's account, by its kind; none
  /// reads none.
  final Map<AgentKind, List<String>> reads;

  /// The command line that checks a token of each agent's subscriptions
  /// (S203), by its kind; none checks none.
  final Map<AgentKind, List<String>> checks;

  /// The command line that reads whether each agent's login works (S318),
  /// by its kind; none reads none.
  final Map<AgentKind, List<String>> logins;

  /// [given] as it is, read as it stands when asked, as the server's are,
  /// made of the agents found here now (S580; MachineAdds.byAgent); a copy
  /// with [old]'s besides when a caller gives any, the commands of the
  /// entry points from before S180.
  static Map<AgentKind, List<String>> _withOld(
    Map<AgentKind, List<String>> given,
    Map<AgentKind, List<String>> old,
  ) => old.isEmpty ? given : {...given, ...old};

  /// The command line that reads whether each agent's own login is in
  /// (S580; AccountPart.signedInFlags), by its kind; none reads none.
  final Map<AgentKind, List<String>> signedIns;

  /// The command that lists each agent's models on a login ([modelsOn]), by its
  /// kind; none lists none.
  final Map<AgentKind, List<String>> models;

  /// The command line that signs one of each agent's subscriptions out as
  /// it's removed (S411; AgentProgram.signOutFlags), by its kind, as
  /// Grok's `logout`; none signs none out.
  final Map<AgentKind, List<String>> logouts;

  /// What makes the command line that reads whether a subscription's token
  /// works (S371), by its agent's kind, as its launch runs it: through your
  /// login shell, given the file its token is in, which the shell reads
  /// into the program's variable after your profile ran, and removes
  /// (LoginShell.credential); none reads none.
  final Map<AgentKind, List<String> Function(String file)> tokenLogins;

  /// Where a token's file is written for [tokenLogins]' reads; none reads
  /// no token.
  final CredentialFiles? credentials;

  /// Each agent's Main's home, as the server found it (ThisMachine.homes),
  /// which a run on one of its login files shares
  /// (AgentProgram.loginEnvironment).
  final Map<AgentKind, String> homes;

  /// The login shell the command lines given go through, each starting
  /// with its `exec` form, as the server's do: a run on a login file sets
  /// that login's variables again once the profile ran
  /// (LoginShell.keeping), since a profile may set them itself, as one
  /// that exports `CODEX_HOME` does. None sets them in the run's
  /// environment alone, as a command line of a test's stand-in.
  final LoginShell? shell;

  /// How long a read may take before it fails.
  final Duration wait;

  /// Where the reads' folder is made: the system's temporary folder,
  /// unless given.
  final Directory under;

  final DateTime Function() _now;
  final void Function(String message) _log;

  /// The reads' folder, made by the first read, once, whichever reads
  /// come at once.
  Future<Directory>? _folder;

  /// Each read under way, from its first moment, until its program ended.
  final _reads = <Future<void>>{};

  /// What each read under way says to its program.
  final _talks = <AccountTalk>{};
  var _closed = false;

  /// [vendor]'s windows, as its account gives them now, as its part reads
  /// them (S179, one read for any agent, as the contract tests read it);
  /// null when there is no command that reads it, or its account has none.
  ///
  /// Throws [AccountException] when the read fails.
  @override
  Future<UsageReading?> read(AgentKind vendor) async {
    final command = reads[vendor];
    final program = programOf(vendor);
    final part = program?.account;
    if (command == null || program == null || part == null) return null;
    return _talk(command, program.name, part.readOf(_now));
  }

  /// Its read as [read]'s, under the login file [file] its program's
  /// variable names in the read's own environment
  /// (AgentProgram.credentialVariable), as Grok's `GROK_AUTH_PATH`: none
  /// for an agent whose subscriptions aren't login files.
  @override
  Future<UsageReading?> readLogin(AgentKind vendor, String file) async {
    final command = reads[vendor];
    final program = programOf(vendor);
    final part = program?.account;
    final variable = program?.credentialVariable;
    if (command == null ||
        program == null ||
        part == null ||
        variable == null ||
        !program.credentialIsFile) {
      return null;
    }
    return _onLogin(command, program, file, part.readOf(_now));
  }

  /// Checks [token], one of [vendor]'s subscriptions' (S203;
  /// subscriptions.md), as its part checks it (AccountPart.check): for
  /// Claude, one turn of Haiku's under it, the cheapest way that tells a
  /// bad one from a good one, as its account's usage read answers no
  /// windows under any token. Untold when the check couldn't run, as with
  /// no command that checks it or a program that didn't answer, logged:
  /// only its login's own answer tells a good token or a bad one (S779).
  /// The token goes in the check's own environment, as its program's
  /// variable ([AgentProgram.credentialVariable]), never in its command
  /// line or a log.
  Future<TokenCheck> checkToken(AgentKind vendor, String token) async {
    final command = checks[vendor];
    final program = programOf(vendor);
    final part = program?.account;
    final variable = program?.credentialVariable;
    if (command == null ||
        program == null ||
        part == null ||
        variable == null) {
      return const TokenCheck.untold();
    }
    try {
      return await _talk(
        command,
        program.name,
        environment: {variable: token},
        part.check,
      );
    } on AccountException catch (error) {
      _log('${program.name}\'s token couldn\'t be checked: ${error.message}');
      return const TokenCheck.untold();
    }
  }

  /// Whether [vendor]'s login works now, as its [loginStatus] says.
  ///
  /// Throws [AccountException] as [loginStatus] does.
  Future<bool?> loggedIn(AgentKind vendor, {String? file}) async =>
      (await loginStatus(vendor, file: file))?.loggedIn;

  /// [vendor]'s login's status now, as its program says it
  /// (AccountPart.loginStatus), as Grok's `whoami` (S318) and Claude's
  /// `auth status` (S371) do, run as its launches run, through your login
  /// shell. A subscription's is read with its own credential, as its
  /// launches pass it: [file], its login file, in its program's variable
  /// in the read's own environment (AgentProgram.credentialVariable), as
  /// Grok's `GROK_AUTH_PATH` (S319); [token], its token, in a file of
  /// [credentials] that the read's login shell reads into that variable
  /// once your profile ran, and removes ([tokenLogins]), as Claude's
  /// `CLAUDE_CODE_OAUTH_TOKEN`, never in its command line, its environment
  /// or a log; the file goes as the read ends, should its shell not have
  /// read it. Null when there's no command that reads it, and for a
  /// credential its agent's subscriptions don't take.
  ///
  /// Throws [AccountException] when the read fails, logged, as one that
  /// ends with 1 while its login service is out of reach: only its answer
  /// tells; and when its token's file couldn't be written.
  Future<LoginStatus?> loginStatus(
    AgentKind vendor, {
    String? file,
    String? token,
  }) async {
    final program = programOf(vendor);
    final part = program?.account;
    if (program == null || part == null) return null;
    if (token != null) {
      final command = tokenLogins[vendor];
      final files = credentials;
      if (command == null || files == null || program.credentialIsFile) {
        return null;
      }
      final String written;
      try {
        written = await files.write('login-${vendor.name}', token);
      } on Object catch (error) {
        throw AccountException(
          '${program.name}\'s token couldn\'t be written for its read: $error',
        );
      }
      try {
        return await _talk(command(written), program.name, part.loginStatus);
      } finally {
        try {
          await files.drop(written);
        } on FileSystemException catch (error) {
          _log(
            '${program.name}\'s token file couldn\'t be removed: '
            '${error.message}',
          );
        }
      }
    }
    final command = logins[vendor];
    if (command == null) return null;
    if (file == null) return _talk(command, program.name, part.loginStatus);
    final variable = program.credentialVariable;
    if (variable == null || !program.credentialIsFile) return null;
    return _onLogin(command, program, file, part.loginStatus);
  }

  /// The account [vendor]'s login is signed in as now, and whether it's
  /// in (S572; subscriptions.md, *Codex's subscriptions*), its login
  /// file's [file] where given, else Main's: as its part's account read
  /// names it (AccountPart.signedInAs), through its account's read, as
  /// Codex's app server's `account/read`; else as its login's status does
  /// ([loginStatus]), as Grok's `whoami`. Null as [loginStatus] is.
  ///
  /// Throws [AccountException] when the read fails.
  Future<LoginStatus?> signedInAs(AgentKind vendor, {String? file}) async {
    final program = programOf(vendor);
    final named = program?.account?.signedInAs;
    if (program == null || named == null) {
      return loginStatus(vendor, file: file);
    }
    final command = reads[vendor];
    if (command == null) return null;
    if (file == null) return _talk(command, program.name, named);
    if (program.credentialVariable == null || !program.credentialIsFile) {
      return null;
    }
    return _onLogin(command, program, file, named);
  }

  /// The models [vendor]'s agent lists on the login file [file], one of its
  /// subscriptions' (S534; AgentProgram.models), as its account's read runs
  /// there ([readLogin]).
  ///
  /// Throws [AccountException] when it fails or answers no list, and for an
  /// agent with no such login or list.
  Future<List<ReadModel>> modelsOn(AgentKind vendor, String file) async {
    final command = models[vendor];
    final program = programOf(vendor);
    final part = program?.models;
    if (command == null ||
        program == null ||
        part == null ||
        !program.credentialIsFile) {
      throw AccountException('$vendor lists no models on a login');
    }
    final read = await _onLogin(
      command,
      program,
      file,
      (talk) => part.read(talk, home: homes[vendor]),
    );
    return read.models;
  }

  /// Whether [vendor]'s own login, the one it keeps for itself, is in now
  /// (S580; Machine.signedOut), as its program reads it
  /// (AccountPart.signedIn), run as its launches run, through your login
  /// shell; null when there's no command that reads it.
  ///
  /// Throws [AccountException] when the read fails.
  Future<bool?> signedIn(AgentKind vendor) async {
    final command = signedIns[vendor];
    final program = programOf(vendor);
    final part = program?.account;
    if (command == null || program == null || part == null) return null;
    return _talk(command, program.name, part.signedIn);
  }

  /// Signs [vendor]'s subscription whose login file is [file] out (S411;
  /// subscriptions.md, Grok's subscriptions), as its program's sign-out
  /// does under its variable in the run's own environment
  /// (AgentProgram.credentialVariable), as `grok logout` under
  /// `GROK_AUTH_PATH`: done once it ended with 0. Nothing for an agent
  /// with no command that signs out, or whose subscriptions aren't login
  /// files.
  ///
  /// Throws [AccountException] when it fails, with its last words.
  Future<void> signOut(AgentKind vendor, String file) async {
    final command = logouts[vendor];
    final program = programOf(vendor);
    final variable = program?.credentialVariable;
    if (command == null ||
        program == null ||
        variable == null ||
        !program.credentialIsFile) {
      return;
    }
    await _onLogin(command, program, file, (talk) async {
      final (:code, :error) = await talk.ended();
      if (code != 0) {
        throw AccountException(
          error ?? '${program.name}\'s sign-out ended with $code',
        );
      }
    });
  }

  /// [_talk] on [program]'s subscription whose login file is [file], once
  /// it's ready (AgentProgram.readyLogin): [command] given that login's
  /// variables in its own environment (AgentProgram.loginEnvironment), set
  /// again after the profile when it goes through [shell].
  ///
  /// Throws [AccountException] for a [command] that doesn't start with
  /// [shell]'s `exec` form: it never runs where the profile could set its
  /// login's variables, and run on Main in that subscription's place.
  Future<T> _onLogin<T>(
    List<String> command,
    AgentProgram program,
    String file,
    Future<T> Function(AccountTalk talk) body,
  ) async {
    final home = homes[program.kind];
    final login = program.loginEnvironment(file, home: home);
    final through = shell;
    if (through == null) {
      await program.readyLogin(file, home: home, log: _log);
      return _talk(command, program.name, environment: login, body);
    }
    final exec = through.exec;
    if (command.length < exec.length ||
        [for (var i = 0; i < exec.length; i++) command[i] != exec[i]].any(
          (differs) => differs,
        )) {
      throw AccountException(
        '${program.name}\'s read of a login doesn\'t go through the login '
        'shell',
      );
    }
    await program.readyLogin(file, home: home, log: _log);
    return _talk(
      [...through.keeping(login.keys), ...command.skip(exec.length)],
      program.name,
      environment: LoginShell.keptEnvironment(login),
      body,
    );
  }

  /// Reset now: has [vendor] use one of its account's resets, when it
  /// holds one, then reads the account again (AccountPart.resets). Returns
  /// what it came to and the account as last read: before the reset when
  /// it held none, after it otherwise; null when that read held nothing or
  /// failed.
  ///
  /// Throws [AccountException] when there is no command that reads it, for
  /// an account that holds no resets, or when a call fails.
  @override
  Future<(UsageReset, UsageReading?)> reset(AgentKind vendor) async {
    final command = reads[vendor];
    final program = programOf(vendor);
    final part = program?.account;
    final name = program?.name ?? 'its agent';
    if (command == null || part == null) {
      throw AccountException('$name isn\'t on $yourPc');
    }
    final resets = part.resets;
    if (resets == null) {
      throw const AccountException('its account holds no resets');
    }
    return _talk(command, name, (talk) => resets(talk, _now, _log));
  }

  /// Claude's and Codex's reads, its check and Codex's reset, by name, as
  /// before S180.
  Future<UsageReading?> readClaude() => read(AgentKind.claude);
  Future<UsageReading?> readCodex() => read(AgentKind.codex);
  Future<TokenCheck> checkClaudeToken(String token) =>
      checkToken(AgentKind.claude, token);
  Future<(UsageReset, UsageReading?)> resetCodex() => reset(AgentKind.codex);

  /// Fails every read still under way and waits for its program to end,
  /// then removes the folder they ran in. A read asked for after it fails
  /// at once; one that began before it never starts its program.
  @override
  Future<void> close() async {
    _closed = true;
    for (final talk in [..._talks]) {
      talk.fail(const AccountException('the reads closed'));
    }
    await Future.wait([..._reads]);
    final made = _folder;
    _folder = null;
    if (made == null) return;
    try {
      final folder = await made;
      if (await folder.exists()) await folder.delete(recursive: true);
    } on FileSystemException catch (error) {
      _log('the accounts\' folder: ${error.message}');
    }
  }

  /// Runs [command] in the reads' folder for [body], what [vendor]'s
  /// program answers, kept among the reads under way from now until its
  /// program ended, for [close] to wait for; with [environment] added to
  /// the server's own.
  Future<T> _talk<T>(
    List<String> command,
    String vendor,
    Future<T> Function(AccountTalk talk) body, {
    Map<String, String>? environment,
  }) {
    if (_closed) {
      return Future.error(AccountException('$vendor\'s read stopped'));
    }
    final read = _run(command, vendor, body, environment: environment);
    final ended = read.then<void>((_) {}, onError: (Object _) {});
    _reads.add(ended);
    unawaited(ended.whenComplete(() => _reads.remove(ended)));
    return read;
  }

  /// [_talk]'s read: the folder, made once for every read, then the
  /// program, unless the reads closed meanwhile, failed once [wait] has
  /// passed; then told to end by its input's close, and stopped if it
  /// doesn't ([talkWith]).
  Future<T> _run<T>(
    List<String> command,
    String vendor,
    Future<T> Function(AccountTalk talk) body, {
    Map<String, String>? environment,
  }) async {
    final stopped = AccountException('$vendor\'s read stopped');
    final Directory folder;
    try {
      folder = await (_folder ??= under.createTemp('ruddr-accounts.'));
    } on FileSystemException catch (error) {
      _folder = null;
      throw AccountException('$vendor has no folder: ${error.message}');
    }
    if (_closed) throw stopped;
    return talkWith(
      command,
      vendor,
      body,
      folder: folder.path,
      wait: wait,
      environment: environment,
      started: (talk) {
        _talks.add(talk);
        // Closed while it started: it says nothing, and ends.
        if (_closed) talk.fail(stopped);
      },
      ended: _talks.remove,
      failed: (error) => _log('$vendor\'s account: ${error.message}'),
      log: _log,
    );
  }
}

/// Runs [command] in [folder] for [body], what [vendor]'s program answers
/// in JSON lines ([AccountTalk]), with [environment] added to this
/// process's own, failed once [wait] has passed; then tells it to end by
/// its input's close, and stops it by its pid if it doesn't
/// ([endProcess]): SIGTERM, then SIGKILL. [started] and [ended] are told
/// its talk as it starts and once it's over, [failed] each error of
/// [body]'s, and [log] a program that didn't end. An account's read is one
/// ([ProviderAccounts]), and so is the installer's trust of Codex's hook
/// (S189), and an agent's lists (S230; ShortcutLists).
///
/// Throws [AccountException] when the program doesn't start, and as
/// [body] throws it.
Future<T> talkWith<T>(
  List<String> command,
  String vendor,
  Future<T> Function(AccountTalk talk) body, {
  required String folder,
  required Duration wait,
  Map<String, String>? environment,
  void Function(AccountTalk talk)? started,
  void Function(AccountTalk talk)? ended,
  void Function(AccountException error)? failed,
  void Function(String message)? log,
}) async {
  final Process process;
  try {
    process = await Process.start(
      command.first,
      command.sublist(1),
      workingDirectory: folder,
      environment: environment,
    );
  } on ProcessException catch (error) {
    throw AccountException('$vendor didn\'t start: ${error.message}');
  }
  final talk = AccountTalk._(process, vendor);
  started?.call(talk);
  final timer = Timer(wait, () {
    talk.fail(
      AccountException(
        '$vendor didn\'t answer within ${wait.inSeconds} s',
        tookTooLong: true,
      ),
    );
  });
  try {
    return await body(talk);
  } on AccountException catch (error) {
    failed?.call(error);
    rethrow;
  } finally {
    timer.cancel();
    ended?.call(talk);
    if (!await endProcess(process, ask: talk.end)) {
      log?.call('$vendor\'s read ${process.pid} didn\'t end, even at SIGKILL');
    }
  }
}

/// One run of a vendor's program, spoken to in JSON lines: each line it
/// writes that is a JSON object is a message, the login shell's own lines
/// left out. A program that ends before it answers fails with the last
/// line it wrote on its error output, as it wrote it, as a logged-out
/// `agy usage` says why there (L317).
final class AccountTalk {
  AccountTalk._(this._process, this._vendor) {
    // Its ends fail quietly where no one waits on them, marked here, in the
    // zone it began in, whatever zone fails them: the server's shutdown
    // fails the reads under way from a zone of its own, and a handler of
    // its own there would cross into theirs, where its error goes
    // unhandled and ends the server (S580; [fail]).
    for (final end in [_printed.future, _whole.future, _end.future]) {
      end.ignore();
    }
    final errorsEnded = _process.stderr
        .transform(const Utf8Decoder(allowMalformed: true))
        .transform(const LineSplitter())
        .forEach((line) {
          if (line.trim().isNotEmpty) _lastError = line;
        })
        .catchError((Object _) {});
    _exited = _process.exitCode.then((code) {
      _exit = code;
    });
    // A write to a program that ended fails here, never as an error of
    // the server's.
    unawaited(_process.stdin.done.catchError((Object _) {}));
    _lines = _process.stdout
        .transform(const Utf8Decoder(allowMalformed: true))
        .transform(const LineSplitter())
        .listen(
          (line) {
            _all.add(line);
            _take(line);
          },
          onDone: () {
            if (!_printed.isCompleted) _printed.complete(List.of(_all));
            // Its words, once its error output ended too; its whole answer
            // once it ended with 0.
            unawaited(
              Future.wait([errorsEnded, _exited]).then((_) {
                if (!_whole.isCompleted && _exit == 0) {
                  _whole.complete(List.of(_all));
                }
                if (!_end.isCompleted) {
                  _end.complete((code: _exit!, error: _lastError));
                }
                fail(_ended());
              }),
            );
          },
        );
  }

  final Process _process;
  final String _vendor;
  late final StreamSubscription<String> _lines;
  int? _exit;

  /// The program's end, its code kept.
  late final Future<void> _exited;

  /// The last line it wrote on its error output, blank ones left out.
  String? _lastError;
  var _next = 1;
  AccountException? _failed;

  /// What waits for an answer, by the request's id.
  final _waiting = <String, Completer<Map<String, Object?>>>{};

  /// What waits for a message it says unasked, with what tells it ([next]).
  final _watching =
      <
        (bool Function(Map<String, Object?>), Completer<Map<String, Object?>>)
      >[];

  /// Every line it printed so far, JSON or not.
  final _all = <String>[];

  /// Every line it printed, once its output ended ([printed]).
  final _printed = Completer<List<String>>();

  /// Every line it printed, once it ended with 0 ([printedWhole]).
  final _whole = Completer<List<String>>();

  /// How it ended, once its output and its error output did ([ended]).
  final _end = Completer<({int code, String? error})>();

  AccountException _ended() => AccountException(switch (_lastError) {
    final words? =>
      '$_vendor ended${_exit == null ? '' : ' with $_exit'}: '
          '$words',
    null =>
      '$_vendor ended${_exit == null ? '' : ' with $_exit'} before it answered',
  });

  /// Ends every wait with [error], and every later one.
  void fail(AccountException error) {
    _failed ??= error;
    // Its error is a waiter's, when there is one.
    for (final end in [_printed, _whole]) {
      if (!end.isCompleted) end.completeError(error);
    }
    if (!_end.isCompleted) _end.completeError(error);
    for (final waiting in [
      ..._waiting.values,
      for (final (_, waiting) in _watching) waiting,
    ]) {
      if (!waiting.isCompleted) waiting.completeError(error);
    }
    _waiting.clear();
    _watching.clear();
  }

  void _take(String line) {
    final Object? message;
    try {
      message = jsonDecode(line);
    } on FormatException {
      return;
    }
    if (message is! Map<String, Object?>) return;
    for (final watch in [..._watching]) {
      if (!watch.$1(message)) continue;
      _watching.remove(watch);
      watch.$2.complete(message);
    }
    // Codex's answers carry their request's id; Claude's control
    // responses theirs in `response.request_id`.
    final (id, result, error) = switch (message) {
      {'type': 'control_response', 'response': final Map response} => (
        '${response['request_id']}',
        response['response'],
        response['subtype'] == 'error' ? response['error'] ?? 'an error' : null,
      ),
      {'id': final Object id, 'error': final Object error} => (
        '$id',
        null,
        error is Map ? error['message'] ?? error : error,
      ),
      {'id': final Object id, 'result': final Object? result} => (
        '$id',
        result,
        null,
      ),
      _ => (null, null, null),
    };
    final waiting = _waiting.remove(id);
    if (waiting == null) return;
    if (error != null) {
      waiting.completeError(AccountException('$_vendor refused: $error'));
    } else {
      waiting.complete(switch (result) {
        final Map<String, Object?> result => result,
        _ => const {},
      });
    }
  }

  Future<Map<String, Object?>> _ask(
    String id,
    Map<String, Object?> message,
  ) {
    final failed = _failed;
    if (failed != null) return Future.error(failed);
    final answer = Completer<Map<String, Object?>>();
    _waiting[id] = answer;
    try {
      _process.stdin.writeln(jsonEncode(message));
    } on Object {
      _waiting.remove(id);
      return Future.error(_ended());
    }
    return answer.future;
  }

  /// A JSON-RPC request [method] with [params], as Codex's app server
  /// takes: its result.
  Future<Map<String, Object?>> call(
    String method,
    Map<String, Object?> params,
  ) {
    final id = _next++;
    return _ask('$id', {
      'id': id,
      'method': method,
      'params': params,
    });
  }

  /// The first message it says from now that [where] holds for, asked or
  /// not, as a turn's result.
  Future<Map<String, Object?>> next(bool Function(Map<String, Object?>) where) {
    final failed = _failed;
    if (failed != null) return Future.error(failed);
    final message = Completer<Map<String, Object?>>();
    _watching.add((where, message));
    return message.future;
  }

  /// Every line it printed, in order, once its output ended, as a program
  /// that prints its answer as text does, such as Antigravity's `agy
  /// models` (L274): it's told nothing, so its input closes now.
  Future<List<String>> printed() {
    unawaited(_process.stdin.close().catchError((Object _) {}));
    return _printed.future;
  }

  /// Every line it printed, in order, once it ended with 0, as a program
  /// that prints one answer over its lines does, such as Grok's `usage
  /// --json` (S318): it's told nothing, so its input closes now. One that
  /// ends otherwise fails with the last line of its error output, as a
  /// logged-out Grok says why there.
  Future<List<String>> printedWhole() {
    unawaited(_process.stdin.close().catchError((Object _) {}));
    return _whole.future;
  }

  /// How it ended, once its output, its error output and it did: its exit
  /// code, and the last line it wrote on its error output, blank ones left
  /// out, null for none; as a program that answers by them does, as
  /// Codex's `login status` (S384): it's told nothing, so its input closes
  /// now. It fails as every wait does ([fail]), as at the read's deadline.
  Future<({int code, String? error})> ended() {
    unawaited(_process.stdin.close().catchError((Object _) {}));
    return _end.future;
  }

  /// The one JSON object it printed over its lines, once it ended with 0
  /// ([printedWhole]), as Grok prints its answers (S318): from its first
  /// line that opens one, `{`, to its last, what its login shell printed
  /// before left out; null for none. With [anyEnd], once it ended however
  /// it ended ([printed]), as Claude's `auth status` ends with 1 logged
  /// out, its answer printed all the same (S371).
  Future<Map<String, Object?>?> printedObject({bool anyEnd = false}) async {
    final lines = await (anyEnd ? printed() : printedWhole());
    final at = lines.indexWhere((line) => line.startsWith('{'));
    if (at < 0) return null;
    try {
      return switch (jsonDecode(lines.sublist(at).join('\n'))) {
        final Map<String, Object?> json => json,
        _ => null,
      };
    } on FormatException {
      return null;
    }
  }

  /// Says [message], a line of JSON, asking no answer.
  void say(Map<String, Object?> message) {
    try {
      _process.stdin.writeln(jsonEncode(message));
    } on Object {
      // It ended: what waits fails for it.
    }
  }

  /// A JSON-RPC notification [method], as Codex's app server takes.
  void tell(String method) {
    try {
      _process.stdin.writeln(
        jsonEncode({'method': method}),
      );
    } on Object {
      // It ended: the next call fails for it.
    }
  }

  /// A control request [subtype] with [fields], as a headless Claude
  /// takes: its response.
  Future<Map<String, Object?>> control(
    String subtype,
    Map<String, Object?> fields,
  ) {
    final id = 'ruddr-${_next++}';
    return _ask(id, {
      'type': 'control_request',
      'request_id': id,
      'request': {'subtype': subtype, ...fields},
    });
  }

  /// Closes its input, so it ends, and stops reading it.
  Future<void> end() async {
    try {
      await _process.stdin.close();
    } on Object {
      // Its input went with it.
    }
    fail(AccountException('$_vendor\'s read ended'));
    await _lines.cancel();
  }
}
