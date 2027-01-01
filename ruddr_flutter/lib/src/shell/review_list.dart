import 'dart:collection' show UnmodifiableMapBase;
import 'dart:math' as math;
import 'dart:ui' show lerpDouble;

import 'package:flutter/foundation.dart' show listEquals, mapEquals;
import 'package:flutter/services.dart' show LogicalKeyboardKey;
import 'package:flutter/widgets.dart';
import 'package:flutter_hooks/flutter_hooks.dart';
import 'package:hooks_riverpod/hooks_riverpod.dart';
import 'package:ruddr_client/find_words.dart';

import '../backend/backend.dart' show chatsProvider;
import '../model/count_label.dart';
import '../model/file_names.dart';
import '../model/files.dart' show FilesEntry;
import '../model/page.dart' show PageEntryKind, PageId;
import '../model/review.dart';
import '../model/state.dart' show Stand, StateKind;
import '../theme/form_factor.dart';
import '../theme/motion.dart';
import '../theme/palette.dart';
import '../theme/text_size.dart';
import '../theme/tokens.dart';
import '../widgets/among_words.dart';
import '../widgets/buttons.dart';
import '../widgets/checks_ring.dart';
import '../widgets/chips.dart';
import '../widgets/control.dart';
import '../widgets/cross_fade.dart';
import '../widgets/found_words.dart' show FoundScope;
import '../widgets/glide_column.dart';
import '../widgets/glide_list.dart';
import '../widgets/glyph.dart';
import '../widgets/kept_heads.dart';
import '../widgets/middle_cut.dart' show StartCut;
import '../widgets/popover.dart';
import '../widgets/shown_fade.dart';
import '../widgets/state_fade.dart';
import '../widgets/unread_dot.dart';
import '../widgets/wheel_glide.dart';
import '../widgets/whole_line.dart';
import 'begun_notes.dart';
import 'chat_avatar.dart';
import 'check_log_state.dart' show checkLogProvider, checkLogsLackProvider;
import 'checks_progress.dart';
import 'code_path.dart' show FileMark;
import 'find_field.dart' show FindField;
import 'info_run.dart' show FileName;
import 'list_groups.dart';
import 'files_state.dart' show FilesTree;
import 'page_pane.dart' show ThreadEnd, threadSaysOf;
import 'pages_state.dart' show agentPageProvider, noteStandingOf;
import 'path_tree.dart';
import 'project_prs.dart' show checksOf, checksUnderWayOf;
import 'review_begun.dart';
import 'review_checks.dart';
import 'review_code.dart' show CodeLines, ReviewCheck, pathsIn;
import 'review_history.dart';
import 'review_conversation.dart' show DraftChip, useNoteBoxAtTop;
import 'review_state.dart';
import 'review_steps.dart'
    show ReviewPackagesLine, ReviewSteps, reviewStepsProvider;
import 'review_tests.dart' show reviewScopedTestsProvider;
import 'review_threads.dart';
import 'side_widths.dart' show SideWidths;
import 'state_panel.dart' show StateMarker;
import 'thread_row.dart';
import 'time.dart';

// A review's list, a column at its code's left (review.md, *Its list, a
// column at the code's left*; round 2's `.ct`, p2 A): what's left and its keys,
// Files, Threads, Commits and a pull request's Checks, each page of the review
// first under its own (review-list/p1 A; design page 155); a chat's work's rows
// in each of its folders (round 3, *A chat's review holds every folder*); a
// team's, Units first, a row per unit (round 3, *A team's work*).

/// The type of a row on the phone, and of a file's name there (round 2's
/// `.phone .ct-r` and `.lrow .ln.mono`).
const _phoneRow = 14.0;
const _phoneFile = 13.5;

/// A review's list (round 2's `.ct`): its progress first, how many of its
/// changes are left to review and the lines it adds and removes, on one line
/// ([ReviewProgress]); then its keys ([_ReviewKeys]). A key changes the list, and
/// a row what stands at the right: each page of the review is the first row of
/// its key's list, Conversation in Threads, Tests in Files and History in
/// Commits, and one row alone is lit, the one that's open (review-list/p1 A;
/// design page 155).
///
/// Its Files as the review's first design draws them (round 4, *Files*; A149):
/// Tests' row, Waiting on you's, each on its own; then, under In the review where
/// those stand over it, the tree of every file but generated code's, built from the review's flat list as every tree of paths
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
/// how many wait on you, or how many are open. It's the one list of them, on the
/// phone too, where Send notes and the notes' switch stand first in it
/// ([notesHead]), and with none it says how to start one ([noThreads];
/// A500).
///
/// Its Commits (round 4; A154): History's row
/// ([onHistory]), All changes or Since your review ([onAll], [onSince]),
/// then the commits on one line, newest first ([historyListRows]), a click
/// on one opening it in History ([onCommit]). Generated code is in no count
/// of the progress or All changes. A team's units stand in Waiting on you,
/// To review and Reviewed, each under its heading with how many it holds,
/// Reviewed folded until a click opens it, then Generated, folded too.
///
/// Its Checks, a pull request's: what failed first, then what was cancelled, what
/// runs, and the rest folded, a click on one opening its log, [onCheck]
/// ([checkRowsOf]); over more than twenty, Find a check stands under the keys,
/// where the phone's one Find finds them.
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
    required this.onMarkCommit,
    this.onThread,
    this.openNote,
    this.onWaiting,
    this.notesHead,
    this.newNote,
    this.newNoteFocus,
    this.noThreads,
    this.alone = false,
    this.onConversation,
    this.onTests,
    required this.checks,
    required this.onCheck,
    this.footRoom = 0,
    this.steps,
    this.checksKept,
  });

  final Review review;

  /// Its steps while its files are on their way, where they'll stand (design
  /// page 138), under every key but Checks, and under Conversation's row in
  /// Threads: [review] holds then what came of it so far. Null once they're in,
  /// and its packages alone may go on, at the list's foot.
  final Widget? steps;

  /// How its checks stand as its row in its project's PRs has them, until
  /// they're read.
  final CheckCounts? checksKept;

  /// The review whole, whose units Units lists while [review] is narrowed
  /// to one of them (A297); [review] itself for none.
  final Review? team;

  /// Brings the team's review back whole, as the unit's chip's × does.
  final VoidCallback? onUnscope;

  /// A PR's Conversation, its row first in Threads (S258; review.md, *The
  /// list*), which shows it in the code's place.
  final VoidCallback? onConversation;

  /// The review's Tests, its row first in Files (A364; review.md, *Tests
  /// as sentences*), which shows them in the code's place; a review with
  /// no tests a reader reads has no row.
  final VoidCallback? onTests;

  /// What you left of a PR's checks, whose list stands under their own key
  /// ([checkRowsOf]), and what opens the log of one, by its row's id. A PR with
  /// none has no such key, nor has one whose checks were never read.
  final ChecksLeft checks;
  final ValueChanged<String> onCheck;

  /// The room it leaves under its rows for what stands over its foot, as
  /// Post review on the phone (round 2's `pfoot`).
  final double footRoom;

  /// What stands first in Threads on the phone, whose bar has no room for
  /// it (A500): Send notes and the notes' switch ([ReviewNotesHead]).
  final Widget? notesHead;

  /// The box of a new note on the review itself, first in Threads while
  /// it's written, and what takes the focus in it, once the list is at its
  /// top ([useNoteBoxAtTop]).
  final Widget? newNote;
  final FocusNode? newNoteFocus;

  /// What Threads says with no thread in it, on the phone: how to start
  /// one.
  final String? noThreads;

  /// Opens the thread of the note it names, as a click on its row in
  /// Threads does; and the one open now, [alone] in the code's place, over what
  /// [shows], or where it stands in it.
  final ValueChanged<String>? onThread;
  final String? openNote;
  final bool alone;

  /// Opens the first thread that waits on you of the file at the path it's
  /// given, whose row under Waiting on you is clicked (A215); with none,
  /// its file, as [onFile] does.
  final ValueChanged<String>? onWaiting;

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

  /// Marks each change that commit [commit], by its key, wrote lines in
  /// reviewed, or takes their marks back, from its row's menu (A504).
  final void Function(String commit, bool marked) onMarkCommit;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    useListenable(checks);
    final keyed = ref.watch(
      reviewPlaceProvider(
        review.page,
      ).select((place) => place.keyedIn(review, ask: checks.asking)),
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
    final begun = keyed == ReviewKey.threads
        ? ref.watch(reviewBegunRowsProvider(review.page))
        : const <ReviewBegun>[];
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
    // Files' rows, made once for its files as listed, how they're grouped
    // and what's folded, never for a mark, a thread, a pick or the lines a
    // file shown reads: each reads where it stands by itself
    // ([_FilesStand]), so that a mark in a review of thousands of files
    // builds the rows it moves alone (A462). Each part's are made apart, so
    // that a file that comes to wait on you makes its own there and none of
    // the tree's (A464), and over the rows it had, so that a new head's
    // commit of one file makes that file's and its folders' alone (A475).
    final files = keyed == ReviewKey.files;
    final phone = FormFactor.of(context) == FormFactor.phone;
    final hasTests = onTests != null && (tests?.all ?? 0) > 0;
    final testsRows = useMemoized(
      () => files && hasTests
          ? _ListRows([
              _PageRow(
                key: const ValueKey('tests'),
                page: const ReviewTestsShows(),
                name: 'Tests',
                glyph: Glyphs.tests,
                count: tests!.all,
              ),
            ])
          : null,
      [files, hasTests, tests?.all],
    );
    final filesRows = useMemoized(
      () => files ? _FilesRows(review, turn: turn, phone: phone) : null,
      [
        files,
        review.listed,
        review.commits,
        review.folders,
        review.units,
        phone,
      ],
    );
    final (:waiting, :generated) = files
        ? _filesApart(review)
        : (waiting: const _Paths([]), generated: const _Paths([]));
    final waitingRows = _useMadeOver<_ListRows>(
      (before) => filesRows?.waitingOnYou(waiting, before),
      [filesRows, waiting],
    );
    // The tree has a heading where rows stand over it under one of their own.
    final headed = waiting.all.isNotEmpty;
    final treeRows = _useMadeOver<_TreeRows>(
      (before) => filesRows?.inTree(
        but: generated,
        headed: headed,
        folded: folds.folders,
        before: before,
      ),
      [filesRows, generated, headed, folds.folders],
    );
    final generatedRows = _useMadeOver<_ListRows>(
      (before) => filesRows?.generated(
        generated,
        open: folds.generated,
        before: before,
      ),
      [filesRows, generated, folds.generated],
    );
    final filesParts = useMemoized(
      () => [?testsRows, ?waitingRows, ?treeRows, ?generatedRows],
      [testsRows, waitingRows, treeRows, generatedRows],
    );
    final named = useMemoized(
      () =>
          files ? pathsIn(review.listed) : const <(String, CodeSide), String>{},
      [files, review.listed],
    );
    final threadsOn = files
        ? _threadsOn(review, threads, named)
        : const <String, int>{};
    // Its units, every one, while it's narrowed to one of them (A297).
    final whole = team ?? review;
    final palette = Palette.of(context);

    // A unit's row, selected while it shows or the review is narrowed to
    // it (A297).
    Widget rowOf(ReviewUnit unit, ReviewGroup group) {
      final key = unit.key;
      final changes = unitChangesOf(whole, unit);
      final marked = whole.state.marked;
      return _MarkMenu(
        key: ValueKey(key),
        what: 'unit',
        title: unit.name,
        under: unit.title,
        holds: changes.isNotEmpty,
        reviewed: changes.every(marked.contains),
        onMark: (marks) => onMark([
          for (final change in changes)
            if (marked.contains(change) != marks) change,
        ], marks),
        child: _Row(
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
        ),
      );
    }

    final progress = progressOf(review);
    final (files: fileCount, :added, :removed) = useMemoized(
      () => inReviewOf(review),
      [review.listed],
    );
    // One row alone is lit, the one that's open at the right (review-list/p1 A):
    // a thread that stands alone there covers what else it shows, and one that
    // stands in Conversation is Conversation's.
    final lit = alone ? null : shows;
    // Its checks, and how they stand as its row in its project had them until
    // they're read; its server may read no logs.
    final checksNow = review.ofPull && review.closed == null
        ? review.checks ?? checksKept
        : null;
    final onChecks = keyed == ReviewKey.checks;
    final flat = onChecks && ref.watch(checkLogsLackProvider);
    final shownCheck = switch (lit) {
      ReviewChecksShows(:final check) => check,
      _ => null,
    };
    if (!onChecks) checks.drops();
    if (onChecks && !flat) {
      // What failed first is read ahead, as you go to it next.
      if (review.checks case final read?) {
        if (firstFailedOf(read) case final first?) {
          ref.watch(checkLogProvider((page: review.page, check: first)));
        }
      }
    }
    final checkRows = onChecks
        ? checkRowsOf(
            review,
            checks: review.checks,
            left: checks,
            flat: flat,
            phone: phone,
            shown: shownCheck,
            onCheck: flat ? null : onCheck,
          )
        : null;
    // Its key comes as the first of them does, and goes with the last, or once
    // you've asked about one.
    final hasChecks = onChecks || (checksNow?.checks ?? 0) > 0;
    final checksCome = Tabs.useComes(
      context,
      stands: hasChecks,
      told: checksNow != null,
      of: review.page,
    );
    // What its key said last, as it folds away.
    final checksHeld = useRef(checksNow);
    if (hasChecks) checksHeld.value = checksNow;
    final steps = this.steps;
    final List<Widget> parts;
    if (steps != null && !onChecks) {
      parts = [
        if (keyed == ReviewKey.threads) ?_conversationRow(),
        Padding(
          key: const ValueKey(ReviewSteps),
          padding: EdgeInsets.only(top: phone ? 14 : 12),
          child: steps,
        ),
      ];
    } else if (keyed == ReviewKey.threads) {
      parts = [
        // A PR's Conversation first (S258), how many comments and reviews it
        // holds at its end; a closed one's a link to its PR on GitHub, where it
        // stays (review/p7 A).
        ?_conversationRow(),
        if (notesHead case final head?)
          KeyedSubtree(key: const ValueKey(('threads', 'notes')), child: head),
        if (newNote case final box?)
          KeyedSubtree(key: const ValueKey(('threads', 'new')), child: box),
        // What you've begun, your own alone, counted nowhere (A704).
        for (final each in begun)
          _BegunRow(key: ValueKey(('thread', each.note.key)), begun: each),
        if (noThreads case final none?
            when begun.isEmpty && standing.values.every((held) => held.isEmpty))
          Padding(
            key: const ValueKey(('threads', 'none')),
            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 10),
            child: Text(
              none,
              style: TextStyle(
                fontSize: FontSizes.xs,
                height: 1.4,
                color: palette.ink3,
              ),
            ),
          ),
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
                    page: review.page,
                    github: review.github,
                  ),
              ],
          ],
      ];
    } else if (files) {
      // Made above, each part apart.
      parts = const [];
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
          // The one you opened there, or whose changes alone show: with none of
          // them, History's own row is lit.
          open: switch (lit) {
            ReviewHistoryShows(:final commit) => commit,
            ReviewCommitShows(:final commit) => commit,
            _ => null,
          },
          onCommit: onCommit,
          markMenuOf: (commit, standing, row) => _MarkMenu(
            what: 'commit',
            title: commit.subject,
            under: commit.uncommitted ? null : commit.short,
            holds: standing != HistoryMarkKind.gone,
            reviewed: standing == HistoryMarkKind.done,
            onMark: (marked) => onMarkCommit(commit.key, marked),
            child: row,
          ),
          folderHeadOf: (folder) => ReviewFolderHead(
            key: ValueKey(('history', folder.key)),
            review: review,
            folder: folder,
          ),
        ),
      ];
    } else if (onChecks) {
      // Made above, with what each stands under.
      parts = const [];
    } else {
      // Its units, by where each stands, as its files' rows do, in the order
      // they were added.
      final groups = <ReviewGroup, List<ReviewUnit>>{};
      for (final unit in whole.units) {
        (groups[unitGroupOf(whole, unit)] ??= []).add(unit);
      }
      // The changes left of Generated's units, which its heading marks.
      final marked = review.state.marked;
      List<String> leftOf(List<ReviewUnit> units) => [
        for (final unit in units)
          for (final file in whole.files)
            if (file.folderKey == unit.key)
              for (final change in file.changes)
                if (!marked.contains(change.id)) change.id,
      ];
      parts = [
        for (final group in ReviewGroup.values)
          if (groups[group] case final units?) ...[
            if (group == ReviewGroup.reviewed)
              FoldingSection(
                key: ValueKey(group),
                name: group.label,
                count: units.length,
                open: folds.reviewed,
                onTap: turn.turnReviewed,
              )
            else if (group == ReviewGroup.generated)
              _GeneratedHead(
                key: const ValueKey(ReviewGroup.generated),
                count: units.length,
                open: folds.generated,
                onTap: turn.turnGenerated,
                left: leftOf(units),
                onMark: (changes) => onMark(changes, true),
              )
            else
              ListSection(group.label, units.length, key: ValueKey(group)),
            if (switch (group) {
              ReviewGroup.reviewed => folds.reviewed,
              ReviewGroup.generated => folds.generated,
              _ => true,
            })
              for (final unit in units) rowOf(unit, group),
          ],
      ];
    }

    final listed = files && steps == null
        ? filesParts
        : [
            if (checkRows case (:final rows, :final heads)?)
              _ListRows(rows, heads: heads),
            _ListRows([
              // History's row and its radios (round 4's `.rds`).
              if (keyed == ReviewKey.commits && steps == null) ...[
                _PageRow(
                  key: const ValueKey(('history', 'head')),
                  page: const ReviewHistoryShows(),
                  name: 'History',
                  glyph: Glyphs.history,
                  count: review.commits.length,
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
            ]),
          ];
    final stood = ref
        .watch(reviewListPlacesProvider(review.page))
        .of(keyed, review.scope);
    // The rows, by their keys, the heads each stands under, and the list
    // that glides them: one list while its rows are the ones they were.
    final fileShown = useRef<String?>(null);
    fileShown.value = switch (lit) {
      ReviewFileShows(:final path) => path,
      _ => null,
    };
    // Its files' rows are another view than its steps, as another key's are.
    final view = (keyed, steps != null && keyed != ReviewKey.threads);
    final (:rowOfKey, :headsOver, :list) = useMemoized(() {
      final rowOfKey = _OfRows([for (final rows in listed) rows.byKey]);
      return (
        rowOfKey: rowOfKey,
        headsOver: _OfRows([for (final rows in listed) rows.heads]),
        list: GlideList(
          key: ValueKey((view, review.scope)),
          rows: stood.rows,
          selected: shownCheck == null ? null : checkKeyOf(shownCheck),
          selection: ControlDecoration(color: palette.hoverRaised),
          chosen: (row) =>
              row is _FileInReview && row.file.path == fileShown.value,
          holdsSight: true,
          // A tree's rows are all as tall, so that the list knows where it
          // stands among thousands it never laid out.
          extentOf: (key) => switch (rowOfKey[key]) {
            _FilesTreeRow(:final height) => height,
            _ => null,
          },
          children: [for (final rows in listed) ...rows.all],
        ),
      );
    }, [listed, stood.rows, view, review.scope, shownCheck, palette]);
    final scroll = useWheelGlideController(spot: stood.spot);
    useNoteBoxAtTop(
      ref,
      review.page,
      scroll: scroll,
      here: keyed == ReviewKey.threads,
      open: newNote != null,
      focus: newNoteFocus,
      stands: (card) => card.onItself
          ? !review.ofPull
          : card.place == ReviewThreadPlace.alone,
    );
    final heads = useMemoized(HeadRoom.new);
    // Whether its packages go on behind it, or one of them failed.
    final packagesStand = ref.watch(
      reviewStepsProvider(review.page).select((steps) => steps.packagesStand),
    );
    // Another key's rows are another view: they come whole, where you left
    // them, fading in (motion.md, *The rule*); and so do its files, where its
    // steps stood. Under Threads its steps fold away, Conversation staying.
    final came = _useComes(context, view);
    Widget inset(Widget head, {double top = 0}) => Padding(
      padding: EdgeInsets.fromLTRB(_listSide, top, _listSide, 0),
      child: head,
    );

    // As the lists' rows do (motion.md, *Lists*): a row that comes to stand
    // in another group glides there, a group's heading opens in with its
    // first row and folds away with its last, and Reviewed's rows open
    // downward from its heading and fold back into it, as a folder's rows
    // open in under it and fold back into it.
    final looked = FindWords.of(checks.typed);
    return Semantics(
      container: true,
      label: "The review's list",
      // It builds only the rows that show, however many files and commits
      // it holds (L236).
      child: _ThreadOpen(
        open: !alone && shows is ReviewConversationShows ? null : openNote,
        onThread: onThread,
        child: _FilesStand(
          review: review,
          shown: fileShown.value,
          threads: threadsOn,
          onFile: onFile,
          onWaiting: onWaiting,
          onMark: onMark,
          onMarkFile: onMarkFile,
          child: _OpenPage(
            lit: lit,
            onOpen: (page) => switch (page) {
              ReviewConversationShows() => onConversation?.call(),
              ReviewTestsShows() => onTests?.call(),
              _ => onHistory(),
            },
            child: FoundScope(
              words: onChecks && !looked.isEmpty ? looked : null,
              child: _OverPackages(
                page: review.page,
                footRoom: footRoom,
                // Its rows hold their places while the pointer is on them (A814).
                child: MouseRegion(
                  opaque: false,
                  onEnter: (_) => checks.rests(true),
                  onExit: (_) => checks.rests(false),
                  child: GlideScrollView.slivers(
                    controller: scroll,
                    slivers: [
                      // What's left and the keys stay over the list as it scrolls,
                      // on every key, and on a view too short for them the keys alone
                      // (review.md, *The list's head stays too*).
                      PinnedHead(
                        room: heads,
                        ground: palette.page,
                        first: inset(
                          top: 6,
                          GlideColumn(
                            children: [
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
                              // Its room kept while its files are on their way.
                              if (progress.all > 0 || steps != null)
                                ReviewProgress(
                                  key: const ValueKey(ReviewProgress),
                                  left: progress.left,
                                  all: progress.all,
                                  added: added,
                                  removed: removed,
                                ),
                            ],
                          ),
                        ),
                        last: Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            _ReviewKeys(
                              review: review,
                              chosen: keyed,
                              holds: _KeysHold(
                                units: whole.units.length,
                                files: steps == null ? fileCount : null,
                                commits: steps == null
                                    ? review.commits.length
                                    : null,
                                waiting: placed.waiting ?? 0,
                                open: placed.open,
                                checks: checksHeld.value,
                              ),
                              checksCome: checksCome,
                              onKey: onKey,
                            ),
                          ],
                        ),
                        // How far its checks are, over their Find and their list.
                        under: switch (checksNow) {
                          final now? when onChecks && !flat && now.checks > 0 =>
                            FadeTransition(
                              opacity: came,
                              child: _ChecksHead(
                                counts: now,
                                checks: review.checks,
                              ),
                            ),
                          _ => null,
                        },
                        // The phone's one Find stands over the list, whichever key
                        // it's on.
                        // It stays while it holds words, however few a new
                        // commit's checks are yet.
                        foot:
                            onChecks &&
                                !phone &&
                                !flat &&
                                (checksFound(checksNow) ||
                                    checks.typed.isNotEmpty)
                            ? FadeTransition(
                                opacity: came,
                                child: _CheckFind(
                                  words: checks.typed,
                                  onChanged: checks.look,
                                ),
                              )
                            : null,
                      ),
                      KeptHeads(
                        room: heads,
                        ground: palette.page,
                        rows: stood.rows,
                        heads: headsOver,
                        builder: (context, head, toRow) =>
                            inset(switch (rowOfKey[head]) {
                              final _FolderInReview folder => Builder(
                                builder: (context) => ReviewKeptFolder(
                                  folder: folder.rowIn(context),
                                  onTap: toRow,
                                ),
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
                              12 +
                                  footRoom +
                                  (packagesStand
                                      ? ReviewPackagesLine.height
                                      : 0),
                            ),
                            sliver: list,
                          ),
                        ),
                      ),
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

  /// A PR's Conversation's row, first in Threads: how many comments and reviews
  /// it holds, or, closed, that it's on GitHub, where it stays (review/p7 A).
  Widget? _conversationRow() => !review.ofPull || onConversation == null
      ? null
      : _PageRow(
          key: const ValueKey(('threads', 'conversation')),
          page: const ReviewConversationShows(),
          name: 'Conversation',
          glyph: Glyphs.thread,
          count: review.github?.said ?? 0,
          closedUrl: review.closed == null ? null : (review.url ?? '',),
        );
}

/// How much of a list's rows has come as [view], what they're of, changes: they
/// fade in where the ones before them stood (motion.md, *The rule*), and stand
/// whole as the list opens.
Animation<double> _useComes(BuildContext context, Object view) {
  final comes = useAnimationController(
    duration: Motion.of(context).short,
    initialValue: 1,
  );
  comes.duration = Motion.of(context).short;
  final came = useMemoized(() => Motion.curved(comes), [comes]);
  useEffect(() => came.dispose, [came]);
  final showedWas = useRef(view);
  useEffect(() {
    if (showedWas.value != view) comes.forward(from: 0);
    showedWas.value = view;
    return null;
  }, [view]);
  return came;
}

/// [ChecksProgress] over the list of its checks, in the room design page 163 gives
/// it (`.jh`).
class _ChecksHead extends StatelessWidget {
  const _ChecksHead({required this.counts, required this.checks});

  final CheckCounts counts;
  final ReviewChecks? checks;

  @override
  Widget build(BuildContext context) => Padding(
    padding: FormFactor.of(context) == FormFactor.phone
        ? const EdgeInsets.fromLTRB(17, 18, 17, 12)
        : const EdgeInsets.fromLTRB(16, 14, 16, 12),
    child: ChecksProgress(counts: counts, checks: checks),
  );
}

/// Find a check, over the desktop's list of more than twenty ([checksFound]).
class _CheckFind extends StatelessWidget {
  const _CheckFind({required this.words, required this.onChanged});

  final String words;
  final ValueChanged<String> onChanged;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.fromLTRB(_listSide, 0, _listSide, 4),
    child: FindField(
      hint: findACheck,
      text: words,
      maxWidth: double.infinity,
      onChanged: onChanged,
    ),
  );
}

/// A pull request's list at the click, before its review's page is known
/// (design page 138, *At the click*): its keys, on [chosen], its [checks] as its
/// row has them; and under each what [ReviewList] has there until its files are
/// in, so that nothing moves as that takes its place: its [steps], under
/// Conversation in Threads, and that its checks are read.
class ReviewListOpening extends HookWidget {
  const ReviewListOpening({
    super.key,
    required this.review,
    required this.chosen,
    required this.onKey,
    required this.checks,
    required this.steps,
  });

  final Review review;
  final ReviewKey chosen;
  final ValueChanged<ReviewKey> onKey;
  final CheckCounts checks;
  final Widget steps;

  @override
  Widget build(BuildContext context) {
    final phone = FormFactor.of(context) == FormFactor.phone;
    final left = useMemoized(ChecksLeft.new);
    useEffect(() => left.dispose, [left]);
    final came = _useComes(context, chosen);
    final onChecks = chosen == ReviewKey.checks;
    return Semantics(
      container: true,
      label: "The review's list",
      child: GlideScrollView(
        padding: const EdgeInsets.only(top: 6, bottom: 12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            const Padding(
              padding: EdgeInsets.symmetric(horizontal: _listSide),
              child: ReviewProgress(left: 0, all: 0, added: 0, removed: 0),
            ),
            _ReviewKeys(
              review: review,
              chosen: chosen,
              holds: _KeysHold(checks: checks),
              checksCome: checks.checks > 0 ? 1 : 0,
              onKey: onKey,
            ),
            FadeTransition(
              opacity: came,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  if (onChecks && checks.checks > 0)
                    _ChecksHead(counts: checks, checks: null),
                  if (onChecks && !phone && checksFound(checks))
                    IgnorePointer(
                      child: _CheckFind(words: '', onChanged: (_) {}),
                    ),
                  Padding(
                    padding: const EdgeInsets.symmetric(horizontal: _listSide),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: onChecks
                          ? checkRowsOf(
                              review,
                              checks: null,
                              left: left,
                              flat: false,
                              phone: phone,
                              shown: null,
                              onCheck: null,
                            ).rows
                          : [
                              if (chosen == ReviewKey.threads)
                                ReviewPageRow(
                                  name: 'Conversation',
                                  glyph: Glyphs.thread,
                                  selected: !phone,
                                  onTap: () {},
                                ),
                              Padding(
                                key: const ValueKey(ReviewSteps),
                                padding: EdgeInsets.only(top: phone ? 14 : 12),
                                child: steps,
                              ),
                            ],
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// The page of the review open at the right, [lit], as the rows that open one read
/// it ([_PageRow]), and what a click on one does, [onOpen].
class _OpenPage extends InheritedWidget {
  const _OpenPage({
    required this.lit,
    required this.onOpen,
    required super.child,
  });

  final ReviewShows? lit;
  final ValueChanged<ReviewShows> onOpen;

  @override
  bool updateShouldNotify(_OpenPage oldWidget) => oldWidget.lit != lit;
}

/// The row of a [page] of the review, first in its key's list (review-list/p1 A):
/// Conversation in Threads, Tests in Files and History in Commits.
class _PageRow extends StatelessWidget {
  const _PageRow({
    super.key,
    required this.page,
    required this.name,
    required this.glyph,
    required this.count,
    this.closedUrl,
  });

  final ReviewShows page;
  final String name;
  final GlyphData glyph;
  final int count;
  final (String,)? closedUrl;

  @override
  Widget build(BuildContext context) => ReviewPageRow(
    name: name,
    glyph: glyph,
    count: count,
    closedUrl: closedUrl,
    selected:
        context.dependOnInheritedWidgetOfExactType<_OpenPage>()!.lit == page,
    onTap: () =>
        context.getInheritedWidgetOfExactType<_OpenPage>()!.onOpen(page),
  );
}

/// [child], a review's list, with the line its packages go on in over its
/// foot, [footRoom] over what stands there ([ReviewPackagesLine]): as it comes
/// and goes nothing in the list moves.
class _OverPackages extends StatelessWidget {
  const _OverPackages({
    required this.page,
    required this.footRoom,
    required this.child,
  });

  final PageId page;
  final double footRoom;
  final Widget child;

  @override
  Widget build(BuildContext context) => Stack(
    fit: StackFit.expand,
    children: [
      child,
      Positioned(
        left: 0,
        right: 0,
        bottom: footRoom,
        child: ReviewPackagesLine(page: page),
      ),
    ],
  );
}

/// What [make] makes as any of [keys] changes, over what it made last.
T? _useMadeOver<T>(T? Function(T? before) make, List<Object?> keys) {
  final made = useRef<T?>(null);
  return made.value = useMemoized(() => make(made.value), keys);
}

/// Rows of a review's list, made together: all of them, each by its key, and
/// the heads each stands under among them, as given, or as they say
/// ([_headsOver]).
class _ListRows {
  _ListRows(this.all, {this._heads});

  final List<Widget> all;
  final Map<Key, RowHeads>? _heads;
  late final byKey = {for (final row in all) row.key!: row};
  late final heads = _heads ?? _headsOver(all);
}

/// The rows of the tree of a review's list, and each folder's tree they were
/// walked from, by its key.
class _TreeRows extends _ListRows {
  _TreeRows(super.all, this.trees);

  final Map<String?, _ReviewTree> trees;
}

/// What each row of a list has, by its key, its rows made in parts: a map of
/// each part's.
class _OfRows<V> extends UnmodifiableMapBase<Key, V> {
  _OfRows(this._parts);

  final List<Map<Key, V>> _parts;

  @override
  V? operator [](Object? key) {
    for (final part in _parts) {
      if (part[key] case final has?) return has;
    }
    return null;
  }

  @override
  Iterable<Key> get keys => _parts.expand((part) => part.keys);

  @override
  Iterable<V> get values => _parts.expand((part) => part.values);
}

/// Files of a review, by their paths, in its order: equal to any others that
/// name the same.
@immutable
class _Paths {
  const _Paths(this.all);

  final List<String> all;

  @override
  bool operator ==(Object other) =>
      other is _Paths && listEquals(other.all, all);

  @override
  int get hashCode => Object.hashAll(all);
}

/// [review]'s files that its list's Files holds apart from the tree: those
/// [waiting] on you, in the tree too, and those of [generated] code, in it no
/// more. A mark moves none of them but the last of a generated file's.
({_Paths waiting, _Paths generated}) _filesApart(Review review) {
  final waiting = <String>{};
  final generated = <String>{};
  for (final row in review.state.files) {
    if (row.group == ReviewGroup.waitingOnYou) waiting.add(row.key);
    if (row.group == ReviewGroup.generated) generated.add(row.key);
  }
  _Paths inOrder(Set<String> paths) => _Paths([
    if (paths.isNotEmpty)
      for (final file in review.listed)
        if (paths.contains(file.path)) file.path,
  ]);
  return (waiting: inOrder(waiting), generated: inOrder(generated));
}

/// The rows of [review]'s Files (round 4, *Files*), a part at a time: Waiting
/// on you's; the tree of each folder's files but generated code's, under In the
/// review where Waiting on you's stand over it; then Generated's. They hold nothing a mark moves: each reads it
/// where it stands ([_FilesStand]).
///
/// Each part is made over the rows it had before: a row that says what it
/// said stays the row it was, so that nothing builds it again, whatever a new
/// head, a fold or a file beside it moved.
class _FilesRows {
  _FilesRows(this.review, {required this.turn, required bool phone})
    : height = phone ? 40.0 : _treeRow;

  final Review review;

  /// Folds what a click on a head of theirs folds.
  final ReviewListFoldsNotifier turn;

  /// How tall a file's row stands, and a folder's in the tree.
  final double height;

  late final _byPath = {for (final file in review.listed) file.path: file};

  /// How many commits each folder holds, by its key, as its files ask.
  final _commits = <String, int>{};

  /// Waiting on you's rows, the files [paths] name; none for none.
  _ListRows waitingOnYou(_Paths paths, _ListRows? before) => _ListRows([
    if (paths.all.isNotEmpty) ...[
      ListSection(
        ReviewGroup.waitingOnYou.label,
        paths.all.length,
        key: const ValueKey(ReviewGroup.waitingOnYou),
      ),
      ..._rowsIn(ReviewGroup.waitingOnYou, _filesAt(paths), before),
    ],
  ]);

  /// In the review's rows: the tree of every file [but] those, its folders
  /// open but those [folded], each by its folder's key and its path, under its
  /// heading where it's [headed].
  _TreeRows inTree({
    required _Paths but,
    required bool headed,
    required Set<(String?, String)> folded,
    required _TreeRows? before,
  }) {
    final apart = but.all.toSet();
    final files = [
      for (final file in review.listed)
        if (!apart.contains(file.path)) file,
    ];
    final trees = <String?, _ReviewTree>{};
    final rows = _byFolder(
      'tree',
      files,
      before,
      (folder, files) => _treeOf(
        folder,
        trees[folder] = _ReviewTree(files, before: before?.trees[folder]),
        folded,
        before,
      ),
    );
    return _TreeRows([
      if (headed && files.isNotEmpty)
        const ListSection(
          'In the review',
          null,
          key: ValueKey(('tree', 'heading')),
        ),
      ...rows,
    ], trees);
  }

  /// Generated's rows, the files [paths] name, under its heading while it's
  /// [open]; none for none.
  _ListRows generated(
    _Paths paths, {
    required bool open,
    required _ListRows? before,
  }) {
    final files = _filesAt(paths);
    return _ListRows([
      if (files.isNotEmpty) ...[
        _GeneratedFiles(
          key: const ValueKey(ReviewGroup.generated),
          files: files,
          open: open,
          onTap: turn.turnGenerated,
        ),
        if (open) ..._rowsIn(ReviewGroup.generated, files, before),
      ],
    ]);
  }

  List<ReviewFile> _filesAt(_Paths paths) => [
    for (final path in paths.all) _byPath[path]!,
  ];

  /// Whether [file]'s row says it isn't committed: where its folder's head
  /// says it holds commits. Where it holds nothing committed, the head says
  /// it of them all.
  bool _notCommittedHere(ReviewFile file) =>
      file.uncommitted &&
      review.ofWork &&
      (_commits[file.folderKey] ??= _commitsIn(review, file.folderKey)) > 0;

  /// [tree], of the files in the folder keyed [folder], each by its path in
  /// it, as Files' tree stands (A129).
  List<Widget> _treeOf(
    String? folder,
    _ReviewTree tree,
    Set<(String?, String)> folded,
    _ListRows? before,
  ) {
    bool open(String path) => !folded.contains((folder, path));
    return [
      for (final (:entry, :label, :lines) in walkTree(
        under: tree.under,
        open: open,
      ))
        if (entry.folder)
          _folderRow(
            _FolderInReview(
              key: ValueKey(('tree', folder, entry.path, true)),
              files: tree.filesIn(entry.path),
              counts: tree.linesIn(entry.path),
              at: (folder: folder, path: entry.path),
              label: label,
              // Joined with the folders it holds alone.
              path:
                  entry.path.substring(
                    0,
                    entry.path.length - entry.name.length,
                  ) +
                  label,
              lines: lines,
              height: height,
              open: open(entry.path),
              onTurn: () => turn.turnFolder(folder, entry.path),
            ),
            before,
          )
        else
          _fileRow(
            _FileInReview(
              key: ValueKey(('tree', folder, entry.path, false)),
              file: tree.fileAt(entry.path),
              inTree: true,
              lines: lines,
              height: height,
              notCommittedHere: _notCommittedHere(tree.fileAt(entry.path)),
            ),
            before,
          ),
    ];
  }

  /// A chat's work's rows of a [part] stand by their folder, in its order,
  /// each folder's under its head (round 3's `.ct-f`), as a team's stand by
  /// what landed and each unit's; one of a folder it doesn't name, after
  /// them.
  List<Widget> _byFolder(
    Object part,
    List<ReviewFile> files,
    _ListRows? before,
    List<Widget> Function(String? folder, List<ReviewFile> files) rowsOf,
  ) {
    final folders = _foldersListed(review);
    if (folders.isEmpty) return rowsOf('', files);
    final standsIn = _standsIn(review);
    final inFolders = <String?, List<ReviewFile>>{};
    for (final file in files) {
      (inFolders[standsIn(file)] ??= []).add(file);
    }
    return [
      for (final folder in folders)
        if (inFolders[folder.key] case final inFolder?) ...[
          switch (before?.byKey[ValueKey((part, folder.key))]) {
            final ReviewFolderHead head when identical(head.review, review) =>
              head,
            _ => ReviewFolderHead(
              key: ValueKey((part, folder.key)),
              review: review,
              folder: folder,
            ),
          },
          ...rowsOf(folder.key, inFolder),
        ],
      ...rowsOf(null, inFolders[null] ?? const []),
    ];
  }

  /// The rows of [files] in [group], out of the tree.
  List<Widget> _rowsIn(
    ReviewGroup group,
    List<ReviewFile> files,
    _ListRows? before,
  ) => _byFolder(
    group,
    files,
    before,
    (_, files) => [
      for (final file in files)
        _fileRow(
          _FileInReview(
            key: ValueKey((group, file.path)),
            file: file,
            waiting: group == ReviewGroup.waitingOnYou,
            height: height,
            notCommittedHere: _notCommittedHere(file),
          ),
          before,
        ),
    ],
  );

  /// [row], or the one of its key that [before] held, where it says the same.
  static Widget _fileRow(_FileInReview row, _ListRows? before) =>
      switch (before?.byKey[row.key]) {
        final _FileInReview was when was.says(row) => was,
        _ => row,
      };
  static Widget _folderRow(_FolderInReview row, _ListRows? before) =>
      switch (before?.byKey[row.key]) {
        final _FolderInReview was when was.says(row) => was,
        _ => row,
      };
}

/// How many lines [each] of a few add and remove, together.
_LineCounts _allOf(Iterable<_LineCounts> each) {
  var added = 0;
  var removed = 0;
  for (final lines in each) {
    added += lines.added;
    removed += lines.removed;
  }
  return (added: added, removed: removed);
}

/// How many lines a file or a folder adds and removes.
typedef _LineCounts = ({int added, int removed});

/// The tree of a folder's files in a review's list, each by its path in that
/// folder, and the files under each of its folders ([filesIn]).
///
/// Made over the tree it was [before], a folder with the files it had, the
/// very ones, keeps its list of them and their lines counted.
class _ReviewTree {
  _ReviewTree(List<ReviewFile> files, {_ReviewTree? before})
    : this._({
        for (final file in files) file.folderPath ?? file.path: file,
      }, before);

  _ReviewTree._(this._files, _ReviewTree? before)
    : _tree = FilesTree.ofPaths(_files.keys, before: before?._tree) {
    final was = before?._files ?? const <String, ReviewFile>{};
    // The folders over each file that came, went or moved.
    final moved = <String>{};
    void movedOver(String path) {
      for (
        var cut = path.lastIndexOf('/');
        cut > 0 && moved.add(path.substring(0, cut));
        cut = path.lastIndexOf('/', cut - 1)
      ) {}
    }

    for (final MapEntry(key: path, value: file) in _files.entries) {
      if (!identical(was[path], file)) movedOver(path);
    }
    was.keys.where((path) => !_files.containsKey(path)).forEach(movedOver);
    if (before != null) {
      for (final MapEntry(key: folder, value: files) in before._in.entries) {
        if (!moved.contains(folder)) _in[folder] = files;
      }
      for (final MapEntry(key: folder, value: lines) in before._lines.entries) {
        if (folder.isNotEmpty && !moved.contains(folder)) {
          _lines[folder] = lines;
        }
      }
    }
  }

  final Map<String, ReviewFile> _files;
  final FilesTree _tree;
  final _in = <String, List<ReviewFile>>{};
  final _lines = <String, _LineCounts>{};

  List<FilesEntry> under(String folder) => _tree.under(folder);

  ReviewFile fileAt(String path) => _files[path]!;

  /// The files under the folder at [path], however deep.
  List<ReviewFile> filesIn(String path) => _in[path] ??= [
    for (final entry in under(path))
      if (entry.folder) ...filesIn(entry.path) else fileAt(entry.path),
  ];

  /// How many lines the files under the folder at [path] add and remove, the
  /// tree's for its top, the empty path.
  _LineCounts linesIn(String path) => _lines[path] ??= _allOf([
    for (final entry in under(path))
      entry.folder ? linesIn(entry.path) : fileAt(entry.path).lines,
  ]);
}

/// The folders [review]'s list's Files stand by, a chat's work's or a team's;
/// none for a review whose files stand by none.
List<ReviewFolder> _foldersListed(Review review) =>
    review.ofWork || review.ofTeam ? review.folders : const [];

/// Which folder of [review]'s list a file of it stands in, by its key: empty
/// where its files stand by none, and none for one it doesn't name.
String? Function(ReviewFile file) _standsIn(Review review) {
  final named = {for (final folder in _foldersListed(review)) folder.key};
  if (named.isEmpty) return (_) => '';
  return (file) => named.contains(file.folderKey) ? file.folderKey : null;
}

/// A folder of the tree of a review's Files: the folder of its work it stands
/// in, by its key, and its path in it.
typedef _FolderAt = ({String? folder, String path});

/// Where a review's files stand as its list's Files draws them, [review]'s
/// marks and counts, the file [shown] in the code and the open [threads] on
/// each file's lines, and what a click on them does: each row depends on its
/// own file's, or on those of its folder's, alone, so that a mark builds
/// again the rows it moves, of 45 files or 5,793 (A462). It depends on them
/// by what stays the same however often its rows are made, a path, never by
/// a list of files: what a row depends on is kept while the row stands.
class _FilesStand extends InheritedModel<Object> {
  _FilesStand({
    required this.review,
    required this.shown,
    required this.threads,
    required this.onFile,
    required this.onWaiting,
    required this.onMark,
    required this.onMarkFile,
    required super.child,
  });

  final Review review;
  final String? shown;
  final Map<String, int> threads;
  final ValueChanged<String> onFile;
  final ValueChanged<String>? onWaiting;
  final void Function(List<String> changes, bool marked) onMark;
  final void Function(String path, bool marked) onMarkFile;

  /// Where [file] stands, as [context]'s row depends on it alone.
  static _FilesStand ofFile(BuildContext context, ReviewFile file) =>
      InheritedModel.inheritFrom<_FilesStand>(context, aspect: file.path)!;

  /// Where the files of the tree's folder [at] stand, as [context]'s row, the
  /// folder's, depends on them.
  static _FilesStand ofFolder(BuildContext context, _FolderAt at) =>
      InheritedModel.inheritFrom<_FilesStand>(context, aspect: at)!;

  /// Where generated files stand, as [context]'s row, their heading, depends
  /// on them.
  static _FilesStand ofGenerated(BuildContext context) =>
      InheritedModel.inheritFrom<_FilesStand>(
        context,
        aspect: ReviewGroup.generated,
      )!;

  /// What a click does now, which no row depends on: once [context]'s row has
  /// gone, its menu still open on the phone, what it did as it was last
  /// built, [last].
  static _FilesStand now(BuildContext context, {_FilesStand? last}) =>
      last != null && !context.mounted
      ? last
      : context.getInheritedWidgetOfExactType<_FilesStand>()!;

  ReviewRow? _rowOf(ReviewFile file) => review.state.files.rowOf(file.path);

  /// How many of [file]'s changes are left to review.
  int leftOf(ReviewFile file) => _rowOf(file)?.left ?? 0;

  /// Whether [file] is reviewed: each of its changes is, whatever group a
  /// thread or generated code puts it in.
  bool reviewed(ReviewFile file) => switch (_rowOf(file)) {
    final row? =>
      row.group == ReviewGroup.reviewed ||
          ((row.changes ?? 0) > 0 && row.left == 0),
    null => false,
  };

  /// The changes of [files] marked reviewed, or, with [marked] false, those
  /// left.
  List<String> changesOf(List<ReviewFile> files, {required bool marked}) => [
    for (final file in files)
      for (final change in file.changes)
        if (review.state.marked.contains(change.id) == marked) change.id,
  ];

  /// What each row depends on that moved since [old]: the files whose rows
  /// moved, by their paths, each folder that holds one, and generated files
  /// where one of them did.
  late final _moved = Expando<Set<Object>>();
  Set<Object> _movedSince(_FilesStand old) => _moved[old] ??= () {
    final was = old.review.state.files;
    final rows = review.state.files;
    final moved = <Object>{};
    if (identical(was, rows)) return moved;
    final standsIn = _standsIn(review);
    for (final (at, now) in rows.movedSince(was)) {
      final path = now.key;
      moved.add(path);
      if (now.group == ReviewGroup.generated ||
          was.rowOf(path)?.group == ReviewGroup.generated) {
        moved.add(ReviewGroup.generated);
      }
      // The rows are its files', in their order.
      final file = switch (review.listed.elementAtOrNull(at)) {
        final file? when file.path == path => file,
        _ => review.fileAt(path),
      };
      if (file == null) continue;
      final folder = standsIn(file);
      final shown = file.folderPath ?? path;
      for (
        var cut = shown.lastIndexOf('/');
        cut > 0 && moved.add((folder: folder, path: shown.substring(0, cut)));
        cut = shown.lastIndexOf('/', cut - 1)
      ) {}
    }
    return moved;
  }();

  @override
  bool updateShouldNotify(_FilesStand old) =>
      !identical(old.review.state, review.state) ||
      old.shown != shown ||
      !mapEquals(old.threads, threads);

  @override
  bool updateShouldNotifyDependent(_FilesStand old, Set<Object> dependencies) {
    final moved = _movedSince(old);
    return dependencies.any(
      (each) =>
          moved.contains(each) ||
          each is String &&
              ((old.shown == each) != (shown == each) ||
                  old.threads[each] != threads[each]),
    );
  }
}

/// A row of Files' tree or of a group of its files, [height] tall, which its
/// list knows without laying it out, its folders' [lines] through it.
abstract class _FilesTreeRow extends StatelessWidget {
  const _FilesTreeRow({
    required super.key,
    this.lines = const [],
    required this.height,
  });

  final List<TreeLine> lines;
  final double height;

  /// Whether it draws a row of its own kind as [row] draws it.
  bool _drawnAs(_FilesTreeRow row) =>
      height == row.height && listEquals(lines, row.lines);
}

/// [file]'s row in a review's Files: in the tree, [inTree], its name alone;
/// else its folder after its name, as Waiting on you's and Generated's. Under
/// Waiting on you, [waiting], it opens the file's first thread that waits on
/// you (A215), else its file. It says so where its file isn't committed in a
/// folder with commits, [notCommittedHere].
class _FileInReview extends _FilesTreeRow {
  const _FileInReview({
    required super.key,
    required this.file,
    this.inTree = false,
    this.waiting = false,
    super.lines,
    required super.height,
    required this.notCommittedHere,
  });

  final ReviewFile file;
  final bool inTree;
  final bool waiting;
  final bool notCommittedHere;

  /// Whether it says all that [row], of its key, says.
  bool says(_FileInReview row) =>
      identical(file, row.file) &&
      notCommittedHere == row.notCommittedHere &&
      _drawnAs(row);

  @override
  Widget build(BuildContext context) {
    final stand = _FilesStand.ofFile(context, file);
    final palette = Palette.of(context);
    // On the phone, its rows a finger's height (round 2's `.phone .ct-r`).
    final phone = FormFactor.of(context) == FormFactor.phone;
    final path = file.path;
    final selected = stand.shown == path;
    final reviewed = stand.reviewed(file);
    final ink = reviewed && !selected ? palette.ink4 : palette.ink;
    final size = phone ? _phoneFile : null;
    final Widget name = inTree
        ? Text(
            file.name,
            maxLines: 1,
            softWrap: false,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(
              fontFamily: Fonts.code,
              fontSize: size ?? 12,
              fontWeight: reviewed ? null : FontWeight.w500,
              color: ink,
            ),
          )
        : FileName(name: file.name, folder: file.folder, ink: ink, size: size);
    final (:added, :removed) = file.lines;
    void mark(bool marked) =>
        _FilesStand.now(context, last: stand).onMarkFile(path, marked);
    final row = ReviewFileRow(
      path: path,
      label: notCommittedHere ? '$path, $notCommitted' : path,
      lines: lines,
      height: height,
      reviewed: reviewed,
      left: stand.leftOf(file),
      added: added,
      removed: removed,
      threads: stand.threads[path] ?? 0,
      selected: selected,
      onTap: () {
        final now = _FilesStand.now(context);
        return switch (now.onWaiting) {
          final open? when waiting => open(path),
          _ => now.onFile(path),
        };
      },
      // Marked from its dot, or its mark taken back from its check, where a
      // pointer rests (A363).
      onMark: phone ? null : mark,
      // No tip of its path: it covered the rows under it, and the tree says
      // where the file is (the owner, 2026-11-30; L281).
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
    return _MarkMenu(
      what: 'file',
      title: file.name,
      under: switch (file.folder) {
        '' => null,
        final folder => folder.substring(0, folder.length - 1),
      },
      holds: file.changes.isNotEmpty,
      reviewed: reviewed,
      onMark: mark,
      child: row,
    );
  }
}

/// The row of the folder [at], of the tree of a review's Files, with [files]
/// in it, however deep, [open] or folded, [onTurn] turning it: its [label]
/// and its [path], joined with the folders it holds alone; how many changes
/// are left in it, the lines its files add and remove, and whether each of
/// them is reviewed (A363).
class _FolderInReview extends _FilesTreeRow {
  const _FolderInReview({
    required super.key,
    required this.files,
    required this.counts,
    required this.at,
    required this.label,
    required this.path,
    required super.lines,
    required super.height,
    required this.open,
    required this.onTurn,
  });

  final List<ReviewFile> files;

  /// The lines they add and remove.
  final _LineCounts counts;
  final _FolderAt at;
  final String label;
  final String path;
  final bool open;
  final VoidCallback onTurn;

  /// Whether it says all that [row], of its key, says.
  bool says(_FolderInReview row) =>
      identical(files, row.files) &&
      path == row.path &&
      open == row.open &&
      _drawnAs(row);

  /// The row as its files stand now, which [context] depends on.
  ReviewFolderRow rowIn(BuildContext context) {
    final stand = _FilesStand.ofFolder(context, at);
    return ReviewFolderRow(
      label: label,
      path: path,
      lines: lines,
      height: height,
      open: open,
      left: files.fold(0, (all, file) => all + stand.leftOf(file)),
      added: counts.added,
      removed: counts.removed,
      reviewed: files.every(stand.reviewed),
      onTap: onTurn,
      onMark: FormFactor.of(context) == FormFactor.phone
          ? null
          : (marked) => _mark(context, marked),
    );
  }

  /// Marks every change of it reviewed, and folds it; or, [marked] false,
  /// takes back the mark of each of its changes, those marked one by one
  /// too, as a file's check does (A363's answer).
  void _mark(BuildContext context, bool marked, {_FilesStand? last}) {
    final now = _FilesStand.now(context, last: last);
    now.onMark(now.changesOf(files, marked: !marked), marked);
    if (marked && open) onTurn();
  }

  @override
  Widget build(BuildContext context) {
    final row = rowIn(context);
    final stand = _FilesStand.ofFolder(context, at);
    return _MarkMenu(
      what: 'folder',
      title: label,
      holds: files.any((file) => file.changes.isNotEmpty),
      reviewed: row.reviewed,
      onMark: (marked) => _mark(context, marked, last: stand),
      child: row,
    );
  }
}

/// A row of a review's list, [child], whose right click opens its menu, and
/// on the phone a long press, in a sheet, [title] over what stands [under]
/// it (navigation.md, *Doors, menus and keys*, rule 2; A504): it marks
/// [what] the row names, a file, a folder, a commit or a unit, reviewed,
/// whole, or, once all of it is [reviewed], takes the marks back. One that
/// [holds] no change has no menu.
class _MarkMenu extends StatelessWidget {
  const _MarkMenu({
    super.key,
    required this.what,
    required this.title,
    this.under,
    required this.holds,
    required this.reviewed,
    required this.onMark,
    required this.child,
  });

  final String what;
  final String title;
  final String? under;
  final bool holds;
  final bool reviewed;
  final ValueChanged<bool> onMark;
  final Widget child;

  @override
  Widget build(BuildContext context) => RightClickMenu(
    enabled: holds,
    menu: (context, _, asked) => Popover(
      openOn: asked,
      anchor: (context, toggle) => const SizedBox.shrink(),
      panel: (context, close) => MenuPanel(
        sheetTitle: SheetTitle(
          title: Text(title),
          under: under == null ? null : TextSpan(text: under),
        ),
        children: [
          MenuItem(
            glyph: Glyphs.check,
            label: markTip(what, marked: !reviewed),
            onTap: () {
              close();
              onMark(!reviewed);
            },
          ),
        ],
      ),
    ),
    child: child,
  );
}

/// The heading of a review's generated [files], its icon marking every
/// change of them left ([_GeneratedHead]).
class _GeneratedFiles extends StatelessWidget {
  const _GeneratedFiles({
    super.key,
    required this.files,
    required this.open,
    required this.onTap,
  });

  final List<ReviewFile> files;
  final bool open;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => _GeneratedHead(
    count: files.length,
    open: open,
    onTap: onTap,
    left: _FilesStand.ofGenerated(context).changesOf(files, marked: false),
    onMark: (changes) => _FilesStand.now(context).onMark(changes, true),
  );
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
      case ListSection() ||
          FoldingSection() ||
          _GeneratedHead() ||
          _GeneratedFiles():
        part = key;
        folder = null;
        tree.clear();
      case ReviewFolderHead():
        folder = key;
        tree.clear();
      case _FolderInReview(:final lines, :final open):
        tree.length = lines.length;
        if (open) tree.add(key);
      case _FileInReview(:final lines):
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
      height: TextSize.box(context, folder.height),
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

/// A thread's row in Threads (round 4's `.thr`), the one row a page's list
/// has ([ThreadRow]), its place first: its icon, its lines and its file's
/// name, where they stand now, or as written once they changed, or The
/// review for one on the review itself, none (A159); over what it says,
/// after `changed since` its commit once they changed (A500), [thread]'s
/// words and its latest reply's, cut short; ending with where it stands on
/// [page] ([threadSaysOf]), Draft while its last word is a draft for GitHub
/// ([reviewThreadDrafted]), a green check once resolved, its words muted
/// then. GitHub's thread on a PR's lines (A197) has GitHub's mark, The file
/// for one on the whole file, and its first comment's words, its author's
/// before them.
/// Your Resolve of it past its wait says On its way in its check's place
/// (A425's answer 2).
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
  /// names its lines as they were written, and since which commit.
  final bool outdated;
  final PageId page;

  /// The PR's review on GitHub, which tells your comments from others' in
  /// its last word ([reviewThreadStandsOf]).
  final ReviewGitHub? github;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final palette = Palette.of(context);
    final note = thread.note;
    final github = thread.github;
    final says = threadSaysOf(ref, page, thread, of: this.github);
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
      (final first, final last, _) => linesNamed(first, last),
    };
    // GitHub's by the name it gives its file, on the base's lines too (A730).
    final path = github?.path ?? named?.$3;
    final file = path == null ? null : _nameOf(path);
    final since = outdated ? threadChangedSince(thread) : null;
    final open = reviewThreadOpen(thread);
    return ThreadRow(
      order: ThreadOrder.placeFirst,
      glyph: github != null ? Glyphs.pullRequest : Glyphs.thread,
      // GitHub's first comment's, its author's before it.
      text: switch (github?.comments.firstOrNull) {
        final comment? => '${comment.who}: ${comment.body}',
        null => note?.lineText ?? '',
      },
      onGitHub: github != null,
      latest: note?.thread
          .where((entry) => entry.kind == PageEntryKind.reply)
          .lastOrNull
          ?.words,
      on: [at, ?file, ?since].join(', '),
      since: since,
      faded: !open,
      selected: _ThreadOpen.isOpen(context, thread.key),
      onTap: () => _ThreadOpen.pick(context, thread.key),
      end: open && !says.late && reviewThreadDrafted(thread, this.github)
          ? const DraftChip()
          : open || says.late
          ? ThreadEnd.folded(says, open: open)
          : Glyph(Glyphs.check, size: 12, color: palette.positive),
      place: _ThreadPlace(at: at, path: path, open: open),
    );
  }
}

/// The name of the file at [path], as a thread's row says it.
String _nameOf(String path) => path.split('/').last;

/// Where a thread's row says it is, first in it: its lines, [at], bold, muted
/// once it's no longer [open], then its file's name after its mark (review.md,
/// *File icons*), none for one on the review itself.
class _ThreadPlace extends StatelessWidget {
  const _ThreadPlace({
    required this.at,
    required this.path,
    required this.open,
  });

  final String at;
  final String? path;
  final bool open;

  @override
  Widget build(BuildContext context) {
    final palette = Palette.of(context);
    final path = this.path;
    return Text.rich(
      TextSpan(
        children: [
          TextSpan(
            text: at,
            style: TextStyle(
              fontWeight: FontWeight.w600,
              color: open ? palette.ink : palette.ink4,
            ),
          ),
          if (path != null) ...[
            const TextSpan(text: '  '),
            AmongWords(
              alignment: PlaceholderAlignment.middle,
              child: Padding(
                padding: const EdgeInsets.only(right: 6),
                child: FileMark(path: path, size: 13),
              ),
            ),
            TextSpan(
              text: _nameOf(path),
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
    );
  }
}

/// The row of a note you've begun, [begun], first in Threads (A704): as a
/// thread's, with the pen, its words and Begun; a click opens its box where it
/// stands. One whose lines changed since says so, as a thread's does.
class _BegunRow extends ConsumerWidget {
  const _BegunRow({super.key, required this.begun});

  final ReviewBegun begun;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final (:note, :on, :lines, :place, file: _) = begun;
    final named = lines ?? on?.lines;
    final at = switch (named) {
      (:final first, :final last, file: _, side: _) => linesNamed(first, last),
      null => 'The review',
    };
    final since = switch (on?.at) {
      final commit? when place != ReviewThreadPlace.lines => changedSinceWords(
        commit,
      ),
      _ => null,
    };
    return ThreadRow(
      order: ThreadOrder.placeFirst,
      glyph: Glyphs.edit,
      text: begunLineOf(ref, note.box),
      on: [
        at,
        if (named != null) _nameOf(named.file),
        ?since,
        begunLabel,
      ].join(', '),
      since: since,
      onTap: () => _ThreadOpen.pick(context, note.key),
      end: const BegunEnd(),
      place: _ThreadPlace(at: at, path: named?.file, open: true),
    );
  }
}

/// The room at the sides of the review's list, and around its keys in it.
const _listSide = 8.0;
const _keysSide = 4.0;

/// The line at the list's end beside the code, a pixel at the most.
const _listEdge = 1.0;

/// What [_ReviewKeys] say each key holds: how many units, files and commits there
/// are, null while they're read; how many threads wait on you, and how many are
/// open; and how its checks stand, null for none read.
class _KeysHold {
  const _KeysHold({
    this.units = 0,
    this.files,
    this.commits,
    this.waiting = 0,
    this.open = 0,
    this.checks,
  });

  final int units;
  final int? files;
  final int? commits;
  final int waiting;
  final int open;
  final CheckCounts? checks;
}

/// [review]'s keys over its list (review-list/p1 A; design page 155), [chosen]
/// the one it shows, which a click on another tells [onKey]: an icon each, its
/// name its tip, with how many it holds. Dim is how many files and commits there
/// are, gold how many threads wait on you, or, dim, how many are open where none
/// does. Checks says how a pull request's stand: while they run, the ring of them
/// ([ChecksRing]), which fills as they end, with how many are left, or, red, how
/// many failed (A809); then red with how many failed, or ✓ where all passed. It
/// comes and goes with them, as far as [checksCome].
///
/// Across the list's width, each as wide, where every key's icon and count hold
/// whole at it; else each as wide as they are, none of them ever cut (round 5's
/// n3).
class _ReviewKeys extends StatelessWidget {
  const _ReviewKeys({
    required this.review,
    required this.chosen,
    required this.holds,
    required this.checksCome,
    required this.onKey,
  });

  final Review review;
  final ReviewKey chosen;
  final _KeysHold holds;
  final double checksCome;
  final ValueChanged<ReviewKey> onKey;

  /// The keys as tabs, as they stand in [context].
  Tabs<ReviewKey> tabsIn(BuildContext context) {
    final palette = Palette.of(context);
    return Tabs<ReviewKey>(
      values: reviewKeysOf(review, checks: checksCome > 0),
      chosen: chosen,
      even: true,
      labelOf: (key) => key.label,
      faceOf: (key) => switch (key) {
        ReviewKey.units => _counted(Glyphs.stack, holds.units, 'unit'),
        ReviewKey.files => _counted(Glyphs.pages, holds.files, 'file'),
        ReviewKey.commits => _counted(Glyphs.commit, holds.commits, 'commit'),
        ReviewKey.threads when holds.waiting > 0 => TabFace(
          glyph: Glyphs.thread,
          count: linesLabel(holds.waiting),
          ink: palette.accent,
          says: '${holds.waiting} waiting on you',
        ),
        ReviewKey.threads => TabFace(
          glyph: Glyphs.thread,
          count: holds.open > 0 ? linesLabel(holds.open) : null,
          says: holds.open > 0 ? '${holds.open} open' : null,
        ),
        ReviewKey.checks => _checksFace(context),
      },
      comesOf: (key) => key == ReviewKey.checks ? checksCome : 1,
      onChosen: onKey,
      height: Tabs.heightOn(context),
    );
  }

  static TabFace _counted(GlyphData glyph, int? count, String one) => TabFace(
    glyph: glyph,
    count: count == null || count == 0 ? null : linesLabel(count),
    says: count == null || count == 0 ? null : countLabel(count, one),
  );

  TabFace _checksFace(BuildContext context) {
    final palette = Palette.of(context);
    final checks = holds.checks;
    if (checks != null && checks.runningChecks > 0) {
      final failed = checks.failedChecks;
      final under = checksUnderWayOf(checks);
      final across = TabFace.glyphIn(Tabs.heightOn(context));
      return TabFace.marked(
        mark: _checksMark(
          ReviewChecksState.running,
          ChecksRing(
            checks: checks,
            across: across,
            stroke: across * _ringLine,
          ),
        ),
        count: linesLabel(failed > 0 ? failed : checks.runningChecks),
        room: '000',
        ink: failed > 0 ? palette.negative : null,
        ground: failed > 0 ? palette.negativeSoft : null,
        says: under,
        tip: under,
      );
    }
    final (stands, count) = switch (checks) {
      null || CheckCounts(checks: 0) => (ReviewChecksState.neutral, 0),
      CheckCounts(failedChecks: final failed && > 0) => (
        ReviewChecksState.failed,
        failed,
      ),
      CheckCounts(cancelledChecks: final cancelled && > 0) => (
        ReviewChecksState.cancelled,
        cancelled,
      ),
      _ => (ReviewChecksState.passed, 0),
    };
    return TabFace.marked(
      mark: _checksMark(stands, CheckMark(stands)),
      count: count > 0 ? linesLabel(count) : null,
      ink: palette.negative,
      ground: count > 0 ? palette.negativeSoft : null,
      says: checks == null || checks.checks == 0 ? null : checksOf(checks).line,
    );
  }

  /// How thick the ring of the checks is, of how wide it stands (design page 163's
  /// `.jg.s`).
  static const _ringLine = 2.2 / 14;

  /// [mark], the checks' as they stand, [stands]: as that changes, one crosses into
  /// the next.
  static Widget _checksMark(ReviewChecksState stands, Widget mark) => CrossFade(
    child: KeyedSubtree(key: ValueKey(stands), child: mark),
  );

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.fromLTRB(
      _listSide + _keysSide,
      4,
      _listSide + _keysSide,
      6,
    ),
    child: Align(alignment: Alignment.centerLeft, child: tabsIn(context)),
  );
}

/// How wide [review]'s list stands at its least beside its code: the
/// rail's least, or, where its keys take more to hold every icon and count
/// whole, [waiting] and [open] its threads' and [checks] how its checks stand,
/// what they take with the room around them in it (review.md, *The code*: no
/// key is ever cut).
double reviewListLeastIn(
  BuildContext context,
  Review review, {
  required int waiting,
  required int open,
  required CheckCounts? checks,
}) {
  final keys = _ReviewKeys(
    review: review,
    chosen: ReviewKey.files,
    holds: _KeysHold(
      units: review.units.length,
      files: inReviewOf(review).files,
      commits: review.commits.length,
      waiting: waiting,
      open: open,
      checks: checks,
    ),
    checksCome: (checks?.checks ?? 0) > 0 ? 1 : 0,
    onKey: (_) {},
  ).tabsIn(context);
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
/// it was called there, as [named] has its files ([pathsIn]), one outdated,
/// or GitHub's on the whole file, by the file it piles at (A196; A197).
Map<String, int> _threadsOn(
  Review review,
  List<ReviewThread> threads,
  Map<(String, CodeSide), String> named,
) {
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

/// How many files [review]'s tree holds, generated code's apart, and the lines
/// they add and remove, as its list's Files key and the line over its keys say
/// them ([ReviewProgress]).
({int files, int added, int removed}) inReviewOf(Review review) {
  final files = [
    for (final file in review.listed)
      if (!file.generated) file,
  ];
  final lines = _allOf(files.map((file) => file.lines));
  return (files: files.length, added: lines.added, removed: lines.removed);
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
    final tall = TextSize.box(context, height);
    final phone = FormFactor.of(context) == FormFactor.phone;
    return PathTreeRow(
      lines: lines,
      height: tall,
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
        : Control(
            label: markTip(name, marked: marked),
            tip: markTip(name, marked: marked),
            toggled: reviewed,
            opaque: true,
            touches: false,
            onTap: () => onMark(marked),
            child: SizedBox(
              width: ReviewRingCheck.side,
              height: _treeRow,
              child: Center(child: child),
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

/// What marks [name], a file or a folder by its name, from the review's tree
/// (A363), or what the code shows or a row holds, as "file" (A504), says: its
/// ring's, [marked], as page 93's `.fck` names it, or its green check's,
/// which takes the marks back.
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
    value: left > 0 ? '${countLabel(left, 'change')} to review' : null,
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
    final label = markTip(name, marked: !reviewed);
    return Control(
      label: label,
      tip: label,
      toggled: reviewed,
      opaque: true,
      touches: false,
      onHover: (over) => hovered.value = over,
      onTap: () => onMark(!reviewed),
      // Its ring is wider than the lead it stands in.
      child: OverflowBox(
        maxWidth: ReviewRingCheck.side,
        maxHeight: ReviewRingCheck.side,
        child: mark,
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
    this.mark = Glyphs.check,
    this.ground,
    this.dot,
    this.grown = 1,
  });

  final Color ring;
  final Color check;

  /// What stands in it: a check, or a step's ✕ once it failed.
  final GlyphData mark;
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
      child: switch (Glyph(mark, size: _check, color: check)) {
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

/// How many of a review's changes are [left] to review of [all], its number
/// [strong]: `27 changes to review`, once some are read `18 of 27 changes to
/// review`, or, once each is, `All 27 reviewed`.
List<TextSpan> leftToReviewSpans({
  required int left,
  required int all,
  required TextStyle strong,
}) => left > 0 || all == 0
    ? [
        TextSpan(text: '$left', style: strong),
        TextSpan(
          text: left == all
              ? ' ${nounOf(left, 'change')} to review'
              : ' of $all changes to review',
        ),
      ]
    : [
        const TextSpan(text: 'All '),
        TextSpan(text: '$all', style: strong),
        const TextSpan(text: ' reviewed'),
      ];

/// The row of a page of a review, first in its key's list (design page 155's
/// `.cr`; review-list/p1 A): its [glyph], its [name], and how many it holds,
/// [count], at its end; or a closed pull request's Conversation's link to it on
/// GitHub, [closedUrl], where it stays (review/p7 A).
class ReviewPageRow extends StatelessWidget {
  const ReviewPageRow({
    super.key,
    required this.name,
    required this.glyph,
    this.count = 0,
    this.closedUrl,
    required this.selected,
    required this.onTap,
  });

  final String name;
  final GlyphData glyph;
  final int count;
  final (String,)? closedUrl;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final palette = Palette.of(context);
    final small = TextStyle(
      fontSize: FontSizes.xs,
      fontFeatures: const [FontFeature.tabularFigures()],
      color: palette.ink3,
    );
    return _Row(
      label: name,
      group: null,
      selected: selected,
      onTap: onTap,
      leading: Glyph(glyph, size: 14, color: palette.ink2),
      trailing: switch (closedUrl) {
        (final url,) => Row(
          mainAxisSize: MainAxisSize.min,
          spacing: 3,
          children: [
            Glyph(Glyphs.pullRequest, size: 11, color: palette.ink3),
            Text(switch (pullNumberOf(url)) {
              final number? => '#$number on GitHub',
              null => 'on GitHub',
            }, style: small),
          ],
        ),
        null when count > 0 => Text('$count', style: small),
        null => null,
      },
      child: Text(name),
    );
  }
}

/// A review's progress, one line over its list's keys (design page 155's `.rpg`):
/// how many of its changes are [left] to review of [all] ([leftToReviewSpans]),
/// and at its end the lines it [added] and [removed]. With the phone's text
/// larger, which leaves them too little beside the words, those stand under them
/// (A497). With none to count yet, as while its files are read, its room stands
/// empty until they fade in.
class ReviewProgress extends StatelessWidget {
  const ReviewProgress({
    super.key,
    required this.left,
    required this.all,
    required this.added,
    required this.removed,
  });

  final int left;
  final int all;
  final int added;
  final int removed;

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
    final words = Text.rich(
      TextSpan(
        children: leftToReviewSpans(left: left, all: all, strong: strong),
      ),
      maxLines: 1,
      softWrap: false,
      overflow: TextOverflow.ellipsis,
      style: TextStyle(fontSize: FontSizes.s, color: palette.ink3),
    );
    final lines = ChangedLines(
      added: added,
      removed: removed,
      style: const TextStyle(fontFamily: Fonts.mono, fontSize: 10.5),
    );
    return Padding(
      padding: const EdgeInsets.fromLTRB(8, 6, 8, 8),
      child: ShownFade(
        shown: all > 0,
        child: TextSize.larger(context)
            ? Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                spacing: 4,
                children: [words, lines],
              )
            : Row(
                crossAxisAlignment: CrossAxisAlignment.baseline,
                textBaseline: TextBaseline.alphabetic,
                spacing: 8,
                children: [
                  Expanded(child: words),
                  lines,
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

/// How many of [review]'s commits in its folder keyed [folder] GitHub lacks
/// (S793).
int _lackedIn(Review review, String folder) => [
  for (final commit in review.commits)
    if (commit.folderKey == folder &&
        review.state.notOnGitHub.contains(commit.key))
      commit,
].length;

/// The head of a folder's group in a chat's work's list (round 3's
/// `.ct-f`): its name and branch in mono, under a branch's glyph, or a
/// folder's for one with nothing committed; then under it, in the grey of a
/// commit's second line, how many commits it holds and how many of them
/// GitHub lacks (S793), where it came from, where the chat started or a
/// worktree it made, and that it holds what isn't committed yet, once it
/// does. In a team's (S131), what landed on its coordinator's branch says
/// so there, and a unit's group has its name, under a commit's glyph, then
/// its title after it, cut short first.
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
        if (commits > 0) countLabel(commits, 'commit'),
        ?notOnGitHubLabel(_lackedIn(review, folder.key)),
        if (review.ofTeam)
          'landed since ${review.baseBranch}'
        else
          folder.started ? 'where it started' : 'a worktree it made',
        if (uncommitted) notCommitted,
      ].join(' · '),
    };
    final named = Text(
      unit?.name ?? '${folder.name} · ${folder.branch}',
      maxLines: 1,
      softWrap: false,
      overflow: TextOverflow.ellipsis,
      style: TextStyle(
        fontFamily: Fonts.mono,
        fontSize: 11.5,
        color: palette.ink2,
      ),
    );
    Text said(String words, double size) => Text(
      words,
      maxLines: 1,
      softWrap: false,
      overflow: TextOverflow.ellipsis,
      style: TextStyle(fontSize: size, color: palette.ink3),
    );
    final glyph = Glyph(
      unit != null
          ? Glyphs.commit
          : commits > 0
          ? Glyphs.branch
          : Glyphs.folder,
      size: 12,
      color: palette.ink3,
    );
    // A unit's title follows its name, but where the phone's text is larger.
    final under = unit == null || TextSize.larger(context);
    return Padding(
      padding: const EdgeInsets.fromLTRB(8, 8, 8, 3),
      child: under
          ? Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              spacing: 4,
              children: [
                Row(
                  spacing: 6,
                  children: [
                    glyph,
                    Expanded(child: named),
                  ],
                ),
                Padding(
                  padding: const EdgeInsets.only(left: 18),
                  child: WholeLine(child: said(detail, 11)),
                ),
              ],
            )
          : Row(
              spacing: 6,
              children: [
                glyph,
                Expanded(
                  child: LayoutBuilder(
                    builder: (context, room) => Row(
                      crossAxisAlignment: CrossAxisAlignment.baseline,
                      textBaseline: TextBaseline.alphabetic,
                      children: [
                        ConstrainedBox(
                          constraints: BoxConstraints(maxWidth: room.maxWidth),
                          child: named,
                        ),
                        Flexible(
                          child: Padding(
                            padding: const EdgeInsets.only(left: 6),
                            child: WholeLine(
                              child: said('· $detail', FontSizes.xs),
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
          height: sub == null
              ? TextSize.box(
                  context,
                  phone ? 40 : 30,
                  fontSize: phone ? _phoneRow : FontSizes.s,
                )
              : null,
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
