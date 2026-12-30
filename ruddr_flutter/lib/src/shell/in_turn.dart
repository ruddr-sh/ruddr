import 'dart:math' as math;

import 'package:flutter/foundation.dart' show ValueListenable;
import 'package:flutter/rendering.dart';
import 'package:flutter/scheduler.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_hooks/flutter_hooks.dart';
import 'package:hooks_riverpod/hooks_riverpod.dart';

import '../theme/motion.dart';

/// A part of what a press opens, in the order they come ([Opening]), and how
/// much of a frame each may take ([share]).
enum Part {
  /// A chat's thread, its newest rows, or those it opens at.
  newest(1),

  /// What its door to Pages counts, going through every page of its own.
  pagesCount(1),

  /// What of its thread stands in sight over its newest.
  above(.5),

  /// What its door to Decisions counts.
  decisionsCount(.5),

  /// Its head.
  head(.5),

  /// What stands beside it, in the side panel.
  panel(1),

  /// The panel's rows in sight, from the first down.
  rows(1),

  /// What the lists build past what's in sight, which nothing waits for.
  unseen(1);

  const Part(this.share);

  /// The share of a frame it's taken to fill, by what each took on the owner's
  /// Windows (A682): those that fill one together come in it together. A frame
  /// more costs what draws it and the wait for the screen, some 10 ms there,
  /// before anything shows (A692).
  final double share;
}

/// The window's turns ([Turns]); null for none, where all of what opens is
/// there in its first frame.
final turnsProvider = Provider<Turns?>((ref) => Turns());

/// Brings in what a press opens a part at a time, a frame's worth in each
/// ([Part.share]), so that no frame has all of it to build and a key or a click
/// goes in between them (A687): a chat opens with its box, which takes what you
/// type at once, and what's left of it comes in the frames after ([Part]). Each
/// [Opening] shows once it's whole, over what stood there until then, so no
/// part is seen as it comes.
class Turns {
  /// Those with a part still to come, the one opened last first.
  final _openings = <Opening>[];
  Opening? _now;
  int? _frame;

  /// What opens in this frame: the same for all of a press, as a chat and
  /// its panel.
  Opening open() {
    if (_now case final now?) return now;
    final opening = _now = Opening._(this);
    _openings.insert(0, opening);
    SchedulerBinding.instance
      ..addPostFrameCallback((at) {
        opening._began = at;
        _now = null;
        _rest();
      })
      ..ensureVisualUpdate();
    return opening;
  }

  /// What opens now and isn't whole yet, the one opened last; null for none.
  Opening? get coming =>
      _openings.where((opening) => !opening.whole).firstOrNull;

  /// Tells [then] once what opens in this frame shows, or after the frame
  /// where nothing does: until then, what stood before it stands.
  void onceShown(VoidCallback then) =>
      SchedulerBinding.instance.addPostFrameCallback((_) {
        final opening = _openings.firstOrNull;
        opening == null ? then() : opening.onceWhole(then);
      });

  void _next() =>
      _frame ??= SchedulerBinding.instance.scheduleFrameCallback((_) {
        _frame = null;
        for (final opening in _openings) {
          if (opening._comes()) break;
        }
        if (_openings.any((opening) => opening._waiting.isNotEmpty)) _next();
        // What a part brings with it asks as it's built, in this frame.
        SchedulerBinding.instance.addPostFrameCallback((_) => _rest());
      });

  /// One went before its turn, with the view it's a part of: the last of them
  /// leaves no turn to wait for.
  void _settles() {
    if (_openings.any((opening) => opening._waiting.isNotEmpty)) return;
    if (_frame case final frame?) {
      SchedulerBinding.instance.cancelFrameCallbackWithId(frame);
      _frame = null;
    }
    SchedulerBinding.instance.addPostFrameCallback((_) => _rest());
  }

  void _rest() {
    for (final opening in [..._openings]) {
      if (opening != _now) opening._rest();
    }
    _openings.removeWhere(
      (opening) => opening.whole && opening._waiting.isEmpty,
    );
  }
}

/// What one press opens, a frame's worth of parts at a time ([Turns]).
class Opening {
  Opening._(this._turns);

  final Turns _turns;
  final _waiting = <({Part part, VoidCallback comes})>[];
  final _then = <VoidCallback>[];
  final _whole = ValueNotifier(false);
  var _shows = false;

  /// When the press's own frame began.
  Duration? _began;

  /// How long it fades in for as it's [whole], of [motion]'s medium: from the
  /// press, what its building took is taken off, down to [Motion.leastFade]
  /// (motion.md, *Opening a chat*).
  Duration fadeOf(Motion motion) {
    final now = SchedulerBinding.instance.currentFrameTimeStamp;
    final left = motion.medium - (now - (_began ?? now));
    return left > motion.leastFade ? left : motion.leastFade;
  }

  /// Whether all of what shows of it is there.
  bool get whole => _whole.value;

  /// Tells [then] once it's [whole], at once if it is.
  void onceWhole(VoidCallback then) => whole ? then() : _then.add(then);

  /// It comes before the others, as you go back to it before it was whole.
  void first() {
    if (_turns._openings.remove(this)) _turns._openings.insert(0, this);
  }

  /// Tells [comes] at the start of a frame, once it's the turn of the [part]
  /// that asks; what it gives takes the ask back.
  VoidCallback _ask(Part part, VoidCallback comes) {
    final asked = (part: part, comes: comes);
    _waiting.add(asked);
    _turns._next();
    return () {
      if (_waiting.remove(asked)) _turns._settles();
    };
  }

  /// Brings in the first of its parts that wait, as many as fill a frame;
  /// whether there was one.
  bool _comes() {
    if (_waiting.isEmpty) return false;
    var room = 1.0;
    while (_waiting.isNotEmpty) {
      final first = _waiting.reduce(
        (first, each) => each.part.index < first.part.index ? each : first,
      );
      if (first.part.share > room) break;
      if (first.part == Part.unseen && !_shows) {
        // The frame it begins to show in has that alone to do.
        if (room == 1) _shows = true;
        break;
      }
      _waiting.remove(first);
      first.comes();
      room -= first.part.share;
    }
    return true;
  }

  void _rest() {
    if (whole || _waiting.any((each) => each.part != Part.unseen)) return;
    _whole.value = true;
    final then = [..._then];
    _then.clear();
    for (final each in then) {
      each();
    }
  }
}

/// Names what's under it to its parts as what [opening] opens: until that is
/// whole, each comes in its turn ([InTurn], [SliverInTurn]); with none, they
/// are all there from the first.
class Opens extends InheritedWidget {
  const Opens({super.key, required this.opening, required super.child});

  final Opening? opening;

  static Opening? _of(BuildContext context) =>
      switch (context.getInheritedWidgetOfExactType<Opens>()?.opening) {
        Opening(whole: false) && final opening => opening,
        _ => null,
      };

  /// Whether what opens over [context] shows, all of it there, as it turns,
  /// which [context] doesn't build again for: nothing in it is seen before.
  static ValueListenable<bool> showsOf(BuildContext context) =>
      _of(context)?._whole ?? const AlwaysStoppedAnimation(true);

  // A part takes its turns from the opening it came in.
  @override
  bool updateShouldNotify(Opens oldWidget) => false;
}

/// Whether the turn of a [part] of what opens has come ([Opens]): true from
/// the first in what doesn't open in turn.
bool useTurn(Part part) {
  final context = useContext();
  final opening = useMemoized(() => Opens._of(context));
  final came = useState(opening == null);
  useEffect(() => opening?._ask(part, () => came.value = true), const []);
  return came.value;
}

/// A [part] of what opens: [child] once its turn comes ([useTurn]), and until
/// then the room it takes, [height] tall, or all there is.
class InTurn extends HookWidget {
  const InTurn({
    super.key,
    required this.part,
    this.height,
    required this.child,
  });

  final Part part;
  final double? height;
  final Widget child;

  @override
  Widget build(BuildContext context) =>
      useTurn(part) ? child : SizedBox(width: double.infinity, height: height);
}

/// [child], what comes in turn of a view that shows at once, as the phone's
/// chat slides in with its head and its box (A692): it fades in once all of
/// what shows is there ([Opens]), from the press as a view does
/// ([Opening.fadeOf]), so none of it is seen as it comes, nor takes a touch
/// or a key meanwhile. There
/// from the first in what doesn't open in turn, and where it isn't [fades],
/// as on the desktop, whose whole view comes in once it's there.
class ShowsWhole extends HookWidget {
  const ShowsWhole({super.key, this.fades = true, required this.child});

  final bool fades;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    final motion = Motion.of(context);
    final opening = useMemoized(() => Opens._of(context));
    final shows = useValueListenable(
      opening?._whole ?? const AlwaysStoppedAnimation(true),
    );
    final fade = useMemoized(() => opening?.fadeOf(motion) ?? motion.medium, [
      shows,
    ]);
    final unseen = fades && !shows;
    return IgnorePointer(
      ignoring: unseen,
      child: ExcludeFocus(
        excluding: unseen,
        child: AnimatedOpacity(
          opacity: unseen ? 0 : 1,
          duration: fade,
          curve: Motion.curve,
          child: child,
        ),
      ),
    );
  }
}

/// A list, [sliver], of what opens, whose rows in sight come a [stretch] of
/// the view as it's first laid out, and [then] so much each turn of its [part]
/// ([Opens]), from the edge the view stands on: a thread's from its foot up,
/// another list's from its top down, each from the place it opens at. It's as
/// long as the whole list from the first, so nothing beside it moves as its
/// rows come. Once they're all there, it's the list alone.
class SliverInTurn extends SingleChildRenderObjectWidget {
  const SliverInTurn({
    super.key,
    required this.part,
    required this.stretch,
    double? then,
    required Widget sliver,
  }) : then = then ?? stretch,
       super(child: sliver);

  final Part part;

  /// How much of the view comes first, with what holds the list, and in each
  /// turn after that: what a frame can build of it, by its part's
  /// [Part.share].
  final double stretch;
  final double then;

  @override
  RenderObject createRenderObject(BuildContext context) =>
      _RenderSliverInTurn(Opens._of(context), part, stretch, then);
}

class _RenderSliverInTurn extends RenderProxySliver {
  _RenderSliverInTurn(this._opening, this._part, double stretch, this._then)
    : _reach = _opening == null ? null : stretch;

  final Opening? _opening;
  final Part _part;
  final double _then;

  /// How far into the view its rows stand; null once they all do, with those
  /// the list builds past it.
  double? _reach;
  VoidCallback? _takeBack;

  void _comes() {
    _takeBack = null;
    if (_reach case final reach?) _reach = reach + _then;
    markNeedsLayout();
  }

  void _comesWhole() {
    _takeBack = null;
    _reach = null;
    markNeedsLayout();
  }

  @override
  void detach() {
    _takeBack?.call();
    _takeBack = null;
    super.detach();
  }

  @override
  void attach(PipelineOwner owner) {
    super.attach(owner);
    // Its turns go on from where they were.
    if (_reach != null) markNeedsLayout();
  }

  @override
  void performLayout() {
    final constraints = this.constraints;
    final sight = constraints.remainingPaintExtent;
    final reach = _reach;
    if (reach == null || sight == 0) return super.performLayout();
    _takeBack ??= reach < sight
        ? _opening!._ask(_part, _comes)
        : _opening!._ask(Part.unseen, _comesWhole);
    final child = this.child!;
    child.layout(
      constraints.copyWith(
        cacheOrigin: 0,
        remainingPaintExtent: math.min(reach, sight),
        remainingCacheExtent: math.min(reach, sight),
      ),
      parentUsesSize: true,
    );
    final rows = child.geometry!;
    final extent = rows.scrollExtent;
    geometry = rows.scrollOffsetCorrection != null
        ? rows
        : SliverGeometry(
            scrollExtent: extent,
            paintOrigin: rows.paintOrigin,
            paintExtent: calculatePaintOffset(constraints, from: 0, to: extent),
            maxPaintExtent: math.max(extent, rows.maxPaintExtent),
            cacheExtent: calculateCacheOffset(constraints, from: 0, to: extent),
            hasVisualOverflow: rows.hasVisualOverflow,
          );
  }
}
