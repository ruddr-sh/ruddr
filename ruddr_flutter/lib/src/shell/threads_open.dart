import 'dart:async';

import 'package:flutter/foundation.dart' show ValueGetter, immutable;
import 'package:flutter_hooks/flutter_hooks.dart';
import 'package:hooks_riverpod/hooks_riverpod.dart';

/// A thread open on the screen, as the view that draws it says.
@immutable
class OpenThread {
  const OpenThread._(this.name, {required this.drawn, required this._holds});

  /// What a call names it by ([CallItem.threads]).
  final String name;

  /// Whether its newest words were drawn, as its view last built.
  final bool drawn;

  final ValueGetter<bool> _holds;

  /// Whether its newest words are there now: drawn, and as the server has
  /// them, none come since that the view has yet to build for.
  bool get current => drawn && _holds();
}

/// The threads that stand open on the screen, each as the view that draws it
/// says so itself, by what each view is known by (A674): a chat's conversation
/// while nothing covers it, a decision's and a page's note's while its card is
/// open, and a side thread's while its card is the one you're in (threads.md).
/// It's what every call goes by, whether you've seen it, here and on the
/// server ([AppPlace.reads]).
final threadsOpenProvider =
    NotifierProvider<ThreadsOpen, Map<Object, OpenThread>>(ThreadsOpen.new);

class ThreadsOpen extends Notifier<Map<Object, OpenThread>> {
  @override
  Map<Object, OpenThread> build() => const {};

  /// [view] draws [thread], or none.
  void _shows(Object view, OpenThread? thread) {
    if (!ref.mounted || thread == null && !state.containsKey(view)) return;
    state = {
      for (final MapEntry(:key, :value) in state.entries)
        if (key != view) key: value,
      view: ?thread,
    };
  }
}

/// Says that the view which calls it draws the thread named [name], whole and
/// in sight, whether or not you're in front; null while it draws none. Its
/// newest words are [drawn], or still to come to it, and [holds] says whether
/// they are its newest still, asked as a call comes, before the view builds for
/// what came with it. It says so as it comes, as that turns and as it goes, and
/// from the moment it's gone it holds none, whatever asks before it's said.
void useOpenThread(
  WidgetRef ref,
  String? name, {
  required bool drawn,
  required ValueGetter<bool> holds,
}) {
  final context = useContext();
  final view = useMemoized(Object.new);
  final latest = useRef(holds)..value = holds;
  final open = ref.read(threadsOpenProvider.notifier);
  // After the tree builds, which no provider changes in.
  useEffect(() {
    final thread = name == null
        ? null
        : OpenThread._(
            name,
            drawn: drawn,
            holds: () => context.mounted && latest.value(),
          );
    scheduleMicrotask(() => open._shows(view, thread));
    return null;
  }, [open, name, drawn]);
  useEffect(
    () =>
        () => scheduleMicrotask(() => open._shows(view, null)),
    [open],
  );
}
