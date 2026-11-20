import 'package:flutter/widgets.dart';
import 'package:flutter_hooks/flutter_hooks.dart';

import '../model/review.dart';
import '../model/state.dart' show Stand, StateKind;
import '../theme/form_factor.dart';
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
// Commits, then its three groups, as every list in the app; a chat's work's
// in each of its folders (round 3, *A chat's review holds every folder*).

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
/// a thread on it is for you. A chat's work's rows stand under each group
/// by their folder, under its head ([ReviewFolderHead]), and a file not
/// committed in a folder with commits says so. The row [shows] is
/// selected, and a click on one shows it, as [onFile] and [onCommit] say.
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
        : [for (final commit in review.commits) commit.key];
    final groups = <ReviewGroup, List<String>>{};
    for (final key in keys) {
      (groups[byKey[key]?.group ?? ReviewGroup.toReview] ??= []).add(key);
    }
    Widget rowOf(String key) {
      final row = byKey[key];
      final group = row?.group ?? ReviewGroup.toReview;
      final selected = switch (shows) {
        ReviewFileShows(:final path) => path == key,
        ReviewCommitShows(:final commit) =>
          (review.commitOf(commit)?.key ?? commit) == key,
        _ => false,
      };
      final Widget name;
      final String label;
      if (keyed == ReviewKey.files) {
        final file = review.fileAt(key);
        final fileName = FileName(
          name: file?.name ?? key,
          folder: file?.folder,
          ink: selected ? Palette.of(context).ink : null,
          size: phone ? _phoneFile : null,
        );
        // Where the folder's head says it holds commits, a file that isn't
        // committed says so; where it holds nothing committed, the head
        // says it of them all.
        final notCommittedHere =
            file != null &&
            file.uncommitted &&
            review.ofWork &&
            _commitsIn(review, file.folderKey) > 0;
        label = notCommittedHere ? '$key, $notCommitted' : key;
        name = PathTip(
          path: key,
          copies: false,
          child: notCommittedHere
              ? Row(
                  children: [
                    Flexible(child: fileName),
                    Padding(
                      padding: const EdgeInsets.only(left: 8),
                      child: Text(
                        notCommitted,
                        style: TextStyle(
                          fontSize: FontSizes.xs,
                          color: Palette.of(context).ink3,
                        ),
                      ),
                    ),
                  ],
                )
              : fileName,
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

    // A chat's work's rows of a group stand by their folder, in its order,
    // each folder's under its head (round 3's `.ct-f`); one of a folder it
    // doesn't name, after them.
    final folders = review.ofWork ? review.folders : const <ReviewFolder>[];
    String folderOf(String key) =>
        (keyed == ReviewKey.files
            ? review.fileAt(key)?.folderKey
            : review.commitOf(key)?.folderKey) ??
        '';
    List<Widget> rowsIn(ReviewGroup group, List<String> keys) {
      if (folders.isEmpty) return [for (final key in keys) rowOf(key)];
      final named = {for (final folder in folders) folder.key};
      return [
        for (final folder in folders)
          if ([
                for (final key in keys)
                  if (folderOf(key) == folder.key) key,
              ]
              case final inFolder when inFolder.isNotEmpty) ...[
            ReviewFolderHead(
              key: ValueKey((group, folder.key)),
              review: review,
              folder: folder,
            ),
            for (final key in inFolder) rowOf(key),
          ],
        for (final key in keys)
          if (!named.contains(folderOf(key))) rowOf(key),
      ];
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
                  FoldingSection(
                    key: ValueKey(group),
                    name: group.label,
                    count: keys.length,
                    open: reviewedOpen.value,
                    onTap: () => reviewedOpen.value = !reviewedOpen.value,
                  )
                else
                  ListSection(group.label, keys.length, key: ValueKey(group)),
                if (group != ReviewGroup.reviewed || reviewedOpen.value)
                  ...rowsIn(group, keys),
              ],
          ],
        ),
      ),
    );
  }
}

/// How many commits [review] holds in its folder keyed [folder], what
/// isn't committed there not counted.
int _commitsIn(Review review, String folder) => [
  for (final commit in review.commits)
    if (commit.folderKey == folder && !commit.uncommitted) commit,
].length;

/// The head of a folder's group in a chat's work's list (round 3's
/// `.ct-f`): its name and branch in mono, under a branch's glyph, or a
/// folder's for one with nothing committed; then, fainter, where it came
/// from, where the chat started or a worktree it made, how many commits it
/// holds, and that it holds what isn't committed yet, once it does. Its
/// name keeps its room, the rest cut short first.
class ReviewFolderHead extends StatelessWidget {
  const ReviewFolderHead({
    super.key,
    required this.review,
    required this.folder,
  });

  final Review review;
  final ReviewFolder folder;

  @override
  Widget build(BuildContext context) {
    final palette = Palette.of(context);
    final commits = _commitsIn(review, folder.key);
    final uncommitted = review.files.any(
      (file) => file.folderKey == folder.key && file.uncommitted,
    );
    final detail = [
      folder.started ? 'where it started' : 'a worktree it made',
      if (commits > 0) '$commits ${commits == 1 ? 'commit' : 'commits'}',
      if (uncommitted) notCommitted,
    ].join(' · ');
    return Padding(
      padding: const EdgeInsets.fromLTRB(8, 8, 8, 3),
      child: Row(
        spacing: 6,
        children: [
          Glyph(
            commits > 0 ? Glyphs.branch : Glyphs.folder,
            size: 12,
            color: palette.ink3,
          ),
          Expanded(
            child: LayoutBuilder(
              builder: (context, room) => Row(
                crossAxisAlignment: CrossAxisAlignment.baseline,
                textBaseline: TextBaseline.alphabetic,
                children: [
                  ConstrainedBox(
                    constraints: BoxConstraints(maxWidth: room.maxWidth),
                    child: Text(
                      '${folder.name} · ${folder.branch}',
                      maxLines: 1,
                      softWrap: false,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontFamily: Fonts.mono,
                        fontSize: 11.5,
                        color: palette.ink2,
                      ),
                    ),
                  ),
                  Flexible(
                    child: Padding(
                      padding: const EdgeInsets.only(left: 6),
                      child: Text(
                        '· $detail',
                        maxLines: 1,
                        softWrap: false,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          fontSize: FontSizes.xs,
                          color: palette.ink3,
                        ),
                      ),
                    ),
                  ),
                ],
              ),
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
