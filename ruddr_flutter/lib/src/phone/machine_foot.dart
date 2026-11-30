import 'package:flutter/material.dart';
import 'package:hooks_riverpod/hooks_riverpod.dart';

import '../backend/backend.dart';
import '../model/chat.dart';
import '../model/machine.dart';
import '../shell/interrupted.dart';
import '../shell/machine_panel.dart';
import '../shell/machine_state.dart';
import '../shell/out_of_reach.dart';
import '../shell/pause_all.dart';
import '../shell/providers_panel.dart';
import '../shell/status_bar.dart';
import '../shell/time.dart';
import '../theme/palette.dart';
import '../theme/tokens.dart';
import '../widgets/buttons.dart';
import '../widgets/fold.dart';
import '../widgets/glyph.dart';
import '../widgets/hold_button.dart';
import '../widgets/popover.dart';
import '../widgets/touch_target.dart';
import '../widgets/whole_pixels.dart';

/// The machine at Home's foot (the shell page's home, its pin 4; shell.md,
/// *The status bar*): the status bar's line, shorter, under a rule, in its
/// order. Each vendor's week left behind its own mark, then CPU, RAM and
/// Disk as icons with how much is in use, plain, and – for a figure the
/// server doesn't have. Its two halves each open their panel as a sheet
/// (machine.md, *Two panels*): the vendors Providers, where the resets and
/// the models' own windows are, and the machine's Machine, with Pause all
/// at its foot (phone.md, *Pause all leaves Home's foot*; L129): the foot
/// keeps the machine's line alone. While
/// Pause all pauses, holds or resumes, what the bar says of it takes a line
/// of its own over them, opening and folding there (the owner's answer on
/// A86, 1). So do the agents interrupted, and the next try (S146), a tap on
/// them opening Pause all's panel at them.
class MachineFoot extends ConsumerWidget {
  const MachineFoot({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final palette = Palette.of(context);
    // While the server can't be reached, the foot is painted and says so in
    // place of the figures, which are from before (loading.md); so it does
    // while the server answers and hc's core doesn't, with nothing to tap:
    // the desktop's foot starts it (design page 41, What holds for all).
    final reach = ref.watch(serverReachProvider);
    final coreMissing =
        !reach.lost &&
        ref.watch(
              machineProvider.select((machine) => machine.value?.coreAnswers),
            ) ==
            false;
    final paint = reach.lost || coreMissing
        ? unreachedPaint(palette, palette.page)
        : null;
    return Container(
      padding: const EdgeInsets.fromLTRB(12, 8, 12, 10),
      decoration: BoxDecoration(
        color: paint?.ground,
        border: PixelBorder.of(
          context,
          top: BorderSide(color: paint?.line ?? palette.line),
        ),
      ),
      child: paint != null
          ? Padding(
              padding: const EdgeInsets.symmetric(horizontal: 4),
              child: reach.lost
                  ? UnreachedFoot(reach: reach)
                  : const PhoneFootWords(words: "hc's core isn't running"),
            )
          : PauseAllPopovers(
              builder: (context, pulls) => _PauseAllFoot(
                pulls: pulls,
                figures: _Figures(pulls: pulls),
              ),
            ),
    );
  }
}

/// The foot's machine line (the machine page's `.ph-stat`): its two halves,
/// the vendors' and the machine's past a line between them, each opening
/// its own panel's sheet, Providers or Machine, with Pause all at
/// Machine's foot ([_MachineHold]).
class _Figures extends ConsumerWidget {
  const _Figures({required this.pulls});

  final PauseAllPulls pulls;

  /// The room at the line's ends, which each half takes its taps in, and
  /// between a half's figures.
  static const _side = 14.0;
  static const _gap = 12.0;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final palette = Palette.of(context);
    final machine = ref.watch(machineProvider).value ?? const Machine();
    Widget half({
      required String label,
      required List<(GlyphData, String, Figure, String?)> figures,
      required EdgeInsets room,
      required Widget Function(BuildContext context, VoidCallback close) panel,
    }) => Popover(
      anchor: (context, toggle) => Semantics(
        button: true,
        label: label,
        value: [
          for (final (_, name, figure, on) in figures)
            [name, figure.label, if (on != null) 'on $on'].join(' '),
        ].join(', '),
        onTap: toggle,
        excludeSemantics: true,
        child: GestureDetector(
          behavior: HitTestBehavior.opaque,
          onTap: toggle,
          child: Padding(
            padding: room,
            child: Row(
              mainAxisSize: MainAxisSize.min,
              spacing: _gap,
              children: [
                for (final (glyph, _, figure, on) in figures)
                  Row(
                    mainAxisSize: MainAxisSize.min,
                    spacing: 5,
                    children: [
                      Glyph(glyph, size: 14, color: palette.ink3),
                      Text(
                        figure.label,
                        style: TextStyle(
                          fontFamily: Fonts.mono,
                          fontSize: 12.5,
                          fontWeight: FontWeight.w500,
                          height: 1,
                          fontFeatures: const [FontFeature.tabularFigures()],
                          color: palette.ink2,
                        ),
                      ),
                      // The subscription Claude's figure is of, once
                      // there are two or more (subscriptions.md,
                      // *Providers*).
                      if (on != null)
                        Text(
                          on,
                          style: TextStyle(
                            fontFamily: Fonts.ui,
                            fontSize: FontSizes.s,
                            height: 1,
                            color: palette.ink3,
                          ),
                        ),
                    ],
                  ),
              ],
            ),
          ),
        ),
      ),
      panel: panel,
    );
    final providers = half(
      label: 'Providers',
      figures: [
        for (final vendor in vendors)
          (
            markOf(vendor),
            ref.watch(agentProvider(vendor)).name,
            leftOf(weekOf(barReadingOf(machine), vendor)),
            vendor == AgentKind.claude ? newChatsOn(machine)?.name : null,
          ),
      ],
      room: const EdgeInsets.only(left: _side),
      panel: (context, close) => ProvidersPanel(onClose: close),
    );
    final figures = half(
      label: 'Machine',
      figures: [
        (Glyphs.cpu, 'CPU', cpuOf(machine), null),
        (Glyphs.ram, 'RAM', ramOf(machine), null),
        (Glyphs.disk, 'Disk', diskOf(machine), null),
      ],
      room: const EdgeInsets.only(right: _side),
      panel: (context, close) => MachinePanel(
        onClose: close,
        foot: _MachineHold(pulls: pulls, close: close),
      ),
    );
    return Container(
      height: 40,
      decoration: BoxDecoration(
        color: palette.surface,
        borderRadius: BorderRadius.circular(Radii.card),
      ),
      // Its halves at its ends, the line midway between them, or on a
      // phone too narrow for them, as small as they must be to stay whole.
      child: LayoutBuilder(
        builder: (context, room) => FittedBox(
          fit: BoxFit.scaleDown,
          child: ConstrainedBox(
            constraints: BoxConstraints(minWidth: room.maxWidth),
            child: SizedBox(
              height: room.maxHeight,
              child: Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  providers,
                  Center(
                    child: SizedBox(
                      width: 1,
                      height: 14,
                      child: ColoredBox(color: palette.line2),
                    ),
                  ),
                  figures,
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// Pause all at the machine's sheet's foot (design page 21's `.hold`):
/// held for a second, it says the agents it pauses, members and resting
/// ones too, and those of them working, as `· 8 agents (3 working)`
/// (L137); once paused Resume all takes its place, saying the agents it
/// holds; nothing while it pauses or resumes. Once pulled, the sheet goes, and what Pause all opens rises
/// from Home's foot in its place.
class _MachineHold extends ConsumerWidget {
  const _MachineHold({required this.pulls, required this.close});

  final PauseAllPulls pulls;
  final VoidCallback close;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final all = ref.watch(pauseAllProvider);
    String agents(int count) => '· $count ${count == 1 ? 'agent' : 'agents'}';
    final live = [
      for (final chat in ref.watch(chatsProvider).value ?? const <Chat>[])
        if (pausable(chat)) chat,
    ];
    final working = live.where((chat) => chat.atWork).length;
    return switch (all.step) {
      PauseAllStep.none => HoldButton(
        label: 'Hold to pause all',
        hint: 'Hold to pause',
        tip: 'Hold for a second to pause every agent',
        glyph: Glyphs.pause,
        detail: [
          agents(live.length),
          if (working > 0) '($working working)',
        ].join(' '),
        large: true,
        onHeld: () {
          close();
          pulls.pause();
        },
      ),
      PauseAllStep.paused => HoldButton(
        label: 'Hold to resume all',
        hint: 'Hold to resume',
        tip: 'Hold for a second to resume every agent',
        look: ButtonLook.ink,
        detail: agents(all.held.length),
        large: true,
        onHeld: () {
          close();
          pulls.resume();
        },
      ),
      _ => const SizedBox.shrink(),
    };
  }
}

/// The foot's line of the machine, under what the bar says of Pause all
/// while it has anything to say ([pauseAllWords]); while it pauses, a tap on
/// its words shows its sheet again.
class _PauseAllFoot extends HookConsumerWidget {
  const _PauseAllFoot({required this.pulls, required this.figures});

  final PauseAllPulls pulls;
  final Widget figures;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final palette = Palette.of(context);
    final all = ref.watch(pauseAllProvider);
    final interrupted = ref.watch(interruptedProvider);
    final pausedAt = all.pausedAt;
    final now = useTime(
      ref.watch(clockProvider),
      (now) => all.step == PauseAllStep.paused && pausedAt != null
          ? stampLabelChanges(pausedAt, now)
          : interruptedWordsChange(interrupted, now),
    );
    final words = pauseAllWords(all, now);
    // How many agents are interrupted, and the next try, on a line of its
    // own, a tap on which opens Pause all's panel at them (S146).
    final interruptedLine = switch (interruptedWords(interrupted, now)) {
      final words? => TouchTarget(
        child: GestureDetector(
          behavior: HitTestBehavior.opaque,
          onTap: pulls.interrupted,
          child: Padding(
            padding: const EdgeInsets.only(left: 2, bottom: 8),
            child: Text(
              words,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(fontSize: FontSizes.s, color: palette.ink2),
            ),
          ),
        ),
      ),
      null => null,
    };
    final Widget? line = switch (words) {
      final words? => Padding(
        padding: const EdgeInsets.only(left: 2, bottom: 8),
        child: Row(
          spacing: 6,
          children: [
            if (all.step == PauseAllStep.paused)
              Glyph(Glyphs.pause, size: 14, color: palette.ink3),
            Flexible(
              child: Text(
                words,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(fontSize: FontSizes.s, color: palette.ink2),
              ),
            ),
          ],
        ),
      ),
      null => null,
    };
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Fold(fades: true, child: interruptedLine),
        Fold(
          fades: true,
          child: switch (line) {
            final line? when all.step == PauseAllStep.pausing => TouchTarget(
              child: GestureDetector(
                behavior: HitTestBehavior.opaque,
                onTap: pulls.sheet,
                child: line,
              ),
            ),
            _ => line,
          },
        ),
        figures,
      ],
    );
  }
}
