import 'dart:async';
import 'dart:math' as math;
import 'dart:ui' show lerpDouble;

import 'package:flutter/foundation.dart' show ValueListenable;
import 'package:flutter/widgets.dart';
import 'package:flutter_hooks/flutter_hooks.dart';
import 'package:hooks_riverpod/hooks_riverpod.dart';

import '../backend/backend.dart';
import '../model/chat.dart';
import '../model/decision.dart';
import '../model/page.dart';
import '../theme/motion.dart';
import '../theme/palette.dart';
import '../widgets/buttons.dart';
import '../widgets/chips.dart';
import '../widgets/glyph.dart';
import '../widgets/least_height.dart';
import '../widgets/whole_pixels.dart';
import '../widgets/zoom.dart';
import 'chat_area.dart';
import 'decision_history.dart';
import 'decision_seen.dart';
import 'decision_view.dart';
import 'decisions_state.dart';
import 'page_pane.dart';
import 'pages_state.dart';
import 'rail.dart';
import 'reopen.dart';
import 'team.dart';
import 'window_bar.dart';
import 'window_frame.dart';

/// How tall the rail stays at the least: its header, and Needs you's heading
/// and line in the half of the rest that Needs you takes at most.
const _railLeast = 120.0;

/// The window's body (shell.md, *One side panel*): the rail, the chat area
/// and the side panel, which shows a decision or a page. The panel slides in from the
/// right as the chat narrows, and out as it closes; under [besideFrom] wide
/// it takes the chat's place instead, the rail kept (decisions-app.md,
/// A36's answer 4). Expand grows it from its place to the whole body, and
/// Collapse returns it (motion.md, *Side panel*). What it covers keeps its
/// state, and takes no taps, keys or animations.
///
/// On a desktop's window its top rows are the window's bar: the rail's top
/// row, and the chat's header row, or the panel's once it is open, which
/// end in the window's buttons, with Reopen before them once another build
/// is installed. The buttons keep their place at the top right as views
/// come and go and the panel slides in under them ([WindowCorner]).
///
/// The panel moves in layout alone, so nothing builds again as it moves
/// but the room the buttons keep at the end of the chat's header row as
/// the panel's edge comes to them ([WindowRow]). The rail and the
/// chat sit in no [LayoutBuilder]: one puts off what builds under it to a
/// frame callback of its own, which reads as an animation running where
/// nothing moves.
class WindowBody extends HookConsumerWidget {
  const WindowBody({super.key});

  /// How wide the panel is beside the chat (app.css's `.side`).
  static const panelWidth = 472.0;

  /// How wide the window is at the least, between Android's bars, for the
  /// panel to sit beside the chat: the rail, the panel, and as much again
  /// for the chat, as the page draws them. In the window's own pixels, under
  /// the desktop's zoom too, so that a window as wide as a drawing keeps the
  /// panel beside the chat.
  static const besideFrom = 1216.0;

  /// Whether [context]'s window is [besideFrom] wide or wider, so that the
  /// panel sits beside the chat rather than in its place. It reads the same
  /// anywhere under the app's zoom, over the shell as in it.
  static bool besideIn(BuildContext context) {
    // The shell sets the body between Android's bars (BetweenBars), and
    // leaves what the widgets under it know of the screen as it was.
    final room =
        MediaQuery.sizeOf(context).width -
        MediaQuery.paddingOf(context).horizontal;
    return room * Zoom.factorOf(context) >= besideFrom;
  }

  /// How tall the panel's head is (app.css's `.panel-h`).
  static const panelHead = 40.0;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final panel = ref.watch(sidePanelProvider);
    final frame = ref.watch(windowFrameProvider);
    final motion = Motion.of(context);
    final showing = panel.open;
    // What it shows, kept whole as it slides out once closed: the last of
    // it that showed, its decision, page, version, layout and thread, the
    // agent's page and its column, and what you had seen of it, so that
    // nothing of it changes on its way.
    final last = useRef(panel);
    if (showing) last.value = panel;
    final shown = last.value;
    final opening = useAnimationController(
      duration: motion.long,
      initialValue: showing ? 1 : 0,
    );
    final expanding = useAnimationController(
      duration: motion.long,
      initialValue: shown.expanded ? 1 : 0,
    );
    opening.duration = motion.long;
    expanding.duration = motion.long;
    useEffect(() {
      showing ? opening.forward() : opening.reverse();
      return null;
    }, [showing]);
    // Closed, it keeps its layout as it slides out.
    useEffect(() {
      if (!showing) return null;
      shown.expanded ? expanding.forward() : expanding.reverse();
      return null;
    }, [shown.expanded, showing]);
    // Once it is out, it is docked again for the next one it shows.
    useEffect(() {
      void out(AnimationStatus status) {
        if (status.isDismissed) expanding.value = 0;
      }

      opening.addStatusListener(out);
      return () => opening.removeStatusListener(out);
    }, [opening, expanding]);
    final open = _useCurved(opening);
    final expanded = _useCurved(expanding);
    final opened = _useStatus(opening);
    final whole = _useStatus(expanding).isCompleted;
    final beside = besideIn(context);
    final panelShows = shown.open && !opened.isDismissed;
    final ratio = MediaQuery.devicePixelRatioOf(context);
    final overhang = useValueNotifier(0.0);
    final wholeWidth = useValueNotifier(0.0);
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
      clipBehavior: panelShows ? Clip.hardEdge : Clip.none,
      child: CustomMultiChildLayout(
        delegate: _BodyLayout(
          open: open,
          expanded: expanded,
          beside: beside,
          ratio: ratio,
          overhang: overhang,
          wholeWidth: wholeWidth,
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
          if (panelShows)
            LayoutId(
              id: _Part.panel,
              child: PanelWhole(
                width: wholeWidth,
                child: SidePanelView(
                  shown: shown,
                  leaving: !showing,
                  edge: !whole,
                ),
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
      panelWidth: onWholePixels(WindowBody.panelWidth, ratio),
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

/// The body's parts, as [_BodyLayout] places them.
enum _Part { rail, chat, panel, buttons }

/// Where the rail, the chat and the panel stand as the panel opens [open]
/// and grows [expanded] of the way: the rail at the left, as tall as the
/// body; the chat beside it, narrowed by what the panel takes when it sits
/// [beside] the chat; and the panel at the right, or over the chat's place,
/// growing to the whole body, its end [overhang] past the body's as it
/// slides. Docked beside the chat, it starts on a whole pixel of a screen
/// that draws [ratio] pixels a point, as the chat does. The window's
/// corner stands at the top right, over the chat's header row, and over the
/// panel's once it is open: the window's buttons at their own size, and
/// Reopen before them once another build is installed.
class _BodyLayout extends MultiChildLayoutDelegate {
  _BodyLayout({
    required this.open,
    required this.expanded,
    required this.beside,
    required this.ratio,
    required this.overhang,
    required this.wholeWidth,
  }) : super(relayout: Listenable.merge([open, expanded]));

  final Animation<double> open;
  final Animation<double> expanded;
  final bool beside;

  /// The screen's pixels a point.
  final double ratio;

  final ValueNotifier<double> overhang;

  /// How wide the panel is once it has the whole body: the body's width.
  final ValueNotifier<double> wholeWidth;

  @override
  void performLayout(Size size) {
    // Read as the panel lays out, below.
    wholeWidth.value = size.width;
    final rail = layoutChild(
      _Part.rail,
      BoxConstraints.tightFor(height: size.height),
    ).width;
    final chat = size.width - rail;
    final panelWidth = onWholePixels(WindowBody.panelWidth, ratio);
    final taken = beside ? panelWidth * open.value : 0.0;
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
        BoxConstraints(
          maxWidth: size.width,
          maxHeight: lerpDouble(
            ChatArea.header,
            WindowBody.panelHead,
            open.value,
          )!,
        ),
      );
      positionChild(_Part.buttons, Offset(size.width - buttons.width, 0));
    }
    if (!hasChild(_Part.panel)) {
      overhang.value = 0;
      return;
    }
    final docked = beside
        ? Rect.fromLTWH(size.width - taken, 0, panelWidth, size.height)
        : Rect.fromLTWH(
            rail + chat * (1 - open.value),
            0,
            math.max(0, chat),
            size.height,
          );
    // Over the whole window, it slides in and out whole.
    final whole = Offset(size.width * (1 - open.value), 0) & size;
    final at = Rect.lerp(docked, whole, expanded.value)!;
    // Only what the panel's head draws hears it, as it paints.
    overhang.value = math.max(0, at.right - size.width);
    layoutChild(_Part.panel, BoxConstraints.tight(at.size));
    positionChild(_Part.panel, at.topLeft);
  }

  @override
  bool shouldRelayout(_BodyLayout oldDelegate) =>
      oldDelegate.open != open ||
      oldDelegate.expanded != expanded ||
      oldDelegate.beside != beside ||
      oldDelegate.ratio != ratio ||
      oldDelegate.overhang != overhang ||
      oldDelegate.wholeWidth != wholeWidth;
}

/// How wide the side panel is once it has the whole window: the window
/// body's [width], as the body lays out, before the panel does. What the
/// panel lays out at its resting size from the start of its motion reads it
/// as it lays out (L45: the agent's page, laid out once as the panel grows,
/// not at each of its widths).
class PanelWhole extends InheritedWidget {
  const PanelWhole({super.key, required this.width, required super.child});

  final ValueListenable<double> width;

  /// The panel's whole width over [context], as its body last laid out, if
  /// it is in a window's body.
  static double? widthOf(BuildContext context) =>
      context.getInheritedWidgetOfExactType<PanelWhole>()?.width.value;

  @override
  bool updateShouldNotify(PanelWhole oldWidget) => width != oldWidget.width;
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
        child: IgnorePointer(ignoring: covered, child: child),
      ),
    ),
  );
}

/// The side panel (app.css's `.side`): its head, with its tabs, where what
/// it shows comes from, Expand or Collapse, and ✕, over what its tab shows:
/// a decision, its history, or one of its versions, in Decisions; a page its
/// agent draws, in Artifacts. On the surface, set off by a line on its left
/// while it is docked. Another tab, another decision, the other layout, the
/// history, a version and back each cross-fade in (motion.md, *Side panel*;
/// decisions-app.md, A38's answer 9). A page stays as it was while the
/// other tab shows, until the panel closes.
/// While it shows a decision, a reply you hadn't seen there is seen, as it
/// comes too, and so is each version it shows you newer than the newest you
/// had seen (decisions-app.md, A37's answers): not while its history or an
/// older version shows in its place, which leave what a patch changed
/// marked for when the decision shows again, nor as it slides out once
/// closed, showing what it showed.
class SidePanelView extends HookConsumerWidget {
  const SidePanelView({
    super.key,
    required this.shown,
    this.leaving = false,
    this.edge = true,
  });

  /// What it shows, whole: its decision, which it has, what of it shows,
  /// whether it has the whole window, with the options side by side, and
  /// its thread's column there, and the newest version you had seen as it
  /// opened; its page, and what the page's column shows; and which tab
  /// shows.
  final SidePanel shown;

  /// Whether it is sliding out, closed, as it was.
  final bool leaving;

  /// Whether the line on its left shows: not once it has the whole window.
  final bool edge;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final palette = Palette.of(context);
    final tab = shown.shows;
    final agentPage = shown.agentPage;
    final decision = shown.decision;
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
                  // Each tab keeps its own fade, whichever came first.
                  if (agentPage != null)
                    _TabShows(
                      key: const ValueKey(PanelTab.artifacts),
                      on: tab == PanelTab.artifacts,
                      fadesIn: decision != null,
                      child: PagePane(
                        key: ValueKey(agentPage),
                        page: agentPage,
                        expanded: shown.expanded,
                        shows: shown.pageShows,
                        goes: shown.pageGoes,
                        active: !leaving && tab == PanelTab.artifacts,
                      ),
                    ),
                  if (decision != null)
                    _TabShows(
                      key: const ValueKey(PanelTab.decisions),
                      on: tab == PanelTab.decisions,
                      fadesIn: agentPage != null,
                      child: _DecisionShows(
                        decision: decision,
                        shown: shown,
                        showing: !leaving && tab == PanelTab.decisions,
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

/// [child], one tab's, which cross-fades in as its tab comes to show, and
/// out as the other does, kept as it is meanwhile (motion.md, *Side
/// panel*): hidden, it takes no taps, keys or screen reader, and nothing in
/// it moves.
class _TabShows extends StatefulWidget {
  const _TabShows({
    super.key,
    required this.on,
    required this.fadesIn,
    required this.child,
  });

  final bool on;

  /// Whether it fades in as it first comes, over the other tab's, rather
  /// than coming whole with the panel.
  final bool fadesIn;

  final Widget child;

  @override
  State<_TabShows> createState() => _TabShowsState();
}

class _TabShowsState extends State<_TabShows>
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
  void didUpdateWidget(_TabShows oldWidget) {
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

/// What the Decisions tab shows of [decision]: the decision itself, its
/// history, or one of its versions, as [shown] says, each cross-fading in;
/// its replies and versions seen while it is [showing] the decision itself.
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
    return AnimatedSwitcher(
      duration: motion.medium,
      switchInCurve: Motion.curve,
      switchOutCurve: Motion.reverseCurve,
      layoutBuilder: (current, previous) =>
          Stack(fit: StackFit.expand, children: [...previous, ?current]),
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

/// The panel's head (app.css's `.panel-h`): its tabs, Artifacts while it
/// holds a page and Decisions while it holds a decision, App to come; then
/// where what its tab shows comes from, its project and chat, Expand or
/// Collapse, and ✕, which closes it, then the window's buttons on a
/// desktop's window, whose bar it is then a row of.
class _PanelHead extends ConsumerWidget {
  const _PanelHead({required this.shown});

  final SidePanel shown;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final palette = Palette.of(context);
    final panel = ref.read(sidePanelProvider.notifier);
    final tab = shown.shows;
    final from = switch ((shown.pageShown, shown.decisionShown)) {
      (final page?, _) => ref.watch(_pageFromProvider(page)),
      (_, final decision?) => ref.watch(_fromProvider(decision)),
      _ => '',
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
                Tabs(
                  values: [
                    if (shown.agentPage != null) PanelTab.artifacts,
                    if (shown.decision != null) PanelTab.decisions,
                  ],
                  chosen: tab,
                  labelOf: (tab) => switch (tab) {
                    PanelTab.artifacts => 'Artifacts',
                    PanelTab.decisions => 'Decisions',
                  },
                  onChosen: panel.choose,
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
