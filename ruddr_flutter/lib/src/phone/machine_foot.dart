import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/foundation.dart' show listEquals;
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:hooks_riverpod/hooks_riverpod.dart';

import '../backend/backend.dart';
import '../model/agents.dart';
import '../model/count_label.dart';
import '../model/machine.dart';
import '../model/pairing.dart';
import '../shell/bar_panel.dart';
import '../shell/changes_state.dart';
import '../shell/disk_trouble.dart';
import '../shell/feedback.dart'
    show AnswerSheet, FeedbackDoor, feedbackAsksProvider;
import '../shell/interrupted.dart';
import '../shell/machine_panel.dart';
import '../shell/machine_state.dart';
import '../shell/notifications_off.dart';
import '../shell/on_its_way.dart';
import '../shell/out_of_reach.dart';
import '../shell/pairing_state.dart';
import '../shell/pause_all.dart';
import '../shell/pc_press.dart';
import '../shell/providers_panel.dart';
import '../shell/status_bar.dart' show StatusBar;
import '../shell/time.dart';
import '../shell/window_frame.dart' show windowFrameProvider;
import '../theme/palette.dart';
import '../theme/tokens.dart';
import '../widgets/ask_once.dart';
import '../widgets/buttons.dart';
import '../widgets/fold.dart';
import '../widgets/glyph.dart';
import '../widgets/head_link.dart';
import '../widgets/hold_button.dart';
import '../widgets/popover.dart';
import '../widgets/touch_target.dart';
import '../widgets/under_sheet.dart';
import '../widgets/whole_pixels.dart';
import 'pair_with_pc.dart'
    show PcMovedFoot, leaveDemoProvider, openPrivacyPage, privacyLabel;

/// The machine at Home's foot (the shell page's home, its pin 4; shell.md,
/// *The status bar*): the status bar's line, shorter, under a rule, in its
/// order. Each agent's leading window left behind its own mark, its week,
/// or its longest where it has none ([barReadingOf]), then CPU, RAM and
/// Disk as icons with how much is in use, plain, and – for a figure the
/// server doesn't have. Its two halves each open their panel as a sheet
/// (machine.md, *Two panels*): the agents' Providers, where the resets and
/// their other windows are, and the machine's Machine, with Pause all
/// at its foot (phone.md, *Pause all leaves Home's foot*; L129), and under
/// it Ruddr's version with What's new, [onWhatsNew] (small/p2 A): the foot
/// keeps the machine's line alone. While
/// Pause all pauses, holds or resumes, what the bar says of it takes a line
/// of its own over them, opening and folding there (the owner's answer on
/// A86, 1). So do the agents interrupted, and the next try (S146), a tap on
/// them opening Pause all's panel at them. In the demo, the band says it's
/// one in the figures' place, with Leave ([DemoBand]; stores-demo/p1 A).
///
/// Under Projects' foot, which has no machine, it says what's wrong alone,
/// with no [figures].
class MachineFoot extends HookConsumerWidget {
  const MachineFoot({super.key, this.onWhatsNew, this.figures = true});

  /// What Machine's sheet's What's new does, once the sheet closes: opens
  /// What's new over Home.
  final VoidCallback? onWhatsNew;

  /// Whether the machine's line stands under what's wrong with its disk.
  final bool figures;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final palette = Palette.of(context);
    // The demo's root says it's the demo, in place of all the rest.
    if (ref.watch(leaveDemoProvider) case final leave?) {
      return DemoBand(onLeave: leave);
    }
    // While the server can't be reached, the phone's foot is painted and
    // says so in place of the figures, which are from before (loading.md);
    // so it does while another holds this app's claim (S269; the pairing
    // page, 12), and while the server answers and hc's core doesn't, with
    // nothing to tap: the desktop's foot starts it (design page 41, What
    // holds for all). On a desktop, the window's start line says each, in
    // the frame's foot under Home ([StartLineFoot]), and Home's says
    // nothing of the server or of WSL, words or button (A401's round 5
    // ruling): wherever the window has a frame, where that foot stands.
    final desktop = ref.watch(windowFrameProvider) != null;
    final reach = ref.watch(serverReachProvider);
    final lost = ref.watch(phoneUnreachedProvider);
    // Its computer's own word that it sleeps says why it's out of reach, on a
    // calm ground (design page 139), before where a look for it went.
    final sleeps = ref.watch(
      phoneAsleepProvider.select((word) => word != null),
    );
    final pairing = ref.watch(appPairingProvider);
    final unpaired = !desktop && !reach.lost && pairing == AppPairing.held;
    // What's wrong with the disk stands over the figures, which are from
    // now: painted while it keeps nothing, before hc's core, which can't
    // start on it, and in the foot's own ground while it's nearly full
    // (A536; loading.md, *A disk that takes no writes*).
    final trouble = ref.watch(phoneDiskTroubleProvider);
    final keepsNothing = trouble?.keepsNothing ?? false;
    final coreMissing =
        !desktop &&
        !reach.lost &&
        !unpaired &&
        !keepsNothing &&
        ref.watch(
              machineProvider.select((machine) => machine.value?.coreAnswers),
            ) ==
            false;
    // While its pushed code is on its way, the phone says so in their
    // place, as every wait does once it has held (loading.md), the machine
    // named as Machine's head names it (S269).
    final pairingWith = useOnItsWay(
      !reach.lost && pairing == AppPairing.waiting
          ? ref.watch(machineCalledProvider)
          : null,
    );
    // A phone paired on the Wi-Fi whose look found none of its PC's ways
    // in answering says where it looked, with Scan again, in place of its
    // server out of reach (A315); one whose look found its PC, though its
    // streams don't open, is out of reach as any.
    final moved = switch (ref.watch(pairedPcProvider)) {
      final pc? when !sleeps && !ref.watch(pcAnswersProvider) => pc,
      _ => null,
    };
    // Once something called you here with this phone's notifications off, it
    // says so, till they're on or you close it (A599).
    final calledWhileOff = ref.watch(phoneCalledWhileOffProvider);
    final feedback = ref.watch(feedbackAsksProvider);
    final instead = lost || unpaired || coreMissing;
    final paint = sleeps
        ? asleepPaint(palette)
        : instead || keepsNothing
        ? unreachedPaint(palette, palette.page)
        : null;
    // What opens from here stands over the foot, whatever the foot says
    // meanwhile (A570): what Pause all opens from the sheet's foot too, which
    // it holds from over what changes.
    return PauseAllPopovers(
      builder: (context, pulls) => _AskUnpair(
        foot: (unpair) => Container(
          padding: const EdgeInsets.fromLTRB(12, 8, 12, 10),
          decoration: BoxDecoration(
            color: paint?.ground,
            border: PixelBorder.of(
              context,
              top: BorderSide(color: paint?.line ?? palette.line),
            ),
          ),
          child: instead
              ? Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 4),
                  child: lost
                      ? switch (moved) {
                          final pc? => PcMovedFoot(
                            name: ref.watch(machineCalledProvider),
                            address: pc.addresses.first,
                          ),
                          null => StillUnderSheet(
                            child: UnreachedFoot(reach: reach),
                          ),
                        }
                      : unpaired
                      ? const PhoneFootWords(
                          words: unpairedWords,
                          detail: unpairedDetail,
                        )
                      : PhoneFootWords(
                          words: "Your agents can't run now.",
                          detail:
                              'Open Ruddr on '
                              '${ref.watch(machineCalledProvider)}.',
                        ),
                )
              : pairingWith != null
              ? Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 4),
                  child: OnItsWayLine(what: 'Pairing with $pairingWith'),
                )
              : Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Fold(
                      child: trouble == null
                          ? null
                          : Padding(
                              padding: EdgeInsets.fromLTRB(
                                4,
                                0,
                                4,
                                figures ? 8 : 0,
                              ),
                              child: _DiskSays(trouble),
                            ),
                    ),
                    Fold(
                      child: !calledWhileOff
                          ? null
                          : Padding(
                              padding: EdgeInsets.fromLTRB(
                                4,
                                0,
                                0,
                                figures ? 8 : 0,
                              ),
                              child: const _CalledWhileOff(),
                            ),
                    ),
                    if (figures)
                      _PauseAllFoot(
                        pulls: pulls,
                        figures: _Figures(
                          pulls: pulls,
                          onWhatsNew: onWhatsNew,
                          onFeedback: feedback.ask,
                          onUnpair: unpair,
                        ),
                      ),
                  ],
                ),
        ),
      ),
    );
  }
}

/// What's wrong with the disk your agents' work stands on, [trouble], as
/// Home's foot says it over the machine's figures (A536), in the desktop
/// foot's words, with nothing to tap: the server looks again by itself.
class _DiskSays extends HookConsumerWidget {
  const _DiskSays(this.trouble);

  final DiskTrouble trouble;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final hours = Hours.of(context);
    final now = useTime(
      ref.watch(clockProvider),
      (now) => diskTroubleChanges(trouble, now),
    );
    return PhoneFootWords(
      words: diskTroubleWords(trouble),
      detail: diskTroubleDetail(trouble, now, hours),
      glyph: trouble.keepsNothing ? Glyphs.offline : Glyphs.disk,
    );
  }
}

/// That something called you with this phone's notifications off, as Home's
/// foot says it over the machine's figures (A599), with Open Settings and ×,
/// which takes it away.
class _CalledWhileOff extends ConsumerWidget {
  const _CalledWhileOff();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final off = ref.read(notificationsOffProvider.notifier);
    return PhoneFootWords(
      words: calledWhileOffWords,
      glyph: Glyphs.alert,
      action: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          PhoneFootAction(
            label: openSettingsWords,
            onTap: () => unawaited(off.open()),
          ),
          TouchTarget(
            child: IconButtonGhost(
              glyph: Glyphs.x,
              label: 'Close',
              small: false,
              onPressed: off.close,
            ),
          ),
        ],
      ),
    );
  }
}

/// The foot's machine line (the machine page's `.ph-stat`): its two halves,
/// the vendors' and the machine's past a line between them, each opening
/// its own panel's sheet, Providers or Machine, with Pause all at
/// Machine's foot ([_MachineHold]), and Ruddr's version under it
/// ([_RuddrVersion]). Each of its parts stands the same room from the
/// next, the line too, as app.css's `.ph-stat` spreads them ([_EvenLine];
/// L287). With no agent on the machine, as a PC with none set up yet, the
/// machine's half stands alone over the whole line, with no line before
/// it (L499). The line gives way as the PC goes out of reach, and the sheets
/// stand: so what they do is given to them, none of it this line's to read
/// (A570). Until the server's first reading, its figures are the last the
/// phone kept, dim, as they're from before (loading.md, *Out of reach*;
/// A619).
class _Figures extends ConsumerWidget {
  const _Figures({
    required this.pulls,
    required this.onWhatsNew,
    required this.onFeedback,
    required this.onUnpair,
  });

  final PauseAllPulls pulls;
  final VoidCallback? onWhatsNew;
  final VoidCallback onFeedback;

  /// Asks whether to unpair ([_AskUnpair]).
  final VoidCallback onUnpair;

  /// The room at the line's ends, which each half takes its taps in, and
  /// between two of its parts at the least.
  static const _side = 14.0;
  static const _gap = 12.0;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final palette = Palette.of(context);
    final kept = ref.watch(machineKeptProvider);
    final machine = ref.watch(machineProvider).value ?? kept ?? const Machine();
    Widget half({
      required String label,
      required List<(GlyphData, String, Figure)> figures,
      required EdgeInsets room,
      required Widget Function(BuildContext context, VoidCallback close) panel,
    }) => Popover(
      anchor: (context, toggle) => Semantics(
        button: true,
        label: label,
        value: [
          for (final (_, name, figure) in figures) '$name ${figure.label}',
        ].join(', '),
        onTap: toggle,
        excludeSemantics: true,
        child: GestureDetector(
          behavior: HitTestBehavior.opaque,
          onTap: toggle,
          child: Padding(
            padding: room,
            // Its figures spread over the room the line gives it.
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                for (final (glyph, _, figure) in figures)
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
                    ],
                  ),
              ],
            ),
          ),
        ),
      ),
      panel: panel,
    );
    final agents = ref.watch(agentsProvider).value ?? Agents.none;
    final shown = agentsShown(machine, agents);
    final providers = half(
      label: 'Providers',
      figures: [
        for (final vendor in shown)
          if (agents.of(vendor) case final vendor)
            (
              agentMarkOf(vendor),
              vendor.name,
              // Claude's week in all, with no subscription's name, as the
              // status bar reads it (the providers page's `#bar`).
              barReadingOf(machine, vendor).lead?.left ?? const Figure(null),
            ),
      ],
      room: const EdgeInsets.only(left: _side),
      panel: (context, close) => ProvidersPanel(onClose: close),
    );
    final figures = half(
      label: 'Machine',
      figures: [
        (Glyphs.cpu, 'CPU', cpuOf(machine)),
        (Glyphs.ram, 'Memory', ramOf(machine)),
        // By its drive's name too, where the machine has two.
        (Glyphs.disk, ['Disk', ?diskNamed(machine)].join(' '), diskOf(machine)),
      ],
      room: shown.isEmpty
          ? const EdgeInsets.symmetric(horizontal: _side)
          : const EdgeInsets.only(right: _side),
      panel: (context, close) => MachinePanel(
        onClose: close,
        trailing: _Unpair(onPressed: onUnpair),
        foot: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          spacing: BarPanel.gap(context),
          children: [
            _MachineHold(pulls: pulls, close: close),
            _RuddrVersion(
              onWhatsNew: () {
                close();
                onWhatsNew?.call();
              },
              onFeedback: () {
                close();
                onFeedback();
              },
            ),
          ],
        ),
      ),
    );
    return Container(
      height: 40,
      decoration: BoxDecoration(
        color: palette.surface,
        borderRadius: BorderRadius.circular(Radii.control(40)),
      ),
      // Its halves at its ends, every part the same room from the next,
      // the line between the halves too, or on a phone too narrow for them,
      // as small as they must be to stay whole.
      child: Opacity(
        opacity: kept == null ? 1 : unreachedFigures,
        child: LayoutBuilder(
          builder: (context, room) => FittedBox(
            fit: BoxFit.scaleDown,
            child: ConstrainedBox(
              constraints: BoxConstraints(minWidth: room.maxWidth),
              child: SizedBox(
                height: room.maxHeight,
                child: _EvenLine(
                  gaps: [
                    if (shown.isNotEmpty) ...[shown.length - 1, 0],
                    2,
                  ],
                  least: _gap,
                  children: [
                    if (shown.isNotEmpty) ...[
                      providers,
                      Center(
                        child: SizedBox(
                          width: 1,
                          height: 14,
                          child: ColoredBox(color: palette.line2),
                        ),
                      ),
                    ],
                    figures,
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// A line of parts each the same room from the next (L287): its children
/// side by side, each as wide as it is, but for the room between the parts
/// it holds, [gaps] of them by its place, which is the same as that
/// between two children. The line shares out all the room it has over
/// them, [least] each at the least, and is as wide as that needs where it
/// has less. Each child spans its height.
class _EvenLine extends MultiChildRenderObjectWidget {
  const _EvenLine({
    required this.gaps,
    required this.least,
    required super.children,
  });

  final List<int> gaps;
  final double least;

  @override
  RenderObject createRenderObject(BuildContext context) =>
      _RenderEvenLine(gaps, least);

  @override
  void updateRenderObject(BuildContext context, _RenderEvenLine renderObject) {
    renderObject
      ..gaps = gaps
      ..least = least;
  }
}

class _EvenLineParentData extends ContainerBoxParentData<RenderBox> {}

class _RenderEvenLine extends RenderBox
    with
        ContainerRenderObjectMixin<RenderBox, _EvenLineParentData>,
        RenderBoxContainerDefaultsMixin<RenderBox, _EvenLineParentData> {
  _RenderEvenLine(this._gaps, this._least);

  List<int> get gaps => _gaps;
  List<int> _gaps;
  set gaps(List<int> value) {
    if (listEquals(value, _gaps)) return;
    _gaps = value;
    markNeedsLayout();
  }

  double get least => _least;
  double _least;
  set least(double value) {
    if (value == _least) return;
    _least = value;
    markNeedsLayout();
  }

  @override
  void setupParentData(RenderBox child) {
    if (child.parentData is! _EvenLineParentData) {
      child.parentData = _EvenLineParentData();
    }
  }

  @override
  void performLayout() {
    final height = constraints.maxHeight;
    final children = getChildrenAsList();
    // Each child as wide as it is, its parts at no room apart.
    final widths = [
      for (final child in children)
        (child..layout(
              BoxConstraints.tightFor(height: height),
              parentUsesSize: true,
            ))
            .size
            .width,
    ];
    final within = [
      for (var at = 0; at < children.length; at++)
        at < gaps.length ? gaps[at] : 0,
    ];
    final apart =
        within.fold(0, (sum, each) => sum + each) +
        math.max(0, children.length - 1);
    final whole = widths.fold(0.0, (sum, each) => sum + each);
    final width = constraints.constrainWidth(
      math.max(constraints.minWidth, whole + apart * least),
    );
    final gap = apart == 0 ? 0.0 : math.max(least, (width - whole) / apart);
    var x = 0.0;
    for (final (at, child) in children.indexed) {
      final wide = widths[at] + within[at] * gap;
      // Not tight, so that a child whose parts change lays the line out
      // again, rather than only itself in the room it had.
      child.layout(
        BoxConstraints(maxWidth: wide, minHeight: height, maxHeight: height),
        parentUsesSize: true,
      );
      (child.parentData! as _EvenLineParentData).offset = Offset(x, 0);
      x += wide + gap;
    }
    size = Size(width, height);
  }

  @override
  void paint(PaintingContext context, Offset offset) =>
      defaultPaint(context, offset);

  @override
  bool hitTestChildren(BoxHitTestResult result, {required Offset position}) =>
      defaultHitTestChildren(result, position: position);
}

/// Pause all at the machine's sheet's foot (design page 21's `.hold`): held
/// for a second, or tapped to ask first where its server can
/// ([PauseAllPulls.ask]), it says the agents it pauses, members and resting
/// ones too, and those of them working, as `· 8 agents (3 working)`
/// (L137); once paused Resume all takes its place, saying the agents it
/// holds; nothing while it pauses or resumes. Once pulled, the sheet goes,
/// and what Pause all opens rises from Home's foot in its place; with the PC
/// out of reach it stays, and the toast says so ([PcPress]).
class _MachineHold extends ConsumerWidget {
  const _MachineHold({required this.pulls, required this.close});

  final PauseAllPulls pulls;
  final VoidCallback close;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final all = ref.watch(pauseAllProvider);
    final press = ref.watch(pcPressProvider);
    String agents(int count) => '· ${countLabel(count, 'agent')}';
    final takes = ref.watch(pauseTakesProvider);
    // One pausing counts out of work from its first pausing row, its turn
    // going on (S379).
    final working = takes.where((chat) => chat.atWork && !chat.pausing).length;
    return switch (all.step) {
      PauseAllStep.none => HoldButton(
        label: pulls.ask == null ? 'Hold to pause all' : 'Pause all',
        hint: 'Hold to pause',
        tip: 'Hold for a second to pause every agent',
        glyph: Glyphs.pause,
        detail: [
          agents(takes.length),
          if (working > 0) '($working working)',
        ].join(' '),
        large: true,
        onHeld: () {
          if (!press.reaches()) return;
          close();
          pulls.pause();
        },
        onTap: switch (pulls.ask) {
          final ask? => () {
            if (!press.reaches()) return;
            close();
            ask();
          },
          null => null,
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
          if (!press.reaches()) return;
          close();
          pulls.resume();
        },
      ),
      _ => const SizedBox.shrink(),
    };
  }
}

/// Unpair… beside the PC's name at Machine's head (S574; phone.md, *On your
/// own Wi-Fi*; design page 102, 6 and 7), which asks once ([_AskUnpair]).
class _Unpair extends StatelessWidget {
  const _Unpair({required this.onPressed});

  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) => TouchTarget(
    child: HeadLink(
      label: 'Unpair…',
      onPressed: onPressed,
      child: Text(
        'Unpair…',
        style: TextStyle(
          fontSize: BarPanel.sheetWords,
          fontWeight: FontWeight.w500,
          height: Fonts.height,
          color: Palette.of(context).ink,
        ),
      ),
    ),
  );
}

/// Whether to unpair this phone, asked once at the screen's centre
/// ([AskOnce]) as its [foot] has it asked: it ends this phone's pairing
/// alone, and the phone goes back to Pair with your PC. While the PC can't be
/// reached, the question stays and says so, and the phone stays paired.
///
/// It's asked from Machine's head, over the sheet: both stay when the PC goes
/// out of reach as it asks, though the figures that opened the sheet go (S574;
/// A570).
class _AskUnpair extends ConsumerWidget {
  const _AskUnpair({required this.foot});

  final Widget Function(VoidCallback unpair) foot;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final pc = ref.watch(machineCalledProvider);
    final press = ref.watch(pcPressProvider);
    return AskOnce(
      title: 'Unpair from $pc?',
      words: "This phone can't reach it until you scan a new code there.",
      yes: 'Unpair',
      onYes: () async {
        try {
          await ref.read(backendProvider).leave();
          return null;
        } on ServerTooOld catch (old) {
          return old.on(pc);
        } on Refused catch (refused) {
          return refused.reason;
        } on OutOfReach catch (lost) {
          return press.whyFailed(lost);
        }
      },
      anchor: (context, ask) => foot(ask),
    );
  }
}

/// Ruddr's version at Machine's sheet's foot, under Pause all (design page
/// 51, *The phone's Home*, rule 16; phone.md, *Home's ⋮ goes*): the version
/// its install stamped the running build with ([installedVersionProvider]),
/// or Ruddr alone for a build without one, as one of your own; and What's
/// new at its end, [onWhatsNew], which opens What's new over Home, as the
/// app's name opens it on the desktop. Under it, a line of its own with
/// Privacy at its start, as What's new is drawn, which opens Ruddr's
/// privacy page in the phone's browser ([openPrivacyPage]; design pages 77
/// and 101, pin 18; L498), and Send feedback at its end, [onFeedback],
/// which opens the form on the last answer you had on screen (feedback.md,
/// *Where it starts*; A403), or under Privacy where the two can't stand
/// side by side (L513). Each line is a touch high at least.
class _RuddrVersion extends ConsumerWidget {
  const _RuddrVersion({required this.onWhatsNew, required this.onFeedback});

  final VoidCallback onWhatsNew;
  final VoidCallback onFeedback;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final palette = Palette.of(context);
    final version = ref.watch(installedVersionProvider);
    final link = TextStyle(
      fontSize: BarPanel.sheetWords,
      fontWeight: FontWeight.w500,
      height: Fonts.height,
      color: palette.ink,
    );
    Widget line(List<Widget> children) => ConstrainedBox(
      constraints: const BoxConstraints(minHeight: minTouch),
      child: Row(children: children),
    );
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        line([
          // Whole at any size of text, on two lines where one is too short.
          Expanded(
            child: Text(
              ['Ruddr', if (version.isNotEmpty) version].join(' '),
              style: TextStyle(
                fontSize: BarPanel.sheetWords,
                height: Fonts.height,
                color: palette.ink3,
              ),
            ),
          ),
          TouchTarget(
            child: HeadLink(
              label: "What's new",
              onPressed: onWhatsNew,
              child: Text("What's new", style: link),
            ),
          ),
        ]),
        // Send feedback across from Privacy, or under it where the two
        // can't stand side by side, as on a narrow phone with its largest
        // text (L513).
        Wrap(
          alignment: WrapAlignment.spaceBetween,
          spacing: BarPanel.gap(context),
          children: [
            for (final (label, onPressed) in [
              (privacyLabel, () => openPrivacyPage(ref)),
              (AnswerSheet.title, onFeedback),
            ])
              ConstrainedBox(
                constraints: const BoxConstraints(minHeight: minTouch),
                child: Align(
                  widthFactor: 1,
                  child: TouchTarget(
                    child: HeadLink(
                      label: label,
                      onPressed: onPressed,
                      child: Text(label, style: link),
                    ),
                  ),
                ),
              ),
          ],
        ),
      ],
    );
  }
}

/// The foot's line of the machine, under what the bar says of Pause all
/// while it has anything to say ([pauseAllWords]); while it pauses or
/// resumes, a tap on its words shows its sheet again, its steps or its
/// agents coming back (return/p1 A), and once paused too, where the server
/// stops each agent at its step, as the sheet stays then (A489).
class _PauseAllFoot extends HookConsumerWidget {
  const _PauseAllFoot({required this.pulls, required this.figures});

  final PauseAllPulls pulls;
  final Widget figures;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final palette = Palette.of(context);
    final hours = Hours.of(context);
    final all = ref.watch(pauseAllProvider);
    final interrupted = ref.watch(interruptedProvider);
    final pausedAt = all.pausedAt;
    final now = useTime(
      ref.watch(clockProvider),
      (now) => all.step == PauseAllStep.paused && pausedAt != null
          ? stampLabelChanges(pausedAt, now)
          : interruptedWordsChange(interrupted, now),
    );
    final words = pauseAllWords(all, now, hours);
    final stays = ref.watch(
      pauseAllToldProvider.select((told) => told.value != null),
    );
    // How many agents are interrupted, and the next try, on a line of its
    // own, a tap on which opens Pause all's panel at them (S146).
    final interruptedLine = switch (interruptedWords(interrupted, now, hours)) {
      final words? => TouchTarget(
        child: Semantics(
          button: true,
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
            final line?
                when all.step == PauseAllStep.pausing ||
                    all.step == PauseAllStep.resuming ||
                    all.step == PauseAllStep.paused && stays =>
              TouchTarget(
                child: Semantics(
                  button: true,
                  child: GestureDetector(
                    behavior: HitTestBehavior.opaque,
                    onTap: pulls.sheet,
                    child: line,
                  ),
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

/// The demo's band at Home's foot (design page 100's `.dm-band`;
/// stores-demo/p1 A): its glyph, "This is a demo with made-up data", and
/// Feedback, which opens Send feedback's form, as the demo has no Machine
/// (design page 77, *phone-demo*; feedback.md, *Where it starts*; A403),
/// then Leave at its end, [onLeave], on the accent's tint, in the line the
/// machine's figures stand in once paired. On the desktop it stands in the
/// status bar's place ([DemoBand.bar]), with the same words and the same
/// two buttons: the R, where Send feedback stands on the desktop, is the
/// bar's (A402's answer).
class DemoBand extends ConsumerWidget {
  const DemoBand({super.key, required this.onLeave}) : bar = false;

  /// The band in the desktop's status bar's place.
  const DemoBand.bar({super.key, required this.onLeave}) : bar = true;

  final VoidCallback onLeave;
  final bool bar;

  /// What it says, and its buttons.
  static const words = 'This is a demo with made-up data';
  static const feedbackLabel = 'Feedback';
  static const leaveLabel = 'Leave';

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final palette = Palette.of(context);
    final ground = Color.alphaBlend(palette.accentSoft, palette.page);
    if (bar) {
      return Container(
        height: StatusBar.height,
        padding: const EdgeInsets.only(left: 10, right: 6),
        decoration: BoxDecoration(
          color: ground,
          border: PixelBorder.of(context, top: BorderSide(color: ground)),
        ),
        child: Row(
          children: [
            Expanded(
              child: Align(
                alignment: Alignment.centerLeft,
                child: FootWords(words: words, glyph: Glyphs.play),
              ),
            ),
            // Where its form opens over the window, as the status bar's,
            // which the band stands in place of, holds it, spanning the
            // bar's height as there.
            const SizedBox(height: StatusBar.height, child: FeedbackDoor()),
            Button(
              label: feedbackLabel,
              look: ButtonLook.ghost,
              small: true,
              onPressed: ref.read(feedbackAsksProvider).ask,
            ),
            Button(
              label: leaveLabel,
              look: ButtonLook.ghost,
              small: true,
              onPressed: onLeave,
            ),
          ],
        ),
      );
    }
    return Container(
      padding: const EdgeInsets.fromLTRB(16, 8, 12, 10),
      decoration: BoxDecoration(
        color: ground,
        border: PixelBorder.of(context, top: BorderSide(color: ground)),
      ),
      child: PhoneFootWords(
        words: words,
        glyph: Glyphs.play,
        glyphInk: palette.ink,
        action: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            PhoneFootAction(
              label: feedbackLabel,
              onTap: ref.read(feedbackAsksProvider).ask,
            ),
            PhoneFootAction(label: leaveLabel, onTap: onLeave),
          ],
        ),
      ),
    );
  }
}
