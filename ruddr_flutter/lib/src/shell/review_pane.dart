import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/foundation.dart' show listEquals;
import 'package:flutter/gestures.dart' show GestureBinding;
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_hooks/flutter_hooks.dart';
import 'package:hooks_riverpod/hooks_riverpod.dart';
import 'package:ruddr_client/review_notes.dart' show reviewItselfPath;
import 'package:positioned_sliver_list/positioned_sliver_list.dart'
    show ListController;

import '../backend/backend.dart';
import '../backend/keyed_reads.dart';
import '../model/chat.dart' show Chat, ChatId;
import '../model/code_grammar.dart';
import '../model/highlight.dart';
import '../model/page.dart';
import '../model/review.dart';
import '../model/shortcuts.dart';
import '../model/thread.dart' show YourImage;
import '../theme/form_factor.dart';
import '../theme/motion.dart';
import '../theme/palette.dart';
import '../theme/tokens.dart';
import '../widgets/buttons.dart';
import '../widgets/escape_order.dart';
import '../widgets/fold.dart';
import '../widgets/shown_fade.dart';
import '../widgets/glyph.dart';
import '../widgets/popover.dart' show Popover, PopoverAsks;
import '../widgets/whole_pixels.dart';
import 'decision_view.dart' show BackButtonGhost;
import 'decisions_state.dart';
import 'files_state.dart' show FilesTree;
import 'list_groups.dart' show ChangedLines;
import 'margin.dart' show CardShift;
import 'mentions.dart';
import 'page_pane.dart';
import 'pages_state.dart';
import 'read_selection.dart';
import 'code_blame.dart';
import 'code_cursor.dart';
import 'code_layout.dart';
import 'code_path.dart';
import 'code_texts.dart';
import 'code_wrap.dart';
import 'code_peek.dart';
import 'review_code.dart';
import 'review_conversation.dart';
import 'review_go_to.dart';
import 'review_history.dart';
import 'review_list.dart';
import 'review_post.dart';
import 'review_state.dart';
import 'vs_code.dart';
import 'window_keys.dart' show Keys;
import 'time.dart' show clockProvider, dayLabel;
import 'on_its_way.dart';

/// How many columns of the code's type a review keeps for its code beside
/// its list (L278).
const besideColumns = 80;

/// How wide a review's room is once it holds its list beside its code, at
/// [scaler]: the list's column, then the code's gutter, [besideColumns] of
/// its type and its end, at the code's scale, as its lines wrap
/// ([CodeWrap]).
double besideWidthOf(TextScaler scaler) =>
    reviewListWidth +
    (RenderCodeLine.textStart +
            besideColumns * codeAdvanceOf(codeMeasureStyle, scaler) +
            RenderCodeLine.textEnd) *
        codeScale;

/// A review, a page of its chat (review.md, *Round 2: Ruddr's own*; round 2
/// of design page 4, A101), under the side panel's Pages: the page's bar,
/// with what it reviews, Since your review, the notes' switch and Send
/// notes, and Note; then, where the room holds both, docked or given the
/// window, its list in a column at the code's left and the code of what it
/// picked (`#d-chain`; L278); narrower, its list alone, a pick opening its
/// code there, ‹ going back to the list (`#d-docked`).
///
/// A note on lines is a thread of the page, inline under its lines (review.md,
/// *Threads inline*, round 4's p1 B; A151): folded to its line, the one you
/// open whole under them, the code below moving down, one at a time, its
/// lines ringed. A click on its folded line, on its ringed lines or on its
/// row in the list's Threads opens it; Escape, or a click on its card's
/// head, folds it back. Ctrl+click on a line or a drag down the gutter
/// starts one, its box opening under the lines' last line, focused. Note,
/// on the bar, writes one on the review itself, for what belongs to no line
/// (review.md, round 4's *Note*; A159): its box opens first in the list's
/// Threads, focused, and its thread stands in its group there, opening
/// under its row. On the phone its threads stand in the page's sheet, as
/// A103 built them, Note's box at the top of its threads. The
/// review is seen as it first shows; after that, the commits that came
/// since your review are a lens on the bar, and Seen takes them in.
class ReviewPane extends ConsumerStatefulWidget {
  const ReviewPane({
    super.key,
    required this.page,
    required this.expanded,
    this.threads = false,
    required this.shows,
    required this.goes,
    this.active = true,
    this.onBack,
    this.backTip = "Back to the chat's work",
  });

  final PageId page;
  final bool expanded;

  /// Whether its threads stand in the margin, as [SidePanel.pageThreads].
  final bool threads;

  /// What its margin shows, as a page's column does.
  final PageShows shows;

  /// How many times you picked where the page goes: each pick takes the
  /// code to what [shows] names again.
  final int goes;
  final bool active;

  /// Back to where it was opened from, in its bar's first place: the
  /// chat's work behind its Code door, or Code's Work under a project's
  /// Code (A156); null for none. Its tip says where, [backTip].
  final VoidCallback? onBack;
  final String backTip;

  @override
  ConsumerState<ReviewPane> createState() => _ReviewPaneState();
}

/// What a review's peek was asked over: its line's file, at the head its
/// file stood at, that file's folder's in a chat's work ([Review.endsOf]),
/// and what the code showed.
typedef _PeekAt = ({String asked, String head, ReviewShows? shows});

/// The room Post review takes over the phone's list's foot (round 2's
/// `pfoot`): its height and the room under it.
const _phoneFootRoom = 42.0 + 12;

class _ReviewPaneState extends ConsumerState<ReviewPane>
    with TickerProviderStateMixin, CodePeeks<ReviewPane, _PeekAt> {
  /// How far down the code of what shows is, and its rows as laid out
  /// (A133). Each pick scrolls and lays out its own, as the one before
  /// cross-fades out with its own; those are kept until the next pick finds
  /// them gone.
  late CodeLayout _layout = _layoutOf();
  late ScrollController _scroll = _scrollOf(_layout);
  final _scrolls = <(ScrollController, CodeLayout)>[];
  ReviewShows? _scrolled;

  /// Its code's scroll, whose view stops below a file whose lines are on
  /// their way while they wrap, and keeps what it shows as they come
  /// ([CodeScrollController]).
  ScrollController _scrollOf(CodeLayout layout) => CodeScrollController(layout);

  /// The cursor that reads the code (A152), on the view that shows: a new
  /// pick leaves it nowhere. The places of the symbol at it, read as it
  /// comes onto a name, only the newest landing; and the files' whole texts
  /// at their ends, which their brackets and their kept scopes read.
  final _cursor = CodeCursor();
  CodePlaces? _places;
  Object? _placesFor;
  final _texts = CodeTexts();

  /// The places' read, one at a time, by its file's path: landing only
  /// while that file is still at the base and head it was asked at (SPEC
  /// §12.5), as the code's reads do.
  late final _placesRead = KeyedReads<String>(
    (path) => ref.read(reviewProvider(widget.page)).value?.endsOf(path),
  );

  /// Each file's blame the cursor came onto (A153), by its path, at the
  /// ends it was read at; and their reads, each landing only while its file
  /// is still at them.
  final _blames =
      <String, ({({String base, String head}) ends, CodeBlame blame})>{};
  late final _blameReads = KeyedReads<String>(
    (path) => ref.read(reviewProvider(widget.page)).value?.endsOf(path),
  );

  CodeLayout _layoutOf() => CodeLayout();

  /// The code's scroll and rows for [shows], new ones once the pick
  /// changed.
  void _scrollFor(ReviewShows? shows) {
    if (shows == _scrolled) return;
    _scrolled = shows;
    _scrolls.removeWhere((each) {
      if (each.$1.hasClients) return false;
      each.$1.dispose();
      each.$2.dispose();
      return true;
    });
    _scrolls.add((_scroll, _layout));
    _layout = _layoutOf();
    _scroll = _scrollOf(_layout);
    _laidFor = null;
    _cursor.clear();
  }

  /// The note whose folded line the pointer rests on, its lines ringed.
  final _rested = ValueNotifier<String?>(null);

  /// The path bar as built last, and what it's built from: built again
  /// once its file, its symbols or the review's files change, never for
  /// each line the code's top passes on the way (A211); its files' tree
  /// again only once the review's files or their end change.
  ({
    List<ReviewFile> files,
    ReviewFile file,
    CodeSide side,
    List<CodeSymbol> declared,
    List<CodeSymbol> symbols,
    FilesTree tree,
    Widget bar,
  })?
  _pathBar;

  /// The note whose thread stands open inline, the one the panel shows,
  /// given the window or docked; and the threads whose growth moves now, by
  /// their notes, a new note's box by none, each on the code's one clock
  /// (motion.md, *The review*: a thread under its lines opens down from its
  /// folded line, and folds back up into it).
  String? _threadOpen;
  final _threadsMoving = <String?>{};

  /// The note the panel showed last, as a click on a thread's row or its
  /// lines picks it: a change of it opens that thread, or folds the open
  /// one for none (review/p5 D: open is its own state, never read again
  /// from the panel's selection).
  String? _shownBefore;

  /// The thread you're in (review/p5 D), from your click on its row or its
  /// lines until any action that takes you out of it: you fold it, click
  /// outside its card or leave its file. While you're in it, what the
  /// review reads waits ([reviewHoldProvider]), nothing on screen moving.
  String? _inThread;

  /// Whether the pointer that went down last went down in an open card,
  /// as the window's route hears it after the card does ([_pointerDown]).
  bool _downInCard = false;

  /// What holds what the review reads while you're in a thread.
  late final _hold = ref.read(reviewHoldProvider(widget.page).notifier);

  /// The files whose pile of outdated threads at their foot stands open,
  /// by their paths (A196; review.md, *A GitHub thread*), each opening or
  /// folding on the code's one clock: a pile opens down from its line as
  /// the code below glides down, and folds back up into it, as a thread
  /// inline does (motion.md, *The review*).
  final _pilesOpen = <String>{};

  /// What the code went to last, whose lines flash as [_pulse] goes,
  /// settled at rest (motion.md, *The review*: going to a change pulses
  /// it; A136): a change, or lines around the changes.
  ({String? change, CodeLines? lines})? _pulsed;
  late final _pulse = AnimationController(vsync: this, value: 1);
  late final _pulseCurved = Motion.curved(_pulse);

  /// The folds opened, their lines by their keys, the head they were read
  /// at, and their tokens, as their language's server and their grammar
  /// read them (A129); those being read; and the last opened, growing open
  /// (S117; motion.md, as a fold opens).
  final _opened =
      <
        String,
        ({
          List<String> lines,
          String head,
          String path,
          CodeSide side,
          CodeTokens tokens,
          CodeTokens colours,
        })
      >{};
  final _reading = <String>{};
  final _failed = <String, ViewFailed>{};
  String? _growing;

  /// The folded files whose lines were read as they opened (S160, S202),
  /// read by their grammars before they open, by their one change's id,
  /// which keys its content; and those being read.
  final _folded = <String, ReviewFile>{};
  final _foldedReading = <String>{};

  /// The generated file shown alone that the code opened by itself, as a
  /// click on its row asks, and its change: each pick, and each new head
  /// that changes it, once.
  (ReviewShows?, String?)? _generatedShown;

  /// What the code shows, as the last build read it, which a peek stands
  /// over ([CodePeeks]; A102).
  ReviewShows? _shown;
  late final _foldIn = AnimationController(vsync: this, value: 1)
    ..addStatusListener(_grown);

  /// The files whose lines are on their way (S224), by their paths, each
  /// timed to the line of what's on its way showing; those whose line has
  /// shown; and those whose lines came after it did, each fading in where
  /// it stood on a clock of its own, so that lines coming later never start
  /// another's over (loading.md: what comes sooner shows at once;
  /// motion.md).
  final _readingTimers = <String, Timer>{};
  final _readingShown = <String>{};
  final _linesFades =
      <String, ({AnimationController fade, CurvedAnimation curved})>{};
  late final _foldInCurved = Motion.curved(_foldIn);

  /// The accepted changes whose diff you showed again (show diff), and the
  /// folded files you opened, by their keys; the changes whose diff folds
  /// away or opens back now, as a mark or show diff moves it (motion.md,
  /// *The review*; round 4's *A check on each change*), each from when it
  /// was asked on the code's one clock, so that one asked while another
  /// moves leaves that one moving where it was (A133).
  final _unfolded = <String>{};
  final _foldingNow = <String>{};

  /// The changes whose mark moves now, their lines' light moving with it.
  final _markingNow = <String>{};
  late final _clock = CodeClock(this);

  /// Bumped each time what the rows are made of changes beyond the review
  /// and the marks: a fold opened, a change unfolded, a folded file read.
  var _rowsVersion = 0;

  /// What the code goes on to once the lines it goes to show
  /// ([_goToLines]): once the fold over them has grown open, or, [file],
  /// once their file shows; only while [read], begun as it waits, lands
  /// ([_reads]).
  ({VoidCallback again, KeyedRead<Object> read, bool file})? _onceShown;

  /// What the code goes on to once the lines of the file at [path] come,
  /// read as it shows (S224; [_goToLines]): only while [read], begun as it
  /// waits, lands ([_reads]).
  ({String path, VoidCallback again, KeyedRead<Object> read})? _onceRead;

  /// The view's one count now ([ReviewPlace.view]).
  int get _view => ref.read(reviewPlaceProvider(widget.page)).view;

  @override
  Object? get peekView => _view;

  /// What the code reads, and goes on to, by what each is for (SPEC
  /// §12.5): a fold's lines or a folded file's, each landing only while
  /// the view is the one it began under ([ReviewPlace.view]) and its file
  /// still at the base and head it was read at; what the code goes on to
  /// once the lines it goes to show, only under that view; and a fold's
  /// colours, read after its text, only while the fold holds that text.
  late final _reads = KeyedReads<Object>(
    (read) => switch (read) {
      (colours: final String fold) => _opened[fold]?.lines,
      (lines: _, path: final String path) => (
        view: _view,
        ends: ref.read(reviewProvider(widget.page)).value?.endsOf(path),
      ),
      _ => _view,
    },
  );

  /// The peek opening, closing, following a name or going back in it
  /// changes what the review shows: the view counts it.
  @override
  void peekShowsAnew() =>
      ref.read(reviewPlaceProvider(widget.page).notifier).peekChanged();

  /// The lines a new note takes, kept as its box folds away, or whether
  /// it's on the review itself ([_newOnItself]), none; whether it is being
  /// written, and the commit it's written on: the head as it started, or
  /// the base for lines a change removed.
  CodeLines? _new;
  bool _newOnItself = false;
  String? _newAt;
  bool _composing = false;
  String? _refusal;
  final _focus = FocusNode();

  /// Note's asks for its box at the top of the phone's sheet, which take
  /// the sheet's list there and give the box [_focus] there.
  late final _noteAsks = NoteAsks(_focus);

  /// The code's, which hears Space once you clicked in it.
  final _codeFocus = FocusNode();

  /// What the review holds: Ctrl K opens Go to from anywhere in it.
  final _paneFocus = FocusNode(
    debugLabel: 'The review',
    canRequestFocus: false,
    skipTraversal: true,
  );

  /// What opens Go to over the window, and what its box opens with: none
  /// for Ctrl K, ? for every key (A155).
  final _goToAsks = PopoverAsks();

  /// Whether Go to is open: what it picks once it's closing, as a read that
  /// Enter waited for lands, opens nothing.
  var _goToShown = false;
  var _goToTyped = '';

  /// How many times Go to opened: each opening is a sheet of its own, with
  /// none of what the one before it held, a reopening as it closes too.
  var _goToOpenings = 0;

  late final VoidCallback _leaveEscapes = EscapeOrder.join(_escape);

  /// Whether the first look said Seen.
  bool _sawFirst = false;

  /// The rows the code laid out, where each starts (A133), and how wide it
  /// was; and the rows as they come to rest, where a pick scrolls to.
  List<CodeRow> get _rows => _layout.rows;
  List<CodeRow> get _settled => _layout.settled;

  /// What the code's language reads of it, as the last build read it
  /// (A102), and what it was read from.
  CodeLanguage _language = CodeLanguage.none;
  Object? _languageFor;

  /// What the review's sections and its rows were last made of, which a
  /// build makes them again only once it changes, never for a frame of a
  /// motion (A133).
  Object? _sectionsFor;
  List<ReviewSection> _sections = const [];
  Object? _laidFor;

  /// The goes it went for last: the place's, and the panel's.
  int _wentFor = -1;
  int _pageWentFor = -1;

  @override
  void initState() {
    super.initState();
    // A pointer down anywhere in the window, the chat's composer beside a
    // docked review included, outside the open card takes you out of its
    // thread (review/p5 D).
    GestureBinding.instance.pointerRouter.addGlobalRoute(_pointerDown);
    _leaveEscapes;
    _cursor.addListener(_cursorMoved);
    _texts.addListener(_textsCame);
    if (widget.expanded) _takeKeys();
  }

  /// Given the window, the review takes the keys, in its code, unless what
  /// stands in it has them already: Ctrl K, j and k work at once, with no
  /// click on the code first (A155's round 1).
  void _takeKeys() => WidgetsBinding.instance.addPostFrameCallback((_) {
    if (!mounted || _paneFocus.hasFocus) return;
    _codeFocus.requestFocus();
  });

  /// A file's text came: its brackets and kept scopes draw.
  void _textsCame() {
    if (mounted) setState(() {});
  }

  /// The cursor moved: the places of the name it's on are read, as its
  /// language's server marks them, and those of a name it left go.
  void _cursorMoved() {
    final at = _cursor.at;
    final index = at == null ? null : _layout.indexOf(at.row);
    final row = index == null ? null : _layout.rows[index];
    final review = ref.read(reviewProvider(widget.page)).value;
    if (at == null || row is! CodeLine || review == null) {
      return _placesGone();
    }
    _readBlame(row.file, review);
    final side = sideOf(row.line);
    final number = numberAt(row.line, side);
    final name = _layout.lines
        .tokensOf(_language, row)
        .where(
          (token) =>
              token.kind.isName &&
              token.start <= at.offset &&
              at.offset <= token.end,
        )
        .firstOrNull;
    final lacks =
        review.code[row.file.path]?.lacks.contains(CodePart.places) ?? false;
    if (number == null || name == null || row.file.generated || lacks) {
      return _placesGone();
    }
    final path = pathAt(row.file, side);
    // At its file's ends as they stand: a new commit asks again.
    final asked = (
      path,
      side,
      number,
      name.start,
      review.endsOf(row.file.path),
    );
    if (asked == _placesFor) return;
    _placesFor = asked;
    if (_places != null) setState(() => _places = null);
    _placesRead.dropAll();
    final read = _placesRead.begin(row.file.path);
    unawaited(
      ref
          .read(backendProvider)
          .reviewPlaces(widget.page, path, side, number, name.start)
          .then((places) {
            if (!mounted || !read.lands) return;
            read.end();
            setState(() => _places = (path: path, side: side, places: places));
          }, onError: (Object _) => read.end()),
    );
  }

  /// [file]'s blame at its folder's head, read once for each head it's at
  /// as the cursor comes onto it (S199). One read as its folder moved comes
  /// as none, and one of a head the review hasn't come to yet, as git moved
  /// on before the review's stream told it, is of another head (SPEC
  /// §12.5): neither is kept, and it's read again once the review comes at
  /// the new head.
  void _readBlame(ReviewFile file, Review review) {
    final ends = review.endsOf(file.path);
    if (_blames[file.path]?.ends == ends || _blameReads.reading(file.path)) {
      return;
    }
    final read = _blameReads.begin(file.path);
    unawaited(
      ref.read(backendProvider).reviewBlame(widget.page, file.path).then((
        blame,
      ) {
        if (!mounted || !read.lands) return;
        read.end();
        if (blame == null || blame.head != ends.head) return;
        setState(() => _blames[file.path] = (ends: ends, blame: blame));
      }, onError: (Object _) => read.end()),
    );
  }

  /// The blame [row], the cursor's line, ends with (round 4's *Blame on the
  /// cursor's line*): its commit's, as its file's blame at the head names
  /// it, its card's button opening it as a row of History does where the
  /// review lists it. None for a removed line, which the head doesn't hold,
  /// nor before its blame is read. Its room is its words' at [scaler].
  CodeCursorEnd? _blameOf(CodeLine row, TextScaler scaler) {
    final number = row.line.newLine;
    final review = ref.read(reviewProvider(widget.page)).value;
    final kept = _blames[row.file.path];
    if (number == null ||
        review == null ||
        kept == null ||
        kept.ends != review.endsOf(row.file.path)) {
      return null;
    }
    final commit = kept.blame.on(number);
    if (commit == null) return null;
    final listed = commit.uncommitted
        ? null
        : review.commitOf(row.file.commitKey(commit.sha));
    final (:room, :lead) = CodeBlameEnd.roomOf(
      commit,
      ref.read(clockProvider).now(),
      scaler,
    );
    return (
      end: CodeBlameEnd(
        commit: commit,
        onHistory: switch (listed) {
          final listed? =>
            () => ref
                .read(reviewPlaceProvider(widget.page).notifier)
                .showHistory(commit: listed.id),
          null => null,
        },
      ),
      room: room,
      lead: lead,
    );
  }

  /// The cursor is on no name: no places show, and none read lands.
  void _placesGone() {
    _placesFor = null;
    _placesRead.dropAll();
    if (_places != null && mounted) setState(() => _places = null);
  }

  /// [file]'s whole text at [side], once read; its read begun once its
  /// text came (S172).
  CodeText? _textOf(ReviewFile file, CodeSide side) {
    final review = ref.read(reviewProvider(widget.page)).value;
    final lines = review?.linesAt(file, side);
    final blob = file.blobAt(side);
    if (lines == null || blob == null) return null;
    return _texts.of(blob, lines, grammarOf(pathAt(file, side)));
  }

  /// The symbols [file] declares at [side], as its language's server read
  /// them (S198).
  List<CodeSymbol> _symbolsOf(ReviewFile file, CodeSide side) =>
      ref
          .read(reviewProvider(widget.page))
          .value
          ?.code[file.path]
          ?.symbolsAt(side) ??
      const [];

  /// Goes to [where], a kept scope's line or a symbol's, the cursor on its
  /// name once the code shows it, a fold over it opening first. One before
  /// its file's first change or past its last, which the code doesn't show
  /// ([reachedIn]), opens in the peek, as a definition there does (A136).
  void _goToWhere(CodeWhere where) {
    _codeFocus.requestFocus();
    final lines = (
      file: pathAt(where.file, where.side),
      first: where.line,
      last: where.line,
      side: where.side,
    );
    if (!reachedIn(_heldOf(where.file), lines)) return _peekWhere(where);
    void go() {
      _goToLines(lines, again: go);
      final row = _layout.rows.where((row) => isIn(row, lines)).firstOrNull;
      if (row != null) _cursor.put((row: row.id, offset: where.offset ?? 0));
    }

    go();
  }

  /// Opens [where], a symbol's line the code doesn't show, in the peek
  /// under the line the code reads from ([CodeCursor.where]), its lines
  /// around it from its file's text, as a definition's.
  void _peekWhere(CodeWhere where) {
    final start = where.offset ?? 0;
    final name =
        symbolNamedAt(
          _symbolsOf(where.file, where.side),
          where.line,
          start,
        )?.name ??
        '';
    final text = _textOf(where.file, where.side)?.lines;
    _peekPlace((
      path: pathAt(where.file, where.side),
      side: where.side,
      line: where.line,
      start: start,
      length: name.length,
      text: text != null && where.line <= text.length
          ? text[where.line - 1]
          : '',
    ), name);
  }

  /// Opens [place], [name]'s, in the peek under the line the code reads
  /// from ([CodeCursor.where]), the cursor's or the top's, its lines read as
  /// a definition's are: one of a review's file the code doesn't show, or
  /// of a file of the repository the review doesn't change, as Go to finds
  /// them (A155). None while the code shows no line.
  void _peekPlace(ReviewDefinition place, String name) {
    final review = ref.read(reviewProvider(widget.page)).value;
    final from = _cursor.where.value;
    if (review == null || from == null) return;
    final fromLines = (
      file: pathAt(from.file, from.side),
      first: from.line,
      last: from.line,
      side: from.side,
    );
    final under = _layout.rows
        .whereType<CodeLine>()
        .where((row) => isIn(row, fromLines))
        .firstOrNull;
    if (under == null) return;
    unawaited(
      askPeek(
        under,
        name,
        (
          asked: under.file.path,
          head: review.endsOf(under.file.path).head,
          shows: _shown,
        ),
        (ask) => peekDefinitionOf(place, ask),
        onShown: () => revealPeek(_layout, _scroll, _list),
      ),
    );
  }

  /// Opens what Go to found, [pick] (A155): a symbol of a review's file, or
  /// a line of one holding your words, the code going to it, the cursor on
  /// its name or the words; one of a file the review doesn't change in the
  /// peek, as a definition there opens; a file shown in the code; a thread
  /// inline at its lines, as Threads' row opens it.
  void _goTo(GoToPick pick) {
    final places = ref.read(reviewPlaceProvider(widget.page).notifier);
    void goToPlace(ReviewDefinition place, String name) {
      if (_fileOf(place) case final file?) {
        return _goToWhere((
          file: file,
          side: place.side,
          line: place.line,
          offset: place.start,
        ));
      }
      _peekPlace(place, name);
    }

    switch (pick) {
      case GoToSymbol(:final symbol):
        goToPlace(symbol.place.place, symbol.name);
      case GoToLine(:final place):
        goToPlace(
          place,
          place.text.substring(place.start, place.start + place.length),
        );
      case GoToFile(:final path):
        final review = ref.read(reviewProvider(widget.page)).value;
        if (review?.files.any((file) => file.path == path) ?? false) {
          _codeFocus.requestFocus();
          places.showFile(path);
        } else {
          // A file the review doesn't change, from its first line (S209).
          _peekPlace((
            path: path,
            side: CodeSide.head,
            line: 1,
            start: 0,
            length: 0,
            text: '',
          ), path.split('/').last);
        }
      case GoToThread(:final note):
        ref.read(sidePanelProvider.notifier).showOnPage(PageNoteShows(note.id));
    }
  }

  /// Opens Go to over the window, [typed] in its box: none for Ctrl K, ? for
  /// every key (A155).
  void _openGoTo(String typed) {
    if (ref.read(reviewProvider(widget.page)).value == null) return;
    if (_goToShown) return;
    _goToTyped = typed;
    _goToOpenings++;
    _goToAsks.ask();
  }

  /// Ctrl K, ⌘K on macOS, wherever the keys are in the review, its typing
  /// boxes included, as the window's keys are (A155's answer 1).
  KeyEventResult _goToKey(FocusNode node, KeyEvent event) {
    if (event is! KeyDownEvent ||
        !Keys.goTo.accepts(event, HardwareKeyboard.instance)) {
      return KeyEventResult.ignored;
    }
    _openGoTo('');
    return KeyEventResult.handled;
  }

  /// c, from the code: a note on the cursor's lines, the selection's while
  /// it has one, else the cursor's line; with no cursor, on the first line
  /// of [front], the change in front of you (A155's answer 8).
  void _noteAtCursor(String? front) {
    final rows = _layout.rows;
    final range = _cursor.rangeIn(_layout);
    final at = _cursor.at;
    final (int, int)? span = switch ((range, at)) {
      ((:final first, :final last, from: _, to: _), _) => (first, last),
      (null, final at?) => switch (_layout.indexOf(at.row)) {
        final index? => (index, index),
        null => null,
      },
      _ => switch (rows.indexWhere(
        (row) => row is CodeLine && row.change?.id == front,
      )) {
        final index when front != null && index >= 0 => (index, index),
        _ => null,
      },
    };
    if (span == null) return;
    if (linesOfRows(rows, span.$1, span.$2) case final lines?) {
      _startNote(lines);
    }
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _foldIn.duration = Motion.of(context).medium;
    for (final (:fade, curved: _) in _linesFades.values) {
      fade.duration = Motion.of(context).medium;
    }
    _pulse.duration = Motion.of(context).long;
    pacePeek();
    if (!_listOpenSet) {
      _listOpenSet = true;
      _listOpen = _phone && widget.shows is! PageList;
      _threadOpen = _phone ? null : _focusedNote;
      _shownBefore = _threadOpen;
      if (_threadOpen case final open?) _enterThread(open);
      _followSheet();
    }
  }

  @override
  void didUpdateWidget(ReviewPane oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.expanded && !oldWidget.expanded) _takeKeys();
    // Given the window or docked again, the list stands as each has it.
    if (widget.expanded != oldWidget.expanded) _listChosen = null;
    // What's picked for it to show opens in the phone's sheet, as on a
    // page.
    if (widget.goes != oldWidget.goes) {
      _listOpen = _phone && widget.shows is! PageList;
    } else if (widget.shows != oldWidget.shows) {
      _showNoteWhole();
    }
    // A note the panel picks to show, as a click on a thread's row or its
    // lines does, opens its thread inline, the one open before folding
    // back; the list picked folds it (review/p5 D).
    final shown = _phone ? null : _focusedNote;
    if (shown != _shownBefore) {
      _shownBefore = shown;
      _openInline(shown);
    } else if (widget.goes != oldWidget.goes &&
        shown != null &&
        shown == _threadOpen) {
      // Its row clicked again takes you back into the thread open.
      _enterThread(shown);
    }
    _followSheet();
  }

  /// On the phone, you're in the thread the sheet shows, from its pick
  /// until the sheet goes back to its list or away (review/p5 D), as on
  /// the desktop from a pick until you leave it.
  void _followSheet() {
    if (!_phone) return;
    final shown = _listOpen ? _focusedNote : null;
    if (shown == _inThread) return;
    _leaveThread();
    if (shown != null) _enterThread(shown);
  }

  /// Opens [open]'s thread inline, the one open before folding back, or
  /// folds it for none; you're in the one it opens, and leave the one it
  /// folds (review/p5 D).
  void _openInline(String? open) {
    if (open == _threadOpen) return;
    final was = _threadOpen;
    _threadOpen = open;
    if (was != null) _growThread(was, to: 0);
    if (open != null) {
      _growThread(open, to: 1);
      _openPileOf(open);
      _enterThread(open);
    } else {
      _leaveThread();
    }
  }

  /// You're in [note]'s thread, open (review/p5 D): what the review reads
  /// from now on waits until you leave it.
  void _enterThread(String note) {
    _inThread = note;
    _hold.hold();
  }

  /// You leave the thread you were in, if any (review/p5 D): what the
  /// review read meanwhile goes in, the thread going to its new place and
  /// the code staying where you are.
  void _leaveThread() {
    if (_inThread == null) return;
    _inThread = null;
    _hold.release();
  }

  /// A pointer went down in the window: on the desktop, one outside the
  /// open card, the pane's or not, takes you out of the thread you were in
  /// (review/p5 D). The card hears it first, as the window routes a
  /// pointer's events after those it hit.
  void _pointerDown(PointerEvent event) {
    if (event is! PointerDownEvent) return;
    if (!_downInCard && _inThread != null && !_phone) _leaveThread();
    _downInCard = false;
  }

  /// Whether what the code shows now, [shows], keeps you in the thread you
  /// were in: its own file, as its lines or its pile stand in it; anything
  /// else takes you out of it (review/p5 D).
  bool _keepsThread(ReviewShows? shows) {
    final note = _notes.where((each) => each.id == _inThread).firstOrNull;
    if (note == null) return false;
    final review = ref.read(reviewProvider(widget.page)).value;
    final file =
        codeLinesOf(note, review)?.file ?? _pileFileIn(note.id, review)?.path;
    return shows is ReviewFileShows && shows.path == file;
  }

  /// The file whose foot [note] piles at, outdated ([outdatedFileOf]), in
  /// the review last read; none on the phone, whose threads stand in its
  /// sheet.
  ReviewFile? _pileFileOf(String? note) =>
      _pileFileIn(note, ref.read(reviewProvider(widget.page)).value);

  /// The file whose foot [note] piles at in [review], as [_pileFileOf].
  ReviewFile? _pileFileIn(String? note, Review? review) {
    if (_phone) return null;
    final found = _notes.where((each) => each.id == note).firstOrNull;
    if (found == null) return null;
    return outdatedFileOf(found, review);
  }

  /// Where [note]'s thread stands in [review] (A196): in its file's pile,
  /// by the pile's id ([pileIdOf]); under its row in Threads
  /// ([opensUnderItsRow]); or on its lines; none for a note it doesn't
  /// hold.
  Object? _placeIn(String note, Review review) {
    final found = _notes.where((each) => each.id == note).firstOrNull;
    if (found == null) return null;
    if (_pileFileIn(note, review) case ReviewFile(:final path)) {
      return pileIdOf(path);
    }
    if (opensUnderItsRow(found, review)) return #underItsRow;
    return codeLinesOf(found, review);
  }

  /// Opens the pile at the foot of the file at [path], or folds it, as a
  /// click on it does: folding the one the open thread stands in folds the
  /// thread, which you leave (review/p5 D), and a folded thread stays
  /// folded whatever the commit.
  void _togglePile(String path) {
    final open = !_pilesOpen.contains(path);
    if (!open && _pileFileOf(_threadOpen)?.path == path) {
      ref.read(sidePanelProvider.notifier).focusOnPage(const PageList());
    }
    _movePile(path, open: open);
  }

  /// Opens the pile [note] stands in, outdated, as its thread opens.
  void _openPileOf(String note) {
    if (_pileFileOf(note) case final file?) _movePile(file.path, open: true);
  }

  /// Opens the pile at the foot of the file at [path], or folds it, as
  /// [open] says, from where it stands, on the code's one clock; at once
  /// under reduced motion.
  void _movePile(String path, {required bool open}) {
    if (_pilesOpen.contains(path) == open) return;
    if (open) {
      _pilesOpen.add(path);
    } else {
      _pilesOpen.remove(path);
    }
    final growth = _clock.move(
      ('pile', path),
      from: open ? 0 : 1,
      to: open ? 1 : 0,
      duration: Motion.of(context).medium,
    );
    // At its end the code is laid out at rest again.
    if (growth.isAnimating) {
      growth.addStatusListener((status) {
        if (status.isAnimating || !mounted) return;
        setState(() {});
      });
    }
    if (mounted) setState(() {});
  }

  /// How far the pile at the foot of the file at [path] stands open: moving
  /// on the code's clock, else open or folded as it rests.
  Animation<double> _pileShown(String path) =>
      _clock.of(('pile', path)) ?? _pileRest(path);

  Animation<double> _pileRest(String path) => _pilesOpen.contains(path)
      ? kAlwaysCompleteAnimation
      : kAlwaysDismissedAnimation;

  /// Each file's outdated threads, piled at its foot (A196): its open
  /// ones, and the one the panel shows or that moves whatever it stands,
  /// in their thread's order; none on the phone, whose threads stand in
  /// its sheet.
  List<CodePileAt> _piles(Review? review, List<PageNote> notes) {
    if (_phone || review == null) return const [];
    final held = <String, List<CodeThreadAt>>{};
    for (final note in notes) {
      if (!note.open &&
          note.id != _threadOpen &&
          !_threadsMoving.contains(note.id)) {
        continue;
      }
      final file = outdatedFileOf(note, review);
      final written = reviewLinesOf(note.path);
      if (file == null || written == null) continue;
      (held[file.path] ??= []).add((
        note: note.id,
        // Its lines as they were, which no line of the code is now.
        lines: (
          file: written.file,
          first: written.first,
          last: written.last,
          side: CodeSide.head,
        ),
        growth: _growthOf(note.id),
      ));
    }
    return [
      for (final MapEntry(key: path, value: threads) in held.entries)
        (
          file: path,
          threads: threads,
          open: _pilesOpen.contains(path),
          shown: _pileShown(path),
        ),
    ];
  }

  /// Whether [note] is on the review itself, on no lines (S206).
  bool _onItself(String note) =>
      switch (_notes.where((each) => each.id == note).firstOrNull) {
        final found? => onReviewItself(found.path),
        null => false,
      };

  /// Whether [note]'s thread opens under its row in the list's Threads:
  /// one on the review itself, on no lines (S206), but a PR's, or one
  /// outdated whose file left the review (A196; [opensUnderItsRow]).
  bool _underItsRow(String note) =>
      switch (_notes.where((each) => each.id == note).firstOrNull) {
        final found? => opensUnderItsRow(
          found,
          ref.read(reviewProvider(widget.page)).value,
        ),
        null => false,
      };

  /// The thread open the list was last shown for, as it opened, and the
  /// pick that opened it ([ReviewPane.goes]): each pick of where the page
  /// goes shows it again ([_showItsThread]).
  (String?, int)? _threadShown;

  /// The list on Threads, shown, once the thread open, [_threadOpen], is
  /// one on the review itself, or one outdated whose file left the review,
  /// which opens there under its row, as one on lines opens under its
  /// lines, whatever opened it, each time it does; as [notes] have it. A
  /// PR's on the review itself opens at Conversation's top instead, which
  /// shows (review.md, *Note*), once the review is in to say it's a PR's.
  void _showItsThread(List<PageNote> notes) {
    final open = _threadOpen;
    final shown = (open, widget.goes);
    if (shown == _threadShown) return;
    final note = notes.where((each) => each.id == open).firstOrNull;
    if (open != null && note == null) return;
    // Where it opens waits for the review, whose source says it.
    if (note != null &&
        onReviewItself(note.path) &&
        !ref.read(reviewProvider(widget.page)).hasValue) {
      return;
    }
    _threadShown = shown;
    if (note == null) return;
    final under = opensUnderItsRow(
      note,
      ref.read(reviewProvider(widget.page)).value,
    );
    if (!under && !onReviewItself(note.path)) return;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted || _threadOpen != open) return;
      under ? _showUnderItsRow() : _showItselfThreads();
    });
  }

  /// The card open under its row in the list's Threads, which the list
  /// takes you to ([_showUnderItsRow]).
  final _underItsRowKey = GlobalKey(debugLabel: 'under its row');

  /// Turns the list to Threads and takes it to the thread open under its
  /// row there, the least scroll that shows its card whole, as the keys
  /// move a list's row into sight ([KeptInSight]), once it stands there.
  void _showUnderItsRow() {
    _showThreads();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      final card = _underItsRowKey.currentContext;
      if (!mounted || card == null) return;
      for (final policy in [
        ScrollPositionAlignmentPolicy.keepVisibleAtEnd,
        ScrollPositionAlignmentPolicy.keepVisibleAtStart,
      ]) {
        unawaited(Scrollable.ensureVisible(card, alignmentPolicy: policy));
      }
    });
  }

  /// Whether the review is a PR's, whose threads on the review itself, and
  /// Note's box, stand at Conversation's top (S258; review.md, *Note*).
  bool get _ofPull =>
      ref.read(reviewProvider(widget.page)).value?.ofPull ?? false;

  /// Shows where the threads on the review itself stand: Conversation, a
  /// PR's, else the list on Threads.
  void _showItselfThreads() {
    if (!_ofPull) return _showThreads();
    final places = ref.read(reviewPlaceProvider(widget.page).notifier);
    if (ref.read(reviewPlaceProvider(widget.page)).shows
        is! ReviewConversationShows) {
      places.showConversation();
    }
    _foldBesideChat();
  }

  /// Turns the list to Threads and shows it, beside the code given the
  /// window, in the code's place beside a chat.
  void _showThreads() {
    ref.read(reviewPlaceProvider(widget.page).notifier).pick(ReviewKey.threads);
    if (!_listShown) setState(() => _listChosen = true);
  }

  /// The note the panel shows, as its thread opens; none for its list.
  String? get _focusedNote => switch (widget.shows) {
    PageNoteShows(:final note) => note,
    _ => null,
  };

  /// Opens [note]'s thread inline, [to] 1, or folds it, 0, a new note's box
  /// by none, from where it stands, on the code's one clock; at once under
  /// reduced motion. A new note's box gone, what it took goes too.
  void _growThread(String? note, {required double to}) {
    final growth = _clock.move(
      ('thread', note),
      from: 1 - to,
      to: to,
      duration: Motion.of(context).medium,
    );
    if (growth.isAnimating) {
      _threadsMoving.add(note);
      growth.addStatusListener((status) {
        if (status.isAnimating || !mounted) return;
        if (note == null && to == 0) _composerGone();
        setState(() {});
      });
    } else if (note == null && to == 0) {
      _composerGone();
    }
  }

  /// How far each thread inline has grown, by its note: moving on the
  /// code's clock, else open while the panel shows it, or a new note's box
  /// while it's written.
  Animation<double> _growthOf(String? note) =>
      _clock.of(('thread', note)) ?? _restOf(note);

  /// How far a thread inline stands grown at rest: open while the panel
  /// shows it, or a new note's box while it's written; folded else.
  Animation<double> _restOf(String? note) =>
      (note == null ? _composing : note == _threadOpen)
      ? kAlwaysCompleteAnimation
      : kAlwaysDismissedAnimation;

  /// The threads inline in the code, given the window or docked, each under
  /// its lines (review.md, *Threads inline*; A151): every open note's, the
  /// one the panel shows or that moves whatever it stands, and a new note's
  /// box while it's written or folds away; none on the phone, whose threads
  /// stand in its sheet.
  List<CodeThreadAt> _inlineThreads(Review? review, List<PageNote> notes) {
    if (_phone || review == null) return const [];
    _threadsMoving.removeWhere((note) => _clock.of(('thread', note)) == null);
    return [
      for (final note in notes)
        if (note.open ||
            note.id == _threadOpen ||
            _threadsMoving.contains(note.id))
          if (codeLinesOf(note, review) case final lines?)
            (note: note.id, lines: lines, growth: _growthOf(note.id)),
      if (_new case final lines?)
        (note: null, lines: lines, growth: _growthOf(null)),
    ];
  }

  /// What a thread inline shows ([ReviewThreadInline]): a note's folded
  /// line, the pointer resting on it ringing its lines, a click opening it;
  /// and, while it stands open or moves, its card whole, its words
  /// selectable, a click on its head folding it; or a new note's box, for
  /// [agent], under the lines it takes.
  Widget _threadOf(CodeThread thread, {required String? agent}) {
    final panel = ref.read(sidePanelProvider.notifier);
    final id = thread.note;
    if (id == null) {
      final lines = thread.lines;
      return ReviewThreadInline(
        growth: thread.growth,
        fold: const SizedBox.shrink(),
        card: _newNoteCard(
          agent: agent,
          element: reviewLinesLabel(
            reviewPathOf(lines.file, lines.first, lines.last),
          ),
        ),
      );
    }
    final note = _notes.where((each) => each.id == id).firstOrNull;
    if (note == null) return const SizedBox.shrink();
    final open = id == _threadOpen || _threadsMoving.contains(id);
    return MouseRegion(
      onEnter: (_) => _rested.value = id,
      onExit: (_) {
        if (_rested.value == id) _rested.value = null;
      },
      child: ReviewThreadInline(
        growth: thread.growth,
        fold: NoteFold(
          page: widget.page,
          note: note,
          onOpen: () => panel.focusOnPage(PageNoteShows(id)),
        ),
        card: !open ? null : _cardOf(note),
      ),
    );
  }

  /// [note]'s card whole, open where its thread stands, its words
  /// selectable, a click on its head folding it; a pointer down in it keeps
  /// you in its thread (review/p5 D).
  Widget _cardOf(PageNote note) => Listener(
    onPointerDown: (_) => _downInCard = true,
    child: ReadSelection(
      child: NoteCard(
        page: widget.page,
        note: note,
        whole: true,
        active: widget.active,
        focused: true,
        onFocus: () {},
        onShowVersion: () {},
        onHead: () =>
            ref.read(sidePanelProvider.notifier).focusOnPage(const PageList()),
      ),
    ),
  );

  /// The thread of [note], on the review itself, open under its row in the
  /// list's Threads, the room above and under it a thread inline has.
  Widget _cardInList(PageNote note) => ReviewThreadInline(
    key: _underItsRowKey,
    growth: kAlwaysCompleteAnimation,
    fold: const SizedBox.shrink(),
    card: _cardOf(note),
  );

  /// The box of a new note, for [agent], on what [element] names, focused:
  /// under the lines it takes, first in the list's Threads for one on the
  /// review itself, or in the phone's sheet, not [boxed] there for one on
  /// lines.
  Widget _newNoteCard({
    Key? key,
    required String? agent,
    required String element,
    bool boxed = true,
  }) => NewNoteCard(
    key: key,
    page: widget.page,
    agent: agent,
    element: element,
    name: null,
    focus: _focus,
    refusal: _refusal,
    ready: _canSend,
    onSend: _send,
    onNotSent: _notSent,
    onClose: _closeComposer,
    boxed: boxed,
  );

  /// The box of a new note on the review itself, first in the list's
  /// Threads while it's written.
  Widget _newOnItselfInList(String? agent) => ReviewThreadInline(
    growth: kAlwaysCompleteAnimation,
    fold: const SizedBox.shrink(),
    card: _newNoteCard(
      agent: agent,
      element: reviewLinesLabel(reviewItselfPath),
    ),
  );

  /// The note focused where its card stands, its lines showing, shows all
  /// of them ([_foldingAway]), its card following its lines. One the panel takes
  /// the code to opens them as it goes ([_goToLines]).
  void _showNoteWhole() {
    final note = switch (widget.shows) {
      PageNoteShows(:final note) => note,
      _ => null,
    };
    if (note == null) return;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted || widget.shows != PageNoteShows(note)) return;
      final found = _notes.where((each) => each.id == note).firstOrNull;
      final review = ref.read(reviewProvider(widget.page)).value;
      final lines = found == null ? null : codeLinesOf(found, review);
      if (lines != null) _openAll(_foldingAway(lines));
    });
  }

  /// Every row that folds any of [lines] away: a fold, an accepted change's
  /// removed lines or a folded file, as a note's lines across two changes
  /// meet two.
  List<CodeRow> _foldingAway(CodeLines lines) => [
    for (final row in _rows)
      if (foldsIn(row, lines)) row,
  ];

  /// Opens each of [rows], so that all the lines they fold show.
  void _openAll(List<CodeRow> rows) {
    for (final row in rows) {
      unawaited(_open(row));
    }
  }

  /// Whether the list shows (n54; round 4's rule 18), as its button at
  /// the head's left last said: null for as the review stands, beside the
  /// code where the room holds both, folded into its button where it
  /// doesn't.
  bool? _listChosen;

  /// Whether the room the review has holds its list beside its code, as
  /// it was last laid out ([_besideIn]): docked or given the window, the
  /// list stands in a column at the code's left once it does, and takes
  /// the code's place where it doesn't (L278). Null before it's laid out.
  bool? _beside;

  bool get _besideNow => _beside ?? widget.expanded;

  /// Whether the list shows: beside the code where the room holds both, in
  /// the code's place where it doesn't.
  bool get _listShown => _listChosen ?? _besideNow;

  /// The code's type and how wide [besideWidthOf] took the room for both
  /// at, so that it's measured once a scale.
  (TextScaler, double)? _besideMeasured;

  /// Whether [width] holds the list beside the code: the list's column and
  /// the code at [besideColumns] of its type, at the text's scale. Across
  /// it, docked or given the window, the list stands as the room has it
  /// again, whatever its button last said.
  bool _besideIn(double width) {
    final scaler = MediaQuery.textScalerOf(context);
    final room = switch (_besideMeasured) {
      (final at, final room) when at == scaler => room,
      _ => (_besideMeasured = (scaler, besideWidthOf(scaler))).$2,
    };
    final beside = width >= room;
    if (_beside != null && beside != _beside) _listChosen = null;
    _beside = beside;
    return beside;
  }

  /// The head's list button: shows the list, or folds it.
  void _toggleShownList() => setState(() => _listChosen = !_listShown);

  /// A pick in the list in the code's place folds it, the code showing
  /// what was picked; one in its column beside the code keeps it.
  void _foldBesideChat() {
    if (_besideNow || !_listShown) return;
    setState(() => _listChosen = false);
  }

  // ---- On the phone (A103): the threads in the page's sheet.

  /// Whether it shows on the phone, its threads in the sheet.
  bool get _phone =>
      !widget.expanded && FormFactor.of(context) == FormFactor.phone;

  /// Whether the sheet holds the threads, or the one picked: once Threads
  /// brings it, a thread is picked, or a tap on its lines opens it.
  bool _listOpen = false;
  bool _listOpenSet = false;

  /// Threads, on the phone: brings the sheet with the threads, or puts it
  /// away.
  void _toggleList() {
    if (_listOpen) return _putListAway();
    setState(() => _listOpen = true);
    _followSheet();
  }

  /// Puts the sheet away: what it showed goes with it.
  void _putListAway() {
    setState(() => _listOpen = false);
    _followSheet();
    if (widget.shows is! PageList) {
      ref.read(sidePanelProvider.notifier).focusOnPage(const PageList());
    }
  }

  /// Puts the sheet away whatever it holds, as a swipe down of it or a tap
  /// above it does: a note being written, a thread or the list.
  void _putSheetAway() {
    _closeComposer();
    _putListAway();
  }

  /// Opens the thread of note [note] in the sheet, as a tap on its lines
  /// does.
  void _openThread(String note) {
    setState(() => _listOpen = true);
    ref.read(sidePanelProvider.notifier).focusOnPage(PageNoteShows(note));
  }

  /// The system's Back, on the phone, steps down before it leaves: the note
  /// being written, the thread back to the list, the sheet away, then the
  /// code back to the review's list.
  void _phoneBack() {
    if (_composing) return _closeComposer();
    if (_listOpen && widget.shows is! PageList) {
      return ref.read(sidePanelProvider.notifier).focusOnPage(const PageList());
    }
    if (_listOpen) return _putListAway();
    ref.read(reviewPlaceProvider(widget.page).notifier).back();
  }

  @override
  void dispose() {
    GestureBinding.instance.pointerRouter.removeGlobalRoute(_pointerDown);
    _leaveEscapes();
    // Closing the review takes you out of its thread (review/p5 D): what
    // waits goes in.
    if (_inThread != null) _hold.release();
    _scroll.dispose();
    _phoneList.dispose();
    _codeList.dispose();
    _phoneAcross.dispose();
    for (final (scroll, layout) in _scrolls) {
      scroll.dispose();
      layout.dispose();
    }
    _rested.dispose();
    _pulseCurved.dispose();
    _pulse.dispose();
    _foldInCurved.dispose();
    disposePeek();
    _foldIn.dispose();
    for (final timer in _readingTimers.values) {
      timer.cancel();
    }
    for (final (:fade, :curved) in _linesFades.values) {
      curved.dispose();
      fade.dispose();
    }
    _clock.dispose();
    _layout.dispose();
    _noteAsks.dispose();
    _focus.dispose();
    _codeFocus.dispose();
    _paneFocus.dispose();
    _goToAsks.dispose();
    _cursor.removeListener(_cursorMoved);
    _cursor.dispose();
    _texts.removeListener(_textsCame);
    _texts.dispose();
    super.dispose();
  }

  /// The review's notes, as its page's thread holds them.
  List<PageNote> get _notes =>
      ref.read(pageViewProvider(widget.page)).value?.notes ??
      const <PageNote>[];

  /// Escape, a level of the review's own (A79): a lens on the bar, Since
  /// your review or Landed since main, back to what it lensed over, then,
  /// beside a chat, the list shown in the code's place folded back into its
  /// button, and on the phone the code back to the list; a thread open
  /// inline folds back
  /// first, as the panel's levels and the page's are the panel's. The
  /// sheet's threads stand on the phone alone.
  bool _escape() {
    if (!mounted || !widget.active || _composing) return false;
    // A peek the code draws, not one over what it no longer shows.
    if (peekCloses(_rows)) {
      closePeek();
      return true;
    }
    final threads = _phone && widget.threads;
    if (pageUpOf(widget.shows, threads: threads) != PageUp.toPages) {
      return false;
    }
    final place = ref.read(reviewPlaceProvider(widget.page));
    if (onTheBar(place.shows) || (_phone && place.shows != null)) {
      ref.read(reviewPlaceProvider(widget.page).notifier).back();
      return true;
    }
    // The list shown in the code's place folds back into its button
    // (A156).
    if (!_besideNow && _listShown) {
      setState(() => _listChosen = false);
      return true;
    }
    return false;
  }

  /// Opens the definition of [name], on [row]'s line, in a peek under the
  /// line, as its language's server says where it is (A102): its lines
  /// around it, its own marked, or, for one outside the review's
  /// repository, as the SDK's are, its one line. A name with no definition
  /// opens none.
  Future<void> _openPeek(CodeLine row, CodeToken name) => askPeek(
    row,
    spelledIn(row, name),
    (
      asked: row.file.path,
      head:
          ref
              .read(reviewProvider(widget.page))
              .value
              ?.endsOf(row.file.path)
              .head ??
          '',
      shows: _shown,
    ),
    (ask) => _peekOf(row, name, ask),
    key: _peekKeyOf(row, name),
    onShown: () => revealPeek(_layout, _scroll, _list),
  );

  /// Reads [name]'s peek ahead, as Ctrl+hover shows it as a link (A129).
  void _readPeekAhead(CodeLine row, CodeToken name) =>
      readPeekAhead(_peekKeyOf(row, name), (ask) => _peekOf(row, name, ask));

  /// The review's file the definition at [place] is in; none for one
  /// outside its files.
  ReviewFile? _fileOf(ReviewDefinition place) => ref
      .read(reviewProvider(widget.page))
      .value
      ?.files
      .where((file) => pathAt(file, place.side) == place.path)
      .firstOrNull;

  /// What [name]'s peek on [row]'s line is read for: where the name stands
  /// on its line, whatever kind it reads as, at its file's head, over what
  /// the code shows, so that a peek read ahead at another head, or over
  /// another lens, is read again.
  Object _peekKeyOf(CodeLine row, CodeToken name) => (
    row.id,
    name.start,
    name.length,
    ref.read(reviewProvider(widget.page)).value?.endsOf(row.file.path).head,
    _shown,
  );

  /// What the peek shows of [name], on [row]'s line ([peekReadAt]).
  Future<CodePeekRead?> _peekOf(CodeLine row, CodeToken name, PeekAsk ask) {
    final side = sideOf(row.line);
    final number = numberAt(row.line, side);
    if (number == null) return Future.value();
    return peekReadAt(
      pathAt(row.file, side),
      side,
      number,
      name.start,
      spelledIn(row, name),
      ask,
    );
  }

  @override
  CodeLayout get peekLayout => _layout;

  @override
  ScrollController get peekScroll => _scroll;

  @override
  ListController get peekList => _list;

  @override
  Future<List<ReviewDefinition>> peekDefinitionsAt(
    String path,
    CodeSide side,
    int line,
    int start,
  ) => ref
      .read(backendProvider)
      .reviewDefinition(widget.page, path, side, line, start);

  @override
  Future<List<CodeUse>> peekUsesOf(CodeUses kind, ReviewDefinition at) => ref
      .read(backendProvider)
      .reviewUses(kind, widget.page, at.path, at.side, at.line, at.start);

  /// The definition at [place] as its peek shows it, its lines coloured by
  /// their grammar and their language's server: from its file's text once
  /// the review holds it, else read from the server; one outside the
  /// review's repository, as the SDK's are, its one line.
  @override
  Future<CodePeekRead?> peekDefinitionOf(
    ReviewDefinition place,
    PeekAsk ask,
  ) async {
    final review = ref.read(reviewProvider(widget.page)).value;
    if (review == null || !ask.still) return null;
    final backend = ref.read(backendProvider);
    final file = review.files
        .where((file) => pathAt(file, place.side) == place.path)
        .firstOrNull;
    // Its lines from its file's text, once the review holds it (S172), its
    // language's server's tokens from the file's code.
    final text = file == null ? null : review.linesAt(file, place.side);
    final ({int first, List<String> lines, CodeTokens tokens}) shown;
    if (file != null && text != null && placeInRepository(place)) {
      final first = math.max(1, place.line - peekAbove);
      final lines = text.sublist(
        (first - 1).clamp(0, text.length),
        (place.line + peekBelow).clamp(0, text.length),
      );
      final code = review.code[file.path];
      shown = (
        first: first,
        lines: lines,
        tokens: await linesRead(
          place.path,
          first,
          lines,
          server: {
            for (var at = 0; at < lines.length; at++)
              first + at: ?code?.at(place.side, first + at),
          },
        ),
      );
    } else if (placeInRepository(place)) {
      final read = await backend.reviewLines(
        widget.page,
        place.path,
        place.side,
        math.max(1, place.line - peekAbove),
        place.line + peekBelow,
      );
      shown = (
        first: read.first,
        lines: read.lines,
        tokens: await linesRead(
          place.path,
          read.first,
          read.lines,
          server: read.tokens,
        ),
      );
    } else {
      shown = (
        first: place.line,
        lines: [place.text],
        tokens: await linesRead(place.path, place.line, [place.text]),
      );
    }
    return (
      place: place,
      first: shown.first,
      lines: shown.lines,
      tokens: shown.tokens,
      inReview: file != null,
      inDiff: file != null && _inDiff(file, place),
      uses: null,
    );
  }

  /// Whether [place]'s line is one of [file]'s changes' lines: a folded
  /// file's as its fold read them (S202). Before its fold is read, one too
  /// long to show whole holds the line only when it holds every line at
  /// its side, as a file added whole holds every line at its head, which
  /// Go to it in this diff opens its fold to; else the peek opens the file.
  /// Generated code's never, as it stands apart.
  bool _inDiff(ReviewFile file, ReviewDefinition place) {
    if (file.generated) return false;
    final changes = _heldOf(file).changes;
    if (file.folded && changes.every((change) => change.lines.isEmpty)) {
      return switch (file.status) {
        ReviewFileStatus.added => place.side == CodeSide.head,
        ReviewFileStatus.removed => place.side == CodeSide.base,
        _ => false,
      };
    }
    return changes.any(
      (change) =>
          change.lines.any((line) => numberAt(line, place.side) == place.line),
    );
  }

  /// A place the code reaches in one of the review's files, but generated
  /// code's, takes the code to its line, as Go to it in this diff does
  /// ([_goToPlace]); one elsewhere, or before its file's first change or
  /// past its last, which the code doesn't show ([reachedIn]), opens in the
  /// peek.
  @override
  bool peekGoesTo(CodeUse use) {
    final file = use.generated ? null : _fileOf(use.place);
    if (file == null || !reachedIn(file, _linesOf(use.place))) return false;
    _goToPlace(use.place);
    return true;
  }

  /// Open in VS Code, for a definition the peek shows at the head, or one
  /// of the SDK's, in the folder the review reads (A136); none else.
  VoidCallback? _vsCodeOf(CodePeekRead? read) {
    final review = ref.read(reviewProvider(widget.page)).value;
    if (review == null || read == null || read.uses != null) return null;
    final place = read.place;
    if (placeInRepository(place) && place.side != CodeSide.head) return null;
    final link = reviewVsCodeLink(review, place.path, place.line);
    if (link == null) return null;
    return () => openInVsCode(ref, link);
  }

  /// Opens the peek's file in the code, closing the peek.
  void _openPeekFile() {
    final place = peekHeld?.read?.place;
    final file = place == null ? null : _fileOf(place);
    if (file == null) return;
    closePeek();
    ref.read(reviewPlaceProvider(widget.page).notifier).showFile(file.path);
  }

  /// Takes the code to the peek's definition among the changes, its file
  /// shown, closing the peek.
  void _goToPeek() {
    if (peekHeld?.read?.place case final place?) _goToPlace(place);
  }

  /// Takes the code to [place]'s line, closing the peek, its line pulsing
  /// as the code lands on it ([_goToLines]).
  void _goToPlace(ReviewDefinition place) {
    if (_fileOf(place) == null) return;
    closePeek();
    final lines = _linesOf(place);
    void go() => _goToLines(lines, again: go, pulses: true);
    go();
  }

  /// [place]'s line, as the code finds lines.
  static CodeLines _linesOf(ReviewDefinition place) =>
      (file: place.path, first: place.line, last: place.line, side: place.side);

  /// What the language's server says of [name], on [row]'s line, as the
  /// pointer rests on it.
  Future<String?> _hoverOf(CodeLine row, CodeToken name) {
    final side = sideOf(row.line);
    final number = numberAt(row.line, side);
    if (number == null) return Future.value();
    return ref
        .read(backendProvider)
        .reviewHover(
          widget.page,
          pathAt(row.file, side),
          side,
          number,
          name.start,
        );
  }

  /// Starts a note on [lines], its card opening level with them, the box
  /// focused, the margin coming in for it.
  void _startNote(CodeLines lines) {
    if (ref.read(agentPageProvider(widget.page))?.dropped ?? false) return;
    final review = ref.read(reviewProvider(widget.page)).value;
    if (review == null) return;
    setState(() {
      _new = lines;
      _newOnItself = false;
      // What it's on stays as the draft began, whatever head comes while
      // it's written: its file's, its folder's in a chat's work.
      final ends = review.endsOf(lines.file);
      _newAt = lines.side == CodeSide.base ? ends.base : ends.head;
      _composing = true;
      _refusal = null;
    });
    final panel = ref.read(sidePanelProvider.notifier);
    if (widget.shows is! PageList) panel.focusOnPage(const PageList());
    // Its box opens under the lines' last line, given the window or docked.
    if (!_phone) _growThread(null, to: 1);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted && _composing) _focus.requestFocus();
    });
  }

  /// Note, on the bar: starts a note on the review itself, its box first
  /// in the list's Threads, focused, the list showing on Threads, or at
  /// Conversation's top on a PR's review, Conversation showing (review.md,
  /// *Note*); or in the phone's sheet over its threads; or puts it away
  /// while it's written.
  void _noteOnItself() {
    if (_composing && _newOnItself) return _closeComposer();
    if (ref.read(agentPageProvider(widget.page))?.dropped ?? false) return;
    if (!ref.read(reviewProvider(widget.page)).hasValue) return;
    // On the phone, the sheet's list goes to its top as the box opens in
    // there, and the box takes the focus once it's there.
    if (_phone) _noteAsks.ask();
    setState(() {
      _new = null;
      _newOnItself = true;
      _newAt = null;
      _composing = true;
      _refusal = null;
      if (_phone) _listOpen = true;
    });
    final panel = ref.read(sidePanelProvider.notifier);
    if (widget.shows is! PageList) panel.focusOnPage(const PageList());
    if (_phone) return;
    _showItselfThreads();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted && _composing) _focus.requestFocus();
    });
  }

  void _closeComposer() {
    if (!_composing) return;
    setState(() {
      _composing = false;
      _refusal = null;
    });
    if (!_phone) _growThread(null, to: 0);
  }

  void _composerGone() {
    if (mounted && !_composing) {
      setState(() {
        _new = null;
        _newOnItself = false;
      });
    }
  }

  bool _canSend() =>
      _composing &&
      (_new != null || _newOnItself) &&
      ref.read(reviewProvider(widget.page)).hasValue;

  /// Sends [words], the new note's, with the [images] they carry, on the
  /// lines it takes at the commit it was written on, as the server keeps
  /// them, or on the review itself, with no lines and no commit (S206); its
  /// thread opens inline once it went, one on the review itself under its
  /// row in Threads, and on the phone the sheet goes with one on lines, as
  /// a page's does, and shows one on the review itself.
  Future<void> _send(
    String words,
    List<YourImage> images,
    List<MessageChip> chips,
  ) async {
    final lines = _new;
    final at = _newAt;
    final onItself = _newOnItself;
    if (!_composing) return;
    final String path;
    final String address;
    switch ((lines, at)) {
      case _ when onItself:
        path = reviewItselfPath;
        address = '';
      case (final lines?, final at?):
        path = reviewPathOf(lines.file, lines.first, lines.last);
        address = at;
      default:
        return;
    }
    setState(() => _refusal = null);
    final kept = trimmedWithChips(words, chips);
    final entry = await ref
        .read(backendProvider)
        .noteOnPage(
          widget.page,
          version: 0,
          path: path,
          text: '',
          address: address,
          words: kept.text,
          images: images,
          chips: kept.chips,
        );
    if (!mounted) return;
    _closeComposer();
    switch (entry.note) {
      case final note? when _phone && onItself:
        _openThread(note);
      case _ when _phone:
        _putListAway();
      case final note?:
        ref.read(sidePanelProvider.notifier).focusOnPage(PageNoteShows(note));
      case null:
    }
  }

  void _notSent(String reason) {
    if (mounted) setState(() => _refusal = reason);
  }

  /// Takes the code to the row [key] names, a third down, through the one
  /// path to a row ([goToCodeRow]; A164), which finds it by [key] again as
  /// the rows stand anew: its rows measured, whatever else moves, and the
  /// list landing on it as it lays it out, from further than
  /// [Motion.landingGlide] a jump to that far short of it, then a glide the
  /// rest of the way (motion.md, *The review*: landing far down the page
  /// jumps, then glides over the last 120 px); at once under reduced
  /// motion; once the code's list is laid out.
  void _goToRow(CodeRowKey key, {VoidCallback? landed}) =>
      unawaited(_landOn(key, landed: landed));

  Future<void> _landOn(CodeRowKey key, {VoidCallback? landed}) async {
    if (!mounted) return;
    final list = _list;
    if (!list.isAttached) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted && _list.isAttached) {
          unawaited(_landOn(key, landed: landed));
        }
      });
      return;
    }
    if (key.indexIn(_layout) == null) return;
    await goToCodeRow(
      _layout,
      list,
      _scroll,
      key,
      glide: Motion.of(context).medium,
    );
    if (mounted) landed?.call();
  }

  /// What the code went to last and its flash, for the code to draw.
  CodePulse? get _pulseOfCode => switch (_pulsed) {
    (:final change, :final lines) => (
      change: change,
      lines: lines,
      settle: _pulseCurved,
    ),
    null => null,
  };

  /// Flashes the lines of [change] once, or [lines] around the changes,
  /// and lets them settle, as the code lands on them; nothing moves under
  /// reduced motion.
  void _pulseOn({String? change, CodeLines? lines}) {
    if (!mounted || Motion.of(context).long == Duration.zero) return;
    setState(() => _pulsed = (change: change, lines: lines));
    unawaited(_pulse.forward(from: 0));
  }

  /// The code's lists, the desktop's and the phone's, which go to a row
  /// whether it's built or not, its lines wrapping to any height, as the
  /// thread's goes to a message (thread_view.dart); the one shown.
  final _codeList = ListController();
  final _phoneList = ListController();
  ListController get _list => _phone ? _phoneList : _codeList;

  /// What scrolls the phone's code sideways while its lines don't wrap.
  final _phoneAcross = ScrollController();

  /// Marks the change in front of you and goes to the next one left: in
  /// what the code shows, then the next file's, as the pill's button and
  /// Space do (page 4, rules 5 and 6).
  void _markAndGo(Review review, List<ReviewSection> sections) {
    final place = ref.read(reviewPlaceProvider(widget.page));
    final front = standingIn(sections, review.state.marked, place.at).at;
    if (front == null) return;
    unawaited(_mark([front.id], true));
    // With the same change's every place (S201).
    final marked = {...review.state.marked, ...review.sameAs(front)};
    final all = [for (final section in sections) ...section.changes];
    final after = all
        .skip(all.indexOf(front) + 1)
        .where((change) => !marked.contains(change.id))
        .firstOrNull;
    final places = ref.read(reviewPlaceProvider(widget.page).notifier);
    if (after != null) return places.go(after.id);
    // A file's done: on to the next file with a change left.
    final current = switch (place.shows) {
      ReviewFileShows(:final path) => path,
      null => sections.firstOrNull?.file.path,
      _ => null,
    };
    if (current != null) {
      if (nextFileLeft(review, current, marked) case final file?) {
        places.showFile(file.path);
        final first = file.changes
            .where((change) => !marked.contains(change.id))
            .firstOrNull;
        if (first != null) places.go(first.id);
        return;
      }
    }
    final left = standingIn(sections, marked, front.id).at;
    if (left != null) places.go(left.id);
  }

  Future<void> _mark(List<String> changes, bool marked) {
    _yourMarks++;
    return _quietly(
      ref.read(backendProvider).markReview(widget.page, changes, marked),
      "while marking a review's changes",
    );
  }

  /// How many times you marked the review's changes, or took a mark back,
  /// here: what moves its progress next is yours (A135's ruling).
  var _yourMarks = 0;

  /// In how many places each same change of [review] stands (S201;
  /// [sameCountsOf]), worked out once for each of its lists of files, so
  /// that a build that doesn't change them reads them as they were.
  Map<String, int> _sameIn(Review? review) {
    if (review == null) return const {};
    if (!identical(review.files, _sameFor)) {
      _sameFor = review.files;
      _same = sameCountsOf(review);
    }
    return _same;
  }

  List<ReviewFile>? _sameFor;
  Map<String, int> _same = const {};

  /// Opens [row], a fold, growing its lines open from it (motion.md, *The
  /// review*), read at its end first; or an accepted change, its divider
  /// or the line of its check, showing its diff again. One being read, or
  /// open at this head, stays as it is.
  Future<void> _open(CodeRow row) async {
    switch (row) {
      case CodeFold():
        return _openFold(row);
      case CodeReviewed(:final change) ||
          CodeLine(first: true, accepted: true, :final ReviewChange change):
        _showDiff(change, true);
      case CodeFoldedFile(:final file):
        return _openFolded(file);
      default:
    }
  }

  /// Opens folded [file] (S160, S202), growing its lines open from its
  /// divider: its one change's lines read from the server first, the
  /// review having none of them, and by its grammar. One being read stays
  /// as it is, and one read before opens at once.
  Future<void> _openFolded(ReviewFile file) async {
    final key = foldedKeyOf(file);
    final id = file.changes.firstOrNull?.id;
    if (id == null || _foldedReading.contains(id)) return;
    final read = _reads.begin((lines: key, path: file.path));
    if (!_folded.containsKey(id)) {
      setState(() => _foldedReading.add(id));
      // Taken before the server answers: the pane may be gone by then.
      final backend = ref.read(backendProvider);
      final grammar = ref.read(changesGrammarProvider);
      try {
        // The one read of a file's changes (S224), as any file's as it
        // shows; none when its folder moved as it was read, its new head
        // coming.
        final changes = await backend.reviewChanges(widget.page, file.path);
        if (!mounted || changes == null) return;
        final opened = file.withChanges(changes.changes);
        await grammar.readFiles([opened]);
        if (!mounted) return;
        final ids = {
          for (final each
              in ref.read(reviewProvider(widget.page)).value?.files ??
                  const <ReviewFile>[])
            for (final change in each.changes) change.id,
        };
        // What a new head changed no longer stands.
        _folded
          ..removeWhere((id, _) => !ids.contains(id))
          ..[id] = opened;
        _rowsVersion++;
      } catch (error, stack) {
        if (mounted && read.lands) _onceShown = null;
        FlutterError.reportError(
          FlutterErrorDetails(
            exception: error,
            stack: stack,
            library: 'ruddr',
            context: ErrorDescription("while opening a review's folded file"),
          ),
        );
        return;
      } finally {
        if (mounted) setState(() => _foldedReading.remove(id));
      }
    }
    if (!mounted || _unfolded.contains(key) || !read.lands) return;
    setState(() {
      _unfolded.add(key);
      _growing = key;
      _rowsVersion++;
    });
    unawaited(_foldIn.forward(from: 0));
  }

  /// What stands where [row]'s file's lines will come while they're on
  /// their way (S224): the line of what's on its way, with [ofChat]'s
  /// agent's face, or why they couldn't be read, which reads them again.
  Widget _readingOf(CodeFileReading row, Review? review, ChatId? ofChat) {
    final path = row.file.path;
    return _WithChat(
      ofChat,
      (chat) => ReviewFileReading(
        chat: chat,
        failed: switch (review?.linesFailed[path]) {
          final error? => ViewFailed.of(
            "Couldn't read its code",
            error,
            again: () => ref
                .read(backendProvider)
                .showReviewFile(widget.page, path, again: true),
          ),
          null => null,
        },
      ),
    );
  }

  /// Times each file of [sections] whose lines are on their way to its
  /// line of what's on its way showing, as [onItsWayAfter] does; and fades
  /// in the lines of each whose line showed before they came, where it
  /// stood (S224; loading.md, motion.md). Lines that come sooner show at
  /// once.
  void _linesCame(List<ReviewSection> sections) {
    for (final ReviewSection(:file) in sections) {
      final path = file.path;
      if (file.folded) continue;
      if (!file.linesIn) {
        _readingTimers.putIfAbsent(
          path,
          () => Timer(onItsWayAfter, () => _readingShown.add(path)),
        );
        continue;
      }
      final came = _readingTimers.remove(path)?..cancel();
      // What the code went to in them, once they stand.
      if (_onceRead case (
        path: final waited,
        :final again,
        :final read,
      ) when came != null && waited == path) {
        _onceRead = null;
        WidgetsBinding.instance.addPostFrameCallback((_) {
          if (mounted && read.lands) again();
        });
      }
      if (_readingShown.remove(path)) {
        final fading = _linesFades[path] ??= () {
          final fade = AnimationController(
            vsync: this,
            duration: Motion.of(context).medium,
          );
          return (fade: fade, curved: Motion.curved(fade));
        }();
        fading.fade.forward(from: 0);
      }
    }
  }

  /// How the lines of the file at [path] fade in where its line of what's
  /// on its way stood, as they came after it showed; null for lines that
  /// stand.
  Animation<double>? _fadeOf(String path) => switch (_linesFades[path]) {
    final fading? when !fading.fade.isCompleted => fading.curved,
    _ => null,
  };

  /// Asks the lenses of [review]'s commits not read yet whose lens the code
  /// shows (S224): a commit's, or those since your review. A commit's row,
  /// and each place Since your review's count shows, ask theirs as they
  /// show ([AsksLenses]).
  void _askLenses(Review review, ReviewShows? shows) {
    final keys = switch (shows) {
      ReviewCommitShows(:final commit) => [commit],
      ReviewSinceShows() => review.state.since,
      _ => const <String>[],
    };
    final unread = [
      for (final key in keys)
        if (review.commitOf(key) case ReviewCommit(
          changes: null,
          key: final key,
        ))
          key,
    ];
    if (unread.isEmpty) return;
    ref.read(backendProvider).showReviewCommits(widget.page, unread);
  }

  /// What the code waits for while the lens it shows isn't read (S224): a
  /// commit's, or those of the commits since your review; why it couldn't
  /// be read, once it couldn't; none once it's in, or for another view.
  ViewWait? _lensWaitOf(Review review, ReviewShows? shows) {
    final commits = switch (shows) {
      ReviewCommitShows(:final commit) => [?review.commitOf(commit)],
      ReviewSinceShows() => [
        for (final key in review.state.since) ?review.commitOf(key),
      ],
      _ => const <ReviewCommit>[],
    };
    for (final commit in commits) {
      if (review.lensesFailed[commit.key] case final error?) {
        return ViewFailed.of(
          "Couldn't read its changes",
          error,
          again: () =>
              ref.read(backendProvider).showReviewCommits(widget.page, [
                for (final commit in commits)
                  if (commit.changes == null) commit.key,
              ], again: true),
        );
      }
    }
    return commits.any((commit) => commit.changes == null)
        ? const ViewReading('Reading its changes')
        : null;
  }

  /// The file at [path] is shown, as a row of it is built: its code read
  /// as it's shown (S161), a folded file's only once this pane opened its
  /// fold, its lines read (S202).
  void _shownFile(String path) {
    final file = ref.read(reviewProvider(widget.page)).value?.fileAt(path);
    final opened =
        file != null &&
        file.folded &&
        _unfolded.contains(foldedKeyOf(file)) &&
        file.changes.any((change) => _folded.containsKey(change.id));
    ref.read(backendProvider).showReviewFile(widget.page, path, opened: opened);
  }

  /// [sections] with each folded file's lines that were read as it opened
  /// (S160, S202), in place of its change, which carries none.
  List<ReviewSection> _withFolded(List<ReviewSection> sections) => [
    for (final section in sections)
      switch (_heldOf(section.file)) {
        final held when !identical(held, section.file) => ReviewSection(held, [
          for (final change in section.changes)
            if (change.id == section.file.changes.first.id)
              held.changes.single
            else
              change,
        ], round: section.round),
        _ => section,
      },
  ];

  /// [file] as the code holds it: a folded file's with its lines that were
  /// read as it opened (S160, S202), in its one change, once they were;
  /// any other as the review has it. What the code shows, and what Go to
  /// and a definition reach in it, read it so (A163).
  ReviewFile _heldOf(ReviewFile file) => switch (file.changes.firstOrNull?.id) {
    final id? when file.folded => _folded[id] ?? file,
    _ => file,
  };

  /// Opens [fold]: at once from its file's text, once the review holds
  /// it (S172), its colours after; else once its lines are read, the fold
  /// saying it reads them, and why it couldn't, which reads them again. A
  /// click while they're read waits for them with the first.
  Future<void> _openFold(CodeFold fold) async {
    final key = fold.key;
    final review = ref.read(reviewProvider(widget.page)).value;
    final head = review?.endsOf(fold.file.path).head;
    if (_reading.contains(key) || head == null || _opened[key]?.head == head) {
      return;
    }
    if (review?.linesAt(fold.file, fold.side) case final text?) {
      final lines = text.sublist(
        (fold.from - 1).clamp(0, text.length),
        fold.to.clamp(0, text.length),
      );
      setState(() {
        _failed.remove(key);
        _opened.removeWhere(
          (_, value) => value.head != review?.endsOf(value.path).head,
        );
        _opened[key] = (
          lines: lines,
          head: head,
          path: fold.file.path,
          side: fold.side,
          tokens: const {},
          colours: const {},
        );
        _growing = key;
        _rowsVersion++;
      });
      unawaited(_foldIn.forward(from: 0));
      // Its colours as its grammar reads them, after its text.
      final colouring = _reads.begin((colours: key));
      final colours = await linesRead(
        pathAt(fold.file, fold.side),
        fold.from,
        lines,
      );
      if (!mounted || !colouring.lands) return;
      setState(() {
        _opened[key] = (
          lines: lines,
          head: head,
          path: fold.file.path,
          side: fold.side,
          tokens: const {},
          colours: colours,
        );
        _rowsVersion++;
      });
      return;
    }
    final reading = _reads.begin((lines: key, path: fold.file.path));
    setState(() {
      _failed.remove(key);
      _reading.add(key);
      _rowsVersion++;
    });
    try {
      final read = await ref
          .read(backendProvider)
          .reviewLines(
            widget.page,
            fold.file.path,
            fold.side,
            fold.from,
            fold.to,
          );
      // Its lines as their grammar reads them, before they open.
      final colours = await linesRead(
        pathAt(fold.file, fold.side),
        fold.from,
        read.lines,
      );
      // The view changed meanwhile: the fold stays as it was.
      if (!mounted || !reading.lands) return;
      final review = ref.read(reviewProvider(widget.page)).value;
      setState(() {
        // What was read at an older head of its file no longer stands.
        _opened.removeWhere(
          (_, value) => value.head != review?.endsOf(value.path).head,
        );
        _opened[key] = (
          lines: read.lines,
          head: read.head,
          path: fold.file.path,
          side: fold.side,
          tokens: read.tokens,
          colours: colours,
        );
        _growing = key;
        _rowsVersion++;
      });
      unawaited(_foldIn.forward(from: 0));
    } catch (error) {
      if (!mounted || !reading.lands) return;
      _onceShown = null;
      setState(() {
        _failed[key] = ViewFailed.of(
          "Couldn't read ${fold.lines} ${fold.lines == 1 ? 'line' : 'lines'}",
          error,
          again: () => unawaited(_openFold(fold)),
        );
        _rowsVersion++;
      });
    } finally {
      if (mounted) {
        setState(() {
          _reading.remove(key);
          _rowsVersion++;
        });
      }
    }
  }

  /// Once a fold has grown open, goes on to the lines that waited for it,
  /// while the view is still the one it started under.
  void _grown(AnimationStatus status) {
    final once = _onceShown;
    if (status != AnimationStatus.completed || once == null || once.file) {
      return;
    }
    _onceShown = null;
    if (!once.read.lands) return;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) once.again();
    });
  }

  /// Accepts the changes just marked, [after] has and [before] hadn't
  /// (round 4's *A check on each change*): their changed lines' text fades,
  /// their removed lines fold away as the code below glides up, and their
  /// added lines go to the band, each from now, those already moving going
  /// on from where they were, all on the code's one clock (A133); those
  /// marked as the review came stand accepted. One whose mark is taken back
  /// comes back to its light and its diff, its removed lines opening back
  /// in place. Under reduced motion, at once.
  void _marksCame(Set<String>? before, Set<String>? after) {
    if (before == null || after == null) return;
    final added = after.difference(before);
    final taken = before.difference(after);
    if (added.isEmpty && taken.isEmpty) return;
    final motion = Motion.of(context);
    setState(() {
      for (final change in taken) {
        _clock.move(
          ('light', change),
          from: ReviewLineRow.reviewedLight,
          to: 1,
          duration: motion.short,
        );
        _markingNow.add(change);
        final shown = _unfolded.remove(change);
        if (!shown || _clock.of(('fold', change)) != null) {
          _foldDiff(change, to: 0, duration: motion.medium);
        }
      }
      for (final change in added) {
        _unfolded.remove(change);
        _clock.move(
          ('light', change),
          from: 1,
          to: ReviewLineRow.reviewedLight,
          duration: motion.short,
        );
        _markingNow.add(change);
        _foldDiff(change, to: 1, duration: motion.medium);
      }
      _rowsVersion++;
    });
  }

  /// Shows accepted [change]'s diff again, or folds it away, as [shows]
  /// says: its removed lines opening in place, or folding away, as its
  /// added lines leave the band or come back to it (motion.md, *The
  /// review*). Under reduced motion, at once.
  void _showDiff(ReviewChange change, bool shows) {
    if (_unfolded.contains(change.id) == shows) return;
    final motion = Motion.of(context);
    setState(() {
      if (shows) {
        _unfolded.add(change.id);
      } else {
        _unfolded.remove(change.id);
      }
      _foldDiff(change.id, to: shows ? 0 : 1, duration: motion.medium);
      _rowsVersion++;
    });
  }

  /// Moves [change]'s diff on the code's clock, from where it stands, to
  /// fold away, [to] 1, or open back, 0, over [duration]; its removed lines
  /// stand while it moves. Once it rests, what waited for its lines goes on
  /// ([_grown]).
  void _foldDiff(
    String change, {
    required double to,
    required Duration duration,
  }) {
    final moving = _clock.move(
      ('fold', change),
      from: 1 - to,
      to: to,
      duration: duration,
    );
    if (!moving.isAnimating) {
      _grown(AnimationStatus.completed);
      return;
    }
    _foldingNow.add(change);
    moving.addStatusListener(_grown);
  }

  /// How far [change]'s diff has folded away while it moves; none at rest.
  Animation<double>? _diffOf(ReviewChange change) =>
      _clock.of(('fold', change.id));

  /// Each change whose diff folds away or opens back, as its motion goes;
  /// one done stands as it came to rest.
  Map<String, Animation<double>> get _folding {
    _foldingNow.removeWhere((change) => _clock.of(('fold', change)) == null);
    return {
      for (final change in _foldingNow) change: _clock.of(('fold', change))!,
    };
  }

  /// How much of its light [change]'s lines keep while its mark moves;
  /// none once it rests.
  Animation<double>? _lightOf(ReviewChange change) =>
      _clock.of(('light', change.id));

  /// How far each change whose mark moves stands marked ([markedOf]), by
  /// its id, as the room its show diff takes moves with it; those whose
  /// mark has come to rest, gone.
  Map<String, Animation<double>> get _marking {
    _markingNow.removeWhere((change) => _clock.of(('light', change)) == null);
    return {
      for (final change in _markingNow)
        change: markedOf(_clock.of(('light', change))!),
    };
  }

  /// [review]'s sections as [shows] shows them, with the folded files
  /// read as they opened: made again only once the review's files, its
  /// commits, its state or what it shows change, not as its colours come.
  List<ReviewSection> _sectionsOf(Review? review, ReviewShows? shows) {
    final sectionsFor = (
      review?.files,
      review?.commits,
      review?.state,
      review?.units,
      review?.folders,
      shows,
      _rowsVersion,
    );
    if (sectionsFor == _sectionsFor) return _sections;
    _sectionsFor = sectionsFor;
    return _sections = review == null || shows == null
        ? const []
        : _withFolded(sectionsOf(review, shows));
  }

  /// Lays the code's rows out for [sections], as [shows] shows them, with
  /// their [marked] changes, the folds [opened], those of them unfolded,
  /// growing or folding, [peek], and in how many places each same change
  /// stands, [same] (S201): once each time one of these changes,
  /// never for a frame of a motion, those that move moving their own
  /// heights alone (A133).
  void _layOut(
    List<ReviewSection> sections,
    ReviewShows? shows,
    Set<String> marked,
    Map<String, List<String>> opened,
    CodePeekHeld<_PeekAt>? peek,
    Review? review,
    List<PageNote> notes,
    Map<String, int> same,
  ) {
    final growing = _foldIn.isAnimating ? _growing : null;
    final folding = _folding;
    final marking = _marking;
    final threads = _inlineThreads(review, notes);
    final piles = _piles(review, notes);
    final threadsMove =
        threads.any((thread) => thread.growth.isAnimating) ||
        piles.any(
          (pile) =>
              pile.shown.isAnimating ||
              pile.threads.any((thread) => thread.growth.isAnimating),
        );
    final peekMoves =
        peek != null &&
        (popups.growth.isAnimating || popups.settle.isAnimating);
    final laidFor = (
      sections,
      marked,
      same,
      _rowsVersion,
      growing,
      folding.keys.join(' '),
      marking.keys.join(' '),
      [
        for (final thread in threads)
          '${thread.note} ${thread.lines} '
              '${identityHashCode(thread.growth)}',
      ].join(','),
      [
        for (final pile in piles)
          '${pile.file} ${pile.open} ${identityHashCode(pile.shown)} '
              '${[for (final thread in pile.threads) '${thread.note} ${identityHashCode(thread.growth)}'].join(' ')}',
      ].join(','),
      peek,
      peekMoves,
      popups.growth.status == AnimationStatus.reverse,
    );
    if (laidFor == _laidFor) return;
    _laidFor = laidFor;
    final heads = shows is! ReviewFileShows;
    final settled = codeRowsOf(
      sections,
      heads: heads,
      marked: marked,
      unfolded: _unfolded,
      opened: opened,
      peek: peekSettled(peek),
      threads: [
        for (final thread in threads)
          (
            note: thread.note,
            lines: thread.lines,
            growth: _restOf(thread.note),
          ),
      ],
      piles: [
        for (final pile in piles)
          (
            file: pile.file,
            open: pile.open,
            shown: _pileRest(pile.file),
            threads: [
              for (final thread in pile.threads)
                (
                  note: thread.note,
                  lines: thread.lines,
                  growth: _restOf(thread.note),
                ),
            ],
          ),
      ],
      reading: _reading,
      failed: _failed,
      same: same,
    );
    if (growing == null &&
        folding.isEmpty &&
        marking.isEmpty &&
        !threadsMove &&
        !peekMoves) {
      return _layout.lay(settled);
    }
    _layout.lay(
      codeRowsOf(
        sections,
        heads: heads,
        marked: marked,
        unfolded: _unfolded,
        folding: folding,
        marking: marking,
        opened: opened,
        growing: growing == null ? null : (growing, _foldInCurved),
        peek: peekGrowing(peek),
        threads: threads,
        piles: piles,
        reading: _reading,
        failed: _failed,
        same: same,
        inView: _linesInView(),
        aboveView: _aboveView(folding.keys),
      ),
      settled: settled,
    );
  }

  /// How many of the removed lines of each of [changes], by its id, stand
  /// above the code's view now, as they begin to fold away or open back:
  /// where those that fold as rows of their own stand from ([codeRowsOf]).
  /// None of a change that shows none of them, as one that opens back from
  /// its one row.
  Map<String, int> _aboveView(Iterable<String> changes) {
    if (changes.isEmpty || !_scroll.hasClients) return const {};
    final ids = changes.toSet();
    final top = _scroll.offset;
    final above = <String, int>{};
    final rows = _layout.rows;
    // Down the rows as they stand, to the view's top, past which none
    // stands above it.
    var from = _layout.offsetOf(0);
    for (var at = 0; at < rows.length && from <= top; at++) {
      final tall = _layout.heightAt(at);
      final row = rows[at];
      final (id, lines) = switch (row) {
        CodeLine(
          change: ReviewChange(:final id),
          line: ReviewLine(kind: ReviewLineKind.removed),
        ) =>
          (id, 1),
        CodeFolding(change: ReviewChange(:final id), :final lines) => (
          id,
          lines.length,
        ),
        _ => (null, 0),
      };
      if (id != null && ids.contains(id)) {
        // A row the view's top cuts stands above it as far as it reaches.
        final over = tall <= 0
            ? (from < top ? lines : 0)
            : (((top - from) / tall).clamp(0.0, 1.0) * lines).floor();
        above[id] = (above[id] ?? 0) + over;
      }
      from += tall;
    }
    return above;
  }

  /// How many of the code's lines its view can show at once: as many as
  /// the window is tall, the code's view no taller, a line of the code's
  /// as its layout has it each, and one more cut at either end.
  int _linesInView() =>
      (MediaQuery.sizeOf(context).height / _layout.metrics.line).ceil() + 2;

  /// [_quietly], for a mark of yours: what moves the review's progress
  /// next is yours (A135's ruling).
  Future<void> _yoursQuietly(Future<void> mark, String doing) {
    _yourMarks++;
    return _quietly(mark, doing);
  }

  Future<void> _quietly(Future<void> future, String doing) async {
    try {
      await future;
    } catch (error, stack) {
      FlutterError.reportError(
        FlutterErrorDetails(
          exception: error,
          stack: stack,
          library: 'ruddr',
          context: ErrorDescription(doing),
        ),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final palette = Palette.of(context);
    final page = ref.watch(agentPageProvider(widget.page));
    // Its chat, whose agent's face stands where what it reads is on its way
    // (loading.md): each wait watches it alone, so that what its agent
    // writes builds nothing here (A211).
    final ofChat = page?.chat;
    final reviewRead = ref.watch(reviewProvider(widget.page));
    final review = reviewRead.value;
    final notes =
        ref.watch(pageViewProvider(widget.page)).value?.notes ??
        const <PageNote>[];
    final place = ref.watch(reviewPlaceProvider(widget.page));
    final places = ref.read(reviewPlaceProvider(widget.page).notifier);
    final expanded = widget.expanded;
    _showItsThread(notes);
    ref.listen<Set<String>?>(
      reviewProvider(
        widget.page,
      ).select((review) => review.value?.state.marked),
      _marksCame,
    );
    // A new commit moves the files' ends: the places at the cursor are
    // read again at them, once the code is laid out anew. While you're in
    // a thread, nothing comes ([reviewHoldProvider]); once you leave it,
    // what waited goes in (review/p5 D): the thread open goes to its new
    // place, a pile it now stands in opening around it, and the code
    // stays where you are, its row in Threads taking you to it.
    ref.listen(reviewProvider(widget.page), (was, now) {
      final open = _threadOpen;
      final (before, after) = (was?.value, now.value);
      final moved =
          open != null &&
          before != null &&
          after != null &&
          _placeIn(open, before) != _placeIn(open, after);
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (!mounted) return;
        _cursorMoved();
        if (moved && open == _threadOpen) _openPileOf(open);
      });
    });
    // Leaving its file takes you out of the thread you were in: another
    // file, a commit, a unit or a lens (review/p5 D).
    ref.listen(reviewPlaceProvider(widget.page).select((at) => at.shows), (
      was,
      now,
    ) {
      if (_inThread != null && was != now && !_keepsThread(now)) {
        _leaveThread();
      }
    });
    // The first look is seen as it shows (A101's answer 3).
    if (review != null &&
        review.state.seenHead == null &&
        widget.active &&
        !_sawFirst) {
      _sawFirst = true;
      unawaited(
        _quietly(
          ref.read(backendProvider).seeReview(widget.page),
          'while saying a review was seen',
        ),
      );
    }
    // On the desktop, the code shows whole, docked too, its list folded
    // into its button (A156); the phone's list comes first.
    final shows = review == null
        ? null
        : shownOf(review, place, whole: !_phone);
    _shown = shows;
    _scrollFor(shows);
    if (review != null) _askLenses(review, shows);
    final lensWait = review == null ? null : _lensWaitOf(review, shows);
    final sections = _sectionsOf(review, shows);
    _linesCame(sections);
    // What's left, where you are and Space's next count (S160).
    final counted = countedOf(sections, shows);
    // A generated file shown alone, as a click on its row picks it, opens
    // by itself, once the frame is drawn; a change too long to show whole
    // waits for a click on its divider.
    final alone = shows is ReviewFileShows ? sections.singleOrNull?.file : null;
    final shownAlone = (shows, alone?.changes.firstOrNull?.id);
    if (shownAlone != _generatedShown) {
      _generatedShown = shownAlone;
      if (alone != null && alone.generated) {
        WidgetsBinding.instance.addPostFrameCallback((_) {
          if (mounted && _shown == shows) unawaited(_openFolded(alone));
        });
      }
    }
    final marked = review?.state.marked ?? const <String>{};
    // The folds opened at their file's head, the last growing open; the
    // changes reviewed folded but those you opened again, those just
    // marked folding.
    final opened = {
      for (final MapEntry(:key, :value) in _opened.entries)
        if (value.head == review?.endsOf(value.path).head) key: value.lines,
    };
    // What the code's language reads of it: the review's files' code, and
    // the tokens of the folds opened at their file's head (A102).
    final openedTokens = <(String, CodeSide), CodeTokens>{};
    final openedColours = <(String, CodeSide), CodeTokens>{};
    for (final value in _opened.values) {
      if (value.head != review?.endsOf(value.path).head) continue;
      (openedTokens[(value.path, value.side)] ??= {}).addAll(value.tokens);
      (openedColours[(value.path, value.side)] ??= {}).addAll(value.colours);
    }
    final grammar = ref.read(changesGrammarProvider);
    // Read again only once its code, its sections or its folds' lines
    // change, or the colours of lines that showed bare come (S224), so that
    // each line's colours stand as they were until its own change (A133).
    final languageFor = (
      review?.code,
      sections,
      _rowsVersion,
      ref.watch(reviewColoursProvider(widget.page)),
    );
    if (languageFor != _languageFor) {
      _languageFor = languageFor;
      _language = review == null
          ? CodeLanguage.none
          : CodeLanguage(
              code: review.code,
              opened: openedTokens,
              // Its changes' lines as their grammars read them before the
              // review came (A129).
              grammar: {
                for (final section in sections)
                  section.file.path: grammar.of(section.file),
              },
              grammarOpened: openedColours,
            );
      // Its language's server's tokens name what the cursor stands on:
      // the places at it are read again once the code is laid out, only
      // once what they're for changed.
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) _cursorMoved();
      });
    }
    // The definition's peek, while it stands at its file's head over what
    // it was asked on; once the code shows another, it goes, and so does
    // one still on its way once the view has moved on (A144).
    final peek = switch (peekHeld) {
      final peek?
          when peek.at.head == review?.endsOf(peek.at.asked).head &&
              peek.at.shows == shows &&
              !popups.lapsed =>
        peek,
      _ => null,
    };
    if (peekHeld != null && peek == null) dropPeek();
    _layOut(
      sections,
      shows,
      marked,
      opened,
      peek,
      review,
      notes,
      _sameIn(review),
    );
    final rows = _rows;
    final standing = standingIn(counted, marked, place.at);
    // To the change left [by] after the one in front of you, or before it,
    // as the pill's › and ‹ and j and k go (A155).
    void stepBy(int by) {
      final to = stepIn(counted, marked, standing.at?.id, by);
      if (to != null) {
        ref.read(reviewPlaceProvider(widget.page).notifier).go(to.id);
      }
    }

    // A pick of the place takes the code to the change in front of you,
    // and the panel's to the note it shows, once laid out, and once the
    // review and its notes are here to go to.
    final ready =
        review != null && ref.watch(pageViewProvider(widget.page)).hasValue;
    if (ready && (place.goes != _wentFor || widget.goes != _pageWentFor)) {
      final byPlace = place.goes != _wentFor;
      // The code opening on the change in front of you goes to none: the
      // review's own open, and a file's, a commit's or a lens's, which
      // name no change, land on their first change left quietly, its gold
      // bar marking it (review/p4 A; L284). Going to a change pulses it.
      final opening = _wentFor < 0 || place.at == null;
      _wentFor = place.goes;
      _pageWentFor = widget.goes;
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (!mounted) return;
        // The file shown for the lines the code goes to: it goes on to
        // them, while the view is still the one it started under.
        if (_onceShown case (
          :final again,
          :final read,
          :final file,
        ) when byPlace) {
          _onceShown = null;
          if (file && read.lands) return again();
        }
        if (byPlace) {
          final front = standing.at;
          // Its first row, or the divider of the folded file it's of, by
          // its file and its id (team/p23 A).
          final fronts = [
            for (final section in counted)
              for (final change in section.changes)
                if (change.id == front?.id)
                  CodeChangeRow(section.file.path, change.id),
          ].firstOrNull;
          if (fronts == null || !_settled.any(fronts.holds)) {
            if (_scroll.hasClients) _scroll.jumpTo(0);
          } else {
            _goToRow(
              fronts,
              landed: opening ? null : () => _pulseOn(change: fronts.change),
            );
          }
        }
        _goToShownNote();
      });
    }
    // The lines of the thread open or rested on.
    CodeLines? linesOf(String? note) =>
        switch (notes.where((each) => each.id == note).firstOrNull) {
          final note? => codeLinesOf(note, review),
          null => null,
        };
    final focused = _threadOpen;
    final standingOfPage = ref.watch(pageStandingProvider(widget.page));
    final holder = page?.chat;
    final chatName = holder == null
        ? null
        : ref.watch(
            chatsProvider.select(
              (chats) => chats.value
                  ?.where((each) => each.id == holder)
                  .firstOrNull
                  ?.name,
            ),
          );
    final agent = holder == null ? null : ref.watch(agentNameProvider(holder));
    // How many changes Since your review holds (A154), as its radio and
    // Review what's new count them; null while none came since.
    final since = review == null ? null : sinceCountOf(review);
    // A team's what landed on its coordinator's branch (S131).
    final landed = review?.landed ?? const <ReviewCommit>[];
    final toSend = ref.watch(pageNotesToSendProvider(widget.page));
    // A commit held while you're in a thread (review/p5 D), in any of its
    // folders: the head says it waits, docked before its lenses.
    final held = ref.watch(reviewHoldProvider(widget.page));
    final commitWaits =
        review != null && held != null && held != review.version;
    // The bar as the room has the list, which it's built in.
    PageBar barOf() => PageBar(
      page: page,
      chatName: chatName,
      shown: null,
      expanded: expanded,
      changes: 0,
      canSee: review?.state.since.isNotEmpty ?? false,
      noting: _composing && _newOnItself,
      threads: standingOfPage.threads,
      listOpen: false,
      onSeen: () => unawaited(
        _quietly(
          ref.read(backendProvider).seeReview(widget.page),
          'while saying a review was seen',
        ),
      ),
      onNoting: page?.dropped ?? false ? null : _noteOnItself,
      onList: null,
      onBack: widget.onBack,
      backTip: widget.backTip,
      listShown: _listShown,
      onShownList: review == null ? null : _toggleShownList,
      onTitle: null,
      toSend: toSend,
      title: review == null ? null : reviewTitleOf(review),
      // A commit held while you're in a thread says it waits (review/p5
      // D), its head the one you read until you leave it.
      detail: review == null
          ? ''
          : [
              reviewHeadOf(review),
              if (commitWaits) 'a commit waits',
            ].join(' · '),
      // A PR's Post review, last (S258; review.md, *Its head*).
      post: review?.ofPull ?? false
          ? PostReviewButton(page: widget.page)
          : null,
      lens: since == null && landed.isEmpty && !(commitWaits && !expanded)
          ? null
          : Row(
              mainAxisSize: MainAxisSize.min,
              spacing: 6,
              children: [
                // Docked, where the head isn't said.
                if (commitWaits && !expanded)
                  const Flexible(child: BarNews('A commit waits')),
                if (landed.isNotEmpty)
                  Flexible(
                    child: _BarLens(
                      label: 'Landed since ${review?.baseBranch ?? 'main'}',
                      count: landed.length,
                      on: shows is ReviewLandedShows,
                      onTap: places.landed,
                    ),
                  ),
                if (since != null)
                  Flexible(
                    // Its count's lenses read as it shows (S224).
                    child: AsksLenses(
                      page: widget.page,
                      commits: sinceCommitsOf(review!),
                      child: _BarLens(
                        label: 'Since your review',
                        count: since.count,
                        on: shows is ReviewSinceShows,
                        onTap: places.since,
                      ),
                    ),
                  ),
              ],
            ),
    );
    Widget codeOf(double width) {
      final head = _CodeHead(
        review: review,
        now: ref.read(clockProvider).now(),
        onSince: places.showSince,
        shows: shows,
        sections: counted,
        marked: marked,
        language: _language,
        vsCode: frontVsCode(
          review,
          counted
              .where((section) => section.changes.contains(standing.at))
              .firstOrNull
              ?.file,
          standing.at,
        ),
        // The head's list button goes to the list (A156).
        onBack: null,
        onMarkFile: (path) => unawaited(
          _yoursQuietly(
            ref.read(backendProvider).markReviewFile(widget.page, path, true),
            "while marking a review's file",
          ),
        ),
        onMarkCommit: (sha) => unawaited(
          _yoursQuietly(
            ref.read(backendProvider).markReviewCommit(widget.page, sha, true),
            "while marking a review's commit",
          ),
        ),
        onMarkChanges: (changes) => unawaited(_mark(changes, true)),
        path: review == null
            ? null
            : ValueListenableBuilder(
                valueListenable: _cursor.where,
                builder: (context, where, _) =>
                    _pathBarOf(review, where, counted),
              ),
      );
      final code = Focus(
        focusNode: _codeFocus,
        onKeyEvent: (_, event) {
          // The code's keys are the code's own: a key typed in what stands
          // in it, as a thread's or a new note's box inline, is that box's.
          if (!_codeFocus.hasPrimaryFocus) return KeyEventResult.ignored;
          // The arrows, Home, End and the page keys move the cursor, Shift
          // selecting, and Ctrl C copies (A152).
          if (_cursor.keyed(event, _layout, page: _pageLines)) {
            return KeyEventResult.handled;
          }
          if (event is KeyDownEvent &&
              event.logicalKey == LogicalKeyboardKey.space &&
              review != null) {
            _markAndGo(review, counted);
            return KeyEventResult.handled;
          }
          // j and k go to the change left after the one you're on and the
          // one before, as the pill's › and ‹ do; c notes the cursor's
          // lines; ? lists every key in Go to (A155).
          if (event is KeyDownEvent && review != null) {
            final keyboard = HardwareKeyboard.instance;
            if (Keys.nextChange.accepts(event, keyboard)) {
              stepBy(1);
              return KeyEventResult.handled;
            }
            if (Keys.previousChange.accepts(event, keyboard)) {
              stepBy(-1);
              return KeyEventResult.handled;
            }
            if (Keys.note.accepts(event, keyboard)) {
              _noteAtCursor(standing.at?.id);
              return KeyEventResult.handled;
            }
            if (Keys.everyKey.accepts(event, keyboard)) {
              _openGoTo('?');
              return KeyEventResult.handled;
            }
          }
          // F12 opens the definition of the name the pointer rests on, as
          // Ctrl+click on it does (A102).
          if (peekKey(event, (row, name) => unawaited(_openPeek(row, name)))) {
            return KeyEventResult.handled;
          }
          // Alt+Z wraps its long lines, or no longer does.
          if (codeWrapKey(ref, event)) return KeyEventResult.handled;
          return KeyEventResult.ignored;
        },
        child: ValueListenableBuilder(
          valueListenable: _rested,
          builder: (context, rested, _) => ReviewCode(
            layout: _layout,
            pulse: _pulseOfCode,
            wraps: ref.watch(codeWrapsProvider),
            popups: popups,
            lightOf: _lightOf,
            diffOf: _diffOf,
            language: _language,
            // The server reads a file's code as it's shown (S161).
            onShown: _shownFile,
            scroll: _scroll,
            list: _codeList,
            marked: marked,
            bright: review == null || shows == null
                ? null
                : brightOf(review, shows),
            front: standing.at?.id,
            // The open thread's lines, and those of the one rested on.
            ringed: [?linesOf(rested), ?linesOf(focused)],
            taken: _composing ? _new : null,
            threadOf: (thread) => _threadOf(thread, agent: agent),
            onPile: _togglePile,
            cursor: _cursor,
            cursorEndOf: _blameOf,
            focus: _codeFocus,
            places: _places,
            textOf: _textOf,
            symbolsOf: _symbolsOf,
            onScope: _goToWhere,
            onCursor: _codeFocus.requestFocus,
            onMark: (change, marked) {
              _codeFocus.requestFocus();
              unawaited(_mark([change.id], marked));
            },
            onDiff: (change, shows) {
              _codeFocus.requestFocus();
              _showDiff(change, shows);
            },
            onNote: (lines) {
              _codeFocus.requestFocus();
              _startNote(lines);
            },
            onStand: (change) {
              _codeFocus.requestFocus();
              places.stand(change.id);
            },
            onOpen: (fold) => unawaited(_open(fold)),
            onName: (row, name) {
              _codeFocus.requestFocus();
              unawaited(_openPeek(row, name));
            },
            onLink: _readPeekAhead,
            hoverOf: _hoverOf,
            readingOf: (row) => _readingOf(row, review, ofChat),
            fadeOf: _fadeOf,
            peekOf: (peek) => ReviewPeek(
              peek.read,
              name: peek.name,
              settle: peek.settle,
              failed: peek.failed,
              finding: peek.finding,
              onClose: closePeek,
              onOpenFile: peek.read?.inReview ?? false ? _openPeekFile : null,
              onGoTo: peek.read?.inDiff ?? false ? _goToPeek : null,
              onVsCode: _vsCodeOf(peek.read),
              onImplementations: peekImplementations(peek.read),
              onBack: peekBack,
              onName: followPeekName,
              onUse: goToPeekUse,
              rows: _layout.peekRowsOf(peek),
              wraps: _layout.wrap.wraps,
            ),
            onRinged: (lines) {
              final note = lines == linesOf(rested) ? rested : focused;
              if (note != null && note != focused) {
                ref
                    .read(sidePanelProvider.notifier)
                    .focusOnPage(PageNoteShows(note));
              }
            },
          ),
        ),
      );
      return SizedBox(
        width: width,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            head,
            Expanded(
              child: Stack(
                fit: StackFit.expand,
                children: [
                  // Each pick cross-fades in as the one before goes
                  // (motion.md, *Side panel*).
                  AnimatedSwitcher(
                    duration: Motion.of(context).medium,
                    switchInCurve: Motion.curve,
                    switchOutCurve: Motion.reverseCurve,
                    layoutBuilder: (current, previous) => Stack(
                      fit: StackFit.expand,
                      children: [...previous, ?current],
                    ),
                    child: KeyedSubtree(
                      // History stays as its commits open in it.
                      key: ValueKey(
                        shows is ReviewHistoryShows
                            ? ReviewHistoryShows
                            : shows,
                      ),
                      // History lists the commits in the code's place.
                      child: switch ((shows, review)) {
                        (ReviewHistoryShows(:final commit), final review?) =>
                          _historyOf(review, commit),
                        // A PR's Conversation in the code's place (S258).
                        (ReviewConversationShows(), final review?) =>
                          _conversationOf(review, notes, agent),
                        // Its lens on its way (S224), its code fading in as
                        // it comes.
                        _ when lensWait != null => KeyedSubtree(
                          key: const ValueKey(#lensWait),
                          child: _WithChat(
                            ofChat,
                            (chat) => _LensWait(wait: lensWait, chat: chat),
                          ),
                        ),
                        _ => code,
                      },
                    ),
                  ),
                  if (review != null && standing.left > 0)
                    Positioned(
                      left: 0,
                      right: 0,
                      bottom: 14,
                      child: Center(
                        child: ReviewPill(
                          compact: width < ReviewPill.wordsFrom,
                          place: standing.place,
                          left: standing.left,
                          onStep: stepBy,
                          onMarkAndGo: () => _markAndGo(review, counted),
                        ),
                      ),
                    ),
                ],
              ),
            ),
          ],
        ),
      );
    }

    // The code as built for its width, built again only once that changes.
    (double, Widget)? builtCode;
    Widget codeAt(double width) => switch (builtCode) {
      (final at, final code) when at == width => code,
      _ => (builtCode = (width, codeOf(width))).$2,
    };

    final list = review == null
        ? const SizedBox.shrink()
        : ReviewList(
            review: review,
            keyed: place.keyedIn(review),
            shows: shows,
            onKey: places.pick,
            // What a row opens shows, its list folding beside a chat.
            onFile: (path) {
              places.showFile(path);
              _foldBesideChat();
            },
            // A commit's row opens it in History (A154).
            onCommit: (commit) {
              places.showHistory(commit: commit);
              _foldBesideChat();
            },
            onUnit: (unit) {
              places.showUnit(unit);
              _foldBesideChat();
            },
            onHistory: () {
              places.showHistory();
              _foldBesideChat();
            },
            onAll: () {
              places.showAll();
              _foldBesideChat();
            },
            onSince: () {
              places.showSince();
              _foldBesideChat();
            },
            onMark: (changes) => unawaited(_mark(changes, true)),
            // A thread's row opens it inline at its lines, the code going
            // there; on the phone in the page's sheet, as a tap on its lines.
            openNote: _threadOpen,
            opens: widget.goes,
            onThread: (note) {
              if (_phone) return _openThread(note);
              ref
                  .read(sidePanelProvider.notifier)
                  .showOnPage(PageNoteShows(note));
              // One on the review itself, or one outdated whose file left
              // the review, opens under its row, in the list; a PR's on the
              // review itself at Conversation's top, which folds the list
              // as it shows.
              if (!_underItsRow(note) && !_onItself(note)) _foldBesideChat();
            },
            // A PR's threads on the review itself, and Note's box, stand at
            // Conversation's top (S258; review.md, *Note*), so that none of
            // them opens under its row ([opensUnderItsRow]).
            cardOf: _phone ? null : _cardInList,
            newNote: !_phone && !review.ofPull && _composing && _newOnItself
                ? _newOnItselfInList(agent)
                : null,
            yourMarks: _yourMarks,
            onConversation: () {
              places.showConversation();
              _foldBesideChat();
            },
            // Post review stands over the phone's list's foot.
            footRoom: _phone && review.ofPull ? _phoneFootRoom : 0,
          );
    // Laid out once the room is known ([_besideIn]), so that the list
    // stands as the room has it.
    final Widget body = LayoutBuilder(
      builder: (context, room) {
        final beside = _besideNow;
        return Row(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            // Where the room holds both, the list's column at the code's
            // left. It opens across the row and folds back, keeping its
            // start, laid out once at its own width, the code gliding
            // beside it (motion.md, *The rule*; [Fold]), as its button
            // says, or as the room crosses what holds both.
            Fold(
              axis: Axis.horizontal,
              child: !beside || !_listShown
                  ? null
                  : Container(
                      width: reviewListWidth,
                      height: double.infinity,
                      decoration: BoxDecoration(
                        color: palette.page,
                        border: PixelBorder.of(
                          context,
                          right: BorderSide(color: palette.line),
                        ),
                      ),
                      child: list,
                    ),
            ),
            // Where it doesn't, the code, its list folded into its button
            // until it shows it in the code's place, the one cross-fading
            // into the other (motion.md, *Side panel*).
            Expanded(
              child: LayoutBuilder(
                builder: (context, room) => AnimatedSwitcher(
                  duration: Motion.of(context).medium,
                  switchInCurve: Motion.curve,
                  switchOutCurve: Motion.reverseCurve,
                  layoutBuilder: (current, previous) => Stack(
                    fit: StackFit.expand,
                    children: [...previous, ?current],
                  ),
                  child: !beside && (_listShown || shows == null)
                      ? KeyedSubtree(key: const ValueKey('list'), child: list)
                      : KeyedSubtree(
                          key: const ValueKey('code'),
                          child: codeAt(room.maxWidth),
                        ),
                ),
              ),
            ),
          ],
        );
      },
    );
    // Until the review is in, on both devices, its chat's agent's face once
    // it has been on its way a while, or why it couldn't be read; it fades
    // in as the face goes (loading.md).
    final wait = review == null
        ? waitOf(
            reviewRead,
            reading: 'Reading the review',
            failed: "Couldn't read the review",
            again: () => ref.invalidate(reviewProvider(widget.page)),
          )
        : null;
    if (_phone) {
      return _phoneView(
        wait: wait,
        lensWait: lensWait,
        ofChat: ofChat,
        page: page,
        review: review,
        notes: notes,
        shows: shows,
        sections: counted,
        rows: rows,
        marked: marked,
        threads: standingOfPage.threads,
        chatName: chatName,
        agent: agent,
        list: list,
      );
    }
    return MentionsFor(
      chat: page?.chat,
      child: ColoredBox(
        color: palette.page,
        child: Semantics(
          container: true,
          label: 'The review',
          child: Focus(
            focusNode: _paneFocus,
            onKeyEvent: _goToKey,
            child: Stack(
              children: [
                // Its bar and its body as the room has the list (L278).
                LayoutBuilder(
                  builder: (context, room) {
                    _besideIn(room.maxWidth);
                    return Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        barOf(),
                        Expanded(
                          // Its chat watched only while the review waits,
                          // for the face it draws (A211).
                          child: _WithChat(
                            wait == null ? null : ofChat,
                            (chat) => WaitsFor(
                              wait: wait,
                              chat: chat,
                              builder: (_) => body,
                            ),
                          ),
                        ),
                      ],
                    );
                  },
                ),
                // Go to grows from the review's head, over the window
                // (A155's answer 1).
                if (review != null)
                  Positioned(
                    top: 0,
                    left: 0,
                    right: 0,
                    child: Center(
                      child: Popover(
                        sheetWidth: ReviewGoTo.width,
                        asks: _goToAsks,
                        onOpen: (open) => _goToShown = open,
                        anchor: (context, toggle) => const SizedBox.shrink(),
                        panel: (context, close) => ReviewGoTo(
                          key: ValueKey(_goToOpenings),
                          review: review,
                          typed: _goToTyped,
                          onPick: (pick) {
                            if (!_goToShown) return;
                            close();
                            _goTo(pick);
                          },
                        ),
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

  /// The review on the phone (A103; round 2's pcontents and pthread): the
  /// page's phone bar, the review's title over its project and its chat,
  /// with Threads; its list, a pick cross-fading to the phone's code, which
  /// Back brings back; and the page's sheet over them, holding the threads,
  /// the one picked or a new note.
  Widget _phoneView({
    required ViewWait? wait,
    required ViewWait? lensWait,
    required ChatId? ofChat,
    required AgentPage? page,
    required Review? review,
    required List<PageNote> notes,
    required ReviewShows? shows,
    required List<ReviewSection> sections,
    required List<CodeRow> rows,
    required Set<String> marked,
    required int threads,
    required String? chatName,
    required String? agent,
    required Widget list,
  }) {
    final palette = Palette.of(context);
    final motion = Motion.of(context);
    final project = page?.project;
    final projectName = project == null
        ? null
        : ref.watch(
            projectsProvider.select(
              (projects) => projects.value
                  ?.where((each) => each.id == project)
                  .firstOrNull
                  ?.name,
            ),
          );
    final bar = PagePhoneBar(
      page: page,
      shown: null,
      threads: threads,
      listOpen: _listOpen,
      onList: _toggleList,
      noting: _composing && _newOnItself,
      onNoting: page?.dropped ?? false ? null : _noteOnItself,
      onTitle: null,
      title: review == null ? null : reviewTitleOf(review),
      // A commit held while the sheet shows a thread says it waits
      // (review/p5 D).
      detail: [
        ?projectName,
        ?chatName,
        if (ref.watch(reviewHoldProvider(widget.page)) case final held?
            when review != null && held != review.version)
          'a commit waits',
      ].join(' · '),
    );
    // Your open threads' lines, ringed, a tap opening their thread.
    final noted = [
      for (final note in notes)
        if (note.open)
          if (codeLinesOf(note, review) case final lines?)
            (note: note.id, lines: lines),
    ];
    final code = Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _CodeHead(
          review: review,
          now: ref.read(clockProvider).now(),
          onSince: ref
              .read(reviewPlaceProvider(widget.page).notifier)
              .showSince,
          shows: shows,
          sections: sections,
          marked: marked,
          language: _language,
          phone: true,
          onBack: null,
          onMarkFile: (_) {},
          onMarkCommit: (_) {},
          onMarkChanges: (_) {},
        ),
        Expanded(
          child: switch ((shows, review)) {
            // History lists the commits in the code's place.
            (ReviewHistoryShows(:final commit), final review?) => _historyOf(
              review,
              commit,
            ),
            // A PR's Conversation in the code's place (S258).
            (ReviewConversationShows(), final review?) => _conversationOf(
              review,
              notes,
              agent,
            ),
            // Its lens on its way (S224), as on the desktop.
            _ when lensWait != null => _WithChat(
              ofChat,
              (chat) => _LensWait(wait: lensWait, chat: chat),
            ),
            _ => ListenableBuilder(
              listenable: _layout,
              builder: (context, _) => ReviewPhoneCode(
                readingOf: (row) => _readingOf(row, review, ofChat),
                fadeOf: _fadeOf,
                textOf: _textOf,
                layout: _layout,
                pulse: _pulseOfCode,
                wraps: ref.watch(codeWrapsProvider),
                across: _phoneAcross,
                scroll: _scroll,
                list: _phoneList,
                lightOf: _lightOf,
                diffOf: _diffOf,
                language: _language,
                // The server reads a file's code as it's shown (S161).
                onShown: _shownFile,
                marked: marked,
                bright: review == null || shows == null
                    ? null
                    : brightOf(review, shows),
                notes: noted,
                taken: _composing ? _new : null,
                onMark: (change, marked) =>
                    unawaited(_mark([change.id], marked)),
                onDiff: _showDiff,
                onNote: _startNote,
                onThread: _openThread,
                onOpen: (fold) => unawaited(_open(fold)),
              ),
            ),
          },
        ),
      ],
    );
    final newLines = _new;
    final Widget? sheet = switch (widget.shows) {
      _ when _composing && newLines != null => _newNoteCard(
        key: const ValueKey('note'),
        agent: agent,
        element: reviewLinesLabel(
          reviewPathOf(newLines.file, newLines.first, newLines.last),
        ),
        boxed: false,
      ),
      _ when !_listOpen => null,
      // Note's box at the top of its threads, for one on the review
      // itself.
      PageList() => PageThreadList(
        key: const ValueKey(PageList()),
        page: widget.page,
        newNote: _composing && _newOnItself
            ? _newNoteCard(
                agent: agent,
                element: reviewLinesLabel(reviewItselfPath),
              )
            : null,
        asks: _noteAsks,
      ),
      PageNoteShows(:final note) => SheetThread(
        key: ValueKey(widget.shows),
        page: widget.page,
        note: note,
        active: widget.active,
        onShowVersion: () {},
      ),
      PageQuestionShows() => null,
    };
    // The list or the code, built here once for the wait over them, which
    // builds again alone as its chat's agent writes (A211).
    final phoneBody = AnimatedSwitcher(
      duration: motion.medium,
      switchInCurve: Motion.curve,
      switchOutCurve: Motion.reverseCurve,
      layoutBuilder: (current, previous) =>
          Stack(fit: StackFit.expand, children: [...previous, ?current]),
      child: shows == null
          ? KeyedSubtree(
              key: const ValueKey('list'),
              // A PR's Post review over its foot (round 2's `pfoot`).
              child: review?.ofPull ?? false
                  ? Stack(
                      fit: StackFit.expand,
                      children: [
                        list,
                        Positioned(
                          left: 12,
                          right: 12,
                          bottom: 12,
                          child: PostReviewButton(
                            page: widget.page,
                            wide: true,
                          ),
                        ),
                      ],
                    )
                  : list,
            )
          : KeyedSubtree(key: const ValueKey('code'), child: code),
    );
    return PopScope(
      // Back steps down before it leaves ([_phoneBack]).
      canPop: !_listOpen && !_composing && shows == null,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) _phoneBack();
      },
      child: MentionsFor(
        chat: page?.chat,
        child: ColoredBox(
          color: palette.page,
          child: Semantics(
            container: true,
            label: 'The review',
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                bar,
                Container(height: 1, color: palette.line),
                Expanded(
                  child: Stack(
                    fit: StackFit.expand,
                    // The sheet runs under the system's bar, as a page's.
                    clipBehavior: Clip.none,
                    children: [
                      // Until the review is in, the face, as on the
                      // desktop; then the list until a pick opens its code,
                      // the one cross-fading into the other (motion.md,
                      // *Phone*).
                      // As on the desktop, its chat watched only while
                      // the review waits (A211).
                      _WithChat(
                        wait == null ? null : ofChat,
                        (chat) => WaitsFor(
                          wait: wait,
                          chat: chat,
                          builder: (_) => phoneBody,
                        ),
                      ),
                      Positioned.fill(
                        child: PageSheet(
                          onClose: _putSheetAway,
                          line: (_, _) => const SizedBox.shrink(),
                          child: switch (heldInSheet(sheet)) {
                            final held? => ReadSelection(child: held),
                            null => null,
                          },
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  /// How many lines the code's pane shows, less one: what the page keys
  /// move the cursor by.
  int get _pageLines => !_scroll.hasClients
      ? 1
      : math.max(
          1,
          (_scroll.position.viewportDimension / codeLineHeight).floor() - 1,
        );

  /// The path bar over the code: the file [where] reads from, else the
  /// first [sections] shows, by its path at that end, and the symbols
  /// around [where]'s line there. Its folders and files list the review's,
  /// a file picked showing alone, and a symbol picked goes to its name.
  Widget _pathBarOf(
    Review review,
    CodeWhere? where,
    List<ReviewSection> sections,
  ) {
    final file = where?.file ?? sections.firstOrNull?.file;
    if (file == null) return const SizedBox.shrink();
    final side = where?.side ?? CodeSide.head;
    final declared = _symbolsOf(file, side);
    final symbols = where == null
        ? const <CodeSymbol>[]
        : symbolsAround(declared, where.line, column: where.offset);
    final was = _pathBar;
    final sameFiles =
        was != null && identical(was.files, review.files) && was.side == side;
    if (sameFiles &&
        identical(was.file, file) &&
        identical(was.declared, declared) &&
        listEquals(was.symbols, symbols)) {
      return was.bar;
    }
    final tree = sameFiles
        ? was.tree
        : FilesTree.ofPaths([
            for (final each in review.files) pathAt(each, side),
          ]);
    final places = ref.read(reviewPlaceProvider(widget.page).notifier);
    final bar = CodePathBar(
      path: pathAt(file, side),
      symbols: symbols,
      declared: declared,
      tree: tree,
      onFile: (path) {
        final picked = review.files
            .where((each) => pathAt(each, side) == path)
            .firstOrNull;
        if (picked != null) places.showFile(picked.path);
      },
      onSymbol: (symbol) => _goToWhere((
        file: file,
        side: side,
        line: symbol.nameLine,
        offset: symbol.nameStart,
      )),
    );
    _pathBar = (
      files: review.files,
      file: file,
      side: side,
      declared: declared,
      symbols: symbols,
      tree: tree,
      bar: bar,
    );
    return bar;
  }

  /// Takes the code to the note the panel shows, as its row's pick and
  /// each new head ask (A196): to its lines ([_goToLines]), to its file's
  /// pile, opened, or, its file gone from the review, the list to Threads,
  /// where it stands under its row.
  void _goToShownNote() {
    final note = switch (widget.shows) {
      PageNoteShows(:final note) => note,
      _ => null,
    };
    if (note == null) return;
    final found = _notes.where((each) => each.id == note).firstOrNull;
    final review = ref.read(reviewProvider(widget.page)).value;
    // One outdated piles at its file's foot, which the code goes to, its
    // pile open (A196); on the phone, it opens in the sheet alone.
    if (_pileFileOf(note) case final file?) {
      _movePile(file.path, open: true);
      return _goToPile(file, again: _goToShownNote);
    }
    // One whose file left the review stands under its row in Threads,
    // which the list turns to, and takes you to.
    if (!_phone && _underItsRow(note)) return _showUnderItsRow();
    final lines = found == null ? null : codeLinesOf(found, review);
    if (lines == null || review == null) return;
    _goToLines(lines, again: _goToShownNote, toFile: true, toThread: true);
  }

  /// Takes the code to the pile of outdated threads at [file]'s foot
  /// (A196): where the code shows it, at once; while its lines are on their
  /// way, to where they'll stand, and on once they come; else, the code
  /// not showing the file, it shows the file, and [again] goes on once it
  /// does.
  void _goToPile(ReviewFile file, {required VoidCallback again}) {
    _onceShown = null;
    _onceRead = null;
    // Its lines on their way, the pile under where they'll stand moves
    // down as they come: the code goes on to it once they have.
    if (_rows
            .whereType<CodeFileReading>()
            .where((row) => row.file.path == file.path)
            .firstOrNull
        case final reading?) {
      _goToRow(CodeRowOf(reading.id));
      _onceRead = (
        path: file.path,
        again: again,
        read: _reads.begin(#onceShown),
      );
      return;
    }
    final pile = pileIdOf(file.path);
    if (_rows.any((row) => row.id == pile)) {
      return _goToRow(CodeRowOf(pile));
    }
    ref.read(reviewPlaceProvider(widget.page).notifier).showFile(file.path);
    _onceShown = (again: again, read: _reads.begin(#onceShown), file: true);
  }

  /// Takes the code to [lines], a note's or a place's, so that all of them
  /// show: what folds any of them in their file, a fold or an accepted
  /// change's removed lines, opens first ([_foldingAway]), and [again] goes on
  /// once the first to grow has grown open; then, where the code shows
  /// them, at once; else, the code
  /// not showing their file whole, as a commit's view shows some of its
  /// changes, their file shows whole, and [again] goes on once it does.
  /// Lines the file shown whole doesn't reach stay where they are
  /// ([reachedIn]), but a thread's, [toFile], whose row in the list takes the
  /// code to its file's top (A151's answer). A thread's, [toThread], go to
  /// their last, under which its card opens. As the code lands on them, they
  /// pulse when [pulses] says (motion.md, *The review*: going to a change
  /// pulses it): their change's lines, or theirs alone around the changes.
  void _goToLines(
    CodeLines lines, {
    required VoidCallback again,
    bool pulses = false,
    bool toFile = false,
    bool toThread = false,
  }) {
    _onceShown = null;
    _onceRead = null;
    final review = ref.read(reviewProvider(widget.page)).value;
    if (review == null) return;
    final place = ref.read(reviewPlaceProvider(widget.page).notifier);
    // A line of them the code shows never leaves another folded away, as
    // a removed line of an accepted change beside a line around it.
    final folded = _foldingAway(lines);
    if (folded.isNotEmpty) {
      _onceShown = (again: again, read: _reads.begin(#onceShown), file: false);
      _openAll(folded);
      return;
    }
    bool shows(CodeRow row) => isIn(row, lines);
    if (_settled.where(shows).firstOrNull case final CodeLine row) {
      // Their first line, or a desktop thread's last, by its id (team/p23
      // A); the phone goes to the first.
      final to = toThread && !_phone
          ? _rows.lastWhere(shows, orElse: () => row)
          : _rows.firstWhere(shows, orElse: () => row);
      return _goToRow(
        CodeRowOf(to.id),
        landed: !pulses
            ? null
            : () => row.change == null
                  ? _pulseOn(lines: lines)
                  : _pulseOn(change: row.change!.id),
      );
    }
    final file = review.files
        .where((file) => pathAt(file, lines.side) == lines.file)
        .firstOrNull;
    if (file == null) return;
    // Their file shows, its lines on their way (S224): the code goes to
    // where they'll stand, and on to them as they come.
    if (_rows
            .whereType<CodeFileReading>()
            .where((row) => row.file.path == file.path)
            .firstOrNull
        case final reading?) {
      _goToRow(CodeRowOf(reading.id));
      _onceRead = (
        path: file.path,
        again: again,
        read: _reads.begin(#onceShown),
      );
      return;
    }
    if (_showsWhole(file)) {
      if (toFile) _goToRow(CodeFileRow(file.path));
      return;
    }
    place.showFile(file.path);
    _onceShown = (again: again, read: _reads.begin(#onceShown), file: true);
  }

  /// A PR's Conversation in the code's place (S258; review.md, *The
  /// list*), its threads on the review itself at its top, each folded to
  /// its line, the one open whole, and Note's box first while it's written
  /// (review.md, *Note*); a review's link to one of GitHub's threads takes
  /// the code to its lines ([_goToGitHubThread]).
  Widget _conversationOf(Review review, List<PageNote> notes, String? agent) {
    final panel = ref.read(sidePanelProvider.notifier);
    return ReviewConversation(
      review: review,
      // On the phone, they stand in the page's sheet, as A103 built them.
      top: [
        if (_composing && _newOnItself && !_phone)
          KeyedSubtree(
            key: const ValueKey(('itself', 'new')),
            child: _newOnItselfInList(agent),
          ),
        for (final note in notes)
          if (!_phone &&
              onReviewItself(note.path) &&
              (note.open || note.id == _threadOpen))
            // Folded to its line, or whole once open, gliding to its
            // height as one cross-fades into the other (motion.md).
            KeyedSubtree(
              key: ValueKey(('itself', note.id)),
              child: CardShift(
                child: note.id == _threadOpen
                    ? KeyedSubtree(
                        key: const ValueKey('card'),
                        child: Padding(
                          padding: const EdgeInsets.only(
                            top: ReviewThreadInline.cardTop,
                            bottom: ReviewThreadInline.cardBottom,
                          ),
                          child: _cardOf(note),
                        ),
                      )
                    : KeyedSubtree(
                        key: const ValueKey('fold'),
                        child: NoteFold(
                          page: widget.page,
                          note: note,
                          onOpen: () =>
                              panel.focusOnPage(PageNoteShows(note.id)),
                        ),
                      ),
              ),
            ),
      ],
      onThread: _goToGitHubThread,
    );
  }

  /// Takes the code to [thread]'s lines, one of GitHub's a review in
  /// Conversation links to, its file showing whole, its lines pulsing as it
  /// lands on them.
  void _goToGitHubThread(ReviewGitHubThread thread) {
    final line = thread.line;
    if (line == null) return;
    final lines = (
      file: thread.path,
      first: thread.startLine ?? line,
      last: line,
      side: thread.side,
    );
    void go() => _goToLines(lines, again: go, pulses: true);
    _codeFocus.requestFocus();
    go();
  }

  /// History in the code's place (A154), [commit] open in it, by its id
  /// ([ReviewCommit.id]), the newest for none: a commit opens in place,
  /// Review its changes makes it
  /// the lens, and Go to it in this review takes the code to its lines,
  /// pulsing as it lands on them.
  Widget _historyOf(Review review, String? commit) {
    final places = ref.read(reviewPlaceProvider(widget.page).notifier);
    return ReviewHistory(
      review: review,
      open: commit,
      onOpen: (commit) => places.showHistory(commit: commit),
      onReview: places.showCommit,
      // The lines the commit wrote, found again each time it goes on, as
      // its file's lines come once it shows (S224): before, its change's.
      onGoTo: (commit, path) {
        void go() {
          final now = ref.read(reviewProvider(widget.page)).value;
          if (now == null) return;
          final lines = goToLinesOf(
            now,
            now.commitOf(commit.key) ?? commit,
            path,
          );
          if (lines != null) _goToLines(lines, again: go, pulses: true);
        }

        go();
      },
      folderHeadOf: (folder) => ReviewFolderHead(
        key: ValueKey(('history', folder.key)),
        review: review,
        folder: folder,
      ),
    );
  }

  /// Whether the code shows every change of [file], as its own view does:
  /// each in its lines, in its divider, or in its folded file's.
  bool _showsWhole(ReviewFile file) => file.changes.every(
    (change) => _rows.any(
      (row) => switch (row) {
        CodeLine(change: final shown?) => shown.id == change.id,
        CodeReviewed(change: final shown) => shown.id == change.id,
        CodeFoldedFile(:final changes) => changes.any(
          (shown) => shown.id == change.id,
        ),
        _ => false,
      },
    ),
  );
}

/// The code while the lens it shows is on its way (S224): nothing until the
/// wait has held [onItsWayAfter], then the line of what's on its way at its
/// top, where its changes will come, with [chat]'s agent's face; once its
/// reading failed, at once, what failed and why (loading.md, *Inside a view
/// that already shows something*).
class _LensWait extends HookWidget {
  const _LensWait({required this.wait, this.chat});

  final ViewWait wait;
  final Chat? chat;

  @override
  Widget build(BuildContext context) {
    final wait = this.wait;
    final held = useOnItsWay(wait is ViewReading ? true : null) != null;
    return Align(
      alignment: Alignment.topLeft,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(16, 12, 16, 0),
        child: switch (wait) {
          final ViewFailed failed => OnItsWayLine.failed(failed, chat: chat),
          ViewReading(:final what) when held => OnItsWayLine(
            what: what,
            chat: chat,
          ),
          _ => const SizedBox.shrink(),
        },
      ),
    );
  }
}

/// A lens on the bar (round 2's `.lens`): Since your review, how many
/// changes the commits since you last looked touched (A154; round 4's 47),
/// or a team's Landed since main, how many commits landed on its
/// coordinator's branch (S131; round 3); a click makes
/// their changes the lens, its ground raised while it is, and again turns
/// it off.
class _BarLens extends StatelessWidget {
  const _BarLens({
    required this.label,
    required this.count,
    required this.on,
    required this.onTap,
  });

  final String label;

  /// How many it holds; null while it isn't counted, as before the lenses
  /// of the commits since your review are read (S224), its place empty
  /// until the count fades in there.
  final int? count;
  final bool on;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final palette = Palette.of(context);
    final count = this.count;
    return Semantics(
      button: true,
      toggled: on,
      label: count == null ? label : '$label, $count',
      excludeSemantics: true,
      child: MouseRegion(
        cursor: SystemMouseCursors.click,
        child: GestureDetector(
          onTap: onTap,
          child: Container(
            height: 26,
            padding: const EdgeInsets.symmetric(horizontal: 9),
            decoration: BoxDecoration(
              color: on ? palette.hoverRaised : null,
              borderRadius: BorderRadius.circular(13),
              border: Border.all(color: palette.line2),
            ),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              spacing: 6,
              children: [
                // Cut short while the panel grows to the window.
                Flexible(
                  child: Text(
                    label,
                    maxLines: 1,
                    softWrap: false,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontSize: FontSizes.xs,
                      color: palette.ink2,
                    ),
                  ),
                ),
                ShownFade(
                  shown: count != null,
                  child: Text(
                    '${count ?? 0}',
                    style: TextStyle(
                      fontSize: FontSizes.xs,
                      fontWeight: FontWeight.w600,
                      color: palette.ink,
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

/// The code's head (round 2's `.cd-h`), as tall as the margin's: docked, ‹
/// back to the list first; a file's path, what happened to it and how many
/// of its changes are left, with Mark file reviewed while any is; a
/// commit's subject and sha, with Mark commit reviewed; a unit's name and
/// its file, or how many it holds, with Mark unit reviewed (S131; round 3's
/// `.cd-h`); Since your review's commits, or those Landed since main; All
/// changes; or History, with how many commits it lists and the days they
/// span (A135). On
/// the [phone] (A103; round 2's pcode head), 36 tall:
/// the file's name alone, then how many changes it shows, with no button,
/// a box marking each change.
class _CodeHead extends StatelessWidget {
  const _CodeHead({
    required this.review,
    required this.now,
    required this.shows,
    required this.sections,
    required this.marked,
    required this.onBack,
    required this.onMarkFile,
    required this.onMarkCommit,
    required this.onMarkChanges,
    this.language = CodeLanguage.none,
    this.phone = false,
    this.vsCode,
    this.path,
    this.onSince,
  });

  final Review? review;

  /// Review what's new in History's head (A154): the changes since your
  /// review made the lens.
  final VoidCallback? onSince;

  /// The path bar (A152; round 4's `.cv-crumbs`): the file the code reads
  /// from, its folders and its symbols, in the place of its path, what the
  /// head says of the view after it; none on the phone, whose head stays
  /// as built.
  final Widget? path;

  /// The time History's days are said at.
  final DateTime now;
  final ReviewShows? shows;

  /// Open in VS Code, beside Wrap, as Files has it (A136): the file of the
  /// change in front of you, at its line; none for none.
  final ({Uri link, int line})? vsCode;
  final List<ReviewSection> sections;
  final Set<String> marked;

  /// What the code's language reads of it: a file's first change's symbol,
  /// which no fold above it names (A102).
  final CodeLanguage language;
  final VoidCallback? onBack;
  final ValueChanged<String> onMarkFile;
  final ValueChanged<String> onMarkCommit;

  /// Marks the changes it names reviewed, a unit's left (S131).
  final ValueChanged<List<String>> onMarkChanges;
  final bool phone;

  @override
  Widget build(BuildContext context) {
    final palette = Palette.of(context);
    final review = this.review;
    final all = [for (final section in sections) ...section.changes];
    final left = all.where((change) => !marked.contains(change.id)).length;
    final counts = phone
        ? changesLabel(all.length)
        : '${changesLabel(all.length)}, $left left';
    final strong = TextStyle(
      fontFamily: Fonts.mono,
      fontSize: 12.5,
      fontWeight: FontWeight.w500,
      color: palette.ink,
    );
    // What shows, strong, then what it holds, cut short together.
    final ({String name, TextStyle style, String rest})? what;
    ({String label, VoidCallback onPressed})? action;
    ({int? count, VoidCallback onPressed})? news;
    String? symbol;
    switch (shows) {
      case ReviewFileShows(:final path):
        final file = review?.fileAt(path);
        if (sections.firstOrNull case final section?) {
          symbol = language.symbolOf(section.file, section.changes.firstOrNull);
        }
        what = (
          name: phone ? file?.name ?? path : path,
          style: strong,
          rest: [
            if (file != null && file.status != ReviewFileStatus.changed)
              file.status.label,
            if (file?.uncommitted ?? false) notCommitted,
            counts,
          ].join(' · '),
        );
        if (left > 0 && !phone) {
          action = (
            label: 'Mark file reviewed',
            onPressed: () => onMarkFile(path),
          );
        }
      case ReviewCommitShows(commit: final key):
        final commit = review?.commitOf(key);
        // What isn't committed has no sha of its own to say.
        what = (
          name: commit?.subject ?? shortSha(key),
          style: strong.copyWith(fontFamily: Fonts.ui),
          rest: commit?.uncommitted ?? false
              ? counts
              : '${commit?.short ?? shortSha(key)} · $counts',
        );
        if (left > 0 && !phone) {
          action = (
            label: 'Mark commit reviewed',
            onPressed: () => onMarkCommit(commit?.key ?? key),
          );
        }
      case ReviewUnitShows(:final unit):
        // Its name, then its file, a new one's saying so, or how many it
        // holds (round 3's `.cd-h`).
        final files = [for (final section in sections) section.file];
        what = (
          name: review?.unitOf(unit)?.name ?? unit,
          style: strong,
          rest: [
            switch (files) {
              [final file] when file.status == ReviewFileStatus.added =>
                '${file.name}, new',
              [final file] => file.name,
              _ => '${files.length} files',
            },
            counts,
          ].join(' · '),
        );
        if (left > 0 && !phone) {
          action = (
            label: 'Mark unit reviewed',
            onPressed: () => onMarkChanges([
              for (final change in all)
                if (!marked.contains(change.id)) change.id,
            ]),
          );
        }
      case ReviewSinceShows():
        final count = review?.state.since.length ?? 0;
        what = (
          name: 'Since your review',
          style: strong.copyWith(fontFamily: Fonts.ui),
          rest: '$count ${count == 1 ? 'commit' : 'commits'} · $counts',
        );
      case ReviewLandedShows():
        final count = review?.landed.length ?? 0;
        what = (
          name: 'Landed since ${review?.baseBranch ?? 'main'}',
          style: strong.copyWith(fontFamily: Fonts.ui),
          rest: '$count ${count == 1 ? 'commit' : 'commits'} · $counts',
        );
      case ReviewAllShows():
        what = (
          name: 'All changes',
          style: strong.copyWith(fontFamily: Fonts.ui),
          rest: counts,
        );
      // How many commits it lists, the force pushes its folders took, and
      // the days they span, as the first design's History says them (round 4's
      // `.hv-h`).
      case ReviewHistoryShows():
        final commits = review == null
            ? const <ReviewCommit>[]
            : historyOf(review);
        final pushes = review?.pushes.length ?? 0;
        final days = {
          for (final commit in commits) dayLabel(commit.at, now),
        }.toList();
        what = (
          name: 'History',
          style: strong.copyWith(fontFamily: Fonts.ui),
          rest: [
            '${commits.length} ${commits.length == 1 ? 'commit' : 'commits'}',
            if (pushes > 0)
              '$pushes ${pushes == 1 ? 'force push' : 'force pushes'}',
            switch (days) {
              [] => null,
              [final day] => day,
              [final newest, ..., final oldest] => '$oldest – $newest',
            },
          ].nonNulls.join(' · '),
        );
        // Review what's new, raised, not ink: it sends nothing (p4 A).
        final since = review == null ? null : sinceCountOf(review);
        if (since != null && onSince != null) {
          news = (count: since.count, onPressed: onSince!);
        }
      // The PR on GitHub and the people in its Conversation (S258; round
      // 4's `.cnv-h`).
      case ReviewConversationShows():
        what = (
          name: 'Conversation',
          style: strong.copyWith(fontFamily: Fonts.ui),
          rest: [
            if (pullNumberOf(review?.url) case final number?)
              '#$number on GitHub',
            if (talkersOf(review?.github) case final people
                when people.isNotEmpty)
              namesLabel(people),
          ].join(' · '),
        );
      case null:
        what = null;
    }
    // History and Conversation stand in the code's place, with no code to
    // wrap nor a file to open.
    final codeless =
        shows is ReviewHistoryShows || shows is ReviewConversationShows;
    final onBack = this.onBack;
    return Container(
      height: phone ? _phoneHeight : marginHead,
      padding: phone
          ? const EdgeInsets.symmetric(horizontal: 14)
          : EdgeInsets.fromLTRB(onBack == null ? 16 : 6, 0, 12, 0),
      decoration: BoxDecoration(
        border: PixelBorder.of(
          context,
          bottom: BorderSide(color: palette.line),
        ),
      ),
      child: LayoutBuilder(
        builder: (context, room) => Row(
          spacing: 8,
          children: [
            if (onBack != null)
              BackButtonGhost(label: 'Back to the list', onPressed: onBack),
            Expanded(
              child: what == null
                  ? const SizedBox.shrink()
                  : path != null && !codeless
                  ? Row(
                      spacing: 8,
                      children: [
                        // The path keeps the most of the room, its
                        // file and symbols before the words.
                        Flexible(flex: 3, child: path!),
                        // What it says of the view: a file's path is the
                        // bar's, so what it holds alone; any other view's
                        // name, then what it holds, cut short together.
                        Flexible(
                          child: Text.rich(
                            TextSpan(
                              children: [
                                if (shows is! ReviewFileShows)
                                  TextSpan(
                                    text: '${what.name}  ',
                                    style: what.style,
                                  ),
                                TextSpan(text: what.rest),
                              ],
                            ),
                            maxLines: 1,
                            softWrap: false,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              fontSize: FontSizes.s,
                              color: palette.ink3,
                            ),
                          ),
                        ),
                        if (_linesOf(sections) case (
                          :final added,
                          :final removed,
                        ) when added > 0 || removed > 0)
                          ChangedLines(
                            added: added,
                            removed: removed,
                            style: const TextStyle(
                              fontFamily: Fonts.mono,
                              fontSize: 11,
                              fontWeight: FontWeight.w500,
                            ),
                          ),
                      ],
                    )
                  : Text.rich(
                      TextSpan(
                        children: [
                          TextSpan(text: what.name, style: what.style),
                          TextSpan(text: '  ${what.rest}'),
                          if (symbol != null)
                            TextSpan(
                              text: '  $symbol',
                              style: TextStyle(
                                fontFamily: Fonts.mono,
                                fontSize: 11.5,
                                fontWeight: FontWeight.w500,
                                color: palette.ink2,
                              ),
                            ),
                        ],
                      ),
                      maxLines: 1,
                      softWrap: false,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontSize: FontSizes.s,
                        color: palette.ink3,
                      ),
                    ),
            ),
            // Wrap, then its button, its icon alone where the code is
            // narrow, as docked beside its threads; History has no code to
            // wrap, nor a file to open.
            if (what != null && !codeless) CodeWrapButton(phone: phone),
            if (vsCode case final vsCode? when !codeless)
              VsCodeButton(link: vsCode.link, line: vsCode.line),
            if (news case (:final count, :final onPressed))
              // Its count's lenses read as it shows (S224).
              AsksLenses(
                page: review!.page,
                commits: sinceCommitsOf(review),
                child: Button(
                  // Generated code alone came: nothing it counts; its count
                  // with it once the lenses it counts are read (S224).
                  label: count != null && count > 0
                      ? "Review what's new · $count"
                      : "Review what's new",
                  small: true,
                  onPressed: onPressed,
                ),
              ),
            if (action != null)
              room.maxWidth < _wordsFrom
                  ? IconButtonGhost(
                      glyph: Glyphs.check,
                      label: action.label,
                      small: true,
                      onPressed: action.onPressed,
                    )
                  : Button(
                      label: action.label,
                      look: ButtonLook.ghost,
                      small: true,
                      onPressed: action.onPressed,
                    ),
          ],
        ),
      ),
    );
  }

  /// How wide the code's head is at the least for its button's words.
  static const _wordsFrom = 400.0;

  /// How many lines what shows adds and removes, as its files' rows count
  /// them (round 4's `.cv-r .dl`).
  static ({int added, int removed}) _linesOf(List<ReviewSection> sections) {
    var added = 0, removed = 0;
    for (final section in sections) {
      final (added: more, removed: fewer) = ReviewFile.linesOf(section.changes);
      added += more;
      removed += fewer;
    }
    return (added: added, removed: removed);
  }

  /// How tall it stands on the phone (round 2's `.phone .cd-h`).
  static const _phoneHeight = 36.0;
}

/// What [builder] builds with chat [id] as it is now, watched here alone,
/// so that its news, as each line its agent writes, builds what shows its
/// agent's face and nothing around it (A211); with none, nothing watched.
class _WithChat extends ConsumerWidget {
  const _WithChat(this.id, this.builder);

  final ChatId? id;
  final Widget Function(Chat? chat) builder;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final id = this.id;
    return builder(
      id == null
          ? null
          : ref.watch(
              chatsProvider.select(
                (chats) =>
                    chats.value?.where((each) => each.id == id).firstOrNull,
              ),
            ),
    );
  }
}
