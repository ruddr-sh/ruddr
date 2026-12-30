import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/scheduler.dart';
import 'package:flutter/semantics.dart' show SemanticsRole;

import '../theme/form_factor.dart';
import '../theme/motion.dart';
import '../theme/palette.dart';
import '../theme/tokens.dart';
import 'buttons.dart';
import 'escape_order.dart';
import 'floating.dart' show RouteTitle;
import 'fold.dart';
import 'pointer_gate.dart';
import 'popover.dart';
import 'room_to_come.dart';
import 'said_aloud.dart' show SaidAloud;
import 'tip.dart';
import 'wheel_glide.dart';
import 'whole_pixels.dart';

/// What can't be undone, asked once (unpair/p1 B; S574), as a
/// subscription's Remove and a phone's Unpair: [title], what goes in its
/// [words] and its [more], Cancel, and [yes] on the negative, or as its
/// [look] has it, which does [onYes].
///
/// On the desktop it asks in place, floating by its [anchor], as a menu
/// does ([Popover]). On the phone, where what asks it stands in a sheet, it
/// asks at the screen's centre, over the whole screen dimmed (phone.md, *On
/// your own Wi-Fi*; design page 102, 7), as the phone's Reset now and a
/// chat's Delete do (L538): Cancel, Back, Escape or a tap outside closes
/// it. It fades in there, growing the last of its size, as the screen dims,
/// and goes back the same way (motion.md). It stands there whatever becomes
/// of what asked it, as a sheet does ([Popover]; A570): it goes with the
/// screen it's over, and the sheet it was asked from, alone. So its [onYes]
/// never reads through what asked it.
class AskOnce extends StatefulWidget {
  const AskOnce({
    super.key,
    required this.title,
    required this.words,
    this.room,
    this.waits = false,
    this.more,
    required this.yes,
    this.look = ButtonLook.negative,
    this.off,
    required this.onYes,
    required this.anchor,
    this.openOn,
    this.closeOn,
    this.onOpen,
    this.toEnd = true,
    this.widthInPlace = AskOnce.width,
  });

  final String title;
  final String words;

  /// [words] with a part still on its way at its longest, whose room they
  /// keep until it comes ([RoomToCome]), as Delete's of the chat's routines
  /// (S745); none with nothing on its way.
  final String? room;

  /// Whether [yes] is off until [words] say it all, as a project's Delete
  /// until what goes with it is counted (A631).
  final bool waits;

  /// Words of a paragraph of their own under [words], as Delete's that the
  /// chat's session stays its agent's.
  final String? more;

  /// The words of the button that does it.
  final String yes;

  /// How [yes] looks: on the negative, or in ink as Reset now, which spends
  /// one of the resets its account holds (machine/p4 A).
  final ButtonLook look;

  /// Why [yes] is off while it is, which its tip says, as Reset now's while
  /// every window reads 100% left (the providers page's n6).
  final String? off;

  /// Does it. Once it's done, none, the question goes; while it's under way
  /// the question waits, its button off; and what didn't go says why, in
  /// words the question then shows, staying for you to ask again.
  final FutureOr<String?> Function() onYes;

  /// The control, given what asks.
  final Widget Function(BuildContext context, VoidCallback ask) anchor;

  /// What asks it as it changes, as a long press on a row does.
  final Object? openOn;

  /// What closes it as it changes, as what it asks about going, its words
  /// still the last it had.
  final Object? closeOn;

  /// Told as it opens, and as it closes.
  final ValueChanged<bool>? onOpen;

  /// Whether, in place, its end stands on its [anchor]'s, as Remove's near
  /// the window's end does, rather than its start, as a chat's Pause asks
  /// after its name (design page 118, `#menu-pause`).
  final bool toEnd;

  /// How wide it is in place, its line around it: [width], or as wide as
  /// its page draws it, as Pause's that says how many it stops.
  final double widthInPlace;

  /// How wide it is in place, as the pages draw it (`.g-ask`, `.up-ask`),
  /// its line around it.
  static const width = 260.0;

  @override
  State<AskOnce> createState() => _AskOnceState();
}

class _AskOnceState extends State<AskOnce> {
  /// The question at the phone's centre while it shows.
  _CentreRoute? _route;

  /// The question in place, as last asked: as it goes, it goes on showing
  /// the words it was answered on, as the one at the centre does
  /// ([_CentreRoute._asks]), whatever its answer changed.
  late AskOnce _asks = widget;

  /// Whether the question in place has started to go, and not come again.
  var _goes = false;

  /// Where it's asked from, which it goes with once what asked it has gone.
  late OpenedFrom _from;

  /// Whether it asks at the centre, as on the phone, rather than in place.
  bool get _centred => FormFactor.of(context) == FormFactor.phone;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _from = OpenedFrom.of(context);
    // Built by the ask it opens on, as Delete's on its first Delete…
    // ([AskedFor]), it opens after the frame it's built in. In place, its
    // popover takes that ask.
    if (_centred && AskedFor.builtBy(context, widget.openOn)) {
      SchedulerBinding.instance.addPostFrameCallback((_) {
        if (mounted) _ask();
      });
    }
  }

  @override
  void didUpdateWidget(AskOnce oldWidget) {
    super.didUpdateWidget(oldWidget);
    _route?.refresh();
    if (widget.openOn != oldWidget.openOn) _goes = false;
    if (!_goes) _asks = widget;
    if (widget.openOn != oldWidget.openOn && _centred) {
      // It opens after the frame that asks: a route can't be pushed while
      // the tree is built.
      SchedulerBinding.instance.addPostFrameCallback((_) {
        if (mounted) _ask();
      });
    }
    if (widget.closeOn != oldWidget.closeOn && _centred) {
      SchedulerBinding.instance.addPostFrameCallback((_) => _route?._close());
    }
  }

  @override
  void dispose() {
    _route?.outlive(_from);
    super.dispose();
  }

  void _ask() {
    if (_route != null) return;
    final navigator = Navigator.of(context);
    final route = _route = _CentreRoute(
      this,
      motion: Motion.of(context),
      themes: InheritedTheme.capture(from: context, to: navigator.context),
    );
    unawaited(navigator.push(route));
    widget.onOpen?.call(true);
  }

  /// The question starts to go: another may be asked from here on.
  void _going(_CentreRoute route) {
    if (!identical(_route, route)) return;
    _route = null;
    if (mounted) widget.onOpen?.call(false);
  }

  /// The question in place opens, or starts to go.
  void _opens(bool open) {
    _goes = !open;
    if (open) _asks = widget;
    widget.onOpen?.call(open);
  }

  @override
  Widget build(BuildContext context) {
    if (_centred) return widget.anchor(context, _ask);
    return Popover(
      dialog: true,
      openOn: widget.openOn,
      closeOn: widget.closeOn,
      toEnd: widget.toEnd,
      onOpen: _opens,
      anchor: widget.anchor,
      panel: (context, close) => PopPanel(
        width: widget.widthInPlace,
        children: [AskedOnce(ask: () => _asks, close: close, centred: false)],
      ),
    );
  }
}

/// The question at the phone's centre: a route of its own over the scrim,
/// which dims the whole screen, what asked it and its sheet too, and whose
/// barrier keeps them from taps and screen readers. It leaves the focus
/// where it was, as a sheet does.
class _CentreRoute extends PopupRoute<void> {
  _CentreRoute(this._owner, {required this.motion, required this.themes})
    : super(requestFocus: false);

  /// What asks it, until it goes, or that has.
  _AskOnceState? _owner;

  final Motion motion;
  final CapturedThemes themes;

  /// The question as last asked, which it goes on showing as it goes.
  late AskOnce _asks = _owner!.widget;

  /// Counts the times what it asks comes again ([refresh]).
  final _shown = ValueNotifier(0);

  /// It takes taps until it starts to go, and none from then on, so that
  /// nothing in it acts twice.
  final _takes = PointerGate();

  /// Leaves [EscapeOrder], which it joins as it opens: Escape closes it
  /// first, wherever the focus is.
  VoidCallback? _leaveEscapes;

  /// Its fade and growth, on the one curve both ways.
  late final CurvedAnimation _coming = Motion.curved(controller!);

  var _gone = false;

  /// The size it grows from, of its own.
  static const _from = .96;

  /// The room at its sides (`.up-dlg`), and over and under it at the least.
  static const _side = 26.0;

  @override
  Color? get barrierColor => null;

  @override
  bool get barrierDismissible => true;

  @override
  String? get barrierLabel => 'Close';

  @override
  Duration get transitionDuration => motion.short;

  @override
  Duration get reverseTransitionDuration => motion.short;

  @override
  TickerFuture didPush() {
    _leaveEscapes = EscapeOrder.join(() {
      if (!isCurrent) return false;
      _close();
      return true;
    });
    return super.didPush();
  }

  @override
  bool didPop(void result) {
    _goes();
    return super.didPop(result);
  }

  @override
  void dispose() {
    _gone = true;
    _goes();
    _coming.dispose();
    _shown.dispose();
    _takes.dispose();
    super.dispose();
  }

  void _goes() {
    _takes.open = false;
    _leaveEscapes?.call();
    _leaveEscapes = null;
    _owner?._going(this);
    _owner = null;
  }

  void _close() {
    if (isCurrent) navigator!.pop();
  }

  /// What asked it has gone: it stands, as last asked, until you close it, or
  /// where it was asked from goes, [from]; the navigator takes it with the
  /// screen.
  void outlive(OpenedFrom from) {
    _owner = null;
    from.takesAlong(this);
  }

  /// What it asks comes again, after this frame: a route can't be built
  /// from another's build.
  void refresh() => SchedulerBinding.instance.addPostFrameCallback((_) {
    if (_gone) return;
    if (_owner case final owner? when owner.mounted) _asks = owner.widget;
    _shown.value++;
  });

  @override
  Widget buildPage(
    BuildContext context,
    Animation<double> animation,
    Animation<double> secondaryAnimation,
  ) => themes.wrap(
    ValueListenableBuilder(
      valueListenable: _shown,
      builder: (context, _, _) => _centred(context),
    ),
  );

  Widget _centred(BuildContext context) {
    final palette = Palette.of(context);
    // At the centre of the screen, clear of the system's bars, or of what a
    // keyboard leaves of it.
    final bars = MediaQuery.viewPaddingOf(context);
    final clear = math.max(_side, math.max(bars.top, bars.bottom));
    final keyboard = MediaQuery.viewInsetsOf(context).bottom;
    return Stack(
      fit: StackFit.expand,
      children: [
        // The barrier under it takes the taps outside it.
        IgnorePointer(
          child: FadeTransition(
            opacity: _coming,
            child: ColoredBox(color: palette.scrim),
          ),
        ),
        Padding(
          padding: EdgeInsets.fromLTRB(
            _side,
            clear,
            _side,
            math.max(clear, keyboard),
          ),
          child: Center(
            child: FadeTransition(
              opacity: _coming,
              child: ScaleTransition(
                scale: Tween(begin: _from, end: 1.0).animate(_coming),
                child: _takes.guard(
                  Semantics(
                    scopesRoute: true,
                    role: SemanticsRole.dialog,
                    explicitChildNodes: true,
                    child: Container(
                      width: double.infinity,
                      padding: const EdgeInsets.fromLTRB(
                        SheetSizes.side,
                        SheetSizes.side,
                        SheetSizes.side,
                        16,
                      ),
                      decoration: BoxDecoration(
                        color: palette.surface,
                        borderRadius: BorderRadius.circular(Radii.sheet),
                        border: PixelBorder.allOf(context, color: palette.line),
                        boxShadow: Shadows.float(Theme.of(context).brightness),
                      ),
                      child: AskedOnce(
                        ask: () => _asks,
                        close: _close,
                        centred: true,
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ),
        ),
      ],
    );
  }
}

/// [AskOnce]'s question, at the desktop's sizes in place or, [centred], at
/// the phone's: its title, its words, why it didn't go once it didn't, and
/// its two buttons at its end.
class AskedOnce extends StatefulWidget {
  const AskedOnce({
    super.key,
    required this.ask,
    required this.close,
    required this.centred,
  });

  /// What's asked now.
  final AskOnce Function() ask;
  final VoidCallback close;
  final bool centred;

  @override
  State<AskedOnce> createState() => _AskedOnceState();
}

class _AskedOnceState extends State<AskedOnce> {
  /// Whether what it asked for is under way.
  var _doing = false;

  /// Why it didn't go, once it didn't.
  String? _why;

  Future<void> _yes() async {
    final done = widget.ask().onYes();
    String? why;
    if (done is Future<String?>) {
      setState(() => _doing = true);
      why = await done;
      // Closed meanwhile.
      if (!mounted) return;
    } else {
      why = done;
    }
    if (why == null) return widget.close();
    setState(() {
      _doing = false;
      _why = why;
    });
  }

  @override
  Widget build(BuildContext context) {
    final palette = Palette.of(context);
    final centred = widget.centred;
    final ask = widget.ask();
    final words = TextStyle(
      fontSize: centred ? 14.5 : FontSizes.s,
      height: centred ? 1.48 : 1.45,
      color: centred ? palette.ink2 : palette.ink3,
    );
    final yes = Button(
      label: ask.yes,
      firstClickOnly: true,
      look: ask.look,
      tall: centred,
      onPressed: _doing || ask.waits || ask.off != null ? null : _yes,
    );
    final said = [
      RouteTitle(
        child: Text(
          ask.title,
          style: TextStyle(
            fontSize: centred ? SheetSizes.title : null,
            height: centred ? 1.3 : null,
            fontWeight: FontWeight.w600,
          ),
        ),
      ),
      const SizedBox(height: PopPanel.gap),
      RoomToCome(ask.words, room: ask.room, style: words),
      if (ask.more case final more?) ...[
        const SizedBox(height: PopPanel.gap),
        Text(more, style: words),
      ],
      AskedWhy(_why, style: words),
    ];
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        // What it says scrolls over its buttons, where the screen is too
        // short for the phone's larger text.
        if (centred)
          Flexible(
            child: GlideScrollView(
              bars: BarsAt.none,
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: said,
              ),
            ),
          )
        else
          ...said,
        SizedBox(height: centred ? 18 : PopPanel.gap),
        FootButtons(
          children: [
            Button(
              label: 'Cancel',
              look: ButtonLook.ghost,
              tall: centred,
              onPressed: widget.close,
            ),
            switch (ask.off) {
              final off? => Tip(tip: off, child: yes),
              null => yes,
            },
          ],
        ),
      ],
    );
  }
}

/// Why what a question asked for didn't go, [why], in red under its words,
/// folding open as it's said; nothing for none.
class AskedWhy extends StatelessWidget {
  const AskedWhy(this.why, {super.key, required this.style});

  final String? why;

  /// The type of the question's words.
  final TextStyle style;

  @override
  Widget build(BuildContext context) => Fold(
    child: switch (why) {
      final why? => Padding(
        padding: const EdgeInsets.only(top: PopPanel.gap),
        child: SaidAloud(
          words: why,
          asks: true,
          child: Text(
            why,
            style: style.copyWith(color: Palette.of(context).negative),
          ),
        ),
      ),
      null => null,
    },
  );
}
