import 'package:flutter/widgets.dart';
import 'package:flutter_hooks/flutter_hooks.dart';

import '../model/review.dart';
import '../model/state.dart' show Stand, StateKind;
import '../theme/form_factor.dart';
import '../theme/motion.dart';
import '../theme/palette.dart';
import '../theme/tokens.dart';
import '../widgets/chips.dart';
import '../widgets/glide_column.dart';
import '../widgets/glyph.dart';
import '../widgets/state_fade.dart';
import '../widgets/unread_dot.dart';
import '../widgets/wheel_glide.dart';
import 'info_run.dart' show FileName, PathTip;
import 'list_groups.dart';
import 'review_state.dart';
import 'state_panel.dart' show StateMarker;

// A review's list, a column at its code's left (review.md, *Its list, a
// column at the code's left*; round 2's `.ct`, p2 A): its keys, Files and
// Commits, then its three groups, as every list in the app.

/// How wide the list stands beside the code, given the window (`.rv2`).
const reviewListWidth = 252.0;

/// The type of a row on the phone, and of a file's name there (round 2's
/// `.phone .ct-r` and `.lrow .ln.mono`).
const _phoneRow = 14.0;
const _phoneFile = 13.5;

/// A review's list (round 2's `.ct`): Files and Commits as its keys, then
/// Waiting on you, To review and Reviewed, each under its heading with how
/// many it holds, while it holds any, Reviewed folded until a click opens
/// it. Each row leads with its marker as Today and Next's do (design page
/// 8, *Markers*): dotted while a thread on it waits on you, empty to
/// review, checked once reviewed; then its file's name and folder, or its
/// commit's subject; then how many of its changes are left, or a dot while
/// a thread on it is for you. The row [shows] is selected, and a click on
/// one shows it, as [onFile] and [onCommit] say.
class ReviewList extends HookWidget {
  const ReviewList({
    super.key,
    required this.review,
    required this.keyed,
    required this.shows,
    required this.onKey,
    required this.onFile,
    required this.onCommit,
  });

  final Review review;
  final ReviewKey keyed;
  final ReviewShows? shows;
  final ValueChanged<ReviewKey> onKey;
  final ValueChanged<String> onFile;
  final ValueChanged<String> onCommit;

  @override
  Widget build(BuildContext context) {
    final reviewedOpen = useState(false);
    // On the phone, its rows a finger's height (round 2's `.phone .ct-r`).
    final phone = FormFactor.of(context) == FormFactor.phone;
    final rows = keyed == ReviewKey.files
        ? review.state.files
        : review.state.commits;
    // By the review's own order, the files' git's, the commits' oldest
    // first, rows of a group the server had no row for standing to review.
    final byKey = {for (final row in rows) row.key: row};
    final keys = keyed == ReviewKey.files
        ? [for (final file in review.files) file.path]
        : [for (final commit in review.commits) commit.sha];
    final groups = <ReviewGroup, List<String>>{};
    for (final key in keys) {
      (groups[byKey[key]?.group ?? ReviewGroup.toReview] ??= []).add(key);
    }
    Widget rowOf(String key) {
      final row = byKey[key];
      final group = row?.group ?? ReviewGroup.toReview;
      final selected = switch (shows) {
        ReviewFileShows(:final path) => path == key,
        ReviewCommitShows(:final sha) => sha == key,
        _ => false,
      };
      final Widget name;
      final String label;
      if (keyed == ReviewKey.files) {
        final file = review.fileAt(key);
        label = key;
        name = PathTip(
          path: key,
          copies: false,
          child: FileName(
            name: file?.name ?? key,
            folder: file?.folder,
            ink: selected ? Palette.of(context).ink : null,
            size: phone ? _phoneFile : null,
          ),
        );
      } else {
        final commit = review.commitOf(key);
        label = commit?.subject ?? key;
        name = Text(
          commit?.subject ?? shortSha(key),
          maxLines: 1,
          softWrap: false,
          overflow: TextOverflow.ellipsis,
        );
      }
      return _Row(
        key: ValueKey(key),
        label: label,
        group: group,
        left: row?.left ?? 0,
        selected: selected,
        onTap: () => keyed == ReviewKey.files ? onFile(key) : onCommit(key),
        child: name,
      );
    }

    // As the lists' rows do (motion.md, *Lists*): a row that comes to stand
    // in another group glides there, a group's heading opens in with its
    // first row and folds away with its last, and Reviewed's rows open
    // downward from its heading and fold back into it.
    return Semantics(
      container: true,
      label: "The review's list",
      child: GlideScrollView(
        padding: const EdgeInsets.fromLTRB(8, 6, 8, 12),
        child: GlideColumn(
          children: [
            Padding(
              key: const ValueKey('keys'),
              padding: const EdgeInsets.fromLTRB(4, 4, 4, 6),
              child: Align(
                alignment: Alignment.centerLeft,
                child: Tabs<ReviewKey>(
                  values: ReviewKey.values,
                  chosen: keyed,
                  labelOf: (key) => key.label,
                  onChosen: onKey,
                  compact: true,
                ),
              ),
            ),
            for (final group in ReviewGroup.values)
              if (groups[group] case final keys? when keys.isNotEmpty) ...[
                if (group == ReviewGroup.reviewed)
                  _FoldingSection(
                    key: ValueKey(group),
                    name: group.label,
                    count: keys.length,
                    open: reviewedOpen.value,
                    onTap: () => reviewedOpen.value = !reviewedOpen.value,
                  )
                else
                  ListSection(group.label, keys.length, key: ValueKey(group)),
                if (group != ReviewGroup.reviewed || reviewedOpen.value)
                  for (final key in keys) rowOf(key),
              ],
          ],
        ),
      ),
    );
  }
}

/// Reviewed's heading (round 2's `.ct-h` with its chevron): its name and how
/// many it holds, which a click opens or folds, its chevron turning.
class _FoldingSection extends HookWidget {
  const _FoldingSection({
    super.key,
    required this.name,
    required this.count,
    required this.open,
    required this.onTap,
  });

  final String name;
  final int count;
  final bool open;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final palette = Palette.of(context);
    final motion = Motion.of(context);
    return ListButton(
      hovered: useState(false),
      label: '$name, $count',
      expanded: open,
      onTap: onTap,
      child: Row(
        children: [
          Padding(
            padding: const EdgeInsets.only(left: 8, top: 8),
            child: AnimatedRotation(
              turns: open ? .25 : 0,
              duration: motion.short,
              curve: Motion.curve,
              child: Glyph(Glyphs.chevronRight, size: 12, color: palette.ink4),
            ),
          ),
          Expanded(
            child: ListSection(
              name,
              count,
              padding: const EdgeInsets.fromLTRB(6, 12, 8, 4),
            ),
          ),
        ],
      ),
    );
  }
}

/// A row of the list (`.ct-r`): its marker, what it is, and how many of its
/// changes are left, or a dot while a thread on it waits on you; the
/// raised hover's ground selected, the hover's while the pointer is on it.
class _Row extends HookWidget {
  const _Row({
    super.key,
    required this.label,
    required this.group,
    required this.left,
    required this.selected,
    required this.onTap,
    required this.child,
  });

  final String label;
  final ReviewGroup group;
  final int left;
  final bool selected;
  final VoidCallback onTap;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    final palette = Palette.of(context);
    final hovered = useState(false);
    final phone = FormFactor.of(context) == FormFactor.phone;
    return ListButton(
      hovered: hovered,
      label: label,
      selected: selected,
      onTap: onTap,
      child: StateFade(
        on: hovered.value || selected,
        builder: (context, t, _) => Container(
          height: phone ? 40 : 30,
          padding: const EdgeInsets.symmetric(horizontal: 8),
          decoration: BoxDecoration(
            color: selected
                ? palette.hoverRaised
                : palette.hover.withValues(alpha: palette.hover.a * t),
            borderRadius: BorderRadius.circular(Radii.control),
          ),
          child: Row(
            spacing: 9,
            children: [
              StateMarker(
                kind: StateKind.feature,
                stand: switch (group) {
                  ReviewGroup.waitingOnYou => Stand.on,
                  ReviewGroup.toReview => Stand.next,
                  ReviewGroup.reviewed => Stand.done,
                },
              ),
              Expanded(
                child: DefaultTextStyle.merge(
                  maxLines: 1,
                  softWrap: false,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: phone ? _phoneRow : FontSizes.s,
                    color: selected ? palette.ink : palette.ink2,
                  ),
                  child: child,
                ),
              ),
              if (group == ReviewGroup.waitingOnYou)
                const UnreadDot()
              else if (left > 0)
                Text(
                  '$left',
                  style: TextStyle(
                    fontFamily: Fonts.mono,
                    fontSize: 11.5,
                    fontFeatures: const [FontFeature.tabularFigures()],
                    color: palette.ink3,
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }
}
