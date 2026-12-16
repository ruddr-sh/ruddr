part of 'review_history.dart';

// A commit's files in History (review.md, *Round 5*'s *Commits*; page 72's
// #commits-b and #commits-c; A296): its header, then its files, each a row
// whose click opens its lines under it in the review's code view, the one
// open before folding back to its row (L279); scrolled down its lines, the
// commit's header and the file's row stand at the top.

/// A file of History's open commit, by the commit's key and its path.
typedef HistoryFileKey = ({String commit, String path});

/// A commit's file as History opens it under its row (S410): the file as
/// the commit changed it, a folded one's lines read for it alone (S200);
/// its texts at the commit's first parent, [base], and at itself, [head],
/// as one read; and its lines' colours as their grammar reads those texts
/// whole, read before they show, so that their first frame has them (A129).
typedef HistoryFileRead = ({
  ReviewFile file,
  List<String>? base,
  List<String>? head,
  ReviewFileCode grammar,
});

/// The file at [key].$3 of commit [key].$2 of review [key].$1, as History
/// opens it under its row ([HistoryFileRead]); none for a file the commit
/// didn't change.
final historyFileProvider = FutureProvider.autoDispose
    .family<HistoryFileRead?, (PageId, String, String)>((ref, key) async {
      final (page, commit, path) = key;
      final backend = ref.watch(backendProvider);
      final whole = await ref.watch(
        reviewCommitDiffProvider((page, commit, null)).future,
      );
      var file = whole.files.where((each) => each.path == path).firstOrNull;
      if (file == null) return null;
      // A folded file's lines, as generated code's, read for it alone.
      if (_linesToCome(file)) {
        final alone = await backend.reviewCommitDiff(page, commit, path: path);
        file =
            alone.files.where((each) => each.path == path).firstOrNull ?? file;
      }
      final blobs = file.binary
          ? const <String>[]
          : [?file.oldBlob, ?file.newBlob];
      final texts = blobs.isEmpty
          ? const <String, String>{}
          : await backend.reviewCommitTexts(page, commit, blobs);
      List<String>? linesOf(String? blob) => switch (texts[blob]) {
        final text? => List.unmodifiable(fileLinesOf(text)),
        null => null,
      };
      final base = linesOf(file.oldBlob);
      final head = linesOf(file.newBlob);
      final read = file;
      final grammar = ref.read(changesGrammarProvider);
      await grammar.readFiles([
        read,
      ], textsOf: (_, side) => side == CodeSide.base ? base : head);
      return (file: read, base: base, head: head, grammar: grammar.of(read));
    }, retry: (_, _) => null);

/// The code of the file at [key].$3 as commit [key].$2 of review [key].$1
/// changed it, at its first parent and at itself, as its language's
/// server reads it (S410): its lines' colours refined; none for a file of
/// no language.
final historyFileCodeProvider = FutureProvider.autoDispose
    .family<ReviewFileCode?, (PageId, String, String)>(
      (ref, key) =>
          ref.watch(backendProvider).reviewCommitCode(key.$1, key.$2, key.$3),
      retry: (_, _) => null,
    );

/// How far in from History's sides its rows stand, and how far in from a
/// commit's row its files, and a file's lines, stand under it: where its
/// subject starts, past its mark (page 72's `.hfiles`, `.hcode`).
const _historyPadding = EdgeInsets.fromLTRB(20, 14, 20, 24);
final _underCommit =
    HistoryLook.page.padding.left +
    HistoryLook.page.lead +
    HistoryLook.page.gap;

/// A file's row's height (page 72's `.hf`).
const _fileRowHeight = 26.0;

/// The room over a file's lines in their box, under its row, and under
/// them, over the next file's row (page 72's `.hcode`).
const _boxTop = 2.0;
const _boxFoot = 13.0;

/// Which of a file's rows under its box's top move, as it folds back or
/// grows open: from [from] up to [to], by their places among them; and how
/// tall its box's top stands over them.
typedef _Moving = ({int from, int to, double top});
typedef _Keeps = ({Object row, double at});

/// History in the code's place (round 4's `.hv`; A154; review.md, *Round
/// 5*'s *Commits*): what each mark means and that the newest stands first,
/// then each folder's line under its head where the review has folders:
/// each commit on its row, its mark on the line, its type and subject over
/// its sha, its units and who, when and how many changes; your last
/// review's flag; each force push's ring, the commits it replaced under it,
/// muted. A click on a commit opens it in place ([onOpen]).
///
/// The one [open] stands as its header on its own ground: its type and
/// subject, then who landed it, its unit and round, when, its sha, and how
/// many files it changed, with what they add and take; under it its
/// message's body, muted, and Review its changes, its lens ([onReview]);
/// then its files, each a row with its standing in the review, its mark
/// and its folder. A click on a file opens its lines under its row in the
/// review's code view ([ReviewCode]), coloured as the review's are, with
/// their folds, blame and hovers at the commit (S440), and its notes
/// ([onNote], [threadsOf]); a click on another opens that one as the one
/// open folds back to its row (L279), and a click on the one open folds
/// it. Scrolled down its lines, the commit's header and the file's row
/// stand at the top. The open file's Go to it in this review takes the
/// review's code to the lines the commit wrote there ([onGoTo]).
class ReviewHistory extends StatefulHookConsumerWidget {
  const ReviewHistory({
    super.key,
    required this.review,
    required this.open,
    required this.onOpen,
    required this.onReview,
    required this.onGoTo,
    required this.folderHeadOf,
    this.onNote,
    this.threadsOf,
    this.threadOf,
    this.notesOf,
    this.onThread,
    this.phone = false,
  });

  final Review review;

  /// On the phone, each file of the open commit goes by its name alone,
  /// where its folder would cut it, unless another of its files has that
  /// name.
  final bool phone;

  /// The commit open in place, by its id ([ReviewCommit.id]); the newest
  /// for none.
  final String? open;
  final ValueChanged<String> onOpen;
  final ValueChanged<String> onReview;

  /// Go to it in this review on [commit]'s file at [path], as
  /// [goToLinesOf] finds its lines in the review as it then stands.
  final void Function(ReviewCommit commit, String path) onGoTo;
  final Widget Function(ReviewFolder folder) folderHeadOf;

  /// A note begun on [lines] of an open file, as written at [at]: the
  /// commit's sha, or its first parent's for its removed lines.
  final void Function(CodeLines lines, String at)? onNote;

  /// The threads inline under the lines of [file] of [commit], as it opens
  /// under its row, each under its lines ([CodeThread]); and what each
  /// shows.
  final List<CodeThreadAt> Function(ReviewCommit commit, ReviewFile file)?
  threadsOf;
  final Widget Function(CodeThread thread)? threadOf;

  /// On the phone, the lines of [file] of [commit] each thread written at
  /// the commit stands on, ringed, by its note, as the phone's code rings
  /// the review's ([ReviewPhoneCode.notes]); and a tap on them, which opens
  /// that thread, as the review's does (review.md, *The phone*).
  final List<({String note, CodeLines lines})> Function(
    ReviewCommit commit,
    ReviewFile file,
  )?
  notesOf;
  final ValueChanged<String>? onThread;

  @override
  ConsumerState<ReviewHistory> createState() => _ReviewHistoryState();
}

class _ReviewHistoryState extends ConsumerState<ReviewHistory>
    with TickerProviderStateMixin {
  final _scroll = WheelGlideController();
  final _list = ListController();

  /// What scrolls the phone's lines sideways while they don't wrap, as the
  /// review's code there ([ReviewPhoneCode.across]).
  final _across = ScrollController();
  final _layout = CodeLayout();
  late final _popups = CodePopups<Object?>(this);
  final _cursor = CodeCursor();
  final _focus = FocusNode();

  /// The file open under its row, its lines growing open from under it as
  /// [_opening] goes; and the one open before it, its lines folding back up
  /// into its row meanwhile, at once (L279; motion.md: motion never delays
  /// an action), in the code's own rows ([CodeAside.growth]).
  HistoryFileKey? _shown;
  HistoryFileKey? _folding;

  /// Which of the rows under its box's top move as a file folds back or
  /// grows open: those that stand in History's view, of the file folding
  /// back as it begins to fold, of the one opening as it comes to rest
  /// ([_inViewOf], [_openingInView]); all of them with no view.
  _Moving? _foldingMoves;
  _Moving? _openingMoves;

  /// A row of the code that stands in History's view, by its id, and where
  /// down the view it stands as the rows of the file folding back go from
  /// above it, until the code's list next lays it out there ([_layOut]).
  _Keeps? _keeps;

  /// How far the open file's lines stand open under its row, and the one
  /// before's folded back into its own: both on the code's one clock.
  late final _opening = AnimationController(vsync: this, value: 1)
    ..addStatusListener(_openingMoved);
  late final _openingCurved = Motion.curved(_opening);
  late final _foldingBack = ReverseAnimation(_openingCurved);

  /// The open file's folds opened, by their keys; those growing open from
  /// where they stood, as [_foldIn] goes; and the folds of the one folding
  /// back, as they stood.
  var _foldsOpen = const <String, CodeFoldOpened>{};
  var _growingFrom = const <String, CodeFoldOpened>{};
  var _foldingFolds = const <String, CodeFoldOpened>{};

  /// Where the code's rows start down History's scroll, and how tall the
  /// commit's header stands pinned over them, as they were last laid out:
  /// where the open file's row pins, under the header (page 72's
  /// #commits-c).
  final _rowsAt = ValueNotifier(0.0);
  final _headTall = ValueNotifier(0.0);

  late final _foldIn = AnimationController(vsync: this, value: 1)
    ..addStatusListener(_foldMoved);
  late final _foldInCurved = Motion.curved(_foldIn);

  /// The shown file's blame at its commit, once read (S440), and what it's
  /// being read for.
  ({HistoryFileKey at, CodeBlame blame})? _blame;
  HistoryFileKey? _blameReading;

  /// What the rows were last laid out from.
  Object? _laidFor;

  /// Whether the still bars of the shown file's lines on their way show,
  /// as they have been a while ([onItsWayAfter]; review.md, *Round 5*'s
  /// *Loading*).
  final _comingShown = ValueNotifier(false);
  Timer? _coming;

  /// How the shown file's lines fade in where its still bars stood, as they
  /// came after those showed (motion.md; page 72's #code-d); and what read
  /// of it came last.
  late final _rise = AnimationController(vsync: this, value: 1);
  late final _riseCurved = Motion.curved(_rise);
  HistoryFileRead? _came;

  @override
  void initState() {
    super.initState();
    _cursor.addListener(_cursorMoved);
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final motion = Motion.of(context);
    _opening.duration = motion.medium;
    _foldIn.duration = motion.medium;
    _rise.duration = motion.long;
    _popups.pace(motion);
  }

  @override
  void didUpdateWidget(ReviewHistory oldWidget) {
    super.didUpdateWidget(oldWidget);
    // Another commit open: its files stand folded, as its own.
    final open = widget.open ?? newestCommitOf(widget.review);
    final commit = open == null ? null : widget.review.commitOf(open);
    if ((_shown ?? _folding) case final file? when file.commit != commit?.key) {
      _close();
    }
  }

  @override
  void dispose() {
    _cursor
      ..removeListener(_cursorMoved)
      ..dispose();
    _coming?.cancel();
    _comingShown.dispose();
    _rise.dispose();
    _opening.dispose();
    _foldIn.dispose();
    _popups.dispose();
    _focus.dispose();
    _layout.dispose();
    _list.dispose();
    _across.dispose();
    _rowsAt.dispose();
    _headTall.dispose();
    _scroll.dispose();
    super.dispose();
  }

  /// No file stands open, nor folds back.
  void _close() {
    _shown = null;
    _folding = null;
    _foldingMoves = null;
    _openingMoves = null;
    _keeps = null;
    _foldsOpen = const {};
    _foldingFolds = const {};
    _growingFrom = const {};
    _opening.value = 1;
  }

  /// A click on [file]'s row: the one open folds back into its row, and
  /// [file] opens under its own, at once, unless it was that one (A296).
  ///
  /// Of the file folding back, the rows in the view move, and those above
  /// them go at once, the code's list laying out its row where it stands
  /// over those in the view in the same frame, so that nothing in the view
  /// moves for them, whatever the list had them at ([_keeps]); of the one
  /// opening, the rows that stand in the view once it comes to rest (the
  /// coordinator's ruling on A296, round 4). A click on the open file's
  /// row pinned over its lines folds back those under it, the row coming
  /// to stand where it was clicked, just under the header.
  void _toggle(HistoryFileKey file) {
    _coming?.cancel();
    _coming = null;
    _comingShown.value = false;
    final place = _openPlace();
    final pinned =
        _shown == file && place != null && place.row < _headTall.value;
    final folds = _inViewOf(
      _shown,
      under: pinned ? _headTall.value + _fileRowHeight : null,
    );
    final opens = _shown == file ? null : _openingInView(file, folds);
    setState(() {
      _keeps = folds?.keeps;
      // A file whose rows all stood above the view went with them.
      _folding = folds?.moves == null ? null : _shown;
      _foldingMoves = folds?.moves;
      _openingMoves = opens;
      _foldingFolds = _foldsOpen;
      _shown = _shown == file ? null : file;
      _foldsOpen = const {};
      _growingFrom = const {};
      _foldIn.value = 1;
    });
    unawaited(_opening.forward(from: 0));
  }

  /// Where the open file's row stands in the code, and where its lines'
  /// box ends, down History's view, as the code lays them out now; none
  /// with none open.
  ({double row, double end})? _openPlace() {
    final shown = _shown;
    if (shown == null || !_scroll.hasClients) return null;
    final row = _layout.indexOf(_asideId(('file', shown.path)));
    final foot = _layout.indexOf(_asideId(('foot', shown.path)));
    if (row == null || foot == null) return null;
    final top = _rowsAt.value - _scroll.position.pixels;
    return (
      row: top + _layout.offsetOf(row),
      end: top + _layout.offsetOf(foot) + _layout.heightAt(foot),
    );
  }

  /// Of [file]'s rows under its box's top, as the code lays them out now,
  /// those that stand in History's view: from the view's top, or the
  /// first of them if lower, to its foot, at most [_linesInView]; the row
  /// that stands where it stood as those above them go, and where down the
  /// view: its own, over them; and how tall those that move stand with its
  /// box's top and foot. [under] the view's top, its row pinned there, the
  /// view shows them from under that row, and its box's top takes the room
  /// down to the first of them whole, so that the row comes to stand where
  /// it's pinned, and they where they stood. None, with its rows all above
  /// the view, for a file that goes whole, its box's rows too, the row
  /// after its own standing where it stood; and none at all with no file
  /// or no view.
  ({_Moving? moves, _Keeps? keeps, double tall})? _inViewOf(
    HistoryFileKey? file, {
    double? under,
  }) {
    final inView = _linesInView;
    if (file == null || inView == null) return null;
    final top = _layout.indexOf(_asideId(('top', file.path)));
    final foot = _layout.indexOf(_asideId(('foot', file.path)));
    if (top == null || foot == null) return null;
    final position = _scroll.position;
    final viewTop = position.pixels - _rowsAt.value;
    final first = top + 1;
    final end = _layout.offsetOf(foot) + _layout.heightAt(foot);
    if (end <= viewTop) {
      final after = foot + 1;
      return (
        moves: null,
        keeps: after < _layout.rows.length
            ? (
                row: _layout.rows[after].id,
                at: _layout.offsetOf(after) - viewTop,
              )
            : null,
        tall: 0,
      );
    }
    final shows = under == null ? viewTop : viewTop + under + _boxTop;
    final at = _layout.rowAt(shows) ?? first;
    final from = math.max(
      first,
      under == null || _layout.offsetOf(at) >= shows ? at : at + 1,
    );
    final last = math.min(
      foot - 1,
      _layout.rowAt(viewTop + position.viewportDimension) ?? foot - 1,
    );
    final to = math.max(from, math.min(last + 1, from + inView));
    final room = under == null
        ? _boxTop
        : _boxTop + math.max(0.0, _layout.offsetOf(from) - shows);
    return (
      moves: (from: from - first, to: to - first, top: room),
      keeps: from == first
          ? null
          : (
              row: _asideId(('file', file.path)),
              at: _layout.offsetOf(from) - viewTop - room - _fileRowHeight,
            ),
      tall:
          room +
          _layout.offsetOf(to) -
          _layout.offsetOf(from) +
          _layout.heightAt(foot),
    );
  }

  /// Of [file]'s rows under its box's top, as it opens, those that stand
  /// in History's view as it comes to rest: down from under its row, where
  /// it comes to rest once the file [folding] folds back over it, to the
  /// view's foot, at most [_linesInView], as many as lines take that room;
  /// all of them with no view.
  _Moving? _openingInView(
    HistoryFileKey file,
    ({_Moving? moves, _Keeps? keeps, double tall})? folding,
  ) {
    final inView = _linesInView;
    if (inView == null) return null;
    final row = _layout.indexOf(_asideId(('file', file.path)));
    if (row == null) return (from: 0, to: inView, top: _boxTop);
    final position = _scroll.position;
    var at = _rowsAt.value - position.pixels + _layout.offsetOf(row);
    final before = switch (_shown) {
      final shown? => _layout.indexOf(_asideId(('file', shown.path))),
      null => null,
    };
    if (folding != null && before != null && before < row) at -= folding.tall;
    final room = position.viewportDimension - at - _fileRowHeight - _boxTop;
    final lines = room <= 0 ? 0 : (room / _layout.metrics.line).ceil();
    return (from: 0, to: math.min(inView, lines), top: _boxTop);
  }

  /// How many lines History's view holds, and two more: those of a file
  /// growing open under its row that it can show as they grow (A163).
  int? get _linesInView => !_scroll.hasClients
      ? null
      : (_scroll.position.viewportDimension / _layout.metrics.line).ceil() + 2;

  /// The row of a commit's file or its box's foot ([CodeAside]), by its
  /// key, among the code's rows.
  static Object _asideId(Object key) => ('aside', key);

  /// The file before folded back into its row: its rows go.
  void _openingMoved(AnimationStatus status) {
    if (!mounted || status != AnimationStatus.completed || _folding == null) {
      return;
    }
    setState(() {
      _folding = null;
      _foldingFolds = const {};
    });
  }

  /// A fold of the shown file came to rest open: never as its motion starts
  /// over from none, which stands it dismissed first, so that its lines
  /// grow open from where they stood ([_openFold]).
  void _foldMoved(AnimationStatus status) {
    if (!mounted || status != AnimationStatus.completed) return;
    setState(() => _growingFrom = const {});
  }

  /// Opens [fold]'s lines as [how] says, from the file's text at the
  /// commit's end, growing open in its place (motion.md, *The review*).
  void _openFold(CodeFold fold, CodeFoldOpen how) {
    final was = _foldsOpen[fold.key] ?? codeFoldShut;
    final opening = codeFoldOpening(fold, was, how);
    if (opening == null) return;
    setState(() {
      _foldsOpen = {..._foldsOpen, fold.key: opening.open};
      _growingFrom = {fold.key: was};
    });
    unawaited(_foldIn.forward(from: 0));
  }

  /// The cursor came onto a line of the shown file: its blame at the commit
  /// is read, once (S440).
  void _cursorMoved() {
    final shown = _shown;
    if (shown == null ||
        _cursor.at == null ||
        _blame?.at == shown ||
        _blameReading == shown) {
      return;
    }
    _blameReading = shown;
    unawaited(
      ref
          .read(backendProvider)
          .reviewBlame(widget.review.page, shown.path, commit: shown.commit)
          .then(
            (blame) {
              if (!mounted || _blameReading != shown) return;
              _blameReading = null;
              if (blame != null) {
                setState(() => _blame = (at: shown, blame: blame));
              }
            },
            onError: (Object _) {
              if (_blameReading == shown) _blameReading = null;
            },
          ),
    );
  }

  /// The commit [shown] is of, as the review lists it.
  ReviewCommit? _commitOf(HistoryFileKey shown) => widget.review.commits
      .where((commit) => commit.key == shown.commit)
      .firstOrNull;

  /// The blame [row], the cursor's line, ends with, as the review's code's
  /// does (round 4's *Blame on the cursor's line*): the commit that wrote
  /// it, as its file's blame at the open commit names it, its card's button
  /// opening that one in place where History lists it. None for a removed
  /// line, which the commit doesn't hold, nor before the blame is read.
  CodeCursorEnd? _blameOf(CodeLine row, TextScaler scaler) {
    final number = row.line.newLine;
    final kept = _blame;
    final shown = _shown;
    if (number == null || kept == null || kept.at != shown || shown == null) {
      return null;
    }
    final blamed = kept.blame.on(number);
    if (blamed == null) return null;
    final folder = _commitOf(shown)?.folderKey;
    final listed = blamed.uncommitted
        ? null
        : widget.review.commits
              .where(
                (commit) =>
                    commit.sha == blamed.sha && commit.folderKey == folder,
              )
              .firstOrNull;
    final (:room, :lead) = CodeBlameEnd.roomOf(
      blamed,
      ref.read(clockProvider).now(),
      scaler,
    );
    return (
      end: CodeBlameEnd(
        commit: blamed,
        onHistory: switch (listed) {
          final listed? => () => widget.onOpen(listed.id),
          null => null,
        },
      ),
      room: room,
      lead: lead,
    );
  }

  /// What the language's server says of [name], on [row]'s line of the
  /// shown file at the commit's end it's at (S440).
  Future<String?> _hoverOf(CodeLine row, CodeToken name) {
    final shown = _shown;
    final side = sideOf(row.line);
    final number = numberAt(row.line, side);
    if (shown == null || number == null) return Future.value();
    return ref
        .read(backendProvider)
        .reviewHover(
          widget.review.page,
          // By its path at the commit, the server reading it at the
          // parent by the path it was renamed from (S440).
          row.file.path,
          side,
          number,
          name.start,
          commit: shown.commit,
        );
  }

  /// A note begun on [lines] of the shown file: at the commit, or at its
  /// first parent for its removed lines.
  void _note(CodeLines lines, ReviewCommitDiff? diff) {
    final shown = _shown;
    final commit = shown == null ? null : _commitOf(shown);
    if (commit == null) return;
    final at = lines.side == CodeSide.base
        ? diff?.parent ?? commit.parents.firstOrNull
        : commit.sha;
    if (at == null) return;
    _focus.requestFocus();
    widget.onNote?.call(lines, at);
  }

  /// How many lines a page of the code holds, as Page Down moves the
  /// cursor.
  int get _pageLines => !_scroll.hasClients
      ? 1
      : math.max(
          1,
          (_scroll.position.viewportDimension / codeLineHeight).floor(),
        );

  /// Lays the code's rows out: each file of [commit], as [diff] lists
  /// them, its row ([CodeAside]); under the open one's its rows, as [shown]
  /// reads them, or at their count before; under the one folding back its
  /// rows as they stood, as [folding] read them, each with its box's foot.
  /// While [_opening] goes, the open file's grow from under its row and the
  /// other's fold back up into theirs (A296); while [_foldIn] goes, the
  /// open file's fold opening grows. A file that moves moves only its rows
  /// that stand in History's view, between its box's top and foot, which
  /// stand through the whole motion: those of the file folding back as it
  /// begins, those of the one growing open as it comes to rest
  /// ([_foldingMoves], [_openingMoves]; the coordinator's ruling on A296,
  /// round 4). A fold's lines move as the code's own do ([codeRowsOf]'s
  /// `inView`; A163). The rest stand once the rows come to rest. Laid out
  /// again only once what they're made of changes, never for a frame of a
  /// motion. With no file open nor folding, none: History's rows stand in
  /// one list.
  void _layOut(
    ReviewCommit? commit,
    ReviewCommitDiff? diff, {
    required HistoryFileRead? shown,
    required HistoryFileRead? folding,
  }) {
    final open = _shown, before = _folding;
    final files = diff?.files ?? const <ReviewFile>[];
    final opening = _opening.isAnimating;
    final moves = opening || _foldIn.isAnimating;
    final inView = _linesInView;
    final growing = _foldIn.isAnimating
        ? (from: _growingFrom, growth: _foldInCurved as Animation<double>)
        : null;
    // A file's lines read for it alone stand at their count on their way,
    // as the review's do.
    ReviewFile fileOf(ReviewFile listed, HistoryFileRead? read) =>
        read?.file ?? (_linesToCome(listed) ? _comingOf(listed) : listed);
    List<CodeThreadAt> threadsOf(ReviewFile file) => commit == null
        ? const []
        : widget.threadsOf?.call(commit, file) ?? const [];
    final opened = [
      for (final listed in files)
        if (listed.path == open?.path) fileOf(listed, shown),
    ].firstOrNull;
    final closing = [
      for (final listed in files)
        if (listed.path == before?.path) fileOf(listed, folding),
    ].firstOrNull;
    final laidFor = (
      files,
      opened,
      shown,
      closing,
      folding,
      _foldsOpen,
      _foldingFolds,
      moves,
      moves ? inView : null,
      opening ? _openingMoves : null,
      _foldingMoves,
      growing == null ? null : _growingFrom,
      [
        for (final file in [?opened, ?closing])
          for (final thread in threadsOf(file))
            '${thread.note} ${thread.lines} ${identityHashCode(thread.growth)}',
      ].join(','),
    );
    if (laidFor == _laidFor) return;
    _laidFor = laidFor;
    if (opened == null && closing == null) return _layout.lay(const []);
    // [file]'s rows under its own: its box's top, its lines, and its box's
    // foot; of its lines, those [moves] names while it grows open or folds
    // back.
    List<CodeRow> linesOf(
      ReviewFile file,
      HistoryFileRead? read,
      Map<String, CodeFoldOpened> opened, {
      CodeGrowing? growing,
      _Moving? moves,
    }) {
      final lines = codeRowsOf(
        [ReviewSection(file, file.changes)],
        heads: false,
        boxes: false,
        // A folded file's lines once read, as its fold opened.
        unfolded: {foldedKeyOf(file)},
        textOf: (_, side) => side == CodeSide.base ? read?.base : read?.head,
        opened: opened,
        growing: growing,
        threads: threadsOf(file),
        inView: inView,
      );
      return [
        CodeAside(
          file,
          ('top', file.path),
          height: moves?.top ?? _boxTop,
          within: true,
        ),
        if (moves == null)
          ...lines
        else
          ...lines.sublist(
            math.min(moves.from, lines.length),
            math.min(moves.to, lines.length),
          ),
        CodeAside(file, ('foot', file.path), height: _boxFoot, within: true),
      ];
    }

    // As they stand at rest, with [moving], as they move.
    List<CodeRow> rowsOf({required bool moving}) => [
      for (final listed in files) ...[
        CodeAside(
          listed,
          ('file', listed.path),
          height: _fileRowHeight,
          growth: !moving
              ? null
              : listed.path == opened?.path
              ? _openingCurved
              : listed.path == closing?.path
              ? _foldingBack
              : null,
        ),
        if (opened != null && listed.path == opened.path)
          ...linesOf(
            opened,
            shown,
            _foldsOpen,
            growing: moving ? growing : null,
            moves: moving && opening ? _openingMoves : null,
          ),
        if (moving && closing != null && listed.path == closing.path)
          ...linesOf(closing, folding, _foldingFolds, moves: _foldingMoves),
      ],
    ];
    final settled = rowsOf(moving: false);
    if (moves) {
      _layout.lay(rowsOf(moving: true), settled: settled);
    } else {
      _layout.lay(settled);
    }
    // The row that stands where it stood as the rows of the file folding
    // back go from above it: laid out there by the code's list, which
    // places it exactly, whatever it had the rows around it at.
    if (_keeps case (:final row, :final at)) {
      _keeps = null;
      if (_layout.indexOf(row) case final index? when _list.isAttached) {
        unawaited(_list.jumpToIndex(index, offset: at));
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final review = widget.review;
    final page = review.page;
    // A commit of today says its time until midnight, then its day
    // (lineTimeLabelChanges), its year from New Year's Day.
    final now = useTime(
      ref.watch(clockProvider),
      (now) => DateTime(now.year, now.month, now.day + 1),
    );
    final open = widget.open ?? newestCommitOf(review);
    // What it is now: what isn't committed stays open through each edit.
    final opened = open == null ? null : review.commitOf(open);
    // What the open commit alone changed, read once it opens; its reading
    // failed says so, and reads it again (loading.md).
    final diffKey = opened == null ? null : (page, opened.key, null);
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
    final shown = opened == null || _shown?.commit != opened.key
        ? null
        : _shown;
    final shownFile = shown == null
        ? null
        : diff?.files.where((file) => file.path == shown.path).firstOrNull;
    final shownKey = shown == null ? null : (page, shown.commit, shown.path);
    final reading = shownKey == null
        ? null
        : ref.watch(historyFileProvider(shownKey));
    final read = reading?.value;
    // Its lines came: they fade in where its still bars stood, once those
    // showed; else they stand at once.
    if (read == null &&
        _coming == null &&
        shownFile != null &&
        _linesToCome(shownFile)) {
      // A file's lines read for it alone on their way: their still bars
      // show once they've been a while.
      _coming = Timer(onItsWayAfter, () {
        if (mounted) _comingShown.value = true;
      });
    }
    if (read != null && !identical(read, _came)) {
      _came = read;
      _coming?.cancel();
      if (_comingShown.value) {
        _comingShown.value = false;
        _rise.forward(from: 0);
      }
    }
    final code = shownKey == null
        ? null
        : ref.watch(historyFileCodeProvider(shownKey)).value;
    // The file folding back, as it was read, its colours with it.
    final folding = opened == null || _folding?.commit != opened.key
        ? null
        : _folding;
    final foldingKey = folding == null
        ? null
        : (page, folding.commit, folding.path);
    final foldingRead = foldingKey == null
        ? null
        : ref.watch(historyFileProvider(foldingKey)).value;
    final foldingCode = foldingKey == null
        ? null
        : ref.watch(historyFileCodeProvider(foldingKey)).value;
    _layOut(opened, diff, shown: read, folding: foldingRead);
    // Why the shown file's lines on their way couldn't be read, its first
    // row says, Again reading them again.
    final failed = switch (reading) {
      AsyncValue(:final error?, isLoading: false) when shownKey != null =>
        ViewFailed.of(
          "Couldn't read its code",
          error,
          again: () => ref.invalidate(historyFileProvider(shownKey)),
        ),
      _ => null,
    };
    final shownPath = (read?.file ?? shownFile)?.path;
    final foldingPath = folding?.path;
    final language = shownPath == null && foldingPath == null
        ? CodeLanguage.none
        : CodeLanguage(
            code: {?shownPath: ?code, ?foldingPath: ?foldingCode},
            grammar: {
              ?shownPath: ?read?.grammar,
              ?foldingPath: ?foldingRead?.grammar,
            },
          );

    const look = HistoryLook.page;
    final palette = Palette.of(context);
    // The code's ground, its gutter's and its kept scopes', and so of
    // History's rows that scroll with them in its one view, its file's
    // pinned row's too: the surface's gray, given the window and on the
    // phone alike (code-ground/p1 A).
    final ground = palette.surface;
    final standings = HistoryStandings(review);
    // History's rows before its open commit, those of the open commit, and
    // those after it.
    final before = <Widget>[const _Legend(key: ValueKey('legend'))];
    final after = <Widget>[];
    Widget? head;
    Widget? more;
    final files = <({String path, Widget row})>[];
    var past = false;
    for (final (:folder, :key, base: _) in historyFoldersOf(review)) {
      final entries = historyLineOf(review, key);
      if (entries.isEmpty) continue;
      final rows = past ? after : before;
      if (folder != null) rows.add(widget.folderHeadOf(folder));
      for (final (at, entry) in entries.indexed) {
        final first = at == 0;
        final last = at == entries.length - 1;
        final rows = past ? after : before;
        switch (entry) {
          case HistoryCommit(:final commit):
            final isOpen = identical(commit, opened);
            final standing = standings.of(commit);
            final stays = commit.id;
            final row = AsksLenses(
              key: ValueKey(('history', stays)),
              page: page,
              commits: [if (isOpen) commit],
              child: _PageCommit(
                commit: commit,
                standing: standing,
                changes: standings.countedOf(commit),
                now: now,
                first: first,
                last: last,
                opened: isOpen,
                files: isOpen ? diff?.files : null,
                page: page,
                whole: isOpen && !_hasMore(commit),
                onTap: () => widget.onOpen(stays),
              ),
            );
            if (!isOpen) {
              rows.add(row);
              break;
            }
            past = true;
            head = row;
            if (_hasMore(commit)) {
              more = _CommitMore(
                key: ValueKey(('more', stays)),
                commit: commit,
                standing: standing,
                last: last,
                onReview: widget.onReview,
              );
            }
            files.addAll(
              _fileRowsOf(
                commit,
                diff,
                diffWait,
                shown: shown,
                onGoTo: widget.onGoTo,
              ),
            );
          case HistoryPush(:final push, :final replaced):
            rows.add(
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
            rows.add(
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
            rows.add(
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
    final last = opened != null && _lastOnItsLine(review, opened);
    final rowOf = {for (final file in files) file.path: file.row};
    // The open commit's files stand in the code, its rows, once one opens
    // or folds back (A296); before, History's rows stand in one list.
    final inCode = _layout.rows.isNotEmpty;
    List<Widget> around(Widget rows) {
      if (!inCode) {
        // One list, whose rows open and fold in place as a commit opens
        // (motion.md, *Lists*).
        return [
          SliverPadding(
            padding: _historyPadding,
            sliver: GlideList(
              children: [
                ...before,
                ?head,
                ?more,
                for (final file in files)
                  _UnderCommit(key: file.row.key, last: last, child: file.row),
                ...after,
              ],
            ),
          ),
        ];
      }
      // The commit's header stands over its files and their lines as they
      // scroll under it (page 72's #commits-c), the open file's row under
      // it ([_PinnedRow]).
      return [
        SliverPadding(
          padding: _historyPadding,
          sliver: SliverMainAxisGroup(
            slivers: [
              GlideList(children: before),
              SliverMainAxisGroup(
                slivers: [
                  if (head case final head?)
                    _Stuck(
                      child: ColoredBox(
                        color: ground,
                        child: LaidOut(
                          onLaidOut: (size) => _headTall.value = size.height,
                          child: head,
                        ),
                      ),
                    ),
                  GlideList(children: [?more]),
                  DecoratedSliver(
                    decoration: _LineBeside(
                      x: look.lineX,
                      color: last ? null : historyLineInk(palette),
                    ),
                    sliver: SliverPadding(
                      padding: EdgeInsets.only(left: _underCommit),
                      sliver: _FileBoxes(
                        layout: _layout,
                        ground: ground,
                        edge: palette.line,
                        onAt: (at) => _rowsAt.value = at,
                        sliver: rows,
                      ),
                    ),
                  ),
                ],
              ),
              GlideList(children: after),
            ],
          ),
        ),
      ];
    }

    // A commit's file's row in the code; the open one's place there empty,
    // its row drawn over it, pinned once it scrolls under the header
    // ([_PinnedRow]); its box's room, none.
    Widget asideOf(CodeAside aside) => switch (aside.key) {
      ('file', final String path) when path != shown?.path =>
        rowOf[path] ?? const SizedBox.shrink(),
      _ => const SizedBox.shrink(),
    };
    final pinnable = switch (shown) {
      final shown? when inCode => rowOf[shown.path],
      _ => null,
    };
    final indent = EdgeInsets.only(
      left: _historyPadding.left + _underCommit,
      right: _historyPadding.right,
    );
    final ofCommit = shownFile == null || opened == null
        ? const <({String note, CodeLines lines})>[]
        : widget.notesOf?.call(opened, read?.file ?? shownFile) ??
              const <({String note, CodeLines lines})>[];
    final Widget view = widget.phone
        // The phone's code, as the review's is there: a long press on a
        // line starts a note, a tap on its ringed lines opens their thread
        // (review.md, *The phone*).
        ? ReviewPhoneCode(
            layout: _layout,
            scroll: _scroll,
            list: _list,
            wraps: ref.watch(codeWrapsProvider),
            language: language,
            marked: const {},
            notes: ofCommit,
            onMark: (_, _) {},
            onNote: (lines) => _note(lines, diff),
            onThread: (note) => widget.onThread?.call(note),
            onOpen: (_) {},
            onFold: _openFold,
            comingOf: (_) => (shown: _comingShown, failed: failed),
            riseOf: (_) => _rise.isAnimating ? _riseCurved : null,
            across: _across,
            indent: indent,
            asideOf: asideOf,
            around: around,
          )
        : Focus(
            focusNode: _focus,
            onKeyEvent: (_, event) =>
                _focus.hasPrimaryFocus && _keyed(event, diff)
                ? KeyEventResult.handled
                : KeyEventResult.ignored,
            child: ReviewCode(
              layout: _layout,
              ground: ground,
              wraps: ref.watch(codeWrapsProvider),
              popups: _popups,
              language: language,
              scroll: _scroll,
              list: _list,
              metrics: CodeMetrics.boxed,
              indent: indent,
              around: around,
              asideOf: asideOf,
              marked: const {},
              cursor: _cursor,
              focus: _focus,
              cursorEndOf: _blameOf,
              onCursor: _focus.requestFocus,
              hoverOf: _hoverOf,
              comingOf: (_) => (shown: _comingShown, failed: failed),
              riseOf: (_) => _rise.isAnimating ? _riseCurved : null,
              threadOf: widget.threadOf,
              onFold: _openFold,
              onMark: (_, _) {},
              onNote: (lines) => _note(lines, diff),
              onStand: (_) {},
              onOpen: (_) {},
              onLine: (_) => _focus.requestFocus(),
            ),
          );
    return Semantics(
      container: true,
      label: 'History',
      child: ColoredBox(
        color: ground,
        child: Stack(
          children: [
            Positioned.fill(child: view),
            if (pinnable != null)
              Positioned.fill(
                child: _PinnedRow(
                  scroll: _scroll,
                  moved: Listenable.merge([
                    _layout,
                    _layout.moved,
                    _rowsAt,
                    _headTall,
                  ]),
                  place: _openPlace,
                  top: () => _headTall.value,
                  indent: indent,
                  height: _fileRowHeight,
                  line: palette.line,
                  child: ColoredBox(color: ground, child: pinnable),
                ),
              ),
          ],
        ),
      ),
    );
  }

  /// The code's keys, from it: the arrows, Home, End and the page keys move
  /// the cursor, Shift selecting, Ctrl C copies, Alt Z wraps, and c notes
  /// the cursor's lines, as the review's code's do (A155). Whether [event]
  /// was theirs.
  bool _keyed(KeyEvent event, ReviewCommitDiff? diff) {
    if (_cursor.keyed(event, _layout, page: _pageLines)) return true;
    if (codeWrapKey(ref, event)) return true;
    if (event is KeyDownEvent &&
        Keys.note.accepts(event, HardwareKeyboard.instance)) {
      final lines = _cursor.linesIn(_layout);
      if (lines != null) _note(lines, diff);
      return lines != null;
    }
    return false;
  }

  /// Whether [commit] holds more than its header says: its message's body,
  /// or its lens to review.
  static bool _hasMore(ReviewCommit commit) =>
      _bodyOf(commit).isNotEmpty || (commit.changes?.isNotEmpty ?? true);

  /// The rows of [commit]'s files, by their paths, each its row; the line
  /// that says they're read meanwhile, once they've been a while, or why
  /// they couldn't be, under the files the review knows it by.
  List<({String path, Widget row})> _fileRowsOf(
    ReviewCommit commit,
    ReviewCommitDiff? diff,
    ViewWait? wait, {
    required HistoryFileKey? shown,
    required void Function(ReviewCommit commit, String path) onGoTo,
  }) {
    final review = widget.review;
    final paths = diff == null
        ? commit.files
        : [for (final file in diff.files) file.path];
    final byPath = {
      for (final file in diff?.files ?? const <ReviewFile>[]) file.path: file,
    };
    final names = shortPathsOf(paths, least: widget.phone ? 1 : 2);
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

    return [
      if (wait case final wait?)
        (
          path: '',
          row: _ReadingFiles(key: ValueKey(('reading', commit.id)), wait: wait),
        ),
      for (final path in paths)
        (
          path: path,
          row: _CommitFileRow(
            key: ValueKey(('file', commit.id, path)),
            path: path,
            name: names[path] ?? path,
            lines: byPath[path]?.lines,
            mark: markOf(path),
            open: shown?.path == path,
            onTap: byPath.containsKey(path)
                ? () => _toggle((commit: commit.key, path: path))
                : null,
            // Go to it in this review on the open file's row alone.
            onGoTo:
                shown?.path != path || goToLinesOf(review, commit, path) == null
                ? null
                : () => onGoTo(commit, path),
          ),
        ),
    ];
  }
}

/// Whether [file]'s lines come read for it alone, as a folded one's, or
/// one too long to show (S200): its commit's diff holds none of them.
bool _linesToCome(ReviewFile file) =>
    !file.binary &&
    file.changes.isNotEmpty &&
    file.changes.every((change) => change.lines.isEmpty);

/// [file], whose lines are on their way, as the code stands such a file's
/// rows at their count.
ReviewFile _comingOf(ReviewFile file) => ReviewFile(
  path: file.path,
  changes: file.changes,
  status: file.status,
  from: file.from,
  generated: file.generated,
  folded: false,
  folderKey: file.folderKey,
  folderPath: file.folderPath,
  uncommitted: file.uncommitted,
  oldBlob: file.oldBlob,
  newBlob: file.newBlob,
  linesIn: false,
);

/// Whether [commit] stands last on its folder's line in [review]'s
/// History, where its line stops at its mark.
bool _lastOnItsLine(Review review, ReviewCommit commit) {
  final entries = historyLineOf(review, commit.folderKey);
  return switch (entries.lastOrNull) {
    HistoryCommit(commit: final last) => identical(last, commit),
    _ => false,
  };
}

/// The ink History's line takes (`.tl::before`).
Color historyLineInk(Palette palette) =>
    palette.ink4.withValues(alpha: palette.ink4.a * .55);

/// [child], under its commit's row, in from History's line where its
/// subject starts, the line running on past it but for the [last] of its
/// line.
class _UnderCommit extends StatelessWidget {
  const _UnderCommit({super.key, required this.last, required this.child});

  final bool last;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    final palette = Palette.of(context);
    return CustomPaint(
      painter: last
          ? null
          : LineThrough(
              x: HistoryLook.page.lineX,
              width: 2,
              color: historyLineInk(palette),
            ),
      child: Padding(
        padding: EdgeInsets.only(left: _underCommit),
        child: child,
      ),
    );
  }
}

/// The line that says the open commit's files are on their way, once they
/// have been a while, or why they couldn't be read, the line reading them
/// again (loading.md).
class _ReadingFiles extends HookWidget {
  const _ReadingFiles({super.key, required this.wait});

  final ViewWait wait;

  @override
  Widget build(BuildContext context) {
    final long = useOnItsWay(wait is ViewReading ? true : null) != null;
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 4),
      child: switch (wait) {
        final ViewFailed failed => OnItsWayLine.failed(failed),
        _ when long => const OnItsWayLine(what: 'Reading its files'),
        _ => const SizedBox(height: 0),
      },
    );
  }
}

/// A file of the open commit (page 72's `.hf`): how its changes stand in
/// the review, its chevron, its mark, its [name], its folder with it, and
/// the [lines] it adds and takes; on the raised ground, its foot square to
/// the lines under it, while [open], with Go to it in this review
/// ([onGoTo]). A click opens its lines under it, or folds them ([onTap]);
/// none before the commit's diff is read.
class _CommitFileRow extends HookWidget {
  const _CommitFileRow({
    super.key,
    required this.path,
    required this.name,
    required this.lines,
    required this.mark,
    required this.open,
    required this.onTap,
    required this.onGoTo,
  });

  final String path;
  final String name;
  final ({int added, int removed})? lines;
  final HistoryMarkKind mark;
  final bool open;
  final VoidCallback? onTap;
  final VoidCallback? onGoTo;

  @override
  Widget build(BuildContext context) {
    final palette = Palette.of(context);
    final hovered = useState(false);
    final onTap = this.onTap;
    final count = TextStyle(
      fontFamily: Fonts.mono,
      fontSize: 11.5,
      fontWeight: FontWeight.w500,
      color: palette.ink3,
    );
    final file = path.split('/').last;
    final row = Row(
      spacing: 8,
      children: [
        HistoryMark(kind: mark, size: 6),
        Glyph(
          open ? Glyphs.chevronDown : Glyphs.chevronRight,
          size: 12,
          color: palette.ink3,
        ),
        // Its mark, Seti's (review.md, *File icons*).
        FileMark(path: path),
        Expanded(
          child: Text(
            name,
            maxLines: 1,
            softWrap: false,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(
              fontFamily: Fonts.mono,
              fontSize: 12,
              color: open ? palette.ink : palette.ink2,
            ),
          ),
        ),
        if (lines case (
          :final added,
          :final removed,
        ) when added > 0 || removed > 0)
          ChangedLines(added: added, removed: removed, style: count),
      ],
    );
    final tapped = onTap == null
        ? row
        // Its own node, wherever its row stands: among History's rows or
        // the code's.
        : Tip(
            tip: open ? 'Fold $file' : 'Open $file',
            child: Semantics(
              container: true,
              child: ListButton(
                hovered: hovered,
                label: path,
                expanded: open,
                onTap: onTap,
                child: row,
              ),
            ),
          );
    return StateFade(
      on: onTap != null && hovered.value && !open,
      builder: (context, t, child) => Container(
        height: _fileRowHeight,
        padding: const EdgeInsets.only(left: 10, right: 6),
        decoration: BoxDecoration(
          color: open
              ? palette.surface
              : palette.hover.withValues(alpha: palette.hover.a * t),
          // A control's corners, as tall as it is; open, its foot square
          // on its lines' box.
          borderRadius: open
              ? BorderRadius.vertical(
                  top: Radius.circular(Radii.control(_fileRowHeight)),
                )
              : BorderRadius.circular(Radii.control(_fileRowHeight)),
        ),
        child: child,
      ),
      child: Row(
        spacing: 4,
        children: [
          Expanded(child: tapped),
          if (open && onGoTo != null)
            // Its own node too, beside the row's.
            Semantics(
              container: true,
              child: IconButtonGhost(
                glyph: Glyphs.review,
                label: 'Go to it in this review',
                onPressed: onGoTo,
              ),
            ),
        ],
      ),
    );
  }
}

/// What the open commit says under its header (page 72's `.hc`): its
/// message's body, muted, and Review its changes, its lens ([onReview]),
/// with how many of its changes are left as it [standing]s, while it has
/// changes, or before its lens is read (S224); on the header's ground,
/// its foot round.
class _CommitMore extends StatelessWidget {
  const _CommitMore({
    super.key,
    required this.commit,
    required this.standing,
    required this.last,
    required this.onReview,
  });

  final ReviewCommit commit;
  final ({HistoryMarkKind mark, int? left}) standing;
  final bool last;
  final ValueChanged<String> onReview;

  @override
  Widget build(BuildContext context) {
    final palette = Palette.of(context);
    final body = _bodyOf(commit);
    final (:mark, :left) = standing;
    return HistoryRow(
      // Close under the header, on its ground (page 72's `.hc`).
      look: _underHead,
      mark: null,
      first: false,
      last: last,
      label: '${commit.short} message',
      ground: palette.surface,
      radius: const BorderRadius.vertical(bottom: Radius.circular(Radii.card)),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        spacing: 10,
        children: [
          if (body.isNotEmpty)
            Text(
              body,
              style: TextStyle(
                fontSize: FontSizes.s,
                height: 1.45,
                color: palette.ink3,
              ),
            ),
          if (commit.changes?.isNotEmpty ?? true)
            Button(
              label: mark == HistoryMarkKind.left && left != null
                  ? 'Review its changes · $left'
                  : 'Review its changes',
              small: true,
              onPressed: () => onReview(commit.id),
            ),
        ],
      ),
    );
  }
}

/// The look of what stands under the open commit's header, on its ground:
/// the page's, close under it.
const _underHead = HistoryLook(
  lead: 22,
  markTop: 3,
  padding: EdgeInsets.fromLTRB(8, 0, 16, 12),
  gap: 8,
);

/// What [commit]'s message says past its subject; none for what isn't
/// committed, or a message of one line.
String _bodyOf(ReviewCommit commit) {
  if (commit.uncommitted) return '';
  final whole = (commit.message ?? commit.subject).trimRight();
  final cut = whole.indexOf('\n');
  return cut < 0 ? '' : whole.substring(cut).trim();
}

/// [child], the open commit's header, which History keeps at the top of
/// its view as its files and their lines scroll on under it, as long as
/// they show (page 72's `.stk`).
class _Stuck extends StatelessWidget {
  const _Stuck({required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) => PinnedHeaderSliver(child: child);
}

/// History's line run on past its open commit beside its file's lines,
/// at [x] across, in [color]; none for none, as past its line's last.
class _LineBeside extends Decoration {
  const _LineBeside({required this.x, required this.color});

  final double x;
  final Color? color;

  @override
  BoxPainter createBoxPainter([VoidCallback? onChanged]) =>
      _LineBesidePainter(this);

  @override
  bool operator ==(Object other) =>
      other is _LineBeside && other.x == x && other.color == color;

  @override
  int get hashCode => Object.hash(x, color);
}

class _LineBesidePainter extends BoxPainter {
  _LineBesidePainter(this._line);

  final _LineBeside _line;

  @override
  void paint(Canvas canvas, Offset offset, ImageConfiguration configuration) {
    final color = _line.color;
    final size = configuration.size;
    if (color == null || size == null) return;
    canvas.drawRect(
      Rect.fromLTWH(offset.dx + _line.x - 1, offset.dy, 2, size.height),
      Paint()..color = color,
    );
  }
}

/// [sliver], the code's rows, each file's open or folding lines in their
/// box under its row (page 72's `.hcode`): on the code's [ground], its
/// sides and its foot an [edge] over the lines' own grounds, its foot's
/// corners round, its top open to the row over it; as tall as its lines
/// stand open, from under its row to its foot's room ([CodeAside]). It
/// tells [onAt] where the rows start down History's scroll.
class _FileBoxes extends SingleChildRenderObjectWidget {
  const _FileBoxes({
    required this.layout,
    required this.ground,
    required this.edge,
    required this.onAt,
    required Widget sliver,
  }) : super(child: sliver);

  final CodeLayout layout;
  final Color ground;
  final Color edge;
  final ValueChanged<double> onAt;

  @override
  _RenderFileBoxes createRenderObject(BuildContext context) =>
      _RenderFileBoxes(layout, ground, edge, onAt);

  @override
  void updateRenderObject(BuildContext context, _RenderFileBoxes boxes) => boxes
    ..codeLayout = layout
    ..ground = ground
    ..edge = edge
    ..onAt = onAt;
}

class _RenderFileBoxes extends RenderProxySliver {
  _RenderFileBoxes(this._layout, this._ground, this._edge, this.onAt);

  ValueChanged<double> onAt;

  CodeLayout _layout;
  set codeLayout(CodeLayout value) {
    if (identical(value, _layout)) return;
    if (attached) {
      _layout.moved.removeListener(markNeedsPaint);
      value.moved.addListener(markNeedsPaint);
    }
    _layout = value;
    markNeedsPaint();
  }

  Color _ground;
  set ground(Color value) {
    if (value == _ground) return;
    _ground = value;
    markNeedsPaint();
  }

  Color _edge;
  set edge(Color value) {
    if (value == _edge) return;
    _edge = value;
    markNeedsPaint();
  }

  @override
  void attach(PipelineOwner owner) {
    super.attach(owner);
    _layout.moved.addListener(markNeedsPaint);
  }

  @override
  void detach() {
    _layout.moved.removeListener(markNeedsPaint);
    super.detach();
  }

  @override
  void performLayout() {
    super.performLayout();
    onAt(constraints.precedingScrollExtent);
  }

  /// Each file's box among the rows, from under its row to its foot, down
  /// them, as tall as its lines stand now; none for a file whose lines
  /// don't show.
  Iterable<({double top, double bottom})> get _boxes sync* {
    final rows = _layout.rows;
    double? top;
    for (var at = 0; at < rows.length; at++) {
      if (rows[at] case CodeAside(:final within, :final key)) {
        if (!within) {
          top = _layout.offsetOf(at) + _layout.heightAt(at);
        } else if (key case ('foot', _) when top != null) {
          final bottom = _layout.offsetOf(at) + _layout.heightAt(at);
          if (bottom - top >= 1) yield (top: top, bottom: bottom);
          top = null;
        }
      }
    }
  }

  @override
  void paint(PaintingContext context, Offset offset) {
    final geometry = this.geometry;
    if (geometry == null || !geometry.visible) return;
    final boxes = [
      for (final (:top, :bottom) in _boxes)
        Rect.fromLTRB(
          offset.dx,
          offset.dy + top - constraints.scrollOffset,
          offset.dx + constraints.crossAxisExtent,
          offset.dy + bottom - constraints.scrollOffset,
        ).deflate(.5),
    ];
    const radius = Radius.circular(Radii.card);
    for (final rect in boxes) {
      context.canvas.drawRRect(
        RRect.fromRectAndCorners(rect, bottomLeft: radius, bottomRight: radius),
        Paint()..color = _ground,
      );
    }
    super.paint(context, offset);
    final edge = Paint()
      ..color = _edge
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1;
    for (final rect in boxes) {
      final corner = math.min(radius.y, rect.height);
      context.canvas.drawPath(
        Path()
          ..moveTo(rect.left, rect.top)
          ..lineTo(rect.left, rect.bottom - corner)
          ..arcToPoint(
            Offset(rect.left + radius.x, rect.bottom),
            radius: Radius.circular(corner),
            clockwise: false,
          )
          ..lineTo(rect.right - radius.x, rect.bottom)
          ..arcToPoint(
            Offset(rect.right, rect.bottom - corner),
            radius: Radius.circular(corner),
            clockwise: false,
          )
          ..lineTo(rect.right, rect.top),
        edge,
      );
    }
  }
}

/// [child], the open file's row, drawn over its own place in the code,
/// which stands empty, so that it stands at the top of its lines' box
/// under the commit's header once that place has scrolled up under the
/// header's foot, [top] down from History's view, pushed up under it by
/// its box's foot as that comes up (page 72's #commits-c): in from the
/// view's sides by [indent], [height] tall, with its foot's line under
/// it while it's pinned, as the code's own kept scopes stand (page 72's
/// `.stk`; scroll.md, *A line where something goes under*).
/// Where it stands follows [scroll] and the code's rows as they [moved],
/// where [place] says its own place and its box's foot stand.
class _PinnedRow extends SingleChildRenderObjectWidget {
  const _PinnedRow({
    required this.scroll,
    required this.moved,
    required this.place,
    required this.top,
    required this.indent,
    required this.height,
    required this.line,
    required super.child,
  });

  final ScrollController scroll;
  final Listenable moved;
  final ({double row, double end})? Function() place;
  final double Function() top;
  final EdgeInsets indent;
  final double height;
  final Color line;

  @override
  _RenderPinnedRow createRenderObject(BuildContext context) =>
      _RenderPinnedRow(this);

  @override
  void updateRenderObject(BuildContext context, _RenderPinnedRow pinned) =>
      pinned.of = this;
}

class _RenderPinnedRow extends RenderShiftedBox {
  _RenderPinnedRow(this._of) : super(null);

  _PinnedRow _of;
  set of(_PinnedRow value) {
    if (identical(value, _of)) return;
    if (attached) {
      _listenable.removeListener(markNeedsPaint);
      _listenable = Listenable.merge([value.scroll, value.moved]);
      _listenable.addListener(markNeedsPaint);
    }
    _of = value;
    markNeedsLayout();
  }

  late Listenable _listenable = Listenable.merge([_of.scroll, _of.moved]);

  /// The view's part under the commit's header, where it shows; none
  /// while its place isn't among the code's rows.
  Rect? _shows;

  /// Whether it stands pinned, its line under it.
  bool _pinned = false;

  @override
  void attach(PipelineOwner owner) {
    super.attach(owner);
    _listenable.addListener(markNeedsPaint);
  }

  @override
  void detach() {
    _listenable.removeListener(markNeedsPaint);
    super.detach();
  }

  @override
  void performLayout() {
    size = constraints.biggest;
    final width = math.max(0.0, size.width - _of.indent.horizontal);
    child?.layout(BoxConstraints.tightFor(width: width, height: _of.height));
  }

  /// Where it stands now, as the code's rows were laid out this frame:
  /// so worked out as it's drawn, once they all are, never before.
  void _place() {
    final child = this.child;
    if (child == null) return;
    final place = _of.place();
    final top = _of.top();
    final pinned = place != null && place.row < top && place.end > top;
    _pinned = pinned;
    _shows = place == null
        ? null
        : Rect.fromLTRB(0, top, size.width, size.height);
    final y = place == null
        ? top
        : pinned
        ? math.min(top, place.end - _of.height)
        : place.row;
    (child.parentData! as BoxParentData).offset = Offset(_of.indent.left, y);
  }

  @override
  bool hitTestChildren(BoxHitTestResult result, {required Offset position}) {
    final shows = _shows;
    if (shows == null || !shows.contains(position)) return false;
    return super.hitTestChildren(result, position: position);
  }

  @override
  bool hitTestSelf(Offset position) => false;

  final _clip = LayerHandle<ClipRectLayer>();

  @override
  void paint(PaintingContext context, Offset offset) {
    _place();
    final shows = _shows;
    final child = this.child;
    if (shows == null || child == null) {
      _clip.layer = null;
      return;
    }
    _clip.layer = context.pushClipRect(needsCompositing, offset, shows, (
      context,
      offset,
    ) {
      final at = offset + (child.parentData! as BoxParentData).offset;
      context.paintChild(child, at);
      if (!_pinned) return;
      final foot = at.dy + child.size.height;
      context.canvas.drawRect(
        Rect.fromLTWH(at.dx, foot - 1, child.size.width, 1),
        Paint()..color = _of.line,
      );
    }, oldLayer: _clip.layer);
  }

  @override
  void dispose() {
    _clip.layer = null;
    super.dispose();
  }
}
