import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/foundation.dart' show precisionErrorTolerance;
import 'package:flutter/material.dart';
import 'package:flutter/services.dart' show HardwareKeyboard;
import 'package:flutter_hooks/flutter_hooks.dart';
import 'package:hooks_riverpod/hooks_riverpod.dart';

import '../backend/backend.dart';
import '../model/account.dart';
import '../model/agents.dart';
import '../model/chat.dart' show AgentKind;
import '../model/machine.dart';
import '../theme/form_factor.dart' show onPhoneProvider;
import '../theme/palette.dart';
import '../theme/tokens.dart';
import '../widgets/buttons.dart';
import '../widgets/control.dart';
import '../widgets/fold.dart';
import '../widgets/glide_size.dart';
import '../widgets/glyph.dart';
import '../widgets/hold_button.dart';
import '../widgets/laid_out.dart';
import '../widgets/popover.dart';
import '../widgets/state_fade.dart';
import '../widgets/whole_pixels.dart';
import '../widgets/window_focus.dart';
import 'account.dart';
import 'bar_windows.dart';
import 'machine_panel.dart';
import 'feedback.dart' show FeedbackDoor, feedbackAsksProvider;
import 'interrupted.dart';
import 'keys_sheet.dart' show keysAsksProvider;
import 'machine_state.dart';
import 'out_of_reach.dart';
import 'pair_phone.dart';
import 'pause_all.dart';
import 'pc_network.dart';
import 'pc_press.dart';
import 'providers_panel.dart';
import 'quick_note.dart';
import 'star_ask.dart' show starCardProvider;
import 'startup.dart';
import 'time.dart';
import 'window_bar.dart' show WaitingMark;
import 'window_frame.dart';

/// The status bar (shell.md, *The status bar*; the shell page's
/// `.statusbar`): the window's last row, under the rail, the chat and the
/// side panel, and plain, for calm (*Machine colours, in the panel only*).
/// Split: on its left, each agent as Orca shows it, behind its own mark,
/// the windows you keep on the bar (other-agents.md, *Usage, read alike*):
/// its week left and the time to its reset, then each other window after a
/// dot; at its right end CPU, RAM and Disk as icons with how much
/// of each is in use, then past a line Pause all ([_PauseAllEnd]). No
/// button stands before them: Ctrl+Shift+N opens the note dialog over the
/// bar's end ([QuickNoteCorner]), and Ctrl+/ Keys over the window
/// (`KeysDoor`, under `WindowKeys`; the owner's n15 on design page 97,
/// A394).
/// A figure the
/// server doesn't have reads –; once Windows' figures stopped, each says
/// why in its tip, and ↻ after Disk starts them again (S270). A new reading changes the figures where
/// they are, with no motion (motion.md, *Nothing else moves*). A vendor's
/// figure opens Providers over the bar's left end with its agent alone, and
/// Shift+click on any with every agent, each figure lit as one ground
/// (providers-split/p1 A); the machine's open Machine over its right
/// (machine.md, *Two panels*), above it, each rising from behind the bar's
/// top edge and sinking back into it (panels/p1 A), the figure whose panel
/// shows lit. Once no agent keeps a window on the bar, each
/// gone, Providers' own button stands in their place, its icon alone with
/// its tip, so that its eyes can put one back.
///
/// Its right end, from CPU to Pause all, stands whole at its right, but for
/// the machine's bars where its start needs their room (below), and its left
/// end takes the room before it: the agents that fit stand whole, in their order, and the rest fold away whole, the last
/// first, Providers' button standing after those that stay with how many
/// folded (L365).
///
/// While the server can't be reached, it is painted in the warning's tint,
/// and at its start "Can't reach the server", since when and when it tries
/// again, are the button that tries again now, the figures dimmed after it
/// (loading.md, *Out of reach*). Whatever its start says takes the room the
/// figures leave, on one line, cut with … and whole in its tip (A523; L629);
/// with no room left for its first words, the agents fold as they do beside
/// the right end, but for the one whose panel is open, which keeps its mark;
/// then the machine's bars fold away, all three at once, their shares
/// staying; and only then are those words cut. As a line comes, turns into
/// another or goes, the figures glide to their place (motion.md), and
/// Providers, over the bar's left end, stays where it opened. On Windows, with WSL off, its start offers
/// Start the WSL instead, and says each step on the way back; and with no
/// core answering the server, it says so, and starts it on a click
/// (startup.md; [startLineProvider]). For a moment after Ctrl+Shift+L, its start
/// says the theme it turned to (navigation.md, *Ctrl+Shift+L turns the
/// theme*).
///
/// A window too narrow for its right end alone cuts that off at its end.
///
/// Once the server reads where this machine stands with its account,
/// signed in or not, the R ends it on the desktop ([_AccountEnd]).
class StatusBar extends HookConsumerWidget {
  const StatusBar({super.key});

  /// How tall it is, with its line over it.
  static const height = 28.0;

  /// The room before what its left end starts with, and between its start
  /// line and the agents' figures, which bring the same room of their own.
  static const _starts = 10.0;
  static const _before = 2.0;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final palette = Palette.of(context);
    final machine = ref.watch(machineProvider).value ?? const Machine();
    // The R, on the desktop alone: Android has none, whatever its
    // screen's size (the coordinator on A285, 5). Signed out too, when it
    // offers Sign in (go-to-market/p1 A), but not before the server's
    // first reading, nor with a stage the app doesn't know.
    final accountRead =
        !ref.watch(onPhoneProvider) &&
        ref.watch(
          accountProvider.select(
            (account) => switch (account.value) {
              SignedOut() || SigningIn() || SignedIn() => true,
              AccountUnknown() || null => false,
            },
          ),
        );
    // While the server can't be reached, the bar is painted in the
    // warning's tint and says so at its start, its words the button that
    // tries again; the figures dim, as they're from before (loading.md). On
    // Windows, with WSL off, it offers to start it instead, and says each
    // step on the way back; with no core answering the server, it says so
    // (startup.md).
    final reach = ref.watch(serverReachProvider);
    final said = ref.watch(startLineProvider);
    final paint = said?.painted ?? false
        ? unreachedPaint(palette, palette.surface)
        : null;
    final dimmed = reach.lost || (said?.dimmed ?? false);
    // One shape, dimmed or not, so that a panel open over an end stays open
    // as it dims (A523).
    Widget dim(Widget figures) =>
        Opacity(opacity: dimmed ? unreachedFigures : 1, child: figures);
    final now = useTime(
      ref.watch(clockProvider),
      (now) => barResetChange(machine, now),
    );
    // Each end opens its panel over itself: its control spans the bar's
    // height, from the window's edge, so the panel stands where the
    // drawing's does. One rule for the whole bar (A125): the figure whose
    // panel shows is lit; another figure of the same end swaps the panel to
    // its own, which stays open, and the lit one closes it. Providers shows
    // the lit figure's agent, and Machine its tile (L200; providers-split/p1
    // A).
    // It shows from an agent's kind, from its own door ([_door]), or from
    // Shift+click on either, every agent ([_all]).
    final providersFrom = useState<Object?>(null);
    // The agents it shows, in the bar's order, or null for every one: kept
    // as it closes, so that it sinks as it stood.
    final providersShow = useState<List<AgentKind>?>(null);
    final agents = ref.watch(agentsProvider).value ?? Agents.none;
    final hidden = ref.watch(barWindowsHiddenProvider);
    final shown = agentsShown(machine, agents);
    // With every agent's windows kept off, and so every agent gone from
    // the bar, Providers' own button stands in their place, its door.
    final kept = [
      for (final vendor in shown)
        if (keepsAny(machine, agents.of(vendor), hidden)) vendor,
    ];
    final noneKept = kept.isEmpty;
    // How wide each agent's figure stands whole, the room before it
    // included, and Providers' button, as they last laid out, so that the
    // left end folds those that don't fit (L365); a change lays the bar
    // out again after its frame.
    final widths = useRef(<Object, double>{});
    final laidOutAgain = useState(0);
    final asked = useRef(false);
    void laidOut(Object who, Size size) {
      final was = widths.value[who];
      if (was != null && (was - size.width).abs() < precisionErrorTolerance) {
        return;
      }
      widths.value[who] = size.width;
      if (asked.value) return;
      asked.value = true;
      WidgetsBinding.instance.addPostFrameCallback((_) {
        asked.value = false;
        if (context.mounted) laidOutAgain.value++;
      });
    }

    // A figure's click shows [agents], its own agent, or the agents folded
    // behind Providers' button; Shift+click shows every agent; either swaps
    // what an open panel shows, in place, and closes it once it shows that
    // already (providers-split/p1 A).
    void Function() shows(
      Object figure,
      List<AgentKind>? agents,
      VoidCallback toggle,
    ) => () {
      final all = HardwareKeyboard.instance.isShiftPressed;
      final from = all ? _all : figure;
      final lit = providersFrom.value;
      providersFrom.value = from;
      if (lit != from) providersShow.value = all ? null : agents;
      if (lit == null || lit == from) toggle();
    };
    // Providers' own button: its icon, and how many agents [folded] for
    // room after it.
    Widget door({
      required int folded,
      required bool on,
      required VoidCallback onTap,
    }) => _Item(
      tip: 'Providers',
      on: on,
      onTap: onTap,
      children: [
        Glyph(Glyphs.limit, size: _Item.glyph, color: palette.ink2),
        if (folded > 0) _Figure('$folded'),
      ],
    );
    // The agent whose figure Providers shows from, and whether its button is:
    // neither folds away while it's open (L629).
    // A button that stood for want of any window goes as one comes back.
    final from = providersFrom.value;
    final doorStays = from == _door && providersShow.value != null;
    final doorWide = widths.value[_door] ?? 0;
    // How the agents' figures stand in [room], the least of them in none:
    // those folded, whether the open
    // one, alone by then, keeps its mark only, with no room for all of it,
    // and how wide they are, Providers' button with them where it stands.
    ({Set<AgentKind> folded, bool brief, double wide}) standing(double room) {
      if (noneKept) return (folded: const {}, brief: false, wide: doorWide);
      final folded = foldedAgents(
        room,
        kept,
        widthOf: (vendor) => widths.value[vendor] ?? 0,
        door: _VendorItem._apart + doorWide,
        stays: from is AgentKind ? from : null,
        doorStays: doorStays,
      );
      final whole = kept
          .where((vendor) => !folded.contains(vendor))
          .fold(0.0, (wide, vendor) => wide + (widths.value[vendor] ?? 0));
      final button = folded.length == kept.length
          ? doorWide
          : folded.isNotEmpty || doorStays
          ? _VendorItem._apart + doorWide
          : 0.0;
      final brief =
          from is AgentKind &&
          kept.contains(from) &&
          folded.length == kept.length - 1 &&
          whole + button > room + precisionErrorTolerance;
      return (
        folded: folded,
        brief: brief,
        wide: (brief ? _VendorItem._brief : whole) + button,
      );
    }

    // The agents' figures, in [room] once what the bar's start says has come
    // to its width.
    Widget vendors(double room, VoidCallback toggle) => Padding(
      padding: const EdgeInsets.only(left: _starts),
      child: Builder(
        builder: (context) {
          final (:folded, :brief, wide: _) = standing(room);
          // The agents grow and fold in place, so that one folding away
          // may stand past the room for a moment, cut at its end.
          return UnconstrainedBox(
            alignment: Alignment.centerLeft,
            constrainedAxis: Axis.vertical,
            clipBehavior: Clip.hardEdge,
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                _AllLit(
                  on: providersFrom.value == _all,
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      // Each agent's figure, after the room between them;
                      // one with every window kept off, or with no room
                      // left beside the right end, folds away whole, its
                      // room too, as what follows glides (motion.md).
                      for (final (index, vendor) in shown.indexed)
                        _VendorItem(
                          key: ValueKey(vendor),
                          vendor: agents.of(vendor),
                          machine: machine,
                          hidden: hidden,
                          now: now,
                          first: index == 0,
                          folded: folded.contains(vendor),
                          brief: brief && vendor == from,
                          on: providersFrom.value == vendor,
                          onTap: shows(vendor, [vendor], toggle),
                        ),
                      // Folding in as the last agent folds away, or as the
                      // first folds for room, after those that stay with
                      // how many folded, and out as they come back
                      // (motion.md). It shows those folded behind it, or,
                      // with every agent gone from the bar, every one.
                      Fold(
                        axis: Axis.horizontal,
                        child: !noneKept && folded.isEmpty && !doorStays
                            ? null
                            : Padding(
                                padding: EdgeInsets.only(
                                  left: folded.length < kept.length
                                      ? _VendorItem._apart
                                      : 0,
                                ),
                                child: door(
                                  folded: folded.length,
                                  on: providersFrom.value == _door,
                                  onTap: shows(
                                    _door,
                                    folded.isEmpty
                                        ? null
                                        : [
                                            for (final vendor in shown)
                                              if (folded.contains(vendor))
                                                vendor,
                                          ],
                                    toggle,
                                  ),
                                ),
                              ),
                      ),
                    ],
                  ),
                ),
                // Each agent kept on the bar as it stands whole, and
                // Providers' button with as many as could fold, laid out
                // out of sight, so that one folded still says whether it
                // fits again as its figures change (L365).
                Offstage(
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      for (final (index, vendor) in shown.indexed)
                        if (kept.contains(vendor))
                          LaidOut(
                            key: ValueKey(('whole', vendor)),
                            onLaidOut: (size) => laidOut(vendor, size),
                            child: _VendorItem(
                              vendor: agents.of(vendor),
                              machine: machine,
                              hidden: hidden,
                              now: now,
                              first: index == 0,
                              folded: false,
                              brief: false,
                              on: false,
                              onTap: () {},
                            ),
                          ),
                      LaidOut(
                        onLaidOut: (size) => laidOut(_door, size),
                        child: door(
                          folded: kept.length,
                          on: false,
                          onTap: () {},
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          );
        },
      ),
    );
    // app.css's `.sb-sep`.
    final line = Center(
      child: SizedBox(
        width: 1,
        height: 14,
        child: ColoredBox(color: palette.line2),
      ),
    );
    // The machine's figures, then past a line Pause all, which ends the
    // bar (shell.md, *The status bar*), the bar's room after it; the
    // Machine panel stands over the whole end, on the tile of the figure
    // that opened it (machine.md, *Two panels*). Open on another tile, a
    // figure swaps it to its own and leaves it open; on its own, it closes
    // it (L200).
    final machineOpen = useState(false);
    final tile = ref.watch(machineTileProvider);
    bool lit(MachineTile figure) => machineOpen.value && tile == figure;
    void Function() opens(MachineTile tile, VoidCallback toggle) => () {
      final shown = machineOpen.value ? ref.read(machineTileProvider) : null;
      ref.read(machineTileProvider.notifier).pick(tile);
      if (shown == null || shown == tile) toggle();
    };
    // How much of the machine's bars shows now, as they fold.
    final barsShown = useRef(<MachineTile, double>{});
    final barsWhole = MachineTile.values.length * _MachineItem._bar;
    // Whether the machine's bars stand: they fold away, all three at once,
    // once the first words of what the start says don't fit before the least
    // of the agents' figures, and those words are cut only then (L629). The
    // start finds it as it lays out, after them, so that they fold from the
    // frame after.
    final barred = useState(true);
    void barsStand(bool stand) {
      if (barred.value == stand) return;
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (context.mounted) barred.value = stand;
      });
    }

    // The machine's figures, then past a line Pause all, and past another
    // the R, on the desktop (payments.md; design page 79, rule 1), the
    // bar's room after it.
    Widget machineFigures(BuildContext context, VoidCallback toggle) => Padding(
      padding: const EdgeInsets.only(right: 6),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        spacing: 12,
        children: [
          Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Row(
                mainAxisSize: MainAxisSize.min,
                spacing: 12,
                children: [
                  _MachineItem(
                    glyph: Glyphs.cpu,
                    figure: cpuOf(machine),
                    tip: cpuTip(machine),
                    barred: barred.value,
                    onBarLaidOut: (size) =>
                        barsShown.value[MachineTile.cpu] = size.width,
                    on: lit(MachineTile.cpu),
                    onTap: opens(MachineTile.cpu, toggle),
                  ),
                  _MachineItem(
                    glyph: Glyphs.ram,
                    figure: ramOf(machine),
                    tip: ramTip(machine),
                    barred: barred.value,
                    onBarLaidOut: (size) =>
                        barsShown.value[MachineTile.memory] = size.width,
                    on: lit(MachineTile.memory),
                    onTap: opens(MachineTile.memory, toggle),
                  ),
                  _MachineItem(
                    glyph: Glyphs.disk,
                    figure: diskOf(machine),
                    tip: diskTip(machine),
                    barred: barred.value,
                    onBarLaidOut: (size) =>
                        barsShown.value[MachineTile.disk] = size.width,
                    on: lit(MachineTile.disk),
                    onTap: opens(MachineTile.disk, toggle),
                  ),
                ],
              ),
              // Once Windows' figures stopped, each reading – and saying
              // why in its tip, ↻ starts them again, folding in after Disk
              // as they stop and away as they come again, its room with it
              // (S270; motion.md).
              Fold(
                axis: Axis.horizontal,
                child: machine.windowsStopped == null
                    ? null
                    : Padding(
                        padding: const EdgeInsets.only(left: 6),
                        child: Center(
                          child: IconButtonGhost(
                            glyph: Glyphs.reload,
                            label: 'Start again',
                            onPressed: () {
                              if (!ref.read(pcPressProvider).reaches()) return;
                              ref.read(backendProvider).startLoop().ignore();
                            },
                          ),
                        ),
                      ),
              ),
            ],
          ),
          line,
          PauseAllPopovers(
            builder: (context, pulls) => _PauseAllEnd(pulls: pulls),
          ),
          if (accountRead) ...[
            line,
            const Padding(
              padding: EdgeInsets.only(left: 2),
              child: _AccountEnd(),
            ),
          ],
        ],
      ),
    );
    final machineEnd = Popover(
      over: true,
      rises: true,
      onOpen: (open) => machineOpen.value = open,
      anchor: machineFigures,
      panel: (context, close) => MachinePanel(onClose: close),
    );
    // Over the bar's end, the note dialog, which Ctrl+Shift+N opens with no
    // button for it on the desktop window (design page 20, v2; the owner's
    // n15 on design page 97: the button went); and over the window Send
    // feedback's form, which the R's menu opens (A403). Neither shows
    // anything on the bar.
    final machineEnds = Row(
      mainAxisSize: MainAxisSize.min,
      // What the dialog stands on spans the bar's height, so that it stands
      // over the bar where the page draws it.
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (ref.watch(windowFrameProvider) != null)
          const QuickNoteCorner(rises: true),
        const FeedbackDoor(),
        dim(machineEnd),
      ],
    );
    // One shape too, whatever its start says, so that a line that comes, turns
    // into another or goes leaves the figures as they stand: Providers stays
    // open, and the agents fold for it in place (A523). The line opens, folds
    // and turns to another's width in place, so that the figures glide
    // (motion.md); the agents fold by the room it comes to.
    Widget start(VoidCallback toggle) => LayoutBuilder(
      builder: (context, room) {
        // The room with the machine's bars gone, whatever shows of them now,
        // laid out before this; then the room as they rest, so that what
        // stands here goes straight to where it ends as they move.
        final free = barsShown.value.values.fold(
          room.maxWidth,
          (wide, bar) => wide + bar,
        );
        final bars =
            said == null ||
            free - barsWhole - 2 * _starts - _before - standing(0).wide >=
                FootLineView.leastOf(context, said) - precisionErrorTolerance;
        barsStand(bars);
        final rests = math.max(0.0, bars ? free - barsWhole : free);
        final widest = math.max(0.0, rests - _starts - _before);
        final lineRoom = said == null
            ? 0.0
            : math.max(
                0.0,
                // Its words first, then all the room that the figures which
                // stand beside those leave.
                (widest -
                        _starts -
                        standing(
                          bars
                              ? widest -
                                    _starts -
                                    FootLineView.leastOf(context, said)
                              : 0,
                        ).wide)
                    .floorToDouble(),
              );
        final taken = said == null
            ? 0.0
            : _starts + math.min(widths.value[_line] ?? 0, lineRoom) + _before;
        // Cut at its end while it stands past the room for a moment, as the
        // machine's bars fold away for it.
        return UnconstrainedBox(
          alignment: Alignment.centerLeft,
          constrainedAxis: Axis.vertical,
          clipBehavior: Clip.hardEdge,
          child: Row(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              _Leaving(
                leaving: said == null,
                child: Fold(
                  axis: Axis.horizontal,
                  child: said == null
                      ? null
                      : ConstrainedBox(
                          constraints: BoxConstraints(maxWidth: rests),
                          child: GlideSize(
                            child: Padding(
                              padding: const EdgeInsets.only(
                                left: _starts,
                                right: _before,
                              ),
                              child: Center(
                                widthFactor: 1,
                                child: LaidOut(
                                  onLaidOut: (size) => laidOut(_line, size),
                                  child: ConstrainedBox(
                                    constraints: BoxConstraints(
                                      maxWidth: lineRoom,
                                    ),
                                    child: Builder(
                                      builder: (context) => IgnorePointer(
                                        ignoring: _Leaving.of(context),
                                        child: FootLineView(said),
                                      ),
                                    ),
                                  ),
                                ),
                              ),
                            ),
                          ),
                        ),
                ),
              ),
              dim(
                vendors(
                  bars ? math.max(0, rests - taken - _starts) : 0,
                  toggle,
                ),
              ),
            ],
          ),
        );
      },
    );
    // Providers stands over the bar's left end, whatever that says before the
    // figure it opened from (machine.md, *Two panels*), so that nothing it
    // says moves it (L629).
    final startEnd = Popover(
      over: true,
      overLeft: true,
      rises: true,
      onOpen: (open) {
        if (!open) providersFrom.value = null;
      },
      anchor: (context, toggle) => start(toggle),
      panel: (context, close) =>
          ProvidersPanel(agents: providersShow.value, onClose: close),
    );
    // Its line is drawn over it, taking no room, so that each end's control
    // starts at the bar's top.
    return Container(
      height: height,
      color: paint?.ground ?? palette.surface,
      foregroundDecoration: BoxDecoration(
        border: PixelBorder.of(
          context,
          top: BorderSide(color: paint?.line ?? palette.line),
        ),
      ),
      child: ClipRect(
        child: CustomMultiChildLayout(
          delegate: _BarEnds(),
          children: [
            LayoutId(id: _BarEnds.start, child: startEnd),
            LayoutId(id: _BarEnds.end, child: machineEnds),
          ],
        ),
      ),
    );
  }
}

/// The window's start line, at the foot of the phone's frame on a desktop,
/// under whatever it shows (A401): what the status bar's start is to the
/// wide frame, [FootLineView] with its words and buttons, painted as the bar
/// is, opening in place as the line says something and folding away as it
/// says nothing more. The line is the window's one fact
/// ([startLineProvider]), so a line in sight stays in sight as the window
/// crosses from one frame to the other. Its words take as many lines as
/// they need, and a button stands under them where it doesn't fit beside
/// them; what folds away takes no click (A401's round 5 ruling). A phone
/// itself has none.
class StartLineFoot extends ConsumerWidget {
  const StartLineFoot({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final palette = Palette.of(context);
    final said = ref.watch(startLineProvider);
    final paint = said?.painted ?? false
        ? unreachedPaint(palette, palette.surface)
        : null;
    return _Leaving(
      leaving: said == null,
      child: Fold(
        child: switch (said) {
          null => null,
          final said => Container(
            constraints: const BoxConstraints(minHeight: StatusBar.height),
            color: paint?.ground ?? palette.surface,
            foregroundDecoration: BoxDecoration(
              border: PixelBorder.of(
                context,
                top: BorderSide(color: paint?.line ?? palette.line),
              ),
            ),
            padding: const EdgeInsets.fromLTRB(10, 2, 10, 2),
            alignment: Alignment.centerLeft,
            child: Builder(
              builder: (context) => IgnorePointer(
                ignoring: _Leaving.of(context),
                child: FootLineView(said, wraps: true),
              ),
            ),
          ),
        },
      ),
    );
  }
}

/// Whether the start line's foot folds away, what it shows taking no click
/// as it does.
class _Leaving extends InheritedWidget {
  const _Leaving({required this.leaving, required super.child});

  final bool leaving;

  static bool of(BuildContext context) =>
      context.dependOnInheritedWidgetOfExactType<_Leaving>()?.leaving ?? false;

  @override
  bool updateShouldNotify(_Leaving oldWidget) => leaving != oldWidget.leaving;
}

/// What Providers shows from while its own button opened it: the door that
/// stands on the bar once no agent keeps a window there, or once one folds
/// for room.
const _door = #providers;

/// What the bar's start says, as its width is kept among the agents'.
const _line = #line;

/// What Providers shows from while Shift+click on a figure opened it with
/// every agent (providers-split/p1 A).
const _all = #allProviders;

/// How each agent's figure's tip ends (providers-split/p1 A).
const allProvidersTip = 'Shift+click: all providers';

/// Of the agents [kept] on the bar, in its order, each as wide as [widthOf]
/// says with the room before it, those that fold away for [room]: none
/// where all fit; else the last first, until those left fit beside
/// Providers' button, [door] wide with the room before it, which then
/// stands after them (L365). The one that [stays], as its panel is open,
/// never folds; and while the button's own is, [doorStays], they fit beside
/// it or fold (L629).
Set<AgentKind> foldedAgents(
  double room,
  List<AgentKind> kept, {
  required double Function(AgentKind vendor) widthOf,
  required double door,
  AgentKind? stays,
  bool doorStays = false,
}) {
  var wide = kept.fold(0.0, (wide, vendor) => wide + widthOf(vendor));
  if (!doorStays && wide <= room + precisionErrorTolerance) return const {};
  final folded = <AgentKind>{};
  for (final vendor in kept.reversed) {
    if (wide + door <= room + precisionErrorTolerance) break;
    if (vendor == stays) continue;
    wide -= widthOf(vendor);
    folded.add(vendor);
  }
  return folded;
}

/// The bar's two ends: its right one ([end]) whole at its right, and its
/// left one ([start]) in the room before it, the room between them short;
/// a bar too narrow for its right end alone shows that from its start.
class _BarEnds extends MultiChildLayoutDelegate {
  _BarEnds();

  static const start = #start;
  static const end = #end;

  /// The room between the two ends.
  static const _apart = 12.0;

  @override
  void performLayout(Size size) {
    final ends = layoutChild(
      end,
      BoxConstraints(minHeight: size.height, maxHeight: size.height),
    );
    layoutChild(
      start,
      BoxConstraints(
        maxWidth: math.max(0, size.width - ends.width - _apart),
        minHeight: size.height,
        maxHeight: size.height,
      ),
    );
    positionChild(start, Offset.zero);
    positionChild(end, Offset(math.max(0, size.width - ends.width), 0));
  }

  @override
  bool shouldRelayout(_BarEnds oldDelegate) => false;
}

/// The ground every agent's figure and Providers' button light as one while
/// Providers shows every agent, as Shift+click opened it (split.html's
/// `.q-prov.lit`; providers-split/p1 A): a figure's own, fading in and out
/// as it does.
class _AllLit extends StatelessWidget {
  const _AllLit({required this.on, required this.child});

  final bool on;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    final raised = Palette.of(context).hoverRaised;
    return StateFade(
      on: on,
      builder: (context, t, content) => DecoratedBox(
        decoration: BoxDecoration(
          color: raised.withValues(alpha: raised.a * t),
          borderRadius: BorderRadius.circular(Radii.control(_Item.height)),
        ),
        child: content,
      ),
      child: child,
    );
  }
}

/// One of the machine's figures in the bar: its icon, how much is in use,
/// and its mini bar of it, which folds away where it isn't [barred]; lit
/// ([on]) while Machine shows its tile.
class _MachineItem extends StatelessWidget {
  const _MachineItem({
    required this.glyph,
    required this.figure,
    required this.tip,
    required this.barred,
    required this.onBarLaidOut,
    required this.on,
    required this.onTap,
  });

  final GlyphData glyph;
  final Figure figure;
  final String tip;
  final bool barred;

  /// Told how much of its bar shows, the room before it included, each time
  /// that is laid out.
  final ValueChanged<Size> onBarLaidOut;
  final bool on;
  final VoidCallback onTap;

  /// How wide its bar stands whole, the room before it included.
  static const _bar = _Item.gap + MiniBar.width;

  @override
  Widget build(BuildContext context) => _Item(
    tip: tip,
    on: on,
    onTap: onTap,
    children: [
      Glyph(glyph, size: _Item.glyph, color: Palette.of(context).ink2),
      Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          _Figure(figure.label),
          // The room before it folds away with it.
          LaidOut(
            onLaidOut: onBarLaidOut,
            child: Fold(
              axis: Axis.horizontal,
              child: barred
                  ? Padding(
                      padding: const EdgeInsets.only(left: _Item.gap),
                      child: MiniBar(share: figure.shown),
                    )
                  : null,
            ),
          ),
        ],
      ),
    ],
  );
}

/// An agent's remaining in the bar, as Orca shows it ([barReadingOf];
/// other-agents.md, *Usage, read alike*): its mark, then the windows you
/// keep on the bar, in Providers' order, its week leading: the first a mini
/// bar of what's left of it, that share and the time to its reset, and its
/// name where it isn't the one that leads; then each other after a dot,
/// its share and its name. One not read yet reads – on an empty bar. With
/// its subscriptions combined, Claude reads its week in all, with no
/// subscription's name (the providers page's `#bar`). Lit ([on]) while
/// Providers shows its agent alone from it; its tip ends saying what
/// Shift+click does ([allProvidersTip]). With every window kept off, it
/// folds away, the room before it too, and a window whose eye goes off
/// folds away whole (motion.md). Its figures and its tip read the agent
/// once per reading of its windows, whatever else of the machine moves.
class _VendorItem extends HookConsumerWidget {
  const _VendorItem({
    super.key,
    required this.vendor,
    required this.machine,
    required this.hidden,
    required this.now,
    required this.first,
    required this.folded,
    required this.brief,
    required this.on,
    required this.onTap,
  });

  final AgentDescriptor vendor;
  final Machine machine;

  /// The windows kept off the bar ([barWindowsHiddenProvider]).
  final Set<KeptWindow> hidden;
  final DateTime now;

  /// Whether it is the bar's first agent, with no room before it.
  final bool first;

  /// Whether it folds away for the room its right end leaves (L365).
  final bool folded;

  /// Whether only its mark shows, its bar and figures folded away: its panel
  /// is open, so that it stays, with no room for all of it (L629).
  final bool brief;
  final bool on;
  final VoidCallback onTap;

  /// The room between two agents' figures.
  static const _apart = 12.0;

  /// How wide it stands [brief].
  static const _brief = 2 * _Item.padding + _Item.glyph;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final read = useMemoized(() => barReadingOf(machine, vendor), [
      VendorsReading(machine),
      vendor,
    ]);
    final palette = Palette.of(context);
    final kind = vendor.kind;
    final kept = [
      for (final window in read.windows)
        if (!keptOff(hidden, kind, window)) window,
    ];
    final leading = kept.firstOrNull;
    final item = _Item(
      tip: '${vendorTip(machine, vendor, now, read: read)} · $allProvidersTip',
      on: on,
      onTap: onTap,
      children: [
        Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Glyph(agentMarkOf(vendor), size: _Item.glyph, color: palette.ink2),
            Fold(
              axis: Axis.horizontal,
              child: brief
                  ? null
                  : Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        const SizedBox(width: _Item.gap),
                        MiniBar(share: leading?.left.shown),
                        const SizedBox(width: _Item.gap),
                        // Its figures, each in its own fold, after its own
                        // room, so that one whose eye goes off folds away
                        // whole, the room before it too, as what follows
                        // glides (motion.md).
                        if (read.windows.isEmpty) const _Figure('–'),
                        for (final window in read.windows)
                          Fold(
                            key: ValueKey(('window', window.name)),
                            axis: Axis.horizontal,
                            child: switch (window) {
                              _ when !kept.contains(window) => null,
                              _ when window == leading => _Leading(
                                window: window,
                                named: window != read.lead,
                                now: now,
                              ),
                              _ => _Dotted(
                                figure: window.left.label,
                                name: window.name,
                              ),
                            },
                          ),
                      ],
                    ),
            ),
          ],
        ),
      ],
    );
    return Fold(
      axis: Axis.horizontal,
      child: folded || (read.windows.isNotEmpty && kept.isEmpty)
          ? null
          : Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                // The room before it folds away too where it stands alone.
                if (!first)
                  Fold(
                    axis: Axis.horizontal,
                    child: brief ? null : const SizedBox(width: _apart),
                  ),
                item,
              ],
            ),
    );
  }
}

/// The window that leads an agent's figure on the bar: its share, the time
/// to its reset, and its name after them where it isn't the one that leads
/// the agent ([named]), as its week does.
class _Leading extends StatelessWidget {
  const _Leading({
    required this.window,
    required this.named,
    required this.now,
  });

  final BarWindow window;
  final bool named;
  final DateTime now;

  @override
  Widget build(BuildContext context) => Row(
    mainAxisSize: MainAxisSize.min,
    children: [
      _Figure(window.left.label),
      if (resetLabel(window.resetAfter(now), now) case final reset?)
        _After(_Figure(reset, muted: true)),
      if (named) _After(_Figure(window.name, muted: true)),
    ],
  );
}

/// What follows an agent's figure in the bar, [child], after the room
/// between the bar's words.
class _After extends StatelessWidget {
  const _After(this.child);

  final Widget child;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(left: _Item.gap),
    child: child,
  );
}

/// One of an agent's windows after the one that leads it in the bar, past
/// a dot: its [figure], and its [name] muted, as Claude's 5 h or Fable ·
/// week.
class _Dotted extends StatelessWidget {
  const _Dotted({required this.figure, required this.name});

  final String figure;
  final String name;

  @override
  Widget build(BuildContext context) => _After(
    Row(
      mainAxisSize: MainAxisSize.min,
      spacing: _Item.gap,
      children: [
        const _Figure('·', muted: true),
        _Figure(figure),
        _Figure(name, muted: true),
      ],
    ),
  );
}

/// What a figure of the bar is drawn on (app.css's `.sb-it`): on no ground
/// until hovered, or while what it opened shows ([on]), as its panel; its
/// tip saying what it reads.
class _Item extends StatelessWidget {
  const _Item({
    required this.tip,
    required this.onTap,
    required this.children,
    this.on = false,
  });

  final String tip;
  final VoidCallback onTap;
  final List<Widget> children;

  /// Whether it shows its ground as when hovered, as what it opened stands.
  final bool on;

  /// The room on each side of what it holds.
  static const padding = 4.0;

  /// How large its icon or mark is, and the room between what it holds.
  static const glyph = 13.0;
  static const gap = 6.0;

  /// How tall its ground stands.
  static const height = 22.0;

  @override
  Widget build(BuildContext context) {
    final palette = Palette.of(context);
    return Control(
      onTap: onTap,
      on: on,
      says: ControlSays.label,
      label: tip,
      tip: tip,
      opaque: true,
      builder: (context, look, content) => Container(
        height: height,
        padding: const EdgeInsets.symmetric(horizontal: padding),
        decoration: BoxDecoration(
          color: palette.hoverRaised.withValues(
            alpha: palette.hoverRaised.a * look.lit,
          ),
          borderRadius: BorderRadius.circular(Radii.control(height)),
        ),
        child: content,
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        spacing: gap,
        children: children,
      ),
    );
  }
}

/// Pause all at the bar's end (the shell page's `.btn.hold`, and its
/// pausing and paused states' `.sb-it`): Pause all, held for a second to
/// pull it; while it pauses, how many have stopped, a click on which shows
/// its sheet again; once paused, when and what it paused, whose click shows
/// its sheet too where the server stops each agent at its step, and Resume
/// all, held as long; while it resumes, how many are back ([pauseAllWords]);
/// and before them, while any agent is interrupted, how many, and the next
/// try, which opens its panel at them ([interruptedWords]).
class _PauseAllEnd extends HookConsumerWidget {
  const _PauseAllEnd({required this.pulls});

  final PauseAllPulls pulls;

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
    final stays = ref.watch(
      pauseAllToldProvider.select((told) => told.value != null),
    );
    final interruptedLine = interruptedWords(interrupted, now);
    final style = TextStyle(
      fontSize: FontSizes.s,
      height: 1,
      color: palette.ink2,
    );
    return Row(
      mainAxisSize: MainAxisSize.min,
      spacing: 12,
      children: [
        // How many agents are interrupted, and Ruddr's next try, which
        // opens Pause all's panel at them (S146; agents.md, *One place for
        // all of them*).
        if (interruptedLine != null)
          _Item(
            tip: 'Show the agents interrupted',
            onTap: pulls.interrupted,
            children: [Text(interruptedLine, style: style)],
          ),
        if (words != null)
          switch (all.step) {
            PauseAllStep.pausing => _Item(
              tip: 'Show what Pause all waits for',
              onTap: pulls.sheet,
              children: [Text(words, style: style)],
            ),
            // The agents back, which opens their sheet (return/p1 A).
            PauseAllStep.resuming => _Item(
              tip: 'Show the agents coming back',
              onTap: pulls.sheet,
              children: [Text(words, style: style)],
            ),
            // Where its sheet stays, and its switch with it (A489).
            PauseAllStep.paused when stays => _Item(
              tip: 'Show the agents paused',
              onTap: pulls.sheet,
              children: [
                Glyph(Glyphs.pause, size: _Item.glyph, color: palette.ink2),
                Text(words, style: style),
              ],
            ),
            _ => Padding(
              padding: const EdgeInsets.symmetric(horizontal: 4),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                spacing: 6,
                children: [
                  if (all.step == PauseAllStep.paused)
                    Glyph(Glyphs.pause, size: _Item.glyph, color: palette.ink2),
                  Text(words, style: style),
                ],
              ),
            ),
          },
        if (all.step == PauseAllStep.none)
          HoldButton(
            label: 'Pause all',
            hint: 'Hold to pause',
            tip: 'Hold for a second to pause every agent',
            glyph: Glyphs.pause,
            small: true,
            onHeld: pulls.pause,
            onTap: pulls.ask,
          ),
        if (all.step == PauseAllStep.paused)
          HoldButton(
            label: 'Resume all',
            hint: 'Hold to resume',
            tip: 'Hold for a second to resume every agent',
            look: ButtonLook.ink,
            small: true,
            onHeld: pulls.resume,
          ),
      ],
    );
  }
}

/// A figure's words in the bar (app.css's `.sb-v`), or, [muted], a reset's
/// time and a model's name beside it (`.sb-t`).
class _Figure extends StatelessWidget {
  const _Figure(this.text, {this.muted = false});

  final String text;
  final bool muted;

  @override
  Widget build(BuildContext context) {
    final palette = Palette.of(context);
    return Text(
      text,
      style: TextStyle(
        fontFamily: Fonts.mono,
        fontSize: 11.5,
        fontWeight: muted ? FontWeight.w400 : FontWeight.w500,
        height: 1,
        fontFeatures: const [FontFeature.tabularFigures()],
        color: muted ? palette.ink3 : palette.ink,
      ),
    );
  }
}

/// A figure's mini bar in the status bar (app.css's `.mini`): its [share]
/// filled, plain, and empty while there is none.
class MiniBar extends StatelessWidget {
  const MiniBar({super.key, required this.share});

  /// How wide it stands, full or not.
  static const width = 24.0;

  /// The whole percent it fills, or null for none.
  final int? share;

  @override
  Widget build(BuildContext context) {
    final palette = Palette.of(context);
    // A thin bar's ends, round.
    final shape = BorderRadius.circular(Radii.round);
    return SizedBox(
      width: width,
      height: 3,
      child: DecoratedBox(
        decoration: BoxDecoration(color: palette.line2, borderRadius: shape),
        child: switch (share) {
          final share? when share > 0 => FractionallySizedBox(
            alignment: Alignment.centerLeft,
            widthFactor: share / 100,
            child: DecoratedBox(
              decoration: BoxDecoration(
                color: palette.ink3,
                borderRadius: shape,
              ),
            ),
          ),
          _ => null,
        },
      ),
    );
  }
}

/// The R at the bar's right end, on its own after Pause all, signed in or
/// out (payments.md, *Nothing on the desk waits on a sign-in*; design page
/// 79, rules 1 to 8): the app's mark, lit while its menu shows, which rises
/// The R at the bar's right end, on its own after Pause all, signed in or
/// out (payments.md, *Nothing on the desk waits on a sign-in*; design page
/// 79, rules 1 to 8): the app's mark, lit while its menu shows, which rises
/// from it and sinks back into it ([AccountMenu]), standing 8 in from the
/// window's right edge; each time it opens on your account, the server is
/// asked to read the plan again. Its dot
/// turns amber while your plan waits on you, with a declined card, a
/// cancel ahead or an ended plan, as the title bar's does for Needs you,
/// and takes the R's colour otherwise (the payments page's #paying, rule
/// 1).
///
/// Pair a phone in its menu sinks the menu as its own panel rises from the
/// R in its place (design page 84, #desk-qr-side; [PairPhonePanel]), the R
/// lit while that shows too, and a click on the R sinks that. Its code ends
/// as the panel starts to sink, at once (motion.md), and one opened again
/// as it sinks shows a new code.
/// While a checkout from the offer is waited for, signed in, the window
/// coming to the front asks the server to look for its plan at once.
class _AccountEnd extends HookConsumerWidget {
  const _AccountEnd();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final waits = ref.watch(
      accountProvider.select(
        (account) => switch (account.value) {
          SignedIn(:final held?) => held.waits,
          _ => false,
        },
      ),
    );
    final menuOpen = useState(false);
    final pairOpen = useState(false);
    final pairAsks = useMemoized(PopoverAsks.new);
    useEffect(() => pairAsks.dispose, [pairAsks]);
    final pairs = ref.watch(pcNetworkProvider) != null;
    final menuAsks = ref.watch(accountMenuAsksProvider);
    final focused = WindowFocus.of(context);
    final wasFocused = useRef(focused);
    useEffect(() {
      final cameToFront = focused && !wasFocused.value;
      wasFocused.value = focused;
      final checkout = ref.read(signInAskProvider).checkout;
      if (cameToFront &&
          checkout != null &&
          ref.read(clockProvider).now().isBefore(checkout.until) &&
          ref.read(accountProvider).value is SignedIn) {
        ref.read(backendProvider).readPlan().ignore();
      }
      return null;
    }, [focused]);
    return Popover(
      over: true,
      rises: true,
      outdent: -2,
      asks: pairAsks,
      onOpen: (shows) {
        pairOpen.value = shows;
        if (!ref.read(pairPhoneProvider.exists)) return;
        if (shows) {
          // Opened again as it sank, it shows a new code: the one it
          // showed ended as it started to sink.
          ref.invalidate(pairPhoneProvider);
        } else {
          ref.read(pairPhoneProvider.notifier).end();
        }
      },
      anchor: (context, togglePair) => Popover(
        over: true,
        rises: true,
        outdent: -2,
        asks: menuAsks,
        onOpen: (shows) {
          menuOpen.value = shows;
          if (!shows) return;
          final account = ref.read(accountProvider).value;
          // Each time it opens on your account, the plan your account holds
          // is read again, as it may have changed on the site; the server
          // reads it itself as you sign in.
          if (account is SignedIn) {
            ref.read(backendProvider).readPlan().ignore();
          }
          // And on the offer, Anywhere's price, which the server keeps a
          // while (A438).
          if (offerOf(account) != null) {
            ref.read(anywherePriceProvider.notifier).ask();
          }
        },
        anchor: (context, toggleMenu) => Center(
          child: _Item(
            tip: 'Ruddr: your plan',
            on: menuOpen.value || pairOpen.value,
            onTap: pairOpen.value ? togglePair : toggleMenu,
            children: [WaitingMark(waits: waits, size: 14)],
          ),
        ),
        panel: (context, close) => AccountMenu(
          close: close,
          onPair: pairs
              ? () {
                  close();
                  pairAsks.ask();
                }
              : null,
          onKeys: () {
            close();
            ref.read(keysAsksProvider).ask();
          },
          onFeedback: () {
            close();
            ref.read(feedbackAsksProvider).ask();
          },
          onStar: () {
            close();
            unawaited(ref.read(starCardProvider.notifier).star());
          },
        ),
      ),
      panel: (context, close) => PairPhonePanel(onClose: close),
    );
  }
}
