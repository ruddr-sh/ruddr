import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:math';

import '../agents/launch_recipe.dart';
import '../generated/protocol.dart';
import '../process_end.dart';
import 'usage_reading.dart';

/// What Reset now came to on Codex's account.
enum CodexReset {
  /// Codex used one of the account's resets, and its windows started over.
  reset,

  /// The account holds no reset.
  noneLeft,

  /// No window of the account can be reset now; no reset was used.
  nothingToReset,
}

/// What a check of one of Claude's subscriptions' tokens came to (S203;
/// L222): the status its login refused it with, and the account's windows
/// its turn reported; each null for none.
final class TokenCheck {
  const TokenCheck({this.refused, this.reading});

  /// The status Claude's login refused the token with, as 401; null when
  /// it took it, or the check couldn't tell.
  final int? refused;

  /// The account's windows, as its turn reported them; null for none.
  final UsageReading? reading;
}

/// A read of an account that failed, and why, in words.
final class AccountException implements Exception {
  const AccountException(this.message);

  final String message;

  @override
  String toString() => message;
}

/// Each vendor's account, read through the vendor's own program (S145;
/// machine.md, Providers), started for one read and closed after it, in an
/// empty folder of its own:
///
/// - **Claude's:** a headless Claude ([claude]) answers its `get_usage`
///   control request with its five hours, its week and each model's own
///   week, such as Fable's, which its status line no longer gives. It runs
///   with no setting sources, so none of the user's settings, hooks or
///   plugins, no MCP server, and saves no session; it is never sent a
///   prompt.
/// - **Codex's:** its app server ([codex]) answers `account/rateLimits/read`
///   with its windows and how many resets the account holds, and
///   `account/rateLimitResetCredit/consume` uses one of them. It is sent
///   no thread call, so it takes no session of the owner's.
///
/// A program that ends before it answers, answers with an error, or takes
/// longer than [wait] fails the read. Each read's program is told to end
/// by its input's close, then stopped by its pid as the server stops what
/// it starts ([endProcess]): SIGTERM, then SIGKILL.
/// What reads each vendor's account for the Machine (S145): its windows,
/// and Codex's reset. [ProviderAccounts] reads them through each vendor's
/// own program; a test gives its own windows (S179).
abstract interface class AccountReads {
  /// [vendor]'s windows, as its account gives them now; null when it has
  /// none.
  ///
  /// Throws [AccountException] when the read fails.
  Future<UsageReading?> read(AgentKind vendor);

  /// Has Codex use one of its account's resets, when it holds one, and
  /// reads the account again.
  Future<(CodexReset, UsageReading?)> resetCodex();

  /// Ends the reads under way.
  Future<void> close();
}

final class ProviderAccounts implements AccountReads {
  ProviderAccounts({
    this.claude,
    this.claudeCheck,
    this.codex,
    Duration? wait,
    Directory? under,
    DateTime Function()? now,
    void Function(String message)? log,
  }) : wait = wait ?? const Duration(minutes: 1),
       under = under ?? Directory.systemTemp,
       _now = now ?? DateTime.now,
       _log = log ?? ((_) {});

  /// The command line of a headless Claude that answers control requests
  /// on its input, as [claudeFlags] after its program; null for none.
  final List<String>? claude;

  /// The command line of a headless Claude that checks a token (S203), as
  /// [claudeCheckFlags] after its program; null for none.
  final List<String>? claudeCheck;

  /// The command line of Codex's app server, as [codexFlags] after its
  /// program; null for none.
  final List<String>? codex;

  /// How long a read may take before it fails.
  final Duration wait;

  /// Where the reads' folder is made: the system's temporary folder,
  /// unless given.
  final Directory under;

  final DateTime Function() _now;
  final void Function(String message) _log;

  /// Claude's flags for [claude]: printing, control requests in and out as
  /// JSON lines, no setting sources (no settings, hooks or plugins of the
  /// user's, the project's or the folder's), no MCP servers, and no session
  /// saved.
  static const claudeFlags = [
    '-p',
    '--input-format',
    'stream-json',
    '--output-format',
    'stream-json',
    '--verbose',
    '--setting-sources',
    '',
    '--strict-mcp-config',
    '--no-session-persistence',
  ];

  /// Claude's flags for [claudeCheck] (S203): [claudeFlags]'s, a turn of
  /// Haiku's, the cheapest model, with no tools, so it reads nothing and
  /// runs nothing, and [checkPrompt] for its whole system prompt, so it
  /// sends little more than its question (L222).
  static const claudeCheckFlags = [
    ...claudeFlags,
    '--model',
    'haiku',
    '--tools',
    '',
    '--system-prompt',
    checkPrompt,
  ];

  /// What [checkClaudeToken] asks: a word back, and nothing else.
  static const checkPrompt = 'Reply with OK.';

  /// The answers that refuse a token (S203): its login refused, 401, or
  /// forbidden, 403. Any other, as a week out's 429, comes from an account
  /// that took it.
  static const refusing = {401, 403};

  /// Codex's flags for [codex]: its app server, on its input and output,
  /// checking for no update, as Codex's agents launch, and with no plugins:
  /// with them, each start syncs Codex's remote plugins and leaves a
  /// folder in `~/.codex/.tmp` that nothing removes (S145, measured: one a
  /// read, none without).
  static const codexFlags = [
    'app-server',
    '-c',
    'check_for_update_on_startup=false',
    '-c',
    'features.plugins=false',
    '-c',
    'features.remote_plugin=false',
  ];

  /// The reads' folder, made by the first read, once, whichever reads
  /// come at once.
  Future<Directory>? _folder;

  /// Each read under way, from its first moment, until its program ended.
  final _reads = <Future<void>>{};

  /// What each read under way says to its program.
  final _talks = <_Talk>{};
  var _closed = false;

  /// [vendor]'s windows, as its account gives them now: [readClaude]'s or
  /// [readCodex]'s (S179, one read for any agent, as the contract tests
  /// read it).
  ///
  /// Throws [AccountException] when the read fails.
  @override
  Future<UsageReading?> read(AgentKind vendor) => switch (vendor) {
    AgentKind.claude => readClaude(),
    _ => readCodex(),
  };

  /// Claude's windows, as its account gives them now; null when there is
  /// no [claude], or its account has none.
  ///
  /// Throws [AccountException] when the read fails.
  Future<UsageReading?> readClaude() async {
    final command = claude;
    if (command == null) return null;
    final at = _now().toUtc();
    return _talk(command, 'Claude', (talk) async {
      await talk.control('initialize', {});
      final usage = await talk.control('get_usage', {'skip_behaviors': true});
      return UsageReading.ofClaudeAccount(usage, at);
    });
  }

  /// Checks [token], one of Claude's subscriptions' from `claude
  /// setup-token` (S203; subscriptions.md), in the cheapest way that tells
  /// a bad one from a good one: one turn of Haiku's under it, [checkPrompt]
  /// in, its result out. Its account's usage read can't tell, as it
  /// answers no windows under any token, a good one's as a bad one's.
  /// Returns the status its login refused the token with ([refusing]),
  /// never Claude's words, which can echo the token, and the account's
  /// windows its turn reported, read as its turn ended (L222;
  /// [UsageReading.ofClaudeTurn]): its week, which Claude's usage read
  /// answers none of under a token. Neither when the check couldn't run,
  /// as with no [claudeCheck] or a Claude that didn't answer, logged: only
  /// a refusal tells the token is bad.
  /// The token goes in the check's own environment, as
  /// `CLAUDE_CODE_OAUTH_TOKEN`, never in its command line or a log.
  Future<TokenCheck> checkClaudeToken(String token) async {
    final command = claudeCheck;
    if (command == null) return const TokenCheck();
    try {
      return await _talk(
        command,
        'Claude',
        environment: {LaunchRecipe.credentialVariable: token},
        (talk) async {
          final limits = talk.keep(
            (message) => message['type'] == 'rate_limit_event',
          );
          talk.say({
            'type': 'user',
            'message': {'role': 'user', 'content': checkPrompt},
          });
          final result = await talk.next(
            (message) => message['type'] == 'result',
          );
          return TokenCheck(
            refused: switch (result['api_error_status']) {
              final int status
                  when result['is_error'] == true &&
                      refusing.contains(status) =>
                status,
              _ => null,
            },
            reading: UsageReading.ofClaudeTurn(limits, _now().toUtc()),
          );
        },
      );
    } on AccountException catch (error) {
      _log('Claude\'s token couldn\'t be checked: ${error.message}');
      return const TokenCheck();
    }
  }

  /// Codex's windows and resets, as its account gives them now; null when
  /// there is no [codex], or its account has neither.
  ///
  /// Throws [AccountException] when the read fails.
  Future<UsageReading?> readCodex() async {
    final command = codex;
    if (command == null) return null;
    return _talk(command, 'Codex', (talk) async {
      await _initialize(talk);
      return _readCodex(talk);
    });
  }

  /// Reset now: has Codex use one of its account's resets, when it holds
  /// one, then reads the account again. Returns what it came to and the
  /// account as last read: before the reset when it held none, after it
  /// otherwise; null when that read held nothing or failed.
  ///
  /// Throws [AccountException] when there is no [codex] or a call fails.
  @override
  Future<(CodexReset, UsageReading?)> resetCodex() async {
    final command = codex;
    if (command == null) {
      throw const AccountException('there\'s no Codex on this machine');
    }
    return _talk(command, 'Codex', (talk) async {
      await _initialize(talk);
      final before = await _readCodex(talk);
      if ((before?.resetsLeft ?? 0) <= 0) return (CodexReset.noneLeft, before);
      final consumed = await talk.call(
        'account/rateLimitResetCredit/consume',
        {'idempotencyKey': _uuid()},
      );
      final outcome = switch (consumed['outcome']) {
        'reset' || 'alreadyRedeemed' => CodexReset.reset,
        'noCredit' => CodexReset.noneLeft,
        'nothingToReset' => CodexReset.nothingToReset,
        final other => throw AccountException(
          'Codex\'s reset came to $other',
        ),
      };
      // A read again that fails leaves the reset done, its reading to the
      // next read.
      UsageReading? after;
      try {
        after = await _readCodex(talk);
      } on AccountException catch (error) {
        _log('Codex\'s account after its reset: ${error.message}');
      }
      return (outcome, after);
    });
  }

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

  Future<void> _initialize(_Talk talk) async {
    await talk.call('initialize', {
      'clientInfo': {'name': 'ruddr', 'title': 'Ruddr', 'version': '1'},
    });
    talk.tell('initialized');
  }

  Future<UsageReading?> _readCodex(_Talk talk) async {
    final at = _now().toUtc();
    final read = await talk.call('account/rateLimits/read', {
      'excludeResetCreditDetails': true,
    });
    return UsageReading.ofCodexAccount(read, at);
  }

  /// Runs [command] in the reads' folder for [body], what [vendor]'s
  /// program answers, kept among the reads under way from now until its
  /// program ended, for [close] to wait for; with [environment] added to
  /// the server's own.
  Future<T> _talk<T>(
    List<String> command,
    String vendor,
    Future<T> Function(_Talk talk) body, {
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
  /// doesn't ([endProcess]).
  Future<T> _run<T>(
    List<String> command,
    String vendor,
    Future<T> Function(_Talk talk) body, {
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
    final Process process;
    try {
      process = await Process.start(
        command.first,
        command.sublist(1),
        workingDirectory: folder.path,
        environment: environment,
      );
    } on ProcessException catch (error) {
      throw AccountException('$vendor didn\'t start: ${error.message}');
    }
    final talk = _Talk(process, vendor);
    _talks.add(talk);
    // Closed while it started: it says nothing, and ends.
    if (_closed) talk.fail(stopped);
    final timer = Timer(wait, () {
      talk.fail(
        AccountException('$vendor didn\'t answer within ${wait.inSeconds} s'),
      );
    });
    try {
      return await body(talk);
    } on AccountException catch (error) {
      _log('$vendor\'s account: ${error.message}');
      rethrow;
    } finally {
      timer.cancel();
      _talks.remove(talk);
      if (!await endProcess(process, ask: talk.end)) {
        _log('$vendor\'s read ${process.pid} didn\'t end, even at SIGKILL');
      }
    }
  }

  static final _secure = Random.secure();

  /// A random UUID, version 4: one reset's idempotency key.
  static String _uuid() {
    final bytes = [for (var i = 0; i < 16; i++) _secure.nextInt(256)];
    bytes[6] = (bytes[6] & 0x0f) | 0x40;
    bytes[8] = (bytes[8] & 0x3f) | 0x80;
    final hex = [
      for (final byte in bytes) byte.toRadixString(16).padLeft(2, '0'),
    ].join();
    return '${hex.substring(0, 8)}-${hex.substring(8, 12)}-'
        '${hex.substring(12, 16)}-${hex.substring(16, 20)}-${hex.substring(20)}';
  }
}

/// One run of a vendor's program, spoken to in JSON lines: each line it
/// writes that is a JSON object is a message, the login shell's own lines
/// left out.
final class _Talk {
  _Talk(this._process, this._vendor) {
    unawaited(_process.stderr.drain<void>().catchError((Object _) {}));
    // A write to a program that ended fails here, never as an error of
    // the server's.
    unawaited(_process.stdin.done.catchError((Object _) {}));
    _lines = _process.stdout
        .transform(const Utf8Decoder(allowMalformed: true))
        .transform(const LineSplitter())
        .listen(_take, onDone: () => fail(_ended()));
    unawaited(
      _process.exitCode.then((code) {
        _exit = code;
      }),
    );
  }

  final Process _process;
  final String _vendor;
  late final StreamSubscription<String> _lines;
  int? _exit;
  var _next = 1;
  AccountException? _failed;

  /// What waits for an answer, by the request's id.
  final _waiting = <String, Completer<Map<String, Object?>>>{};

  /// What waits for a message it says unasked, with what tells it ([next]).
  final _watching =
      <
        (bool Function(Map<String, Object?>), Completer<Map<String, Object?>>)
      >[];

  /// What keeps each message it says that its test holds for ([keep]).
  final _keeping =
      <(bool Function(Map<String, Object?>), List<Map<String, Object?>>)>[];

  AccountException _ended() => AccountException(
    '$_vendor ended${_exit == null ? '' : ' with $_exit'} before it answered',
  );

  /// Ends every wait with [error], and every later one.
  void fail(AccountException error) {
    _failed ??= error;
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
    for (final (where, kept) in _keeping) {
      if (where(message)) kept.add(message);
    }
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

  /// Codex's JSON-RPC request [method] with [params]: its result.
  Future<Map<String, Object?>> call(
    String method,
    Map<String, Object?> params,
  ) {
    final id = _next++;
    return _ask('$id', {'id': id, 'method': method, 'params': params});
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

  /// Every message it says from now that [where] holds for, in order, the
  /// list growing as they come: a turn's events, which no answer ends.
  List<Map<String, Object?>> keep(bool Function(Map<String, Object?>) where) {
    final kept = <Map<String, Object?>>[];
    _keeping.add((where, kept));
    return kept;
  }

  /// Says [message], a line of JSON, asking no answer.
  void say(Map<String, Object?> message) {
    try {
      _process.stdin.writeln(jsonEncode(message));
    } on Object {
      // It ended: what waits fails for it.
    }
  }

  /// Codex's notification [method].
  void tell(String method) {
    try {
      _process.stdin.writeln(jsonEncode({'method': method}));
    } on Object {
      // It ended: the next call fails for it.
    }
  }

  /// Claude's control request [subtype] with [fields]: its response.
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
