import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_hooks/flutter_hooks.dart';

/// Whether what stands under it is on show (A280): a page, a review or a
/// decision in the side panel while its kind shows, in a panel that isn't
/// on its way out, and on the phone while nothing stands over it. Only then
/// is Ctrl heard and Escape taken. What it shows is seen, its replies read
/// and its versions, only while it is on show with you in front, your hand on
/// it lately, as the app's root says ([inSight]; A450; S838), so that nothing
/// is read by a window nobody is at, nor while a call about it goes to your
/// phone. What reads it reads it where it uses it
/// ([of], [now], [seenOf], [seenNow], [useSeen], [OnShowHeard]), so that
/// its turning builds those alone, never the code's lines or the margin's
/// rows around them. What stands under it is on show while it is [active]
/// and each one around it is, as a kind of the panel and the decision
/// Decisions shows in it; outside any, it is, and is seen.
class OnShow extends StatefulWidget {
  const OnShow({
    super.key,
    required this.active,
    this.inSight,
    required this.child,
  });

  /// Whether what stands under it is on show, as far as this one says.
  final bool active;

  /// Whether you're in front with your hand on it lately, as the app's root
  /// tells it: what stands under it is seen only while you are, as well as on
  /// show.
  final ValueListenable<bool>? inSight;

  final Widget child;

  /// Whether what stands over [context] is on show, [context] building
  /// again as that turns.
  static bool of(BuildContext context) =>
      InheritedModel.inheritFrom<_OnShowScope>(
        context,
        aspect: _Turns.shown,
      )?.active ??
      true;

  /// Whether what stands over [context] is on show now, for what reads it
  /// as it acts, as a key or a callback does: [context] builds nothing as
  /// it turns.
  static bool now(BuildContext context) => shownIn(context).value;

  /// Whether what stands over [context] is seen: on show, with you in
  /// front. [context] builds again as that turns.
  static bool seenOf(BuildContext context) =>
      InheritedModel.inheritFrom<_OnShowScope>(
        context,
        aspect: _Turns.seen,
      )?.seen ??
      true;

  /// Whether what stands over [context] is seen now, as [seenOf] says, for
  /// what reads it as it acts, with a frame or none: [context] builds
  /// nothing as it turns.
  static bool seenNow(BuildContext context) => _seenIn(context).value;

  /// The scope over [context], which it doesn't build again for.
  static _OnShowScope? _scopeOf(BuildContext context) =>
      context.getInheritedWidgetOfExactType<_OnShowScope>();

  /// Whether what stands over [context] is on show, as it turns, which
  /// [context] doesn't build again for: a pane hears it to build only for
  /// what it missed meanwhile, in the frame it comes back in.
  static ValueListenable<bool> shownIn(BuildContext context) =>
      _scopeOf(context)?.shown ?? _always;

  /// Whether what stands over [context] is seen, as it turns, with a frame
  /// or none, which [context] doesn't build again for.
  static ValueListenable<bool> _seenIn(BuildContext context) =>
      _scopeOf(context)?.seenNow ?? _always;

  /// What stands outside any, which is on show and seen.
  static final ValueListenable<bool> _always = ValueNotifier(true);

  @override
  State<OnShow> createState() => _OnShowState();
}

class _OnShowState extends State<OnShow> {
  final _shown = ValueNotifier(true);
  final _seen = ValueNotifier(true);

  /// What it follows as it turns, without a frame: the seen of the one
  /// around it, and its own [OnShow.inSight].
  ValueListenable<bool>? _around;
  ValueListenable<bool>? _inSight;

  /// Its seen as it stands now: its own on show, the one around it's seen
  /// and [OnShow.inSight].
  void _follow() => _seen.value =
      _shown.value &&
      (_around?.value ?? true) &&
      (widget.inSight?.value ?? true);

  /// You came in front or left: it tells it at once, and builds for what
  /// builds as it turns.
  void _turned() {
    _follow();
    setState(() {});
  }

  @override
  void dispose() {
    _around?.removeListener(_follow);
    _inSight?.removeListener(_turned);
    _shown.dispose();
    _seen.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final active = widget.active && OnShow.of(context);
    final around = OnShow._seenIn(context);
    if (!identical(around, _around)) {
      _around?.removeListener(_follow);
      _around = around..addListener(_follow);
    }
    final inSight = widget.inSight;
    if (!identical(inSight, _inSight)) {
      _inSight?.removeListener(_turned);
      _inSight = inSight?..addListener(_turned);
    }
    _shown.value = active;
    _follow();
    return _OnShowScope(
      active: active,
      shown: _shown,
      seen: active && OnShow.seenOf(context) && (inSight?.value ?? true),
      seenNow: _seen,
      child: widget.child,
    );
  }
}

/// What of an [OnShow] turns for what reads it: whether it's on show, or
/// seen.
enum _Turns { shown, seen }

/// Whether what stands under an [OnShow] is on show and seen, for what
/// reads it to build again as either turns ([active], [seen]), or to hear
/// it turn while it has something to do then ([shown], [seenNow]).
class _OnShowScope extends InheritedModel<_Turns> {
  const _OnShowScope({
    required this.active,
    required this.shown,
    required this.seen,
    required this.seenNow,
    required super.child,
  });

  final bool active;
  final ValueListenable<bool> shown;
  final bool seen;
  final ValueListenable<bool> seenNow;

  @override
  bool updateShouldNotify(_OnShowScope oldWidget) =>
      active != oldWidget.active ||
      shown != oldWidget.shown ||
      seen != oldWidget.seen ||
      seenNow != oldWidget.seenNow;

  @override
  bool updateShouldNotifyDependent(
    _OnShowScope oldWidget,
    Set<_Turns> dependencies,
  ) =>
      shown != oldWidget.shown ||
      seenNow != oldWidget.seenNow ||
      (dependencies.contains(_Turns.shown) && active != oldWidget.active) ||
      (dependencies.contains(_Turns.seen) && seen != oldWidget.seen);
}

/// Whether what stands over the widget that calls it is seen ([OnShow]):
/// on show, with you in front. That widget builds again as it turns only
/// while it [listens]: one with nothing to read as it comes to be seen, as
/// a card whose replies are all read, builds nothing as it turns, as
/// [OnShow.seenOf] would have it do for as long as it stood (A280).
bool useSeen({required bool listens}) => use(_SeenHook(listens));

class _SeenHook extends Hook<bool> {
  const _SeenHook(this.listens);

  final bool listens;

  @override
  _SeenHookState createState() => _SeenHookState();
}

class _SeenHookState extends HookState<bool, _SeenHook> {
  /// What it listens to now, while it listens.
  ValueListenable<bool>? _heard;

  void _turned() => setState(() {});

  @override
  bool build(BuildContext context) {
    final seen = OnShow._seenIn(context);
    final heard = hook.listens ? seen : null;
    if (!identical(heard, _heard)) {
      _heard?.removeListener(_turned);
      _heard = heard?..addListener(_turned);
    }
    return seen.value;
  }

  @override
  void dispose() => _heard?.removeListener(_turned);
}

/// [child], telling [onChanged] as what stands over it comes on show or
/// goes off it ([OnShow]), and [onSeen] as it comes to be seen or stops
/// being, for a pane that acts as it does, as one that marks what it shows
/// seen: only this builds again as either turns, never [child].
class OnShowHeard extends StatefulWidget {
  const OnShowHeard({
    super.key,
    required this.onChanged,
    this.onSeen,
    required this.child,
  });

  final ValueChanged<bool> onChanged;
  final ValueChanged<bool>? onSeen;
  final Widget child;

  @override
  State<OnShowHeard> createState() => _OnShowHeardState();
}

class _OnShowHeardState extends State<OnShowHeard> {
  /// Whether it stood on show, and was seen, as it last heard.
  bool? _was;
  bool? _wasSeen;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final active = OnShow.of(context);
    final seen = OnShow.seenOf(context);
    final (was, wasSeen) = (_was, _wasSeen);
    _was = active;
    _wasSeen = seen;
    if (was != null && was != active) widget.onChanged(active);
    if (wasSeen != null && wasSeen != seen) widget.onSeen?.call(seen);
  }

  @override
  Widget build(BuildContext context) => widget.child;
}
