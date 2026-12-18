import '../generated/protocol.dart';
import '../machine/provider_accounts.dart';
import '../machine/usage_reading.dart';
import '../transcripts/adapter.dart' show stringOf;

/// Grok's account (S318; other-agents.md, Usage, read alike; probed on
/// 2.0.9, and on 2.0.15 by S414): `grok usage --json`, which reads your
/// plan's usage limit through Grok's background service, starts no session
/// and spends no tokens. It prints one JSON object over its lines: its
/// `status`, `ok`, its `plan`, its `period`, the share of it used,
/// `usedPercent`, and when it resets, `resetsAt`.
///
/// Its period is one window, of the length it names: `weekly` a week, as
/// Grok's account has answered since Dec 8, 2026, whichever version asks
/// (S414's probe of 2.0.9 and 2.0.15), read as any account's week
/// (UsageReading.lengthNamed); `monthly`, as S318 probed it, a window of
/// no name and no kind of its own, its length the month before its reset,
/// as the panel names a window of 28 to 31 days a month. A logged-out Grok
/// answers nothing: it says why on its error output, "Error: Not signed
/// in…", and ends with 1, which fails the read with its words
/// (AccountTalk); so does an answer of another status or period.
///
/// Its login's status, `grok whoami --format json`, which starts no
/// session either: one JSON object over its lines, its `isAuthenticated`
/// true or false, ending with 0 either way (S318 round 1's probe), and no
/// time its login runs out; the account it names, by the email of its
/// `userInfo` (S411's probe of 2.0.21), which names a subscription signed
/// in from Ruddr.
///
/// Its usage names its plan, its tier on Grok's pricing (S411's probe:
/// `plan`, as Premium), which its window carries ([UsageWindow.plan]).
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
      return LoginStatus(
        loggedIn: authenticated,
        account: switch (answer['userInfo']) {
          {'email': final String email}
              when authenticated && email.isNotEmpty =>
            email,
          _ => null,
        },
      );
    }
    throw const AccountException(
      'Grok\'s whoami answered in a form Ruddr doesn\'t read',
    );
  }

  /// Its one window, its week or its month: used up, its subscription has
  /// no room until it resets (S319).
  @override
  bool holdsAllOut(UsageWindow window) => true;

  /// Its month, which has no kind of its own (S319); its week is named by
  /// its kind (S414).
  @override
  RoomWindow get roomWindow => RoomWindow.month;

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

  /// The window [answer], its usage's answer, gives at [at]: its period's,
  /// by the share of it used, resetting at its `resetsAt`; a week's kind
  /// and length for `weekly` (UsageReading.lengthNamed), and for
  /// `monthly` no kind of its own, its length the month before its reset;
  /// null for another period, one another account names as `5h` too
  /// (S414 round 1), or no share or reset. It carries the plan the answer
  /// names, its tier (S411), as Grok names it.
  static UsageReading? usageOf(Object? answer, DateTime at) {
    if (answer case {
      'period': final String period,
      'usedPercent': final num used,
      'resetsAt': final String resets,
    }) {
      final reset = DateTime.tryParse(resets)?.toUtc();
      if (reset == null) return null;
      final length = switch (period) {
        'weekly' => UsageReading.lengthNamed(period),
        'monthly' => (
          UsageWindowKind.unknown,
          reset.difference(monthBefore(reset)).inMinutes,
        ),
        _ => null,
      };
      if (length == null) return null;
      final (kind, minutes) = length;
      return UsageReading(at, [
        UsageWindow(
          vendor: AgentKind.grok,
          kind: kind,
          usedPercent: used.toDouble(),
          resetsAt: reset,
          minutes: minutes,
          readAt: at,
          plan: switch (answer['plan']) {
            final String plan when plan.isNotEmpty => plan,
            _ => null,
          },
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
