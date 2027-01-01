import 'dart:async';
import 'dart:convert';
import 'dart:math' as math;
import 'package:flutter/foundation.dart' show ValueListenable, listEquals;
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_hooks/flutter_hooks.dart';
import 'package:hooks_riverpod/hooks_riverpod.dart';
import 'package:hooks_riverpod/misc.dart' show ProviderListenable;
import 'package:ruddr_client/github_lines.dart' show suggestionsIn;
import 'package:ruddr_client/message_words.dart' show titleRunsOf;
import 'package:ruddr_client/review_notes.dart' show reviewItselfPath;
import 'package:ruddr_client/waits_for_post.dart' show wordsAloneOnGitHub;
import 'package:url_launcher/url_launcher.dart' show LaunchMode;
import '../backend/backend.dart';
import '../backend/keyed_reads.dart';
import '../model/chat.dart' show ChatId;
import '../model/check_kinds.dart' show checkNameOf;
import '../model/check_log.dart' show CheckLogState;
import '../model/code_grammar.dart';
import '../model/count_label.dart';
import '../model/files.dart' show fileLinesOf;
import '../model/highlight.dart' show CodeToken;
import '../model/page.dart';
import '../model/page_change.dart' show PageChange;
import '../model/review.dart';
import '../model/quoted_words.dart';
import '../model/project.dart' show ProjectId;
import '../model/pull_request.dart' show PullRequest, PullRequestIssue;
import '../model/pull_standing.dart' show PullOfProject, PullOfReview;
import '../model/review_tests.dart' show ReviewTests;
import '../model/shortcuts.dart';
import '../model/thread.dart' show YourImage;
import '../model/work.dart' show WorkWaits;
import '../theme/form_factor.dart';
import '../theme/motion.dart';
import '../theme/palette.dart';
import '../theme/text_size.dart';
import '../theme/tokens.dart';
import '../widgets/buttons.dart';
import '../widgets/among_words.dart';
import '../widgets/control.dart';
import '../widgets/escape_order.dart';
import '../widgets/fold.dart';
import '../widgets/reported.dart';
import '../widgets/scrolled_in.dart';
import '../widgets/shown_fade.dart';
import '../widgets/glyph.dart';
import '../widgets/middle_click.dart';
import '../widgets/middle_cut.dart' show lineWidthOf;
import '../widgets/popover.dart' show Popover, PopoverAsks;
import '../widgets/state_fade.dart';
import '../widgets/view_swap.dart';
import '../widgets/whole_line.dart';
import '../widgets/whole_pixels.dart';
import '../widgets/width_builder.dart';
import '../widgets/wheel_glide.dart' show GlideScrollView;
import 'begun_notes.dart';
import 'box_history.dart';
import 'decision_view.dart' show BackButtonGhost;
import 'decisions_state.dart';
import 'file_stands.dart';
import 'files_state.dart' show FilesTree;
import 'github_words.dart' show WordsForGitHub;
import 'keys_place.dart' show KeysCode;
import 'list_beside.dart';
import 'list_groups.dart' show ChangedLines;
import 'margin.dart' show CardShift, ThreadCardLook;
import 'mentions.dart';
import 'message_images.dart' show PageImages;
import 'message_text.dart'
    show SuggestedLines, launchLinkProvider, suggestionOf;
import 'on_show.dart';
import 'page_acts.dart';
import 'page_edit.dart' show PageMode;
import 'page_pane.dart';
import 'page_links.dart' show openPageLink;
import 'page_pictures.dart' show PagePictures, PictureSizes;
import 'page_reads.dart';
import 'page_selection.dart' show PageQuoted;
import 'pane_room.dart' show AcrossPane;
import 'new_note_sent.dart';
import 'note_on.dart';
import 'pages_state.dart';
import 'read_selection.dart';
import 'calls.dart' show appInSightProvider;
import 'composer.dart'
    show
        boxHolds,
        boxSendsProvider,
        composerDraftsProvider,
        composerNotSentProvider;
import 'composer_images.dart' show noImagesOnGitHub;
import 'check_log_view.dart';
import 'code_cursor.dart';
import 'code_layout.dart';
import 'code_left.dart';
import 'code_path.dart';
import 'code_texts.dart';
import 'code_wrap.dart';
import 'code_peek.dart';
import 'code_reads.dart';
import 'review_code.dart';
import 'kept_views.dart' show KeptSwitcher;
import 'review_threads.dart';
import 'send_to.dart';
import 'sent_once.dart';
import '../phone/app_bar.dart';
import '../phone/phone_page.dart' show PhoneRoute;
import 'find_field.dart' show FindKeys;
import 'kept_boxes.dart';
import 'review_begun.dart';
import 'review_checks.dart';
import 'review_conversation.dart';
import 'review_find.dart';
import 'review_go_to.dart';
import 'review_history.dart';
import 'review_left.dart';
import 'review_list.dart';
import 'side_panel.dart' show SideLine, sideWidthsProvider;
import 'issue_glance.dart' show IssueGlanceOver, issueGlanceProvider;
import 'project_prs.dart'
    show IssueOpens, closesBadgesOf, pullRequestsKeptProvider;
import 'pull_actions.dart';
import 'side_widths.dart';
import 'window_frame.dart' show windowFrameProvider;
import 'review_post.dart';
import 'review_state.dart';
import 'review_steps.dart';
import 'review_tests.dart';
import 'standing_card.dart' show CardStands;
import 'vs_code.dart';
import 'out_of_reach.dart' show serverReachProvider;
import 'warm_chat.dart' show WarmScope;
import 'window_keys.dart' show Keys;
import 'time.dart' show clockProvider, dayLabel;
import 'trail.dart' show PlaceKind;
import 'on_its_way.dart';
import 'check_log_state.dart' show checkFindProvider, checkLogProvider;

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
/// alone in the code's place (review.md, *Round 5*'s *Threads*). On the
/// phone its threads stand in the page's sheet, as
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
    this.onBack,
    this.backTip = 'Back',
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

  /// Back to where it was opened from, in its bar's first place, null for
  /// none; its tip says where, [backTip].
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

/// Where a thread stands in the review (A213; review.md, *Round 5*'s
/// *Threads*), always in the code's place: alone there, its lines as
/// written, at Conversation's top, a PR's on the review itself, in its
/// file's pile, or under its lines; or, the review closed, alone there,
/// its lines as its note keeps them (S291; review/p7 A).
enum _Kind { alone, conversation, pile, lines, closed }

/// A thread's place, one value (A213; the coordinator's ruling on round 3,
/// 2026-12-02): its [kind], the [file] it stands in, and its [lines] as
/// the review places them; an open card that changes any of them by no
/// pick of yours is followed where it stands now.
typedef _Place = ({_Kind kind, String? file, CodeLines? lines});

class _ReviewPaneState extends ConsumerState<ReviewPane>
    with
        TickerProviderStateMixin,
        CodeReads<ReviewPane>,
        CodePeeks<ReviewPane, _PeekAt>
    implements CheckLogFiles {
  /// How far down the code of what shows is, and its rows as laid out
  /// (A133). Each pick scrolls and lays out its own, as the one before
  /// cross-fades out with its own, so that a row moving in one never
  /// reaches the other's rows (A213); those are kept until the next pick
  /// finds them gone.
  late CodeLayout _layout = _layoutOf();
  late ScrollController _scroll = _scrollOf(_layout);
  final _scrolls = <(ScrollController, CodeLayout, ScrollController)>[];
  ReviewShows? _scrolled;

  /// Its code's scroll, whose view stops below a file whose lines are on
  /// their way while they wrap, and keeps what it shows as they come
  /// ([CodeScrollController]).
  ScrollController _scrollOf(CodeLayout layout) => CodeScrollController(layout)
    ..addListener(_moves.moved)
    ..addListener(_colourInView);

  /// The files' whole texts at their ends, which their brackets and their kept
  /// scopes read.
  final _texts = CodeTexts();

  /// The pages it read its Markdown files into (A705).
  final _pages = PagesRead();

  /// How [file] reads in the code: as its page, or on its way to it, or as its
  /// lines, null ([PagesRead.of]), as your pick has every Markdown file of every
  /// review.
  PageRead? _pageOf(ReviewFile file) {
    if (ref.read(reviewPagesProvider) != PageMode.read) return null;
    return _pageIn(file);
  }

  /// [file]'s page, whatever your pick; null for one that has none.
  PageRead? _pageIn(ReviewFile file) {
    final review = ref.read(reviewScopedProvider(widget.page)).value;
    return review == null
        ? null
        : _pages.of(
            file,
            textOf: (side) => review.linesAt(file, side),
            failed: (side) => review.textFailed(file, side),
          );
  }

  /// The files in view take their colours before those you passed on the way
  /// to them, the one under the bar first ([ChangesGrammar.next]; A732): as
  /// the code scrolls and as it's laid out.
  void _colourInView() {
    if (!mounted || !_scroll.hasClients || !OnShow.now(context)) return;
    final position = _scroll.position;
    if (!position.hasPixels || !position.hasViewportDimension) return;
    final first = _layout.rowInView(
      _layout.metrics.top + cursor.keptOver,
      position.pixels,
    );
    final last = _layout.rowInView(position.viewportDimension, position.pixels);
    if (first == null || last == null) return;
    final files = <ReviewFile>[];
    for (var at = first; at <= last; at++) {
      final file = _layout.rows[at].file;
      if (!identical(file, files.lastOrNull)) files.add(file);
    }
    ref.read(changesGrammarProvider).next(files);
  }

  /// Says that the code moved, for the window to keep where it stands
  /// (L630).
  late final CodeMoves _moves = ref.read(codeMovesProvider);

  CodeLayout _layoutOf() =>
      CodeLayout(pictures: _pictures)..addListener(_moves.moved);

  /// The code's scrolls and rows for [shows], new ones once the pick
  /// changed, the last one's as they were while it fades out.
  void _scrollFor(ReviewShows? shows) {
    if (shows == _scrolled) return;
    _scrolled = shows;
    _scrolls.removeWhere((each) {
      if (each.$1.hasClients) return false;
      each.$1.dispose();
      each.$2.dispose();
      each.$3.dispose();
      return true;
    });
    _scrolls.add((_scroll, _layout, _phoneAcross));
    _stands.dispose();
    _layout = _layoutOf();
    _scroll = _scrollOf(_layout);
    _stands = _standsOf();
    _phoneAcross = ScrollController();
    _laidFor = null;
    // On the view that shows: a new pick leaves it nowhere.
    cursor.clear();
  }

  /// Where you left the review's code, whichever pane showed it.
  late final ReviewLeft _left = ref.read(reviewLeftProvider(widget.page));

  /// Keeps where its code stands, as a file's is kept in Files: a new one
  /// for each pick's rows and scroll. With a new note's box open as it comes
  /// back, the box is in sight ([_showBox]).
  late FileStands<ReviewSpot> _stands = _standsOf();
  FileStands<ReviewSpot> _standsOf() => FileStands(
    _layout,
    _scroll,
    left: _left,
    kept: () => _left.at(_laid.review, _laid.shows, _laid.goes),
    spotAt: _spotAt,
    now: _standsNow,
    under: () => _layout.metrics.top + cursor.keptOver,
    stood: _showBox,
  );

  /// The text the line of [spot], which the last window handed over, was read
  /// in, once it's [read] ([_readThen]).
  ({ReviewSpot spot, bool read, List<String>? text})? _then;

  /// Whether the pane is still to take where you left the review as it comes
  /// on screen ([_comeBack]): new, or kept built with another pane having
  /// shown the review since; and the pick of the place it stood under then,
  /// which the code went to there.
  bool _comes = true;
  int? _cameFor;

  /// Whether it's on show, as it turns ([OnShow]).
  ValueListenable<bool>? _onShow;

  /// Hears whether the pane is on show, as it builds.
  void _hearOnShow() {
    final onShow = OnShow.shownIn(context);
    if (identical(onShow, _onShow)) return;
    _onShow?.removeListener(_turned);
    _onShow = onShow..addListener(_turned);
  }

  /// Kept built, the pane comes on show: it builds in that frame only for a
  /// place another pane told meanwhile.
  void _turned() {
    if (!mounted || !(_onShow?.value ?? false) || !_stands.toldSince) return;
    setState(() => _comes = true);
  }

  /// The review comes on screen in this pane, new or kept built, where you
  /// left it, whichever pane showed it, if nothing picked where it goes
  /// since, before its code is laid out: its file whole, or with the folds
  /// you had opened, as it stood.
  void _comeBack(Review? review, ReviewShows? shows, int goes) {
    if (review == null || !_comes) return;
    _comes = false;
    final spot = _left.at(review, shows, goes);
    if (spot == null) return;
    _cameFor = goes;
    _stands.comesTo(spot);
    if (_fileRead(spot, review) case final file?) {
      if (_wholeLeaving == file.path) _wholeLeaving = null;
      spot.whole ? _whole.add(file.path) : _whole.remove(file.path);
      _foldsOpen.removeWhere((_, fold) => fold.path == file.path);
      if (!file.folded) {
        _unfolded.removeAll([for (final change in file.changes) change.id]);
      }
    }
    _foldsOpen.addAll(spot.folds);
    _unfolded.addAll(spot.diffs);
    _rowsVersion++;
  }

  /// Reads the text [spot]'s line was read in, which a commit since the last
  /// window handed it over moved, for the code to stand at the line it is
  /// now: at its number until then.
  Future<void> _readThen(ReviewSpot spot) async {
    _then = (spot: spot, read: false, text: null);
    final text = await textThen(
      ref.read(backendProvider),
      widget.page,
      commit: spot.commit,
      blob: spot.blob,
    );
    if (!mounted || !identical(_stands.back, spot)) return;
    setState(() => _then = (spot: spot, read: true, text: text));
  }

  /// Where [spot]'s line stands in its file as the code shows it, wherever a
  /// commit since moved it; null once its file left the review.
  StandsNow? _standsNow(ReviewSpot spot) {
    final review = _laid.review;
    final file = review == null ? null : _fileRead(spot, review);
    if (review == null || file == null) return null;
    if (file.linesComing) return (line: null, last: false);
    final text = review.linesAt(file, spot.line.side);
    final blob = file.blobAt(spot.line.side);
    if (spot.text == null &&
        blob != spot.blob &&
        !identical(_then?.spot, spot)) {
      unawaited(_readThen(spot));
    }
    final then = identical(_then?.spot, spot) ? _then : null;
    return (
      line: spot.lineIn(file, text, then: then?.text),
      last: (then?.read ?? true) && (blob == null || text != null),
    );
  }

  /// [code], which shows the review as it's laid out, standing where you left
  /// it as it comes on screen, and leaving where it stands as it goes: with
  /// the pane, or as the list takes its place. Unpicked, what it shows stays
  /// what the review shows, wherever its first file stands since, but as the
  /// list takes its place.
  Widget _keptWhereItStands(Widget code) {
    final stands = _stands;
    final places = ref.read(reviewPlaceProvider(widget.page).notifier);
    return CodeStands(
      onComes: stands.comes,
      onLeaves: () {
        final spot = stands.leaves();
        if (spot == null) return;
        // Once the pane is off show, as nothing changes while the tree does.
        scheduleMicrotask(() {
          if (!mounted || !OnShow.now(context)) places.stayAt(spot.shows);
        });
      },
      child: code,
    );
  }

  /// The spot of the line [read] in the review as the code shows it; none for
  /// a file that left it.
  ReviewSpot? _spotAt(({CodeLines line, double at}) read) {
    final (:review, :shows, :goes) = _laid;
    if (review == null || shows == null) return null;
    final (:line, :at) = read;
    final file = fileHolding(line, review);
    if (file == null) return null;
    return ReviewSpot(
      shows: shows,
      goes: goes,
      line: line,
      at: at,
      commit: review.endsOf(file.path).head,
      blob: file.blobAt(line.side),
      text: review.linesAt(file, line.side),
      file: file,
      whole: _whole.contains(file.path) && _wholeLeaving != file.path,
      folds: {
        for (final MapEntry(:key, :value) in _foldsOpen.entries)
          if (value.path == file.path) key: value,
      },
      diffs: {
        if (!file.folded)
          for (final change in file.changes)
            if (_unfolded.contains(change.id)) change.id,
      },
    );
  }

  /// The review and what of it the code's rows were last laid out for, and
  /// how many times what it shows had been picked ([ReviewPlace.goes]).
  ({Review? review, ReviewShows? shows, int goes}) _laid = (
    review: null,
    shows: null,
    goes: 0,
  );

  /// [review], about to be laid out as [shows] shows it, may have another text
  /// of the file you read, as a commit came in under you: the line you read
  /// stands where it stands, wherever the commit moved it.
  void _movesUnder(Review? review, ReviewShows? shows) {
    final (review: was, shows: showed, goes: _) = _laid;
    if (review == null ||
        was == null ||
        shows == null ||
        shows != showed ||
        identical(review.files, was.files)) {
      return;
    }
    _stands.textComes(
      unless: (spot) {
        final file = _fileRead(spot, review);
        return file == null || file.blobAt(spot.line.side) == spot.blob;
      },
    );
  }

  /// Brings the new note's box open into sight, whole where the view holds
  /// it, where it doesn't stand so: the code moves to it as to a card placed
  /// anew ([_followCard]), a frame or two measuring it as it comes in view.
  void _showBox({int frames = 3}) {
    if (!mounted || _phone || !_stillOpen(null) || !_scroll.hasClients) return;
    _showsBox = !_newPlaced;
    if (_showsBox) return;
    final at = _layout.indexOf(('thread', null));
    if (at == null) return _followCard(null, null);
    final position = _scroll.position;
    final view = position.viewportDimension;
    final under = _layout.metrics.top + cursor.keptOver;
    final top = _layout.inView(at, position.pixels);
    final height = _layout.heightAt(at);
    if (top >= under && top + height <= view) return;
    final to = cardLandsAt(height, tall: view, under: under);
    if ((top - to).abs() < 1) return;
    _followCard(null, to);
    if (frames == 0) return;
    WidgetsBinding.instance
      ..addPostFrameCallback((_) => _showBox(frames: frames - 1))
      ..ensureVisualUpdate();
  }

  /// The file [spot]'s line is in, in [review], by its name there now
  /// ([Review.fileNow]); null once it left it.
  ReviewFile? _fileRead(ReviewSpot spot, Review review) =>
      fileHolding(spot.line, review) ?? review.fileNow(spot.line.file);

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

  /// The review's one card open, a thread's or a new note's box, wherever
  /// it stands (A213; [reviewCardProvider]): while it's open, you're in it,
  /// and what the review reads waits while it's on screen
  /// ([reviewHoldProvider]).
  ReviewCard? get _card => ref.read(reviewCardProvider(widget.page));

  /// What holds a commit while the card open is on screen, which asks this
  /// pane ([_cardOnScreen]) as long as it stands.
  late final ReviewHold _hold = ref.read(
    reviewHoldProvider(widget.page).notifier,
  );
  late final VoidCallback _leaveHold;

  /// Whether the card open is on screen in this pane (A513; review.md, *The
  /// thread you're in holds still*), as it's drawn now: never in a panel or
  /// a chat that isn't shown, nor where the pane doesn't draw it
  /// ([_cardDrawn]).
  bool _cardOnScreen() => mounted && OnShow.now(context) && _cardDrawn();

  /// Whether this pane draws the card open, on show or not: never under the
  /// list in the code's place, nor, on lines, behind Conversation, but
  /// scrolled out of the code's view too, whose lines a commit would move
  /// under you. A new note's box on a branch's review itself, or whose file
  /// left the review, stands in the list's Threads ([_newInList]). On the
  /// phone, a thread and a box on lines stand in the sheet.
  bool _cardDrawn() {
    if (_phone && !(_composing && _newOnItself)) {
      return _threadUp || _composing;
    }
    final review = _standing;
    if (review == null) return false;
    final conversation = _shown is ReviewConversationShows;
    switch (_card) {
      case null:
        return false;
      case ReviewNoteBox() when _newInList:
        return (_besideNow ? _listShown : _listInPlace) &&
            ref.read(reviewPlaceProvider(widget.page)).keyedIn(review) ==
                ReviewKey.threads;
      case ReviewNoteBox(:final onItself):
        return !_listInPlace &&
            conversation == onItself &&
            (onItself || _newFileIn(review) != null);
      case ReviewThreadCard(:final note):
        final thread = _threadNamed(note);
        if (thread == null || _listInPlace) return false;
        return switch (_placeOf(thread, review).kind) {
          _Kind.alone || _Kind.closed => true,
          _Kind.conversation => conversation,
          _Kind.pile || _Kind.lines => !conversation,
        };
    }
  }

  /// The thread that stands open, by its key, its card drawn whole where
  /// it stands, given the window or docked: a note in GitHub's thread, as a
  /// chat's line names it, by GitHub's thread's key (A197); none on the
  /// phone, whose threads stand in its sheet.
  String? get _threadOpen => switch (_card) {
    ReviewThreadCard(:final note) when !_phone => _keyOf(note),
    _ => null,
  };

  /// The key of the thread [note] names, by its key or by your note's
  /// number in it ([reviewThreadNamed]); [note] itself for one the review
  /// doesn't hold.
  String _keyOf(String note) => _threadNamed(note)?.key ?? note;

  /// The threads whose growth moves now, by their notes, a new note's box
  /// by none, each on the code's one clock (motion.md, *The review*: a
  /// thread under its lines opens down from its folded line, and folds back
  /// up into it).
  final _threadsMoving = <String?>{};

  /// The thread on a PR's review itself that its row in Threads opened, by
  /// its key, while you're in it, as its card says
  /// ([ReviewThreadCard.alone]), in every pane of the review: it stands at
  /// Conversation's top, and Threads opens it alone in the code's place, as
  /// every thread Threads opens on the review itself (review.md, *Round 5*'s
  /// *Threads*; the coordinator's answer on A306). Opened from
  /// Conversation, or from its line in the chat, it opens at Conversation's
  /// top.
  String? get _itselfAlone => switch (_card) {
    ReviewThreadCard(:final note, alone: true) when !_phone => _keyOf(note),
    _ => null,
  };

  /// Each of the review's threads by its key, whether it stands open, not
  /// resolved, as the last build read them ([_threadsCame]): none before
  /// its notes are read; and whether GitHub's threads were read then.
  Map<String, bool>? _stood;
  var _stoodGitHub = false;
  List<ReviewThread>? _stoodFor;

  /// Whether the thread [key] names stands open in the code's place, not
  /// resolved (review-threads/p1 A), whichever thread you're in.
  bool _standsOpen(String key) => switch (_threadNamed(key)) {
    final thread? => reviewThreadOpen(thread),
    null => false,
  };

  /// The review's threads as they came, [threads] of [review]
  /// (review-threads/p1 A): one resolved folds to its line, and one
  /// opened again, or a new one not resolved, opens down from it, each on
  /// the code's one clock, but the one you're in, which stays as it is
  /// until you leave it. Those the review shows as its notes, or GitHub's
  /// threads, are first read stand as they are, at once.
  void _threadsCame(Review? review, List<ReviewThread> threads) {
    if (_phone ||
        review == null ||
        !ref.read(pageViewProvider(widget.page)).hasValue) {
      return;
    }
    // Read again only as they're placed again ([reviewThreadsProvider]).
    if (identical(threads, _stoodFor)) return;
    _stoodFor = threads;
    final was = _stood;
    final github = review.github != null;
    final githubCame = github && !_stoodGitHub;
    _stoodGitHub = github;
    final now = _stood = {
      for (final thread in threads) thread.key: reviewThreadOpen(thread),
    };
    if (was == null) return;
    for (final MapEntry(:key, value: stands) in now.entries) {
      final before = was[key];
      if (before == stands || key == _threadOpen) continue;
      if (before == null &&
          (!stands || (githubCame && isGitHubThreadKey(key)))) {
        continue;
      }
      _growThread(key, to: stands ? 1 : 0);
      if (stands) _keepBoxInSight();
    }
  }

  /// Whether the new note's box is kept in sight now, and since when, by the
  /// frames' clock; none before the first of them.
  bool _keepsBox = false;
  Duration? _keepsBoxSince;

  /// Keeps the new note's box open in sight as what comes over it opens, as the
  /// comment you sent from it does under its lines, and as it says why that
  /// didn't go (review.md, *The thread you're in holds still*: "never the card
  /// out of view"): the code moves under it, frame by frame, by as little as
  /// shows its foot over the pill. One you had scrolled out of sight stays so,
  /// and a scroll of yours meanwhile ends it.
  void _keepBoxInSight() {
    if (_phone || !_stillOpen(null)) return;
    if (_boxStands() case (:final past, foot: >= 0) when past < 1) {
      _keepsBoxSince = null;
      if (_keepsBox) return;
      _keepsBox = true;
      var stood = _scroll.position.pixels;
      void keep(Duration at) {
        final since = _keepsBoxSince ??= at;
        if (!mounted ||
            !_stillOpen(null) ||
            !_scroll.hasClients ||
            _scroll.position.pixels != stood) {
          _keepsBox = false;
          return;
        }
        final position = _scroll.position;
        if (_boxStands() case (:final past, foot: _) when past > 0) {
          position.jumpTo(
            math.min(position.pixels + past, position.maxScrollExtent),
          );
        }
        // Its time ends it on a frame that moves nothing: one that came late
        // can hold all of what opened.
        if (position.pixels == stood && at - since > Motion.full.long) {
          _keepsBox = false;
          return;
        }
        stood = position.pixels;
        WidgetsBinding.instance
          ..addPostFrameCallback(keep)
          ..ensureVisualUpdate();
      }

      WidgetsBinding.instance
        ..addPostFrameCallback(keep)
        ..ensureVisualUpdate();
    }
  }

  /// Where the new note's box stands in the code's view: how far down it its
  /// [foot] is, from under what's kept over its rows; and how far [past] the
  /// view that is, over its pill, or its head from the view's top where that's
  /// less, as in a view that can't hold it whole. None where the code doesn't
  /// hold it.
  ({double foot, double past})? _boxStands() {
    final at = _layout.indexOf(('thread', null));
    if (at == null || !_scroll.hasClients) return null;
    final position = _scroll.position;
    final under = _layout.metrics.top + cursor.keptOver;
    final top = _layout.inView(at, position.pixels);
    final foot = top + _layout.heightAt(at);
    return (
      foot: foot - under,
      past: math.min(
        foot - (position.viewportDimension - codeFoot),
        top - under,
      ),
    );
  }

  /// Whether the pointer going down now went down in the open card, for
  /// the code to hear after the card does, as it routes the same pointer
  /// on ([_downInCard]); and the card open as one went down in the code
  /// outside it, which its click's end closes ([_downInCode]).
  bool _inCard = false;
  ReviewCard? _downOutside;

  /// A pointer down in the card open: the code, routing the same pointer
  /// on, hears it as one in the card, and the next pointer, the code's
  /// alone, as one outside it, wherever the card stands, under its lines,
  /// in a pile, alone in the code's place or at Conversation's top.
  void _downInCard(PointerDownEvent event) {
    _inCard = true;
    scheduleMicrotask(() => _inCard = false);
  }

  /// The files whose pile of outdated threads at their foot stands open,
  /// by their paths (A196; review.md, *A GitHub thread*), each opening or
  /// folding on the code's one clock: a pile opens down from its line as
  /// the code below glides down, and folds back up into it, as a thread
  /// inline does (motion.md, *The review*).
  final _pilesOpen = <String>{};

  /// How far each fold stands open (review.md, *Round 5*'s *The code*:
  /// a click opens 20 more toward the change, or all of them), by its key
  /// ([CodeFold.key]), at the head of its file it was opened at; the files
  /// shown whole, by their paths (Whole file), each fold of theirs open,
  /// as long as the review stands open in the pane, as its folds are; those
  /// of the file you left it on, as you come back too ([_comeBack]).
  final ReviewFolds _foldsOpen = {};
  final _whole = <String>{};

  /// The folds whose lines are being read from the server, as the review
  /// didn't hold their file's text yet (S117; [reviewLinesHeldProvider],
  /// which holds them once read), by their keys, and why those that
  /// couldn't be read failed.
  final _reading = <String>{};
  final _failed = <String, ViewFailed>{};

  /// The newest read of a fold's lines on its way, by the fold's key: the
  /// fold says it reads them till that one ends, as one begun after
  /// another drops it ([_reads]).
  final _readingBy = <String, KeyedRead<Object>>{};

  /// How far the folds whose lines grow open, or fold back, stood before,
  /// by their keys, a folded file opening by its own ([foldedKeyOf]),
  /// while [_foldIn] moves them (motion.md, as a fold opens).
  var _growingFrom = const <String, CodeFoldOpened>{};

  /// The folded files whose lines were read as they opened (S160, S202),
  /// read by their grammars before they open, by their one change's id,
  /// which keys its content; and those being read.
  final _folded = <String, ReviewFile>{};
  final _foldedReading = <String>{};

  /// The commits that wrote the lines of the folded files read as they
  /// opened (S517), by their one change's id: the file read whose lines
  /// they are, the ends of its folder they were asked at ([Review.endsOf]),
  /// and the commits once they came after its lines, none while they're
  /// on their way. What [_writtenOf] gives the code while [_folded] holds
  /// that file, at those ends.
  final _foldedWriters =
      <
        String,
        ({
          ReviewFile read,
          ({String base, String head}) ends,
          ReviewWriters? writers,
        })
      >{};

  /// Who wrote [review]'s files' lines that came bare, and the folded
  /// files' whose lines the code holds as they were read when they opened,
  /// at their folders' ends now; those whose commits haven't come at them
  /// coming (S517; [fadedIn]).
  ReviewWritten _writtenOf(Review? review) {
    var written = review?.written ?? ReviewWritten.none;
    if (review == null) return written;
    for (final MapEntry(key: id, value: file) in _folded.entries) {
      written = switch (_foldedWriters[id]) {
        (:final read, :final ends, writers: final writers?)
            when identical(read, file) && ends == review.endsOf(file.path) =>
          written.cameTo(file.path, writers),
        _ => written.comingTo(file.path),
      };
    }
    return written;
  }

  /// Keeps of the folded files read as they opened, and of the commits
  /// that wrote their lines, those [review] still holds folded, by their
  /// one change's id ([foldedIdsOf]): what a new head changed no longer
  /// stands.
  void _foldedStanding(Review review) {
    final ids = foldedIdsOf(review);
    _folded.removeWhere((id, _) => !ids.contains(id));
    _foldedWriters.removeWhere((id, _) => !ids.contains(id));
  }

  /// What the code went on to once the commits that wrote a file's lines
  /// came after them ([_onceWritten]), once [review] has them.
  void _writtenCame(Review? review) {
    if (_onceWritten case (
      :final path,
      :final again,
      :final read,
    ) when review != null && !review.written.coming.contains(path)) {
      _onceWritten = null;
      WidgetsBinding.instance
        ..addPostFrameCallback((_) {
          if (mounted && read.lands) again();
        })
        ..ensureVisualUpdate();
    }
  }

  /// A new head keeps a folded file's lines read as its fold opened, as
  /// its one change stands, but moves its folder's ends: the commits that
  /// wrote them are read again at the new ones (S517; SPEC §12.5), those
  /// read at the old ones no longer standing ([_writtenOf]). A folded file
  /// whose change it changed, or that it left unfolded, holds them no
  /// more ([_foldedStanding]): its code is the review's again.
  void _foldedMoved(Review? review) {
    if (review == null) return;
    _foldedStanding(review);
    for (final MapEntry(key: id, value: opened) in _folded.entries) {
      if (_foldedWriters[id] case (
        :final read,
        :final ends,
        writers: _,
      ) when identical(read, opened) && ends == review.endsOf(opened.path)) {
        continue;
      }
      unawaited(_foldedCommits(ref.read(backendProvider), id, opened));
    }
  }

  /// The generated file shown alone that the code opened by itself, as a
  /// click on its row asks, and its change: each pick, and each new head
  /// that changes it, once.
  (ReviewShows?, String?)? _generatedShown;

  /// What the code shows, as the last build read it, which a peek stands
  /// over ([CodePeeks]; A102).
  ReviewShows? _shown;
  late final _foldIn = AnimationController(vsync: this, value: 1)
    ..addStatusListener(_grown)
    ..addStatusListener(_wholeFolded);

  /// The files whose lines are on their way (S224), by their paths, each
  /// timed to its still bars showing; whether each's bars show, which its
  /// rows hear by themselves, so that neither the pane nor the code builds
  /// again as they do (A273's measure); and those whose lines came after
  /// they did, each fading in where they stood on a clock of its own, so
  /// that lines coming later never start another's over (loading.md: what
  /// comes sooner shows at once; review.md, *Round 5*'s *Loading*;
  /// motion.md).
  final _readingTimers = <String, Timer>{};
  final _readingShown = <String, ValueNotifier<bool>>{};
  final _linesRises =
      <String, ({AnimationController rise, CurvedAnimation curved})>{};

  late final _foldInCurved = Motion.curved(_foldIn);

  /// The accepted changes whose diff you showed again (show diff), and the
  /// folded files you opened, by their keys; the changes whose diff folds
  /// away or opens back now, as a mark or show diff moves it (motion.md,
  /// *The review*; round 4's *A check on each change*), each from when it
  /// was asked on the code's one clock, so that one asked while another
  /// moves leaves that one moving where it was (A133).
  final _unfolded = <String>{};
  final _foldingNow = <String>{};

  /// The changes that share a box on the pages the code shows ([boxesOnPage]),
  /// by their ids, each box's two or more; and the sections and the pages
  /// they're read of.
  List<Set<String>> _sharing = const [];
  (List<ReviewSection>, List<PageChange?>)? _sharingFor;

  void _readSharing(List<ReviewSection> sections) {
    final pages = [
      for (final section in sections)
        section.file.folded ? null : _pageOf(section.file)?.page,
    ];
    if (_sharingFor case (
      final of,
      final read,
    ) when identical(of, sections) && listEquals(read, pages)) {
      return;
    }
    _sharingFor = (sections, pages);
    _sharing = [
      for (final (at, ReviewSection(:file, :changes)) in sections.indexed)
        if (pages[at] case final page?)
          for (final box in boxesOnPage(file, page, changes))
            if (box.length > 1) {for (final change in box) change.id},
    ];
    _marksRead = null;
  }

  /// [change], by its id, and those its box marks with it on its page.
  Set<String> _sharedWith(String change) => _sharing.firstWhere(
    (shared) => shared.contains(change),
    orElse: () => {change},
  );

  /// Those its box marks with it, but for itself; none for none.
  Set<String> _besides(String? change) =>
      change == null ? const {} : _sharedWith(change).difference({change});

  /// [marked] as the code's boxes have it: those that share one are marked once
  /// all of them are.
  Set<String> _marksIn(Set<String> marked) {
    final partly = {
      for (final shared in _sharing)
        if (!marked.containsAll(shared)) ...shared.intersection(marked),
    };
    if (partly.isEmpty) return marked;
    if (_marksRead case (final of, final read)? when identical(of, marked)) {
      return read;
    }
    final read = marked.difference(partly);
    _marksRead = (marked, read);
    return read;
  }

  (Set<String>, Set<String>)? _marksRead;

  /// The changes whose diffs show again, all that share a box once one's does.
  Set<String> get _showing => {
    ..._unfolded,
    for (final shared in _sharing)
      if (shared.any(_unfolded.contains)) ...shared,
  };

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

  /// What the code goes on to once the commits that wrote the lines of the
  /// file at [path] come after them (S517), as History's Go to tells a
  /// commit's lines apart by them: only while [read], begun as it waits,
  /// lands ([_reads]).
  ({String path, VoidCallback again, KeyedRead<Object> read})? _onceWritten;

  /// The view's one count now ([ReviewPlace.view]).
  int get _view => ref.read(reviewPlaceProvider(widget.page)).view;

  @override
  Object? get peekView => _view;

  /// What the code reads, and goes on to, by what each is for (SPEC
  /// §12.5): a fold's lines or a folded file's, each landing only while
  /// the view is the one it began under ([ReviewPlace.view]) and its file
  /// still at the base and head it was read at; what the code goes on to
  /// once the lines it goes to show, only under that view; a fold's
  /// colours, read after its text, only while the fold holds that text;
  /// and the commits that wrote a folded file's lines, read after them
  /// (S517), only while its file is still at the base and head they were
  /// asked at, whatever the view.
  late final _reads = KeyedReads<Object>(
    (read) => switch (read) {
      (lines: _, path: final String path) => (
        view: _view,
        ends: ref.read(reviewShownProvider(widget.page)).value?.endsOf(path),
      ),
      (commitsOf: _, path: final String path) =>
        ref.read(reviewShownProvider(widget.page)).value?.endsOf(path),
      _ => _view,
    },
  );

  /// The peek opening, closing, following a name or going back in it
  /// changes what the review shows: the view counts it.
  @override
  void peekShowsAnew() =>
      ref.read(reviewPlaceProvider(widget.page).notifier).peekChanged();

  /// The lines a new note takes, kept as its box folds away, or whether
  /// it's on the review itself ([_newOnItself]), none; and whether it is
  /// being written, as the review's card is its box ([ReviewNoteBox]). They
  /// stand where the review shown has them now ([_placeNew]).
  CodeLines? _new;
  bool _newOnItself = false;

  /// The new note's lines as you read them, whether one of them changed or
  /// went since, and whether they were placed in what's shown, before which
  /// its box isn't in the code; and whether it's to be brought into sight
  /// then ([_showBox]).
  NoteOn? _newOn;

  /// The box it's written in, its place's own (A704), and where that stands:
  /// under its lines, or where its row was as you opened it.
  KeptBox? _newBox;
  var _newPlace = ReviewThreadPlace.lines;
  bool _newOutdated = false;
  bool _newPlaced = false;
  bool _showsBox = false;
  bool _composing = false;

  /// The commit the new note's lines are at, as its box says: one of a
  /// commit's file in History is written at that commit (A296).
  String? _newAt;
  final _focus = FocusNode();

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

  /// Whether a PR's Post card is open on the desktop, and whether it stands
  /// over the code, as last laid out: where that has no room left beside it
  /// (A725; review.md, *Post review, from its button*).
  final _post = CardStands();
  var _postCovers = true;

  /// The phone's Post sheet, opened from here; and, once a tap on a comment in it
  /// took you to the code, what goes back to what it stood over, until you leave
  /// the code or it's posted. The code's foot has Post review then, which goes
  /// back to the sheet as you left it, as Back does ([_backToPost]); and whether
  /// the code showed as last built.
  final _postAsks = PopoverAsks();
  VoidCallback? _underPost;
  bool get _fromPost => _underPost != null;
  var _wasInCode = false;

  /// What you left of the checks and their logs as you went to the code (A750).
  final _checksLeft = ChecksLeft();

  /// The check whose log took you to the code on the phone, which Back goes back
  /// to, until you leave the code.
  String? _underLog;

  late final VoidCallback _leaveEscapes = EscapeOrder.join(_escape);
  late final VoidCallback _leaveFinds = FindKeys.brings(_bringFind);

  /// Whether the first look said Seen.
  bool _sawFirst = false;

  /// The thread whose card holds the focus, your cursor in its box.
  String? _focusIn;

  /// The open it told while it shows to you (S736), with the ask of its
  /// agent's that waited on you then, by when it asked (A199), null for
  /// none: another ask tells it again, as does its showing again, you back
  /// in front of it, the server reached again, or its next build after a
  /// tell that failed. Null while none is told.
  ({({DateTime? since})? asked})? _toldOpened;

  /// What it tells the server as it shows, as it last built: the ask that
  /// waits on you, the review, whether a chat's preview follows it, and
  /// whether the server is out of reach.
  ({({DateTime? since})? asked, Review? review, bool previewed, bool lost})?
  _told;

  /// When the newest of GitHub's comments came that it told you saw, while
  /// that's the one told last (A763).
  DateTime? _toldGitHub;

  /// Tells the server what showing it to you does, as it builds, as it comes
  /// on show ([OnShow]) or to be seen ([OnShow.seenNow]), and as you come in
  /// front of it or leave ([appInSightProvider]), which builds nothing else of
  /// it (A280), while it's seen (A450). It's shown to you for as long as
  /// you're in front of it, your hand on it or not (S838).
  /// You opened it once it shows to you, its review read, outside a chat's
  /// preview, its agent's ask waiting on you or none, as the server looks at
  /// its folders then (S736); and again as another ask comes, as it shows
  /// again, as you come back in front of it, from the editor you changed it
  /// in, say, or as the server is reached again (A199). Following it alone,
  /// as a preview or its card does, isn't your open.
  /// The first look is seen as it shows (A101's answer 3); a closed
  /// review's has no code to have seen (S291).
  /// GitHub's comments it holds are seen as it is, up to the newest (A763):
  /// what was new to you of them stays so until you leave the review, at
  /// another window or not ([GitHubNews.looks]).
  void _tellShown() {
    final told = _told;
    if (told == null || !mounted) return;
    final (:asked, :review, :previewed, :lost) = told;
    // Seen, with you there as well (A450; S838): what came while you were
    // away is told as you come back.
    final seen = OnShow.seenNow(context);
    final onShow = OnShow.now(context);
    final shows = onShow && ref.read(appInSightProvider);
    ref
        .read(gitHubNewsProvider(widget.page).notifier)
        .looks(onShow && review != null && !previewed);
    if (review != null && seen && !previewed && !lost) _tellGitHubSeen(review);
    final open = (asked: asked);
    if (review == null || !shows || previewed || lost) {
      _toldOpened = null;
    } else if (asked == null && _toldOpened != null) {
      // The ask it told of is taken: the next one tells it again.
      _toldOpened = open;
    } else if (seen && open != _toldOpened) {
      _toldOpened = open;
      unawaited(
        quietly(
          ref.read(backendProvider).openedReview(widget.page).onError<Object>((
            error,
            stack,
          ) {
            // Told again at its next build.
            if (_toldOpened == open) _toldOpened = null;
            Error.throwWithStackTrace(error, stack);
          }),
          'while saying a review was opened',
        ),
      );
    }
    if (review != null &&
        review.closed == null &&
        review.state.seenHead == null &&
        seen &&
        !_sawFirst) {
      _sawFirst = true;
      unawaited(
        quietly(
          ref.read(backendProvider).seeReview(widget.page, heads: review.heads),
          'while saying a review was seen',
        ),
      );
    }
  }

  /// Tells the server you have GitHub's comments on [review]'s lines in front
  /// of you, up to the newest, once for each that comes, where one is newer
  /// than what it knows you've seen; none to a server before A763, which tells
  /// no such time.
  void _tellGitHubSeen(Review review) {
    final known = review.state.gitHubSeenAt;
    final newest = review.github?.newestAt;
    if (known == null ||
        newest == null ||
        newest == _toldGitHub ||
        !newest.isAfter(known)) {
      return;
    }
    _toldGitHub = newest;
    unawaited(
      quietly(
        ref
            .read(backendProvider)
            .seenReviewGitHub(widget.page, newest)
            .onError<Object>((error, stack) {
              // Told again at its next build.
              if (_toldGitHub == newest) _toldGitHub = null;
              Error.throwWithStackTrace(error, stack);
            }),
        "while saying GitHub's comments were seen",
      ),
    );
  }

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
    _leaveEscapes;
    _leaveFinds;
    _underPost = ref.read(postKeptProvider(widget.page).notifier).tookOpening();
    _leaveHold = _hold.shownIn(_cardOnScreen);
    _texts.addListener(_textsCame);
    _pages.addListener(_pagesCame);
    if (widget.expanded) _takeKeys();
    ref.listenManual(appInSightProvider, (_, _) => _tellShown());
    // What's new to you of GitHub's comments lasts as long as this shows the
    // review, whichever of its threads are drawn (A763).
    ref.listenManual(gitHubNewsProvider(widget.page), (_, _) {});
    ref.listenManual(boxesToldProvider, (_, told) {
      if (told == 0) return;
      WidgetsBinding.instance
        ..addPostFrameCallback((_) {
          if (!mounted) return;
          ref.read(reviewCardProvider(widget.page).notifier).openBegun();
        })
        ..ensureVisualUpdate();
    }, fireImmediately: true);
    // By its box too: another's may have said the same.
    ref.listenManual(
      composerNotSentProvider.select(
        (whys) => (box: _newBox, why: whys[_newBox]),
      ),
      (_, said) {
        if (said.why != null) _keepBoxInSight();
      },
    );
    // Its card goes as another of your devices sends the note, on the words of
    // a page's it was begun on, or as a comment, on their lines alone.
    hearNewNoteSent(
      ref,
      widget.page,
      box: () => switch (_card) {
        ReviewNoteBox(:final box) => box,
        _ => null,
      },
      on: () => switch (_card) {
        ReviewNoteBox(onItself: true) => (
          path: reviewItselfPath,
          address: '',
          words: null,
        ),
        ReviewNoteBox(:final lines?, :final at?, :final on) => (
          path: reviewPathOf(lines.file, lines.first, lines.last),
          address: at,
          words: on?.words,
        ),
        _ => null,
      },
      asComment: () => switch ((
        _card,
        _commentOn(ref.read(reviewShownProvider(widget.page)).value, ref.read),
      )) {
        (ReviewNoteBox(onItself: false, :final at?), final lines?) => (
          path: reviewPathOf(lines.file, lines.first, lines.last),
          address: at,
          words: null,
        ),
        _ => null,
      },
      sent: () {
        _closeComposer();
        if (_phone) _putThreadAway();
      },
    );
    _listWidth = AnimationController(
      vsync: this,
      value: ref.read(sideWidthsProvider).reviewList,
      upperBound: double.infinity,
    );
    // As a page's margin's (page_pane.dart's `_marginWidth`).
    ref.listenManual(sideWidthsProvider.select((widths) => widths.reviewList), (
      _,
      kept,
    ) {
      if (_listWidth.value == kept) return;
      unawaited(
        _listWidth.animateTo(
          kept,
          duration: Motion.of(context).long,
          curve: Motion.curve,
        ),
      );
    });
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

  /// A file's page came: its rows stand as its blocks.
  void _pagesCame() {
    if (mounted) setState(() => _rowsVersion++);
  }

  /// [file]'s whole text at [side], once read; its read begun once its
  /// text came (S172).
  CodeText? _textOf(ReviewFile file, CodeSide side) {
    final review = ref.read(reviewScopedProvider(widget.page)).value;
    final lines = review?.linesAt(file, side);
    final blob = file.blobAt(side);
    if (lines == null || blob == null) return null;
    return _texts.of(blob, lines, grammarOf(pathAt(file, side)));
  }

  /// The symbols [file] declares at [side], as its language's server read
  /// them (S198).
  List<CodeSymbol> _symbolsOf(ReviewFile file, CodeSide side) =>
      ref
          .read(reviewScopedProvider(widget.page))
          .value
          ?.code[file.path]
          ?.symbolsAt(side) ??
      const [];

  /// Goes to [where], a kept scope's line or a symbol's, the cursor on its
  /// name once the code shows it, a fold over it opening first. One before
  /// its file's first change or past its last, which the code doesn't show
  /// ([reachedIn]), opens in the peek, as a definition there does (A136).
  ///
  /// On the phone, which has no caret, the line takes the cursor's line's two
  /// edges ([ReviewPhoneCode.cursor]).
  void _goToWhere(CodeWhere where) {
    if (!_phone) _codeFocus.requestFocus();
    final lines = (
      file: pathAt(where.file, where.side),
      first: where.line,
      last: where.line,
      side: where.side,
    );
    if (!reachedIn(_heldOf(where.file), lines)) return _peekWhere(where);
    _foldOverCode();
    void go() => _standOn(lines, again: go, offset: where.offset ?? 0);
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
  /// them (A155). None while the code shows no line. On the phone, whose
  /// code draws none, it comes up in the page's sheet (A658).
  void _peekPlace(ReviewDefinition place, String name) {
    if (_phone) {
      return setState(
        () => _foundOutside = (place: place, name: name, commit: null),
      );
    }
    final review = ref.read(reviewScopedProvider(widget.page)).value;
    final from = cursor.where.value;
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
        onShown: () => revealPeek(_layout, _scroll),
      ),
    );
  }

  /// Opens what Go to found, [pick] (A155): a symbol of a review's file, or
  /// a line of one holding your words, the code going to it, the cursor on
  /// its name or the words; one of a file the review doesn't change in the
  /// peek, as a definition there opens; a file shown in the code; a thread
  /// inline at its lines, as Threads' row opens it. On the phone, what its
  /// list's Find found (A658), a thread in the sheet, the keyboard going.
  void _goTo(GoToPick pick) {
    final places = ref.read(reviewPlaceProvider(widget.page).notifier);
    if (_phone) {
      FocusManager.instance.primaryFocus?.unfocus();
      final place = ref.read(reviewPlaceProvider(widget.page));
      _foundOver = _listOver(place) ? place.shows : null;
    }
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
        final review = ref.read(reviewScopedProvider(widget.page)).value;
        if (review?.files.any((file) => file.path == path) ?? false) {
          if (!_phone) _codeFocus.requestFocus();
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
      case GoToThread(:final thread):
        if (_phone) _foundThread = thread;
        ref.read(sidePanelProvider.notifier).showOnPage(PageNoteShows(thread));
    }
  }

  /// Opens Go to over the window, [typed] in its box: none for Ctrl K, ? for
  /// every key (A155).
  void _openGoTo(String typed) {
    if (ref.read(reviewScopedProvider(widget.page)).value == null) return;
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
    if (cursor.at != null) {
      if (cursor.linesIn(_layout) case final lines?) _startNote(lines);
      return;
    }
    final rows = _layout.rows;
    final index = front == null
        ? -1
        : rows.indexWhere(
            (row) => switch (row) {
              CodeLine(:final change) => change?.id == front,
              // On a page, the block that has its box.
              CodeBlock(:final boxed) => boxed.any(
                (change) => change.id == front,
              ),
              _ => false,
            },
          );
    if (index < 0) return;
    if (linesOfRows(rows, index, index) case final lines?) _startNote(lines);
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _foldIn.duration = Motion.of(context).medium;
    for (final (:rise, curved: _) in _linesRises.values) {
      rise.duration = Motion.of(context).long;
    }
    pacePeek();
    if (!_boxTaken) {
      _boxTaken = true;
      // A new note's box open stands as it was written, in this pane as in
      // the one before it.
      if (_card case final ReviewNoteBox box) _takeBox(box);
    }
  }

  @override
  void didUpdateWidget(ReviewPane oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.expanded && !oldWidget.expanded) _takeKeys();
    // Given the window or docked again, the list stands as each has it.
    if (widget.expanded != oldWidget.expanded) _listBeside.chosen = null;
    if (widget.goes == oldWidget.goes && widget.shows != oldWidget.shows) {
      _showNoteWhole();
    }
  }

  /// The review's card moved from [was] to [now] (A213): the thread it
  /// folds glides shut and the one it opens glides open, its pile opening
  /// around it, each on the code's one clock; a new note's box goes or
  /// comes, its words focused. A thread not resolved stands open whichever
  /// you're in (review-threads/p1 A).
  void _cardMoved(ReviewCard? was, ReviewCard? now) {
    if (!mounted || was == now) return;
    String? keyIn(ReviewCard? card) => switch (card) {
      ReviewThreadCard(:final note) => _keyOf(note),
      _ => null,
    };
    final from = keyIn(was);
    final into = keyIn(now);
    if (from != into) {
      if (_threadNamed(from) case final left?) {
        ref.read(cardsOpenedProvider(widget.page).notifier).leaves(left);
        if (left.github case final github?) {
          ref.read(gitHubNewsProvider(widget.page).notifier).leaves(github);
        }
      }
    }
    // Leaving the thread whose box has your cursor, as Escape does, takes
    // the cursor out of it, to the code's keys: the thread you're in is the
    // one your cursor holds (review.md, *The thread you're in holds still
    // until you leave it*).
    if (from != null && from != into && _focusIn == from) {
      _focusIn = null;
      if (_codeFocus.context != null) {
        _codeFocus.requestFocus();
      } else {
        FocusManager.instance.primaryFocus?.unfocus();
      }
    }
    if (from != null && from != into && !_phone && !_standsOpen(from)) {
      _growThread(from, to: 0);
    }
    if (was is ReviewNoteBox && now is! ReviewNoteBox) {
      setState(() => _composing = false);
      if (!_phone) _growThread(null, to: 0);
    }
    switch (now) {
      case ReviewThreadCard(:final note) when !_phone:
        if (into != from && !_standsOpen(into!)) _growThread(into, to: 1);
        _openPileOf(note);
      case final ReviewNoteBox box:
        setState(() => _takeBox(box));
        // One on lines opens under their last line, given the window or
        // docked; one on the review itself takes the focus where its box
        // stands ([useNoteBoxAtTop]). One you'd begun, open again, takes
        // none.
        if (!box.onItself && !_phone) _growThread(null, to: 1);
        if (!box.onItself && !box.again) {
          WidgetsBinding.instance.addPostFrameCallback((_) {
            if (mounted && _composing) _focus.requestFocus();
          });
        }
      default:
    }
    setState(() {});
  }

  /// Whether the new note's card, as it's written, can be a comment for
  /// GitHub (review.md, *Round 6*'s *A note's card*): on a PR's review not
  /// closed, on lines GitHub places, at the head or at the review's own
  /// base; never on the review itself, nor on a History commit's removed
  /// lines, which GitHub would place against the PR's base rather than the
  /// commit's parent.
  bool _commentsOn(Review? review, {required bool closed}) {
    final lines = _new;
    if (review == null ||
        lines == null ||
        _newOnItself ||
        !review.ofPull ||
        closed) {
      return false;
    }
    return lines.side == CodeSide.head ||
        _newAt == review.endsOf(lines.file).base;
  }

  /// The kind of the new note's card, whose colour its lines and its edge
  /// wear: the review's choice where it can be a comment ([_comments];
  /// gh-reply/p1 A), else a note.
  ReviewBox _kindOf(Review? review) =>
      _commentsOn(
            review,
            closed: ref.watch(reviewClosedProvider(widget.page)) != null,
          ) &&
          _newOnGitHub(ref.watch(reviewShownProvider(widget.page)).value) !=
              null
      ? ref.watch(reviewBoxProvider(widget.page))
      : ReviewBox.note;

  /// The words of a page's the new note is on (A706); none for a comment for
  /// GitHub, which is on their lines.
  QuotedWords? _newWords(ReviewBox kind) =>
      kind == ReviewBox.note ? _newOn?.words : null;

  /// Of the new note's lines, as you read them, those GitHub takes a comment
  /// on in [review], shown whole ([linesOnGitHub]; A723); null for none. The
  /// lines themselves before it's read, and for those of a commit that is
  /// neither of its ends, as in History: the server looks as you post.
  CodeLines? _newOnGitHub(Review? review) {
    final lines = _newOn?.lines ?? _new;
    if (review == null ||
        lines == null ||
        _newAt != endOfLines(lines, review)) {
      return lines;
    }
    return linesOnGitHub(lines, review);
  }

  /// The lines the words in the new note's box go to GitHub on as a comment, of
  /// those it took in [review] (A723): its suggestion's own, those it was put in
  /// on ([suggestedOn]), whatever the review reads since; else the ones GitHub
  /// shows ([_newOnGitHub]). The server says where GitHub can't take a suggestion
  /// whole. [of] reads what it goes by, or watches it.
  CodeLines? _commentOn(
    Review? review,
    T Function<T>(ProviderListenable<T> provider) of,
  ) {
    final shown = _newOnGitHub(review);
    final lines = _newOn?.lines ?? _new;
    if (shown == null || lines == null) return shown;
    final box = _newBox;
    final put = NoteOn.ofKept(
      of(boxBesideProvider.select((all) => all[box]?[suggestedOn])),
    );
    if (put == null) return shown;
    final own = put.lines;
    final isHere =
        put.at == _newAt &&
        own.file == lines.file &&
        own.side == lines.side &&
        own.first >= lines.first &&
        own.last <= lines.last;
    // Begun again since on other lines, or at another commit, it's whole.
    return isHere || own == shown ? own : lines;
  }

  /// What the new note's box said, with the lines it kept ([suggestedOn]).
  final _boxHistory = BoxHistory();

  /// Whether its field is taking an undo or a redo ([_stepped]).
  var _stepping = false;

  /// Its suggestion's button put one in the new note's [box], of [lines]: those
  /// are the ones it's on. Nothing else says so (A723): what you type, paste or
  /// undo there doesn't, and one it didn't put in is on the lines the box's
  /// head says as it's sent.
  void _suggested(KeptBox box, CodeLines lines) {
    final on = NoteOn(lines, at: _newAt).toKept();
    _boxHistory.says(ref.read(composerDraftsProvider)[box] ?? '', on);
    ref.read(boxBesideProvider.notifier).put(box, suggestedOn, on);
  }

  /// How many times words went from the new note's box, as it last changed
  /// ([boxSendsProvider]).
  var _newSends = 0;

  /// The new note's [box] says [now], and said [was]: the lines its suggestion
  /// was on go once it holds none. As it empties by your press they stay, for
  /// the send to take them with its words ([_sendVia]).
  void _wordsChanged(KeptBox box, String? was, String now) {
    final sends = ref.read(boxSendsProvider)[box] ?? 0;
    final went = now.isEmpty && sends != _newSends;
    _newSends = sends;
    if (_stepping) return;
    final beside = ref.read(boxBesideProvider.notifier);
    final kept = beside.of(box, suggestedOn);
    final keeps = suggestionsIn(now) == 0 ? null : kept;
    _boxHistory
      ..says(was ?? '', kept)
      ..says(now, keeps);
    if (keeps != kept && !went) beside.put(box, suggestedOn, keeps);
  }

  /// The field of the new note's [box] takes an undo, or a redo where it isn't
  /// [back], by [own]: the lines its suggestion was on come back with the words.
  void _stepped(KeptBox box, VoidCallback own, {required bool back}) {
    String words() => ref.read(composerDraftsProvider)[box] ?? '';
    final was = words();
    _stepping = true;
    try {
      own();
    } finally {
      _stepping = false;
    }
    final now = words();
    if (now == was) return;
    ref
        .read(boxBesideProvider.notifier)
        .put(box, suggestedOn, _boxHistory.broughtBack(now, back: back));
  }

  /// Draws [box], the new note's box open, as it's written.
  void _takeBox(ReviewNoteBox box) {
    if (_newBox != box.box) _boxHistory.clear();
    _newBox = box.box;
    _newSends = ref.read(boxSendsProvider)[box.box] ?? 0;
    _newPlace = box.place;
    _newOn = box.on;
    _new = box.lines;
    _newPlaced = _newOutdated = _showsBox = false;
    _newAt = box.at;
    _newOnItself = box.onItself;
    _composing = true;
  }

  /// Places the new note's lines in [review]'s text of their file, by their
  /// words (A639; [NoteOn.standsIn]), as it comes with a commit let in while
  /// the box is open (A513), or since the note was begun: until that text is
  /// here, asked for meanwhile, one you'd begun at another head isn't in the
  /// code yet, rather than beside other lines. One whose file left the review
  /// stands in the list's Threads, as its row did (A704).
  void _placeNew(Review? review) {
    final on = switch (_card) {
      ReviewNoteBox(:final on) when _composing => on,
      _ => null,
    };
    if (review == null || on == null) return;
    final file = fileHolding(on.lines, review);
    if (file == null) {
      if (review.holdsNoteOn(on.lines.file)) {
        _newPlace = ReviewThreadPlace.alone;
      }
      _newPlaced = true;
      return;
    }
    if (_newPlace == ReviewThreadPlace.alone) {
      _newPlace = ReviewThreadPlace.lines;
    }
    final stands = noteStandsIn(on, file, review);
    if (stands != null) {
      _new = stands.lines;
      _newOutdated = stands.outdated;
    }
    if (_newPlaced) return;
    _newPlaced = stands != null;
    if (!_newPlaced) return _shownFile(file.path);
    if (_showsBox) {
      WidgetsBinding.instance.addPostFrameCallback((_) => _showBox());
    }
  }

  /// Whether the new note's box stands in the list's Threads, not in the
  /// code: one on a branch's review itself, or, but on the phone, whose sheet
  /// holds it, one whose file left the review.
  bool get _newInList =>
      _composing &&
      (_newOnItself
          ? !_ofPull
          : !_phone && _newPlace == ReviewThreadPlace.alone);

  /// The lines the new note takes in the code; none for one that stands
  /// elsewhere, as in its file's pile, whose lines aren't there.
  CodeLines? get _newTaken =>
      _composing && _newPlaced && _newPlace == ReviewThreadPlace.lines
      ? _new
      : null;

  /// The notes you've begun here, where the review holds them now (A704).
  List<ReviewBegun> get _begun => ref.read(reviewBegunProvider(widget.page));

  /// Those whose box isn't the one open, or folding back into its row in the
  /// desktop's code: each stands as a row.
  Iterable<ReviewBegun> get _begunRows =>
      _begun.where((each) => each.note.box != _newBox || _phone && !_composing);

  /// The one [key] names, as its row goes by.
  ReviewBegun? _begunNamed(String? key) =>
      _begun.where((each) => each.note.key == key).firstOrNull;

  /// Whether the new note's box folds into a row where it stands, holding
  /// words, at [place] once it closes, wherever that is where none.
  bool _newKept([ReviewThreadPlace? place]) => _begun.any(
    (each) =>
        each.note.box == _newBox && (place == null || each.place == place),
  );

  /// The new note's box, begun before its file's text came, notes its lines'
  /// words once [review] brings it, at the head it was begun at (A639).
  void _notesNew(Review? review) {
    final box = _card;
    if (review == null || box is! ReviewNoteBox) return;
    final on = box.on;
    if (on == null || on.noted != null) return;
    if (on.at != endOfLines(on.lines, review)) return;
    final file = fileHolding(on.lines, review);
    final text = file == null ? null : review.linesAt(file, on.lines.side);
    if (text == null) return;
    ref.read(reviewCardProvider(widget.page).notifier).reads(box, text);
  }

  /// What the new note's card says it's on, its lines standing at [lines] in
  /// what's shown: those; or, one of them changed or gone since, as you read
  /// them, outdated, as a file's says it (A617). In History, whose commit
  /// reads as it did, they're those you read.
  String _newElement(CodeLines lines) {
    String said(CodeLines lines) =>
        reviewLinesLabel(reviewPathOf(lines.file, lines.first, lines.last));
    return switch (_newOn) {
      final on? when _shown is ReviewHistoryShows => said(on.lines),
      final on? when _newOutdated => '${said(on.lines)} · outdated',
      _ => said(lines),
    };
  }

  /// The file of the new note's lines in [review]; null once it left it.
  ReviewFile? _newFileIn(Review review) => switch (_new) {
    final lines? => fileHolding(lines, review),
    null => null,
  };

  /// Closes the review's card, as the list picked does (A213; review.md,
  /// *The thread you're in holds still*): a click outside it, leaving its
  /// file, or its note leaving the review.
  void _closeCard() {
    if (ref.read(sidePanelProvider).reviewPageShown == widget.page) {
      return ref.read(sidePanelProvider.notifier).focusOnPage(const PageList());
    }
    ref.read(reviewCardProvider(widget.page).notifier).close();
  }

  /// Closes the thread's card open once the review no longer holds its
  /// thread (A213), after the frame, as what reads it builds: your note's
  /// once the review's notes, as the server's read since it opened tells
  /// them, don't, never on those its read kept from before, which lack a
  /// note written since (S527; loading.md); GitHub's once the PR's
  /// threads, read, don't (A197), its card standing while they're on their
  /// way.
  void _closeIfGone() {
    // A card opened from outside the unit the review is narrowed to, as a
    // chat's link to another unit's note opens it, brings the team's
    // review back, as × does, and the thread opens on its lines (A297's
    // answer 2): a pick of the scope closes a card it hides
    // ([ReviewPlaceNotifier.scopeTo]), so one standing hidden came after.
    bool hidden() => switch (_card) {
      ReviewThreadCard(:final note) =>
        ref.read(reviewScopedProvider(widget.page)).value?.scope != null &&
            _threadNamed(note) == null &&
            ref.read(reviewThreadsProvider(widget.page)).named(note) != null,
      _ => false,
    };
    if (hidden()) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (!mounted || !hidden()) return;
        ref.read(reviewPlaceProvider(widget.page).notifier).unscope();
        WidgetsBinding.instance.addPostFrameCallback((_) {
          if (!mounted) return;
          _showNoteWhole();
          _goToShownNote();
        });
      });
      return;
    }
    bool gone() => switch (_card) {
      ReviewThreadCard(:final note) =>
        ref.read(pageViewToldProvider(widget.page)) &&
            _threadNamed(note) == null &&
            (!isGitHubThreadKey(note) ||
                ref.read(reviewScopedProvider(widget.page)).value?.github !=
                    null),
      _ => false,
    };
    if (!gone()) return;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted && gone()) _closeCard();
    });
  }

  /// A pointer in the code (A213): one down outside the open card, the
  /// code's or Conversation's, closes it as its click ends, unless that
  /// click picked another card meanwhile, which takes its place; one down
  /// in the card keeps it, and one with Shift held keeps a new note's,
  /// whose lines it widens on their change, or whose code's selection it
  /// extends elsewhere (A358). The card hears it first, as the code routes
  /// a pointer's events from the deepest it hit.
  void _downInCode(PointerDownEvent event) {
    final widens =
        _card is ReviewNoteBox && HardwareKeyboard.instance.isShiftPressed;
    _downOutside = _inCard || _phone || widens ? null : _card;
  }

  void _upInCode(PointerUpEvent event) {
    if (_downOutside == null) return;
    // The click's own pick, as a fold's or a line's, comes as it ends: one
    // of another card takes its place, and one of its own lines keeps it.
    scheduleMicrotask(() {
      final down = _downOutside;
      _downOutside = null;
      if (mounted && down != null && _card == down) _closeCard();
    });
  }

  /// Whether the code showing [shows] leaves where the card open stands
  /// (A213; review.md, *The thread you're in holds still*): another file, a
  /// commit, a unit, History or a lens, for one under lines or in a pile;
  /// anything but Conversation, for one at its top. Conversation and All,
  /// which hold its file, keep one under lines; and one alone in the code's
  /// place leaves with any of them, what you picked taking its place.
  bool _leavesCard(ReviewShows? shows) {
    // A pull request's before its files are in too, whose Conversation holds
    // its threads by then.
    final review = _standing;
    // A closed review's stands in the code's place, which shows nothing
    // else (S291).
    if (review == null || review.closed != null) return false;
    final CodeLines? lines;
    switch (_card) {
      case ReviewThreadCard(:final note):
        // Your note's or GitHub's (A197).
        final found = _threadNamed(note);
        if (found == null) return false;
        if (_opensAlone(note)) return true;
        if (_onItselfIn(found)) {
          return review.ofPull && shows is! ReviewConversationShows;
        }
        if (reviewThreadPileOf(found, review) case ReviewFile(:final path)) {
          return _leavesFile(path, shows);
        }
        lines = reviewThreadLinesOf(found, review);
      case final ReviewNoteBox box when box.onItself:
        return review.ofPull && shows is! ReviewConversationShows;
      case ReviewNoteBox(lines: final boxLines):
        lines = boxLines;
      case null:
        return false;
    }
    if (lines == null) return false;
    final file = review.files
        .where((each) => pathAt(each, lines!.side) == lines.file)
        .firstOrNull;
    return _leavesFile(file?.path ?? lines.file, shows);
  }

  /// Whether the code showing [shows] leaves the file at [path].
  static bool _leavesFile(String path, ReviewShows? shows) => switch (shows) {
    ReviewFileShows(path: final at) => at != path,
    ReviewCommitShows() ||
    ReviewUnitShows() ||
    ReviewHistoryShows() ||
    ReviewChecksShows() ||
    ReviewTestsShows() ||
    ReviewSinceShows() ||
    ReviewLandedShows() => true,
    ReviewAllShows() || ReviewConversationShows() || null => false,
  };

  /// The file whose foot the thread [note] names piles at, outdated, or
  /// GitHub's on the whole file ([reviewThreadPileOf]), in the review last
  /// read; the new note's box's by none, opened from its row there (A704).
  /// None on the phone, whose threads stand in its sheet.
  ReviewFile? _pileFileOf(String? note) =>
      _pileFileIn(note, ref.read(reviewScopedProvider(widget.page)).value);

  /// The file whose foot the thread [note] names piles at in [review], as
  /// [_pileFileOf].
  ReviewFile? _pileFileIn(String? note, Review? review) {
    if (_phone) return null;
    if (note == null) {
      return _composing && _newPlace == ReviewThreadPlace.pile && review != null
          ? _newFileIn(review)
          : null;
    }
    final found = _threadNamed(note);
    if (found == null) return null;
    return reviewThreadPileOf(found, review);
  }

  /// Opens the pile at the foot of the file at [path], or folds it, as a
  /// click on it does: folding the one the open thread stands in folds the
  /// thread, which you leave (review/p5 D), and a folded thread stays
  /// folded whatever the commit.
  void _togglePile(String path) {
    final open = !_pilesOpen.contains(path);
    if (!open && _pileFileOf(_threadOpen)?.path == path) {
      if (_composing) {
        _closeComposer();
      } else {
        ref.read(sidePanelProvider.notifier).focusOnPage(const PageList());
      }
    }
    _movePile(path, open: open);
  }

  /// Opens the pile [note] stands in, outdated, as its thread opens; the new
  /// note's box's by none.
  void _openPileOf(String? note) {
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

  /// Each file's outdated threads, piled at its foot (A196), and GitHub's
  /// on the whole file (A197): every one, those not resolved standing open
  /// and the resolved on their lines as on the code's lines, its count
  /// counting them all (review-threads/p1 A), in their threads' order, as
  /// they were placed once ([ThreadsPlaced.piled]); none on the phone,
  /// whose threads stand in its sheet.
  List<CodePileAt> _piles(Review? review) {
    if (_phone || review == null) return const [];
    // Its lines as they were, which no line of the code is now; GitHub's
    // on the whole file, none.
    CodeThreadAt pileOf(String path, ReviewThread thread) {
      final written =
          reviewThreadWrittenOf(thread) ??
          (file: path, first: 0, last: 0, side: CodeSide.head);
      return (
        note: thread.key,
        lines: (
          file: written.file,
          first: written.first,
          last: written.last,
          side: CodeSide.head,
        ),
        growth: _growthOf(thread.key, stands: reviewThreadOpen(thread)),
        kept: true,
      );
    }

    // The notes you'd begun on lines that changed since pile there too
    // (A704), and the box of one while it's open.
    final begun = <String, List<CodeThreadAt>>{};
    for (final (:note, :on, lines: _, :place, :file) in _begun) {
      if (place != ReviewThreadPlace.pile || file == null || on == null) {
        continue;
      }
      if (note.box == _newBox) continue;
      (begun[file] ??= []).add((
        note: note.key,
        lines: on.lines,
        growth: kAlwaysDismissedAnimation,
        kept: true,
      ));
    }
    if (_new case final lines? when _newPlace == ReviewThreadPlace.pile) {
      if (_newFileIn(review) case final file?) {
        (begun[file.path] ??= []).add((
          note: null,
          lines: lines,
          growth: _growthOf(null),
          kept: _newKept(ReviewThreadPlace.pile),
        ));
      }
    }
    final piled = _threadsPlaced.piled;
    return [
      for (final path in {...piled.keys, ...begun.keys})
        (
          file: path,
          threads: [
            for (final one in piled[path] ?? const <ReviewThreadHeld>[])
              pileOf(path, one.thread),
            ...?begun[path],
          ],
          open: _pilesOpen.contains(path),
          shown: _pileShown(path),
        ),
    ];
  }

  /// Whether [thread] is on the review itself, on no lines (S206): one of
  /// your notes alone can be.
  static bool _onItselfIn(ReviewThread thread) => switch (thread) {
    ReviewThread(github: null, note: final found?) => onReviewItself(
      found.path,
    ),
    _ => false,
  };

  /// Whether the thread [note] names opens alone in the code's place: one
  /// on the review itself, on no lines (S206), or one outdated whose file
  /// left the review (A196), GitHub's too (A197;
  /// [ReviewThreadPlace.alone]); a PR's on the review itself once its row
  /// in Threads opened it ([_itselfAlone]).
  bool _opensAlone(String note) => switch (_threadsPlaced.heldOf(note)) {
    (place: ReviewThreadPlace.alone, thread: _, lines: _, outdated: _) => true,
    (
      place: ReviewThreadPlace.conversation,
      :final thread,
      lines: _,
      outdated: _,
    ) =>
      thread.key == _itselfAlone,
    _ => false,
  };

  /// Whether the card open is a thread alone in the code's place, as
  /// [_opensAlone] says, in a review not closed, whose threads stand there
  /// with nothing else to pick (S291).
  bool _aloneOpen() => switch (_card) {
    ReviewThreadCard(:final note) =>
      ref.read(reviewScopedProvider(widget.page)).value?.closed == null &&
          _threadNamed(note) != null &&
          _opensAlone(note),
    _ => false,
  };

  /// The thread open the list was last shown for, as it opened, by its
  /// key, or a new note's box on lines, the pick that opened it
  /// ([ReviewPane.goes]), and where it stood: each pick of where the page
  /// goes shows it again ([_showItsThread]), and so does the review placing
  /// it anew, as its places read (A213), once it's on screen (A513).
  (Object?, int, _Place?)? _threadShown;

  /// Where the thread open, [_threadOpen], stands, always in the code's
  /// place, never in the list (review.md, *Round 5*'s *Threads*): one on
  /// the review itself, or one whose file left the review, alone there,
  /// its lines as written, as the code's place shows it; as [threads] have
  /// it. A PR's on the review itself opens at Conversation's top instead,
  /// which shows (review.md, *Note*), once the review is in to say it's a
  /// PR's.
  /// One outdated stands in its file's pile, open around it, in each pane
  /// that shows it, as the one it opened in (A213); placed anew while it's
  /// open, as its places read at the head it opened at, it shows where it
  /// stands now. Your note's or GitHub's (A197). Your pick of one whose
  /// card stands in the code, at its lines, in its file's pile or alone in
  /// the code's place, folds the list beside a chat, however you picked
  /// it: its row in Threads, a file's under Waiting on you, its line in the
  /// chat or a review's in Conversation (L347). One placed anew as you pick
  /// where the code goes, [moves], leaves the code there (A513).
  void _showItsThread(List<ReviewThread> threads, {required bool moves}) {
    final key = _threadOpen;
    final thread = reviewThreadNamed(threads, key);
    if (key != null && thread == null) return;
    // Where it opens waits for the review, whose source and files say it.
    final review = ref.read(reviewScopedProvider(widget.page)).value;
    if (thread != null && review == null) return;
    // A new note's box on lines stands where they do now, one opened in its
    // file's pile there; one in the list's Threads, nowhere in the code.
    final box = switch (_card) {
      final ReviewNoteBox box
          when !_phone && _composing && !box.onItself && !_newInList =>
        box,
      _ => null,
    };
    final Object? open = box ?? key;
    final place = switch ((thread, _new)) {
      (final thread?, _) => _placeOf(thread, review),
      (null, final lines?) when box != null => (
        kind: _newPlace == ReviewThreadPlace.pile ? _Kind.pile : _Kind.lines,
        file: lines.file,
        lines: lines,
      ),
      _ => null,
    };
    final shown = (open, widget.goes, place);
    if (shown == _threadShown) return;
    // A pick of where the page goes, which opened it.
    final picked = _threadShown?.$2 != widget.goes;
    // Placed anew while it's open, by no pick of yours, as its places read
    // at the head shown too: the view follows it where it stands now, the
    // card staying where it stood on screen, the code moving under it. So
    // it does as the review is opened again at no note, after a panel that
    // didn't show, which hears of a commit only as it shows again (A513).
    final placed = switch (_threadShown) {
      (final was, _, final from?) =>
        was == open && (!picked || widget.shows is PageList && from != place),
      _ => false,
    };
    // Placed anew where the pane doesn't draw it, as a commit came in under
    // the list or behind Conversation (A513), it leaves where you are as it
    // is: its file's pile stands open around it, and the view follows it
    // once it's drawn again. So it does in History, which draws it on its own
    // commit's lines, that no commit since moves (A639).
    if (placed && !picked && (_shown is ReviewHistoryShows || !_cardDrawn())) {
      if (_pileFileOf(key) case final file?) _pilesOpen.add(file.path);
      return;
    }
    _threadShown = shown;
    if (place == null || placed && moves) return;
    // Where it stood on screen, read before the code is laid out anew.
    final stoodAt = placed ? _cardStandsAt(key) : null;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted || !_stillOpen(key)) return;
      switch (place.kind) {
        case _Kind.conversation:
          _showItselfThreads();
        case _Kind.pile || _Kind.lines when placed:
          if (picked) _foldBesideChat();
          _followCard(key, stoodAt);
        case _Kind.pile:
          if (picked) _foldBesideChat();
          _openPileOf(key);
        case _Kind.lines || _Kind.closed || _Kind.alone:
          if (picked) _foldBesideChat();
      }
    });
  }

  /// Where [thread] stands in [review], one value ([_Place]), as its
  /// threads were placed once ([reviewThreadsProvider]).
  _Place _placeOf(ReviewThread thread, Review? review) {
    if (review?.closed != null) {
      return (kind: _Kind.closed, file: null, lines: null);
    }
    final held = _threadsPlaced.heldOf(thread.key);
    final lines = held?.lines;
    return switch (held?.place) {
      ReviewThreadPlace.alone => (kind: _Kind.alone, file: null, lines: null),
      // A PR's on the review itself, opened from its row in Threads, alone.
      ReviewThreadPlace.conversation when thread.key == _itselfAlone => (
        kind: _Kind.alone,
        file: null,
        lines: null,
      ),
      ReviewThreadPlace.conversation => (
        kind: _Kind.conversation,
        file: null,
        lines: null,
      ),
      ReviewThreadPlace.pile => (
        kind: _Kind.pile,
        file: reviewThreadPileOf(thread, review)?.path,
        lines: lines,
      ),
      ReviewThreadPlace.lines ||
      null => (kind: _Kind.lines, file: lines?.file, lines: lines),
    };
  }

  /// Whether the card open is still [note]'s thread's, a new note's box on
  /// lines by none.
  bool _stillOpen(String? note) =>
      note == null ? _composing && !_newOnItself : _threadOpen == note;

  /// How far down the code's view [note]'s thread stands now, its row's
  /// top, a new note's box by none; none where the view doesn't show it.
  double? _cardStandsAt(String? note) {
    if (!_scroll.hasClients) return null;
    final at = _layout.indexOf(('thread', note));
    if (at == null) return null;
    final position = _scroll.position;
    final top = _layout.inView(at, position.pixels);
    return top >= 0 && top < position.viewportDimension ? top : null;
  }

  /// Follows the card open on [note], a new note's box by none, where the
  /// review placed it anew (A213; the coordinator's ruling on round 3,
  /// 2026-12-02: "The app may move the code under it, never the card out of
  /// view"): its row stands [stoodAt]
  /// down the code's view, as it stood, or a third down where it stood in
  /// none of it, at once, the code moving under it. Its pile opens around
  /// it, its file shows first where the code doesn't, its lines come where
  /// they're on their way, a frame or two laying them out; each step goes
  /// on only while it's still the card open, so a fold or another pick
  /// meanwhile leaves the code as your hand left it.
  void _followCard(String? note, double? stoodAt, {int frames = 2}) {
    if (!mounted || !_stillOpen(note)) return;
    if (_pileFileOf(note) case final file?) _movePile(file.path, open: true);
    final key = CodeRowOf(('thread', note));
    // The desktop's code, laid out.
    if (key.indexIn(_layout) != null && !_phone && _scroll.hasClients) {
      unawaited(
        goToCodeRow(
          _layout,
          _scroll,
          key,
          alignment: stoodAt == null ? 1 / 3 : 0,
          offset: stoodAt ?? 0,
          glide: Duration.zero,
        ),
      );
      return;
    }
    if (frames > 0) {
      WidgetsBinding.instance
        ..addPostFrameCallback(
          (_) => _followCard(note, stoodAt, frames: frames - 1),
        )
        ..ensureVisualUpdate();
      return;
    }
    void again() => _followCard(note, stoodAt);
    if (note != null) return _goToNote(note, again: again);
    _goToBox(again: again);
  }

  /// Takes the code to the new note's box open, where it stands: its lines,
  /// or its file's pile; [again] goes on once the file it's in shows. One in
  /// the list's Threads has no code to go to.
  void _goToBox({required VoidCallback again}) {
    final lines = _new;
    if (!mounted || !_composing || lines == null || _newInList) return;
    if (_pileFileOf(null) case final file?) {
      _movePile(file.path, open: true);
      return _goToPile(file, again: again);
    }
    _goToLines(lines, again: again, toThread: true);
  }

  /// Whether the review is a PR's, whose threads on the review itself, and
  /// Note's box, stand at Conversation's top (S258; review.md, *Note*).
  bool get _ofPull => _standing?.ofPull ?? false;

  /// The review, or what came of it while its files are on their way.
  Review? get _standing =>
      ref.read(reviewScopedProvider(widget.page)).value ??
      ref.read(reviewEarlyProvider(widget.page));

  /// Shows where the threads on the review itself stand: Conversation, a
  /// PR's, else the list on Threads.
  void _showItselfThreads() {
    if (!_ofPull) {
      // The list comes at its top, where the box stands.
      ref
              .read(reviewListPlacesProvider(widget.page))
              .of(
                ReviewKey.threads,
                ref.read(reviewScopedProvider(widget.page)).value?.scope,
              )
              .spot
              .offset =
          0;
      return _showThreads();
    }
    final places = ref.read(reviewPlaceProvider(widget.page).notifier);
    if (ref.read(reviewPlaceProvider(widget.page)).shows
        is! ReviewConversationShows) {
      places.showConversation();
    }
    _foldBesideChat();
    _foldOverCode();
  }

  /// The list Threads brought over what the code's place shows, on the
  /// phone, gives way to it ([_listOver]).
  void _foldOverCode() {
    if (_listOverAt != null) setState(() => _listOverAt = null);
  }

  /// Turns the list to Threads and shows it, beside the code given the
  /// window, in the code's place beside a chat.
  void _showThreads() {
    if (_phone) return _showListOnThreads();
    ref.read(reviewPlaceProvider(widget.page).notifier).pick(ReviewKey.threads);
    if (!_listShown) setState(() => _listBeside.chosen = true);
  }

  /// What you pick from Threads leaves the list on it, where a pull request's
  /// opened there with no pick of yours, or went there as its checks did
  /// ([ReviewPlace.keyedIn]).
  void _staysOnThreads() {
    final review = _standing;
    if (review == null || !review.ofPull) return;
    final place = ref.read(reviewPlaceProvider(widget.page));
    final unpicked =
        place.key == null ||
        place.key == ReviewKey.checks &&
            place.keyedIn(review) == ReviewKey.threads;
    if (!unpicked) return;
    ref.read(reviewPlaceProvider(widget.page).notifier).pick(ReviewKey.threads);
  }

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
  /// code's clock, else as it rests ([_restOf]).
  Animation<double> _growthOf(String? note, {bool stands = false}) =>
      _clock.of(('thread', note)) ?? _restOf(note, stands: stands);

  /// How far a thread inline stands grown at rest: open while it [stands],
  /// not resolved (review-threads/p1 A), or while you're in it, or a new
  /// note's box while it's written; folded to its line else.
  Animation<double> _restOf(String? note, {bool stands = false}) =>
      (note == null ? _composing : stands || note == _threadOpen)
      ? kAlwaysCompleteAnimation
      : kAlwaysDismissedAnimation;

  /// The threads inline in the code, given the window or docked, each under
  /// its lines (review.md, *Threads inline*; A151): every thread's, those
  /// not resolved standing open, the resolved on their lines but the one
  /// you're in (review-threads/p1 A), and a new note's box while it's
  /// written or folds away; none on the phone, whose threads stand in its
  /// sheet.
  List<CodeThreadAt> _inlineThreads(Review? review) {
    if (_phone || review == null) return const [];
    _threadsMoving.removeWhere((note) => _clock.of(('thread', note)) == null);
    return [
      for (final (:thread, :lines, outdated: _, place: _)
          in _threadsPlaced.onLines)
        (
          note: thread.key,
          lines: lines!,
          growth: _growthOf(thread.key, stands: reviewThreadOpen(thread)),
          kept: true,
        ),
      ..._begunOnLines(),
      if (_new case final lines?
          when _newPlaced && _newPlace == ReviewThreadPlace.lines)
        (
          note: null,
          lines: lines,
          growth: _growthOf(null),
          kept: _newKept(ReviewThreadPlace.lines),
        ),
    ];
  }

  /// The rows of the notes you've begun on lines the code shows (A704), each
  /// at them as they stand now.
  List<CodeThreadAt> _begunOnLines() => [
    for (final (:note, on: _, :lines, :place, file: _) in _begunRows)
      if (lines != null && place == ReviewThreadPlace.lines)
        (
          note: note.key,
          lines: lines,
          growth: kAlwaysDismissedAnimation,
          kept: true,
        ),
  ];

  /// The row of the note you'd begun, [begun], where it stands ([BegunFold]).
  Widget _begunFoldOf(ReviewBegun begun) => BegunFold(
    box: begun.note.box,
    where: begunOnLabel(begun.on, lines: begun.lines),
    onOpen: () => _openBegun(begun),
  );

  /// Opens the box of the note you'd begun, [begun], in its row's place, as
  /// you left it (A704): on the phone, one on lines in the sheet. From its row
  /// in the list, [goes], the code, or Conversation, goes to it, as a
  /// thread's does ([_pickThread]).
  void _openBegun(ReviewBegun begun, {bool goes = false}) {
    if (ReviewNoteBox.ofBegun(begun.note, place: begun.place)
        case final card?) {
      final panel = ref.read(sidePanelProvider.notifier);
      if (widget.shows is! PageList) panel.focusOnPage(const PageList());
      ref.read(reviewCardProvider(widget.page).notifier).open(card);
      if (!goes) return;
      if (card.onItself) return _showItselfThreads();
      if (begun.place == ReviewThreadPlace.alone) return;
      _foldBesideChat();
      _foldOverCode();
      WidgetsBinding.instance
        ..addPostFrameCallback((_) {
          if (_phone) return _goToOpened(card);
          _showBox();
        })
        ..ensureVisualUpdate();
    }
  }

  /// Takes the phone's code to the lines of [card], in the sheet over it,
  /// while it's the card open.
  void _goToOpened(ReviewNoteBox card) {
    if (_card == card) _goToBox(again: () => _goToOpened(card));
  }

  /// The lines of each of [threads] standing open, not resolved
  /// (review-threads/p1 A), by its note: ringed at the gutter's edge, on
  /// the desktop and the phone alike, a click on them opening its thread
  /// (review.md, *Threads inline*; page 62's `.rg`).
  List<({String note, CodeLines lines})> _standingLines() => [
    for (final (:thread, :lines, outdated: _, place: _)
        in _threadsPlaced.onLines)
      if (reviewThreadOpen(thread)) (note: thread.key, lines: lines!),
  ];

  /// [thread] as the code shows it ([_threadOf]), kept built while it says
  /// the same and you stand in it as you did.
  InlineThread _inlineOf(CodeThread thread, {required String? agent}) => (
    from: switch (thread.note) {
      null => null,
      final id when BegunNote.isKey(id) => (widget.page, _begunNamed(id)),
      final id => (
        widget.page,
        _threadNamed(id),
        id == _threadOpen,
        _threadsMoving.contains(id),
      ),
    },
    draw: () => _threadOf(thread, agent: agent),
  );

  /// What a thread inline shows ([ReviewThreadInline]): a note's folded
  /// line, the pointer resting on it ringing its lines, a click opening it;
  /// and, while it stands open, you're in it, or it moves, its card
  /// ([_cardOf]); or a new note's box, for [agent], under the lines it
  /// takes.
  Widget _threadOf(CodeThread thread, {required String? agent}) {
    final panel = ref.read(sidePanelProvider.notifier);
    final id = thread.note;
    if (id == null) {
      final row = _begun.where((each) => each.note.box == _newBox).firstOrNull;
      return ReviewThreadInline(
        growth: thread.growth,
        // It opens from its row, and folds back into it (A704).
        fold: row == null || !thread.kept
            ? const SizedBox.shrink()
            : _begunFoldOf(row),
        card: _newNoteCard(agent: agent, element: _newElement(thread.lines)),
      );
    }
    if (_begunNamed(id) case final begun?) {
      return MouseRegion(
        onEnter: (_) => _rested.value = id,
        onExit: (_) {
          if (_rested.value == id) _rested.value = null;
        },
        child: _begunFoldOf(begun),
      );
    }
    final found = _threadNamed(id);
    if (found == null) return const SizedBox.shrink();
    final open =
        reviewThreadOpen(found) ||
        id == _threadOpen ||
        _threadsMoving.contains(id);
    return MouseRegion(
      onEnter: (_) => _rested.value = id,
      onExit: (_) {
        if (_rested.value == id) _rested.value = null;
      },
      child: ReviewThreadInline(
        growth: thread.growth,
        fold: switch (found) {
          // GitHub's thread on a PR's lines (A197).
          ReviewThread(github: _?) => GitHubThreadFold(
            page: widget.page,
            thread: found,
            onOpen: () => panel.focusOnPage(PageNoteShows(id)),
          ),
          ReviewThread(:final note?) => NoteFold(
            page: widget.page,
            note: note,
            onOpen: () => panel.focusOnPage(PageNoteShows(id)),
          ),
          _ => const SizedBox.shrink(),
        },
        card: !open ? null : _cardOf(found, stands: true),
      ),
    );
  }

  /// [thread]'s card, open where it stands, your note's, or a PR's review's two,
  /// GitHub's and your talk's (A197; A786), its words selectable, a click on its
  /// head folding it; a pointer down in it keeps it open, the review's card
  /// (A213). In the code's place, where it [stands] (review-threads/p1 A), it
  /// stands open; a click into it, on an icon or a link of it too, or your cursor
  /// in its box, puts you in it as it stands, in its ring, and a click on its head
  /// then folds it again. One resolved opens from its line, as one alone in the
  /// code's place, or a closed review's, does.
  Widget _cardOf(ReviewThread thread, {bool stands = false}) {
    final key = thread.key;
    final panel = ref.read(sidePanelProvider.notifier);
    final inIt = !stands || key == _threadOpen;
    void enter() {
      if (_threadOpen != key) panel.focusOnPage(PageNoteShows(key));
    }

    void fold() => panel.focusOnPage(const PageList());
    // Each reads its replies only once each you haven't read has shown in
    // it, in the code's view too, never as the list builds it past the
    // view's ends: a reply keeps its dot until you've seen it in its card.
    final card = switch (thread) {
      _
          when ReviewThreadCards.standsSo(
            thread,
            ofPull: () =>
                ref.read(reviewShownProvider(widget.page)).value?.ofPull ??
                false,
          ) =>
        ReviewThreadCards(
          page: widget.page,
          thread: thread,
          focused: inIt,
          raised: stands,
          onOpen: enter,
          onHead: inIt ? fold : null,
        ),
      ReviewThread(:final note?) => NoteCard(
        page: widget.page,
        note: note,
        look: ThreadCardLook.whole,
        focused: inIt,
        raised: stands,
        onFocus: enter,
        onShowVersion: () {},
        onHead: inIt ? fold : null,
        readsWhenSeen: true,
      ),
      _ => const SizedBox.shrink(),
    };

    return Focus(
      canRequestFocus: false,
      skipTraversal: true,
      // Your cursor in its box puts you in its thread, and holds the
      // review while it's there.
      onFocusChange: (focused) {
        if (focused) {
          _focusIn = key;
          if (mounted) enter();
        } else if (_focusIn == key) {
          _focusIn = null;
        }
      },
      child: Listener(
        onPointerDown: _downInCard,
        // The click it ends went into it, as a line's or its head's, which
        // take it after.
        onPointerUp: (_) => enter(),
        child: ReadSelection(child: card),
      ),
    );
  }

  /// The box of a new note, for [agent], on what [element] names, focused:
  /// under the lines it takes, first in the list's Threads for one on the
  /// review itself, or in the phone's sheet, not [boxed] there for one on
  /// lines.
  ///
  /// It's the app's thread card in its kind's colour, a note pink and a
  /// comment for GitHub blue, its edge and its lines shaded in it (review.md,
  /// *Round 6*'s *A note's card*; review-r6/p3 A): its head names its lines,
  /// with Preview, on the phone Copy before it (review-phone/p2 A), and on a
  /// PR's review Note and Comment, at its right; the
  /// one composer, with the clip and, on lines of the new side, the
  /// suggestion, which puts them in as a suggestion block; and Cancel, then
  /// its own buttons: Add note, Draft comment before it on a PR's review;
  /// on Comment, Add single comment while no review waits, and Start a
  /// review, Add review comment once one does (S516). Enter gives its last.
  Widget _newNoteCard({
    Key? key,
    required String? agent,
    required String element,
    bool boxed = true,
  }) => Listener(
    key: key,
    // A pointer down in it keeps it, the review's card (A213).
    onPointerDown: _downInCard,
    child: Consumer(
      builder: (context, ref, _) {
        final page = widget.page;
        final palette = Palette.of(context);
        final review = ref.watch(reviewScopedProvider(page)).value;
        final closed = ref.watch(reviewClosedProvider(page)) != null;
        final comments = _commentsOn(review, closed: closed);
        final onGitHub = _newOnGitHub(
          ref.watch(reviewShownProvider(page)).value,
        );
        final kind = comments && onGitHub != null
            ? ref.watch(reviewBoxProvider(page))
            : ReviewBox.note;
        final pull =
            review != null && review.ofPull && !closed && !_newOnItself;
        final waits = comments && reviewWaits(ref, page);
        final box = _newBox;
        if (box == null) return const SizedBox.shrink();
        ref.listen(
          composerDraftsProvider.select((all) => all[box] ?? ''),
          (was, now) => _wordsChanged(box, was, now),
        );
        final previewing = ref.watch(
          boxPreviewsProvider.select((all) => all.contains(box)),
        );
        // The phone's alone, which has no keys to copy with.
        final copied = review == null || boxed ? null : _takenText(ref, review);
        final grammar = switch (_new) {
          final lines? => grammarOf(lines.file),
          null => null,
        };
        final comment = kind == ReviewBox.comment;
        // A comment on fewer lines than you selected says which (A723).
        final goesOn = !comment
            ? null
            : _commentOn(ref.watch(reviewShownProvider(page)).value, ref.watch);
        final whole = _newOn?.lines ?? _new;
        final fewer = goesOn == whole ? null : goesOn;
        // The text of the lines it took, as you read them, or of [fewer].
        final taken = review == null ? null : _newLinesText(ref, review);
        String? textOn(CodeLines? fewer) => switch ((taken, whole, fewer)) {
          (final taken?, final whole?, final fewer?) =>
            taken
                .split('\n')
                .sublist(
                  fewer.first - whole.first,
                  fewer.last - whole.first + 1,
                )
                .join('\n'),
          _ => taken,
        };
        // What a suggestion in it replaces: the lines it goes on.
        final lines = textOn(fewer);
        // What its button puts in, and says it's on: a note's lines, or a
        // comment's, those GitHub shows, whatever the box holds already.
        final suggests = comment ? onGitHub : whole;
        final puts = textOn(suggests == whole ? null : suggests);
        Future<void> Function(String, List<YourImage>, List<MessageChip>) via(
          NewNoteVia via,
        ) =>
            (words, images, chips) => _sendVia(via, words, images, chips);
        final last = comment ? NewNoteVia.comment : NewNoteVia.note;
        final project = ref.watch(
          agentPageProvider(page).select((row) => row?.project),
        );
        return SuggestedLines(
          text: lines,
          grammar: grammar,
          child: WordsForGitHub(
            project: comment ? project : null,
            child: Actions(
              actions: {
                UndoTextIntent: HistoryStep<UndoTextIntent>(
                  (own) => _stepped(box, own, back: true),
                ),
                RedoTextIntent: HistoryStep<RedoTextIntent>(
                  (own) => _stepped(box, own, back: false),
                ),
              },
              child: NewNoteCard(
                page: page,
                draft: box,
                elsewhere: (
                  notes: NotesOn.page(page),
                  whereOf: (on) => _begunWhere(on),
                ),
                // Its own card's, the box on the lines it opened on (A338).
                going: newNoteGoing(page, _card ?? page as Object),
                agent: agent,
                element: switch (fewer) {
                  (:final first, :final last, file: _, side: _) =>
                    first == last ? 'line $first' : 'lines $first–$last',
                  null => _newWords(kind)?.text ?? element,
                },
                quoted: fewer == null,
                name: switch (fewer) {
                  (:final first, :final last, file: _, side: _) =>
                    first == last
                        ? 'the one GitHub shows'
                        : 'the ones GitHub shows',
                  null => null,
                },
                focus: _focus,
                ready: _canSend,
                onSend: via(last),
                onClose: _closeComposer,
                boxed: boxed,
                hint: comment ? 'Write a comment for GitHub' : null,
                noImages: comment ? noImagesOnGitHub : null,
                edge: kindColourOf(kind, palette),
                actions: [
                  if (copied != null)
                    CopyLines(
                      text: copied,
                      holds: () => boxHolds(ref, box),
                      onClose: _closeComposer,
                    ),
                  PreviewToggle(box: box),
                ],
                choice: comments
                    ? BoxSwitch.choiceIn(
                        context,
                        page,
                        outside: onGitHub == null,
                      )
                    : null,
                preview: previewing ? BoxPreview(box: box) : null,
                foot: (tools) => CardFoot(
                  tools: tools,
                  // GitHub takes a comment's words alone (S516).
                  pictures: !comment,
                  suggestion: switch (puts) {
                    final lines? => suggestionOf(lines),
                    null => null,
                  },
                  onSuggested: suggests == null
                      ? null
                      : () => _suggested(box, suggests),
                  buttons: [
                    Button(
                      label: cancelLabel,
                      look: ButtonLook.ghost,
                      small: true,
                      onPressed: _closeComposer,
                    ),
                    if (!comment && pull)
                      DraftCommentChip(
                        drafted: false,
                        outside: onGitHub == null,
                        onAsk: () =>
                            tools.send(via(NewNoteVia.draft), blank: true),
                      ),
                    if (comment && !waits)
                      Button(
                        label: singleLabel,
                        small: true,
                        onPressed: tools.written
                            ? () => tools.send(via(NewNoteVia.single))
                            : null,
                      ),
                    Button(
                      label: switch ((comment, waits)) {
                        (false, _) => CardFoot.addNoteLabel,
                        (true, false) => CardFoot.startLabel,
                        (true, true) => CardFoot.addLabel,
                      },
                      look: ButtonLook.ink,
                      small: true,
                      onPressed: tools.written
                          ? () => tools.send(via(last))
                          : null,
                    ),
                  ],
                ),
              ),
            ),
          ),
        );
      },
    ),
  );

  /// What the line over the new note's box says a note you'd begun [on] is on
  /// ([begunOnLabel]): its lines where they stand now, by their numbers alone
  /// in the file the box is on.
  String _begunWhere(Object on) {
    final held = _begun.where((each) => each.note.on == on).firstOrNull;
    return begunOnLabel(
      held == null ? NoteOn.read(on) : held.on,
      lines: held?.lines,
      file: _newOnItself ? null : _new?.file,
    );
  }

  /// The box of a new note on the review itself, first at Conversation's top
  /// or in the list's Threads while it's written, or there of one whose file
  /// left the review ([_newInList]).
  Widget _newInListOf(String? agent) => ReviewThreadInline(
    growth: kAlwaysCompleteAnimation,
    fold: const SizedBox.shrink(),
    card: _newNoteCard(
      agent: agent,
      element: switch (_new) {
        final lines? when !_newOnItself => _newElement(lines),
        _ => reviewLinesLabel(reviewItselfPath),
      },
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
      final found = _threadNamed(note);
      final review = ref.read(reviewScopedProvider(widget.page)).value;
      final lines = found == null ? null : reviewThreadLinesOf(found, review);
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

  /// Opens each of [rows], so that all the lines they fold show, the diffs
  /// among them as one.
  void _openAll(List<CodeRow> rows) {
    final diffs = <ReviewChange>[];
    for (final row in rows) {
      if (_diffOn(row) case final change?) {
        diffs.add(change);
      } else {
        unawaited(_open(row));
      }
    }
    _showDiffs(diffs, true);
  }

  /// How the list stands with the code, by the room the review has and as
  /// its button last said: docked or given the window, in a column at the
  /// code's left once the room holds both, in the code's place where it
  /// doesn't (L278).
  final _listBeside = ListBeside();

  /// Whether the room the review has holds its list beside its code, as a
  /// phone's never does.
  bool get _besideNow => !_phone && (_listBeside.beside ?? widget.expanded);

  /// Whether the list shows: beside the code where the room holds both, in
  /// the code's place where it doesn't.
  bool get _listShown => _listBeside.chosen ?? _besideNow;

  /// Whether the list stands in the code's place, over the card open there:
  /// where the room doesn't hold both, while it shows, or while the code's
  /// place holds nothing you picked ([_picked]); on the phone, until you
  /// pick, or as Threads brought it over the code ([_listOver]).
  bool get _listInPlace => _phone
      ? _shown == null || _listOver(ref.read(reviewPlaceProvider(widget.page)))
      : !_besideNow && (_listShown || !_picked);

  /// Whether the code's place holds what you picked, as the last build read
  /// it: a file's code, a thread alone, or a closed review's thread, which
  /// stands there in place of the code it keeps no more (S291).
  bool _picked = false;

  /// How wide the list stands beside the code, one for every review
  /// (review.md, *The code*): as the window keeps it, set as a drag on the
  /// line between it and the code follows the pointer, and brought to the
  /// width kept as that changes, as a double click on the line brings back
  /// the width drawn, as a page's margin is (L95).
  late final AnimationController _listWidth;

  /// Lays the review out [width] wide: whether it holds the list's column,
  /// as wide as it's kept, and the code beside it ([ListBeside.layIn]).
  void _besideIn(double width) => _listBeside.layIn(
    width,
    list: math.max(ref.read(sideWidthsProvider).reviewList, _listLeast),
    scaler: MediaQuery.textScalerOf(context),
    expanded: widget.expanded,
  );

  /// How wide the list stands at its least beside the code
  /// ([reviewListLeastIn]): as wide as its keys take to hold every label
  /// whole, Threads' count among them, at the rail's least at the least;
  /// and what it was worked out for, worked out again only once the
  /// review, its threads or the text's scale change. The list stands as
  /// wide as it's kept, at its least wider.
  double _listLeast = SideWidths.railLeast;
  (Review, List<ReviewThread>, CheckCounts?, TextScaler)? _leastFor;

  double _listLeastOf(
    Review? review,
    List<ReviewThread> threads,
    CheckCounts? checksKept,
  ) {
    if (review == null) return SideWidths.railLeast;
    final checks = review.checks ?? checksKept;
    final scaler = MediaQuery.textScalerOf(context);
    if (_leastFor
        case (final was, final wasThreads, final wasChecks, final wasScaler)
        when identical(was, review) &&
            identical(wasThreads, threads) &&
            identical(wasChecks, checks) &&
            wasScaler == scaler) {
      return _listLeast;
    }
    _leastFor = (review, threads, checks, scaler);
    return reviewListLeastIn(
      context,
      review,
      waiting: _threadsPlaced.waiting ?? 0,
      open: _threadsPlaced.open,
      checks: checks,
    );
  }

  /// The head's list button: shows the list, or folds it.
  void _toggleShownList() => setState(() => _listBeside.chosen = !_listShown);

  /// A pick in the list in the code's place folds it, the code showing
  /// what was picked; one in its column beside the code keeps it.
  void _foldBesideChat() {
    if (_besideNow || !_listShown) return;
    setState(() => _listBeside.chosen = false);
  }

  // ---- On the phone (A103; A500): a thread in the page's sheet, and all
  // of them in the list's Threads.

  /// Whether it shows on the phone, a thread you open in the sheet.
  bool get _phone =>
      !widget.expanded && FormFactor.of(context) == FormFactor.phone;

  /// Whether a commit waits, held while a card is open (review/p5 D;
  /// A213), in any of the review's folders: one held that isn't [version],
  /// the whole review's, whatever unit it's narrowed to (A297), as [ref],
  /// the bar's own, hears it alone (A321).
  bool _commitWaitsIn(WidgetRef ref, String? version) => ref.watch(
    reviewHoldProvider(
      widget.page,
    ).select((held) => version != null && held != null && held != version),
  );

  /// Where the phone's sheet's top stands, for the code to keep the lines
  /// you write on above it ([ReviewPhoneCode.sheetTop]).
  final _sheetTop = ValueNotifier<double?>(null);

  /// Whether the phone's sheet takes all the room the keyboard leaves, its
  /// bar out of sight meanwhile ([PageSheet.takesAll]).
  final _sheetTakesAll = ValueNotifier(false);

  /// Whether it took the new note's box open as it was first built.
  bool _boxTaken = false;

  /// Whether the sheet holds a thread, the one picked.
  bool get _threadUp => _phone && widget.shows is! PageList;

  /// Where you stood in the code as Threads brought the list over it, by
  /// how many times you went to a place ([ReviewPlace.goes]): a pick in the
  /// list goes to one, which brings the code to the front again.
  int? _listOverAt;

  /// Whether the list stands over the code, which Back brings back as you
  /// left it.
  bool _listOver(ReviewPlace place) =>
      _phone && place.shows != null && _listOverAt == place.goes;

  /// The thread the phone's Find opened last (A658), whose Back goes to what
  /// it found.
  String? _foundThread;

  /// What the code showed under the list as the phone's Find opened what it
  /// found there; null while the list stood alone. While it shows that still,
  /// Back brings the list over it again ([_upFromCode]).
  ReviewShows? _foundOver;

  /// What the phone's Find found outside what the review's code shows, whose
  /// peek stands in the sheet (A658).
  /// [commit] is the one a check's log names it at (A750), null for the
  /// review's own.
  ({ReviewDefinition place, String name, String? commit})? _foundOutside;

  /// Looks for [words] in the phone's Find, none to clear it.
  void _find(String words) =>
      ref.read(reviewFindProvider(widget.page).notifier).look(words);

  /// Ctrl+F on the phone, from what the code shows, with the list and its Find
  /// out of sight under it (A658, A660): the list comes over the code, as
  /// Threads brings it, and Back goes back to the code where you left it. The
  /// sheet over the code is put away, a note being written keeping its words.
  /// Whether it brought it.
  bool _bringFind() {
    if (!mounted ||
        !_phone ||
        !OnShow.now(context) ||
        !PhoneRoute.showsIn(context) ||
        _standing == null ||
        _listInPlace) {
      return false;
    }
    _putSheetAway();
    setState(
      () => _listOverAt = ref.read(reviewPlaceProvider(widget.page)).goes,
    );
    return true;
  }

  /// Back from the thread the phone's Find opened: to the list, as you left
  /// it, your words in it.
  void _backToFound() {
    _putSheetAway();
    final place = ref.read(reviewPlaceProvider(widget.page));
    if (place.shows == null || _listOver(place)) return;
    _upFromCode();
  }

  /// Goes up from what the code shows, on the phone: to what Find found, over
  /// it, where it opened from there (A658), whatever a lens took the place of;
  /// from the code a check's log took you to back to it (A750); else as its place
  /// does ([ReviewPlaceNotifier.back]), as from a log to the list.
  void _upFromCode() {
    final place = ref.read(reviewPlaceProvider(widget.page));
    final places = ref.read(reviewPlaceProvider(widget.page).notifier);
    if (place.shows case ReviewChecksShows(:final check?)) {
      // A log's Find goes first, as an open Find does.
      final finds = checkFindProvider((page: widget.page, check: check));
      if (ref.read(finds).open) return ref.read(finds.notifier).close();
    }
    if (_underLog case final check? when !_listOver(place)) {
      _underLog = null;
      return places.showChecks(check: check);
    }
    final over = _foundOver;
    _foundOver = null;
    if (over != null && over == place.shows && !_listOver(place)) {
      return setState(() => _listOverAt = place.goes);
    }
    places.back();
  }

  /// From the code back to Post's sheet, which took you there, as you left it,
  /// over what it stood over: the list, Conversation, or a list outside the
  /// review (A725).
  void _backToPost() {
    final back = _underPost;
    _underPost = null;
    back?.call();
  }

  /// What goes back to where you stand now, Post's sheet over it again: the list,
  /// alone or over the code, or Conversation.
  VoidCallback _postOver() {
    final place = ref.read(reviewPlaceProvider(widget.page));
    final over = _listOver(place);
    return () {
      ref.read(reviewPlaceProvider(widget.page).notifier).backTo(place);
      if (over) {
        setState(
          () => _listOverAt = ref.read(reviewPlaceProvider(widget.page)).goes,
        );
      }
      _postAsks.ask();
    };
  }

  /// The list over the code goes, the code back in front as you left it.
  void _uncoverCode() {
    _foundOver = null;
    _foldOverCode();
  }

  /// Threads, on the phone, and ‹ Threads on a thread in the sheet: the
  /// list on its Threads, the one list of them, over the code where that
  /// shows (A500). A note being written closes, its words kept (A213), and
  /// Find clears, as what it found stands in the list's place (A658).
  void _toThreads() {
    _find('');
    _foundOver = null;
    _closeComposer();
    _putThreadAway();
    _showListOnThreads();
  }

  void _showListOnThreads() {
    ref.read(reviewPlaceProvider(widget.page).notifier).pick(ReviewKey.threads);
    setState(
      () => _listOverAt = ref.read(reviewPlaceProvider(widget.page)).goes,
    );
  }

  /// Puts the thread in the sheet away.
  void _putThreadAway() {
    _foundThread = null;
    if (widget.shows is PageList) return;
    ref.read(sidePanelProvider.notifier).focusOnPage(const PageList());
  }

  /// Puts the sheet away whatever it holds, as a swipe down of it or a tap
  /// above it does: a note being written, or a thread.
  void _putSheetAway() {
    if (_foundOutside != null) setState(() => _foundOutside = null);
    _closeComposer();
    _putThreadAway();
  }

  /// Opens the thread of note [note] in the sheet, as a tap on its lines
  /// does; or the box of the note you'd begun there (A704).
  void _openThread(String note) {
    if (_begunNamed(note) case final begun?) return _openBegun(begun);
    ref.read(sidePanelProvider.notifier).focusOnPage(PageNoteShows(note));
  }

  /// Your pick of the thread [note] names from the list, as its row in
  /// Threads is on the desktop, and as its line in the chat is anywhere
  /// (L347): the panel shows it, its card opening and the code going to it
  /// ([_goToShownNote]), where it stands ([_showItsThread]), in the
  /// code's place, never in the list (review.md, *Round 5*'s *Threads*):
  /// one on the review itself, or one outdated whose file left the review,
  /// alone; a PR's on the review itself at Conversation's top, which folds
  /// the list as it shows, or, [alone], as its row in Threads picks it, alone
  /// too ([ReviewThreadCard.alone]); a closed review's in the code's place
  /// (S291); any other folds the list beside a chat.
  void _pickThread(String note, {bool alone = false}) => ref
      .read(sidePanelProvider.notifier)
      .showOnPage(PageNoteShows(note), alone: alone);

  /// The file at [path]'s row under Waiting on you, clicked (A215): its
  /// first thread that waits on you ([firstWaitingOf]), as your pick of it
  /// ([_pickThread]). Which of those on its lines is first is the code's
  /// to say, as it places them in the file shown whole: until the code
  /// shows it so, its lines come and all, it shows the file, and the pick
  /// goes on once it does, among those that [waited] as you asked, by
  /// their keys: each standing open reads its replies once it shows
  /// (review-threads/p1 A), which takes it out of Waiting on you
  /// meanwhile. With none, its file opens, as any file's row opens it.
  void _openWaiting(String path, [List<String>? waited]) {
    final review = ref.read(reviewScopedProvider(widget.page)).value;
    final file = review?.fileAt(path);
    final threads = review == null
        ? const <ReviewThread>[]
        : _threadsPlaced.all;
    final waiting = review == null || file == null
        ? null
        : switch (waited) {
            final keys? => [
              for (final key in keys) ?reviewThreadNamed(threads, key),
            ],
            null => waitingOnYouIn(review, threads)[path],
          };
    if (review == null || file == null || waiting == null || waiting.isEmpty) {
      ref.read(reviewPlaceProvider(widget.page).notifier).showFile(path);
      return _foldBesideChat();
    }
    final rows = _showsWhole(file)
        ? [
            for (final row in _rows)
              if (row.file.path == path) row,
          ]
        : null;
    if (firstWaitingOf(file, waiting, review, rows: rows) case final thread?) {
      return _pickThread(thread.key);
    }
    final keys = [for (final thread in waiting) thread.key];
    _onceShownWhole(path, again: () => _openWaiting(path, keys));
    _foldBesideChat();
  }

  /// What waits on you, asked for as the review opened (A230): the first
  /// file in the review's order holding a thread that does, at that thread,
  /// as its row under Waiting on you opens it ([_openWaiting]); else the
  /// first such thread on no file of the review, as one on the review
  /// itself or any of a closed review's, which keeps no file (S291), as
  /// your pick of it ([_pickThread]). With none, as when its agent asked
  /// you to check its work, it stays as it opened.
  void _openFirstWaiting() {
    final review = ref.read(reviewScopedProvider(widget.page)).value;
    if (review == null) return;
    final threads = _threadsPlaced.all;
    final waiting = waitingOnYouIn(review, threads);
    for (final file in review.files) {
      if (waiting[file.path] case final those?) {
        return _openWaiting(file.path, [for (final each in those) each.key]);
      }
    }
    if (threads.where(reviewThreadWaitsOnYou).firstOrNull case final thread?) {
      _pickThread(thread.key);
    }
  }

  /// The first of the rows standing for the lines of the file at [path]
  /// while they're on their way (S224), where the code shows it.
  CodeComing? _readingRowOf(String path) => _rows
      .whereType<CodeComing>()
      .where((row) => row.file.path == path)
      .firstOrNull;

  /// Takes the code to the file at [path] shown whole, and [again] on once
  /// it is, its lines come: its lines on their way (S224), to where
  /// they'll stand, and on as they come; else it shows the file, and goes
  /// on once it does. Shown, with none on their way, there's nothing to
  /// wait for.
  void _onceShownWhole(String path, {required VoidCallback again}) {
    _onceShown = null;
    _onceRead = null;
    _onceWritten = null;
    if (_readingRowOf(path) case final reading?) {
      _goToRow(CodeRowOf(reading.id));
      _onceRead = (path: path, again: again, read: _reads.begin(#onceShown));
      return;
    }
    final place = ref.read(reviewPlaceProvider(widget.page));
    if (place.shows case ReviewFileShows(
      path: final shown,
    ) when shown == path) {
      return;
    }
    ref.read(reviewPlaceProvider(widget.page).notifier).showFile(path);
    _onceShown = (again: again, read: _reads.begin(#onceShown), file: true);
  }

  /// The system's Back, on the phone, steps down before it leaves: the note
  /// being written, the thread back to the list, as ‹ Threads does, to what
  /// Find found, where that opened it (A658), or to its code, where Post's
  /// sheet took you there (A725), Find's words, the list back to the code it
  /// stands over, the code back to that sheet, or to the review's list,
  /// then a team's narrowed to a unit back whole (A297), as Escape does.
  void _phoneBack() {
    if (_composing) return _closeComposer();
    if (_foundOutside != null) return _putSheetAway();
    if (_threadUp) {
      return switch (widget.shows) {
        PageNoteShows(:final note) when note == _foundThread => _backToFound(),
        _ when _fromPost => _putSheetAway(),
        _ => _toThreads(),
      };
    }
    final place = ref.read(reviewPlaceProvider(widget.page));
    final over = _listOver(place);
    if ((over || place.shows == null) &&
        ref.read(reviewFindProvider(widget.page)).isNotEmpty) {
      return _find('');
    }
    if (over) return _uncoverCode();
    if (_fromPost && place.shows != null) return _backToPost();
    final places = ref.read(reviewPlaceProvider(widget.page).notifier);
    if (place.shows == null &&
        ref.read(reviewScopedProvider(widget.page)).value?.scope != null) {
      return places.unscope();
    }
    _upFromCode();
  }

  @override
  void dispose() {
    _testsReading.dispose();
    _leaveEscapes();
    _leaveFinds();
    _leaveHold();
    _listWidth.dispose();
    _scroll.dispose();
    _phoneAcross.dispose();
    _sheetTop.dispose();
    _sheetTakesAll.dispose();
    for (final (scroll, layout, across) in _scrolls) {
      scroll.dispose();
      layout.dispose();
      across.dispose();
    }
    _rested.dispose();
    _foldInCurved.dispose();
    disposePeek();
    _held?.release();
    _onShow?.removeListener(_turned);
    _stands.dispose();
    _foldIn.dispose();
    for (final timer in _readingTimers.values) {
      timer.cancel();
    }
    for (final shown in _readingShown.values) {
      shown.dispose();
    }
    for (final (:rise, :curved) in _linesRises.values) {
      curved.dispose();
      rise.dispose();
    }
    _clock.dispose();
    _layout.dispose();
    _pictures.dispose();
    _focus.dispose();
    _codeFocus.dispose();
    _paneFocus.dispose();
    _goToAsks.dispose();
    _post.dispose();
    _postAsks.dispose();
    _checksLeft.dispose();
    _texts.removeListener(_textsCame);
    _texts.dispose();
    _pages
      ..removeListener(_pagesCame)
      ..dispose();
    super.dispose();
  }

  /// The review's threads (A197), its notes and a PR's of GitHub's, each
  /// placed once for the review and its page's view, never for a build or
  /// a pick ([reviewThreadsProvider]), as the code's rows each look theirs
  /// up: the unit's while it's narrowed to one ([reviewScopedThreadsProvider];
  /// A297).
  ThreadsPlaced get _threadsPlaced =>
      ref.read(reviewScopedThreadsProvider(widget.page));

  /// The thread [key] names in the review last read: by its key, or the
  /// number of your note in it ([ThreadsPlaced.named]).
  ReviewThread? _threadNamed(String? key) => _threadsPlaced.named(key);

  /// Escape, a level of the review's own (A79): a lens on the bar, Since your
  /// review or Landed since main, back to what it lensed over, then, beside a
  /// chat, the list shown in the code's place folded back into its button, and
  /// on the phone the list back to the code it stands over, and the code back
  /// to the list, then a team's narrowed to a unit back whole (A297); a thread
  /// open inline folds back first, as the panel's levels and the page's are the
  /// panel's. The sheet's threads stand on the phone alone, where Escape is
  /// Back, which steps by [_phoneBack] (A660).
  bool _escape() {
    if (!mounted || !OnShow.now(context) || _composing) return false;
    if (ref.read(onPhoneProvider)) return false;
    // A peek the code draws, not one over what it no longer shows.
    if (peekCloses(_rows)) {
      closePeek();
      return true;
    }
    if (_foundOutside != null) {
      _putSheetAway();
      return true;
    }
    final threads = _phone && widget.threads;
    if (pageUpOf(widget.shows, threads: threads) != PageUp.leaves) {
      return false;
    }
    final place = ref.read(reviewPlaceProvider(widget.page));
    if (_listOver(place)) {
      setState(() => _listOverAt = null);
      return true;
    }
    if (onTheBar(place.shows) || (_phone && place.shows != null)) {
      ref.read(reviewPlaceProvider(widget.page).notifier).back();
      return true;
    }
    // The list shown in the code's place folds back into its button
    // (A156).
    if (!_besideNow && _listShown) {
      setState(() => _listBeside.chosen = false);
      return true;
    }
    // A team's narrowed to a unit comes back whole, as its chip's × does
    // (A297), before the review is left, on the phone too.
    if (ref.read(reviewScopedProvider(widget.page)).value?.scope != null) {
      ref.read(reviewPlaceProvider(widget.page).notifier).unscope();
      return true;
    }
    return false;
  }

  /// The log of [check], one of [review]'s checks, in the code's place, or of the
  /// first that failed, for none; what the review opens on takes its place where
  /// none did (A750).
  Widget _checkLogOf(Review review, String? check) => ReviewChecksView(
    review: review,
    check: check,
    onCheck: (check) {
      final places = ref.read(reviewPlaceProvider(widget.page).notifier);
      check == null ? places.back() : places.showChecks(check: check);
    },
    // The list its panel has no room for beside it, on the checks, whichever key
    // it was on.
    onBack: _phone || _besideNow
        ? null
        : () {
            ref
                .read(reviewPlaceProvider(widget.page).notifier)
                .pick(ReviewKey.checks);
            setState(() => _listBeside.chosen = true);
          },
    files: this,
    left: _checksLeft,
  );

  /// The phone's bar over the log of [row], a check of [review]'s (design page
  /// 149, *On the phone*): its kind over which of it it is, and the glass, whose
  /// Find takes their place, ‹ and › after it.
  Widget _logBar(Review review, ReviewChecksRow row) {
    final of = (page: widget.page, check: row.id);
    final (:kind, :which) = checkNameOf(row.name);
    return Consumer(
      key: const ValueKey('log'),
      builder: (context, ref, _) {
        final finding = ref.watch(checkFindProvider(of));
        final finds = ref.read(checkFindProvider(of).notifier);
        final book = ref.watch(checkLogProvider(of));
        Widget button(GlyphData glyph, String label, VoidCallback onPressed) =>
            IconButtonGhost(
              glyph: glyph,
              label: label,
              small: false,
              onPressed: onPressed,
            );
        return ListenableBuilder(
          listenable: book,
          builder: (context, _) => PhoneAppBar(
            onBack: _upFromCode,
            stays: true,
            title: finding.open
                ? CheckLogFind(of: of)
                : PhoneBarTitle(title: kind, detail: which),
            actions: [
              if (finding.open) ...[
                button(Glyphs.back, 'Previous', () => finds.step(-1)),
                button(Glyphs.chevronRight, 'Next', () => finds.step(1)),
              ] else if (book.read?.log.state == CheckLogState.kept)
                button(Glyphs.search, CheckLogFind.hint, finds.ask),
            ],
          ),
        );
      },
    );
  }

  // The files a check's log names (A750; design page 149's rule 4).

  /// Whether [commit], the one a check ran at, is the one the review shows; null
  /// for the review's own.
  bool _atHead(String? commit) =>
      commit == null ||
      commit == ref.read(reviewScopedProvider(widget.page)).value?.head;

  /// In the code, where the review has the file as the check's commit does and
  /// shows that line; else in the page's sheet on the phone, and by the log
  /// itself on the desktop.
  @override
  bool openLogFile(String path, {required int? line, required String? commit}) {
    final ReviewDefinition place = (
      path: path,
      side: CodeSide.head,
      line: line ?? 1,
      start: 0,
      length: 0,
      text: '',
    );
    final file = _atHead(commit) ? _fileOf(place) : null;
    if (file != null &&
        (line == null || reachedIn(_heldOf(file), _linesOf(place)))) {
      final shows = ref.read(reviewPlaceProvider(widget.page)).shows;
      if (line == null) {
        _goTo(GoToFile(file.path));
      } else {
        _goToWhere((file: file, side: CodeSide.head, line: line, offset: null));
      }
      _underLog = switch (shows) {
        ReviewChecksShows(:final check) when _phone => check,
        _ => null,
      };
      return true;
    }
    if (!_phone) return false;
    setState(
      () => _foundOutside = (
        place: place,
        name: path.split('/').last,
        commit: commit,
      ),
    );
    return true;
  }

  /// The file a log named last, as its check's commit has it.
  ({String path, String commit, List<String> lines})? _logFile;

  /// [place]'s file whole, as [commit], a check's, has it: the review reads at
  /// its own ends alone, so it comes as what a link leads to does (S946).
  Future<List<String>> _logFileOf(ReviewDefinition place, String commit) async {
    if (_logFile case (
      :final path,
      commit: final at,
      :final lines,
    ) when path == place.path && at == commit) {
      return lines;
    }
    final read = await ref
        .read(backendProvider)
        .reviewLinked(widget.page, place.path, commit, '#L${place.line}');
    final text = read?.text;
    if (text == null) throw const Refused('It has no text to show here');
    final lines = text.split('\n');
    _logFile = (path: place.path, commit: commit, lines: lines);
    return lines;
  }

  Future<CodePeekLines> _logFileLines(
    ReviewDefinition place,
    String commit,
    int from,
    int to,
  ) async {
    final all = await _logFileOf(place, commit);
    final first = math.max(1, from);
    final lines = all.sublist(
      (first - 1).clamp(0, all.length),
      to.clamp(0, all.length),
    );
    return (
      first: first,
      lines: lines,
      tokens: await linesRead(place.path, first, lines),
    );
  }

  @override
  Future<CodePeekRead?> readLogFile(
    ReviewDefinition place,
    String? commit,
  ) async {
    if (_atHead(commit)) return definitionRead(place);
    final read = await _logFileLines(
      place,
      commit!,
      place.line - peekAbove,
      place.line + peekBelow,
    );
    return (
      place: place,
      first: read.first,
      lines: read.lines,
      tokens: read.tokens,
      inReview: _fileOf(place) != null,
      inDiff: false,
      uses: null,
    );
  }

  @override
  Future<CodePeekLines> Function(int from, int to)? logFileLines(
    CodePeekRead? read,
    String? commit,
  ) => read == null || _atHead(commit)
      ? peekLinesOf(read)
      : (from, to) => _logFileLines(read.place, commit!, from, to);

  /// The review's file the definition at [place] is in; none for one
  /// outside its files.
  ReviewFile? _fileOf(ReviewDefinition place) => ref
      .read(reviewScopedProvider(widget.page))
      .value
      ?.files
      .where((file) => pathAt(file, place.side) == place.path)
      .firstOrNull;

  // How the review's files are read (A672): at the base and the head each
  // stands at, its folder's in a chat's work ([Review.endsOf]).

  @override
  Object? codeStandsAt(String path) =>
      ref.read(reviewScopedProvider(widget.page)).value?.endsOf(path);

  @override
  CodeLanguage get codeLanguage => _language;

  @override
  bool get cursorReads => !_phone;

  @override
  bool placesReadOn(CodeLine row) {
    if (_waits) return false;
    final code = ref
        .read(reviewScopedProvider(widget.page))
        .value
        ?.code[row.file.path];
    return !row.file.generated &&
        !(code?.lacks.contains(CodePart.places) ?? false);
  }

  @override
  Future<List<CodePlace>> codePlacesAt(
    String path,
    CodeSide side,
    int line,
    int start,
  ) => ref
      .read(backendProvider)
      .reviewPlaces(widget.page, path, side, line, start);

  /// At its folder's head. One read as its folder moved comes as none, and one
  /// of a head the review hasn't come to yet, as git moved on before the
  /// review's stream told it, is of another head (SPEC §12.5): neither is kept,
  /// and it's read again once the review comes at the new head.
  @override
  Future<CodeBlame?> codeBlameOf(String path) async {
    final head = ref
        .read(reviewScopedProvider(widget.page))
        .value
        ?.endsOf(path)
        .head;
    final blame = await ref
        .read(backendProvider)
        .reviewBlame(widget.page, path);
    return blame?.head == head ? blame : null;
  }

  /// As a row of History does, where the review lists it.
  @override
  VoidCallback? codeHistoryOf(CodeLine row, CodeBlameCommit commit) {
    final listed = commit.uncommitted
        ? null
        : ref
              .read(reviewScopedProvider(widget.page))
              .value
              ?.commitOf(row.file.commitKey(commit.sha));
    if (listed == null) return null;
    return () => ref
        .read(reviewPlaceProvider(widget.page).notifier)
        .showHistory(commit: listed.id);
  }

  @override
  Future<String?> codeHoverAt(
    String path,
    CodeSide side,
    int line,
    int start,
  ) => ref
      .read(backendProvider)
      .reviewHover(widget.page, path, side, line, start);

  /// Whether its packages wait for your word, so that none of its names has a
  /// card, a definition or places (S961).
  bool get _waits => ref.read(reviewWaitsProvider(widget.page));

  /// A click says so while they wait, and opens nothing (design page 147).
  @override
  Future<void> openPeek(CodeLine row, CodeToken name) async {
    if (!_waits) return super.openPeek(row, name);
    sayNotPrepared(ref, widget.page);
  }

  /// One that crossed the server's word is refused by it: as the click is.
  @override
  bool peekSaysFor(Object error) {
    if (error is! PackagesNotPrepared) return false;
    sayNotPrepared(ref, widget.page);
    return true;
  }

  @override
  ({bool inReview, bool inDiff}) codeHolds(ReviewDefinition place) {
    final file = _fileOf(place);
    return (
      inReview: file != null,
      inDiff: file != null && _inDiff(file, place),
    );
  }

  /// For a definition at the head, or one of the SDK's, in the folder the
  /// review reads (A136); none else.
  @override
  Uri? codeLinkOf(ReviewDefinition place) {
    final review = ref.read(reviewScopedProvider(widget.page)).value;
    if (review == null) return null;
    if (placeInRepository(place) && place.side != CodeSide.head) return null;
    return reviewVsCodeLink(review, place.path, place.line);
  }

  @override
  _PeekAt peekAskedOn(CodeLine row) => (
    asked: row.file.path,
    head:
        ref
            .read(reviewScopedProvider(widget.page))
            .value
            ?.endsOf(row.file.path)
            .head ??
        '',
    shows: _shown,
  );

  @override
  CodeLayout get codeLayout => _layout;

  @override
  ScrollController get codeScroll => _scroll;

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

  /// Coloured by their grammar and their language's server: from its file's text
  /// once the review holds it (S172), its language's server's tokens from the
  /// file's code; else read from the server (S117), as its peek opens and as
  /// its lines scroll (L382).
  @override
  Future<CodePeekLines> codeLinesAt(
    ReviewDefinition place,
    int from,
    int to,
  ) async {
    final review = ref.read(reviewScopedProvider(widget.page)).value;
    final file = review?.files
        .where((file) => pathAt(file, place.side) == place.path)
        .firstOrNull;
    final text = file == null ? null : review?.linesAt(file, place.side);
    final first = math.max(1, from);
    if (review != null && file != null && text != null) {
      final lines = text.sublist(
        (first - 1).clamp(0, text.length),
        to.clamp(0, text.length),
      );
      final code = review.code[file.path];
      return (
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
    }
    final read = await ref
        .read(backendProvider)
        .reviewLines(widget.page, place.path, place.side, first, to);
    return (
      first: read.first,
      lines: read.lines,
      tokens: await linesRead(
        place.path,
        read.first,
        read.lines,
        server: read.tokens,
      ),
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

  /// Opens the peek's file in the code alone, at its definition, the cursor on
  /// its name ([_standOn]), as Files does (A689); at its first change where the
  /// code doesn't reach that line ([reachedIn]), nor one of its changes holds it
  /// behind a fold not read yet ([_inDiff]). It closes the peek.
  @override
  void openPeekFile() {
    final place = peekHeld?.read?.place;
    final file = place == null ? null : _fileOf(place);
    if (place == null || file == null) return;
    closePeek();
    ref.read(reviewPlaceProvider(widget.page).notifier).showFile(file.path);
    final lines = _linesOf(place);
    if (!reachedIn(_heldOf(file), lines) && !_inDiff(file, place)) return;
    if (!_phone) _codeFocus.requestFocus();
    void go() => _standOn(lines, again: go, offset: place.start);
    _onceShown = (again: go, read: _reads.begin(#onceShown), file: true);
  }

  /// Opens project [project]'s issue [number] in the review's place, on the
  /// thread of your [note] where one is given; ‹ goes back to the review as it
  /// stood (A770).
  void _openIssue(ProjectId project, int number, {String? note}) => ref
      .read(sidePanelProvider.notifier)
      .openIssue(
        project,
        number,
        shows: note == null ? const PageList() : PageNoteShows(note),
        from: (PlaceKind.page, widget.page),
      );

  /// What a click on the badge of [issue], which it closes, does: opens it in
  /// the review's place, or at a glance over it.
  IssueOpens _opensClosed(ProjectId project, PullRequestIssue issue) =>
      (at, {required glance}) => glance
      ? ref
            .read(issueGlanceProvider(project).notifier)
            .open(issue.number, null, at: at, review: widget.page)
      : _openIssue(project, issue.number);

  /// Opens what a link on [row]'s page leads to ([openPageLink]).
  void _openLink(CodeBlock row, CodeSide side, String address) {
    final review = ref.read(reviewScopedProvider(widget.page)).value;
    if (review == null) return;
    final (:base, :head) = review.endsOf(row.file.path);
    final read = _readLink();
    unawaited(
      openPageLink(
        context,
        ref,
        page: widget.page,
        from: pathAt(row.file, side),
        at: side == CodeSide.base ? base : head,
        address: address,
        lands: () => mounted && read.lands,
        opens: (to) => _showLinked(to, side, lands: () => read.lands),
      ),
    );
  }

  /// The pictures of its files' pages, at the review's own ends.
  late final _pictures = PagePictures(
    sizes: PictureSizes.of(ref.read(backendProvider), of: widget.page),
    ask: (end, address, {has}) => ref
        .read(backendProvider)
        .reviewPicture(widget.page, end.from, end.at, address, has: has),
    endOf: (row, side) {
      final review = ref.read(reviewScopedProvider(widget.page)).value;
      if (review == null || row is! CodeBlock) return null;
      final (:base, :head) = review.endsOf(row.file.path);
      final at = side == CodeSide.base ? base : head;
      return (from: pathAt(row.file, side), at: at);
    },
    follows: true,
  );

  /// A read of where a link leads, from its click until it stands there: the
  /// newest alone lands, in Code or in History.
  KeyedRead<Object> _readLink() => _reads.begin(#linked);

  /// Shows the file a link leads to, [to], as the review has it at [side], or at
  /// its other end where it's at that one alone, while its click [lands]: one of
  /// the review's here, at the heading the link names, else from its start; one
  /// it doesn't change in Files, or in the peek where the server doesn't say
  /// where its folder is.
  void _showLinked(
    ReviewLinked to,
    CodeSide side, {
    required bool Function() lands,
  }) => unawaited(_showsLinked(to, side, lands));

  Future<void> _showsLinked(
    ReviewLinked to,
    CodeSide from,
    bool Function() lands,
  ) async {
    final review = ref.read(reviewScopedProvider(widget.page)).value;
    if (review == null) return;
    // By the path it had where the link is, which a commit since can have
    // renamed.
    final file =
        review.files
            .where((file) => pathAt(file, from) == to.path)
            .firstOrNull ??
        review.files.where((file) => file.from == to.path).firstOrNull;
    final side = switch (file) {
      ReviewFile(status: ReviewFileStatus.removed) => CodeSide.base,
      ReviewFile(status: ReviewFileStatus.added) => CodeSide.head,
      _ => from,
    };
    final disk = file == null ? reviewFileOnDisk(review, to.path) : null;
    final page = ref.read(agentPageProvider(widget.page));
    final inFiles = disk == null || page == null
        ? null
        : (project: page.project, worktree: disk.folder, path: disk.path);
    int? line;
    if (to.heading case final heading?) {
      try {
        line = await _headingLineOf(
          heading,
          to,
          () async => switch (file) {
            final file? => await _textRead(review, file, side),
            null when inFiles != null =>
              (await ref
                      .read(backendProvider)
                      .filesFile(
                        inFiles.project,
                        inFiles.worktree,
                        inFiles.path,
                      ))
                  .lines,
            null => null,
          },
        );
      } on Object {
        // Its text couldn't be read: it opens from its start, where it says why.
      }
    }
    if (!mounted || !lands()) return;
    _reads.drop(#linked);
    if (file != null && line != null) {
      return _goToWhere((file: file, side: side, line: line, offset: null));
    }
    if (file != null) return _goTo(GoToFile(file.path));
    if (inFiles != null) {
      return ref
          .read(sidePanelProvider.notifier)
          .openLinkedFile(page!.chat, inFiles, line: line);
    }
    _peekPlace((
      path: to.path,
      side: side,
      line: 1,
      start: 0,
      length: 0,
      text: '',
    ), to.path.split('/').last);
  }

  /// The line of the heading a link names by [anchor] in the file it leads to,
  /// [to], as [opens] reads the text that opens: found where the link is, in the
  /// text it leads to there ([ReviewLinked.text]), and followed to where it
  /// stands since, renamed or moved.
  static Future<int?> _headingLineOf(
    String anchor,
    ReviewLinked to,
    Future<List<String>?> Function() opens,
  ) async {
    final now = await opens();
    if (now == null) return null;
    final text = now.join('\n');
    return PagesRead.headingLine(to.path, to.text ?? text, anchor, now: text);
  }

  /// [file]'s text at [side], asked for where the review doesn't hold it yet.
  Future<List<String>?> _textRead(
    Review review,
    ReviewFile file,
    CodeSide side,
  ) async {
    if (review.linesAt(file, side) case final held?) return held;
    final blob = file.blobAt(side);
    if (blob == null) return null;
    final read = await ref.read(backendProvider).reviewCommitTexts(
      widget.page,
      null,
      [blob],
    );
    return switch (read[blob]) {
      final text? => fileLinesOf(text),
      null => null,
    };
  }

  /// Takes the code to the peek's definition among the changes, its file
  /// shown, closing the peek.
  void _goToPeek() {
    if (peekHeld?.read?.place case final place?) _goToPlace(place);
  }

  /// Takes the code to [place]'s line, closing the peek, the cursor on its
  /// name ([_standOn]).
  void _goToPlace(ReviewDefinition place) {
    if (_fileOf(place) == null) return;
    closePeek();
    if (!_phone) _codeFocus.requestFocus();
    final lines = _linesOf(place);
    void go() => _standOn(lines, again: go, offset: place.start);
    go();
  }

  /// [place]'s line, as the code finds lines.
  static CodeLines _linesOf(ReviewDefinition place) =>
      (file: place.path, first: place.line, last: place.line, side: place.side);

  /// Starts a note on [lines], its card opening level with them, the box
  /// focused, the margin coming in for it; written [at] that commit, whose
  /// file reads [text], as one on a commit's file in History is (A296), else
  /// at its file's end.
  /// Its words are the lines' own (A704), or those of the [words] of a page's
  /// it's on (A706): the box of the note you'd begun on them opens again, and
  /// the last one's that they take in, whose words come along, as with Shift,
  /// which widens the lines of the one open (A358).
  void _startNote(
    CodeLines lines, {
    String? at,
    List<String>? text,
    QuotedWords? words,
  }) {
    if (ref.read(agentPageProvider(widget.page))?.dropped ?? false) return;
    final review = ref.read(reviewScopedProvider(widget.page)).value;
    if (review == null) return;
    final file = fileHolding(lines, review);
    final panel = ref.read(sidePanelProvider.notifier);
    if (widget.shows is! PageList) panel.focusOnPage(const PageList());
    // What it's on stays as the draft began: its file's head, its folder's in
    // a chat's work.
    final on = NoteOn.of(
      lines,
      at: at ?? endOfLines(lines, review),
      text: at != null || file == null
          ? text
          : review.linesAt(file, lines.side),
      words: words,
    );
    // Whether this one takes in one on those lines, or on the [quoted] of them.
    bool takesIn(CodeLines? stood, QuotedWords? quoted) => words == null
        ? linesTakeIn(lines, stood)
        : stood == lines && quoted != null && words.takesIn(quoted);
    // Where one you've begun stands in the text these lines are of.
    CodeLines? standing(ReviewBegun each) => at == null
        ? (each.place == ReviewThreadPlace.lines ? each.lines : null)
        : (each.on?.at == at ? each.on?.lines : null);
    final begun = _begun
        .where((each) => standing(each) == lines && each.on?.words == words)
        .lastOrNull;
    final card = begun == null ? null : ReviewNoteBox.ofBegun(begun.note);
    // Its box is the review's card in place of the one open, and holds as
    // it does (A213), opening under the lines' last line, given the window
    // or docked.
    ref
        .read(reviewCardProvider(widget.page).notifier)
        .open(
          card ??
              ReviewNoteBox(
                boxForNote(
                  ref.read,
                  NotesOn.page(widget.page),
                  id:
                      '${reviewPathOf(lines.file, lines.first, lines.last)}'
                      ' ${lines.side.name}'
                      '${words == null ? '' : ' ${jsonEncode(words)}'}',
                  takesIn: (note) => _begun.any(
                    (each) =>
                        each.note == note &&
                        takesIn(standing(each), each.on?.words),
                  ),
                  open: switch (_card) {
                    ReviewNoteBox(:final box, :final on)
                        when takesIn(_new, on?.words) =>
                      box,
                    _ => null,
                  },
                ),
                on: on,
              ),
        );
  }

  /// Starts a note on words selected of a file's page (A706).
  void _noteWords(PageQuoted on) => _startNote(on.lines, words: on.words);

  /// The words of a page's that a note whose card is open is on, and those a new
  /// one is, which stay marked in Code.
  List<PageQuoted> _quotesNow(Review? review) => [
    if (_newWords(_kindOf(review)) case final words?)
      if (_new case final lines? when _composing && _newPlaced)
        (lines: lines, words: words),
    for (final (:thread, :lines, outdated: _, place: _)
        in _threadsPlaced.onLines)
      if (_cardOpen(thread))
        if (thread.note?.quoted case final words?)
          (lines: lines!, words: words),
  ];

  /// Whether [thread]'s card is open: in the phone's sheet, or in its place in
  /// the code, where each unresolved one stands open.
  bool _cardOpen(ReviewThread thread) => switch (widget.shows) {
    PageNoteShows(:final note) when _phone => _keyOf(note) == thread.key,
    _ when _phone => false,
    _ => thread.key == _threadOpen || reviewThreadOpen(thread),
  };

  /// Note, on the bar: starts a note on the review itself, its box first
  /// in the list's Threads, focused, the list showing on Threads, or at
  /// Conversation's top on a PR's review, Conversation showing (review.md,
  /// *Note*); or puts it away while it's written.
  void _noteOnItself() {
    if (_composing && _newOnItself) return _closeComposer();
    if (ref.read(agentPageProvider(widget.page))?.dropped ?? false) return;
    // A pull request's conversation takes one before its files are in.
    if (!ref.read(reviewScopedProvider(widget.page)).hasValue && !_ofPull) {
      return;
    }
    final panel = ref.read(sidePanelProvider.notifier);
    if (widget.shows is! PageList) panel.focusOnPage(const PageList());
    // Its box is the review's card in place of the one open (A213), with what
    // you'd begun on the review itself (A704).
    final box = boxForNote(
      ref.read,
      NotesOn.page(widget.page),
      id: reviewItselfPath,
      here: (note) => switch (note.on) {
        {'itself': true} => true,
        _ => false,
      },
      takesIn: (_) => false,
    );
    ref.read(reviewCardProvider(widget.page).notifier).open(ReviewNoteBox(box));
    _showItselfThreads();
  }

  /// Puts the new note's box away, its words kept where it's on, on their row
  /// (A704): the review's card closes (A213).
  void _closeComposer() {
    _boxHistory.clear();
    if (_card case final ReviewNoteBox box) {
      ref.read(reviewCardProvider(widget.page).notifier).close(box);
    }
  }

  void _composerGone() {
    if (mounted && !_composing) {
      setState(() {
        _new = null;
        _newBox = null;
        _newOnItself = false;
      });
    }
  }

  bool _canSend() =>
      _composing &&
      (_newOnItself && _ofPull ||
          (_new != null || _newOnItself) &&
              ref.read(reviewScopedProvider(widget.page)).hasValue);

  /// What a new note's card's buttons say (review.md, *Round 6*'s *A
  /// note's card*).
  static const cancelLabel = 'Cancel';
  static const singleLabel = 'Add single comment';

  /// The text of the new note's lines on the new side ([_takenText]); none on
  /// removed lines. What its suggestion puts in, and what Preview draws a
  /// suggestion against.
  String? _newLinesText(WidgetRef ref, Review review) =>
      _newOn?.lines.side == CodeSide.head ? _takenText(ref, review) : null;

  /// The text of the new note's lines, on either side, as you read them
  /// ([NoteOn.text]), wherever a commit since moved them; for one that noted
  /// none of it, as they read where it's written: at the review's own end, or
  /// at History's commit, its parent for removed lines, once that came
  /// ([historyFileProvider]). None on the review itself, or before it came.
  /// What Copy in its sheet puts on the clipboard (A657).
  String? _takenText(WidgetRef ref, Review review) {
    final on = _newOn;
    if (on == null) return null;
    if (on.text case final text?) return text;
    final NoteOn(:lines, :at) = on;
    if (at == null || at == endOfLines(lines, review)) {
      // None for a line of History's that a later commit put back, whose file
      // the review no longer changes.
      final text = reviewTextOf(review, lines);
      if (text != null || at == null) return text;
    }
    final head = lines.side == CodeSide.head;
    final page = widget.page;
    final commit =
        review.commits
            .where((commit) => _newLinesAt(commit) != null)
            .firstOrNull
            ?.key ??
        at;
    // By its path at the commit, whatever a rename moved it from.
    final path = head
        ? lines.file
        : ref
              .watch(reviewCommitDiffProvider((page, commit, null)))
              .value
              ?.files
              .where((file) => pathAt(file, lines.side) == lines.file)
              .firstOrNull
              ?.path;
    final read = path == null
        ? null
        : ref.watch(historyFileProvider((page, commit, path))).value;
    return read == null
        ? null
        : fileTextOf(read.file, lines, head ? read.head : read.base);
  }

  /// Sends [words], the new note's, with the [images] they carry, on the
  /// lines it takes at the commit it was written on, as the server keeps
  /// them, or on the review itself, with no lines and no commit (S206); its
  /// thread opens inline once it went, one on the review itself under its
  /// row in Threads, and on the phone the sheet goes with one on lines, as
  /// a page's does, and shows one on the review itself.
  Future<void> _sendVia(
    NewNoteVia via,
    String words,
    List<YourImage> images,
    List<MessageChip> chips,
  ) async {
    final box = _card;
    if (box is! ReviewNoteBox) return;
    final comments = via == NewNoteVia.comment || via == NewNoteVia.single;
    // GitHub takes a comment's words alone (S516): what you attached comes
    // back to the box with them.
    if (comments && images.isNotEmpty) {
      throw const Refused(wordsAloneOnGitHub);
    }
    // A comment goes on the lines GitHub shows of those you selected, whole
    // where a suggestion needs them all, a note on all of them, and your ask
    // for a draft with it (A723).
    final (:lines, :at, :onItself) = (
      lines: !comments
          ? box.lines
          : _commentOn(
                  ref.read(reviewShownProvider(widget.page)).value,
                  ref.read,
                ) ??
                box.lines,
      at: box.at,
      onItself: box.onItself,
    );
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
    final kept = trimmedWithChips(words, chips);
    // What it opens once sent, whichever pane shows the review then.
    final page = widget.page;
    final container = ProviderScope.containerOf(context, listen: false);
    final cards = ref.read(reviewCardProvider(page).notifier);
    final phone = _phone;
    // On its way until the server takes it or refuses it, an answer lost
    // on the way sent again under its id (A338); Add single comment by your
    // next press alone (A517).
    final previews = ref.read(boxPreviewsProvider.notifier);
    // As its button says (S516); a note on the review itself is a note
    // alone.
    final to = ToNewNote(
      page,
      version: 0,
      path: path,
      text: '',
      address: address,
      quoted: via == NewNoteVia.note ? box.on?.words : null,
      via: onItself ? NewNoteVia.note : via,
    );
    final going = ref.read(goingProvider.notifier);
    final posts = ref.read(postsOnceProvider);
    // The lines its suggestion was put in on go with its words, for its box to
    // have them again where those come back, after a restart too (A723).
    final beside = ref.read(boxBesideProvider.notifier).extraOf(box.box);
    Future<PageEntry> send({String? sendId, bool wentBefore = false}) =>
        going.send(
          newNoteGoing(page, box),
          to,
          from: box.box,
          beside: beside,
          // Add single comment ends once the server answered alone: its draft
          // comes before GitHub takes the post, which GitHub may still refuse
          // (S516).
          landed: (sendId, {made}) => !to.goesByItself && made == null
              ? pageEntryAnswered
              : pageEntrySent(page, sendId, made: made),
          words: kept.text,
          images: images,
          chips: kept.chips,
          sendId: sendId,
          wentBefore: wentBefore,
        );
    final entry = await sendsBeside(
      ref,
      box.box,
      picks: const [suggestedOn],
      () => posts.send(box.box, to, kept.text, send),
    );
    // Only your hand opens a card: a note whose Send ends after you closed
    // its box, closed the review or picked another card stands folded
    // (A213; review.md, *The thread you're in holds still*). Its box still
    // open, its thread opens in its place, and holds as it did.
    previews.done(box.box);
    if (container.read(reviewCardProvider(page)) != box) return;
    final note = entry.note;
    if (note == null) {
      cards.close(box);
      if (phone && mounted) _putThreadAway();
      return;
    }
    // As a card stands only on a note the review holds, its thread opens
    // once the review's notes bring it, the box holding till then.
    bool stands() => container.read(reviewCardProvider(page)) == box;
    await _noteCame(container, page, note, stands);
    if (container.read(reviewCardProvider(page)) != box) return;
    if (container.read(sidePanelProvider).reviewPageShown == page) {
      container
          .read(sidePanelProvider.notifier)
          .focusOnPage(PageNoteShows(note));
    } else {
      cards.open(ReviewThreadCard(note));
    }
  }

  /// The box at the Conversation's foot sent [note] on the review itself
  /// (A784): its thread opens once the review's notes bring it, at the
  /// Conversation's top, or in the phone's sheet, as + Note's does, while the
  /// Conversation still shows.
  Future<void> _showNoted(String note) async {
    bool stands() => mounted && _shown is ReviewConversationShows;
    await _noteCame(
      ProviderScope.containerOf(context, listen: false),
      widget.page,
      note,
      stands,
    );
    if (stands()) {
      ref.read(sidePanelProvider.notifier).focusOnPage(PageNoteShows(note));
    }
  }

  /// Comes once review [page]'s notes, as read, hold [note], or once what waits
  /// for it no longer [stands], as its box, the card open.
  static Future<void> _noteCame(
    ProviderContainer container,
    PageId page,
    String note,
    bool Function() stands,
  ) {
    final came = Completer<void>();
    final heard = <ProviderSubscription<Object?>>[];
    void check() {
      final holds =
          container
              .read(pageViewProvider(page))
              .value
              ?.notes
              .any((each) => each.id == note) ??
          false;
      if (came.isCompleted || !holds && stands()) return;
      for (final each in heard) {
        each.close();
      }
      came.complete();
    }

    heard
      ..add(container.listen(pageViewProvider(page), (_, _) => check()))
      ..add(container.listen(reviewCardProvider(page), (_, _) => check()));
    check();
    return came.future;
  }

  /// Takes the code to the row [key] names, a third down, through the one
  /// path to a row ([goToCodeRow]; A164), which finds it by [key] again as
  /// the rows stand anew: its rows measured, whatever else moves, and the
  /// view landing on it where the code's rows lay it out, from further than
  /// [Motion.landingGlide] a jump to that far short of it, then a glide the
  /// rest of the way (motion.md, *The review*: landing far down the page
  /// jumps, then glides over the last 120 px); at once under reduced
  /// motion; once the code's view is there.
  void _goToRow(
    CodeRowKey key, {
    double? Function(int index)? under,
    double? Function(int index)? lands,
  }) {
    // The phone's cursor marks the line gone to last alone ([_standOn]).
    if (_phone) cursor.clear();
    unawaited(_landOn(key, under: under, lands: lands));
  }

  /// [_goToRow]'s landing, a third down; with [under], its row's leading
  /// edge as far down the view as [under] says for it, by its index, as ↑
  /// and ↓ land a change under the bar ([_underTheBar]), however near the
  /// file's end it stands, in the room past it ([CodeRoomPast]); with [lands],
  /// as far down as that says on each frame of the way ([goToCodeRow]). It lets
  /// go of the row the view held ([_held]).
  Future<void> _landOn(
    CodeRowKey key, {
    double? Function(int index)? under,
    double? Function(int index)? lands,
  }) async {
    if (!mounted) return;
    if (!_scroll.hasClients) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted && _scroll.hasClients) {
          unawaited(_landOn(key, under: under, lands: lands));
        }
      });
      return;
    }
    final index = key.indexIn(_layout);
    if (index == null) return;
    _held?.release();
    _held = null;
    final down = under?.call(index);
    await _stands.go(
      key,
      alignment: down == null ? 1 / 3 : 0,
      offset: down ?? 0,
      lands: lands,
      glide: Motion.of(context).medium,
    );
  }

  /// How far down the code's view the row at [index] stands under the bar:
  /// past the code's top room, under the scopes the code will keep over it
  /// standing there as its top line ([codeScopesKept]), so that none of
  /// them covers it; for a row that isn't a line, past the top room alone.
  double _underTheBar(int index) {
    final top = _layout.metrics.top;
    final row = _layout.rows[index];
    if (row is! CodeLine) return top;
    final side = sideOf(row.line);
    final number = numberAt(row.line, side);
    if (number == null) return top;
    final down = _layout.offsetOf(index) - top;
    final kept = codeScopesKept(
      _symbolsOf(row.file, side),
      number,
      _textOf(row.file, side),
      most: codeScopesMost(down),
    ).length;
    // No more of them than the code will have scrolled lines down under
    // them.
    for (var scopes = kept; scopes > 0; scopes--) {
      final over = scopes * codeLineHeight;
      if (scopes <= codeScopesMost(down - over)) return top + over;
    }
    return top;
  }

  /// ↑ and ↓ for the file in view, where the cursor stands, else the
  /// first of [sections] ([_stepsOf]); [marked], the changes reviewed.
  Widget _stepsIn(List<ReviewSection> sections, Set<String> marked) =>
      ValueListenableBuilder(
        valueListenable: cursor.where,
        builder: (context, where, _) {
          final path = (where?.file ?? sections.firstOrNull?.file)?.path;
          final section = sections
              .where((section) => section.file.path == path)
              .firstOrNull;
          return section == null
              ? const SizedBox.shrink()
              : _stepsOf(section, sections, marked);
        },
      );

  /// ↑ and ↓ in the path bar (review.md, *Round 6*'s *Between changes*;
  /// page 93, rule 11): the change before and after the one you stand on
  /// among every change [section] shows of its file, reviewed ones too,
  /// faded at its first and its last; with none of its file to stand on,
  /// ↓ goes to its first. Each lands its change under the bar ([_stepTo]).
  /// The pill's ‹ › and j, k keep to the changes left ([stepIn]).
  Widget _stepsOf(
    ReviewSection section,
    List<ReviewSection> sections,
    Set<String> marked,
  ) {
    final changes = section.changes;
    if (changes.isEmpty) return const SizedBox.shrink();
    final place = ref.read(reviewPlaceProvider(widget.page));
    int indexOf(String? id) => changes.indexWhere((change) => change.id == id);
    // The change you stand on, a reviewed one too, else the one in front
    // of you, while either is the file's.
    var at = indexOf(place.at);
    if (at < 0) at = indexOf(standingIn(sections, marked, place.at).at?.id);
    // Past those that share its box, which you stand on with it.
    final its = at < 0 ? const <String>{} : _sharedWith(changes[at].id);
    final up = changes
        .take(math.max(0, at))
        .where((change) => !its.contains(change.id))
        .lastOrNull;
    final down = changes
        .skip(at + 1)
        .where((change) => !its.contains(change.id))
        .firstOrNull;
    void stepTo(ReviewChange change) =>
        _stepTo(section.file, change, reviewed: marked.contains(change.id));
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        IconButtonGhost(
          glyph: Glyphs.arrowUp,
          label: 'Previous change',
          tip: previousChangeTip,
          onPressed: up == null ? null : () => stepTo(up),
        ),
        IconButtonGhost(
          glyph: Glyphs.arrowDown,
          label: 'Next change',
          tip: nextChangeTip,
          onPressed: down == null ? null : () => stepTo(down),
        ),
      ],
    );
  }

  /// Puts you on [change] of [file], reviewed or not, as a click on it
  /// does, the code landing its first row under the bar ([_underTheBar]).
  /// The ring on its box says that you're on it, or the cursor, on its first
  /// line that shows, for a reviewed one, which takes no ring.
  void _stepTo(ReviewFile file, ReviewChange change, {required bool reviewed}) {
    ref.read(reviewPlaceProvider(widget.page).notifier).stand(change.id);
    _goToRow(CodeChangeRow(file.path, change.id), under: _underTheBar);
    if (!reviewed) return;
    final line = _layout.rows
        .whereType<CodeLine>()
        .where((row) => row.change?.id == change.id && CodeCursor.readable(row))
        .firstOrNull;
    if (line == null) return;
    _codeFocus.requestFocus();
    cursor.put((row: line.id, offset: 0));
  }

  /// What scrolls the phone's code sideways while its lines don't wrap.
  ScrollController _phoneAcross = ScrollController();

  /// Marks the change in front of you and goes to the next one left: in
  /// what the code shows, then the next file's, as the pill's button and
  /// Space do (page 4, rules 5 and 6).
  void _markAndGo(Review review, List<ReviewSection> sections) {
    final place = ref.read(reviewPlaceProvider(widget.page));
    final front = standingIn(sections, review.state.marked, place.at).at;
    if (front == null) return;
    final all = [for (final section in sections) ...section.changes];
    final its = _sharedWith(front.id);
    _mark([...its], true);
    // With the same change's every place (S201).
    final marked = {
      ...review.state.marked,
      for (final change in all)
        if (its.contains(change.id)) ...review.sameAs(change),
    };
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

  /// Your marks here ([PageActions]), each what moves the review's progress
  /// next (A135's ruling).
  PageActions _yours() {
    _yourMarks++;
    return ref.read(pageActionsProvider);
  }

  void _mark(List<String> changes, bool marked) =>
      _yours().mark(widget.page, changes, marked: marked);

  /// The marks of what the code's head shows and of the list's rows, whole,
  /// or taken back: a file's, by its path; a commit's, by its key; and those
  /// of the changes it names, a unit's or a folder's.
  void _markFile(String path, bool marked) =>
      _yours().markFile(widget.page, path, marked: marked);

  void _markCommit(String commit, bool marked) =>
      _yours().markCommit(widget.page, commit, marked: marked);

  /// How many times you marked the review's changes, or took a mark back,
  /// here: what moves its progress next is yours (A135's ruling).
  var _yourMarks = 0;

  /// How many of them its code had heard of as its marks last changed
  /// ([_marksCame]).
  var _marksHeard = 0;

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

  /// Opens [row], a fold, all of its lines growing open from it (motion.md,
  /// *The review*), read at its end first; or an accepted change, its
  /// divider or the line of its check, showing its diff again. One being
  /// read, or open at this head, stays as it is.
  Future<void> _open(CodeRow row) async {
    if (_diffOn(row) case final change?) return _showDiffs([change], true);
    switch (row) {
      case CodeFold():
        return _openFold(row, CodeFoldOpen.all);
      case CodeFoldedFile(:final file):
        return _openFolded(file);
      default:
    }
  }

  /// The accepted change whose diff [row] shows again, its divider or the
  /// line of its check; null for any other row.
  static ReviewChange? _diffOn(CodeRow row) => switch (row) {
    CodeReviewed(:final change) ||
    CodeLine(first: true, accepted: true, :final ReviewChange change) ||
    CodeBlock(
      first: true,
      accepted: true,
      :final ReviewChange change,
    ) => change,
    _ => null,
  };

  /// Opens folded [file] (S160, S202), growing its lines open from its
  /// divider: its one change's lines read from the server first, the
  /// review having none of them, and by its grammar, the review's one read
  /// of them ([reviewFoldedProvider]), which Tests may have made as a
  /// test's lines opened over them (A388). One being read stays as it is,
  /// and one read before opens at once.
  Future<void> _openFolded(ReviewFile file) async {
    final key = foldedKeyOf(file);
    final id = file.changes.firstOrNull?.id;
    if (id == null || _foldedReading.contains(id)) return;
    final read = _reads.begin((lines: key, path: file.path));
    if (!_folded.containsKey(id)) {
      // Taken before the server answers: the pane may be gone by then.
      final backend = ref.read(backendProvider);
      final folded = ref.read(reviewFoldedProvider(widget.page).notifier);
      final held = folded.of(file);
      if (held == null) setState(() => _foldedReading.add(id));
      try {
        // None when its folder moved as it was read, its new head coming.
        final opened = held ?? await folded.read(file);
        if (!mounted || opened == null) return;
        // Its lines' commits after them, painted on the lines that stand
        // (S517): a blame that fails leaves them as they are.
        unawaited(_foldedCommits(backend, id, opened));
        final review = ref.read(reviewScopedProvider(widget.page)).value;
        // What a new head changed as it was read no longer stands.
        if (review == null || !foldedIdsOf(review).contains(id)) return;
        _folded[id] = opened;
        _rowsVersion++;
      } catch (error, stack) {
        if (mounted && read.lands) _onceShown = null;
        reportError(error, stack, "while opening a review's folded file");
        return;
      } finally {
        if (mounted && held == null) {
          setState(() => _foldedReading.remove(id));
        }
      }
    }
    if (!mounted || _unfolded.contains(key) || !read.lands) return;
    setState(() {
      _unfolded.add(key);
      _growingFrom = {key: codeFoldShut};
      _rowsVersion++;
    });
    unawaited(_foldIn.forward(from: 0));
  }

  /// The commits that wrote folded file [opened]'s lines, its one change
  /// [id]'s, read once its lines came bare as its fold opened, or its
  /// folder's ends moved (S517; [_foldedMoved]), kept beside them while the
  /// code holds those lines at those ends ([_writtenOf]). Only the newest
  /// read lands, while its file is still at the ends it was asked at (SPEC
  /// §12.5); one that fails, or comes for other lines, leaves them as they
  /// are, and says nothing.
  Future<void> _foldedCommits(
    Backend backend,
    String id,
    ReviewFile opened,
  ) async {
    final ends = ref
        .read(reviewScopedProvider(widget.page))
        .value
        ?.endsOf(opened.path);
    if (ends == null) return;
    final read = _reads.begin((commitsOf: id, path: opened.path));
    _foldedWriters[id] = (read: opened, ends: ends, writers: null);
    final ReviewCommitsRead? commits;
    try {
      commits = await backend.reviewChangeCommits(widget.page, opened.path);
    } on Object {
      return;
    }
    if (!mounted || !read.lands || commits == null) return;
    if ((base: commits.base, head: commits.head) != ends) return;
    final writers = Review.writersOf(opened.changes, commits);
    if (writers == null) return;
    setState(
      () => _foldedWriters[id] = (read: opened, ends: ends, writers: writers),
    );
  }

  /// Why the lines of the file at [path] of [review] couldn't be read,
  /// which the first of its rows says while they're on their way (S224;
  /// page 72's #code-d), Again reading them again; none while they're read.
  ViewFailed? _comingFailedOf(Review? review, String path) =>
      switch (review?.linesFailed[path]) {
        final error? => ViewFailed.of(
          "Couldn't read its code",
          error,
          again: () => ref
              .read(backendProvider)
              .showReviewFile(widget.page, path, again: true),
        ),
        null => null,
      };

  /// What waits for the lines of a file on their way, by its path, until
  /// they stand ([_linesCame]).
  final _linesWaited = <String, Completer<void>>{};

  /// Ends once the lines of the file at [path] are here.
  Future<void> _linesInOf(String path) {
    final review = ref.read(reviewScopedProvider(widget.page)).value;
    if (!(review?.fileAt(path)?.linesComing ?? false)) return Future.value();
    return (_linesWaited[path] ??= Completer()).future;
  }

  /// Whether [file]'s rows are on their way: its lines, or a Markdown one's page,
  /// which its texts are read into once they come (A705).
  bool _rowsCome(ReviewFile file) =>
      !file.linesIn ||
      switch (_pageOf(file)) {
        (page: null) => true,
        _ => false,
      };

  /// Times each file of [sections] whose rows are on their way ([_rowsCome]) to
  /// their still bars showing, as [onItsWayAfter] does; and as the rows of each
  /// come, they fade in where its bars stood (S224; review.md, *Round 5*'s
  /// *Loading*; page 72's #code-d, rule 7; motion.md). Lines that come
  /// sooner show at once.
  void _linesCame(List<ReviewSection> sections) {
    for (final ReviewSection(:file) in sections) {
      final path = file.path;
      if (file.folded) continue;
      if (file.linesIn) _linesWaited.remove(path)?.complete();
      if (_rowsCome(file)) {
        _readingTimers.putIfAbsent(
          path,
          () => Timer(onItsWayAfter, () {
            if (mounted) _shownOf(path).value = true;
          }),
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
      if (_readingShown[path] case final shown? when shown.value) {
        // Its rows go as its lines stand where they stood: told among
        // the code's own, as the pane builds.
        shown.value = false;
        final rising = _linesRises[path] ??= () {
          final rise = AnimationController(
            vsync: this,
            duration: Motion.of(context).long,
          );
          return (rise: rise, curved: Motion.curved(rise));
        }();
        rising.rise.forward(from: 0);
      }
    }
  }

  /// Whether the still bars of the file at [path] show, its lines on their
  /// way, as [_linesCame] times them.
  ValueNotifier<bool> _shownOf(String path) =>
      _readingShown[path] ??= ValueNotifier(false);

  /// How the lines of the file at [path] fade in where its still bars
  /// stood, as they came after those showed; null for lines that stand.
  Animation<double>? _riseOf(String path) => switch (_linesRises[path]) {
    final rising? when !rising.rise.isCompleted => rising.curved,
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

  /// The lens the code's place stood for last, whether it waited, and how
  /// many places it has had ([_lensPlaceOf]).
  ReviewShows? _placed;
  var _placedWaits = false;
  var _lensPlaces = 0;

  /// What the code's place is known by as a pick changes what it shows
  /// ([shows]): a new place for each pick, which cross-fades in as the last
  /// goes (motion.md, *Side panel*), but for a lens on its way, [lensWait],
  /// picked while the last still was, which keeps the place, and with it
  /// the face standing there, with no new 500 ms (loading.md, *A view with
  /// nothing yet*; loading/p4 A).
  int _lensPlaceOf(ReviewShows? shows, ViewWait? lensWait) {
    if (shows != _placed) {
      if (!_placedWaits || lensWait == null) _lensPlaces++;
      _placed = shows;
    }
    _placedWaits = lensWait != null;
    return _lensPlaces;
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
    final file = ref
        .read(reviewScopedProvider(widget.page))
        .value
        ?.fileAt(path);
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

  /// How far the fold [key] names stands open at its file's [head]: as it
  /// was opened at that head, else shut.
  CodeFoldOpened _openAt(String key, String? head) => switch (_foldsOpen[key]) {
    (:final open, head: final at, path: _) when at == head => open,
    _ => codeFoldShut,
  };

  /// Opens [fold]'s lines as [how] says (review.md, *Round 5*'s *The code*):
  /// [codeFoldStep] more toward the change over it or under it, or all of
  /// them, growing open in its place (motion.md, *The review*). Its lines
  /// from its file's text, once the review holds it (S172), coloured as its
  /// changes' are, from its file's ([CodeLanguage]); else once they're
  /// read, the fold saying it reads them, and why it couldn't, which reads
  /// them again. A click while they're read waits for them with the first.
  Future<void> _openFold(CodeFold fold, CodeFoldOpen how) async {
    final key = fold.key;
    final path = fold.file.path;
    final review = ref.read(reviewScopedProvider(widget.page)).value;
    final head = review?.endsOf(path).head;
    if (review == null || head == null || _reading.contains(key)) return;
    // The lines it opens of what's still folded of it.
    final opening = codeFoldOpening(fold, codeFoldShut, how);
    if (opening == null) return;
    final (:first, :last, open: _) = opening;
    if (review.linesAt(fold.file, fold.side) == null &&
        !_readHolds(path, fold.side, head, first, last)) {
      final read = await _readFor(
        key,
        path,
        fold.side,
        first,
        last,
        failedAs: "Couldn't read ${countLabel(fold.lines, 'line')}",
        again: () => unawaited(_openFold(fold, how)),
      );
      if (read == false) _onceShown = null;
      if (read != true) return;
    }
    final now = ref.read(reviewScopedProvider(widget.page)).value;
    final at = now?.endsOf(path).head;
    if (at == null) return;
    final was = _openAt(key, at);
    final open = codeFoldOpening(fold, was, how)!.open;
    setState(() {
      _failed.remove(key);
      // A file folding back from whole stands with its changes alone.
      if (_wholeLeaving case final leaving?) _whole.remove(leaving);
      _wholeLeaving = null;
      // What was opened at an older head of its file no longer stands.
      _foldsOpen.removeWhere(
        (_, value) => value.head != now?.endsOf(value.path).head,
      );
      _foldsOpen[key] = (open: open, head: at, path: path);
      _growingFrom = {key: was};
      _rowsVersion++;
    });
    unawaited(_foldIn.forward(from: 0));
  }

  /// Reads lines [first] to [last] of the file at [path], at [side], for
  /// the fold [key] names, as the review doesn't hold its text (S117), with
  /// their tokens as its language's server read them: the fold says it
  /// reads them meanwhile, and once they couldn't be read, why, in
  /// [failedAs]'s words, Again reading them again with [again]. A read
  /// that comes short of [last] tells where the file ends. Whether they're
  /// held once it ends; none for a read the view moved on from.
  Future<bool?> _readFor(
    String key,
    String path,
    CodeSide side,
    int first,
    int last, {
    required String failedAs,
    required VoidCallback again,
  }) async {
    final reading = _readingBy[key] = _reads.begin((lines: key, path: path));
    // Taken before the server answers: the pane may be gone by then.
    final lines = ref.read(reviewLinesHeldProvider(widget.page).notifier);
    setState(() {
      _failed.remove(key);
      _reading.add(key);
      _rowsVersion++;
    });
    try {
      // What it holds already at the head now, as Tests' lines around a
      // test (A388), it reads no more; and the view changed meanwhile, the
      // fold stays as it was.
      final held = await lines.read(
        path,
        side,
        first,
        last,
        atHead: ref
            .read(reviewScopedProvider(widget.page))
            .value
            ?.endsOf(path)
            .head,
        lands: () => mounted && reading.lands,
      );
      if (!mounted || !reading.lands || held == null) return null;
      return true;
    } catch (error) {
      if (!mounted || !reading.lands) return null;
      setState(() {
        _failed[key] = ViewFailed.of(failedAs, error, again: again);
        _rowsVersion++;
      });
      return false;
    } finally {
      // A read begun after it for the same fold, as Whole file's over
      // its 20 more, goes on saying it reads them.
      if (mounted && identical(_readingBy[key], reading)) {
        _readingBy.remove(key);
        setState(() {
          _reading.remove(key);
          _rowsVersion++;
        });
      }
    }
  }

  /// Reads what the file at [path] needs to show whole that the review
  /// doesn't hold, its text not come (S117; review.md, *Round 5*'s
  /// *Changes or Whole file*): each fold's lines over its changes and
  /// between them, as the view shows them, and those under its last change
  /// to its end, which the read tells; each fold saying it reads them, or
  /// why it couldn't, and its end why those under its last change couldn't
  /// be read, Again reading what's still missing. A fold whose 20 more are
  /// on their way reads all of its lines instead.
  Future<void> _readWhole(String path) async {
    final review = ref.read(reviewScopedProvider(widget.page)).value;
    final head = review?.endsOf(path).head;
    // Its changes as the view shows them, as a lens shows its own alone,
    // its folds between those.
    final section = _sectionsOf(
      review,
      _shown,
    ).where((section) => section.file.path == path).firstOrNull;
    final file = section?.file;
    if (review == null || file == null || head == null) return;
    final side = foldSideOf(file);
    if (review.linesAt(file, side) != null) return;
    void again() => unawaited(_readWhole(path));
    final reads = <Future<bool?>>[];
    ReviewChange? before;
    for (final change in section!.changes) {
      if (codeFoldOf(file, side, before, change) case final fold?
          when !_readHolds(path, side, head, fold.from, fold.to)) {
        reads.add(
          _readFor(
            fold.key,
            path,
            side,
            fold.from,
            fold.to,
            failedAs: "Couldn't read ${countLabel(fold.lines, 'line')}",
            again: again,
          ),
        );
      }
      before = change;
    }
    final held = ref.read(reviewLinesHeldProvider(widget.page))[(path, side)];
    final end = held != null && held.head == head ? held.end : null;
    if (before != null && end == null) {
      final key = codeFoldKeyOf(file, side, before);
      if (afterAt(before, side) case final from? when !_reading.contains(key)) {
        // To its end, where the read comes short.
        reads.add(
          _readFor(
            key,
            path,
            side,
            from,
            from + _toItsEnd,
            failedAs: "Couldn't read its code",
            again: again,
          ),
        );
      }
    }
    await Future.wait(reads);
  }

  /// How many lines past the first under a file's last change Whole file
  /// asks for, to read them to its end, where the server cuts the range.
  static const _toItsEnd = 1 << 24;

  /// [review]'s code, as its language's server read it (S410), each file's
  /// lines read for a fold taking the tokens read with them where the
  /// whole file's haven't come (S117): the whole file's stand where they
  /// have. None of either while its packages wait for your word (S961).
  Map<String, ReviewFileCode> _codeWithReads(Review review) {
    final held = ref.read(reviewLinesHeldProvider(widget.page));
    if (held.isEmpty || _waits) return review.code;
    final code = {...review.code};
    for (final MapEntry(key: (path, side), :value) in held.entries) {
      if (value.tokens.isEmpty || value.head != review.endsOf(path).head) {
        continue;
      }
      code[path] = (code[path] ?? const ReviewFileCode()).withRead(
        side,
        value.tokens,
      );
    }
    return code;
  }

  /// Whether the lines read for a fold of the file at [path], at [side],
  /// hold its lines [first] to [last] at its [head].
  bool _readHolds(
    String path,
    CodeSide side,
    String head,
    int first,
    int last,
  ) => ref
      .read(reviewLinesHeldProvider(widget.page).notifier)
      .holds(path, side, head, first, last);

  /// Shows the file at [path] whole, [whole], or its changes alone (round
  /// 5's `.cv-seg`; review.md, *Round 5*'s *The code*): whole, each of its
  /// folds opens all of its lines, growing open in their places; its
  /// changes alone, they fold back to as far as each stood open, all of
  /// them on the folds' one clock (motion.md). Kept as long as the review
  /// stands open in the pane, as its folds are.
  ///
  /// It keeps your place (review.md, *Round 6*'s *Between changes*; page
  /// 93, rule 12): the line under the bar stays where it was as the folds
  /// open around it, or fold back over it ([_holdUnderTheBar]).
  void _showWhole(String path, bool whole) {
    if (_whole.contains(path) == whole && _wholeLeaving != path) return;
    final review = ref.read(reviewScopedProvider(widget.page)).value;
    final head = review?.endsOf(path).head;
    // How far each of its folds stands open as it shows its changes alone.
    final folds = {
      for (final fold in _foldsOf(path)) fold: _openAt(fold, head),
    };
    // Where the line under the bar stands, as the rows stand before they
    // move.
    final hold = _underTheBarNow();
    setState(() {
      _growingFrom = folds;
      _rowsVersion++;
      if (whole) {
        _wholeLeaving = null;
        _whole.add(path);
      } else {
        _wholeLeaving = path;
      }
    });
    final moved = Completer<void>();
    (whole ? _foldIn.forward(from: 0) : _foldIn.reverse(from: 1))
        .whenCompleteOrCancel(moved.complete);
    final read = whole ? _readWhole(path) : Future<void>.value();
    _holdUnderTheBar(
      hold,
      until: Future.wait([moved.future, read, _linesInOf(path)]),
    );
  }

  /// The row the code's view holds where it stood as Whole file opens or
  /// folds back (A360), until its folds have moved and its lines have come,
  /// or as a change's diff folds away (A416), until it has
  /// ([holdCodeRow]); none at rest.
  CodeRowHold? _held;

  /// The row under the bar, the code's top line under the scopes kept over
  /// it ([CodeCursor.keptOver]), and how far down the code's view its
  /// leading edge stands now: as [codeRowKeyOf] finds it again, a line by
  /// its number, which a fold opening over it or folding back takes in its
  /// place; a fold by its first line, which stands in its place as it
  /// opens, so that a view at the file's top stays there; a row of a
  /// change whose lines are on their way by its place among its change's,
  /// as they come; any other row by its own. Where it stands is the one
  /// reading of a row's place in the view ([CodeLayout.inView]; A367), the
  /// room above the code's first row counted, as at a file's top. None with
  /// no code.
  ({CodeRowKey key, double at})? _underTheBarNow() {
    if (!_scroll.hasClients) return null;
    final pixels = _scroll.position.pixels;
    final index = _layout.rowInView(
      _layout.metrics.top + cursor.keptOver,
      pixels,
    );
    if (index == null) return null;
    return (
      key: _layout.keyOf(_layout.rows, index),
      at: _layout.inView(index, pixels),
    );
  }

  /// Holds [under], the row under the bar or another, where it stands in the
  /// code's view until [until] ends ([holdCodeRow]), in place of what it
  /// held.
  void _holdUnderTheBar(
    ({CodeRowKey key, double at})? under, {
    required Future<void> until,
  }) {
    _held?.release();
    _held = under == null || !_scroll.hasClients
        ? null
        : holdCodeRow(_layout, _scroll, under.key, at: under.at, until: until);
  }

  /// The row over the first in sight of [changes] whose removed lines you
  /// open back, as [_underTheBarNow] tells one: what stays as they open in
  /// their place, in view, since what answers your press shows; at the
  /// code's first row, the change itself, which opens from there. None with
  /// none in sight.
  ({CodeRowKey key, double at})? _overDiffs(Set<String> changes) {
    if (!_scroll.hasClients) return null;
    final position = _scroll.position;
    final rows = _layout.rows;
    final first = _layout.rowInView(
      _layout.metrics.top + cursor.keptOver,
      position.pixels,
    );
    for (var at = first ?? rows.length; at < rows.length; at++) {
      if (_layout.inView(at, position.pixels) >= position.viewportDimension) {
        return null;
      }
      final change = switch (rows[at]) {
        CodeLine(first: true, :final change?) ||
        CodeBlock(first: true, :final change?) ||
        CodeReviewed(:final change) => change.id,
        _ => null,
      };
      if (change == null || !changes.contains(change)) continue;
      final over = math.max(0, at - 1);
      return (
        key: at == 0
            ? CodeChangeRow(rows[at].file.path, change)
            : _layout.keyOf(rows, over),
        at: _layout.inView(over, position.pixels),
      );
    }
    return null;
  }

  /// Holds [over], the row over the [diffs] you opened back ([_overDiffs]),
  /// until they stand open. In any other case what you read stays, whatever
  /// opens or folds around it, a diff you fold away under your pointer among
  /// them (A416; A575). Not while the view goes elsewhere, as Space's to the
  /// next change.
  void _holdAsDiffsOpen(
    ({CodeRowKey key, double at})? over,
    Iterable<CodeMotion> diffs,
  ) {
    if (over == null ||
        diffs.isEmpty ||
        !_scroll.hasClients ||
        _scroll.position.isScrollingNotifier.value) {
      return;
    }
    // A landing holds the row it lands on, for its last frame.
    if (_layout.held != null && !(_held?.held ?? false) && !_stands.holds) {
      return;
    }
    _holdUnderTheBar(
      over,
      until: Future.wait([for (final diff in diffs) diff.rested]),
    );
  }

  /// The file shown whole whose folds fold back as it shows its changes
  /// alone again, none once they have ([_showWhole]).
  String? _wholeLeaving;

  /// The keys of the folds of the file at [path], as the view's sections
  /// place them, open or not.
  Iterable<String> _foldsOf(String path) sync* {
    final review = ref.read(reviewScopedProvider(widget.page)).value;
    final section = _sectionsOf(
      review,
      _shown,
    ).where((section) => section.file.path == path).firstOrNull;
    if (section == null) return;
    final file = section.file;
    final side = foldSideOf(file);
    ReviewChange? before;
    for (final change in section.changes) {
      yield codeFoldKeyOf(file, side, before);
      before = change;
    }
    if (before != null) yield codeFoldKeyOf(file, side, before);
  }

  /// Once a file shown whole has folded back to its changes, it shows them
  /// alone ([_showWhole]).
  void _wholeFolded(AnimationStatus status) {
    final path = _wholeLeaving;
    if (status != AnimationStatus.dismissed || path == null || !mounted) {
      return;
    }
    setState(() {
      _whole.remove(path);
      _wholeLeaving = null;
      _rowsVersion++;
    });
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
    final (was, now) = (_marksIn(before), _marksIn(after));
    final added = now.difference(was);
    final taken = was.difference(now);
    if (added.isEmpty && taken.isEmpty) return;
    final motion = Motion.of(context);
    final yours = _yourMarks != _marksHeard;
    _marksHeard = _yourMarks;
    final over = yours ? _overDiffs(taken) : null;
    final opening = <CodeMotion>[];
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
          opening.add(_foldDiff(change, to: 0, duration: motion.medium));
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
    _holdAsDiffsOpen(over, opening);
  }

  /// Shows the diffs of [changes], accepted ones, again, or folds them away,
  /// as [shows] says: their removed lines opening in place, or folding away,
  /// as their added lines leave the band or come back to it (motion.md, *The
  /// review*). Under reduced motion, at once.
  void _showDiffs(Iterable<ReviewChange> changes, bool shows) {
    final showing = _showing;
    final moved = {
      for (final change in changes)
        for (final id in _sharedWith(change.id))
          if (showing.contains(id) != shows) id,
    };
    if (moved.isEmpty) return;
    final motion = Motion.of(context);
    final over = shows ? _overDiffs(moved) : null;
    late final List<CodeMotion> diffs;
    setState(() {
      shows ? _unfolded.addAll(moved) : _unfolded.removeAll(moved);
      diffs = [
        for (final change in moved)
          _foldDiff(change, to: shows ? 0 : 1, duration: motion.medium),
      ];
      _rowsVersion++;
    });
    _holdAsDiffsOpen(over, diffs);
  }

  /// Moves [change]'s diff on the code's clock, from where it stands, to
  /// fold away, [to] 1, or open back, 0, over [duration]; its removed lines
  /// stand while it moves. Once it rests, what waited for its lines goes on
  /// ([_grown]). Its motion.
  CodeMotion _foldDiff(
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
      return moving;
    }
    _foldingNow.add(change);
    moving.addStatusListener(_grown);
    return moving;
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
  /// their [marked] changes, how far each fold stands open, the files shown
  /// whole, what's unfolded, growing or folding, [peek], and in how many
  /// places each same change stands, [same] (S201): once each time one of
  /// these changes, or [review]'s texts come, never for a frame of a
  /// motion, those that move moving their own heights alone (A133).
  void _layOut(
    List<ReviewSection> sections,
    ReviewShows? shows,
    Set<String> marked,
    CodePeekHeld<_PeekAt>? peek,
    Review? review,
    Map<String, int> same,
  ) {
    final growing = _foldIn.isAnimating
        ? (from: _growingFrom, growth: _foldInCurved as Animation<double>)
        : null;
    // The folds opened at their file's head, and the lines read for them.
    final held = ref.read(reviewLinesHeldProvider(widget.page));
    final opened = {
      for (final MapEntry(:key, :value) in _foldsOpen.entries)
        if (value.head == review?.endsOf(value.path).head) key: value.open,
    };
    final readLines = {
      for (final MapEntry(:key, :value) in held.entries)
        if (value.head == review?.endsOf(key.$1).head) key: value.lines,
    };
    final readEnds = {
      for (final MapEntry(:key, :value) in held.entries)
        if (value.end case final end?
            when value.head == review?.endsOf(key.$1).head)
          key: end,
    };
    List<String>? textOf(ReviewFile file, CodeSide side) =>
        review?.linesAt(file, side);
    // A file folding back from whole rests with its changes alone.
    final wholeAtRest = switch (_wholeLeaving) {
      final leaving? => {..._whole}..remove(leaving),
      null => _whole,
    };
    final folding = _folding;
    final marking = _marking;
    final threads = _inlineThreads(review);
    final piles = _piles(review);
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
      review?.texts,
      review?.textsFailed,
      ref.watch(reviewPagesProvider),
      growing == null ? null : _growingFrom,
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
    final showing = _showing;
    // Each thread at rest stands open while not resolved
    // (review-threads/p1 A).
    final stands = {
      for (final (:thread, lines: _, outdated: _, place: _) in [
        ..._threadsPlaced.onLines,
        for (final piled in _threadsPlaced.piled.values) ...piled,
      ])
        thread.key: reviewThreadOpen(thread),
    };
    final settled = codeRowsOf(
      sections,
      heads: heads,
      marked: marked,
      unfolded: showing,
      textOf: textOf,
      readLines: readLines,
      readEnds: readEnds,
      opened: opened,
      whole: wholeAtRest,
      peek: peekSettled(peek),
      threads: [
        for (final thread in threads)
          (
            note: thread.note,
            lines: thread.lines,
            growth: _restOf(thread.note, stands: stands[thread.note] ?? false),
            kept: thread.kept,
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
                  growth: _restOf(
                    thread.note,
                    stands: stands[thread.note] ?? false,
                  ),
                  kept: thread.kept,
                ),
            ],
          ),
      ],
      reading: _reading,
      failed: _failed,
      same: same,
      pageOf: _pageOf,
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
        unfolded: showing,
        folding: folding,
        marking: marking,
        textOf: textOf,
        readLines: readLines,
        readEnds: readEnds,
        opened: opened,
        whole: _whole,
        growing: growing,
        peek: peekGrowing(peek),
        threads: threads,
        piles: piles,
        reading: _reading,
        failed: _failed,
        same: same,
        inView: _linesInView(),
        aboveView: _aboveView(folding.keys),
        pageOf: _pageOf,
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

  // A PR's one Post card in the pane, whichever Post review asks for it,
  // so that a close, which takes them away, leaves it open (S291).
  @override
  Widget build(BuildContext context) => OnShowHeard(
    // Its coming on show, or to be seen, is told alone: its code and its
    // threads stand as they were (A280).
    onChanged: (_) {
      _tellShown();
      _hold.looksAgain();
    },
    onSeen: (_) => _tellShown(),
    // Its notes' images read by its page, whichever chat holds it, or none
    // (S567).
    child: PageImages(
      page: widget.page,
      child: ReviewPostSheetHost(
        page: widget.page,
        stands: _post,
        asks: _postAsks,
        covers: () => _postCovers,
        onGo: _goToPosted,
        child: _paneOf(context),
      ),
    ),
  );

  /// The pane, given the window or docked, or on the phone.
  Widget _paneOf(BuildContext context) {
    final palette = Palette.of(context);
    final page = ref.watch(agentPageProvider(widget.page));
    // Its chat, whose agent's face stands where what it reads is on its way
    // (loading.md), and reads it by itself (A211, A547).
    final ofChat = page?.chat;
    final reviewRead = ref.watch(reviewScopedProvider(widget.page));
    // Its notes come with its page's own read as it opens (S527;
    // chat-open/p2 A): the review is in once both are, its code coming
    // with its notes, so that nothing moves under them as they come.
    final notesRead = ref.watch(
      pageViewProvider(widget.page).select(readingOf),
    );
    final review = notesRead.hasValue ? reviewRead.value : null;
    // How it comes while its files are on their way, and what came of it so
    // far, which stands for it meanwhile (design page 138).
    final steps = review == null
        ? ref.watch(reviewStepsProvider(widget.page))
        : null;
    final early = review == null
        ? ref.watch(reviewEarlyProvider(widget.page))
        : null;
    final stands = review ?? early;
    final pull = review == null
        ? ref.watch(reviewPullKeptProvider(widget.page))?.pull
        : null;
    // The review whole, whatever unit it's narrowed to (A297): the version
    // its hold compares, and the Units key's every unit.
    final team = ref.watch(reviewShownProvider(widget.page)).value;
    // Its threads, its notes and a PR's of GitHub's (A197), placed again
    // only as its page's view or the review changes.
    ref.watch(pageViewProvider(widget.page));
    final placed = ref.watch(reviewScopedThreadsProvider(widget.page));
    ref.watch(reviewBegunProvider(widget.page));
    final threads = placed.all;
    _listLeast = _listLeastOf(stands, threads, pull);
    // On the desktop, the code shows whole, docked too, its list folded
    // into its button (A156); the phone's list comes first.
    final whole = !_phone;
    // Of where you stand, what it draws alone: what the code shows, the
    // change in front of you, each going there, and whether you asked for
    // what waits on you. The list hears its key itself, and the view's
    // count is read where it's used, so that a pick of the list's key
    // builds the list alone (A321).
    final place = ref.watch(
      reviewPlaceProvider(widget.page).select(
        (place) => (
          shows: review == null ? null : shownOf(review, place, whole: whole),
          at: place.at,
          goes: place.goes,
          waiting: place.waiting,
        ),
      ),
    );
    final places = ref.read(reviewPlaceProvider(widget.page).notifier);
    final expanded = widget.expanded;
    // Whether the room holds the list beside the code reads the list's
    // width kept ([_besideIn]).
    ref.watch(sideWidthsProvider.select((widths) => widths.reviewList));
    final onWindow = ref.watch(windowFrameProvider) != null;
    // What the code's place shows before its files are in: a pull request's
    // conversation, or its checks.
    final showsNow = early == null
        ? place.shows
        : ref.watch(
            reviewPlaceProvider(
              widget.page,
            ).select((place) => _earlyShowsOf(early, place, whole: whole)),
          );
    _shown = showsNow;
    _placeNew(review);
    _showItsThread(threads, moves: place.goes != _wentFor);
    _threadsCame(review, threads);
    ref.listen<Set<String>?>(
      reviewScopedProvider(
        widget.page,
      ).select((review) => review.value?.state.marked),
      _marksCame,
    );
    // A new commit moves the files' ends: the places at the cursor are
    // read again at them, once the code is laid out anew. While the card
    // open is on screen, none comes ([reviewHoldProvider]); once it isn't,
    // what waited goes in (review/p5 D): each thread at its new place,
    // folded, as a folded thread stays whatever the commit, and the code
    // where you are, a thread's row in Threads taking you to it.
    ref.listen(reviewScopedProvider(widget.page), (_, now) {
      WidgetsBinding.instance
        ..addPostFrameCallback((_) {
          if (mounted) cursorMoved();
        })
        ..ensureVisualUpdate();
      _foldedMoved(now.value);
      _writtenCame(now.value);
      _notesNew(now.value);
    });
    ref.listen(serverReachProvider.select((reach) => reach.lost), (_, lost) {
      if (!lost) _pictures.readAgain();
    });
    // As its packages come to wait for your word, what was said of a name goes;
    // a definition you asked for, still on its way, says why it won't come.
    ref.listen(reviewWaitsProvider(widget.page), (_, waits) {
      if (!waits) return;
      if (popups.asking) sayNotPrepared(ref, widget.page);
      popups.hush();
    });
    // The review's one card, opened and closed by your hand, in this pane
    // or another (A213).
    ref.listen<ReviewCard?>(reviewCardProvider(widget.page), _cardMoved);
    // What this draws anew, or the list's key, which draws the list alone
    // (A321), can take the card off the screen, and what waits goes in.
    _hold.looksAgain();
    ref.listen(
      reviewPlaceProvider(widget.page).select((place) => place.key),
      (_, _) => _hold.looksAgain(),
    );
    // Leaving where it stands closes it: another file, a commit, a unit,
    // History or a lens (A213; review.md, *The thread you're in holds
    // still*). A thread alone in the code's place leaves with any pick of
    // where the code goes, what shows already picked again too, as its
    // file's row clicked again: what you picked takes its place. A PR's on
    // the review itself, alone as Threads opened it, stays as Conversation
    // shows, which holds it at its top: you're still in it, and what the
    // review reads still waits (review/p5 D).
    ref.listen(
      reviewPlaceProvider(
        widget.page,
      ).select((at) => (shows: at.shows, goes: at.goes)),
      (was, now) {
        if (was == null || was == now) return;
        if (_card case ReviewThreadCard(
          :final note,
          alone: true,
        ) when now.shows is ReviewConversationShows) {
          return ref
              .read(reviewCardProvider(widget.page).notifier)
              .open(ReviewThreadCard(note));
        }
        if (was.shows != now.shows ? _leavesCard(now.shows) : _aloneOpen()) {
          _closeCard();
        }
      },
    );
    // A thread's card stands only on a note the review holds: one whose
    // note left it, deleted here or on another device while the review was
    // hidden, or a chat's link to one gone, closes as the notes read
    // (A213).
    _closeIfGone();
    // You opened it once it shows to you, its review read, outside a
    // chat's preview (S736); and again as an ask of its agent's comes, as
    // it shows again, as you come back in front of it, or as the server is
    // reached again (A199). Following it alone, as a preview or its card
    // does, isn't your open.
    _told = (
      asked: page?.waitsOnYou == WorkWaits.ask
          ? (since: page?.waitsOnYouSince)
          : null,
      review: review,
      previewed: WarmScope.of(context) != null,
      lost: ref.watch(serverReachProvider.select((reach) => reach.lost)),
    );
    _tellShown();
    final shows = place.shows;
    _scrollFor(shows);
    _hearOnShow();
    _comeBack(review, shows, place.goes);
    if (review != null) _askLenses(review, shows);
    final lensWait = review == null ? null : _lensWaitOf(review, shows);
    // History stays as its commits open in it, and a lens on its way picked
    // while the last was keeps its place ([_lensPlaceOf]).
    final lensPlace = _lensPlaceOf(showsNow, lensWait);
    final codeKey = ValueKey<Object>(switch (shows) {
      ReviewHistoryShows() => ReviewHistoryShows,
      // As its logs open in it.
      ReviewChecksShows() => ReviewChecksShows,
      _ => lensPlace,
    });
    final sections = _sectionsOf(review, shows);
    _pages.shows = sections.length;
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
    final grammar = ref.read(changesGrammarProvider);
    // Read again only once its code, its sections or its folds' lines
    // change, or the colours of lines that showed bare come (S224), so that
    // each line's colours stand as they were until its own change (A133).
    // While Tests shows in the code's place, its test files, whose lines
    // open under their rows there (A364).
    final testsShown = shows is ReviewTestsShows
        ? ref.watch(reviewScopedTestsProvider(widget.page))
        : null;
    // The folded files whose lines were read, in the code or in Tests,
    // kept while the pane stands; and the lines read by their numbers,
    // with their tokens, for a fold or around a test's changes.
    final folded = ref.watch(reviewFoldedProvider(widget.page));
    final held = ref.watch(reviewLinesHeldProvider(widget.page));
    // Its names have no card, and none is read ahead ([_waits]).
    final waits = ref.watch(reviewWaitsProvider(widget.page));
    // As its packages are prepared, its code builds again, which shows each
    // file in view again for its code to be read ([_shownFile]).
    ref.watch(reviewPreparedProvider(widget.page));
    final languageFor = (
      waits,
      review?.code,
      sections,
      testsShown,
      folded,
      held,
      _rowsVersion,
      ref.watch(reviewColoursProvider(widget.page)),
    );
    if (languageFor != _languageFor) {
      _languageFor = languageFor;
      _language = review == null
          ? CodeLanguage.none
          : CodeLanguage(
              code: _codeWithReads(review),
              // Its files as their grammars read them, whole once the
              // review holds their texts (A129; round 5); the test files
              // Tests shows, a folded one's with the lines its fold read,
              // so that a test's lines take the colours they take in the
              // file (A388).
              grammar: {
                for (final section in sections)
                  section.file.path: grammar.of(section.file),
                for (final tests in testsShown?.files ?? const [])
                  if (review.fileAt(tests.path) case final file?)
                    file.path: grammar.of(
                      folded[file.changes.firstOrNull?.id] ?? file,
                    ),
              },
            );
      // Its language's server's tokens name what the cursor stands on:
      // the places at it are read again once the code is laid out, only
      // once what they're for changed.
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) cursorMoved();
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
    _movesUnder(review, shows);
    _readSharing(sections);
    final marksIn = _marksIn(marked);
    _layOut(sections, shows, marksIn, peek, review, _sameIn(review));
    _laid = (review: review, shows: shows, goes: place.goes);
    _stands.stands();
    // Once the rows laid out stand in the view.
    WidgetsBinding.instance.addPostFrameCallback((_) => _colourInView());
    final rows = _rows;
    final standing = standingIn(counted, marked, place.at);
    // To the change left [by] after the one in front of you, or before it,
    // as the pill's › and ‹ and j and k go (A155).
    void stepBy(int by) {
      final front = standing.at?.id;
      // Past those that share its box, which are in front of you with it.
      final to = stepIn(counted, {...marked, ..._besides(front)}, front, by);
      if (to != null) {
        ref.read(reviewPlaceProvider(widget.page).notifier).go(to.id);
      }
    }

    // A pick of the place takes the code to the change in front of you,
    // and the panel's to the note it shows, once laid out, and once the
    // review and its notes are here to go to: the note's once its thread
    // is, or once the server's read since the review opened says whether
    // it is, as the read kept from before lacks a note written since
    // (S527; loading.md).
    final ready =
        review != null && ref.watch(pageViewProvider(widget.page)).hasValue;
    final told = ref.watch(pageViewToldProvider(widget.page));
    final noteHere = switch (widget.shows) {
      PageNoteShows(:final note) => told || _threadNamed(note) != null,
      _ => true,
    };
    final byPlace = ready && place.goes != _wentFor;
    final byPage = ready && noteHere && widget.goes != _pageWentFor;
    // Back where you left it, it lands nowhere else: the code went to that
    // pick already, in the pane that showed it.
    final standsBack = _cameFor == place.goes;
    if (byPlace || byPage) {
      // Nothing is lit as the code lands (review/p4 A; L723): the ring on its
      // box marks the change in front of you, and its card a thread.
      _wentFor = place.goes;
      if (byPage) _pageWentFor = widget.goes;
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
        if (byPlace && !standsBack) {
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
            _goToRow(fronts);
          }
        }
        // The panel's pick of a note takes the code to it; a pick of a
        // place goes where you ask, the card open where it stands or
        // folded as you leave it (review/p5 D).
        if (byPage) _goToShownNote();
      });
    }
    // What waits on you, asked for as the review opened (A230), once the
    // review and its notes as the server holds them now are here, not
    // those its read kept from before (S527): after what the opening lands
    // on, its callback coming after the one just above, so a file it shows
    // for the thread is laid out, the place's next pick, before the thread
    // opens.
    if (ready && place.waiting && told) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (!mounted || !ref.read(reviewPlaceProvider(widget.page)).waiting) {
          return;
        }
        ref.read(reviewPlaceProvider(widget.page).notifier).tookWaiting();
        _openFirstWaiting();
      });
    }
    // What Post's card asked the review to open at, from outside it (A725),
    // after what the opening lands on.
    final posted = ref.watch(
      postKeptProvider(widget.page).select((kept) => kept.asked),
    );
    if (ready && posted != null) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (!mounted) return;
        final asked = ref
            .read(postKeptProvider(widget.page).notifier)
            .tookAsk();
        if (asked != null) _goToPosted(asked);
      });
    }
    // The lines of the thread open or rested on, ringed in its kind's
    // colour.
    CodeLines? linesOf(String? note) => switch (_threadNamed(note)) {
      final thread? => reviewThreadLinesOf(thread, review),
      null => null,
    };
    CodeRing? ringOf(String? note) => switch (_threadNamed(note)) {
      final thread? => switch (reviewThreadLinesOf(thread, review)) {
        final lines? => (lines: lines, kind: thread.kind),
        null => null,
      },
      null => switch (_begunNamed(note)?.lines) {
        final lines? => (lines: lines, kind: ReviewBox.note),
        null => null,
      },
    };
    // And those of each thread standing open (page 62's `.rg`).
    final standingLines = _standingLines();
    final focused = _threadOpen;
    final standingOfPage = ref.watch(pageStandingProvider(widget.page));
    // How many threads wait on you, as the bar's Threads counts them: the
    // page's, or, narrowed to a unit, its own (A297).
    final waitingThreads = review == null || review.scope == null
        ? standingOfPage.threads
        : placed.waiting ?? 0;
    final holder = page?.chat;
    // The chat that holds it, which the desktop's bar's title's tip names
    // (page-bar/p1 A); the phone's bar reads its own.
    final chatName = holder == null || _phone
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
    // Reads it again, once its reading failed.
    final readAgain = ref
        .read(reviewStepsProvider(widget.page).notifier)
        .readAgain;
    // Try again under the step that failed; none for a refusal that trying
    // again can't change.
    final stepAgain = switch (steps?.error) {
      final error? => againAfter(error, readAgain),
      null => null,
    };
    // The issues it closes, after its title (A770), before its files are in
    // too.
    final closes = closesBadgesOf(
      context,
      (review ?? stands)?.closes,
      now: ref.read(clockProvider).now(),
      onOpen: page == null
          ? null
          : (issue) => _opensClosed(page.project, issue),
    );
    // The bar as the room has the list, which it's built in. A commit held
    // while a card is open (review/p5 D; A213), in any of its folders, the
    // head says it waits, docked before its lenses: the bar hears it
    // alone, so that it comes and goes building the bar alone (A321).
    Widget barOf() => Consumer(
      builder: (context, ref, _) {
        final commitWaits = _commitWaitsIn(ref, team?.version);
        // Which review it is, first (L752).
        final named = page?.reviewName;
        final state = pullChipOf(
          context,
          ref,
          PullOfReview(widget.page),
          number: pullNumberOf(stands?.url),
        );
        // How it closed (S291), unless its PR's state says it: an agent closes
        // the review of one that's open too.
        final closed = state?.state.over ?? false ? null : review?.closed;
        final closedDocked = expanded ? null : closed;
        return PageBar(
          state: state,
          page: page,
          chatName: chatName,
          shown: null,
          expanded: expanded,
          changes: 0,
          // What's new in its scope, while it's narrowed to a unit (S459).
          canSee: review?.state.since.isNotEmpty ?? false,
          noting: _composing && _newOnItself,
          threads: waitingThreads,
          listOpen: false,
          // A unit's scope sees its own alone (S459): the others' commits
          // since stay the team's.
          onSeen: () => unawaited(
            quietly(
              ref
                  .read(backendProvider)
                  .seeReview(
                    widget.page,
                    folder: review?.scope,
                    heads: review?.heads,
                  ),
              'while saying a review was seen',
            ),
          ),
          onNoting: page?.dropped ?? false ? null : _noteOnItself,
          onList: null,
          onBack: widget.onBack,
          backTip: widget.backTip,
          listShown: _listShown,
          onShownList: stands == null ? null : _toggleShownList,
          onTitle: null,
          toSend: toSend,
          title: review == null ? null : reviewTitleRunsOf(review),
          // Its head stays the one you read while a commit waits
          // (review/p5 D; A213), which a click lets in (A513). A closed one
          // says how it closed, merged or closed, its code kept no more
          // (S291), where its PR's state doesn't.
          waits: commitWaits ? CommitWaits(onLetIn: _hold.letIn) : null,
          detail: switch (review) {
            null => '',
            Review(closed: _?) => [?named, ?closed?.name].join(' · '),
            final review => [?named, reviewDetailOf(review)].join(' · '),
          },
          // A PR's Post review, last (S258; review.md, *Its head*); a closed
          // review's Reopen in its place (S334).
          onGitHub: _onGitHub(stands),
          post: review != null && (review.ofPull || review.closed != null)
              ? ReviewPostPlace(page: widget.page)
              : null,
          postWidth: PostReviewButton.widthIn(context),
          badges: closes,
          lensLeast: [
            if (closedDocked case final how?) lineWidthOf(context, how.name),
            if (landed.isNotEmpty) _BarLens.leastOf(context, landed.length),
            if (since != null) _BarLens.leastOf(context, since.count),
          ].fold(0.0, (least, each) => least == 0 ? each : least + 6 + each),
          lens: since == null && landed.isEmpty && closedDocked == null
              ? null
              : Row(
                  mainAxisSize: MainAxisSize.min,
                  spacing: 6,
                  children: [
                    // Docked, where the head isn't said, how it closed
                    // (S291).
                    if (closedDocked case final how?) Text(how.name),
                    if (since != null || landed.isNotEmpty)
                      Flexible(
                        child: _BarLenses([
                          if (landed.isNotEmpty)
                            (
                              least: _BarLens.leastOf(context, landed.length),
                              lens: _BarLens(
                                label:
                                    'Landed since ${review?.baseBranch ?? 'main'}',
                                count: landed.length,
                                on: shows is ReviewLandedShows,
                                onTap: places.landed,
                              ),
                            ),
                          if (since != null)
                            (
                              least: _BarLens.leastOf(context, since.count),
                              // Its count's lenses read as it shows (S224).
                              lens: AsksLenses(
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
                        ]),
                      ),
                  ],
                ),
        );
      },
    );
    // The thread open alone in the code's place, its lines as written,
    // given the window or docked (review.md, *Round 5*'s *Threads*): one
    // whose file left the review, or one on the review itself; none on the
    // phone, whose threads stand in its sheet, nor in a closed review,
    // whose code's place holds its threads alone already (S291).
    final threadAlone = _phone || review == null || review.closed != null
        ? null
        : switch (_threadOpen) {
            final open? when _opensAlone(open) => placed.named(open),
            _ => null,
          };
    // Post's card at Conversation's own button goes to the bar's as that one
    // leaves (A725): a review has one.
    final atConversation =
        shows is ReviewConversationShows &&
        threadAlone == null &&
        review?.closed == null &&
        !_listInPlace;
    if (!atConversation && _post.open && _post.from != null) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) _post.goesHome();
      });
    }
    Widget codeOf(double width) {
      // This pick's own scroll and rows, which its view keeps as it fades
      // out under the next pick's, whatever rebuilds it then (A213).
      final layout = _layout;
      final scroll = _scroll;
      final head = _CodeHead(
        tests: _testsHeadOf(shows),
        alone: switch ((threadAlone, review)) {
          (final thread?, final review?) => (
            path: _alonePathOf(review, thread),
          ),
          _ => null,
        },
        review: stands,
        author: pull?.author,
        onGitHub: _onGitHub(stands),
        now: ref.read(clockProvider).now(),
        onSince: places.showSince,
        shows: showsNow,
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
        onMarkFile: _markFile,
        onMarkCommit: _markCommit,
        onMarkChanges: _mark,
        path: review == null
            ? null
            : ValueListenableBuilder(
                valueListenable: cursor.where,
                builder: (context, where, _) =>
                    _pathBarOf(review, where, counted),
              ),
        whole: review == null ? null : () => _wholeIn(counted),
        steps: review == null ? null : () => _stepsIn(counted, marked),
        reads: review == null ? null : (build) => _readsIn(counted, build),
        reviewers: PullReviewers(page: widget.page),
      );
      final code = KeysCode(
        focusNode: _codeFocus,
        onKeyEvent: (_, event) {
          // The code's keys are the code's own: a key typed in what stands
          // in it, as a thread's or a new note's box inline, is that box's.
          if (!_codeFocus.hasPrimaryFocus) return KeyEventResult.ignored;
          // The arrows, Home, End and the page keys move the cursor, Shift
          // selecting, and Ctrl C copies (A152).
          if (cursor.keyed(event, layout, page: cursorPage)) {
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
          if (peekKey(event, (row, name) => unawaited(openPeek(row, name)))) {
            return KeyEventResult.handled;
          }
          // Alt+Z wraps its long lines, or no longer does.
          final reading = cursor.where.value?.file;
          final onPage = reading != null && _pageOf(reading) != null;
          if (codeWrapKey(ref, event, onPage: onPage)) {
            return KeyEventResult.handled;
          }
          return KeyEventResult.ignored;
        },
        child: ValueListenableBuilder(
          valueListenable: _rested,
          builder: (context, rested, _) => ReviewCode(
            layout: layout,
            // The code's own ground, one for every place it shows
            // (review-r6/p1 A).
            ground: palette.codeInks.ground,
            wraps: ref.watch(codeWrapsProvider),
            popups: popups,
            lightOf: _lightOf,
            diffOf: _diffOf,
            language: _language,
            // The server reads a file's code as it's shown (S161).
            onShown: _shownFile,
            scroll: scroll,
            marked: marksIn,
            bright: review == null || shows == null
                ? null
                : brightOf(review, shows),
            written: _writtenOf(review),
            front: standing.at?.id,
            // The lines of the one rested on, of the open thread, and of
            // each standing open.
            ringed: [
              ?ringOf(rested),
              ?ringOf(focused),
              for (final (:thread, :lines, outdated: _, place: _)
                  in _threadsPlaced.onLines)
                if (reviewThreadOpen(thread))
                  (lines: lines!, kind: thread.kind),
            ],
            taken: _newTaken,
            composing: _composing,
            takenKind: _kindOf(review),
            onNoteWords: _noteWords,
            quotes: _quotesNow(review),
            threadOf: (thread) => _inlineOf(thread, agent: agent),
            onPile: _togglePile,
            cursor: cursor,
            cursorEndOf: cursorEndOf,
            focus: _codeFocus,
            places: cursorPlaces,
            textOf: _textOf,
            symbolsOf: _symbolsOf,
            onScope: _goToWhere,
            onCursor: _codeFocus.requestFocus,
            onMark: (change, marked) {
              _codeFocus.requestFocus();
              _mark([..._sharedWith(change.id)], marked);
            },
            onDiff: (change, shows) {
              _codeFocus.requestFocus();
              _showDiffs([change], shows);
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
              unawaited(openPeek(row, name));
            },
            onLink: waits ? null : linkPeek,
            onPageLink: _openLink,
            hoverOf: waits ? null : hoverOf,
            namesWait: waits,
            comingOf: (path) =>
                (shown: _shownOf(path), failed: _comingFailedOf(review, path)),
            onFold: (fold, how) => unawaited(_openFold(fold, how)),
            riseOf: _riseOf,
            peekOf: (peek) => peekDrawn(peek, layout, onGoTo: _goToPeek),
            onRinged: (lines) {
              final note = lines == linesOf(rested)
                  ? rested
                  : lines == linesOf(focused)
                  ? focused
                  : standingLines
                        .where((each) => each.lines == lines)
                        .firstOrNull
                        ?.note;
              if (note != null && note != focused) {
                ref
                    .read(sidePanelProvider.notifier)
                    .focusOnPage(PageNoteShows(note));
              } else if (note != null) {
                // A click on its own lines keeps its card open (A213).
                _downOutside = null;
              }
            },
          ),
        ),
      );
      final picked = Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          head,
          // A thread alone cross-fades in over what you picked, which
          // stays as it stood, out of sight, and comes back so as its
          // thread closes (review.md, *Round 5*'s *Threads*: "Opening a
          // thread changes what's picked and nothing else").
          Expanded(
            child: KeptSwitcher(
              keeps: threadAlone == null,
              child: switch ((threadAlone, review)) {
                (final thread?, final review?) => KeyedSubtree(
                  key: ValueKey(('alone', thread.key)),
                  child: Listener(
                    onPointerDown: _downInCode,
                    onPointerUp: _upInCode,
                    onPointerCancel: (_) => _downOutside = null,
                    child: _aloneOf(review, thread),
                  ),
                ),
                _ => KeyedSubtree(
                  key: const ValueKey('picked'),
                  child: Stack(
                    fit: StackFit.expand,
                    children: [
                      // Each pick cross-fades in as the one before goes
                      // (motion.md, *Side panel*). A click in it outside the
                      // card open closes the card (A213).
                      Listener(
                        onPointerDown: _downInCode,
                        onPointerUp: _upInCode,
                        onPointerCancel: (_) => _downOutside = null,
                        child: AnimatedSwitcher(
                          duration: Motion.of(context).medium,
                          switchInCurve: Motion.curve,
                          switchOutCurve: Motion.reverseCurve,
                          layoutBuilder: (current, previous) => Stack(
                            fit: StackFit.expand,
                            children: [...previous, ?current],
                          ),
                          child: KeyedSubtree(
                            key: codeKey,
                            // History lists the commits in the code's place.
                            child: switch ((showsNow, stands)) {
                              // A closed review's thread, its lines as
                              // kept, in place of the code it keeps no
                              // more (S291).
                              (_, final review?) when review.closed != null =>
                                _closedOf(review, placed),
                              (
                                ReviewHistoryShows(:final commit),
                                final review?,
                              ) =>
                                _historyOf(
                                  review,
                                  commit,
                                  threads: threads,
                                  agent: agent,
                                ),
                              // A PR's Conversation in the code's place
                              // (S258).
                              (ReviewConversationShows(), final stands?) =>
                                _conversationOf(
                                  stands,
                                  threads,
                                  agent,
                                  comes: review == null,
                                  noted: notesRead.hasValue,
                                  stopped: steps?.broke ?? false,
                                  // The list in one line, where it's folded
                                  // away (design page 138's `#narrow`).
                                  over: _listShown
                                      ? null
                                      : ReviewOverTalk(
                                          steps: steps,
                                          review: stands,
                                          onAgain: stepAgain,
                                          onOpen: _toggleShownList,
                                        ),
                                ),
                              // A check's log stands over the head too, its
                              // own at its top (A750).
                              (ReviewChecksShows(), _?) =>
                                const SizedBox.shrink(),
                              // Left on a file or a lens, its files not in:
                              // its steps where its code will stand, with
                              // no list beside it for them.
                              (null, _)
                                  when steps != null &&
                                      steps.shows &&
                                      !_listShown =>
                                GlideScrollView(
                                  padding: const EdgeInsets.all(28),
                                  child: ReviewSteps(
                                    steps: steps,
                                    where: ReviewStepsIn.card,
                                    onAgain: stepAgain,
                                  ),
                                ),
                              // The review's Tests in the code's place
                              // (A364).
                              (ReviewTestsShows(), final review?) => _testsOf(
                                review,
                              ),
                              // Its lens on its way (S224): its agent's
                              // face in the code's middle, its code
                              // fading in as it comes (loading.md).
                              _ => WaitsFor(
                                wait: lensWait,
                                chat: ofChat,
                                builder: (_) => _keptWhereItStands(code),
                              ),
                            },
                          ),
                        ),
                      ),
                      if (review != null && standing.left > 0)
                        Positioned(
                          left: 0,
                          right: 0,
                          bottom: ReviewPill.fromFootOf(context),
                          child: Center(
                            child: ReviewPill(
                              compact: width < ReviewPill.wordsFromIn(context),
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
              },
            ),
          ),
        ],
      );
      // A check's log has the whole height, its own head at its top (design page
      // 155's Checks), and cross-fades in over what showed, as each pick does.
      return SizedBox(
        width: width,
        child: Stack(
          fit: StackFit.expand,
          children: [
            picked,
            AnimatedSwitcher(
              duration: Motion.of(context).medium,
              switchInCurve: Motion.curve,
              switchOutCurve: Motion.reverseCurve,
              layoutBuilder: (current, previous) => Stack(
                fit: StackFit.expand,
                children: [...previous, ?current],
              ),
              child: switch ((showsNow, stands)) {
                (ReviewChecksShows(:final check), final review?)
                    when threadAlone == null && review.closed == null =>
                  KeyedSubtree(
                    key: const ValueKey(ReviewChecksShows),
                    child: _checkLogOf(review, check),
                  ),
                _ => null,
              },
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

    final list = stands == null
        ? const SizedBox.shrink()
        : ReviewList(
            review: stands,
            steps: steps == null
                ? null
                : ReviewSteps(
                    steps: steps,
                    where: _phone ? ReviewStepsIn.phone : ReviewStepsIn.list,
                    onAgain: stepAgain,
                  ),
            checksKept: pull,
            // Its every unit, while it's narrowed to one (A297).
            team: team,
            onUnscope: places.unscope,
            shows: showsNow,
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
            onMark: _mark,
            // A file's mark in the tree marks it as the head's does, or
            // takes its mark back (A363), and so does a commit's row's
            // (A504).
            onMarkFile: _markFile,
            onMarkCommit: _markCommit,
            // A thread's row opens it in the code's place: inline at its
            // lines, the code going there, in its file's pile, or alone; on
            // the phone in the page's sheet, as a tap on its lines. A closed
            // review's first thread stands chosen, in the code's place,
            // until you choose another (S291).
            openNote:
                _threadOpen ?? (stands.closed == null ? null : placed.first),
            alone: threadAlone != null,
            onThread: (note) {
              _staysOnThreads();
              // One you've begun opens its box, where it stands (A704).
              if (_begunNamed(note) case final begun?) {
                return _openBegun(begun, goes: true);
              }
              // On the phone, in the sheet, the code going to its lines,
              // where it has any (A103).
              if (_phone) {
                return ref
                    .read(sidePanelProvider.notifier)
                    .showOnPage(PageNoteShows(note));
              }
              // A PR's on the review itself opens alone from here, as every
              // thread on the review itself does (review.md, *Round 5*'s
              // *Threads*), though it stands at Conversation's top.
              _pickThread(
                note,
                alone:
                    placed.heldOf(note)?.place ==
                    ReviewThreadPlace.conversation,
              );
            },
            // A file's row under Waiting on you opens its first thread that
            // waits on you as your pick of it (A215): on the phone, its file
            // at its lines with its sheet over them, or the sheet alone for
            // one outdated, as each pick of a thread there does.
            onWaiting: _openWaiting,
            // A PR's Note's box stands at Conversation's top (S258;
            // review.md, *Note*).
            // The phone's bar has no room for them, as the desktop's has.
            notesHead: _phone && page != null
                ? ReviewNotesHead(page: page, ofPull: stands.ofPull)
                : null,
            noThreads: _phone
                ? 'Long-press a line of its code to pin a note to it.'
                : null,
            newNoteFocus: _focus,
            newNote: _newInList ? _newInListOf(agent) : null,
            // A closed PR's Conversation stays on GitHub, a click away
            // (review/p7 A).
            onConversation: stands.closed != null
                ? _onGitHub(stands)
                : () {
                    places.showConversation();
                    _foldBesideChat();
                  },
            // A PR's check opens its log in the code's place (A750).
            checks: _checksLeft,
            onCheck: (check) {
              places.showChecks(check: check);
              _foldBesideChat();
            },
            // Tests, first in Files, in the code's place (A364).
            onTests: review == null || review.closed != null
                ? null
                : () {
                    places.showTests();
                    _foldBesideChat();
                  },
            // Post review, or a closed review's Reopen, stands over the
            // phone's list's foot.
            footRoom: _phone && (stands.ofPull || stands.closed != null)
                ? _phoneFootRoom
                : 0,
          );
    final namedList = ScrolledIn(view: ScrolledView.reviewList, child: list);
    _picked =
        showsNow != null ||
        threadAlone != null ||
        (review?.closed != null && _threadOpen != null);
    // Laid out once the room is known ([_besideIn]), so that the list
    // stands as the room has it.
    final Widget body = LayoutBuilder(
      builder: (context, room) {
        final beside = _besideNow;
        final row = Row(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            // Where the room holds both, the list's column at the code's
            // left, as its button says, or as the room crosses what holds
            // both. As wide as a drag on its line leaves it.
            ListColumn(
              width: _listWidth,
              least: _listLeast,
              glides: _listBeside.glides,
              list: beside && _listShown ? namedList : null,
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
                  child: _listInPlace
                      ? KeyedSubtree(
                          key: const ValueKey('list'),
                          child: namedList,
                        )
                      : KeyedSubtree(
                          key: const ValueKey('code'),
                          child: codeAt(room.maxWidth),
                        ),
                ),
              ),
            ),
            // Post's card stands beside the code where that keeps its least
            // room, and over it where it doesn't, or in Conversation, at its
            // own button there (A725).
            ListenableBuilder(
              listenable: Listenable.merge([_post, _listWidth]),
              builder: (context, _) {
                final list = beside && _listShown
                    ? math.max(_listWidth.value, _listLeast)
                    : 0.0;
                final spare = math.max(
                  0.0,
                  room.maxWidth - list - ReviewPostSheetHost.codeLeast,
                );
                _postCovers = spare < ReviewPostSheetHost.room;
                return ConstrainedBox(
                  // In a window narrowed at once, the code has its least from
                  // the first frame of that fold on.
                  constraints: BoxConstraints(maxWidth: spare),
                  child: Fold(
                    axis: Axis.horizontal,
                    glides: _listBeside.glides,
                    child: _post.open && _post.from == null && !_postCovers
                        ? const SizedBox(width: ReviewPostSheetHost.room)
                        : null,
                  ),
                );
              },
            ),
          ],
        );
        // Over it, beside the list on a desktop's window, the line between
        // the list and the code, which a drag and a double click take as
        // every line between two of the app's parts does (review.md, *The
        // code*): the pointer turns to the column cursor over it, and
        // nothing paints it. A drag leaves the code its least beside it, so
        // that it never folds the list away. The row stands first whether
        // the line shows or not, so that nothing in it is built anew as
        // the list folds.
        final kept = ref.read(sideWidthsProvider.notifier);
        return Stack(
          fit: StackFit.expand,
          children: [
            row,
            if (beside && _listShown && onWindow)
              ListenableBuilder(
                listenable: _listWidth,
                builder: (context, line) => Positioned(
                  left: math.max(_listWidth.value, _listLeast) - SideLine.reach,
                  top: 0,
                  bottom: 0,
                  width: 2 * SideLine.reach,
                  child: line!,
                ),
                child: SideLine(
                  width: _listWidth,
                  within: (width) => SideWidths.reviewListWithin(
                    width,
                    most:
                        room.maxWidth -
                        _listBeside.codeLeast(MediaQuery.textScalerOf(context)),
                    least: _listLeast,
                  ),
                  onLeft: kept.leaveReviewList,
                  onDrawn: () =>
                      kept.leaveReviewList(SideWidths.drawnReviewList),
                ),
              ),
          ],
        );
      },
    );
    // Until the review is in, its notes with it, on both devices, its
    // chat's agent's face once it has been on its way a while, or why it
    // couldn't be read, either read; it fades in as the face goes
    // (loading.md).
    final wait = stands == null
        ? waitOf(
            reviewRead.hasValue ? notesRead : reviewRead,
            reading: 'Reading the review',
            failed: "Couldn't read the review",
            again: readAgain,
          )
        : null;
    // Its steps stood, until its server told none: the one line at once.
    final waitsAtOnce = steps?.gaveWay ?? false;
    if (_phone) {
      return _phoneView(
        wait: wait,
        waitsAtOnce: waitsAtOnce,
        lensWait: lensWait,
        ofChat: ofChat,
        page: page,
        review: review,
        stands: stands,
        noted: notesRead.hasValue,
        stopped: steps?.broke ?? false,
        reviewThreads: threads,
        shows: showsNow,
        sections: counted,
        codeKey: codeKey,
        front: standing.at?.id,
        rows: rows,
        marked: marked,
        marksIn: marksIn,
        threads: waitingThreads,
        version: team?.version,
        agent: agent,
        list: namedList,
        closes: closes,
      );
    }
    return MentionsFor(
      chat: page?.chat,
      note: true,
      project: page?.project,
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
                // Its bar and its body as the room has the list (L278), once
                // its panel rests.
                WidthBuilder(
                  builder: (context, width) {
                    _besideIn(width);
                    _hold.looksAgain();
                    return Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        AcrossPane(child: barOf()),
                        Expanded(
                          child: ClipRect(
                            child: WaitsFor(
                              placed: true,
                              wait: wait,
                              atOnce: waitsAtOnce,
                              chat: ofChat,
                              builder: (_) => body,
                            ),
                          ),
                        ),
                      ],
                    );
                  },
                ),
                Positioned(
                  top: 0,
                  left: 0,
                  child: ReviewStepsSaid(page: widget.page),
                ),
                // An issue it closes at a glance, over all of it (A770).
                if (page?.project case final project?)
                  Positioned.fill(
                    child: IssueGlanceOver(
                      project: project,
                      review: widget.page,
                      onPlace: (number, {note}) =>
                          _openIssue(project, number, note: note),
                    ),
                  ),
                // Go to, over the window (A155's answer 1).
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
  /// page's phone bar, the review's title over its project, with Threads;
  /// its list, a pick cross-fading to the phone's code, which Back brings
  /// back; and the page's sheet over them, holding the thread picked or a
  /// new note on lines.
  Widget _phoneView({
    required ViewWait? wait,
    required bool waitsAtOnce,
    required ViewWait? lensWait,
    required ChatId? ofChat,
    required AgentPage? page,
    required Review? review,
    required Review? stands,
    required bool noted,
    required bool stopped,
    required List<ReviewThread> reviewThreads,
    required ReviewShows? shows,
    required List<ReviewSection> sections,
    required Key codeKey,
    required String? front,
    required List<CodeRow> rows,
    required Set<String> marked,
    required Set<String> marksIn,
    required int threads,
    required String? version,
    required String? agent,
    required Widget list,
    required List<BarBadge> closes,
  }) {
    final palette = Palette.of(context);
    final motion = Motion.of(context);
    final over = ref.watch(reviewPlaceProvider(widget.page).select(_listOver));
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
    // A commit held while the sheet shows a thread or a new note's box
    // says it waits (review/p5 D; A213): the bar hears it alone, as the
    // desktop's does (A321).
    final reviewBar = Consumer(
      key: const ValueKey('review'),
      builder: (context, ref, _) {
        final state = pullChipOf(
          context,
          ref,
          PullOfReview(widget.page),
          number: pullNumberOf(stands?.url),
        );
        return PagePhoneBar(
          state: state,
          page: page,
          shown: null,
          threads: threads,
          listOpen:
              review != null &&
              (shows == null || over) &&
              ref.watch(
                reviewPlaceProvider(
                  widget.page,
                ).select((place) => place.keyedIn(review) == ReviewKey.threads),
              ),
          onList: _toThreads,
          noting: _composing && _newOnItself,
          onNoting: page?.dropped ?? false ? null : _noteOnItself,
          onGitHub: _onGitHub(stands),
          // What stands over its list, a file or a lens, is a step of its own
          // over it, as a file is over its tree: ← goes back to the list, or
          // from the list over it back to it, the sheet over it put away, as
          // the system's Back does once it has (A521).
          stays: shows != null,
          onBack: shows == null
              ? null
              : () {
                  _putSheetAway();
                  if (over) return _uncoverCode();
                  _fromPost ? _backToPost() : _upFromCode();
                },
          onTitle: null,
          title: review == null ? null : reviewTitleRunsOf(review),
          badges: closes,
          // How it closed, merged or closed (S291), unless its PR's state says
          // it, or which of its commits aren't on GitHub (S793), whole after
          // its project.
          kept:
              review == null ||
                  review.closed != null && (state?.state.over ?? false)
              ? null
              : reviewKeptOf(review),
          // Which review it is (L752), then its project, unless that's its
          // repository's own name. No chat: a page's bar names it once
          // (pages.md; page-bar/p1 A).
          detail: [
            ?page?.reviewName,
            if (projectName != null &&
                projectName.toLowerCase() !=
                    page?.reviewRepository?.toLowerCase())
              projectName,
          ].join(' · '),
          waits: _commitWaitsIn(ref, version)
              ? CommitWaits(onLetIn: _hold.letIn)
              : null,
        );
      },
    );
    // A check's log stands on a screen of its own (A750), its bar its check's, ←
    // back to the review's list, the one crossing into the other as the list does
    // into the log.
    final onLog = shows is ReviewChecksShows && stands != null;
    final logOf = switch (shows) {
      ReviewChecksShows(:final check) => _checksLeft.rowOf(
        check,
        stands?.checks,
      ),
      _ => null,
    };
    final bar = AnimatedSwitcher(
      duration: motion.medium,
      switchInCurve: Motion.curve,
      switchOutCurve: Motion.reverseCurve,
      child: onLog && !over && logOf != null
          ? _logBar(stands, logOf)
          : reviewBar,
    );
    Widget crossFading(Widget? child) => AnimatedSwitcher(
      duration: motion.medium,
      switchInCurve: Motion.curve,
      switchOutCurve: Motion.reverseCurve,
      layoutBuilder: (current, previous) =>
          Stack(fit: StackFit.expand, children: [...previous, ?current]),
      child: child,
    );
    // The pill's, through every file while the code shows one alone
    // (review-phone/p1 A), else through what it shows, as the desktop's.
    final (through, standing) = switch (shows) {
      ReviewFileShows(:final path) when review != null => (
        sectionsThrough(review, path),
        standingThrough(review, path, marked, front),
      ),
      _ => (sections, standingIn(sections, marked, front)),
    };
    // Its ‹ and ›: to the change left before or after, its file shown first
    // where the code shows another alone. With nothing left in this one, the
    // next file's first, which the pill counts from, isn't in front of you
    // yet: › goes to it.
    void stepBy(int by) {
      final at = standing.at?.id;
      final to = front == null && by > 0
          ? standing.at
          // Past those that share its box, as on the desktop.
          : stepIn(through, {...marked, ..._besides(at)}, at, by);
      if (to == null) return;
      final places = ref.read(reviewPlaceProvider(widget.page).notifier);
      if (shows case ReviewFileShows(:final path)) {
        final file = through
            .firstWhere((section) => section.changes.contains(to))
            .file;
        if (file.path != path) places.showFile(file.path);
      }
      places.go(to.id);
    }

    // Your open threads' lines, ringed, a tap opening their thread, and those
    // you'd begun a note on, a tap opening its box (A704).
    final lined = [
      ..._standingLines(),
      for (final (:note, :lines, growth: _, kept: _) in _begunOnLines())
        (note: note!, lines: lines),
    ];
    // Post review at the code's foot, back to its sheet you came from (A725).
    final inCode = shows != null && !over;
    final waitsForPost =
        review != null &&
        review.closed == null &&
        review.ofPull &&
        ReviewToPost.of(
          review,
          ref.watch(pageViewProvider(widget.page)).value?.thread ??
              const <PageEntry>[],
        ).waits;
    if (_wasInCode && !inCode || review != null && !waitsForPost) {
      _underPost = null;
    }
    if (!inCode || onLog) _underLog = null;
    _wasInCode = inCode;
    final backToPost = _fromPost && inCode;
    final sheetUp =
        _threadUp || _foundOutside != null || (_composing && _new != null);
    final overFoot = backToPost ? _phoneFootRoom : 0.0;
    final code = Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _CodeHead(
          tests: _testsHeadOf(shows),
          review: stands,
          onGitHub: _onGitHub(stands),
          now: ref.read(clockProvider).now(),
          onSince: ref
              .read(reviewPlaceProvider(widget.page).notifier)
              .showSince,
          shows: shows,
          sections: sections,
          marked: marked,
          language: _language,
          phone: true,
          reads: review == null ? null : (build) => _readsIn(sections, build),
          whole: review == null ? null : () => _wholeIn(sections),
          onBack: null,
          onMarkFile: _markFile,
          onMarkCommit: _markCommit,
          onMarkChanges: _mark,
        ),
        // A PR's reviewers under its Conversation's head (A787), opening in
        // once they're read.
        Fold(
          fades: true,
          child:
              shows is ReviewConversationShows &&
                  PullReviewers.standsIn(ref, widget.page)
              ? PullReviewers(page: widget.page)
              : null,
        ),
        Expanded(
          child: Stack(
            fit: StackFit.expand,
            children: [
              // One file's code fades in as the last one's goes, as on the
              // desktop (motion.md: another view fades in).
              crossFading(
                KeyedSubtree(
                  key: codeKey,
                  child: switch ((shows, stands)) {
                    // History lists the commits in the code's place.
                    (ReviewHistoryShows(:final commit), final review?) =>
                      _historyOf(
                        review,
                        commit,
                        threads: reviewThreads,
                        agent: agent,
                      ),
                    // A PR's Conversation in the code's place (S258).
                    (ReviewConversationShows(), final stands?) =>
                      _conversationOf(
                        stands,
                        reviewThreads,
                        agent,
                        comes: review == null,
                        noted: noted,
                        stopped: stopped,
                      ),
                    // The review's Tests in the code's place (A364).
                    (ReviewTestsShows(), final review?) => _testsOf(review),
                    // Its lens on its way (S224), as on the desktop.
                    _ => WaitsFor(
                      wait: lensWait,
                      chat: ofChat,
                      builder: (_) => _keptWhereItStands(
                        ReviewPhoneCode(
                          ground: palette.codeInks.ground,
                          comingOf: (path) => (
                            shown: _shownOf(path),
                            failed: _comingFailedOf(review, path),
                          ),
                          onFold: (fold, how) =>
                              unawaited(_openFold(fold, how)),
                          riseOf: _riseOf,
                          textOf: _textOf,
                          layout: _layout,
                          cursor: cursor,
                          wraps: ref.watch(codeWrapsProvider),
                          across: _phoneAcross,
                          scroll: _scroll,
                          lightOf: _lightOf,
                          diffOf: _diffOf,
                          language: _language,
                          // The server reads a file's code as it's shown (S161).
                          onShown: _shownFile,
                          marked: marksIn,
                          front: front,
                          // Room at its foot for the pill, as the desktop's
                          // keeps.
                          foot: ReviewPill.roomOf(context) + overFoot,
                          bright: review == null || shows == null
                              ? null
                              : brightOf(review, shows),
                          written: _writtenOf(review),
                          notes: lined,
                          taken: _newTaken,
                          sheetTop: _sheetTop,
                          replyOn: switch (widget.shows) {
                            PageNoteShows(:final note) when review != null =>
                              switch (_threadNamed(note)) {
                                final thread? => reviewThreadLinesOf(
                                  thread,
                                  review,
                                ),
                                null => null,
                              },
                            _ => null,
                          },
                          takenKind: _kindOf(review),
                          onMark: (change, marked) =>
                              _mark([..._sharedWith(change.id)], marked),
                          onDiff: (change, shows) =>
                              _showDiffs([change], shows),
                          onNote: _startNote,
                          onNoteWords: _noteWords,
                          quotes: _quotesNow(review),
                          onThread: _openThread,
                          onOpen: (fold) => unawaited(_open(fold)),
                          onPageLink: _openLink,
                        ),
                      ),
                    ),
                  },
                ),
              ),
              Positioned(
                left: 12,
                right: 12,
                bottom: 12,
                child: ShownFade(
                  shown:
                      backToPost &&
                      !sheetUp &&
                      MediaQuery.viewInsetsOf(context).bottom <= 0,
                  rest: const SizedBox.shrink(),
                  child: PostReviewButton(
                    page: widget.page,
                    wide: true,
                    onPress: _backToPost,
                  ),
                ),
              ),
              AnimatedPositioned(
                duration: motion.medium,
                curve: Motion.curve,
                left: 0,
                right: 0,
                bottom: ReviewPill.fromFootOf(context) + overFoot,
                child: Center(
                  child: ReviewPhonePill(
                    place: standing.place,
                    left: review == null ? 0 : standing.left,
                    aside: sheetUp,
                    onStep: stepBy,
                    onMarkAndGo: review == null || front == null
                        ? null
                        : () => _markAndGo(review, sections),
                  ),
                ),
              ),
            ],
          ),
        ),
      ],
    );
    final newLines = _new;
    final outside = _foundOutside;
    final Widget? sheet = switch (widget.shows) {
      _ when outside != null => ReviewFoundPeek(
        key: ValueKey(outside.place),
        place: outside.place,
        name: outside.name,
        read: () => readLogFile(outside.place, outside.commit),
        readLines: (read) => logFileLines(read, outside.commit),
        onClose: _putSheetAway,
      ),
      _ when _composing && newLines != null => _newNoteCard(
        key: const ValueKey('note'),
        agent: agent,
        element: _newElement(newLines),
        boxed: false,
      ),
      // GitHub's thread on a PR's lines (A197), or your note, in a GitHub
      // thread the review hasn't read too, by its number.
      PageNoteShows(:final note) => switch (_threadNamed(note)) {
        final thread => SheetThread(
          key: ValueKey(widget.shows),
          page: widget.page,
          note: thread?.note?.id ?? note,
          github: thread?.github == null ? null : thread,
          onShowVersion: () {},
          onBack: _toThreads,
        ),
      },
      PageList() || PageQuestionShows() => null,
    };
    // Find first (A658), over what the list holds.
    final found = stands == null
        ? list
        : ReviewListFind(
            page: widget.page,
            review: stands,
            checks: _checksLeft,
            list: list,
            onPick: _goTo,
            footRoom: stands.ofPull || stands.closed != null
                ? _phoneFootRoom
                : 0,
          );
    final listed = KeyedSubtree(
      key: const ValueKey('list'),
      // A PR's Post review over its foot (round 2's `pfoot`), Ask an agent
      // beside it while none holds it (A472), or a closed review's Reopen in
      // its place (S334).
      child: stands != null && (stands.ofPull || stands.closed != null)
          ? Stack(
              fit: StackFit.expand,
              children: [
                found,
                Positioned(
                  left: 12,
                  right: 12,
                  bottom: 12,
                  child: PhoneReviewFoot(
                    page: widget.page,
                    comes: review == null,
                  ),
                ),
              ],
            )
          : found,
    );
    // The list or the code, built here once for the wait over them, which
    // builds again alone as its chat's agent writes (A211); and the list
    // over the code, which stays under it as you left it (A500).
    final phoneBody = Stack(
      fit: StackFit.expand,
      children: [
        ExcludeSemantics(
          excluding: over,
          child: crossFading(
            shows == null
                ? listed
                : onLog
                ? KeyedSubtree(
                    key: const ValueKey('checks'),
                    child: _checkLogOf(stands, shows.check),
                  )
                : KeyedSubtree(key: const ValueKey('code'), child: code),
          ),
        ),
        IgnorePointer(
          ignoring: !over,
          child: crossFading(
            over
                ? ColoredBox(
                    key: const ValueKey('over'),
                    color: palette.page,
                    child: listed,
                  )
                : null,
          ),
        ),
      ],
    );
    return PopScope(
      // Back steps down before it leaves ([_phoneBack]).
      canPop:
          !_threadUp &&
          !_composing &&
          _foundOutside == null &&
          shows == null &&
          review?.scope == null,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) _phoneBack();
      },
      child: MentionsFor(
        chat: page?.chat,
        note: true,
        project: page?.project,
        child: ColoredBox(
          color: palette.page,
          child: Semantics(
            container: true,
            label: 'The review',
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                // Out of sight while its sheet takes all the room the
                // keyboard leaves, kept as it was until it comes back, as a
                // page's.
                ValueListenableBuilder(
                  valueListenable: _sheetTakesAll,
                  builder: (context, all, bar) =>
                      Fold(keeps: true, child: all ? null : bar),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [bar, const ScreenHeadRule()],
                  ),
                ),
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
                      WaitsFor(
                        wait: wait,
                        atOnce: waitsAtOnce,
                        chat: ofChat,
                        builder: (_) => stands == null
                            ? phoneBody
                            : ReviewFinds(
                                review: stands,
                                comes: review == null,
                                child: phoneBody,
                              ),
                      ),
                      Positioned(
                        top: 0,
                        left: 0,
                        child: ReviewStepsSaid(page: widget.page),
                      ),
                      Positioned.fill(
                        child: PageSheet(
                          onClose: _putSheetAway,
                          closesOnBack: !_composing || !_threadUp,
                          takesAll: _sheetTakesAll,
                          line: (sheet, moving) => SheetTop(
                            sheet: sheet,
                            moving: moving,
                            onTop: (top) {
                              if (mounted) _sheetTop.value = top;
                            },
                          ),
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
          ], before: was?.tree);
    final places = ref.read(reviewPlaceProvider(widget.page).notifier);
    final bar = CodePathBar(
      path: pathAt(file, side),
      symbols: symbols,
      declared: declared,
      tree: tree,
      // A team's unit's folder, its first, narrows the review to it
      // (A297), the file staying; once it's narrowed, it opens its menu.
      onUnit:
          review.ofTeam &&
              review.scope == null &&
              review.unitOf(file.folderKey) != null
          ? () => places.scopeTo(file.folderKey)
          : null,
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

  /// Whole file for the file in view, where the cursor stands, else the
  /// first of [sections] ([_wholeOf]).
  Widget _wholeIn(List<ReviewSection> sections) => ValueListenableBuilder(
    valueListenable: cursor.where,
    builder: (context, where, _) =>
        _wholeOf(where?.file ?? sections.firstOrNull?.file),
  );

  /// What [build] draws of whether the file in view is a Markdown one with a
  /// page, and whether it reads as it now, in the code's head.
  Widget _readsIn(
    List<ReviewSection> sections,
    Widget Function({required bool page, required bool reads}) build,
  ) => ValueListenableBuilder(
    valueListenable: cursor.where,
    builder: (context, where, _) {
      final file = where?.file ?? sections.firstOrNull?.file;
      final page = file != null && _pageIn(file) != null;
      return build(
        page: page,
        reads: page && ref.watch(reviewPagesProvider) == PageMode.read,
      );
    },
  );

  /// Whole file for [file], the file in view: an icon toggle beside Wrap
  /// (review.md, *Round 6*'s *Between changes*; page 93, rule 24),
  /// pressed while the file shows whole, on the raised
  /// ground as Wrap is, its tip saying what a click does, which shows the
  /// other ([_showWhole]); none for a file with no line to fold, binary or
  /// folded. On the phone too, its head's own.
  Widget _wholeOf(ReviewFile? file) {
    if (file == null ||
        file.binary ||
        file.folded ||
        !file.changes.any(
          (change) => firstAt(change, foldSideOf(file)) != null,
        )) {
      return const SizedBox.shrink();
    }
    final path = file.path;
    final whole = _whole.contains(path) && _wholeLeaving != path;
    return IconButtonGhost(
      glyph: Glyphs.unfold,
      label: wholeFileLabel,
      tip: whole ? showChangesTip : showWholeTip,
      pressed: whole,
      onPressed: () => _showWhole(path, !whole),
    );
  }

  /// Takes the code to the note the panel shows, as its pick asks (A196),
  /// a note's row's or one of GitHub's: to its lines ([_goToLines]), its
  /// card open under them, or to its file's pile, opened; one whose file
  /// left the review stands alone in the code's place, with no code to go
  /// to.
  void _goToShownNote() {
    if (widget.shows case PageNoteShows(:final note)) {
      _goToNote(note, again: _goToShownNote);
    }
  }

  /// Takes the code to [note]'s thread, wherever it stands, as
  /// [_goToShownNote] does, [again] going on once the file it's in shows.
  void _goToNote(String note, {required VoidCallback again}) {
    final found = _threadNamed(note);
    final review = ref.read(reviewScopedProvider(widget.page)).value;
    // A closed review's stands in the code's place, which has no code to
    // go to (S291).
    if (review?.closed != null) return;
    // One outdated piles at its file's foot, which the code goes to, its
    // pile open (A196); on the phone, it opens in the sheet alone.
    if (_pileFileOf(note) case final file?) {
      _movePile(file.path, open: true);
      return _goToPile(file, again: again, lands: _threadLands(note));
    }
    // One whose file left the review stands alone in the code's place.
    if (!_phone && _opensAlone(note)) return;
    final lines = found == null ? null : reviewThreadLinesOf(found, review);
    if (lines == null || review == null) return;
    _foldOverCode();
    _goToLines(
      lines,
      again: again,
      toFile: true,
      toThread: true,
      lands: _threadLands(note),
    );
  }

  /// Takes the code to what you clicked on Post's card (A725): a draft's or a
  /// reply's thread, its card opening, as its row in Threads does; a comment
  /// of a review begun on GitHub, on its lines, or its file.
  void _goToPosted(PostGoes goes) {
    if (_phone && !_fromPost) {
      final over = _postOver();
      setState(() => _underPost = over);
    }
    if (goes.note case final note?) return _pickThread(note);
    _foldBesideChat();
    _foldOverCode();
    final lines = goes.lines;
    if (lines == null) {
      return ref
          .read(reviewPlaceProvider(widget.page).notifier)
          .showFile(goes.path);
    }
    void go() => _standOn(lines, again: go);
    go();
  }

  /// How far down the code's view a row over [note]'s thread stands as the
  /// code goes to that thread, by the row's index (A708; [threadLandsAt]): its
  /// card whole, or at what's new in it, else at its foot. What's new is what
  /// was as the go first read it, as its card reads it once it shows. Null
  /// while its card was never laid out, which lands as any row does; and none
  /// on the phone, whose threads stand in its sheet.
  double? Function(int index)? _threadLands(String note) {
    if (_phone) return null;
    final id = ('thread', note);
    Object? news;
    return (index) {
      final at = _layout.indexOf(id);
      final measured = _layout.wholeOf(id);
      final card = _layout.cardIn(id);
      if (at == null ||
          measured == null ||
          card == null ||
          !_scroll.hasClients) {
        return null;
      }
      // As tall as it comes to stand, while it glides there from another look.
      final whole = math.max(
        measured,
        card.tall + ReviewThreadInline.cardTop + ReviewThreadInline.cardBottom,
      );
      final stands = card.stands;
      news ??= card.news;
      final over = _layout.offsetOf(at) - _layout.offsetOf(index);
      return threadLandsAt(
            whole,
            tall: _scroll.position.viewportDimension,
            under: _layout.metrics.top + cursor.keptOver,
            metrics: _layout.metrics,
            over: over,
            head: card.headTall,
            news: stands.where((each) => each.id == news).firstOrNull?.top,
          ) -
          over;
    };
  }

  /// Takes the code to the pile of outdated threads at [file]'s foot
  /// (A196): where the code shows it, at once; while its lines are on their
  /// way, to where they'll stand, and on once they come; else, the code
  /// not showing the file, it shows the file, and [again] goes on once it
  /// does.
  void _goToPile(
    ReviewFile file, {
    required VoidCallback again,
    double? Function(int index)? lands,
  }) {
    _onceShown = null;
    _onceRead = null;
    _onceWritten = null;
    // Its lines on their way, the pile under where they'll stand moves
    // down as they come: the code goes on to it once they have.
    if (_readingRowOf(file.path) case final reading?) {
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
      return _goToRow(CodeRowOf(pile), lands: lands);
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
  /// their last, under which its card opens. Nothing lights them as the code
  /// lands (L723): what stays there says where it is, a thread's card, or
  /// the cursor ([_standOn]).
  void _goToLines(
    CodeLines lines, {
    required VoidCallback again,
    bool toFile = false,
    bool toThread = false,
    double? Function(int index)? lands,
  }) {
    _onceShown = null;
    _onceRead = null;
    _onceWritten = null;
    final review = ref.read(reviewScopedProvider(widget.page)).value;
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
    if (_settled.where(shows).firstOrNull case final row?) {
      // Their first line, or a desktop thread's last, by its id (team/p23
      // A); the phone goes to the first.
      final to = toThread && !_phone
          ? _rows.lastWhere(shows, orElse: () => row)
          : _rows.firstWhere(shows, orElse: () => row);
      return _goToRow(CodeRowOf(to.id), lands: lands);
    }
    final file = review.files
        .where((file) => pathAt(file, lines.side) == lines.file)
        .firstOrNull;
    if (file == null) return;
    // Their file shows, its lines on their way (S224): the code goes to
    // where they'll stand, and on to them as they come.
    if (_readingRowOf(file.path) case final reading?) {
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

  /// What opens [review]'s PR on GitHub ([_opensPull]), where a closed PR's
  /// Conversation stays too (review/p7 A).
  VoidCallback? _onGitHub(Review? review) => _opensPull(ref, review);

  /// A closed review's code's place (S291; review/p7 A: "Opening it from
  /// Reviewed shows its threads, each with the lines it kept, as an
  /// outdated thread shows them"): the thread open, else its list's first
  /// ([ThreadsPlaced.first]), alone as a thread whose file left the review
  /// stands ([_aloneOf]; A306's answer 3), its card whole, its lines as its
  /// note keeps them at its top; nothing for one with none.
  Widget _closedOf(Review review, ThreadsPlaced threads) {
    final thread = threads.named(_threadOpen ?? threads.first);
    return KeyedSubtree(
      key: ValueKey(('closed', thread?.key)),
      child: thread == null
          ? ColoredBox(
              color: Palette.of(context).page,
              child: const SizedBox.expand(),
            )
          : _aloneOf(review, thread, kept: true),
    );
  }

  /// A thread alone in the code's place, given the window or docked
  /// (review.md, *Round 5*'s *Threads*; page 72's #threads-b): one whose
  /// file left the review, under the line that says so, its card whole, its
  /// lines as written at its top; or one on the review itself, its card
  /// alone; at the code's width, nothing of the code around it. A closed
  /// review's, [kept], stands so with no line over it: the review keeps
  /// its threads alone.
  Widget _aloneOf(Review review, ReviewThread thread, {bool kept = false}) {
    final palette = Palette.of(context);
    final now = ref.read(clockProvider).now();
    final left = kept
        ? null
        : reviewThreadLeftOf(
            thread,
            review,
            dayOf: (at) => dayLabel(at, now),
            // Its agent's own note's writer, by its name (S333).
            writer: switch (thread.note?.first) {
              final first? => writerNameOf(ref, first),
              null => null,
            },
          );
    return Semantics(
      container: true,
      label: 'The thread',
      child: ColoredBox(
        color: palette.page,
        child: SingleChildScrollView(
          padding: const EdgeInsets.symmetric(
            horizontal: _aloneSide,
            vertical: _aloneTop,
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              if (left case (:final who, :final why))
                _ThreadLeft(who: who, why: why),
              _cardOf(thread),
            ],
          ),
        ),
      ),
    );
  }

  /// The path bar over a thread alone in the code's place: its file's as
  /// its lines were written, its folders listing the review's; none for one
  /// on the review itself, on no file.
  Widget? _alonePathOf(Review review, ReviewThread thread) {
    final file = reviewThreadWrittenOf(thread)?.file ?? thread.github?.path;
    if (file == null) return null;
    final places = ref.read(reviewPlaceProvider(widget.page).notifier);
    return CodePathBar(
      path: file,
      tree: FilesTree.ofPaths([for (final each in review.files) each.path]),
      onFile: (path) {
        if (review.fileAt(path) != null) places.showFile(path);
      },
    );
  }

  /// Which test file the Tests view reads, for the code's head to say
  /// (A364).
  final _testsReading = TestsReading();

  /// Takes the code to [lines] as [_goToLines] does, [again] going on as
  /// there, and stands the cursor on the first of them, [offset] into it, as
  /// a click there puts it: a definition's or a usage's, a test's, those a
  /// commit wrote, or words found. What sends it there gives the code the
  /// keys, with which the cursor shows; the phone's code, which has none,
  /// marks its line alone.
  void _standOn(
    CodeLines lines, {
    required VoidCallback again,
    int offset = 0,
  }) {
    _goToLines(lines, again: again);
    final row = _layout.rows.where((row) => isIn(row, lines)).firstOrNull;
    // A page's blocks take no cursor; on the phone, which has none, one is
    // marked as a line is.
    if (row is CodeLine || _phone && row is CodeBlock) {
      cursor.put((row: row!.id, offset: row is CodeLine ? offset : 0));
    }
  }

  /// What the code's head says of the review's tests while [shows] is
  /// Tests, once read; none otherwise.
  ({ReviewTests tests, TestsReading reading})? _testsHeadOf(
    ReviewShows? shows,
  ) {
    if (shows is! ReviewTestsShows) return null;
    final tests = ref.watch(reviewScopedTestsProvider(widget.page));
    return tests == null ? null : (tests: tests, reading: _testsReading);
  }

  /// The review's Tests in the code's place (A364; review.md, *Tests as
  /// sentences*), once read: a row's mark reviews its test, a group's
  /// everything under it, a file's head's its file whole, and a row's ↗
  /// takes the code to its file at its call, the cursor on its line.
  Widget _testsOf(Review review) {
    final tests = ref.watch(reviewScopedTestsProvider(widget.page));
    if (tests == null) {
      return ColoredBox(color: Palette.of(context).surface);
    }
    return ReviewTestsView(
      key: const ValueKey(ReviewTestsView),
      review: review,
      tests: tests,
      reading: _testsReading,
      language: _language,
      textOf: _textOf,
      takesKeys: widget.expanded,
      onMark: (path, calls, marked) {
        final file = tests.files.where((each) => each.path == path).firstOrNull;
        if (file == null) return;
        _yours().markTests(widget.page, file, calls, marked: marked);
      },
      onMarkFile: _markFile,
      onOpenAt: (path, line, side) {
        final lines = (file: path, first: line, last: line, side: side);
        if (!_phone) _codeFocus.requestFocus();
        void go() => _standOn(lines, again: go);
        go();
      },
    );
  }

  /// A PR's Conversation in the code's place (S258; review.md, *The
  /// list*), its threads on the review itself at its top, each standing as
  /// the code's do (review-threads/p1 A): open while not resolved, else on
  /// its line but while you're in it; and Note's box first while it's
  /// written (review.md, *Note*); a review's link to one of GitHub's
  /// threads takes the code to its lines ([_goToGitHubThread]).
  Widget _conversationOf(
    Review review,
    List<ReviewThread> threads,
    String? agent, {
    required bool comes,
    required bool noted,
    required bool stopped,
    Widget? over,
  }) {
    final panel = ref.read(sidePanelProvider.notifier);
    return ReviewConversation(
      review: review,
      // It comes with its notes, which stand at its top, so that nothing
      // moves under them.
      comes: comes && (review.github == null || !noted),
      stopped: stopped,
      over: over,
      // On the phone, one opens in the page's sheet, from the list.
      newNoteFocus: _focus,
      noting: _composing && _newOnItself,
      top: [
        if (_composing && _newOnItself)
          KeyedSubtree(
            key: const ValueKey(('itself', 'new')),
            child: _newInListOf(agent),
          ),
        // What you'd begun on the PR itself (A704).
        for (final begun in ref.watch(reviewBegunRowsProvider(widget.page)))
          if (begun.place == ReviewThreadPlace.conversation)
            KeyedSubtree(
              key: ValueKey(('itself', begun.note.key)),
              child: _begunFoldOf(begun),
            ),
        for (final thread in threads)
          if (thread case ReviewThread(
            github: null,
            :final note?,
          ) when !_phone && onReviewItself(note.path))
            // Folded to its line, or its card, gliding to its height as one
            // cross-fades into the other (motion.md).
            KeyedSubtree(
              key: ValueKey(('itself', note.id)),
              child: CardShift(
                child: note.open || note.id == _threadOpen
                    ? KeyedSubtree(
                        key: const ValueKey('card'),
                        child: Padding(
                          padding: const EdgeInsets.only(
                            top: ReviewThreadInline.cardTop,
                            bottom: ReviewThreadInline.cardBottom,
                          ),
                          child: _cardOf(thread, stands: true),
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
      // A thread stands on lines, which come with its files.
      onThread: comes ? null : _openGitHubThread,
      onNoted: (note) => unawaited(_showNoted(note)),
    );
  }

  /// What the code's place shows of [early], what came of the review before
  /// its files: the log of a pull request's check where you picked it, else its
  /// conversation, where it opens [whole], as on the desktop, or you picked
  /// it. Nothing where you had left a file's code: that comes with its files.
  static ReviewShows? _earlyShowsOf(
    Review early,
    ReviewPlace place, {
    required bool whole,
  }) {
    if (!early.ofPull) return null;
    return switch (place.shows) {
      final ReviewConversationShows conversation => conversation,
      final ReviewChecksShows checks when whole || checks.check != null =>
        checks,
      null when whole => const ReviewConversationShows(),
      _ => null,
    };
  }

  /// Opens [thread], one of GitHub's a review in Conversation links to, as
  /// its row in Threads does (A197; review.md, *The list*: "each comment on
  /// lines linking to its thread"): inline at its lines, the code going
  /// there, in its file's pile, or alone in the code's place. On the phone,
  /// the code goes to its lines, as it did before threads stood inline
  /// (A190), and the thread opens in the page's sheet over it.
  void _openGitHubThread(ReviewGitHubThread thread) {
    _staysOnThreads();
    final key = _keyOf(gitHubThreadKey(thread.id));
    if (_phone) {
      final lines = reviewThreadLinesOf(
        ReviewThread.ofGitHub(thread),
        ref.read(reviewShownProvider(widget.page)).value,
      );
      if (lines != null) {
        void go() => _goToLines(lines, again: go);
        go();
      }
      return _openThread(key);
    }
    _pickThread(key);
  }

  /// History in the code's place (A154), [commit] open in it, by its id
  /// ([ReviewCommit.id]), the newest for none: a commit opens in place,
  /// Review its changes makes it the lens, and Go to it in this review
  /// takes the code to its lines, the cursor on the first of them. Given the
  /// window or docked, a note on a commit's lines opens under them, as
  /// [threads] of that commit's lines do, a new one's box for [agent]
  /// (A296).
  Widget _historyOf(
    Review review,
    String? commit, {
    List<ReviewThread> threads = const [],
    String? agent,
  }) {
    final places = ref.read(reviewPlaceProvider(widget.page).notifier);
    final words = _newWords(_kindOf(review));
    return ReviewHistory(
      review: review,
      open: commit,
      phone: _phone,
      onOpen: (commit) => places.showHistory(commit: commit),
      onReview: places.showCommit,
      // A note on its lines, as the review's code writes one: from the
      // phone's long press, its box in the sheet (review.md, *The phone*).
      onNote: (lines, at, text, {words}) {
        if (!_phone) _codeFocus.requestFocus();
        _startNote(lines, at: at, text: text, words: words);
      },
      // As Code marks them ([_quotesNow]).
      quotesOf: (commit, file) => [
        if (words case final words? when _composing)
          if (_newLinesAt(commit) case final lines?)
            (lines: lines, words: words),
        for (final (:note, :lines) in _historyNotes(commit, file, threads))
          for (final thread in threads)
            if (thread.key == note && _cardOpen(thread))
              if (thread.note?.quoted case final words?)
                (lines: lines, words: words),
      ],
      // The lines its new note takes while it's written, as the review's
      // code has them, which Shift and a click widen (A358).
      takenOf: (commit) => _composing ? _newLinesAt(commit) : null,
      composing: _composing,
      takenKind: _kindOf(review),
      threadsOf: _phone
          ? null
          : (commit, file) => _historyThreads(commit, file, threads),
      threadOf: (thread) => _inlineOf(thread, agent: agent),
      // On the phone, its threads' lines ringed, a tap opening them, as
      // the review's code's are.
      notesOf: _phone
          ? (commit, file) => [
              ..._historyNotes(commit, file, threads),
              for (final (:note, :lines, growth: _, kept: _) in _begunAt(
                commit,
              ))
                if (lines.file == pathAt(file, lines.side))
                  (note: note!, lines: lines),
            ]
          : null,
      onThread: _openThread,
      onLink: _readLink,
      // As the review stands now, whichever end of the commit named it.
      onLinked: (to, lands) => _showLinked(to, CodeSide.head, lands: lands),
      // The lines the commit wrote, found again each time it goes on, as
      // its file's lines come once it shows (S224), and their commits after
      // them (S517): before, its change's.
      onGoTo: (commit, path) {
        void go() {
          final now = ref.read(reviewScopedProvider(widget.page)).value;
          if (now == null) return;
          final lines = goToLinesOf(
            now,
            now.commitOf(commit.key) ?? commit,
            path,
          );
          if (lines != null) _standOn(lines, again: go);
          // Its lines in, who wrote them on their way: on to the commit's
          // own once they come.
          if (reviewFileOf(now, path) case final file?
              when file.linesIn && !now.written.knows(file)) {
            _onceWritten = (
              path: file.path,
              again: go,
              read: _reads.begin(#onceWritten),
            );
          }
        }

        if (!_phone) _codeFocus.requestFocus();
        go();
      },
      folderHeadOf: (folder) => ReviewFolderHead(
        key: ValueKey(('history', folder.key)),
        review: review,
        folder: folder,
      ),
    );
  }

  /// The threads under [file] of [commit] in History (A296), each by its
  /// note and its lines as written: each of [threads] written on its lines
  /// at the commit, or at its first parent on lines that take in one the
  /// commit removed, none on lines it kept alone, which History shows at
  /// the commit.
  List<({String note, CodeLines lines})> _historyNotes(
    ReviewCommit commit,
    ReviewFile file,
    List<ReviewThread> threads,
  ) {
    final parent = commit.parents.firstOrNull;
    final removed = {
      for (final change in file.changes)
        for (final line in change.lines)
          if (line.kind == ReviewLineKind.removed) ?line.oldLine,
    };
    CodeLines? linesAt(PageNote note) {
      final side = note.address == commit.sha
          ? CodeSide.head
          : note.address == parent && parent != null
          ? CodeSide.base
          : null;
      final lines = reviewLinesOf(note.path);
      if (side == null || lines == null || lines.file != pathAt(file, side)) {
        return null;
      }
      if (side == CodeSide.base &&
          !removed.any((line) => line >= lines.first && line <= lines.last)) {
        return null;
      }
      return (
        file: lines.file,
        first: lines.first,
        last: lines.last,
        side: side,
      );
    }

    return [
      for (final thread in threads)
        if (thread.note case final note?)
          if (linesAt(note) case final lines?) (note: thread.key, lines: lines),
    ];
  }

  /// The threads inline under [file] of [commit] in History, as
  /// [_historyNotes] has them, those not resolved standing open
  /// (review-threads/p1 A); and a new note's box written there while it's
  /// written or folds away.
  List<CodeThreadAt> _historyThreads(
    ReviewCommit commit,
    ReviewFile file,
    List<ReviewThread> threads,
  ) {
    final byKey = {for (final thread in threads) thread.key: thread};
    return [
      for (final (:note, :lines) in _historyNotes(commit, file, threads))
        (
          note: note,
          lines: lines,
          growth: _growthOf(note, stands: reviewThreadOpen(byKey[note]!)),
          kept: true,
        ),
      ..._begunAt(commit),
      if (_newLinesAt(commit) case final lines?)
        (note: null, lines: lines, growth: _growthOf(null), kept: _newKept()),
    ];
  }

  /// The lines of a new note written at [commit], as History shows them: at
  /// its sha on their head, at its first parent's on their base (A296);
  /// none for none, or for one written elsewhere. As written, wherever a
  /// commit since moved them ([_placeNew]).
  CodeLines? _newLinesAt(ReviewCommit commit) =>
      _new == null ? null : _writtenAt(_newOn, commit);

  /// The lines a new note is [on] where it was written at [commit], as
  /// [_newLinesAt] says.
  static CodeLines? _writtenAt(NoteOn? on, ReviewCommit commit) {
    if (on == null) return null;
    final parent = commit.parents.firstOrNull;
    final side = on.at == commit.sha
        ? CodeSide.head
        : on.at == parent && parent != null
        ? CodeSide.base
        : null;
    return side == on.lines.side ? on.lines : null;
  }

  /// The rows of the notes you've begun at [commit], as History shows its
  /// lines (A704).
  List<CodeThreadAt> _begunAt(ReviewCommit commit) => [
    for (final (:note, :on, lines: _, place: _, file: _) in _begunRows)
      if (_writtenAt(on, commit) case final lines?)
        (
          note: note.key,
          lines: lines,
          growth: kAlwaysDismissedAnimation,
          kept: true,
        ),
  ];

  /// Whether the code shows every change of [file], as its own view does:
  /// each in its lines, in its divider, or in its folded file's.
  bool _showsWhole(ReviewFile file) => file.changes.every(
    (change) => _rows.any(
      (row) => switch (row) {
        CodeLine(change: final shown?) => shown.id == change.id,
        CodeBlock(:final changes) => changes.any(
          (shown) => shown.id == change.id,
        ),
        CodeReviewed(change: final shown) => shown.id == change.id,
        CodeFoldedFile(:final changes) => changes.any(
          (shown) => shown.id == change.id,
        ),
        _ => false,
      },
    ),
  );
}

/// The lenses on the review's bar, side by side, each with the least it
/// stands at: short of room for both whole, each has half of it, or its
/// least where that's more, the other giving the rest (A513).
class _BarLenses extends StatelessWidget {
  const _BarLenses(this.lenses);

  final List<({double least, Widget lens})> lenses;

  static const _gap = 6.0;

  @override
  Widget build(BuildContext context) {
    if (lenses case [final one]) return one.lens;
    return WidthBuilder(
      builder: (context, width) {
        final room = width - _gap * (lenses.length - 1);
        final leasts = lenses.fold(0.0, (sum, each) => sum + each.least);
        return Row(
          mainAxisSize: MainAxisSize.min,
          spacing: _gap,
          children: [
            for (final (:least, :lens) in lenses)
              ConstrainedBox(
                constraints: BoxConstraints(
                  maxWidth: math.max(
                    0,
                    math.min(
                      room - (leasts - least),
                      math.max(room / lenses.length, least),
                    ),
                  ),
                ),
                child: lens,
              ),
          ],
        );
      },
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

  /// The room at its ends, and between its words and its count.
  static const _side = 9.0;
  static const _gap = 6.0;

  /// How wide it stands at the least, its words cut to nothing but their
  /// ellipsis and its [count] whole after them (A513).
  static double leastOf(BuildContext context, int? count) =>
      2 * _side +
      lineWidthOf(context, '…', style: const TextStyle(fontSize: _size)) +
      _gap +
      lineWidthOf(
        context,
        '${count ?? 0}',
        style: const TextStyle(fontSize: _size, fontWeight: FontWeight.w600),
      );

  static const _size = FontSizes.xs;

  @override
  Widget build(BuildContext context) {
    final palette = Palette.of(context);
    final count = this.count;
    return Control(
      says: ControlSays.label,
      label: count == null ? label : '$label, $count',
      toggled: on,
      onTap: onTap,
      least: 0,
      child: Container(
        height: 26,
        padding: const EdgeInsets.symmetric(horizontal: _side),
        decoration: BoxDecoration(
          color: on ? palette.hoverRaised : null,
          borderRadius: BorderRadius.circular(Radii.round),
          border: Border.all(color: palette.line2),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          spacing: _gap,
          children: [
            // Cut short while the panel grows to the window.
            Flexible(
              child: Text(
                label,
                maxLines: 1,
                softWrap: false,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(fontSize: _size, color: palette.ink2),
              ),
            ),
            ShownFade(
              shown: count != null,
              child: Text(
                '${count ?? 0}',
                style: TextStyle(
                  fontSize: _size,
                  fontWeight: FontWeight.w600,
                  color: palette.ink,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// The pull request whose review [asked] waits for, as its project's list
/// last told it, for what its row knows to stand from the click (design page
/// 138, *At the click*). Null for a chat's review, for a row that list
/// doesn't hold, and with a server that tells no steps, whose one line stands.
PullRequest? pullAskedOf(WidgetRef ref, ReviewAsked? asked) => switch (asked) {
  ReviewAsked(pull: final number?, project: final project?)
      when ref.read(backendProvider).tellsReviewSteps ?? true =>
    ref
        .read(pullRequestsKeptProvider)[project]
        ?.rows
        .where((pull) => pull.number == number)
        .firstOrNull,
  _ => null,
};

/// The review of [pull] at the click, its server yet to say which page it's
/// on ([ReviewAsked]; design page 138, *At the click*): what its row knows,
/// its title, its number, its author and its checks, and its steps, drawn as
/// [ReviewPane] draws them until its files are in, so that nothing moves as
/// the review takes its place. On the phone its list alone, under its
/// screen's bar.
class PullOpening extends HookConsumerWidget {
  const PullOpening({
    super.key,
    required this.asked,
    required this.pull,
    this.expanded = false,
    this.onBack,
    this.backTip = 'Back',
  });

  final ReviewAsked asked;
  final PullRequest pull;
  final bool expanded;
  final VoidCallback? onBack;
  final String backTip;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final palette = Palette.of(context);
    final phone = FormFactor.of(context) == FormFactor.phone;
    final lost = ref.watch(serverReachProvider.select((reach) => reach.lost));
    final still = useMemoized(
      () => lost ? ref.read(clockProvider).now() : null,
      [lost],
    );
    final steps = ReviewStepsNow.asked(asked.at, still: still);
    final kept = ref.watch(sideWidthsProvider.select((all) => all.reviewList));
    final width = useMemoized(() => ValueNotifier(kept), [kept]);
    useEffect(() => width.dispose, [width]);
    final beside = useMemoized(ListBeside.new);
    final turns = useState(0);
    final repository = ref
        .read(pullRequestsKeptProvider)[asked.project]
        ?.repository;
    // Of no page yet, its number alone read of it.
    final stands = Review(
      page: const PageId(0),
      source: ReviewSource.pr,
      url: 'https://github.com/$repository/pull/${pull.number}',
      title: pull.title,
      branch: '',
      baseBranch: '',
      base: '',
      head: '',
      state: ReviewState(head: ''),
    );
    final keyed = useValueListenable(asked.picked) ?? ReviewKey.threads;
    final list = ReviewListOpening(
      review: stands,
      chosen: keyed,
      onKey: (key) => asked.picked.value = key,
      checks: pull,
      steps: ReviewSteps(
        steps: steps,
        where: phone ? ReviewStepsIn.phone : ReviewStepsIn.list,
      ),
    );
    if (phone) {
      return Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          IgnorePointer(
            child: ReviewFindBox(
              hint: keyed == ReviewKey.checks
                  ? findACheck
                  : ReviewListFind.hint,
              words: '',
              onChanged: (_) {},
            ),
          ),
          Expanded(child: list),
        ],
      );
    }
    final least = reviewListLeastIn(
      context,
      stands,
      waiting: 0,
      open: 0,
      checks: pull,
    );
    void turnList(bool shown) {
      beside.chosen = !shown;
      turns.value++;
    }

    return ColoredBox(
      color: palette.page,
      child: Semantics(
        container: true,
        label: 'The review',
        child: WidthBuilder(
          builder: (context, room) {
            beside.layIn(
              room,
              list: math.max(kept, least),
              scaler: MediaQuery.textScalerOf(context),
              expanded: expanded,
            );
            final holds = beside.beside ?? expanded;
            final shown = beside.chosen ?? holds;
            final code = Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                _CodeHead(
                  review: stands,
                  author: pull.author,
                  onGitHub: _opensPull(ref, stands),
                  now: ref.read(clockProvider).now(),
                  shows: const ReviewConversationShows(),
                  sections: const [],
                  marked: const {},
                  onBack: null,
                  onMarkFile: (_, _) {},
                  onMarkCommit: (_, _) {},
                  onMarkChanges: (_, _) {},
                ),
                Expanded(
                  child: ReviewConversation(
                    review: stands,
                    comes: true,
                    over: shown
                        ? null
                        : ReviewOverTalk(
                            steps: steps,
                            review: stands,
                            onAgain: null,
                            onOpen: () => turnList(shown),
                          ),
                  ),
                ),
              ],
            );
            return Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                AcrossPane(
                  child: PageBar(
                    page: null,
                    chatName: null,
                    shown: null,
                    expanded: expanded,
                    changes: 0,
                    canSee: false,
                    noting: false,
                    threads: 0,
                    listOpen: false,
                    onSeen: null,
                    onNoting: null,
                    onList: null,
                    onBack: onBack,
                    backTip: backTip,
                    listShown: shown,
                    onShownList: () => turnList(shown),
                    onTitle: null,
                    toSend: 0,
                    title: titleRunsOf(pull.title),
                    state: switch (asked.project) {
                      final project? => pullChipOf(
                        context,
                        ref,
                        PullOfProject(project, pull.number),
                        number: pull.number,
                      ),
                      null => null,
                    },
                    onGitHub: _opensPull(ref, stands),
                    // Its row's, which open once its page is known.
                    postWidth: PostReviewButton.widthIn(context),
                    badges: closesBadgesOf(
                      context,
                      pull.closes,
                      now: ref.read(clockProvider).now(),
                      onOpen: null,
                    ),
                    comes: true,
                  ),
                ),
                Expanded(
                  child: ClipRect(
                    child: Row(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        ListColumn(
                          width: width,
                          least: least,
                          glides: beside.glides,
                          list: holds && shown ? list : null,
                        ),
                        Expanded(child: !holds && shown ? list : code),
                      ],
                    ),
                  ),
                ),
              ],
            );
          },
        ),
      ),
    );
  }
}

/// What opens [review]'s PR on GitHub, in the browser, as its row in its
/// project's list does (L753); null for a review of no PR.
VoidCallback? _opensPull(WidgetRef ref, Review? review) => switch (review) {
  Review(ofPull: true, :final url?) => () => unawaited(
    ref.read(launchLinkProvider)(
      Uri.parse(url),
      mode: LaunchMode.externalApplication,
    ),
  ),
  _ => null,
};

/// The room at a thread alone's sides, and over and under it, in the
/// code's place (round 5's `.tplace`).
const _aloneSide = 26.0;
const _aloneTop = 18.0;

/// What a thread alone in the code's place says over its card, its file no
/// longer in the review (round 5's `.tplace .gone`; [reviewThreadLeftOf]):
/// the file crossed out, [who] wrote it and when, then [why] its lines
/// stand as written, on the surface's ground.
class _ThreadLeft extends StatelessWidget {
  const _ThreadLeft({required this.who, required this.why});

  final String who;
  final String why;

  @override
  Widget build(BuildContext context) {
    final palette = Palette.of(context);
    return Container(
      constraints: const BoxConstraints(minHeight: 30),
      margin: const EdgeInsets.only(bottom: 12),
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
      decoration: BoxDecoration(
        color: palette.surface,
        borderRadius: BorderRadius.circular(Radii.card),
      ),
      child: Row(
        spacing: 8,
        children: [
          Glyph(Glyphs.gone, size: 13, color: palette.ink3),
          Flexible(
            child: Text.rich(
              TextSpan(
                children: [
                  TextSpan(
                    text: who,
                    style: TextStyle(
                      fontWeight: FontWeight.w500,
                      color: palette.ink2,
                    ),
                  ),
                  TextSpan(text: ' $why'),
                ],
              ),
              style: TextStyle(fontSize: FontSizes.s, color: palette.ink3),
            ),
          ),
        ],
      ),
    );
  }
}

/// The code's head (round 2's `.cd-h`), as tall as the margin's: docked, ‹
/// back to the list first; a file's path, what happened to it and how many
/// of its changes are left, with its mark, Mark file reviewed ([_HeadMark]);
/// a commit's subject and sha, with its own; a unit's name and its file, or
/// how many it holds, with its own (S131; round 3's `.cd-h`); Since your
/// review's commits, or those Landed since main; All changes; or History,
/// with how many commits it lists and the days they span (A135). On the
/// [phone] (A103; round 2's pcode head), 36 tall: the file's name alone,
/// then how many changes it shows, and its mark, the check a narrow head has
/// on the desktop (A504).
/// What Whole file is called, its toggle's label (round 5's `.cv-seg`;
/// page 93's `.wf`).
const wholeFileLabel = 'Whole file';

/// What Whole file's tip says a click does: show the file whole, or its
/// changes alone again (page 93, rule 24).
const showWholeTip = 'Show the whole file';
const showChangesTip = 'Show only the changes';

/// What ↑ and ↓ in the path bar say they do (page 93's `#code-g`).
const previousChangeTip = 'Previous change, including reviewed ones';
const nextChangeTip = 'Next change, including reviewed ones';

/// What the head says of a thread alone in the code's place, its file no
/// longer in the review (page 72's #threads-b).
const notInReview = 'no longer in this review';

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
    this.whole,
    this.steps,
    this.reads,
    this.onSince,
    this.alone,
    this.tests,
    this.author,
    this.onGitHub,
    this.reviewers,
  });

  final Review? review;

  /// A PR's reviewers, at the end of its Conversation's head (A787; page 156's
  /// `.rws`), whose words are cut first, as far as its name; none on the phone,
  /// which has them on a line of their own.
  final Widget? reviewers;

  /// Opens the review's PR on GitHub, from its number in Conversation's head
  /// (L753); null for one of no PR.
  final VoidCallback? onGitHub;

  /// Who opened its pull request, whom Conversation's head names until
  /// GitHub says who spoke there.
  final String? author;

  /// The review's tests, as the Tests view's head says them (A364; page
  /// 94's `.tvh`): what they add and change and their files, then the file
  /// the view reads, its place among them, and ↑ and ↓ to the next.
  final ({ReviewTests tests, TestsReading reading})? tests;

  /// A thread alone in the code's place (review.md, *Round 5*'s
  /// *Threads*; page 72's #threads-b): the [path] bar of its file as its
  /// lines were written, saying it's no longer in this review, with none
  /// of the code's buttons; none for one on the review itself, on no file.
  final ({Widget? path})? alone;

  /// Whole file, for the file in view, an icon toggle before Wrap
  /// (review.md, *Round 6*'s *Between changes*).
  final Widget Function()? whole;

  /// ↑ and ↓, which step through every change of the file in view, before
  /// Whole file (page 93, rule 11), where the head has room for words
  /// ([_wordsFromIn]); none on the phone.
  final Widget Function()? steps;

  /// What it draws of the file in view, one Markdown with a page (design page
  /// 143): Read and Markdown, before ↑ and ↓, and Wrap, which a page has no use
  /// for.
  final Widget Function(
    Widget Function({required bool page, required bool reads}) build,
  )?
  reads;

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

  /// Marks the file or the commit it shows reviewed, whole, or, with its
  /// second false, takes its marks back.
  final void Function(String path, bool marked) onMarkFile;
  final void Function(String commit, bool marked) onMarkCommit;

  /// Marks the changes it names reviewed, a unit's left (S131), or takes
  /// their marks back.
  final void Function(List<String> changes, bool marked) onMarkChanges;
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
    ({String what, ValueChanged<bool> onMark})? mark;
    ({int? count, VoidCallback onPressed})? news;
    ({String words, VoidCallback onPressed})? link;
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
            // A renamed one's status says why it shows no lines.
            if (file?.binary ?? false) binaryFile,
            if (file?.uncommitted ?? false) notCommitted,
            counts,
          ].join(' · '),
        );
        mark = (what: 'file', onMark: (marked) => onMarkFile(path, marked));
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
        mark = (
          what: 'commit',
          onMark: (marked) => onMarkCommit(commit?.key ?? key, marked),
        );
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
        mark = (
          what: 'unit',
          onMark: (marks) => onMarkChanges([
            for (final change in all)
              if (marked.contains(change.id) != marks) change.id,
          ], marks),
        );
      case ReviewSinceShows():
        final count = review?.state.since.length ?? 0;
        what = (
          name: 'Since your review',
          style: strong.copyWith(fontFamily: Fonts.ui),
          rest: '${countLabel(count, 'commit')} · $counts',
        );
      case ReviewLandedShows():
        final count = review?.landed.length ?? 0;
        what = (
          name: 'Landed since ${review?.baseBranch ?? 'main'}',
          style: strong.copyWith(fontFamily: Fonts.ui),
          rest: '${countLabel(count, 'commit')} · $counts',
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
            countLabel(commits.length, 'commit'),
            ?notOnGitHubLabel(review?.state.notOnGitHub.length ?? 0),
            if (pushes > 0) countLabel(pushes, 'force push', 'force pushes'),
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
      // What the review's tests add and change, and their files (A364;
      // page 94's `.tvh`).
      case ReviewTestsShows():
        what = (
          name: 'Tests',
          style: strong.copyWith(fontFamily: Fonts.ui),
          rest: switch (tests) {
            (:final tests, reading: _) => testsHeadOf(tests),
            null => '',
          },
        );
      case ReviewConversationShows():
        what = (
          name: 'Conversation',
          style: strong.copyWith(fontFamily: Fonts.ui),
          rest: switch (talkersOf(review?.github)) {
            [] => author ?? '',
            final people => namesLabel(people),
          },
        );
        if ((pullNumberOf(review?.url), onGitHub) case (
          final number?,
          final onGitHub?,
        )) {
          link = (words: '#$number on GitHub', onPressed: onGitHub);
        }
      // A check's log stands over it, its own head at its top.
      case ReviewChecksShows() || null:
        what = null;
    }
    // History, Conversation and Checks stand in the code's place, with no code
    // to wrap nor a file to open.
    final codeless =
        shows is ReviewHistoryShows ||
        shows is ReviewConversationShows ||
        shows is ReviewChecksShows ||
        shows is ReviewTestsShows;
    final onBack = this.onBack;
    if (alone case (:final path)) {
      return _framed(
        context,
        Row(
          spacing: 8,
          children: [
            if (path != null) ...[
              Flexible(flex: 3, child: path),
              Flexible(
                child: Text(
                  notInReview,
                  maxLines: 1,
                  softWrap: false,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(fontSize: FontSizes.s, color: palette.ink3),
                ),
              ),
            ],
          ],
        ),
      );
    }
    final wordsFrom = _wordsFromIn(context);
    return _framed(
      context,
      LayoutBuilder(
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
                  // A file's name after its mark, where the phone's head
                  // stands in the path bar's place (review.md, *File
                  // icons*).
                  : _ledByMark(
                      shows,
                      WholeLine(
                        child: Text.rich(
                          TextSpan(
                            children: [
                              TextSpan(text: what.name, style: what.style),
                              const TextSpan(text: '  '),
                              if (link case final link?) ...[
                                AmongWords(
                                  alignment: PlaceholderAlignment.baseline,
                                  baseline: TextBaseline.alphabetic,
                                  child: _HeadLink(
                                    link.words,
                                    onPressed: link.onPressed,
                                  ),
                                ),
                                if (what.rest.isNotEmpty)
                                  const TextSpan(text: ' · '),
                              ],
                              TextSpan(text: what.rest),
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
                    ),
            ),
            // Wrap, then its button, its icon alone where the code is
            // narrow, as docked beside its threads; History has no code to
            // wrap, nor a file to open.
            // ↑ and ↓ through the file's changes, where the head keeps the
            // action's words ([_wordsFromIn]); narrower, they go first, and
            // Whole file, Wrap, the pill and j, k step on (A360's
            // question). Then Whole file.
            if (steps case final steps?
                when what != null && !codeless && room.maxWidth >= wordsFrom)
              _pastSwitch(context, steps(), room: room.maxWidth),
            if (whole case final whole? when what != null && !codeless)
              room.maxWidth >= wordsFrom && steps != null
                  ? whole()
                  : _pastSwitch(context, whole(), room: room.maxWidth),
            if (what != null && !codeless)
              switch (reads) {
                final reads? => reads(
                  ({required page, required reads}) =>
                      CodeWrapButton(phone: phone, onPage: reads),
                ),
                null => CodeWrapButton(phone: phone),
              },
            if (vsCode case final vsCode? when !codeless)
              VsCodeButton(link: vsCode.link, line: vsCode.line),
            // Reading, its file and its place, and ↑ and ↓ (page 94's
            // `.rd`).
            if (tests case (
              tests: _,
              :final reading,
            ) when shows is ReviewTestsShows)
              Flexible(
                flex: TextSize.larger(context) ? 1 : 0,
                child: TestsReadingHead(reading: reading),
              ),
            if (reviewers case final reviewers?
                when shows is ReviewConversationShows && what != null)
              ConstrainedBox(
                constraints: BoxConstraints(
                  maxWidth: math.max(
                    0,
                    room.maxWidth -
                        lineWidthOf(context, what.name, style: what.style) -
                        _afterName,
                  ),
                ),
                child: reviewers,
              ),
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
            // What shows holds changes once they're read (S224).
            if (mark case (:final what, :final onMark) when all.isNotEmpty)
              _HeadMark(
                // Another view's is another mark, which never crosses into
                // this one's.
                key: ValueKey(shows),
                what: what,
                reviewed: left == 0,
                worded: room.maxWidth >= wordsFrom,
                onMark: onMark,
              ),
          ],
        ),
      ),
    );
  }

  /// [child] as the head stands, as tall as the margin's, its line under
  /// it.
  Widget _framed(BuildContext context, Widget child) => Container(
    height: phone ? TextSize.box(context, _phoneHeight) : marginHead,
    padding: phone
        ? const EdgeInsets.symmetric(horizontal: 14)
        : EdgeInsets.fromLTRB(onBack == null ? 16 : 6, 0, 12, 0),
    decoration: BoxDecoration(
      border: PixelBorder.of(
        context,
        bottom: BorderSide(color: Palette.of(context).line),
      ),
    ),
    child: child,
  );

  /// [after], with Read and Markdown before it where the file in view is a
  /// Markdown one, their words where a head [room] wide has the room for them
  /// past what it holds of any file: one piece of the head, so that any other
  /// file's stands as it did.
  Widget _pastSwitch(
    BuildContext context,
    Widget after, {
    required double room,
  }) {
    final reads = this.reads;
    if (reads == null) return after;
    final worded =
        room >= _wordsFromIn(context) + ReviewPageSwitch.widthIn(context);
    return Flex(
      direction: Axis.horizontal,
      mainAxisSize: MainAxisSize.min,
      children: [
        reads(
          ({required page, required reads}) => page
              ? Padding(
                  padding: EdgeInsets.only(right: worded ? 12 : 8),
                  child: ReviewPageSwitch(worded: worded),
                )
              : const SizedBox.shrink(),
        ),
        after,
      ],
    );
  }

  /// How wide the code's head is at the least under [context] for its button's
  /// words, and for ↑ and ↓ ([steps]).
  static double _wordsFromIn(BuildContext context) =>
      TextSize.wordsFrom(context, 400);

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

  /// The room between a view's name, whole, and what stands at its head's end.
  static const _afterName = 16.0;
}

/// A link among the words of the code's head, underlined as a message's are,
/// its words' ink darker while the pointer rests on it, or the keyboard is on
/// it ([Control]).
class _HeadLink extends StatelessWidget {
  const _HeadLink(this.words, {required this.onPressed});

  final String words;
  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) {
    final palette = Palette.of(context);
    return MiddleClick(
      onPressed: onPressed,
      child: Control(
        says: ControlSays.label,
        label: OnGitHubMark.opens,
        value: words,
        onTap: onPressed,
        builder: (context, look, _) => Text(
          words,
          style: TextStyle(
            fontSize: FontSizes.s,
            color: Color.lerp(palette.ink2, palette.ink, look.hover),
            decoration: TextDecoration.underline,
            decorationColor: palette.accent,
          ),
        ),
      ),
    );
  }
}

/// The mark at the end of the code's head: Mark file reviewed, or a commit's
/// or a unit's as [what] says, in words where the head has room for them,
/// [worded], else its check alone, as on the phone. Once all of it is
/// [reviewed], it's the green check, as the list's rows have it, which takes
/// the marks back (A504). Words cross into the check as the room they took
/// glides away.
class _HeadMark extends StatelessWidget {
  const _HeadMark({
    super.key,
    required this.what,
    required this.reviewed,
    required this.worded,
    required this.onMark,
  });

  final String what;
  final bool reviewed;
  final bool worded;
  final ValueChanged<bool> onMark;

  @override
  Widget build(BuildContext context) {
    final palette = Palette.of(context);
    final label = markTip(what, marked: !reviewed);
    void press() => onMark(!reviewed);
    if (!worded) {
      return StateFade(
        on: reviewed,
        builder: (context, t, _) => IconButtonGhost(
          glyph: Glyphs.check,
          label: label,
          color: Color.lerp(palette.ink2, palette.positive, t),
          onPressed: press,
        ),
      );
    }
    return SwapInPlace(
      axis: Axis.horizontal,
      child: reviewed
          ? IconButtonGhost(
              key: const ValueKey(true),
              glyph: Glyphs.check,
              label: label,
              color: palette.positive,
              onPressed: press,
            )
          : Button(
              key: const ValueKey(false),
              label: label,
              look: ButtonLook.ghost,
              small: true,
              onPressed: press,
            ),
    );
  }
}

/// [words] after the mark of the file [shows] shows, when it shows one
/// ([FileMark]); else [words] alone.
Widget _ledByMark(ReviewShows? shows, Widget words) => switch (shows) {
  ReviewFileShows(:final path) => Row(
    spacing: 6,
    children: [
      FileMark(path: path),
      Flexible(child: words),
    ],
  ),
  _ => words,
};
