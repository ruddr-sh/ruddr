import 'package:flutter/foundation.dart' show ValueListenable;
import 'package:flutter/widgets.dart';

/// Has what starts to move in [child] be at its end at once while it's [still], as
/// under reduced motion (`Motion.of`): what's brought up to date out of sight (A811).
///
/// What reads it as it turns still isn't told, as it holds only for what builds from
/// then on; as it ends, those that built meanwhile build again, and no other.
class Still extends InheritedWidget {
  const Still({super.key, required this.still, required super.child});

  final ValueListenable<bool> still;

  /// Whether what stands over [context] is still now, which builds again once it no
  /// longer is.
  static bool of(BuildContext context) {
    final scope = context.getElementForInheritedWidgetOfExactType<Still>();
    if (scope == null || !(scope.widget as Still).still.value) return false;
    context.dependOnInheritedElement(scope);
    return true;
  }

  @override
  bool updateShouldNotify(Still oldWidget) => false;

  @override
  InheritedElement createElement() => _StillElement(this);
}

class _StillElement extends InheritedElement {
  _StillElement(Still super.widget) {
    widget.still.addListener(_turned);
  }

  @override
  Still get widget => super.widget as Still;

  /// Whether it ended, and those that built meanwhile are still to hear it.
  var _ended = false;

  void _turned() {
    if (widget.still.value) return;
    _ended = true;
    markNeedsBuild();
  }

  @override
  void update(Still newWidget) {
    final was = widget.still;
    if (!identical(was, newWidget.still)) {
      was.removeListener(_turned);
      newWidget.still.addListener(_turned);
      _ended |= was.value && !newWidget.still.value;
    }
    super.update(newWidget);
  }

  @override
  Widget build() {
    if (_ended) {
      _ended = false;
      notifyClients(widget);
    }
    return super.build();
  }

  @override
  void updateDependencies(Element dependent, Object? aspect) =>
      setDependencies(dependent, true);

  @override
  void notifyDependent(Still oldWidget, Element dependent) {
    if (getDependencies(dependent) != true) return;
    setDependencies(dependent, false);
    dependent.didChangeDependencies();
  }

  @override
  void unmount() {
    widget.still.removeListener(_turned);
    super.unmount();
  }
}
