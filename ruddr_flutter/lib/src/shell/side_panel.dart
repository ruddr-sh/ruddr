import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/foundation.dart'
    show ValueListenable, precisionErrorTolerance;
import 'package:flutter/gestures.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_hooks/flutter_hooks.dart';
import 'package:hooks_riverpod/hooks_riverpod.dart';

import '../backend/backend.dart';
import '../model/chat.dart';
import '../model/decision.dart';
import '../model/page.dart';
import '../theme/motion.dart';
import '../theme/palette.dart';
import '../theme/tokens.dart';
import '../widgets/buttons.dart';
import '../widgets/glyph.dart';
import '../widgets/least_height.dart';
import '../widgets/whole_pixels.dart';
import '../widgets/zoom.dart';
import 'chat_area.dart';
import 'chat_pages.dart';
import 'decision_history.dart';
import 'decision_seen.dart';
import 'decision_view.dart';
import 'decisions_state.dart';
import 'news.dart';
import 'page_pane.dart';
import 'pages_state.dart';
import 'project_decisions.dart';
import 'rail.dart';
import 'reopen.dart';
import 'side_widths.dart';
import 'state_strip.dart';
import 'team.dart';
import 'web_page_pane.dart';
import 'window_bar.dart';
import 'window_frame.dart';

/// How tall the rail stays at the least: its header, and Needs you's heading
/// and line in the half of the rest that Needs you takes at most.
const _railLeast = 120.0;

/// The rail's and the side panel's widths (shell.md, *One side panel*): as
/// a desktop's window kept them between starts, the drawn ones elsewhere,
/// and as a drag on the line between either and the chat leaves them, or a
/// double click on it brings back the width drawn.
final sideWidthsProvider = NotifierProvider<SideWidthsNotifier, SideWidths>(
  SideWidthsNotifier.new,
);

class SideWidthsNotifier extends Notifier<SideWidths> {
  @override
  SideWidths build() =>
      ref.watch(windowFrameProvider)?.sideWidths ?? const SideWidths();

  /// Leaves the rail [width] wide, which the desktop's window keeps.
  void leaveRail(double width) => _leave(state.copyWith(rail: width));

  /// Leaves the panel [width] wide, which the desktop's window keeps.
  void leavePanel(double width) => _leave(state.copyWith(panel: width));

  void _leave(SideWidths widths) {
    if (widths == state) return;
    state = widths;
    ref.read(windowFrameProvider)?.keepSideWidths(widths);
  }
}

/// The window's body (shell.md, *One side panel*): the rail, the chat area
/// and the side panel, which shows a decision or a page. The panel slides in from the
/// right as the chat narrows, and out as it closes; in a window too narrow
/// for the rail, the panel and the chat's least ([besideIn]) it takes the
/// chat's place instead, the rail kept (decisions-app.md, A36's answer 4).
/// Expand grows it from its place to the whole body, and Collapse returns
/// it (motion.md, *Side panel*). Docked, a page's threads beside it widen it
/// by their margin, gliding over motion's medium time, while the chat keeps
/// its least beside it ([widensIn]); where it can't, they grow the panel to
/// the whole body, as Expand does, until they're put away (L57). What it
/// covers keeps its state, and takes no taps, keys or animations.
///
/// The panel is that of what the chat area shows: each chat has its own,
/// and so do a new chat and each of a project's views (A60). As the chat
/// area shows another, the panel changes as the chat area's view does,
/// with no slide of its own: the one left fades out where it stood as the
/// next one fades in, as wide as that one stands, and the chat takes the
/// room the next one leaves it.
///
/// On a desktop's window, the line between the rail and the chat, and the
/// one between the chat and the panel docked beside it, take a drag, which
/// sets the width as it follows the pointer, and a double click, which
/// brings back the width drawn as the panel moves ([SideWidths]).
///
/// On a desktop's window its top rows are the window's bar: the rail's top
/// row, and the chat's header row, or the panel's once it is open, which
/// end in the window's buttons, with Reopen before them once another build
/// is installed. The buttons keep their place at the top right as views
/// come and go and the panel slides in under them ([WindowCorner]).
///
/// The panel moves in layout alone, so nothing builds again as it moves
/// but the room the buttons keep at the end of the chat's header row as
/// the panel's edge comes to them ([WindowRow]), and so do the rail and
/// the panel as a drag or a double click sets their widths. The rail and
/// the chat sit in no [LayoutBuilder]: one puts off what builds under it to
/// a frame callback of its own, which reads as an animation running where
/// nothing moves.
class WindowBody extends HookConsumerWidget {
  const WindowBody({super.key});

  /// Whether [context]'s window holds the rail and the panel at [widths]
  /// with the chat's least ([SideWidths.fitIn]), so that the panel sits
  /// beside the chat rather than in its place. It reads the same anywhere
  /// under the app's zoom, over the shell as in it.
  static bool besideIn(BuildContext context, SideWidths widths) =>
      widths.fitIn(_roomOf(context));

  /// Whether [context]'s window holds the rail and the panel at [widths],
  /// widened by a page's margin, with the chat's least, so that the docked
  /// panel widens beside the chat for the page's threads rather than taking
  /// the window (L57).
  static bool widensIn(BuildContext context, SideWidths widths) =>
      besideIn(context, widths.copyWith(panel: widths.panel + pageColumnWidth));

  /// How [panel] stands in [context]'s window at [widths] (L57): docked, a
  /// page's threads widen it by their margin while they stand beside it,
  /// or, where the chat can't keep its least beside that, give it the
  /// window, as Expand does.
  static ({bool widens, bool grows}) _standOf(
    BuildContext context,
    SidePanel panel,
    SideWidths widths,
  ) {
    final threads =
        panel.pageThreads && panel.pageShown != null && !panel.expanded;
    final widens = threads && widensIn(context, widths);
    return (widens: widens, grows: panel.expanded || (threads && !widens));
  }

  /// How wide [context]'s window is between Android's bars, in its own
  /// pixels.
  static double _roomOf(BuildContext context) {
    // The shell sets the body between Android's bars (BetweenBars), and
    // leaves what the widgets under it know of the screen as it was.
    final room =
        MediaQuery.sizeOf(context).width -
        MediaQuery.paddingOf(context).horizontal;
    return room * Zoom.factorOf(context);
  }

  /// How tall the panel's head is (app.css's `.panel-h`): as tall as the
  /// chat's header, so that the two end on one line across the panel's edge
  /// (L99: the owner, 2026-11-13).
  static const panelHead = ChatArea.header;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final panel = ref.watch(sidePanelProvider);
    final owner = ref.watch(panelOwnerProvider);
    final frame = ref.watch(windowFrameProvider);
    final widths = ref.watch(sideWidthsProvider);
    final motion = Motion.of(context);
    final showing = panel.open;
    // What it shows, kept whole as it slides out once closed: the last of
    // it that showed, its decision, page, version, layout and thread, the
    // agent's page and its column, and what you had seen of it, so that
    // nothing of it changes on its way.
    final last = useRef(panel);
    final opening = useAnimationController(
      duration: motion.long,
      initialValue: showing ? 1 : 0,
    );
    // Each chat has its own panel, and so do a new chat and a project's
    // views (A60): as the chat area shows another, its panel comes as
    // that one's view does, with no slide of its own. The one it left, as
    // it showed, fades out where it stood as the next one fades in.
    final lastOwner = useRef(owner);
    final left = useRef<_LeftPanel?>(null);
    final switched = lastOwner.value != owner;
    if (switched) {
      left.value = last.value.open && !opening.isDismissed
          ? (owner: lastOwner.value, panel: last.value)
          : null;
      lastOwner.value = owner;
    }
    if (showing) last.value = panel;
    final shown = last.value;
    final (:widens, :grows) = _standOf(context, shown, widths);
    final expanding = useAnimationController(
      duration: motion.long,
      initialValue: grows ? 1 : 0,
    );
    final widening = useAnimationController(
      duration: motion.medium,
      initialValue: widens ? 1 : 0,
    );
    final switching = useAnimationController(
      duration: motion.medium,
      initialValue: 1,
    );
    opening.duration = motion.long;
    expanding.duration = motion.long;
    widening.duration = motion.medium;
    switching.duration = motion.medium;
    // Shown at once as the next one stands, as wide as it does, or none.
    useEffect(() {
      if (!switched) return null;
      opening.value = showing ? 1 : 0;
      expanding.value = showing && grows ? 1 : 0;
      widening.value = showing && widens ? 1 : 0;
      if (left.value != null || showing) {
        unawaited(switching.forward(from: 0));
      }
      return null;
    }, [owner]);
    useEffect(() {
      showing ? opening.forward() : opening.reverse();
      return null;
    }, [showing]);
    // Closed, it keeps its layout as it slides out.
    useEffect(() {
      if (!showing) return null;
      grows ? expanding.forward() : expanding.reverse();
      return null;
    }, [grows, showing]);
    useEffect(() {
      if (!showing) return null;
      widens ? widening.forward() : widening.reverse();
      return null;
    }, [widens, showing]);
    // Once it is out, it is docked again for the next one it shows.
    useEffect(() {
      void out(AnimationStatus status) {
        if (!status.isDismissed) return;
        expanding.value = 0;
        widening.value = 0;
      }

      opening.addStatusListener(out);
      return () => opening.removeStatusListener(out);
    }, [opening, expanding, widening]);
    final open = _useCurved(opening);
    final expanded = _useCurved(expanding);
    final widened = _useCurved(widening);
    final opened = _useStatus(opening);
    final widenedBy = _useStatus(widening);
    final growing = _useStatus(expanding);
    final whole = growing.isCompleted;
    // The panel left stays in the panel's place while it fades out.
    final faded = _useStatus(switching).isCompleted;
    final held = left.value != null && !faded;
    if (!held) left.value = null;
    // The rail and the panel as wide as they were left, as a drag on the
    // line between either and the chat moves one, and as a double click's
    // brings it back to the width drawn.
    final railWidth = _useWidth(widths.rail, motion);
    final panelWidth = _useWidth(widths.panel, motion);
    final room = _roomOf(context);
    // Beside the chat while the rail, the panel and the chat's least fit,
    // as a drag moves them too.
    final beside = useListenableSelector(
      useMemoized(() => Listenable.merge([railWidth, panelWidth]), [
        railWidth,
        panelWidth,
      ]),
      () => SideWidths(
        rail: railWidth.value,
        panel: panelWidth.value,
      ).fitIn(room),
    );
    final panelShows = shown.open && !opened.isDismissed;
    // Alone in the panel's place, the panel left fades out as it stood:
    // widened by its page's margin, or over the whole window.
    final alone = held && !panelShows
        ? _standOf(context, left.value!.panel, widths)
        : null;
    final ratio = MediaQuery.devicePixelRatioOf(context);
    // The lines take a drag on a desktop's window, while the panel has
    // none of the rail's room; the panel's while it is docked beside the
    // chat, whole.
    final lines = frame != null && growing.isDismissed;
    final kept = ref.read(sideWidthsProvider.notifier);
    final overhang = useValueNotifier(0.0);
    final wholeWidth = useValueNotifier(0.0);
    final dockedWidth = useValueNotifier(0.0);
    // Reopen opens in before the window's buttons once another build is
    // installed, as what ends the header rows glides aside.
    final renewed = ref.watch(newBuildProvider);
    final reopening = useAnimationController(
      duration: motion.medium,
      initialValue: renewed ? 1 : 0,
    );
    reopening.duration = motion.medium;
    useEffect(() {
      renewed ? reopening.forward() : reopening.reverse();
      return null;
    }, [renewed]);
    final reopen = _useCurved(reopening);
    final reopenWidth = frame == null ? 0.0 : ReopenButton.widthOf(context);
    final body = ClipRect(
      // What slides in from past the body's edge shows only within it.
      clipBehavior: panelShows || held ? Clip.hardEdge : Clip.none,
      child: CustomMultiChildLayout(
        delegate: _BodyLayout(
          open: open,
          expanded: expanded,
          widened: widened,
          held: held,
          heldWidened: alone?.widens ?? false,
          heldWhole: alone?.grows ?? false,
          beside: beside,
          rail: railWidth,
          panel: panelWidth,
          ratio: ratio,
          overhang: overhang,
          wholeWidth: wholeWidth,
          dockedWidth: dockedWidth,
        ),
        children: [
          LayoutId(
            id: _Part.rail,
            child: _Covered(
              covered: whole,
              // Over a keyboard that leaves the rail too little, it keeps
              // its top, and its foot goes under the keyboard.
              child: const LeastHeight(
                least: _railLeast,
                alignment: Alignment.topCenter,
                child: Rail(),
              ),
            ),
          ),
          LayoutId(
            id: _Part.chat,
            child: _Covered(
              covered: whole || (!beside && opened.isCompleted),
              child: const ChatArea(),
            ),
          ),
          if (panelShows || held)
            LayoutId(
              id: _Part.panel,
              child: PanelWidths(
                whole: wholeWidth,
                docked: dockedWidth,
                // Its bars as tall as the chat's state beside it, while it
                // stands docked there (L99).
                child: Consumer(
                  builder: (context, ref, place) => PanelBarLevel(
                    height:
                        beside && !grows && ref.watch(stateUnderHeaderProvider)
                        ? StateStrip.height
                        : null,
                    child: place!,
                  ),
                  child: _PanelPlace(
                    switching: switching,
                    left: held ? left.value : null,
                    shown: panelShows
                        ? (owner: owner, panel: shown, leaving: !showing)
                        : null,
                    edge: !whole,
                  ),
                ),
              ),
            ),
          if (lines)
            LayoutId(
              id: _Part.railLine,
              child: _SideLine(
                width: railWidth,
                within: SideWidths.railWithin,
                onLeft: kept.leaveRail,
                onDrawn: () => kept.leaveRail(SideWidths.drawnRail),
              ),
            ),
          // Not while a page's margin widens it, which its drag would cut
          // into.
          if (lines && beside && opened.isCompleted && widenedBy.isDismissed)
            LayoutId(
              id: _Part.panelLine,
              child: _SideLine(
                width: panelWidth,
                widensLeft: true,
                within: (width) => SideWidths.panelWithin(
                  width,
                  rail: railWidth.value,
                  room: room,
                ),
                onLeft: kept.leavePanel,
                onDrawn: () => kept.leavePanel(SideWidths.drawnPanel),
              ),
            ),
          // Over all of it, they keep their place as views come and go,
          // and as the panel slides in under them.
          if (frame != null)
            LayoutId(
              id: _Part.buttons,
              child: CornerButtons(
                frame: frame,
                reopen: reopen,
                reopenWidth: reopenWidth,
              ),
            ),
        ],
      ),
    );
    if (frame == null) return body;
    return WindowCorner(
      open: open,
      beside: beside,
      panelWidth: onWholePixels(widths.panel, ratio),
      overhang: overhang,
      reopen: reopen,
      reopenWidth: reopenWidth,
      child: body,
    );
  }
}

/// [parent] on the one curve both ways, disposed with the widget.
Animation<double> _useCurved(AnimationController parent) {
  final curved = useMemoized(() => Motion.curved(parent), [parent]);
  useEffect(() => curved.dispose, [curved]);
  return curved;
}

/// [animation]'s status, the widget building again as it changes: as it is
/// now, a change an effect made while it builds included.
AnimationStatus _useStatus(Animation<double> animation) {
  final heard = useState(animation.status);
  useEffect(() {
    void hear(AnimationStatus status) => heard.value = status;
    animation.addStatusListener(hear);
    return () => animation.removeStatusListener(hear);
  }, [animation]);
  return animation.status;
}

/// A width as it is drawn, at [left], the width it was left at: set at once
/// as a drag on its line moves it, and brought to [left] as that changes,
/// as the side panel moves (motion.md, *Side panel*), as when a double
/// click brings back the width drawn.
AnimationController _useWidth(double left, Motion motion) {
  final width = useAnimationController(
    initialValue: left,
    upperBound: double.infinity,
  );
  useEffect(() {
    if (width.value != left) {
      unawaited(
        width.animateTo(left, duration: motion.long, curve: Motion.curve),
      );
    }
    return null;
  }, [left]);
  return width;
}

/// The body's parts, as [_BodyLayout] places them.
enum _Part { rail, chat, panel, railLine, panelLine, buttons }

/// Where the rail, the chat and the panel stand as the panel opens [open]
/// and grows [expanded] of the way: the rail at the left, [rail] wide and
/// as tall as the body; the chat beside it, narrowed by what the panel
/// takes when it sits [beside] the chat; and the panel at the right, [panel]
/// wide and [widened] of the way by a page's margin, or over the chat's
/// place, growing to the whole body, its end
/// [overhang] past the body's as it slides. The rail ends, and the panel
/// docked beside the chat starts, on a whole pixel of a screen that draws
/// [ratio] pixels a point, so that the chat starts and ends on one. The
/// lines' reach stands across the rail's end and the docked panel's start.
/// The window's corner stands at the top right, over the chat's header
/// row, and over the panel's once it is open: the window's buttons at their
/// own size, and Reopen before them once another build is installed. While
/// [held], the panel the chat area left stands where it stood as it fades
/// out, open, whatever room the chat takes: widened by its page's margin
/// when [heldWidened], and over the whole body when [heldWhole] (A60).
class _BodyLayout extends MultiChildLayoutDelegate {
  _BodyLayout({
    required this.open,
    required this.expanded,
    required this.widened,
    required this.held,
    required this.heldWidened,
    required this.heldWhole,
    required this.beside,
    required this.rail,
    required this.panel,
    required this.ratio,
    required this.overhang,
    required this.wholeWidth,
    required this.dockedWidth,
  }) : super(
         relayout: Listenable.merge([open, expanded, widened, rail, panel]),
       );

  final Animation<double> open;
  final Animation<double> expanded;

  /// How far the docked panel has widened by a page's margin beside the
  /// chat (L57).
  final Animation<double> widened;

  final bool held;
  final bool heldWidened;
  final bool heldWhole;
  final bool beside;
  final Animation<double> rail;
  final Animation<double> panel;

  /// The screen's pixels a point.
  final double ratio;

  final ValueNotifier<double> overhang;

  /// How wide the panel is once it has the whole body: the body's width.
  final ValueNotifier<double> wholeWidth;

  /// How wide the panel is docked: beside the chat, as wide as it was left,
  /// or in the chat's place, as wide as the chat.
  final ValueNotifier<double> dockedWidth;

  @override
  void performLayout(Size size) {
    // Read as the panel lays out, below.
    wholeWidth.value = size.width;
    final rail = onWholePixels(this.rail.value, ratio);
    layoutChild(
      _Part.rail,
      BoxConstraints.tightFor(width: rail, height: size.height),
    );
    final chat = size.width - rail;
    final panelWidth = onWholePixels(panel.value, ratio);
    // Widened by a page's margin, beside the chat alone.
    final margin = beside
        ? pageColumnWidth * (heldWidened ? 1 : widened.value)
        : 0.0;
    final taken = beside ? (panelWidth + margin) * open.value : 0.0;
    layoutChild(
      _Part.chat,
      BoxConstraints.tightFor(
        width: math.max(0, chat - taken),
        height: size.height,
      ),
    );
    positionChild(_Part.rail, Offset.zero);
    positionChild(_Part.chat, Offset(rail, 0));
    if (hasChild(_Part.buttons)) {
      final buttons = layoutChild(
        _Part.buttons,
        BoxConstraints(maxWidth: size.width, maxHeight: WindowBody.panelHead),
      );
      positionChild(_Part.buttons, Offset(size.width - buttons.width, 0));
    }
    if (hasChild(_Part.railLine)) _placeLine(_Part.railLine, rail, size);
    if (hasChild(_Part.panelLine)) {
      _placeLine(_Part.panelLine, size.width - taken, size);
    }
    if (!hasChild(_Part.panel)) {
      overhang.value = 0;
      return;
    }
    // How far in it stands: as far as it opened, or all the way while the
    // panel left fades out there.
    final slid = held ? 1.0 : open.value;
    final docked = beside
        ? Rect.fromLTWH(
            size.width - (panelWidth + margin) * slid,
            0,
            panelWidth + margin,
            size.height,
          )
        : Rect.fromLTWH(
            rail + chat * (1 - slid),
            0,
            math.max(0, chat),
            size.height,
          );
    // Over the whole window, it slides in and out whole.
    final whole = Offset(size.width * (1 - slid), 0) & size;
    final at = Rect.lerp(docked, whole, heldWhole ? 1 : expanded.value)!;
    // Read as the panel lays out, below: the docked width without a page's
    // margin, at which the page is laid out.
    dockedWidth.value = docked.width - margin;
    // Only what the panel's head draws hears it, as it paints.
    overhang.value = math.max(0, at.right - size.width);
    layoutChild(_Part.panel, BoxConstraints.tight(at.size));
    positionChild(_Part.panel, at.topLeft);
  }

  /// Lays [line]'s reach out across [x], as tall as the body [size] is.
  void _placeLine(_Part line, double x, Size size) {
    layoutChild(
      line,
      BoxConstraints.tightFor(width: 2 * _SideLine.reach, height: size.height),
    );
    positionChild(line, Offset(x - _SideLine.reach, 0));
  }

  @override
  bool shouldRelayout(_BodyLayout oldDelegate) =>
      oldDelegate.open != open ||
      oldDelegate.expanded != expanded ||
      oldDelegate.widened != widened ||
      oldDelegate.held != held ||
      oldDelegate.heldWidened != heldWidened ||
      oldDelegate.heldWhole != heldWhole ||
      oldDelegate.beside != beside ||
      oldDelegate.rail != rail ||
      oldDelegate.panel != panel ||
      oldDelegate.ratio != ratio ||
      oldDelegate.overhang != overhang ||
      oldDelegate.wholeWidth != wholeWidth ||
      oldDelegate.dockedWidth != dockedWidth;
}

/// How wide the side panel is at rest, as the window's body lays out,
/// before the panel does: [whole], once it has the whole window, the body's
/// width, and [docked], as wide as it is docked, which a drag on its line
/// sets. What the panel lays out at its resting size from the start of its
/// motion reads them as it lays out (L45: the agent's page, laid out once
/// as the panel grows, not at each of its widths).
class PanelWidths extends InheritedWidget {
  const PanelWidths({
    super.key,
    required this.whole,
    required this.docked,
    required super.child,
  });

  final ValueListenable<double> whole;
  final ValueListenable<double> docked;

  /// The panel's widths over [context], whole and docked, as its body last
  /// laid out, if it is in a window's body.
  static ({double whole, double docked})? of(BuildContext context) {
    final widths = context.getInheritedWidgetOfExactType<PanelWidths>();
    if (widths == null) return null;
    return (whole: widths.whole.value, docked: widths.docked.value);
  }

  @override
  bool updateShouldNotify(PanelWidths oldWidget) =>
      whole != oldWidget.whole || docked != oldWidget.docked;
}

/// How tall the bars under the side panel's head stand over [child]: as
/// tall as the chat's state under its header, [height], while the panel is
/// docked beside a chat that shows it, so that each pair ends on one line
/// across the panel's edge (L99); null for their own heights.
class PanelBarLevel extends InheritedWidget {
  const PanelBarLevel({super.key, required this.height, required super.child});

  final double? height;

  @override
  bool updateShouldNotify(PanelBarLevel oldWidget) =>
      height != oldWidget.height;
}

/// A bar under the side panel's head, such as a page's, a decision's or a
/// web page's: [height] tall, or as tall as its [PanelBarLevel] says, gliding
/// there as the chat's state opens or folds beside it (motion.md, *The state
/// and the team strip*).
class PanelBar extends StatelessWidget {
  const PanelBar({super.key, required this.height, required this.child});

  /// How tall it is on its own.
  final double height;

  final Widget child;

  @override
  Widget build(BuildContext context) {
    final level = context
        .dependOnInheritedWidgetOfExactType<PanelBarLevel>()
        ?.height;
    return TweenAnimationBuilder<double>(
      tween: Tween(end: level ?? height),
      duration: Motion.of(context).medium,
      curve: Motion.curve,
      builder: (context, height, child) =>
          SizedBox(height: height, child: child),
      child: child,
    );
  }
}

/// The line between the rail or the side panel and the chat, as a drag
/// takes it (shell.md, *One side panel*): over a few pixels either side of
/// it the pointer turns to a resize cursor; a drag past [_LineDrag.slop]
/// sets [width] as it follows the pointer, [within] its bounds, and leaves
/// it there as it ends ([onLeft]); and a double click brings back the width
/// drawn ([onDrawn]). The rail's widens as its line goes right, and the
/// panel's as its line goes left ([widensLeft]).
class _SideLine extends StatefulWidget {
  const _SideLine({
    required this.width,
    this.widensLeft = false,
    required this.within,
    required this.onLeft,
    required this.onDrawn,
  });

  /// How far either side of the line it takes the pointer.
  static const reach = 4.0;

  final AnimationController width;
  final bool widensLeft;
  final double Function(double width) within;
  final ValueChanged<double> onLeft;
  final VoidCallback onDrawn;

  @override
  State<_SideLine> createState() => _SideLineState();
}

class _SideLineState extends State<_SideLine> {
  /// Where a drag pressed, across, and how wide [_SideLine.width] was
  /// then; none between drags.
  ({double at, double width})? _start;

  @override
  Widget build(BuildContext context) {
    final settings = MediaQuery.maybeGestureSettingsOf(context);
    return MouseRegion(
      cursor: SystemMouseCursors.resizeColumn,
      child: RawGestureDetector(
        behavior: HitTestBehavior.opaque,
        excludeFromSemantics: true,
        gestures: {
          _LineDrag: GestureRecognizerFactoryWithHandlers<_LineDrag>(
            () => _LineDrag(debugOwner: this),
            (drag) => drag
              // From where it pressed, so that the line comes under the
              // pointer as the drag starts, and stays there.
              ..dragStartBehavior = DragStartBehavior.down
              ..gestureSettings = settings
              ..onStart = _begin
              ..onUpdate = _move
              ..onEnd = _endOf
              ..onCancel = _end,
          ),
          DoubleTapGestureRecognizer:
              GestureRecognizerFactoryWithHandlers<DoubleTapGestureRecognizer>(
                () => DoubleTapGestureRecognizer(debugOwner: this),
                (doubleClick) => doubleClick
                  ..gestureSettings = settings
                  ..onDoubleTap = widget.onDrawn,
              ),
        },
      ),
    );
  }

  void _begin(DragStartDetails details) =>
      _start = (at: details.localPosition.dx, width: widget.width.value);

  void _move(DragUpdateDetails details) {
    final start = _start;
    if (start == null) return;
    final moved = details.localPosition.dx - start.at;
    widget.width.value = widget.within(
      start.width + (widget.widensLeft ? -moved : moved),
    );
  }

  void _endOf(DragEndDetails details) => _end();

  void _end() {
    if (_start == null) return;
    _start = null;
    widget.onLeft(widget.width.value);
  }
}

/// A drag across a line between the rail or the side panel and the chat,
/// which starts once the pointer has moved past [slop]: as far as Windows
/// lets a double click's clicks move, so that a double click that moves
/// that little still brings back the width drawn, and a press that moves no
/// further sets nothing. A touch's own slop, which is wider, stands.
class _LineDrag extends HorizontalDragGestureRecognizer {
  _LineDrag({super.debugOwner});

  /// How far the pointer moves across, in the window's pixels, before a
  /// press on a line drags it.
  static const slop = 4.0;

  // Past it by more than floating point's error, as the distance comes
  // back to the window's pixels from the app's points under the zoom.
  @override
  bool hasSufficientGlobalDistanceToAccept(
    PointerDeviceKind pointerDeviceKind,
    double? deviceTouchSlop,
  ) =>
      globalDistanceMoved.abs() -
          math.max(slop, computeHitSlop(pointerDeviceKind, gestureSettings)) >
      precisionErrorTolerance;
}

/// [child], kept as it is under the side panel while [covered]: it takes no
/// taps, no keys and no screen reader, and nothing in it moves.
class _Covered extends StatelessWidget {
  const _Covered({required this.covered, required this.child});

  final bool covered;
  final Widget child;

  @override
  Widget build(BuildContext context) => TickerMode(
    enabled: !covered,
    child: ExcludeFocus(
      excluding: covered,
      child: ExcludeSemantics(
        excluding: covered,
        child: IgnorePointer(
          ignoring: covered,
          // Nor is a chat's thread under it seen (round 2, rlist 4 and 5).
          child: ThreadCover(covered: covered, child: child),
        ),
      ),
    ),
  );
}

/// The panel the chat area left, by what it belonged to, as it showed.
typedef _LeftPanel = ({Object? owner, SidePanel panel});

/// What stands in the side panel's place (A60): the panel of what the
/// chat area shows, [shown], whether it is [leaving] as it slides out, and,
/// while [switching] runs as the chat area shows another, the one it
/// [left]. Each is known by what it belongs to, so that each keeps all it
/// holds as it goes from one to the other. The one left fades out under
/// the one shown fading in, as the chat area's views do, and takes nothing.
class _PanelPlace extends HookWidget {
  const _PanelPlace({
    required this.switching,
    this.left,
    this.shown,
    required this.edge,
  });

  final AnimationController switching;
  final _LeftPanel? left;
  final ({Object? owner, SidePanel panel, bool leaving})? shown;

  /// Whether the line on the panel's left shows: not once it has the whole
  /// window.
  final bool edge;

  @override
  Widget build(BuildContext context) {
    final coming = _useCurved(switching);
    final going = useMemoized(() => ReverseAnimation(coming), [coming]);
    Widget panelOf(
      Object? owner,
      SidePanel panel, {
      required bool goes,
      required bool leaving,
    }) => KeyedSubtree(
      key: ValueKey(('panel', owner)),
      child: FadeTransition(
        opacity: goes ? going : coming,
        child: _Covered(
          covered: goes,
          child: SidePanelView(
            shown: panel,
            owner: owner,
            leaving: goes || leaving,
            edge: edge,
          ),
        ),
      ),
    );
    return Stack(
      fit: StackFit.expand,
      children: [
        if (left case final left?)
          panelOf(left.owner, left.panel, goes: true, leaving: true),
        if (shown case final shown?)
          panelOf(
            shown.owner,
            shown.panel,
            goes: false,
            leaving: shown.leaving,
          ),
      ],
    );
  }
}

/// The side panel (app.css's `.side`): its head, naming what it holds, with
/// where that comes from, Expand or Collapse, and ✕, over what it shows
/// (navigation.md, *One door per kind*): a chat's decisions, a decision,
/// its history, or one of its versions, under Decisions; a chat's pages, a
/// page its agent draws or a web page by its address, under Pages. On the
/// surface, set off by a line on its left while it is docked. The other
/// kind, the list and what it lists, another decision, the other layout,
/// the history, a version and back each cross-fade in (motion.md, *Side
/// panel*; decisions-app.md, A38's answer 9). A page stays as it was while
/// Decisions shows, until the panel closes.
/// While it shows a decision, a reply you hadn't seen there is seen, as it
/// comes too, and so is each version it shows you newer than the newest you
/// had seen (decisions-app.md, A37's answers): not while its history or an
/// older version shows in its place, which leave what a patch changed
/// marked for when the decision shows again, nor as it slides out once
/// closed, showing what it showed.
/// A page in a chat's panel goes back to the chat's pages, by its bar's
/// back arrow or the chat's Pages, however it opened (L60); so does a web
/// page, by its Back once its site can't go back, and a page in a project
/// view's panel, to its own chat's (L62).
class SidePanelView extends HookConsumerWidget {
  const SidePanelView({
    super.key,
    required this.shown,
    this.owner,
    this.leaving = false,
    this.edge = true,
  });

  /// What it shows, whole: its decision, which it has, what of it shows,
  /// whether it has the whole window, with the options side by side, and
  /// its thread's column there, and the newest version you had seen as it
  /// opened; its page, and what the page's column shows; and which kind
  /// shows.
  final SidePanel shown;

  /// What it belongs to ([panelOwnerProvider]): a chat's has the chat's
  /// pages for its page or web page to go back to; a project view's, the
  /// pages of the chat its page belongs to.
  final Object? owner;

  /// Whether it is sliding out, closed, as it was.
  final bool leaving;

  /// Whether the line on its left shows: not once it has the whole window.
  final bool edge;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final palette = Palette.of(context);
    final kind = shown.shows;
    final page = shown.agentPage;
    final pagesBack =
        pagesBackOf(
          shown,
          owner,
          pageChat: page == null
              ? null
              : ref.watch(agentPageProvider(page))?.chat,
        ) !=
        null;
    return Container(
      decoration: BoxDecoration(
        color: palette.surface,
        border: edge
            ? PixelBorder.of(context, left: BorderSide(color: palette.line))
            : null,
      ),
      // Over what it covers, it takes every tap.
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            _PanelHead(shown: shown),
            Expanded(
              child: Stack(
                fit: StackFit.expand,
                children: [
                  // Each kind keeps its own fade, whichever came first.
                  if (shown.hasPages)
                    _KindShows(
                      key: const ValueKey(PanelKind.pages),
                      on: kind == PanelKind.pages,
                      fadesIn: shown.hasDecisions,
                      child: _PagesShows(
                        shown: shown,
                        active: !leaving && kind == PanelKind.pages,
                        leaving: leaving,
                        pagesBack: pagesBack,
                      ),
                    ),
                  if (shown.hasDecisions)
                    _KindShows(
                      key: const ValueKey(PanelKind.decisions),
                      on: kind == PanelKind.decisions,
                      fadesIn: shown.hasPages,
                      child: _DecisionsShows(
                        shown: shown,
                        showing: !leaving && kind == PanelKind.decisions,
                      ),
                    ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// [child], one kind's, which cross-fades in as its kind comes to show, and
/// out as the other does, kept as it is meanwhile (motion.md, *Side
/// panel*): hidden, it takes no taps, keys or screen reader, and nothing in
/// it moves.
class _KindShows extends StatefulWidget {
  const _KindShows({
    super.key,
    required this.on,
    required this.fadesIn,
    required this.child,
  });

  final bool on;

  /// Whether it fades in as it first comes, over the other kind's, rather
  /// than coming whole with the panel.
  final bool fadesIn;

  final Widget child;

  @override
  State<_KindShows> createState() => _KindShowsState();
}

class _KindShowsState extends State<_KindShows>
    with SingleTickerProviderStateMixin {
  late final AnimationController _shown = AnimationController(
    vsync: this,
    value: widget.on && !widget.fadesIn ? 1 : 0,
  );
  late final CurvedAnimation _fade = Motion.curved(_shown);

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _shown.duration = Motion.of(context).medium;
    if (widget.on && _shown.isDismissed) unawaited(_shown.forward());
  }

  @override
  void didUpdateWidget(_KindShows oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.on == oldWidget.on) return;
    unawaited(widget.on ? _shown.forward() : _shown.reverse());
  }

  @override
  void dispose() {
    _fade.dispose();
    _shown.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => FadeTransition(
    opacity: _fade,
    child: _Covered(covered: !widget.on, child: widget.child),
  );
}

/// What Pages shows: its page, a web page by its address, or the chat's
/// list of pages it was picked from or holds in its place, each
/// cross-fading in as the other goes (motion.md, *Side panel*). Another
/// page opened over a page takes its place at once, as it did before the
/// list, and another web page goes to its address in the same view.
class _PagesShows extends ConsumerWidget {
  const _PagesShows({
    required this.shown,
    required this.active,
    required this.leaving,
    required this.pagesBack,
  });

  final SidePanel shown;

  /// Whether it shows, in a panel that isn't on its way out.
  final bool active;

  /// Whether its panel is on its way out: closed, or left by the chat area
  /// for another's.
  final bool leaving;

  /// Whether its page's or web page's bar goes back to the chat's pages
  /// ([pagesBackOf]).
  final bool pagesBack;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final motion = Motion.of(context);
    final SidePanel(:agentPage, :pagesOf, :webPage) = shown;
    final back = ref.read(sidePanelProvider.notifier).backToPages;
    return AnimatedSwitcher(
      duration: motion.medium,
      switchInCurve: Motion.curve,
      switchOutCurve: Motion.reverseCurve,
      layoutBuilder: (current, previous) =>
          Stack(fit: StackFit.expand, children: [...previous, ?current]),
      child: switch ((agentPage, pagesOf)) {
        _ when webPage != null => KeyedSubtree(
          key: const ValueKey(WebPagePane),
          child: WebPagePane(
            url: webPage,
            expanded: shown.expanded,
            kept: !leaving,
            onPages: pagesBack ? back : null,
          ),
        ),
        (final page?, _) => KeyedSubtree(
          key: const ValueKey(PagePane),
          child: PagePane(
            key: ValueKey(page),
            page: page,
            expanded: shown.expanded,
            threads: shown.pageThreads,
            shows: shown.pageShows,
            goes: shown.pageGoes,
            active: active,
            onBack: pagesBack ? back : null,
            spot: shown.spot,
          ),
        ),
        (null, final chat?) => ChatPagesList(
          key: ValueKey((ChatPagesList, chat)),
          chat: chat,
        ),
        (null, null) => const SizedBox.shrink(),
      },
    );
  }
}

/// What Decisions shows: its decision, or the chat's list of decisions in
/// its place, each cross-fading in as the other goes (motion.md, *Side
/// panel*), as Pages' list and its page do; the decision's replies and
/// versions seen while it is [showing].
class _DecisionsShows extends StatelessWidget {
  const _DecisionsShows({required this.shown, required this.showing});

  final SidePanel shown;
  final bool showing;

  @override
  Widget build(BuildContext context) {
    final motion = Motion.of(context);
    return AnimatedSwitcher(
      duration: motion.medium,
      switchInCurve: Motion.curve,
      switchOutCurve: Motion.reverseCurve,
      layoutBuilder: (current, previous) =>
          Stack(fit: StackFit.expand, children: [...previous, ?current]),
      child: switch ((shown.decision, shown.decisionsOf)) {
        (final decision?, _) => KeyedSubtree(
          key: const ValueKey(_DecisionShows),
          child: _DecisionShows(
            decision: decision,
            shown: shown,
            showing: showing,
          ),
        ),
        (null, final chat?) => ChatDecisions(
          key: ValueKey((ChatDecisions, chat)),
          chat: chat,
        ),
        (null, null) => const SizedBox.shrink(),
      },
    );
  }
}

/// What Decisions shows of [decision]: the decision itself, its history,
/// or one of its versions, as [shown] says, each cross-fading in; its
/// replies and versions seen while it is [showing] the decision itself.
class _DecisionShows extends HookConsumerWidget {
  const _DecisionShows({
    required this.decision,
    required this.shown,
    required this.showing,
  });

  final DecisionId decision;
  final SidePanel shown;
  final bool showing;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final motion = Motion.of(context);
    final SidePanel(:expanded, :page, :version) = shown;
    // Only the decision itself shows its replies and its latest version,
    // and nothing is seen on its way out.
    useDecisionSeen(
      ref,
      decision,
      versions: true,
      showing: showing && page == PanelPage.decision,
    );
    // The decision the panel passes on to as you answer rises in from
    // below, as another view does (design page 2's round 2; motion.md).
    final rises = ref.watch(
      passedOnProvider.select((passed) => passed?.to == decision),
    );
    final key = ValueKey((decision, expanded, page, version));
    return AnimatedSwitcher(
      duration: motion.medium,
      switchInCurve: Motion.curve,
      switchOutCurve: Motion.reverseCurve,
      layoutBuilder: (current, previous) =>
          Stack(fit: StackFit.expand, children: [...previous, ?current]),
      transitionBuilder: (child, animation) => FadeTransition(
        opacity: animation,
        child: SlideTransition(
          position: Tween(
            begin: Offset(0, rises && child.key == key ? viewRise : 0),
            end: Offset.zero,
          ).animate(animation),
          child: child,
        ),
      ),
      child: switch (page) {
        PanelPage.history => DecisionHistory(
          key: ValueKey((decision, expanded, page)),
          id: decision,
          expanded: expanded,
        ),
        PanelPage.decision || PanelPage.version => DecisionPane(
          key: ValueKey((decision, expanded, page, version)),
          id: decision,
          expanded: expanded,
          version: page == PanelPage.version ? version : null,
          threadOpen: shown.thread,
          seenAtOpen: shown.seenAtOpen,
        ),
      },
    );
  }
}

/// The panel's head (app.css's `.panel-h`; design page 14's `.pw-top`): the
/// name of what it holds, Pages or Decisions, crossing to the other's as
/// that comes (navigation.md, *One door per kind*); then where it comes
/// from, its project and chat, Expand or Collapse, and ✕, which closes it,
/// then the window's buttons on a desktop's window, whose bar it is then a
/// row of.
class _PanelHead extends ConsumerWidget {
  const _PanelHead({required this.shown});

  final SidePanel shown;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final palette = Palette.of(context);
    final motion = Motion.of(context);
    final panel = ref.read(sidePanelProvider.notifier);
    final kind = shown.shows;
    final from = switch ((
      shown.pageShown,
      shown.pagesShown,
      shown.decisionShown,
      shown.decisionsShown,
    )) {
      (final page?, _, _, _) => ref.watch(_pageFromProvider(page)),
      (_, final chat?, _, _) => ref.watch(_chatFromProvider(chat)),
      (_, _, final decision?, _) => ref.watch(_fromProvider(decision)),
      (_, _, _, final chat?) => ref.watch(_chatFromProvider(chat)),
      // A web page, by the chat it was opened from (L52).
      _ => switch ((shown.webShown, shown.webFrom)) {
        (_?, final chat?) => ref.watch(_chatFromProvider(chat)),
        _ => '',
      },
    };
    return WindowDrag(
      child: Container(
        height: WindowBody.panelHead,
        decoration: BoxDecoration(
          color: palette.surface,
          border: PixelBorder.of(
            context,
            bottom: BorderSide(color: palette.line),
          ),
        ),
        child: PanelRowEnd(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(10, 0, 8, 0),
            child: CutRow(
              spacing: 8,
              children: [
                AnimatedSwitcher(
                  duration: motion.medium,
                  switchInCurve: Motion.curve,
                  switchOutCurve: Motion.reverseCurve,
                  layoutBuilder: (current, previous) => Stack(
                    alignment: AlignmentDirectional.centerStart,
                    children: [...previous, ?current],
                  ),
                  child: Text(
                    kind.label,
                    key: ValueKey(kind),
                    maxLines: 1,
                    softWrap: false,
                    style: TextStyle(
                      fontSize: FontSizes.m,
                      fontWeight: FontWeight.w600,
                      color: palette.ink,
                    ),
                  ),
                ),
                Expanded(
                  child: Text(
                    from,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    textAlign: TextAlign.end,
                    style: TextStyle(fontSize: 12, color: palette.ink3),
                  ),
                ),
                if (shown.expanded)
                  IconButtonGhost(
                    glyph: Glyphs.collapse,
                    label: 'Collapse',
                    onPressed: panel.collapse,
                  )
                else
                  IconButtonGhost(
                    glyph: Glyphs.expand,
                    label: 'Expand',
                    onPressed: panel.expand,
                  ),
                IconButtonGhost(
                  glyph: Glyphs.x,
                  label: 'Close the panel',
                  onPressed: panel.close,
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// Where decision [id] comes from, as the panel's head says it: its
/// project and the chat that lists its agent's, as `herdr · Design pages`.
final _fromProvider = Provider.autoDispose.family<String, DecisionId>((
  ref,
  id,
) {
  final decision = ref
      .watch(decisionsProvider)
      .value
      ?.where((decision) => decision.id == id)
      .firstOrNull;
  final chats = ref.watch(chatsProvider).value ?? const <Chat>[];
  final chat = chats.where((chat) => chat.id == decision?.chat).firstOrNull;
  if (chat == null) return '';
  return '${chat.project} · ${listedChatOf(chat, chats).name}';
});

/// Where chat [id]'s list of pages, or a web page opened from it, comes
/// from, as the panel's head says it: its project and the chat that lists
/// its agent.
final _chatFromProvider = Provider.autoDispose.family<String, ChatId>((
  ref,
  id,
) {
  final chats = ref.watch(chatsProvider).value ?? const <Chat>[];
  final chat = chats.where((chat) => chat.id == id).firstOrNull;
  if (chat == null) return '';
  return '${chat.project} · ${listedChatOf(chat, chats).name}';
});

/// Where page [id] comes from, as the panel's head says it: its project
/// and the chat that lists its agent's.
final _pageFromProvider = Provider.autoDispose.family<String, PageId>((
  ref,
  id,
) {
  final page = ref.watch(agentPageProvider(id));
  final chats = ref.watch(chatsProvider).value ?? const <Chat>[];
  final chat = chats.where((chat) => chat.id == page?.chat).firstOrNull;
  if (chat == null) return '';
  return '${chat.project} · ${listedChatOf(chat, chats).name}';
});
