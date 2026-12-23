import '../model/chat.dart';
import '../model/decision.dart';
import '../model/page.dart';
import '../model/thread.dart';
import 'demo_terminal.dart' show DemoRun;
import 'demo_world.dart';

/// A call in a demo agent's turn, as its agent makes it: Claude's tool on
/// what it names, or Codex's command or its patch of a file. One that runs
/// a command in its agent's terminal says what it prints there ([ran]).
final class DemoCall {
  /// Claude's [tool], of [kind], on [summary]: a file's path when [file],
  /// in the chat's own folder when [inFolder], else what it does; a Bash
  /// call's command its agent's terminal shows, [runs], and what it
  /// [printed].
  const DemoCall.claude(
    this.tool,
    this.kind,
    this.summary, {
    this.file = false,
    this.inFolder = false,
    this.runs,
    this.printed,
  }) : _by = _By.claude;

  /// Codex's command [summary], and what it [printed] in its agent's
  /// terminal; none for what the terminal's shell answers to it itself, as
  /// `ls`.
  const DemoCall.command(this.summary, {this.printed})
    : tool = 'command',
      kind = ToolKind.run,
      file = false,
      inFolder = false,
      runs = summary,
      _by = _By.command;

  /// Codex's patch of the file at [summary].
  const DemoCall.edit(this.summary)
    : tool = 'Edit',
      kind = ToolKind.edit,
      file = true,
      inFolder = false,
      runs = null,
      printed = null,
      _by = _By.edit;

  final String tool;
  final ToolKind kind;
  final String summary;
  final bool file;
  final bool inFolder;

  /// The command it runs in its agent's terminal; none for a call that
  /// runs none there.
  final String? runs;

  /// What [runs] printed there; none for what the shell answers itself.
  final String? printed;

  final _By _by;

  /// What its agent's terminal shows of it; none for a call that runs no
  /// command.
  DemoRun? get ran => switch (runs) {
    final command? => (command: command, printed: printed),
    null => null,
  };

  /// It as its chat's thread gets it, by its id [id], at [at], in [folder],
  /// the chat's, [running] until its result comes.
  ToolCall made(
    String id,
    DateTime at, {
    required String folder,
    bool running = false,
  }) => switch (_by) {
    _By.claude => claudeCall(
      id,
      at,
      tool,
      kind,
      inFolder ? '$folder/$summary' : summary,
      file: file,
      running: running,
    ),
    _By.command => codexCommand(id, at, summary, running: running),
    _By.edit => codexEdit(id, at, summary),
  };
}

enum _By { claude, command, edit }

/// A turn a demo agent takes: its thinking, its calls and its reply, which
/// its chat's thread gets a beat apart as its agent's transcript gives them
/// (SPEC §9.7).
final class DemoTurn {
  const DemoTurn({this.thinking, this.calls = const [], required this.reply});

  /// Its thinking: Claude's in words, Codex's empty, as it keeps its own to
  /// itself; null for none.
  final String? thinking;

  final List<DemoCall> calls;
  final String reply;
}

/// A decision's settle, as its agent takes it on your answer: its thinking,
/// and its reply in its chat for each option.
final class DemoSettle {
  const DemoSettle({required this.thinking, required this.replies});

  final String thinking;
  final Map<String, String> replies;
}

/// What the demo's agents say as they answer (phone.md, *A demo*; A390),
/// every word written for its world: each chat's turn for the message you
/// send it, the turn Docs pass is at as the demo opens, the Allow?'s once
/// you answer it, each decision's settle and its reply to your note, the
/// page's reply to yours, and a new chat's turns.
abstract final class DemoScript {
  /// Each chat's turn for the first message you send it, by its chat.
  static const sends = <ChatId, DemoTurn>{
    DemoWorld.mapTilesId: DemoTurn(
      thinking:
          'The rounding is fixed, so what is left to check is every zoom '
          'between two whole ones.',
      calls: [
        DemoCall.claude(
          'Read',
          ToolKind.read,
          '/work/atlas/src/tiles/cache.ts',
          file: true,
        ),
      ],
      reply:
          'Every zoom between two whole ones keeps a key of its own now, '
          '14.25 and 14.75 too. The tile tests are all that is left.',
    ),
    DemoWorld.docsPassId: DemoTurn(
      thinking: '',
      calls: [
        DemoCall.edit('/work/harbor/docs/setup.md'),
        DemoCall.command(
          'npm run docs:check',
          printed: 'docs: 4 pages checked, 0 problems',
        ),
      ],
      reply:
          'setup.md names npm run dev now, and the docs check passes. The '
          'four pages are ready for the release.',
    ),
    DemoWorld.releaseNotesId: DemoTurn(
      thinking:
          'The layout waits on their answer. Until then, each change can '
          'still get its line.',
      calls: [
        DemoCall.claude(
          'Read',
          ToolKind.read,
          '/work/tide/CHANGES.md',
          file: true,
        ),
      ],
      reply:
          'Each of the twelve changes has its line now. Once you pick a '
          'layout in the decision, I will write them out that way.',
    ),
    DemoWorld.onboardingId: DemoTurn(
      thinking:
          'The page is out for review. Its steps should match the app as it '
          'is today.',
      calls: [
        DemoCall.claude(
          'Read',
          ToolKind.read,
          '/work/atlas/docs/welcome.html',
          file: true,
        ),
      ],
      reply:
          'I read the page again: its three steps match the app as it is. '
          'A note on any step tells me what to change there.',
    ),
    DemoWorld.searchId: DemoTurn(
      thinking: '',
      calls: [
        DemoCall.command(
          'npm run lint -- src/search',
          printed: '0 problems in src/search',
        ),
      ],
      reply:
          'The search code passes its lint, and three words still take '
          'about 40 ms to find.',
    ),
    DemoWorld.pricingTableId: DemoTurn(
      thinking: '',
      calls: [
        DemoCall.command(
          'npm run captures -- pricing',
          printed:
              'cards.light.png  cards.dark.png\n'
              'table.light.png  table.dark.png',
        ),
      ],
      reply:
          'Both layouts are captured again, in light and dark. The cards '
          'read best on a phone.',
    ),
  };

  /// The turn each chat at work as the demo opens is at, by its chat:
  /// what it runs comes back once a message of yours waits behind it, then
  /// its reply.
  static const ends = <ChatId, DemoTurn>{
    DemoWorld.docsPassId: DemoTurn(
      reply:
          'setup.md still names npm start, where the code has npm run dev. '
          'The other three pages match the code.',
    ),
  };

  /// Each Allow?'s turn once you allow it, by its id: the call it asked
  /// for, then its reply.
  static const allowed = <String, DemoTurn>{
    'tile-tests': DemoTurn(
      calls: [
        DemoCall.claude(
          'Bash',
          ToolKind.run,
          'Run the tile tests',
          runs: 'npm test -- tiles',
          printed: 'Tests: 42 passed, 42 total',
        ),
      ],
      reply:
          'The tile tests pass, all 42: zoom 14 and 14.5 keep keys of their '
          'own now.',
    ),
  };

  /// Each Allow?'s turn once you deny it, by its id: its reply, saying it
  /// won't.
  static const denied = <String, DemoTurn>{
    'tile-tests': DemoTurn(
      reply:
          'I will not run them, then. The fix is in src/tiles/cache.ts, for '
          'you to run the tile tests when you like.',
    ),
  };

  /// Each decision's settle on your answer, by its decision.
  static const settles = <DecisionId, DemoSettle>{
    DemoWorld.releaseNotesLayoutId: DemoSettle(
      thinking:
          'The layout is picked. I settle the decision on it, then write the '
          'notes that way.',
      replies: {
        'A':
            'Settled on A, one list, newest first. Writing the 2.4 notes '
            'that way.',
        'B':
            'Settled on B, grouped by area. Writing the 2.4 notes under '
            'maps, sharing and accounts.',
      },
    ),
  };

  /// Each decision's reply to a note of yours on it, by its decision.
  static const decisionReplies = <DecisionId, String>{
    DemoWorld.releaseNotesLayoutId:
        'Noted. Whichever layout you pick, the notes will keep that.',
    DemoWorld.searchMatchId:
        'Noted. I will keep it in mind for the next change to the matcher.',
  };

  /// Each page's reply to a note of yours on it, by its page.
  static const pageReplies = <PageId, String>{
    DemoWorld.welcomePageId:
        'Good point. I will work it into the next version of the page.',
    DemoWorld.searchReviewId:
        'Good point. I will take it into the next commit, and answer here '
        'once it is in.',
  };

  /// The reply its agent gives your note on a page or a decision the script
  /// names none for.
  static const noted = 'Noted. I will keep it in mind.';

  /// A new chat's turn for its task, by its agent: a look around its
  /// folder, then a reply saying the demo stops there.
  static DemoTurn starts(AgentKind kind) => kind == AgentKind.codex
      ? const DemoTurn(
          thinking: '',
          calls: [
            DemoCall.command('ls'),
            DemoCall.command(
              "sed -n '1,80p' README.md",
              printed: '# A made-up project, for the demo',
            ),
          ],
          reply: _starts,
        )
      : const DemoTurn(
          thinking:
              'A first look around the project, to see where the task '
              'fits.',
          calls: [
            DemoCall.claude(
              'Read',
              ToolKind.read,
              'README.md',
              file: true,
              inFolder: true,
            ),
          ],
          reply: _starts,
        );

  static const _starts =
      'I have looked around the project. In this demo my answers come from '
      'a script, so this is as far as I go: on your own PC, I would start on '
      'your task now.';

  /// A chat's turn for each message after the one its script answers, by
  /// its agent.
  static DemoTurn again(AgentKind kind) => DemoTurn(
    thinking: kind == AgentKind.codex
        ? ''
        : 'The script has given this chat its answer already.',
    reply:
        'In this demo my answers come from a script, and this chat has had '
        'its own. On your own PC, I would take this on now.',
  );
}
