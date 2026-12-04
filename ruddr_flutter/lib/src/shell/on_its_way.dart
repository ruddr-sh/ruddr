import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/rendering.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_hooks/flutter_hooks.dart';
import 'package:hooks_riverpod/hooks_riverpod.dart';

import '../backend/backend.dart' show Refused;
import '../model/chat.dart';
import '../theme/form_factor.dart';
import '../theme/motion.dart';
import '../theme/palette.dart';
import '../theme/tokens.dart';
import '../widgets/avatar.dart';
import '../widgets/beam.dart';
import '../widgets/tip.dart';
import '../widgets/touch_target.dart';
import '../widgets/view_swap.dart';
import 'chat_avatar.dart';
import 'info_run.dart';
import 'out_of_reach.dart';
import 'time.dart';

// What every view shows while what it reads is on its way, and while it
// can't come (loading.md; design page 26, loading/p1 B): one piece, in two
// forms, an empty view's face in its middle and the line inside a view
// that shows something, and in three states, working, waiting for the
// server and failed.

/// How long a wait holds before the place where what's on its way will
/// stand says so: what comes sooner, as most does, opens no face or line in
/// to take it away again, so a quick view never flickers (L100,
/// loading.md).
const onItsWayAfter = Duration(milliseconds: 500);

/// [wait] once some wait has held for [onItsWayAfter], and for as long as
/// one holds since, whatever it waits for; null until then, and from when
/// none holds. A wait that began before what shows it, as a sheet's read
/// asked as it opened, has held for [held] as it first shows.
T? useOnItsWay<T extends Object>(T? wait, {Duration held = Duration.zero}) {
  final shown = useRef(false);
  final rebuild = useState(0);
  if (wait != null && !shown.value && held >= onItsWayAfter) {
    shown.value = true;
  }
  useEffect(() {
    if (wait == null) {
      shown.value = false;
      return null;
    }
    if (shown.value) return null;
    final timer = Timer(onItsWayAfter - held, () {
      shown.value = true;
      rebuild.value++;
    });
    return timer.cancel;
  }, [wait == null]);
  return shown.value ? wait : null;
}

/// The whole seconds from [now] to [at], at least 1 while it is ahead.
int secondsLeft(DateTime? at, DateTime now) {
  if (at == null || !at.isAfter(now)) return 0;
  return (at.difference(now).inMilliseconds / 1000).ceil();
}

/// When [secondsLeft] to [at] next drops by one after [now]; null once
/// none is ahead.
DateTime? secondsLeftChange(DateTime? at, DateTime now) {
  if (at == null || !at.isAfter(now)) return null;
  return now.add(
    Duration(
      milliseconds: switch (at.difference(now).inMilliseconds % 1000) {
        0 => 1000,
        final rest => rest,
      },
    ),
  );
}

/// Why what a view reads isn't in (loading.md): it's on its way, or its
/// reading failed. That the server can't be reached the piece reads for
/// itself ([serverReachProvider]).
@immutable
sealed class ViewWait {
  const ViewWait();
}

/// What a view reads is on its way: [what], as "Reading ruddr's work".
final class ViewReading extends ViewWait {
  const ViewReading(this.what);

  final String what;

  @override
  bool operator ==(Object other) => other is ViewReading && other.what == what;

  @override
  int get hashCode => what.hashCode;
}

/// A view's reading failed: [words], as "Couldn't read ruddr's work", and
/// [why], in the server's own words when it gave some; [again] reads it
/// again, none for a refusal that trying again can't change.
final class ViewFailed extends ViewWait {
  const ViewFailed(this.words, {this.why, this.again});

  /// [error], a reading's, as [words] says its failure: why, and [again],
  /// unless it's a refusal trying again can't change.
  ViewFailed.of(String words, Object error, {VoidCallback? again})
    : this(
        words,
        why: whyOf(error),
        again: error is Refused && !error.passes ? null : again,
      );

  final String words;
  final String? why;
  final VoidCallback? again;
}

/// What [value], a view's reading, waits for: nothing once it has a value,
/// whatever it reads again since; its failure, as [failed] says it, with
/// why and, unless trying again can't change it, [again]; else, as while
/// it's read again after it failed, that [reading] is on its way.
ViewWait? waitOf(
  AsyncValue<Object?> value, {
  required String reading,
  required String failed,
  VoidCallback? again,
}) {
  if (value.hasValue) return null;
  if (value.error case final error? when !value.isLoading) {
    return ViewFailed.of(failed, error, again: again);
  }
  return ViewReading(reading);
}

/// Whether [value], a reading, came, failed or is on its way, with nothing
/// of what it read: for a view to watch through a `select`, so that what
/// it reads changing rebuilds it no more than its coming does.
AsyncValue<void> readingOf(AsyncValue<Object?> value) => switch (value) {
  AsyncValue(hasValue: true) => const AsyncData<void>(null),
  AsyncValue(isLoading: false, :final error?, :final stackTrace?) =>
    AsyncError<void>(error, stackTrace),
  _ => const AsyncLoading<void>(),
};

/// Why a reading failed, in the server's own words when it gave some, or
/// that it didn't answer in time; null for none to say.
String? whyOf(Object error) => switch (error) {
  Refused(:final reason) => reason,
  TimeoutException(:final duration?) =>
    "The server didn't answer in ${duration.inSeconds} s",
  _ => null,
};

/// The face where what a view reads will stand, [size] big: [chat]'s
/// agent's, as a chat's history, pages and threads show, or Ruddr's own,
/// seeded "ruddr" in the app's slate, for every other place (loading.md,
/// *Whose face*). It works while [working], as a working avatar does, or
/// stands still in its ring under reduced motion or with the window out of
/// focus; else it stands still, stuck.
class WaitFace extends StatelessWidget {
  const WaitFace({
    super.key,
    this.chat,
    this.seed = ruddrSeed,
    this.colors = AvatarPalettes.ruddr,
    required this.size,
    required this.working,
  });

  final Chat? chat;

  /// With no [chat], the face drawn: Ruddr's own, or one a place draws of
  /// its own, as New project's first face (agents.md).
  final String seed;
  final List<Color> colors;

  final double size;
  final bool working;

  /// What Ruddr's own face is seeded by.
  static const ruddrSeed = 'ruddr';

  @override
  Widget build(BuildContext context) => switch (chat) {
    final chat? => ChatAvatar(
      chat: chat,
      size: size,
      dot: false,
      moving: working,
    ),
    null => Avatar(seed: seed, colors: colors, size: size, working: working),
  };
}

/// [words] as a line under way ends them, beside a face that moves: in one
/// …, the one character the app writes (`interrupted.dart`), never three
/// dots, and never a second after words that end in one already
/// (polish.md, *3*). Each piece that moves a face beside words draws it
/// there, so no string types it.
String underWay(String words) {
  final said = words.trimRight();
  if (said.endsWith('\u2026')) return said;
  if (said.endsWith('...')) {
    return '${said.substring(0, said.length - 3)}\u2026';
  }
  return '$said\u2026';
}

/// An empty view while what it reads isn't in (design page 26's `.wait`):
/// the face in its middle, a little above it, 40 points on the desktop and
/// 48 on the phone, and under it what it reads, working. While the server
/// can't be reached the face stands still over "Waiting for the server".
/// Once the reading failed, still too, what failed and why, the words the
/// button that reads again, with its tip, unless trying again can't change
/// it; one that failed while the server couldn't be reached reads again as
/// it answers. One not [lifted] stands at the top of its room, its own
/// height, as where a thread's older history will come (design page 57, 3).
class OnItsWayFace extends HookConsumerWidget {
  const OnItsWayFace({
    super.key,
    required this.wait,
    this.chat,
    this.lifted = true,
  });

  final ViewWait wait;
  final Chat? chat;
  final bool lifted;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final palette = Palette.of(context);
    final phone = FormFactor.of(context) == FormFactor.phone;
    final wait = this.wait;
    final lost = useReadsAgainAsReached(ref, wait);
    final (working, words, why, again) = switch (wait) {
      _ when lost => (false, 'Waiting for the server', null, null),
      ViewReading(:final what) => (true, what, null, null),
      ViewFailed(:final words, :final why, :final again) => (
        false,
        words,
        why,
        again,
      ),
    };
    final wordsStyle = TextStyle(
      fontSize: phone ? FontSizes.l : FontSizes.m,
      color: again == null ? palette.ink2 : palette.ink,
      decoration: again == null ? null : TextDecoration.underline,
      decorationColor: palette.line2,
    );
    final whyStyle = TextStyle(fontSize: FontSizes.s, color: palette.ink3);
    final said = Column(
      mainAxisSize: MainAxisSize.min,
      spacing: again == null ? 6 : 4,
      children: [
        Text(
          working ? underWay(words) : words,
          style: wordsStyle,
          textAlign: TextAlign.center,
        ),
        if (why != null)
          Text(why, style: whyStyle, textAlign: TextAlign.center),
      ],
    );
    final face = Column(
      mainAxisSize: MainAxisSize.min,
      spacing: 6,
      children: [
        // The face keeps the room its working avatar draws past it in
        // (Avatar.reach), so that a view's edge right over it, as a
        // list's that it stands in the place of, never cuts its head
        // (L247).
        Padding(
          padding: const EdgeInsets.only(top: Avatar.reach, bottom: 8),
          child: WaitFace(chat: chat, size: phone ? 48 : 40, working: working),
        ),
        switch (again) {
          final again? => _Again(onTap: again, child: said),
          null => said,
        },
      ],
    );
    return lifted ? _Lifted(lift: phone ? 90 : 70, child: face) : face;
  }
}

/// Whether the server can't be reached now; and once it answers again,
/// reads [wait] again, a reading that failed while it couldn't be.
bool useReadsAgainAsReached(WidgetRef ref, ViewWait? wait) {
  final lost = ref.watch(serverReachProvider.select((reach) => reach.lost));
  final wasLost = usePrevious(lost);
  useEffect(() {
    if (wait case ViewFailed(:final again?) when wasLost == true && !lost) {
      scheduleMicrotask(again);
    }
    return null;
  }, [lost]);
  return lost;
}

/// A failed reading's words as the button that reads again (page 26's
/// `.again`), with its tip.
class _Again extends StatelessWidget {
  const _Again({required this.onTap, this.line = false, required this.child});

  final VoidCallback onTap;

  /// Whether it's a line's, which keeps its own room.
  final bool line;
  final Widget child;

  @override
  Widget build(BuildContext context) => Tip(
    tip: 'Try again',
    child: TouchTarget(
      child: Semantics(
        button: true,
        child: MouseRegion(
          cursor: SystemMouseCursors.click,
          child: GestureDetector(
            behavior: HitTestBehavior.opaque,
            onTap: onTap,
            child: line
                ? child
                : Padding(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 10,
                      vertical: 4,
                    ),
                    child: child,
                  ),
          ),
        ),
      ),
    ),
  );
}

/// [child] in the middle of the room it's given, [lift] above it, or less
/// where the room is short: page 26's `.wait`, centred over its padding at
/// its foot.
class _Lifted extends SingleChildRenderObjectWidget {
  const _Lifted({required this.lift, required Widget super.child});

  final double lift;

  @override
  RenderObject createRenderObject(BuildContext context) => _RenderLifted(lift);

  @override
  void updateRenderObject(BuildContext context, _RenderLifted renderObject) =>
      renderObject.lift = lift;
}

class _RenderLifted extends RenderShiftedBox {
  _RenderLifted(this._lift) : super(null);

  double _lift;
  set lift(double lift) {
    if (lift == _lift) return;
    _lift = lift;
    markNeedsLayout();
  }

  @override
  void performLayout() {
    final child = this.child!;
    child.layout(constraints.loosen(), parentUsesSize: true);
    size = constraints.constrain(
      Size(
        constraints.hasBoundedWidth ? constraints.maxWidth : child.size.width,
        constraints.hasBoundedHeight
            ? constraints.maxHeight
            : child.size.height + _lift,
      ),
    );
    final room = math.max(0.0, size.height - child.size.height);
    final lift = math.min(_lift, room);
    (child.parentData! as BoxParentData).offset = Offset(
      (size.width - child.size.width) / 2,
      (room - lift) / 2,
    );
  }
}

/// The line where the rest of what a view shows will stand while it's on
/// its way, inside a view that shows something (loading.md; L100): the
/// face, 14 px, working, and [what] it reads. While the server can't be
/// reached the face stands still by "Waiting for the server"; so it does
/// for a reading that failed and is asked for again at [retryAt], with the
/// seconds to it, counting down. Once a reading failed, [failed], the face
/// stands still by what failed and why, the line the button that reads
/// again, with its tip, unless trying again can't change it; one that
/// failed while the server couldn't be reached reads again as it answers.
class OnItsWayLine extends HookConsumerWidget {
  const OnItsWayLine({super.key, required this.what, this.chat, this.retryAt})
    : failed = null;

  const OnItsWayLine.failed(ViewFailed this.failed, {super.key, this.chat})
    : what = '',
      retryAt = null;

  final String what;
  final ViewFailed? failed;
  final Chat? chat;
  final DateTime? retryAt;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final retryAt = this.retryAt;
    final failed = this.failed;
    final lost = useReadsAgainAsReached(ref, failed);
    final now = useTime(
      ref.watch(clockProvider),
      (now) => secondsLeftChange(retryAt, now),
    );
    final (working, words, detail) = switch ((retryAt, failed)) {
      (final at?, _) => (
        false,
        'Waiting for the server',
        'trying again in ${secondsLeft(at, now)} s',
      ),
      _ when lost => (false, 'Waiting for the server', null),
      (_, ViewFailed(:final words, :final why)) => (false, words, why),
      _ => (true, what, null),
    };
    final line = InfoLineRow(
      face: WaitFace(chat: chat, size: 14, working: working),
      what: working ? underWay(words) : words,
      detail: switch (detail) {
        final words? => InfoDetail.plain(words),
        null => null,
      },
    );
    return switch (failed) {
      ViewFailed(:final again?) when !lost => _Again(
        onTap: again,
        line: true,
        child: line,
      ),
      _ => line,
    };
  }
}

/// A view that reads what it shows ([builder]'s), once it's in, [wait]
/// null: until then nothing for [onItsWayAfter], then [OnItsWayFace] in its
/// middle, [chat]'s face or Ruddr's, and once what it reads comes, it fades
/// in as the face fades out (motion.md, *Another view fades in*). One that
/// comes sooner shows at once, and a failed reading says so at once; a face
/// that showed stays while a wait holds, as when its failed reading is read
/// again (A182). Both fill the room they're given, unless not [expand]ed;
/// the face stands in its [frame], when it has one, such as what the view
/// keeps over it while it waits.
///
/// A view that [keeps] stays built while it waits, out of sight under the
/// face, as the rail's lists do, whose scroll measures what it lays out: it
/// takes the room it's given, as though alone, and the face stands over it.
///
/// A view whose history [rises] in under its face, as a chat's thread
/// (design page 57; L323), stays built and in sight while it waits, so that
/// what it shows that isn't history, as its live line, stays; its own
/// pieces rise in as they come ([RisesIn]). Once the wait ends, the face
/// rises ahead of them and leaves at the top as it fades, over
/// [Motion.long] on the one curve ([FaceLeaves]).
class WaitsFor extends HookWidget {
  const WaitsFor({
    super.key,
    required this.wait,
    this.chat,
    this.expand = true,
    this.frame,
    this.keeps = false,
    this.rises = false,
    required this.builder,
  });

  final ViewWait? wait;
  final Chat? chat;
  final bool expand;
  final Widget Function(Widget face)? frame;
  final bool keeps;
  final bool rises;
  final WidgetBuilder builder;

  @override
  Widget build(BuildContext context) {
    final wait = this.wait;
    final long = useOnItsWay(wait) != null;
    final faced = useRef(false);
    final face = switch (wait) {
      final wait? when long || wait is ViewFailed || faced.value =>
        KeyedSubtree(
          key: const ValueKey(#face),
          child: switch ((frame, OnItsWayFace(wait: wait, chat: chat))) {
            (final frame?, final face) => frame(face),
            (null, final face) => face,
          },
        ),
      _ => null,
    };
    final hadFace = faced.value;
    faced.value = face != null;
    if (rises) {
      return _RisesView(
        face: face,
        view: Builder(builder: builder),
      );
    }
    if (keeps) {
      return _KeepsView(
        waits: wait != null,
        hadFace: hadFace,
        view: Builder(builder: builder),
        face: ViewSwap(
          rise: 0,
          child: face ?? const SizedBox.shrink(key: ValueKey(#none)),
        ),
      );
    }
    return ViewSwap(
      rise: 0,
      expand: expand,
      child:
          face ??
          // Blank, as it was, until the face shows; what comes sooner takes
          // its place at once, the same view.
          KeyedSubtree(
            key: const ValueKey(#view),
            child: wait == null ? Builder(builder: builder) : const SizedBox(),
          ),
    );
  }
}

/// [WaitsFor]'s [view] that it keeps built while it [waits], out of sight,
/// and its [face] over it: once the wait ends it fades in as the face
/// fades out, when it [hadFace], else shows at once, as what comes sooner
/// does.
class _KeepsView extends HookWidget {
  const _KeepsView({
    required this.waits,
    required this.hadFace,
    required this.view,
    required this.face,
  });

  final bool waits;
  final bool hadFace;
  final Widget view;
  final Widget face;

  @override
  Widget build(BuildContext context) {
    final medium = Motion.of(context).medium;
    final shows = useAnimationController(
      duration: medium,
      initialValue: waits ? 0 : 1,
    );
    shows.duration = medium;
    final fading = useMemoized(() => Motion.curved(shows), [shows]);
    useEffect(() => fading.dispose, [fading]);
    useEffect(() {
      if (waits) {
        shows.value = 0;
      } else if (hadFace) {
        shows.forward();
      } else {
        shows.value = 1;
      }
      return null;
    }, [waits]);
    return Stack(
      fit: StackFit.passthrough,
      children: [
        FadeTransition(opacity: fading, child: view),
        Positioned.fill(child: face),
      ],
    );
  }
}

/// How far what a view read rises as it fades in under its face (design
/// page 57, 2), in points.
const historyRise = 12.0;

/// [child], a piece of what a view read, as it comes in under its face
/// (design page 57, 2): from nothing, [historyRise] below its place, as
/// [rise] is 0, to whole at its place, as it is 1.
class RisesIn extends StatelessWidget {
  const RisesIn({super.key, required this.rise, required this.child});

  final Animation<double> rise;
  final Widget child;

  @override
  Widget build(BuildContext context) => FadeTransition(
    opacity: rise,
    child: AnimatedBuilder(
      animation: rise,
      builder: (context, child) => Transform.translate(
        offset: Offset(0, historyRise * (1 - rise.value)),
        child: child,
      ),
      child: child,
    ),
  );
}

/// [face], a view's face, as it leaves ahead of what it read (design page
/// 57, 1 and 3): standing at its place as [leave] is 0, risen [by] of the
/// room it stands in and gone, as it is 1, fading as it goes.
class FaceLeaves extends StatelessWidget {
  const FaceLeaves({
    super.key,
    required this.leave,
    required this.by,
    required this.face,
  });

  final Animation<double> leave;

  /// How far it rises, from the height of the room it stands in.
  final double Function(double height) by;
  final Widget face;

  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, room) => FadeTransition(
      opacity: ReverseAnimation(leave),
      child: AnimatedBuilder(
        animation: leave,
        builder: (context, face) => Transform.translate(
          offset: Offset(
            0,
            -leave.value * by(room.hasBoundedHeight ? room.maxHeight : 0),
          ),
          child: face,
        ),
        child: face,
      ),
    ),
  );
}

/// [WaitsFor]'s [view], whose history [rises] in under its [face]: the view
/// in sight throughout, the face over it while it waits, and once the wait
/// ends, the face that stood rising half the view's height, so that it
/// leaves at the top from its middle, as it fades, over [Motion.long].
class _RisesView extends HookWidget {
  const _RisesView({required this.face, required this.view});

  final Widget? face;
  final Widget view;

  @override
  Widget build(BuildContext context) {
    final long = Motion.of(context).long;
    final leave = useAnimationController(duration: long);
    leave.duration = long;
    final leaving = useMemoized(() => Motion.curved(leave), [leave]);
    useEffect(() => leaving.dispose, [leaving]);
    // The face that stood last, which rises as the wait ends.
    final stood = useRef<Widget?>(null);
    final rebuild = useState(0);
    useEffect(() {
      void gone(AnimationStatus status) {
        if (!status.isCompleted || stood.value == null) return;
        stood.value = null;
        rebuild.value++;
      }

      leave.addStatusListener(gone);
      return () => leave.removeStatusListener(gone);
    }, [leave]);
    final face = this.face;
    if (face != null) {
      stood.value = face;
      if (leave.value != 0) leave.value = 0;
    } else if (stood.value != null && leave.isDismissed) {
      leave.forward();
      // Under reduced motion it has gone already.
      if (leave.isCompleted) stood.value = null;
    }
    final shown = face ?? stood.value;
    return Stack(
      fit: StackFit.passthrough,
      children: [
        view,
        Positioned.fill(
          child: ClipRect(
            child: ViewSwap(
              rise: 0,
              child: switch (shown) {
                final shown? => KeyedSubtree(
                  key: const ValueKey(#face),
                  child: FaceLeaves(
                    leave: leaving,
                    by: (height) => height / 2,
                    face: shown,
                  ),
                ),
                null => const SizedBox.shrink(key: ValueKey(#none)),
              },
            ),
          ),
        ),
      ],
    );
  }
}
