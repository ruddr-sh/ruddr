import 'dart:convert';

import '../agents/agent_program.dart';

/// How Claude Code deletes its transcripts (SPEC §9.1): at its first start
/// after a file's last write plus `cleanupPeriodDays`, read from
/// `~/.claude/settings.json` under the server's home, 30 days when it's
/// not set or can't be read.
final class ClaudeHistory implements HistoryRule {
  const ClaudeHistory();

  /// Claude's `cleanupPeriodDays` when `~/.claude/settings.json` doesn't
  /// set it, or can't be read (SPEC §9.1).
  static const defaultPeriod = Duration(days: 30);

  /// The longest period counted, in days, about 270 years. A longer one
  /// would take a date past what [DateTime] holds, and the chat's notice
  /// shows only 15 days before its date (§9.1), so a longer period counts
  /// as this one.
  static const maxDays = 100000;

  /// `$home/.claude/settings.json`.
  @override
  String? settingsIn(String? home) => switch (home) {
    null => null,
    final home when home.endsWith('/') => '$home.claude/settings.json',
    final home => '$home/.claude/settings.json',
  };

  @override
  Duration get kept => defaultPeriod;

  /// `cleanupPeriodDays` from [text], else the default.
  @override
  Duration periodIn(
    String text,
    String path,
    void Function(String message) log,
  ) {
    final Object? json;
    try {
      json = jsonDecode(text);
    } on FormatException {
      log('$path is not JSON; Claude keeps its transcripts 30 days');
      return defaultPeriod;
    }
    if (json is! Map || !json.containsKey('cleanupPeriodDays')) {
      return defaultPeriod;
    }
    final days = json['cleanupPeriodDays'];
    if (days is! num || days < 0) {
      log(
        'cleanupPeriodDays in $path is not a number of days; '
        'Claude keeps its transcripts 30 days',
      );
      return defaultPeriod;
    }
    // Capped at maxDays: a longer period would take the date past what
    // DateTime holds, and from that far out no notice ever shows.
    return Duration(
      milliseconds: (days.clamp(0, maxDays) * Duration.millisecondsPerDay)
          .round(),
    );
  }
}
