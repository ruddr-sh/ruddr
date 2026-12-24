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
///
/// Its login's status is that same read (S384; other-agents.md, Version,
/// log in): agy has no command of its own that tells it (`agy --help`,
/// 1.5.26), and its `usage` asks the account, so its answer says the login
/// works now; it tells no time the login runs out.
final class AntigravityAccount extends AccountPart {
  const AntigravityAccount();

  @override
  List<String> get flags => const ['usage', '--output-format', 'json'];

  @override
  List<String> get loginFlags => flags;

  /// In for its answer's `SUCCESS`, ending with 0; out for "Please sign in
  /// to view account usage" as it ends otherwise.
  ///
  /// Throws [AccountException] for any other answer or end, with its
  /// words.
  @override
  Future<LoginStatus> loginStatus(AccountTalk talk) async {
    final answer = await talk.printedObject(anyEnd: true);
    final (:code, :error) = await talk.ended();
    if (code == 0 && answer?['status'] == 'SUCCESS') {
      return const LoginStatus(loggedIn: true);
    }
    if (code != 0 && (error?.contains(_signIn) ?? false)) {
      return const LoginStatus(loggedIn: false);
    }
    throw AccountException(
      'Antigravity\'s usage ended with $code: '
      '${error ?? stringOf(answer?['error']) ?? 'no words'}',
    );
  }

  /// What a logged-out agy says on its error output as its `usage` ends.
  static const _signIn = 'Please sign in to view account usage';

  /// `agy login --status` (S580's probe), which asks no account: it ends
  /// with 0 signed in, and with 1 signed out.
  @override
  List<String> get signedInFlags => const ['login', '--status'];

  /// In as its status ends with 0; out as it ends with 1 saying "not
  /// signed in" on its error output (S580's probe: "Error: not signed in;
  /// run 'agy login' to sign in").
  ///
  /// Throws [AccountException] for any other end, with its words.
  @override
  Future<bool> signedIn(AccountTalk talk) async {
    final (:code, :error) = await talk.ended();
    if (code == 0) return true;
    if (code == 1 && (error?.contains(_signedOut) ?? false)) return false;
    throw AccountException(
      'Antigravity\'s login status ended with $code: ${error ?? 'no words'}',
    );
  }

  /// What a signed-out agy says on its error output as its status ends.
  static const _signedOut = 'not signed in';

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
  /// length by its `window` (UsageReading.lengthNamed), the share used
  /// what's left of it taken from the whole; null for a length it doesn't
  /// name, or no share.
  static UsageWindow? _windowOf(String group, Object? bucket, DateTime at) {
    if (bucket case {
      'window': final String window,
      'remaining_fraction': final num left,
    }) {
      final length = UsageReading.lengthNamed(window);
      if (length == null) return null;
      final (kind, minutes) = length;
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
