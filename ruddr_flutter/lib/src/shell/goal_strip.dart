import 'dart:async';

import 'package:flutter/widgets.dart';
import 'package:hooks_riverpod/hooks_riverpod.dart';

import '../backend/backend.dart';
import '../model/chat.dart';
import '../model/goals.dart';
import '../model/review.dart' show linesLabel;
import '../theme/palette.dart';
import '../theme/text_size.dart';
import '../theme/tokens.dart';
import '../widgets/buttons.dart';
import '../widgets/glyph.dart';
import '../widgets/whole_line.dart';
import 'context_donut.dart' show tokensLabel;
import 'draft_sync.dart' show newSendId;
import 'time.dart';

/// What a strip says of where its goal or loop stands, after its words
/// (design page 96's `.gs`): [lead] muted, then [strong] in the second ink,
/// or the negative's where it's [bad], as "Checked twice, **not met**",
/// "**Paused**", "**Stalled**".
typedef StripSays = ({String lead, String strong, bool bad});

/// Where [goal] stands, as its strip says it (design page 96, *Each
/// agent's, as it stands*; goals.md, *It stands on the box's head*): Set,
/// before Claude's first check; checked and not met, with how many times;
/// waiting for your message after a resume; Grok's and Codex's working with
/// its time and tokens, or paused; stalled, when Grok paused it itself or
/// Codex can't go on; Codex's past its budget, its tokens against it. None
/// for a state this app doesn't know.
StripSays? goalSays(ChatGoal goal) => switch (goal.state) {
  null => null,
  GoalState.unchecked => (lead: 'Set', strong: '', bad: false),
  GoalState.checking => (
    lead: '${_checkedLabel(goal.checks)}, ',
    strong: 'not met',
    bad: false,
  ),
  GoalState.waiting => (lead: '', strong: 'Waits for your message', bad: false),
  GoalState.working => (lead: _workingLabel(goal), strong: '', bad: false),
  GoalState.paused when goal.pausedBy == GoalActor.program => (
    lead: '',
    strong: 'Stalled',
    bad: true,
  ),
  GoalState.paused => (lead: '', strong: 'Paused', bad: false),
  GoalState.blocked => (lead: '', strong: 'Stalled', bad: true),
  // To the tenth of a thousand, as a goal ends just past its budget.
  GoalState.overBudget => switch ((goal.tokens, goal.budget)) {
    (final tokens?, final budget?) => (
      lead: '',
      strong: '${linesLabel(tokens)} of ${linesLabel(budget)} tokens',
      bad: true,
    ),
    _ => null,
  },
};

/// Where [loop] stands, as its strip says it (design page 96, rule 8):
/// how often it runs, or "When it sees fit", or its agent's own words for
/// a schedule with no interval, and its next firing.
StripSays loopSays(ChatLoop loop) {
  final every = switch ((loop.everySeconds, loop.schedule)) {
    (final seconds?, _) => everyLabel(seconds),
    (null, final schedule?) when schedule.trim().isNotEmpty => schedule.trim(),
    _ => everyLabel(null),
  };
  return switch (loop.nextAt) {
    final next? => (
      lead: '$every, ',
      strong: 'next at ${hourLabel(next)}',
      bad: false,
    ),
    null => (lead: every, strong: '', bad: false),
  };
}

/// A goal its agent works toward, as its strip says it with the time and
/// the tokens its agent counts: "Working, 3 min · 41k tokens".
String _workingLabel(ChatGoal goal) {
  final working = switch (goal.workedMs) {
    final ms? => 'Working, ${spanLabel(Duration(milliseconds: ms))}',
    null => 'Working',
  };
  return switch (goal.tokens) {
    final tokens? => '$working · ${tokensLabel(tokens)} tokens',
    null => working,
  };
}

/// How many times Claude checked a goal, as its strip says it: once,
/// twice, then the count.
String _checkedLabel(int? checks) => switch (checks) {
  null || <= 1 => 'Checked once',
  2 => 'Checked twice',
  final count => 'Checked $count times',
};

/// [chat]'s goal and its loop, each as it stands, on its box's head (design
/// page 96, rules 3 and 8; goals.md, *It stands on the box's head*): the
/// goal's, then the loop's, each a [GoalStrip]. Nothing while it has
/// neither.
class GoalStrips extends StatelessWidget {
  const GoalStrips({super.key, required this.chat, this.goal, this.loop});

  final ChatId chat;
  final ChatGoal? goal;
  final ChatLoop? loop;

  @override
  Widget build(BuildContext context) => Column(
    mainAxisSize: MainAxisSize.min,
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      if (goal case final goal?) GoalStrip.goal(chat: chat, goal: goal),
      if (loop case final loop?) GoalStrip.loop(chat: chat, loop: loop),
    ],
  );
}

/// A goal or a loop as it stands, on its box's head (design page 96's
/// `.glstrip`): its icon, its words, cut short first, where it stands,
/// and its actions at its end, which keep their place whatever it says,
/// on a line over what you type, reaching out to the box's sides. Each
/// action types its agent's own command, `/goal pause`, `/goal resume`,
/// `/goal clear`, leaving what you write in the box; a loop's Stop, which
/// no command takes, asks its agent in words that name it, sent as its
/// stop ([stopLoopWords]).
class GoalStrip extends ConsumerWidget {
  const GoalStrip.goal({
    super.key,
    required this.chat,
    required ChatGoal this.goal,
  }) : loop = null;

  const GoalStrip.loop({
    super.key,
    required this.chat,
    required ChatLoop this.loop,
  }) : goal = null;

  final ChatId chat;

  /// The goal it stands for, or the loop.
  final ChatGoal? goal;
  final ChatLoop? loop;

  /// How tall its line is, and how far it reaches past the box's words: up
  /// into the box's padding, out to each side, and the room under it
  /// before them (design page 96's `.glstrip` margin, `-3px -4px 2px
  /// -7px`).
  static const height = 30.0;
  static const _up = 3.0;
  static const _start = 7.0;
  static const _end = 4.0;
  static const _under = 2.0;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final palette = Palette.of(context);
    final goal = this.goal;
    final loop = this.loop;
    // Each goes straight to its agent, leaving what you write in the box as
    // it is, never as a message of yours.
    void type(String words, {bool stopsLoop = false}) =>
        unawaited(_typeIn(ref, chat, words, stopsLoop: stopsLoop));
    final (glyph, words, says, actions) = switch ((goal, loop)) {
      (final goal?, _) => (
        Glyphs.goal,
        goal.objective,
        goalSays(goal),
        [
          for (final action in goal.actions)
            (
              label: switch (action) {
                GoalAction.pause => 'Pause',
                GoalAction.resume => 'Resume',
                GoalAction.clear => 'Clear',
              },
              go: () => type(goalActionCommand(action)),
            ),
        ],
      ),
      (_, final loop?) => (
        Glyphs.loop,
        loop.prompt,
        loopSays(loop),
        [
          (
            label: 'Stop',
            go: () => type(stopLoopWords(loop.prompt), stopsLoop: true),
          ),
        ],
      ),
      _ => throw StateError('A strip stands for a goal or a loop.'),
    };
    final stands = says == null
        ? null
        : Text.rich(
            TextSpan(
              children: [
                if (says.lead.isNotEmpty)
                  TextSpan(
                    text: says.lead,
                    style: TextStyle(color: palette.ink3),
                  ),
                if (says.strong.isNotEmpty)
                  TextSpan(
                    text: says.strong,
                    style: TextStyle(
                      fontWeight: FontWeight.w500,
                      color: says.bad ? palette.negative : palette.ink2,
                    ),
                  ),
              ],
            ),
          );
    // Where it stands takes a line of its own under its words where the
    // phone's text is larger, which leaves them too little beside it (A496).
    final under = stands != null && TextSize.larger(context);
    final tall =
        TextSize.box(context, height) +
        (under ? TextSize.line(context, FontSizes.s) : 0);
    final row = Container(
      height: tall,
      padding: const EdgeInsetsDirectional.only(start: _start, end: _end),
      decoration: BoxDecoration(
        border: Border(bottom: BorderSide(color: palette.line)),
      ),
      child: DefaultTextStyle.merge(
        style: TextStyle(
          fontSize: FontSizes.s,
          height: Fonts.height,
          color: palette.ink2,
        ),
        maxLines: 1,
        softWrap: false,
        overflow: TextOverflow.ellipsis,
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              spacing: 8,
              children: [
                Expanded(
                  child: Row(
                    spacing: 8,
                    children: [
                      Glyph(glyph, size: 14, color: palette.ink),
                      // Its words give way first; where it stands keeps its
                      // room.
                      Flexible(
                        child: Text(
                          words,
                          style: TextStyle(color: palette.ink),
                        ),
                      ),
                      if (stands != null && !under) ...[
                        Text('·', style: TextStyle(color: palette.ink4)),
                        stands,
                      ],
                    ],
                  ),
                ),
                // Its actions keep their place at its end, whatever it says.
                for (final action in actions)
                  Button(
                    label: action.label,
                    firstClickOnly: true,
                    look: ButtonLook.ghost,
                    small: true,
                    onPressed: () => action.go(),
                  ),
              ],
            ),
            if (stands != null && under)
              Padding(
                padding: const EdgeInsetsDirectional.only(start: 14 + 8),
                child: WholeLine(child: stands),
              ),
          ],
        ),
      ),
    );
    // Its line reaches past the words to the box's sides, and up into its
    // edge's room, taking only its own height less that in the flow.
    return SizedBox(
      height: tall - _up + _under,
      child: Stack(
        clipBehavior: Clip.none,
        children: [
          PositionedDirectional(
            start: -_start,
            end: -_end,
            top: -_up,
            height: tall,
            child: row,
          ),
        ],
      ),
    );
  }
}

/// Types [words] into [chat]'s agent, as a strip's action does, leaving
/// the box's draft as it is ([Backend.send]'s keepsDraft), once, under a
/// send's id of its own (S301), which a loop's stop, [stopsLoop], needs
/// for the server to mark it so. A failure is reported, as the stop key's
/// is.
Future<void> _typeIn(
  WidgetRef ref,
  ChatId chat,
  String words, {
  required bool stopsLoop,
}) async {
  try {
    await ref
        .read(backendProvider)
        .send(
          chat,
          words,
          keepsDraft: true,
          sendId: newSendId(),
          stopsLoop: stopsLoop,
        );
  } catch (error, stack) {
    FlutterError.reportError(
      FlutterErrorDetails(
        exception: error,
        stack: stack,
        library: 'ruddr',
        context: ErrorDescription("while typing a goal's or a loop's action"),
      ),
    );
  }
}
