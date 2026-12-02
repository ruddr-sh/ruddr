import 'dart:math' as math;

import 'package:flutter/widgets.dart';
import 'package:flutter_hooks/flutter_hooks.dart';
import 'package:hooks_riverpod/hooks_riverpod.dart';

import '../backend/backend.dart';
import '../model/page.dart' show PageId;
import '../model/review.dart';
import '../theme/form_factor.dart';
import '../theme/palette.dart';
import '../theme/tokens.dart';
import '../widgets/buttons.dart';
import '../widgets/glide_list.dart';
import '../widgets/glyph.dart';
import '../widgets/shown_fade.dart';
import '../widgets/state_fade.dart';
import '../widgets/wheel_glide.dart';
import 'code_wrap.dart' show codeWrapsProvider;
import 'files_state.dart' show FilesTree;
import 'list_groups.dart';
import 'on_its_way.dart'
    show OnItsWayLine, ViewFailed, ViewReading, useOnItsWay, waitOf;
import 'path_tree.dart';
import 'review_code.dart'
    show CodeLines, addedGround, changesLabel, removedGround;
import 'review_state.dart';
import 'time.dart';

// History, as the first design's (A154; review.md, *Round 4*, Commits, as
// the first design's History; round 4's `.tl`, `.hv` and `.htl`): the review's
// commits on one line, newest first, each with its dot while it has changes
// to review, green with its check once reviewed; a flag where your last
// review stood; a dashed ring where a force push replaced commits, the
// replaced ones under it. In the list, under the Commits key, All changes or
// Since your review over it; in the code's place, the open commit on its
// own ground, its facts, its message and its files, a file's diff under it.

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
  final seenAt = review.state.seenAt;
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
  left('has changes to review'),
  done('reviewed'),
  gone('nothing of it left at the head'),
  push('a head before a force push'),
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
    : _rows = {for (final row in review.state.commits) row.key: row},
      _generated = {
        for (final file in review.files)
          if (file.generated)
            for (final change in file.changes) change.id,
      };

  final Map<String, ReviewRow> _rows;
  final Set<String> _generated;

  /// How [commit] stands, by its row: nothing of it left once it holds no
  /// change at the head; reviewed once its row is, or counts none left;
  /// else with the changes its row counts left, none for one of generated
  /// code alone, which counts none until reviewed (S160). One whose lens
  /// isn't read yet (S224) stands in its row's group, reviewed or with
  /// changes left, their count null until it's read.
  ({HistoryMarkKind mark, int? left}) of(ReviewCommit commit) {
    final changes = commit.changes;
    final row = _rows[commit.key];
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
      _rows[commit.key]?.group == ReviewGroup.generated;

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

  @override
  Widget build(BuildContext context) {
    final palette = Palette.of(context);
    final hovered = useState(false);
    final onTap = this.onTap;
    final row = StateFade(
      on: onTap != null && (hovered.value || selected),
      builder: (context, t, _) => DecoratedBox(
        decoration: BoxDecoration(
          color:
              ground ??
              (selected
                  ? palette.hoverRaised
                  : palette.hover.withValues(alpha: palette.hover.a * t)),
          borderRadius: radius ?? BorderRadius.circular(Radii.control),
        ),
        child: CustomPaint(
          // A row with no mark, the open commit's detail, carries the line
          // on through it to what's below, and none past its line's last.
          painter: mark == null && last
              ? null
              : _Rail(
                  x: look.lineX,
                  mark: look.markY,
                  first: first,
                  last: last,
                  through: mark == null,
                  ink: palette.ink4.withValues(alpha: palette.ink4.a * .55),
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

/// The line through History's marks (`.tl::before`): from the first's
/// middle, or the row's top, to the last's middle, or the row's foot; from
/// top to foot [through] a row with no mark.
class _Rail extends CustomPainter {
  const _Rail({
    required this.x,
    required this.mark,
    required this.first,
    required this.last,
    required this.ink,
    this.through = false,
  });

  final double x;
  final double mark;
  final bool first;
  final bool last;
  final bool through;
  final Color ink;

  @override
  void paint(Canvas canvas, Size size) {
    if (first && last) return;
    final top = first && !through ? mark : 0.0;
    final foot = last && !through ? mark : size.height;
    canvas.drawRect(
      Rect.fromLTRB(x - 1, top, x + 1, foot),
      Paint()..color = ink,
    );
  }

  @override
  bool shouldRepaint(_Rail old) =>
      old.x != x ||
      old.mark != mark ||
      old.first != first ||
      old.last != last ||
      old.through != through ||
      old.ink != ink;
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
      decoration: BoxDecoration(
        color: palette.hoverRaised,
        borderRadius: BorderRadius.circular(4),
      ),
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
      decoration: BoxDecoration(
        color: palette.accentSoft,
        borderRadius: BorderRadius.circular(4),
      ),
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
String flagLabel(DateTime at, DateTime now) {
  final local = at.toLocal();
  String two(int n) => n.toString().padLeft(2, '0');
  return '${dayLabel(at, now)}, ${two(local.hour)}:${two(local.minute)}';
}

/// When a commit was written, whole, as its facts say it: `Tue, Nov 24,
/// 2026, 17:11`.
String commitDateLabel(DateTime at) {
  const weekdays = ['Mon', 'Tue', 'Wed', 'Thu', 'Fri', 'Sat', 'Sun'];
  final local = at.toLocal();
  String two(int n) => n.toString().padLeft(2, '0');
  // Its date with its year, whatever year it's now.
  final date = dayLabel(at, DateTime(local.year + 1));
  return '${weekdays[local.weekday - 1]}, $date, '
      '${two(local.hour)}:${two(local.minute)}';
}

/// What isn't committed yet, as its row and its facts name it.
final _notCommittedWords =
    '${notCommitted[0].toUpperCase()}${notCommitted.substring(1)}';

/// [count] commits replaced, as a push's line says it.
String _replacedLabel(int count) =>
    '$count ${count == 1 ? 'commit' : 'commits'} replaced';

/// History's head in the list (round 4's `.hs-h`): its icon and its name,
/// a click opening History in the code's place ([onTap]).
class HistoryListHead extends HookWidget {
  const HistoryListHead({super.key, required this.onTap});

  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final palette = Palette.of(context);
    final hovered = useState(false);
    return ListButton(
      hovered: hovered,
      label: 'History',
      onTap: onTap,
      child: StateFade(
        on: hovered.value,
        builder: (context, t, _) => Container(
          height: FormFactor.of(context) == FormFactor.phone ? 40 : 30,
          padding: const EdgeInsets.symmetric(horizontal: 10),
          decoration: BoxDecoration(
            color: palette.hover.withValues(alpha: palette.hover.a * t),
            borderRadius: BorderRadius.circular(Radii.control),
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
    return Semantics(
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
            height: FormFactor.of(context) == FormFactor.phone ? 40 : 32,
            padding: const EdgeInsets.symmetric(horizontal: 10),
            decoration: BoxDecoration(
              color: on
                  ? palette.hoverRaised
                  : palette.hover.withValues(alpha: palette.hover.a * t),
              borderRadius: BorderRadius.circular(Radii.control),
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
/// ([onCommit]).
List<Widget> historyListRows(
  Review review, {
  required DateTime now,
  required String? open,
  required ValueChanged<String> onCommit,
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
          child: _ListCommit(
            commit: commit,
            standing: standings.of(commit),
            generated: standings.generatedOf(commit),
            now: now,
            first: first,
            last: last,
            selected: identical(commit, opened),
            onTap: () => onCommit(commit.id),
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
/// is laid out, never before. One whose reading failed waits for the
/// review's next snapshot, or for Again.
class AsksLenses extends ConsumerStatefulWidget {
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
  ConsumerState<AsksLenses> createState() => _AsksLensesState();
}

class _AsksLensesState extends ConsumerState<AsksLenses> {
  /// Where the list that scrolls it stands, while one does.
  ScrollPosition? _position;

  /// Whether it asks once the frame on its way is laid out.
  var _asking = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final position = Scrollable.maybeOf(context)?.position;
    if (identical(position, _position)) return;
    _position?.removeListener(_askOnceLaidOut);
    _position = position?..addListener(_askOnceLaidOut);
  }

  @override
  void dispose() {
    _position?.removeListener(_askOnceLaidOut);
    super.dispose();
  }

  /// Asks once the frame on its way has laid it out where it now stands:
  /// a scroll moves it before that frame lays it out.
  void _askOnceLaidOut() {
    if (_asking || _unread.isEmpty) return;
    _asking = true;
    WidgetsBinding.instance
      ..addPostFrameCallback((_) {
        _asking = false;
        _ask();
      })
      ..ensureVisualUpdate();
  }

  /// Its commits' keys whose lenses aren't read.
  List<String> get _unread => [
    for (final commit in widget.commits)
      if (commit.changes == null) commit.key,
  ];

  /// Asks its commits' lenses that aren't read, while it's in view.
  void _ask() {
    if (!mounted) return;
    final unread = _unread;
    if (unread.isEmpty || !_inView()) return;
    ref.read(backendProvider).showReviewCommits(widget.page, unread);
  }

  /// Whether some of it shows in the list that scrolls it, or, in none, at
  /// all, once laid out.
  bool _inView() {
    final box = context.findRenderObject();
    if (box is! RenderBox || !box.attached || !box.hasSize) return false;
    final list = Scrollable.maybeOf(context)?.context.findRenderObject();
    if (list is! RenderBox || !list.attached || !list.hasSize) return true;
    final shown = MatrixUtils.transformRect(
      box.getTransformTo(list),
      Offset.zero & box.size,
    );
    return shown.overlaps(Offset.zero & list.size);
  }

  @override
  Widget build(BuildContext context) {
    _askOnceLaidOut();
    return widget.child;
  }
}

/// A commit's row on the list's line (round 4's `.tlr`), as it [standing]s,
/// [generated] for one of generated code alone.
class _ListCommit extends StatelessWidget {
  const _ListCommit({
    required this.commit,
    required this.standing,
    required this.generated,
    required this.now,
    required this.first,
    required this.last,
    required this.selected,
    required this.onTap,
  });

  final ReviewCommit commit;
  final ({HistoryMarkKind mark, int? left}) standing;
  final bool generated;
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
                    dayLabel(commit.at, now),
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
                  text: '  ${flagLabel(at, now)}',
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

/// History in the code's place (round 4's `.hv`; A154): what each mark
/// means and that the newest stands first, then each folder's line under
/// its head where the review has folders: each commit on its row, its mark
/// on the line, its type and subject over its sha, its units and who, when
/// and how many changes; the one [open] on its own ground, its facts, its
/// message, Review its changes ([onReview]) and Only its changes, and its
/// files, a file of it opening its diff under it until Close, Go to it in
/// this review taking the review's code to its lines ([onGoTo]); your last
/// review's flag; each force push's ring, the commits it replaced under
/// it, muted. A click on a commit opens it in place ([onOpen]).
class ReviewHistory extends HookConsumerWidget {
  const ReviewHistory({
    super.key,
    required this.review,
    required this.open,
    required this.onOpen,
    required this.onReview,
    required this.onGoTo,
    required this.folderHeadOf,
  });

  final Review review;

  /// The commit open in place, by its id ([ReviewCommit.id]); the newest
  /// for none.
  final String? open;
  final ValueChanged<String> onOpen;
  final ValueChanged<String> onReview;

  /// Go to it in this review on [commit]'s file at [path], as
  /// [goToLinesOf] finds its lines in the review as it then stands.
  final void Function(ReviewCommit commit, String path) onGoTo;
  final Widget Function(ReviewFolder folder) folderHeadOf;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    // A commit of today says its time until midnight, then its day
    // (lineTimeLabelChanges), its year from New Year's Day.
    final now = useTime(
      ref.watch(clockProvider),
      (now) => DateTime(now.year, now.month, now.day + 1),
    );
    final open = this.open ?? newestCommitOf(review);
    // What it is now: what isn't committed stays open through each edit.
    final opened = open == null ? null : review.commitOf(open);
    // The files of the open commit whose diffs show under it, as a click on
    // one or Only its changes opens them, by the commit they're of: none
    // once another opens.
    final showing = useState<(String?, Set<String>)>((null, const {}));
    final shown = showing.value.$1 == open ? showing.value.$2 : <String>{};
    void show(Set<String> paths) => showing.value = (open, paths);
    // What the open commit alone changed, read once it opens; its reading
    // failed says so, and reads it again (loading.md).
    final diffKey = opened == null ? null : (review.page, opened.key, null);
    final diffRead = diffKey == null
        ? null
        : ref.watch(reviewCommitDiffProvider(diffKey));
    final diff = diffRead?.value;
    final diffWait = diffKey == null || diffRead == null
        ? null
        : waitOf(
            diffRead,
            reading: 'Reading its files',
            failed: "Couldn't read its files",
            again: () => ref.invalidate(reviewCommitDiffProvider(diffKey)),
          );
    const look = HistoryLook.page;
    final palette = Palette.of(context);
    final standings = HistoryStandings(review);
    final children = <Widget>[const _Legend(key: ValueKey('legend'))];
    for (final (:folder, :key, base: _) in historyFoldersOf(review)) {
      final entries = historyLineOf(review, key);
      if (entries.isEmpty) continue;
      if (folder != null) children.add(folderHeadOf(folder));
      for (final (at, entry) in entries.indexed) {
        final first = at == 0;
        final last = at == entries.length - 1;
        switch (entry) {
          case HistoryCommit(:final commit):
            final isOpen = identical(commit, opened);
            final standing = standings.of(commit);
            final stays = commit.id;
            children.add(
              // Its lens read as its card opens.
              AsksLenses(
                key: ValueKey(('history', stays)),
                page: review.page,
                commits: [if (isOpen) commit],
                child: _PageCommit(
                  commit: commit,
                  standing: standing,
                  changes: standings.countedOf(commit),
                  now: now,
                  first: first,
                  last: last,
                  opened: isOpen,
                  onTap: () => onOpen(stays),
                ),
              ),
            );
            if (!isOpen) break;
            final files = diff?.files ?? const <ReviewFile>[];
            final panels = [
              for (final file in files)
                if (shown.contains(file.path)) file,
            ];
            children.add(
              HistoryCommitDetail(
                key: ValueKey(('detail', stays)),
                review: review,
                commit: commit,
                standing: standing,
                files: files,
                read: diff != null,
                reading: diffWait is ViewReading,
                failed: diffWait is ViewFailed ? diffWait : null,
                last: last,
                foot: panels.isEmpty,
                shown: shown,
                onShown: show,
                onOpen: onOpen,
                onReview: onReview,
              ),
            );
            // Each diff opens in place under the commit's detail, on its
            // ground, as the rows below glide down (motion.md: what
            // arrives opens in place).
            for (final (at, file) in panels.indexed) {
              children.add(
                HistoryRow(
                  key: ValueKey(('diff', stays, file.path)),
                  look: look,
                  mark: null,
                  first: false,
                  last: last,
                  label: 'Diff of ${file.path}',
                  ground: palette.surface,
                  radius: at == panels.length - 1
                      ? const BorderRadius.vertical(bottom: Radius.circular(10))
                      : BorderRadius.zero,
                  child: HistoryDiff(
                    review: review,
                    commit: commit,
                    file: file,
                    onClose: () => show({...shown}..remove(file.path)),
                    onGoTo: onGoTo,
                  ),
                ),
              );
            }
          case HistoryPush(:final push, :final replaced):
            children.add(
              HistoryRow(
                key: ValueKey(('push', key, push.was, push.head, push.at)),
                look: look,
                mark: const HistoryMark(kind: HistoryMarkKind.push),
                first: first,
                last: last,
                label: 'Force-pushed',
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  spacing: 6,
                  children: [
                    _PushWords(push: push, now: now, big: true),
                    if (replaced.isNotEmpty)
                      ReplacedCommits(replaced, now: now),
                  ],
                ),
              ),
            );
          case HistoryReplaced(:final push, :final commits):
            children.add(
              HistoryRow(
                key: ValueKey(('replaced', key, push.was, push.head, push.at)),
                look: look,
                mark: null,
                first: first,
                last: last,
                label: _replacedLabel(commits.length),
                child: ReplacedCommits(commits, now: now),
              ),
            );
          case HistoryFlag(at: final seenAt):
            children.add(
              HistoryRow(
                key: ValueKey(('flag', key)),
                look: look,
                mark: const HistoryMark(kind: HistoryMarkKind.flag),
                first: first,
                last: last,
                label: 'Your review',
                child: _FlagWords(at: seenAt, now: now),
              ),
            );
        }
      }
    }
    return Semantics(
      container: true,
      label: 'History',
      child: ColoredBox(
        color: palette.page,
        // It builds only the rows that show, however long the line (L236).
        child: GlideScrollView.slivers(
          padding: const EdgeInsets.fromLTRB(20, 14, 20, 24),
          slivers: [GlideList(children: children)],
        ),
      ),
    );
  }
}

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
                          Text(kind.words, style: style),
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
/// then its sha, its units, and who, when and how many [changes] the
/// review counts; on its own ground once [opened], its detail under it
/// ([HistoryCommitDetail]).
class _PageCommit extends StatelessWidget {
  const _PageCommit({
    required this.commit,
    required this.standing,
    required this.changes,
    required this.now,
    required this.first,
    required this.last,
    required this.opened,
    required this.onTap,
  });

  final ReviewCommit commit;
  final ({HistoryMarkKind mark, int? left}) standing;

  /// How many of its changes the review counts; null while its lens isn't
  /// read (S224), which its line says nothing of until then.
  final int? changes;
  final DateTime now;
  final bool first;
  final bool last;
  final bool opened;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final palette = Palette.of(context);
    final (:mark, :left) = standing;
    final kind = commit.kind;
    final words = commit.uncommitted ? _notCommittedWords : kind.words;
    return HistoryRow(
      look: HistoryLook.page,
      mark: HistoryMark(kind: mark),
      first: first,
      last: last,
      label: words,
      selected: opened,
      ground: opened ? palette.surface : null,
      radius: opened
          ? const BorderRadius.vertical(top: Radius.circular(10))
          : null,
      onTap: onTap,
      trailing: _Count(mark: mark, left: left, big: true),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        spacing: 5,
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
          if (!commit.uncommitted)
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
                      lineTimeLabel(commit.at, now),
                      ?switch (changes) {
                        null => null,
                        0 => HistoryMarkKind.gone.words,
                        final changes => changesLabel(changes),
                      },
                    ].join(' · '),
                    maxLines: 1,
                    softWrap: false,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(fontSize: 11.5, color: palette.ink3),
                  ),
                ),
              ],
            ),
        ],
      ),
    );
  }
}

/// The open commit's detail on its ground (round 4's `.cmt-b`; pins 13
/// and 14): its facts, its commit, its parents, a listed one opening in
/// place ([onOpen]), its units or its author, and its date; its message;
/// Review its changes, its lens ([onReview]), with how many of its changes
/// are left as it [standing]s, and Only its changes, every file's diff
/// under it; its [files] as a tree, once [read], each marked as its changes
/// stand in the review, with the lines it adds and removes, a click
/// showing its diff alone under it, [shown] holding those that show
/// ([onShown]);
/// while they're [reading], the line of what's on its way once it has been
/// a while, and once their reading [failed], what failed and why, the line
/// reading them again; its ground's foot rounded at the [foot] of what it
/// opens.
class HistoryCommitDetail extends StatelessWidget {
  const HistoryCommitDetail({
    super.key,
    required this.review,
    required this.commit,
    required this.standing,
    required this.files,
    required this.read,
    this.reading = false,
    this.failed,
    required this.last,
    required this.foot,
    required this.shown,
    required this.onShown,
    required this.onOpen,
    required this.onReview,
  });

  final Review review;
  final ReviewCommit commit;
  final ({HistoryMarkKind mark, int? left}) standing;
  final List<ReviewFile> files;
  final bool read;
  final bool reading;
  final ViewFailed? failed;
  final bool last;
  final bool foot;
  final Set<String> shown;
  final ValueChanged<Set<String>> onShown;
  final ValueChanged<String> onOpen;
  final ValueChanged<String> onReview;

  @override
  Widget build(BuildContext context) {
    final palette = Palette.of(context);
    final paths = [for (final file in files) file.path];
    final (:mark, :left) = standing;
    final facts = _Facts(review: review, commit: commit, onOpen: onOpen);
    // Its subject strong, as the drawing's one line (`.cmsg`), and what
    // its message says after it as words; what isn't committed has none.
    final whole = commit.uncommitted
        ? _notCommittedWords
        : (commit.message ?? commit.subject).trimRight();
    final cut = whole.indexOf('\n');
    final body = cut < 0 ? '' : whole.substring(cut).trim();
    final message = Text.rich(
      TextSpan(
        children: [
          TextSpan(
            text: cut < 0 ? whole : whole.substring(0, cut),
            style: const TextStyle(fontWeight: FontWeight.w600),
          ),
          if (body.isNotEmpty)
            TextSpan(
              text: '\n\n$body',
              style: TextStyle(fontSize: FontSizes.s, color: palette.ink2),
            ),
        ],
      ),
      style: TextStyle(fontSize: FontSizes.m, height: 1.45, color: palette.ink),
    );
    final actions = Wrap(
      spacing: 8,
      runSpacing: 8,
      children: [
        // Its lens on its way (S224), as its card opening reads it, offers
        // it too.
        if (commit.changes?.isNotEmpty ?? true)
          Button(
            label: mark == HistoryMarkKind.left && left != null
                ? 'Review its changes · $left'
                : 'Review its changes',
            small: true,
            onPressed: () => onReview(commit.id),
          ),
        if (paths.isNotEmpty)
          Button(
            label: 'Only its changes',
            small: true,
            onPressed: () =>
                onShown(shown.length == paths.length ? const {} : {...paths}),
          ),
      ],
    );
    // A file of it shows its diff alone, in place of those shown, until its
    // Close (L279).
    final tree = _CommitFiles(
      review: review,
      commit: commit,
      files: files,
      read: read,
      reading: reading,
      failed: failed,
      shown: shown,
      onFile: (path) => onShown({path}),
    );
    return HistoryRow(
      look: HistoryLook.page,
      mark: null,
      first: false,
      last: last,
      label:
          '${commit.uncommitted ? _notCommittedWords : commit.short} '
          'in detail',
      ground: palette.surface,
      radius: foot
          ? const BorderRadius.vertical(bottom: Radius.circular(10))
          : BorderRadius.zero,
      child: LayoutBuilder(
        builder: (context, room) {
          final words = Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              facts,
              Padding(
                padding: const EdgeInsets.fromLTRB(0, 16, 0, 14),
                child: message,
              ),
              actions,
            ],
          );
          // Side by side given the room, else the files under.
          return room.maxWidth >= 560
              ? Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  spacing: 20,
                  children: [
                    Expanded(child: words),
                    Expanded(child: tree),
                  ],
                )
              : Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  spacing: 16,
                  children: [words, tree],
                );
        },
      ),
    );
  }
}

/// The open commit's facts (round 4's `.cmt-d dl`): Commit, its sha whole;
/// Parent, each a link where History lists it; Unit, each that landed it
/// with its round, or Author; and Date.
class _Facts extends StatelessWidget {
  const _Facts({
    required this.review,
    required this.commit,
    required this.onOpen,
  });

  final Review review;
  final ReviewCommit commit;
  final ValueChanged<String> onOpen;

  @override
  Widget build(BuildContext context) {
    final palette = Palette.of(context);
    final label = TextStyle(fontSize: 12, height: 1.4, color: palette.ink3);
    final value = TextStyle(fontSize: 12, height: 1.4, color: palette.ink);
    final mono = value.copyWith(fontFamily: Fonts.mono, fontSize: 11);
    Widget fact(String name, Widget what) => Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        SizedBox(width: 74, child: Text(name, style: label)),
        Expanded(child: what),
      ],
    );
    // What isn't committed runs over its folder's head.
    final parents = commit.uncommitted && commit.parents.isEmpty
        ? [
            review.folders
                    .where((folder) => folder.key == commit.folderKey)
                    .firstOrNull
                    ?.head ??
                review.head,
          ]
        : commit.parents;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: 6,
      children: [
        fact(
          'Commit',
          commit.uncommitted
              ? Text(_notCommittedWords, style: value)
              : Text(
                  commit.sha,
                  maxLines: 1,
                  softWrap: false,
                  overflow: TextOverflow.ellipsis,
                  style: mono,
                ),
        ),
        fact(
          parents.length > 1 ? 'Parents' : 'Parent',
          parents.isEmpty
              ? Text('none', style: value.copyWith(color: palette.ink3))
              : Wrap(
                  spacing: 8,
                  children: [
                    for (final parent in parents)
                      switch (review.commits
                          .where(
                            (each) =>
                                each.sha == parent &&
                                each.folderKey == commit.folderKey,
                          )
                          .firstOrNull) {
                        final listed? => GestureDetector(
                          onTap: () => onOpen(listed.id),
                          child: MouseRegion(
                            cursor: SystemMouseCursors.click,
                            child: Text(
                              shortSha(parent),
                              style: mono.copyWith(color: palette.kind2),
                            ),
                          ),
                        ),
                        null => Text(shortSha(parent), style: mono),
                      },
                  ],
                ),
        ),
        if (commit.landed.isNotEmpty)
          fact(
            commit.landed.length > 1 ? 'Units' : 'Unit',
            Text(
              [
                for (final landed in commit.landed)
                  '${landed.unit}, round ${landed.round}',
              ].join(' · '),
              style: value,
            ),
          )
        else if (commit.author.isNotEmpty)
          fact('Author', Text(commit.author, style: value)),
        fact('Date', Text(commitDateLabel(commit.at), style: value)),
      ],
    );
  }
}

/// The open commit's files (round 4's `.cmt-f`): how many, with the lines
/// they add and remove, then their tree, folders first, each file marked
/// as its changes of the commit stand in the review: a dot while one is
/// left, a check once each is reviewed, a ring once none is left at the
/// head; a click opening its diff ([onFile]), the files [shown] selected.
/// While its diff is [reading], the files the review knows it by, counted
/// once it knows some, and the line of what's on its way once it has been
/// a while (loading.md); once its reading [failed], what failed and why
/// under them, the line reading it again.
class _CommitFiles extends HookWidget {
  const _CommitFiles({
    required this.review,
    required this.commit,
    required this.files,
    required this.read,
    required this.reading,
    required this.failed,
    required this.shown,
    required this.onFile,
  });

  final Review review;
  final ReviewCommit commit;
  final List<ReviewFile> files;
  final bool read;
  final bool reading;
  final ViewFailed? failed;
  final Set<String> shown;
  final ValueChanged<String> onFile;

  @override
  Widget build(BuildContext context) {
    final palette = Palette.of(context);
    final folded = useState(const <String>{});
    final long = useOnItsWay(reading ? true : null) != null;
    final paths = read ? [for (final file in files) file.path] : commit.files;
    final byPath = {for (final file in files) file.path: file};
    var added = 0;
    var removed = 0;
    for (final file in files) {
      added += file.lines.added;
      removed += file.lines.removed;
    }
    final tree = FilesTree.ofPaths(paths);
    final marked = review.state.marked;
    final mine = {...?commit.changes};
    // How the commit's changes in the review's file at [path] stand: left
    // while its lens is on its way (S224).
    HistoryMarkKind markOf(String path) {
      if (commit.changes == null) return HistoryMarkKind.left;
      final changes = [
        for (final change
            in reviewFileOf(review, path)?.changes ?? const <ReviewChange>[])
          if (mine.contains(change.id)) change,
      ];
      if (changes.isEmpty) return HistoryMarkKind.gone;
      return changes.every((change) => marked.contains(change.id))
          ? HistoryMarkKind.done
          : HistoryMarkKind.left;
    }

    final count = TextStyle(
      fontFamily: Fonts.mono,
      fontSize: 10.5,
      fontWeight: FontWeight.w500,
      color: palette.ink3,
    );
    return Container(
      padding: const EdgeInsets.only(left: 16),
      decoration: BoxDecoration(
        border: Border(left: BorderSide(color: palette.line)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        spacing: 1,
        children: [
          if (read || paths.isNotEmpty)
            Padding(
              padding: const EdgeInsets.only(bottom: 4),
              child: Row(
                spacing: 6,
                children: [
                  Text(
                    '${paths.length} ${paths.length == 1 ? 'file' : 'files'}',
                    style: count,
                  ),
                  if (read && (added > 0 || removed > 0))
                    ChangedLines(added: added, removed: removed, style: count),
                ],
              ),
            ),
          if (failed case final failed?)
            Padding(
              padding: const EdgeInsets.only(bottom: 4),
              child: OnItsWayLine.failed(failed),
            )
          else if (long)
            const Padding(
              padding: EdgeInsets.only(bottom: 4),
              child: OnItsWayLine(what: 'Reading its files'),
            ),
          for (final (:entry, :label, :lines) in walkTree(
            under: tree.under,
            open: (path) => !folded.value.contains(path),
          ))
            if (entry.folder)
              PathTreeRow(
                key: ValueKey(('folder', entry.path)),
                lines: lines,
                height: 24,
                label: label,
                expanded: !folded.value.contains(entry.path),
                onTap: () => folded.value = folded.value.contains(entry.path)
                    ? ({...folded.value}..remove(entry.path))
                    : {...folded.value, entry.path},
                lead: Glyph(
                  folded.value.contains(entry.path)
                      ? Glyphs.chevronRight
                      : Glyphs.chevronDown,
                  size: 12,
                  color: palette.ink4,
                ),
                builder: (context, _) => Text(
                  label,
                  maxLines: 1,
                  softWrap: false,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(fontSize: 12, color: palette.ink2),
                ),
              )
            else
              PathTreeRow(
                key: ValueKey(('file', entry.path)),
                lines: lines,
                height: 24,
                label: entry.name,
                selected: shown.contains(entry.path),
                ground: shown.contains(entry.path) ? palette.accentSoft : null,
                onTap: () => onFile(entry.path),
                lead: HistoryMark(kind: markOf(entry.path), size: 7),
                builder: (context, _) => Row(
                  spacing: 6,
                  children: [
                    Expanded(
                      child: Text(
                        entry.name,
                        maxLines: 1,
                        softWrap: false,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          fontFamily: Fonts.mono,
                          fontSize: 11.5,
                          color: palette.ink,
                        ),
                      ),
                    ),
                    if (byPath[entry.path]?.lines case (
                      :final added,
                      :final removed,
                    ) when added > 0 || removed > 0)
                      ChangedLines(
                        added: added,
                        removed: removed,
                        style: count,
                      ),
                  ],
                ),
              ),
        ],
      ),
    );
  }
}

/// A file of the open commit's diff under it (round 4's `.dfp`; pin 14):
/// its head, Diff, its path and its commit, and Close ([onClose]); each
/// change's head, then its lines, old and new numbers side by side, added
/// and removed as the code colours them; then Go to it in this review,
/// where the review holds a change of the commit in the file, taking its
/// code to the lines the commit wrote there ([onGoTo]). A folded file's
/// lines are read as it opens: the line of what's on its way once it has
/// been a while, or, once their reading failed, what failed and why, the
/// line reading them again (loading.md). Long lines wrap as the code's do
/// while its Wrap is on; else they stand whole, the lines scrolling
/// sideways.
class HistoryDiff extends HookConsumerWidget {
  const HistoryDiff({
    super.key,
    required this.review,
    required this.commit,
    required this.file,
    required this.onClose,
    required this.onGoTo,
  });

  final Review review;
  final ReviewCommit commit;
  final ReviewFile file;
  final VoidCallback onClose;

  /// Go to it in this review, on [commit]'s [file], as [goToLinesOf] finds
  /// its lines in the review as it then stands.
  final void Function(ReviewCommit commit, String path) onGoTo;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final palette = Palette.of(context);
    final folded = file.changes.every((change) => change.lines.isEmpty);
    final key = (review.page, commit.key, file.path);
    final reading = folded ? ref.watch(reviewCommitDiffProvider(key)) : null;
    final read = reading == null
        ? file
        : reading.value?.files
              .where((each) => each.path == file.path)
              .firstOrNull;
    final wait = reading == null
        ? null
        : waitOf(
            reading,
            reading: 'Reading ${file.path}',
            failed: "Couldn't read ${file.path}",
            again: () => ref.invalidate(reviewCommitDiffProvider(key)),
          );
    final long = useOnItsWay(wait is ViewReading ? true : null) != null;
    final changes = read?.changes ?? const <ReviewChange>[];
    final lines = goToLinesOf(review, commit, file.path);
    final wraps = ref.watch(codeWrapsProvider);
    final body = [
      for (final change in changes) ...[
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
          decoration: BoxDecoration(
            color: palette.surface,
            border: Border(top: BorderSide(color: palette.line)),
          ),
          child: Text(
            '@@ -${change.oldStart},${change.oldCount} '
            '+${change.newStart},${change.newCount} @@',
            style: TextStyle(
              fontFamily: Fonts.mono,
              fontSize: 11,
              color: palette.ink4,
            ),
          ),
        ),
        for (final line in change.lines)
          HistoryDiffLine(line: line, wraps: wraps),
      ],
    ];
    return Semantics(
      container: true,
      label: 'Diff of ${file.path}',
      child: Container(
        clipBehavior: Clip.antiAlias,
        decoration: BoxDecoration(
          color: palette.page,
          borderRadius: BorderRadius.circular(Radii.card),
          border: Border.all(color: palette.line2),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Container(
              height: 36,
              padding: const EdgeInsets.only(left: 12, right: 6),
              color: palette.surface,
              child: Row(
                spacing: 10,
                children: [
                  Text(
                    'Diff',
                    style: TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.w600,
                      color: palette.ink,
                    ),
                  ),
                  Flexible(
                    child: Text(
                      file.path,
                      maxLines: 1,
                      softWrap: false,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontFamily: Fonts.mono,
                        fontSize: 11.5,
                        color: palette.ink,
                      ),
                    ),
                  ),
                  Text(
                    'Commit ${commit.short}',
                    style: TextStyle(
                      fontSize: FontSizes.s,
                      color: palette.ink3,
                    ),
                  ),
                  const Spacer(),
                  IconButtonGhost(
                    glyph: Glyphs.x,
                    label: 'Close',
                    onPressed: onClose,
                  ),
                ],
              ),
            ),
            if (wait case final ViewFailed failed)
              _DiffWait(child: OnItsWayLine.failed(failed))
            else if (long)
              _DiffWait(child: OnItsWayLine(what: 'Reading ${file.path}'))
            else if (wraps)
              ...body
            else
              // Each line whole, as wide as the longest, the panel's width
              // at the least, scrolling sideways together.
              LayoutBuilder(
                builder: (context, room) => SingleChildScrollView(
                  scrollDirection: Axis.horizontal,
                  child: ConstrainedBox(
                    constraints: BoxConstraints(minWidth: room.maxWidth),
                    child: IntrinsicWidth(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: body,
                      ),
                    ),
                  ),
                ),
              ),
            if (lines != null)
              GestureDetector(
                onTap: () => onGoTo(commit, file.path),
                child: MouseRegion(
                  cursor: SystemMouseCursors.click,
                  child: Container(
                    color: palette.surface,
                    padding: const EdgeInsets.symmetric(
                      horizontal: 12,
                      vertical: 8,
                    ),
                    child: Semantics(
                      button: true,
                      child: Text(
                        'Go to it in this review',
                        style: TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.w500,
                          decoration: TextDecoration.underline,
                          color: palette.ink,
                        ),
                      ),
                    ),
                  ),
                ),
              ),
          ],
        ),
      ),
    );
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
      if (line.commit == commit.sha && line.newLine != null) line.newLine!,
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
      if (line.commit == commit.sha && line.oldLine != null) line.oldLine!,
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

/// Where a commit's diff tells what's on its way, or what failed, in its
/// lines' place.
class _DiffWait extends StatelessWidget {
  const _DiffWait({required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
    decoration: BoxDecoration(
      border: Border(top: BorderSide(color: Palette.of(context).line)),
    ),
    alignment: Alignment.centerLeft,
    child: child,
  );
}

/// A line of a commit's diff in History (round 4's `.dfp` rows): its
/// number at the commit's parent and at the commit, its sign, and its text,
/// on the ground the review's code gives an added or a removed line; its
/// text wrapping onto the rows under it when it [wraps], else whole on one,
/// as wide as it is.
class HistoryDiffLine extends StatelessWidget {
  const HistoryDiffLine({super.key, required this.line, this.wraps = true});

  final ReviewLine line;
  final bool wraps;

  @override
  Widget build(BuildContext context) {
    final palette = Palette.of(context);
    final number = TextStyle(
      fontFamily: Fonts.code,
      fontSize: 11,
      height: 18 / 11,
      color: palette.ink4,
    );
    final words = Text(
      line.text,
      maxLines: wraps ? null : 1,
      softWrap: wraps,
      overflow: TextOverflow.visible,
      style: TextStyle(
        fontFamily: Fonts.code,
        fontSize: 12,
        height: 18 / 12,
        color: palette.codeInks.ink,
      ),
    );
    return Container(
      constraints: const BoxConstraints(minHeight: 18),
      color: switch (line.kind) {
        ReviewLineKind.added => addedGround(palette),
        ReviewLineKind.removed => removedGround(palette),
        ReviewLineKind.context => null,
      },
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SizedBox(
            width: 38,
            child: Text(
              '${line.oldLine ?? ''}',
              textAlign: TextAlign.right,
              style: number,
            ),
          ),
          SizedBox(
            width: 46,
            child: Padding(
              padding: const EdgeInsets.only(right: 8),
              child: Text(
                '${line.newLine ?? ''}',
                textAlign: TextAlign.right,
                style: number,
              ),
            ),
          ),
          SizedBox(
            width: 14,
            child: Text(
              switch (line.kind) {
                ReviewLineKind.added => '+',
                ReviewLineKind.removed => '−',
                ReviewLineKind.context => '',
              },
              textAlign: TextAlign.center,
              style: number.copyWith(
                color: switch (line.kind) {
                  ReviewLineKind.added => palette.positive,
                  ReviewLineKind.removed => palette.negative,
                  ReviewLineKind.context => palette.ink4,
                },
              ),
            ),
          ),
          // Room after its end, as the code's lines keep.
          if (wraps)
            Expanded(
              child: Padding(
                padding: const EdgeInsets.only(right: 12),
                child: words,
              ),
            )
          else
            Padding(padding: const EdgeInsets.only(right: 12), child: words),
        ],
      ),
    );
  }
}
