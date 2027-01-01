import 'dart:io';
import 'dart:math';

import '../generated/protocol.dart';
import '../machine/provider_accounts.dart';
import '../machine/usage_reading.dart';
import '../reads_aside.dart' show ReadsOver, readUntilStop;
import '../server_clock.dart';
import '../transcripts/adapter.dart' show jsonObject;
import '../transcripts/file_tail.dart';
import '../transcripts/packed_transcript.dart';
import '../transcripts/pager.dart' show ReadBudget, linesBefore, linesIn;

/// Codex's windows (SPEC §23; S145; other-agents.md, part 8), from a
/// rollout's `token_count` and from its account, each read at its time;
/// each window has its length ([UsageWindow.minutes]).
abstract final class CodexUsage {
  /// Codex's windows from a rollout's `event_msg/token_count` line:
  /// `rate_limits.primary`, and `secondary` when there is one, each with
  /// `used_percent`, `window_minutes` and `resets_at` in epoch seconds,
  /// on the plan its `plan_type` names, as an account's `planType` is
  /// named (A449's round 1; 0.180's `RateLimitSnapshot`), none where it
  /// names none, as the snapshots Codex reads from its answers' headers.
  /// Null for any other line, or one without them.
  static UsageReading? ofRollout(Map<String, Object?>? line) {
    final payload = line?['payload'];
    if (line?['type'] != 'event_msg' ||
        payload is! Map ||
        payload['type'] != 'token_count') {
      return null;
    }
    final limits = payload['rate_limits'];
    final at = UsageReading.date(line?['timestamp']);
    if (limits is! Map || at == null) return null;
    final plan = switch (limits['plan_type']) {
      final String plan when plan.isNotEmpty => _planNamed(plan),
      _ => null,
    };
    final windows = [
      ?_window(
        limits['primary'],
        at,
        used: 'used_percent',
        minutes: 'window_minutes',
        resets: 'resets_at',
        plan: plan,
      ),
      ?_window(
        limits['secondary'],
        at,
        used: 'used_percent',
        minutes: 'window_minutes',
        resets: 'resets_at',
        plan: plan,
      ),
    ];
    return windows.isEmpty ? null : UsageReading(at, windows);
  }

  /// Codex's windows from its account, read at [at]: the answer to its app
  /// server's `account/rateLimits/read`, `rateLimits.primary` and
  /// `secondary` with their `usedPercent`, `windowDurationMins` and
  /// `resetsAt` in epoch seconds, and `rateLimitResetCredits`'
  /// `availableCount`, with when the first of them expires (S363;
  /// machine.md, Codex's resets): the soonest `expiresAt`, in epoch
  /// seconds, of its `credits` that are `available`; none for credits that
  /// never expire, or for `credits` null, when the account gave only the
  /// count. Null for an answer that holds neither windows nor resets.
  static UsageReading? ofAccount(Map<String, Object?> read, DateTime at) {
    final limits = read['rateLimits'];
    // Its login's plan, as `planType` reads it (S572), by OpenAI's name
    // for it (A449): what its part of Codex's combined row weighs.
    final plan = switch (limits) {
      {'planType': final String plan} when plan.isNotEmpty => _planNamed(plan),
      _ => null,
    };
    final windows = limits is! Map
        ? const <UsageWindow>[]
        : [
            ?_window(
              limits['primary'],
              at,
              used: 'usedPercent',
              minutes: 'windowDurationMins',
              resets: 'resetsAt',
              plan: plan,
            ),
            ?_window(
              limits['secondary'],
              at,
              used: 'usedPercent',
              minutes: 'windowDurationMins',
              resets: 'resetsAt',
              plan: plan,
            ),
          ];
    final credits = read['rateLimitResetCredits'];
    final resets = switch (credits) {
      {'availableCount': final int count} => count,
      _ => null,
    };
    if (windows.isEmpty && resets == null) return null;
    final expiries = switch (credits) {
      {'credits': final List each} => [
        for (final credit in each)
          if (credit case {'status': 'available', 'expiresAt': final num at})
            ?UsageReading.epoch(at),
      ],
      _ => const <DateTime>[],
    };
    return UsageReading(
      at,
      windows,
      resetsLeft: resets,
      firstResetExpiresAt: expiries.isEmpty
          ? null
          : expiries.reduce((soonest, next) {
              return next.isBefore(soonest) ? next : soonest;
            }),
    );
  }

  /// The name of the plan an account's `planType` reads as [read], as
  /// Codex's own `/status` names it (A449; 0.180's
  /// `tui/src/subscription.rs`, `SubscriptionDisplay::Status`), as Pro 200
  /// for `pro`; one it doesn't name is carried as read.
  static String _planNamed(String read) => switch (read) {
    'free' => 'Free',
    'go' => 'Go',
    'plus' => 'Plus',
    'prolite' => 'Pro 100',
    'pro' => 'Pro 200',
    'promax' => 'Pro 500',
    'team' || 'self_serve_business_usage_based' => 'Business',
    'self_serve_business_prolite' => 'Business Premium',
    'business' ||
    'enterprise' ||
    'ent26' ||
    'enterprise_cbp_usage_based' ||
    'hc_consumption' ||
    'law' ||
    'finserv' => 'Enterprise',
    'enterprise_cbp_automation' => 'Enterprise (Automation)',
    'edu' => 'Edu',
    'edu_plus' => 'Edu Plus',
    'edu_pro' => 'Edu Pro',
    'sci' => 'Academic Researchers',
    'sci_plus' => 'Academic Researchers Plus',
    'unknown' => 'Unknown',
    _ => read,
  };

  /// One of Codex's windows in [value], its fields named [used], [minutes]
  /// and [resets]: the five hours or the week by its length, else unknown;
  /// on [plan] where its read names one.
  static UsageWindow? _window(
    Object? value,
    DateTime at, {
    required String used,
    required String minutes,
    required String resets,
    String? plan,
  }) {
    if (value is! Map) return null;
    final share = value[used];
    if (share is! num) return null;
    final length = switch (value[minutes]) {
      final int whole => whole,
      _ => null,
    };
    return UsageWindow(
      vendor: AgentKind.codex,
      kind: switch (length) {
        UsageReading.fiveHours => UsageWindowKind.fiveHours,
        UsageReading.week => UsageWindowKind.week,
        _ => UsageWindowKind.unknown,
      },
      usedPercent: share.toDouble(),
      resetsAt: UsageReading.epoch(value[resets]),
      minutes: length,
      readAt: at,
      plan: plan,
    );
  }
}

/// One of Codex's rollouts, by its path as it was written; the stat of the file
/// that holds it, and whether that's a packed one ([fileHolding]).
typedef _Rollout = ({String path, FileStat stat, bool packed});

/// Codex's windows from its rollouts under [folder], `$CODEX_HOME/sessions`
/// (S194): the newest `token_count` of the newest rollout, any session's,
/// as the window is the account's, or one of the app's Codex agents'
/// transcripts. The rollout last read is kept, up to where its whole lines
/// ended then, in which of its writings, and the newest rollout last
/// looked at, as long and as written as it was.
///
/// A read looks at the rollouts it knows, its agents' and the newest of its
/// reads before, never at all that a week holds: it lists the day folders as
/// it knows none, as a day turns, as an agent starts, and [listedEvery]
/// (S868), so a session of your own terminal's is seen by then.
final class CodexRollouts implements UsageFiles {
  CodexRollouts(
    this.folder, {
    DateTime Function()? now,
    void Function(String message)? log,
  }) : _now = now ?? serverNow,
       _log = log ?? ((_) {});

  /// Codex's sessions, `$CODEX_HOME/sessions`.
  final String folder;

  final DateTime Function() _now;
  final void Function(String message) _log;

  /// How long its day folders' last listing stands, at most.
  static const listedEvery = Duration(minutes: 1);

  /// When its day folders were last listed, by your PC's clock and its zone,
  /// for the agents' transcripts then; null before the first.
  ({DateTime at, Set<String> transcripts})? _listed;

  /// The newest rollout that listing gave, and the newest of its last read.
  String? _newestListed;
  String? _newestRead;

  ({String path, int to, int writing})? _read;
  ({String path, int size, DateTime written})? _seen;

  /// The most of a rollout read for a reading, each time it changed: where
  /// its whole lines end, and back from there, or on from where it was
  /// read.
  static const _scan = 4 * 1024 * 1024;

  /// Reads the newest `token_count` of the newest rollout once its whole
  /// lines end past where it was read ([FileTail.linesOf]): on from there,
  /// only what was added (S194); back from its end for another rollout,
  /// one written anew, or one that gained more than the read has left. At
  /// most [_scan] of it each time it changed, where its lines end found
  /// too: none read when they end further back.
  @override
  Future<UsageReading?> read(List<String> transcripts) async {
    try {
      final newest = await _newestRollout(transcripts);
      if (newest == null) return null;
      final (:path, :stat, :packed) = newest;
      // Looked at already, as it is: nothing to read again, though what
      // its lines told was more than its read could hold.
      final seen = (path: path, size: stat.size, written: stat.modified);
      if (seen == _seen) return null;
      _seen = seen;
      // Packed away, as each is once Codex went a week without writing it: its
      // agent adds nothing to it there, and it's unpacked to be read, which the
      // loop never does (S1004).
      if (packed) return await readUntilStop(() => _ofPacked(path));
      final budget = ReadBudget(_scan);
      final lines = await FileTail.linesOf(path, budget: budget);
      if (lines == null) return null;
      final was = _read;
      final goesOn =
          was != null && was.path == path && was.writing == lines.writing;
      if (goesOn && was.to == lines.to) return null;
      final file = transcriptAt(path);
      final reading = goesOn && lines.to - was.to <= budget.left
          ? await _newestReading(file, was.to, lines.to)
          : await _lastReading(file, lines.to, budget);
      _read = (path: path, to: lines.to, writing: lines.writing);
      return reading;
    } on FileSystemException catch (error) {
      _log('could not read Codex\'s rollouts: ${error.message}');
      return null;
    } on ReadsOver {
      return null;
    }
  }

  /// The newest `token_count` of the packed rollout at [path], as [read] reads
  /// another rollout's.
  static Future<UsageReading?> _ofPacked(String path) async {
    final budget = ReadBudget(_scan);
    final lines = await FileTail.linesOf(path, budget: budget);
    return lines == null
        ? null
        : await _lastReading(transcriptAt(path), lines.to, budget);
  }

  /// The most recently written rollout ([_newestOf]) of those it knows, the
  /// app's Codex agents' [transcripts] among them, and of its day folders where
  /// they're listed again ([_listsAgain]).
  Future<_Rollout?> _newestRollout(List<String> transcripts) async {
    var newest = await _newestOf({
      ...transcripts,
      ?_newestRead,
      ?_newestListed,
    });
    final now = _now().toLocal();
    if (newest == null || _listsAgain(now, transcripts)) {
      final listed = await _newestOf(await _rollouts(Directory(folder)));
      _listed = (at: now, transcripts: {...transcripts});
      _newestListed = listed?.path;
      newest = _newerOf(newest, listed);
    }
    _newestRead = newest?.path;
    return newest;
  }

  /// Whether its day folders are listed again at [now], with [transcripts]
  /// its agents'.
  bool _listsAgain(DateTime now, List<String> transcripts) => switch (_listed) {
    null => true,
    (:final at, transcripts: final then) =>
      now.isBefore(at) ||
          now.difference(at) >= listedEvery ||
          now.day != at.day ||
          !then.containsAll(transcripts),
  };

  /// The most recently written of the rollouts at [paths]; null for none there.
  /// A packed one by its own file, unopened: how long it is unpacked only its
  /// start tells.
  static Future<_Rollout?> _newestOf(Iterable<String> paths) async {
    _Rollout? newest;
    for (final path in paths) {
      final file = await fileHolding(path);
      final stat = await file.stat();
      if (stat.type != FileSystemEntityType.file) continue;
      newest = _newerOf(
        newest,
        (path: path, stat: stat, packed: file.path != path),
      );
    }
    return newest;
  }

  /// The one written later, [a] where both were at once.
  static _Rollout? _newerOf(_Rollout? a, _Rollout? b) =>
      a == null || (b != null && b.stat.modified.isAfter(a.stat.modified))
      ? b
      : a;

  /// The rollouts of the newest week of day folders (`sessions/YYYY/MM/DD/`)
  /// under [root], by their paths: a session keeps writing to the folder of
  /// the day it started.
  static Future<List<String>> _rollouts(Directory root) async {
    if (!await root.exists()) return const [];
    Future<List<Directory>> folders(Directory parent) async =>
        (await parent.list().where((entry) => entry is Directory).toList())
            .cast<Directory>()
          ..sort((a, b) => b.path.compareTo(a.path));
    final days = <Directory>[];
    years:
    for (final year in await folders(root)) {
      for (final month in await folders(year)) {
        for (final day in await folders(month)) {
          days.add(day);
          if (days.length == 7) break years;
        }
      }
    }
    return [
      for (final day in days)
        await for (final entry in day.list())
          if (entry is File) ?transcriptNamed(entry.path),
    ];
  }

  /// The windows of [file]'s newest `token_count` that carries them among
  /// its whole lines from [from] to [to], each byte read once, as the
  /// caller's bound holds them; null for none.
  static Future<UsageReading?> _newestReading(
    File file,
    int from,
    int to,
  ) async {
    final raf = await file.open();
    try {
      await raf.setPosition(from);
      final bytes = await raf.read(to - from);
      UsageReading? newest;
      for (final text in linesIn(bytes, 0, bytes.length)) {
        if (!text.contains('"rate_limits"')) continue;
        newest = CodexUsage.ofRollout(jsonObject(text)) ?? newest;
      }
      return newest;
    } finally {
      await raf.close();
    }
  }

  /// The windows of [file]'s last `token_count` that carries them, read
  /// back from [end], where its whole lines end, as much of it as [budget]
  /// leaves.
  static Future<UsageReading?> _lastReading(
    File file,
    int end,
    ReadBudget budget,
  ) async {
    final raf = await file.open();
    try {
      await for (final (offset: _, :text) in linesBefore(
        raf,
        end,
        budget: budget,
      )) {
        if (text == null || !text.contains('"rate_limits"')) continue;
        final reading = CodexUsage.ofRollout(jsonObject(text));
        if (reading != null) return reading;
      }
      return null;
    } finally {
      await raf.close();
    }
  }
}

/// Codex's account, read through its app server (S145; machine.md,
/// Providers): it answers `account/rateLimits/read` with its windows and
/// how many resets the account holds, and
/// `account/rateLimitResetCredit/consume` uses one of them. It is sent no
/// thread call, so it takes no session of the owner's.
final class CodexAccount extends AccountPart {
  const CodexAccount();

  /// Codex's flags for an account's read: its app server, on its input and
  /// output, checking for no update, as Codex's agents launch, and with no
  /// plugins: with them, each start syncs Codex's remote plugins and
  /// leaves a folder in `~/.codex/.tmp` that nothing removes (S145,
  /// measured: one a read, none without).
  static const readFlags = [
    'app-server',
    '-c',
    'check_for_update_on_startup=false',
    '-c',
    'features.plugins=false',
    '-c',
    'features.remote_plugin=false',
  ];

  @override
  List<String> get flags => readFlags;

  /// A window of another length than its week's and its five hours', as
  /// a plan's month ([CodexUsage.ofAccount] reads it as of no kind): used
  /// up, Codex's account takes no turn until it resets, as its week and
  /// its five hours hold it by their own rule (S640's round 1; agents.md,
  /// Auto resume: a usage limit is tried at its window's reset).
  @override
  bool holdsAllOut(UsageWindow window) =>
      window.kind == UsageWindowKind.unknown;

  /// Its login's status (S384; other-agents.md, Version, log in): `codex
  /// login status`, which starts no session and asks no service, as
  /// Codex 0.169 answers on its error output: "Logged in using ChatGPT",
  /// or an API key's line, and ends with 0; "Not logged in", and ends with
  /// 1 (S384's probe). It reads the login Codex keeps, never whether its
  /// service still takes it, and tells no time it runs out: a stop on a
  /// login it reads in relaunches its chat once (AutoResume).
  @override
  List<String> get loginFlags => const ['login', 'status'];

  /// Its exit code and its last words tell it: 0 is in, whatever its
  /// words, which an API key's name in part and are never kept or logged;
  /// 1 with "Not logged in" is out.
  ///
  /// Throws [AccountException] for any other end, with its words.
  @override
  Future<LoginStatus> loginStatus(AccountTalk talk) async {
    final (:code, :error) = await talk.ended();
    if (code == 0) return const LoginStatus(loggedIn: true);
    if (code == 1 && error == 'Not logged in') {
      return const LoginStatus(loggedIn: false);
    }
    throw AccountException(
      'Codex\'s login status ended with $code: ${error ?? 'no words'}',
    );
  }

  /// The account its login is signed in as (S572), as its app server's
  /// `account/read` names it: a ChatGPT login's by its email, an API
  /// key's in and by none, and out for no account.
  @override
  AccountName get signedInAs => (talk) async {
    await initialize(talk);
    final read = await talk.call('account/read', const {});
    return switch (read['account']) {
      {'type': 'chatgpt', 'email': final String email} when email.isNotEmpty =>
        LoginStatus(loggedIn: true, account: email),
      {'type': String _} => const LoginStatus(loggedIn: true),
      _ => const LoginStatus(loggedIn: false),
    };
  };

  /// Its windows and resets, as of when its app server answered.
  @override
  AccountRead readOf(DateTime Function() now) => (talk) async {
    await initialize(talk);
    return _read(talk, now);
  };

  /// Reset now: has Codex use one of its account's resets, when it holds
  /// one, then reads the account again. Returns what it came to and the
  /// account as last read: before the reset when it held none, after it
  /// otherwise; null when that read held nothing or failed.
  ///
  /// Throws [AccountException] when a call fails.
  @override
  AccountReset get resets => _reset;

  static Future<(UsageReset, UsageReading?)> _reset(
    AccountTalk talk,
    DateTime Function() now,
    void Function(String message) log,
  ) async {
    await initialize(talk);
    final before = await _read(talk, now);
    if ((before?.resetsLeft ?? 0) <= 0) return (UsageReset.noneLeft, before);
    final consumed = await talk.call('account/rateLimitResetCredit/consume', {
      'idempotencyKey': _uuid(),
    });
    final outcome = switch (consumed['outcome']) {
      'reset' || 'alreadyRedeemed' => UsageReset.reset,
      'noCredit' => UsageReset.noneLeft,
      'nothingToReset' => UsageReset.nothingToReset,
      final other => throw AccountException('Codex\'s reset came to $other'),
    };
    // A read again that fails leaves the reset done, its reading to the
    // next read.
    UsageReading? after;
    try {
      after = await _read(talk, now);
    } on AccountException catch (error) {
      log('Codex\'s account after its reset: ${error.message}');
    }
    return (outcome, after);
  }

  /// Introduces Ruddr to Codex's app server on [talk], as each talk with it
  /// begins.
  static Future<void> initialize(AccountTalk talk) async {
    await talk.call('initialize', {
      'clientInfo': {'name': 'ruddr', 'title': 'Ruddr', 'version': '1'},
    });
    talk.tell('initialized');
  }

  static Future<UsageReading?> _read(
    AccountTalk talk,
    DateTime Function() now,
  ) async {
    final at = now().toUtc();
    // With its resets' details, for when the first expires (S363), which
    // Codex looks up apart and its own background reads skip.
    final read = await talk.call('account/rateLimits/read', {
      'excludeResetCreditDetails': false,
    });
    return CodexUsage.ofAccount(read, at);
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
