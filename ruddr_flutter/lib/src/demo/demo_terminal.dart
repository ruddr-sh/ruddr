import 'dart:convert';

import '../backend/fake_backend.dart';
import '../model/chat.dart';
import '../model/live_terminal.dart';
import 'demo_world.dart';

/// The demo's terminals (A399; phone.md, *A demo*): every chat's agent's
/// own, the team's members' included, and each New terminal of yours, a
/// shell that answers, made up and run on the phone alone. The agent's
/// opens on its last command and what it printed, then its prompt, and
/// shows each command its agent runs after, as it runs it; yours opens on
/// the prompt, in its chat's folder. What you type shows, and Enter gives
/// the prompt back: `ls` lists the project's made-up files, `git status`
/// says the tree is clean, `clear` clears, and anything else says that the
/// demo runs nothing. An agent started again, fresh, resumed or reopened,
/// has a terminal of its own, as hc gives it, on its prompt until it runs
/// something; Undo of a Start fresh puts the one it left back, as it
/// stood. Each demo's are its own, so a demo opened again starts afresh.
mixin DemoTerminals on FakeBackend {
  /// The agents' shells, by their terminals ([Chat.agentId]).
  final _agents = <String, DemoShell>{};

  /// The last command each agent ran since the demo opened, by its
  /// terminal.
  final _ran = <String, DemoRun>{};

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

  /// [chat]'s agent runs [run] in its terminal, as its turn calls it: its
  /// terminal shows it, and opens on it from now on.
  void agentRan(ChatId chat, DemoRun run) {
    final agent = _rowOf(chat)?.agentId;
    if (agent == null) return;
    _ran[agent] = run;
    if (_agents[agent] case final shell?) {
      _printOnAgents(chat, shell, shell.ran(run));
    }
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
    }
  }

  /// Starts a terminal of yours as the fake does, its shell on its prompt
  /// in [chat]'s folder.
  @override
  Future<ChatTerminal> startChatTerminal(ChatId chat) async {
    final started = await super.startChatTerminal(chat);
    final shell = _yours[started.address] = DemoShell(folder: _folderOf(chat));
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
  /// the agent the demo opened with, else on its prompt.
  DemoShell _agentShell(ChatId chat, String agent) => DemoShell(
    folder: _folderOf(chat),
    ran:
        _ran[agent] ??
        (agent == worldAgentOf(chat) ? DemoTerminalWorld.lastRuns[chat] : null),
  );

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

/// What the demo's terminals hold of its world (A399): the made-up files
/// in each project's folder, and each chat's agent's last command, which
/// its chat's thread tells of.
abstract final class DemoTerminalWorld {
  /// Where a shell with no folder of its chat's starts.
  static const home = '~';

  /// The files `ls` lists in each project's folder, by the folder.
  static final files = <String, List<String>>{
    DemoWorld.atlas.folder: [
      'README.md',
      'docs',
      'package.json',
      'src',
      'test',
    ],
    DemoWorld.harbor.folder: [
      'README.md',
      'docs',
      'package.json',
      'src',
      'test',
    ],
    DemoWorld.tide.folder: [
      'CHANGELOG.md',
      'README.md',
      'package.json',
      'src',
      'test',
    ],
  };

  /// What `ls` lists in a folder the demo has no files for.
  static const otherFiles = ['README.md', 'package.json', 'src'];

  /// Each chat's agent's last command and what it printed, by its chat.
  static const lastRuns = <ChatId, DemoRun>{
    DemoWorld.mapTilesId: (
      command: 'git diff --stat',
      printed:
          ' src/tiles/cache.ts | 4 ++--\n'
          ' 1 file changed, 2 insertions(+), 2 deletions(-)',
    ),
    DemoWorld.docsPassId: (
      command: 'ls docs',
      printed: 'changes.md  faq.md  setup.md  usage.md',
    ),
    DemoWorld.releaseNotesId: (
      command: 'git log --oneline v2.3..HEAD | wc -l',
      printed: '12',
    ),
    DemoWorld.onboardingId: (
      command: 'ls docs',
      printed: 'getting-started.md  welcome.html',
    ),
    DemoWorld.searchId: (
      command: 'npm test -- search',
      printed:
          'PASS  src/search/match.test.ts\n'
          'Tests: 12 passed, 12 total',
    ),
    DemoWorld.pricingTableId: (
      command: 'npm run captures -- pricing',
      printed:
          'cards.light.png  cards.dark.png\n'
          'table.light.png  table.dark.png',
    ),
    // Onboarding's team (L499): its implementer between its units, its
    // reviewer at the sample layers.
    DemoWorld.implementerId: (
      command: 'npm test -- sample-layers',
      printed:
          'PASS  src/layers/samples.test.ts\n'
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
  /// last and what that printed, when given.
  DemoShell({required this.folder, DemoRun? ran}) {
    if (ran != null) _screen.write('$prompt${_linesOf(ran)}');
    _screen.write(prompt);
    _lineAt = _screen.length;
  }

  final String folder;

  /// What its prompt says in [folder].
  static String promptIn(String folder) => '$folder \$ ';

  /// What it says to a command it doesn't answer.
  static const runsNothing =
      'The demo runs no commands. Paired with your PC, this terminal runs '
      'them.';

  /// What `git status` says.
  static const clean = 'On branch main\nnothing to commit, working tree clean';

  String get prompt => promptIn(folder);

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
          printed.write('^C\n$prompt');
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

  /// Gives back what it prints as its agent runs [run]: the command after
  /// the prompt, what it printed, then the prompt again. A line you were
  /// typing goes under it, after that prompt, as a terminal keeps it, its
  /// cursor where it was, and Enter takes the whole of it (L705). The run
  /// takes that line's place, so its screen is drawn again from the top: a
  /// line may wrap, and only the terminal knows where.
  String ran(DemoRun run) {
    final printed = '${_linesOf(run)}$prompt';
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
  /// the prompt.
  String _enter() {
    final command = _line.toString().trim().split(RegExp(r'\s+')).join(' ');
    _line.clear();
    return switch (command) {
      '' => '\n$prompt',
      'clear' => _clear(),
      _ => '\n${_answerTo(command) ?? runsNothing}\n$prompt',
    };
  }

  /// What it prints for [command] itself: `ls`'s files in its folder and
  /// `git status`'s clean tree; none for any other.
  String? _answerTo(String command) => switch (command) {
    'ls' =>
      (DemoTerminalWorld.files[folder] ?? DemoTerminalWorld.otherFiles).join(
        '  ',
      ),
    'git status' => clean,
    _ => null,
  };

  /// [run]'s lines after the prompt: its command, then what it printed, or
  /// what this shell answers to it, when it printed anything.
  String _linesOf(DemoRun run) => [
    '${run.command}\n',
    if (run.printed ?? _answerTo(run.command) case final printed?
        when printed.isNotEmpty)
      '$printed\n',
  ].join();

  /// What `clear` prints: the screen and what scrolled off it wiped, then
  /// the prompt at its top. What its terminal shows starts again there.
  String _clear() {
    _screen.clear();
    return '$_wipe$prompt';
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
