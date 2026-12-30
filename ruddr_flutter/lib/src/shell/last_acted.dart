import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'decisions_state.dart' show SidePanelNotifier, panelOwnerProvider;

// Which side of the window you last acted on, for Ctrl+F to find where you
// last were (A550; small-r7/p2; doors/p1 A), and for Escape to go up a level
// there with Threads in its lane beside the panel (threads.md, *A lane on a
// wide window*).

/// A side of the window you act in: the chat, or what else the chat area
/// shows, the side panel, or Threads' lane between the two.
enum ActedIn { chat, panel, lane }

/// The side of the window the keys act in, Ctrl+F and Escape: where what you
/// last opened or pressed is, in a chat you just opened, the chat. What opens
/// something says so itself, whatever opened it ([SidePanelNotifier]), after
/// your press where that was ([ActsHere]). In Threads it's [ActedIn.lane],
/// while it shares the panel too, as the window's width takes it from the one
/// to the other and back.
final actedInProvider = NotifierProvider<LastActed, ActedIn>(LastActed.new);

class LastActed extends Notifier<ActedIn> {
  @override
  ActedIn build() {
    ref.watch(panelOwnerProvider);
    return ActedIn.chat;
  }

  /// You acted [within] a side, or in Threads, wherever it stands.
  void acted(ActedIn within) => state = within;
}

/// [child], where each press and each key you type tells that you last acted
/// [within] that side ([actedInProvider]).
class ActsHere extends ConsumerWidget {
  const ActsHere({super.key, required this.within, required this.child});

  final ActedIn within;
  final Widget child;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    void acted() => ref.read(actedInProvider.notifier).acted(within);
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
