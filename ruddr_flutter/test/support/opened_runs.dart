import 'package:flutter/rendering.dart' show RenderParagraph;
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_flutter/src/backend/fake_backend.dart';
import 'package:ruddr_flutter/src/model/background_opened.dart';
import 'package:ruddr_flutter/src/model/background_run.dart';
import 'package:ruddr_flutter/src/model/chat.dart';
import 'package:ruddr_flutter/src/model/thread.dart';
import 'package:ruddr_flutter/src/shell/command_run.dart' show CommandRunShows;
import 'package:ruddr_flutter/src/shell/files_view.dart' show filesFindPause;
import 'package:ruddr_flutter/src/shell/run_now_line.dart';
import 'package:ruddr_flutter/src/shell/run_opened.dart';
import 'package:ruddr_flutter/src/widgets/buttons.dart';
import 'package:ruddr_flutter/src/widgets/follows_foot.dart' show FollowsFoot;
import 'package:ruddr_flutter/src/widgets/found_words.dart';
import 'package:ruddr_flutter/src/widgets/jump_button.dart';
import 'package:ruddr_flutter/src/widgets/still_list.dart' show StillItem;

import 'agents.dart' show grok;
import 'held_fixtures.dart';
import 'in_background.dart';
import 'keys.dart';
import 'motion.dart';
import 'routines.dart' show textsIn;
import 'side_lines.dart' show sidePanel;

// What a click on something that runs under an agent opens (A766; design page
// 150, *What a click opens*): a subagent's run and a command, made up, and how the
// tests find them.

abstract final class OpenedRuns {
  static const drawings = ChatId(42);
  static const desk = ChatId(41);

  /// What Review drawings' agent asked of its subagent `map`.
  static final asked = FromAgent(
    id: 'map-asked',
    at: DateTime(2026, 11, 6, 15, 0, 45),
    text:
        "Map what the review's pane draws now: each part, its file, its sizes.",
    terminal: 't42',
    name: 'Review drawings',
    chat: drawings,
  );

  static final _steps = <ThreadItem>[
    ToolCall(
      id: 'map-looks',
      at: DateTime(2026, 11, 6, 15, 0, 48),
      name: 'Grep',
      kind: ToolKind.search,
      summary: "Look for the pane's widgets",
    ),
    ToolCall(
      id: 'map-pane',
      at: DateTime(2026, 11, 6, 15, 0, 51),
      name: 'Read',
      kind: ToolKind.read,
      files: const ['lib/src/shell/review_pane.dart'],
    ),
    ToolCall(
      id: 'map-rows',
      at: DateTime(2026, 11, 6, 15, 0, 54),
      name: 'Read',
      kind: ToolKind.read,
      files: const ['lib/src/shell/review_rows.dart'],
    ),
  ];

  /// What `map` wrote so far in `#open-sub`, and in `#open-done`.
  static const soFar =
      "The pane is one list with three heads. I read each head's own sizes "
      'next.';
  static const atLast =
      'The pane is one list with three heads, each with sizes of its own. Its '
      'parts, their files and their sizes are in the table below.';

  /// What `map` says under [id], at 15:00 and [second].
  static AgentMessage says(String id, String text, {int second = 57}) =>
      AgentMessage(
        id: id,
        at: DateTime(2026, 11, 6, 15, 0, second),
        text: text,
      );

  static final itemsSoFar = [asked, ..._steps, says('map-says', soFar)];
  static final itemsAtLast = [asked, ..._steps, says('map-says', atLast)];

  /// `map` as it stands in `#open-sub`, 15 s in.
  static final running = SubagentRun(
    HeldPage.map,
    at: (step: const StepWords('Reading review_pane.dart'), tokens: 36600),
  );

  /// `map` once it ended at 15:01, [how], after 2 min 10 s and 58.2k tokens.
  static SubagentRun ended(RunEnding how, {String? why}) => SubagentRun(
    HeldPage.subagent('map', 'Map the review pane as built', seconds: 130),
    at: (step: null, tokens: 58200),
    end: RunEnd(how, at: HeldPage.drawnAt, why: why),
  );

  /// The two calls of `#open-done`, whose subagents ended.
  static final started = <ThreadItem>[
    _start(
      'start-map',
      'Map the review pane as built',
      const CallRun(
        'map',
        type: 'Explore',
        end: RunEnd(RunEnding.done),
        tokens: 58200,
        took: Duration(minutes: 2, seconds: 10),
      ),
    ),
    _start(
      'start-styles',
      "Extract the viewer's styles",
      const CallRun(
        'styles',
        type: 'Explore',
        end: RunEnd(RunEnding.done),
        tokens: 41900,
        took: Duration(minutes: 1, seconds: 32),
      ),
    ),
  ];

  static ToolCall _start(
    String id,
    String words,
    CallRun run, {
    String? callId,
  }) => ToolCall(
    id: id,
    at: HeldPage.at(14, 57),
    name: 'Agent',
    kind: ToolKind.agent,
    summary: words,
    callId: callId,
    starts: run,
  );

  /// The call [callId] that started `map`, which its agent went on without.
  static ToolCall wentOnWithout({required String callId}) => _start(
    'start-map',
    'Map the review pane as built',
    const CallRun('map', type: 'Explore'),
    callId: callId,
  );

  /// The call that started `styles`, which failed as [why] says.
  static ToolCall failed(String why) => _start(
    'start-styles',
    "Extract the viewer's styles",
    CallRun(
      'styles',
      type: 'Explore',
      end: RunEnd(RunEnding.failed, why: why),
      tokens: 41900,
      took: const Duration(minutes: 1, seconds: 32),
    ),
  );

  /// Review drawings' thread in `#open-done`: [calls], then what its agent says
  /// of them.
  static List<ThreadItem> thread(List<ThreadItem> calls) => [
    YourMessage(
      id: 'drawings-ask',
      at: HeldPage.at(14, 55),
      text: "Draw the review's pane in our look.",
    ),
    ...calls,
    AgentMessage(
      id: 'drawings-both',
      at: HeldPage.at(15, 3),
      text: 'Both are in. The pane has three heads, so I draw one head first.',
    ),
  ];

  /// The command of `#open-cmd`, as its view has it, having [printed] that.
  static CommandRun machines({
    String printed = refused,
    RunEnd? end,
    RunRecord record = RunRecord.live,
  }) => CommandRun(
    HeldPage.eight.commands.first,
    command: 'python3 -I machines-watch.py',
    printed: printed,
    end: end,
    record: record,
  );
  static const refused =
      '28 11:01 refused: could not start the job:\n'
      'HTTP 422: the machines are off for this repository.';

  /// Review drawings at work, with its two subagents beside it, `map`'s run as
  /// [run] says, with [items] in it, or as `#open-sub` has it.
  static FakeBackend atWork({SubagentRun? run, List<ThreadItem>? items}) =>
      HeldPage.backend(
        HeldPage.drawings(BackgroundRuns([HeldPage.map, HeldPage.styles])),
        subagentsAt: HeldPage.twoAt,
      )..tellRun(drawings, run ?? running, items: items ?? itemsSoFar);

  /// Release desk at rest with its eight commands, the oldest of them [command].
  static FakeBackend withCommand(CommandRun command) =>
      HeldPage.backend(HeldPage.desk(HeldPage.eight))
        ..tellCommandRun(desk, command);

  /// The oldest of the eight commands, and twenty that came after it, more than the
  /// list has room for.
  static List<BackgroundCommand> get oldestAndTwenty => [
    HeldPage.eight.commands.first,
    for (var n = 1; n <= 20; n++)
      HeldPage.command(
        'newer-$n',
        'Watch the tide at berth $n',
        HeldPage.at(12, n),
      ),
  ];

  /// The page's backend on [chat], its agent a Grok, which its server describes.
  static FakeBackend withGrok(Chat chat) =>
      HeldPage.backend(chat.copyWith(kind: grok.kind))
        ..described = FakeAgents.withGrok;

  /// [count] messages of `map`'s, a second apart, each saying its number, after
  /// what it was asked.
  static List<ThreadItem> long(int count) => [
    asked,
    for (var n = 1; n <= count; n++)
      AgentMessage(
        id: 'part-$n',
        at: asked.at.add(Duration(milliseconds: 20 * n)),
        text: 'Part $n of the pane is read.',
      ),
  ];
}

/// The subagent's run that shows opened, in the side panel or on the phone's
/// screen.
final runOpened = find.byType(SubagentRunShows);

/// What the command unfolded in the list shows under its row, and the box what it
/// printed scrolls in.
final commandOpened = find.byType(CommandRunShows);
final printedBox = find.descendant(
  of: commandOpened,
  matching: find.byType(FollowsFoot),
);

/// The row of the command [id] in the list, with what it shows unfolded.
Finder commandRow(String id) =>
    find.byWidgetPredicate((widget) => widget is StillItem && widget.id == id);

/// What the side panel's head says over the run opened, as it's drawn: its name,
/// and what it is; … after one that's cut short.
List<String> runHeadReads(WidgetTester tester) {
  final foot = tester.getRect(runOpened).top;
  final words = find
      .descendant(of: sidePanel, matching: find.byType(Text))
      .hitTestable();
  return [
    for (var at = 0; at < words.evaluate().length; at++)
      if (tester.getRect(words.at(at)).bottom <= foot)
        '${tester.widget<Text>(words.at(at)).data}'
            '${tester.renderObject<RenderParagraph>(words.at(at)).didExceedMaxLines ? '…' : ''}',
  ];
}

/// What the last line of the run opened says, text by text.
List<String> runLineReads(WidgetTester tester) =>
    textsIn(tester, find.byType(RunNowLine));

/// [text] in the run opened.
Finder inRun(String text) =>
    find.descendant(of: runOpened, matching: find.textContaining(text));

/// The ink of the last line of the run opened that reads [text].
Color? inkOf(WidgetTester tester, Finder text) =>
    tester.widget<Text>(text).style?.color;

/// ‹ in the side panel's head, by where it says it goes back to.
Finder backTo(String place) => find.byWidgetPredicate(
  (widget) => widget is IconButtonGhost && widget.label == 'Back to $place',
);

/// Clicks [finder], and waits out what it moves.
Future<void> clickRun(WidgetTester tester, Finder finder) async {
  await tester.tap(finder);
  await letHeld(tester);
}

/// The scroll of the run, or the command, opened, how far from its foot.
double fromFoot(WidgetTester tester, Finder opened) {
  final position = tester
      .state<ScrollableState>(
        find.descendant(of: opened, matching: find.byType(Scrollable)).first,
      )
      .position;
  return opened == runOpened
      ? position.pixels - position.minScrollExtent
      : position.maxScrollExtent - position.pixels;
}

/// What the oldest line of what the command opened printed says, of those its view
/// holds, under the … that stands for those before.
String oldestPrinted(WidgetTester tester) {
  final texts = textsIn(tester, commandOpened);
  return texts[texts.indexOf('…') + 1].split('\n').first;
}

/// What the line says that stands at the top of the box of what a command printed.
String lineRead(WidgetTester tester) {
  final top = tester.getRect(printedBox).topLeft + const Offset(0, 1);
  final drawn = tester.renderObjectList<RenderParagraph>(
    find.descendant(of: commandOpened, matching: find.byType(RichText)),
  );
  final text = drawn.firstWhere((text) {
    final down = text.globalToLocal(top).dy;
    return down >= 0 && down < text.size.height;
  });
  final words = text.text.toPlainText();
  final at = text
      .getPositionForOffset(Offset(0, text.globalToLocal(top).dy))
      .offset;
  return words
      .substring(at == 0 ? 0 : words.lastIndexOf('\n', at - 1) + 1)
      .split('\n')
      .first;
}

/// To the latest, over what [opened] shows.
Finder latestIn(Finder opened) => find.descendant(
  of: opened,
  matching: find.byWidgetPredicate(
    (widget) => widget is JumpButton && widget.label == 'To the latest',
  ),
);

/// Drags what [opened] shows [by] up from where it is, and lets it rest.
Future<void> dragUp(WidgetTester tester, Finder opened, double by) async {
  await tester.drag(opened, Offset(0, by));
  await tester.pump(motionLimit);
  await tester.pump();
}

/// How far down the run opened the message that says [text] stands.
double runStandsAt(WidgetTester tester, String text) =>
    tester.getRect(inRun(text)).top - tester.getRect(runOpened).top;

/// What one of [OpenedRuns.long]'s messages says whose top is in the view of the
/// run opened. How far that is from its foot isn't told where it opens up in it:
/// the list only estimates what it hasn't drawn below.
String partInView(WidgetTester tester) => textsIn(tester, runOpened).firstWhere(
  (text) =>
      text.startsWith('Part ') &&
      runStandsAt(tester, text) >= 0 &&
      runStandsAt(tester, text) < tester.getSize(runOpened).height,
);

/// The word its Find took the run opened to, in the window; null while none
/// shows.
Rect? strongInRun(WidgetTester tester) {
  final run = tester.renderObject<RenderBox>(runOpened);
  return switch (RenderFoundWords.strongIn(run)) {
    final word? => MatrixUtils.transformRect(run.getTransformTo(null), word),
    null => null,
  };
}

/// Whether the word its Find is on stands in the message that says [text].
bool foundInRun(WidgetTester tester, String text) {
  final word = strongInRun(tester);
  return word != null &&
      tester.getRect(inRun(text)).inflate(2).contains(word.center);
}

/// Whether the run's Find has the keys.
bool runFindHasKeys(WidgetTester tester) =>
    tester.widget<EditableText>(runFindWords).focusNode.hasFocus;

/// Where you type what the run's Find looks for.
Finder get runFindWords => find.descendant(
  of: find.byType(RunHead),
  matching: find.byType(EditableText),
);

/// Clicks in the run opened, presses Ctrl+F and types [words], waiting until it
/// looks for them.
Future<void> lookInRun(WidgetTester tester, String words) async {
  await tester.tapAt(tester.getCenter(runOpened));
  await tester.pump();
  await pressKey(tester, LogicalKeyboardKey.keyF, ctrl: true);
  await letHeld(tester);
  await tester.enterText(runFindWords, words);
  await tester.pump(filesFindPause);
  await tester.pump();
}
