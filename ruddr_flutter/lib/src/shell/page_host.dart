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
import 'page_web.dart' show PageEvent, PagePlaces;

/// The one host of a drawn page's life, which a page's pane, Files' and the
/// phone's file screen each hold (A672): it gives the page the app's colours,
/// tells it Ctrl, keeps how far down it is and where its notes stand as it
/// tells them, and moves it as its margin asks, by the scrollbar beside it
/// ([PageBeside]) or a card levelled with it. What the page tells goes on to
/// its pane, which has the rest: the layer on it, where it goes, your edit.
final class PageHost {
  /// Hears [life]'s page while [here], as one whose view is lent away doesn't:
  /// each event goes to [hears], and where its notes stand to [onPlaces] once
  /// it moved. With [shows], whether its pane is on show, the page is told Ctrl
  /// while it is; with none, as on the phone, whose long press notes, it never
  /// is.
  PageHost(
    this.life, {
    required this.hears,
    this.onPlaces,
    this.here = _always,
    this.shows,
  }) {
    _heard = life.events.listen(_hear);
    if (shows != null) HardwareKeyboard.instance.addHandler(_key);
  }

  static bool _always() => true;

  final AgentPageLife life;
  final ValueChanged<PageEvent> hears;
  final ValueChanged<PagePlaces>? onPlaces;
  final bool Function() here;
  final bool Function()? shows;

  late final StreamSubscription<PageEvent> _heard;

  /// How far down the page is and how tall, in its own pixels, as it last
  /// told, for the scrollbar beside its margin (L95).
  final scroll = ValueNotifier<PageScroll>(const PageScroll());

  /// Where each of its notes and questions is, as it last told: what stands
  /// beside it follows this in layout alone. As far down alone, with nothing on
  /// it to follow, moves nothing.
  final places = ValueNotifier<PagePlaces?>(null);

  void _hear(PageEvent event) {
    if (!here()) return;
    hears(event);
    if (event is! PagePlaces) return;
    scroll.value = PageScroll(
      y: event.y,
      height: event.height,
      viewport: event.viewport,
    );
    final last = places.value;
    if (last != null &&
        mapEquals(last.notes, event.notes) &&
        mapEquals(last.questions, event.questions) &&
        last.viewport == event.viewport) {
      return;
    }
    places.value = event;
    onPlaces?.call(event);
  }

  /// How many of the app's points a pixel of the page takes, the page [width]
  /// wide in them: it draws at 100%, outside the app's zoom (pages.md, *A page
  /// at 100%*), as its viewport tells it.
  double scaleAt(double width) {
    final viewport = places.value?.viewport.width ?? 0;
    return viewport > 0 ? width / viewport : 1;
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
        life.heardKey(event, shows: shows!()),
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
    life.surface.scrollDown(by, glides: motion.medium != Duration.zero),
    'while levelling a page with its thread',
  );

  /// Lets go of the page, which goes on without it, kept or let go.
  void dispose() {
    if (shows != null) HardwareKeyboard.instance.removeHandler(_key);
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
  Widget build(BuildContext context) => PageMarginScroll(
    scroll: host.scroll,
    pageWidth: pageWidth,
    atPage: atPage,
    onScrollTo: (y) => quietly(
      host.life.surface.scrollTo(y),
      'while scrolling a page from its scrollbar',
    ),
    onScrollDown: (by, {required glides}) => quietly(
      host.life.surface.scrollDown(by, glides: glides),
      'while scrolling a page from its margin',
    ),
    onFlick: (by, {required speed}) => quietly(
      host.life.surface.flyOn(by, speed: speed),
      'while flying a page on from its margin',
    ),
    onTouch: () => quietly(
      host.life.surface.land(),
      'while standing a page from its margin',
    ),
    // The page's own wheel, at its edge beside the margin, level with the
    // pointer (L371).
    onWheel: (by, {required y}) => quietly(
      host.life.surface.wheel(
        Offset(0, by),
        at: Offset(math.max(0, math.min(marginLeft, pageWidth) - 1), y),
        ratio: View.of(context).devicePixelRatio,
      ),
      "while turning a page's wheel from its margin",
    ),
    child: child,
  );
}
