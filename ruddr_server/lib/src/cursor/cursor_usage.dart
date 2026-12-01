import '../generated/protocol.dart';
import '../machine/provider_accounts.dart';
import '../machine/usage_reading.dart';
import 'cursor_reader.dart';

/// Cursor's account, read as your Cursor status line reads it (S187;
/// other-agents.md, Usage, read alike, p2 A): its dashboard endpoint,
/// asked by `cursor/usage.mjs` beside the server, on Cursor's own Node, as
/// its history's reader runs, with the login Cursor's CLI keeps. Its pools
/// are its billing period's: the auto models' and the named ones', each a
/// window of the period's length that resets as it ends. An answer whose
/// fields moved fails the read, which its row says until we follow (S285;
/// other-agents.md, Usage, read alike).
final class CursorAccount extends AccountPart {
  const CursorAccount();

  /// Its read runs no flags of Cursor's own: [commandOf] names the script.
  @override
  List<String> get flags => const [];

  /// The script, `cursor/usage.mjs` in [serverFolder], on the Node beside
  /// [program], Cursor's CLI as the machine finds it ([CursorReader.nodeOf]);
  /// none without that Node.
  @override
  List<String>? commandOf(String program, String serverFolder) =>
      switch (CursorReader.nodeOf(program)) {
        final node? => [
          node,
          '--no-warnings',
          '$serverFolder/cursor/usage.mjs',
        ],
        null => null,
      };

  @override
  AccountRead readOf(DateTime Function() now) => (talk) async {
    final answer = await talk.next(
      (message) => message.containsKey('usage') || message.containsKey('error'),
    );
    if (answer['error'] case final String why) throw AccountException(why);
    // An answer whose fields moved holds no period or no pool's use where
    // usageOf reads them.
    return usageOf(answer['usage'], now().toUtc()) ??
        (throw const AccountException(
          'Cursor\'s usage answered in a form Ruddr doesn\'t read',
        ));
  };

  /// The windows [usage], the endpoint's answer, gives at [at]: the auto
  /// models' pool, `Auto`, and the named models', `API`, each by the share
  /// of its period used, the period's length its window's, resetting at
  /// its end; null when it holds no period or no share.
  static UsageReading? usageOf(Object? usage, DateTime at) {
    if (usage is! Map) return null;
    final start = _timeOf(usage['billingCycleStart']);
    final end = _timeOf(usage['billingCycleEnd']);
    final plan = usage['planUsage'];
    if (start == null || end == null || !end.isAfter(start) || plan is! Map) {
      return null;
    }
    final minutes = end.difference(start).inMinutes;
    UsageWindow? pool(String name, Object? used) => used is num
        ? UsageWindow(
            vendor: AgentKind.cursor,
            kind: UsageWindowKind.model,
            name: name,
            usedPercent: used.toDouble(),
            resetsAt: end,
            minutes: minutes,
            readAt: at,
          )
        : null;
    final windows = [
      ?pool('Auto', plan['autoPercentUsed']),
      ?pool('API', plan['apiPercentUsed']),
    ];
    return windows.isEmpty ? null : UsageReading(at, windows);
  }

  /// [value], milliseconds since the epoch as the endpoint writes them, a
  /// number in text, as a time; null for none.
  static DateTime? _timeOf(Object? value) => switch (value) {
    final String text => switch (int.tryParse(text)) {
      final ms? => DateTime.fromMillisecondsSinceEpoch(ms, isUtc: true),
      null => DateTime.tryParse(text)?.toUtc(),
    },
    final num ms => DateTime.fromMillisecondsSinceEpoch(
      ms.round(),
      isUtc: true,
    ),
    _ => null,
  };
}
