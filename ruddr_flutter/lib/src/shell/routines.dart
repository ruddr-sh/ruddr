import 'package:flutter/widgets.dart';
import 'package:flutter_hooks/flutter_hooks.dart';
import 'package:hooks_riverpod/hooks_riverpod.dart';

import '../model/chat.dart';
import '../model/routine.dart';
import '../model/thread.dart';
import '../theme/motion.dart';
import '../theme/palette.dart';
import '../theme/text_size.dart';
import '../theme/tokens.dart';
import '../widgets/as_it_stood.dart';
import '../widgets/buttons.dart';
import '../widgets/glyph.dart';
import '../widgets/popover.dart';
import '../widgets/toggle_switch.dart';
import '../widgets/touch_target.dart';
import '../widgets/whole_line.dart';
import 'chat_menu.dart' show chatActionsProvider;
import 'decisions_state.dart';
import 'info_run.dart' show InfoLineOpens, InfoLineRow;
import 'message_text.dart' show MessageText;
import 'named_files.dart' show saidIn;
import 'open_chat.dart' show openChatIdProvider;
import 'on_its_way.dart' show ViewReading, WaitsFor;
import 'review_state.dart' show namesLabel;
import 'routines_state.dart';
import 'time.dart';
import 'trail.dart';

// A chat's routines behind the clock in its head (A477; routines.md, *In
// its chat*; design page 117 v2, `#chat` and `#phone`): what its agent does
// by itself at a time that comes back, their list, one opened, and their
// lines in the thread. The side panel holds them on the desktop, and a
// sheet from the foot on the phone, which draw the same views.

/// When [routine] runs, as its row says it at [now]: its times in Ruddr's
/// words, then its next run, or "off" where that stood: "Sundays at 10:00,
/// next on 3 January". Times Ruddr has no words for say their next run
/// alone.
String routineWhen(Routine routine, DateTime now, Hours hours) {
  final next = switch (routine) {
    Routine(active: false) => 'off',
    Routine(:final nextAt?) => 'next ${nextRunLabel(nextAt, now, hours)}',
    _ => '',
  };
  final runs = _onWhoseClock(routine, now, hours);
  if (runs.isEmpty) {
    return next.isEmpty ? '' : next[0].toUpperCase() + next.substring(1);
  }
  return next.isEmpty ? runs : '$runs, $next';
}

/// [routine]'s times in Ruddr's words, which are on the PC's clock, saying so
/// where this device's differs at its next run, whose time is this one's:
/// "Every day at 08:00, your PC's time".
String _onWhoseClock(Routine routine, DateTime now, Hours hours) {
  final here = (routine.nextAt ?? now).toLocal().timeZoneOffset;
  final runs = _runsLabel(routine.runs, routine.times, hours);
  return switch (routine.clockOffset) {
    final there? when there != here => "$runs, your PC's time",
    _ => runs,
  };
}

/// When a routine runs, its days and its [times] as this device writes the
/// hour: "Every day at 08:00 and 20:00". With none, as from a server that
/// tells them in words alone, [runs], those words as they come.
String _runsLabel(
  String runs,
  RoutineTimes? times,
  Hours hours,
) => switch (times) {
  RoutineTimes(:final days, :final minutes) =>
    '$days at ${namesLabel([for (final each in minutes) hourOfDayLabel(each ~/ 60, each % 60, hours)])}',
  null => runs,
};

/// When [routine] runs, as it says it opened: its times in Ruddr's words,
/// and that each run starts its chat fresh where its agent set it so
/// (L580; schedules/p2 A): "Sundays at 10:00, starts fresh". Empty for one
/// that goes on from its last run, at times Ruddr has no words for.
String routineRuns(Routine routine, DateTime now, Hours hours) =>
    switch ((_onWhoseClock(routine, now, hours), routine.startsFresh)) {
      (final runs, false) => runs,
      ('', true) => 'Starts fresh',
      (final runs, true) => '$runs, starts fresh',
    };

/// What a routine's step, [line], says in the thread: whose it was where it
/// was yours, its name, and when it runs where the step says it.
String routineStepLabel(RoutineLine line, Hours hours) {
  final step = switch ((line.step, line.yours)) {
    (RoutineStep.set, false) => 'Set a routine',
    (RoutineStep.set, true) => 'You set a routine',
    (RoutineStep.changed, false) => 'Changed a routine',
    (RoutineStep.changed, true) => 'You changed a routine',
    (RoutineStep.off, false) => 'Turned a routine off',
    (RoutineStep.off, true) => 'You turned a routine off',
    (RoutineStep.on, false) => 'Turned a routine on',
    (RoutineStep.on, true) => 'You turned a routine on',
    (RoutineStep.deleted, false) => 'Deleted a routine',
    (RoutineStep.deleted, true) => 'You deleted a routine',
  };
  final says = switch (line.step) {
    RoutineStep.set || RoutineStep.changed || RoutineStep.on => true,
    RoutineStep.off || RoutineStep.deleted => false,
  };
  final runs = _runsLabel(line.runs, line.times, hours);
  return ['$step · ${line.name}', if (says && runs.isNotEmpty) runs].join(', ');
}

/// Opens chat [chat] with its clock's panel on the routine named [name], as
/// its row in its project's Overview opens it (routines.md, *In its
/// project*); on the phone, as their sheet over the chat.
void showChatRoutine(WidgetRef ref, ChatId chat, String name) {
  ref.read(openChatIdProvider.notifier).open(chat);
  ref.read(sidePanelProvider.notifier).showRoutines(chat, name: name);
}

/// When a routine's run [run] was due at [now], where that's another moment,
/// as its line ends with it: its time on the day it ran, else its day too.
String? routineDueLabel(RoutineRun run, DateTime now, Hours hours) =>
    switch (run.dueAt) {
      final due? when daysUntil(due, run.at) == 0 =>
        'due at ${hourLabel(due, hours)}',
      final due? => 'due ${ranAtLabel(due, now, hours)}',
      null => null,
    };

/// A routine's line in chat [chat]'s thread, [item], a step of one or a run
/// (design page 117's `.rt-l`): the clock, then its words, its name in ink,
/// or a run's time. A click anywhere on it opens the routine, while the chat
/// still has it.
class RoutineLineView extends ConsumerWidget {
  const RoutineLineView({
    super.key,
    required this.item,
    required this.chat,
    required this.now,
  });

  final ThreadItem item;
  final ChatId chat;
  final DateTime now;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final hours = Hours.of(context);
    final (name, what, inInk) = switch (item) {
      final RoutineLine line => (
        line.name,
        routineStepLabel(line, hours),
        line.name,
      ),
      final RoutineRun run => (
        run.name,
        [
          '${ranAtLabel(run.at, now, hours)} · ${run.name}',
          ?routineDueLabel(run, now, hours),
        ].join(', '),
        ranAtLabel(run.at, now, hours),
      ),
      _ => ('', '', ''),
    };
    final stands = ref.watch(
      chatRoutinesProvider(chat).select(
        (listed) => listed.value?.any((each) => each.name == name) ?? false,
      ),
    );
    final line = InfoLineRow(glyph: Glyphs.clock, what: what, inInk: inInk);
    return stands
        ? InfoLineOpens(
            onOpen: () => ref
                .read(sidePanelProvider.notifier)
                .showRoutines(chat, name: name),
            child: line,
          )
        : line;
  }
}

/// Chat [chat]'s routines, once read, and the one of them that [owner]'s
/// panel, or the phone's sheet over it, shows opened for [name]
/// ([openedRoutine]), kept as the panel's own: a chat's only one goes on
/// showing as its agent sets another ([SidePanels.settleRoutine]), and the
/// panel lets them go with the last ([SidePanels.dropRoutines]).
({List<Routine>? listed, Routine? opened}) _useRoutines(
  WidgetRef ref,
  ChatId chat,
  String? name,
  Object? owner,
) {
  final context = useContext();
  final listed = ref.watch(chatRoutinesProvider(chat)).value;
  final opened = listed == null ? null : openedRoutine(listed, name);
  useEffect(() {
    if (listed == null) return null;
    // After the frame that read it, as a panel can't change while the window
    // builds.
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!context.mounted) return;
      final panels = ref.read(sidePanelsProvider.notifier);
      listed.isEmpty
          ? panels.dropRoutines(owner, chat)
          : panels.settleRoutine(owner, chat, opened?.name);
    });
    return null;
  }, [listed?.isEmpty, opened?.name, name]);
  return (listed: listed, opened: opened);
}

/// What Routines shows in the side panel: chat [chat]'s routines in a list,
/// or the one named [name], or its only one, opened, each cross-fading in as
/// the other goes (motion.md, *Side panel*). Its last one gone, the panel
/// that holds them, [owner]'s, lets them go ([SidePanels.dropRoutines]).
class RoutinesShows extends HookConsumerWidget {
  const RoutinesShows({
    super.key,
    required this.chat,
    required this.name,
    required this.owner,
  });

  final ChatId chat;
  final String? name;

  /// What the panel that holds them belongs to ([panelOwnerProvider]).
  final Object? owner;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final motion = Motion.of(context);
    final (:listed, :opened) = _useRoutines(ref, chat, name, owner);
    return WaitsFor(
      wait: listed == null ? const ViewReading('Reading the routines') : null,
      builder: (_) => AnimatedSwitcher(
        duration: motion.medium,
        switchInCurve: Motion.curve,
        switchOutCurve: Motion.reverseCurve,
        layoutBuilder: (current, previous) =>
            Stack(fit: StackFit.expand, children: [...previous, ?current]),
        child: SingleChildScrollView(
          key: ValueKey(opened?.name),
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 13),
          child: opened == null
              ? RoutineList(routines: listed!)
              : RoutineOpened(routine: opened),
        ),
      ),
    );
  }
}

/// Chat [chat]'s routines as the phone's sheet from the foot, risen by its
/// clock (design page 117's `#phone`): their list, under "Routines", or one
/// opened in the same sheet, under its name, ‹ and Android's Back going back
/// to the list it was opened from; one opened from its line in the chat has
/// none, its sheet closing on the chat. It goes back down, [onClose], as the
/// side panel's state stops showing them, or its last one goes, as it stood
/// ([useAsItStood]).
class RoutinesSheet extends HookConsumerWidget {
  const RoutinesSheet({super.key, required this.chat, required this.onClose});

  final ChatId chat;
  final VoidCallback onClose;

  /// How tall it stands while its routines are read, for the face.
  static const _reading = 160.0;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final motion = Motion.of(context);
    final showing = sidePanelProvider.select(
      (panel) => panel.routinesShown == chat,
    );
    ref.listen(showing, (_, shows) {
      if (!shows) onClose();
    });
    final name = ref.watch(
      sidePanelProvider.select((panel) => panel.routines?.name),
    );
    final now = _useRoutines(ref, chat, name, ref.watch(panelOwnerProvider));
    final (:listed, :opened) = useAsItStood(
      now,
      leaving: !ref.watch(showing) || (now.listed?.isEmpty ?? false),
    );
    final back = ref.read(sidePanelProvider.notifier).up;
    final owner = ref.watch(panelOwnerProvider);
    final fromList = useAsItStood(
      ref.watch(
            trailProvider.select(
              (trail) =>
                  trail[owner]?[(PlaceKind.routine, name)]?.from.$1 ==
                  PlaceKind.routines,
            ),
          ) &&
          listsRoutines(listed),
      leaving: !ref.watch(showing),
    );
    return SheetPanel(
      width: double.infinity,
      padding: EdgeInsets.zero,
      child: SheetBack(
        onBack: back,
        takes: fromList,
        child: AnimatedSize(
          duration: motion.medium,
          curve: Motion.curve,
          alignment: Alignment.topCenter,
          child: AnimatedSwitcher(
            duration: motion.medium,
            switchInCurve: Motion.curve,
            switchOutCurve: Motion.reverseCurve,
            layoutBuilder: (current, previous) => Stack(
              alignment: Alignment.topCenter,
              children: [
                for (final leaving in previous)
                  Positioned(top: 0, left: 0, right: 0, child: leaving),
                ?current,
              ],
            ),
            child: Column(
              key: ValueKey(opened?.name),
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                SheetTitle(
                  title: Row(
                    children: [
                      if (opened != null && fromList)
                        Padding(
                          padding: const EdgeInsets.only(right: 8),
                          child: IconButtonGhost(
                            glyph: Glyphs.back,
                            label: 'Back to ${PanelKind.routines.label}',
                            onPressed: back,
                          ),
                        ),
                      Flexible(
                        child: Text(opened?.name ?? PanelKind.routines.label),
                      ),
                    ],
                  ),
                ),
                if (listed == null)
                  const SizedBox(
                    height: _reading,
                    child: WaitsFor(
                      wait: ViewReading('Reading the routines'),
                      builder: _nothing,
                    ),
                  )
                else
                  Flexible(
                    child: SingleChildScrollView(
                      child: opened == null
                          ? RoutineList(routines: listed)
                          : RoutineOpened(routine: opened),
                    ),
                  ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  static Widget _nothing(BuildContext _) => const SizedBox.shrink();
}

/// [routines], two or more of a chat's (design page 117's `.rts`): each its
/// clock, its name, when it runs with its next run ([routineWhen]), and its
/// switch; a card each in the side panel, a row each in the phone's sheet. A
/// click on one opens it, and on its switch turns it.
class RoutineList extends HookConsumerWidget {
  const RoutineList({super.key, required this.routines});

  final List<Routine> routines;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final now = useTime(ref.watch(clockProvider), nextMidnight);
    final sheet = Popover.inSheet(context);
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: sheet ? 0 : 10,
      children: [
        for (final routine in routines)
          _RoutineRow(
            key: ValueKey(routine.id),
            routine: routine,
            now: now,
            sheet: sheet,
          ),
      ],
    );
  }
}

class _RoutineRow extends ConsumerWidget {
  const _RoutineRow({
    super.key,
    required this.routine,
    required this.now,
    required this.sheet,
  });

  final Routine routine;
  final DateTime now;
  final bool sheet;

  /// How tall a row of the phone's sheet is at the least (page 117's
  /// `.phone .rtk`).
  static const _tall = 60.0;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final palette = Palette.of(context);
    final hours = Hours.of(context);
    final row = Row(
      children: [
        Glyph(
          Glyphs.clock,
          size: sheet ? SheetSizes.glyph : 14,
          color: sheet ? palette.ink2 : palette.ink3,
        ),
        SizedBox(width: sheet ? SheetSizes.glyphGap : 11),
        Expanded(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            spacing: 2,
            children: [
              Text(
                routine.name,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  fontSize: sheet ? SheetSizes.words : FontSizes.s,
                  fontWeight: sheet ? FontWeight.w500 : FontWeight.w600,
                  color: routine.active ? palette.ink : palette.ink2,
                ),
              ),
              WholeLine(
                child: Text(
                  routineWhen(routine, now, hours),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: sheet ? 13 : 12,
                    color: palette.ink3,
                  ),
                ),
              ),
            ],
          ),
        ),
        const SizedBox(width: 11),
        _RoutineSwitch(routine: routine),
      ],
    );
    return TouchTarget.heard(
      child: Semantics(
        button: true,
        child: MouseRegion(
          cursor: SystemMouseCursors.click,
          child: GestureDetector(
            behavior: HitTestBehavior.opaque,
            onTap: () =>
                ref.read(sidePanelProvider.notifier).openRoutine(routine.name),
            child: sheet
                ? ConstrainedBox(
                    constraints: const BoxConstraints(minHeight: _tall),
                    child: row,
                  )
                : _RoutineBox(
                    padding: const EdgeInsets.fromLTRB(13, 10, 13, 11),
                    child: row,
                  ),
          ),
        ),
      ),
    );
  }
}

/// [routine]'s switch, which turns it from the click
/// ([ChatActions.turnRoutine]).
class _RoutineSwitch extends ConsumerWidget {
  const _RoutineSwitch({required this.routine});

  final Routine routine;

  @override
  Widget build(BuildContext context, WidgetRef ref) => ToggleSwitch(
    on: routine.active,
    label: '${routine.name}, active',
    bare: true,
    onChanged: (active) =>
        ref.read(chatActionsProvider).turnRoutine(routine, active: active),
  );
}

/// What holds a part of a routine, or one of their list in the side panel:
/// [child] on the page's ground, a line around it, or on the phone's sheet
/// none (design page 117's `.gr` and `.rtk`).
class _RoutineBox extends StatelessWidget {
  const _RoutineBox({this.padding = EdgeInsets.zero, required this.child});

  final EdgeInsets padding;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    final palette = Palette.of(context);
    return Container(
      padding: padding,
      decoration: BoxDecoration(
        color: palette.page,
        borderRadius: BorderRadius.circular(Radii.card),
        border: Popover.inSheet(context)
            ? null
            : Border.all(color: palette.line2),
      ),
      child: child,
    );
  }
}

/// [routine] opened (design page 117's `.rto`), in the side panel or the
/// phone's sheet: Active with its switch, when it runs and its next run in
/// one box, then its instructions whole; Delete at the foot's start, and
/// Edit at its end, which starts your message to its agent.
class RoutineOpened extends HookConsumerWidget {
  const RoutineOpened({super.key, required this.routine});

  final Routine routine;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final palette = Palette.of(context);
    final hours = Hours.of(context);
    final phone = Popover.inSheet(context);
    final now = useTime(ref.watch(clockProvider), nextMidnight);
    final words = phone ? SheetSizes.words : FontSizes.s;
    final side = phone ? 14.0 : 13.0;
    // As tall as what it says, where that takes more than a line.
    Widget line(Widget child, {bool first = false}) => Container(
      constraints: BoxConstraints(
        minHeight: phone ? SheetSizes.rowIn(context) : 39,
      ),
      margin: EdgeInsets.symmetric(horizontal: side),
      decoration: first
          ? null
          : BoxDecoration(
              border: Border(top: BorderSide(color: palette.line)),
            ),
      child: child,
    );
    Widget named(String label) => Text(
      label,
      style: TextStyle(fontSize: words, color: palette.ink),
    );
    Widget row(String label, Widget says, {bool first = false}) => line(
      Row(
        spacing: 12,
        children: [
          named(label),
          Expanded(
            child: Align(alignment: Alignment.centerRight, child: says),
          ),
        ],
      ),
      first: first,
    );
    // What it says stands under its label where the phone's text is larger,
    // which leaves it too little beside it (A496).
    final under = phone && TextSize.larger(context);
    Widget said(String label, String says) {
      final value = Text(
        says,
        textAlign: under ? TextAlign.start : TextAlign.end,
        style: TextStyle(fontSize: words, color: palette.ink3),
      );
      const room = EdgeInsets.symmetric(vertical: 8);
      return under
          ? line(
              Padding(
                padding: room,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [named(label), value],
                ),
              ),
            )
          : row(label, Padding(padding: room, child: value));
    }

    final runs = routineRuns(routine, now, hours);
    final actions = ref.read(chatActionsProvider);
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _RoutineBox(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              row('Active', _RoutineSwitch(routine: routine), first: true),
              if (runs.isNotEmpty) said('Runs', runs),
              said('Next run', switch (routine) {
                Routine(active: false) => 'off',
                Routine(:final nextAt?) => nextRunTimeLabel(nextAt, now, hours),
                _ => '',
              }),
            ],
          ),
        ),
        Padding(
          padding: EdgeInsets.fromLTRB(side, 17, side, 7),
          child: Text(
            'Instructions',
            style: TextStyle(
              fontSize: phone ? 13 : 12,
              fontWeight: FontWeight.w500,
              color: palette.ink3,
            ),
          ),
        ),
        _RoutineBox(
          padding: EdgeInsets.fromLTRB(side, side - 2, side, side - 1),
          child: DefaultTextStyle.merge(
            style: TextStyle(fontSize: words, color: palette.ink),
            child: MessageText(
              routine.instructions,
              onPage: true,
              said: saidIn(routine.chat),
            ),
          ),
        ),
        Padding(
          padding: EdgeInsets.only(top: phone ? 16 : 13),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Button(
                label: 'Delete',
                firstClickOnly: true,
                glyph: Glyphs.trash,
                look: ButtonLook.ghostDanger,
                tall: phone,
                onPressed: () => actions.deleteRoutine(routine),
              ),
              Button(
                label: 'Edit',
                glyph: Glyphs.feedback,
                tall: phone,
                onPressed: () {
                  // What stands over the box it fills gives way to it: the
                  // phone's sheet goes back down, and a panel given the
                  // window goes back beside the chat, as Collapse has it.
                  final panel = ref.read(sidePanelProvider.notifier);
                  if (phone) {
                    panel.close();
                  } else if (ref.read(sidePanelProvider).expanded) {
                    panel.collapse();
                  }
                  actions.editRoutine(routine);
                },
              ),
            ],
          ),
        ),
      ],
    );
  }
}
