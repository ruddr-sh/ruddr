import 'package:flutter/widgets.dart';

import '../model/chat.dart' show Chat, ChatId;
import '../model/pull_standing.dart' show PullState;
import '../model/review_checks.dart' show CheckCounts;
import '../model/work.dart' show issueNamed;
import '../theme/palette.dart';
import '../theme/text_size.dart';
import '../theme/tokens.dart';
import '../widgets/checks_ring.dart';
import '../widgets/control.dart';
import '../widgets/cross_fade.dart';
import '../widgets/glide_column.dart';
import '../widgets/glyph.dart';
import '../widgets/hang_line.dart';
import '../widgets/middle_cut.dart' show EndCut;
import '../widgets/shown_fade.dart';
import '../widgets/whole_pixels.dart' show lineRatioOf;
import 'chat_avatar.dart' show FaceOf;
import 'message_text.dart' show gitHubTitleSpans;
import 'project_work.dart' show WorkFaces;
import 'pull_actions.dart' show issueLookOf, pullLookOf;

// What leads a row of what a chat is on, in Code's Work and under its Code door
// (review.md, *A row leads with who, how far and what, in one mark*;
// beside-chat/p2 D; design page 161, *D's list, in Code*): the face of the agent
// whose it is, in the ring of its checks, with what it is at its corner; and what
// hangs from it, under its row.

/// What a row is, at the corner of its [WorkMark].
@immutable
sealed class WorkIs {
  const WorkIs();

  /// A pull request, by its [state] on GitHub; null while that isn't known.
  const factory WorkIs.pull(PullState? state) = _IsPull;

  /// A branch with no pull request.
  static const WorkIs branch = _IsPlain(Glyphs.branch);

  /// A folder whose changes aren't committed.
  static const WorkIs folder = _IsPlain(Glyphs.folder);

  /// An issue, [open] or closed; null while that isn't known.
  const factory WorkIs.issue({required bool? open}) = _IsIssue;

  /// Its glyph and its ink, a pull request's and an issue's as the chip of its
  /// state has them.
  ({GlyphData glyph, Color ink}) lookIn(Palette palette);
}

final class _IsPull extends WorkIs {
  const _IsPull(this.state);

  final PullState? state;

  @override
  ({GlyphData glyph, Color ink}) lookIn(Palette palette) => switch (state) {
    final state? => switch (pullLookOf(state, palette)) {
      (:final glyph, :final ink, ground: _) => (glyph: glyph, ink: ink),
    },
    null => (glyph: Glyphs.pullRequest, ink: palette.ink3),
  };

  @override
  bool operator ==(Object other) => other is _IsPull && other.state == state;

  @override
  int get hashCode => Object.hash(_IsPull, state);
}

final class _IsPlain extends WorkIs {
  const _IsPlain(this.glyph);

  final GlyphData glyph;

  @override
  ({GlyphData glyph, Color ink}) lookIn(Palette palette) =>
      (glyph: glyph, ink: palette.ink3);

  @override
  bool operator ==(Object other) =>
      other is _IsPlain && identical(other.glyph, glyph);

  @override
  int get hashCode => identityHashCode(glyph);
}

final class _IsIssue extends WorkIs {
  const _IsIssue({required this.open});

  final bool? open;

  @override
  ({GlyphData glyph, Color ink}) lookIn(Palette palette) => switch (open) {
    final open? => switch (issueLookOf(palette, open: open)) {
      (:final glyph, :final ink, ground: _) => (glyph: glyph, ink: ink),
    },
    null => (glyph: Glyphs.issue, ink: palette.ink3),
  };

  @override
  bool operator ==(Object other) => other is _IsIssue && other.open == open;

  @override
  int get hashCode => Object.hash(_IsIssue, open);
}

/// How large a [WorkMark] is where it stands: [across], with its [face], what's
/// at its [corner] and its [glyph], and its ring's [stroke]; and how far in from
/// it a row's [words] start.
enum WorkMarkSize {
  /// In Code's Work, beside a chat or in its project's view (page 161's `.fr`).
  inPanel(across: 34, face: 26, corner: 18, glyph: 13, stroke: 2, words: 66),

  /// In Code's Work on the phone (`.wkq .fr`).
  onPhone(across: 30, face: 22, corner: 17, glyph: 13, stroke: 2, words: 52),

  /// In the frame under a chat's Code door (`.bs.a .fr`).
  inFrame(across: 30, face: 22, corner: 16, glyph: 12, stroke: 2, words: 40),

  /// On a team's unit, under its row, with nothing at its corner (`.hsb.un
  /// .fr`).
  ofUnit(across: 20, face: 15, corner: 0, glyph: 0, stroke: 1.5, words: 28);

  const WorkMarkSize({
    required this.across,
    required this.face,
    required this.corner,
    required this.glyph,
    required this.stroke,
    required this.words,
  });

  final double across;
  final double face;
  final double corner;
  final double glyph;
  final double stroke;
  final double words;

  /// How far past the room it takes in its row it stands, its ring around the
  /// face that would stand there alone.
  static const _past = 1.0;

  /// The room it takes in its row.
  double get room => across - 2 * _past;

  /// Where the line that goes down from it is, along its row: under its middle.
  double get _line => room / 2;

  /// How far over the words beside it stand than it does.
  static const _under = 3.0;

  /// How far down the words beside a row's, on the [phone] or not, its middle is.
  static double middleOf({required bool phone}) =>
      _under + (phone ? onPhone : inPanel).room / 2;

  /// Where its foot is, down from the top of the words beside it.
  double get _foot => _under + room + _past;
}

/// What a row is on one mark: [face]'s, the agent whose it is, in the ring of
/// its [checks], with what it [isA] at its corner, on the [ground] it stands on.
/// No ring for no checks, or for checks that aren't known, in the same room. One
/// that nobody is on has no face: what it is stands alone, larger.
///
/// It takes [WorkMarkSize.across] each way. A screen reader hears [says], what
/// the words beside it don't say of it, or nothing of it for null.
class WorkMark extends StatelessWidget {
  const WorkMark({
    super.key,
    required this.face,
    this.checks,
    required this.isA,
    required this.size,
    this.ground,
    this.says,
  });

  final ChatId? face;
  final CheckCounts? checks;
  final WorkIs? isA;
  final WorkMarkSize size;

  /// The page unless given.
  final Color? ground;
  final String? says;

  /// How large what it is stands alone, of the mark (page 161's `.rg use`, 14 of
  /// its 28).
  static const _alone = .64;

  @override
  Widget build(BuildContext context) {
    final ground = this.ground ?? Palette.of(context).page;
    final isA = this.isA;
    return Semantics(
      label: says,
      excludeSemantics: true,
      child: SizedBox.square(
        dimension: size.across,
        child: switch (face) {
          final face? => MarkedCorner(
            isA: isA,
            size: size,
            ground: ground,
            child: ChecksRing(
              checks: checks,
              across: size.across,
              stroke: size.stroke,
              child: FaceOf(
                key: ValueKey(face),
                chat: face,
                size: size.face,
                ring: ground,
                // The one ring here is its checks'.
                bare: true,
              ),
            ),
          ),
          null when isA != null => Center(
            child: _Is(isA, size: size.across * _alone),
          ),
          null => null,
        },
      ),
    );
  }
}

/// A team's own row's mark: its two [faces], as [size] has a row's, with what it
/// [isA] at their corner, on the [ground] it stands on. A screen reader hears
/// [says], as of a [WorkMark].
class TeamMark extends StatelessWidget {
  const TeamMark({
    super.key,
    required this.faces,
    required this.isA,
    required this.size,
    required this.ground,
    this.says,
  });

  final List<Chat> faces;
  final WorkIs? isA;
  final WorkMarkSize size;
  final Color ground;
  final String? says;

  @override
  Widget build(BuildContext context) => Semantics(
    label: says,
    excludeSemantics: true,
    child: Padding(
      padding: const EdgeInsets.all(WorkMarkSize._past),
      child: MarkedCorner(
        isA: isA,
        size: size,
        ground: ground,
        child: WorkFaces(
          chats: faces,
          size: size.room,
          shift: size == WorkMarkSize.onPhone ? 15 : 18,
          ground: ground,
          // As a [WorkMark]'s: a working agent's ring never shows here.
          bare: true,
        ),
      ),
    ),
  );
}

/// [child], the face or the two of what leads a row, with what the row [isA] over
/// its bottom end, on the [ground] it all stands on.
class MarkedCorner extends StatelessWidget {
  const MarkedCorner({
    super.key,
    required this.isA,
    required this.size,
    required this.ground,
    this.past = const Offset(5, 4),
    required this.child,
  });

  final WorkIs? isA;
  final WorkMarkSize size;
  final Color ground;

  /// How far past [child] it reaches, at its end and under it.
  final Offset past;
  final Widget child;

  @override
  Widget build(BuildContext context) => Stack(
    clipBehavior: Clip.none,
    children: [
      child,
      if (isA case final isA?)
        Positioned(
          right: -past.dx,
          bottom: -past.dy,
          width: size.corner,
          height: size.corner,
          child: DecoratedBox(
            decoration: BoxDecoration(shape: BoxShape.circle, color: ground),
            child: Center(child: _Is(isA, size: size.glyph)),
          ),
        ),
    ],
  );
}

/// What a row [isA], drawn: as that changes, one crosses into the next.
class _Is extends StatelessWidget {
  const _Is(this.isA, {required this.size});

  final WorkIs isA;
  final double size;

  @override
  Widget build(BuildContext context) {
    final (:glyph, :ink) = isA.lookIn(Palette.of(context));
    return CrossFade(
      child: Glyph(glyph, key: ValueKey(isA), size: size, color: ink),
    );
  }
}

/// A row's [mark], with its [words] beside it, and what hangs from it [under]
/// them, each by the bent line Overview's teams have ([HangLine]), which goes
/// down from the mark: one that comes opens in, and one that goes folds away, as
/// a list's rows do.
class MarkedRow extends StatelessWidget {
  const MarkedRow({
    super.key,
    required this.mark,
    required this.size,
    required this.words,
    this.under = const [],
  });

  /// [size]'s [WorkMarkSize.across] tall.
  final Widget mark;
  final WorkMarkSize size;
  final Widget words;
  final List<HangsUnder> under;

  /// The room between the mark's foot and the line, which starts under it.
  static const _clear = 2.0;

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      Stack(
        fit: StackFit.passthrough,
        clipBehavior: Clip.none,
        children: [
          // Down from the mark, past the words, to what hangs from it.
          Positioned(
            left: size._line,
            top: size._foot + _clear,
            bottom: 0,
            width: _Bent.stroke,
            child: ShownFade(
              shown: under.isNotEmpty,
              rest: const SizedBox.shrink(),
              child: const _Bent(bend: 0),
            ),
          ),
          ConstrainedBox(
            constraints: BoxConstraints(
              minHeight: WorkMarkSize._under + size.room,
            ),
            child: Padding(
              padding: EdgeInsets.only(left: size.words),
              child: words,
            ),
          ),
          // Last, so that a screen reader hears the row by its words first.
          Positioned(
            left: -WorkMarkSize._past,
            top: WorkMarkSize._under - WorkMarkSize._past,
            height: size.across,
            child: mark,
          ),
        ],
      ),
      GlideColumn(
        fades: true,
        children: [
          for (final (index, each) in under.indexed)
            _Hung(
              key: each.key,
              from: size,
              goesOn: index < under.length - 1,
              child: each,
            ),
        ],
      ),
    ],
  );
}

/// The line that [HangsUnder]s hang by, filling its room.
class _Bent extends StatelessWidget {
  const _Bent({this.bend = 9, this.turn});

  /// As [HangLine]'s.
  final double bend;
  final double? turn;

  static const stroke = 2.0;

  @override
  Widget build(BuildContext context) => CustomPaint(
    painter: HangLine(
      color: Palette.of(context).line2,
      ratio: lineRatioOf(context),
      bend: bend,
      stroke: stroke,
      turn: turn,
    ),
  );
}

/// [child] under a row led by a mark of [from]'s size, with the line it hangs by
/// before it, which [goesOn] to the next one.
class _Hung extends StatelessWidget {
  const _Hung({
    super.key,
    required this.from,
    required this.goesOn,
    required this.child,
  });

  final WorkMarkSize from;
  final bool goesOn;
  final HangsUnder child;

  /// The room between the line's end and what hangs from it.
  static const _clear = 6.0;

  @override
  Widget build(BuildContext context) {
    final turn = child._footIn(context);
    return Stack(
      children: [
        Positioned(
          left: from._line,
          top: 0,
          width: from.words - _clear - from._line,
          bottom: goesOn ? 0 : null,
          height: goesOn ? null : turn,
          child: _Bent(turn: goesOn ? turn : null),
        ),
        Padding(
          padding: EdgeInsets.only(left: from.words),
          child: child,
        ),
      ],
    );
  }
}

/// One line that hangs from a row's mark ([MarkedRow]): what [leads] it, in
/// [leadRoom], its [words] with what they [keep] after them, and what stands at
/// its [end]. A click on it does [onTap], which lights its words; without one,
/// it's its row's. Its words are cut before what they keep, unless it [wraps]
/// them, as in the frame under a chat's Code door; and where the phone's text is
/// larger they go on to the next line, its end under them.
class HangsUnder extends StatelessWidget {
  const HangsUnder({
    required Key super.key,
    this.leads,
    this.leadRoom = 21,
    required this.words,
    this.keep,
    this.end,
    this.over = 7,
    this.line = 19,
    this.size = FontSizes.s,
    this.wraps = false,
    this.onTap,
  });

  /// An issue that a pull request closes: its glyph by whether it's [open], its
  /// [title] and its [number], after the name of its [repository], `owner/name`,
  /// where that's another than its pull request's; or that alone where nobody has
  /// read its title.
  factory HangsUnder.issue({
    required Key key,
    String? repository,
    required int number,
    required String? title,
    required bool? open,
    double over = 7,
    double line = 19,
    double size = FontSizes.s,
    bool wraps = false,
    required VoidCallback? onTap,
  }) => HangsUnder(
    key: key,
    leads: _IssueLeads(open),
    words: (palette, ink) => [
      if (title != null)
        for (final span in gitHubTitleSpans(
          title,
          palette: palette,
          fontSize: size,
        ))
          TextSpan(
            text: span.text,
            style: TextStyle(color: ink).merge(span.style),
          ),
    ],
    keep: issueNamed(number, repository: repository),
    over: over,
    line: line,
    size: size,
    wraps: wraps,
    onTap: onTap,
  );

  final Widget? leads;
  final double leadRoom;

  /// Its words, one span after another, in the ink given, which its hover brings
  /// from the second to the first.
  final List<TextSpan> Function(Palette palette, Color ink) words;
  final String? keep;
  final String? end;

  /// The room over it, how tall it is, and how large its words are.
  final double over;
  final double line;
  final double size;
  final bool wraps;
  final VoidCallback? onTap;

  /// How much touch it takes on the phone, less than a control's least: the words
  /// over it stay its row's.
  static const _touch = 32.0;

  /// The room between its words and its end.
  static const _toEnd = 10.0;

  /// How far down the foot of the line it hangs by is, which comes to the middle
  /// of its first line of words.
  double _footIn(BuildContext context) =>
      over +
      ((TextSize.box(context, line, fontSize: size) + _Bent.stroke) / 2)
          .roundToDouble();

  @override
  Widget build(BuildContext context) {
    final palette = Palette.of(context);
    final height = TextSize.box(context, line, fontSize: size);
    final whole = wraps || TextSize.larger(context);
    final quiet = TextStyle(fontSize: 11.5, color: palette.ink3);
    Widget lit(double lit) {
      final drawn = words(palette, Color.lerp(palette.ink2, palette.ink, lit)!);
      final keep = this.keep;
      final kept = TextSpan(
        text: keep == null
            ? null
            : drawn.isEmpty
            ? keep
            : '  $keep',
        style: TextStyle(color: palette.ink3),
      );
      final style = TextStyle(fontSize: size, color: palette.ink3);
      final said = whole
          ? Text.rich(TextSpan(children: [...drawn, kept]), style: style)
          : EndCut.before(kept, drawn, style: style);
      final end = switch (this.end) {
        final end? => Text(end, style: quiet),
        null => null,
      };
      return Row(
        crossAxisAlignment: whole
            ? CrossAxisAlignment.start
            : CrossAxisAlignment.center,
        children: [
          if (leads case final leads?)
            SizedBox(
              width: leadRoom,
              height: height,
              child: Align(alignment: Alignment.centerLeft, child: leads),
            ),
          Expanded(
            child: whole && end != null
                ? Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [said, end],
                  )
                : said,
          ),
          if (!whole && end != null) ...[const SizedBox(width: _toEnd), end],
        ],
      );
    }

    return Padding(
      padding: EdgeInsets.only(top: over),
      child: ConstrainedBox(
        constraints: BoxConstraints(minHeight: height),
        child: switch (onTap) {
          final onTap? => Control(
            onTap: onTap,
            opaque: true,
            least: _touch,
            words: ControlWords.join,
            builder: (context, look, _) => lit(look.lit),
          ),
          null => lit(0),
        },
      ),
    );
  }
}

/// What leads an issue that hangs from a row, its glyph, which a screen reader
/// hears as whether it's open.
class _IssueLeads extends StatelessWidget {
  const _IssueLeads(this.open);

  final bool? open;

  static const _size = 14.0;

  @override
  Widget build(BuildContext context) => Semantics(
    label: switch (open) {
      true => 'Open issue',
      false => 'Closed issue',
      null => 'Issue',
    },
    child: _Is(WorkIs.issue(open: open), size: _size),
  );
}
