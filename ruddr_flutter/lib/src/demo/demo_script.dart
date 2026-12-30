import '../model/chat.dart';
import '../model/decision.dart';
import '../model/page.dart';
import '../model/thread.dart';
import 'demo_files.dart';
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
    this.writes,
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
      writes = null,
      _by = _By.command;

  /// Codex's patch of the file at [summary].
  const DemoCall.edit(this.summary, {this.writes})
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

  /// What an edit of the file at [summary] puts in the place of what, which
  /// Files shows from then on; none for a call that changes no file.
  final ({String was, String now})? writes;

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
        DemoCall.edit(
          '/work/harbor/docs/setup.md',
          writes: (was: 'npm start', now: 'npm run dev'),
        ),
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
          '/work/tide/CHANGELOG.md',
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

  /// The turn that answers the first message you send a chat whose decision
  /// has settled by then, in the place of its own ([sends]), by the decision
  /// and the option it settled on (A651).
  static const sendsOnceSettled = <DecisionId, Map<String, DemoTurn>>{
    DemoWorld.releaseNotesLayoutId: {
      'A': DemoTurn(
        thinking:
            'They picked one list, newest first. The three changes people '
            'notice go on top.',
        calls: [
          DemoCall.claude(
            'Edit',
            ToolKind.edit,
            '/work/tide/CHANGELOG.md',
            file: true,
            writes: (was: _changelogTop, now: _changelogAsList),
          ),
        ],
        reply:
            'The 2.4 notes are in CHANGELOG.md, as the one list you picked, '
            'with the three changes you would notice on top.',
      ),
      'B': DemoTurn(
        thinking:
            'They picked the notes grouped by area: maps, sharing and '
            'accounts.',
        calls: [
          DemoCall.claude(
            'Edit',
            ToolKind.edit,
            '/work/tide/CHANGELOG.md',
            file: true,
            writes: (was: _changelogTop, now: _changelogByArea),
          ),
        ],
        reply:
            'The 2.4 notes are in CHANGELOG.md, grouped by area as you '
            'picked: maps, sharing and accounts.',
      ),
    },
  };

  /// The top of tide's changelog, and with 2.4's notes under it, as each
  /// option's capture lays them out.
  static const _changelogTop = '# Changelog\n';
  static const _changelogAsList =
      '''
$_changelogTop
## 2.4

- **Maps open twice as fast**
- **Share a route with a link**
- **Sign in with a passkey**
- The scale follows your units
- Labels no longer overlap
- Zoom keeps your place
- A long route draws whole
- Links open on the right day
- A shared route keeps its name
- Guests see the legend
- Your photo loads once
- Signing out clears the map
''';
  static const _changelogByArea =
      '''
$_changelogTop
## 2.4

### Maps

- **Maps open twice as fast**
- The scale follows your units
- Labels no longer overlap
- Zoom keeps your place
- A long route draws whole

### Sharing

- **Share a route with a link**
- Links open on the right day
- A shared route keeps its name
- Guests see the legend

### Accounts

- **Sign in with a passkey**
- Your photo loads once
- Signing out clears the map
''';

  /// Each chat's answer to your first message in a side thread of it, by its
  /// chat (A651).
  static const threads = <ChatId, String>{
    DemoWorld.mapTilesId:
        'In this thread, then: the key is made in one place, cacheKey in '
        'src/tiles/cache.ts, and nothing else rounds the zoom.',
    DemoWorld.docsPassId:
        'In this thread, then: usage.md, faq.md and changes.md match the '
        'code. Only setup.md had something to mend.',
    DemoWorld.releaseNotesId:
        'In this thread, then: three of the twelve changes are ones you '
        'would notice, and the other nine are small fixes.',
    DemoWorld.onboardingId:
        'In this thread, then: the team has landed the empty map hint, has '
        'the sample layers in review, and works on the sign-up hint.',
    DemoWorld.searchId:
        'In this thread, then: a word matches wherever it stands in the '
        'text, and every word you type has to be there.',
    DemoWorld.pricingTableId:
        'In this thread, then: the cards stack by plan on a phone, and the '
        'table scrolls sideways there.',
  };

  /// The answer to every other message of yours in a side thread.
  static const threadAgain =
      'In this demo my answers come from a script, and it has none for this '
      'one. On your own PC, I would answer you here, in this thread.';

  /// The answer to a question of yours on a chat's State, by its block; the
  /// one for every message after the script's own for a block with none.
  static const stateAnswers = <String, String>{
    'now':
        'The reviewer is on its loader now, then on its tests. It lands once '
        'both pass.',
    'welcome':
        'One unit has landed, one is in review and the sign-up hint is under '
        'way. The page they lead to waits for your notes.',
    'invites':
        'It comes after the welcome flow: a link that brings someone to a '
        'map, for them to look or to edit.',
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
              printed: DemoFiles.readmeLine,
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

  /// The words of an answer the script has none of its own for.
  static const scripted =
      'In this demo my answers come from a script, and it has none for this '
      'one. On your own PC, I would answer you now.';

  static const _starts =
      'I have looked around the project. In this demo my answers come from '
      'a script, so this is as far as I go: on your own PC, I would start on '
      'your task now.';

  /// What each of the demo's roles tells its agent, by the role's name, for
  /// you to read and change there (A651).
  static const roles = <String, String>{
    'coordinator':
        'You coordinate a team. Split the task into units, give each to a '
        'member, and have each reviewed before it lands.\n\n'
        'Keep the state of the work on your chat, and open a decision where '
        'the choice is not yours.\n',
    'implementer':
        'You implement the unit your coordinator gives you, within its '
        'scope, with a test for what it changes.\n\n'
        'Hand it in once its tests pass, and say what is left open.\n',
    'reviewer':
        'You review each unit as its implementer hands it in: read the '
        'change, run its tests, and look for what they miss.\n\n'
        'Pass it, or say what has to change and why.\n',
  };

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
