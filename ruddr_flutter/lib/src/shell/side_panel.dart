import 'dart:async';
import 'dart:math' as math;
import 'dart:ui' show lerpDouble;

import 'package:flutter/foundation.dart'
    show ValueListenable, mapEquals, precisionErrorTolerance;
import 'package:flutter/gestures.dart';
import 'package:flutter/rendering.dart' show RenderProxyBox;
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_hooks/flutter_hooks.dart';
import 'package:hooks_riverpod/hooks_riverpod.dart';

import '../backend/backend.dart';
import '../model/background_opened.dart' show RunOf;
import '../model/chat.dart';
import '../model/decision.dart';
import '../model/page.dart';
import '../model/project.dart' show ProjectId;
import '../theme/motion.dart';
import '../theme/palette.dart';
import '../theme/tokens.dart';
import '../widgets/buttons.dart';
import '../widgets/escape_order.dart';
import '../widgets/focus_gate.dart';
import '../widgets/glide_size.dart';
import '../widgets/glide_width.dart';
import '../widgets/glyph.dart';
import '../widgets/key_stops.dart' show KeyArea;
import '../widgets/least_height.dart';
import '../widgets/out_of_sight.dart';
import '../widgets/own_layer.dart';
import '../widgets/scrolled_in.dart';
import '../widgets/whole_pixels.dart';
import '../widgets/width_builder.dart';
import '../widgets/zoom.dart';
import 'on_its_way.dart' show FacePlace, ViewReading, WaitsFor;
import 'chat_area.dart';
import 'chat_find_view.dart';
import 'chat_pages.dart';
import 'chat_terminals.dart' show TerminalTabs, TerminalsShows;
import 'in_background.dart' show BackgroundShows;
import 'run_opened.dart' show RunDetail, RunHead, RunTitle, SubagentRunShows;
import 'routines.dart' show RoutinesShows;
import 'chat_threads.dart';
import 'decision_history.dart';
import 'decision_seen.dart';
import 'decision_view.dart';
import 'decisions_state.dart';
import 'glance_pane.dart' show GlancePane;
import 'frame_change.dart' show laneFitsProvider;
import 'in_turn.dart';
import 'kept_places.dart';
import 'kept_views.dart' show KeptSwitcher;
import 'keys_place.dart';
import 'last_acted.dart';
import 'mentions.dart';
import 'new_chat.dart';
import 'news.dart';
import 'on_show.dart';
import 'page_life.dart' show PageAway;
import 'page_pane.dart';
import 'pane_room.dart';
import 'pages_state.dart';
import 'files_view.dart' show ChatCode;
import 'review_pane.dart';
import 'project_decisions.dart';
import 'rail.dart';
import 'issue_view.dart' show IssueView;
import 'reopen.dart';
import 'side_widths.dart';
import 'state_strip.dart';
import 'warm_chat.dart';
import 'web_page_pane.dart';
import 'window_bar.dart';
import 'window_frame.dart';
import 'read_selection.dart';
import 'routines_state.dart' show chatRoutinesProvider, listsRoutines;
import 'project_work.dart' show CodeShows;
import 'trail.dart';
import '../widgets/primary_key.dart';

/// How tall the rail stays at the least: its header, and Needs you's heading
/// and line in the half of the rest that Needs you takes at most.
const _railLeast = 120.0;

/// The rail's and the side panel's widths (shell.md, *One side panel*), a
/// page's margin's and a review's list's: as a desktop's window kept them
/// between starts, the drawn ones elsewhere, and as a drag on the line
/// beside each leaves them, or a double click on it brings back the width
/// drawn.
final sideWidthsProvider = NotifierProvider<SideWidthsNotifier, SideWidths>(
  SideWidthsNotifier.new,
);

class SideWidthsNotifier extends Notifier<SideWidths> {
  @override
  SideWidths build() =>
      ref.watch(windowFrameProvider)?.sideWidths ?? const SideWidths();

  /// Leaves the rail [width] wide, which the desktop's window keeps.
  void leaveRail(double width) => _leave(state.copyWith(rail: width));

  /// Leaves the panel [width] wide for what takes [size], which the
  /// desktop's window keeps; null for as wide as it's drawn.
  void leavePanel(PanelSize size, double? width) =>
      _leave(state.withPanel(size, width));

  /// Leaves Threads' lane [width] wide, for every chat, which the desktop's
  /// window keeps (threads.md, *A lane on a wide window*).
  void leaveLane(double width) => _leave(state.copyWith(lane: width));

  /// Leaves a page's margin [width] wide, for every page, which the
  /// desktop's window keeps (L95).
  void leaveMargin(double width) => _leave(state.copyWith(margin: width));

  /// Leaves a review's list [width] wide beside its code, for every
  /// review, which the desktop's window keeps (review.md, *The code*).
  void leaveReviewList(double width) =>
      _leave(state.copyWith(reviewList: width));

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
/// it (motion.md, *Side panel*). Docked, a page's threads take their margin
/// from the page beside them, never from the chat: the panel keeps its
/// width, and only Expand gives it the window (L95). What it covers keeps
/// its state, and takes no taps, keys or animations.
///
/// The panel is that of what the chat area shows: each chat has its own,
/// and so do a new chat and each of a project's views (A60). As the chat
/// area shows another, the panel changes as the chat area's view does,
/// with no slide of its own: the one left fades out where it stood as the
/// next one fades in, as wide as that one stands, and the chat takes the
/// room the next one leaves it.
///
/// On a window with room for it, Threads stands in a lane of its own between the
/// chat and the panel (threads.md, *A lane on a wide window*), and each opens,
/// closes and grows for itself ([_useStanding]): the lane comes out from under
/// the panel's edge, or from the window's end with none open. As room runs
/// short, the chat gives first, then the panel, each to its least.
///
/// Alone beside the chat, it keeps one width, whatever it shows. With the lane
/// beside it, it's as wide as what it shows takes ([PanelKind.size]; shell.md,
/// *One side panel*), and glides from one width to the other as what it shows
/// changes, or the lane comes or goes, each kind laid out at the width it rests
/// at, which the motion uncovers ([PanelWidths]).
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
/// come and go and the panel slides in under them ([WindowCorner]). On a
/// Mac they are macOS's own, at the top left: the rail's top row starts
/// after them, and so does the panel's once Expand gives it the window
/// ([LightsRoom], [PanelRow]).
///
/// As the panel or the lane opens, closes or takes another width, the chat, the
/// lane and what the panel holds are each laid out once, at the width they end
/// at, in the motion's first frame, and only the edges between them move, over
/// what stands under them (motion.md, *Side panel*; A794). The two go on one
/// clock: whatever sets out in a frame gets there together.
///
/// The panel moves in layout alone, so nothing builds again as it moves
/// but the room the buttons keep at the end of the lane's head as the
/// panel's edge comes to them ([PanelRow]), and so do the rail and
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
      widths.fitIn(_roomOf(context).pixels);

  /// How wide [context]'s window is between Android's bars.
  static WindowWidth _roomOf(BuildContext context) {
    // The shell sets the body between Android's bars (BetweenBars), and
    // leaves what the widgets under it know of the screen as it was.
    final points =
        MediaQuery.sizeOf(context).width -
        MediaQuery.paddingOf(context).horizontal;
    return (pixels: points * Zoom.factorOf(context), points: points);
  }

  /// How tall the panel's head is (app.css's `.panel-h`): as tall as the
  /// chat's header, so that the two end on one line across the panel's edge
  /// (L99: the owner, 2026-11-13).
  static const panelHead = ChatArea.header;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    // What the chat area shows, and its panel.
    final viewed = ref.watch(panelOwnerProvider);
    final state = ref.watch(sidePanelProvider);
    // Back from under a project's view, the chat has the keys where they
    // were in it, in its panel too.
    useChatsKeys(ref);
    final frame = ref.watch(windowFrameProvider);
    // The rail's, the lane's and the panel's alone: a drag of a review's list's
    // line, or of a page's margin's, builds nothing here.
    final sides = ref.watch(
      sideWidthsProvider.select(
        (widths) => SideWidths(
          rail: widths.rail,
          decision: widths.decision,
          panel: widths.panel,
          lane: widths.lane,
        ),
      ),
    );
    final motion = Motion.of(context);
    final warmth = ref.watch(warmChatProvider);
    // What it shows from this frame on, before what stands in it is laid out: the
    // chat area, the panel and the lane each go by it ([ChatPlaces]).
    final places = ref.watch(chatPlacesProvider);
    useListenable(places.went);
    places.turns(
      viewed,
      state,
      atOnce: warmth.kept && warmth.opened?.owner == viewed,
    );
    // Whether the window has room for Threads' lane between the chat and the
    // panel (threads.md, *A lane on a wide window*): Threads goes from one to
    // the other as that turns, with the window, at once.
    final fits = ref.watch(laneFitsProvider);
    final fitted = useRef(fits);
    final moved = fitted.value != fits;
    fitted.value = fits;
    // What's on its way stops where it was drawn, as what sets the sides out
    // changes, and goes on with them, below.
    final edges = useMemoized(_Edges.new);
    edges.setBy((
      panel: state.besideLane.open,
      panelWhole: state.besideLane.whole,
      holds: state.besideLane.shows.size,
      lane: state.laneOpen,
      laneWhole: state.laneShown?.whole,
      widths: sides,
      room: _roomOf(context),
    ));
    final side = _useStanding(
      ref,
      state.besideLane,
      viewed: viewed,
      places: places,
      warmth: warmth,
      moved: moved,
      place: ActedIn.panel,
      keyOf: (warm) => warm.panel,
    );
    final lane = _useStanding(
      ref,
      state.laneShown ?? const SidePanel(),
      viewed: viewed,
      places: places,
      warmth: warmth,
      moved: moved,
      place: ActedIn.lane,
      keyOf: (warm) => warm.lane,
    );
    // Threads is the same in either, its Find, its tab and its cards as they
    // were: it goes from one to the other whole.
    final threads = useMemoized(_ThreadsKeys.new);
    threads.stands(viewed, state, opened: warmth.opened);
    final whole = side.growing.isCompleted || lane.growing.isCompleted;
    // The chat warm as the pointer rests on its row, out of sight, and the
    // one its preview shows in place of yours, once what it loaded stands
    // still, cross-fading in and out (design page 6, *A chat on hover*, A),
    // kept as it fades out.
    final preview = ref.watch(previewProvider);
    final previewing = useAnimationController(duration: motion.medium);
    previewing.duration = motion.medium;
    useEffect(() {
      if (preview != null) {
        unawaited(previewing.forward());
      } else if (side.fromPreview) {
        previewing.value = 0;
      } else {
        unawaited(previewing.reverse());
      }
      return null;
    }, [preview, side.fromPreview]);
    final previewIn = _useCurved(previewing);
    final previewOut = useMemoized(() => ReverseAnimation(previewIn), [
      previewIn,
    ]);
    final previewGone = _useStatus(previewing).isDismissed;
    final previewed = useRef<Warm?>(null);
    // With Ctrl held, the preview on screen cross-fades to the next once
    // that one stands still, yours staying out between them (L141): the
    // one it leaves fades out where it stood as the next fades in, as yours
    // and a preview do.
    final swapping = useAnimationController(duration: motion.medium);
    swapping.duration = motion.medium;
    _useStatus(swapping);
    final outgoing = useRef<Warm?>(null);
    useEffect(() {
      void swapped(AnimationStatus status) {
        if (!status.isCompleted) return;
        outgoing.value = null;
        swapping.value = 0;
      }

      swapping.addStatusListener(swapped);
      return () => swapping.removeStatusListener(swapped);
    }, [swapping]);
    if (preview != null) {
      if (previewed.value case final was? when was != preview && !previewGone) {
        outgoing.value = was;
      }
      previewed.value = preview;
    } else if (previewGone || warmth.opened == previewed.value) {
      previewed.value = null;
      outgoing.value = null;
    }
    useEffect(() {
      if (outgoing.value != null) unawaited(swapping.forward(from: 0));
      return null;
    }, [preview]);
    final previewSwaps = useMemoized(() => AnimationMin(previewIn, swapping), [
      previewIn,
      swapping,
    ]);
    final previewLeaves = useMemoized(
      () => AnimationMin(previewIn, ReverseAnimation(swapping)),
      [previewIn, swapping],
    );
    final shownPreview = previewed.value;
    final leftPreview = outgoing.value;
    // A key brings yours back, the key going on into what has the focus,
    // as your composer; but the primary key, Ctrl or ⌘, which shows it.
    useEffect(() {
      if (shownPreview == null) return null;
      bool key(KeyEvent event) {
        if (event is KeyDownEvent && !isPrimary(event.logicalKey)) {
          ref.read(warmChatProvider.notifier).drop();
        }
        return false;
      }

      HardwareKeyboard.instance.addHandler(key);
      return () => HardwareKeyboard.instance.removeHandler(key);
    }, [shownPreview]);
    final previewsPanel = switch (shownPreview) {
      final warm? => ref.watch(
        sidePanelsProvider.select(
          (panels) => panels[warm.owner]?.stands ?? false,
        ),
      ),
      null => false,
    };
    // The rail and the panel as wide as they were left, as a drag on the
    // line between either and the chat moves one, and as a double click's
    // brings it back to the width drawn.
    final room = _roomOf(context);
    final ratio = MediaQuery.devicePixelRatioOf(context);
    final railWidth = useGlideWidth(sides.rail, duration: motion.long);
    final roomWas = useRef(room);
    final resized = roomWas.value != room;
    roomWas.value = room;
    // As wide as what it shows takes, and the lane as it was left. Closed, each
    // takes its width at once for the next one it shows, as it does where the
    // chat area shows another's, and as the window changes size.
    final size = side.shown.shows.size;
    final rests = _Rests(sides, room, ratio);
    final panelRests = sides.panelIn(
      size,
      room: room,
      lane: lane.showing ? rests.lane(panel: true) : 0,
    );
    final laneRests = rests.lane(panel: side.showing);
    double drawn(double width) => onWholePixels(width, ratio);
    final panelWidth = _useSideWidth(
      side,
      panelRests,
      drawn: drawn,
      jump: resized,
    );
    final laneWidth = _useSideWidth(
      lane,
      laneRests,
      drawn: drawn,
      jump: resized,
    );
    for (final (each, width, rests) in [
      (side, panelWidth, panelRests),
      (lane, laneWidth, laneRests),
    ]) {
      edges
        ..goesOn(each.open, motion, to: each.showing ? 1 : 0)
        ..goesOn(each.expanded, motion, to: each.grows ? 1 : 0)
        ..goesOn(width, motion, to: each.showing ? rests : width.value);
    }
    edges.haveSetOut();
    // How wide each rests now, and how wide those the chat area left stood, as
    // they fade out.
    final now = (
      panel: rests.panel(size, lane: lane.showing),
      lane: rests.lane(panel: side.showing),
      past: side.showing ? rests.panel(size, lane: lane.showing) : 0.0,
    );
    final stood = useRef(now);
    final left = useRef(now);
    if (side.leaves || lane.leaves) left.value = stood.value;
    stood.value = now;
    // Beside the chat while the rail, the panel's least and the chat's fit,
    // as a drag moves the rail's line too.
    final beside = useListenableSelector(
      railWidth,
      () => SideWidths(rail: railWidth.value).fitIn(room.pixels),
    );
    // Yours docked, which the preview's slides over, or out from under, when
    // it has none.
    final yours = side.whole || lane.whole || !state.stands
        ? null
        : rests.of(state);
    // The lines take a drag on a desktop's window, while neither the panel
    // nor the lane has the rail's room; each one's while it is docked beside
    // the chat, whole.
    final lines =
        frame != null && side.growing.isDismissed && lane.growing.isDismissed;
    final kept = ref.read(sideWidthsProvider.notifier);
    final leaves = SideWidths.sizeIn(size, lane: lane.showing);
    final overhang = useValueNotifier(0.0);
    final laneOverhang = useValueNotifier(0.0);
    final wholeWidth = useValueNotifier(0.0);
    final dockedWidth = useValueNotifier(0.0);
    final laneDocked = useValueNotifier(0.0);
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
    // The chat's room, which the edges beside it move over.
    final chatRoom = useMemoized(
      () => PaneRoom(
        past: _noOverhang,
        widens: Listenable.merge([side.open, lane.open, panelWidth, laneWidth]),
      ),
      [side.open, lane.open, panelWidth, laneWidth],
    );
    useEffect(() => chatRoom.dispose, [chatRoom]);
    final surface = useMemoized(() => AnimationMax(side.open, lane.open), [
      side.open,
      lane.open,
    ]);
    // The window's corner over a head with [past] between its end and the
    // window's.
    Widget cornerOver(
      Widget child, {
      List<PastEnd> past = const [],
      Animation<double>? surface,
      ValueNotifier<double>? overhang,
    }) => frame == null
        ? child
        : WindowCorner(
            drawn: frame.lights == null,
            past: past,
            surface: surface ?? kAlwaysDismissedAnimation,
            overhang: overhang ?? _noOverhang,
            reopen: reopen,
            reopenWidth: reopenWidth,
            child: child,
          );
    final pastLane = (open: side.open, width: now.panel, grown: lane.expanded);
    // The panel, or Threads' lane, in its place.
    Widget placed(
      _Standing at, {
      required PanelWidths Function(Widget child) widths,
      required _Standing other,
      required double width,
      required double leftWidth,
      double leftPast = 0,
      required bool inLane,
    }) => SlideTransition(
      // Under a chat's preview, it fades out as the preview's panel fades in,
      // or slides out as the preview, which has none, widens (A65), the lane
      // and the panel as one.
      position: shownPreview != null && yours != null && !previewsPanel
          ? Tween(
              begin: Offset.zero,
              end: Offset((yours.panel + yours.lane) / width, 0),
            ).animate(previewIn)
          : const AlwaysStoppedAnimation(Offset.zero),
      child: FadeTransition(
        opacity: shownPreview != null && previewsPanel
            ? previewOut
            : kAlwaysCompleteAnimation,
        child: widths(
          // Its bars as tall as the chat's state beside it, while it stands
          // docked there (L99).
          Consumer(
            builder: (context, ref, _) => _PanelPlace(
              places: places,
              switching: at.switching,
              opening: at.opens,
              kept: at.hidden,
              left: at.left,
              leftAway: !at.waits,
              // It fades out where it stood, as wide as it was, whatever the
              // next one takes (A712), and whatever stands past it.
              leftAt: at.left != null && beside && !at.left!.panel.whole
                  ? (width: leftWidth, past: leftPast)
                  : null,
              shown: at.stands
                  ? (
                      owner: at.owner,
                      panel: at.shown,
                      leaving: !at.showing,
                      away: at.growing.isCompleted && at.owner != viewed,
                      covered: other.whole,
                    )
                  : null,
              edge: !at.growing.isCompleted,
              lane: inLane,
              keyOf: at.keyOf,
              threadsOf: (owner) => threads.of(owner, lane: inLane),
              barLevel:
                  beside && !at.grows && ref.watch(stateUnderHeaderProvider)
                  ? StateStrip.height
                  : null,
            ),
          ),
        ),
      ),
    );
    final panelPart = side.isThere
        ? LayoutId(
            id: _Part.panel,
            child: _Covered(
              covered: lane.growing.isCompleted,
              child: placed(
                side,
                other: lane,
                width: now.panel,
                leftWidth: left.value.panel,
                inLane: false,
                widths: (child) => PanelWidths(
                  whole: wholeWidth,
                  docked: dockedWidth,
                  overhang: overhang,
                  size: size,
                  gliding: panelWidth,
                  grown: side.expanded,
                  grows: side.grows,
                  leaves: !side.showing,
                  rests: beside ? rests.panels(lane: lane.showing) : null,
                  child: child,
                ),
              ),
            ),
          )
        : null;
    // Between the chat and the panel, in Tab's order too, and coming out from
    // under the panel as it opens.
    final lanePart = lane.isThere
        ? LayoutId(
            id: _Part.lane,
            child: _Covered(
              covered: side.growing.isCompleted,
              child: cornerOver(
                past: [pastLane],
                overhang: laneOverhang,
                KeyArea(
                  child: placed(
                    lane,
                    other: side,
                    width: now.lane,
                    leftWidth: left.value.lane,
                    leftPast: left.value.past - now.past,
                    inLane: true,
                    widths: (child) => PanelWidths(
                      whole: wholeWidth,
                      docked: laneDocked,
                      overhang: laneOverhang,
                      size: PanelKind.threads.size,
                      gliding: laneWidth,
                      grown: lane.expanded,
                      grows: lane.grows,
                      leaves: !lane.showing,
                      rests: {
                        for (final each in PanelSize.values) each: now.lane,
                      },
                      lane: true,
                      child: child,
                    ),
                  ),
                ),
              ),
            ),
          )
        : null;
    final body = ClipRect(
      // What slides in from past the body's edge shows only within it.
      clipBehavior: side.draws || lane.draws || shownPreview != null
          ? Clip.hardEdge
          : Clip.none,
      child: CustomMultiChildLayout(
        delegate: _BodyLayout(
          panel: _SideAt(
            side,
            width: panelWidth,
            rests: now.panel,
            overhang: overhang,
            docked: dockedWidth,
          ),
          lane: _SideAt(
            lane,
            width: laneWidth,
            rests: now.lane,
            overhang: laneOverhang,
            docked: laneDocked,
          ),
          beside: beside,
          size: size,
          room: room,
          rail: railWidth,
          ratio: ratio,
          wholeWidth: wholeWidth,
          chatRoom: chatRoom,
          edges: edges,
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
                child: KeyArea(
                  child: ScrolledIn(view: ScrolledView.home, child: Rail()),
                ),
              ),
            ),
          ),
          LayoutId(
            id: _Part.chat,
            child: _Covered(
              covered: whole || (!beside && side.opened.isCompleted),
              // Under a chat's preview, it fades out as that fades in.
              child: FadeTransition(
                opacity: shownPreview == null
                    ? kAlwaysCompleteAnimation
                    : previewOut,
                child: cornerOver(
                  past: [
                    // As it's laid out, once they rest.
                    if (beside)
                      for (final (each, width) in [
                        (side, now.panel),
                        (lane, now.lane),
                      ])
                        if (each.showing)
                          (
                            open: kAlwaysCompleteAnimation,
                            width: width,
                            grown: kAlwaysDismissedAnimation,
                          ),
                  ],
                  PaneRoomScope(
                    room: chatRoom,
                    child: const KeyArea(child: ChatArea()),
                  ),
                ),
              ),
            ),
          ),
          // The lane under the panel, which it comes out from, but as Expand
          // grows it over the window.
          if (lane.growing.isDismissed) ...[
            ?lanePart,
            ?panelPart,
          ] else ...[
            ?panelPart,
            ?lanePart,
          ],
          // What warms as the pointer rests on a chat's row, out of sight,
          // and its preview over yours (A65).
          LayoutId(
            id: _Part.warm,
            child: _WarmLayer(
              warm: warmth.warm,
              preview: shownPreview,
              shown: leftPreview == null ? previewIn : previewSwaps,
              left: leftPreview,
              leaving: previewLeaves,
              yours: yours,
              beside: beside,
              rail: railWidth,
              rests: rests,
              frame: frame,
              reopen: reopen,
              reopenWidth: reopenWidth,
            ),
          ),
          if (lines)
            LayoutId(
              id: _Part.railLine,
              child: SideLine(
                width: railWidth,
                within: SideWidths.railWithin,
                onLeft: kept.leaveRail,
                onDrawn: () => kept.leaveRail(SideWidths.drawnRail),
              ),
            ),
          if (lines && lane.opened.isCompleted)
            LayoutId(
              id: _Part.laneLine,
              child: SideLine(
                width: laneWidth,
                widensLeft: true,
                within: (width) => SideWidths.laneWithin(
                  width,
                  rail: railWidth.value,
                  points: room.points,
                  besidePanel: side.showing,
                ),
                onLeft: kept.leaveLane,
                onDrawn: () => kept.leaveLane(SideWidths.laneLeast),
              ),
            ),
          // A page's margin beside it or not (L95).
          if (lines && beside && side.opened.isCompleted)
            LayoutId(
              id: _Part.panelLine,
              child: SideLine(
                width: panelWidth,
                widensLeft: true,
                within: (width) => SideWidths.panelWithin(
                  width,
                  size: size,
                  rail: railWidth.value,
                  room: room,
                  lane: lane.showing ? laneWidth.value : 0,
                ),
                onLeft: (width) => kept.leavePanel(leaves, width),
                onDrawn: () => kept.leavePanel(leaves, null),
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
    return cornerOver(body, overhang: overhang, surface: surface);
  }
}

/// That of a head no side stands past the window's end with.
final _noOverhang = ValueNotifier(0.0);

/// How wide each side rests, docked beside the chat, at [widths] in a window
/// [room] wide, on whole pixels of a screen that draws [ratio] a point, as the
/// body lays it out.
@immutable
class _Rests {
  const _Rests(this.widths, this.room, this.ratio);

  final SideWidths widths;
  final WindowWidth room;
  final double ratio;

  /// The panel's for what takes [size], Threads in its [lane] beside it or not.
  double panel(PanelSize size, {required bool lane}) => onWholePixels(
    widths.panelIn(size, room: room, lane: lane ? this.lane(panel: true) : 0),
    ratio,
  );

  /// The panel's for each size.
  Map<PanelSize, double> panels({required bool lane}) => {
    for (final each in PanelSize.values) each: panel(each, lane: lane),
  };

  /// Threads' lane's, the [panel] open beside it or not.
  double lane({required bool panel}) => onWholePixels(
    SideWidths.laneWithin(
      widths.lane,
      rail: widths.rail,
      points: room.points,
      besidePanel: panel,
    ),
    ratio,
  );

  /// What of the chat's room [shown] takes, docked.
  _Docked of(SidePanel shown) => (
    panel: shown.open ? panel(shown.shows.size, lane: shown.laneOpen) : 0,
    lane: shown.laneOpen ? lane(panel: shown.open) : 0,
  );

  @override
  bool operator ==(Object other) =>
      other is _Rests &&
      other.widths == widths &&
      other.room == room &&
      other.ratio == ratio;

  @override
  int get hashCode => Object.hash(widths, room, ratio);
}

/// How wide a chat's panel and its Threads' lane stand docked, 0 for one
/// that's closed.
typedef _Docked = ({double panel, double lane});

/// The key each owner's Threads is known by, wherever it stands, so that it
/// goes from the panel to its lane and back whole.
class _ThreadsKeys {
  final _keys = <Object?, ({GlobalKey key, bool lane})>{};

  /// [owner] shows [panel], whose Threads, open, stands where it says; the one
  /// [opened] from a warm chat keeps that one's key.
  void stands(Object? owner, SidePanel panel, {required Warm? opened}) {
    if (panel.threadsOf == null) return;
    _keys[owner] = (
      key: opened != null && opened.owner == owner
          ? opened.threads
          : _keys[owner]?.key ??
                GlobalKey(debugLabel: "Threads, in the panel or its lane"),
      lane: panel.laneOpen,
    );
  }

  /// That of [owner]'s in the [lane] or in the panel, which has it: one on its
  /// way out keeps it until the other shows Threads.
  GlobalKey? of(Object? owner, {required bool lane}) => switch (_keys[owner]) {
    (:final key, lane: final stands) when stands == lane => key,
    _ => null,
  };
}

/// How the side panel, or Threads' lane beside it, stands in its place, as
/// [_useStanding] has it.
class _Standing {
  const _Standing({
    required this.owner,
    required this.shown,
    required this.showing,
    required this.grows,
    required this.closed,
    required this.switched,
    required this.leaves,
    required this.fromPreview,
    required this.opens,
    required this.waits,
    required this.switching,
    required this.open,
    required this.expanded,
    required this.opened,
    required this.growing,
    required this.left,
    required this.hidden,
    required this.stands,
    required this.warm,
  });

  /// What it belongs to.
  final Object? owner;

  /// What it shows, as it was while it slides out.
  final SidePanel shown;

  /// Whether it's open, and whether what it shows has the window.
  final bool showing;
  final bool grows;

  /// Whether it was closed before this.
  final bool closed;

  /// Whether the chat area turned to another's just now, and whether the one
  /// it turned from leaves this one as it stood.
  final bool switched;
  final bool leaves;

  /// Whether it opened from its chat's preview.
  final bool fromPreview;

  /// What it opened by, with its chat's view; null for none.
  final Opening? opens;

  /// Whether that isn't whole yet, so that the one it takes the place of stands.
  final bool waits;
  final AnimationController switching;

  /// How far it opened, and how far Expand has grown it.
  final AnimationController open;
  final AnimationController expanded;
  final AnimationStatus opened;
  final AnimationStatus growing;

  /// The one the chat area left, while it fades out.
  final _LeftPanel? left;

  /// Those of the places kept out of sight ([ChatPlaces]).
  final List<_LeftPanel> hidden;

  /// Whether what it shows stands in its place, on its way out too.
  final bool stands;

  /// The key of one that moved in from a chat warm as the pointer rested on
  /// its row (A65).
  final ({Object? owner, GlobalKey key})? warm;

  GlobalKey? keyOf(Object? owner) => warm?.owner == owner ? warm?.key : null;

  /// Whether what it shows has the window.
  bool get whole => showing && grows;

  /// Whether anything of it is drawn, and whether anything of it is there.
  bool get draws => stands || left != null;
  bool get isThere => draws || hidden.isNotEmpty;

  /// Whether the one left had the window, alone in its place.
  bool get leftWhole => left != null && !stands && left!.panel.whole;
}

/// How [its], what the chat area shows, [viewed], has in the side panel or in
/// Threads' lane, stands in that place: open or closed, docked or whole, and as
/// the chat area turns to another. Each of the two stands as it always did, for
/// itself. [moved], as the window gained or lost its room for the lane, Threads
/// goes from one place to the other at once. Escape goes to [place] as it's
/// open, and [keyOf] is the warm chat's that opens in it.
_Standing _useStanding(
  WidgetRef ref,
  SidePanel its, {
  required Object? viewed,
  required ChatPlaces places,
  required Warmth warmth,
  required bool moved,
  required ActedIn place,
  required GlobalKey Function(Warm warm) keyOf,
}) {
  final context = useContext();
  final motion = Motion.of(context);
  final showing = its.open;
  // What it shows, kept whole as it slides out once closed: the last of
  // it that showed, its decision, page, version, layout and thread, the
  // agent's page and its column, and what you had seen of it, so that
  // nothing of it changes on its way.
  final last = useRef(its);
  final opening = useAnimationController(
    duration: motion.long,
    initialValue: showing ? 1 : 0,
  );
  // Before what follows opens it.
  final closed = opening.isDismissed;
  // Each chat has its own panel, and so do a new chat and a project's
  // views (A60): as the chat area shows another, its panel comes as
  // that one's view does, with no slide of its own. The one it left, as
  // it showed, fades out where it stood as the next one fades in.
  //
  // A review that Expand gave the window in its project's Code is its
  // chat's panel still, whatever the chat area shows under it: it stands
  // in the chat's place, the same widgets, so that Expand grows it from
  // there over the window and Collapse returns it (motion.md, *Side
  // panel*), nothing in it built anew (A353). Closed, it goes out as it
  // stands.
  final given = its.givenBy;
  final wasGiven = useRef(false);
  final lastViewed = useRef(viewed);
  final lastOwner = useRef<Object?>(given ?? viewed);
  final closing =
      !showing && !opening.isDismissed && viewed == lastViewed.value;
  final Object? owner = given ?? (closing ? lastOwner.value : viewed);
  final left = useRef<_LeftPanel?>(null);
  final switched = lastOwner.value != owner;
  // A chat's panel stays built out of sight, as it showed, for as long as the
  // window keeps the chat's place ([ChatPlaces]), as the chat's view does in the chat
  // area: still and costing nothing (A210), and going back to the chat shows it
  // again as it stood, the keys where it left them. What isn't kept goes once what
  // comes in its place stands. Its page's view alone goes meanwhile, to the page's
  // own keeper, which holds it while its chat is away, hands it to the chat's
  // preview, and shows it again at once, as the window drew it until it paints
  // (L192, L194, L195): a web view stands in one pane at a time.
  final kept = useRef(<Object?, SidePanel>{});
  final wasShowing = useRef(showing);
  // A chat kept from its preview opens as the preview showed it, its
  // panel already in place: nothing fades or slides (A65).
  final fromPreview = warmth.kept && warmth.opened?.owner == owner;
  // It opens with its chat's view: at once with one the window kept, else a part
  // a frame, after it (A687), and until both are whole the one left stands as it
  // stood. One you leave before that was never seen, so the one that stands stays
  // the one left, and stands on as you go back to it.
  final opens = useRef<Opening?>(null);
  final unseen = switched && !(opens.value?.whole ?? true);
  final stands = unseen && left.value?.owner == owner;
  final atOnce = fromPreview || stands;
  final stood = wasShowing.value && last.value.open && !opening.isDismissed;
  void keep(Object? owner) {
    kept.value[owner] = last.value;
    places.leaves(owner, place, last.value);
  }

  if (switched) {
    final was = lastOwner.value;
    opens.value = atOnce
        ? null
        : owner == viewed
        ? places.opening
        : kept.value.containsKey(owner)
        ? null
        : ref.read(turnsProvider)?.open();
    if (atOnce) {
      left.value = null;
    } else if (!unseen) {
      left.value = last.value.open && !opening.isDismissed
          ? (owner: was, panel: last.value)
          : null;
    }
    // A review given the window over a project's view leaves the panel it's of as
    // that was kept, below.
    if (!stood || unseen) {
      places.of(was)?.built.remove(place);
    } else if (!wasGiven.value) {
      keep(was);
    }
    lastOwner.value = owner;
  } else if (given != null && !wasGiven.value && stood) {
    keep(owner);
  }
  lastViewed.value = viewed;
  // Under the review given the window, the rest of its chat's panel, as
  // it stood.
  final panel = switch (kept.value[owner]) {
    final was? when given != null => was.giving(its),
    _ => its,
  };
  // Closed there, it goes out as it stands, and the panel it's of stays kept.
  if (given == null && owner == viewed) kept.value.remove(owner);
  // One whose chat's panel shows something else by now takes it as it's brought up
  // to date.
  for (final each in [...kept.value.keys]) {
    if (places.movedTo(each, place) case final now?) kept.value[each] = now;
  }
  wasGiven.value = given != null;
  wasShowing.value = showing;
  // The panel of a warm chat that opened moves in by its key, and keeps it
  // while it stays, on its way out too.
  final warmPanel = useRef<({Object? owner, GlobalKey key})?>(null);
  if (warmth.opened case final opened? when opened.owner == owner) {
    warmPanel.value = (owner: owner, key: keyOf(opened));
  }
  if (showing) last.value = panel;
  final shown = last.value;
  final grows = shown.whole;
  final expanding = useAnimationController(
    duration: motion.long,
    initialValue: grows ? 1 : 0,
  );
  final switching = useAnimationController(
    duration: motion.medium,
    initialValue: 1,
  );
  switching.duration = motion.medium;
  // Shown at once as the next one stands, as wide as it does, or none.
  useEffect(() {
    if (!switched) return null;
    opening.value = showing ? 1 : 0;
    expanding.value = showing && grows ? 1 : 0;
    if (atOnce) {
      switching.value = 1;
    } else if (left.value != null ||
        showing ||
        kept.value.keys.any((each) => !places.keeps(each))) {
      // A kept panel let go goes as the switch ends, not in its first
      // frame. One that stood built already is seen in this one, with its chat
      // (A811).

      if (opens.value case final opening?) {
        switching.value = 0;
        opening.onceWhole(() {
          if (!context.mounted || opens.value != opening) return;
          // In step with its chat.
          switching.duration = opening.fadeOf(Motion.of(context));
          unawaited(switching.forward(from: 0));
        });
      } else {
        KeptSwitcher.comesDrawn(switching, motion.medium);
      }
    }
    return null;
  }, [owner]);
  useEffect(() {
    if (!showing && !moved && !opening.isDismissed) {
      ref.read(keysPlaceProvider).closed();
    }
    if (moved) {
      opening.value = showing ? 1 : 0;
    } else {
      _Edges.go(opening, motion, to: showing ? 1 : 0);
    }
    return null;
  }, [showing]);
  // Escape goes up one level from what it shows, as its ‹ does, and at a
  // list closes it, as ✕ does (navigation.md, *‹ goes up one level*;
  // A79): the last of what takes Escape, once open, while nothing covers
  // the window.
  final route = ModalRoute.of(context);
  useEffect(() {
    if (!showing) return null;
    return EscapeOrder.join(() {
      if (!(route?.isCurrent ?? true)) return false;
      ref.read(sidePanelProvider.notifier).escape(place);
      return true;
    });
  }, [showing, route]);
  // Closed, it keeps its layout as it slides out.
  useEffect(() {
    if (!showing) return null;
    _Edges.go(expanding, motion, to: grows ? 1 : 0);
    return null;
  }, [grows, showing]);
  // Once it is out, it is docked again for the next one it shows.
  useEffect(() {
    void out(AnimationStatus status) {
      if (!status.isDismissed) return;
      expanding.value = 0;
    }

    opening.addStatusListener(out);
    return () => opening.removeStatusListener(out);
  }, [opening, expanding]);
  final opened = _useStatus(opening);
  final growing = _useStatus(expanding);
  // The panel left stays in the panel's place while it fades out.
  final faded = _useStatus(switching).isCompleted;
  final held = left.value != null && !faded;
  if (!held) left.value = null;
  if (faded) kept.value.removeWhere((each, _) => !places.keeps(each));
  final panelShows = shown.open && !opened.isDismissed;
  final hidden = [
    for (final MapEntry(key: each, value: panel) in kept.value.entries)
      if (each != left.value?.owner && !(panelShows && each == owner))
        (owner: each, panel: panel),
  ];
  if (warmPanel.value case (:final owner, key: _)
      when owner != lastOwner.value &&
          left.value?.owner != owner &&
          hidden.every((each) => each.owner != owner)) {
    warmPanel.value = null;
  }
  return _Standing(
    owner: owner,
    shown: shown,
    showing: showing,
    grows: grows,
    closed: closed,
    switched: switched,
    leaves: switched && !unseen,
    fromPreview: fromPreview,
    opens: opens.value,
    waits: !(opens.value?.whole ?? true),
    switching: switching,
    open: opening,
    expanded: expanding,
    opened: opened,
    growing: growing,
    left: held ? left.value : null,
    hidden: hidden,
    stands: panelShows,
    warm: warmPanel.value,
  );
}

/// What moves the sides' edges: how far each opened and Expand has grown it, and
/// how wide it stands. All of it goes on one clock: as any of it sets out, what's
/// on its way sets out again with it, from where the last frame drew it, so that
/// no edge turns back, wherever a motion is broken off (A794).
class _Edges {
  final _drawn = <AnimationController, double>{};
  final _brokenOff = <AnimationController>{};
  Object? _set;

  /// What sets them out is [set] now: as it changes, each on its way stops where
  /// it was drawn, still on its way.
  void setBy(Object set) {
    if (set == _set) return;
    _set = set;
    for (final MapEntry(key: each, value: drawn) in _drawn.entries) {
      if (!each.isAnimating) continue;
      _brokenOff.add(each);
      each.value = _under(each, drawn);
    }
  }

  /// [each] goes on [to] where it ends now, if it was on its way or set out.
  void goesOn(AnimationController each, Motion motion, {required double to}) {
    _drawn.putIfAbsent(each, () => each.value);
    if (_brokenOff.contains(each) && each.value != to) {
      go(each, motion, to: to);
    }
  }

  /// All that were stopped have gone on.
  void haveSetOut() => _brokenOff.clear();

  /// Each stands where the body lays it out now.
  void drawn() {
    for (final each in _drawn.keys) {
      _drawn[each] = each.value;
    }
  }

  /// [value], for [each] that's on its way: short of the end it opens to and
  /// past the one it closes to, whose status tells it's there.
  static double _under(AnimationController each, double value) =>
      each.upperBound.isFinite ? value.clamp(1e-9, 1 - 1e-9) : value;

  /// Has [each] go [to] another on the one curve, over the same time wherever it
  /// sets out from: what sets out in a frame comes to rest together.
  static void go(
    AnimationController each,
    Motion motion, {
    required double to,
  }) => unawaited(
    to == 0
        ? each.animateBack(to, duration: motion.long, curve: Motion.curve)
        : each.animateTo(to, duration: motion.long, curve: Motion.curve),
  );
}

/// How wide [side] stands docked, [rests] once it's there: at once for the next
/// one it shows, closed or not on show, as the chat area turns to another's, and
/// as it [jump]s.
///
/// Its width and its opening never go at once, so that its edge goes one way
/// from wherever its motion was broken off (A794). It goes out as wide as it
/// stands, and one that isn't all in yet, as it comes back or is to rest at
/// another width, comes in from where its edge is, by its widths as they're
/// [drawn].
AnimationController _useSideWidth(
  _Standing side,
  double rests, {
  required double Function(double width) drawn,
  required bool jump,
}) {
  final motion = Motion.of(useContext());
  final width = useAnimationController(
    initialValue: rests,
    upperBound: double.infinity,
  );
  useEffect(() {
    if (jump || side.closed || !side.stands || side.switched) {
      width.value = rests;
    } else if (!side.showing) {
      width.stop();
    } else if (width.value == rests) {
      return null;
    } else if (side.open.isCompleted) {
      _Edges.go(width, motion, to: rests);
    } else {
      final taken = drawn(width.value) * side.open.value;
      width.value = math.max(taken, rests);
      side.open.value = _Edges._under(side.open, taken / drawn(width.value));
      _Edges.go(side.open, motion, to: 1);
      if (taken > rests) _Edges.go(width, motion, to: rests);
    }
    return null;
  }, [rests, side.showing]);
  return width;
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

/// The body's parts, as [_BodyLayout] places them.
enum _Part {
  rail,
  chat,
  lane,
  panel,
  warm,
  railLine,
  laneLine,
  panelLine,
  buttons,
}

/// How a side, the panel or Threads' lane, moves as [_BodyLayout] places it.
@immutable
class _SideAt {
  _SideAt(
    _Standing side, {
    required this.width,
    required this.rests,
    required this.overhang,
    required this.docked,
  }) : showing = side.showing,
       open = side.open,
       expanded = side.expanded,
       held = side.left != null,
       heldWhole = side.leftWhole,
       keptOnly = !side.draws;

  /// Whether it's open, or on its way there.
  final bool showing;
  final Animation<double> open;
  final Animation<double> expanded;

  /// While the one the chat area left fades out, where it stood, open, whatever
  /// room the chat takes: over the whole body when [heldWhole] (A60).
  final bool held;
  final bool heldWhole;

  /// Whether its place holds only what's kept out of sight, a chat's a
  /// project's view shows over (A210): laid out in no room, it keeps the
  /// room it last showed in.
  final bool keptOnly;

  final AnimationController width;

  /// How wide it rests docked, once it's there.
  final double rests;

  /// How much of the chat's room it takes once it rests, [now] wide, as a
  /// drag on a line leaves it: what it holds is laid out for it from the first
  /// frame of its motion.
  double takes(double now) => !showing
      ? 0
      : width.isAnimating
      ? rests
      : now;

  /// How far its end stands past the body's, as it slides.
  final ValueNotifier<double> overhang;

  /// How wide it is docked.
  final ValueNotifier<double> docked;

  /// How far in it stands: as far as it opened, or all the way while the one
  /// left fades out there.
  double get slid => held ? 1 : open.value;

  @override
  bool operator ==(Object other) =>
      other is _SideAt &&
      other.showing == showing &&
      other.open == open &&
      other.expanded == expanded &&
      other.held == held &&
      other.heldWhole == heldWhole &&
      other.keptOnly == keptOnly &&
      other.width == width &&
      other.rests == rests &&
      other.overhang == overhang &&
      other.docked == docked;

  @override
  int get hashCode => Object.hash(
    showing,
    open,
    expanded,
    held,
    heldWhole,
    keptOnly,
    width,
    rests,
    overhang,
    docked,
  );
}

/// Where the rail, the chat, Threads' [lane] and the [panel] stand as each
/// side opens and grows: the rail at the left, [rail] wide and as tall as the
/// body; the chat beside it, narrowed by what the sides take once they rest
/// [beside] it, from the first frame of their motion, which moves their edges
/// over it (A794); the panel at the right, as wide as its own width, or as
/// the rail and the lane leave what takes [size] in a window [room] wide, or
/// over the chat's place; and the lane between the chat and the panel, coming
/// out from the panel's edge, or from the window's with none open. Each grows
/// to the whole body, its end past the body's as it slides. The rail ends, and
/// each side docked beside the chat starts, on a whole pixel of a screen that
/// draws [ratio] pixels a point, as they move too, so that the chat starts and
/// ends on one and what a side holds moves in a layer of its own. The
/// lines' reach stands across the rail's end and each docked side's start.
/// The window's corner stands at the top right, over the chat's header
/// row, and over a side's once it is open: the window's buttons at their
/// own size, and Reopen before them once another build is installed.
class _BodyLayout extends MultiChildLayoutDelegate {
  _BodyLayout({
    required this.panel,
    required this.lane,
    required this.beside,
    required this.size,
    required this.room,
    required this.rail,
    required this.ratio,
    required this.wholeWidth,
    required this.chatRoom,
    required this.edges,
  }) : super(
         relayout: Listenable.merge([
           rail,
           for (final side in [panel, lane]) ...[
             side.open,
             side.expanded,
             side.width,
           ],
         ]),
       );

  final _SideAt panel;
  final _SideAt lane;
  final bool beside;
  final PanelSize size;
  final WindowWidth room;
  final Animation<double> rail;

  /// The screen's pixels a point.
  final double ratio;

  /// How wide a side is once it has the whole body: the body's width.
  final ValueNotifier<double> wholeWidth;

  /// The chat's room as the sides' edges move over it.
  final PaneRoom chatRoom;

  final _Edges edges;

  @override
  void performLayout(Size size) {
    // Read as the sides lay out, below.
    wholeWidth.value = size.width;
    edges.drawn();
    final rail = onWholePixels(this.rail.value, ratio);
    layoutChild(
      _Part.rail,
      BoxConstraints.tightFor(width: rail, height: size.height),
    );
    final chat = size.width - rail;
    // A line, dragged, takes from the chat down to its least, then from the
    // panel, and from the lane last. Until a side has come in, the others
    // glide to what it leaves them.
    final laneWidth = onWholePixels(
      SideWidths.laneWithin(
        lane.width.value,
        rail: this.rail.value,
        points: room.points,
        besidePanel: panel.open.isCompleted,
      ),
      ratio,
    );
    final panelWidth = onWholePixels(
      SideWidths.panelWithin(
        panel.width.value,
        size: this.size,
        rail: this.rail.value,
        room: room,
        lane: lane.open.isCompleted ? laneWidth : 0,
      ),
      ratio,
    );
    // Each edge by itself, so that none is a pixel back as the two sides go
    // opposite ways.
    double edgeAt(double taken) =>
        onWholePixels(size.width - (beside ? taken : 0), ratio);
    final panelTaken = panelWidth * panel.open.value;
    final panelStart = edgeAt(panelTaken);
    final laneStart = edgeAt(panelTaken + laneWidth * lane.open.value);
    final chatRests = beside
        ? math.max(0.0, chat - panel.takes(panelWidth) - lane.takes(laneWidth))
        : chat;
    chatRoom.stands(laid: chatRests, now: math.max(0, laneStart - rail));
    layoutChild(
      _Part.chat,
      BoxConstraints.tightFor(width: chatRests, height: size.height),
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
    _placeLine(_Part.railLine, rail, size);
    _placeLine(_Part.laneLine, laneStart, size);
    _placeLine(_Part.panelLine, panelStart, size);
    _placeWarm(size);
    _placeSide(
      _Part.panel,
      panel,
      size,
      docked: beside
          ? (
              left: panel.held ? size.width - panelWidth : panelStart,
              width: panelWidth,
            )
          : (left: rail + chat * (1 - panel.slid), width: math.max(0, chat)),
    );
    _placeSide(
      _Part.lane,
      lane,
      size,
      docked: (
        left: lane.held || !beside
            ? panelStart - laneWidth * lane.slid
            : laneStart,
        width: laneWidth,
      ),
    );
  }

  /// Lays out [side]'s [part] where it stands, [docked] or growing to the whole
  /// body [size].
  void _placeSide(
    _Part part,
    _SideAt side,
    Size size, {
    required ({double left, double width}) docked,
  }) {
    if (!hasChild(part) || side.keptOnly) {
      side.overhang.value = 0;
      if (hasChild(part)) {
        layoutChild(part, BoxConstraints.tight(Size.zero));
        positionChild(part, Offset(size.width, 0));
      }
      return;
    }
    // Over the whole window, it slides in and out whole.
    final whole = (left: size.width * (1 - side.slid), width: size.width);
    final grown = side.heldWhole ? 1.0 : side.expanded.value;
    final left = onWholePixels(
      lerpDouble(docked.left, whole.left, grown)!,
      ratio,
    );
    // To the last digit as wide as it was while it only moves, so that what it
    // holds lays out nothing again; to its end as it grows.
    final width = switch (grown) {
      0 => docked.width,
      1 => whole.width,
      _ =>
        lerpDouble(
              docked.left + docked.width,
              whole.left + whole.width,
              grown,
            )! -
            left,
    };
    // Read as it lays out, below: the docked width, at which what it holds is
    // laid out.
    side.docked.value = docked.width;
    // Only what its head draws hears it, as it paints.
    side.overhang.value = math.max(0, left + width - size.width);
    layoutChild(
      part,
      BoxConstraints.tightFor(width: width, height: size.height),
    );
    positionChild(part, Offset(left, 0));
  }

  /// Lays out what warms over the whole body, which places its parts as
  /// the body would ([_WarmLayout]).
  void _placeWarm(Size size) {
    if (!hasChild(_Part.warm)) return;
    layoutChild(_Part.warm, BoxConstraints.tight(size));
    positionChild(_Part.warm, Offset.zero);
  }

  /// Lays [line]'s reach out, where it's there, across [x], as tall as the body
  /// [size] is.
  void _placeLine(_Part line, double x, Size size) {
    if (!hasChild(line)) return;
    layoutChild(
      line,
      BoxConstraints.tightFor(width: 2 * SideLine.reach, height: size.height),
    );
    positionChild(line, Offset(x - SideLine.reach, 0));
  }

  @override
  bool shouldRelayout(_BodyLayout oldDelegate) =>
      oldDelegate.panel != panel ||
      oldDelegate.lane != lane ||
      oldDelegate.beside != beside ||
      oldDelegate.size != size ||
      oldDelegate.room != room ||
      oldDelegate.rail != rail ||
      oldDelegate.ratio != ratio ||
      oldDelegate.wholeWidth != wholeWidth ||
      oldDelegate.chatRoom != chatRoom ||
      oldDelegate.edges != edges;
}

/// What warms as the pointer rests on a chat's row (chat/p1, B; A65), over
/// the window's body: [warm], out of sight, its view and its panel at the
/// places and sizes they open at, and [preview], the one shown in place of
/// yours once what it loaded stands still, [shown] of the way in, as it
/// fades in or out (design page 6, *A chat on hover*, A), over [left], the
/// preview it takes the place of, [leaving] of the way still in, as one
/// cross-fades to the next (L141). None takes a pointer, a key or the
/// focus, nothing in any is seen, and all tick, so that a chat at work
/// stays live.
class _WarmLayer extends StatelessWidget {
  const _WarmLayer({
    required this.warm,
    required this.preview,
    required this.shown,
    required this.left,
    required this.leaving,
    required this.yours,
    required this.beside,
    required this.rail,
    required this.rests,
    required this.frame,
    required this.reopen,
    required this.reopenWidth,
  });

  final Warm? warm;
  final Warm? preview;
  final Animation<double> shown;
  final Warm? left;
  final Animation<double> leaving;

  /// How wide yours has its panel and its Threads' lane docked, which a
  /// preview's cross-fade with, and slide in over or out from under otherwise;
  /// null for none docked.
  final _Docked? yours;

  final bool beside;
  final Animation<double> rail;
  final _Rests rests;
  final WindowFrame? frame;
  final Animation<double> reopen;
  final double reopenWidth;

  @override
  Widget build(BuildContext context) {
    Widget placeOf(Warm warm, {Animation<double>? shown, Warm? against}) =>
        _WarmPlace(
          key: ObjectKey(warm),
          warm: warm,
          shown: shown,
          yours: yours,
          against: against,
          beside: beside,
          rail: rail,
          rests: rests,
          frame: frame,
          reopen: reopen,
          reopenWidth: reopenWidth,
        );
    final warm = this.warm;
    final preview = this.preview;
    final left = this.left;
    return IgnorePointer(
      child: Stack(
        fit: StackFit.expand,
        children: [
          if (left != null && left != preview)
            placeOf(left, shown: leaving, against: preview),
          if (preview != null) placeOf(preview, shown: shown, against: left),
          if (warm != null && warm != preview && warm != left) placeOf(warm),
        ],
      ),
    );
  }
}

/// [warm]'s view and its panel, laid out as the body would lay them out
/// once it opens: out of sight while [shown] is null, else in place of
/// yours, or of [against], the preview it cross-fades with (L141), [shown]
/// of the way in.
class _WarmPlace extends HookConsumerWidget {
  const _WarmPlace({
    super.key,
    required this.warm,
    required this.shown,
    required this.yours,
    required this.against,
    required this.beside,
    required this.rail,
    required this.rests,
    required this.frame,
    required this.reopen,
    required this.reopenWidth,
  });

  final Warm warm;
  final Animation<double>? shown;
  final _Docked? yours;
  final Warm? against;
  final bool beside;
  final Animation<double> rail;
  final _Rests rests;
  final WindowFrame? frame;
  final Animation<double> reopen;
  final double reopenWidth;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final listed = ref.watch(
      chatsProvider.select(
        (chats) => chats.value?.any((each) => each.id == warm.chat) ?? false,
      ),
    );
    final known = ref.watch(
      chatKeysProvider.select((keys) => keys[warm.chat] ?? warm.chat),
    );
    final held = ref.watch(
      sidePanelsProvider.select((panels) => panels[warm.owner]),
    );
    // Its panel, and its Threads' lane beside it.
    final panel = switch (held?.besideLane) {
      final panel? when panel.open => panel,
      _ => null,
    };
    final lane = held?.laneShown;
    final level = ref.watch(stateShowsProvider(warm.chat));
    // What it fades with has its panel docked: yours, or the preview it
    // cross-fades with.
    final against = this.against;
    final yours = against == null
        ? this.yours
        : ref.watch(
            sidePanelsProvider.select(
              (panels) => switch (panels[against.owner]) {
                final panel? when !panel.fillsWindow => rests.of(panel),
                _ => null,
              },
            ),
          );
    final wholeWidth = useValueNotifier(0.0);
    final dockedWidth = useValueNotifier(0.0);
    final laneDocked = useValueNotifier(0.0);
    if (!listed) return const SizedBox.shrink();
    final shown = this.shown ?? kAlwaysCompleteAnimation;
    final docked = held != null && held.stands && !held.fillsWindow;
    // As wide as what each shows takes: its own panel, and the one that goes
    // as it comes.
    final size = panel?.shows.size ?? PanelSize.narrow;
    final width = rests.panel(size, lane: lane != null);
    final laneWidth = rests.lane(panel: panel != null);
    // How far its panel has come in: all the way while yours has one, which
    // it cross-fades with, else as it slides in.
    final Animation<double> slid = !docked
        ? kAlwaysDismissedAnimation
        : yours != null
        ? kAlwaysCompleteAnimation
        : shown;
    const grown = kAlwaysDismissedAnimation;
    // The window's corner over a head with what stands past it.
    Widget cornerOver(Widget child, List<PastEnd> past) => switch (frame) {
      null => child,
      final frame => WindowCorner(
        drawn: frame.lights == null,
        past: past,
        overhang: _noOverhang,
        reopen: reopen,
        reopenWidth: reopenWidth,
        child: child,
      ),
    };
    final pastPanel = (open: slid, width: width, grown: grown);
    final view = cornerOver(warmChatView(warm, known: known), [
      if (beside && panel != null) pastPanel,
      if (beside && lane != null) (open: slid, width: laneWidth, grown: grown),
    ]);
    // A side of it, [shown], as [widths] says how wide.
    Widget sideOf(
      SidePanel shown, {
      required Key key,
      required bool inLane,
      required PanelWidths Function(Widget child) widths,
    }) => FadeTransition(
      opacity: docked && yours == null
          ? kAlwaysCompleteAnimation
          : this.shown ?? kAlwaysCompleteAnimation,
      child: ExcludeFocus(
        child: WarmScope(
          warm: warm,
          child: widths(
            PanelBarLevel(
              height: beside && docked && level ? StateStrip.height : null,
              // Inactive, so that nothing in it is seen until it opens.
              child: _PanelSight(
                leaving: true,
                away: false,
                child: SidePanelView(
                  key: key,
                  shown: shown,
                  owner: warm.owner,
                  edge: !shown.expanded,
                  lane: inLane,
                  threads: warm.threads,
                ),
              ),
            ),
          ),
        ),
      ),
    );
    return Offstage(
      offstage: this.shown == null,
      child: ExcludeSemantics(
        child: CustomMultiChildLayout(
          delegate: _WarmLayout(
            rail: rail,
            panel: panel == null ? 0 : width,
            lane: lane == null ? 0 : laneWidth,
            ratio: rests.ratio,
            beside: beside,
            docked: docked,
            expanded: panel != null && panel.expanded,
            laneExpanded: lane != null && lane.expanded,
            shown: shown,
            yours: yours == null ? null : yours.panel + yours.lane,
            wholeWidth: wholeWidth,
            dockedWidth: dockedWidth,
            laneDocked: laneDocked,
          ),
          children: [
            LayoutId(
              id: _WarmPart.chat,
              child: FadeTransition(
                opacity: shown,
                // Nor is it seen (chat/p4, B).
                child: ThreadCover(
                  covered: true,
                  child: WarmScope(warm: warm, child: view),
                ),
              ),
            ),
            if (lane != null)
              LayoutId(
                id: _WarmPart.lane,
                child: cornerOver(
                  sideOf(
                    lane,
                    key: warm.lane,
                    inLane: true,
                    widths: (child) => PanelWidths(
                      whole: wholeWidth,
                      docked: laneDocked,
                      overhang: _noOverhang,
                      size: PanelKind.threads.size,
                      grows: lane.expanded,
                      rests: null,
                      lane: true,
                      child: child,
                    ),
                  ),
                  [if (panel != null) pastPanel],
                ),
              ),
            if (panel != null)
              LayoutId(
                id: _WarmPart.panel,
                child: sideOf(
                  panel,
                  key: warm.panel,
                  inLane: false,
                  widths: (child) => PanelWidths(
                    whole: wholeWidth,
                    docked: dockedWidth,
                    overhang: _noOverhang,
                    size: size,
                    grows: panel.expanded,
                    rests: beside && docked
                        ? rests.panels(lane: lane != null)
                        : null,
                    child: child,
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }
}

/// A warm chat's parts, as [_WarmLayout] places them.
enum _WarmPart { chat, lane, panel }

/// Where a warm chat's view, its panel and its Threads' lane stand, as
/// [_BodyLayout] would stand them once it opens: the view beside the rail,
/// narrowed by its panel and its lane [docked] beside it, or with the panel in
/// its place when not [beside], and the panel over the whole body when
/// [expanded], as the lane when [laneExpanded]. In its preview, [shown] of the
/// way in, a docked panel, [panel] wide, and lane, [lane] wide, slide in from
/// the body's end as one while yours has none, the view narrowing, and the view
/// widens as yours, [yours] wide, slides out from beside it when it has none.
class _WarmLayout extends MultiChildLayoutDelegate {
  _WarmLayout({
    required this.rail,
    required this.panel,
    required this.lane,
    required this.ratio,
    required this.beside,
    required this.docked,
    required this.expanded,
    required this.laneExpanded,
    required this.shown,
    required this.yours,
    required this.wholeWidth,
    required this.dockedWidth,
    required this.laneDocked,
  }) : super(relayout: Listenable.merge([rail, shown]));

  final Animation<double> rail;
  final double panel;
  final double lane;
  final double ratio;
  final bool beside;
  final bool docked;
  final bool expanded;
  final bool laneExpanded;
  final Animation<double> shown;
  final double? yours;
  final ValueNotifier<double> wholeWidth;
  final ValueNotifier<double> dockedWidth;
  final ValueNotifier<double> laneDocked;

  @override
  void performLayout(Size size) {
    wholeWidth.value = size.width;
    final rail = onWholePixels(this.rail.value, ratio);
    final chat = size.width - rail;
    final yours = this.yours;
    final slid = !docked
        ? 0.0
        : yours != null
        ? 1.0
        : shown.value;
    final sides = panel + lane;
    final taken = !beside
        ? 0.0
        : docked
        ? sides * slid
        : yours != null
        ? yours * (1 - shown.value)
        : 0.0;
    layoutChild(
      _WarmPart.chat,
      BoxConstraints.tightFor(
        width: math.max(0, chat - taken),
        height: size.height,
      ),
    );
    positionChild(_WarmPart.chat, Offset(rail, 0));
    // The lane and the panel as one, in from the body's end.
    final start = size.width - sides * slid;
    void place(_WarmPart part, Rect at) {
      layoutChild(part, BoxConstraints.tight(at.size));
      positionChild(part, at.topLeft);
    }

    if (hasChild(_WarmPart.lane)) {
      laneDocked.value = lane;
      place(
        _WarmPart.lane,
        laneExpanded
            ? Offset.zero & size
            : Rect.fromLTWH(start, 0, lane, size.height),
      );
    }
    if (!hasChild(_WarmPart.panel)) return;
    dockedWidth.value = beside ? panel : math.max(0, chat);
    place(
      _WarmPart.panel,
      expanded
          ? Offset.zero & size
          : beside
          ? Rect.fromLTWH(start + lane, 0, panel, size.height)
          : Rect.fromLTWH(
              rail + chat * (1 - slid),
              0,
              math.max(0, chat),
              size.height,
            ),
    );
  }

  @override
  bool shouldRelayout(_WarmLayout oldDelegate) =>
      oldDelegate.rail != rail ||
      oldDelegate.panel != panel ||
      oldDelegate.lane != lane ||
      oldDelegate.ratio != ratio ||
      oldDelegate.beside != beside ||
      oldDelegate.docked != docked ||
      oldDelegate.expanded != expanded ||
      oldDelegate.laneExpanded != laneExpanded ||
      oldDelegate.shown != shown ||
      oldDelegate.yours != yours ||
      oldDelegate.wholeWidth != wholeWidth ||
      oldDelegate.dockedWidth != dockedWidth ||
      oldDelegate.laneDocked != laneDocked;
}

/// How wide a side stands, as the window's body lays out, before the side does:
/// whole, once it has the whole window, the body's width, and docked, as wide as
/// it is for what it shows, which a drag on its line sets. What it holds is laid
/// out by them as wide as it ends at, from the start of its motion ([_AtRest]).
class PanelWidths extends InheritedWidget {
  const PanelWidths({
    super.key,
    required this.whole,
    required this.docked,
    required this.overhang,
    required this.size,
    this.gliding,
    this.grown = kAlwaysDismissedAnimation,
    required this.grows,
    this.leaves = false,
    required this.rests,
    this.lane = false,
    required super.child,
  });

  final ValueListenable<double> whole;

  /// How wide it stands docked now, as the body lays it out.
  final ValueListenable<double> docked;

  /// How far its end stands past the window's, as it slides.
  final ValueListenable<double> overhang;

  /// What the panel shows takes this of its widths.
  final PanelSize size;

  /// The width as it glides to another, or as a drag moves it; null for one
  /// that does neither.
  final AnimationController? gliding;

  /// How far Expand has grown it, and whether that gives it the window, or has.
  final Animation<double> grown;
  final bool grows;

  /// Whether it's closed, on its way out or gone: what it holds stays as it's
  /// laid out.
  final bool leaves;

  /// How wide it rests for each size, beside the chat; null in the chat's
  /// place, where all are as wide as that.
  final Map<PanelSize, double>? rests;

  /// Whether they're Threads' lane's, beside the panel.
  final bool lane;

  /// Which side of the window [context] stands in now: the panel or Threads'
  /// lane, or the chat beside them.
  static ActedIn sideOf(BuildContext context) =>
      switch (context.getInheritedWidgetOfExactType<PanelWidths>()) {
        null => ActedIn.chat,
        PanelWidths(lane: true) => ActedIn.lane,
        PanelWidths() => ActedIn.panel,
      };

  /// How wide what takes [size] stands in it once it rests, beside its line,
  /// [line] wide: as wide as the window with that, else docked, as wide as it
  /// stands, but for what isn't on show and while it glides, which rests at its
  /// own already.
  double _restFor(PanelSize size, {required double line}) => grows
      ? whole.value
      : math.max(
          0,
          switch (rests) {
                final rests?
                    when size != this.size || (gliding?.isAnimating ?? false) =>
                  rests[size]!,
                _ => docked.value,
              } -
              line,
        );

  @override
  bool updateShouldNotify(PanelWidths oldWidget) =>
      whole != oldWidget.whole ||
      docked != oldWidget.docked ||
      overhang != oldWidget.overhang ||
      size != oldWidget.size ||
      gliding != oldWidget.gliding ||
      grown != oldWidget.grown ||
      grows != oldWidget.grows ||
      leaves != oldWidget.leaves ||
      lane != oldWidget.lane ||
      !mapEquals(rests, oldWidget.rests);
}

/// [child], a kind's content, laid out as wide as its side ends at, docked for
/// what takes [size] or given the window, beside the side's line, [line] wide,
/// whatever width the side has on its way there: it lays out once, against the
/// side's start, and the motion uncovers it (motion.md, *Side panel*), so that
/// no page is drawn stretched, and one another kind covers keeps its width
/// (A712). As wide as the side lets it as a drag moves its line. What stands at
/// its end follows the side's own ([AtPanesEnd]), and its [ground] goes on to
/// the side's end where the side is wider yet. It has a layer of its own, which
/// the motion moves and paints none of.
class _AtRest extends HookWidget {
  const _AtRest({
    required this.size,
    required this.line,
    required this.ground,
    required this.child,
  });

  final PanelSize size;
  final double line;
  final Color ground;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    final widths = context.dependOnInheritedWidgetOfExactType<PanelWidths>();
    final past = widths?.overhang ?? _noOverhang;
    final (gliding, grown) = (widths?.gliding, widths?.grown);
    final room = useMemoized(
      () => PaneRoom(past: past, widens: Listenable.merge([gliding, grown])),
      [past, gliding, grown],
    );
    useEffect(() => room.dispose, [room]);
    return _LaidAtRest(
      widths: widths,
      size: size,
      line: line,
      ground: ground,
      room: room,
      child: PaneRoomScope(
        room: room,
        child: OwnLayer(child: child),
      ),
    );
  }
}

/// [_AtRest]'s layout, by [widths] for [size].
class _LaidAtRest extends SingleChildRenderObjectWidget {
  const _LaidAtRest({
    required this.widths,
    required this.size,
    required this.line,
    required this.ground,
    required this.room,
    required super.child,
  });

  final PanelWidths? widths;
  final PanelSize size;
  final double line;
  final Color ground;
  final PaneRoom room;

  @override
  RenderObject createRenderObject(BuildContext context) =>
      _RenderAtRest(widths, size, line, ground, room);

  // Held as it stood, out of sight or on its way out, it lays out nothing
  // again, whatever becomes of the panel on show (A280).
  @override
  void updateRenderObject(BuildContext context, _RenderAtRest renderObject) {
    renderObject.room = room;
    if (OutOfSight.holdsOf(context)) return;
    renderObject
      ..widths = widths
      ..kind = size
      ..line = line
      ..ground = ground;
  }
}

class _RenderAtRest extends RenderProxyBox {
  _RenderAtRest(this._widths, this._kind, this._line, this._ground, this._room);

  Color _ground;

  set ground(Color ground) {
    if (ground == _ground) return;
    _ground = ground;
    markNeedsPaint();
  }

  PaneRoom _room;

  /// A new one takes over how it stands, and lays out nothing again.
  set room(PaneRoom room) {
    if (room == _room) return;
    room.stands(laid: _room.laid, now: _room.now);
    _room = room;
  }

  /// Read as it lays out; each new one has it lay out again.
  PanelWidths? _widths;

  set widths(PanelWidths? widths) {
    if (widths == _widths) return;
    _widths = widths;
    markNeedsLayout();
  }

  PanelSize _kind;

  set kind(PanelSize kind) {
    if (kind == _kind) return;
    _kind = kind;
    markNeedsLayout();
  }

  double _line;

  set line(double line) {
    if (line == _line) return;
    _line = line;
    markNeedsLayout();
  }

  @override
  bool get sizedByParent => true;

  @override
  Size computeDryLayout(BoxConstraints constraints) => constraints.biggest;

  @override
  void performLayout() {
    final width = switch (_widths) {
      null => size.width,
      PanelWidths(leaves: true) when _room.laid > 0 => _room.laid,
      final widths => widths._restFor(_kind, line: _line),
    };
    // Read as what it holds lays out, below.
    _room.stands(laid: width, now: size.width);
    child?.layout(BoxConstraints.tightFor(width: width, height: size.height));
  }

  @override
  void paint(PaintingContext context, Offset offset) {
    if (_room.laid < size.width) {
      context.canvas.drawRect(offset & size, Paint()..color = _ground);
    }
    super.paint(context, offset);
  }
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

/// The line between the rail or the side panel and the chat, or between a
/// page and its margin (L95), as a drag takes it (shell.md, *One side
/// panel*): over a few pixels either side of it the pointer turns to a
/// resize cursor; a drag past [_LineDrag.slop] sets [width] as it follows
/// the pointer, [within] its bounds, and leaves it there as it ends
/// ([onLeft]); and a double click brings back the width drawn ([onDrawn]).
/// The rail's widens as its line goes right, and the panel's and the
/// margin's as theirs goes left ([widensLeft]).
class SideLine extends StatefulWidget {
  const SideLine({
    super.key,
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
  State<SideLine> createState() => _SideLineState();
}

class _SideLineState extends State<SideLine> {
  /// Where a drag pressed, across, and how wide [SideLine.width] was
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

  // From the width it stands at, within its bounds there, as a margin's
  // kept wider than its pane lets it stands (L95).
  void _begin(DragStartDetails details) => _start = (
    at: details.localPosition.dx,
    width: widget.within(widget.width.value),
  );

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
  const _Covered({
    required this.covered,
    this.stills = true,
    required this.child,
  });

  final bool covered;

  /// Whether nothing in it moves while it's [covered]: not of one out of sight, which
  /// says that itself ([OutOfSight]).
  final bool stills;
  final Widget child;

  @override
  Widget build(BuildContext context) => TickerMode(
    enabled: !(covered && stills),
    child: FocusGate(
      shut: covered,
      child: ExcludeSemantics(
        excluding: covered,
        child: IgnorePointer(
          ignoring: covered,
          // Nor is a chat's thread under it seen (round 2, rlist 4 and 5).
          child: ThreadCover(covered: covered, inTurn: true, child: child),
        ),
      ),
    ),
  );
}

/// The panel the chat area left, by what it belonged to, as it showed: one
/// on its way out, or a chat's kept out of sight while a project's view
/// shows over the chat (A210).
typedef _LeftPanel = ({Object? owner, SidePanel panel});

/// What stands in the side panel's place (A60): the panel of what the
/// chat area shows, [shown], whether it is [leaving] as it slides out, and,
/// while [switching] runs as the chat area shows another, the one it
/// [left]. Each is known by what it belongs to, so that each keeps all it
/// holds as it goes from one to the other. The one left fades out under
/// the one shown fading in, as the chat area's views do, and takes nothing.
///
/// A panel builds as its own inputs change, never as the window around it
/// builds again (A280): each one in its place, kept, shown or left, stands
/// as the same widgets while what it shows, its edge and its key do, and
/// its place around it as long as it goes, leaves or is kept as it did
/// (A210). Whether it is on its way out, and its page away, reach only what
/// reads them ([_PanelSight]), so a switch that shows one or lets it go
/// builds none of its rows.
class _PanelPlace extends HookWidget {
  const _PanelPlace({
    required this.places,
    required this.switching,
    required this.opening,
    this.kept = const [],
    this.left,
    this.leftAway = false,
    this.leftAt,
    this.shown,
    required this.edge,
    required this.lane,
    required this.keyOf,
    required this.threadsOf,
    required this.barLevel,
  });

  final ChatPlaces places;
  final AnimationController switching;

  /// What the one shown opened by, with its chat's view; null for none.
  final Opening? opening;

  /// The panels kept out of sight: those of the places the window keeps, and one
  /// let go as the switch that lets it go runs.
  final List<_LeftPanel> kept;

  /// The one it left, and whether its page's view is with its keeper: from the frame
  /// that first draws the one that comes, and not while it stands until then (A812).
  final _LeftPanel? left;
  final bool leftAway;

  /// How wide [left] stood, and how far before this place's end its own stood;
  /// null for as wide as the place is, in it.
  final ({double width, double past})? leftAt;

  /// The one shown, its page's view [away] with its keeper while it has the
  /// window for a project's view, as a kept one's is (A210; A353), and nothing
  /// in it seen while the lane or the panel beside it, given the window, has it
  /// [covered].
  final ({
    Object? owner,
    SidePanel panel,
    bool leaving,
    bool away,
    bool covered,
  })?
  shown;

  /// The key of each one's panel that moved in from a chat warm as the
  /// pointer rested on its row (A65), as it stood; null for one that didn't.
  final GlobalKey? Function(Object? owner) keyOf;

  /// Whether it's Threads' lane's place, and the key of the Threads each one
  /// has, which it takes with it from the panel to the lane and back
  /// ([_ThreadsKeys]).
  final bool lane;
  final GlobalKey? Function(Object? owner) threadsOf;

  /// Whether the line on the panel's left shows: not once it has the whole
  /// window.
  final bool edge;

  /// How tall the panel's bars stand beside the chat's state (L99;
  /// [PanelBarLevel]): a panel held as it stood, on its way out or kept,
  /// keeps the level it stood at (A280).
  final double? barLevel;

  @override
  Widget build(BuildContext context) {
    final coming = _useCurved(switching);
    final going = useMemoized(() => ReverseAnimation(coming), [coming]);
    // Each panel in its place, by what it belongs to.
    final placed = useRef(<Object?, _PlacedPanel>{});
    Widget placeOf(
      Object? owner,
      SidePanel panel, {
      required bool goes,
      required bool leaving,
      bool kept = false,
      bool away = false,
      bool covered = false,
    }) {
      final key = keyOf(owner);
      final threads = threadsOf(owner);
      final was = placed.value[owner];
      // A kept one keeps the edge it was kept with, whatever the panel shown
      // over it takes.
      final edge = kept && was != null ? was.edge : this.edge;
      final view = was != null && was.shows(panel, edge, key, threads)
          ? was.view
          : SidePanelView(
              key: key,
              shown: panel,
              owner: owner,
              edge: edge,
              lane: lane,
              threads: threads,
            );
      // Held as it stood, out of sight or on its way out, it keeps its bars
      // as tall as they stood, whatever the chat on show has beside it.
      final holds = goes || leaving || kept;
      final bars = holds && was != null ? was.bars : barLevel;
      if (was != null &&
          identical(view, was.view) &&
          was.bars == bars &&
          was.stands(goes, leaving, kept, away, covered, going, coming)) {
        return was.place;
      }
      // Each in the same widgets, kept out of sight or not, so that a kept
      // one comes back with nothing in it built anew.
      final place = OutOfSight(
        hidden: kept,
        leaving: goes || leaving,
        // Covered, it takes no key already.
        excludesFocus: false,
        airing: panel.givenBy == null ? places.of(owner)?.airing : Airing.none,
        child: FadeTransition(
          opacity: goes ? going : coming,
          // Its own layer, so that it shows as it was last painted.
          child: RepaintBoundary(
            child: _Covered(
              covered: goes,
              stills: !kept,
              child: _PanelSight(
                leaving: goes || leaving || covered,
                away: away,
                child: PanelBarLevel(
                  height: bars,
                  child: Opens(
                    opening: opening,
                    child: InTurn(part: Part.panel, child: view),
                  ),
                ),
              ),
            ),
          ),
        ),
      );
      placed.value[owner] = _PlacedPanel(
        panel: panel,
        edge: edge,
        key: key,
        threads: threads,
        view: view,
        bars: bars,
        goes: goes,
        leaving: leaving,
        kept: kept,
        away: away,
        covered: covered,
        going: going,
        coming: coming,
        place: place,
      );
      return place;
    }

    final left = this.left;
    final shown = this.shown;
    // Each in the same place, so that one that goes from one to the other
    // keeps all it holds.
    Widget stands(
      Object? owner,
      Widget place, [
      ({double width, double past})? at,
    ]) => Positioned(
      key: ValueKey(('panel', owner)),
      top: 0,
      bottom: 0,
      left: at == null ? 0 : null,
      right: at?.past ?? 0,
      width: at?.width,
      child: place,
    );
    final children = [
      for (final each in kept)
        stands(
          each.owner,
          placeOf(
            each.owner,
            each.panel,
            goes: true,
            leaving: true,
            kept: true,
            away: true,
          ),
        ),
      if (left != null)
        stands(
          left.owner,
          placeOf(
            left.owner,
            left.panel,
            goes: true,
            leaving: true,
            away: leftAway,
          ),
          leftAt,
        ),
      if (shown != null)
        stands(
          shown.owner,
          placeOf(
            shown.owner,
            shown.panel,
            goes: false,
            leaving: shown.leaving,
            away: shown.away,
            covered: shown.covered,
          ),
        ),
    ];
    placed.value.removeWhere(
      (owner, _) =>
          kept.every((each) => each.owner != owner) &&
          left?.owner != owner &&
          shown?.owner != owner,
    );
    // One left wider than the one that comes fades out past its start.
    return Stack(
      fit: StackFit.expand,
      clipBehavior: Clip.none,
      children: children,
    );
  }
}

/// A panel in the side panel's place ([_PanelPlace]): its view, built for
/// what it shows, its [edge] and its [key], and its [place] around it, built
/// for how it stands there.
class _PlacedPanel {
  _PlacedPanel({
    required this.panel,
    required this.edge,
    required this.key,
    required this.threads,
    required this.view,
    required this.bars,
    required this.goes,
    required this.leaving,
    required this.kept,
    required this.away,
    required this.covered,
    required this.going,
    required this.coming,
    required this.place,
  });

  final SidePanel panel;
  final bool edge;
  final GlobalKey? key;
  final GlobalKey? threads;
  final Widget view;

  /// How tall its bars stand beside the chat's state ([PanelBarLevel]).
  final double? bars;
  final bool goes;
  final bool leaving;
  final bool kept;
  final bool away;
  final bool covered;
  final Animation<double> going;
  final Animation<double> coming;
  final Widget place;

  /// Whether its view shows [panel] at [edge] by [key] already, its Threads by
  /// [threads].
  bool shows(SidePanel panel, bool edge, GlobalKey? key, GlobalKey? threads) =>
      this.panel.showsAs(panel) &&
      this.edge == edge &&
      this.key == key &&
      this.threads == threads;

  /// Whether its place stands as it does: going, leaving, kept, away and
  /// covered alike, on the same fades.
  bool stands(
    bool goes,
    bool leaving,
    bool kept,
    bool away,
    bool covered,
    Animation<double> going,
    Animation<double> coming,
  ) =>
      this.goes == goes &&
      this.leaving == leaving &&
      this.kept == kept &&
      this.away == away &&
      this.covered == covered &&
      identical(this.going, going) &&
      identical(this.coming, coming);
}

/// How a panel stands in the side panel's place, for what in it reads it
/// alone ([_PanelPlace]): whether it is [leaving], on its way out, kept out
/// of sight or as it slides out closed, so that nothing in it is seen and
/// it takes no keys; and whether its page's view is [away] with the page's
/// own keeper while it is kept out of sight (A210). A panel outside the
/// place, as a warm chat's, stands leaving.
class _PanelSight extends InheritedModel<_Sight> {
  const _PanelSight({
    required this.leaving,
    required this.away,
    required super.child,
  });

  final bool leaving;
  final bool away;

  /// Whether the panel over [context] is on its way out.
  static bool leavingOf(BuildContext context) =>
      InheritedModel.inheritFrom<_PanelSight>(
        context,
        aspect: _Sight.leaving,
      )?.leaving ??
      true;

  /// Whether the page's view of the panel over [context] is away.
  static bool awayOf(BuildContext context) =>
      InheritedModel.inheritFrom<_PanelSight>(
        context,
        aspect: _Sight.away,
      )?.away ??
      false;

  @override
  bool updateShouldNotify(_PanelSight oldWidget) =>
      leaving != oldWidget.leaving || away != oldWidget.away;

  @override
  bool updateShouldNotifyDependent(
    _PanelSight oldWidget,
    Set<_Sight> dependencies,
  ) =>
      (dependencies.contains(_Sight.leaving) && leaving != oldWidget.leaving) ||
      (dependencies.contains(_Sight.away) && away != oldWidget.away);
}

/// What of a panel's standing [_PanelSight] tells.
enum _Sight { leaving, away }

/// [child], content of a panel's kind, on show ([OnShow]) while it is
/// [on], its kind's, and its panel isn't on its way out ([_PanelSight]), once
/// its chat, as it opens, shows ([Opens]): only what reads that builds again
/// as it turns, never [child] (A280).
class _OnShow extends HookWidget {
  const _OnShow({required this.on, required this.child});

  final bool on;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    final shows = useValueListenable(Opens.showsOf(context));
    return OnShow(
      active: on && shows && !_PanelSight.leavingOf(context),
      child: child,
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
/// On a wide window, Threads stands in it in a [lane] of its own beside the
/// panel (threads.md, *A lane on a wide window*): the same, its head acting on
/// the lane alone.
class SidePanelView extends HookConsumerWidget {
  const SidePanelView({
    super.key,
    required this.shown,
    this.owner,
    this.edge = true,
    this.lane = false,
    this.threads,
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

  /// Whether the line on its left shows: not once it has the whole window.
  final bool edge;

  /// Whether it's Threads' lane.
  final bool lane;

  /// The key its Threads is known by, as it goes from the panel to its lane
  /// and back; null for one that does neither.
  final GlobalKey? threads;

  /// How wide the line on its left is, which what it holds lies beside.
  static const edgeWidth = 1.0;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final palette = Palette.of(context);
    final kind = shown.shows;
    final held = shown.held;
    final border = edge
        ? PixelBorder.of(
            context,
            left: BorderSide(color: palette.line, width: edgeWidth),
          )
        : null;
    final line = border?.dimensions.horizontal ?? 0;
    Widget kindOf(PanelKind each) => _KindShows(
      key: ValueKey(each),
      on: kind == each,
      fadesIn: held.length > 1,
      child: _AtRest(
        size: each.size,
        line: line,
        ground: switch (each) {
          PanelKind.threads ||
          PanelKind.terminals ||
          PanelKind.routines ||
          PanelKind.background => palette.surface,
          _ => palette.page,
        },
        child: switch (each) {
          PanelKind.pages => const _PagesShows(),
          PanelKind.decisions => const _DecisionsShows(),
          PanelKind.threads => const _ThreadsShows(),
          PanelKind.code => const _CodeShows(),
          // A chat's terminals of yours (A257): only the one that shows is
          // watched, as you looking at it, and none while the panel slides
          // out or stands in a chat kept warm.
          PanelKind.terminals => const _TerminalsShows(),
          PanelKind.routines => const _RoutinesShows(),
          PanelKind.background => const _BackgroundShows(),
          PanelKind.issue => const _IssueShows(),
          // Over all else the panel holds (A550).
          PanelKind.find => const _FindShows(),
        },
      ),
    );
    return Container(
      decoration: BoxDecoration(color: palette.surface, border: border),
      // Over what it covers, it takes every tap. A chat's Find in it is the
      // chat's own, for Ctrl+F, and Threads is itself in the panel too.
      child: ActsHere(
        within: lane || kind == PanelKind.threads
            ? ActedIn.lane
            : shown.find == null
            ? ActedIn.panel
            : ActedIn.chat,
        child: GestureDetector(
          behavior: HitTestBehavior.opaque,
          // Each kind's content the same widget whatever the panel shows,
          // which takes its own part of it, so that it builds only as that
          // part changes, never as another kind's does or as the kind on show
          // turns (A280).
          child: _PanelShown(
            shown: shown,
            owner: owner,
            threads: threads,
            child: GlancePane(
              under: WindowBody.panelHead,
              shows: _glancedOverProvider(lane),
              holdsTabs: !lane,
              child: Stack(
                fit: StackFit.expand,
                children: [
                  Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      _Covered(
                        covered: kind == PanelKind.issue,
                        child: _PanelHead(
                          shown: shown,
                          owner: owner,
                          lane: lane,
                        ),
                      ),
                      Expanded(
                        child: Stack(
                          fit: StackFit.expand,
                          children: [
                            // Each kind keeps its own fade, whichever came
                            // first, and its own width.
                            for (final each in held)
                              if (each != PanelKind.issue) kindOf(each),
                          ],
                        ),
                      ),
                    ],
                  ),
                  // Over the head too, as its bar is the panel's (A752).
                  if (shown.hasIssue) kindOf(PanelKind.issue),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// What a Glance over the side panel, or over Threads' [lane], stands over
/// ([GlancePane.shows]): whose panel it is and what it shows, a chat's Work or
/// its Files too, and a new site's options, once asked for.
final _glancedOverProvider = Provider.family<Object?, bool>((ref, lane) {
  final panel = ref.watch(sidePanelProvider);
  return (
    owner: ref.watch(panelOwnerProvider),
    place: (lane ? panel.laneShown : panel.besideLane)?.placeShown,
    code: lane ? null : panel.code.shows,
    newSite:
        !lane &&
        ref.watch(liveNewPageProvider.select((asked) => asked != null)),
  );
});

/// [child], one kind's, which cross-fades in as its kind comes to show, and
/// out as the other does, kept as it is meanwhile (motion.md, *Side
/// panel*): hidden, it takes no taps, keys or screen reader, nothing in it
/// moves, and it is off show ([OnShow]).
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
    child: _Covered(
      covered: !widget.on,
      child: _OnShow(on: widget.on, child: widget.child),
    ),
  );
}

/// What Pages shows: what it holds, the page of Ruddr's and its chat's
/// sites ([_HeldShows]), or the chat's list of pages it was picked from or
/// holds in their place, each cross-fading in as the other goes (motion.md,
/// *Side panel*).
class _PagesShows extends ConsumerWidget {
  const _PagesShows();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final motion = Motion.of(context);
    // What its panel belongs to, whose page's view is kept while it's away
    // (L192).
    final _PanelShown(:shown, :owner) = _PanelShown.of(
      context,
      PanelKind.pages,
    );
    final SidePanel(:agentPage, :pagesOf, :webPage) = shown;
    final held =
        agentPage != null || webPage != null || shown.newPageOf != null;
    return AnimatedSwitcher(
      duration: motion.medium,
      switchInCurve: Motion.curve,
      switchOutCurve: Motion.reverseCurve,
      layoutBuilder: (current, previous) =>
          Stack(fit: StackFit.expand, children: [...previous, ?current]),
      child: switch ((held, pagesOf)) {
        (true, _) => KeyedSubtree(
          key: const ValueKey(_HeldShows),
          child: _PageAway(
            child: _HeldShows(shown: shown, owner: owner),
          ),
        ),
        (false, final chat?) => PlaceHere(
          key: ValueKey((ChatPagesList, chat)),
          place: (PlaceKind.pages, chat),
          child: PanelPages(chat: chat, wide: shown.expanded),
        ),
        (false, null) => const SizedBox.shrink(),
      },
    );
  }
}

/// [child], what Pages holds, its page views away with their keepers while
/// its panel is kept out of sight (A210), each pane standing as it was
/// ([PageAway]): the chat's preview shows them meanwhile, and the panel
/// back, its panes take them again, nothing in them built anew (L194;
/// A283). Only it builds as the page goes and comes (A280).
class _PageAway extends StatelessWidget {
  const _PageAway({required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) =>
      PageAway(away: _PanelSight.awayOf(context), child: child);
}

/// What Pages holds, under the panel's head (live.md, *Round 2: the head
/// beside the page*): the page of Ruddr's and its chat's sites, the one on
/// screen cross-fading in over the other as a click on its title or tab
/// brings it, each kept as it is while the other shows ([_KindShows]);
/// another page opened over the page takes its place at once. A new page
/// asked for alone stands where its site will, which takes its place under
/// its options as it opens; a new site's options stand over whichever
/// shows (live.md, *A new page*).
class _HeldShows extends HookConsumerWidget {
  const _HeldShows({required this.shown, required this.owner});

  final SidePanel shown;
  final Object? owner;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final SidePanel(:agentPage, :webPage) = shown;
    final alone = shown.newPageOf != null;
    final siteShows = webPage != null || alone;
    // A site, once shown, stays under the page as it was.
    final siteHeld = useRef(false);
    final fromSite = siteHeld.value;
    if (siteShows) siteHeld.value = true;
    final chat = sitesChatOf(
      shown,
      owner,
      pageChat: agentPage == null
          ? null
          : ref.watch(agentPageProvider(agentPage))?.chat,
    );
    // A new site's options, kept as a new page alone slides out once it
    // closes.
    final asked = ref.watch(liveNewPageProvider);
    final kept = useRef<NewPageAsked?>(null);
    if (asked != null && asked.chat == chat) kept.value = asked;
    final newing = alone || (asked != null && asked.chat == chat);
    return Stack(
      fit: StackFit.expand,
      children: [
        if (agentPage case final page?)
          _KindShows(
            key: const ValueKey(PagePane),
            on: !siteShows,
            fadesIn: fromSite,
            // Each page's own, its face kept as the next takes its place
            // (loading/p4 A).
            child: PlaceHere(
              place: (PlaceKind.page, page),
              child: FacePlace(
                child: switch (pageWaitOf(ref, page)) {
                  // Not known yet for a page: nothing of a file is drawn
                  // (A751).
                  final wait? => WaitsFor(
                    wait: wait,
                    chat: chat,
                    placed: true,
                    builder: (_) => const SizedBox(),
                  ),
                  null => PagePane(
                    key: ValueKey(page),
                    page: page,
                    expanded: shown.expanded,
                    threads: shown.pageThreads,
                    shows: shown.pageShows,
                    goes: shown.pageGoes,
                    spot: shown.spot,
                    owner: owner,
                  ),
                },
              ),
            ),
          ),
        if (siteHeld.value)
          _KindShows(
            key: const ValueKey(WebPagePane),
            on: siteShows,
            fadesIn: agentPage != null,
            child: WebPagePane(
              chat: alone ? shown.newPageOf : shown.webFrom ?? chat,
              alone: alone,
              options: false,
            ),
          ),
        if (newing) NewPageOptions(asked: kept.value ?? NewPageAsked(chat)),
      ],
    );
  }
}

/// What Code shows (A156; review.md, *Round 4*, Where a review opens): a
/// review the server is opening, its agent's face where it will stand,
/// once it has been on its way a while (A132; loading.md); a review, its
/// code drawn natively (A101), never a page, its ‹ back to where it was
/// opened from; or the chat's code, its work, its files or the file a name
/// opened ([ChatCode]); each
/// cross-fading in as the other goes (motion.md, *Side panel*), as Pages'
/// list and its page do.
class _CodeShows extends ConsumerWidget {
  const _CodeShows();

  /// The place a review stands in, PR [pull]'s its own from the click, so
  /// that its review takes it with no motion.
  static Key _reviewKey(int? pull) =>
      ValueKey<Object>(pull == null ? ReviewPane : (ReviewPane, pull));

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final motion = Motion.of(context);
    final _PanelShown(:shown, :owner) = _PanelShown.of(context, PanelKind.code);
    final code = shown.code;
    final reviewing = code.reviewing;
    // A file a name opened shows over all else Code holds (A529).
    final named = code.named.lastOrNull;
    final review = named == null ? code.review : null;
    final pullAsked = pullAskedOf(ref, reviewing);
    return AnimatedSwitcher(
      duration: motion.medium,
      switchInCurve: Motion.curve,
      switchOutCurve: Motion.reverseCurve,
      layoutBuilder: (current, previous) =>
          Stack(fit: StackFit.expand, children: [...previous, ?current]),
      child: switch ((reviewing, review, named?.chat ?? code.of)) {
        // A PR's at the click, by what its row knows, where its review takes
        // its place with nothing moving (design page 138; A662).
        (final asked?, _, _) when pullAsked != null => KeyedSubtree(
          key: _reviewKey(asked.pull),
          child: PlaceHere(
            place: const (PlaceKind.reviewAsked, null),
            child: FacePlace(
              child: PullOpening(
                asked: asked,
                pull: pullAsked,
                expanded: shown.whole,
                onBack: ref.read(sidePanelProvider.notifier).goBack,
                backTip: ref.backTipOf(owner, (PlaceKind.reviewAsked, null)),
              ),
            ),
          ),
        ),
        // A PR's review, which no chat holds, waits with no agent's face
        // (S567).
        (ReviewAsked(:final chat), _, _) => KeyedSubtree(
          key: const ValueKey(#reviewing),
          child: WaitsFor(
            wait: const ViewReading('Reading the review'),
            chat: chat,
            builder: (_) => const SizedBox(),
          ),
        ),
        // Each review's own, its face kept as the next takes its place
        // (loading/p4 A).
        (null, final review?, _) => KeyedSubtree(
          key: _reviewKey(code.pull),
          child: PlaceHere(
            place: (PlaceKind.page, review),
            child: FacePlace(
              child: ScrolledIn(
                view: ScrolledView.reviewCode,
                child: ReviewPane(
                  key: ValueKey(review),
                  page: review,
                  expanded: shown.whole,
                  threads: code.reviewThreads,
                  shows: code.reviewShows,
                  goes: code.reviewGoes,
                  onBack: ref.read(sidePanelProvider.notifier).goBack,
                  backTip: ref.backTipOf(owner, (PlaceKind.page, review)),
                ),
              ),
            ),
          ),
        ),
        (null, null, final chat?) => PlaceHere(
          key: ValueKey((ChatCode, chat)),
          place: named == null
              ? (PlaceKind.code, chat)
              : (PlaceKind.file, named),
          child: ChatCode(
            chat: chat,
            shows: named == null ? code.shows : CodeShows.files,
            named: named,
          ),
        ),
        (null, null, null) => const SizedBox.shrink(),
      },
    );
  }
}

/// The issue the panel holds, beside its chat (A752; github.md, *An issue,
/// opened*): its own view ([IssueView]), whose bar is the panel's head, so it
/// stands over the head's row too. Another issue cross-fades in over it.
class _IssueShows extends ConsumerWidget {
  const _IssueShows();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final motion = Motion.of(context);
    final _PanelShown(:shown, :owner) = _PanelShown.of(
      context,
      PanelKind.issue,
    );
    final held = shown.issue;
    final project = held == null
        ? null
        : ref.watch(
            projectsProvider.select(
              (all) => all.value
                  ?.where((each) => each.id == held.project)
                  .firstOrNull,
            ),
          );
    return ColoredBox(
      color: Palette.of(context).page,
      child: AnimatedSwitcher(
        duration: motion.medium,
        switchInCurve: Motion.curve,
        switchOutCurve: Motion.reverseCurve,
        layoutBuilder: (current, previous) =>
            Stack(fit: StackFit.expand, children: [...previous, ?current]),
        child: held == null || project == null
            ? const SizedBox.shrink()
            : KeyedSubtree(
                key: ValueKey(held.place),
                child: PlaceHere(
                  place: held.place,
                  child: ScrolledIn(
                    view: ScrolledView.other,
                    child: IssueView(
                      project: project,
                      opened: held.opened,
                      held: held,
                      onBack: ref.read(sidePanelProvider.notifier).goBack,
                      panel: (
                        backTo: ref
                            .watch(
                              wayBackProvider((
                                holder: owner,
                                thing: held.place,
                              )),
                            )
                            .from,
                        ends: _panelEnds(
                          ref.read(sidePanelProvider.notifier),
                          whole: shown.whole,
                        ),
                      ),
                    ),
                  ),
                ),
              ),
      ),
    );
  }
}

/// What Decisions shows: its decision, or the chat's list of decisions in
/// its place, each cross-fading in as the other goes (motion.md, *Side
/// panel*), as Pages' list and its page do; the decision's replies and
/// versions seen while it is [showing].
class _DecisionsShows extends StatelessWidget {
  const _DecisionsShows();

  @override
  Widget build(BuildContext context) {
    final motion = Motion.of(context);
    final _PanelShown(:shown, :owner) = _PanelShown.of(
      context,
      PanelKind.decisions,
    );
    return AnimatedSwitcher(
      duration: motion.medium,
      switchInCurve: Motion.curve,
      switchOutCurve: Motion.reverseCurve,
      layoutBuilder: (current, previous) =>
          Stack(fit: StackFit.expand, children: [...previous, ?current]),
      child: switch ((shown.decision, shown.decisionsOf)) {
        (final decision?, _) => KeyedSubtree(
          key: const ValueKey(_DecisionShows),
          child: PlaceHere(
            place: (PlaceKind.decision, decision),
            child: _DecisionShows(
              decision: decision,
              shown: shown,
              owner: owner,
            ),
          ),
        ),
        (null, final chat?) => PlaceHere(
          key: ValueKey((ChatDecisions, chat)),
          place: (PlaceKind.decisions, chat),
          child: PanelDecisions(chat: chat),
        ),
        (null, null) => const SizedBox.shrink(),
      },
    );
  }
}

/// What Decisions shows of [decision]: the decision itself, its history,
/// or one of its versions, as [shown] says, each cross-fading in; its
/// replies and versions seen while it shows the decision itself
/// ([_DecisionSeen]).
class _DecisionShows extends HookConsumerWidget {
  const _DecisionShows({
    required this.decision,
    required this.shown,
    required this.owner,
  });

  final DecisionId decision;
  final SidePanel shown;

  /// What its panel belongs to, whose way back its ‹ says.
  final Object? owner;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final motion = Motion.of(context);
    final SidePanel(:expanded, :page, :version) = shown;
    // The decision the panel passes on to as you answer rises in from
    // below, as another view does (design page 2's round 2; motion.md).
    final rises = ref.watch(
      passedOnProvider.select((passed) => passed?.to == decision),
    );
    final key = ValueKey((decision, expanded, page, version));
    // An @ in its words and its thread names its chat, then its team, first,
    // beside whichever chat it shows.
    final chat = ref.watch(
      decisionsProvider.select(
        (decisions) => decisions.value
            ?.where((each) => each.id == decision)
            .firstOrNull
            ?.chat,
      ),
    );
    final shows = AnimatedSwitcher(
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
        PanelPage.history => MentionsFor(
          key: ValueKey((decision, expanded, page)),
          chat: chat,
          note: true,
          child: ReadSelection(
            chat: chat,
            child: DecisionHistory(
              id: decision,
              expanded: expanded,
              owner: owner,
            ),
          ),
        ),
        PanelPage.decision || PanelPage.version => MentionsFor(
          key: key,
          chat: chat,
          note: true,
          child: ReadSelection(
            chat: chat,
            child: DecisionPane(
              id: decision,
              expanded: expanded,
              version: page == PanelPage.version ? version : null,
              threadOpen: shown.thread,
              seenAtOpen: shown.seenAtOpen,
              owner: owner,
            ),
          ),
        ),
      },
    );
    // Only the decision itself shows its replies and its latest version,
    // and nothing is seen on its way out, nor while Decisions is off show.
    return _OnShow(
      on: page == PanelPage.decision,
      child: DecisionSeen(decision: decision, alone: true, child: shows),
    );
  }
}

/// What Threads shows: the chat's threads ([ChatThreads]).
class _ThreadsShows extends StatelessWidget {
  const _ThreadsShows();

  @override
  Widget build(BuildContext context) {
    final _PanelShown(:shown, :threads) = _PanelShown.of(
      context,
      PanelKind.threads,
    );
    return switch (shown.threadsOf) {
      final chat? => PlaceHere(
        place: (PlaceKind.threads, chat),
        // What a screen reader hears of it goes with it to its lane and back,
        // none of it said by the panel or the lane it stands in: Flutter 3.50
        // takes no node's place that another held (flutter/flutter#193677).
        child: Semantics(
          key: threads,
          container: true,
          child: ChatThreads(chat: chat),
        ),
      ),
      null => const SizedBox.shrink(),
    };
  }
}

/// A chat's terminals of yours in the panel (A257; terminal.md, *A chat's
/// own terminals*), as its part of what the panel shows names their chat.
class _TerminalsShows extends StatelessWidget {
  const _TerminalsShows();

  @override
  Widget build(BuildContext context) {
    final _PanelShown(:shown, :owner) = _PanelShown.of(
      context,
      PanelKind.terminals,
    );
    return switch (shown.terminalsOf) {
      final chat? => PlaceHere(
        place: (PlaceKind.terminals, chat),
        child: TerminalsShows(chat: chat, owner: owner),
      ),
      null => const SizedBox.shrink(),
    };
  }
}

/// A chat's routines in the panel (A477; routines.md, *In its chat*), as
/// its part of what the panel shows names their chat and the one opened.
class _RoutinesShows extends StatelessWidget {
  const _RoutinesShows();

  @override
  Widget build(BuildContext context) {
    final _PanelShown(:shown, :owner) = _PanelShown.of(
      context,
      PanelKind.routines,
    );
    return switch (shown.routines) {
      (:final of, :final name) => PlaceHere(
        place: name == null
            ? (PlaceKind.routines, of)
            : (PlaceKind.routine, name),
        child: RoutinesShows(chat: of, name: name, owner: owner),
      ),
      null => const SizedBox.shrink(),
    };
  }
}

/// What a chat's agent runs beside its turn in the panel (A765), or the one of
/// it you opened (A766), as its part of what the panel shows names them, each
/// cross-fading in as the other goes (motion.md, *Side panel*).
class _BackgroundShows extends StatelessWidget {
  const _BackgroundShows();

  @override
  Widget build(BuildContext context) {
    final motion = Motion.of(context);
    final _PanelShown(:shown, :owner) = _PanelShown.of(
      context,
      PanelKind.background,
    );
    final held = shown.background;
    if (held == null) return const SizedBox.shrink();
    final Place place = held.shown ?? (PlaceKind.background, held.of);
    return AnimatedSwitcher(
      duration: motion.medium,
      switchInCurve: Motion.curve,
      switchOutCurve: Motion.reverseCurve,
      layoutBuilder: (current, previous) =>
          Stack(fit: StackFit.expand, children: [...previous, ?current]),
      child: PlaceHere(
        key: ValueKey(place),
        place: place,
        child: switch (place) {
          (PlaceKind.subagent, final RunOf run) => SubagentRunShows(run: run),
          _ => BackgroundShows(chat: held.of, owner: owner),
        },
      ),
    );
  }
}

/// A chat's Find in the panel (A550), as its part of what the panel shows
/// names its chat.
class _FindShows extends StatelessWidget {
  const _FindShows();

  @override
  Widget build(BuildContext context) =>
      switch (_PanelShown.of(context, PanelKind.find).shown.findShown) {
        final chat? => ChatFindView(chat: chat),
        null => const SizedBox.shrink(),
      };
}

/// What a panel's view shows, [shown], belonging to [owner], for each of
/// its kinds' content to take its own part of ([of]): each builds again
/// only as its own part changes, never as another kind's does, nor as the
/// kind on show turns, which reaches only what reads it ([OnShow]; A280).
class _PanelShown extends InheritedModel<PanelKind> {
  const _PanelShown({
    required this.shown,
    required this.owner,
    required this.threads,
    required super.child,
  });

  final SidePanel shown;
  final Object? owner;

  /// The key its Threads is known by ([SidePanelView.threads]).
  final GlobalKey? threads;

  /// What the panel over [context] shows, [context] building again only as
  /// [kind]'s part of it changes.
  static _PanelShown of(BuildContext context, PanelKind kind) =>
      InheritedModel.inheritFrom<_PanelShown>(context, aspect: kind)!;

  /// What [kind]'s content takes of what the panel shows. Where a page
  /// opens ([SidePanel.spot]) is none of it: a page's pane reads it only as
  /// it's made, and the chat area keeps it in the panel it leaves, which
  /// builds nothing as it comes back (A283).
  Object? _partOf(PanelKind kind) => switch (kind) {
    PanelKind.pages => (
      shown.agentPage,
      shown.webPage,
      shown.webFrom,
      shown.pagesOf,
      shown.pageShows,
      shown.pageGoes,
      shown.pageThreads,
      shown.expanded,
    ),
    PanelKind.decisions => (
      shown.decision,
      shown.decisionsOf,
      shown.page,
      shown.version,
      shown.thread,
      shown.seenAtOpen,
      shown.expanded,
    ),
    PanelKind.threads => (shown.threadsOf, threads),
    PanelKind.code => (shown.code, shown.whole),
    PanelKind.terminals => shown.terminalsOf,
    PanelKind.routines => shown.routines,
    PanelKind.background => shown.background,
    PanelKind.issue => (shown.issue, shown.expanded),
    PanelKind.find => shown.findShown,
  };

  @override
  bool updateShouldNotify(_PanelShown oldWidget) =>
      shown != oldWidget.shown ||
      owner != oldWidget.owner ||
      threads != oldWidget.threads;

  @override
  bool updateShouldNotifyDependent(
    _PanelShown oldWidget,
    Set<PanelKind> kinds,
  ) =>
      owner != oldWidget.owner ||
      kinds.any((kind) => _partOf(kind) != oldWidget._partOf(kind));
}

/// What ends the panel's head: Expand, or Collapse once it's [whole], and ✕;
/// Threads' [lane]'s, which act on the lane alone.
List<Widget> _panelEnds(
  SidePanelNotifier panel, {
  required bool whole,
  bool lane = false,
}) => [
  if (whole)
    IconButtonGhost(
      glyph: Glyphs.collapse,
      label: 'Collapse',
      onPressed: lane ? panel.collapseLane : panel.collapse,
    )
  else
    IconButtonGhost(
      glyph: Glyphs.expand,
      label: 'Expand',
      onPressed: lane ? panel.expandLane : panel.expand,
    ),
  IconButtonGhost(
    glyph: Glyphs.x,
    label: 'Close the panel',
    onPressed: lane ? panel.closeLane : panel.close,
  ),
];

/// The panel's head (app.css's `.panel-h`; design page 14's `.pw-top`): the
/// name of what it holds, Pages or Decisions, crossing to the other's as
/// that comes (navigation.md, *One door per kind*); then where it comes
/// from, its project and chat, Expand or Collapse, and ✕, which closes it,
/// then the window's buttons on a desktop's window, whose bar it is then a
/// row of. While Pages holds the page of Ruddr's or its chat's sites, it is
/// their one row ([LiveHead]; live.md, *Round 2: the head beside the
/// page*), Expand and ✕ at its end.
class _PanelHead extends ConsumerWidget {
  const _PanelHead({
    required this.shown,
    required this.owner,
    required this.lane,
  });

  final SidePanel shown;

  /// Whether it's Threads' lane's, whose Expand and ✕ act on the lane alone.
  final bool lane;

  /// What the panel belongs to, whose sites stand in its head.
  final Object? owner;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final palette = Palette.of(context);
    final motion = Motion.of(context);
    final panel = ref.read(sidePanelProvider.notifier);
    final kind = shown.shows;
    // A PR's review from the click, before its page is known (A662).
    final asked = kind == PanelKind.code ? shown.code.reviewing : null;
    final from = switch ((
      shown.pageShown,
      shown.pagesShown,
      shown.decisionShown,
      shown.decisionsShown,
      shown.threadsShown,
    )) {
      (final page?, _, _, _, _) => ref.watch(_pageFromProvider(page)),
      (_, final chat?, _, _, _) => ref.watch(_chatFromProvider(chat)),
      (_, _, final decision?, _, _) => ref.watch(_fromProvider(decision)),
      (_, _, _, final chat?, _) => ref.watch(_chatFromProvider(chat)),
      (_, _, _, _, final chat?) => ref.watch(_chatFromProvider(chat)),
      _ when pullAskedOf(ref, asked) != null => ref.watch(
        _pullsFromProvider(asked!.project!),
      ),
      _ => switch ((
        shown.reviewPageShown,
        shown.codeShown ?? shown.reviewShown,
      )) {
        (final review?, _) => ref.watch(_pageFromProvider(review)),
        (_, final chat?) => ref.watch(_chatFromProvider(chat)),
        _ => switch (shown.routinesShown ?? shown.findShown) {
          final chat? => ref.watch(_chatFromProvider(chat)),
          null => '',
        },
      },
    };
    // A routine opened names the head, ‹ before it back to where it was
    // opened from, the chat's list or its line in the chat (design page
    // 117's `#chat-open`); none before a chat's only one, which its door
    // opens on.
    final routine = kind == PanelKind.routines ? shown.routines?.name : null;
    final Place? routineShown = routine == null
        ? null
        : (PlaceKind.routine, routine);
    final routineBack =
        routineShown != null &&
        switch (ref.watch(
          trailProvider.select((trail) => trail[owner]?[routineShown]?.from),
        )) {
          null => false,
          (PlaceKind.routines, final ChatId chat) => ref.watch(
            chatRoutinesProvider(
              chat,
            ).select((listed) => listsRoutines(listed.value)),
          ),
          _ => true,
        };
    // So does what you opened of what a chat's agent runs, ‹ always before it,
    // and what it is after it in place of where it's from (A766).
    final run = shown.runShown;
    final ends = _panelEnds(panel, whole: shown.whole, lane: lane);
    final alone = kind == PanelKind.pages && shown.newPageOf != null;
    final page = shown.agentPage;
    final live =
        kind == PanelKind.pages &&
        (page != null || shown.webPage != null || alone);
    // A chat's terminals have their tabs for a head (A257; design page 38's
    // `.tside .thead`).
    final terminals = shown.terminalsShown;
    // The chat whose threads' list shows, not a thread given the whole
    // panel, whose bar is its own.
    final threadsListed = switch (shown.threadShows) {
      ThreadFocus(panel: true) => null,
      _ => shown.threadsShown,
    };
    final decoration = BoxDecoration(
      color: palette.surface,
      border: PixelBorder.of(context, bottom: BorderSide(color: palette.line)),
    );
    // What stands beside the name: where it's from, or what it is.
    final beside = TextStyle(fontSize: 12, color: palette.ink3);
    // One row, whatever the chat's head beside it takes, in two rows too:
    // the panel is a column on its own ground, whose head reads as its own,
    // and what it holds starts right under it (A344).
    return WindowDrag(
      child: Container(
        height: WindowBody.panelHead,
        decoration: decoration,
        child: PanelRow(
          // The page's or a site's head and the row naming what the panel
          // holds cross-fade as one gives way to the other, as what they
          // head does (`_PagesShows`).
          child: AnimatedSwitcher(
            duration: motion.medium,
            switchInCurve: Motion.curve,
            switchOutCurve: Motion.reverseCurve,
            layoutBuilder: (current, previous) =>
                Stack(fit: StackFit.expand, children: [...previous, ?current]),
            child: Padding(
              key: ValueKey(switch (kind) {
                PanelKind.terminals when terminals != null => kind,
                PanelKind.issue => kind,
                _ => live,
              }),
              padding: EdgeInsets.fromLTRB(
                live || terminals != null ? 6 : 10,
                0,
                8,
                0,
              ),
              child: terminals != null
                  ? TerminalTabs(chat: terminals, trailing: ends)
                  // An issue's own bar stands over it.
                  : kind == PanelKind.issue
                  ? const SizedBox.shrink()
                  : live
                  ? LiveHead(
                      chat: alone
                          ? shown.newPageOf
                          : sitesChatOf(
                              shown,
                              owner,
                              pageChat: page == null
                                  ? null
                                  : ref.watch(agentPageProvider(page))?.chat,
                            ),
                      page: page,
                      siteShows: shown.webShown != null,
                      owner: owner,
                      expanded: shown.expanded,
                      alone: alone,
                      // Alone, Expand or Collapse moves the panel with the
                      // field still open, which a click anywhere else
                      // closes, giving the panel back.
                      trailing: alone
                          ? [
                              TapRegion(
                                groupId: newPageGroup,
                                child: ends.first,
                              ),
                              ends.last,
                            ]
                          : ends,
                    )
                  : CutRow(
                      spacing: 8,
                      children: [
                        // The name before where it's from, in what the panel's
                        // buttons leave: a long one, as an agent gives its
                        // routine, is cut there, and never moves them.
                        Expanded(
                          child: WidthBuilder(
                            builder: (context, room) => Row(
                              spacing: 8,
                              children: [
                                ConstrainedBox(
                                  constraints: BoxConstraints(
                                    maxWidth: math.max(0, room - 8),
                                  ),
                                  child: AnimatedSwitcher(
                                    duration: motion.medium,
                                    switchInCurve: Motion.curve,
                                    switchOutCurve: Motion.reverseCurve,
                                    layoutBuilder: (current, previous) => Stack(
                                      alignment:
                                          AlignmentDirectional.centerStart,
                                      children: [...previous, ?current],
                                    ),
                                    child: Row(
                                      key: ValueKey((kind, routine, run)),
                                      mainAxisSize: MainAxisSize.min,
                                      spacing: 4,
                                      children: [
                                        if (run ??
                                                (routineBack
                                                    ? routineShown
                                                    : null)
                                            case final opened?)
                                          IconButtonGhost(
                                            glyph: Glyphs.back,
                                            label: ref.backTipOf(owner, opened),
                                            onPressed: panel.up,
                                          ),
                                        Flexible(
                                          child: RunHead(
                                            run: run,
                                            child: RunTitle(
                                              run: run,
                                              builder: (words) => Text(
                                                words ?? routine ?? kind.label,
                                                maxLines: 1,
                                                softWrap: false,
                                                overflow: TextOverflow.ellipsis,
                                                style: TextStyle(
                                                  fontSize: FontSizes.m,
                                                  fontWeight: FontWeight.w600,
                                                  color: palette.ink,
                                                ),
                                              ),
                                            ),
                                          ),
                                        ),
                                      ],
                                    ),
                                  ),
                                ),
                                Expanded(
                                  child: run != null
                                      ? RunDetail(run: run, style: beside)
                                      : Text(
                                          from,
                                          maxLines: 1,
                                          overflow: TextOverflow.ellipsis,
                                          textAlign: TextAlign.end,
                                          style: beside,
                                        ),
                                ),
                              ],
                            ),
                          ),
                        ),
                        Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            // + and the style button, while the chat's pages
                            // show (design page 15; live.md, *A new page*), and
                            // + while its threads' list does (navigation.md,
                            // *Doors, menus and keys*, rule 3), coming and going
                            // with them, their room opening and closing as they
                            // do.
                            GlideSize(
                              alignment: Alignment.centerRight,
                              child: AnimatedSwitcher(
                                duration: motion.medium,
                                switchInCurve: Motion.curve,
                                switchOutCurve: Motion.reverseCurve,
                                layoutBuilder: (current, previous) => Stack(
                                  alignment: Alignment.centerRight,
                                  clipBehavior: Clip.none,
                                  children: [
                                    for (final leaving in previous)
                                      Positioned(right: 0, child: leaving),
                                    ?current,
                                  ],
                                ),
                                child: switch ((
                                  shown.pagesShown,
                                  threadsListed,
                                )) {
                                  (final chat?, _) => Padding(
                                    key: const ValueKey(PanelKind.pages),
                                    padding: const EdgeInsets.only(right: 8),
                                    child: Row(
                                      mainAxisSize: MainAxisSize.min,
                                      spacing: 8,
                                      children: [
                                        NewPageButton(chat: chat),
                                        const PagesStyleButton(),
                                      ],
                                    ),
                                  ),
                                  (_, final chat?) => Padding(
                                    key: const ValueKey(PanelKind.threads),
                                    padding: const EdgeInsets.only(right: 8),
                                    child: NewThreadButton(chat: chat),
                                  ),
                                  _ => const SizedBox.shrink(
                                    key: ValueKey(false),
                                  ),
                                },
                              ),
                            ),
                            ends.first,
                          ],
                        ),
                        ends.last,
                      ],
                    ),
            ),
          ),
        ),
      ),
    );
  }
}

/// Where decision [id] comes from, as the panel's head says it: its
/// project and the chat that lists its agent's, as `kestrel · Design pages`.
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
  return [
    if (chat.project.isNotEmpty) chat.project,
    listedChatOf(chat, chats).name,
  ].join(' · ');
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
  return [
    if (chat.project.isNotEmpty) chat.project,
    listedChatOf(chat, chats).name,
  ].join(' · ');
});

/// Project [project]'s PRs, as the panel's head says where a review opened
/// from its row comes from.
final _pullsFromProvider = Provider.autoDispose.family<String, ProjectId>((
  ref,
  project,
) {
  final name = ref.watch(
    projectsProvider.select(
      (all) => all.value?.where((each) => each.id == project).firstOrNull?.name,
    ),
  );
  return name == null ? 'PRs' : '$name · PRs';
});

/// Where page [id] comes from, as the panel's head says it: its project
/// and the chat that lists its agent's.
final _pageFromProvider = Provider.autoDispose.family<String, PageId>((
  ref,
  id,
) {
  final page = ref.watch(agentPageProvider(id));
  // A PR's review no chat holds yet, opened from its row, names the
  // project's PRs where its chat's name stands once an agent holds it
  // (github.md, *A click anywhere on a row opens its review*; A392).
  if (page case AgentPage(chat: null, :final project)) {
    return ref.watch(_pullsFromProvider(project));
  }
  final chats = ref.watch(chatsProvider).value ?? const <Chat>[];
  final chat = chats.where((chat) => chat.id == page?.chat).firstOrNull;
  if (chat == null) return '';
  return [
    if (chat.project.isNotEmpty) chat.project,
    listedChatOf(chat, chats).name,
  ].join(' · ');
});
