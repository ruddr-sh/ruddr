import 'dart:math' as math;

import 'package:flutter/foundation.dart' show ValueListenable;
import 'package:flutter/rendering.dart';
import 'package:flutter/scheduler.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_hooks/flutter_hooks.dart';
import 'package:hooks_riverpod/hooks_riverpod.dart';

/// A part of what a press opens, in the order they come ([Opening]).
enum Part {
  /// A chat's thread, its newest rows, or those it opens at.
  newest,

  /// What of its thread stands in sight over those.
  above,

  /// What its doors count.
  doors,

  /// Its head.
  head,

  /// What stands beside it, in the side panel.
  panel,

  /// The panel's rows in sight, from the first down.
  rows,

  /// What the lists build past what's in sight, which nothing waits for.
  unseen,
}

/// The window's turns ([Turns]); null for none, where all of what opens is
/// there in its first frame.
final turnsProvider = Provider<Turns?>((ref) => Turns());

/// Brings in what a press opens a part at a time, one a frame, so that no
/// frame has all of it to build and a key or a click goes in between them
/// (A687): a chat opens with its box, which takes what you type at once, and
/// what's left of it comes in the frames after ([Part]). Each [Opening] shows
/// once it's whole, over what stood there until then, so no part is seen as
/// it comes.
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
      ..addPostFrameCallback((_) {
        _now = null;
        _rest();
      })
      ..ensureVisualUpdate();
    return opening;
  }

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

/// What one press opens, a part a frame ([Turns]).
class Opening {
  Opening._(this._turns);

  final Turns _turns;
  final _waiting = <({Part part, VoidCallback comes})>[];
  final _then = <VoidCallback>[];
  final _whole = ValueNotifier(false);
  var _shows = false;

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

  /// Brings in the first of its parts that wait; whether there was one.
  bool _comes() {
    if (_waiting.isEmpty) return false;
    final first = _waiting.reduce(
      (first, each) => each.part.index < first.part.index ? each : first,
    );
    // The frame it begins to show in has that alone to do.
    if (first.part == Part.unseen && !_shows) return _shows = true;
    _waiting.remove(first);
    first.comes();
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

/// A list, [sliver], of what opens, whose rows in sight come a [stretch] of
/// the view each turn of its [part] ([Opens]), from the edge the view stands
/// on: a thread's from its foot up, another list's from its top down, each
/// from the place it opens at. It's as long as the whole list from the first,
/// so nothing beside it moves as its rows come. Once they're all there, it's
/// the list alone.
class SliverInTurn extends SingleChildRenderObjectWidget {
  const SliverInTurn({
    super.key,
    required this.part,
    this.stretch = 280,
    required Widget sliver,
  }) : super(child: sliver);

  final Part part;

  /// How much of the view comes in a turn: what a frame can build of it; null
  /// for all of it with what it stands in.
  final double? stretch;

  @override
  RenderObject createRenderObject(BuildContext context) =>
      _RenderSliverInTurn(Opens._of(context), part, stretch);
}

class _RenderSliverInTurn extends RenderProxySliver {
  _RenderSliverInTurn(this._opening, this._part, this._stretch)
    : _reach = _opening == null ? null : _stretch;

  final Opening? _opening;
  final Part _part;
  final double? _stretch;

  /// How far into the view its rows stand; null once they all do, with those
  /// the list builds past it.
  double? _reach;
  VoidCallback? _takeBack;

  void _comes() {
    _takeBack = null;
    if ((_reach, _stretch) case (final reach?, final stretch?)) {
      _reach = reach + stretch;
    }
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
