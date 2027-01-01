import 'dart:math' as math;
import 'dart:ui' show lerpDouble;

import 'package:flutter/foundation.dart'
    show listEquals, precisionErrorTolerance;
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_hooks/flutter_hooks.dart';

import '../theme/form_factor.dart';
import '../theme/motion.dart';
import '../theme/palette.dart';
import '../theme/text_size.dart';
import '../theme/tokens.dart';
import 'fold.dart';
import 'glide_size.dart';
import 'glyph.dart';
import 'middle_cut.dart' show lineWidthOf;
import 'state_fade.dart';
import 'tip.dart';
import 'touch_target.dart';
import 'whole_or_none.dart';
import 'whole_pixels.dart';
import 'unselected.dart';

/// A chip in a chat's header that opens a menu (app.css's `.pchip`): its
/// choice and a chevron, on a pill. Given less room than its choice needs,
/// the choice ends in … and the chevron stays. Another choice's width glides
/// from the last one's (motion.md). On a ground of its own, it stands out
/// where it is, as the note dialog's project does (design page 20's
/// `.chip`). [outlined], it is design page 17's `.chip` instead, as a
/// sheet's or a pane's choices are: outlined, with no ground until hovered,
/// unless [ground] gives one, [detail] muted after its choice, [small] as
/// its `.chip.sm`, [large] at the phone's sizes, as New team's From in its
/// sheet (design page 68's `.nt .chip`), and [bare], with no outline, as a
/// token's plan on its subscription's head (design page 66's `.pc.gh`).
/// [givesWay], its least width is its chevron with no more of its choice
/// than its …, so that a head short of room cuts it that far before what
/// stands beside it gives way, as the worktree's in Code's head (L482).
class HeaderChip extends StatefulWidget {
  const HeaderChip({
    super.key,
    required this.label,
    required this.onTap,
    this.name,
    this.ground,
    this.large = false,
    this.outlined = false,
    this.bare = false,
    this.small = false,
    this.detail,
    this.leading,
    this.givesWay = false,
  });

  /// How far a [bare] chip's words stand inside its ground, which reaches
  /// as far into the room before it where it stands after words, as a
  /// plan's after its subscription's name (page 66's `.pc.gh`).
  static const bareInset = 6.0;

  final String label;
  final VoidCallback onTap;

  /// What it chooses, which a screen reader hears before its choice, as
  /// Worktree in Files; null where its choice says it.
  final String? name;

  /// What stands before its label, as No project's grey dot on a new
  /// chat's project chip (design page 64, pin 3): unoutlined only.
  final Widget? leading;

  /// Whether it is at the phone's size, as New chat's are there (design
  /// page 21's `.cp`; L128): 30 px tall, its words at 13.5 px; outlined,
  /// 36 px tall, its words a sheet's.
  final bool large;

  /// Its ground until hovered: the surface's, as the header's, when null;
  /// outlined, none when null.
  final Color? ground;

  /// Whether it is page 17's outlined `.chip`, and [small] its `.chip.sm`.
  final bool outlined;
  final bool small;

  /// Whether an [outlined] one draws no outline: its words and its chevron
  /// alone, its ground the raised hover's as the pointer rests on it, as an
  /// icon button's (design page 66; the owner's words: "No border here").
  final bool bare;

  /// What stands after its choice, muted, as `kestrel's` after a template's
  /// name: outlined only.
  final String? detail;

  /// Whether its least width keeps no more of its choice than its …,
  /// rather than its choice's longest word.
  final bool givesWay;

  /// How wide one of [label] stands at its least under [context], in a head's
  /// size, the phone's where it's [large], and with no outline: what stands
  /// before its label, [leading] wide, its chevron, and its choice's first
  /// character and its …, as [givesWay] has it.
  static double leastWidthIn(
    BuildContext context,
    String label, {
    double? leading,
    bool large = false,
  }) =>
      _paddingOf(large: large).horizontal +
      (leading == null ? 0 : leading + _afterLeading) +
      _cutWidthOf(context, label, _wordsOf(large ? FontSizes.m : FontSizes.s)) +
      _toChevronOf(large: large) +
      _chevron;

  /// The type its choice is drawn in with no outline, but for its ink.
  static TextStyle _wordsOf(double fontSize) =>
      TextStyle(fontSize: fontSize, fontWeight: FontWeight.w500, height: 1);

  /// The room inside one with no outline, its chevron's size, and how far that
  /// is from its choice.
  static EdgeInsets _paddingOf({required bool large}) => large
      ? const EdgeInsets.fromLTRB(12, 0, 8, 0)
      : const EdgeInsets.fromLTRB(10, 0, 6, 0);
  static const _chevron = 14.0;
  static double _toChevronOf({required bool large}) => large ? 4 : 3;

  /// The room between what stands before its label and that.
  static const _afterLeading = 3.0;

  @override
  State<HeaderChip> createState() => _HeaderChipState();
}

class _HeaderChipState extends State<HeaderChip> {
  var _hovered = false;

  @override
  Widget build(BuildContext context) {
    final palette = Palette.of(context);
    final outlined = widget.outlined;
    final bare = widget.bare;
    final small = widget.small;
    final detail = widget.detail;
    final fontSize = outlined
        ? small
              ? FontSizes.xs
              : widget.large
              ? FontSizes.l
              : FontSizes.s
        : widget.large
        ? FontSizes.m
        : FontSizes.s;
    // As tall as its words need, where the phone's text is larger (A496).
    final height = TextSize.box(
      context,
      outlined
          ? small
                ? 24
                : widget.large
                ? 36
                : 28
          : widget.large
          ? 30
          : 24,
      fontSize: fontSize,
      height: 1,
    );
    return TouchTarget(
      apart: true,
      child: Semantics(
        button: true,
        label: widget.name,
        child: MouseRegion(
          cursor: SystemMouseCursors.click,
          onEnter: (_) => setState(() => _hovered = true),
          onExit: (_) => setState(() => _hovered = false),
          child: Unselected(
            child: GestureDetector(
              onTap: widget.onTap,
              child: StateFade(
                on: _hovered,
                builder: (context, t, row) => outlined
                    ? Container(
                        height: height,
                        padding: bare
                            ? const EdgeInsets.fromLTRB(
                                HeaderChip.bareInset,
                                0,
                                5,
                                0,
                              )
                            : small
                            ? const EdgeInsets.fromLTRB(8, 0, 6, 0)
                            : widget.large
                            ? const EdgeInsets.fromLTRB(14, 0, 10, 0)
                            : const EdgeInsets.fromLTRB(10, 0, 8, 0),
                        decoration: BoxDecoration(
                          color: bare
                              ? palette.hoverRaised.withValues(
                                  alpha: palette.hoverRaised.a * t,
                                )
                              : switch (widget.ground) {
                                  final ground? => Color.alphaBlend(
                                    palette.hover.withValues(
                                      alpha: palette.hover.a * t,
                                    ),
                                    ground,
                                  ),
                                  null => palette.hover.withValues(
                                    alpha: palette.hover.a * t,
                                  ),
                                },
                          borderRadius: BorderRadius.circular(
                            Radii.control(height),
                          ),
                        ),
                        foregroundDecoration: bare
                            ? null
                            : BoxDecoration(
                                borderRadius: BorderRadius.circular(
                                  Radii.control(height),
                                ),
                                border: PixelBorder.allOf(
                                  context,
                                  color: palette.line2,
                                ),
                              ),
                        child: row,
                      )
                    : Container(
                        height: height,
                        padding: HeaderChip._paddingOf(large: widget.large),
                        decoration: BoxDecoration(
                          color: Color.lerp(
                            widget.ground ?? palette.surface,
                            palette.hoverRaised,
                            t,
                          ),
                          borderRadius: BorderRadius.circular(Radii.round),
                        ),
                        child: row,
                      ),
                child: GlideSize(
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    spacing: outlined ? 6 : 0,
                    children: [
                      if (widget.leading case final leading?
                          when !outlined) ...[
                        leading,
                        const SizedBox(width: HeaderChip._afterLeading),
                      ],
                      Flexible(
                        child: _CutTo(
                          cuts: widget.givesWay,
                          child: Text(
                            widget.label,
                            maxLines: 1,
                            softWrap: false,
                            overflow: TextOverflow.ellipsis,
                            style: outlined
                                ? TextStyle(
                                    fontSize: fontSize,
                                    height: 1,
                                    color: small ? palette.ink2 : palette.ink,
                                  )
                                : HeaderChip._wordsOf(
                                    fontSize,
                                  ).copyWith(color: palette.ink2),
                          ),
                        ),
                      ),
                      if (outlined && detail != null)
                        Text(
                          detail,
                          maxLines: 1,
                          softWrap: false,
                          style: TextStyle(
                            fontSize: widget.large ? FontSizes.s : FontSizes.xs,
                            height: 1,
                            color: palette.ink3,
                          ),
                        ),
                      if (outlined)
                        Glyph(
                          Glyphs.chevronDown,
                          size: widget.large ? 14 : 12,
                          color: palette.ink3,
                        )
                      else ...[
                        SizedBox(
                          width: HeaderChip._toChevronOf(large: widget.large),
                        ),
                        Glyph(
                          Glyphs.chevronDown,
                          size: HeaderChip._chevron,
                          color: palette.ink2,
                        ),
                      ],
                    ],
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// [child], a [Text] that ends in … in less room than it needs, whose
/// least width is its first character and its … while it [cuts], rather
/// than its longest word: what lays it out by its least gives it that
/// little room before anything else gives way ([HeaderChip.givesWay]). In
/// less, a line that ends in … shows nothing at all.
class _CutTo extends SingleChildRenderObjectWidget {
  const _CutTo({required this.cuts, required Text super.child});

  final bool cuts;

  @override
  _RenderCutTo createRenderObject(BuildContext context) =>
      _RenderCutTo(cuts ? _leastIn(context) : null);

  @override
  void updateRenderObject(BuildContext context, _RenderCutTo renderObject) =>
      renderObject.least = cuts ? _leastIn(context) : null;

  /// How wide its child's first character and … stand, in its child's type
  /// over [context]'s.
  double _leastIn(BuildContext context) {
    final text = child! as Text;
    return _cutWidthOf(context, text.data ?? '', text.style);
  }
}

/// How wide the first character of [words] and its … stand in [style] over
/// [context]'s type.
double _cutWidthOf(BuildContext context, String words, TextStyle? style) {
  final painter = TextPainter(
    text: TextSpan(
      text: '${words.characters.take(1)}…',
      style: DefaultTextStyle.of(context).style.merge(style),
    ),
    maxLines: 1,
    textDirection: Directionality.of(context),
    textScaler: MediaQuery.textScalerOf(context),
  )..layout();
  final width = painter.width.ceilToDouble();
  painter.dispose();
  return width;
}

class _RenderCutTo extends RenderProxyBox {
  _RenderCutTo(this._least);

  /// Its least width, or its child's while null.
  double? _least;
  set least(double? least) {
    if (least == _least) return;
    _least = least;
    markNeedsLayout();
  }

  @override
  double computeMinIntrinsicWidth(double height) => switch (_least) {
    final least? => math.min(least, super.computeMinIntrinsicWidth(height)),
    null => super.computeMinIntrinsicWidth(height),
  };
}

/// A choice of one among a few, side by side (app.css's `.tabs`): the chosen
/// one raised on the page's ground, which fades in under it. With [fill],
/// they fill the row, each as wide where every label holds whole so, and the
/// raised ground slides from one to the next as another is chosen (design
/// page 12, a row's mark slides to the pick; motion.md). [compact], they are
/// design page 8's `.seg`, as over a timeline's lanes. With [tileOf], they
/// are design page 24's `.tiles`, as Machine's. A [chosen] that isn't among [values] raises
/// none. [held], the raised ground follows a finger at once, and slides
/// to [chosen] from where it was let go.
class Tabs<T> extends StatelessWidget {
  const Tabs({
    super.key,
    required this.values,
    required this.chosen,
    required this.labelOf,
    required this.onChosen,
    this.fill = false,
    this.keepsChosen = false,
    this.fillsByWords = false,
    this.even = false,
    this.wraps = false,
    this.height = 24,
    this.tileOf,
    this.countOf,
    this.sizeOf,
    this.takes,
    this.tipOf,
    this.glyphOf,
    this.iconed = false,
    this.faceOf,
    this.dotOf,
    this.comesOf,
    this.held,
    this.end,
  });

  final List<T> values;
  final T chosen;
  final String Function(T value) labelOf;
  final ValueChanged<T> onChosen;

  /// Whether they fill the row, each as wide. Where the widest label can't
  /// stand whole so, each is as wide as its own label needs, the room left
  /// over alike at every label's sides, so that a label is cut only where the
  /// row can't hold them all, the widest giving way first (L657).
  final bool fill;

  /// Whether, [fill]ing a row that can't hold every label whole, the chosen
  /// one keeps its whole label and the others share what it leaves, so that
  /// what's chosen is read in a narrow window, as an agent's card's model is
  /// (A649). One left less than its first letter and its … fades out at its
  /// end in place of them, so that no tab stands empty. As another is chosen,
  /// the one opens and the other gives way while the raised ground slides.
  final bool keepsChosen;

  /// Whether, not [fill]ing, they take the row's whole width all the same,
  /// each as wide as its label needs, the room left over alike at every
  /// label's sides, as the phone's Issues' three tabs, whose labels no
  /// width shared alike holds (design page 120). In a row too short for
  /// every label whole, the widest give way first, ending in ….
  final bool fillsByWords;

  /// Whether, not [fill]ing, they share the row's width evenly, each as
  /// wide, where every label holds whole at that width, as a review's keys
  /// do (review.md, *The code*); else each stands as wide as its label, as
  /// a row short of room has them. The chosen one stays raised, and their
  /// words are measured once either way ([_SidesRow]).
  final bool even;

  /// Whether, [fill]ing, they wrap when one row can't hold every label
  /// whole, each as wide as its label, the chosen one raised, as an agent's
  /// card's models do on the phone (L215, L657).
  final bool wraps;

  /// How tall each is drawn at 100 %: 24, or 36 for the thumb, as in the
  /// phone's sheet ([heightOn]).
  final double height;

  /// How tall each stands under [context], as tall as its words need where
  /// the phone's text is larger ([TextSize]).
  double _heightIn(BuildContext context) => TextSize.box(
    context,
    height,
    fontSize: _labelStyle().fontSize!,
    height: 1,
  );

  /// How tall the rail's tabs stand on [context]'s device, and a panel's
  /// with them (look.md, *Tabs*): 24, or 36 on the phone, for the thumb.
  static double heightOn(BuildContext context) =>
      FormFactor.of(context) == FormFactor.phone
      ? TextSize.box(context, 36, fontSize: FontSizes.m, height: 1)
      : 24;

  /// How many of what each holds wait on you, which its tab says after its
  /// label in the accent, as a review's Threads (A151); none at none, or
  /// for none.
  final int? Function(T value)? countOf;

  /// How many each holds, which its tab says after its label, muted in the
  /// small type, as a project's PR lanes count their PRs (page 98's
  /// `.prt .ct`); none for null, and none at none.
  final int? Function(T value)? sizeOf;

  /// What each shows in place of its label, as Machine's tiles (design page
  /// 24's `.tiles`): they fill the row, as tall as what they show, in a
  /// rounder well with more room, and the raised ground under the chosen
  /// one, with a line round it, slides to the next one chosen.
  final Widget Function(T value)? tileOf;

  /// Whether each takes a pick: one that takes none is grayed, its words in
  /// the fourth ink, and a click on it does nothing, as a subscription with
  /// no week left on an agent's card (the limits page's `.tabs .no`). Every
  /// one takes it when null.
  final bool Function(T value)? takes;

  /// What resting on each says, as why one takes no pick; none for null.
  final String? Function(T value)? tipOf;

  /// The glyph before each one's label, in its ink, as GitHub's mark before
  /// Comment on a GitHub thread's box (page 88's `.gsw`); none for null.
  final GlyphData? Function(T value)? glyphOf;

  /// Whether each shows its glyph alone ([glyphOf], which gives each one's),
  /// its label its tip, as a page's switch does in a narrow panel (A767).
  final bool iconed;

  /// What each shows in its label's place, an icon and how many it holds, its
  /// label its tip, as a review's keys (design page 155); its label itself when
  /// null.
  final TabFace Function(T value)? faceOf;

  /// The dot of its kind's colour before each one's label, as a review's
  /// Note and Comment wear theirs (review.md, *Round 6*'s *A note's card*;
  /// page 93's `.dn`, `.dc`); none for null.
  final Color? Function(T value)? dotOf;

  /// How far each stands open in its row, not [fill]ing, from 0 as one
  /// comes, or has gone, to 1, whole: it opens in place as it comes and
  /// folds away as it goes, fading, while those beside it glide aside
  /// (motion.md, *The rule*), as Unposted's (github.md, *Drafts has a
  /// list*); every one whole when null. While one of a row that
  /// [fillsByWords] comes, the others glide from standing each as wide; one of
  /// an [even] row takes its share of it as it comes, the others' alike.
  final double Function(T value)? comesOf;

  /// How large a label's dot is.
  static const _dot = 6.0;

  /// How large a label's glyph is, and how far from its words.
  static const _glyph = 12.0;
  static const _glyphGap = 5.0;

  /// How large a glyph that stands alone is ([iconed]), as a small icon
  /// button's, and the room at its sides.
  static const _icon = 14.0;
  static const _iconSides = 7.0;

  /// What stands after them in their well, [Tabs.endWidth] wide, as ⋯ after
  /// an agent's card's models (page 28's `.tabs .mo`), while they [fill]
  /// the row.
  final Widget? end;

  /// How wide [end] stands.
  static const endWidth = 30.0;

  /// Where a finger holds the raised ground, [fill]ing, as a place among
  /// [values], from 0 for the first, as 0.4 for four tenths of the way to
  /// the second; null while none does.
  final double? held;

  /// The room between them, and around them in their well.
  static const _gap = 2.0;

  /// How far a tab of a row stands open ([comesOf]), from 0, not there, to 1,
  /// whole, as it [stands]: it opens in as it comes and folds away as it goes
  /// (motion.md, *The rule*), but at once until what says so is [told], and as
  /// the row turns to another's, [of].
  static double useComes(
    BuildContext context, {
    required bool stands,
    required bool told,
    Object? of,
  }) {
    final opens = useAnimationController(initialValue: stands ? 1 : 0)
      ..duration = Motion.of(context).medium;
    final open = useMemoized(() => Motion.curved(opens), [opens]);
    useEffect(() => open.dispose, [open]);
    final wasTold = useRef(told);
    useEffect(() {
      if (!wasTold.value) {
        opens.value = stands ? 1 : 0;
      } else {
        stands ? opens.forward() : opens.reverse();
      }
      wasTold.value = told;
      return null;
    }, [stands, told, of]);
    return useAnimation(open);
  }

  /// How tall tabs of [height] stand in their well.
  static double inWell(double height) => height + 2 * _gap;

  /// The room between tiles, and around them in their well, a box in the
  /// page (look.md, *Corners*).
  static const _tileGap = 3.0;

  /// A tile's corners, inside its well: the well's less the room around
  /// it ([Radii.inside]).
  static const tileRadius = Radii.card - _tileGap;

  /// A tab's corners, [height] tall, inside its well, a control as tall as
  /// it stands ([inWell]): the well's less the room around it.
  static double tabRadius(double height) =>
      Radii.inside(Radii.control(inWell(height)), _gap);

  @override
  Widget build(BuildContext context) {
    final palette = Palette.of(context);
    final motion = Motion.of(context);
    if (tileOf case final tileOf?) {
      return Container(
        padding: const EdgeInsets.all(_tileGap),
        decoration: BoxDecoration(
          color: palette.well,
          borderRadius: BorderRadius.circular(Radii.card),
        ),
        child: LayoutBuilder(
          builder: (context, room) {
            final width =
                (room.maxWidth - _tileGap * (values.length - 1)) /
                values.length;
            final at = values.indexOf(chosen);
            return Stack(
              children: [
                if (at >= 0)
                  AnimatedPositioned(
                    duration: motion.medium,
                    curve: Motion.curve,
                    left: at * (width + _tileGap),
                    top: 0,
                    bottom: 0,
                    width: width,
                    child: const TabMark(corner: tileRadius, tile: true),
                  ),
                IntrinsicHeight(
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    spacing: _tileGap,
                    children: [
                      for (final value in values)
                        SizedBox(
                          width: width,
                          child: _choice(value, child: tileOf(value)),
                        ),
                    ],
                  ),
                ),
              ],
            );
          },
        ),
      );
    }
    final height = _heightIn(context);
    return Container(
      padding: const EdgeInsets.all(_gap),
      decoration: BoxDecoration(
        color: palette.well,
        borderRadius: BorderRadius.circular(Radii.control(inWell(height))),
      ),
      child: fill
          ? LayoutBuilder(
              builder: (context, room) {
                final end = this.end;
                final width =
                    room.maxWidth - (end == null ? 0 : endWidth + _gap);
                final words = [
                  for (final value in values) _wordsWidthOf(context, value),
                ];
                final cuts = [
                  if (keepsChosen)
                    for (final value in values)
                      _cutWidthOf(context, labelOf(value), _labelStyle()),
                ];
                _Shared shared({int? keeps}) => _shareRow(
                  words,
                  width: width,
                  gap: _gap,
                  sides: _sides,
                  narrowest: _narrowest,
                  even: _narrowest,
                  fills: true,
                  wraps: wraps,
                  keeps: keeps,
                );
                final row = shared();
                if (row.stacks) {
                  return Wrap(
                    spacing: _gap,
                    runSpacing: _gap,
                    children: [
                      for (final value in values)
                        IntrinsicWidth(
                          child: _tab(context, value, raised: true),
                        ),
                      if (end != null)
                        SizedBox(width: endWidth, height: height, child: end),
                    ],
                  );
                }
                // The tabs, [widths] wide each, the raised ground at [mark];
                // [still], it's where it's drawn, else it slides there.
                Widget tabs(
                  List<double> widths,
                  ({double left, double width})? mark, {
                  required bool still,
                }) => SizedBox(
                  height: height,
                  child: Stack(
                    children: [
                      if (mark != null)
                        AnimatedPositioned(
                          duration: still ? Duration.zero : motion.medium,
                          curve: Motion.curve,
                          left: mark.left,
                          top: 0,
                          bottom: 0,
                          width: mark.width,
                          child: TabMark(corner: tabRadius(height)),
                        ),
                      Row(
                        spacing: _gap,
                        children: [
                          for (final (index, value) in values.indexed)
                            SizedBox(
                              width: widths[index],
                              child: _tab(
                                context,
                                value,
                                raised: false,
                                sides: row.sides,
                                fades:
                                    keepsChosen &&
                                    widths[index] - 2 * row.sides < cuts[index],
                              ),
                            ),
                          if (end != null)
                            SizedBox(width: endWidth, child: end),
                        ],
                      ),
                    ],
                  ),
                );
                final at = held ?? values.indexOf(chosen).toDouble();
                if (at < 0) return tabs(row.widths, null, still: true);
                if (!keepsChosen) {
                  return tabs(
                    row.widths,
                    _markAt(at, row.widths),
                    still: held != null,
                  );
                }
                return TweenAnimationBuilder<double>(
                  tween: Tween(end: at),
                  duration: motion.medium,
                  curve: Motion.curve,
                  builder: (context, slid, _) {
                    // The last may go while the ground still slides from it,
                    // as a model from ⋯ does as you pick one before it.
                    final at = math.min(slid, values.length - 1.0);
                    final before = shared(keeps: at.floor()).widths;
                    final after = shared(keeps: at.ceil()).widths;
                    final widths = [
                      for (final (index, width) in before.indexed)
                        lerpDouble(width, after[index], at - at.floor())!,
                    ];
                    return tabs(widths, _markAt(at, widths), still: true);
                  },
                );
              },
            )
          // Short of room, their sides narrow so that they stay whole on
          // one row (look.md, *Tabs*), as their labels' own layout measures
          // them: once, whatever is chosen (A244).
          : _SidesRow(
              gap: _gap,
              sides: _sides,
              narrowest: _narrowest,
              even: even,
              fills: fillsByWords,
              comes: [for (final value in values) comesOf?.call(value) ?? 1],
              wraps: TextSize.larger(context),
              children: [
                for (final value in values)
                  switch (comesOf) {
                    null => _tab(context, value, raised: true, sides: 0),
                    final comesOf => Opacity(
                      opacity: comesOf(value),
                      child: _tab(context, value, raised: true, sides: 0),
                    ),
                  },
              ],
            ),
    );
  }

  /// Where the raised ground stands under the tab [at] its place, or between
  /// two as a finger [held] it there, in a row of [widths].
  static ({double left, double width}) _markAt(double at, List<double> widths) {
    double leftOf(int index) =>
        widths.take(index).fold(0.0, (left, width) => left + width + _gap);
    final before = at.floor().clamp(0, widths.length - 1);
    final after = math.min(before + 1, widths.length - 1);
    final between = at - before;
    return (
      left: lerpDouble(leftOf(before), leftOf(after), between)!,
      width: lerpDouble(widths[before], widths[after], between)!,
    );
  }

  /// [value]'s tile, [child], chosen by a click or a tap anywhere on it.
  Widget _choice(T value, {required Widget child}) => TouchTarget(
    child: Semantics(
      button: true,
      selected: value == chosen,
      child: MouseRegion(
        cursor: SystemMouseCursors.click,
        child: Unselected(
          child: GestureDetector(
            behavior: HitTestBehavior.opaque,
            onTap: () => onChosen(value),
            child: child,
          ),
        ),
      ),
    ),
  );

  /// How wide they stand on one row, not [fill]ing, each label whole, in
  /// [context]'s type: each tab as [_widthOf] says, the room between them,
  /// and their well's around them, as a head lays out what stands beside
  /// them.
  double wholeWidthIn(BuildContext context) => values.fold(
    _gap,
    (width, value) =>
        width + (_widthOf(context, value) + _gap) * (comesOf?.call(value) ?? 1),
  );

  /// How wide [value]'s tab is with its label whole: its words, in its
  /// label's style, and the room at their sides.
  double _widthOf(BuildContext context, T value) =>
      _wordsWidthOf(context, value) + _sides * 2;

  /// How wide they stand at their least on one row, in their well, with
  /// what stands after them ([end]): each label whole, with the least room at
  /// its sides that a row short of room narrows them to ([_SidesRow];
  /// look.md, *Tabs*). Narrower, a row would cut one, so a column holding
  /// them takes it as its own least, as a review's list does (review.md,
  /// *The code*: no key is ever cut).
  double leastWidthIn(BuildContext context) {
    var width = _gap + (end == null ? 0 : endWidth + _gap);
    for (final value in values) {
      width +=
          (_wordsWidthOf(context, value) + 2 * _narrowest + _gap) *
          (comesOf?.call(value) ?? 1);
    }
    return width;
  }

  /// How wide [value]'s words are, in its label's style, with its glyph
  /// before them ([glyphOf]).
  double _wordsWidthOf(BuildContext context, T value) {
    if (iconed) return _icon;
    final face = faceOf?.call(value);
    if (face != null) {
      return [
        for (final count in [face.count, face.room])
          TabFace._widthIn(context, height, count),
      ].reduce(math.max);
    }
    final glyph =
        (glyphOf?.call(value) == null ? 0.0 : _glyph + _glyphGap) +
        (dotOf?.call(value) == null ? 0.0 : _dot + _glyphGap);
    return glyph + _setOut(context, _wordsOf(context, value));
  }

  /// How wide [words] stand on one line, in a label's style.
  double _setOut(BuildContext context, TextSpan words) {
    final painter = TextPainter(
      text: TextSpan(
        style: DefaultTextStyle.of(context).style.merge(_labelStyle()),
        children: [words],
      ),
      maxLines: 1,
      textDirection: Directionality.of(context),
      textScaler: MediaQuery.textScalerOf(context),
    )..layout();
    final width = painter.width;
    painter.dispose();
    return width;
  }

  /// [value]'s label, and after it its count in the accent ([countOf])
  /// and how many it holds, muted ([sizeOf]), each when it has one.
  TextSpan _wordsOf(BuildContext context, T value) {
    final palette = Palette.of(context);
    return TextSpan(
      text: labelOf(value),
      children: [
        if (_countOf(value) case final count?)
          TextSpan(
            text: ' $count',
            style: TextStyle(color: palette.accent),
          ),
        if (_sizeOf(value) case final size?)
          TextSpan(
            text: ' $size',
            style: TextStyle(
              fontSize: FontSizes.xs,
              fontWeight: FontWeight.w400,
              color: palette.ink3,
            ),
          ),
      ],
    );
  }

  /// How many of what [value] holds wait on you ([countOf]); null at none.
  int? _countOf(T value) => switch (countOf?.call(value)) {
    final count? when count > 0 => count,
    _ => null,
  };

  /// How many [value] holds ([sizeOf]); null at none.
  int? _sizeOf(T value) => switch (sizeOf?.call(value)) {
    final size? when size > 0 => size,
    _ => null,
  };

  /// The room at a tab's label's sides: less, tall, in the phone's sheet,
  /// and around a glyph alone.
  double get _sides => iconed
      ? _iconSides
      : height > 24
      ? 6
      : 10;

  /// The least room at a tab's label's sides, as far as a row short of
  /// room narrows them ([_SidesRow]; look.md, *Tabs*): a team review's four
  /// keys hold "Threads 123" whole in its list.
  static const _narrowest = 4.0;

  /// A tab's label's style, but for its colour.
  TextStyle _labelStyle() => TextStyle(
    fontSize: height > 24 ? FontSizes.m : FontSizes.s,
    fontWeight: FontWeight.w500,
    height: 1,
  );

  /// [value]'s tab: its label, which ends in … where it's cut, or [fades]
  /// there, and, [raised], the raised ground fading in under it while it is
  /// chosen.
  Widget _tab(
    BuildContext context,
    T value, {
    required bool raised,
    double? sides,
    bool fades = false,
  }) {
    final palette = Palette.of(context);
    final brightness = Theme.of(context).brightness;
    final height = _heightIn(context);
    final takes = this.takes?.call(value) ?? true;
    final glyph = glyphOf?.call(value);
    final dot = dotOf?.call(value);
    final face = faceOf?.call(value);
    Widget words(Color ink) => Text.rich(
      _wordsOf(context, value),
      maxLines: 1,
      softWrap: false,
      overflow: fades ? TextOverflow.fade : TextOverflow.ellipsis,
      style: _labelStyle().copyWith(color: ink),
    );
    Widget label(Color ink) => face != null
        ? TabFaced(face, name: labelOf(value), height: height, ink: ink)
        : iconed
        ? Glyph(glyph!, size: _icon, color: ink)
        : glyph == null && dot == null
        ? words(ink)
        : Row(
            mainAxisSize: MainAxisSize.min,
            spacing: _glyphGap,
            children: [
              if (dot != null)
                Container(
                  width: _dot,
                  height: _dot,
                  decoration: BoxDecoration(color: dot, shape: BoxShape.circle),
                ),
              if (glyph != null) Glyph(glyph, size: _glyph, color: ink),
              Flexible(child: words(ink)),
            ],
          );
    final tab = TouchTarget(
      child: Semantics(
        button: true,
        enabled: takes,
        selected: value == chosen,
        label: iconed || face != null ? labelOf(value) : null,
        value: face?.says,
        child: MouseRegion(
          cursor: takes ? SystemMouseCursors.click : MouseCursor.defer,
          child: Unselected(
            child: GestureDetector(
              behavior: HitTestBehavior.opaque,
              onTap: takes ? () => onChosen(value) : null,
              child: StateFade(
                on: value == chosen,
                builder: (context, t, _) => Container(
                  height: height,
                  // Tall, in the phone's sheet, its words take the room a
                  // thumb's five tabs leave them (page 21's `.sh .tabs`).
                  padding: EdgeInsets.symmetric(horizontal: sides ?? _sides),
                  alignment: Alignment.center,
                  decoration: raised
                      ? BoxDecoration(
                          color: Color.lerp(
                            face?.ground ?? palette.page.withValues(alpha: 0),
                            palette.page,
                            t,
                          ),
                          borderRadius: BorderRadius.circular(
                            tabRadius(height),
                          ),
                          // The raise fades in with the ground under it.
                          boxShadow: [
                            for (final shadow in Shadows.raised(brightness))
                              BoxShadow(
                                color: shadow.color.withValues(
                                  alpha: shadow.color.a * t,
                                ),
                                offset: shadow.offset,
                                blurRadius: shadow.blurRadius,
                                spreadRadius: shadow.spreadRadius,
                              ),
                          ],
                        )
                      : null,
                  // Its words fade from one ink to the other as it's
                  // chosen, each set out once, as its words are, the fade
                  // only painting them: a Text whose colour changed would
                  // set its words out again at each frame (A244).
                  child: takes
                      ? WholeOrElse(
                          shows: t,
                          whole: label(palette.ink),
                          instead: label(palette.ink2),
                        )
                      : label(palette.ink4),
                ),
              ),
            ),
          ),
        ),
      ),
    );
    return switch (tipOf?.call(value)) {
      final tip? => Tip(tip: tip, child: tab),
      null when iconed || face != null => Tip(
        tip: face?.tip ?? labelOf(value),
        excludeFromSemantics: true,
        onPhone: true,
        child: tab,
      ),
      null => tab,
    };
  }
}

/// Tabs side by side, [gap] apart, each its label's width with [sides] of
/// room at the label's sides, or, where the row can't hold them whole with
/// that, as little less as it takes, down to [narrowest]. [even], they share
/// the row's whole width instead, each as wide, where every label holds
/// whole so (review.md, *The code*; round 5's `.rl-tabs.even`). [fills],
/// they take its whole width by their labels ([Tabs.fillsByWords]). How they
/// share it is every row of tabs' one rule ([_shareRow]). Each tab comes with no room
/// at its sides, and its label's own layout says how wide it is: its words
/// are measured once, never as another is chosen (A244).
///
/// One that [comes] or goes takes that share of its width and of the room
/// before it, cut at its end, those beside it gliding; in a row they
/// [fills], from standing each as wide ([Tabs.comesOf]).
///
/// [wraps], as in the phone's larger text, every label stands whole, those
/// a row can't hold even at [narrowest] on the next (A496).
class _SidesRow extends MultiChildRenderObjectWidget {
  const _SidesRow({
    required this.gap,
    required this.sides,
    required this.narrowest,
    required this.even,
    required this.fills,
    required this.comes,
    required this.wraps,
    required super.children,
  });

  final double gap;
  final double sides;
  final double narrowest;
  final bool even;
  final bool fills;

  /// How far each of its children stands open, from 0 to 1.
  final List<double> comes;
  final bool wraps;

  @override
  _RenderSidesRow createRenderObject(BuildContext context) => _RenderSidesRow(
    gap: gap,
    sides: sides,
    narrowest: narrowest,
    even: even,
    fills: fills,
    comes: comes,
    wraps: wraps,
  );

  @override
  void updateRenderObject(BuildContext context, _RenderSidesRow renderObject) =>
      renderObject
        ..gap = gap
        ..sides = sides
        ..narrowest = narrowest
        ..even = even
        ..fills = fills
        ..comes = comes
        ..wraps = wraps;
}

/// How a row of tabs is shared ([_shareRow]): how wide each is, the room at
/// its label's sides, and whether they stack.
typedef _Shared = ({List<double> widths, double sides, bool stacks});

/// How tabs with labels [words] wide stand in a row [width] wide, [gap]
/// apart: how wide each is, the room its label keeps at its sides, and
/// whether they stack, some on a row under the first. Every row of tabs shares its room by this one rule (look.md,
/// *Tabs*), measured as each measures its labels:
///
/// 1. Each as wide, where every label holds whole so with [even] at its
///    sides; none stand so without it.
/// 2. Else each as wide as its label, with [sides] at its sides, or, where
///    the row can't hold them whole with that, as little less as it takes,
///    down to [narrowest], alike for each; where they [fills] the row, the
///    room left over alike at every label's sides.
/// 3. Where [narrowest] still can't hold every label whole, they stack,
///    where they [wraps]; else, where they [fills] the row, the widest labels
///    give way first, to one width, but for the one it [keeps], which stands
///    whole.
///
/// One that [comes] or goes takes that share of its width and of the room
/// before it; in a row they [fills], the others glide from each as wide,
/// sharing what it leaves them.
_Shared _shareRow(
  List<double> words, {
  required double width,
  required double gap,
  required double sides,
  required double narrowest,
  required double? even,
  required bool fills,
  required bool wraps,
  List<double>? comes,
  int? keeps,
}) {
  double comesAt(int at) => comes?[at] ?? 1;
  if (words.isEmpty || !width.isFinite) {
    return (
      widths: [for (final each in words) each + 2 * sides],
      sides: sides,
      stacks: false,
    );
  }
  // [spare] at a label's sides, as far as [sides]; short of it, a tenth
  // under, so that the words' widths, measured apart, still fit.
  double kept(double spare, double least) => spare >= sides
      ? sides
      : math.max(least, (spare * 10).floorToDouble() / 10);
  var count = 0.0;
  var whole = 0.0;
  for (final (at, each) in words.indexed) {
    count += comesAt(at);
    whole += each * comesAt(at);
  }
  final room = width - gap * math.max(0, count - 1);
  if (even != null) {
    final each = room / count;
    final spare = (each - words.reduce(math.max)) / 2;
    if (spare >= even) {
      return (
        widths: List.filled(words.length, each),
        sides: kept(spare, even),
        stacks: false,
      );
    }
  }
  final fits = (room - whole) / (2 * count);
  final side = fits >= narrowest && fills ? fits : kept(fits, narrowest);
  // Whether they stack is told by them all come, so that one that comes
  // opens its share of the row it will stand on.
  final least =
      words.fold(0.0, (sum, each) => sum + each + 2 * narrowest) +
      gap * (words.length - 1);
  if (wraps && least > width + precisionErrorTolerance) {
    final most = math.max(0.0, width - 2 * narrowest);
    return (
      widths: [for (final each in words) math.min(each, most) + 2 * side],
      sides: kept(fits, narrowest),
      stacks: true,
    );
  }
  final cuts = fills && fits < narrowest;
  final forWords = room - 2 * narrowest * count;
  final keptWords = cuts && keeps != null
      ? math.min(words[keeps], forWords)
      : 0.0;
  final widest = cuts
      ? _widestWithin([
          for (final (at, each) in words.indexed)
            if (at != keeps) each * comesAt(at),
        ], forWords - keptWords)
      : double.infinity;
  final widths = [
    for (final (at, each) in words.indexed)
      (cuts && at == keeps ? keptWords : math.min(each, widest)) + 2 * side,
  ];
  final open = comes?.fold(1.0, math.min) ?? 1;
  if (!fills || open == 1) {
    return (widths: widths, sides: kept(fits, narrowest), stacks: false);
  }
  var left = room;
  var standing = 0;
  for (var at = 0; at < words.length; at++) {
    if (comesAt(at) < 1) {
      left -= widths[at] * comesAt(at);
    } else {
      standing++;
    }
  }
  return (
    widths: [
      for (final (at, each) in widths.indexed)
        comesAt(at) < 1 ? each : lerpDouble(left / standing, each, open)!,
    ],
    sides: kept(fits, narrowest),
    stacks: false,
  );
}

/// How wide the widest of labels [words] wide may be for them all to stand
/// in [room], too short for them whole: the room shared by the widest, those
/// narrower than their share whole.
double _widestWithin(List<double> words, double room) {
  var left = room;
  for (final (at, each) in ([...words]..sort()).indexed) {
    final share = left / (words.length - at);
    if (each > share) return math.max(0, share);
    left -= each;
  }
  return double.infinity;
}

class _SidesRowData extends ContainerBoxParentData<RenderBox> {}

class _RenderSidesRow extends RenderBox
    with
        ContainerRenderObjectMixin<RenderBox, _SidesRowData>,
        RenderBoxContainerDefaultsMixin<RenderBox, _SidesRowData> {
  _RenderSidesRow({
    required this._gap,
    required this._sides,
    required this._narrowest,
    required this._even,
    required this._fills,
    required this._comes,
    required this._wraps,
  });

  double _gap;
  set gap(double value) {
    if (value == _gap) return;
    _gap = value;
    markNeedsLayout();
  }

  double _sides;
  set sides(double value) {
    if (value == _sides) return;
    _sides = value;
    markNeedsLayout();
  }

  double _narrowest;
  set narrowest(double value) {
    if (value == _narrowest) return;
    _narrowest = value;
    markNeedsLayout();
  }

  bool _even;
  set even(bool value) {
    if (value == _even) return;
    _even = value;
    markNeedsLayout();
  }

  bool _fills;
  set fills(bool value) {
    if (value == _fills) return;
    _fills = value;
    markNeedsLayout();
  }

  List<double> _comes;
  set comes(List<double> value) {
    if (listEquals(value, _comes)) return;
    _comes = value;
    markNeedsLayout();
  }

  bool _wraps;
  set wraps(bool value) {
    if (value == _wraps) return;
    _wraps = value;
    markNeedsLayout();
  }

  @override
  void setupParentData(RenderBox child) {
    if (child.parentData is! _SidesRowData) child.parentData = _SidesRowData();
  }

  /// Its tabs, each with how far it stands open.
  Iterable<(RenderBox, double)> get _tabs sync* {
    var at = 0;
    for (var child = firstChild; child != null; child = childAfter(child)) {
      yield (child, _comes[at++]);
    }
  }

  /// How many tabs stand in it, one that comes for its share.
  double get _count => _tabs.fold(0, (count, tab) => count + tab.$2);

  /// The room between its tabs.
  double get _gaps => _gap * math.max(0, _count - 1);

  /// How wide [child]'s label is, which it takes with no room at its
  /// sides, as its own layout measures it.
  double _wordsOf(RenderBox child) =>
      child.getMaxIntrinsicWidth(double.infinity);

  /// How its tabs share a row [width] wide ([_shareRow]).
  ({List<double> widths, double sides, bool stacks}) _rowIn(double width) =>
      _shareRow(
        [for (final (child, _) in _tabs) _wordsOf(child)],
        width: width,
        gap: _gap,
        sides: _sides,
        narrowest: _narrowest,
        // A review's keys stand each as wide down to their words alone
        // (review.md, *The code*).
        even: _even ? 0 : null,
        fills: _fills,
        wraps: _wraps,
        comes: _comes,
      );

  double _widthWith(double sides) {
    var width = _gaps;
    for (final (child, comes) in _tabs) {
      width += (_wordsOf(child) + 2 * sides) * comes;
    }
    return width;
  }

  @override
  double computeMinIntrinsicWidth(double height) => _widthWith(_sides);

  @override
  double computeMaxIntrinsicWidth(double height) => _widthWith(_sides);

  @override
  double computeMinIntrinsicHeight(double width) {
    var height = 0.0;
    for (var child = firstChild; child != null; child = childAfter(child)) {
      height = math.max(height, child.getMinIntrinsicHeight(double.infinity));
    }
    return height;
  }

  @override
  double computeMaxIntrinsicHeight(double width) {
    var height = 0.0;
    for (var child = firstChild; child != null; child = childAfter(child)) {
      height = math.max(height, child.getMaxIntrinsicHeight(double.infinity));
    }
    return height;
  }

  static BoxConstraints _tabIn(BoxConstraints constraints, double width) =>
      BoxConstraints(
        minWidth: width,
        maxWidth: width,
        maxHeight: constraints.maxHeight,
      );

  @override
  Size computeDryLayout(BoxConstraints constraints) =>
      _layOut(constraints, ChildLayoutHelper.dryLayoutChild);

  @override
  void performLayout() =>
      size = _layOut(constraints, ChildLayoutHelper.layoutChild, places: true);

  /// Lays each tab out by [layOut] in [constraints], side by side, and,
  /// where they stack, on a row under those before it once theirs is full,
  /// one that comes opening its share of that row too. How large they
  /// stand, each placed there when it [places] them.
  Size _layOut(
    BoxConstraints constraints,
    ChildLayouter layOut, {
    bool places = false,
  }) {
    final (:widths, sides: _, :stacks) = _rowIn(constraints.maxWidth);
    final sizes = [
      for (final (at, (child, _)) in _tabs.indexed)
        layOut(child, _tabIn(constraints, widths[at])),
    ];
    final height = sizes.fold(0.0, (most, size) => math.max(most, size.height));
    var at = Offset.zero;
    var widest = 0.0;
    for (final (index, (child, comes)) in _tabs.indexed) {
      final size = sizes[index];
      if (stacks &&
          at.dx > 0 &&
          at.dx + size.width > constraints.maxWidth + precisionErrorTolerance) {
        at = Offset(0, at.dy + (height + _gap) * comes);
      }
      if (places) {
        (child.parentData! as _SidesRowData).offset =
            at + Offset(0, (height - size.height) / 2);
      }
      at += Offset((size.width + _gap) * comes, 0);
      widest = math.max(widest, at.dx - _gap);
    }
    return constraints.constrain(Size(widest, at.dy + height));
  }

  @override
  void paint(PaintingContext context, Offset offset) {
    for (final (child, comes) in _tabs) {
      final at = offset + (child.parentData! as _SidesRowData).offset;
      if (comes == 1) {
        context.paintChild(child, at);
      } else if (comes > 0) {
        context.pushClipRect(
          needsCompositing,
          at,
          Offset.zero & Size(child.size.width * comes, child.size.height),
          (context, at) => context.paintChild(child, at),
        );
      }
    }
  }

  @override
  bool hitTestChildren(BoxHitTestResult result, {required Offset position}) =>
      defaultHitTestChildren(result, position: position);
}

/// What a tab shows in its label's place, where tabs are told apart by an icon,
/// as a review's keys (design page 155): its [glyph], or a [mark] in its place,
/// then how many of something it holds, [count], in an [ink] of its own, dim
/// without one, over a [ground] of its own while another tab is chosen. Its
/// label is its tip then, unless it has a [tip] of its own, and what a screen
/// reader says of it, with [says] after it.
@immutable
class TabFace {
  const TabFace({
    required GlyphData this.glyph,
    this.count,
    this.ink,
    this.says,
  }) : mark = null,
       room = null,
       ground = null,
       tip = null;

  const TabFace.marked({
    required Widget this.mark,
    this.count,
    this.room,
    this.ink,
    this.ground,
    this.says,
    this.tip,
  }) : glyph = null;

  final GlyphData? glyph;

  /// What stands in a glyph's place, in the middle of its room.
  final Widget? mark;
  final String? count;

  /// A count whose room it keeps, as `000`, so that its tab stands as wide while
  /// its own goes down; null for one that takes its own alone.
  final String? room;
  final Color? ink;
  final Color? ground;
  final String? says;
  final String? tip;

  /// How large a glyph is in a tab [height] tall, and how far its count stands
  /// from it.
  static double glyphIn(double height) => height > 24 ? 17 : 15;
  static double _gapIn(double height) => height > 24 ? 7 : 6;

  /// How wide it stands in a tab [height] tall with [count] after its icon, or
  /// with none.
  static double _widthIn(BuildContext context, double height, String? count) =>
      glyphIn(height) +
      (count == null
          ? 0
          : _gapIn(height) +
                lineWidthOf(
                  context,
                  count,
                  style: TabFaced.countStyle(height),
                ));
}

/// A tab's [face], in its [ink], on a tab [height] tall whose label is [name]: its
/// icon, and its count after it, which opens in beside it as it comes and folds
/// away as it goes.
class TabFaced extends StatelessWidget {
  const TabFaced(
    this.face, {
    super.key,
    required this.name,
    required this.height,
    required this.ink,
  });

  final TabFace face;
  final String name;
  final double height;
  final Color ink;

  /// The style of its count, but for its colour, its figures each as wide, so that
  /// it moves nothing as it counts.
  static TextStyle countStyle(double height) => TextStyle(
    fontSize: height > 24 ? FontSizes.m : FontSizes.s,
    fontWeight: FontWeight.w500,
    height: 1,
    fontFeatures: const [FontFeature.tabularFigures()],
  );

  @override
  Widget build(BuildContext context) => ExcludeSemantics(
    child: TweenAnimationBuilder<double>(
      // The room it keeps goes as gently as a count comes.
      tween: Tween(
        end: face.room == null
            ? 0
            : TabFace._widthIn(context, height, face.room),
      ),
      duration: Motion.of(context).medium,
      curve: Motion.curve,
      builder: (context, least, child) => ConstrainedBox(
        constraints: BoxConstraints(minWidth: least),
        child: child,
      ),
      child: _whole(context),
    ),
  );

  Widget _whole(BuildContext context) => Row(
    mainAxisSize: MainAxisSize.min,
    mainAxisAlignment: MainAxisAlignment.center,
    children: [
      switch (face.mark) {
        final mark? => SizedBox(
          width: TabFace.glyphIn(height),
          child: Center(child: mark),
        ),
        null => Glyph(face.glyph!, size: TabFace.glyphIn(height), color: ink),
      },
      Fold(
        axis: Axis.horizontal,
        fades: true,
        child: switch (face.count) {
          final count? => Padding(
            padding: EdgeInsets.only(left: TabFace._gapIn(height)),
            child: Text(
              count,
              maxLines: 1,
              softWrap: false,
              style: countStyle(height).copyWith(
                color: face.ink ?? Palette.of(context).ink3,
                fontWeight: face.ink == null ? FontWeight.w400 : null,
              ),
            ),
          ),
          null => null,
        },
      ),
    ],
  );
}

/// The raised ground under a filling row's chosen tab ([Tabs.fill]), which
/// slides to the next one chosen, in a tab's [corner]; a [tile]'s with a
/// line round it ([Tabs.tileOf]).
class TabMark extends StatelessWidget {
  const TabMark({super.key, required this.corner, this.tile = false});

  final double corner;
  final bool tile;

  @override
  Widget build(BuildContext context) {
    final palette = Palette.of(context);
    return DecoratedBox(
      decoration: BoxDecoration(
        color: palette.page,
        borderRadius: BorderRadius.circular(corner),
        boxShadow: [
          ...Shadows.raised(Theme.of(context).brightness),
          if (tile) BoxShadow(color: palette.line, spreadRadius: 1),
        ],
      ),
    );
  }
}
