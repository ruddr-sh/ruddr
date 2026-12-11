import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_hooks/flutter_hooks.dart';

/// Whether what stands under it is on show (A280): a page, a review or a
/// decision in the side panel while its kind shows, in a panel that isn't
/// on its way out, and on the phone while nothing stands over it. Only then
/// is what it shows seen, its replies read, Ctrl heard and Escape taken.
/// What reads it reads it where it uses it ([of], [now], [useOnShow],
/// [OnShowHeard]), so that its turning builds those alone, never the
/// code's lines or the margin's rows around them. What stands under it is
/// on show while it is [active] and each one around it is, as a kind of
/// the panel and the decision Decisions shows in it; outside any, it is.
class OnShow extends StatefulWidget {
  const OnShow({super.key, required this.active, required this.child});

  /// Whether what stands under it is on show, as far as this one says.
  final bool active;

  final Widget child;

  /// Whether what stands over [context] is on show, [context] building
  /// again as that turns.
  static bool of(BuildContext context) =>
      context.dependOnInheritedWidgetOfExactType<_OnShowScope>()?.active ??
      true;

  /// Whether what stands over [context] is on show now, for what reads it
  /// as it acts, as a key or a callback does: [context] builds nothing as
  /// it turns.
  static bool now(BuildContext context) => _shownOf(context).value;

  /// Whether what stands over [context] is on show, as it turns, which
  /// [context] doesn't build again for.
  static ValueListenable<bool> _shownOf(BuildContext context) =>
      context.getInheritedWidgetOfExactType<_OnShowScope>()?.shown ?? _always;

  /// What stands outside any, which is on show.
  static final ValueListenable<bool> _always = ValueNotifier(true);

  @override
  State<OnShow> createState() => _OnShowState();
}

class _OnShowState extends State<OnShow> {
  final _shown = ValueNotifier(true);

  @override
  void dispose() {
    _shown.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final active = widget.active && OnShow.of(context);
    _shown.value = active;
    return _OnShowScope(active: active, shown: _shown, child: widget.child);
  }
}

/// Whether what stands under an [OnShow] is on show, for what reads it to
/// build again as it turns ([active]), or to hear it turn while it has
/// something to do then ([shown]).
class _OnShowScope extends InheritedWidget {
  const _OnShowScope({
    required this.active,
    required this.shown,
    required super.child,
  });

  final bool active;
  final ValueListenable<bool> shown;

  @override
  bool updateShouldNotify(_OnShowScope oldWidget) =>
      active != oldWidget.active || shown != oldWidget.shown;
}

/// Whether what stands over the widget that calls it is on show
/// ([OnShow]), that widget building again as it turns only while it
/// [listens]: one with nothing to do as what it stands in comes on show,
/// as a card whose replies are all read, builds nothing as it turns, as
/// [OnShow.of] would have it do for as long as it stood (A280).
bool useOnShow({required bool listens}) => use(_OnShowHook(listens));

class _OnShowHook extends Hook<bool> {
  const _OnShowHook(this.listens);

  final bool listens;

  @override
  _OnShowHookState createState() => _OnShowHookState();
}

class _OnShowHookState extends HookState<bool, _OnShowHook> {
  /// What it listens to now, while it listens.
  ValueListenable<bool>? _heard;

  void _turned() => setState(() {});

  @override
  bool build(BuildContext context) {
    final shown = OnShow._shownOf(context);
    final heard = hook.listens ? shown : null;
    if (!identical(heard, _heard)) {
      _heard?.removeListener(_turned);
      _heard = heard?..addListener(_turned);
    }
    return shown.value;
  }

  @override
  void dispose() => _heard?.removeListener(_turned);
}

/// [child], telling [onChanged] as what stands over it comes on show or
/// goes off it ([OnShow]), for a pane that acts as it does, as one that
/// marks what it shows seen once it shows: only this builds again as it
/// turns, never [child].
class OnShowHeard extends StatefulWidget {
  const OnShowHeard({super.key, required this.onChanged, required this.child});

  final ValueChanged<bool> onChanged;
  final Widget child;

  @override
  State<OnShowHeard> createState() => _OnShowHeardState();
}

class _OnShowHeardState extends State<OnShowHeard> {
  /// Whether it stood on show as it last heard.
  bool? _was;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final active = OnShow.of(context);
    final was = _was;
    _was = active;
    if (was != null && was != active) widget.onChanged(active);
  }

  @override
  Widget build(BuildContext context) => widget.child;
}
