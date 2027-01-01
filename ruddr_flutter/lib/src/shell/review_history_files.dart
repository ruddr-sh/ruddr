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
/// whole, read before they show, so that their first frame has them (A129);
/// and a Markdown one's [page], none for one that reads as its lines alone.
typedef HistoryFileRead = ({
  ReviewFile file,
  List<String>? base,
  List<String>? head,
  ReviewFileCode grammar,
  PageRead? page,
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
      return (
        file: read,
        base: base,
        head: head,
        grammar: grammar.of(read),
        page: await PagesRead.once(read, base: base, head: head),
      );
    }, retry: (_, _) => null);

/// The code of the file at [key].$3 as commit [key].$2 of review [key].$1
/// changed it, at its first parent and at itself, as its language's
/// server reads it (S410): its lines' colours refined; none for a file of
/// no language, nor while the review's packages wait for your word (S961),
/// asked for again once they're prepared.
final historyFileCodeProvider = FutureProvider.autoDispose
    .family<ReviewFileCode?, (PageId, String, String)>((ref, key) {
      final (page, commit, path) = key;
      if (ref.watch(reviewWaitsProvider(page))) return null;
      ref.watch(reviewPreparedProvider(page));
      return ref.watch(backendProvider).reviewCommitCode(page, commit, path);
    }, retry: (_, _) => null);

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
/// Of a file's rows under its box's top, those that move as it opens or
/// folds back, [from] up to [to], under its box's [top]; those that take
/// the [room] under its row, at most, as tall as they stand at rest, the
/// last one that reaches past it among them, for one that opens near the
/// view's foot.
typedef _Moving = ({int from, int to, double top, double? room});
typedef _Keeps = ({Object row, double at});

/// Where a link goes in a commit's file ([_ReviewHistoryState._goesTo]).
typedef _Linked = ({
  HistoryFileKey file,
  CodeSide side,
  String? anchor,
  KeyedRead<Object> read,
});

/// A file of the open commit folding back into its row as History's one
/// clock goes ([_ReviewHistoryState._opening]): its rows that move, as far
/// open as they stand, [growth], from where they stood as it began to fold
/// back to none, and its folds opened, as they stood.
typedef _Folding = ({
  HistoryFileKey file,
  _Moving? moves,
  Animation<double> growth,
  Map<String, CodeFoldOpened> folds,
});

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
    this.takenOf,
    this.composing = false,
    this.takenKind = ReviewBox.note,
    this.threadsOf,
    this.threadOf,
    this.notesOf,
    this.quotesOf,
    this.onThread,
    this.onLink,
    this.onLinked,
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
  /// commit's sha, or its first parent's for its removed lines; with the
  /// file's text there.
  final void Function(
    CodeLines lines,
    String at,
    List<String>? text, {
    QuotedWords? words,
  })?
  onNote;

  /// The words of a file's page that a note open on a commit's file, or a new
  /// one, is on, which stay marked ([ReviewCode.quotes]).
  final List<PageQuoted> Function(ReviewCommit commit, ReviewFile file)?
  quotesOf;

  /// The lines of [commit]'s open file a new note takes while it's written
  /// there, as the review's code has them ([ReviewCode.taken]): on the
  /// accent's soft ground, and widened by Shift and a click on another line
  /// of their change (A358); none for none.
  final CodeLines? Function(ReviewCommit commit)? takenOf;

  /// Whether a new note's card is open, on lines or none, as the review's
  /// code is told it ([ReviewCode.composing]).
  final bool composing;

  /// The kind of the new note that takes them, whose colour shades them
  /// ([ReviewCode.takenKind]).
  final ReviewBox takenKind;

  /// The threads inline under the lines of [file] of [commit], as it opens
  /// under its row, each under its lines ([CodeThread]); and what each
  /// shows.
  final List<CodeThreadAt> Function(ReviewCommit commit, ReviewFile file)?
  threadsOf;
  final InlineThread Function(CodeThread thread)? threadOf;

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

  /// Begins the read of where a link on a Markdown file's page leads, and shows
  /// a file one leads to that its commit doesn't change, as the review does its
  /// own, while the click still lands (A706).
  final KeyedRead<Object> Function()? onLink;
  final void Function(ReviewLinked to, bool Function() lands)? onLinked;

  @override
  ConsumerState<ReviewHistory> createState() => _ReviewHistoryState();
}

class _ReviewHistoryState extends ConsumerState<ReviewHistory>
    with TickerProviderStateMixin, CodeReads<ReviewHistory> {
  final _scroll = WheelGlideController();

  /// What scrolls the phone's lines sideways while they don't wrap, as the
  /// review's code there ([ReviewPhoneCode.across]).
  final _across = ScrollController();
  late final _layout = CodeLayout(pictures: _pictures);
  late final _popups = CodePopups<Object?>(this);
  final _focus = FocusNode();

  /// The file open under its row, its lines growing open from under it as
  /// [_opening] goes, as far open as [_openingGrowth] has them; and those
  /// open before it, their lines folding back up into their rows meanwhile,
  /// at once (L279; motion.md: motion never delays an action), in the
  /// code's own rows ([CodeAside.growth]). Each moves from where it stood
  /// as the click came, a file still growing open folding back from as far
  /// as it grew, one still folding back growing open again from as far as
  /// it stood (A334).
  HistoryFileKey? _shown;
  List<_Folding> _foldings = const [];

  /// The commit whose files stand in the code's rows, as they were last
  /// laid out: the open one's, folded or open, in every state, History
  /// standing in one way of rows whatever opens (A334); none with none
  /// open.
  ReviewCommit? _inCode;

  /// The open commit's rows under its header, its message and its files,
  /// growing open from under it as [_opening] goes, as another commit's
  /// fold away ([_leaving]); whole for none.
  Animation<double>? _commitGrowth;

  /// The rows of the commits that another opening closed, as they last
  /// stood in History's view, folding away where they stood as [_opening]
  /// goes (motion.md: what leaves folds away in place), each from as far as
  /// it stood.
  var _leaving = const <_Leaving>[];

  /// How tall each of History's rows stands whole, by its key, as last laid
  /// out: what its lists take one they haven't laid out to be, as when it
  /// moves from one to another, and where one that changes as it moves
  /// glides from ([_Resizes]).
  final _heights = <Key, double>{};

  /// The list each of History's rows stood in as last built, by its key:
  /// those that move from one to another come whole and go at once, where
  /// they stand ([GlideList.whole]).
  var _listOf = <Key, Object>{};

  /// The open commit's header, where it stands in History's view.
  final _headKey = GlobalKey();

  /// The rows gliding from a height they had elsewhere to their own, by
  /// their keys, as they last laid out ([_Resizes]).
  final _resizing = <Key, _RenderResizes>{};

  /// Which of the rows under its box's top move as the open file grows
  /// open: those that stand in History's view as it comes to rest
  /// ([_openingInView]), or those it folded back over, opened again; all of
  /// them with no view. A file folding back moves its own
  /// ([_Folding.moves]).
  _Moving? _openingMoves;

  /// A row of the code that stands in History's view, by its id, and where
  /// down the view it stands as the rows of the file folding back go from
  /// above it, until the code's list next lays it out there ([_layOut]).
  _Keeps? _keeps;

  /// How far the open file's lines stand open under its row, and those
  /// before's folded back into their own: all on the code's one clock.
  late final _opening = AnimationController(vsync: this, value: 1)
    ..addStatusListener(_openingMoved);
  late final _openingCurved = Motion.curved(_opening);

  /// How many times the code's clock has started from its start, for each
  /// row gliding as it starts again to glide on from as tall as it stands
  /// ([_Resizes]).
  var _motions = 0;

  /// Starts the code's clock from its start: what moves goes on from where
  /// it stands, each row that glides from as tall as it stands.
  void _startMotion() {
    _motions++;
    unawaited(_opening.forward(from: 0));
  }

  late Animation<double> _openingGrowth = _growing(0, to: 1);

  /// How far open a file's lines stand as the code's clock goes, from
  /// [from] to [to], on the app's curve.
  Animation<double> _growing(double from, {required double to}) =>
      Tween<double>(begin: from, end: to).animate(_openingCurved);

  /// Where History's view stood as a file began to fold back, held at rest
  /// too, the room its rows leave standing under them ([_HeldRoom]; A334).
  final _held = _HeldView();

  /// The open file's folds opened, by their keys; and those growing open
  /// from where they stood, as [_foldIn] goes.
  var _foldsOpen = const <String, CodeFoldOpened>{};
  var _growingFrom = const <String, CodeFoldOpened>{};

  /// How tall the commit's header stands pinned over the code's rows, as
  /// they were last laid out: where the open file's row pins, under the
  /// header (page 72's #commits-c).
  final _headTall = ValueNotifier(0.0);

  late final _foldIn = AnimationController(vsync: this, value: 1)
    ..addStatusListener(_foldMoved);
  late final _foldInCurved = Motion.curved(_foldIn);

  /// What the rows were last laid out from.
  List<Object?>? _laidFor;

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

  /// How tall a file's row stands, as its words grow with the phone's text.
  double _fileRow = _fileRowHeight;

  /// How tall what a file with no lines to show says stands ([NoLines]),
  /// with the room over it.
  double _noLinesTall = 0;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _fileRow = TextSize.box(context, _fileRowHeight);
    _noLinesTall = _boxFoot - _boxTop + NoLines.heightOf(context);
    final motion = Motion.of(context);
    _opening.duration = motion.medium;
    _foldIn.duration = motion.medium;
    _rise.duration = motion.long;
    _popups.pace(motion);
  }

  @override
  void didUpdateWidget(ReviewHistory oldWidget) {
    super.didUpdateWidget(oldWidget);
    // Another commit open: its files stand folded, as its own, as the one
    // open before folds away.
    final open = widget.open ?? newestCommitOf(widget.review);
    final commit = open == null ? null : widget.review.commitOf(open);
    if (_inCode case final was? when was.key != commit?.key) {
      _switchFrom(was);
    }
  }

  /// Another commit opens in place of [was]: [was]'s rows under its header,
  /// its message, its files and their lines, as History's view last drew
  /// them, fold away where they stood ([_Leaving]), and the new one's grow
  /// open from under its header, at once and on the code's one clock, so
  /// that what you clicked moves only as they fold (A334). Those of [was]
  /// above the view go at once, the view keeping what it shows; its file's
  /// state goes ([_close]), and History's view stands held where it stands
  /// ([_HeldView]), as it does as a file folds back.
  ///
  /// Those still folding away as it comes fold on from as far as they
  /// stand, the rows of one that opens again among them, under its rows as
  /// they grow open from its header (motion.md: what leaves folds away in
  /// place; what opens grows from where it was asked). So nothing stands
  /// elsewhere as the click comes, whichever header it was on.
  void _switchFrom(ReviewCommit was) {
    final moving = _opening.isAnimating;
    final leaving = [
      if (moving)
        for (final each in _leaving)
          each.from(_growing(each.growth.value, to: 0)),
      ?_leavingOf(was),
    ];
    if (!moving) _letGo(_leaving);
    _close();
    _leaving = leaving;
    _commitGrowth = _growing(0, to: 1);
    _held.holdNext();
    _startMotion();
  }

  /// [gone]'s pictures go once the frame that drew them last is drawn.
  void _letGo(List<_Leaving> gone) {
    if (gone.isEmpty) return;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      for (final each in gone) {
        each.shot?.dispose();
      }
    });
  }

  /// [commit]'s rows under its header in History's view, as it last drew
  /// them: from its header's foot, or the view's top, to its files' box's
  /// foot, or the view's foot, drawn as they stood, folding away from
  /// whole; standing, as their place in the rows, where they stood down the
  /// view. None while History isn't laid out.
  _Leaving? _leavingOf(ReviewCommit commit) {
    if (!_scroll.hasClients) return null;
    final position = _scroll.position;
    final view = position.context.notificationContext?.findRenderObject();
    if (view is! RenderBox || !view.hasSize) return null;
    // Its rows under the header, down the view.
    final tall = position.viewportDimension;
    final head = _headKey.currentContext;
    final headFoot = head == null
        ? _layout.startsAt - position.pixels
        : (_inViewAt(head) ?? 0) + _headTall.value;
    // As far as they stand open, still growing open as another commit opens.
    final end = switch (_foldAt) {
      (:final top, :final extent) => top + extent - position.pixels,
      null => _layout.startsAt + _layout.extent - position.pixels,
    };
    final top = headFoot.clamp(0.0, tall);
    final bottom = end.clamp(top, tall);
    final origin = Offset(_historyPadding.left, top);
    final shot = bottom - top < 1
        ? null
        : WindowShots.shoot(
            view,
            within: Rect.fromLTRB(
              origin.dx,
              top,
              view.size.width - _historyPadding.right,
              bottom,
            ),
          );
    return _Leaving(
      key: ValueKey(('leaving', commit.id, _leaves++)),
      id: commit.id,
      shot: shot,
      origin: origin,
      height: shot == null ? 0 : bottom - top,
      // Its top where its rows' visible part stood; with none visible, where
      // the rows after them stood, under the view's top, or where its own
      // stood, under the view's foot.
      at: shot != null
          ? top
          : end <= top
          ? end
          : headFoot,
      growth: _growing(1, to: 0),
    );
  }

  /// How many commits' rows have left, which names each.
  var _leaves = 0;

  /// Where the open commit's rows under its header start down History's
  /// rows, and how far they stand open, as last laid out ([_SliverFold]).
  ({double top, double extent})? _foldAt;

  @override
  void dispose() {
    disposeReads();
    _coming?.cancel();
    _comingShown.dispose();
    _rise.dispose();
    _opening.dispose();
    _foldIn.dispose();
    _popups.dispose();
    _focus.dispose();
    _layout.dispose();
    _pictures.dispose();
    _across.dispose();
    _headTall.dispose();
    _held.dispose();
    _scroll.dispose();
    for (final each in _leaving) {
      each.shot?.dispose();
    }
    super.dispose();
  }

  /// No file stands open, nor folds back: as another commit opens (A334).
  /// History's view keeps the room it holds, as a scroll does.
  void _close() {
    _shown = null;
    _foldings = const [];
    _inCode = null;
    _openingMoves = null;
    _keeps = null;
    _foldsOpen = const {};
    _growingFrom = const {};
  }

  /// A click on [file]'s row, standing [rowAt] down History's view: the one
  /// open folds back into its row, and [file] opens under its own, at once,
  /// unless it was that one (A296).
  ///
  /// Of a file folding back from rest, the rows in the view move, and those
  /// above them go at once, the code's list laying out its row where it
  /// stands over those in the view in the same frame, so that nothing in
  /// the view moves for them, whatever the list had them at ([_keeps]); of
  /// the one opening, the rows that stand in the view once it comes to rest
  /// (the coordinator's ruling on A296, round 4). A click on the open
  /// file's row pinned over its lines folds back those under it, the row
  /// coming to stand where it was clicked, just under the header.
  ///
  /// A click as they move moves each from where it stands (A334): the file
  /// still growing open folds back over the rows it grows, from as far as
  /// they grew, never from whole; one still folding back that the click
  /// opens again grows open over the rows it folds, from as far as they
  /// stood; the others fold on from there. History's view holds where it
  /// stands as they fold, at rest too ([_held]).
  void _toggle(HistoryFileKey file, {double? rowAt}) {
    _coming?.cancel();
    _coming = null;
    _comingShown.value = false;
    _goesTo = null;
    _linkClicked?.end();
    _linkClicked = null;
    final moving = _opening.isAnimating;
    final shown = _shown;
    ({_Moving? moves, _Keeps? keeps, double tall})? folds;
    if (shown != null && moving) {
      folds = (moves: _openingMoves, keeps: null, tall: _boxNow(shown.path));
    } else if (shown != null) {
      final place = _openPlace();
      final pinned =
          shown == file && place != null && place.row < _headTall.value;
      folds = _inViewOf(
        shown,
        under: pinned ? _headTall.value + _fileRow : null,
      );
    }
    final stood = moving ? _foldings : const <_Folding>[];
    final again = stood.where((each) => each.file == file).firstOrNull;
    final foldings = <_Folding>[
      for (final each in stood)
        if (each != again)
          (
            file: each.file,
            moves: each.moves,
            growth: _growing(each.growth.value, to: 0),
            folds: each.folds,
          ),
      // A file whose rows all stood above the view went with them.
      if (shown != null && (moving || folds?.moves != null))
        (
          file: shown,
          moves: folds?.moves,
          growth: _growing(moving ? _openingGrowth.value : 1, to: 0),
          folds: _foldsOpen,
        ),
    ];
    final opens = shown == file
        ? null
        : again != null
        ? again.moves
        : _openingInView(
            rowAt == null ? null : rowAt - _goingAbove(file, foldings, folds),
          );
    final opensFrom = again?.growth.value ?? 0;
    setState(() {
      _keeps = moving ? null : folds?.keeps;
      _foldings = foldings;
      _openingMoves = opens;
      _openingGrowth = _growing(opensFrom, to: 1);
      _shown = shown == file ? null : file;
      _foldsOpen = again?.folds ?? const {};
      _growingFrom = const {};
      _foldIn.value = 1;
    });
    if (foldings.isNotEmpty && _scroll.hasClients) {
      _held.hold(_scroll.position.pixels);
    }
    // A commit's rows still folding away, or growing open, go on from where
    // they stand, as the clock starts again.
    if (moving) {
      _leaving = [
        for (final each in _leaving)
          each.from(_growing(each.growth.value, to: 0)),
      ];
      if (_commitGrowth case final growth?) {
        _commitGrowth = _growing(growth.value, to: 1);
      }
    }
    _startMotion();
  }

  /// How tall [file]'s lines stand now under its row, its box's top and
  /// foot with them, as the code lays them out this frame; none for a
  /// file whose lines don't stand.
  double _boxNow(String path) {
    final top = _layout.indexOf(_asideId(('top', path)));
    final foot = _layout.indexOf(_asideId(('foot', path)));
    if (top == null || foot == null) return 0;
    return _layout.offsetOf(foot) +
        _layout.heightAt(foot) -
        _layout.offsetOf(top);
  }

  /// How much of what stands over [file]'s row in History's view goes as
  /// [foldings] fold back: those over it, the one folding back from rest
  /// as tall as its rows in the view, [folds] has them, the others as tall
  /// as they stand now.
  double _goingAbove(
    HistoryFileKey file,
    List<_Folding> foldings,
    ({_Moving? moves, _Keeps? keeps, double tall})? folds,
  ) {
    final row = _layout.indexOf(_asideId(('file', file.path)));
    if (row == null) return 0;
    var goes = 0.0;
    for (final each in foldings) {
      final over = _layout.indexOf(_asideId(('file', each.file.path)));
      if (over == null || over >= row) continue;
      goes += each.file == _shown && !_opening.isAnimating
          ? folds?.tall ?? 0
          : _boxNow(each.file.path);
    }
    return goes;
  }

  /// Where the row [row] builds stands down History's view now, as it was
  /// last laid out: among History's rows or the code's; none for one that
  /// doesn't stand there.
  double? _inViewAt(BuildContext row) {
    final box = row.findRenderObject();
    final view = !_scroll.hasClients
        ? null
        : _scroll.position.context.notificationContext?.findRenderObject();
    if (box is! RenderBox || !box.hasSize || view is! RenderBox) return null;
    return view.globalToLocal(box.localToGlobal(Offset.zero)).dy;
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
    final pixels = _scroll.position.pixels;
    return (
      row: _layout.inView(row, pixels),
      end: _layout.inView(foot, pixels) + _layout.heightAt(foot),
    );
  }

  /// How far down History's view what's pinned over the open file's lines
  /// reaches: the commit's header, and the file's row under it. None while
  /// the row stands in its own place, over all its lines.
  double _pinnedOver() =>
      switch (_pinnedAt(_openPlace(), _headTall.value, _fileRow)) {
        final row? => row + _fileRow,
        null => 0,
      };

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
    final pixels = position.pixels;
    final first = top + 1;
    // Where its box ends, down the view.
    final end = _layout.inView(foot, pixels) + _layout.heightAt(foot);
    if (end <= 0) {
      final after = foot + 1;
      return (
        moves: null,
        keeps: after < _layout.rows.length
            ? (row: _layout.rows[after].id, at: _layout.inView(after, pixels))
            : null,
        tall: 0,
      );
    }
    // Where the rows it shows start, down the view.
    final shows = under == null ? 0.0 : under + _boxTop;
    final at = _layout.rowInView(shows, pixels) ?? first;
    final from = math.max(
      first,
      under == null || _layout.inView(at, pixels) >= shows ? at : at + 1,
    );
    final last = math.min(
      foot - 1,
      _layout.rowInView(position.viewportDimension, pixels) ?? foot - 1,
    );
    final to = math.max(from, math.min(last + 1, from + inView));
    final room = under == null
        ? _boxTop
        : _boxTop + math.max(0.0, _layout.inView(from, pixels) - shows);
    return (
      moves: (from: from - first, to: to - first, top: room, room: null),
      keeps: from == first
          ? null
          : (
              row: _asideId(('file', file.path)),
              at: _layout.inView(from, pixels) - room - _fileRow,
            ),
      tall:
          room +
          _layout.offsetOf(to) -
          _layout.offsetOf(from) +
          _layout.heightAt(foot),
    );
  }

  /// Of a file's rows under its box's top, as it opens, those that stand
  /// in History's view as it comes to rest: down from under its row, which
  /// comes to rest [at] down the view once those folding back over it have
  /// gone, to the view's foot, at most [_linesInView], as many as lines
  /// take that room; all of them with no view, or with its row nowhere in
  /// it. Its row stands among History's rows or the code's alike, a file
  /// opening with none open as one opening with another (A334).
  _Moving? _openingInView(double? at) {
    final inView = _linesInView;
    if (inView == null) return null;
    if (at == null) return (from: 0, to: inView, top: _boxTop, room: null);
    final room = _scroll.position.viewportDimension - at - _fileRow - _boxTop;
    return (from: 0, to: inView, top: _boxTop, room: math.max(0.0, room));
  }

  /// How many lines History's view holds, and two more: those of a file
  /// growing open under its row that it can show as they grow (A163).
  int? get _linesInView => !_scroll.hasClients
      ? null
      : (_scroll.position.viewportDimension / _layout.metrics.line).ceil() + 2;

  /// The row of a commit's file or its box's foot ([CodeAside]), by its
  /// key, among the code's rows.
  static Object _asideId(Object key) => ('aside', key);

  /// The files before folded back into their rows, and the commits before
  /// folded away: their rows go, and the open commit's stand whole.
  void _openingMoved(AnimationStatus status) {
    if (!mounted || status != AnimationStatus.completed) return;
    if (_foldings.isEmpty && _leaving.isEmpty && _commitGrowth == null) return;
    setState(() {
      _foldings = const [];
      _commitGrowth = null;
    });
    // The commits' rows that folded away go once a frame has laid them out
    // folded: with reduced motion, the one that opens the commit, where
    // they hold History's view as they come ([_LeavingRows]).
    final gone = _leaving;
    if (gone.isEmpty) return;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      // Those another commit's opening let go meanwhile are gone already.
      final going = [
        for (final each in _leaving)
          if (gone.contains(each)) each,
      ];
      if (going.isEmpty) return;
      setState(() {
        _leaving = [
          for (final each in _leaving)
            if (!going.contains(each)) each,
        ];
      });
      _letGo(going);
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
  /// commit's end, growing open in its place (motion.md, *The review*). Whether
  /// there were any to open.
  bool _openFold(CodeFold fold, CodeFoldOpen how) {
    final was = _foldsOpen[fold.key] ?? codeFoldShut;
    final opening = codeFoldOpening(fold, was, how);
    if (opening == null) return false;
    setState(() {
      _foldsOpen = {..._foldsOpen, fold.key: opening.open};
      _growingFrom = {fold.key: was};
    });
    unawaited(_foldIn.forward(from: 0));
    return true;
  }

  /// Where a link goes in the open file, once it stands open and its text is in:
  /// the heading it names by [anchor], at the [side] it's from, or the file's
  /// row for none, while its click's [read] lands; null once it's gone there, or
  /// once you open or close a file yourself.
  _Linked? _goesTo;

  /// The read of the link clicked last, which a click on a file's row drops,
  /// wherever it comes back to meanwhile.
  KeyedRead<Object>? _linkClicked;

  /// The pictures of its files' pages, at a commit and the one before it.
  late final _pictures = PagePictures(
    sizes: PictureSizes.of(ref.read(backendProvider), of: widget.review.page),
    ask: (end, address, {has}) => ref
        .read(backendProvider)
        .reviewPicture(widget.review.page, end.from, end.at, address, has: has),
    endOf: (row, side) {
      if (row is! CodeBlock) return null;
      final diff = switch (_shown) {
        final shown? =>
          ref
              .read(
                reviewCommitDiffProvider((
                  widget.review.page,
                  shown.commit,
                  null,
                )),
              )
              .value,
        null => null,
      };
      final at = side == CodeSide.base ? diff?.parent : diff?.sha;
      return at == null ? null : (from: pathAt(row.file, side), at: at);
    },
  );

  /// Opens what a link on [row]'s page leads to ([openPageLink]), as the
  /// repository was at the commit: a file the commit changes here, under its
  /// row, at the heading the link names; any other as the review does.
  void _openLink(CodeBlock row, CodeSide side, String address) {
    final shown = _shown;
    if (shown == null) return;
    final page = widget.review.page;
    final diff = ref
        .read(reviewCommitDiffProvider((page, shown.commit, null)))
        .value;
    final read = widget.onLink?.call();
    if (diff == null || read == null) return;
    _linkClicked = read;
    bool lands() => mounted && read.lands && _shown == shown;
    unawaited(
      openPageLink(
        context,
        ref,
        page: page,
        from: pathAt(row.file, side),
        at: side == CodeSide.base ? diff.parent : diff.sha,
        address: address,
        lands: lands,
        opens: (to) {
          final file = diff.files
              .where((file) => pathAt(file, side) == to.path)
              .firstOrNull;
          if (file == null) return widget.onLinked?.call(to, lands);
          final its = (commit: shown.commit, path: file.path);
          _linkClicked = null;
          if (_shown != its) _toggle(its);
          setState(
            () => _goesTo = (
              file: its,
              side: side,
              anchor: to.heading,
              read: read,
            ),
          );
        },
      ),
    );
  }

  /// Goes to where a link does ([_goesTo]) in the open file, [read], what moves
  /// at rest; a fold that holds the heading opens first.
  Future<void> _goToLinked(_Linked to, HistoryFileRead read) async {
    final (:file, :side, :anchor, read: click) = to;
    final path = pathAt(read.file, side);
    final text = side == CodeSide.base ? read.base : read.head;
    final line = anchor == null || text == null
        ? null
        : await PagesRead.headingLine(path, text.join('\n'), anchor);
    if (!mounted || _shown != file || !click.lands || !_scroll.hasClients) {
      return;
    }
    final glide = Motion.of(context).medium;
    if (line == null) {
      return goToCodeRow(
        _layout,
        _scroll,
        CodeRowOf(_asideId(('file', file.path))),
        alignment: 0,
        offset: _headTall.value,
        glide: glide,
      );
    }
    final lines = (file: path, first: line, last: line, side: side);
    for (final row in _layout.rows) {
      if (isIn(row, lines)) {
        return goToCodeRow(_layout, _scroll, CodeRowOf(row.id), glide: glide);
      }
      if (row is CodeFold && foldsIn(row, lines)) {
        // Once its lines stand open: with motion off, as they're next laid
        // out.
        if (_openFold(row, CodeFoldOpen.all)) _goesTo = to;
        return;
      }
    }
  }

  /// The commit [shown] is of, as the review lists it.
  ReviewCommit? _commitOf(HistoryFileKey shown) => widget.review.commits
      .where((commit) => commit.key == shown.commit)
      .firstOrNull;

  // How a commit's file is read (A689): the shown one, at its commit, whose
  // text never changes.

  @override
  CodeLayout get codeLayout => _layout;

  @override
  ScrollController get codeScroll => _scroll;

  @override
  Object? codeStandsAt(String path) => switch (_shown) {
    final shown? when shown.path == path => shown,
    _ => null,
  };

  @override
  Future<CodeBlame?> codeBlameOf(String path) => switch (_shown) {
    final shown? =>
      ref
          .read(backendProvider)
          .reviewBlame(widget.review.page, path, commit: shown.commit),
    null => Future.value(),
  };

  /// In place, where History lists it.
  @override
  VoidCallback? codeHistoryOf(CodeLine row, CodeBlameCommit commit) {
    final shown = _shown;
    if (shown == null || commit.uncommitted) return null;
    final folder = _commitOf(shown)?.folderKey;
    final listed = widget.review.commits
        .where((each) => each.sha == commit.sha && each.folderKey == folder)
        .firstOrNull;
    return listed == null ? null : () => widget.onOpen(listed.id);
  }

  /// At the commit's end it's at, by its path at the commit, the server reading
  /// it at the parent by the path it was renamed from (S440).
  @override
  Future<String?> codeHoverAt(
    String path,
    CodeSide side,
    int line,
    int start,
  ) => switch (_shown) {
    final shown? =>
      ref
          .read(backendProvider)
          .reviewHover(
            widget.review.page,
            shown.path,
            side,
            line,
            start,
            commit: shown.commit,
          ),
    null => Future.value(),
  };

  /// A note begun on [lines] of the shown file: at the commit, or at its
  /// first parent for its removed lines.
  void _note(CodeLines lines, ReviewCommitDiff? diff, {QuotedWords? words}) {
    final shown = _shown;
    final commit = shown == null ? null : _commitOf(shown);
    if (commit == null) return;
    final at = lines.side == CodeSide.base
        ? diff?.parent ?? commit.parents.firstOrNull
        : commit.sha;
    if (at == null) return;
    _focus.requestFocus();
    final read = ref
        .read(
          historyFileProvider((widget.review.page, commit.key, shown!.path)),
        )
        .value;
    widget.onNote?.call(
      lines,
      at,
      lines.side == CodeSide.base ? read?.base : read?.head,
      words: words,
    );
  }

  /// Lays the code's rows out: each file of [commit], as [diff] lists
  /// them, its row ([CodeAside]); under the open one's its rows, as [shown]
  /// reads them, or at their count before; under each folding back its
  /// rows as they stood, as [folding] read them by their paths, each with
  /// its box's foot. While [_opening] goes, the open file's grow from under
  /// its row and the others' fold back up into theirs (A296), each from as
  /// far as it stood ([_openingGrowth], [_Folding.growth]; A334); while
  /// [_foldIn] goes, the open file's fold opening grows. A file that moves
  /// moves only its rows that stand in History's view, between its box's
  /// top and foot, which stand through the whole motion: those of a file
  /// folding back as it begins, those of the one growing open as it comes
  /// to rest ([_Folding.moves], [_openingMoves]; the coordinator's ruling
  /// on A296, round 4). A fold's lines move as the code's own do
  /// ([codeRowsOf]'s `inView`; A163). The rest stand once the rows come to
  /// rest. Laid out again only once what they're made of changes, never for
  /// a frame of a motion. The open commit's files stand in the code with
  /// none of them open too, before its diff is read as the files the
  /// review knows it by ([_inCode]; A334); none with no commit open.
  void _layOut(
    ReviewCommit? commit,
    ReviewCommitDiff? diff, {
    required HistoryFileRead? shown,
    required Map<String, HistoryFileRead?> folding,
  }) {
    final reads = folding;
    final open = _shown;
    _inCode = commit;
    final files =
        diff?.files ??
        [
          for (final path in commit?.files ?? const <String>[])
            ReviewFile(path: path, changes: const []),
        ];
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
    final closing = {
      for (final each in _foldings)
        for (final listed in files)
          if (listed.path == each.file.path && each.file.commit == commit?.key)
            listed.path: (
              folding: each,
              file: fileOf(listed, reads[listed.path]),
            ),
    };
    final asPages = _asPages;
    final laidFor = [
      asPages,
      _fileRow,
      _noLinesTall,
      diff?.files ?? commit?.files,
      opened,
      shown,
      for (final (:folding, :file) in closing.values) ...[
        folding,
        file,
        reads[file.path],
      ],
      _foldsOpen,
      commit?.key,
      moves,
      moves ? inView : null,
      opening ? _openingMoves : null,
      _openingGrowth,
      growing == null ? null : _growingFrom,
      [
        for (final file in [
          ?opened,
          for (final each in closing.values) each.file,
        ])
          for (final thread in threadsOf(file))
            '${thread.note} ${thread.lines} ${thread.kept} '
                '${identityHashCode(thread.growth)}',
      ].join(','),
    ];
    if (listEquals(laidFor, _laidFor)) return;
    // Turned to its page or back, the line you read stays where it stands.
    final turned = _laidFor != null && _laidFor!.first != asPages
        ? _readUnderPins()
        : null;
    _laidFor = laidFor;
    if (commit == null) return _layout.lay(const []);
    // Of [lines], those [moves] names, as many as take its room, as tall as
    // each stands at rest, a line wrapped as many rows as it takes.
    List<CodeRow> movingOf(List<CodeRow> lines, _Moving moves) {
      final from = math.min(moves.from, lines.length);
      var to = from;
      var taken = 0.0;
      final room = moves.room ?? double.infinity;
      while (to < math.min(moves.to, lines.length) && taken < room) {
        taken += _layout.restOf(lines[to]);
        to++;
      }
      return lines.sublist(from, to);
    }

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
        pageOf: (_) => asPages ? read?.page : null,
      );
      return [
        CodeAside(
          file,
          ('top', file.path),
          height: moves?.top ?? _boxTop,
          depth: 1,
        ),
        // One with no lines to show says why in their place (L679).
        if (noLinesOf(file) != null)
          CodeAside(
            file,
            ('no lines', file.path),
            height: _noLinesTall,
            depth: 1,
          ),
        if (moves == null) ...lines else ...movingOf(lines, moves),
        CodeAside(file, ('foot', file.path), height: _boxFoot, depth: 1),
      ];
    }

    // As they stand at rest, with [moving], as they move.
    List<CodeRow> rowsOf({required bool moving}) => [
      for (final listed in files) ...[
        CodeAside(
          listed,
          ('file', listed.path),
          height: _fileRow,
          growth: !moving
              ? null
              : listed.path == opened?.path
              ? _openingGrowth
              : closing[listed.path]?.folding.growth,
        ),
        if (opened != null && listed.path == opened.path)
          ...linesOf(
            opened,
            shown,
            _foldsOpen,
            growing: moving ? growing : null,
            moves: moving && opening ? _openingMoves : null,
          ),
        if (closing[listed.path] case (:final folding, :final file) when moving)
          ...linesOf(
            file,
            reads[listed.path],
            folding.folds,
            moves: folding.moves,
          ),
      ],
    ];
    final settled = rowsOf(moving: false);
    if (moves) {
      _layout.lay(rowsOf(moving: true), settled: settled);
    } else {
      _layout.lay(settled);
    }
    // The row that stands where it stood as the rows of the file folding
    // back go from above it: held there as the code's rows lay it out this
    // frame ([holdCodeRow]), exactly, whatever it had the rows around it
    // at.
    if (_keeps case (:final row, :final at)) {
      _keeps = null;
      if (_layout.indexOf(row) != null && _scroll.hasClients) {
        holdCodeRow(
          _layout,
          _scroll,
          CodeRowOf(row),
          at: at,
          until: Future<void>.value(),
        );
      }
    } else if (turned case (:final key, :final at)) {
      holdCodeRow(_layout, _scroll, key, at: at, until: Future<void>.value());
    }
  }

  /// The line you read of the open file, or its page's block, and how far down
  /// the view it stands: the first in sight under what's pinned over them, the
  /// next for one cut there, unless it reaches past the view's foot; none while
  /// none of them is there.
  ({CodeRowKey key, double at})? _readUnderPins() {
    if (!_scroll.hasClients) return null;
    final pixels = _scroll.position.pixels;
    final under = _pinnedOver();
    bool reads(int at) => switch (_layout.rows[at]) {
      CodeLine() || CodeBlock() || CodeFold() => true,
      _ => false,
    };
    final top = _layout.rowInView(under + .5, pixels);
    if (top == null) return null;
    final next = top + 1;
    final cut =
        _layout.inView(top, pixels) < under - .5 &&
        next < _layout.rows.length &&
        reads(next) &&
        _layout.inView(next, pixels) < _scroll.position.viewportDimension;
    final at = cut ? next : top;
    if (!reads(at)) return null;
    return (
      key: _layout.keyOf(_layout.rows, at),
      at: _layout.inView(at, pixels),
    );
  }

  @override
  Widget build(BuildContext context) {
    final review = widget.review;
    final page = review.page;
    // As its packages come to wait for your word, what was said of a name goes.
    ref.listen(reviewWaitsProvider(page), (_, waits) {
      if (waits) _popups.hush();
    });
    // A commit of today says its time until midnight, then its day
    // (lineTimeLabelChanges), its year from New Year's Day.
    final now = useTime(
      ref.watch(clockProvider),
      (now) => DateTime(now.year, now.month, now.day + 1),
    );
    // Turned in a review's head, its files read as their pages, or no longer.
    ref.watch(reviewPagesProvider);
    ref.listen(serverReachProvider.select((reach) => reach.lost), (_, lost) {
      if (!lost) _pictures.readAgain();
    });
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
    // The files folding back, as they were read, their colours with them.
    final foldingKeys = [
      for (final (:file, moves: _, growth: _, folds: _) in _foldings)
        if (file.commit == opened?.key) (page, file.commit, file.path),
    ];
    final foldingReads = {
      for (final key in foldingKeys)
        key.$3: ref.watch(historyFileProvider(key)).value,
    };
    final foldingCodes = {
      for (final key in foldingKeys)
        key.$3: ref.watch(historyFileCodeProvider(key)).value,
    };
    _layOut(opened, diff, shown: read, folding: foldingReads);
    if (_goesTo case final to?
        when to.file == shown &&
            read != null &&
            !_opening.isAnimating &&
            !_foldIn.isAnimating) {
      _goesTo = null;
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) unawaited(_goToLinked(to, read));
      });
    }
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
    final language = shownPath == null && foldingKeys.isEmpty
        ? CodeLanguage.none
        : CodeLanguage(
            code: {
              ?shownPath: ?code,
              for (final MapEntry(key: path, value: code)
                  in foldingCodes.entries)
                path: ?code,
            },
            grammar: {
              ?shownPath: ?read?.grammar,
              for (final MapEntry(key: path, value: read)
                  in foldingReads.entries)
                path: ?read?.grammar,
            },
          );

    const look = HistoryLook.page;
    final palette = Palette.of(context);
    // The code's ground, its gutter's and its kept scopes', and so of
    // History's rows that scroll with them in its one view, its file's
    // pinned row's too: the code's own, given the window and on the phone
    // alike (review-r6/p1 A).
    final ground = palette.codeInks.ground;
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
                repository: widget.review.repository,
                standing: standing,
                changes: standings.countedOf(commit),
                lacked: review.state.notOnGitHub.contains(commit.key),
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
                repository: widget.review.repository,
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
    final rowOf = {
      for (final file in files)
        if (file.path.isNotEmpty) file.path: file.row,
    };
    // The line that says its files are on their way, under its message.
    final waiting = [
      for (final file in files)
        if (file.path.isEmpty) file.row,
    ];
    // Under them all, the room that holds History's view where it stood as
    // a file folded back, or another commit opened (A334).
    final room = _HeldRoom(held: _held, scroll: _scroll);
    // History in one way in every state (A334): its rows in order, in runs,
    // each a list, the open commit's group among them, its header with its
    // message, its files and their lines under it, and the rows of the
    // commits leaving where those stood. A row moving from one run to
    // another, as a commit opens or closes, comes whole and goes at once,
    // standing where it stood, as tall as it was laid out.
    final parts = <Object>[];
    {
      final order = <Object>[...before, ?opened, ...after];
      // Each under its commit's row, or, for the commit that opens again as
      // they fold, under its rows growing open.
      for (final each in _leaving) {
        final at = order.indexWhere(
          (part) => switch (part) {
            final Widget row => row.key == ValueKey(('history', each.id)),
            final ReviewCommit commit => commit.id == each.id,
            _ => false,
          },
        );
        if (at >= 0) order.insert(at + 1, each);
      }
      var rows = <Widget>[];
      for (final part in order) {
        if (part is Widget) {
          rows.add(part);
          continue;
        }
        if (rows.isNotEmpty) parts.add(rows);
        rows = [];
        parts.add(part);
      }
      if (rows.isNotEmpty) parts.add(rows);
    }
    final listOf = <Key, Object>{
      for (final part in parts)
        if (part case final List<Widget> rows)
          for (final row in rows) row.key!: ('rows', rows.first.key),
      if (head case final head?) head.key!: 'head',
    };
    final moved = {
      for (final MapEntry(:key, :value) in listOf.entries)
        if (_listOf[key] case final was? when was != value) key,
    };
    _listOf = listOf;
    // A row, as tall as it stood laid out where it stood before, gliding to
    // its own height ([_Resizes]); its height kept by its key. One that
    // moves again as it glides glides on from as tall as it stood where it
    // was; one that stays as the clock starts again, from as tall as it
    // stands.
    Widget measured(Widget row) => KeyedSubtree(
      key: row.key,
      child: _Resizes(
        id: row.key!,
        from: _resizing[row.key!]?.stands ?? _heights[row.key!],
        motion: _motions,
        clock: _openingCurved,
        resizing: _resizing,
        child: LaidOut(
          onLaidOut: (size) => _heights[row.key!] = size.height,
          child: row,
        ),
      ),
    );
    GlideList listOfRows(List<Widget> rows, Object key) => GlideList(
      key: ValueKey(key),
      whole: moved,
      extentOf: (key) => _heights[key],
      children: [for (final row in rows) measured(row)],
    );
    List<Widget> around(Widget rows) => [
      SliverPadding(
        padding: _historyPadding,
        sliver: SliverMainAxisGroup(
          slivers: [
            for (final part in parts)
              switch (part) {
                final List<Widget> run => listOfRows(run, (
                  'rows',
                  run.first.key,
                )),
                final _Leaving leaving => _LeavingRows(
                  key: leaving.key,
                  at: leaving.at,
                  scroll: _scroll,
                  grown: () => _grownOver(leaving, parts, head?.key),
                  child: FoldTransition(
                    sizeFactor: leaving.growth,
                    alignment: Alignment.topLeft,
                    child: SizedBox(
                      key: ValueKey(('leaving', leaving.id)),
                      height: leaving.height,
                      child: switch (leaving.shot) {
                        final shot? => ClipRect(
                          child: IgnorePointer(
                            child: Transform.translate(
                              offset: -leaving.origin,
                              child: WindowShotView(shot: shot),
                            ),
                          ),
                        ),
                        null => null,
                      },
                    ),
                  ),
                ),
                // The commit's header stands over its files and their lines
                // as they scroll under it (page 72's #commits-c), the open
                // file's row under it ([_PinnedRow]).
                _ => SliverMainAxisGroup(
                  key: ValueKey(('open', opened?.id)),
                  slivers: [
                    if (head case final head?)
                      _Stuck(
                        child: ColoredBox(
                          color: ground,
                          child: LaidOut(
                            key: _headKey,
                            onLaidOut: (size) => _headTall.value = size.height,
                            child: measured(head),
                          ),
                        ),
                      ),
                    _SliverFold(
                      growth: _commitGrowth,
                      onLaid: (top, extent) =>
                          _foldAt = (top: top, extent: extent),
                      sliver: SliverMainAxisGroup(
                        slivers: [
                          // Its message and the line that says its files are
                          // on their way, a few rows, all laid out: a column,
                          // which stands from its top as they come, where a
                          // list new under a scrolled view would hold its
                          // foot, scrolling all over it by as much as its
                          // rows' estimates missed.
                          SliverToBoxAdapter(
                            child: GlideColumn(children: [?more, ...waiting]),
                          ),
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
                                sliver: rows,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              },
          ],
        ),
      ),
      room,
    ];

    // A commit's file's row in the code; the open one's place there empty,
    // its row drawn over it, pinned once it scrolls under the header
    // ([_PinnedRow]); its box's room, none.
    Widget asideOf(CodeAside aside) => switch (aside.key) {
      ('file', final String path) when path != shown?.path =>
        rowOf[path] ?? const SizedBox.shrink(),
      // In the middle of its box, whose foot keeps more room than its top.
      ('no lines', _) => Padding(
        padding: const EdgeInsets.fromLTRB(10, _boxFoot - _boxTop, 10, 0),
        child: NoLines(aside.file),
      ),
      _ => const SizedBox.shrink(),
    };
    final pinnable = switch (shown) {
      final shown? => rowOf[shown.path],
      _ => null,
    };
    final indent = EdgeInsets.only(
      left: _historyPadding.left + _underCommit,
      right: _historyPadding.right,
    );
    final taken = opened == null ? null : widget.takenOf?.call(opened);
    final ofCommit = shownFile == null || opened == null
        ? const <({String note, CodeLines lines})>[]
        : widget.notesOf?.call(opened, read?.file ?? shownFile) ??
              const <({String note, CodeLines lines})>[];
    final quotes = shownFile == null || opened == null
        ? const <PageQuoted>[]
        : widget.quotesOf?.call(opened, read?.file ?? shownFile) ??
              const <PageQuoted>[];
    final waits = ref.watch(reviewWaitsProvider(widget.review.page));
    final Widget view = widget.phone
        // The phone's code, as the review's is there: a long press on a
        // line starts a note, a tap on its ringed lines opens their thread
        // (review.md, *The phone*).
        ? ReviewPhoneCode(
            layout: _layout,
            ground: ground,
            scroll: _scroll,
            wraps: ref.watch(codeWrapsProvider),
            language: language,
            marked: const {},
            notes: ofCommit,
            taken: taken,
            takenKind: widget.takenKind,
            onMark: (_, _) {},
            onNote: (lines) => _note(lines, diff),
            onThread: (note) => widget.onThread?.call(note),
            onPageLink: _openLink,
            onNoteWords: (on) => _note(on.lines, diff, words: on.words),
            quotes: quotes,
            onOpen: (_) {},
            onFold: _openFold,
            comingOf: (_) => (shown: _comingShown, failed: failed),
            riseOf: (_) => _rise.isAnimating ? _riseCurved : null,
            across: _across,
            indent: indent,
            asideOf: asideOf,
            around: around,
            pinned: _pinnedOver,
          )
        : KeysTaken(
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
              metrics: CodeMetrics.boxed,
              indent: indent,
              around: around,
              asideOf: asideOf,
              marked: const {},
              taken: taken,
              composing: widget.composing,
              takenKind: widget.takenKind,
              cursor: cursor,
              focus: _focus,
              cursorEndOf: cursorEndOf,
              onPageLink: _openLink,
              onNoteWords: (on) => _note(on.lines, diff, words: on.words),
              quotes: quotes,
              onCursor: _focus.requestFocus,
              hoverOf: waits ? null : hoverOf,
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
                    _layout.started,
                    _headTall,
                  ]),
                  place: _openPlace,
                  top: () => _headTall.value,
                  indent: indent,
                  height: _fileRow,
                  line: palette.line,
                  child: ColoredBox(color: ground, child: pinnable),
                ),
              ),
          ],
        ),
      ),
    );
  }

  /// How much taller the rows over [leaving] in [parts], the open commit's
  /// [head] among them, stand than they came to as it left, those gliding
  /// from a height they had elsewhere ([_Resizes]): none in the frame it
  /// leaves, as they glide; all they grew or shrank once they stand at
  /// their own at once, with no motion, for the view to hold them where the
  /// motion would leave them.
  double _grownOver(_Leaving leaving, List<Object> parts, Key? head) {
    var grown = 0.0;
    for (final part in parts) {
      if (identical(part, leaving)) break;
      final keys = switch (part) {
        final List<Widget> rows => [for (final row in rows) row.key],
        _Leaving() => const <Key?>[],
        _ => [head],
      };
      for (final key in keys) {
        if (_resizing[key] case final rows?) grown += rows.grown;
      }
    }
    return grown;
  }

  /// Whether its files read as their pages where they have one (A705), and
  /// whether the file open now does.
  bool get _asPages => ref.read(reviewPagesProvider) == PageMode.read;
  bool get _shownOnPage => _asPages && _shownHasPage;

  /// Whether the file open now has a page to read as.
  bool get _shownHasPage => switch (_shown) {
    (:final commit, :final path) =>
      ref
              .read(historyFileProvider((widget.review.page, commit, path)))
              .value
              ?.page !=
          null,
    _ => false,
  };

  /// The code's keys, from it: the arrows, Home, End and the page keys move
  /// the cursor, Shift selecting, Ctrl C copies, Alt Z wraps, and c notes
  /// the cursor's lines, as the review's code's do (A155). Whether [event]
  /// was theirs.
  bool _keyed(KeyEvent event, ReviewCommitDiff? diff) {
    if (cursor.keyed(event, _layout, page: cursorPage)) return true;
    if (codeWrapKey(ref, event, onPage: _shownOnPage)) return true;
    if (event is KeyDownEvent &&
        Keys.note.accepts(event, HardwareKeyboard.instance)) {
      final lines = cursor.linesIn(_layout);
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
                ? (row) => _toggle((
                    commit: commit.key,
                    path: path,
                  ), rowAt: _inViewAt(row))
                : null,
            reads: shown?.path == path && _shownHasPage,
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
/// the lines under it, while [open], with its page or its lines, one that
/// [reads] as a page ([ReviewPageSwitch]), and Go to it in this review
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
    this.reads = false,
    required this.onTap,
    required this.onGoTo,
  });

  final String path;
  final String name;
  final ({int added, int removed})? lines;
  final HistoryMarkKind mark;
  final bool open;
  final bool reads;

  /// A click on it, as the row [BuildContext] builds it stands.
  final ValueChanged<BuildContext>? onTap;
  final VoidCallback? onGoTo;

  @override
  Widget build(BuildContext context) {
    final palette = Palette.of(context);
    final hovered = useState(false);
    final onTap = this.onTap;
    final tall = TextSize.box(context, _fileRowHeight);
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
        // the code's, its tip's words in it (A629).
        : Semantics(
            container: true,
            child: Tip(
              tip: open ? 'Fold $file' : 'Open $file',
              child: ListButton(
                hovered: hovered,
                label: path,
                expanded: open,
                onTap: () => onTap(context),
                child: row,
              ),
            ),
          );
    return StateFade(
      on: onTap != null && hovered.value && !open,
      builder: (context, t, child) => Container(
        height: tall,
        padding: const EdgeInsets.only(left: 10, right: 6),
        decoration: BoxDecoration(
          color: open
              ? palette.surface
              : palette.hover.withValues(alpha: palette.hover.a * t),
          // A control's corners, as tall as it is; open, its foot square
          // on its lines' box.
          borderRadius: open
              ? BorderRadius.vertical(top: Radius.circular(Radii.control(tall)))
              : BorderRadius.circular(Radii.control(tall)),
        ),
        child: child,
      ),
      child: Row(
        spacing: 4,
        children: [
          Expanded(child: tapped),
          if (open && reads)
            Semantics(
              container: true,
              child: const ReviewPageSwitch(worded: false),
            ),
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
    required this.repository,
    required this.standing,
    required this.last,
    required this.onReview,
  });

  final ReviewCommit commit;

  /// The repository its message's numbers are of ([SaidOnGitHub]); none for a
  /// review of no pull request.
  final String? repository;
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
            SaidOnGitHub(
              repository: repository,
              child: GitHubPlainText(
                body,
                style: TextStyle(
                  fontSize: FontSizes.s,
                  height: 1.45,
                  color: palette.ink3,
                ),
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

/// Where History's view stood down its scroll as a file began to fold
/// back, or another commit opened, held (A334; the owner's rule: what you
/// rest on or clicked doesn't move): its rows end no higher than the view's
/// foot there, as they fold and at rest, so that the scroll never pulls the
/// view up to where they end. As the view goes up, the place held goes up
/// with it, never down again, as a scroll takes it; a view of another size
/// drops it.
class _HeldView extends ChangeNotifier {
  double? _top;
  Size? _view;

  /// The view stands [top] down the scroll: it's held there.
  void hold(double top) {
    _top = top;
    _next = false;
    _view = null;
    notifyListeners();
  }

  /// The view is held where it stands as it's next laid out: as another
  /// commit opens, once the rows of the one before above the view went
  /// ([_LeavingRows]).
  void holdNext() {
    _next = true;
    _view = null;
    notifyListeners();
  }

  bool _next = false;

  /// Where the view stands held, as it stands [top] down the scroll now,
  /// [view] its size: as high as it has gone since it was held; none once
  /// dropped, or with the view of another size than it was held at.
  double? heldAt(double top, Size view) {
    if (_next) {
      _next = false;
      _view = view;
      return _top = top;
    }
    final held = _top;
    if (held == null) return null;
    if (_view case final was? when was != view) {
      _top = null;
      _view = null;
      return null;
    }
    _view = view;
    return _top = math.min(held, top);
  }
}

/// The room under History's rows, past all of them, that holds its view
/// where [held] has it: as much as keeps the view's foot there, none once
/// they reach it. It follows [scroll]'s view as it's laid out, the code's
/// list's own jumps with it, which tell no listener.
class _HeldRoom extends LeafRenderObjectWidget {
  const _HeldRoom({required this.held, required this.scroll});

  final _HeldView held;
  final ScrollController scroll;

  @override
  _RenderHeldRoom createRenderObject(BuildContext context) =>
      _RenderHeldRoom(held, scroll);

  @override
  void updateRenderObject(BuildContext context, _RenderHeldRoom room) => room
    ..held = held
    ..scroll = scroll;
}

class _RenderHeldRoom extends RenderSliver {
  _RenderHeldRoom(this._held, this.scroll);

  ScrollController scroll;

  _HeldView _held;
  set held(_HeldView value) {
    if (identical(value, _held)) return;
    if (attached) {
      _held.removeListener(markNeedsLayout);
      value.addListener(markNeedsLayout);
    }
    _held = value;
    markNeedsLayout();
  }

  @override
  void attach(PipelineOwner owner) {
    super.attach(owner);
    _held.addListener(markNeedsLayout);
  }

  @override
  void detach() {
    _held.removeListener(markNeedsLayout);
    super.detach();
  }

  @override
  void performLayout() {
    final constraints = this.constraints;
    final at = scroll.hasClients
        ? _held.heldAt(
            scroll.position.pixels,
            Size(
              constraints.crossAxisExtent,
              constraints.viewportMainAxisExtent,
            ),
          )
        : null;
    final extent = at == null
        ? 0.0
        : math.max(
            0.0,
            at +
                constraints.viewportMainAxisExtent -
                constraints.precedingScrollExtent,
          );
    geometry = SliverGeometry(
      scrollExtent: extent,
      paintExtent: calculatePaintOffset(constraints, from: 0, to: extent),
      maxPaintExtent: extent,
      cacheExtent: calculateCacheOffset(constraints, from: 0, to: extent),
    );
  }
}

/// A commit's rows under its header in History's view as another commit
/// opened, drawn as they stood ([_ReviewHistoryState._leavingOf]), named by
/// [key], after the row named [row]: [height] tall, its top standing [at]
/// down the view as it comes, folding away as [growth] goes to none.
class _Leaving {
  _Leaving({
    required this.key,
    required this.id,
    required this.shot,
    required this.origin,
    required this.height,
    required this.at,
    required this.growth,
  });

  final Key key;

  /// Its commit's.
  final String id;

  /// What the window drew of its rows, as they stood ([WindowShots]), and
  /// where in History's view it was taken.
  final WindowShot? shot;
  final Offset origin;
  final double height;
  final double at;
  final Animation<double> growth;

  /// It, folding away as [growth] goes instead: from where it stands, as
  /// another commit opens as it folds.
  _Leaving from(Animation<double> growth) => _Leaving(
    key: key,
    id: id,
    shot: shot,
    origin: origin,
    height: height,
    at: at,
    growth: growth,
  );
}

/// [child], a commit's rows that left, drawn as they stood, standing [at]
/// down the view of [scroll] as it's first laid out, so that nothing in the
/// view moves for those that went from above it: once, as it comes.
class _LeavingRows extends SingleChildRenderObjectWidget {
  const _LeavingRows({
    super.key,
    required this.at,
    required this.scroll,
    required this.grown,
    required super.child,
  });

  final double at;
  final ScrollController scroll;

  /// How much taller the rows over it stand than they came to as it left
  /// ([_ReviewHistoryState._grownOver]).
  final double Function() grown;

  @override
  _RenderLeavingRows createRenderObject(BuildContext context) =>
      _RenderLeavingRows(at, scroll, grown);

  @override
  void updateRenderObject(BuildContext context, _RenderLeavingRows rows) => rows
    ..scroll = scroll
    ..grown = grown;
}

class _RenderLeavingRows extends RenderSliverToBoxAdapter {
  _RenderLeavingRows(this._at, this.scroll, this.grown);

  /// Where down the view it comes to stand, as much lower as the rows over
  /// it grew at once, through the frame it comes in: a list over it that
  /// lays its rows out anew in that frame moves the view by what its
  /// estimates missed, and this takes it back.
  double? _at;
  ScrollController scroll;
  double Function() grown;
  var _coming = false;

  @override
  void performLayout() {
    if (_at case final at? when scroll.hasClients) {
      if (!_coming) {
        _coming = true;
        WidgetsBinding.instance.addPostFrameCallback((_) => _at = null);
      }
      final by =
          constraints.precedingScrollExtent -
          grown() -
          scroll.position.pixels -
          at;
      if (by.abs() > precisionErrorTolerance) {
        geometry = SliverGeometry(scrollOffsetCorrection: by);
        return;
      }
    }
    super.performLayout();
  }
}

/// [sliver], the open commit's rows under its header, its message and its
/// files, growing open from under it as [growth] goes, cut at its foot:
/// as much of them as a view holds, at most, those past it standing once
/// it's whole (motion.md: what opens grows from where it was asked; the
/// coordinator's ruling on A296, round 4: a moving run moves the rows in
/// view). Whole with none.
class _SliverFold extends SingleChildRenderObjectWidget {
  const _SliverFold({
    required this.growth,
    required this.onLaid,
    required Widget sliver,
  }) : super(child: sliver);

  final Animation<double>? growth;

  /// Told where it starts down the rows, and how far it stands open, as
  /// it's laid out.
  final void Function(double top, double extent) onLaid;

  @override
  _RenderSliverFold createRenderObject(BuildContext context) =>
      _RenderSliverFold(growth, onLaid);

  @override
  void updateRenderObject(BuildContext context, _RenderSliverFold fold) => fold
    ..growth = growth
    ..onLaid = onLaid;
}

class _RenderSliverFold extends RenderProxySliver {
  _RenderSliverFold(this._growth, this.onLaid);

  void Function(double top, double extent) onLaid;

  Animation<double>? _growth;
  set growth(Animation<double>? value) {
    if (value == _growth) return;
    if (attached) {
      _growth?.removeListener(markNeedsLayout);
      value?.addListener(markNeedsLayout);
    }
    _growth = value;
    markNeedsLayout();
  }

  @override
  void attach(PipelineOwner owner) {
    super.attach(owner);
    _growth?.addListener(markNeedsLayout);
  }

  @override
  void detach() {
    _growth?.removeListener(markNeedsLayout);
    super.detach();
  }

  /// How far open it stands.
  double get _open => (_growth?.value ?? 1).clamp(0.0, 1.0);

  @override
  void performLayout() {
    final child = this.child!;
    child.layout(constraints, parentUsesSize: true);
    final whole = child.geometry!;
    final open = _open;
    if (whole.scrollOffsetCorrection != null || open >= 1) {
      geometry = whole;
      if (whole.scrollOffsetCorrection == null) {
        onLaid(constraints.precedingScrollExtent, whole.scrollExtent);
      }
      return;
    }
    final extent =
        math.min(whole.scrollExtent, constraints.viewportMainAxisExtent) * open;
    final paint = calculatePaintOffset(constraints, from: 0, to: extent);
    geometry = SliverGeometry(
      scrollExtent: extent,
      paintExtent: paint,
      layoutExtent: paint,
      maxPaintExtent: extent,
      hitTestExtent: paint,
      cacheExtent: calculateCacheOffset(constraints, from: 0, to: extent),
      hasVisualOverflow: true,
    );
    onLaid(constraints.precedingScrollExtent, extent);
  }

  final _clip = LayerHandle<ClipRectLayer>();

  @override
  void paint(PaintingContext context, Offset offset) {
    final geometry = this.geometry;
    if (geometry == null || !geometry.visible) {
      _clip.layer = null;
      return;
    }
    if (_open >= 1) {
      _clip.layer = null;
      return super.paint(context, offset);
    }
    _clip.layer = context.pushClipRect(
      needsCompositing,
      offset,
      Offset.zero & Size(constraints.crossAxisExtent, geometry.paintExtent),
      super.paint,
      oldLayer: _clip.layer,
    );
  }

  @override
  Rect? describeApproximatePaintClip(RenderObject child) => switch (geometry) {
    final geometry? when _open < 1 =>
      Offset.zero & Size(constraints.crossAxisExtent, geometry.paintExtent),
    _ => null,
  };

  @override
  bool hitTestChildren(
    SliverHitTestResult result, {
    required double mainAxisPosition,
    required double crossAxisPosition,
  }) =>
      mainAxisPosition < (geometry?.hitTestExtent ?? 0) &&
      super.hitTestChildren(
        result,
        mainAxisPosition: mainAxisPosition,
        crossAxisPosition: crossAxisPosition,
      );

  @override
  void dispose() {
    _clip.layer = null;
    super.dispose();
  }
}

/// [child], a row of History, as tall as it lays out, but for one that
/// came to stand [from] tall elsewhere, as a commit's row moving between
/// its list and its header's place as it opens or closes: it glides from
/// there to its own height as [clock] goes, cut at its foot or with room
/// under it meanwhile (motion.md: nothing in the view jumps). One that
/// stays as the clock starts again, its [motion] another, glides on from
/// as tall as it stands, rather than from where it came before.
class _Resizes extends SingleChildRenderObjectWidget {
  const _Resizes({
    required this.id,
    required this.from,
    required this.motion,
    required this.clock,
    required this.resizing,
    super.child,
  });

  /// Its row's key, by which [resizing] knows it while it's laid out.
  final Key id;

  /// How tall it stood elsewhere, for a row that comes from there to glide
  /// from.
  final double? from;

  /// How many times [clock] has started from its start.
  final int motion;
  final Animation<double> clock;
  final Map<Key, _RenderResizes> resizing;

  @override
  _RenderResizes createRenderObject(BuildContext context) =>
      _RenderResizes(id, from, motion, clock, resizing);

  @override
  void updateRenderObject(BuildContext context, _RenderResizes resizes) =>
      resizes
        ..clock = clock
        ..startAgain(motion);
}

class _RenderResizes extends RenderProxyBox {
  _RenderResizes(
    this._id,
    this._from,
    this._motion,
    this._clock,
    this._resizing,
  ) : _came = _from;

  final Key _id;
  final Map<Key, _RenderResizes> _resizing;

  /// The height it came from, or stood at as its clock last started again.
  double? _came;

  /// How many times its clock had started from its start as it came, or as
  /// it last glided on.
  int _motion;

  /// As its clock starts from its start again, its [motion] another, it
  /// glides on from as tall as it stands, and grows from there, not from
  /// where it came before (motion.md: nothing in the view jumps).
  void startAgain(int motion) {
    if (motion == _motion) return;
    _motion = motion;
    _from = _stands ?? _from;
    _came = _stands ?? _came;
    markNeedsLayout();
  }

  /// How much taller it stands than it came, or than it stood as its clock
  /// last started again, as last laid out: none for one that came from
  /// nowhere else. Kept as it lays out, for others to read as they lay out.
  double get grown => _grown;
  var _grown = 0.0;

  /// How tall it stood as last laid out, gliding or not: where the row
  /// glides from as it moves again before it stands at its own height.
  /// Kept as it lays out, for its row's next to read as it's built.
  double? get stands => _stands;
  double? _stands;

  /// The height it glides from, as it first lays out, while it does.
  double? _from;

  Animation<double> _clock;
  set clock(Animation<double> value) {
    if (value == _clock) return;
    if (attached) {
      _clock.removeListener(_ticked);
      value.addListener(_ticked);
    }
    _clock = value;
  }

  void _ticked() {
    if (_from != null) markNeedsLayout();
  }

  @override
  void attach(PipelineOwner owner) {
    super.attach(owner);
    _clock.addListener(_ticked);
    _resizing[_id] = this;
  }

  @override
  void detach() {
    _clock.removeListener(_ticked);
    if (identical(_resizing[_id], this)) _resizing.remove(_id);
    super.detach();
  }

  @override
  void performLayout() {
    final child = this.child;
    if (child == null) {
      size = constraints.smallest;
      return;
    }
    child.layout(constraints, parentUsesSize: true);
    final own = child.size.height;
    // From where it came, as it first lays out, while its clock goes; at
    // its own height once the clock rests, or with nothing to glide.
    if (_from case final from? when from == own || !_clock.isAnimating) {
      _from = null;
    }
    final tall = switch (_from) {
      final from? => from + (own - from) * _clock.value,
      null => own,
    };
    size = constraints.constrain(Size(child.size.width, tall));
    _stands = size.height;
    _grown = switch (_came) {
      final came? => size.height - came,
      null => 0,
    };
  }

  final _clip = LayerHandle<ClipRectLayer>();

  @override
  Rect? describeApproximatePaintClip(RenderObject child) =>
      child is RenderBox && size.height < child.size.height
      ? Offset.zero & size
      : null;

  @override
  void paint(PaintingContext context, Offset offset) {
    final child = this.child;
    if (child == null) return;
    if (size.height >= child.size.height) {
      _clip.layer = null;
      return super.paint(context, offset);
    }
    _clip.layer = context.pushClipRect(
      needsCompositing,
      offset,
      Offset.zero & size,
      super.paint,
      oldLayer: _clip.layer,
    );
  }

  @override
  void dispose() {
    _clip.layer = null;
    super.dispose();
  }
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
/// stand open, from under its row to its foot's room ([CodeAside]).
class _FileBoxes extends SingleChildRenderObjectWidget {
  const _FileBoxes({
    required this.layout,
    required this.ground,
    required this.edge,
    required Widget sliver,
  }) : super(child: sliver);

  final CodeLayout layout;
  final Color ground;
  final Color edge;

  @override
  _RenderFileBoxes createRenderObject(BuildContext context) =>
      _RenderFileBoxes(layout, ground, edge);

  @override
  void updateRenderObject(BuildContext context, _RenderFileBoxes boxes) => boxes
    ..codeLayout = layout
    ..ground = ground
    ..edge = edge;
}

class _RenderFileBoxes extends RenderProxySliver {
  _RenderFileBoxes(this._layout, this._ground, this._edge);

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

/// How far down History's view the open file's row, [height] tall, stands
/// pinned, its own [place] scrolled up under the commit's header, [top]
/// tall: right under it, or pushed up under it by its box's foot; none while
/// it isn't pinned.
double? _pinnedAt(
  ({double row, double end})? place,
  double top,
  double height,
) => place != null && place.row < top && place.end > top
    ? math.min(top, place.end - height)
    : null;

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
    final pinnedAt = _pinnedAt(place, top, _of.height);
    _pinned = pinnedAt != null;
    _shows = place == null
        ? null
        : Rect.fromLTRB(0, top, size.width, size.height);
    final y = pinnedAt ?? place?.row ?? top;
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
