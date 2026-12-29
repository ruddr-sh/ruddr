import 'package:flutter/widgets.dart';
import 'package:flutter_hooks/flutter_hooks.dart';
import 'package:hooks_riverpod/hooks_riverpod.dart';

import '../backend/backend.dart' show agentProvider;
import '../model/agents.dart';
import '../model/chat.dart';
import '../model/goals.dart';
import '../model/shortcuts.dart' show MessageChip;
import '../theme/motion.dart';
import '../theme/palette.dart';
import '../theme/tokens.dart';
import '../widgets/buttons.dart';
import '../widgets/glyph.dart';
import '../widgets/popover.dart';
import '../widgets/touch_target.dart';
import '../widgets/whole_pixels.dart';
import 'composer.dart' show MessageBox;
import 'kept_boxes.dart' show boxBesideProvider;

/// What a chat's box sets as it sends (goals.md, *The box's ◎ sets one*):
/// a goal, or a loop at its interval. None is a message.
@immutable
sealed class BoxAim {
  const BoxAim();
}

/// A goal: Send types the agent's `/goal` with your words.
final class GoalAim extends BoxAim {
  const GoalAim();

  @override
  bool operator ==(Object other) => other is GoalAim;

  @override
  int get hashCode => (GoalAim).hashCode;
}

/// A loop at [everySeconds], null for "When it sees fit": Send types the
/// agent's `/loop` with your words.
final class LoopAim extends BoxAim {
  const LoopAim(this.everySeconds);

  final int? everySeconds;

  @override
  bool operator ==(Object other) =>
      other is LoopAim && other.everySeconds == everySeconds;

  @override
  int get hashCode => Object.hash(LoopAim, everySeconds);
}

/// What each chat's box sets as it sends, by the key its chat is drawn with
/// ([Composer.draft]), as its images wait by it: none for a message. The
/// box's draft keeps it beside its words ([boxBesideProvider]; S748).
final boxAimsProvider = NotifierProvider<BoxAims, Map<Object?, BoxAim>>(
  BoxAims.new,
);

class BoxAims extends Notifier<Map<Object?, BoxAim>> {
  static const _name = 'aim';

  @override
  Map<Object?, BoxAim> build() => {
    for (final MapEntry(:key, :value) in ref.watch(boxBesideProvider).entries)
      key: ?switch (value[_name]) {
        'goal' => const GoalAim(),
        {'loop': final int? seconds} => LoopAim(seconds),
        _ => null,
      },
  };

  /// What [box] sets as it sends; null for a message.
  BoxAim? of(Object? box) => state[box];

  /// [box] sets [aim] as it sends.
  void set(Object? box, BoxAim aim) =>
      ref.read(boxBesideProvider.notifier).put(box, _name, switch (aim) {
        GoalAim() => 'goal',
        LoopAim(:final everySeconds) => {'loop': everySeconds},
      });

  /// [box] sends a message again, as the chip's ✕ makes it, or as what it
  /// set went.
  void clear(Object? box) =>
      ref.read(boxBesideProvider.notifier).put(box, _name, null);
}

/// [words] as [aim] sends them, and the [chips] picked in them where they
/// stand then: the agent's own `/goal` or `/loop`, its interval, leading
/// the words trimmed, as [goalCommand] and [loopCommand] write them, each
/// chip moved by the lead less the space trimmed before the words; as
/// they are for none. With them, the [goal] line its message wears, as
/// its agent's copy will (S531), and how long its [lead] is, which its
/// message on its way leaves out (A368's answer; chat.md, *Your message
/// shows as you send it*).
({String text, List<MessageChip> chips, GoalLine? goal, int lead}) aimedWords(
  BoxAim? aim,
  String words,
  List<MessageChip> chips,
) {
  final (lead, goal) = switch (aim) {
    null => (null, null),
    GoalAim() => (goalLead, const GoalLine(step: GoalStep.started)),
    LoopAim(:final everySeconds) => (
      loopLead(everySeconds),
      GoalLine(step: GoalStep.started, loop: true, everySeconds: everySeconds),
    ),
  };
  if (lead == null) return (text: words, chips: chips, goal: null, lead: 0);
  final by = lead.length - (words.length - words.trimLeft().length);
  return (
    text: '$lead${words.trim()}',
    chips: [for (final chip in chips) chip.movedBy(by)],
    goal: goal,
    lead: lead.length,
  );
}

/// [aim] as an agent that [can] what it does keeps it: a goal where it
/// keeps goals, a loop where it keeps loops, else none, a message. A new
/// chat's box keeps what you picked as you choose another agent, which
/// may have none of it (goals.md, *Each agent gets only what it has*).
BoxAim? aimOf(BoxAim? aim, Set<AgentCan> can) => switch (aim) {
  GoalAim() when can.contains(AgentCan.goals) => aim,
  LoopAim() when can.contains(AgentCan.loops) => aim,
  _ => null,
};

/// The box's ◎, beside its clip, and the chip of what it set (design page
/// 96, rules 1 and 2): the ◎ opens Set a goal and Run on a loop, each as
/// [kind], the agent of its chat or the one its new chat starts, has it
/// ([AgentCan.goals], [AgentCan.loops]); Run on a loop turns the menu to
/// its intervals. Picked, the chip stands in the ◎'s place, "Goal" or the
/// loop's interval, its ✕ making the box's words a message again; a loop's
/// chip opens its intervals again. Nothing for an agent that has neither.
class GoalTools extends HookConsumerWidget {
  const GoalTools({super.key, required this.box, required this.kind});

  /// What its chat's box is known by ([Composer.draft]).
  final Object? box;
  final AgentKind kind;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final can = ref.watch(agentProvider(kind)).can;
    final goals = can.contains(AgentCan.goals);
    final loops = can.contains(AgentCan.loops);
    final aim = aimOf(
      ref.watch(boxAimsProvider.select((aims) => aims[box])),
      can,
    );
    final open = useState(false);
    // How far over the ◎ its menu stands: over the box, 6 above its top
    // edge (design page 96's `.glmenu`), as measured as it opens.
    final gap = useState(6.0);
    // Whether the menu opens at a loop's intervals rather than its two items.
    final intervals = useState(false);
    if (!goals && !loops) return const SizedBox.shrink();
    final aims = ref.read(boxAimsProvider.notifier);
    void opening(VoidCallback toggle) {
      gap.value = (MessageBox.underTopOf(context) ?? 0) + 6;
      toggle();
    }

    final menu = Popover(
      over: true,
      overLeft: true,
      gap: gap.value,
      onOpen: (opened) {
        open.value = opened;
      },
      onGone: () => intervals.value = false,
      anchor: (context, toggle) => AnimatedSwitcher(
        duration: Motion.of(context).short,
        switchInCurve: Motion.curve,
        switchOutCurve: Motion.reverseCurve,
        layoutBuilder: (current, previous) => Stack(
          alignment: AlignmentDirectional.centerStart,
          children: [...previous, ?current],
        ),
        child: switch (aim) {
          null => IconButtonGhost(
            key: const ValueKey('goal'),
            glyph: Glyphs.goal,
            label: 'A goal or a loop',
            pressed: open.value,
            onPressed: () {
              intervals.value = false;
              opening(toggle);
            },
          ),
          GoalAim() => AimChip(
            key: const ValueKey('goal chip'),
            glyph: Glyphs.goal,
            label: 'Goal',
            onDrop: () => aims.clear(box),
          ),
          LoopAim(:final everySeconds) => AimChip(
            key: const ValueKey('loop chip'),
            glyph: Glyphs.loop,
            label: everyLabel(everySeconds),
            onTap: () {
              intervals.value = true;
              opening(toggle);
            },
            onDrop: () => aims.clear(box),
          ),
        },
      ),
      // On the phone a sheet, a route of its own, whose panel reads what it
      // shows itself.
      panel: (context, close) => _AimMenu(
        key: ValueKey(intervals.value),
        box: box,
        goals: goals,
        loops: loops,
        atIntervals: intervals.value,
        close: close,
      ),
    );
    return menu;
  }
}

/// The ◎'s menu (design page 96's `.glmenu`): Set a goal and Run on a
/// loop, each where [goals] and [loops] say its agent has it, each with what
/// it does under its words; or, once Run on a loop is picked, or a loop's
/// chip asks ([atIntervals]), the loop's intervals, the one [box] sets
/// checked. A pick sets it, and closes the menu. Which of the two it shows is
/// its own, as it stands though its box goes ([Popover]).
class _AimMenu extends HookConsumerWidget {
  const _AimMenu({
    super.key,
    required this.box,
    required this.goals,
    required this.loops,
    required this.atIntervals,
    required this.close,
  });

  final Object? box;
  final bool goals;
  final bool loops;
  final bool atIntervals;
  final VoidCallback close;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final aim = ref.watch(boxAimsProvider.select((aims) => aims[box]));
    final aims = ref.read(boxAimsProvider.notifier);
    final intervals = useState(atIntervals);
    return MenuPanel(
      width: 250,
      children: intervals.value
          ? [
              for (final every in loopIntervals)
                MenuItem(
                  label: everyLabel(every),
                  chosen: aim == LoopAim(every),
                  onTap: () {
                    aims.set(box, LoopAim(every));
                    close();
                  },
                ),
            ]
          : [
              if (goals)
                MenuItem(
                  glyph: Glyphs.goal,
                  label: 'Set a goal',
                  detail: 'It works until what you say is true',
                  onTap: () {
                    aims.set(box, const GoalAim());
                    close();
                  },
                ),
              if (loops)
                MenuItem(
                  glyph: Glyphs.loop,
                  label: 'Run on a loop',
                  detail: 'Your words again, at an interval',
                  onTap: () => intervals.value = true,
                ),
            ],
    );
  }
}

/// What the box sets, on its chip beside the clip (design page 96's
/// `.glchip`): its [glyph] and [label] on a pill of the page's ground,
/// ringed in the line, and ✕, which makes the box's words a message again
/// ([onDrop]). A click on the rest of it does [onTap], where it does
/// anything, as a loop's opens its intervals.
class AimChip extends StatelessWidget {
  const AimChip({
    super.key,
    required this.glyph,
    required this.label,
    required this.onDrop,
    this.onTap,
  });

  final GlyphData glyph;
  final String label;
  final VoidCallback onDrop;
  final VoidCallback? onTap;

  /// How tall it is.
  static const height = 24.0;

  @override
  Widget build(BuildContext context) {
    final palette = Palette.of(context);
    final words = Row(
      mainAxisSize: MainAxisSize.min,
      spacing: 5,
      children: [
        Glyph(glyph, size: 13, color: palette.ink),
        Text(
          label,
          maxLines: 1,
          style: TextStyle(
            fontSize: FontSizes.xs,
            fontWeight: FontWeight.w500,
            height: 1,
            color: palette.ink,
          ),
        ),
      ],
    );
    final onTap = this.onTap;
    return Container(
      height: height,
      padding: const EdgeInsetsDirectional.fromSTEB(8, 0, 4, 0),
      decoration: BoxDecoration(
        color: palette.page,
        borderRadius: BorderRadius.circular(height / 2),
      ),
      // Its ring inside its edge, as the page's inset shadow, so it takes
      // no room, as an image's chip's.
      foregroundDecoration: BoxDecoration(
        borderRadius: BorderRadius.circular(height / 2),
        border: PixelBorder.allOf(context, color: palette.line),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        spacing: 5,
        children: [
          if (onTap == null)
            words
          else
            TouchTarget(
              child: Semantics(
                button: true,
                label: label,
                excludeSemantics: true,
                onTap: onTap,
                child: MouseRegion(
                  cursor: SystemMouseCursors.click,
                  child: GestureDetector(onTap: onTap, child: words),
                ),
              ),
            ),
          IconButtonGhost(
            glyph: Glyphs.x,
            label: 'Back to a message',
            least: true,
            color: palette.ink3,
            onPressed: onDrop,
          ),
        ],
      ),
    );
  }
}
