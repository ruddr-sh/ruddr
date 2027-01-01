import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/rendering.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_hooks/flutter_hooks.dart';
import 'package:hooks_riverpod/hooks_riverpod.dart';
import 'package:ruddr_client/server_lacks.dart';

import '../backend/backend.dart' show Refused;
import '../model/chat.dart';
import '../theme/form_factor.dart';
import '../theme/motion.dart';
import '../theme/palette.dart';
import '../theme/tokens.dart';
import '../widgets/avatar.dart';
import '../widgets/beam.dart';
import '../widgets/reported.dart';
import '../widgets/tip.dart';
import '../widgets/touch_target.dart';
import '../widgets/view_swap.dart';
import 'chat_avatar.dart';
import 'copy_well.dart';
import 'info_run.dart';
import 'older_ruddr.dart';
import 'out_of_reach.dart';
import 'time.dart';

// What every view shows while what it reads is on its way, and while it
// can't come (loading.md; design page 26, loading/p1 B): one face, in its
// middle in an empty view, and inside a view that shows something where
// the rest will come, at the same size, leaving as it comes (design page
// 57); a fold reading its lines keeps its line. In three states, working,
// waiting for the server and failed.

/// How long a wait holds before the place where what's on its way will
/// stand says so: what comes sooner, as most does, opens no face or line in
/// to take it away again, so a quick view never flickers (L100,
/// loading.md).
const onItsWayAfter = Duration(milliseconds: 500);

/// [wait] once some wait has held for [onItsWayAfter], and for as long as
/// one holds since, whatever it waits for; null until then, and from when
/// none holds. A wait that began before what shows it, as a sheet's read
/// asked as it opened, has held for [held] as it first shows.
T? useOnItsWay<T extends Object>(T? wait, {Duration held = Duration.zero}) =>
    _useOnItsWayIn(wait, held: held);

/// [useOnItsWay] in [place], whose waits take turns: one that holds as
/// another goes, as the view that takes its place, has held since the first
/// did.
T? _useOnItsWayIn<T extends Object>(
  T? wait, {
  Duration held = Duration.zero,
  _PlaceWaits? place,
}) {
  final own = useMemoized(_PlaceWaits.new);
  // First, so that it goes last, once nothing holds it.
  useEffect(() => own.dispose, [own]);
  final waits = place ?? own;
  useListenable(waits);
  useEffect(() {
    if (wait == null) return null;
    waits.hold(held);
    return waits.release;
  }, [wait == null, waits]);
  return waits.shown ? wait : null;
}

/// Whether the waits that hold in one place have held for
/// [onItsWayAfter]: since the first of them began, while one holds, however
/// many take turns.
class _PlaceWaits extends ChangeNotifier {
  var _holds = 0;
  Timer? _timer;

  /// Whether they have.
  bool shown = false;

  /// A wait holds, having held for [held] already.
  void hold(Duration held) {
    _holds++;
    if (shown || _timer != null) return;
    if (held >= onItsWayAfter) {
      shown = true;
      return;
    }
    _timer = Timer(onItsWayAfter - held, () {
      _timer = null;
      shown = true;
      notifyListeners();
    });
  }

  /// A wait holds no more: once none does, the next starts afresh.
  void release() {
    if (--_holds > 0) return;
    _timer?.cancel();
    _timer = null;
    shown = false;
  }

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }
}

/// Where a view keyed by what it shows stands, such as the side panel's
/// review, whose state starts afresh for each: its [WaitsFor]'s wait that
/// takes the place of one whose face showed keeps the face in sight, with
/// no new [onItsWayAfter], and one that takes the place of one still on
/// its way shows its face once the first has held that long (loading.md,
/// *A view with nothing yet*; loading/p4 A). The view's own [WaitsFor],
/// [WaitsFor.placed], holds it; any other waits on its own.
class FacePlace extends StatefulWidget {
  const FacePlace({super.key, required this.child});

  final Widget child;

  @override
  State<FacePlace> createState() => _FacePlaceState();
}

class _FacePlaceState extends State<FacePlace> {
  final _waits = _PlaceWaits();

  @override
  void dispose() {
    _waits.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) =>
      _FacePlaceScope(waits: _waits, child: widget.child);
}

/// The waits of the [FacePlace] over what it holds.
class _FacePlaceScope extends InheritedWidget {
  const _FacePlaceScope({required this.waits, required super.child});

  final _PlaceWaits waits;

  static _PlaceWaits? of(BuildContext context) =>
      context.dependOnInheritedWidgetOfExactType<_FacePlaceScope>()?.waits;

  @override
  bool updateShouldNotify(_FacePlaceScope oldWidget) =>
      oldWidget.waits != waits;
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
  /// unless it's a refusal trying again can't change, or a server that lacks
  /// what it reads.
  ViewFailed.of(String words, Object error, {VoidCallback? again})
    : this(words, why: whyOf(error), again: againAfter(error, again));

  final String words;
  final String? why;
  final VoidCallback? again;
}

/// [again], which reads again what failed with [error]; null for a refusal
/// trying again can't change, or a server that lacks what it reads.
VoidCallback? againAfter(Object error, VoidCallback? again) =>
    error is ServerLacks || error is Refused && !error.passes ? null : again;

/// A view's reading found nothing: [words], as "state has no definition"
/// (A251; L373), said where a failure is, under the still face, with
/// nothing to read again, as trying again can't change it; and [where] it
/// looked, on a line under them, as the repository of a project's pull
/// requests (design page 115; A470), or what would have it there, as the
/// update of a server older than the app (A642). What it read, never a wait: a lost
/// server leaves it as it is.
final class ViewNone extends ViewWait {
  const ViewNone(this.words, {this.where});

  final String words;
  final String? where;

  @override
  bool operator ==(Object other) =>
      other is ViewNone && other.words == words && other.where == where;

  @override
  int get hashCode => Object.hash(words, where);
}

/// What a view shows stands in another place, as a page that this Linux has
/// the app draw none of, in your browser (A485): [words], the button that
/// [open]s it there again, [why] on a line under them, and the [command] that
/// has it show here, in a well of its own, on [well], to copy. Never a wait: a lost
/// server leaves it as it is, and nothing opens it but your click.
final class ViewElsewhere extends ViewWait {
  const ViewElsewhere(
    this.words, {
    required this.open,
    this.again = true,
    this.why,
    this.command,
    this.well,
  });

  final String words;
  final VoidCallback open;

  /// Whether it went there already, which its tip says; its [words] say it
  /// all otherwise.
  final bool again;
  final String? why;
  final String? command;
  final Color? well;
}

/// What [value], a view's reading, waits for: nothing once it has a value,
/// whatever it reads again since; its failure, as [failed] says it, with
/// why and, unless trying again can't change it, [again]; else, as while
/// it's read again after it failed, that [reading] is on its way. A server
/// that lacks what it reads (A642) leaves nothing to show, nor to read again:
/// it says that the server is older, and that its update brings [toDo], as
/// "see Issues", where the view names it.
ViewWait? waitOf(
  AsyncValue<Object?> value, {
  required String reading,
  required String failed,
  VoidCallback? again,
  String? toDo,
}) {
  if (value.hasValue) return null;
  if (value.error case final error? when !value.isLoading) {
    if (error is ServerLacks && toDo != null) {
      return ViewNone(olderRuddr, where: updateItTo(toDo));
    }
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

/// [readingOf] a list the phone may show as it kept it (A619): with nothing
/// in it, it's on its way until the server [told] it, as what it hadn't then
/// says nothing of what there is now.
AsyncValue<void> readingOfList(
  AsyncValue<List<Object?>> value, {
  required bool told,
}) => told || (value.value?.isNotEmpty ?? false)
    ? readingOf(value)
    : const AsyncLoading<void>();

/// Why a reading failed, in the server's own words when it gave some, or
/// that it didn't answer in time, or is older than the app; null for none to
/// say.
String? whyOf(Object error) => switch (error) {
  Refused(:final reason) => reason,
  ServerLacks() => olderRuddr,
  TimeoutException(:final duration?) =>
    "The server didn't answer in ${duration.inSeconds} s",
  _ => null,
};

/// Why what you posted on GitHub didn't go, by the [error] it failed with: in
/// GitHub's words or the server's ([whyOf]), else that no answer came, when it
/// may have gone.
String whyNotPosted(Object error) => whyOf(error) ?? "The server didn't answer";

/// Why something of yours that failed with [error] didn't happen, in words for
/// you: the server's own ([whyOf]), else that it was out of reach. An error
/// that gives you none goes to the log, met [doing], and its text there alone.
String failureWords(Object error, StackTrace stack, String doing) {
  if (whyOf(error) case final why?) return why;
  reportError(error, stack, doing);
  return "Couldn't reach the server";
}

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

  final ChatId? chat;

  /// With no [chat], the face drawn: Ruddr's own, or one a place draws of
  /// its own, as New project's first face (agents.md).
  final String seed;
  final List<Color> colors;

  final double size;
  final bool working;

  /// What Ruddr's own face is seeded by.
  static const ruddrSeed = 'ruddr';

  @override
  Widget build(BuildContext context) {
    final own = Avatar(
      seed: seed,
      colors: colors,
      size: size,
      working: working,
    );
    return switch (chat) {
      final chat? => FaceOf(
        chat: chat,
        size: size,
        moving: working,
        orElse: own,
      ),
      null => own,
    };
  }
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
/// the face in its middle, a little above it, [sizeOn] the device, and
/// under it what it reads, working. While the server
/// can't be reached the face stands still over "Waiting for the server".
/// Once the reading failed, still too, what failed and why, the words the
/// button that reads again, with its tip, unless trying again can't change
/// it; one that failed while the server couldn't be reached reads again as
/// it answers. One that found nothing, still, says so, whether the server
/// can be reached or not ([ViewNone]), the face where it stood as it
/// waited. One not [lifted] stands at the top of its room, its own height,
/// as where a thread's older history will come (design page 57, 3).
class OnItsWayFace extends HookConsumerWidget {
  const OnItsWayFace({
    super.key,
    required this.wait,
    this.chat,
    this.lifted = true,
  });

  final ViewWait wait;
  final ChatId? chat;
  final bool lifted;

  /// How far above its room's middle it stands [lifted], where that has the
  /// room.
  static double liftOn({required bool phone}) => phone ? 90 : 70;

  /// How big the face stands: 40 points on the desktop and 48 on the
  /// phone.
  static double sizeOn({required bool phone}) => phone ? 48 : 40;

  /// How tall it stands not [lifted], its words on one line, as the type
  /// lays a line out, in whole points: the room a place where what a view
  /// reads will come keeps for it at the least (design page 57's
  /// `.hg-slot`, 76 on the desktop).
  static double heightOn({required bool phone}) =>
      Avatar.reach +
      sizeOn(phone: phone) +
      _faceFoot +
      _wordsGap +
      (_wordsSizeOn(phone: phone) * Fonts.height).ceilToDouble();

  /// The room under the face, and between it and its words.
  static const _faceFoot = 8.0;
  static const _wordsGap = 6.0;

  /// How wide the words of a view that stands elsewhere go, and its
  /// command's well at least, where the view has the room.
  static const _elsewhereWidth = 400.0;

  static double _wordsSizeOn({required bool phone}) =>
      phone ? FontSizes.l : FontSizes.m;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final palette = Palette.of(context);
    final phone = FormFactor.of(context) == FormFactor.phone;
    final wait = this.wait;
    final lost = useReadsAgainAsReached(ref, wait);
    final (working, words, why, again) = switch (wait) {
      ViewNone(:final words, :final where) => (false, words, where, null),
      ViewElsewhere(:final words, :final why, :final open) => (
        false,
        words,
        why,
        open,
      ),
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
      fontSize: _wordsSizeOn(phone: phone),
      color: again == null ? palette.ink2 : palette.ink,
      decoration: again == null ? null : TextDecoration.underline,
      decorationColor: palette.line2,
    );
    final whyStyle = TextStyle(fontSize: FontSizes.s, color: palette.ink3);
    final gap = again == null ? 6.0 : 4.0;
    final said = Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        Text(
          working ? underWay(words) : words,
          style: wordsStyle,
          textAlign: TextAlign.center,
        ),
        if (why != null)
          _Under(
            gap: gap,
            hangs: lifted && wait is ViewNone,
            child: Text(why, style: whyStyle, textAlign: TextAlign.center),
          ),
      ],
    );
    final face = Column(
      mainAxisSize: MainAxisSize.min,
      spacing: _wordsGap,
      children: [
        // The face keeps the room its working avatar draws past it in
        // (Avatar.reach), so that a view's edge right over it, as a
        // list's that it stands in the place of, never cuts its head
        // (L247).
        Padding(
          padding: const EdgeInsets.only(top: Avatar.reach, bottom: _faceFoot),
          child: WaitFace(
            chat: chat,
            size: sizeOn(phone: phone),
            working: working,
          ),
        ),
        ConstrainedBox(
          constraints: BoxConstraints(
            maxWidth: wait is ViewElsewhere ? _elsewhereWidth : double.infinity,
          ),
          child: switch (again) {
            final again? => TriesAgain(
              onTap: again,
              tip: switch (wait) {
                ViewElsewhere(again: true) => 'Open it there again',
                ViewElsewhere() => null,
                _ => 'Try again',
              },
              child: said,
            ),
            null => said,
          },
        ),
        // A command longer than that takes its own width, up to the view's,
        // and wraps only where the view has no room for it.
        if (wait case ViewElsewhere(:final command?, :final well))
          ConstrainedBox(
            constraints: const BoxConstraints(minWidth: _elsewhereWidth),
            child: IntrinsicWidth(
              child: CopyWell(
                command,
                label: 'Copy',
                whole: true,
                ground: well,
              ),
            ),
          ),
      ],
    );
    // Its why and its command are longer than a view's few words.
    if (wait is ViewElsewhere) {
      return _Lifted(
        lift: liftOn(phone: phone),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16),
          child: face,
        ),
      );
    }
    return lifted
        ? _Lifted(
            lift: liftOn(phone: phone),
            child: face,
          )
        : face;
  }
}

/// [child], the line under a face's words, [gap] below them. One that
/// [hangs] takes no room of its own, so that a face centred with its words
/// stays where it stood as the line comes under them (page 115's n4), and
/// wraps [_aside] short of its view's edges, as on a phone.
class _Under extends StatelessWidget {
  const _Under({required this.gap, required this.hangs, required this.child});

  final double gap;
  final bool hangs;
  final Widget child;

  static const _aside = 32.0;

  @override
  Widget build(BuildContext context) {
    final aside = hangs ? _aside : 0.0;
    final line = Padding(
      padding: EdgeInsets.fromLTRB(aside, gap, aside, 0),
      child: child,
    );
    return hangs
        ? SizedBox(
            height: 0,
            child: OverflowBox(
              maxHeight: double.infinity,
              alignment: Alignment.topCenter,
              child: line,
            ),
          )
        : line;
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
/// `.again`), with its [tip].
class TriesAgain extends StatelessWidget {
  const TriesAgain({
    super.key,
    required this.onTap,
    this.tip = 'Try again',
    this.line = false,
    required this.child,
  });

  final VoidCallback onTap;

  /// Null for one whose words say it all.
  final String? tip;

  /// Whether it's a line's, which keeps its own room.
  final bool line;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    final button = TouchTarget(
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
    );
    final tip = this.tip;
    return tip == null ? button : Tip(tip: tip, child: button);
  }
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
  final ChatId? chat;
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
      ViewFailed(:final again?) when !lost => TriesAgain(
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
/// middle, [chat]'s face or Ruddr's, fading in, and once what it reads
/// comes, it rises in under the face as the face goes (loading.md, *What it
/// read rises in as the face goes*): the face rises half the room ahead of
/// it and leaves at the top as it fades ([FaceLeaves]), and the view rises
/// [historyRise] as it fades in ([RisesIn]), over [Motion.long] on the one
/// curve. One that comes sooner shows at once, and a failed reading says so
/// at once, as one that found nothing does ([ViewNone]); a face that showed
/// stays while a wait holds, as when its failed reading is read again
/// (A182). Both fill the room they're given, unless
/// not [expand]ed; the face stands in its [frame], when it has one, such as
/// what the view keeps over it while it waits.
///
/// A view that [keeps] stays built while it waits, out of sight under the
/// face, as the rail's lists do, whose scroll measures what it lays out: it
/// takes the room it's given, as though alone, the face stands over it, and
/// it rises in under the face alike.
///
/// A view whose history [rises] in under its face, as a chat's thread
/// (design page 57; L323), stays built and in sight while it waits, so that
/// what it shows that isn't history, as its live line, stays; its own
/// pieces rise in as they come ([RisesIn]). Once the wait ends, the face
/// rises ahead of them and leaves at the top as it fades, over
/// [Motion.long] on the one curve ([FaceLeaves]).
///
/// One [placed] in a [FacePlace] takes over the wait it takes the place
/// of: a face that showed stays in sight, with no new [onItsWayAfter].
///
/// One you asked for with a press shows its face [atOnce], as New terminal's
/// does (A519): there was nothing there to keep from flickering.
class WaitsFor extends HookWidget {
  const WaitsFor({
    super.key,
    required this.wait,
    this.chat,
    this.expand = true,
    this.frame,
    this.keeps = false,
    this.rises = false,
    this.placed = false,
    this.atOnce = false,
    required this.builder,
  });

  final ViewWait? wait;
  final ChatId? chat;
  final bool expand;

  /// Whether it's the view's own, which waits in its [FacePlace].
  final bool placed;

  /// Whether its face shows from the first frame it waits.
  final bool atOnce;
  final Widget Function(Widget face)? frame;
  final bool keeps;
  final bool rises;
  final WidgetBuilder builder;

  @override
  Widget build(BuildContext context) {
    final wait = this.wait;
    final long =
        _useOnItsWayIn(
          wait,
          place: placed ? _FacePlaceScope.of(context) : null,
        ) !=
        null;
    final faced = useRef(false);
    final face = switch (wait) {
      final wait? when long || atOnce || wait is! ViewReading || faced.value =>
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
    final goes = Motion.of(context).long;
    if (keeps) {
      return _KeepsView(
        waits: wait != null,
        hadFace: hadFace,
        view: Builder(builder: builder),
        face: ViewSwap(
          rise: 0,
          duration: goes,
          moves: _faceGoes,
          child: face ?? const SizedBox.shrink(key: ValueKey(#none)),
        ),
      );
    }
    return ViewSwap(
      rise: 0,
      expand: expand,
      duration: goes,
      moves: _faceGoes,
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

/// How a [WaitsFor]'s face and the view it stood for move as one takes the
/// other's place ([ViewSwap.moves]): the face that goes rises half the
/// room it stands in, from its middle to the top, as it fades
/// ([FaceLeaves]), and the view that comes in its place rises in under it
/// ([RisesIn]), only ever after a face, as the blank it stood in until
/// then is the view's own place; the face fades in as it comes.
Widget? _faceGoes(
  Widget view,
  Animation<double> animation, {
  required bool coming,
}) => switch ((view.key, coming)) {
  (ValueKey(value: #face), false) => FaceLeaves(
    leave: ReverseAnimation(animation),
    by: (height) => height / 2,
    face: view,
  ),
  (ValueKey(value: #view), true) => RisesIn(rise: animation, child: view),
  _ => null,
};

/// [WaitsFor]'s [view] that it keeps built while it [waits], out of sight,
/// and its [face] over it: once the wait ends it rises in under the face as
/// the face goes, over [Motion.long], when it [hadFace], else shows at
/// once, as what comes sooner does.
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
    final long = Motion.of(context).long;
    final shows = useAnimationController(
      duration: long,
      initialValue: waits ? 0 : 1,
    );
    shows.duration = long;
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
        RisesIn(rise: fading, child: view),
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

/// The faces standing where what a view reads will come, inside a view
/// that shows something (loading.md, *Inside a view that already shows
/// something*; design page 57, 3), each by its id; and those leaving from
/// where they stood as what they read came in under them, rising their own
/// height as they fade, over the duration [leave] is given on the one
/// curve ([FaceLeaves]), drawn [over] what holds them: a chat's older
/// history's, a file's in the code, and each [WaitsInPlace]'s alike.
///
/// A face that showed and went out of the view before what it read came,
/// as a list builds only what shows, leaves nothing to draw.
class LeavingFaces extends ChangeNotifier {
  LeavingFaces(this._vsync);

  final TickerProvider _vsync;

  /// The face standing for each id, as it was last built.
  final _standing = <Object, _StandingFaceState>{};

  /// What the faces leave over, where they're drawn as they go.
  _LeavingOverState? _over;

  /// Each face leaving, by its id: where it stood in [over], and what it
  /// said.
  final _leaving = <Object, ({Rect at, ViewWait wait, ChatId? chat})>{};

  /// Each id's motion as its face leaves, made as its face first leaves and
  /// kept for the next, so that a hook's one ticker serves a place's one
  /// face ([useLeavingFaces]).
  final _motions = <Object, (AnimationController, CurvedAnimation)>{};

  /// The face standing for [id] where what it reads will come: [chat]'s
  /// agent's, or Ruddr's own, at the size a view's face stands in its
  /// middle, over what [wait] says, at the top of its room
  /// ([OnItsWayFace], not lifted).
  Widget standing(Object id, {required ViewWait wait, ChatId? chat}) =>
      _StandingFace(faces: this, id: id, wait: wait, chat: chat);

  /// What the faces leave over, filling what holds them, as in a [Stack]'s
  /// [Positioned.fill]; one such for each.
  Widget get over => _LeavingOver(faces: this);

  /// The face standing for [id], what it read come, leaves from where it
  /// stood over [duration]: at once under reduced motion, none of it drawn.
  void leave(Object id, Duration duration) {
    final stood = _standing.remove(id);
    final over = _over?.context.findRenderObject();
    final face = stood?.context.findRenderObject();
    if (stood == null ||
        face is! RenderBox ||
        !face.attached ||
        !face.hasSize ||
        over is! RenderBox ||
        !over.attached) {
      return;
    }
    final (motion, _) = _motions[id] ??= _motionOf(id);
    _leaving[id] = (
      at: over.globalToLocal(face.localToGlobal(Offset.zero)) & face.size,
      wait: stood.widget.wait,
      chat: stood.widget.chat,
    );
    motion.duration = duration;
    motion.forward(from: 0);
    notifyListeners();
  }

  /// Where the foot of [id]'s face stands now as it leaves, rising, in
  /// what holds the faces: how far down that must reach for it to leave
  /// whole through the top; none while it isn't leaving.
  double? footOf(Object id) {
    final leaving = _leaving[id];
    final motion = _motions[id];
    if (leaving == null || motion == null) return null;
    final (_, rising) = motion;
    return leaving.at.bottom - leaving.at.height * rising.value;
  }

  (AnimationController, CurvedAnimation) _motionOf(Object id) {
    final motion = AnimationController(vsync: _vsync);
    motion.addStatusListener((status) {
      if (status.isCompleted && _leaving.remove(id) != null) {
        notifyListeners();
      }
    });
    return (motion, Motion.curved(motion));
  }

  @override
  void dispose() {
    for (final (motion, curved) in _motions.values) {
      curved.dispose();
      motion.dispose();
    }
    super.dispose();
  }
}

/// [LeavingFaces] for a hook widget's place, as long as it stands.
LeavingFaces useLeavingFaces() {
  final vsync = useSingleTickerProvider();
  final faces = useMemoized(() => LeavingFaces(vsync), [vsync]);
  useEffect(() => faces.dispose, [faces]);
  return faces;
}

/// A face standing where what it reads will come, known to its [faces] by
/// [id] as it's built, so that it leaves from where it stands.
class _StandingFace extends StatefulWidget {
  const _StandingFace({
    required this.faces,
    required this.id,
    required this.wait,
    required this.chat,
  });

  final LeavingFaces faces;
  final Object id;
  final ViewWait wait;
  final ChatId? chat;

  @override
  State<_StandingFace> createState() => _StandingFaceState();
}

class _StandingFaceState extends State<_StandingFace> {
  @override
  void didUpdateWidget(_StandingFace oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.faces != widget.faces || oldWidget.id != widget.id) {
      _forget(oldWidget);
    }
  }

  @override
  void dispose() {
    _forget(widget);
    super.dispose();
  }

  void _forget(_StandingFace face) {
    if (face.faces._standing[face.id] == this) {
      face.faces._standing.remove(face.id);
    }
  }

  @override
  Widget build(BuildContext context) {
    widget.faces._standing[widget.id] = this;
    return OnItsWayFace(wait: widget.wait, chat: widget.chat, lifted: false);
  }
}

/// What [faces] leave over: each leaving face where it stood, rising its
/// own height as it fades, cut at its edges, taking no touch.
class _LeavingOver extends StatefulWidget {
  const _LeavingOver({required this.faces});

  final LeavingFaces faces;

  @override
  State<_LeavingOver> createState() => _LeavingOverState();
}

class _LeavingOverState extends State<_LeavingOver> {
  @override
  void didUpdateWidget(_LeavingOver oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.faces != widget.faces) _forget(oldWidget.faces);
  }

  @override
  void dispose() {
    _forget(widget.faces);
    super.dispose();
  }

  void _forget(LeavingFaces faces) {
    if (faces._over == this) faces._over = null;
  }

  @override
  Widget build(BuildContext context) {
    final faces = widget.faces.._over = this;
    return IgnorePointer(
      child: ClipRect(
        child: ListenableBuilder(
          listenable: faces,
          builder: (context, _) => Stack(
            children: [
              for (final MapEntry(key: id, value: (:at, :wait, :chat))
                  in faces._leaving.entries)
                Positioned.fromRect(
                  rect: at,
                  child: FaceLeaves(
                    leave: faces._motions[id]!.$2,
                    by: (height) => height,
                    face: OnItsWayFace(wait: wait, chat: chat, lifted: false),
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }
}

/// What a view that shows something reads, [builder]'s, where it will come
/// (loading.md, *Inside a view that already shows something*; design page
/// 57, 3): while it's on its way, [wait], nothing for [onItsWayAfter], then
/// the face at its size, at the top of its room, across its middle,
/// [chat]'s agent's or Ruddr's own, over what the wait says; a failed
/// reading's, still, at once, over what failed and why, the words reading
/// it again; a face that showed stays while a wait holds, as when its
/// failed reading is read again (A182). Once it comes, the face rises its
/// own height and leaves at the top as it fades, as what it read rises in
/// under it from [historyRise] below, fading in, over [Motion.long] on the
/// one curve, its room reaching down to the leaving face's foot as it
/// rises, so that what it read, shorter than the face, never cuts it, and
/// what stands under it glides up with the face; under reduced motion it
/// shows at once, the face gone. What comes sooner shows at once. The face
/// keeps [room] round it, as where it stands asks. A wait that began before
/// it stood here has held for [held] already ([useOnItsWay]).
class WaitsInPlace extends HookWidget {
  const WaitsInPlace({
    super.key,
    required this.wait,
    this.chat,
    this.room = EdgeInsets.zero,
    this.held = Duration.zero,
    required this.builder,
  });

  final ViewWait? wait;
  final ChatId? chat;
  final EdgeInsets room;
  final Duration held;
  final WidgetBuilder builder;

  @override
  Widget build(BuildContext context) {
    final wait = this.wait;
    final long = useOnItsWay(wait, held: held) != null;
    final faced = useRef(false);
    final standing = switch (wait) {
      final wait? when long || wait is ViewFailed || faced.value => wait,
      _ => null,
    };
    final hadFace = faced.value;
    faced.value = standing != null;
    final duration = Motion.of(context).long;
    final faces = useLeavingFaces();
    final rise = useAnimationController(duration: duration, initialValue: 1);
    rise.duration = duration;
    final rising = useMemoized(() => Motion.curved(rise), [rise]);
    useEffect(() => rising.dispose, [rising]);
    if (wait == null && hadFace) {
      faces.leave(#face, duration);
      rise.forward(from: 0);
    }
    return ListenableBuilder(
      listenable: Listenable.merge([faces, rising]),
      // As tall as the leaving face's foot, while it rises.
      builder: (context, stack) => ConstrainedBox(
        constraints: BoxConstraints(minHeight: faces.footOf(#face) ?? 0),
        child: stack,
      ),
      child: Stack(
        fit: StackFit.passthrough,
        alignment: Alignment.topCenter,
        children: [
          switch ((standing, wait)) {
            (final standing?, _) => Padding(
              padding: room,
              child: faces.standing(#face, wait: standing, chat: chat),
            ),
            (null, null) => RisesIn(
              rise: rising,
              child: Builder(builder: builder),
            ),
            _ => const SizedBox.shrink(),
          },
          Positioned.fill(child: faces.over),
        ],
      ),
    );
  }
}
