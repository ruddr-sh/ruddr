import '../generated/protocol.dart';
import '../transcripts/adapter.dart' show jsonObject;

/// A vendor's windows as one of its sources gave them, read at [at] (SPEC
/// §23; S145): Claude's status line's label or its account, Codex's
/// rollout or its account. Each window has its length ([UsageWindow.minutes]).
final class UsageReading {
  const UsageReading(this.at, this.windows, {this.resetsLeft});

  final DateTime at;
  final List<UsageWindow> windows;

  /// How many resets Codex's account holds; null for any other source.
  final int? resetsLeft;

  /// The five hours' length, in minutes.
  static const fiveHours = 300;

  /// A week's length, in minutes: Claude's week and each model's own
  /// window, which Claude's account files under `weekly`.
  static const week = 10080;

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

  /// Claude's windows from its status line's label: `{at, five_hour,
  /// seven_day, model_scoped}`, `at` and the resets in epoch seconds, a
  /// model's reset as a date. Null for none.
  static UsageReading? ofClaudeLabel(String? label) {
    if (label == null) return null;
    final json = jsonObject(label);
    final at = epoch(json?['at']);
    if (json == null || at == null) return null;
    UsageWindow? window(Object? value, UsageWindowKind kind, int minutes) {
      if (value is! Map) return null;
      final used = value['used_percentage'];
      if (used is! num) return null;
      return UsageWindow(
        vendor: AgentKind.claude,
        kind: kind,
        usedPercent: used.toDouble(),
        resetsAt: epoch(value['resets_at']),
        minutes: minutes,
        readAt: at,
      );
    }

    final windows = [
      ?window(json['five_hour'], UsageWindowKind.fiveHours, fiveHours),
      ?window(json['seven_day'], UsageWindowKind.week, week),
      ..._claudeModels(json['model_scoped'], at),
    ];
    return windows.isEmpty ? null : UsageReading(at, windows);
  }

  /// Claude's windows from its account, read at [at]: the `rate_limits` of
  /// its answer to `get_usage`, `five_hour` and `seven_day` with their
  /// `utilization` and `resets_at` as a date, and `model_scoped`, each
  /// model's own week. Null for an answer that holds none, as for an
  /// account with no plan's limits.
  static UsageReading? ofClaudeAccount(
    Map<String, Object?> usage,
    DateTime at,
  ) {
    final limits = usage['rate_limits'];
    if (limits is! Map) return null;
    UsageWindow? window(Object? value, UsageWindowKind kind, int minutes) {
      if (value is! Map) return null;
      final used = value['utilization'];
      if (used is! num) return null;
      return UsageWindow(
        vendor: AgentKind.claude,
        kind: kind,
        usedPercent: used.toDouble(),
        resetsAt: date(value['resets_at']),
        minutes: minutes,
        readAt: at,
      );
    }

    final windows = [
      ?window(limits['five_hour'], UsageWindowKind.fiveHours, fiveHours),
      ?window(limits['seven_day'], UsageWindowKind.week, week),
      ..._claudeModels(limits['model_scoped'], at),
    ];
    return windows.isEmpty ? null : UsageReading(at, windows);
  }

  /// Each model's own week in [models], `model_scoped`'s list of
  /// `{display_name, utilization, resets_at}`.
  static List<UsageWindow> _claudeModels(Object? models, DateTime at) => [
    for (final model in switch (models) {
      final List<Object?> models => models,
      _ => const <Object?>[],
    })
      if (model case {
        'display_name': final String name,
        'utilization': final num used,
      })
        UsageWindow(
          vendor: AgentKind.claude,
          kind: UsageWindowKind.model,
          name: name,
          usedPercent: used.toDouble(),
          resetsAt: date(model['resets_at']),
          minutes: week,
          readAt: at,
        ),
  ];

  /// Codex's windows from a rollout's `event_msg/token_count` line:
  /// `rate_limits.primary`, and `secondary` when there is one, each with
  /// `used_percent`, `window_minutes` and `resets_at` in epoch seconds.
  /// Null for any other line, or one without them.
  static UsageReading? ofCodexRollout(Map<String, Object?>? line) {
    final payload = line?['payload'];
    if (line?['type'] != 'event_msg' ||
        payload is! Map ||
        payload['type'] != 'token_count') {
      return null;
    }
    final limits = payload['rate_limits'];
    final at = date(line?['timestamp']);
    if (limits is! Map || at == null) return null;
    final windows = [
      ?_codexWindow(
        limits['primary'],
        at,
        used: 'used_percent',
        minutes: 'window_minutes',
        resets: 'resets_at',
      ),
      ?_codexWindow(
        limits['secondary'],
        at,
        used: 'used_percent',
        minutes: 'window_minutes',
        resets: 'resets_at',
      ),
    ];
    return windows.isEmpty ? null : UsageReading(at, windows);
  }

  /// Claude's windows from a turn's [events], its `rate_limit_event`s, read
  /// at [at] (L222): each `rate_limit_info.unifiedWindows`' `five_hour` and
  /// `seven_day`, with their `utilization`, a share of 1 used, and
  /// `resetsAt` in epoch seconds, the later event's where two give one.
  /// Null when none gives either.
  static UsageReading? ofClaudeTurn(
    List<Map<String, Object?>> events,
    DateTime at,
  ) {
    final latest = <String, Map<Object?, Object?>>{};
    for (final event in events) {
      if (event case {
        'type': 'rate_limit_event',
        'rate_limit_info': {'unifiedWindows': final Map windows},
      }) {
        for (final key in const ['five_hour', 'seven_day']) {
          if (windows[key] case final Map window) latest[key] = window;
        }
      }
    }
    UsageWindow? window(String key, UsageWindowKind kind, int minutes) {
      final used = latest[key]?['utilization'];
      if (used is! num) return null;
      return UsageWindow(
        vendor: AgentKind.claude,
        kind: kind,
        // A share of 1, in percent to the hundredth: 0.64 reads 64, never
        // 64.00000000000001.
        usedPercent: (used * 10000).round() / 100,
        resetsAt: epoch(latest[key]?['resetsAt']),
        minutes: minutes,
        readAt: at,
      );
    }

    final windows = [
      ?window('five_hour', UsageWindowKind.fiveHours, fiveHours),
      ?window('seven_day', UsageWindowKind.week, week),
    ];
    return windows.isEmpty ? null : UsageReading(at, windows);
  }

  /// Codex's windows from its account, read at [at]: the answer to its app
  /// server's `account/rateLimits/read`, `rateLimits.primary` and
  /// `secondary` with their `usedPercent`, `windowDurationMins` and
  /// `resetsAt` in epoch seconds, and `rateLimitResetCredits`'
  /// `availableCount`. Null for an answer that holds neither.
  static UsageReading? ofCodexAccount(Map<String, Object?> read, DateTime at) {
    final limits = read['rateLimits'];
    final windows = limits is! Map
        ? const <UsageWindow>[]
        : [
            ?_codexWindow(
              limits['primary'],
              at,
              used: 'usedPercent',
              minutes: 'windowDurationMins',
              resets: 'resetsAt',
            ),
            ?_codexWindow(
              limits['secondary'],
              at,
              used: 'usedPercent',
              minutes: 'windowDurationMins',
              resets: 'resetsAt',
            ),
          ];
    final resets = switch (read['rateLimitResetCredits']) {
      {'availableCount': final int count} => count,
      _ => null,
    };
    if (windows.isEmpty && resets == null) return null;
    return UsageReading(at, windows, resetsLeft: resets);
  }

  /// One of Codex's windows in [value], its fields named [used], [minutes]
  /// and [resets]: the five hours or the week by its length, else unknown.
  static UsageWindow? _codexWindow(
    Object? value,
    DateTime at, {
    required String used,
    required String minutes,
    required String resets,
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
        fiveHours => UsageWindowKind.fiveHours,
        week => UsageWindowKind.week,
        _ => UsageWindowKind.unknown,
      },
      usedPercent: share.toDouble(),
      resetsAt: epoch(value[resets]),
      minutes: length,
      readAt: at,
    );
  }

  /// [seconds] since the epoch, as a time; null for no number.
  static DateTime? epoch(Object? seconds) => seconds is num
      ? DateTime.fromMillisecondsSinceEpoch(
          (seconds * 1000).round(),
          isUtc: true,
        )
      : null;

  /// [value] as a time: a date's text, or seconds since the epoch.
  static DateTime? date(Object? value) => switch (value) {
    final String text => DateTime.tryParse(text)?.toUtc(),
    final num seconds => epoch(seconds),
    _ => null,
  };
}
