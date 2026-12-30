import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/foundation.dart'
    show listEquals, precisionErrorTolerance;
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart'
    show HardwareKeyboard, KeyDownEvent, KeyEvent;
import 'package:flutter/widgets.dart';
import 'package:flutter_hooks/flutter_hooks.dart';
import 'package:hooks_riverpod/hooks_riverpod.dart';

import '../backend/backend.dart';
import '../backend/keyed_reads.dart';
import '../model/count_label.dart';
import '../model/files.dart' show fileLinesOf;
import '../model/page.dart' show PageId;
import '../model/quoted_words.dart';
import '../model/review.dart';
import '../theme/form_factor.dart';
import '../theme/motion.dart';
import '../theme/palette.dart';
import '../theme/text_size.dart';
import '../theme/tokens.dart';
import '../widgets/buttons.dart';
import '../widgets/facts_flow.dart';
import '../widgets/fold.dart' show FoldTransition;
import '../widgets/glide_column.dart';
import '../widgets/glide_list.dart';
import '../widgets/window_shots.dart';
import '../widgets/glyph.dart';
import '../widgets/key_stops.dart' show KeysTaken;
import '../widgets/in_view.dart';
import '../widgets/laid_out.dart';
import '../widgets/line_through.dart';
import '../widgets/shown_fade.dart';
import '../widgets/state_fade.dart';
import '../widgets/tip.dart';
import '../widgets/wheel_glide.dart';
import 'chat_avatar.dart';
import 'code_blame.dart' show landedFaceOf;
import 'code_layout.dart';
import 'code_path.dart' show FileMark;
import 'code_peek.dart' show CodePopups;
import 'code_reads.dart';
import 'code_wrap.dart' show codeWrapKey, codeWrapsProvider;
import 'list_groups.dart';
import 'out_of_reach.dart' show serverReachProvider;
import 'page_edit.dart' show PageMode;
import 'page_links.dart' show openPageLink;
import 'page_pictures.dart' show PagePictures, PictureSizes;
import 'page_reads.dart' show PagesRead, ReviewPageSwitch, reviewPagesProvider;
import 'page_selection.dart' show PageQuoted;
import 'on_its_way.dart'
    show
        OnItsWayLine,
        ViewFailed,
        onItsWayAfter,
        ViewReading,
        ViewWait,
        useOnItsWay,
        waitOf;
import 'review_code.dart';
import 'review_state.dart';
import 'review_steps.dart' show reviewPreparedProvider, reviewWaitsProvider;
import 'time.dart';
import 'window_keys.dart' show Keys;

part 'review_history_files.dart';

// History, as the first design's (A154; review.md, *Round 4*, Commits; round
// 4's `.tl`, `.hv` and `.htl`): the review's commits on one line, newest first,
// each with its dot while it has changes to review, green with its check once
// reviewed; a flag where your last review stood; a dashed ring where a force
// push replaced commits, the replaced ones under it. In the list, under the
// Commits key, All changes or Since your review over it; in the code's place,
// the open commit on its own ground, its facts, its message and its files, a
// file's diff under it.

/// An entry of a folder's line in History, newest first: a commit, a force
/// push, or where your last review stood.
sealed class HistoryEntry {
  const HistoryEntry();
}

final class HistoryCommit extends HistoryEntry {
  const HistoryCommit(this.commit);

  final ReviewCommit commit;
}

final class HistoryPush extends HistoryEntry {
  const HistoryPush(this.push, {required this.replaced});

  final ReviewPush push;

  /// The commits it replaced that stand under its ring, newest first: all
  /// of them, but those from the one your last review stood after, which
  /// stand under your review's flag ([HistoryReplaced]).
  final List<ReviewCommit> replaced;
}

/// The commits a force push replaced from the one your last review stood
/// after, newest first, under your review's flag, as the line runs on
/// through what you reviewed before it replaced them.
final class HistoryReplaced extends HistoryEntry {
  const HistoryReplaced(this.push, this.commits);

  final ReviewPush push;
  final List<ReviewCommit> commits;
}

final class HistoryFlag extends HistoryEntry {
  const HistoryFlag(this.at);

  /// When you last looked; none from a server before S200.
  final DateTime? at;
}

/// The line of [review]'s folder keyed [folder] (S200's `onto` and
/// `after`), newest first: each commit, what isn't committed yet first;
/// each force push over the commit where the head it replaced and the one
/// it moved to last met, under them all where none of its folder's commits
/// is that one, the commits it replaced under it, newest first; and your
/// last review's flag over the commit it stood after: on the line, where
/// it stands there, as a head a push restored; else among the commits a
/// push replaced, the first that did after your review, else the newest,
/// over the one it stood after, the newer ones over it under the push's
/// ring ([HistoryReplaced]); or under them all, at its folder's base. What
/// stands over one commit stands newest first.
List<HistoryEntry> historyLineOf(Review review, String folder) {
  final commits = [
    for (final commit in review.commits)
      if (commit.folderKey == folder) commit,
  ];
  final shas = {for (final commit in commits) commit.sha};
  final seen = review.state.seen
      .where((seen) => seen.folderKey == folder)
      .firstOrNull;
  // When you last looked at this folder: its own time, as a Seen of its
  // unit's scope moves it alone (S459), else the review's.
  final seenAt = seen?.at ?? review.state.seenAt;
  final flag = HistoryFlag(seenAt);
  final pushes = [
    for (final push in review.pushes)
      if (push.folderKey == folder) push,
  ];
  // The push your review's flag stands under, when it stood after a commit
  // the line no longer holds: the first to replace it after your review,
  // else the newest to.
  final replacing = [
    if (seen != null && !shas.contains(seen.after))
      for (final push in pushes)
        if (push.replaced.any((commit) => commit.sha == seen.after)) push,
  ]..sort((a, b) => a.at.compareTo(b.at));
  final flagUnder = seenAt == null
      ? replacing.lastOrNull
      : replacing.where((push) => !push.at.isBefore(seenAt)).firstOrNull ??
            replacing.lastOrNull;
  // What stands over each commit, by its sha; under them all, by none.
  final over = <String?, List<(DateTime?, List<HistoryEntry>)>>{};
  for (final push in pushes) {
    final onto = shas.contains(push.onto) ? push.onto : null;
    final replaced = push.replaced.reversed.toList();
    // Your review stood after one of the commits it replaced: its flag
    // over that one, under the newer ones.
    final cut = seen == null || !identical(push, flagUnder)
        ? -1
        : replaced.indexWhere((commit) => commit.sha == seen.after);
    (over[onto] ??= []).add((
      push.at,
      cut < 0
          ? [HistoryPush(push, replaced: replaced)]
          : [
              HistoryPush(push, replaced: replaced.sublist(0, cut)),
              flag,
              HistoryReplaced(push, replaced.sublist(cut)),
            ],
    ));
  }
  if (seen != null && flagUnder == null) {
    final after = seen.after;
    (over[shas.contains(after) ? after : null] ??= []).add((seenAt, [flag]));
  }
  final entries = <HistoryEntry>[];
  void standOver(String? sha) {
    final standing = [...?over[sha]]
      ..sort((a, b) {
        final (at, _) = a;
        final (other, _) = b;
        if (at == null || other == null) return at == null ? 1 : -1;
        return other.compareTo(at);
      });
    for (final (_, each) in standing) {
      entries.addAll(each);
    }
  }

  for (final commit in commits.reversed) {
    standOver(commit.sha);
    entries.add(HistoryCommit(commit));
  }
  standOver(null);
  return entries;
}

/// The folders of [review]'s History, each with its key and its base: a
/// chat's work's and a team's, by its folders (S130, S131); another's, its
/// one, keyed empty.
List<({ReviewFolder? folder, String key, String base})> historyFoldersOf(
  Review review,
) => review.folders.isEmpty
    ? [(folder: null, key: '', base: review.base)]
    : [
        for (final folder in review.folders)
          (folder: folder, key: folder.key, base: folder.base),
      ];

/// The commit History opens in place with none picked: the newest one
/// committed of its first folder.
String? newestCommitOf(Review review) => historyOf(review).firstOrNull?.id;

/// What stands on History's line (round 4's `.tdot`, `.tflag`): a commit
/// with changes to review, reviewed, or with nothing of it left at the
/// head; a head before a force push; or your last review's flag.
enum HistoryMarkKind {
  left('changes to review'),
  done('reviewed'),
  gone('none of it in the latest version'),
  push('a version before a force push'),
  flag('your last review');

  const HistoryMarkKind(this.words);

  /// What the legend says of it, as screen readers do.
  final String words;
}

/// How [review]'s commits stand on History's line, read once for all of
/// them: each commit's row ([ReviewRow]) by its key, and the changes of
/// its generated code.
class HistoryStandings {
  HistoryStandings(Review review)
    : _rows = review.state.commits,
      _generated = {
        for (final file in review.files)
          if (file.generated)
            for (final change in file.changes) change.id,
      };

  final ReviewRows _rows;
  final Set<String> _generated;

  /// How [commit] stands, by its row: nothing of it left once it holds no
  /// change at the head; reviewed once its row is, or counts none left;
  /// else with the changes its row counts left, none for one of generated
  /// code alone, which counts none until reviewed (S160). One whose lens
  /// isn't read yet (S224) stands in its row's group, reviewed or with
  /// changes left, their count null until it's read.
  ({HistoryMarkKind mark, int? left}) of(ReviewCommit commit) {
    final changes = commit.changes;
    final row = _rows.rowOf(commit.key);
    if (changes == null) {
      return row?.group == ReviewGroup.reviewed
          ? (mark: HistoryMarkKind.done, left: 0)
          : (mark: HistoryMarkKind.left, left: null);
    }
    if (changes.isEmpty) return (mark: HistoryMarkKind.gone, left: 0);
    if (row == null) {
      return (mark: HistoryMarkKind.left, left: changes.length);
    }
    return switch (row.group) {
      ReviewGroup.reviewed => (mark: HistoryMarkKind.done, left: 0),
      ReviewGroup.generated => (mark: HistoryMarkKind.left, left: row.left),
      _ when row.left == 0 => (mark: HistoryMarkKind.done, left: 0),
      _ => (mark: HistoryMarkKind.left, left: row.left),
    };
  }

  /// Whether [commit] is of generated code alone, as its row stands.
  bool generatedOf(ReviewCommit commit) =>
      _rows.rowOf(commit.key)?.group == ReviewGroup.generated;

  /// How many of [commit]'s changes the review counts: those of its files
  /// that aren't generated code, as All changes counts its own; null while
  /// its lens isn't read (S224).
  int? countedOf(ReviewCommit commit) =>
      commit.changes?.where((id) => !_generated.contains(id)).length;
}

/// A commit's mark on History's line (round 4's `.tdot`, `.tdot.ok`,
/// `.tdot.no` and `.tdot.fp`), [size] its dot's, the check's a little
/// bigger, as the legend draws them too.
class HistoryMark extends StatelessWidget {
  const HistoryMark({super.key, required this.kind, this.size = 10});

  final HistoryMarkKind kind;
  final double size;

  @override
  Widget build(BuildContext context) {
    final palette = Palette.of(context);
    final mark = switch (kind) {
      HistoryMarkKind.left => Container(
        width: size,
        height: size,
        decoration: BoxDecoration(
          shape: BoxShape.circle,
          color: palette.accent,
        ),
      ),
      HistoryMarkKind.done => Container(
        width: size + 4,
        height: size + 4,
        alignment: Alignment.center,
        decoration: BoxDecoration(
          shape: BoxShape.circle,
          color: palette.positive,
        ),
        child: Glyph(Glyphs.check, size: size - 1, color: palette.page),
      ),
      HistoryMarkKind.gone => Container(
        width: size,
        height: size,
        decoration: BoxDecoration(
          shape: BoxShape.circle,
          border: Border.all(color: palette.ink4, width: 1.5),
        ),
      ),
      HistoryMarkKind.push => CustomPaint(
        size: Size.square(size + 2),
        painter: _DashedRing(ink: palette.ink4, ground: palette.surface),
      ),
      HistoryMarkKind.flag => Glyph(
        Glyphs.flag,
        size: size + 2,
        color: palette.ink2,
      ),
    };
    return Semantics(
      label: kind.words,
      child: SizedBox.square(
        dimension: size + 4,
        child: Center(child: mark),
      ),
    );
  }
}

/// A dashed ring on [ground], as a head before a force push stands on the
/// line (`.tdot.fp`).
class _DashedRing extends CustomPainter {
  const _DashedRing({required this.ink, required this.ground});

  final Color ink;
  final Color ground;

  @override
  void paint(Canvas canvas, Size size) {
    final centre = size.center(Offset.zero);
    final radius = size.width / 2 - .75;
    canvas.drawCircle(centre, radius, Paint()..color = ground);
    final stroke = Paint()
      ..color = ink
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.5;
    const dashes = 8;
    for (var dash = 0; dash < dashes; dash++) {
      final start = dash * 2 * math.pi / dashes;
      canvas.drawArc(
        Rect.fromCircle(center: centre, radius: radius),
        start,
        math.pi / dashes,
        false,
        stroke,
      );
    }
  }

  @override
  bool shouldRepaint(_DashedRing old) => old.ink != ink || old.ground != ground;
}

/// How a line of History stands: its mark's column and where its middle is
/// down the row, and the room around its words.
@immutable
class HistoryLook {
  const HistoryLook({
    required this.lead,
    required this.markTop,
    required this.padding,
    required this.gap,
  });

  /// The list's (`.tlr`): its rows close, the line through their marks.
  static const list = HistoryLook(
    lead: 14,
    markTop: 2,
    padding: EdgeInsets.fromLTRB(8, 7, 8, 7),
    gap: 8,
  );

  /// The code's place's (`.htl > .cmt`): roomier.
  static const page = HistoryLook(
    lead: 22,
    markTop: 3,
    padding: EdgeInsets.fromLTRB(8, 10, 16, 10),
    gap: 8,
  );

  final double lead;
  final double markTop;
  final EdgeInsets padding;
  final double gap;

  /// Where the line runs across the row, and where a mark's middle stands
  /// down it.
  double get lineX => padding.left + lead / 2;
  double get markY => padding.top + markTop + 7;
}

/// A row of History's line (A154): its [mark] on the line, which runs on above
/// it but for the [first] of its line and on below it but for the [last],
/// then its [child]; on the raised hover's ground once [selected], the
/// hover's while the pointer rests on it, or on [ground], the open
/// commit's own; a tap does [onTap].
class HistoryRow extends HookWidget {
  const HistoryRow({
    super.key,
    required this.look,
    required this.mark,
    required this.first,
    required this.last,
    required this.label,
    required this.child,
    this.trailing,
    this.selected = false,
    this.ground,
    this.radius,
    this.onTap,
  });

  final HistoryLook look;
  final Widget? mark;
  final bool first;
  final bool last;
  final String label;
  final Widget child;
  final Widget? trailing;
  final bool selected;
  final Color? ground;
  final BorderRadius? radius;
  final VoidCallback? onTap;

  /// Its ground in [color]: a row's, a control's, its corners its height's;
  /// in the corners [radius] gives, as a card's part.
  BoxDecoration _groundIn(Color color) => switch (radius) {
    final radius? => BoxDecoration(color: color, borderRadius: radius),
    null => ControlDecoration(color: color),
  };

  @override
  Widget build(BuildContext context) {
    final palette = Palette.of(context);
    final hovered = useState(false);
    final onTap = this.onTap;
    final row = StateFade(
      on: onTap != null && (hovered.value || selected),
      builder: (context, t, _) => DecoratedBox(
        decoration: _groundIn(
          ground ??
              (selected
                  ? palette.hoverRaised
                  : palette.hover.withValues(alpha: palette.hover.a * t)),
        ),
        child: CustomPaint(
          // A row with no mark, the open commit's detail, carries the line
          // on through it to what's below, and none past its line's last.
          painter: mark == null && last
              ? null
              : LineThrough(
                  x: look.lineX,
                  width: 2,
                  // From the first's mark, or the row's top, to the last's
                  // mark, or the row's foot; top to foot through a row with
                  // no mark (`.tl::before`).
                  top: first && mark != null ? look.markY : 0,
                  end: last && mark != null ? look.markY : null,
                  color: palette.ink4.withValues(alpha: palette.ink4.a * .55),
                ),
          child: Padding(
            padding: look.padding,
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              spacing: look.gap,
              children: [
                SizedBox(
                  width: look.lead,
                  child: Padding(
                    padding: EdgeInsets.only(top: look.markTop),
                    child: Center(child: mark ?? const SizedBox(height: 14)),
                  ),
                ),
                Expanded(child: child),
                ?trailing,
              ],
            ),
          ),
        ),
      ),
    );
    if (onTap == null) {
      return Semantics(container: true, label: label, child: row);
    }
    return ListButton(
      hovered: hovered,
      label: label,
      selected: selected,
      onTap: onTap,
      child: row,
    );
  }
}

/// A commit's type as a tag (round 4's `.kt`), as `feat`.
class _KindTag extends StatelessWidget {
  const _KindTag(this.type);

  final String type;

  @override
  Widget build(BuildContext context) {
    final palette = Palette.of(context);
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 5, vertical: 2),
      decoration: ControlDecoration(color: palette.hoverRaised),
      child: Text(
        type,
        style: TextStyle(
          fontFamily: Fonts.mono,
          fontSize: 10,
          height: 1.2,
          fontWeight: FontWeight.w500,
          color: palette.ink2,
        ),
      ),
    );
  }
}

/// A unit that landed a commit, as a chip (round 4's `.uc`), as `L210`.
class _UnitChip extends StatelessWidget {
  const _UnitChip(this.unit);

  final String unit;

  @override
  Widget build(BuildContext context) {
    final palette = Palette.of(context);
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 5, vertical: 1),
      decoration: ControlDecoration(color: palette.accentSoft),
      child: Text(
        unit,
        style: TextStyle(
          fontFamily: Fonts.mono,
          fontSize: 10,
          height: 1.3,
          fontWeight: FontWeight.w600,
          color: palette.ink,
        ),
      ),
    );
  }
}

/// How many of a commit's changes are left, its check once none is, or a
/// dash once nothing of it is left at the head (round 4's `.lc`,
/// `.tl-ok`), [big] in the code's place.
class _Count extends StatelessWidget {
  const _Count({
    required this.mark,
    required this.left,
    this.generated = false,
    this.big = false,
  });

  final HistoryMarkKind mark;

  /// How many of its changes are left; null while they aren't counted, as
  /// before its lens is read (S224), its place empty until the count fades
  /// in there.
  final int? left;
  final bool generated;
  final bool big;

  @override
  Widget build(BuildContext context) {
    final palette = Palette.of(context);
    final left = this.left;
    final style = TextStyle(
      fontFamily: Fonts.mono,
      fontSize: 11.5,
      height: 1.2,
      fontWeight: FontWeight.w600,
      fontFeatures: const [FontFeature.tabularFigures()],
      color: palette.ink2,
    );
    return Padding(
      padding: EdgeInsets.only(top: big ? 2 : 1),
      child: switch (mark) {
        _ when generated => Text(
          ReviewGroup.generated.label,
          style: TextStyle(fontSize: FontSizes.xs, color: palette.ink3),
        ),
        HistoryMarkKind.done => Glyph(
          Glyphs.check,
          size: 13,
          color: palette.positive,
        ),
        HistoryMarkKind.left => ShownFade(
          shown: left != null,
          child: Text('${left ?? 0}', style: style),
        ),
        _ => Text('—', style: style.copyWith(color: palette.ink4)),
      },
    );
  }
}

/// Who [commit] names: the member of the unit that landed it, else its git
/// author.
String _whoOf(ReviewCommit commit) =>
    commit.landed.firstOrNull?.member ?? commit.author;

/// When your last review was, as its flag says it: its day and time, as
/// `Nov 24, 16:42`.
String flagLabel(DateTime at, DateTime now, Hours hours) {
  return '${dayLabel(at, now)}, ${hourLabel(at, hours)}';
}

/// What isn't committed yet, as its row and its facts name it.
final _notCommittedWords =
    '${notCommitted[0].toUpperCase()}${notCommitted.substring(1)}';

/// [count] commits replaced, as a push's line says it.
String _replacedLabel(int count) => '${countLabel(count, 'commit')} replaced';

/// History's head in the list (round 4's `.hs-h`): its icon and its name,
/// a click opening History in the code's place ([onTap]).
class HistoryListHead extends HookWidget {
  const HistoryListHead({super.key, required this.onTap});

  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final palette = Palette.of(context);
    final hovered = useState(false);
    final height = FormFactor.of(context) == FormFactor.phone ? 40.0 : 30.0;
    return ListButton(
      hovered: hovered,
      label: 'History',
      onTap: onTap,
      child: StateFade(
        on: hovered.value,
        builder: (context, t, _) => Container(
          height: height,
          padding: const EdgeInsets.symmetric(horizontal: 10),
          decoration: BoxDecoration(
            color: palette.hover.withValues(alpha: palette.hover.a * t),
            borderRadius: BorderRadius.circular(Radii.control(height)),
          ),
          child: Row(
            spacing: 8,
            children: [
              Glyph(Glyphs.history, size: 14, color: palette.ink3),
              Text(
                'History',
                style: TextStyle(fontSize: FontSizes.s, color: palette.ink2),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// All changes or Since your review (round 4's `.rds`): a radio each, with
/// how many changes it holds, the one [since] picks on; Since your review
/// only while something came since your review, [sinceCount] then, its
/// count null until the lenses it counts are read (S224), null else
/// ([sinceCountOf]).
class HistoryRadios extends StatelessWidget {
  const HistoryRadios({
    super.key,
    required this.all,
    required this.sinceCount,
    required this.since,
    required this.onAll,
    required this.onSince,
  });

  final int all;
  final ({int? count})? sinceCount;
  final bool since;
  final VoidCallback onAll;
  final VoidCallback onSince;

  @override
  Widget build(BuildContext context) {
    final palette = Palette.of(context);
    return Container(
      padding: const EdgeInsets.only(bottom: 8),
      margin: const EdgeInsets.only(bottom: 8),
      decoration: BoxDecoration(
        border: Border(bottom: BorderSide(color: palette.line)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        spacing: 2,
        children: [
          _Radio(name: 'All changes', count: all, on: !since, onTap: onAll),
          if (sinceCount case (:final count))
            _Radio(
              name: 'Since your review',
              count: count,
              on: since,
              onTap: onSince,
            ),
        ],
      ),
    );
  }
}

/// A radio of [HistoryRadios] (`.rd`): its ring, a dot in it while [on],
/// its [name] and its [count].
class _Radio extends HookWidget {
  const _Radio({
    required this.name,
    required this.count,
    required this.on,
    required this.onTap,
  });

  final String name;

  /// How many changes it holds; null while they aren't counted (S224), its
  /// place empty until the count fades in there.
  final int? count;
  final bool on;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final palette = Palette.of(context);
    final hovered = useState(false);
    final count = this.count;
    final height = FormFactor.of(context) == FormFactor.phone ? 40.0 : 32.0;
    return MergeSemantics(
      child: Semantics(
        inMutuallyExclusiveGroup: true,
        checked: on,
        child: ListButton(
          hovered: hovered,
          label: count == null ? name : '$name, $count',
          selected: on,
          onTap: onTap,
          child: StateFade(
            on: hovered.value || on,
            builder: (context, t, _) => Container(
              height: height,
              padding: const EdgeInsets.symmetric(horizontal: 10),
              decoration: BoxDecoration(
                color: on
                    ? palette.hoverRaised
                    : palette.hover.withValues(alpha: palette.hover.a * t),
                borderRadius: BorderRadius.circular(Radii.control(height)),
              ),
              child: Row(
                spacing: 10,
                children: [
                  Container(
                    width: 14,
                    height: 14,
                    alignment: Alignment.center,
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      border: Border.all(
                        color: on ? palette.accent : palette.ink4,
                        width: 1.5,
                      ),
                    ),
                    child: on
                        ? Container(
                            width: 7,
                            height: 7,
                            decoration: BoxDecoration(
                              shape: BoxShape.circle,
                              color: palette.accent,
                            ),
                          )
                        : null,
                  ),
                  Expanded(
                    child: Text(
                      name,
                      style: TextStyle(
                        fontSize: FontSizes.s,
                        fontWeight: on ? FontWeight.w600 : null,
                        color: on ? palette.ink : palette.ink2,
                      ),
                    ),
                  ),
                  ShownFade(
                    shown: count != null,
                    child: Text(
                      '${count ?? 0}',
                      style: TextStyle(
                        fontFamily: Fonts.mono,
                        fontSize: FontSizes.xs,
                        fontWeight: FontWeight.w500,
                        color: palette.ink4,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// The rows of History's line in the list (round 4's `.tl`), each folder's
/// under its head ([folderHeadOf]) where the review has folders: each
/// commit newest first, its mark on the line, its type and its words over
/// its sha, its units and its day, then how many of its changes are left,
/// its check once none is; your last review's flag; each force push's
/// ring, `Force-pushed`, over the head it replaced, its day and how many
/// commits it replaced; then where its folder branched from. The commit
/// [open] in History is selected, and a click on one opens it there
/// ([onCommit]). Each commit's row stands in what [markMenuOf] makes of it,
/// given how it stands.
List<Widget> historyListRows(
  Review review, {
  required DateTime now,
  required String? open,
  required ValueChanged<String> onCommit,
  required Widget Function(
    ReviewCommit commit,
    HistoryMarkKind standing,
    Widget row,
  )
  markMenuOf,
  required Widget Function(ReviewFolder folder) folderHeadOf,
}) {
  const look = HistoryLook.list;
  final standings = HistoryStandings(review);
  final opened = open == null ? null : review.commitOf(open);
  final rows = <Widget>[];
  for (final (:folder, :key, :base) in historyFoldersOf(review)) {
    // The list's push says how many it replaced, never which.
    final entries = [
      for (final entry in historyLineOf(review, key))
        if (entry is! HistoryReplaced) entry,
    ];
    if (entries.isEmpty) continue;
    if (folder != null) rows.add(folderHeadOf(folder));
    for (final (at, entry) in entries.indexed) {
      final first = at == 0;
      final last = at == entries.length - 1;
      rows.add(switch (entry) {
        HistoryCommit(:final commit) => AsksLenses(
          key: ValueKey(('history', commit.id)),
          page: review.page,
          commits: [commit],
          child: markMenuOf(
            commit,
            standings.of(commit).mark,
            _ListCommit(
              commit: commit,
              standing: standings.of(commit),
              generated: standings.generatedOf(commit),
              lacked: review.state.notOnGitHub.contains(commit.key),
              now: now,
              first: first,
              last: last,
              selected: identical(commit, opened),
              onTap: () => onCommit(commit.id),
            ),
          ),
        ),
        HistoryReplaced() => const SizedBox.shrink(),
        HistoryPush(:final push) => HistoryRow(
          key: ValueKey(('push', key, push.was, push.head, push.at)),
          look: look,
          mark: const HistoryMark(kind: HistoryMarkKind.push),
          first: first,
          last: last,
          label: 'Force-pushed',
          child: _PushWords(push: push, now: now),
        ),
        HistoryFlag(at: final seenAt) => HistoryRow(
          key: ValueKey(('flag', key)),
          look: look,
          mark: const HistoryMark(kind: HistoryMarkKind.flag),
          first: first,
          last: last,
          label: 'Your review',
          child: _FlagWords(at: seenAt, now: now),
        ),
      });
    }
    rows.add(_Branched(key: ValueKey(('branched', key)), base: base));
  }
  return rows;
}

/// [child], asking the lenses of [commits] of review [page] that aren't
/// read while it shows (S224; review.md, *Code first*): in view of the
/// list that scrolls it, as a commit's row in the Commits list comes into
/// view, never as the list builds it past what shows; at once for one no
/// list scrolls, as the bar's Since your review, or History's card as it
/// opens. Where it stands is read once each frame that built or scrolled it
/// is laid out, never before ([InView]). One whose reading failed waits for
/// the review's next snapshot, or for Again.
class AsksLenses extends ConsumerWidget {
  const AsksLenses({
    super.key,
    required this.page,
    required this.commits,
    required this.child,
  });

  final PageId page;
  final List<ReviewCommit> commits;
  final Widget child;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    // Its commits' keys whose lenses aren't read.
    final unread = [
      for (final commit in commits)
        if (commit.changes == null) commit.key,
    ];
    return InView(
      reads: unread.isNotEmpty,
      onRead: (share) {
        if (share.some) {
          ref.read(backendProvider).showReviewCommits(page, unread);
        }
      },
      child: child,
    );
  }
}

/// A commit's row on the list's line (round 4's `.tlr`), as it [standing]s,
/// [generated] for one of generated code alone, [lacked] for one that isn't
/// on GitHub (S793), which it says last.
class _ListCommit extends StatelessWidget {
  const _ListCommit({
    required this.commit,
    required this.standing,
    required this.generated,
    required this.lacked,
    required this.now,
    required this.first,
    required this.last,
    required this.selected,
    required this.onTap,
  });

  final ReviewCommit commit;
  final ({HistoryMarkKind mark, int? left}) standing;
  final bool generated;
  final bool lacked;
  final DateTime now;
  final bool first;
  final bool last;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final palette = Palette.of(context);
    final (:mark, :left) = standing;
    final kind = commit.kind;
    final words = commit.uncommitted ? _notCommittedWords : kind.words;
    return HistoryRow(
      look: HistoryLook.list,
      mark: HistoryMark(kind: mark),
      first: first,
      last: last,
      label: words,
      selected: selected,
      onTap: onTap,
      trailing: _Count(mark: mark, left: left, generated: generated),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        spacing: 4,
        children: [
          Row(
            spacing: 6,
            children: [
              if (kind.type case final type? when !commit.uncommitted)
                _KindTag(type),
              Flexible(
                child: Text(
                  words,
                  maxLines: 1,
                  softWrap: false,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: 12.5,
                    height: 1.3,
                    color: selected ? palette.ink : palette.ink2,
                  ),
                ),
              ),
            ],
          ),
          if (!commit.uncommitted)
            Row(
              spacing: 6,
              children: [
                Text(
                  commit.short,
                  style: TextStyle(
                    fontFamily: Fonts.mono,
                    fontSize: 10.5,
                    color: palette.ink3,
                  ),
                ),
                for (final landed in commit.landed) _UnitChip(landed.unit),
                Flexible(
                  child: Text(
                    [
                      dayLabel(commit.at, now),
                      if (lacked) notOnGitHub,
                    ].join(' · '),
                    maxLines: 1,
                    softWrap: false,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(fontSize: 11, color: palette.ink3),
                  ),
                ),
              ],
            ),
        ],
      ),
    );
  }
}

/// What a force push's row says (round 4's `.tfp`): Force-pushed, over the
/// head it replaced, its day and how many commits it replaced.
class _PushWords extends StatelessWidget {
  const _PushWords({required this.push, required this.now, this.big = false});

  final ReviewPush push;
  final DateTime now;
  final bool big;

  @override
  Widget build(BuildContext context) {
    final palette = Palette.of(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: 4,
      children: [
        Text(
          'Force-pushed',
          style: TextStyle(
            fontSize: big ? FontSizes.m : 12,
            height: 1.3,
            color: palette.ink3,
          ),
        ),
        Text.rich(
          TextSpan(
            children: [
              TextSpan(
                text: shortSha(push.was),
                style: TextStyle(fontFamily: Fonts.mono, fontSize: 10.5),
              ),
              TextSpan(
                text:
                    ' · ${dayLabel(push.at, now)} · '
                    '${_replacedLabel(push.replaced.length)}',
              ),
            ],
          ),
          maxLines: 1,
          softWrap: false,
          overflow: TextOverflow.ellipsis,
          style: TextStyle(fontSize: 11, color: palette.ink3),
        ),
      ],
    );
  }
}

/// What your last review's row says (round 4's `.tlf`): Your review and
/// when, then a dashed line on to the row's end.
class _FlagWords extends StatelessWidget {
  const _FlagWords({required this.at, required this.now});

  final DateTime? at;
  final DateTime now;

  @override
  Widget build(BuildContext context) {
    final palette = Palette.of(context);
    final hours = Hours.of(context);
    final at = this.at;
    return Row(
      spacing: 6,
      children: [
        Text.rich(
          TextSpan(
            children: [
              const TextSpan(text: 'Your review'),
              if (at != null)
                TextSpan(
                  text: '  ${flagLabel(at, now, hours)}',
                  style: TextStyle(
                    fontWeight: FontWeight.w600,
                    color: palette.ink,
                  ),
                ),
            ],
          ),
          style: TextStyle(fontSize: 11.5, height: 1.3, color: palette.ink3),
        ),
        Expanded(
          child: CustomPaint(
            size: const Size.fromHeight(1),
            painter: _Dashes(ink: palette.ink4),
          ),
        ),
      ],
    );
  }
}

/// A dashed line across (`.tlf-d`).
class _Dashes extends CustomPainter {
  const _Dashes({required this.ink});

  final Color ink;

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()..color = ink;
    for (var x = 0.0; x < size.width; x += 6) {
      canvas.drawRect(
        Rect.fromLTWH(x, 0, math.min(3, size.width - x), 1),
        paint,
      );
    }
  }

  @override
  bool shouldRepaint(_Dashes old) => old.ink != ink;
}

/// Where a folder's line starts (round 4's `.brf`): Branched from its base.
class _Branched extends StatelessWidget {
  const _Branched({super.key, required this.base});

  final String base;

  @override
  Widget build(BuildContext context) {
    final palette = Palette.of(context);
    return Padding(
      padding: const EdgeInsets.fromLTRB(12, 10, 12, 10),
      child: Text.rich(
        TextSpan(
          children: [
            const TextSpan(text: 'Branched from '),
            TextSpan(
              text: shortSha(base),
              style: const TextStyle(fontFamily: Fonts.mono, fontSize: 10.5),
            ),
          ],
        ),
        style: TextStyle(fontSize: 11.5, color: palette.ink4),
      ),
    );
  }
}

/// What commit [key].$2 of review [key].$1 alone changed, from its first
/// parent (S200); with a path, [key].$3, that file alone, its lines read
/// even when folded. Read once while History shows it.
final reviewCommitDiffProvider = FutureProvider.autoDispose
    .family<ReviewCommitDiff, (PageId, String, String?)>(
      (ref, key) => ref
          .watch(backendProvider)
          .reviewCommitDiff(key.$1, key.$2, path: key.$3),
      retry: (_, _) => null,
    );

/// What each mark on History's line means, and that the newest stands
/// first (round 4's `.hv-lg`).
class _Legend extends StatelessWidget {
  const _Legend({super.key});

  @override
  Widget build(BuildContext context) {
    final palette = Palette.of(context);
    final style = TextStyle(fontSize: 11.5, color: palette.ink3);
    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: Row(
        spacing: 18,
        children: [
          Expanded(
            child: Wrap(
              spacing: 18,
              runSpacing: 6,
              children: [
                for (final kind in HistoryMarkKind.values)
                  if (kind != HistoryMarkKind.flag)
                    ExcludeSemantics(
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        spacing: 6,
                        children: [
                          HistoryMark(kind: kind, size: 8),
                          Flexible(child: Text(kind.words, style: style)),
                        ],
                      ),
                    ),
              ],
            ),
          ),
          Text('Newest first', style: style),
        ],
      ),
    );
  }
}

/// Commits a force push replaced, newest first, under its ring or under
/// your review's flag among them ([HistoryReplaced]).
class ReplacedCommits extends StatelessWidget {
  const ReplacedCommits(this.commits, {super.key, required this.now});

  final List<ReviewCommit> commits;
  final DateTime now;

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    spacing: 6,
    children: [
      for (final commit in commits) _Replaced(commit: commit, now: now),
    ],
  );
}

/// A commit a force push replaced, under its ring, muted (round 4's
/// `.rpl`): its sha, its subject, then who and when.
class _Replaced extends StatelessWidget {
  const _Replaced({required this.commit, required this.now});

  final ReviewCommit commit;
  final DateTime now;

  @override
  Widget build(BuildContext context) {
    final palette = Palette.of(context);
    return Row(
      spacing: 10,
      children: [
        Text(
          commit.short,
          style: TextStyle(
            fontFamily: Fonts.mono,
            fontSize: 11,
            color: palette.ink3,
          ),
        ),
        Flexible(
          child: Text(
            commit.subject,
            maxLines: 1,
            softWrap: false,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(fontSize: 12, color: palette.ink3),
          ),
        ),
        Text(
          '${_whoOf(commit)} · ${dayLabel(commit.at, now)}',
          style: TextStyle(fontSize: 12, color: palette.ink4),
        ),
      ],
    );
  }
}

/// A commit's row in History in the code's place (round 4's `.cmt`): its
/// type and subject, how many of its changes are left, as it [standing]s,
/// then its sha, its units, who, when, how many [changes] the review
/// counts, and that it isn't on GitHub, [lacked] (S793), last, so that
/// nothing moves as a push takes it. Once [opened], its header on its own
/// ground (page 72's `.hc`; review.md, *Round 5*'s *Commits*), its foot
/// round where it says nothing more under it ([whole]): who landed it, with
/// their face, its unit and round, when, its sha, and how many [files] it
/// changed, with the lines they add and take, once its diff is read, those
/// the review knows it by before.
class _PageCommit extends StatelessWidget {
  const _PageCommit({
    required this.commit,
    required this.standing,
    required this.changes,
    required this.lacked,
    required this.now,
    required this.first,
    required this.last,
    required this.opened,
    required this.files,
    required this.page,
    required this.whole,
    required this.onTap,
  });

  final ReviewCommit commit;
  final ({HistoryMarkKind mark, int? left}) standing;

  /// How many of its changes the review counts; null while its lens isn't
  /// read (S224), which its line says nothing of until then.
  final int? changes;
  final bool lacked;
  final DateTime now;
  final bool first;
  final bool last;
  final bool opened;
  final List<ReviewFile>? files;
  final PageId page;
  final bool whole;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final palette = Palette.of(context);
    final hours = Hours.of(context);
    final (:mark, :left) = standing;
    final kind = commit.kind;
    final words = commit.uncommitted ? _notCommittedWords : kind.words;
    final muted = TextStyle(fontSize: 11.5, color: palette.ink3);
    return HistoryRow(
      look: HistoryLook.page,
      mark: HistoryMark(kind: mark),
      first: first,
      last: last,
      label: words,
      selected: opened,
      ground: opened ? palette.surface : null,
      radius: !opened
          ? null
          : whole
          ? BorderRadius.circular(Radii.card)
          : const BorderRadius.vertical(top: Radius.circular(Radii.card)),
      onTap: onTap,
      // Open, its count stands on Review its changes under it.
      trailing: opened ? null : _Count(mark: mark, left: left, big: true),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        spacing: opened ? 7 : 5,
        children: [
          Row(
            spacing: 8,
            children: [
              if (kind.type case final type? when !commit.uncommitted)
                _KindTag(type),
              Flexible(
                child: Text(
                  words,
                  maxLines: 1,
                  softWrap: false,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: FontSizes.m,
                    height: 1.3,
                    fontWeight: FontWeight.w600,
                    color: palette.ink,
                  ),
                ),
              ),
            ],
          ),
          if (opened)
            _CommitFacts(commit: commit, lacked: lacked, now: now, files: files)
          else if (!commit.uncommitted)
            Row(
              spacing: 7,
              children: [
                Text(
                  commit.short,
                  style: TextStyle(
                    fontFamily: Fonts.mono,
                    fontSize: 11,
                    color: palette.ink3,
                  ),
                ),
                for (final landed in commit.landed) _UnitChip(landed.unit),
                Flexible(
                  child: Text(
                    [
                      _whoOf(commit),
                      lineTimeLabel(commit.at, now, hours),
                      ?switch (changes) {
                        null => null,
                        0 => HistoryMarkKind.gone.words,
                        final changes => changesLabel(changes),
                      },
                      if (lacked) notOnGitHub,
                    ].join(' · '),
                    maxLines: 1,
                    softWrap: false,
                    overflow: TextOverflow.ellipsis,
                    style: muted,
                  ),
                ),
              ],
            ),
        ],
      ),
    );
  }
}

/// The open commit's facts on its header's second line (page 72's `.t3`):
/// who landed it, with their face, each unit and its round, when, its sha,
/// and how many [files] it changed, with the lines they add and take;
/// before its diff is read, the files the review knows it by. What isn't
/// committed says when it was last edited, and its files.
class _CommitFacts extends StatelessWidget {
  const _CommitFacts({
    required this.commit,
    required this.lacked,
    required this.now,
    required this.files,
  });

  final ReviewCommit commit;
  final bool lacked;
  final DateTime now;
  final List<ReviewFile>? files;

  @override
  Widget build(BuildContext context) {
    final palette = Palette.of(context);
    final hours = Hours.of(context);
    final muted = TextStyle(fontSize: FontSizes.s, color: palette.ink3);
    final member = commit.landed.firstOrNull?.member;
    final files = this.files;
    var added = 0;
    var removed = 0;
    for (final file in files ?? const <ReviewFile>[]) {
      added += file.lines.added;
      removed += file.lines.removed;
    }
    final count = files?.length ?? commit.files.length;
    // That it isn't on GitHub, after its files, which a push then leaves
    // where they stand; on the phone, before them (S793).
    final last = FormFactor.of(context) != FormFactor.phone && count > 0;
    // What isn't committed, as its title says, says when it was last
    // edited.
    final parts = <InlineSpan>[
      if (commit.uncommitted)
        TextSpan(text: flagLabel(commit.at, now, hours))
      else ...[
        TextSpan(
          text: _whoOf(commit),
          style: TextStyle(fontWeight: FontWeight.w500, color: palette.ink2),
        ),
        for (final landed in commit.landed)
          TextSpan(text: '${landed.unit}, round ${landed.round}'),
        TextSpan(text: flagLabel(commit.at, now, hours)),
        TextSpan(
          text: commit.short,
          style: TextStyle(
            fontFamily: Fonts.mono,
            fontSize: 11.5,
            color: palette.ink2,
          ),
        ),
        if (lacked && !last) const TextSpan(text: notOnGitHub),
      ],
    ];
    final line = StrutStyle.fromTextStyle(
      DefaultTextStyle.of(context).style.merge(muted),
      forceStrutHeight: true,
    );
    final facts = [
      for (final part in parts)
        // Each in a line as tall as the others', so that the sha's own type
        // stands on their baseline.
        Text.rich(part, style: muted, strutStyle: line),
      if (count > 0)
        files == null
            ? Text(countLabel(count, 'file'), style: muted)
            : ChangedLines(
                files: count,
                added: added,
                removed: removed,
                style: muted,
              ),
      if (lacked && last) Text(notOnGitHub, style: muted),
    ];
    return Row(
      spacing: 6,
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        if (member != null) _LandedFace(lands: commit.landed, size: 16),
        // Those that don't fit beside the ones before them go to a line under
        // them, whole, on the phone and in a narrow panel alike (L685).
        Flexible(
          child: FactsFlow(
            separators: [
              for (var at = 1; at < facts.length; at++) ...[true, false],
            ],
            children: [
              for (final (at, fact) in facts.indexed) ...[
                if (at > 0)
                  Text(' · ', style: muted.copyWith(color: palette.ink4)),
                fact,
              ],
            ],
          ),
        ),
      ],
    );
  }
}

/// The face of who landed a commit, by its first unit, as its team names
/// them ([landedFaceOf]); its room alone for a team or member that's gone.
class _LandedFace extends ConsumerWidget {
  const _LandedFace({required this.lands, required this.size});

  final List<CodeLanded> lands;
  final double size;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final chat = ref.watch(
      chatsProvider.select((chats) => landedFaceOf(chats.value, lands)),
    );
    return chat == null
        ? SizedBox.square(dimension: size)
        : ChatAvatar(chat: chat, size: size, dot: false);
  }
}

/// The review's file a commit's file at [path] is: the one at that path,
/// else the one renamed from it since, whose changes carry the commit's on.
ReviewFile? reviewFileOf(Review review, String path) =>
    review.fileAt(path) ??
    review.files.where((file) => file.from == path).firstOrNull;

/// The lines Go to it in this review takes the review's code to for
/// [commit]'s file at [path] (pin 14), in the review's file it is
/// ([reviewFileOf]): those it wrote at the head in the first of the
/// review's changes it wrote lines in there, else those it removed there,
/// at the base; none where the review holds none of its changes in the
/// file, as once a later commit undid them, or for generated code.
CodeLines? goToLinesOf(Review review, ReviewCommit commit, String path) {
  final file = reviewFileOf(review, path);
  if (file == null || file.generated) return null;
  final mine = {...?commit.changes};
  final change = file.changes
      .where((change) => mine.contains(change.id))
      .firstOrNull;
  if (change == null) return null;
  final wrote = [
    for (final line in change.lines)
      if (review.writerOf(file, line) == commit.sha && line.newLine != null)
        line.newLine!,
  ];
  if (wrote.isNotEmpty) {
    return (
      file: file.path,
      first: wrote.reduce(math.min),
      last: wrote.reduce(math.max),
      side: CodeSide.head,
    );
  }
  final took = [
    for (final line in change.lines)
      if (review.writerOf(file, line) == commit.sha && line.oldLine != null)
        line.oldLine!,
  ];
  if (took.isNotEmpty) {
    return (
      file: file.from ?? file.path,
      first: took.reduce(math.min),
      last: took.reduce(math.max),
      side: CodeSide.base,
    );
  }
  // Its lines not told apart, the change's first line at the head.
  return (
    file: file.path,
    first: change.newStart,
    last: math.max(change.newStart, change.newEnd - 1),
    side: CodeSide.head,
  );
}
