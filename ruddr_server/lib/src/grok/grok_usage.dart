import '../generated/protocol.dart';
import '../machine/provider_accounts.dart';
import '../machine/usage_reading.dart';
import '../transcripts/adapter.dart' show stringOf;

/// Grok's account (S318; other-agents.md, Usage, read alike; probed on
/// 2.0.9): `grok usage --json`, which reads your plan's usage limit through
/// Grok's background service, starts no session and spends no tokens. It
/// prints one JSON object over its lines: its `status`, `ok`, its `plan`,
/// its `period`, `monthly`, the share of it used, `usedPercent`, and when
/// it resets, `resetsAt`.
///
/// Its period is one window, of no name and no kind of its own, its
/// length the month before its reset, as the panel names a window of 28
/// to 31 days a month. A logged-out Grok answers nothing: it says why on
/// its error output, "Error: Not signed in…", and ends with 1, which fails
/// the read with its words (AccountTalk); so does an answer of another
/// status or period.
///
/// Its login's status, `grok whoami --format json`, which starts no
/// session either: one JSON object over its lines, its `isAuthenticated`
/// true or false, ending with 0 either way (S318 round 1's probe), and no
/// time its login runs out; the account it names besides is never read.
final class GrokAccount extends AccountPart {
  const GrokAccount();

  @override
  List<String> get flags => const ['usage', '--json'];

  @override
  List<String> get loginFlags => const ['whoami', '--format', 'json'];

  @override
  Future<LoginStatus> loginStatus(AccountTalk talk) async {
    final answer = await talk.printedObject();
    if (answer == null) {
      throw const AccountException('Grok\'s whoami answered no JSON');
    }
    if (answer case {'isAuthenticated': final bool authenticated}) {
      return LoginStatus(loggedIn: authenticated);
    }
    throw const AccountException(
      'Grok\'s whoami answered in a form Ruddr doesn\'t read',
    );
  }

  /// Its month, its one window: used up, its subscription has no room
  /// until it resets (S319).
  @override
  bool holdsAllOut(UsageWindow window) => true;

  @override
  String get roomWindowName => 'month';

  @override
  AccountRead readOf(DateTime Function() now) => (talk) async {
    final answer = await talk.printedObject();
    if (answer == null) {
      throw const AccountException('Grok\'s usage answered no JSON');
    }
    if (answer case {'status': final Object? status} when status != 'ok') {
      throw AccountException('Grok\'s usage answered ${stringOf(status)}');
    }
    return usageOf(answer, now().toUtc()) ??
        (throw const AccountException(
          'Grok\'s usage answered in a form Ruddr doesn\'t read',
        ));
  };

  /// The window [answer], its usage's answer, gives at [at]: its month, by
  /// the share of it used, resetting at its `resetsAt`, its length the
  /// month before it; null for another period, or no share or reset.
  static UsageReading? usageOf(Object? answer, DateTime at) {
    if (answer case {
      'period': 'monthly',
      'usedPercent': final num used,
      'resetsAt': final String resets,
    }) {
      final reset = DateTime.tryParse(resets)?.toUtc();
      if (reset == null) return null;
      return UsageReading(at, [
        UsageWindow(
          vendor: AgentKind.grok,
          kind: UsageWindowKind.unknown,
          usedPercent: used.toDouble(),
          resetsAt: reset,
          minutes: reset.difference(monthBefore(reset)).inMinutes,
          readAt: at,
        ),
      ]);
    }
    return null;
  }

  /// The time a month before [reset]: its day of the month before, or that
  /// month's last day where it has no such day.
  static DateTime monthBefore(DateTime reset) {
    final lastDay = DateTime.utc(reset.year, reset.month, 0).day;
    return DateTime.utc(
      reset.year,
      reset.month - 1,
      reset.day > lastDay ? lastDay : reset.day,
      reset.hour,
      reset.minute,
      reset.second,
    );
  }
}
