import 'dart:math' as math;
import 'dart:ui' show lerpDouble;

import 'package:flutter/services.dart' show LogicalKeyboardKey;
import 'package:flutter/widgets.dart';
import 'package:flutter_hooks/flutter_hooks.dart';
import 'package:hooks_riverpod/hooks_riverpod.dart';

import '../backend/backend.dart' show chatsProvider;
import '../model/page.dart' show AgentPage, PageEntryKind, PageId;
import '../model/review.dart';
import '../model/state.dart' show Stand, StateKind;
import '../theme/form_factor.dart';
import '../theme/motion.dart';
import '../theme/palette.dart';
import '../theme/tokens.dart';
import '../widgets/buttons.dart';
import '../widgets/chips.dart';
import '../widgets/glide_column.dart';
import '../widgets/glide_list.dart';
import '../widgets/glyph.dart';
import '../widgets/kept_heads.dart';
import '../widgets/middle_cut.dart' show StartCut;
import '../widgets/state_fade.dart';
import '../widgets/tip.dart';
import '../widgets/unread_dot.dart';
import '../widgets/wheel_glide.dart';
import 'chat_avatar.dart';
import 'code_path.dart' show FileMark;
import 'info_run.dart' show FileName;
import 'list_groups.dart';
import 'message_text.dart' show messageLineSpans;
import '../widgets/share_bar.dart';
import 'files_state.dart' show FilesTree;
import 'page_pane.dart' show ThreadReplies, reviewThreadStandsOf;
import 'pages_state.dart'
    show agentPageProvider, noteStandingOf, pageThreadLateProvider;
import 'path_tree.dart';
import 'review_code.dart' show CodeLines, ReviewCheck, pathAt;
import 'review_history.dart';
import 'review_conversation.dart' show DraftChip;
import 'review_state.dart';
import 'review_tests.dart' show reviewScopedTestsProvider;
import 'review_threads.dart';
import 'side_widths.dart' show SideWidths;
import 'state_panel.dart' show StateMarker;
import 'time.dart';

// A review's list, a column at its code's left (review.md, *Its list, a
// column at the code's left*; round 2's `.ct`, p2 A): its keys, Files,
// Threads and Commits, then its three groups, as every list in the app; a
// chat's work's
// in each of its folders (round 3, *A chat's review holds every folder*); a
// team's, Units first, a row per unit (round 3, *A team's work*).

/// The type of a row on the phone, and of a file's name there (round 2's
/// `.phone .ct-r` and `.lrow .ln.mono`).
const _phoneRow = 14.0;
const _phoneFile = 13.5;

/// A review's list (round 2's `.ct`): its progress first, how many of its
/// changes are left to review over a bar of those reviewed (page 4's
/// `.rsum`; A135), then Files and Commits as its keys, the Commits key's
/// views under it, History and All changes with how many changes it holds
/// (page 4's `.pmenu`).
///
/// Its Files as the review's first design draws them (round 4, *Files*; A149):
/// Waiting on you's first, each on its row; then In the review, how many files
/// it holds and the lines they add and remove, over the tree of every file but
/// generated code's, built from the review's flat list as every tree of paths
/// is ([walkTree]): folders first, a folder holding one folder alone joined to
/// it, each folder's line closing on its last row; every folder open as the
/// review opens, a click folding it as long as the review stays open. Then, at
/// its foot, Generated, folded until a click opens it (S160): generated files,
/// its heading marking every change of them left ([onMark]). A file's row leads
/// with its dot while it has changes to review, a green check once reviewed
/// ([ReviewFileMark]); then its name, how many of your open threads stand on
/// its lines ([ReviewThreads]), and how many of its changes are left, the lines
/// it adds and removes in their place while the pointer rests on it
/// ([ReviewFileCounts]); a folder's, how many changes are left in it, its
/// lines and its check in their place while the pointer rests on it
/// ([ReviewFolderEnd]). Marked from the tree (review.md, *The tree's marks*;
/// A363): a file's dot, under the pointer, grows into its check, and a click
/// marks the file ([onMarkFile]); a folder's check marks every change in it
/// and folds it ([onMark]); a green check, a file's or a folder's, takes
/// their marks back. The phone, with no pointer, keeps its own way.
///
/// Its Threads (round 4's *Threads*; A151), the threads on its lines,
/// yours with its chat's agent and a unit's reviewer's findings, and those
/// on the review itself (A159): Waiting on you, then Answered, each under
/// its heading with how many it holds, Resolved folded with its count
/// until a click opens it ([noteStandingOf]); rows alone, each thread
/// opening in the code's place, never in the list (review.md, *Round 5*'s
/// *Threads*), as its places were worked out once ([reviewThreadsProvider]).
/// A row says its lines and its file, or The review, over its words and its
/// latest reply's, ending with where it stands, as its folded line does
/// ([standsOf]), or its check once resolved; the one open, [openNote], is
/// selected, and a click opens it, [onThread]. The box of a new note on the
/// review itself, [newNote], stands first while it's written. The key says
/// how many wait on you after its name.
///
/// Its Commits (round 4; A154): History's head
/// ([onHistory]), All changes or Since your review ([onAll], [onSince]),
/// then the commits on one line, newest first ([historyListRows]), a click
/// on one opening it in History ([onCommit]). Generated code is in no count
/// of the progress or All changes. A team's units stand in Waiting on you,
/// To review and Reviewed, each under its heading with how many it holds,
/// Reviewed folded until a click opens it, then Generated, folded too.
///
/// A chat's work's rows, and its trees, stand by their folder, under its
/// head ([ReviewFolderHead]), each folder's tree from its files' paths in
/// it, and a file not committed in a folder with commits says so. A team's
/// (S131) has Units first, a row per unit on two lines: its id and title,
/// then its member, where it stands and its files, with its member's face
/// ([ReviewUnitRow]); its Files and Commits stand by folder, what landed on
/// its coordinator's branch first, then each unit's. The row [shows] is
/// selected, and a click on one shows it, as [onFile], [onCommit] and
/// [onUnit] say.
///
/// Its head, down to its keys, stays over it as it scrolls, and under it the
/// heads its first row in sight stands under, its folder's by its path
/// (review.md, *The list's head stays too*; L520; [PinnedHead], [KeptHeads]).
/// Each key keeps where you left its list ([reviewListPlacesProvider]).
///
/// It stands on the key where you stand in the review ([ReviewPlace]),
/// which it hears itself, so that a pick of another builds it alone, the
/// code where it was (A321).
///
/// A team's narrowed to the unit you picked (A297; review.md, *A unit
/// scopes the review*), [review] holding its own alone ([Review.scopedTo]):
/// its chip over the progress and the keys says so ([ReviewScopeChip]),
/// its × telling [onUnscope]; the progress, Files, Threads and Commits are
/// its own, and Units lists [team]'s every unit, its row selected, a click
/// on another's narrowing the review to that one.
class ReviewList extends HookConsumerWidget {
  const ReviewList({
    super.key,
    required this.review,
    this.team,
    this.onUnscope,
    required this.shows,
    required this.onKey,
    required this.onFile,
    required this.onCommit,
    required this.onUnit,
    required this.onHistory,
    required this.onAll,
    required this.onSince,
    required this.onMark,
    required this.onMarkFile,
    this.onThread,
    this.openNote,
    this.onWaiting,
    this.newNote,
    this.yourMarks = 0,
    this.onConversation,
    this.onTests,
    this.footRoom = 0,
  });

  final Review review;

  /// The review whole, whose units Units lists while [review] is narrowed
  /// to one of them (A297); [review] itself for none.
  final Review? team;

  /// Brings the team's review back whole, as the unit's chip's × does.
  final VoidCallback? onUnscope;

  /// A PR's Conversation, its row first in the list (S258; review.md, *The
  /// list*), which shows it in the code's place.
  final VoidCallback? onConversation;

  /// The review's Tests, its row above the keys (A364; review.md, *Tests
  /// as sentences*), which shows them in the code's place; a review with
  /// no tests a reader reads has no row.
  final VoidCallback? onTests;

  /// The room it leaves under its rows for what stands over its foot, as
  /// Post review on the phone (round 2's `pfoot`).
  final double footRoom;

  /// The box of a new note on the review itself, first in Threads while
  /// it's written; none on the phone, whose threads stand in its sheet.
  final Widget? newNote;

  /// Opens the thread of the note it names, as a click on its row in
  /// Threads does; and the one open now.
  final ValueChanged<String>? onThread;
  final String? openNote;

  /// Opens the first thread that waits on you of the file at the path it's
  /// given, whose row under Waiting on you is clicked (A215); with none,
  /// its file, as [onFile] does.
  final ValueChanged<String>? onWaiting;

  /// How many times you marked its changes, or took a mark back: a move
  /// of its progress after one of them is yours, and glides (A135's
  /// ruling).
  final int yourMarks;
  final ReviewShows? shows;
  final ValueChanged<ReviewKey> onKey;
  final ValueChanged<String> onFile;
  final ValueChanged<String> onCommit;
  final ValueChanged<String> onUnit;

  /// History's head, opening History in the code's place; and its radios,
  /// All changes and Since your review, the code's lenses over the whole
  /// review (A154).
  final VoidCallback onHistory;
  final VoidCallback onAll;
  final VoidCallback onSince;

  /// Marks the changes it names reviewed: those left of Generated's rows,
  /// or of a folder of the tree (A363); or, with its second false, takes
  /// their marks back, a marked folder's.
  final void Function(List<String> changes, bool marked) onMark;

  /// Marks each change of the file at the path it's given reviewed, as the
  /// bar's Mark file reviewed does, or, with its second false, takes their
  /// marks back, as a click on a file's mark in the list does (A363).
  final void Function(String path, bool marked) onMarkFile;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final keyed = ref.watch(
      reviewPlaceProvider(review.page).select((place) => place.keyedIn(review)),
    );
    // A commit's date takes its year on New Year's Day.
    final now = useTime(
      ref.watch(clockProvider),
      (now) => DateTime(now.year + 1),
    );
    // Reviewed, Generated and Resolved, folded until a click opens them, and
    // the tree's folders you folded, each open as the review opens: kept
    // for the review, as where you stand is, so that the list comes back as
    // it stood once the code took its place (reviewListFoldsProvider).
    final folds = ref.watch(reviewListFoldsProvider(review.page));
    final turn = ref.read(reviewListFoldsProvider(review.page).notifier);
    // The review's threads, its notes and a PR's of GitHub's (A197), each
    // on its lines, outdated, or on the review itself, none, by where it
    // stands, placed once for the review and its notes, never again for a
    // pick (review.md, *Round 5*'s *Threads*); and your open threads on
    // each file's lines, by its path, which Files alone counts. Opening a
    // thread under Resolved leaves Resolved as it stands.
    final placed = ref.watch(reviewScopedThreadsProvider(review.page));
    // The review's tests as sentences, once read, where you stand (A364).
    final tests = onTests == null
        ? null
        : ref.watch(reviewScopedTestsProvider(review.page));
    final threads = placed.all;
    final pageRow = ref.watch(agentPageProvider(review.page));
    final standing = placed.standing;
    final showsResolved = folds.resolved;
    // Each group's rows in Threads, made once for the threads as placed and
    // what they read, as the group first shows: a pick builds none of them
    // anew, the one open selected through [_ThreadOpen], so that only the
    // rows it leaves and goes into build again, of 10 threads or 3,000.
    final threadRows = useMemoized(() => <Standing, List<Widget>>{}, [
      placed,
      pageRow,
      review.github,
    ]);
    final threadsOn = keyed == ReviewKey.files
        ? _threadsOn(review, threads)
        : const <String, int>{};
    // Its units, every one, while it's narrowed to one of them (A297).
    final whole = team ?? review;
    // On the phone, its rows a finger's height (round 2's `.phone .ct-r`).
    final phone = FormFactor.of(context) == FormFactor.phone;
    final palette = Palette.of(context);
    final rows = switch (keyed) {
      ReviewKey.files => review.state.files,
      ReviewKey.commits => review.state.commits,
      ReviewKey.units || ReviewKey.threads => const <ReviewRow>[],
    };
    // By the review's own order, the files' git's, the commits' oldest
    // first, the units' as they were added, rows of a group the server had
    // no row for standing to review; a unit's as its files' rows stand.
    final byKey = {for (final row in rows) row.key: row};
    final fileOf = {for (final file in review.files) file.path: file};
    final commitsIn = <String, int>{};
    final keys = switch (keyed) {
      ReviewKey.files => [for (final file in review.files) file.path],
      ReviewKey.commits => [for (final commit in review.commits) commit.key],
      ReviewKey.units => [for (final unit in whole.units) unit.key],
      ReviewKey.threads => const <String>[],
    };
    ReviewGroup groupOf(String key) => switch (whole.unitOf(key)) {
      final unit? when keyed == ReviewKey.units => unitGroupOf(whole, unit),
      _ => byKey[key]?.group ?? ReviewGroup.toReview,
    };
    final groups = <ReviewGroup, List<String>>{};
    for (final key in keys) {
      (groups[groupOf(key)] ??= []).add(key);
    }

    // A unit's row, selected while it shows or the review is narrowed to
    // it (A297).
    Widget rowOf(String key) {
      final unit = whole.unitOf(key)!;
      final group = unitGroupOf(whole, unit);
      return _Row(
        key: ValueKey(key),
        label: '${unit.name} ${unit.title}',
        group: group,
        selected: shows == ReviewUnitShows(key) || review.scope == key,
        onTap: () => onUnit(key),
        sub: Text(unitLineOf(whole, unit)),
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
                  color: palette.ink3,
                ),
              ),
              TextSpan(text: ' ${unit.title}'),
            ],
          ),
        ),
      );
    }

    // Whether the file keyed [key] is reviewed: each of its changes is, as
    // Reviewed held it, whatever group a thread or generated code puts it
    // in.
    bool reviewedOf(String key) {
      final row = byKey[key];
      return row != null &&
          (row.group == ReviewGroup.reviewed ||
              ((row.changes ?? 0) > 0 && row.left == 0));
    }

    // A file's row: in the tree, its folders' [lines] through it and its
    // name alone; else its folder after its name, as Waiting on you's and
    // Generated's. Under Waiting on you, [waiting], it opens the file's
    // first thread that waits on you (A215), else its file.
    Widget fileRowOf(
      String key, {
      required Key id,
      List<TreeLine>? lines,
      bool waiting = false,
    }) {
      final file = fileOf[key];
      final row = byKey[key];
      final selected = switch (shows) {
        ReviewFileShows(:final path) => path == key,
        _ => false,
      };
      final reviewed = reviewedOf(key);
      final ink = reviewed && !selected ? palette.ink4 : palette.ink;
      final size = phone ? _phoneFile : null;
      final Widget name = lines == null
          ? FileName(
              name: file?.name ?? key,
              folder: file?.folder,
              ink: ink,
              size: size,
            )
          : Text(
              file?.name ?? key,
              maxLines: 1,
              softWrap: false,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                fontFamily: Fonts.code,
                fontSize: size ?? 12,
                fontWeight: reviewed ? null : FontWeight.w500,
                color: ink,
              ),
            );
      // Where the folder's head says it holds commits, a file that isn't
      // committed says so; where it holds nothing committed, the head
      // says it of them all.
      final notCommittedHere =
          file != null &&
          file.uncommitted &&
          review.ofWork &&
          (commitsIn[file.folderKey] ??= _commitsIn(review, file.folderKey)) >
              0;
      final (:added, :removed) = file?.lines ?? (added: 0, removed: 0);
      return ReviewFileRow(
        key: id,
        path: file?.path ?? key,
        label: notCommittedHere ? '$key, $notCommitted' : key,
        lines: lines ?? const [],
        height: phone ? 40 : _treeRow,
        reviewed: reviewed,
        left: row?.left ?? 0,
        added: added,
        removed: removed,
        threads: threadsOn[key] ?? 0,
        selected: selected,
        onTap: switch (onWaiting) {
          final open? when waiting => () => open(key),
          _ => () => onFile(key),
        },
        // Marked from its dot, or its mark taken back from its check, where
        // a pointer rests (A363).
        onMark: phone ? null : (marked) => onMarkFile(key, marked),
        // No tip of its path: it covered the rows under it, and the tree
        // says where the file is (the owner, 2026-11-30; L281).
        name: notCommittedHere
            ? Row(
                children: [
                  Flexible(child: name),
                  Padding(
                    padding: const EdgeInsets.only(left: 8),
                    child: Text(
                      notCommitted,
                      style: TextStyle(
                        fontSize: FontSizes.xs,
                        color: palette.ink3,
                      ),
                    ),
                  ),
                ],
              )
            : name,
      );
    }

    // The tree of [keys]' files in the folder keyed [folder], each by its
    // path in it, as Files' tree stands (A129).
    List<Widget> treeOf(String? folder, List<String> keys) {
      final byPath = {
        for (final key in keys)
          if (fileOf[key] case final file?) file.folderPath ?? file.path: key,
      };
      final tree = FilesTree.ofPaths(byPath.keys);
      // Each folder's, by its path: how many changes are left in it, the
      // lines its files add and remove, and whether each of its files is
      // reviewed (A363).
      final leftIn = <String, int>{};
      final addedIn = <String, int>{};
      final removedIn = <String, int>{};
      final reviewedIn = <String, bool>{};
      for (final MapEntry(key: path, value: key) in byPath.entries) {
        final left = byKey[key]?.left ?? 0;
        final file = fileOf[key];
        final (:added, :removed) = file?.lines ?? (added: 0, removed: 0);
        final reviewed = reviewedOf(key);
        final parts = path.split('/');
        for (var depth = 1; depth < parts.length; depth++) {
          final at = parts.take(depth).join('/');
          leftIn[at] = (leftIn[at] ?? 0) + left;
          addedIn[at] = (addedIn[at] ?? 0) + added;
          removedIn[at] = (removedIn[at] ?? 0) + removed;
          reviewedIn[at] = (reviewedIn[at] ?? true) && reviewed;
        }
      }
      bool open(String path) => !folds.folders.contains((folder, path));
      // Marks every change of the folder at [path] reviewed, and folds it;
      // or, [marked] false, takes back the mark of each of its changes,
      // those marked one by one too, as a file's check does (A363's
      // answer).
      void markFolder(String path, bool marked) {
        final done = review.state.marked;
        onMark([
          for (final MapEntry(key: at, value: key) in byPath.entries)
            if (at.startsWith('$path/'))
              for (final change
                  in fileOf[key]?.changes ?? const <ReviewChange>[])
                if (done.contains(change.id) != marked) change.id,
        ], marked);
        if (marked && open(path)) turn.turnFolder(folder, path);
      }

      return [
        for (final (:entry, :label, :lines) in walkTree(
          under: tree.under,
          open: open,
        ))
          if (entry.folder)
            ReviewFolderRow(
              key: ValueKey(('tree', folder, entry.path, true)),
              label: label,
              // Joined with the folders it holds alone.
              path:
                  entry.path.substring(
                    0,
                    entry.path.length - entry.name.length,
                  ) +
                  label,
              lines: lines,
              height: phone ? 40 : _treeRow,
              open: open(entry.path),
              left: leftIn[entry.path] ?? 0,
              added: addedIn[entry.path] ?? 0,
              removed: removedIn[entry.path] ?? 0,
              reviewed: reviewedIn[entry.path] ?? false,
              onTap: () => turn.turnFolder(folder, entry.path),
              onMark: phone ? null : (marked) => markFolder(entry.path, marked),
            )
          else
            fileRowOf(
              byPath[entry.path]!,
              id: ValueKey(('tree', folder, entry.path, false)),
              lines: lines,
            ),
      ];
    }

    // The changes left of Generated's rows, which its heading marks.
    final marked = review.state.marked;
    List<String> leftOf(List<String> keys) => [
      for (final key in keys)
        for (final change in switch (keyed) {
          ReviewKey.files => [
            for (final change in fileOf[key]?.changes ?? const <ReviewChange>[])
              change.id,
          ],
          ReviewKey.commits => review.commitOf(key)?.changes ?? const [],
          ReviewKey.units => [
            for (final file in whole.files)
              if (file.folderKey == key)
                for (final change in file.changes) change.id,
          ],
          ReviewKey.threads => const <String>[],
        })
          if (!marked.contains(change)) change,
    ];

    // A chat's work's rows of a part stand by their folder, in its order,
    // each folder's under its head (round 3's `.ct-f`), as a team's stand
    // by what landed and each unit's; one of a folder it doesn't name,
    // after them. A team's units stand alone.
    final folders = (review.ofWork || review.ofTeam) && keyed != ReviewKey.units
        ? review.folders
        : const <ReviewFolder>[];
    String folderOf(String key) =>
        (keyed == ReviewKey.files
            ? fileOf[key]?.folderKey
            : review.commitOf(key)?.folderKey) ??
        '';
    List<Widget> byFolder(
      Object part,
      List<String> keys,
      List<Widget> Function(String? folder, List<String> keys) rowsOf,
    ) {
      if (folders.isEmpty) return rowsOf('', keys);
      final named = {for (final folder in folders) folder.key};
      return [
        for (final folder in folders)
          if ([
                for (final key in keys)
                  if (folderOf(key) == folder.key) key,
              ]
              case final inFolder when inFolder.isNotEmpty) ...[
            ReviewFolderHead(
              key: ValueKey((part, folder.key)),
              review: review,
              folder: folder,
            ),
            ...rowsOf(folder.key, inFolder),
          ],
        ...rowsOf(null, [
          for (final key in keys)
            if (!named.contains(folderOf(key))) key,
        ]),
      ];
    }

    List<Widget> rowsIn(ReviewGroup group, List<String> keys) => byFolder(
      group,
      keys,
      (_, keys) => [
        for (final key in keys)
          keyed == ReviewKey.files
              ? fileRowOf(
                  key,
                  id: ValueKey((group, key)),
                  waiting: group == ReviewGroup.waitingOnYou,
                )
              : rowOf(key),
      ],
    );

    final progress = progressOf(review);
    // Your marks move it within its head; a new head, as an agent's commit
    // brings, came on its own, whatever you marked as it came.
    final progressCause = useShareCause(
      (head: review.head, progress: progress),
      yourMarks,
      ownable: (was, now) => was.head == now.head,
    );
    Widget generatedHead(List<String> keys) => _GeneratedHead(
      key: const ValueKey(ReviewGroup.generated),
      count: keys.length,
      open: folds.generated,
      onTap: turn.turnGenerated,
      left: leftOf(keys),
      onMark: (changes) => onMark(changes, true),
    );

    // Every file but generated code's, which its tree holds.
    final inTree = [
      for (final key in keys)
        if (groupOf(key) != ReviewGroup.generated) key,
    ];
    final List<Widget> parts;
    if (keyed == ReviewKey.threads) {
      parts = [
        if (newNote case final box?)
          KeyedSubtree(key: const ValueKey(('threads', 'new')), child: box),
        for (final group in Standing.values)
          if (standing[group] case final held? when held.isNotEmpty) ...[
            if (group == Standing.settled)
              // Newest first, as its threads were placed (review-r5's
              // answer 5).
              FoldingSection(
                key: const ValueKey(('threads', Standing.settled)),
                name: 'Resolved',
                count: held.length,
                open: showsResolved,
                onTap: turn.turnResolved,
                note: 'newest first',
              )
            else
              ListSection(
                group.label,
                held.length,
                key: ValueKey(('threads', group)),
              ),
            if (group != Standing.settled || showsResolved)
              ...threadRows[group] ??= [
                for (final (:thread, :lines, :outdated, place: _) in held)
                  _ThreadRow(
                    key: ValueKey(('thread', thread.key)),
                    thread: thread,
                    lines: lines,
                    outdated: outdated,
                    page: pageRow,
                    github: review.github,
                  ),
              ],
          ],
      ];
    } else if (keyed == ReviewKey.files) {
      final waiting = groups[ReviewGroup.waitingOnYou] ?? const [];
      final generated = groups[ReviewGroup.generated] ?? const [];
      var added = 0;
      var removed = 0;
      for (final key in inTree) {
        final lines = fileOf[key]?.lines;
        added += lines?.added ?? 0;
        removed += lines?.removed ?? 0;
      }
      parts = [
        if (waiting.isNotEmpty) ...[
          ListSection(
            ReviewGroup.waitingOnYou.label,
            waiting.length,
            key: const ValueKey(ReviewGroup.waitingOnYou),
          ),
          ...rowsIn(ReviewGroup.waitingOnYou, waiting),
        ],
        if (inTree.isNotEmpty) ...[
          ReviewInReview(
            key: const ValueKey(ReviewInReview),
            files: inTree.length,
            added: added,
            removed: removed,
          ),
          ...byFolder('tree', inTree, treeOf),
        ],
        if (generated.isNotEmpty) ...[
          generatedHead(generated),
          if (folds.generated) ...rowsIn(ReviewGroup.generated, generated),
        ],
      ];
    } else if (keyed == ReviewKey.commits) {
      // The commits on History's line (A154), the one open there selected.
      parts = [
        ListSection(
          'Commits',
          review.commits.length,
          key: const ValueKey(('history', 'commits')),
        ),
        ...historyListRows(
          review,
          now: now,
          open: switch (shows) {
            ReviewHistoryShows(:final commit) =>
              commit ?? newestCommitOf(review),
            _ => null,
          },
          onCommit: onCommit,
          folderHeadOf: (folder) => ReviewFolderHead(
            key: ValueKey(('history', folder.key)),
            review: review,
            folder: folder,
          ),
        ),
      ];
    } else {
      parts = [
        for (final group in ReviewGroup.values)
          if (groups[group] case final keys? when keys.isNotEmpty) ...[
            if (group == ReviewGroup.reviewed)
              FoldingSection(
                key: ValueKey(group),
                name: group.label,
                count: keys.length,
                open: folds.reviewed,
                onTap: turn.turnReviewed,
              )
            else if (group == ReviewGroup.generated)
              generatedHead(keys)
            else
              ListSection(group.label, keys.length, key: ValueKey(group)),
            if (switch (group) {
              ReviewGroup.reviewed => folds.reviewed,
              ReviewGroup.generated => folds.generated,
              _ => true,
            })
              ...rowsIn(group, keys),
          ],
      ];
    }

    final listed = <Widget>[
      // History's head and its radios (round 4's `.hs-h`, `.rds`).
      if (keyed == ReviewKey.commits) ...[
        HistoryListHead(
          key: const ValueKey(('history', 'head')),
          onTap: onHistory,
        ),
        // Since your review's count, its lenses read as it shows.
        AsksLenses(
          key: const ValueKey(('history', 'radios')),
          page: review.page,
          commits: sinceCommitsOf(review),
          child: HistoryRadios(
            all: progress.all,
            sinceCount: sinceCountOf(review),
            since: shows is ReviewSinceShows,
            onAll: onAll,
            onSince: onSince,
          ),
        ),
      ],
      ...parts,
    ];
    final stood = ref
        .watch(reviewListPlacesProvider(review.page))
        .of(keyed, review.scope);
    final rowOfKey = {for (final row in listed) row.key!: row};
    final heads = useMemoized(HeadRoom.new);
    // Another key's rows are another view: they come whole, where you left
    // them, fading in (motion.md, *The rule*).
    final comes = useAnimationController(
      duration: Motion.of(context).short,
      initialValue: 1,
    );
    comes.duration = Motion.of(context).short;
    final came = useMemoized(() => Motion.curved(comes), [comes]);
    useEffect(() => came.dispose, [came]);
    final keyWas = useRef(keyed);
    useEffect(() {
      if (keyWas.value != keyed) comes.forward(from: 0);
      keyWas.value = keyed;
      return null;
    }, [keyed]);
    Widget inset(Widget head, {double top = 0}) => Padding(
      padding: EdgeInsets.fromLTRB(_listSide, top, _listSide, 0),
      child: head,
    );

    // As the lists' rows do (motion.md, *Lists*): a row that comes to stand
    // in another group glides there, a group's heading opens in with its
    // first row and folds away with its last, and Reviewed's rows open
    // downward from its heading and fold back into it, as a folder's rows
    // open in under it and fold back into it.
    return Semantics(
      container: true,
      label: "The review's list",
      // It builds only the rows that show, however many files and commits
      // it holds (L236).
      child: _ThreadOpen(
        open: openNote,
        onThread: onThread,
        child: GlideScrollView.slivers(
          spot: stood.spot,
          slivers: [
            // What's left, Tests and the keys stay over the list as it
            // scrolls, on every key, and on a view too short for them the
            // keys alone (review.md, *The list's head stays too*).
            PinnedHead(
              room: heads,
              ground: palette.page,
              first: inset(
                top: 6,
                GlideColumn(
                  children: [
                    // A PR's Conversation first (S258; round 4's `.lv`), how many
                    // comments and reviews it holds at its end; a closed one's a
                    // link to its PR on GitHub, where it stays (review/p7 A).
                    if (review.ofPull)
                      if (onConversation case final onConversation?)
                        _Row(
                          key: const ValueKey('conversation'),
                          label: 'Conversation',
                          group: null,
                          selected: shows is ReviewConversationShows,
                          onTap: onConversation,
                          leading: Glyph(
                            Glyphs.thread,
                            size: 14,
                            color: palette.ink3,
                          ),
                          trailing: switch (review.github?.said) {
                            _ when review.closed != null => Row(
                              mainAxisSize: MainAxisSize.min,
                              spacing: 3,
                              children: [
                                Glyph(
                                  Glyphs.pullRequest,
                                  size: 11,
                                  color: palette.ink3,
                                ),
                                Text(
                                  switch (pullNumberOf(review.url)) {
                                    final number? => '#$number on GitHub',
                                    null => 'on GitHub',
                                  },
                                  style: TextStyle(
                                    fontSize: FontSizes.xs,
                                    color: palette.ink3,
                                  ),
                                ),
                              ],
                            ),
                            final said? when said > 0 => Text(
                              '$said',
                              style: TextStyle(
                                fontFamily: Fonts.mono,
                                fontSize: FontSizes.xs,
                                fontWeight: FontWeight.w500,
                                color: palette.ink4,
                              ),
                            ),
                            _ => null,
                          },
                          child: const Text('Conversation'),
                        ),
                    // The unit it's narrowed to, over its progress and its keys
                    // (A297; page 72's `.scope`).
                    if (review.scope case final scope?)
                      if (review.unitOf(scope) case final unit?)
                        ReviewScopeChip(
                          key: const ValueKey(ReviewScopeChip),
                          review: review,
                          unit: unit,
                          onUnscope: onUnscope,
                        ),
                    if (progress.all > 0)
                      ReviewProgress(
                        key: const ValueKey(ReviewProgress),
                        left: progress.left,
                        all: progress.all,
                        cause: progressCause,
                      ),
                    // Tests, above the keys (page 94's `.tsr`): what the
                    // review's tests add and change.
                    if (onTests case final onTests?)
                      if (tests case final tests? when tests.all > 0)
                        _Row(
                          key: const ValueKey('tests'),
                          label: 'Tests',
                          group: null,
                          selected: shows is ReviewTestsShows,
                          onTap: onTests,
                          leading: Glyph(
                            Glyphs.tests,
                            size: 14,
                            color: palette.ink2,
                          ),
                          trailing: Text(
                            '${tests.all}',
                            style: TextStyle(
                              fontFamily: Fonts.mono,
                              fontSize: FontSizes.xs,
                              color: palette.ink3,
                            ),
                          ),
                          child: Text(
                            'Tests',
                            style: TextStyle(
                              fontWeight: FontWeight.w500,
                              color: palette.ink,
                            ),
                          ),
                        ),
                  ],
                ),
              ),
              last: inset(
                Padding(
                  padding: const EdgeInsets.fromLTRB(
                    _keysSide,
                    4,
                    _keysSide,
                    6,
                  ),
                  // Across the list's width, each as wide, where every key's
                  // words hold whole at it; else each as wide as its words
                  // from the start, none of them ever cut (round 5's n3).
                  child: Align(
                    alignment: Alignment.centerLeft,
                    child: _keysOf(
                      context,
                      review,
                      chosen: keyed,
                      // How many threads wait on you, as the bar's Threads
                      // counted them.
                      waiting: placed.waiting,
                      onKey: onKey,
                    ),
                  ),
                ),
              ),
            ),
            KeptHeads(
              room: heads,
              ground: palette.page,
              rows: stood.rows,
              heads: _headsOver(listed),
              builder: (context, head, toRow) => inset(switch (rowOfKey[head]) {
                final ReviewFolderRow folder => ReviewKeptFolder(
                  folder: folder,
                  onTap: toRow,
                ),
                final row? => row,
                null => const SizedBox.shrink(),
              }),
              list: SliverFadeTransition(
                opacity: came,
                sliver: SliverPadding(
                  padding: EdgeInsets.fromLTRB(
                    _listSide,
                    0,
                    _listSide,
                    12 + footRoom,
                  ),
                  sliver: GlideList(
                    key: ValueKey((keyed, review.scope)),
                    rows: stood.rows,
                    // A tree's rows are all as tall, so that the list knows
                    // where it stands among thousands it never laid out.
                    extentOf: (key) => switch (rowOfKey[key]) {
                      ReviewFolderRow(:final height) ||
                      ReviewFileRow(:final height) => height,
                      _ => null,
                    },
                    children: listed,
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

/// The heads each of [rows] stands under, by its key, as the list keeps them
/// over it ([KeptHeads]): its part's heading; its folder's or its unit's head
/// in it; and the folder of the tree that holds it, open. A folded folder is
/// a row of the folder that holds it.
Map<Key, RowHeads> _headsOver(List<Widget> rows) {
  Key? part;
  Key? folder;
  final tree = <Key>[];
  final heads = <Key, RowHeads>{};
  for (final row in rows) {
    final key = row.key!;
    switch (row) {
      case ReviewInReview() ||
          ListSection() ||
          FoldingSection() ||
          _GeneratedHead():
        part = key;
        folder = null;
        tree.clear();
      case ReviewFolderHead():
        folder = key;
        tree.clear();
      case ReviewFolderRow(:final lines, :final open):
        tree.length = lines.length;
        if (open) tree.add(key);
      case ReviewFileRow(:final lines):
        tree.length = lines.length;
    }
    heads[key] = [part, folder, tree.lastOrNull];
  }
  return heads;
}

/// The line of the tree's [folder] that holds the first row in sight, kept
/// over the list while the folder's own is out of sight (review.md, *The
/// list's head stays too*): its path from the tree's top, cut at its start
/// where it doesn't fit, and its end, as its row has it; a click on it,
/// [onTap], takes the list to that row.
class ReviewKeptFolder extends StatelessWidget {
  const ReviewKeptFolder({
    super.key,
    required this.folder,
    required this.onTap,
  });

  final ReviewFolderRow folder;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final palette = Palette.of(context);
    final phone = FormFactor.of(context) == FormFactor.phone;
    return PathTreeRow(
      height: folder.height,
      label: folder.path,
      onTap: onTap,
      lead: Glyph(Glyphs.folder, size: 12, color: palette.ink4),
      builder: (context, _) => Row(
        spacing: 6,
        children: [
          Expanded(
            child: StartCut(
              folder.path,
              style: TextStyle(
                fontSize: phone ? _phoneRow : FontSizes.s,
                color: folder.reviewed ? palette.ink4 : palette.ink2,
              ),
            ),
          ),
          ReviewFolderEnd(
            name: folder.label,
            left: folder.left,
            added: folder.added,
            removed: folder.removed,
            reviewed: folder.reviewed,
            hovered: false,
          ),
        ],
      ),
    );
  }
}

/// The thread open in a review's list, [open], by its key, and what a click
/// on a thread's row does, [onThread]: each row of Threads depends on
/// whether it's the one open alone, so that a pick builds again only the
/// row it leaves and the one it goes into.
class _ThreadOpen extends InheritedModel<String> {
  const _ThreadOpen({
    required this.open,
    required this.onThread,
    required super.child,
  });

  final String? open;
  final ValueChanged<String>? onThread;

  /// Whether the thread keyed [key] is the one open, as [context]'s row
  /// depends on it alone.
  static bool isOpen(BuildContext context, String key) =>
      InheritedModel.inheritFrom<_ThreadOpen>(context, aspect: key)?.open ==
      key;

  /// Opens the thread keyed [key], as a click on its row does.
  static void pick(BuildContext context, String key) =>
      context.getInheritedWidgetOfExactType<_ThreadOpen>()?.onThread?.call(key);

  @override
  bool updateShouldNotify(_ThreadOpen oldWidget) => oldWidget.open != open;

  @override
  bool updateShouldNotifyDependent(
    _ThreadOpen oldWidget,
    Set<String> dependencies,
  ) =>
      oldWidget.open != open &&
      (dependencies.contains(oldWidget.open) || dependencies.contains(open));
}

/// The words of the ×, which brings a team's review back whole from the
/// unit it's narrowed to (A297), as Escape does.
const unscopeLabel = "Back to the team's work";

/// The unit a team's review is narrowed to, over its progress and its keys
/// (A297; page 72's `.scope`): its member's face, its id and title over
/// its row's second line ([unitLineOf]), and its × ([onUnscope]), which
/// brings the team's back, as Escape does.
class ReviewScopeChip extends StatelessWidget {
  const ReviewScopeChip({
    super.key,
    required this.review,
    required this.unit,
    required this.onUnscope,
  });

  final Review review;
  final ReviewUnit unit;
  final VoidCallback? onUnscope;

  @override
  Widget build(BuildContext context) {
    final palette = Palette.of(context);
    return Container(
      margin: const EdgeInsets.fromLTRB(4, 6, 4, 0),
      padding: const EdgeInsets.fromLTRB(10, 7, 8, 7),
      decoration: BoxDecoration(
        border: Border.all(color: palette.line2),
        borderRadius: BorderRadius.circular(Radii.card),
      ),
      child: Row(
        spacing: 8,
        children: [
          _UnitFace(page: review.page, member: unit.member),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                Text.rich(
                  TextSpan(
                    children: [
                      TextSpan(
                        text: unit.name,
                        style: TextStyle(
                          fontFamily: Fonts.mono,
                          fontSize: 11.5,
                          fontWeight: FontWeight.w500,
                          color: palette.ink3,
                        ),
                      ),
                      TextSpan(text: ' ${unit.title}'),
                    ],
                  ),
                  maxLines: 1,
                  softWrap: false,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: FontSizes.s,
                    fontWeight: FontWeight.w600,
                    color: palette.ink,
                  ),
                ),
                Text(
                  unitLineOf(review, unit),
                  maxLines: 1,
                  softWrap: false,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(fontSize: FontSizes.xs, color: palette.ink3),
                ),
              ],
            ),
          ),
          IconButtonGhost(
            glyph: Glyphs.x,
            label: unscopeLabel,
            keys: const SingleActivator(LogicalKeyboardKey.escape),
            onPressed: onUnscope,
          ),
        ],
      ),
    );
  }
}

/// A thread's row in Threads (round 4's `.thr`): its icon, then its lines
/// and its file's name, where they stand now, or as written, then
/// `· outdated`, for one outdated (A196; page 4's Threads), or The review
/// for one on the review itself, none (A159), over [thread]'s words and its
/// latest reply's, cut short, ending
/// with where it stands on [page], its row, as its folded line says it
/// ([standsOf]), a dot before it while a reply is one you haven't read, or
/// a green check once resolved, its words muted then. GitHub's thread on
/// a PR's lines (A197) has GitHub's mark, The file for one on the whole
/// file, its first comment's words, its author's before them, and Draft
/// at its end while a draft for GitHub stands in it. Your Resolve of it
/// past its wait says On its way in its check's place (A425's answer 2).
class _ThreadRow extends ConsumerWidget {
  const _ThreadRow({
    super.key,
    required this.thread,
    required this.lines,
    required this.outdated,
    required this.page,
    required this.github,
  });

  final ReviewThread thread;
  final CodeLines? lines;

  /// Whether it's outdated (S284), its lines changed or its file gone: it
  /// names its lines as they were written, marked so.
  final bool outdated;
  final AgentPage? page;

  /// The PR's review on GitHub, which tells your comments from others' in
  /// its last word ([reviewThreadStandsOf]).
  final ReviewGitHub? github;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final palette = Palette.of(context);
    final note = thread.note;
    final github = thread.github;
    final late = switch ((page, github?.id ?? note?.id)) {
      (final page?, final thread?) => ref.watch(
        pageThreadLateProvider((page.id, thread)),
      ),
      _ => false,
    };
    final (int, int, String)? named = switch (lines) {
      (:final first, :final last, :final file, side: _) => (first, last, file),
      null when outdated || github != null => switch (reviewThreadWrittenOf(
        thread,
      )) {
        (:final first, :final last, :final file, side: _) => (
          first,
          last,
          file,
        ),
        null => null,
      },
      null => null,
    };
    final at = switch (named) {
      null when github != null => 'The file',
      // Your review's summary's, in a closed review's Threads (S291).
      null when note != null && onReviewSummary(note.path) => 'Your review',
      null => 'The review',
      (final first, final last, _) when first == last => 'Line $first',
      (final first, final last, _) => 'Lines $first–$last',
    };
    final path = named?.$3 ?? github?.path;
    final file = path?.split('/').last;
    final open = reviewThreadOpen(thread);
    // Its first words, GitHub's first comment's, its author's before them,
    // and its latest reply's.
    final first = switch (github?.comments.firstOrNull) {
      final comment? => '${comment.who}: ${comment.body}',
      null => note?.words ?? '',
    };
    final latest = note?.thread
        .where((entry) => entry.kind == PageEntryKind.reply)
        .lastOrNull
        ?.words;
    final stands = reviewThreadStandsOf(thread, this.github, page);
    final drafted = reviewThreadDrafted(thread, this.github);
    final small = TextStyle(fontSize: FontSizes.xs, color: palette.ink3);
    return _Row(
      label: [at, ?file, if (outdated) 'outdated'].join(', '),
      group: null,
      selected: _ThreadOpen.isOpen(context, thread.key),
      onTap: () => _ThreadOpen.pick(context, thread.key),
      leading: Padding(
        padding: const EdgeInsets.only(top: 1),
        child: Glyph(
          github != null ? Glyphs.pullRequest : Glyphs.thread,
          size: 14,
          color: palette.ink3,
        ),
      ),
      // Each message's words as its bubble reads them, never their marks
      // ([MessageLine]).
      sub: Text.rich(
        TextSpan(
          children: [
            for (final (at, words) in [first, ?latest].indexed) ...[
              if (at > 0) const TextSpan(text: ' '),
              ...messageLineSpans(
                words,
                palette: palette,
                fontSize: FontSizes.xs,
              ),
            ],
          ],
        ),
        style: TextStyle(color: open ? palette.ink2 : palette.ink4),
      ),
      trailing: late
          ? Text('On its way', style: small)
          : !open
          ? Glyph(Glyphs.check, size: 12, color: palette.positive)
          : drafted
          ? const DraftChip()
          // As a page's list and a fold say it.
          : ThreadReplies.of(
              stands,
              unread: note?.unread ?? false,
              style: small,
            ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.baseline,
        textBaseline: TextBaseline.alphabetic,
        children: [
          Flexible(
            child: Text.rich(
              TextSpan(
                children: [
                  TextSpan(
                    text: at,
                    style: TextStyle(
                      fontWeight: FontWeight.w600,
                      color: open ? palette.ink : palette.ink4,
                    ),
                  ),
                  // Its file's name after its mark (review.md, *File
                  // icons*).
                  if (path != null && file != null) ...[
                    const TextSpan(text: '  '),
                    WidgetSpan(
                      alignment: PlaceholderAlignment.middle,
                      child: Padding(
                        padding: const EdgeInsets.only(right: 6),
                        child: FileMark(path: path, size: 13),
                      ),
                    ),
                    TextSpan(
                      text: file,
                      style: TextStyle(
                        fontFamily: Fonts.mono,
                        fontSize: 11,
                        color: palette.ink3,
                      ),
                    ),
                  ],
                ],
              ),
              maxLines: 1,
              softWrap: false,
              overflow: TextOverflow.ellipsis,
            ),
          ),
          // Its lines since changed, as page 4's Threads marks it, whole
          // after its file, whose name the row's width cuts first.
          if (outdated)
            Text(
              ' · outdated',
              maxLines: 1,
              softWrap: false,
              style: TextStyle(color: palette.ink3),
            ),
        ],
      ),
    );
  }
}

/// The room at the sides of the review's list, and around its keys in it.
const _listSide = 8.0;
const _keysSide = 4.0;

/// The line at the list's end beside the code, a pixel at the most.
const _listEdge = 1.0;

/// [review]'s keys over its list (round 3; round 5's n3), [chosen] the one
/// it shows, Threads saying how many threads wait on you, [waiting], which
/// a click on another tells [onKey].
Tabs<ReviewKey> _keysOf(
  BuildContext context,
  Review review, {
  required ReviewKey chosen,
  required int? waiting,
  required ValueChanged<ReviewKey> onKey,
}) => Tabs<ReviewKey>(
  values: reviewKeysOf(review),
  chosen: chosen,
  even: true,
  labelOf: (key) => key.label,
  countOf: (key) => key == ReviewKey.threads ? waiting : null,
  onChosen: onKey,
  height: Tabs.heightOn(context),
);

/// How wide [review]'s list stands at its least beside its code: the
/// rail's least, or, where its keys take more to hold every label whole,
/// Threads saying [waiting], what they take with the room around them in
/// it (review.md, *The code*: no key is ever cut).
double reviewListLeastIn(
  BuildContext context,
  Review review, {
  required int? waiting,
}) {
  final keys = _keysOf(
    context,
    review,
    chosen: ReviewKey.files,
    waiting: waiting,
    onKey: (_) {},
  );
  return math.max(
    SideWidths.railLeast,
    (keys.leastWidthIn(context) + 2 * (_listSide + _keysSide) + _listEdge)
        .ceilToDouble(),
  );
}

/// How tall a row of the review's tree stands, as the first design's (n20).
const _treeRow = 28.0;

/// How many of your open threads stand on each of [review]'s files' lines,
/// by its path, from [threads] (A149): a note on its base's lines by what
/// it was called there, one outdated, or GitHub's on the whole file, by
/// the file it piles at (A196; A197).
Map<String, int> _threadsOn(Review review, List<ReviewThread> threads) {
  // Each file by what it's called at each end, the first that is.
  final named = <(String, CodeSide), String>{};
  for (final file in review.files) {
    for (final side in CodeSide.values) {
      named.putIfAbsent((pathAt(file, side), side), () => file.path);
    }
  }
  final on = <String, int>{};
  for (final thread in threads) {
    if (!reviewThreadOpen(thread)) continue;
    if (reviewThreadPileOf(thread, review) case ReviewFile(:final path)) {
      on[path] = (on[path] ?? 0) + 1;
      continue;
    }
    final lines = reviewThreadLinesOf(thread, review);
    if (lines == null) continue;
    if (named[(lines.file, lines.side)] case final path?) {
      on[path] = (on[path] ?? 0) + 1;
    }
  }
  return on;
}

/// In the review, over its tree (round 4's `.inr`): how many [files] the
/// tree holds, and the lines they add and remove, each once they have any.
class ReviewInReview extends StatelessWidget {
  const ReviewInReview({
    super.key,
    required this.files,
    required this.added,
    required this.removed,
  });

  final int files;
  final int added;
  final int removed;

  @override
  Widget build(BuildContext context) {
    final palette = Palette.of(context);
    return Container(
      height: 28,
      margin: const EdgeInsets.only(top: 6),
      padding: const EdgeInsets.fromLTRB(10, 0, 8, 0),
      child: Row(
        spacing: 6,
        children: [
          Expanded(
            child: Text(
              'In the review',
              maxLines: 1,
              softWrap: false,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(fontSize: 12, color: palette.ink3),
            ),
          ),
          ChangedLines(
            files: files,
            added: added,
            removed: removed,
            style: TextStyle(
              fontFamily: Fonts.mono,
              fontSize: 10.5,
              color: palette.ink3,
            ),
          ),
        ],
      ),
    );
  }
}

/// How a row's counts read (round 4's `.lc`).
TextStyle _countStyle(Palette palette, {required bool phone}) => TextStyle(
  fontFamily: Fonts.mono,
  fontSize: phone ? 12 : 10.5,
  fontWeight: FontWeight.w500,
  fontFeatures: const [FontFeature.tabularFigures()],
  color: palette.ink3,
);

/// A folder's row in the review's tree (round 4's `.tr.fo`), as a tree's
/// rows stand ([PathTreeRow]): its chevron, down while it's [open], its
/// [label], muted once it's [reviewed], and its end ([ReviewFolderEnd]):
/// how many changes are [left] in it, or its check, which [onMark] tells
/// (page 93's `#tree`; A363).
class ReviewFolderRow extends StatelessWidget {
  const ReviewFolderRow({
    super.key,
    required this.label,
    required this.path,
    required this.lines,
    required this.height,
    required this.open,
    required this.left,
    this.added = 0,
    this.removed = 0,
    this.reviewed = false,
    required this.onTap,
    this.onMark,
  });

  final String label;

  /// Its path from its tree's top, which its line kept over the list says
  /// ([ReviewKeptFolder]).
  final String path;
  final List<TreeLine> lines;
  final double height;
  final bool open;
  final int left;

  /// The lines its files add and remove.
  final int added;
  final int removed;

  /// Whether each of its files is reviewed.
  final bool reviewed;
  final VoidCallback onTap;

  /// Marks every change in it reviewed, or, given false, takes their
  /// marks back; none on the phone, which has no pointer to rest.
  final ValueChanged<bool>? onMark;

  @override
  Widget build(BuildContext context) {
    final palette = Palette.of(context);
    final phone = FormFactor.of(context) == FormFactor.phone;
    return PathTreeRow(
      lines: lines,
      height: height,
      label: label,
      expanded: open,
      onTap: onTap,
      lead: Glyph(
        open ? Glyphs.chevronDown : Glyphs.chevronRight,
        size: 12,
        color: palette.ink4,
      ),
      builder: (context, hovered) => Row(
        spacing: 6,
        children: [
          Expanded(
            child: Text(
              label,
              maxLines: 1,
              softWrap: false,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                fontSize: phone ? _phoneRow : FontSizes.s,
                color: reviewed ? palette.ink4 : palette.ink2,
              ),
            ),
          ),
          ReviewFolderEnd(
            name: label,
            left: left,
            added: added,
            removed: removed,
            reviewed: reviewed,
            hovered: hovered,
            onMark: onMark,
          ),
        ],
      ),
    );
  }
}

/// A folder's end in the review's tree (page 93's `#tree`; review.md,
/// *The tree's marks*; A363), as a file's counts are ([ReviewFileCounts]):
/// how many changes are [left] in it, while it has any; and, in their
/// place while the pointer rests on its row ([hovered]), the lines its
/// files [added] and [removed], then its check in its ring (`.fck`), a
/// click on which marks every change in it, [onMark]. Once [reviewed], its
/// green check stands at its end instead (`.okf`), the lines coming
/// before it under the pointer, and a click on it takes the marks back.
/// With no [onMark], as on the phone, its changes left alone, or its green
/// check.
class ReviewFolderEnd extends StatelessWidget {
  const ReviewFolderEnd({
    super.key,
    required this.name,
    required this.left,
    required this.added,
    required this.removed,
    required this.reviewed,
    required this.hovered,
    this.onMark,
  });

  final String name;
  final int left;
  final int added;
  final int removed;
  final bool reviewed;
  final bool hovered;
  final ValueChanged<bool>? onMark;

  @override
  Widget build(BuildContext context) {
    final palette = Palette.of(context);
    final onMark = this.onMark;
    final green = Glyph(
      Glyphs.check,
      size: ReviewFileMark.check,
      color: palette.positive,
    );
    Widget pressed(Widget child, {required bool marked}) => onMark == null
        ? child
        : Tip(
            tip: markTip(name, marked: marked),
            child: MouseRegion(
              cursor: SystemMouseCursors.click,
              child: GestureDetector(
                behavior: HitTestBehavior.opaque,
                onTap: () => onMark(marked),
                child: SizedBox(
                  width: ReviewRingCheck.side,
                  height: _treeRow,
                  child: Center(child: child),
                ),
              ),
            ),
          );
    return ReviewFileCounts(
      left: reviewed ? 0 : left,
      added: added,
      removed: removed,
      hovered: hovered && onMark != null,
      after: reviewed || onMark == null
          ? null
          : pressed(
              ReviewRingCheck(ring: palette.ink3, check: palette.ink2),
              marked: true,
            ),
      end: reviewed ? pressed(green, marked: false) : null,
    );
  }
}

/// The tip of what marks [name], a file or a folder, from the review's
/// tree (A363): its ring's, [marked], as page 93's `.fck` names it, or its
/// green check's, which takes the marks back.
String markTip(String name, {required bool marked}) =>
    marked ? 'Mark $name reviewed' : 'Mark $name not reviewed';

/// A file's row in the review's list (round 4's `.tr.fl`), as a tree's
/// rows stand ([PathTreeRow]): its mark ([ReviewFileMark]), its file's at
/// [path] (Seti's, [FileMark]; round 5's `.sfi`), its [name], how
/// many of your open [threads] stand on its lines ([ReviewThreads]), and its
/// counts ([ReviewFileCounts]); on the raised hover's ground once
/// [selected].
class ReviewFileRow extends StatelessWidget {
  const ReviewFileRow({
    super.key,
    required this.path,
    required this.label,
    required this.lines,
    required this.height,
    required this.reviewed,
    required this.left,
    required this.added,
    required this.removed,
    required this.threads,
    required this.selected,
    required this.onTap,
    required this.name,
    this.onMark,
  });

  final String path;
  final String label;
  final List<TreeLine> lines;
  final double height;
  final bool reviewed;
  final int left;
  final int added;
  final int removed;
  final int threads;
  final bool selected;
  final VoidCallback onTap;
  final Widget name;

  /// Marks it reviewed from its dot, or, given false, takes its mark back
  /// from its check ([ReviewFileMark]); none on the phone.
  final ValueChanged<bool>? onMark;

  @override
  Widget build(BuildContext context) => PathTreeRow(
    lines: lines,
    height: height,
    label: label,
    selected: selected,
    ground: selected ? Palette.of(context).hoverRaised : null,
    onTap: onTap,
    lead: ReviewFileMark(
      reviewed: reviewed,
      name: path.split('/').last,
      onMark: onMark,
    ),
    builder: (context, hovered) => Row(
      spacing: 6,
      children: [
        Expanded(
          child: Row(
            spacing: 6,
            children: [
              FileMark(
                path: path,
                size: FormFactor.of(context) == FormFactor.phone ? 17 : 15,
              ),
              Flexible(child: name),
              if (threads > 0) ReviewThreads(count: threads),
            ],
          ),
        ),
        ReviewFileCounts(
          left: left,
          added: added,
          removed: removed,
          hovered: hovered,
        ),
      ],
    ),
  );
}

/// A file's mark in the review's list (round 4's `.dt` and `.ck`, n31): a
/// dot while it has changes to review, and a green check once it's
/// [reviewed], in the same place, the one crossing into the other as a
/// small change of state does (motion.md).
///
/// Given [onMark] (page 93's `#tree`; A363), where a pointer rests: under
/// the pointer, its dot grows into its check in the accent's ring
/// ([ReviewRingCheck]), and a click marks it reviewed; a click on its green
/// check takes the mark back. Its place across its row's lead takes the
/// pointer, from the row's top to its foot.
class ReviewFileMark extends HookWidget {
  const ReviewFileMark({
    super.key,
    required this.reviewed,
    this.name = '',
    this.onMark,
  });

  final bool reviewed;

  /// Its file's name, which its tip names ([markTip]).
  final String name;
  final ValueChanged<bool>? onMark;

  /// How wide its dot is.
  static const dot = 7.0;

  /// How big its green check is.
  static const check = 11.0;

  @override
  Widget build(BuildContext context) {
    final palette = Palette.of(context);
    final hovered = useState(false);
    final onMark = this.onMark;
    final mark = StateFade(
      on: hovered.value && !reviewed,
      builder: (context, t, _) => ReviewCheck(
        checked: reviewed,
        size: check,
        before: t == 0
            ? Container(
                width: dot,
                height: dot,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: palette.accent,
                ),
              )
            : ReviewRingCheck(
                grown: t,
                dot: palette.accent,
                ground: palette.accentSoft,
                ring: palette.accent,
                check: palette.accent,
              ),
      ),
    );
    if (onMark == null) return mark;
    return Tip(
      tip: markTip(name, marked: !reviewed),
      child: MouseRegion(
        cursor: SystemMouseCursors.click,
        onEnter: (_) => hovered.value = true,
        onExit: (_) => hovered.value = false,
        child: GestureDetector(
          behavior: HitTestBehavior.opaque,
          onTap: () => onMark(!reviewed),
          // Its ring is wider than the lead it stands in.
          child: OverflowBox(
            maxWidth: ReviewRingCheck.side,
            maxHeight: ReviewRingCheck.side,
            child: mark,
          ),
        ),
      ),
    );
  }
}

/// A check in its ring (page 93's `.fck`, and a file's dot under the
/// pointer; A363): [check], in a [ring] of its edge's width, on [ground],
/// [side] across. [grown] from a dot of [dot]'s colour,
/// [ReviewFileMark.dot] across, as a file's dot grows into it: the ring
/// and its check coming in as it grows.
class ReviewRingCheck extends StatelessWidget {
  const ReviewRingCheck({
    super.key,
    required this.ring,
    required this.check,
    this.ground,
    this.dot,
    this.grown = 1,
  });

  final Color ring;
  final Color check;
  final Color? ground;
  final Color? dot;
  final double grown;

  /// How wide it stands, grown.
  static const side = 15.0;

  /// How wide its ring is, and how big its check.
  static const _edge = 1.5;
  static const _check = 9.0;

  @override
  Widget build(BuildContext context) {
    final across = dot == null
        ? side
        : lerpDouble(ReviewFileMark.dot, side, grown)!;
    const clear = Color(0x00000000);
    return Container(
      width: across,
      height: across,
      alignment: Alignment.center,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        color: dot == null ? ground : Color.lerp(dot, ground ?? clear, grown),
        border: grown > 0
            ? Border.all(color: ring, width: _edge * grown)
            : null,
      ),
      child: switch (Glyph(Glyphs.check, size: _check, color: check)) {
        final glyph when grown >= 1 => glyph,
        final glyph when grown > 0 => Opacity(opacity: grown, child: glyph),
        _ => null,
      },
    );
  }
}

/// How many of your open threads stand on a file's lines (round 4's `.tb`),
/// beside its name: the thread's icon and their [count], in the third
/// kind's colour.
class ReviewThreads extends StatelessWidget {
  const ReviewThreads({super.key, required this.count});

  final int count;

  @override
  Widget build(BuildContext context) {
    final palette = Palette.of(context);
    return Row(
      mainAxisSize: MainAxisSize.min,
      spacing: 3,
      children: [
        Glyph(Glyphs.thread, size: 11, color: palette.kind3),
        Text(
          '$count',
          style: TextStyle(
            fontSize: 10.5,
            fontWeight: FontWeight.w600,
            color: palette.kind3,
          ),
        ),
      ],
    );
  }
}

/// A file's counts at its row's end (round 4's `.lc` and `.hv-dl`): how
/// many of its changes are [left], while it has any; and, in their place
/// while the pointer rests on its row ([hovered]), the lines it [added] and
/// [removed], the one crossing into the other as a small change of state
/// does (motion.md). The phone, with no pointer to rest, shows its changes
/// left alone. A folder's end is one too, with its check after its lines
/// or its green check at its end ([ReviewFolderEnd]; A363).
class ReviewFileCounts extends StatelessWidget {
  const ReviewFileCounts({
    super.key,
    required this.left,
    required this.added,
    required this.removed,
    required this.hovered,
    this.after,
    this.end,
  });

  final int left;
  final int added;
  final int removed;
  final bool hovered;

  /// What comes after its lines while the pointer rests, in its changes
  /// left's place, as a folder's check in its ring ([ReviewFolderEnd]).
  final Widget? after;

  /// What stands at its end, the pointer resting or not, its lines coming
  /// before it while the pointer rests, as a marked folder's green check.
  final Widget? end;

  /// How far its lines stand from what comes after them (`.pm` to `.fck`).
  static const _gap = 7.0;

  @override
  Widget build(BuildContext context) {
    final palette = Palette.of(context);
    final style = _countStyle(
      palette,
      phone: FormFactor.of(context) == FormFactor.phone,
    );
    final count = left > 0 ? Text('$left', style: style) : null;
    final lines = added > 0 || removed > 0
        ? ChangedLines(added: added, removed: removed, style: style)
        : null;
    final after = this.after;
    final end = this.end;
    final shown = after == null
        ? lines
        : Row(
            mainAxisSize: MainAxisSize.min,
            spacing: _gap,
            children: [?lines, after],
          );
    return StateFade(
      on: hovered,
      builder: (context, t, _) {
        final counts = Stack(
          alignment: Alignment.centerRight,
          children: [
            if (count != null && t < 1) Opacity(opacity: 1 - t, child: count),
            if (shown != null && t > 0) Opacity(opacity: t, child: shown),
          ],
        );
        if (end == null) return counts;
        return Row(
          mainAxisSize: MainAxisSize.min,
          spacing: _gap,
          children: [
            if (count != null || (shown != null && t > 0)) counts,
            end,
          ],
        );
      },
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

/// A row of the list (`.ct-r`), a unit's or a thread's: its marker, what it
/// is, and a dot while a thread on it waits on you; the raised hover's
/// ground selected, the hover's while the pointer is on it. A thread's
/// leads with its icon ([leading]) in its marker's place and stands in no
/// [group]. A unit's (S131; round 3's `.ct-r.two`) is on two lines, its
/// [child] wrapping over as many as it takes, then [sub], cut short, with
/// [trailing], its member's face, at its end.
class _Row extends HookWidget {
  const _Row({
    super.key,
    required this.label,
    required this.group,
    required this.selected,
    required this.onTap,
    required this.child,
    this.leading,
    this.sub,
    this.trailing,
  });

  final String label;
  final ReviewGroup? group;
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
    final style = TextStyle(
      fontSize: phone ? _phoneRow : FontSizes.s,
      color: selected ? palette.ink : palette.ink2,
    );
    // Level with its first line.
    final top = sub == null ? 0.0 : 3.0;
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
          decoration: ControlDecoration(
            color: selected
                ? palette.hoverRaised
                : palette.hover.withValues(alpha: palette.hover.a * t),
          ),
          child: Row(
            crossAxisAlignment: sub == null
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
                        ReviewGroup.generated => Stand.next,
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
                const UnreadDot(),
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
              child: IconButtonGhost(
                glyph: Glyphs.check,
                label: markLabel,
                onPressed: () => onMark(left),
              ),
            ),
          ),
        ],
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
