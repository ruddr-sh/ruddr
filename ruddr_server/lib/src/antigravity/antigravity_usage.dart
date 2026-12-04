import '../generated/protocol.dart';
import '../machine/provider_accounts.dart';
import '../machine/usage_reading.dart';
import '../transcripts/adapter.dart' show stringOf;

/// Antigravity's account (S259; other-agents.md, Usage, read alike): its
/// `usage` subcommand, `agy usage --output-format json`, which agy 1.5.22
/// added to read the account's quota without starting a conversation, in
/// place of its `/usage` command run headless, `agy -p /usage` (L317). It
/// answers one line, as `/usage` did, its command's data by model group:
/// each group's buckets, each a window, `weekly` or `5h`, by the share of
/// it that's left and when it resets, a window not started yet resetting
/// at the epoch.
///
/// Each bucket reads as a window of its length's kind, a week or five
/// hours, named by its group's name, so the models that share it read
/// together ("Gemini Models", "Claude and GPT models"); a bucket of another
/// length reads as none. A logged-out agy answers nothing: it says why on
/// its error output, "Please sign in to view account usage", and ends with
/// 1, which fails the read with its words (AccountTalk).
final class AntigravityAccount extends AccountPart {
  const AntigravityAccount();

  @override
  List<String> get flags => const ['usage', '--output-format', 'json'];

  @override
  AccountRead readOf(DateTime Function() now) => (talk) async {
    final answer = await talk.next(
      (message) =>
          message.containsKey('command') || message.containsKey('status'),
    );
    if (answer['status'] case final String status when status != 'SUCCESS') {
      throw AccountException(
        stringOf(answer['error']) ?? 'its usage ended $status',
      );
    }
    return usageOf(answer['command'], now().toUtc());
  };

  /// The windows [command], its `usage` command's answer, gives at [at];
  /// null when it holds none.
  static UsageReading? usageOf(Object? command, DateTime at) {
    if (command case {
      'name': 'usage',
      'data': {'groups': final List groups},
    }) {
      final windows = [
        for (final group in groups)
          if (group case {
            'name': final String name,
            'buckets': final List buckets,
          })
            for (final bucket in buckets) ?_windowOf(name, bucket, at),
      ];
      return windows.isEmpty ? null : UsageReading(at, windows);
    }
    return null;
  }

  /// The window of group [group]'s [bucket], read at [at]: its kind and
  /// length by its `window`, the share used what's left of it taken from
  /// the whole; null for a length it doesn't name, or no share.
  static UsageWindow? _windowOf(String group, Object? bucket, DateTime at) {
    if (bucket case {
      'window': final String window,
      'remaining_fraction': final num left,
    }) {
      final (kind, minutes) = switch (window) {
        '5h' => (UsageWindowKind.fiveHours, 300),
        'weekly' => (UsageWindowKind.week, 10080),
        _ => (null, null),
      };
      if (kind == null) return null;
      return UsageWindow(
        vendor: AgentKind.antigravity,
        kind: kind,
        name: group,
        usedPercent: (1 - left.toDouble()) * 100,
        resetsAt: _resetOf(bucket['reset_time']),
        minutes: minutes,
        readAt: at,
      );
    }
    return null;
  }

  /// [value], a bucket's reset, as a time; null for none, and for the
  /// epoch, a window not started yet.
  static DateTime? _resetOf(Object? value) {
    final at = switch (value) {
      final String text => DateTime.tryParse(text)?.toUtc(),
      _ => null,
    };
    return at == null || at.millisecondsSinceEpoch == 0 ? null : at;
  }
}
