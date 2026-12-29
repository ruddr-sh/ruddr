import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'decisions_state.dart' show panelOwnerProvider;

// Which side of the window you last acted on, for Ctrl+F to find where you
// last were (A550; small-r7/p2; doors/p1 A).

/// Whether you last acted in the side panel, as by opening a list there by
/// its door or its key, or by a click or a key in it, rather than in what it
/// stands beside: in a chat you just opened, not yet.
final actedInPanelProvider = NotifierProvider<ActedInPanel, bool>(
  ActedInPanel.new,
);

class ActedInPanel extends Notifier<bool> {
  @override
  bool build() {
    ref.watch(panelOwnerProvider);
    return false;
  }

  /// You acted in the panel, or beside it.
  void acted({required bool inPanel}) => state = inPanel;
}

/// [child], where each press and each key you type tells that you last acted
/// there: in the side panel when [inPanel] ([actedInPanelProvider]).
class ActsHere extends ConsumerWidget {
  const ActsHere({super.key, required this.inPanel, required this.child});

  final bool inPanel;
  final Widget child;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    void acted() =>
        ref.read(actedInPanelProvider.notifier).acted(inPanel: inPanel);
    return Listener(
      behavior: HitTestBehavior.translucent,
      onPointerDown: (_) => acted(),
      child: Focus(
        canRequestFocus: false,
        skipTraversal: true,
        onKeyEvent: (_, event) {
          if (event is! KeyUpEvent && _types(event)) acted();
          return KeyEventResult.ignored;
        },
        child: child,
      ),
    );
  }

  /// Whether [event] writes or erases, rather than being a key of the
  /// window's, as Ctrl+F itself, or one of those held for it.
  static bool _types(KeyEvent event) {
    final keys = HardwareKeyboard.instance;
    return !keys.isControlPressed &&
        !keys.isMetaPressed &&
        (event.character != null ||
            event.logicalKey == LogicalKeyboardKey.backspace) &&
        event.logicalKey != LogicalKeyboardKey.escape;
  }
}
