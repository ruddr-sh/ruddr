import 'package:ruddr_server/src/generated/protocol.dart';
import 'package:ruddr_server/src/machine/provider_accounts.dart';
import 'package:ruddr_server/src/machine/usage_reading.dart';

/// Each vendor's account as a scenario gives it (S179): its reading as the
/// server finished it, its windows and resets, with no program run and no
/// reader. A test's input above the protocol, which the contract's usage
/// check pins once, on each agent's recorded kit (test/contract): any
/// windows a scenario needs, as near out or at a pace, where a recording
/// holds the one set its live run saw.
final class GivenAccounts implements AccountReads {
  GivenAccounts({
    this.claude,
    this.codex,
    this.codexResets,
    this.codexResetExpiresAt,
    this.grok,
    this.antigravity,
    this.at,
  });

  /// Claude's windows; null for none.
  List<UsageWindow>? claude;

  /// Codex's windows; null for none.
  List<UsageWindow>? codex;

  /// Grok's windows on its own login, Main's (S319); null for none.
  List<UsageWindow>? grok;

  /// Antigravity's windows; null for none.
  List<UsageWindow>? antigravity;

  /// How many resets Codex's account holds; null when it doesn't say.
  int? codexResets;

  /// When the first of Codex's resets expires (S363); null when none does,
  /// or its account gave only their count.
  DateTime? codexResetExpiresAt;

  /// When each account is read; the clock's now unless given.
  final DateTime Function()? at;

  /// The vendors whose account was read, in order.
  final reads = <AgentKind>[];

  @override
  Future<UsageReading?> read(AgentKind vendor) async {
    reads.add(vendor);
    final now = (at?.call() ?? DateTime.now()).toUtc();
    // Each vendor its own, any other none, as no account read gives one
    // vendor's windows for another.
    final (windows, resets) = switch (vendor) {
      AgentKind.claude => (claude, null),
      AgentKind.codex => (codex, codexResets),
      AgentKind.grok => (grok, null),
      AgentKind.antigravity => (antigravity, null),
      _ => (null, null),
    };
    if (windows == null && resets == null) return null;
    return UsageReading(
      now,
      [
        for (final window in windows ?? const <UsageWindow>[])
          window.copyWith(vendor: vendor, readAt: now),
      ],
      resetsLeft: resets,
      firstResetExpiresAt: vendor == AgentKind.codex
          ? codexResetExpiresAt
          : null,
    );
  }

  /// Each login file's windows (S319), by its path; none for one not
  /// given.
  final logins = <String, List<UsageWindow>>{};

  /// The login files read, in order.
  final loginReads = <String>[];

  @override
  Future<UsageReading?> readLogin(AgentKind vendor, String file) async {
    loginReads.add(file);
    final windows = logins[file];
    if (windows == null) return null;
    final now = (at?.call() ?? DateTime.now()).toUtc();
    return UsageReading(now, [
      for (final window in windows)
        window.copyWith(vendor: vendor, readAt: now),
    ]);
  }

  /// A reset spends one of a real account's, which no live run records:
  /// the fake Codex app server stands for it (fake_accounts.dart).
  @override
  Future<(UsageReset, UsageReading?)> reset(AgentKind vendor) =>
      throw UnsupportedError('a reset is the fake app server\'s');

  @override
  Future<void> close() async {}
}

/// A vendor's five hours, as the server reads it: [used]% used, resetting
/// at [resetsAt].
UsageWindow fiveHoursWindow({
  required double used,
  required DateTime resetsAt,
}) => UsageWindow(
  kind: UsageWindowKind.fiveHours,
  usedPercent: used,
  resetsAt: resetsAt,
  minutes: UsageReading.fiveHours,
);

/// A vendor's week, as the server reads it: [used]% used, resetting at
/// [resetsAt].
UsageWindow weekWindow({required double used, required DateTime resetsAt}) =>
    UsageWindow(
      kind: UsageWindowKind.week,
      usedPercent: used,
      resetsAt: resetsAt,
      minutes: UsageReading.week,
    );

/// Grok's month, its one window, as the server reads it (S319;
/// GrokAccount): [used]% used, resetting at [resetsAt].
UsageWindow monthWindow({required double used, required DateTime resetsAt}) =>
    UsageWindow(
      kind: UsageWindowKind.unknown,
      usedPercent: used,
      resetsAt: resetsAt,
      minutes: const Duration(days: 30).inMinutes,
    );

/// Model [name]'s own week, as the server reads it: [used]% used,
/// resetting at [resetsAt].
UsageWindow modelWindow(
  String name, {
  required double used,
  required DateTime resetsAt,
}) => UsageWindow(
  kind: UsageWindowKind.model,
  name: name,
  usedPercent: used,
  resetsAt: resetsAt,
  minutes: UsageReading.week,
);
