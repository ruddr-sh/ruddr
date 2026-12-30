import 'dart:async';

import 'package:flutter/widgets.dart';
import 'package:flutter_hooks/flutter_hooks.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'window_frame.dart';

/// How long nobody can see the window before Ruddr rests, so that one you
/// minimise for a moment goes on as it was: what comes as you're back, each
/// chat that wrote read again, costs more than a short rest spares.
const restsAfter = Duration(minutes: 5);

/// Whether Ruddr rests: its window has been minimised, or closed while Ruddr
/// goes on by the clock, for [restsAfter], or its app put away on a phone. It
/// then hears none of what only its views show, the chats' lines, and has it
/// all as you come back (A653). A window without the focus never rests, since
/// it may stand in sight on another screen; and what calls you never does:
/// Needs you, the calls, the counts and what a notification says.
final appRestsProvider = NotifierProvider<AppRests, bool>(AppRests.new);

class AppRests extends Notifier<bool> {
  Timer? _soon;

  @override
  bool build() {
    ref.onDispose(() => _soon?.cancel());
    return false;
  }

  /// Nobody can see the window from now on, or, not [unseen], you can again.
  set unseen(bool unseen) {
    if (unseen) {
      _soon ??= Timer(restsAfter, () => state = true);
      return;
    }
    _soon?.cancel();
    _soon = null;
    if (state) state = false;
  }
}

/// Tells [appRestsProvider] whether anybody can see the window, as the system
/// and the window say it.
void useAppRests(WidgetRef ref) {
  final closed = ref.watch(windowFrameProvider)?.closed;
  void look() => ref.read(appRestsProvider.notifier).unseen =
      (closed?.value ?? false) ||
      switch (WidgetsBinding.instance.lifecycleState) {
        AppLifecycleState.hidden ||
        AppLifecycleState.paused ||
        AppLifecycleState.detached => true,
        AppLifecycleState.resumed ||
        AppLifecycleState.inactive ||
        null => false,
      };
  useOnAppLifecycleStateChange((_, _) => look());
  useEffect(() {
    closed?.addListener(look);
    look();
    return () => closed?.removeListener(look);
  }, [closed]);
}
