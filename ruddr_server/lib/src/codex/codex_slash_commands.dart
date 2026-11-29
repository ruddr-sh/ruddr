import '../generated/protocol.dart';

/// Codex's built-in commands (S230; shortcuts.md, Each agent lists its
/// own: "No call lists Codex's built-in commands: they live in its TUI.
/// Codex's piece names the ones a chat can run, for each version"), as its
/// TUI's `tui/src/slash_command.rs` has them, in its popup's order, by the
/// version each list is from: a Codex on a version between two takes the
/// older one's, and one older than all the oldest's. Those its debug
/// builds alone show, and those it marks not to use, aren't here.
abstract final class CodexSlashCommands {
  /// Each version's commands: name and description.
  static const byVersion = <String, List<(String, String)>>{
    '0.169.0': [
      ('model', 'choose what model and reasoning effort to use'),
      ('presets', 'run or save reusable prompts and slash commands'),
      ('daybreak', 'turn Daybreak on or off'),
      (
        'ide',
        'include current selection, open files, and other context from your IDE',
      ),
      ('permissions', 'choose what Codex is allowed to do'),
      ('keymap', 'remap TUI shortcuts'),
      ('vim', 'toggle Vim mode for the composer'),
      ('setup-default-sandbox', 'set up elevated agent sandbox'),
      ('experimental', 'toggle experimental features'),
      ('approve', 'approve one retry of a recent auto-review denial'),
      ('memories', 'configure memory use and generation'),
      ('skills', 'use skills to improve how Codex performs specific tasks'),
      (
        'import',
        'import setup, this project, and recent chats from Claude Code',
      ),
      ('hooks', 'view and manage lifecycle hooks'),
      ('review', 'review my current changes and find issues'),
      ('rename', 'rename the current thread'),
      ('new', 'start a new chat during a conversation'),
      ('archive', 'archive this session'),
      ('delete', 'permanently delete this session'),
      ('resume', 'resume a saved chat'),
      ('fork', 'fork the current chat'),
      ('worktree', 'start or continue a conversation in a new worktree'),
      ('init', 'create an AGENTS.md file with instructions for Codex'),
      (
        'compact',
        'summarize conversation to prevent hitting the context limit',
      ),
      ('config', 'configure Codex preferences'),
      ('recap', 'summarize the current conversation now'),
      ('plan', 'switch to Plan mode'),
      ('voice', 'start or stop voice; use /voice settings to choose a voice'),
      ('goal', 'set or view the goal for a long-running task'),
      ('agents', 'open the agent command center'),
      ('side', 'start a side conversation'),
      ('btw', 'start a side conversation'),
      ('copy', 'copy the last response or part of it'),
      ('export', 'export the conversation as markdown'),
      (
        'raw',
        'toggle raw scrollback mode for copy-friendly terminal selection',
      ),
      ('tui', 'choose the TUI mode for the next launch'),
      ('diff', 'show git diff (including untracked files)'),
      ('mention', 'mention a file'),
      ('status', 'show current session configuration and token usage'),
      ('daemon', 'Manage the local background server'),
      ('warnings', 'view retained warnings and diagnostic details'),
      ('cd', 'change the current working directory'),
      ('pwd', 'show the current working directory'),
      ('usage', 'view account usage or use a usage limit reset'),
      (
        'debug-config',
        'show config layers and requirement sources for debugging',
      ),
      ('title', 'configure which items appear in the terminal title'),
      ('statusline', 'configure which items appear in the status line'),
      ('theme', 'choose a syntax highlighting theme'),
      ('pets', 'choose or hide the terminal pet'),
      ('mcp', 'list MCP tools; use /mcp verbose or /mcp login <name>'),
      ('apps', 'manage apps'),
      ('plugins', 'browse plugins'),
      ('logout', 'log out of Codex'),
      ('quit', 'exit Codex'),
      ('exit', 'exit Codex'),
      ('feedback', 'send logs to maintainers or save a ZIP'),
      ('ps', 'list background terminals'),
      ('stop', 'stop all background terminals'),
      ('clear', 'clear the terminal and start a new chat'),
      ('subagents', "switch between this session's subagents"),
    ],
  };

  /// What 0.169 keeps, each typed bare in its TUI (S230's probe): those that
  /// open a picker, a dialog, a pager or a panel there until you answer or
  /// close it, `usage` with a report's name included; and those bound to
  /// its terminal: its exit, its log out, its composer's and its screen's
  /// modes, its clipboard, its voice, its IDE, its side conversations, its
  /// daemon, and the session's deletion, import, export and worktree, which
  /// ask in it.
  static const keptByVersion = <String, Set<String>>{
    '0.169.0': {
      'model',
      'permissions',
      'skills',
      'review',
      'rename',
      'resume',
      'mention',
      'usage',
      'diff',
      'statusline',
      'title',
      'theme',
      'apps',
      'plugins',
      'agents',
      'subagents',
      'config',
      'experimental',
      'memories',
      'hooks',
      'presets',
      'keymap',
      'pets',
      'tui',
      'warnings',
      'feedback',
      'quit',
      'exit',
      'logout',
      'vim',
      'raw',
      'voice',
      'ide',
      'copy',
      'side',
      'btw',
      'daemon',
      'worktree',
      'delete',
      'import',
      'export',
      'setup-default-sandbox',
    },
  };

  /// The version of [byVersion] a Codex on [version] takes: the newest not
  /// newer than it, else the oldest.
  static String listedFor(String? version) {
    final listed = byVersion.keys.toList()..sort(compareVersions);
    if (version == null) return listed.last;
    String? taken;
    for (final each in listed) {
      if (compareVersions(each, version) <= 0) taken = each;
    }
    return taken ?? listed.first;
  }

  /// The built-in commands of a Codex on [version], as shortcuts.
  static List<AgentShortcut> of(String? version) => [
    for (final (name, description) in byVersion[listedFor(version)]!)
      AgentShortcut(
        kind: ShortcutKind.command,
        name: name,
        description: description,
        source: ShortcutSource.agent,
      ),
  ];

  /// What a Codex on [version] keeps.
  static Set<String> keptFor(String? version) =>
      keptByVersion[listedFor(version)] ?? const {};

  /// [a] against [b], versions as `0.169.0` writes them, part by part, a
  /// part that isn't a number read as 0.
  static int compareVersions(String a, String b) {
    List<int> parts(String version) => [
      for (final part in version.split(RegExp(r'[.\-+]')))
        int.tryParse(part) ?? 0,
    ];
    final (x, y) = (parts(a), parts(b));
    for (var i = 0; i < x.length || i < y.length; i++) {
      final order = (i < x.length ? x[i] : 0).compareTo(
        i < y.length ? y[i] : 0,
      );
      if (order != 0) return order;
    }
    return 0;
  }
}
