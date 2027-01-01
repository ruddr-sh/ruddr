import 'package:flutter/widgets.dart';

/// Keeps the keys and the focus from [child] while [shut], as an [ExcludeFocus]
/// does, and tells nothing under it as that turns (A811): an [ExcludeFocus] has
/// each of what it holds that takes a focus build again, which for a chat kept
/// out of sight is part of what the frame that shows it takes.
///
/// What Tab stops at passes it by while it's shut, as it does any node whose
/// descendants take none.
class FocusGate extends StatefulWidget {
  const FocusGate({super.key, required this.shut, required this.child});

  final bool shut;
  final Widget child;

  @override
  State<FocusGate> createState() => _FocusGateState();
}

class _FocusGateState extends State<FocusGate> {
  late final _node = _GateNode(shut: widget.shut);

  @override
  void didUpdateWidget(FocusGate oldWidget) {
    super.didUpdateWidget(oldWidget);
    _node.shut = widget.shut;
  }

  @override
  void dispose() {
    _node.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => Focus.withExternalFocusNode(
    focusNode: _node,
    includeSemantics: false,
    child: widget.child,
  );
}

class _GateNode extends FocusNode {
  _GateNode({required this._shut})
    : super(
        debugLabel: 'A focus gate',
        canRequestFocus: false,
        skipTraversal: true,
      );

  bool _shut;
  set shut(bool value) {
    if (value == _shut) return;
    _shut = value;
    if (value && hasFocus) {
      unfocus(disposition: UnfocusDisposition.previouslyFocusedChild);
    }
  }

  @override
  bool get descendantsAreFocusable => !_shut && super.descendantsAreFocusable;
}
