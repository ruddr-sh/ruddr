import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_flutter/src/model/goals.dart';
import 'package:ruddr_flutter/src/model/thread.dart';
import 'package:ruddr_flutter/src/shell/info_run.dart';
import 'package:ruddr_flutter/src/shell/thread_view.dart';
import 'package:ruddr_flutter/src/theme/palette.dart';
import 'package:ruddr_flutter/src/widgets/glyph.dart';

import '../support/app.dart';
import '../support/captures.dart';
import '../support/fixtures.dart';
import '../support/goals.dart';
import '../support/phone.dart';

// A chat's goal and loop in its thread (A368; goals.md, *The thread tells
// each step*; design page 96, rules 4 to 8): your goal or loop as your
// message, its kind in its time line, and each other step as a line of its
// own, by its own icon.

/// Opens Search on the desktop, its thread ending in [after].
Future<void> openSearchEnding(
  WidgetTester tester,
  List<ThreadItem> after,
) async {
  setDesktopDrawingSize(tester);
  await pumpApp(
    tester,
    backend: searchWith(after),
    frame: FakeFrame(),
    clock: drawingClock(goalAt(14, 36)),
  );
  await deliver(tester);
  await showChat(tester, ChatState.search.id);
}

/// The information line that says [what], as the thread draws it.
InfoLineRow lineSaying(WidgetTester tester, String what) =>
    tester.widget<InfoLineRow>(
      find.descendant(
        of: find.byType(ThreadView),
        matching: find.byWidgetPredicate(
          (widget) => widget is InfoLineRow && widget.what == what,
        ),
      ),
    );

/// What [line] says: its icon, its words and its detail.
({GlyphData? glyph, String what, String? detail}) saysOf(InfoLineRow line) =>
    (glyph: line.glyph, what: line.what, detail: line.detail?.text);

/// The time line over your message that holds [text], as it reads.
String timeLineOver(WidgetTester tester, String text) {
  final bubble = find.ancestor(
    of: find.text(text),
    matching: find.byType(BubbleView),
  );
  return tester
      .widgetList<Text>(
        find.descendant(of: bubble, matching: find.byType(Text)),
      )
      .map((each) => each.data)
      .firstWhere((data) => data != null && data.contains('14:30'))!;
}

void main() {
  testWidgets(
    'Given your goal "Capture B in dark", set at 14:30, as Search\'s thread holds it, '
    'when Search opens, '
    'then its time line reads "Goal · 14:30".',
    (tester) async {
      await openSearchEnding(tester, [
        YourMessage(
          id: 'goal',
          at: goalAt(14, 30),
          text: 'Capture B in dark',
          goal: const GoalLine(step: GoalStep.started),
        ),
      ]);

      expect(timeLineOver(tester, 'Capture B in dark'), 'Goal · 14:30');
    },
  );

  testWidgets(
    'Given your loop "Check the build", every 5 minutes, set at 14:30, as Search\'s thread holds it, '
    'when Search opens, '
    'then its time line reads "Every 5 minutes · 14:30".',
    (tester) async {
      await openSearchEnding(tester, [
        YourMessage(
          id: 'loop',
          at: goalAt(14, 30),
          text: 'Check the build',
          goal: const GoalLine(
            step: GoalStep.started,
            loop: true,
            everySeconds: 300,
          ),
        ),
      ]);

      expect(
        timeLineOver(tester, 'Check the build'),
        'Every 5 minutes · 14:30',
      );
    },
  );

  testWidgets(
    'Given your loop "Watch the deploy", at its agent\'s own pace, set at 14:30, as Search\'s thread holds it, '
    'when Search opens, '
    'then its time line reads "When it sees fit · 14:30".',
    (tester) async {
      await openSearchEnding(tester, [
        YourMessage(
          id: 'loop',
          at: goalAt(14, 30),
          text: 'Watch the deploy',
          goal: const GoalLine(step: GoalStep.started, loop: true),
        ),
      ]);

      expect(
        timeLineOver(tester, 'Watch the deploy'),
        'When it sees fit · 14:30',
      );
    },
  );

  testWidgets(
    'Given Claude\'s check of Search\'s goal, not met as "B in dark isn\'t captured", as its thread holds it, '
    'when Search opens, '
    'then its line reads "Not met yet · B in dark isn\'t captured", by the goal\'s icon.',
    (tester) async {
      await openSearchEnding(tester, [
        Notice(
          id: 'not-met',
          at: goalAt(14, 32),
          text: "B in dark isn't captured",
          goal: const GoalLine(
            step: GoalStep.notMet,
            reason: "B in dark isn't captured",
          ),
        ),
      ]);

      expect(saysOf(lineSaying(tester, 'Not met yet')), (
        glyph: Glyphs.goal,
        what: 'Not met yet',
        detail: "· B in dark isn't captured",
      ));
    },
  );

  testWidgets(
    'Given Search\'s loop "Check the build" fired at 14:35, as its thread holds it, '
    'when Search opens, '
    'then its line reads "14:35 · Check the build", by the loop\'s icon.',
    (tester) async {
      await openSearchEnding(tester, [
        Notice(
          id: 'fired',
          at: goalAt(14, 35),
          text: 'Check the build',
          goal: const GoalLine(step: GoalStep.fired, loop: true),
        ),
      ]);

      expect(saysOf(lineSaying(tester, '14:35')), (
        glyph: Glyphs.loop,
        what: '14:35',
        detail: '· Check the build',
      ));
    },
  );

  testWidgets(
    'Given Search\'s goal met after 2 checks, 4 minutes and 18,000 tokens, as its thread holds it, '
    'when Search opens, '
    'then its line reads "Goal met · 2 checks · 4 min · 18k tokens", by the check.',
    (tester) async {
      await openSearchEnding(tester, [
        Notice(
          id: 'met',
          at: goalAt(14, 34),
          text: 'Goal met',
          goal: const GoalLine(
            step: GoalStep.met,
            checks: 2,
            durationMs: 4 * 60 * 1000,
            tokens: 18000,
          ),
        ),
      ]);

      expect(saysOf(lineSaying(tester, 'Goal met')), (
        glyph: Glyphs.check,
        what: 'Goal met',
        detail: '· 2 checks · 4 min · 18k tokens',
      ));
    },
  );

  testWidgets(
    'Given your goal "Capture B in dark", set at 14:30 over another, as Codex writes it, the clear of the one before 30 ms ahead of it and its first turn right after, then a second turn, as Search\'s thread holds it, '
    'when Search opens, '
    'then its thread tells the second turn alone.',
    (tester) async {
      await openSearchEnding(tester, [
        Notice(
          id: 'cleared',
          at: goalAt(14, 30),
          text: 'Goal cleared',
          goal: const GoalLine(step: GoalStep.cleared, by: GoalActor.you),
        ),
        YourMessage(
          id: 'goal',
          at: goalAt(14, 30).add(const Duration(milliseconds: 30)),
          text: 'Capture B in dark',
          goal: const GoalLine(step: GoalStep.started),
        ),
        Notice(
          id: 'turn-1',
          at: goalAt(14, 30).add(const Duration(milliseconds: 40)),
          text: 'Its first turn',
          goal: const GoalLine(step: GoalStep.goalTurn),
        ),
        AgentMessage(id: 'light', at: goalAt(14, 32), text: 'Light is done.'),
        Notice(
          id: 'turn-2',
          at: goalAt(14, 32),
          text: 'Its second turn',
          goal: const GoalLine(step: GoalStep.goalTurn),
        ),
      ]);

      expect(
        tester
            .widgetList<InfoLineRow>(
              find.descendant(
                of: find.byType(ThreadView),
                matching: find.byType(InfoLineRow),
              ),
            )
            .map((line) => line.what)
            .where(
              const {
                'Goal cleared',
                'Its first turn',
                'Its second turn',
              }.contains,
            ),
        ['Its second turn'],
      );
    },
  );

  testWidgets(
    'Given your clear of Search\'s goal at 14:30, and your goal "Capture B in dark" set at 14:35 with nothing between them, as its thread holds them, '
    'when Search opens, '
    'then its thread tells the goal cleared.',
    (tester) async {
      await openSearchEnding(tester, [
        Notice(
          id: 'cleared',
          at: goalAt(14, 30),
          text: 'Goal cleared',
          goal: const GoalLine(step: GoalStep.cleared, by: GoalActor.you),
        ),
        YourMessage(
          id: 'goal',
          at: goalAt(14, 35),
          text: 'Capture B in dark',
          goal: const GoalLine(step: GoalStep.started),
        ),
      ]);

      expect(saysOf(lineSaying(tester, 'Goal cleared')), (
        glyph: Glyphs.goal,
        what: 'Goal cleared',
        detail: null,
      ));
    },
  );

  testWidgets(
    'Given Search\'s goal cleared by the strip\'s Clear, its line carrying that send\'s id, and your goal "Capture B in dark" set 20 ms after it, as its thread holds them, '
    'when Search opens, '
    'then its thread tells the goal cleared.',
    (tester) async {
      final cleared = goalAt(14, 30);
      await openSearchEnding(tester, [
        Notice(
          id: 'cleared',
          at: cleared,
          text: 'Goal cleared',
          goal: const GoalLine(step: GoalStep.cleared, by: GoalActor.you),
          sendId: 'clear-1',
        ),
        YourMessage(
          id: 'goal',
          at: cleared.add(const Duration(milliseconds: 20)),
          text: 'Capture B in dark',
          goal: const GoalLine(step: GoalStep.started),
        ),
      ]);

      expect(saysOf(lineSaying(tester, 'Goal cleared')), (
        glyph: Glyphs.goal,
        what: 'Goal cleared',
        detail: null,
      ));
    },
  );

  testWidgets(
    'Given a clear of Search\'s goal that no send of the app\'s made, and your goal "Capture B in dark" set 350 ms after it, as its thread holds them, '
    'when Search opens, '
    'then its thread tells the goal cleared.',
    (tester) async {
      final cleared = goalAt(14, 30);
      await openSearchEnding(tester, [
        Notice(
          id: 'cleared',
          at: cleared,
          text: 'Goal cleared',
          goal: const GoalLine(step: GoalStep.cleared, by: GoalActor.you),
        ),
        YourMessage(
          id: 'goal',
          at: cleared.add(const Duration(milliseconds: 350)),
          text: 'Capture B in dark',
          goal: const GoalLine(step: GoalStep.started),
        ),
      ]);

      expect(saysOf(lineSaying(tester, 'Goal cleared')), (
        glyph: Glyphs.goal,
        what: 'Goal cleared',
        detail: null,
      ));
    },
  );

  testWidgets(
    'Given your goal resumed at 14:30, the turn Codex takes toward it right after, as Search\'s thread holds them, '
    'when Search opens, '
    'then its thread tells the goal resumed, and no turn.',
    (tester) async {
      await openSearchEnding(tester, [
        Notice(
          id: 'resumed',
          at: goalAt(14, 30),
          text: 'Goal resumed',
          goal: const GoalLine(step: GoalStep.resumed, by: GoalActor.you),
        ),
        Notice(
          id: 'turn',
          at: goalAt(14, 30),
          text: 'Its turn',
          goal: const GoalLine(step: GoalStep.goalTurn),
        ),
      ]);

      expect(
        (
          resumed: find.text('Goal resumed').evaluate().length,
          turn: find.text('Its turn').evaluate().length,
        ),
        (resumed: 1, turn: 0),
      );
    },
  );

  testWidgets('Given Search\'s goal met, as its thread holds it, '
      'when Search opens, '
      'then its line\'s check is in the positive ink.', (tester) async {
    await openSearchEnding(tester, [
      Notice(
        id: 'met',
        at: goalAt(14, 34),
        text: 'Goal met',
        goal: const GoalLine(step: GoalStep.met, checks: 2),
      ),
    ]);

    final line = find.byWidgetPredicate(
      (widget) => widget is InfoLineRow && widget.what == 'Goal met',
    );
    final check = tester.widget<Glyph>(
      find.descendant(of: line, matching: find.byType(Glyph)).first,
    );
    expect(check.color, Palette.of(tester.element(line)).positive);
  });

  testWidgets(
    'Given your clear of Search\'s goal, its line "Goal cleared", as its thread holds it, '
    'when Search opens, '
    'then its line reads "Goal cleared", by the goal\'s icon.',
    (tester) async {
      await openSearchEnding(tester, [
        Notice(
          id: 'cleared',
          at: goalAt(14, 33),
          text: 'Goal cleared',
          goal: const GoalLine(step: GoalStep.cleared, by: GoalActor.you),
        ),
      ]);

      expect(saysOf(lineSaying(tester, 'Goal cleared')), (
        glyph: Glyphs.goal,
        what: 'Goal cleared',
        detail: null,
      ));
    },
  );

  testWidgets(
    'Given Ruddr\'s line setting Search\'s loop "Watch the deploy" again on a resume, as its thread holds it, '
    'when Search opens, '
    'then its line reads "Loop set again · Watch the deploy", by the loop\'s icon (S532).',
    (tester) async {
      await openSearchEnding(tester, [
        Notice(
          id: 'set-again',
          at: goalAt(14, 33),
          text: 'Watch the deploy',
          goal: const GoalLine(step: GoalStep.setAgain, loop: true),
        ),
      ]);

      expect(saysOf(lineSaying(tester, 'Loop set again')), (
        glyph: Glyphs.loop,
        what: 'Loop set again',
        detail: '· Watch the deploy',
      ));
    },
  );

  testWidgets(
    'Given a loop\'s line of a step this app doesn\'t know, "Loop skipped · Watch the deploy", as Search\'s thread holds it, '
    'when Search opens, '
    'then its line reads "Loop skipped · Watch the deploy", by the loop\'s icon.',
    (tester) async {
      await openSearchEnding(tester, [
        Notice(
          id: 'later',
          at: goalAt(14, 33),
          text: 'Loop skipped · Watch the deploy',
          goal: const GoalLine(step: GoalStep.other, loop: true),
        ),
      ]);

      expect(saysOf(lineSaying(tester, 'Loop skipped · Watch the deploy')), (
        glyph: Glyphs.loop,
        what: 'Loop skipped · Watch the deploy',
        detail: null,
      ));
    },
  );

  testWidgets(
    'Given the stop of Search\'s loop "Watch the deploy" that your Stop asked, its line "Loop stopped", by you, as its thread holds it, '
    'when Search opens, '
    'then its line reads "Loop stopped", by the loop\'s icon (S541).',
    (tester) async {
      await openSearchEnding(tester, [
        Notice(
          id: 'stopped',
          at: goalAt(14, 33),
          text: 'Loop stopped',
          goal: const GoalLine(
            step: GoalStep.stopped,
            loop: true,
            by: GoalActor.you,
          ),
        ),
      ]);

      expect(saysOf(lineSaying(tester, 'Loop stopped')), (
        glyph: Glyphs.loop,
        what: 'Loop stopped',
        detail: null,
      ));
    },
  );

  testWidgets(
    'Given the stop of Search\'s loop "Watch the deploy" that your Stop asked, its line "Loop stopped", by you, as its thread holds it, on the phone, '
    'when Search opens, '
    'then its line reads "Loop stopped", by the loop\'s icon (S541).',
    (tester) async {
      setPhoneDrawingSize(tester);
      await pumpApp(
        tester,
        backend: searchWith([
          Notice(
            id: 'stopped',
            at: goalAt(14, 33),
            text: 'Loop stopped',
            goal: const GoalLine(
              step: GoalStep.stopped,
              loop: true,
              by: GoalActor.you,
            ),
          ),
        ]),
        clock: drawingClock(goalAt(14, 36)),
      );
      await deliver(tester);
      await showChat(tester, ChatState.search.id);

      expect(saysOf(lineSaying(tester, 'Loop stopped')), (
        glyph: Glyphs.loop,
        what: 'Loop stopped',
        detail: null,
      ));
    },
  );

  testWidgets(
    'Given your goal "Capture B in dark", set at 14:30, as Search\'s thread holds it, on the phone, '
    'when Search opens, '
    'then its time line reads "Goal · 14:30".',
    (tester) async {
      setPhoneDrawingSize(tester);
      await pumpApp(
        tester,
        backend: searchWith([
          YourMessage(
            id: 'goal',
            at: goalAt(14, 30),
            text: 'Capture B in dark',
            goal: const GoalLine(step: GoalStep.started),
          ),
        ]),
        clock: drawingClock(goalAt(14, 36)),
      );
      await deliver(tester);
      await showChat(tester, ChatState.search.id);

      expect(timeLineOver(tester, 'Capture B in dark'), 'Goal · 14:30');
    },
  );
}
