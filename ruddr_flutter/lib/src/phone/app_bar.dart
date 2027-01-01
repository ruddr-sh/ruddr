import 'package:flutter/rendering.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_hooks/flutter_hooks.dart';
import 'package:hooks_riverpod/hooks_riverpod.dart';

import '../shell/disk_trouble.dart';
import '../shell/out_of_reach.dart';
import '../theme/palette.dart';
import '../theme/text_size.dart';
import '../theme/tokens.dart';
import '../widgets/buttons.dart';
import '../widgets/cross_fade.dart';
import '../widgets/fold.dart';
import '../widgets/glyph.dart';
import '../widgets/head_ground.dart';
import '../widgets/shown_fade.dart';
import '../widgets/state_fade.dart';
import '../widgets/under_sheet.dart';
import '../widgets/whole_line.dart';
import '../widgets/whole_pixels.dart';
import 'phone_page.dart' show ScreenArrow;

/// What the head of every phone's screen over Home says, painted, one at a
/// time, as Home's foot does.
enum HeadTrouble {
  /// The server can't be reached (design page 124, A).
  unreached,

  /// Nor can it, as its computer sleeps, by its own word (design page 139):
  /// nothing is wrong, and the head says so on a calm ground.
  asleep,

  /// Its PC's disk keeps nothing (design page 128; A536). One nearly full
  /// is Home's foot's to say.
  disk,
}

/// What the phone's heads say now; null while nothing's wrong.
final headTroubleProvider = Provider<HeadTrouble?>((ref) {
  if (ref.watch(phoneUnreachedProvider)) {
    return ref.watch(phoneAsleepProvider.select((word) => word != null))
        ? HeadTrouble.asleep
        : HeadTrouble.unreached;
  }
  final keepsNothing = ref.watch(
    phoneDiskTroubleProvider.select((trouble) => trouble?.keepsNothing),
  );
  return keepsNothing ?? false ? HeadTrouble.disk : null;
});

/// The head of a phone's screen, [child]: its app bar, and what stands under
/// it as one with it, as a chat's doors. While something's wrong
/// ([HeadTrouble]), all of it is painted as Home's foot is
/// ([unreachedPaint]; design page 124, A), its line at its foot, inside it,
/// so that nothing moves as the paint fades in and out; and while its computer
/// sleeps, in the calm ground of its own ([asleepPaint]), each fading into the
/// other. Out of sight, as [shown] says, it paints nothing.
class ScreenHead extends ConsumerWidget {
  const ScreenHead({super.key, this.shown = true, required this.child});

  final bool shown;
  final Widget child;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final palette = Palette.of(context);
    final trouble = shown ? ref.watch(headTroubleProvider) : null;
    final warns = unreachedPaint(palette, palette.page);
    final calm = asleepPaint(palette);
    return StateFade.two(
      on: trouble != null && trouble != HeadTrouble.asleep,
      also: trouble == HeadTrouble.asleep,
      builder: (context, warned, slept, child) {
        // From [bare], by how far each of the two has come.
        Color painted(Color bare, Color warns, Color calm) =>
            Color.lerp(Color.lerp(bare, warns, warned), calm, slept)!;
        final bare = warned == 0 && slept == 0;
        return DecoratedBox(
          decoration: BoxDecoration(
            color: bare
                ? null
                : painted(palette.page, warns.ground, calm.ground),
          ),
          child: DecoratedBox(
            position: DecorationPosition.foreground,
            decoration: BoxDecoration(
              border: bare
                  ? null
                  : PixelBorder.of(
                      context,
                      bottom: BorderSide(
                        color: painted(
                          warns.line.withValues(alpha: 0),
                          warns.line,
                          calm.line,
                        ),
                      ),
                    ),
            ),
            child: child,
          ),
        );
      },
      child: HeadGround(
        color: switch (trouble) {
          null => palette.page,
          HeadTrouble.asleep => calm.ground,
          HeadTrouble.unreached || HeadTrouble.disk => warns.ground,
        },
        child: child,
      ),
    );
  }
}

/// The line between a phone's head and what's under it, which gives way to
/// the head's own while that is painted ([ScreenHead]).
class ScreenHeadRule extends ConsumerWidget {
  const ScreenHeadRule({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final line = Palette.of(context).line;
    return StateFade(
      on: ref.watch(headTroubleProvider) != null,
      builder: (context, t, _) =>
          Container(height: 1, color: line.withValues(alpha: line.a * (1 - t))),
    );
  }
}

/// The title a screen reader can navigate to as the screen's heading.
class ScreenHeading extends StatelessWidget {
  const ScreenHeading({super.key, required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) =>
      Semantics(container: true, headingLevel: 1, child: child);
}

/// The two lines of a phone's head: its [title], and [under] it what it is
/// of, if anything. While something's wrong ([HeadTrouble]), its second line
/// says so in [under]'s place, each fading into the other; with no [under],
/// it opens there, the title rising to make room. So does an [under] that
/// comes later where it [opensUnder], as a new chat's project does once its
/// agent starts (A820).
class ScreenHeadLines extends ConsumerWidget {
  const ScreenHeadLines({
    super.key,
    required this.title,
    this.under,
    this.opensUnder = false,
    this.useGap = true,
  });

  final Widget title;
  final Widget? under;
  final bool opensUnder;

  /// Whether these words may narrow the gap before the next control.
  final bool useGap;

  /// The style of a title with no words yet, which keeps its line.
  static const _unnamed = TextStyle(
    fontSize: PhoneBarTitle.titleSize,
    height: 1.25,
  );

  /// The lines of a screen that doesn't know its title yet.
  const ScreenHeadLines.unnamed({super.key})
    : title = const Text('', style: _unnamed),
      under = null,
      opensUnder = false,
      useGap = false;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final says = ref.watch(headTroubleProvider) != null;
    final gap = HeadTitleGap.of(context);
    Widget inRoom(Widget child) =>
        useGap ? _IntoGap(gap: gap, child: child) : child;
    final trouble = ShownFade(
      shown: says,
      rest: const SizedBox.shrink(),
      child: const _HeadTroubleLine(),
    );
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        inRoom(title),
        if (under case final under? when !opensUnder)
          Stack(
            alignment: AlignmentDirectional.centerStart,
            children: [
              inRoom(ShownFade(shown: !says, child: under)),
              _IntoGap(gap: gap, child: trouble),
            ],
          )
        else
          _IntoGap(
            gap: gap,
            child: Fold(
              fades: true,
              child: switch (under) {
                final under? => Stack(
                  alignment: AlignmentDirectional.centerStart,
                  children: [
                    ShownFade(shown: !says, child: under),
                    trouble,
                  ],
                ),
                null => says ? const _HeadTroubleLine() : null,
              },
            ),
          ),
      ],
    );
  }
}

/// The line that says what's wrong, one trouble fading into the other, and
/// the last one as it fades out itself.
class _HeadTroubleLine extends HookConsumerWidget {
  const _HeadTroubleLine();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final now = ref.watch(headTroubleProvider);
    final last = useRef(now);
    if (now != null) last.value = now;
    final said = last.value;
    return CrossFade(
      alignment: Alignment.centerLeft,
      child: switch (said) {
        HeadTrouble.disk => DiskLine(key: ValueKey(said)),
        HeadTrouble.asleep => StillUnderSheet(
          key: ValueKey(said),
          child: const AsleepLine(),
        ),
        HeadTrouble.unreached || null => StillUnderSheet(
          key: ValueKey(said),
          child: const UnreachedLine(),
        ),
      },
    );
  }
}

/// The room a head's lines may use before the control after them.
class HeadTitleGap extends InheritedWidget {
  const HeadTitleGap({super.key, required this.gap, required super.child});

  final double gap;

  static double of(BuildContext context) =>
      context.dependOnInheritedWidgetOfExactType<HeadTitleGap>()?.gap ?? 0;

  @override
  bool updateShouldNotify(HeadTitleGap oldWidget) => gap != oldWidget.gap;
}

/// Lets [child] use the [gap] before cutting its words, up to the next
/// control, as the line that says the server can't be reached does.
class _IntoGap extends SingleChildRenderObjectWidget {
  const _IntoGap({required this.gap, required super.child});

  final double gap;

  @override
  RenderObject createRenderObject(BuildContext context) => _RenderIntoGap(gap);

  @override
  void updateRenderObject(BuildContext context, _RenderIntoGap renderObject) =>
      renderObject.gap = gap;
}

class _RenderIntoGap extends RenderProxyBox {
  _RenderIntoGap(this._gap);

  double _gap;
  set gap(double value) {
    if (value == _gap) return;
    _gap = value;
    markNeedsLayout();
  }

  BoxConstraints _wider(BoxConstraints room) =>
      room.loosen().copyWith(maxWidth: room.maxWidth + _gap);

  @override
  Size computeDryLayout(BoxConstraints constraints) =>
      constraints.constrain(child!.getDryLayout(_wider(constraints)));

  @override
  void performLayout() {
    child!.layout(_wider(constraints), parentUsesSize: true);
    size = constraints.constrain(child!.size);
  }
}

/// The title of the phone's app bar over a list or a page (app.css's
/// `.ab-t`): [title], and under it [detail], what it is of, muted, each on
/// one line cut short; [leading] before both, as a live page's site icon.
class PhoneBarTitle extends StatelessWidget {
  const PhoneBarTitle({
    super.key,
    required this.title,
    this.detail,
    this.leading,
    this.named,
    this.detailed,
  });

  final String title;

  /// What stands in its title's place, in the title's type, when given:
  /// a name that renames what it names, as a thread's title does.
  final Widget Function(TextStyle style)? named;

  /// What stands in [detail]'s place, in its type, when given: a name that
  /// renames what it names, as a project's under its Overview's title.
  final Widget Function(TextStyle style)? detailed;

  /// What it is of, such as the chat's name; none while it isn't known.
  final String? detail;

  final Widget? leading;

  /// The type size of its first line (`.ab-t b`).
  static const titleSize = 16.0;

  @override
  Widget build(BuildContext context) {
    final palette = Palette.of(context);
    final detail = this.detail;
    final detailed = this.detailed;
    final style = TextStyle(
      fontSize: titleSize,
      fontWeight: FontWeight.w600,
      height: 1.25,
      color: palette.ink,
    );
    final under = TextStyle(
      fontSize: FontSizes.s,
      height: 1.25,
      color: palette.ink3,
    );
    final words = DefaultTextStyle.merge(
      maxLines: 1,
      softWrap: false,
      overflow: TextOverflow.ellipsis,
      child: ScreenHeadLines(
        title: ScreenHeading(
          child:
              named?.call(style) ?? WholeLine(child: Text(title, style: style)),
        ),
        under:
            detailed?.call(under) ??
            (detail == null
                ? null
                : WholeLine(child: Text(detail, style: under))),
      ),
    );
    return switch (leading) {
      final leading? => Row(
        spacing: 8,
        children: [
          leading,
          Expanded(child: words),
        ],
      ),
      null => words,
    };
  }
}

/// The phone's app bar (app.css's `.appbar`): ← when it goes back, its title,
/// then its actions at its end, 8 px apart, in a bar 56 px tall at 100 %
/// ([heightOf]) with 16 px before the title, or 8 before ←, and 8 after the
/// last action. Its ← is in the second ink, or in [ink] over a ground of its
/// own, as Scan's over the camera (design page 84's `.nw-top`; A315).
///
/// It is its screen's head ([ScreenHead]), unless it [isHead] not: Home's,
/// whose foot says what a head would, one inside a taller head, as a
/// chat's, and one over a ground of its own.
class PhoneAppBar extends StatelessWidget {
  const PhoneAppBar({
    super.key,
    this.onBack,
    this.stays = false,
    required this.title,
    this.actions = const [],
    this.spacing = gap,
    this.ink,
    this.isHead = true,
  });

  /// How tall the bar is drawn at 100 %, and how tall its two lines are of
  /// their type's size.
  static const _height = 56.0;
  static const _lines = 1.25;

  /// How tall the bar stands under [context]: as tall as a title and what's
  /// under it need where the phone's text is larger ([TextSize]), whether
  /// or not it has a second line, so that every screen's stands alike.
  static double heightOf(BuildContext context) => TextSize.box(
    context,
    _height,
    fontSize: PhoneBarTitle.titleSize,
    height: _lines,
    under: FontSizes.s,
  );

  /// How far apart its actions stand.
  static const gap = 8.0;

  static const insetWithoutBack = EdgeInsets.fromLTRB(16, 0, 8, 0);
  static const insetWithBack = EdgeInsets.fromLTRB(8, 0, 8, 0);

  /// The room after Back, and before each action.
  final double spacing;

  /// What ← does, when the bar has it (`.appbar .back`).
  final VoidCallback? onBack;

  /// Whether ← goes back a step in its screen, which stays
  /// ([ScreenArrow.stays]).
  final bool stays;

  final Widget title;

  final List<Widget> actions;

  /// Its ←'s ink, where the second ink isn't.
  final Color? ink;

  final bool isHead;

  @override
  Widget build(BuildContext context) {
    final onBack = this.onBack;
    final bar = Container(
      height: heightOf(context),
      padding: onBack == null ? insetWithoutBack : insetWithBack,
      child: Row(
        children: [
          if (onBack != null) ...[
            ScreenArrow(
              onBack: onBack,
              stays: stays,
              child: IconButtonGhost(
                glyph: Glyphs.back,
                label: 'Back',
                small: false,
                color: ink,
                onPressed: onBack,
              ),
            ),
            SizedBox(width: spacing),
          ],
          Expanded(
            child: HeadTitleGap(
              gap: actions.isEmpty ? 0 : spacing,
              child: title,
            ),
          ),
          for (final action in actions) ...[SizedBox(width: spacing), action],
        ],
      ),
    );
    return isHead ? ScreenHead(child: bar) : bar;
  }
}
