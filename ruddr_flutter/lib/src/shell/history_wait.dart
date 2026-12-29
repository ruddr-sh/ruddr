import 'package:flutter/foundation.dart' show ValueListenable;
import 'package:flutter/widgets.dart';
import 'package:flutter_hooks/flutter_hooks.dart';

import '../model/chat.dart';
import '../theme/motion.dart';
import 'on_its_way.dart';
import 'thread_state.dart';

/// Why a chat's history is still on its way, as the app tells it cheaply
/// (L100). That the server can't be reached the window's foot says, for
/// the whole app (loading.md).
enum HistoryWait {
  /// The newest page is on its way, or the part of the chat the thread
  /// opens at (A106).
  reading,

  /// The newest page failed, and is asked for again at the thread's
  /// [Thread.retryAt].
  server,

  /// The read of what it opens with failed, its archived chat's model or a
  /// member's fill ([Thread.failed]), and is read again as you ask (A182).
  failed,
}

/// How many of a view's heights may stand above it before the page before
/// what it read is asked for (S598): two screens ahead of you, so that the
/// page comes before you reach it.
const historyScreensAhead = 2;

/// How near the top of what a view read its agent's face stands for the
/// page on its way before it (S598): only where you reach the top before
/// the page comes.
const historyFaceReach = 600.0;

/// Whether you hold the thumb of the thread that draws what's under it
/// ([of]): held, nothing in it reads a page ahead of you, its history's
/// pages and a run's rest alike, since letting it go opens the thread
/// wherever it went at once (A106). Told again as you let go.
class ThumbHeld extends InheritedWidget {
  const ThumbHeld({super.key, required this.held, required super.child});

  final ValueListenable<bool> held;

  /// Whether the thumb of the thread around [context] is held, as it
  /// changes; null where no thread's view stands around it.
  static ValueListenable<bool>? of(BuildContext context) =>
      context.dependOnInheritedWidgetOfExactType<ThumbHeld>()?.held;

  @override
  bool updateShouldNotify(ThumbHeld oldWidget) => held != oldWidget.held;
}

/// What, if anything, keeps [thread]'s history on its way, the first that
/// holds of: a failed read waiting to be asked again; the page before
/// what it holds while [readsOlder], as you scrolled up to its top for it
/// (L104); the read of what it opens with that failed and waits for you to
/// ask again (A182); and its newest page on its way, its archived chat's
/// model read again as you asked after its read failed (A182), or the part
/// of the chat it opens at far from what it holds (A106); none once it
/// ended.
HistoryWait? historyWaitOf(Thread thread, {required bool readsOlder}) =>
    switch (thread) {
      Thread(ended: _?) => null,
      Thread(retryAt: _?) => HistoryWait.server,
      _ when readsOlder => HistoryWait.reading,
      Thread(failed: _?) => HistoryWait.failed,
      Thread(loaded: false) ||
      Thread(opening: true) ||
      Thread(rereads: true) => HistoryWait.reading,
      _ => null,
    };

/// How a thread's history comes in under its agent's face (design page
/// 57; L323, L324), a chat's, a page's or a decision's alike: what
/// [useHistoryFace] gives the view that draws it.
final class HistoryFace {
  const HistoryFace._({
    required this.middle,
    required this.top,
    required this.risesBy,
    required this.leaving,
  });

  /// What the face in its middle says while it draws none of its history,
  /// once its wait has held [onItsWayAfter], or at once for a read that
  /// failed: for [WaitsFor] with [WaitsFor.rises], around what scrolls.
  final ViewWait? middle;

  /// The face where older history will come, at the top of what scrolls,
  /// while it's on its way; null for none.
  final Widget? top;

  /// How the piece known by a key comes in: hidden while the face stands
  /// over it, and rising in as it goes ([RisesIn]); null for one that was
  /// there.
  final Animation<double>? Function(String key) risesBy;

  /// The face that stood at its [top], as it rises from where it stood
  /// and fades: over what scrolls, filling it, as in a [Stack]'s
  /// [Positioned.fill].
  final Widget leaving;
}

/// How [chat]'s face stands for a thread's [history], the keys of the
/// pieces it draws, the oldest first, while [wait] holds (design page 57):
/// with none of it drawn yet, in its [middle], "Reading the history", or
/// once the read of what it opens with [failed], why, the words reading
/// [again]; else at its top, where older history will come. What comes
/// while the face stands waits under it, out of sight, and rises in as it
/// leaves, the face rising ahead of it, over [Motion.long].
///
/// Not [middle], as a card, which has none, the face stands at its top
/// with none of it drawn too. Once the face stood in its middle in a wait,
/// the rest of that wait, as the part it opens at reads on, says nothing
/// more, rather than a second face at its top.
HistoryFace useHistoryFace({
  required ChatId? chat,
  required HistoryWait? wait,
  required Object? failed,
  required VoidCallback again,
  required List<String> history,
  bool middle = true,
}) {
  final context = useContext();
  final onItsWay = useOnItsWay(wait);
  final bare = history.isEmpty;
  // What a face with none of its history drawn yet says: once its wait has
  // held [onItsWayAfter], or at once for a read that failed, whose words
  // read it again (A182; loading.md).
  final ViewWait? said = switch ((bare, wait, failed)) {
    (false, _, _) || (_, null, _) => null,
    (true, HistoryWait.failed, final error?) => ViewFailed.of(
      "Couldn't read the history",
      error,
      again: again,
    ),
    (true, _, _) => const ViewReading('Reading the history'),
  };
  final saysNow = said != null && (onItsWay != null || said is ViewFailed);
  final stoodInMiddle = useRef(false);
  if (wait == null) {
    stoodInMiddle.value = false;
  } else if (middle && saysNow) {
    stoodInMiddle.value = true;
  }
  // At its top, over what it reads; a read that failed with some of it
  // drawn is the face's with none drawn to say (A182).
  final ViewWait? top = switch (said) {
    final said? when !middle => saysNow ? said : null,
    _
        when !bare &&
            !stoodInMiddle.value &&
            onItsWay != null &&
            onItsWay != HistoryWait.failed =>
      const ViewReading('Reading the history'),
    _ => null,
  };
  // Whether a face stands for its history now, in its middle or at its
  // top: what comes while it does waits under it, out of sight, and rises
  // in as it leaves (design page 57, 1 to 3).
  final faced = top != null || (middle && saysNow);
  final long = Motion.of(context).long;
  final rise = useAnimationController(duration: long, initialValue: 1);
  rise.duration = long;
  final rising = useMemoized(() => Motion.curved(rise), [rise]);
  useEffect(() => rising.dispose, [rising]);
  // The history it drew as the face came, and what came in above that,
  // the oldest first, which rises in as the face goes.
  final heldAsFaced = useRef<Set<String>?>(null);
  final risers = useRef(const <String>{});
  Set<String> cameAbove(Set<String> held) => {
    ...history.takeWhile((key) => !held.contains(key)),
  };
  if (faced) {
    risers.value = cameAbove(heldAsFaced.value ??= history.toSet());
  } else if (heldAsFaced.value case final held?) {
    risers.value = cameAbove(held);
    heldAsFaced.value = null;
    rise.forward(from: 0);
  }
  // The face at its top leaves from where it stands as what it read comes
  // in under it, rising its own height (design page 57, 3).
  final faces = useLeavingFaces();
  final hadTop = useRef(false);
  if (top == null && hadTop.value) faces.leave(#top, long);
  hadTop.value = top != null;
  return HistoryFace._(
    middle: middle ? said : null,
    top: switch (top) {
      final top? => faces.standing(#top, wait: top, chat: chat),
      null => null,
    },
    risesBy: (key) => !risers.value.contains(key)
        ? null
        : faced
        ? kAlwaysDismissedAnimation
        : rising,
    leaving: faces.over,
  );
}
