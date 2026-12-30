import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter_hooks/flutter_hooks.dart';
import 'package:hooks_riverpod/hooks_riverpod.dart';

import '../backend/backend.dart';
import '../model/chat.dart';
import '../model/pause_all.dart';
import '../model/project.dart';
import '../model/thread.dart';
import '../theme/palette.dart';
import '../theme/text_size.dart';
import '../theme/tokens.dart';
import '../widgets/ask_once.dart' show AskedWhy;
import '../widgets/avatar.dart';
import '../widgets/beam.dart';
import '../widgets/buttons.dart';
import '../widgets/cross_fade.dart';
import '../widgets/floating.dart' show RouteTitle;
import '../widgets/fold.dart';
import '../widgets/glide_column.dart';
import '../widgets/glide_size.dart';
import '../widgets/glyph.dart';
import '../widgets/hold_button.dart';
import '../widgets/popover.dart';
import '../widgets/share_bar.dart';
import '../widgets/tip.dart';
import '../widgets/toggle_switch.dart';
import '../widgets/touch_target.dart';
import '../widgets/wheel_glide.dart';
import '../widgets/whole_pixels.dart';
import 'live_line.dart';
import 'machine_state.dart' show machineCalledProvider;
import 'out_of_reach.dart' show SheetUnreached;
import 'pause_all.dart';
import 'pc_press.dart';
import 'team.dart';
import 'time.dart';

// Pause all's sheet on a server that stops each agent at its step (A489;
// shell.md, *A handbrake, not a button*; design page 119): what a click on
// Pause all asks first (A494); then how many have stopped, every agent as a
// face, a row for each still at work, and whether they resume after a
// restart; then all paused; then the same faces coming back.

/// What the sheet draws of Pause all: [all] as it stands, or as it would,
/// while it's [asking], and what the server [told] beside its rows.
typedef _Shown = ({PauseAll all, PauseAllTold told, bool asking});

/// Pause all's steps on its sheet, one part from what it asks, or the pull,
/// to the last agent back (design page 119):
///
/// - **Pause all** (`#desk-ask`), while it's [asking]: whom it takes, how
///   many of them work, and every agent as a face; then the two switches,
///   the one that compacts first off at each opening, on a server that can;
///   Cancel, which only closes it, and Pause all, which pulls it
///   ([onPull]; handbrake/p2 C).
/// - **Pausing all** (`#desk-a`): how many have stopped, over a bar, and by
///   when the last does; every agent as a face, its chat's team beside it,
///   which goes dark as it stops; a row for each still at work, which folds
///   away as it stops; and the switch. Cancel brings back what stopped. One
///   that compacts first (`#desk-compact`) says no time, and has Pause now,
///   which cuts what's still under way.
/// - **All paused** (`#desk-go`): it stays, the faces dark, with Close, and
///   Resume all by a hold.
/// - **Coming back** (`#desk-back`): the same faces in the same places, each
///   lighting up as its agent's terminal joins, and since when, after a
///   restart.
///
/// It goes away as [onClose] has it, drawn meanwhile as it last stood: once
/// all that can are back, those counted; after Cancel, as you left it.
class PauseSteps extends HookConsumerWidget {
  const PauseSteps({
    super.key,
    required this.told,
    required this.asking,
    required this.untold,
    required this.going,
    required this.onClose,
    required this.onPull,
    this.scroll,
  });

  /// What the server tells beside the rows.
  final PauseAllTold told;

  /// Whether it asks before it pauses anything, as a click opened it.
  final bool asking;

  /// Whether the server has told nothing of its pull yet: as it asks, and
  /// once you pulled, until then. A return that still goes on is one from
  /// before it, and shows only in whom it takes.
  final bool untold;

  /// Whether its sheet goes away, nothing of it left to show.
  final bool going;

  final VoidCallback onClose;

  /// Pulls Pause all, as you answer what it asks; and why it can't, where
  /// the PC can't be reached, which it then says, still asking.
  final Future<String?> Function({required bool compactFirst}) onPull;

  /// The scroll of the phone's sheet it is in, which its faces take.
  final ScrollController? scroll;

  /// The room at the sheet's sides, which its working faces' rings reach
  /// into ([Avatar.reach]): what holds none of them stands in by as much.
  static const inset = EdgeInsets.symmetric(horizontal: Avatar.reach);

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final palette = Palette.of(context);
    final hours = Hours.of(context);
    final phone = Popover.inSheet(context);
    final stands = ref.watch(pauseAllProvider);
    final takes = ref.watch(pauseTakesProvider);
    final chats = ref.watch(chatsProvider).value ?? const <Chat>[];
    final projects = ref.watch(projectsProvider).value ?? const <Project>[];
    // Whether Cancel sends it away, drawn as it stood.
    final left = useRef(false);
    final last = useRef<_Shown?>(null);
    // The switch to compact first, off at each opening, and whether you
    // pulled it so, until the server tells it.
    final compacts = useState(false);
    final pulledSo = useRef(false);
    // Why your answer didn't go, once it didn't.
    final why = useState<String?>(null);
    if (!left.value) {
      last.value = switch ((stands.step, last.value)) {
        // The last ones are back, as it goes away.
        (_, final shown?) when going => (
          all: PauseAll(
            step: shown.all.step,
            held: shown.all.held,
            counted: shown.all.counted,
            named: shown.all.named,
            restartedAt: shown.all.restartedAt,
            done: {
              ...shown.all.done,
              if (shown.all.step == PauseAllStep.resuming)
                for (final chat in returningOf([
                  for (final chat in shown.all.counted) chat.id,
                ], chats))
                  if (cameBack(chat)) chat.id,
            },
          ),
          told: shown.told,
          asking: shown.asking,
        ),
        // As it asks, and as pulled, before it's told whom it holds: whom it
        // takes.
        (final step, _) when untold || step == PauseAllStep.none => (
          all: PauseAll(
            step: PauseAllStep.pausing,
            held: const [],
            counted: takes,
          ),
          told: told,
          asking: asking,
        ),
        _ => (all: stands, told: told, asking: false),
      };
    }
    final (:all, told: said, asking: asks) = last.value!;
    final step = all.step;
    if (said.compactFirst ?? false) pulledSo.value = false;
    final compacting =
        !asks &&
        step == PauseAllStep.pausing &&
        ((said.compactFirst ?? false) ||
            pulledSo.value && said.stopsBy == null);
    final hurried = ref.watch(
      pauseAllAsksProvider.select((asked) => asked.hurried),
    );
    final back = step == PauseAllStep.resuming;
    final groups = [
      for (final (_, chats) in chatsByProject(all.counted, projects)) ...chats,
    ];
    final coordinators = {for (final chat in chats) chat.id: chat};
    // Each agent as its chat's group has it, a member after its
    // coordinator, the rows in the faces' order.
    final agents = [
      for (final chat in groups)
        [
          (chat: chat, of: coordinators[chat.coordinator]),
          for (final member in membersOf(chat, all.counted))
            (chat: member, of: chat),
        ],
    ];
    bool atWork(Chat chat) =>
        !back &&
        !all.done.contains(chat.id) &&
        (chat.turnOpen || chat.compactingSince != null);
    final working = [
      for (final group in agents)
        for (final agent in group)
          if (atWork(agent.chat)) agent,
    ];
    final machine = ref.watch(machineCalledProvider);
    final muted = TextStyle(fontSize: FontSizes.s, color: palette.ink3);
    final title = switch (step) {
      _ when asks => 'Pause all',
      PauseAllStep.paused => 'All paused',
      PauseAllStep.resuming => 'Coming back',
      _ => 'Pausing all',
    };
    final line = switch (step) {
      _ when asks => switch (working.length) {
        0 => 'None is at work now.',
        1 => '1 is at work. It finishes its current step, within a minute.',
        final count =>
          '$count are at work. Each finishes its current step, within a '
              'minute.',
      },
      PauseAllStep.paused => 'Every session is kept, and nothing is running.',
      PauseAllStep.resuming => [
        if (all.restartedAt case final at?)
          '$machine restarted at ${hourLabel(at, hours)}.',
        'Each resumes where it stopped.',
      ].join(' '),
      _ => switch (said.stopsBy) {
        // Pause now cut what it compacted.
        final by? when compacting =>
          'Each stops by ${hourLabel(by, hours)} at the latest.',
        null when compacting =>
          'Each finishes its current step. Those over '
              '${AgentContext.rule ~/ 1000}k compact, then stop.',
        final by? =>
          'Each finishes its current step, by ${hourLabel(by, hours)} at the latest.',
        null => 'Each finishes its current step.',
      },
    };
    // Its rows' and its switch's line, over what each holds.
    Widget ruled({required double over, required double under}) => Padding(
      padding: EdgeInsets.only(top: over, bottom: under),
      child: PixelLine(color: palette.line),
    );
    final resumes = said.resumesAfterRestart;
    final press = ref.watch(pcPressProvider);
    void resume() {
      if (!press.reaches()) return;
      unawaited(
        ref.read(pauseAllAsksProvider.notifier).resumeAll([
          for (final chat in all.held) chat.id,
        ]),
      );
    }

    final heading = RouteTitle(
      child: CrossFade(
        alignment: Alignment.centerLeft,
        child: Text(
          title,
          key: ValueKey(title),
          style: TextStyle(
            fontSize: phone ? SheetSizes.title : FontSizes.l,
            fontWeight: FontWeight.w600,
            height: Fonts.height,
            color: palette.ink,
          ),
        ),
      ),
    );
    final count = CrossFade(
      alignment: Alignment.centerRight,
      child: Text.rich(
        key: ValueKey((asks, all.named)),
        !all.named
            ? const TextSpan()
            : asks
            ? TextSpan(
                text: agentsInChats(
                  all.counted.length,
                  listedChats(all.counted).length,
                ),
              )
            : TextSpan(
                children: [
                  TextSpan(
                    text: '${all.done.length}',
                    style: TextStyle(
                      fontWeight: FontWeight.w600,
                      color: palette.ink,
                    ),
                  ),
                  TextSpan(
                    text:
                        ' of ${all.counted.length} '
                        '${back ? 'back' : 'stopped'}',
                  ),
                ],
              ),
        style: muted.copyWith(
          fontFeatures: const [FontFeature.tabularFigures()],
        ),
      ),
    );
    // Where the phone's larger text leaves the sheet too little room, its
    // switches scroll with its faces, and its buttons stay at its foot
    // (A496).
    final larger = TextSize.larger(context);
    final switches = [
      Fold(
        fades: true,
        child: back || resumes == null
            ? null
            : Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  ruled(over: 14 - Avatar.reach, under: 13),
                  const ResumesAfterRestart(),
                ],
              ),
      ),
      Fold(
        fades: true,
        child: !asks || said.compactFirst == null
            ? null
            : Padding(
                padding: const EdgeInsets.only(top: 12),
                child: CompactsFirst(
                  on: compacts.value,
                  onChanged: (on) => compacts.value = on,
                ),
              ),
      ),
    ];
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Padding(
          padding: inset,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              // The count under its title where the phone's larger text
              // leaves both no room on one line (A496).
              if (larger)
                Wrap(
                  alignment: WrapAlignment.spaceBetween,
                  crossAxisAlignment: WrapCrossAlignment.end,
                  spacing: 12,
                  children: [heading, count],
                )
              else
                Row(
                  crossAxisAlignment: CrossAxisAlignment.baseline,
                  textBaseline: TextBaseline.alphabetic,
                  children: [
                    Expanded(child: heading),
                    const SizedBox(width: 12),
                    count,
                  ],
                ),
              const SheetUnreached(),
              Fold(
                fades: true,
                child: asks
                    ? null
                    : Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          const SizedBox(height: 10),
                          // Your pull fills it, or your Resume all.
                          ShareBar(
                            share: all.counted.isEmpty
                                ? null
                                : all.done.length / all.counted.length,
                            cause: ShareCause.yours,
                            fill: palette.ink2,
                            height: 4,
                          ),
                          SizedBox(height: phone ? 11 : 4),
                        ],
                      ),
              ),
              SizedBox(height: phone ? 3 : 6),
              // On the phone one stage's words take two lines, the next's
              // one.
              GlideSize(
                alignment: Alignment.topLeft,
                child: CrossFade(
                  alignment: Alignment.topLeft,
                  child: Text(line, key: ValueKey(line), style: muted),
                ),
              ),
              AskedWhy(asks ? why.value : null, style: muted),
            ],
          ),
        ),
        const SizedBox(height: 16 - Avatar.reach),
        Flexible(
          child: SheetFade(
            on: phone,
            child: GlideScrollView(
              bars: BarsAt.both,
              controller: scroll,
              padding: const EdgeInsets.symmetric(vertical: Avatar.reach),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Padding(
                    padding: inset,
                    child: Wrap(
                      spacing: 18,
                      runSpacing: 12,
                      crossAxisAlignment: WrapCrossAlignment.center,
                      children: [
                        for (final group in agents)
                          Wrap(
                            key: ValueKey(group.first.chat.id),
                            spacing: 6,
                            runSpacing: 6,
                            crossAxisAlignment: WrapCrossAlignment.center,
                            children: [
                              for (final (at, (:chat, :of)) in group.indexed)
                                PauseFace(
                                  key: ValueKey(chat.id),
                                  chat: chat,
                                  coordinator: of,
                                  small: at > 0,
                                  // Lit until it stops, and once it's back.
                                  dark: all.done.contains(chat.id) != back,
                                  working: back
                                      ? all.done.contains(chat.id) && chat.works
                                      : atWork(chat),
                                ),
                            ],
                          ),
                      ],
                    ),
                  ),
                  Fold(
                    fades: true,
                    child: asks || working.isEmpty
                        ? null
                        : Column(
                            crossAxisAlignment: CrossAxisAlignment.stretch,
                            children: [
                              Padding(
                                padding: inset,
                                child: ruled(over: phone ? 15 : 14, under: 7),
                              ),
                              GlideColumn(
                                fades: true,
                                children: [
                                  for (final (:chat, :of) in working)
                                    AtWorkRow(
                                      key: ValueKey(chat.id),
                                      chat: chat,
                                      coordinator: of,
                                    ),
                                ],
                              ),
                            ],
                          ),
                  ),
                  if (larger)
                    Padding(
                      padding: inset,
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: switches,
                      ),
                    ),
                ],
              ),
            ),
          ),
        ),
        Padding(
          padding: inset,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              if (!larger) ...switches,
              const SizedBox(height: 16),
              FootButtons(
                apart: true,
                children: [
                  CrossFade(
                    alignment: Alignment.centerLeft,
                    child: step == PauseAllStep.pausing
                        ? Button(
                            key: const ValueKey('Cancel'),
                            label: 'Cancel',
                            tall: phone,
                            small: false,
                            onPressed: () {
                              // It stays, with the PC out of reach, unless it
                              // only asks.
                              if (!asks && !press.reaches()) return;
                              left.value = true;
                              onClose();
                              // Nothing stopped yet as it asks.
                              if (!asks) resume();
                            },
                          )
                        : Button(
                            key: const ValueKey('Close'),
                            label: 'Close',
                            tall: phone,
                            small: false,
                            onPressed: onClose,
                          ),
                  ),
                  CrossFade(
                    alignment: Alignment.centerRight,
                    child: asks
                        ? Button(
                            key: const ValueKey('Pause all'),
                            label: 'Pause all',
                            glyph: Glyphs.pause,
                            look: ButtonLook.ink,
                            tall: phone,
                            onPressed: () async {
                              pulledSo.value = compacts.value;
                              final said = await onPull(
                                compactFirst: compacts.value,
                              );
                              if (context.mounted) why.value = said;
                            },
                          )
                        : compacting
                        ? Button(
                            key: const ValueKey('Pause now'),
                            label: 'Pause now',
                            glyph: Glyphs.pause,
                            look: ButtonLook.danger,
                            tall: phone,
                            // Off until the pause stands, and once pressed,
                            // here or on another device, which gives it a
                            // time to stop by.
                            onPressed:
                                hurried ||
                                    said.stopsBy != null ||
                                    stands.step != PauseAllStep.pausing
                                ? null
                                : ref.read(pauseAllAsksProvider.notifier).now,
                          )
                        : step == PauseAllStep.paused
                        ? HoldButton(
                            label: 'Resume all',
                            hint: 'Hold to resume',
                            tip: 'Hold for a second to resume every agent',
                            look: ButtonLook.ink,
                            tall: phone,
                            onHeld: resume,
                          )
                        : const SizedBox.shrink(),
                  ),
                ],
              ),
            ],
          ),
        ),
      ],
    );
  }
}

/// An agent on Pause all's sheet: its face alone (design page 119, rule 3),
/// [small] beside its coordinator's, moving while it's [working], or ringed
/// where nothing may move, and [dark] once it has stopped or until it's
/// back. Its name, with its chat's after a member's, is its tip, which a tap
/// shows on the phone.
class PauseFace extends StatelessWidget {
  const PauseFace({
    super.key,
    required this.chat,
    this.coordinator,
    this.small = false,
    required this.dark,
    required this.working,
  });

  final Chat chat;

  /// Its chat's coordinator, when it is a member.
  final Chat? coordinator;
  final bool small;
  final bool dark;
  final bool working;

  /// How much of a dark one shows: less than of one faded in its team, as
  /// what's still lit is what you look for here.
  static const _dark = .28;

  @override
  Widget build(BuildContext context) {
    final phone = Popover.inSheet(context);
    final name = agentNamed(chat, coordinator);
    return TouchTarget(
      child: Tip(
        tip: [name.name, ?name.of].join(' · '),
        onPhoneTap: true,
        child: Avatar(
          seed: chat.avatarSeed,
          colors: AvatarPalettes.of(chat.palette),
          size: switch ((small, phone)) {
            (false, false) => 26,
            (false, true) => 28,
            (true, false) => 20,
            (true, true) => 22,
          },
          working: working,
          ring: Palette.of(context).surface,
          dim: dark,
          dimTo: _dark,
        ),
      ),
    );
  }
}

/// [chat]'s agent as Pause all's sheet names it: a member by its name in its
/// team and the chat it's [of], its [coordinator]'s, and a chat's own agent
/// by its chat's.
({String name, String? of}) agentNamed(Chat chat, Chat? coordinator) =>
    (name: teamNameOf(chat, coordinator), of: coordinator?.name);

/// An agent still at work on Pause all's sheet (design page 119, rule 4):
/// its face, its name and its chat, the step it's on, as its chat's live
/// line draws it ([LiveWords]), and for how long, where that's known.
class AtWorkRow extends HookConsumerWidget {
  const AtWorkRow({super.key, required this.chat, this.coordinator});

  final Chat chat;

  /// Its chat's coordinator, when it is a member.
  final Chat? coordinator;

  /// The room its step keeps beside a long name: its first words.
  static const _stepLeast = 96.0;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final palette = Palette.of(context);
    final phone = Popover.inSheet(context);
    final name = agentNamed(chat, coordinator);
    final since = stepSince(chat);
    final now = useTime(
      ref.watch(clockProvider),
      (now) => since == null ? null : elapsedLabelChanges(since, now),
    );
    final muted = TextStyle(fontSize: FontSizes.s, color: palette.ink3);
    final larger = TextSize.larger(context);
    final named = Text.rich(
      TextSpan(
        children: [
          TextSpan(
            text: name.name,
            style: TextStyle(fontWeight: FontWeight.w500, color: palette.ink),
          ),
          if (name.of case final of?) TextSpan(text: ' · $of'),
        ],
      ),
      maxLines: 1,
      softWrap: false,
      overflow: TextOverflow.ellipsis,
      style: muted,
    );
    final step = chat.compactingSince == null
        ? LiveWords.of(
            chat.step,
            chat: chat.id,
            folder: chat.folder,
            style: muted,
          )
        : LiveWords.said('Compacting', style: muted);
    return Padding(
      padding: PauseSteps.inset,
      child: SizedBox(
        height: larger
            ? 2 * TextSize.line(context, FontSizes.s) + 8
            : phone
            ? 33
            : 28,
        child: Row(
          children: [
            Avatar(
              seed: chat.avatarSeed,
              colors: AvatarPalettes.of(chat.palette),
              size: phone ? 20 : 18,
              working: true,
              ring: palette.surface,
            ),
            const SizedBox(width: 10),
            Expanded(
              // Its step under its name where the phone's text is larger,
              // which leaves them no room side by side (A496).
              child: larger
                  ? Column(
                      mainAxisSize: MainAxisSize.min,
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [named, step],
                    )
                  : LayoutBuilder(
                      builder: (context, room) => Row(
                        children: [
                          ConstrainedBox(
                            constraints: BoxConstraints(
                              maxWidth: math.max(
                                0,
                                room.maxWidth - 10 - _stepLeast,
                              ),
                            ),
                            child: named,
                          ),
                          const SizedBox(width: 10),
                          Expanded(
                            child: DefaultTextStyle.merge(
                              textAlign: TextAlign.end,
                              child: step,
                            ),
                          ),
                        ],
                      ),
                    ),
            ),
            const SizedBox(width: 10),
            ConstrainedBox(
              constraints: BoxConstraints(minWidth: phone ? 40 : 46),
              child: Text(
                since == null ? '' : elapsedLabel(since, now),
                textAlign: TextAlign.end,
                style: TextStyle(
                  fontFamily: Fonts.mono,
                  fontSize: 11.5,
                  fontFeatures: const [FontFeature.tabularFigures()],
                  color: palette.ink3,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// Since when [chat]'s agent is on its step, as the server tells it, a
/// compaction since its own start; from a server that dates no step, a
/// call since its own, and any other unknown.
DateTime? stepSince(Chat chat) => switch (chat) {
  Chat(:final compactingSince?) => compactingSince,
  Chat(step: LiveStep(:final since?)) => since,
  Chat(step: StepCall(:final item)) => item.at,
  _ => null,
};

/// Whether the agents Pause all holds resume by themselves once the machine
/// has restarted (handbrake/p3 A), a switch the server keeps for every app
/// and each later pause.
class ResumesAfterRestart extends ConsumerWidget {
  const ResumesAfterRestart({super.key});

  static const label = 'Resume automatically after a restart';
  static const note = 'When off, they wait for Resume all.';

  @override
  Widget build(BuildContext context, WidgetRef ref) => _SheetSwitch(
    on: ref.watch(resumesAfterRestartProvider) ?? true,
    label: label,
    note: note,
    onChanged: ref.read(resumesAfterRestartProvider.notifier).turn,
  );
}

/// Whether the agents whose contexts are large compact before they stop, so
/// that a long pause costs no second reading of them (handbrake/p2 C): for
/// the pause it asks about alone.
class CompactsFirst extends StatelessWidget {
  const CompactsFirst({super.key, required this.on, required this.onChanged});

  final bool on;
  final ValueChanged<bool> onChanged;

  static const label = 'Compact large contexts first';
  static const note = 'For a pause of over an hour. Adds up to 2 minutes.';

  @override
  Widget build(BuildContext context) =>
      _SheetSwitch(on: on, label: label, note: note, onChanged: onChanged);
}

/// A switch on Pause all's sheet, its words first (design page 119's
/// `.sw-r`).
class _SheetSwitch extends StatelessWidget {
  const _SheetSwitch({
    required this.on,
    required this.label,
    required this.note,
    required this.onChanged,
  });

  final bool on;
  final String label;
  final String note;
  final ValueChanged<bool> onChanged;

  @override
  Widget build(BuildContext context) {
    final phone = Popover.inSheet(context);
    return DefaultTextStyle.merge(
      style: TextStyle(
        fontSize: phone ? 14 : FontSizes.s,
        fontWeight: FontWeight.w500,
        color: Palette.of(context).ink,
      ),
      child: ToggleSwitch(
        on: on,
        label: label,
        note: note,
        noteSize: phone ? FontSizes.s : FontSizes.xs,
        noteFits: true,
        wordsFirst: true,
        onChanged: onChanged,
      ),
    );
  }
}
