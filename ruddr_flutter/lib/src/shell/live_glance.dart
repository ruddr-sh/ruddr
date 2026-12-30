import 'dart:async';
import 'dart:ui' show lerpDouble;

import 'package:flutter/scheduler.dart' show Ticker, TickerCallback;
import 'package:flutter/widgets.dart';
import 'package:hooks_riverpod/hooks_riverpod.dart';

import '../model/chat.dart';
import '../theme/motion.dart';
import '../theme/palette.dart';
import '../theme/tokens.dart';
import '../widgets/buttons.dart';
import '../widgets/escape_order.dart';
import '../widgets/glance.dart';
import '../widgets/glyph.dart';
import '../widgets/hover_rest.dart';
import 'live_pages.dart';
import 'page_web.dart' show SiteKey;
import 'web_page_pane.dart' show LiveSiteView, SiteIcon, glanceKey;

// A Glance (live.md, *Round 2: the head beside the page*; web-nav/p3 A;
// design page 50's `.gl`, rule 11): a link Shift+clicked in a site opens
// over the panel, the page under it dimmed, its bar a thin edge until the
// pointer rests on it.

/// The Glance over [chat]'s panel's body, while one is open there
/// ([liveGlanceProvider]), asked from a site or, as [over] says, from a page of
/// Ruddr's it shows (A727): the page under it dimmed, and the link's page in
/// a box over it, grown from where it was asked and folding back there as
/// ✕, Escape or a click outside close it, at Motion.medium. Its bar is a
/// thin edge, its base following the box's corners, until the pointer rests
/// on it; then it opens to the page's title, its site, Open as a tab and ✕
/// at Motion.short. Open as a tab widens it to the panel, its page as it
/// is, before its tab takes it.
class LiveGlanceOver extends ConsumerStatefulWidget {
  const LiveGlanceOver({
    super.key,
    required this.chat,
    this.over = GlanceOver.site,
  });

  final ChatId? chat;

  /// What the one it shows stands over: a site, in the site's own pane; a page
  /// of Ruddr's, and over the site it opens as a tab too; or Files.
  final GlanceOver over;

  /// How far the box stands in from the panel's body's sides, and from its
  /// top and foot (page 50's `.gl`).
  static const inset = EdgeInsets.symmetric(horizontal: 44, vertical: 22);

  /// Its bar's heights: the edge's, and once rested on, the bar's.
  static const edge = 8.0;
  static const bar = 32.0;

  /// What it is, to a screen reader.
  static const label = 'A Glance';

  static const closeLabel = 'Close the Glance';
  static const tabLabel = 'Open as a tab';

  @override
  ConsumerState<LiveGlanceOver> createState() => _LiveGlanceOverState();
}

class _LiveGlanceOverState extends ConsumerState<LiveGlanceOver>
    with TickerProviderStateMixin {
  late final LivePagesNotifier _live;

  /// How far it has grown from where it was asked.
  late final _grows = AnimationController(vsync: const _LeavesCovered());
  late final _grown = Motion.curved(_grows);

  /// How far it has widened to the panel, as it opens as a tab.
  late final _widens = AnimationController(vsync: const _LeavesCovered());
  late final _wide = Motion.curved(_widens);

  /// How far its bar has opened from its edge, which it does once the
  /// pointer rests on it, by the one rule of what a hover opens, and folds
  /// back as it leaves ([HoverRest]; A259).
  late final _rests = AnimationController(vsync: this);
  late final _rested = Motion.curved(_rests);
  late final _barRest = HoverRest<Object>(
    onRest: (_) => unawaited(_rests.forward()),
    onLeave: () => unawaited(_rests.reverse()),
  );

  /// The Glance it shows, kept as it leaves.
  LiveGlance? _glance;

  /// Where it was asked, in the body; null for where it wasn't told.
  Offset? _from;

  /// Its place in [EscapeOrder] while it's open; null for none.
  VoidCallback? _leaveEscapes;

  /// The window's keys, pressed in its own view.
  late final StreamSubscription<(int, SiteKey)> _keys;

  final _stage = GlobalKey();

  @override
  void initState() {
    super.initState();
    _live = ref.read(livePagesProvider.notifier);
    _keys = _live.keys.listen((pressed) {
      final (id, key) = pressed;
      if (mounted && id == _glance?.id) glanceKey(ref, key);
    });
    ref.listenManual(liveGlanceProvider, (_, next) => _follow(next));
  }

  var _started = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final motion = Motion.of(context);
    _grows.duration = motion.medium;
    _widens.duration = motion.medium;
    _rests.duration = motion.short;
    if (!_started) {
      _started = true;
      _follow(ref.read(liveGlanceProvider), building: true);
    }
  }

  /// Follows the Glance open, [next]: it grows in as one opens here, folds
  /// away or widens as it leaves, and goes once it has.
  void _follow(LiveGlance? next, {bool building = false}) {
    final glance =
        next != null && next.chat == widget.chat && next.stands == widget.over
        ? next
        : null;
    final was = _glance;
    void put(void Function() change) =>
        building || !mounted ? change() : setState(change);
    if (glance == null) {
      if (was == null) return;
      _leaveEscapes?.call();
      _leaveEscapes = null;
      _live.glanceShows(shows: false);
      put(() => _glance = null);
      return;
    }
    if (was?.id != glance.id) {
      if (was == null) _live.glanceShows(shows: true);
      _from = _placeOf(glance);
      _grows.value = 0;
      _widens.value = 0;
      _rests.value = 0;
      unawaited(_grows.forward());
      _leaveEscapes?.call();
      _leaveEscapes = EscapeOrder.join(_escape);
    }
    put(() => _glance = glance);
    if (glance.leaves == was?.leaves && was?.id == glance.id) return;
    final TickerFuture? left = switch (glance.leaves) {
      null => null,
      GlanceLeaves.closes => _grows.reverse(),
      GlanceLeaves.asTab => _widens.forward(),
    };
    if (left == null) return;
    _leaveEscapes?.call();
    _leaveEscapes = null;
    unawaited(
      left.then((_) {
        if (mounted && _glance?.id == glance.id) _live.glanceLeft();
      }),
    );
  }

  /// Where [glance] was asked in its stage, laid out as the body it stands
  /// over is, for it to grow from there; null for where it wasn't told.
  Offset? _placeOf(LiveGlance glance) {
    final stage = _stage.currentContext?.findRenderObject();
    if (glance.at case final at? when stage is RenderBox && stage.hasSize) {
      return stage.globalToLocal(at);
    }
    return null;
  }

  bool _escape() {
    if (_glance?.leaves != null) return false;
    _live.closeGlance();
    return true;
  }

  @override
  void dispose() {
    unawaited(_keys.cancel());
    _leaveEscapes?.call();
    if (_glance case final glance?) {
      _live.glanceShows(shows: false);
      // Gone as it left: it ends now, past the window's build.
      if (glance.leaves != null) {
        unawaited(Future(_live.glanceLeft));
      } else if (widget.over == GlanceOver.files) {
        // Nothing else tells it that the Files it stood over went.
        scheduleMicrotask(_live.closeGlance);
      }
    }
    _grown.dispose();
    _grows.dispose();
    _wide.dispose();
    _widens.dispose();
    _barRest.dispose();
    _rested.dispose();
    _rests.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final glance = _glance;
    final life = glance == null ? null : _live.glanceLife;
    if (glance == null || life == null) {
      return SizedBox.expand(key: _stage);
    }
    final leaving = glance.leaves != null;
    // Folding away, it lets the page under it have the pointer at once;
    // widening as a tab, its page, on screen already, keeps it, and the
    // dimmed page under it, going, takes none.
    final closing = glance.leaves == GlanceLeaves.closes;
    return AnimatedBuilder(
      key: _stage,
      animation: Listenable.merge([_grown, _wide, _rested]),
      builder: (context, _) => LayoutBuilder(
        builder: (context, room) {
          final whole = Offset.zero & room.biggest;
          final inset = LiveGlanceOver.inset.deflateRect(whole);
          final box = Rect.lerp(inset, whole, _wide.value)!;
          final from = _from ?? box.center;
          final grown = _grown.value;
          final bar = lerpDouble(
            LiveGlanceOver.edge,
            LiveGlanceOver.bar,
            _rested.value,
          )!;
          // Widening, the edge goes as the view takes the whole panel.
          final top = bar * (1 - _wide.value);
          final radius = Radii.float * (1 - _wide.value);
          return GlanceFrame(
            rect: box,
            grown: grown,
            // Widening, the dim goes as the view takes the whole panel.
            shown: 1 - _wide.value,
            from: from,
            closing: closing,
            leaving: leaving,
            onClose: _live.closeGlance,
            label: LiveGlanceOver.label,
            child: GlanceBox(
              radius: radius,
              child: Stack(
                children: [
                  // The page, as tall as the edge leaves it,
                  // gliding down under the bar as it opens.
                  Positioned(
                    left: 0,
                    right: 0,
                    top: top,
                    height:
                        box.height - LiveGlanceOver.edge * (1 - _wide.value),
                    child: LiveSiteView(
                      life: life,
                      url: glance.url,
                      chat: glance.chat,
                    ),
                  ),
                  Positioned(
                    left: 0,
                    right: 0,
                    top: 0,
                    child: Opacity(
                      opacity: 1 - _wide.value,
                      child: _GlanceBar(
                        glance: glance,
                        height: bar,
                        rested: _rested.value,
                        rest: _barRest,
                        onTab: _live.glanceAsTab,
                        onClose: _live.closeGlance,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          );
        },
      ),
    );
  }
}

/// Ticks a Glance's motion whatever covers the pane it stands in: another of
/// the panel's kinds, taking the page's place, closes the Glance as it stills
/// all the page's pane holds, and one stilled as it folds would never go, its
/// view kept.
class _LeavesCovered implements TickerProvider {
  const _LeavesCovered();

  @override
  Ticker createTicker(TickerCallback onTick) =>
      Ticker(onTick, debugLabel: 'A Glance');
}

/// A Glance's bar (page 50's `.gl .edge` and `.glh`): a thin edge with its
/// grip, its base following the box's corners, until the pointer rests on
/// it ([rest]); then, as far as it [rested], the page's icon, its title,
/// its site, Open as a tab and ✕, on the surface, a line under it.
class _GlanceBar extends StatelessWidget {
  const _GlanceBar({
    required this.glance,
    required this.height,
    required this.rested,
    required this.rest,
    required this.onTab,
    required this.onClose,
  });

  final LiveGlance glance;
  final double height;
  final double rested;
  final HoverRest<Object> rest;
  final VoidCallback onTab;
  final VoidCallback onClose;

  @override
  Widget build(BuildContext context) {
    final palette = Palette.of(context);
    final site = siteOf(glance.url);
    return RestsOn(
      rest: rest,
      // By its id, which holds as its title, its page or its icon change.
      on: glance.id,
      child: SizedBox(
        height: height,
        child: Stack(
          clipBehavior: Clip.none,
          children: [
            // The edge, going as the bar opens.
            if (rested < 1)
              Positioned(
                left: 0,
                right: 0,
                top: 0,
                height: _GlanceEdge.depth,
                child: Opacity(
                  opacity: 1 - rested,
                  child: CustomPaint(
                    painter: _GlanceEdge(
                      ground: palette.surface,
                      line: palette.line,
                      grip: palette.ink4,
                    ),
                  ),
                ),
              ),
            if (rested > 0)
              Positioned.fill(
                child: Opacity(
                  opacity: rested,
                  child: ClipRect(
                    child: OverflowBox(
                      alignment: Alignment.topCenter,
                      minHeight: LiveGlanceOver.bar,
                      maxHeight: LiveGlanceOver.bar,
                      child: Container(
                        padding: const EdgeInsets.fromLTRB(12, 0, 4, 0),
                        decoration: BoxDecoration(
                          color: palette.surface,
                          border: Border(
                            bottom: BorderSide(color: palette.line),
                          ),
                        ),
                        child: Row(
                          spacing: 8,
                          children: [
                            SiteIcon(icon: glance.icon),
                            Flexible(
                              child: Text(
                                glance.label,
                                maxLines: 1,
                                softWrap: false,
                                overflow: TextOverflow.ellipsis,
                                style: TextStyle(
                                  fontSize: FontSizes.s,
                                  fontWeight: FontWeight.w600,
                                  color: palette.ink,
                                ),
                              ),
                            ),
                            if (glance.title.isNotEmpty)
                              Text(
                                site,
                                maxLines: 1,
                                softWrap: false,
                                style: TextStyle(
                                  fontSize: FontSizes.s,
                                  color: palette.ink3,
                                ),
                              ),
                            const Spacer(),
                            IconButtonGhost(
                              glyph: Glyphs.tab,
                              label: LiveGlanceOver.tabLabel,
                              onPressed: onTab,
                            ),
                            IconButtonGhost(
                              glyph: Glyphs.x,
                              label: LiveGlanceOver.closeLabel,
                              onPressed: onClose,
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }
}

/// A Glance's edge (page 50's `.gl .edge`): a band of [ground] as deep as
/// the edge, a hairline of [line] under it, its base following the box's
/// corners as it rounds them, and the grip, of [grip], at its middle.
class _GlanceEdge extends CustomPainter {
  const _GlanceEdge({
    required this.ground,
    required this.line,
    required this.grip,
  });

  final Color ground;
  final Color line;
  final Color grip;

  /// How far it reaches down at its corners, where its base meets the box's.
  static const depth = Radii.float + 1;

  @override
  void paint(Canvas canvas, Size size) {
    final width = size.width;
    const corner = Radius.circular(Radii.float);
    final outer = RRect.fromLTRBAndCorners(
      0,
      0,
      width,
      depth,
      topLeft: corner,
      topRight: corner,
    );
    // The box's corner less [deep] of it, as a border that deep rounds it.
    Path band(double deep) {
      final inner = Radius.elliptical(Radii.float, Radii.float - deep);
      return Path()
        ..fillType = PathFillType.evenOdd
        ..addRRect(outer)
        ..addRRect(
          RRect.fromLTRBAndCorners(
            0,
            deep,
            width,
            depth,
            topLeft: inner,
            topRight: inner,
          ),
        );
    }

    canvas
      ..drawPath(band(LiveGlanceOver.edge + 1), Paint()..color = line)
      ..drawPath(band(LiveGlanceOver.edge), Paint()..color = ground)
      ..drawRRect(
        RRect.fromRectAndRadius(
          Rect.fromCenter(
            center: Offset(width / 2, LiveGlanceOver.edge / 2),
            width: 36,
            height: 3,
          ),
          const Radius.circular(Radii.round),
        ),
        Paint()..color = grip.withValues(alpha: grip.a * .6),
      );
  }

  @override
  bool shouldRepaint(_GlanceEdge oldDelegate) =>
      oldDelegate.ground != ground ||
      oldDelegate.line != line ||
      oldDelegate.grip != grip;
}
