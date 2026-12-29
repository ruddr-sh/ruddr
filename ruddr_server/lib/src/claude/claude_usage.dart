import '../generated/protocol.dart';
import '../machine/provider_accounts.dart';
import '../machine/usage_reading.dart';
import '../transcripts/adapter.dart' show jsonObject;

/// Claude's windows (SPEC §23; S145; other-agents.md, part 8), from its
/// status line's label and its account, each read at its time; each
/// window has its length ([UsageWindow.minutes]).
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
}

/// Claude's account, read through a headless Claude (S145; machine.md,
/// Providers): it answers its `get_usage` control request with its five
/// hours, its week and each model's own week, such as Fable's, which its
/// status line no longer gives. It runs with no setting sources, so none
/// of the user's settings, hooks or plugins, no MCP server, and saves no
/// session; it is never sent a prompt. A subscription's token is checked
/// by one turn of its cheapest model's (S203; L222), and its windows are
/// read with no message, through its status line ([windowsReadFlags];
/// S223).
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

  /// Claude's flags for a read of a subscription's windows with no message
  /// (S223; TokenReads), in a terminal on its token: Haiku, the cheapest
  /// model, for the request Claude sends of its own as it starts, whose
  /// answer brings the account's windows to its status line; none of the
  /// user's, the project's or the folder's settings, hooks or plugins, and
  /// no MCP server; and Ruddr's status line alone (`hooks/statusline.sh`,
  /// in the hooks' folder its terminal names as `RUDDR_HOOKS`), run again
  /// every 5 s with no key pressed, as Claude draws nothing new while it
  /// waits for a message. S223's probe: its label came 9 s after its
  /// start, and nothing of its session was left.
  static const windowsReadFlags = [
    '--model',
    'haiku',
    '--setting-sources',
    '',
    '--strict-mcp-config',
    '--settings',
    r'{"statusLine":{"type":"command",'
        r'"command":"\"${RUDDR_HOOKS}\"/statusline.sh",'
        r'"refreshInterval":5}}',
  ];

  /// The answers that refuse a token (S203): its login refused, 401, or
  /// forbidden, 403.
  static const refusing = {401, 403};

  /// The answer of an account that took the token and has no usage left, as
  /// a week out's (S203). Any other error tells nothing of the token, as a
  /// server's 500 or a network out of reach, which carries no status (S779).
  static const usedUp = 429;

  @override
  List<String> get flags => readFlags;

  @override
  List<String> get checkFlags => tokenCheckFlags;

  @override
  List<String> get windowsFlags => windowsReadFlags;

  /// Its login's status (S371): `claude auth status --json`, which makes
  /// no model call. It prints one JSON object, logged in or out, and ends
  /// with 1 logged out.
  @override
  List<String> get loginFlags => const ['auth', 'status', '--json'];

  /// Its `loggedIn` and its `loginExpiresAt`, an ISO 8601 time in UTC,
  /// `2027-01-05T19:49:13.255Z`, or null: those two fields alone are
  /// read. The rest names your account, its organization, its plan and
  /// its folders, and is never read, kept or logged. A time in another
  /// form is none.
  @override
  Future<LoginStatus> loginStatus(AccountTalk talk) async {
    final answer = await talk.printedObject(anyEnd: true);
    if (answer case {'loggedIn': final bool loggedIn}) {
      return LoginStatus(
        loggedIn: loggedIn,
        expiresAt: switch (answer['loginExpiresAt']) {
          final String at when _utc.hasMatch(at) => DateTime.parse(at),
          _ => null,
        },
      );
    }
    throw const AccountException(
      'Claude\'s auth status answered in a form Ruddr doesn\'t read',
    );
  }

  /// An ISO 8601 time in UTC as `auth status` writes it: to the second or
  /// to its fraction, and a Z.
  static final _utc = RegExp(
    r'^\d{4}-\d{2}-\d{2}T\d{2}:\d{2}:\d{2}(\.\d+)?Z$',
  );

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
  /// taken by a turn that ended well, or by an account out of its usage
  /// ([usedUp]); the status its login refused the token with ([refusing]),
  /// never Claude's words, which can echo the token; and untold by any
  /// other error (S779).
  @override
  Future<TokenCheck> check(AccountTalk talk) async {
    talk.say({
      'type': 'user',
      'message': {'role': 'user', 'content': checkPrompt},
    });
    final result = await talk.next((message) => message['type'] == 'result');
    if (result['is_error'] == false) return const TokenCheck();
    return switch (result['api_error_status']) {
      final int status when refusing.contains(status) => TokenCheck(
        refused: status,
      ),
      usedUp => const TokenCheck(),
      _ => const TokenCheck.untold(),
    };
  }
}
