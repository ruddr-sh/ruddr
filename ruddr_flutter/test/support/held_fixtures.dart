import 'package:ruddr_flutter/src/backend/fake_backend.dart';
import 'package:ruddr_flutter/src/model/background_run.dart';
import 'package:ruddr_flutter/src/model/chat.dart';
import 'package:ruddr_flutter/src/model/thread.dart';

import 'fixtures.dart';

// What design page 150 draws of what runs under an agent, made up: Release
// desk, in kestrel, at rest with eight commands left running, and Review
// drawings, at work with two subagents and three commands beside its step.

abstract final class HeldPage {
  /// When the page is drawn: Friday 6 November 2026, at 15:01.
  static final drawnAt = DateTime(2026, 11, 6, 15, 1);

  /// A time on the page's day.
  static DateTime at(int hour, int minute) =>
      DateTime(2026, 11, 6, hour, minute);

  /// A time on the day before it.
  static DateTime dayBefore(int hour, int minute) =>
      DateTime(2026, 11, 5, hour, minute);

  /// A command left running [since], [words] its agent's own for it.
  static BackgroundCommand command(String id, String words, DateTime since) =>
      BackgroundCommand(id: id, words: words, code: false, since: since);

  /// The one command of `#rest`'s With one.
  static final driveWatch = command(
    'drive',
    'Tell me if drive C: falls under 30 GB',
    at(12, 26),
  );

  /// The eight of `#rest`, the oldest first.
  static final eight = BackgroundRuns([
    command(
      'machines',
      'Tell me once the build machines take a run again, asking once an hour',
      dayBefore(11, 1),
    ),
    command(
      'disk',
      'Keep the disk with room: clear stale test caches when under 40 GB',
      dayBefore(11, 1),
    ),
    command(
      'copies',
      'Clear our finished copies each hour, as you approved',
      dayBefore(11, 1),
    ),
    command(
      'compact',
      "Compact the team at each window's end until 10 November",
      dayBefore(11, 1),
    ),
    command(
      'scripts',
      'Keep a copy of my scripts and notes out of /tmp, each hour',
      dayBefore(11, 1),
    ),
    command(
      'week',
      "Tell me once a week's limit reaches 70%",
      dayBefore(21, 35),
    ),
    command('memory', 'Tell me if the PC runs short of memory', at(11, 57)),
    driveWatch,
  ]);

  /// A subagent that has run for [seconds], on [words].
  static Subagent subagent(
    String id,
    String words, {
    String type = 'Explore',
    required int seconds,
  }) => Subagent(
    id: id,
    type: type,
    words: words,
    model: 'Haiku 5.5',
    since: drawnAt.subtract(Duration(seconds: seconds)),
  );

  /// The two subagents of `#work`, the oldest first, and the three commands
  /// its agent left running.
  static final map = subagent(
    'map',
    'Map the review pane as built',
    seconds: 15,
  );
  static final styles = subagent(
    'styles',
    "Extract the viewer's styles",
    seconds: 14,
  );
  static final three = [
    command('wake', 'Tell me when wake 336 comes', at(14, 57)),
    command('serve', 'Serve the page as I draw it', at(14, 58)),
    command('captures', "Take the review's captures at 1920", at(14, 59)),
  ];

  /// Where those two are now: what each reads, and its tokens.
  static const twoAt = <String, SubagentAt>{
    'map': (step: StepWords('Reading review_pane.dart'), tokens: 36600),
    'styles': (
      step: StepWords("Looking for the viewer's tokens"),
      tokens: 33500,
    ),
  };

  /// The six subagents of With six, the oldest first, and the tokens the page
  /// draws of the four that have a line.
  static final six = [
    subagent('map', 'Map the review pane as built', seconds: 105),
    subagent('styles', "Extract the viewer's styles", seconds: 104),
    subagent('heads', 'Find what each head of the pane says', seconds: 31),
    subagent(
      'order',
      "Order the pane's parts for one screen",
      type: 'Plan',
      seconds: 22,
    ),
    subagent('tests', "Read the pane's own tests", seconds: 12),
    subagent('words', 'List every word the pane says', seconds: 9),
  ];
  static const sixAt = <String, SubagentAt>{
    'map': (step: null, tokens: 61000),
    'styles': (step: null, tokens: 52800),
    'heads': (step: null, tokens: 18300),
    'order': (step: null, tokens: 12700),
  };

  /// Release desk at rest, [runs] left running.
  static Chat desk(BackgroundRuns runs) => Chat(
    id: const ChatId(41),
    name: 'Release desk',
    project: Projects.kestrel.name,
    projectId: Projects.kestrel.id,
    palette: Projects.kestrel.palette,
    folder: Projects.kestrel.folder,
    latest: 'Close the sixth to new units and say what the seventh holds.',
    latestAt: at(13, 16),
    seed: 'rd41',
    word: 'done',
    machineAtWork: false,
    background: runs,
  );

  /// Release desk with a turn open for 4 minutes 12, on the step the page draws,
  /// [runs] beside it.
  static Chat deskAtWork(BackgroundRuns runs) => desk(runs).copyWith(
    state: AgentState.working,
    word: 'working',
    machineAtWork: true,
    latestAt: at(15, 1),
    since: drawnAt.subtract(const Duration(minutes: 4, seconds: 12)),
    step: const StepWords('Drawing what a chat shows of its commands'),
  );

  /// Review drawings at work since 14:54:44, on the step the page draws, [runs]
  /// beside it.
  static Chat drawings(BackgroundRuns runs) => Chat(
    id: const ChatId(42),
    name: 'Review drawings',
    project: Projects.kestrel.name,
    projectId: Projects.kestrel.id,
    palette: Projects.kestrel.palette,
    folder: Projects.kestrel.folder,
    latest: step,
    latestAt: at(15, 1),
    seed: 'rv42',
    state: AgentState.working,
    word: 'working',
    machineAtWork: true,
    status: step,
    since: drawnAt.subtract(const Duration(minutes: 6, seconds: 16)),
    step: const StepWords(step),
    background: runs,
  );

  /// The call that started [subagent], which its agent waits for, as its step.
  static StepCall starts(Subagent subagent) => StepCall(
    ToolCall(
      id: 'starts-${subagent.id}',
      at: subagent.since!,
      name: 'Agent',
      kind: ToolKind.agent,
      summary: subagent.words,
      summaryCode: false,
      running: true,
    ),
    run: subagent.id,
  );

  /// What Review drawings' agent does now.
  static const step = 'Listing the captures each review capture test takes';

  static final _threads = <ChatId, List<ThreadItem>>{
    const ChatId(41): [
      AgentMessage(
        id: 'desk-main',
        at: at(13, 4),
        text:
            'The first two parts are on main. The fourth goes to you next, '
            'with the third inside it.',
      ),
      YourMessage(
        id: 'desk-ask',
        at: at(13, 16),
        text: 'Close the sixth to new units and say what the seventh holds.',
      ),
    ],
    const ChatId(42): [
      YourMessage(
        id: 'drawings-ask',
        at: at(14, 55),
        text: "Draw the review's pane in our look.",
      ),
      AgentMessage(
        id: 'drawings-maps',
        at: at(14, 56),
        text:
            "I'm mapping what the app draws now and what the viewer does, each "
            'by a subagent, while I list the captures to draw from.',
      ),
      ToolCall(
        id: 'drawings-read',
        at: at(14, 57),
        name: 'Read',
        summary: "Read the pane's own tests",
      ),
    ],
  };

  /// [chat], as [desk] or [drawings] makes it, first among the shell's chats at
  /// rest, its thread the page's or [items], its subagents where [subagentsAt]
  /// has them.
  static FakeBackend backend(
    Chat chat, {
    Map<String, SubagentAt> subagentsAt = const {},
    List<ThreadItem>? items,
  }) {
    final backend = FakeBackend(
      chats: [chat, ...ChatState.atRest],
      threads: {chat.id: items ?? _threads[chat.id]!},
    );
    if (subagentsAt.isNotEmpty) backend.tellSubagents(chat.id, subagentsAt);
    return backend;
  }
}
