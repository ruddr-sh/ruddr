import 'dart:convert';

import '../backend/fake_backend.dart';
import '../model/chat.dart';
import '../model/live_terminal.dart';
import 'demo_files.dart';
import 'demo_world.dart';

/// The demo's terminals (A399; phone.md, *A demo*): every chat's agent's
/// own, the team's members' included, and each New terminal of yours, a
/// shell that answers, made up and run on the phone alone. The agent's
/// opens on its last command and what it printed, then its prompt, or the
/// command its chat says it is at work on, with none until that ends, and
/// shows each command its agent runs after, from its start, and what it
/// printed as it ends (A651); yours opens on the prompt, in its chat's folder. What you type shows, and Enter gives
/// the prompt back: `ls` lists the project's made-up files ([DemoFiles]),
/// `git status` says its branch and what isn't committed on it, `clear`
/// clears, and anything else says that the demo runs nothing. An agent started again, fresh, resumed or reopened,
/// has a terminal of its own, as hc gives it, on its prompt until it runs
/// something; Undo of a Start fresh puts the one it left back, as it
/// stood. Each demo's are its own, so a demo opened again starts afresh.
mixin DemoTerminals on FakeBackend {
  /// The agents' shells, by their terminals ([Chat.agentId]).
  final _agents = <String, DemoShell>{};

  /// The last command each agent ran since the demo opened, by its
  /// terminal.
  final _ran = <String, DemoRun>{};

  /// The command each agent is at work on now, by its terminal: as the demo
  /// opens, those its world's chats say ([DemoTerminalWorld.atWork]).
  final _running = <String, String>{
    for (final MapEntry(key: chat, value: command)
        in DemoTerminalWorld.atWork.entries)
      worldAgentOf(chat): command,
  };

  /// The files the demo's agents changed since it opened, by their folders.
  final _changed = <String, Set<String>>{};

  /// Your terminals' shells, by their addresses.
  final _yours = <String, DemoShell>{};

  /// [chat]'s agent's terminal as the demo's world opens it.
  static String worldAgentOf(ChatId chat) => 'demo:${chat.value}';

  /// [chats], each one whose agent runs with its terminal, as a chat whose
  /// agent is live has one in hc: all but those paused or archived.
  static List<Chat> withTerminals(List<Chat> chats) => [
    for (final chat in chats)
      chat.agentId != null || chat.paused || chat.archivedAt != null
          ? chat
          : chat.copyWith(agentId: worldAgentOf(chat.id)),
  ];

  /// Watches [chat]'s agent's terminal as the fake does, its shell, its
  /// agent's own, answering what [view] types.
  @override
  Stream<TerminalEvent> terminal(ChatId chat, Stream<TerminalViewEvent> view) {
    final agent = _rowOf(chat)?.agentId;
    if (agent == null) return super.terminal(chat, view);
    final shell = _agents.putIfAbsent(agent, () => _agentShell(chat, agent));
    screens[chat] = shell.screen;
    return super.terminal(
      chat,
      _answered(view, shell, (printed) => _printOnAgents(chat, shell, printed)),
    );
  }

  /// [chat]'s agent starts [command] in its terminal, as its turn calls it:
  /// its terminal stands on it, with no prompt, until it ran (A651).
  void agentRuns(ChatId chat, String command) {
    final agent = _rowOf(chat)?.agentId;
    if (agent == null) return;
    _running[agent] = command;
    if (_agents[agent] case final shell?) {
      _printOnAgents(chat, shell, shell.runs(command));
    }
  }

  /// [chat]'s agent ran [run] in its terminal, as its call's result comes: its
  /// terminal shows what it printed, and opens on it from now on.
  void agentRan(ChatId chat, DemoRun run) {
    final agent = _rowOf(chat)?.agentId;
    if (agent == null) return;
    _running.remove(agent);
    _ran[agent] = run;
    if (_agents[agent] case final shell?) {
      _printOnAgents(chat, shell, shell.ran(run));
    }
  }

  /// What [chat]'s agent was at work on ended as its turn did, with nothing
  /// printed: its terminal gives its prompt back.
  void agentRested(ChatId chat) {
    final agent = _rowOf(chat)?.agentId;
    final command = _running.remove(agent);
    if (agent == null || command == null) return;
    _ran[agent] = (command: command, printed: '');
    if (_agents[agent] case final shell?) {
      _printOnAgents(chat, shell, shell.ended());
    }
  }

  /// An agent changed the file at [path] in [folder]: git's status there
  /// says so from now on.
  void changedFile(String folder, String path) =>
      (_changed[folder] ??= {}).add(path);

  /// What git says of [folder] now.
  DemoGit _gitOf(String folder) {
    final (:branch, :modified, :untracked) = DemoShell.gitIn(folder);
    return (
      branch: branch,
      modified: [
        ...{
          ...modified,
          for (final path in _changed[folder] ?? const <String>{})
            if (!untracked.contains(path)) path,
        },
      ]..sort(),
      untracked: untracked,
    );
  }

  /// Prints [printed], what [shell] printed, on [chat]'s agent's terminal,
  /// which opens on [shell]'s screen from now on.
  void _printOnAgents(ChatId chat, DemoShell shell, String printed) {
    screens[chat] = shell.screen;
    printOnTerminal(chat, _asTyped(printed));
  }

  /// Drops the shell of [chat]'s [session] once it left for good, as the
  /// fresh one Undo drops; one [kept], as the one Start fresh left, keeps
  /// its shell for Undo to put back (A399).
  @override
  void sessionLeft(ChatId chat, FakeSession session, {required bool kept}) {
    super.sessionLeft(chat, session, kept: kept);
    if (kept) return;
    if (session.agentId case final agent?) {
      _agents.remove(agent);
      _ran.remove(agent);
      _running.remove(agent);
    }
  }

  /// Starts a terminal of yours as the fake does, its shell on its prompt
  /// in [chat]'s folder.
  @override
  Future<ChatTerminal> startChatTerminal(ChatId chat) async {
    final started = await super.startChatTerminal(chat);
    final shell = _yours[started.address] = DemoShell(
      folder: _folderOf(chat),
      git: _gitOf,
    );
    yourScreens[started.address] = shell.screen;
    return started;
  }

  /// Watches the terminal of yours at [address] as the fake does, its
  /// shell answering what [view] types.
  @override
  Stream<TerminalEvent> chatTerminal(
    String address,
    Stream<TerminalViewEvent> view,
  ) {
    final shell = _yours[address];
    if (shell == null) return super.chatTerminal(address, view);
    return super.chatTerminal(
      address,
      _answered(view, shell, (printed) {
        yourScreens[address] = shell.screen;
        printOnChatTerminal(address, _asTyped(printed));
      }),
    );
  }

  /// [view], what it types answered by [shell], which [prints] what the
  /// terminal shows of it.
  Stream<TerminalViewEvent> _answered(
    Stream<TerminalViewEvent> view,
    DemoShell shell,
    void Function(String printed) prints,
  ) => view.map((event) {
    if (event case TerminalTyped(:final bytes)) {
      final printed = shell.take(bytes);
      if (printed.isNotEmpty) prints(printed);
    }
    return event;
  });

  /// [printed] as a terminal takes it, each line feed a carriage return
  /// and a line feed.
  static String _asTyped(String printed) => printed.replaceAll('\n', '\r\n');

  /// [chat]'s agent's shell, at its terminal [agent]: on the last command
  /// that agent ran, the world's as [DemoTerminalWorld.lastRuns] has it for
  /// the agent the demo opened with, and on the one it is at work on until
  /// that ends; else on its prompt.
  DemoShell _agentShell(ChatId chat, String agent) {
    return DemoShell(
      folder: _folderOf(chat),
      ran:
          _ran[agent] ??
          (agent == worldAgentOf(chat)
              ? DemoTerminalWorld.lastRuns[chat]
              : null),
      running: _running[agent],
      git: _gitOf,
    );
  }

  /// [chat]'s row, as the chats list it now.
  Chat? _rowOf(ChatId chat) =>
      chats.where((each) => each.id == chat).firstOrNull;

  /// The folder [chat]'s agent works in, its project's.
  String _folderOf(ChatId chat) =>
      _rowOf(chat)?.folder ?? DemoTerminalWorld.home;
}

/// A command the demo's world says an agent ran, and what it printed.
/// One with no [printed] printed what the demo's shell answers to it
/// itself, as `ls`'s files.
typedef DemoRun = ({String command, String? printed});

/// What the demo's terminals hold of its world (A399): each chat's agent's
/// last command, and the one it is at work on, which its chat's thread tells
/// of.
abstract final class DemoTerminalWorld {
  /// Where a shell with no folder of its chat's starts.
  static const home = '~';

  /// What `ls` lists in a folder the demo has no files for.
  static const otherFiles = ['README.md', 'package.json', 'src'];

  /// The command each chat at work as the demo opens is on, as its thread
  /// says it (A651), which stands with nothing under it until its turn ends.
  static const atWork = <ChatId, String>{
    DemoWorld.docsPassId: "sed -n '1,160p' docs/setup.md",
    DemoWorld.implementerId: 'npm test -- sign-up-hint',
    DemoWorld.reviewerId: "sed -n '1,120p' src/layers/samples.ts",
  };

  /// Each chat's agent's last command and what it printed, by its chat.
  static const lastRuns = <ChatId, DemoRun>{
    DemoWorld.mapTilesId: (
      command: 'git diff --stat',
      printed:
          ' src/tiles/cache.ts | 4 ++--\n'
          ' 1 file changed, 2 insertions(+), 2 deletions(-)',
    ),
    DemoWorld.docsPassId: (command: 'ls docs', printed: null),
    DemoWorld.releaseNotesId: (
      command: 'git log --oneline v2.3..HEAD | wc -l',
      printed: '12',
    ),
    DemoWorld.onboardingId: (command: 'ls docs', printed: null),
    DemoWorld.searchId: (
      command: 'npm test -- search',
      printed:
          'PASS  test/search/match.test.ts\n'
          'Tests: 12 passed, 12 total',
    ),
    DemoWorld.pricingTableId: (
      command: 'npm run captures -- pricing',
      printed:
          'cards.light.png  cards.dark.png\n'
          'table.light.png  table.dark.png',
    ),
    // Onboarding's team (L499): its implementer once its second unit was
    // done, its reviewer at the sample layers.
    DemoWorld.implementerId: (
      command: 'npm test -- sample-layers',
      printed:
          'PASS  test/layers/samples.test.ts\n'
          'Tests: 6 passed, 6 total',
    ),
    DemoWorld.reviewerId: (
      command: 'git diff main -- src/layers',
      printed:
          'diff --git a/src/layers/samples.ts b/src/layers/samples.ts\n'
          'new file mode 100644\n'
          '+export const samples = [roads, rivers, towns];',
    ),
  };
}

/// A shell of the demo's, in [folder]: what its terminal shows, [screen],
/// each line ending in a line feed, and what each key typed into it prints
/// ([take]). It runs nothing: it answers `ls`, `git status` and `clear`,
/// and says of anything else that the demo runs nothing.
final class DemoShell {
  /// A shell on its prompt in [folder], after [ran], the command it ran
  /// last and what that printed, when given; or at work on [running], with
  /// no prompt after it until it [ended]. [git] says what git says of a
  /// folder, as the demo opens with unless given.
  DemoShell({
    required this.folder,
    DemoRun? ran,
    this._running,
    this._git = gitIn,
  }) {
    if (ran != null) _screen.write('$prompt${_linesOf(ran)}');
    _screen.write(_ready);
    _lineAt = _screen.length;
  }

  final String folder;

  /// The command it is at work on; none on its prompt.
  String? _running;

  final DemoGit Function(String folder) _git;

  /// What its prompt says in [folder].
  static String promptIn(String folder) => '$folder \$ ';

  /// What it says to a command it doesn't answer.
  static const runsNothing =
      'The demo runs no commands. Paired with your PC, this terminal runs '
      'them.';

  /// What it says to a command typed while it is at work on its agent's.
  static const atWork =
      'Its agent is at work on this command. The demo runs no others.';

  /// What git says of [folder] as the demo opens: on main with nothing to
  /// commit for one the demo has no files for.
  static DemoGit gitIn(String folder) =>
      DemoFiles.git[folder] ??
      (branch: 'main', modified: const [], untracked: const []);

  /// What `git status` says of a folder git says [git] of.
  static String statusOf(DemoGit git) => [
    'On branch ${git.branch}',
    if (git.modified.isNotEmpty) ...[
      'Changes not staged for commit:',
      for (final path in git.modified) '  modified:   $path',
    ],
    if (git.untracked.isNotEmpty) ...[
      'Untracked files:',
      for (final path in git.untracked) '  $path',
    ],
    if (git.modified.isEmpty && git.untracked.isEmpty)
      'nothing to commit, working tree clean',
  ].join('\n');

  String get prompt => promptIn(folder);

  /// Where it stands: on its prompt, or on the command it is at work on.
  String get _ready => switch (_running) {
    final command? => '$prompt$command\n',
    null => prompt,
  };

  /// What its terminal shows, from its start or its last clear.
  String get screen => _screen.toString();
  final _screen = StringBuffer();

  /// The line typed since the last prompt.
  final _line = StringBuffer();

  /// Where that line starts on its screen: after the last prompt.
  var _lineAt = 0;

  /// Where an escape sequence typed is in its bytes: none, after its Esc,
  /// or inside its `[` or `O`.
  var _escape = _Escape.none;

  /// Whether the last key was a carriage return, whose line feed after it
  /// is the same Enter.
  var _returned = false;

  /// Takes [bytes], keys as a terminal sends them, and gives back what it
  /// prints for them: each character typed, Backspace's erase, and at
  /// Enter what the line's command prints, then the prompt again. An
  /// escape sequence, an arrow's or a function key's, comes whole in its
  /// key's bytes and prints nothing; an Esc that starts none, as the
  /// keyboard's Esc alone or before a key as Alt sends it, does nothing,
  /// and the key after it is typed as it is.
  String take(List<int> bytes) {
    final printed = StringBuffer();
    // Where the line typed after the last prompt printed starts in it.
    int? lineAt;
    for (final key in utf8.decode(bytes, allowMalformed: true).runes) {
      final returned = _returned;
      _returned = false;
      switch (_escape) {
        case _Escape.esc when key == 0x5b || key == 0x4f:
          _escape = _Escape.inside;
          continue;
        case _Escape.esc:
          _escape = _Escape.none;
        case _Escape.inside:
          // A CSI ends at its final byte; SS3's is the one after its O.
          if (key >= 0x40 && key <= 0x7e) _escape = _Escape.none;
          continue;
        case _Escape.none:
      }
      switch (key) {
        case 0x1b:
          _escape = _Escape.esc;
        case 0x0d:
          _returned = true;
          printed.write(_enter());
          lineAt = printed.length;
        case 0x0a:
          if (returned) break;
          printed.write(_enter());
          lineAt = printed.length;
        case 0x7f || 0x08:
          if (_line.isEmpty) break;
          final runes = _line.toString().runes.toList()..removeLast();
          _line
            ..clear()
            ..write(String.fromCharCodes(runes));
          printed.write('\b \b');
        case 0x03:
          _line.clear();
          printed.write(_running == null ? '^C\n$prompt' : '^C\n$atWork\n');
          lineAt = printed.length;
        case 0x0c:
          _line.clear();
          printed.write(_clear());
          lineAt = printed.length;
        case < 0x20:
          // Tab and the other controls do nothing here.
          break;
        default:
          final typed = String.fromCharCode(key);
          _line.write(typed);
          printed.write(typed);
      }
    }
    // What a key's bytes start, they end: the next key starts afresh.
    _escape = _Escape.none;
    _screen.write(_onScreen(printed.toString()));
    if (lineAt != null) _lineAt = _screen.length - (printed.length - lineAt);
    return printed.toString();
  }

  /// Gives back what it prints as its agent starts [command]: it after the
  /// prompt, with none under it until it [ran].
  String runs(String command) {
    _running = command;
    return _comes('$command\n');
  }

  /// Gives back what it prints as its agent ran [run]: the command after the
  /// prompt, unless it stands there from its start ([runs]), what it printed,
  /// then the prompt again.
  String ran(DemoRun run) {
    final started = _running == run.command;
    _running = null;
    return _comes('${started ? _printedBy(run) : _linesOf(run)}$prompt');
  }

  /// Gives back what it prints as the command it is at work on ends: its
  /// prompt; nothing for a shell at none.
  String ended() {
    if (_running == null) return '';
    _running = null;
    return _comes(prompt);
  }

  /// Gives back what it prints as [printed] comes at its foot. A line you were
  /// typing goes under it, as a terminal keeps it, its cursor where it was,
  /// and Enter takes the whole of it (L705). What comes takes that line's
  /// place, so its screen is drawn again from the top: a line may wrap, and
  /// only the terminal knows where.
  String _comes(String printed) {
    if (_line.isEmpty) {
      _screen.write(printed);
      _lineAt = _screen.length;
      return printed;
    }
    final above = screen.substring(0, _lineAt);
    _screen
      ..clear()
      ..write('$above$printed');
    _lineAt = _screen.length;
    _screen.write(_line);
    return '$_wipe$screen';
  }

  /// What Enter prints: a line feed, what the line's command prints, then
  /// the prompt; while it is at work, that it is, and no prompt.
  String _enter() {
    final command = _line.toString().trim().split(RegExp(r'\s+')).join(' ');
    _line.clear();
    return switch (command) {
      'clear' => _clear(),
      '' when _running != null => '\n',
      _ when _running != null => '\n$atWork\n',
      '' => '\n$prompt',
      _ => '\n${_answerTo(command) ?? runsNothing}\n$prompt',
    };
  }

  /// What it prints for [command] itself: `ls`'s files in its folder, or in
  /// one of its folders, and `git status`'s; none for any other.
  String? _answerTo(String command) => switch (command) {
    'ls' => (DemoFiles.listedIn(folder) ?? DemoTerminalWorld.otherFiles).join(
      '  ',
    ),
    'git status' => statusOf(_git(folder)),
    _ when command.startsWith('ls ') => DemoFiles.listedIn(
      folder,
      command.substring(3).replaceFirst(RegExp(r'/$'), ''),
    )?.join('  '),
    _ => null,
  };

  /// [run]'s lines after the prompt: its command, then what it printed.
  String _linesOf(DemoRun run) => '${run.command}\n${_printedBy(run)}';

  /// What [run] printed, or what this shell answers to it, its line ended;
  /// nothing for one that printed nothing.
  String _printedBy(DemoRun run) =>
      switch (run.printed ?? _answerTo(run.command)) {
        final printed? when printed.isNotEmpty => '$printed\n',
        _ => '',
      };

  /// What `clear` prints: the screen and what scrolled off it wiped, then
  /// the prompt at its top, or the command it is at work on. What its
  /// terminal shows starts again there.
  String _clear() {
    _screen.clear();
    return '$_wipe$_ready';
  }

  /// The escape that clears a terminal's screen and scrollback, and takes
  /// its cursor home.
  static const _wipe = '\x1b[2J\x1b[3J\x1b[H';

  /// [printed] as its screen keeps it: after a clear, what follows the
  /// wipe alone.
  static String _onScreen(String printed) {
    final wiped = printed.lastIndexOf(_wipe);
    return wiped < 0 ? printed : printed.substring(wiped + _wipe.length);
  }
}

enum _Escape { none, esc, inside }
