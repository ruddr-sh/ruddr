// What a live run needs to know of each agent to drive it as the server
// does (S183): its cheapest model, what a pick picks and the commands
// Picks types for it, how a prompt names its shell tool, and how it runs
// headless in a home of no login. The suite's checks know none of this:
// they read the kit (test/contract).
import 'package:ruddr_server/src/generated/protocol.dart';

final class LiveAgent {
  const LiveAgent({
    required this.kind,
    required this.model,
    required this.picked,
    required this.typed,
    required this.shell,
    required this.refusedLogin,
    required this.modelsTalk,
  });

  /// The agent a kit named [name] records.
  static LiveAgent named(String name) => switch (name) {
    'claude' => claude,
    'codex' => codex,
    _ => throw ArgumentError.value(name, 'agent', 'no live run of it'),
  };

  static const claude = LiveAgent(
    kind: AgentKind.claude,
    model: 'claude-haiku-5-5',
    picked: 'claude-sonnet-5-5',
    typed: ['/compact', '/model claude-sonnet-5-5', '/effort medium'],
    shell: 'the Bash tool',
    refusedLogin: _claudeRefused,
    modelsTalk: [
      (
        message: {
          'type': 'control_request',
          'request_id': 'ruddr-1',
          'request': {'subtype': 'initialize'},
        },
        answer: 'ruddr-1',
      ),
    ],
  );

  static const codex = LiveAgent(
    kind: AgentKind.codex,
    model: 'gpt-6-luna',
    picked: 'gpt-6-luna',
    typed: ['/compact', '/model gpt-6-luna --reasoning=medium'],
    shell: 'your shell tool',
    refusedLogin: _codexRefused,
    modelsTalk: [
      (
        message: {
          'id': 1,
          'method': 'initialize',
          'params': {
            'clientInfo': {'name': 'ruddr', 'title': 'Ruddr', 'version': '1'},
          },
        },
        answer: 1,
      ),
      (message: {'method': 'initialized'}, answer: null),
      (message: {'id': 2, 'method': 'model/list', 'params': {}}, answer: 2),
    ],
  );

  final AgentKind kind;

  /// Its cheapest model, which the run launches it on.
  final String model;

  /// What a pick picks, at effort `medium`: a model of its own where it
  /// has one, so the pick switches both.
  final String picked;

  /// The commands Picks types for the pick, in order: its compaction
  /// first, as its session had a turn.
  final List<String> typed;

  /// How a prompt names its shell tool.
  final String shell;

  /// How it runs once, headless, in [home], a scratch home of no login of
  /// its own, with a made-up key, on [prompt].
  final Headless Function(String home, String prompt) refusedLogin;

  /// What the run tells its account's program for its models list, in
  /// order: each message, and for a request, the id its answer carries.
  final List<({Map<String, Object?> message, Object? answer})> modelsTalk;

  String get name => kind.name;
}

/// A headless run: its command line, its environment besides the run's
/// own, the files its home holds, and where in its home it writes its
/// transcript.
typedef Headless = ({
  List<String> argv,
  Map<String, String> env,
  Map<String, String> files,
  String transcripts,
});

Headless _claudeRefused(String home, String prompt) => (
  argv: ['claude', '-p', '--model', 'haiku', prompt],
  env: {
    'CLAUDE_CONFIG_DIR': home,
    'ANTHROPIC_API_KEY': 'sk-ant-api03-madeup-${'0' * 80}',
  },
  files: const {},
  transcripts: '$home/projects',
);

Headless _codexRefused(String home, String prompt) => (
  argv: [
    'codex',
    'exec',
    '--skip-git-repo-check',
    '-m',
    'gpt-6-luna',
    prompt,
  ],
  env: {'CODEX_HOME': home},
  files: {
    'auth.json':
        '{"auth_mode":"apikey","OPENAI_API_KEY":"sk-madeup-${'0' * 48}"}',
  },
  transcripts: '$home/sessions',
);
