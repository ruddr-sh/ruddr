import '../generated/protocol.dart';

/// A vendor's windows as one of its sources gave them, read at [at] (SPEC
/// §23; S145), as its program reads them (S180, part 8): Claude's status
/// line's label or its account (ClaudeUsage), Codex's rollout or its
/// account (CodexUsage). Each window has its length ([UsageWindow.minutes]).
final class UsageReading {
  const UsageReading(
    this.at,
    this.windows, {
    this.resetsLeft,
    this.firstResetExpiresAt,
    this._resetsReadAt,
  });

  final DateTime at;
  final List<UsageWindow> windows;

  /// How many resets its account holds, as Codex's read says
  /// (AgentCan.resets); null for any other source.
  final int? resetsLeft;

  /// When the first of its account's resets expires, as Codex's read says
  /// (S363): the soonest of those it holds; null when none expires, when
  /// its account gave only their count, or for any other source.
  final DateTime? firstResetExpiresAt;

  final DateTime? _resetsReadAt;

  /// When its account told its resets: [at] for its account's own
  /// reading; apart from it for a Main reading as kept, whose windows may
  /// come from an older source, as a resumed chat's rollout (S381).
  DateTime get resetsReadAt => _resetsReadAt ?? at;

  /// The five hours' length, in minutes.
  static const fiveHours = 300;

  /// A week's length, in minutes: Claude's week and each model's own
  /// window, which Claude's account files under `weekly`.
  static const week = 10080;

  /// The kind and length of a window its account names by [word] (S259,
  /// S414): `5h`, the five hours, and `weekly`, a week, as Antigravity
  /// names each bucket's `window` and Grok its usage's `period`; null for
  /// a word of no length read here.
  static (UsageWindowKind, int)? lengthNamed(String word) => switch (word) {
    '5h' => (UsageWindowKind.fiveHours, fiveHours),
    'weekly' => (UsageWindowKind.week, week),
    _ => null,
  };

  /// The windows [readings] give together, as of the newest of them that
  /// has any: its windows, with each model's own window from the newest
  /// that has those, since only Claude's account reads them now and its
  /// status line reads the rest more often. Null when none has windows.
  static UsageReading? merged(List<UsageReading?> readings) {
    final known = [
      for (final reading in readings)
        if (reading != null && reading.windows.isNotEmpty) reading,
    ];
    if (known.isEmpty) return null;
    UsageReading newestOf(Iterable<UsageReading> some) =>
        some.reduce((kept, next) => next.at.isAfter(kept.at) ? next : kept);
    bool ofModel(UsageWindow window) => window.kind == UsageWindowKind.model;
    final newest = newestOf(known);
    final withModels = known.where((reading) => reading.windows.any(ofModel));
    final models = withModels.isEmpty ? null : newestOf(withModels);
    return UsageReading(newest.at, [
      ...newest.windows.where((window) => !ofModel(window)),
      ...?models?.windows.where(ofModel),
    ]);
  }

  /// [seconds] since the epoch, as a time; null for no number, and for
  /// one past what a time holds, 100,000,000 days either side of the
  /// epoch, as a made-up expiry far off would be (S363).
  static DateTime? epoch(Object? seconds) {
    if (seconds is! num) return null;
    final milliseconds = seconds * 1000;
    if (!milliseconds.isFinite || milliseconds.abs() > _farthest) return null;
    return DateTime.fromMillisecondsSinceEpoch(
      milliseconds.round(),
      isUtc: true,
    );
  }

  /// The farthest a time goes from the epoch, in milliseconds.
  static const _farthest = 8640000000000000;

  /// [value] as a time: a date's text, or seconds since the epoch.
  static DateTime? date(Object? value) => switch (value) {
    final String text => DateTime.tryParse(text)?.toUtc(),
    final num seconds => epoch(seconds),
    _ => null,
  };
}

/// A status line's reading of one of Claude's subscriptions other than
/// Main (S222; MachineService.subscriptionReads): the subscription, the
/// chat whose terminal labelled it, none for a terminal that names none,
/// as a read with no message's (S223), and the [reading], which it keeps
/// now.
typedef SubscriptionRead = ({
  int subscriptionId,
  int? chatId,
  UsageReading reading,
});

/// What reads an agent's windows from its sessions' files (S194; S180,
/// part 8; AgentProgram.usageFilesIn), as Codex's newest rollout's.
abstract interface class UsageFiles {
  /// Its windows as the newest of its files says them now, with
  /// [transcripts], the app's own agents' of it, looked at too; null when
  /// nothing new was read.
  Future<UsageReading?> read(List<String> transcripts);
}
