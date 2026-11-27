import '../generated/protocol.dart';
import '../machine/provider_accounts.dart';
import '../machine/usage_reading.dart';
import '../transcripts/adapter.dart' show jsonObject;

/// Claude's windows (SPEC §23; S145; other-agents.md, part 8), from its
/// status line's label, its account and a turn's events, each read at its
/// time; each window has its length ([UsageWindow.minutes]).
abstract final class ClaudeUsage {
  /// Claude's windows from its status line's label: `{at, five_hour,
  /// seven_day, model_scoped}`, `at` and the resets in epoch seconds, a
  /// model's reset as a date. Null for none.
  static UsageReading? ofLabel(String? label) {
    if (label == null) return null;
    final json = jsonObject(label);
    final at = UsageReading.epoch(json?['at']);
    if (json == null || at == null) return null;
    UsageWindow? window(Object? value, UsageWindowKind kind, int minutes) {
      if (value is! Map) return null;
      final used = value['used_percentage'];
      if (used is! num) return null;
      return UsageWindow(
        vendor: AgentKind.claude,
        kind: kind,
        usedPercent: used.toDouble(),
        resetsAt: UsageReading.epoch(value['resets_at']),
        minutes: minutes,
        readAt: at,
      );
    }

    final windows = [
      ?window(
        json['five_hour'],
        UsageWindowKind.fiveHours,
        UsageReading.fiveHours,
      ),
      ?window(json['seven_day'], UsageWindowKind.week, UsageReading.week),
      ..._models(json['model_scoped'], at),
    ];
    return windows.isEmpty ? null : UsageReading(at, windows);
  }

  /// Claude's windows from its account, read at [at]: the `rate_limits` of
  /// its answer to `get_usage`, `five_hour` and `seven_day` with their
  /// `utilization` and `resets_at` as a date, and `model_scoped`, each
  /// model's own week. Null for an answer that holds none, as for an
  /// account with no plan's limits.
  static UsageReading? ofAccount(Map<String, Object?> usage, DateTime at) {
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
        resetsAt: UsageReading.date(value['resets_at']),
        minutes: minutes,
        readAt: at,
      );
    }

    final windows = [
      ?window(
        limits['five_hour'],
        UsageWindowKind.fiveHours,
        UsageReading.fiveHours,
      ),
      ?window(limits['seven_day'], UsageWindowKind.week, UsageReading.week),
      ..._models(limits['model_scoped'], at),
    ];
    return windows.isEmpty ? null : UsageReading(at, windows);
  }

  /// Each model's own week in [models], `model_scoped`'s list of
  /// `{display_name, utilization, resets_at}`.
  static List<UsageWindow> _models(Object? models, DateTime at) => [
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
          resetsAt: UsageReading.date(model['resets_at']),
          minutes: UsageReading.week,
          readAt: at,
        ),
  ];

  /// Claude's windows from a turn's [events], its `rate_limit_event`s, read
  /// at [at] (L222): each `rate_limit_info.unifiedWindows`' `five_hour` and
  /// `seven_day`, with their `utilization`, a share of 1 used, and
  /// `resetsAt` in epoch seconds, the later event's where two give one.
  /// Null when none gives either.
  static UsageReading? ofTurn(List<Map<String, Object?>> events, DateTime at) {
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
        resetsAt: UsageReading.epoch(latest[key]?['resetsAt']),
        minutes: minutes,
        readAt: at,
      );
    }

    final windows = [
      ?window('five_hour', UsageWindowKind.fiveHours, UsageReading.fiveHours),
      ?window('seven_day', UsageWindowKind.week, UsageReading.week),
    ];
    return windows.isEmpty ? null : UsageReading(at, windows);
  }
}

/// Claude's account, read through a headless Claude (S145; machine.md,
/// Providers): it answers its `get_usage` control request with its five
/// hours, its week and each model's own week, such as Fable's, which its
/// status line no longer gives. It runs with no setting sources, so none
/// of the user's settings, hooks or plugins, no MCP server, and saves no
/// session; it is never sent a prompt. A subscription's token is checked
/// by one turn of its cheapest model's (S203; L222).
final class ClaudeAccount extends AccountPart {
  const ClaudeAccount();

  /// Claude's flags for an account's read: printing, control requests in
  /// and out as JSON lines, no setting sources (no settings, hooks or
  /// plugins of the user's, the project's or the folder's), no MCP
  /// servers, and no session saved.
  static const readFlags = [
    '-p',
    '--input-format',
    'stream-json',
    '--output-format',
    'stream-json',
    '--verbose',
    '--setting-sources',
    '',
    '--strict-mcp-config',
    '--no-session-persistence',
  ];

  /// Claude's flags for a token's check (S203): [readFlags]', a turn of
  /// Haiku's, the cheapest model, with no tools, so it reads nothing and
  /// runs nothing, and [checkPrompt] for its whole system prompt, so it
  /// sends little more than its question (L222).
  static const tokenCheckFlags = [
    ...readFlags,
    '--model',
    'haiku',
    '--tools',
    '',
    '--system-prompt',
    checkPrompt,
  ];

  /// What a token's check asks: a word back, and nothing else.
  static const checkPrompt = 'Reply with OK.';

  /// The answers that refuse a token (S203): its login refused, 401, or
  /// forbidden, 403. Any other, as a week out's 429, comes from an account
  /// that took it.
  static const refusing = {401, 403};

  @override
  List<String> get flags => readFlags;

  @override
  List<String> get checkFlags => tokenCheckFlags;

  /// Its windows, as of when the read was asked for: `initialize`, then
  /// `get_usage`.
  @override
  AccountRead readOf(DateTime Function() now) {
    final at = now().toUtc();
    return (talk) async {
      await talk.control('initialize', {});
      final usage = await talk.control('get_usage', {'skip_behaviors': true});
      return ClaudeUsage.ofAccount(usage, at);
    };
  }

  /// One turn of Haiku's under the token, [checkPrompt] in, its result out:
  /// the status its login refused the token with ([refusing]), never
  /// Claude's words, which can echo the token, and the account's windows
  /// its turn reported, read as its turn ended (L222; [ClaudeUsage.ofTurn]).
  @override
  Future<TokenCheck> check(AccountTalk talk, DateTime Function() now) async {
    final limits = talk.keep(
      (message) => message['type'] == 'rate_limit_event',
    );
    talk.say({
      'type': 'user',
      'message': {'role': 'user', 'content': checkPrompt},
    });
    final result = await talk.next((message) => message['type'] == 'result');
    return TokenCheck(
      refused: switch (result['api_error_status']) {
        final int status
            when result['is_error'] == true && refusing.contains(status) =>
          status,
        _ => null,
      },
      reading: ClaudeUsage.ofTurn(limits, now().toUtc()),
    );
  }
}
