import 'package:flutter/widgets.dart';
import 'package:flutter_hooks/flutter_hooks.dart';
import 'package:hooks_riverpod/hooks_riverpod.dart';

import '../backend/backend.dart' show chatsProvider;
import '../model/page.dart' show PageId;
import '../model/review.dart';
import '../model/state.dart' show Stand, StateKind;
import '../theme/form_factor.dart';
import '../theme/palette.dart';
import '../theme/tokens.dart';
import '../widgets/buttons.dart';
import '../widgets/chips.dart';
import '../widgets/glide_column.dart';
import '../widgets/glyph.dart';
import '../widgets/state_fade.dart';
import '../widgets/tip.dart';
import '../widgets/unread_dot.dart';
import '../widgets/wheel_glide.dart';
import 'chat_avatar.dart';
import 'info_run.dart' show FileName, PathTip;
import 'list_groups.dart';
import '../widgets/share_bar.dart';
import 'pages_state.dart' show agentPageProvider;
import 'review_state.dart';
import 'state_panel.dart' show StateMarker;
import 'time.dart';

// A review's list, a column at its code's left (review.md, *Its list, a
// column at the code's left*; round 2's `.ct`, p2 A): its keys, Files and
// Commits, then its three groups, as every list in the app; a chat's work's
// in each of its folders (round 3, *A chat's review holds every folder*); a
// team's, Units first, a row per unit (round 3, *A team's work*).

/// How wide the list stands beside the code, given the window (`.rv2`).
const reviewListWidth = 252.0;

/// The type of a row on the phone, and of a file's name there (round 2's
/// `.phone .ct-r` and `.lrow .ln.mono`).
const _phoneRow = 14.0;
const _phoneFile = 13.5;

/// A review's list (round 2's `.ct`): its progress first, how many of its
/// changes are left to review over a bar of those reviewed (page 4's
/// `.rsum`; A135), then Files and Commits as its keys, the Commits key's
/// views under it, History and All changes with how many changes it holds
/// (page 4's `.pmenu`), then Waiting on you, To review and Reviewed, each
/// under its heading with how many it holds, while it holds any, Reviewed
/// folded until a click opens it; then, at its foot, Generated, folded too
/// (S160): generated files, and the commits and units of generated code
/// alone not marked yet, its heading marking every change of them left
/// ([onMark]), its rows saying Generated in their count's place, but a
/// file's, which counts its own. Generated code is in no count of the
/// progress or All changes. Each row leads with its marker as Today and
/// Next's do (design page 8, *Markers*): dotted while a thread on it waits
/// on you, empty to review, checked once reviewed; then its file's name and
/// folder, with the lines it adds and removes (round 3's `.ct-r .n`); or
/// its commit's subject over its sha, its type and its date (page 4's
/// `.cmrow`), with how many of its changes are left; a dot in place of its
/// count while a thread on it is for you. A chat's work's rows stand under
/// each group by their folder, under its head ([ReviewFolderHead]), and a
/// file not committed in a folder with commits says so. A team's (S131) has
/// Units first, a row per unit on two lines: its id and title, then its
/// member, where it stands and its files, with its member's face
/// ([ReviewUnitRow]); its Files and Commits stand by folder, what landed
/// on its coordinator's branch first, then each unit's. The row [shows]
/// is selected, and a click on one shows it, as [onFile], [onCommit] and
/// [onUnit] say.
class ReviewList extends HookConsumerWidget {
  const ReviewList({
    super.key,
    required this.review,
    required this.keyed,
    required this.shows,
    required this.onKey,
    required this.onFile,
    required this.onCommit,
    required this.onUnit,
    required this.onHistory,
    required this.onAll,
    required this.onMark,
    this.yourMarks = 0,
  });

  final Review review;

  /// How many times you marked its changes, or took a mark back: a move
  /// of its progress after one of them is yours, and glides (A135's
  /// ruling).
  final int yourMarks;
  final ReviewKey keyed;
  final ReviewShows? shows;
  final ValueChanged<ReviewKey> onKey;
  final ValueChanged<String> onFile;
  final ValueChanged<String> onCommit;
  final ValueChanged<String> onUnit;

  /// History and All changes, the Commits key's views (page 4's `.pmenu`).
  final VoidCallback onHistory;
  final VoidCallback onAll;

  /// Marks the changes it names reviewed: those left of Generated's rows.
  final ValueChanged<List<String>> onMark;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    // A commit's date takes its year on New Year's Day.
    final now = useTime(
      ref.watch(clockProvider),
      (now) => DateTime(now.year + 1),
    );
    final reviewedOpen = useState(false);
    final generatedOpen = useState(false);
    // On the phone, its rows a finger's height (round 2's `.phone .ct-r`).
    final phone = FormFactor.of(context) == FormFactor.phone;
    final rows = switch (keyed) {
      ReviewKey.files => review.state.files,
      ReviewKey.commits => review.state.commits,
      ReviewKey.units => const <ReviewRow>[],
    };
    // By the review's own order, the files' git's, the commits' oldest
    // first, the units' as they were added, rows of a group the server had
    // no row for standing to review; a unit's as its files' rows stand.
    final byKey = {for (final row in rows) row.key: row};
    final keys = switch (keyed) {
      ReviewKey.files => [for (final file in review.files) file.path],
      ReviewKey.commits => [for (final commit in review.commits) commit.key],
      ReviewKey.units => [for (final unit in review.units) unit.key],
    };
    ReviewGroup groupOf(String key) => switch (review.unitOf(key)) {
      final unit? when keyed == ReviewKey.units => unitGroupOf(review, unit),
      _ => byKey[key]?.group ?? ReviewGroup.toReview,
    };
    final groups = <ReviewGroup, List<String>>{};
    for (final key in keys) {
      (groups[groupOf(key)] ??= []).add(key);
    }
    Widget rowOf(String key) {
      if (keyed == ReviewKey.units) {
        final unit = review.unitOf(key)!;
        final group = unitGroupOf(review, unit);
        return _Row(
          key: ValueKey(key),
          label: '${unit.name} ${unit.title}',
          group: group,
          selected: shows == ReviewUnitShows(key),
          onTap: () => onUnit(key),
          sub: Text(unitLineOf(review, unit)),
          trailing: _UnitFace(page: review.page, member: unit.member),
          child: Text.rich(
            TextSpan(
              children: [
                TextSpan(
                  text: unit.name,
                  style: TextStyle(
                    fontFamily: Fonts.mono,
                    fontSize: 11.5,
                    fontWeight: FontWeight.w500,
                    color: Palette.of(context).ink3,
                  ),
                ),
                TextSpan(text: ' ${unit.title}'),
              ],
            ),
          ),
        );
      }
      final row = byKey[key];
      final group = row?.group ?? ReviewGroup.toReview;
      final isFile = keyed == ReviewKey.files;
      final selected = switch (shows) {
        ReviewFileShows(:final path) => path == key,
        ReviewCommitShows(:final commit) =>
          (review.commitOf(commit)?.key ?? commit) == key,
        _ => false,
      };
      final Widget name;
      final String label;
      if (isFile) {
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
        // What isn't committed has no sha, type or date of its own to say,
        // and stands on one line.
        if (commit != null && !commit.uncommitted) {
          return _Row(
            key: ValueKey(key),
            label: commit.subject,
            group: group,
            count: _leftOf(row),
            generatedCount: group == ReviewGroup.generated,
            selected: selected,
            onTap: () => onCommit(key),
            centred: true,
            sub: Text(
              commitLineOf(commit, now),
              style: const TextStyle(fontFamily: Fonts.mono, fontSize: 11),
            ),
            child: Text(
              commit.kind.words,
              maxLines: 1,
              softWrap: false,
              overflow: TextOverflow.ellipsis,
            ),
          );
        }
        label = commit?.subject ?? key;
        name = Text(
          commit?.subject ?? shortSha(key),
          maxLines: 1,
          softWrap: false,
          overflow: TextOverflow.ellipsis,
        );
      }
      final file = isFile ? review.fileAt(key) : null;
      return _Row(
        key: ValueKey(key),
        label: label,
        group: group,
        // A file's lines added and removed, a commit's changes left.
        count: switch (file) {
          final file? => switch (fileLinesLabel(file)) {
            '' => null,
            final lines => lines,
          },
          null => isFile ? null : _leftOf(row),
        },
        // A generated file's row, which stands apart whatever its marks,
        // checked once each of its changes is.
        done: isFile && row != null && row.changes > 0 && row.left == 0,
        // A commit's of generated code alone says so in its count's place.
        generatedCount: !isFile && group == ReviewGroup.generated,
        selected: selected,
        onTap: () => isFile ? onFile(key) : onCommit(key),
        child: name,
      );
    }

    // The changes left of Generated's rows, which its heading marks.
    final marked = review.state.marked;
    List<String> leftOf(List<String> keys) => [
      for (final key in keys)
        for (final change in switch (keyed) {
          ReviewKey.files => [
            for (final change
                in review.fileAt(key)?.changes ?? const <ReviewChange>[])
              change.id,
          ],
          ReviewKey.commits => review.commitOf(key)?.changes ?? const [],
          ReviewKey.units => [
            for (final file in review.files)
              if (file.folderKey == key)
                for (final change in file.changes) change.id,
          ],
        })
          if (!marked.contains(change)) change,
    ];

    // A chat's work's rows of a group stand by their folder, in its order,
    // each folder's under its head (round 3's `.ct-f`), as a team's stand
    // by what landed and each unit's; one of a folder it doesn't name,
    // after them. A team's units stand alone.
    final folders = (review.ofWork || review.ofTeam) && keyed != ReviewKey.units
        ? review.folders
        : const <ReviewFolder>[];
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

    final progress = progressOf(review);
    // Your marks move it within its head; a new head, as an agent's commit
    // brings, came on its own, whatever you marked as it came.
    final progressCause = useShareCause(
      (head: review.head, progress: progress),
      yourMarks,
      ownable: (was, now) => was.head == now.head,
    );
    final palette = Palette.of(context);
    // The Commits key's views, as page 4 lists them (`.pmenu`), each a row
    // as round 2's views are (`.ct-r` with its icon), then a rule.
    Widget viewRow(
      String name, {
      required GlyphData glyph,
      required bool on,
      required VoidCallback onTap,
      String? count,
    }) => _Row(
      key: ValueKey(('view', name)),
      label: count == null ? name : '$name, $count',
      group: null,
      count: count,
      selected: on,
      onTap: onTap,
      leading: Glyph(glyph, size: 14, color: on ? palette.ink2 : palette.ink3),
      child: Text(name),
    );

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
            if (progress.all > 0)
              ReviewProgress(
                key: const ValueKey(ReviewProgress),
                left: progress.left,
                all: progress.all,
                cause: progressCause,
              ),
            Padding(
              key: const ValueKey('keys'),
              padding: const EdgeInsets.fromLTRB(4, 4, 4, 6),
              child: Align(
                alignment: Alignment.centerLeft,
                child: Tabs<ReviewKey>(
                  values: reviewKeysOf(review),
                  chosen: keyed,
                  labelOf: (key) => key.label,
                  onChosen: onKey,
                  compact: true,
                ),
              ),
            ),
            if (keyed == ReviewKey.commits) ...[
              viewRow(
                'History',
                glyph: Glyphs.history,
                on: shows is ReviewHistoryShows,
                onTap: onHistory,
              ),
              viewRow(
                'All changes',
                glyph: Glyphs.commit,
                on: shows is ReviewAllShows,
                onTap: onAll,
                count: progress.all > 0 ? '${progress.all}' : null,
              ),
              Container(
                key: const ValueKey('views'),
                height: 1,
                margin: const EdgeInsets.all(8),
                color: palette.line,
              ),
            ],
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
                else if (group == ReviewGroup.generated)
                  _GeneratedHead(
                    key: ValueKey(group),
                    count: keys.length,
                    open: generatedOpen.value,
                    onTap: () => generatedOpen.value = !generatedOpen.value,
                    left: leftOf(keys),
                    onMark: onMark,
                  )
                else
                  ListSection(group.label, keys.length, key: ValueKey(group)),
                if (switch (group) {
                  ReviewGroup.reviewed => reviewedOpen.value,
                  ReviewGroup.generated => generatedOpen.value,
                  _ => true,
                })
                  ...rowsIn(group, keys),
              ],
          ],
        ),
      ),
    );
  }
}

/// A review's progress at its list's top (page 4's `.rsum`): how many of
/// its changes are [left] to review, strong, as `347 changes to review`,
/// or, once none is, `All 483 reviewed` (A135's answer 4, the first design's
/// words); then a bar filled with the share of them reviewed, as it is,
/// never rounded to a whole percent, full once each is, filling to a new
/// share as its [cause] says.
class ReviewProgress extends StatelessWidget {
  const ReviewProgress({
    super.key,
    required this.left,
    required this.all,
    this.cause = ShareCause.itsOwn,
  });

  final int left;
  final int all;

  /// What moved it to where it stands: your marks glide its bar in, and a
  /// reading that came on its own stands at once (A135's ruling).
  final ShareCause cause;

  @override
  Widget build(BuildContext context) {
    final palette = Palette.of(context);
    final strong = TextStyle(
      fontSize: 19,
      height: 1,
      fontWeight: FontWeight.w600,
      color: palette.ink,
      fontFeatures: const [FontFeature.tabularFigures()],
    );
    return Padding(
      padding: const EdgeInsets.fromLTRB(8, 6, 8, 8),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        spacing: 7,
        children: [
          Text.rich(
            TextSpan(
              children: left > 0
                  ? [
                      TextSpan(text: '$left', style: strong),
                      TextSpan(
                        text: ' ${left == 1 ? 'change' : 'changes'} to review',
                      ),
                    ]
                  : [
                      const TextSpan(text: 'All '),
                      TextSpan(text: '$all', style: strong),
                      const TextSpan(text: ' reviewed'),
                    ],
            ),
            maxLines: 1,
            softWrap: false,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(fontSize: FontSizes.s, color: palette.ink3),
          ),
          ShareBar(share: (all - left) / all, cause: cause, height: 4),
        ],
      ),
    );
  }
}

/// How many of [row]'s changes are left, as its count says it; null for
/// none.
String? _leftOf(ReviewRow? row) => switch (row?.left ?? 0) {
  > 0 && final left => '$left',
  _ => null,
};

/// A commit's second line (page 4's `.cmrow .m2`): its sha, its type when
/// its subject names one, and its date, as `c754fb4 · refactor · Oct 13`;
/// with [author], its author after its date, as History has it.
String commitLineOf(ReviewCommit commit, DateTime now, {bool author = false}) =>
    [
      commit.short,
      ?commit.kind.type,
      dayLabel(commit.at, now),
      if (author && commit.author.isNotEmpty) commit.author,
    ].join(' · ');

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
/// holds, and that it holds what isn't committed yet, once it does. In a
/// team's (S131), what landed on its coordinator's branch says so, and a
/// unit's group its name, under a commit's glyph, then its title. Its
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
    final unit = review.ofTeam ? review.unitOf(folder.key) : null;
    final detail = switch (unit) {
      final unit? => unit.title,
      null => [
        if (review.ofTeam)
          'landed since ${review.baseBranch}'
        else
          folder.started ? 'where it started' : 'a worktree it made',
        if (commits > 0) '$commits ${commits == 1 ? 'commit' : 'commits'}',
        if (uncommitted) notCommitted,
      ].join(' · '),
    };
    return Padding(
      padding: const EdgeInsets.fromLTRB(8, 8, 8, 3),
      child: Row(
        spacing: 6,
        children: [
          Glyph(
            unit != null
                ? Glyphs.commit
                : commits > 0
                ? Glyphs.branch
                : Glyphs.folder,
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
                      unit?.name ?? '${folder.name} · ${folder.branch}',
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

/// A row of the list (`.ct-r`): its marker, what it is, and its [count],
/// how many of its changes are left or the lines it adds and removes, or a
/// dot while a thread on it waits on you; the raised hover's ground
/// selected, the hover's while the pointer is on it. A view's, as History,
/// leads with its icon ([leading]) in its marker's place and stands in no
/// [group]. A unit's (S131; round 3's `.ct-r.two`) is on two lines, its
/// [child] wrapping over as many as it takes, then [sub], cut short, with
/// [trailing], its member's face, in the count's place; a commit's (page
/// 4's `.cmrow`), [centred], its subject cut short over [sub], its marker
/// and its count level with both lines. In Generated (S160), its marker is
/// checked once it's [done], and with [generatedCount] it says Generated in
/// its count's place.
class _Row extends HookWidget {
  const _Row({
    super.key,
    required this.label,
    required this.group,
    required this.selected,
    required this.onTap,
    required this.child,
    this.count,
    this.done = false,
    this.generatedCount = false,
    this.centred = false,
    this.leading,
    this.sub,
    this.trailing,
  });

  final String label;
  final ReviewGroup? group;
  final String? count;
  final bool done;
  final bool generatedCount;
  final bool centred;
  final bool selected;
  final VoidCallback onTap;
  final Widget child;
  final Widget? leading;
  final Widget? sub;
  final Widget? trailing;

  @override
  Widget build(BuildContext context) {
    final palette = Palette.of(context);
    final hovered = useState(false);
    final phone = FormFactor.of(context) == FormFactor.phone;
    final sub = this.sub;
    final trailing = this.trailing;
    final count = this.count;
    final style = TextStyle(
      fontSize: phone ? _phoneRow : FontSizes.s,
      color: selected ? palette.ink : palette.ink2,
    );
    // Level with its first line, but a commit's, level with both.
    final top = sub == null || centred ? 0.0 : 3.0;
    return ListButton(
      hovered: hovered,
      label: label,
      selected: selected,
      onTap: onTap,
      child: StateFade(
        on: hovered.value || selected,
        builder: (context, t, _) => Container(
          height: sub == null ? (phone ? 40 : 30) : null,
          constraints: sub == null
              ? null
              : BoxConstraints(minHeight: phone ? 52 : 44),
          padding: sub == null
              ? const EdgeInsets.symmetric(horizontal: 8)
              : const EdgeInsets.symmetric(horizontal: 8, vertical: 6),
          decoration: BoxDecoration(
            color: selected
                ? palette.hoverRaised
                : palette.hover.withValues(alpha: palette.hover.a * t),
            borderRadius: BorderRadius.circular(Radii.control),
          ),
          child: Row(
            crossAxisAlignment: sub == null || centred
                ? CrossAxisAlignment.center
                : CrossAxisAlignment.start,
            spacing: 9,
            children: [
              Padding(
                padding: EdgeInsets.only(top: top),
                child:
                    leading ??
                    StateMarker(
                      kind: StateKind.feature,
                      stand: switch (group) {
                        ReviewGroup.waitingOnYou => Stand.on,
                        ReviewGroup.toReview || null => Stand.next,
                        ReviewGroup.reviewed => Stand.done,
                        ReviewGroup.generated => done ? Stand.done : Stand.next,
                      },
                    ),
              ),
              Expanded(
                child: sub == null
                    ? DefaultTextStyle.merge(
                        maxLines: 1,
                        softWrap: false,
                        overflow: TextOverflow.ellipsis,
                        style: style,
                        child: child,
                      )
                    : Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        spacing: 2,
                        children: [
                          DefaultTextStyle.merge(
                            style: style.copyWith(height: 1.35),
                            child: child,
                          ),
                          DefaultTextStyle.merge(
                            maxLines: 1,
                            softWrap: false,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              fontSize: FontSizes.xs,
                              color: palette.ink3,
                            ),
                            child: sub,
                          ),
                        ],
                      ),
              ),
              if (trailing != null)
                trailing
              else if (group == ReviewGroup.waitingOnYou)
                const UnreadDot()
              else if (generatedCount)
                Text(
                  ReviewGroup.generated.label,
                  style: TextStyle(fontSize: FontSizes.xs, color: palette.ink3),
                )
              else if (count != null)
                Text(
                  count,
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

/// Generated's heading at the list's foot (S160): folded as Reviewed's is,
/// a click opening it, and, while a change of its rows is [left], the
/// icon that marks them all, shown as an item's actions are (shell.md):
/// rested on, or once it's open, fading in as a hover does.
class _GeneratedHead extends HookWidget {
  const _GeneratedHead({
    super.key,
    required this.count,
    required this.open,
    required this.onTap,
    required this.left,
    required this.onMark,
  });

  final int count;
  final bool open;
  final VoidCallback onTap;
  final List<String> left;
  final ValueChanged<List<String>> onMark;

  /// What its icon says.
  static const markLabel = 'Mark generated files reviewed';

  @override
  Widget build(BuildContext context) {
    final hovered = useState(false);
    final heading = FoldingSection(
      name: ReviewGroup.generated.label,
      count: count,
      open: open,
      onTap: onTap,
    );
    if (left.isEmpty) return heading;
    return MouseRegion(
      onEnter: (_) => hovered.value = true,
      onExit: (_) => hovered.value = false,
      child: Row(
        children: [
          Expanded(child: heading),
          StateFade(
            on: hovered.value || open,
            builder: (context, t, child) => t == 0
                ? const SizedBox.shrink()
                : Opacity(opacity: t, child: child),
            child: Padding(
              padding: const EdgeInsets.only(top: 8, right: 4),
              child: Tip(
                tip: markLabel,
                child: IconButtonGhost(
                  glyph: Glyphs.check,
                  label: markLabel,
                  onPressed: () => onMark(left),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// History in the code's place (A135's answer 1; the first design's History
/// without its graph, checks and reviews, which wait for GitHub's round):
/// the review's commits newest first ([historyOf]), each on its row in the
/// list's two lines, its subject over its sha, its type and its date, then
/// its author, and the files it changed under them, every one but
/// generated code's (S160), on as many lines as they take; its marker and how
/// many of its changes are left as its row in the list has them. A click
/// on one opens its lens ([onCommit]).
class ReviewHistory extends HookConsumerWidget {
  const ReviewHistory({
    super.key,
    required this.review,
    required this.onCommit,
  });

  final Review review;
  final ValueChanged<String> onCommit;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    // A commit's date takes its year on New Year's Day.
    final now = useTime(
      ref.watch(clockProvider),
      (now) => DateTime(now.year + 1),
    );
    final rows = {for (final row in review.state.commits) row.key: row};
    Widget rowOf(ReviewCommit commit) {
      final row = rows[commit.key];
      final group = row?.group ?? ReviewGroup.toReview;
      // Its files but generated code's, which stands apart and isn't
      // counted (S160).
      final files = [
        for (final path in commit.files)
          if (!(review.fileAt(path)?.generated ?? false)) path,
      ];
      return _Row(
        key: ValueKey(commit.key),
        label: commit.subject,
        group: group,
        count: _leftOf(row),
        generatedCount: group == ReviewGroup.generated,
        selected: false,
        onTap: () => onCommit(commit.key),
        centred: true,
        sub: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          spacing: 2,
          children: [
            Text(
              commitLineOf(commit, now, author: true),
              style: const TextStyle(fontFamily: Fonts.mono, fontSize: 11),
            ),
            // Every one of them, its line wrapping as far as they go.
            if (files.isNotEmpty)
              Builder(
                builder: (context) => DefaultTextStyle(
                  style: DefaultTextStyle.of(context).style,
                  child: Text(
                    [
                      '${files.length} ${files.length == 1 ? 'file' : 'files'}',
                      files.map((path) => path.split('/').last).join(', '),
                    ].join(' · '),
                  ),
                ),
              ),
          ],
        ),
        child: Text(
          commit.kind.words,
          maxLines: 1,
          softWrap: false,
          overflow: TextOverflow.ellipsis,
        ),
      );
    }

    return Semantics(
      container: true,
      label: 'History',
      child: GlideScrollView(
        padding: const EdgeInsets.fromLTRB(8, 6, 8, 12),
        child: GlideColumn(
          children: [for (final commit in historyOf(review)) rowOf(commit)],
        ),
      ),
    );
  }
}

/// A unit's member's face on its row (round 3's `.ct-r .av.xs`): its
/// chat's, found by its name in the team of the chat whose review it is;
/// its room left empty while the window doesn't list it.
class _UnitFace extends ConsumerWidget {
  const _UnitFace({required this.page, required this.member});

  final PageId page;
  final String member;

  /// How big it is.
  static const _size = 20.0;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final coordinator = ref.watch(agentPageProvider(page))?.chat;
    final chat = ref.watch(
      chatsProvider.select((chats) {
        final all = chats.value ?? const [];
        final team = all.where((each) => each.id == coordinator).firstOrNull;
        final id = team?.members
            .where((each) => each.name == member)
            .firstOrNull
            ?.chat;
        return all.where((each) => each.id == id).firstOrNull;
      }),
    );
    return Padding(
      padding: const EdgeInsets.only(top: 1),
      child: chat == null
          ? const SizedBox.square(dimension: _size)
          : ChatAvatar(chat: chat, size: _size, dot: false),
    );
  }
}
