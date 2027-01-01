import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/foundation.dart' show mapEquals;
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';

import '../theme/motion.dart';
import '../theme/palette.dart';
import '../widgets/reported.dart';
import 'page_life.dart' show AgentPageLife;
import 'page_pane.dart' show PageMarginScroll, PageScroll, pageLayerColors;
import 'page_web.dart' show PageDepth, PageEvent, PagePlaces;

/// The one host of a drawn page's life, which a page's pane, Files' and the
/// phone's file screen each hold (A672): it gives the page the app's colours,
/// tells it Ctrl, keeps how far down it is and where its notes stand as it
/// tells them, and moves it as its margin asks, by the scrollbar beside it
/// ([PageBeside]) or a card levelled with it. What the page tells goes on to
/// its pane, which has the rest: the layer on it, where it goes, your edit.
final class PageHost {
  /// Hears [life]'s page while [here], as one whose view is lent away doesn't:
  /// each event goes to [hears], and where its notes stand to [onPlaces] once
  /// it moved, or once what follows them has [waited] for it. The page is told
  /// Ctrl while its pane [shows].
  PageHost(
    this.life, {
    required this.hears,
    this.onPlaces,
    this.here = _always,
    required this.shows,
  }) {
    _heard = life.events.listen(_hear);
    HardwareKeyboard.instance.addHandler(_key);
  }

  static bool _always() => true;

  final AgentPageLife life;
  final ValueChanged<PageEvent> hears;
  final void Function(PagePlaces places, {required bool waited})? onPlaces;
  final bool Function() here;
  final bool Function() shows;

  late final StreamSubscription<PageEvent> _heard;

  /// How far down the page is and how tall, in its own pixels, as it last
  /// told, for the scrollbar beside its margin (L95).
  final scroll = ValueNotifier<PageScroll>(const PageScroll());

  /// Where each of its notes and questions is, as it last told: what stands
  /// beside it follows this in layout alone. As far down alone, with nothing on
  /// it to follow, moves nothing.
  final places = ValueNotifier<PagePlaces?>(null);

  /// Whether something beside it follows [places], as its pane has it, which
  /// asks the page for them by its layer: it tells them only meanwhile
  /// (`PageLayer.follows`; A742).
  bool get follows => _follows;
  var _follows = false;

  /// Whether what came to follow them waits for the page to tell them, which
  /// it was asked for as that came, or as it opens: it shows first where they
  /// are. Where none [comes] to tell them, it stands as beside one that shows
  /// none of them.
  bool get waits => _waits && comes;
  var _waits = false;

  /// Whether its page shows, or is on its way in, as its pane has it: not one
  /// that couldn't open, nor one that went to your browser.
  bool comes = true;

  /// What stands beside the page follows its [places] from now on, or, with
  /// [on] off, nothing does. It waits for nothing where the page tells them
  /// already, as to the pane before.
  void follow({required bool on}) {
    if (on == _follows) return;
    _follows = on;
    _waits = on && !(life.put?.follows ?? false);
  }

  void _hear(PageEvent event) {
    if (!here()) return;
    hears(event);
    if (event case PageDepth(:final y)) {
      scroll.value = scroll.value.at(y);
    }
    if (event is! PagePlaces) return;
    final scale = scaleOf(event.viewport);
    scroll.value = PageScroll(
      y: event.y,
      height: event.height,
      viewport: event.viewport,
      scale: scale,
    );
    final waited = _waits;
    _waits = false;
    final last = places.value;
    if (!waited &&
        last != null &&
        mapEquals(last.notes, event.notes) &&
        mapEquals(last.states, event.states) &&
        mapEquals(last.questions, event.questions) &&
        last.viewport == event.viewport &&
        last.scale == scale) {
      return;
    }
    places.value = event.scaledBy(scale);
    onPlaces?.call(event, waited: waited);
  }

  /// How many of the app's points a pixel of the page takes at 100%, and how many
  /// times that as you zoomed it.
  var _whole = 1.0;
  var _zoomed = 1.0;

  /// How wide its pane laid the page out, in the app's points, the last at the
  /// end: from the one it last told its window by, [_widthsMost] at the most.
  final _widths = <double>[];
  static const _widthsMost = 64;

  /// Its pane lays the page out [width] wide, at 100% outside the app's zoom
  /// (pages.md, *A page at 100%*), where a pixel of it takes [whole] points.
  void laid(double width, {required double whole}) {
    if (whole != _whole) {
      _whole = whole;
      _widths.clear();
    }
    if (_widths.lastOrNull == width) return;
    _widths.add(width);
    if (_widths.length > _widthsMost) _widths.removeAt(0);
  }

  /// How many of the app's points a pixel of the page takes, its window
  /// [viewport] as it tells it. It tells one a while after its pane laid it out
  /// anew, as beside its threads as they open: a window as wide as the page was
  /// laid out at since is that one, and its scale stands. Any other is one you
  /// zoomed.
  double scaleOf(Size viewport) {
    final width = viewport.width;
    final scale = _whole * _zoomed;
    if (width <= 0 || _widths.isEmpty) return scale;
    // A page tells its window in whole pixels.
    final told = _widths.lastIndexWhere(
      (laid) => (width * scale - laid).abs() < 1.5,
    );
    if (told >= 0) {
      _widths.removeRange(0, told);
      return scale;
    }
    _widths.removeRange(0, _widths.length - 1);
    _zoomed = _widths.last / (width * _whole);
    return _whole * _zoomed;
  }

  /// Gives its page the app's colours, once they changed.
  void colour(Palette palette) => quietly(
    life.theme(pageLayerColors(palette)),
    "while giving a page the app's colours",
  );

  /// Tells the page the primary key, Ctrl or ⌘ on macOS, is held alone, or
  /// not, while it shows: the page itself may not hear it, under the window's
  /// keys. Another key with it makes it a shortcut's, which notes nothing.
  bool _key(KeyEvent event) {
    if (here()) {
      quietly(
        life.heardKey(event, shows: shows()),
        'while telling the page Ctrl',
      );
    }
    return false;
  }

  /// Its pane goes off show: Ctrl let go as it hides stays let go.
  void hides() => quietly(life.holdCtrl(false), 'while letting Ctrl go');

  /// Scrolls the page [by] its own pixels, to level it with a card of its
  /// margin: gliding as the card does, at once under reduced [motion]
  /// (motion.md).
  void level(double by, Motion motion) => quietly(
    life.wake().scrollDown(by, glides: motion.medium != Duration.zero),
    'while levelling a page with its thread',
  );

  /// Lets go of the page, which goes on without it, kept or let go.
  void dispose() {
    HardwareKeyboard.instance.removeHandler(_key);
    unawaited(_heard.cancel());
    scroll.dispose();
    places.dispose();
  }
}

/// [host]'s page's margin, [child], [marginLeft] from its pane's left, with
/// the page's one scrollbar, [atPage] or at the margin's end: that, the wheel
/// and a touchpad over the margin scroll the page (threads.md, *The margin has
/// no scroll of its own*; L95, L371), laid out [pageWidth] wide.
class PageBeside extends StatelessWidget {
  const PageBeside({
    super.key,
    required this.host,
    required this.pageWidth,
    required this.marginLeft,
    this.atPage = false,
    required this.child,
  });

  final PageHost host;
  final double pageWidth;
  final double marginLeft;
  final bool atPage;
  final Widget child;

  @override
  Widget build(BuildContext context) => Listener(
    // A press on one of its cards takes the page to what it's on.
    onPointerDown: (_) => host.life.wake(),
    child: PageMarginScroll(
      scroll: host.scroll,
      atPage: atPage,
      onScrollTo: (y) => quietly(
        host.life.wake().scrollTo(y),
        'while scrolling a page from its scrollbar',
      ),
      onScrollDown: (by, {required glides}) => quietly(
        host.life.wake().scrollDown(by, glides: glides),
        'while scrolling a page from its margin',
      ),
      onFlick: (by, {required speed}) => quietly(
        host.life.wake().flyOn(by, speed: speed),
        'while flying a page on from its margin',
      ),
      onTouch: () => quietly(
        host.life.wake().land(),
        'while standing a page from its margin',
      ),
      // The page's own wheel, at its edge beside the margin, level with the
      // pointer (L371).
      onWheel: (by, {required y}) => quietly(
        host.life.wake().wheel(
          Offset(0, by),
          at: Offset(math.max(0, math.min(marginLeft, pageWidth) - 1), y),
          ratio: View.of(context).devicePixelRatio,
        ),
        "while turning a page's wheel from its margin",
      ),
      child: child,
    ),
  );
}
