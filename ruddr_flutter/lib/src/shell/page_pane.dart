import 'dart:async';
import 'dart:convert' show jsonEncode;
import 'dart:math' as math;
import 'package:flutter/foundation.dart'
    show
        TargetPlatform,
        ValueListenable,
        clampDouble,
        defaultTargetPlatform,
        setEquals;
import 'package:flutter/gestures.dart'
    show
        Drag,
        DragEndDetails,
        DragStartDetails,
        DragUpdateDetails,
        PointerDeviceKind,
        PointerScrollEvent,
        kPrimaryButton,
        kLongPressTimeout,
        kTouchSlop;
import 'package:flutter/material.dart' show Theme;
import 'package:flutter/rendering.dart'
    show BoxHitTestResult, RenderParagraph, RenderProxyBox, ScrollDirection;
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_hooks/flutter_hooks.dart';
import 'package:hooks_riverpod/hooks_riverpod.dart';
import 'package:ruddr_client/call_words.dart' show pageNoteNamed;
import 'package:ruddr_client/github_lines.dart' show nearAChange;
import 'package:ruddr_client/message_words.dart'
    show ChipKind, LineRun, imageTokens, picturesLine;
import 'package:ruddr_client/waits_for_post.dart';
import '../backend/acts.dart';
import '../backend/backend.dart';
import '../model/agents.dart' show AgentDescriptor;
import '../model/box_draft.dart' show DraftPlace;
import '../model/chat.dart' show AgentKind, Chat, ChatId;
import '../model/count_label.dart';
import '../model/decision.dart';
import '../model/file_names.dart';
import '../model/page.dart';
import '../model/project.dart' show ProjectId;
import '../model/pull_request.dart'
    show IssueComment, IssueGlance, issueNotePath;
import '../model/markdown_edits.dart';
import '../model/page_changes.dart';
import '../model/picture.dart';
import '../model/quoted_words.dart';
import '../model/code_grammar.dart' show CodeGrammar, grammarOf;
import '../model/review.dart';
import '../model/shortcuts.dart';
import '../model/state.dart' show UnitStatus;
import '../model/thread.dart' show AgentMessage, Bubble, YourImage, YourMessage;
import '../phone/app_bar.dart';
import '../phone/phone_page.dart' show PhoneRoute;
import '../theme/css.dart';
import '../theme/form_factor.dart';
import '../theme/motion.dart';
import '../theme/palette.dart';
import '../theme/sizes.dart';
import '../theme/tokens.dart';
import '../widgets/reported.dart';
import '../widgets/scrolled_in.dart';
import '../widgets/still_bars.dart';
import '../widgets/swiped_back.dart';
import '../widgets/ask_once.dart' show AskOnce;
import '../widgets/buttons.dart';
import '../widgets/centred_column.dart';
import '../widgets/chips.dart' show Tabs;
import 'bar_panel.dart' show PanelBack;
import 'begun_notes.dart';
import 'card_in_code.dart' show CardCarried, CardInCode;
import 'chat_area.dart' show viewRise;
import 'chat_draws.dart' show drawnOf;
import '../widgets/control.dart' show Control;
import '../widgets/count_pill.dart';
import '../widgets/cross_fade.dart';
import '../widgets/escape_order.dart';
import '../widgets/fold.dart';
import '../widgets/follows_foot.dart';
import '../widgets/glide_column.dart';
import '../widgets/glyph.dart';
import '../widgets/head_link.dart';
import '../widgets/in_view.dart';
import '../widgets/keys_ask.dart';
import '../widgets/line_box.dart';
import '../widgets/folding_row.dart';
import '../widgets/middle_click.dart';
import '../widgets/middle_cut.dart' show EndCut, lineWidthOf;
import '../widgets/popover.dart'
    show
        AskedFor,
        MenuDivider,
        MenuItem,
        MenuPanel,
        PopPanel,
        Popover,
        PopoverAsks,
        SheetFade,
        SheetGrab,
        SheetPanel,
        SheetMoves,
        SheetPulls,
        SheetRests,
        SheetScroll,
        SheetSizes,
        SheetTitle,
        SheetSwipe;
import '../widgets/quiet_scrollbar.dart';
import '../widgets/state_fade.dart';
import '../widgets/touch_target.dart';
import '../widgets/unread_dot.dart';
import '../widgets/view_swap.dart';
import '../widgets/wheel_glide.dart';
import '../widgets/whole_pixels.dart';
import '../widgets/thread_keyboard.dart';
import '../widgets/tip.dart' show KeyWords, Tip;
import '../widgets/toast.dart' show ToastStay, ToastSwitcher;
import '../widgets/whole_or_none.dart';
import '../widgets/marked_words.dart';
import '../widgets/selection_lines.dart';
import '../widgets/width_builder.dart';
import '../widgets/written_field.dart' show writtenField;
import '../widgets/zoom.dart';
import 'box_lists.dart';
import 'composer_images.dart'
    show AttachButton, composerImagesProvider, keptImagesOf, noImagesOnGitHub;
import 'github_row.dart' show commentWho;
import 'on_its_way.dart'
    show ViewFailed, ViewReading, ViewWait, WaitsFor, readingOf, waitOf, whyOf;
import 'copy_button.dart' show CopyButton;
import 'decision_seen.dart';
import 'decision_thread.dart';
import 'decision_view.dart';
import 'decisions_state.dart';
import 'file_place.dart' show filePlaceOf;
import 'github_words.dart' show NamesYourFolder, WordsForGitHub;
import 'info_run.dart';
import 'draft_sync.dart';
import 'issue_glance.dart' show IssueBox, issueReadProvider;
import 'kept_boxes.dart';
import 'margin.dart';
import 'mentions.dart';
import 'menu_toast.dart' show menuToastProvider;
import 'message_images.dart' show PageImages;
import 'message_text.dart';
import 'on_show.dart';
import 'open_item.dart';
import 'new_note_sent.dart';
import 'note_edits.dart'
    show WaitingOnPage, noteEditsProvider, openEditOf, waitingNoteOf;
import 'page_acts.dart';
import 'page_edit.dart';
import 'page_host.dart';
import 'page_life.dart';
import 'page_markdown.dart';
import 'page_views.dart';
import 'page_web.dart';
import 'linux_web_kit.dart' show pagesRefusedProvider;
import 'list_beside.dart';
import 'list_groups.dart' show Standing;
import 'pages_elsewhere.dart';
import 'pages_state.dart';
import 'queue_link.dart';
import 'review_code.dart'
    show CodeLines, ReviewPeekLine, kindColourOf, offGitHub;
import 'rest_card.dart';
import 'review_conversation.dart' show DraftChip, WaitsCard, conversationWidth;
import 'review_threads.dart';
import 'sent_once.dart';
import 'message_frame.dart' show MessageAction;
import '../widgets/github_face.dart';
import 'package:url_launcher/url_launcher.dart' show LaunchMode;
import 'pull_actions.dart' show PullChip, PullUnderTitle;
import 'review_state.dart';
import 'side_panel.dart';
import 'side_widths.dart';
import 'thread_landing.dart';
import 'thread_view.dart' show ThreadNote;
import 'threads_open.dart' show useOpenThread;
import 'time.dart';
import 'trail.dart' show BackTip, PlaceKind, backToProvider;
import 'warm_chat.dart';
import 'window_keys.dart' show Keys, sendNotesOf, windowKey;
import 'window_bar.dart';
import 'window_frame.dart';
import '../widgets/laid_out.dart';
import '../widgets/unselected.dart';
import 'read_selection.dart';
import '../widgets/primary_key.dart';
import 'composer.dart'
    show
        BoxLook,
        BoxInRoom,
        BoxPlace,
        BoxRoomsShort,
        BoxSend,
        BoxTools,
        MessageBox,
        boxHolds,
        composerDraftsProvider,
        sendsFrom;
import 'ask_agent.dart' show AskAgentButton, AskAgentSheet, FirstNoteOn;
import '../widgets/whole_line.dart';
import '../theme/text_size.dart';
import '../widgets/glide_list.dart';
import 'thread_row.dart';
import '../widgets/least_height.dart' show GiveWay;
import 'box_first.dart';
import '../widgets/pending_dim.dart';
import 'kept_sends.dart' show keptSendsProvider;
import 'send_to.dart';
import 'draft_in_place.dart';
import '../widgets/shown_fade.dart';
import 'card_lines.dart' show CardEntry, heldWholeProvider, yoursAmong;
import 'thread_fold.dart';
import 'thread_says.dart';

part 'page_bar.dart';
part 'page_threads.dart';
part 'page_to_send.dart';
part 'page_sheet.dart';
part 'page_margin.dart';
part 'page_thread_line.dart';
part 'page_github.dart';
part 'page_editor.dart';
part 'page_issue.dart';

/// A page its agent draws, under the side panel's Pages (decisions.md,
/// *A page in the app*; the decisions page's group 4): its bar, with its
/// topic, its version, what changed since you looked and Seen, Threads and
/// Note, and back to its chat's list once picked from it (design page 9,
/// *The chat's pages*); and the page itself, its latest version, with the
/// app's layer on it. Docked beside the chat, the page is laid out at the
/// panel's own width (L46). Given the window, a margin stands beside the
/// page, coming in from the panel's end as it grows (design page 9, L47):
/// each open question and note whose element shows at the page's state a
/// card level with it, in page order, pushed down rather than overlapping,
/// and moving with the page as it scrolls; Threads brings the list over the
/// page, which names them all. A note's card is its thread, one whole at a
/// time: the focused one, else the newest open one. A click focuses a card,
/// which draws a light line to its element, as the element takes the ring;
/// a question's card opens the question in the margin. Docked, the margin
/// stands beside the page while its [PagePane.threads] do (decisions.md, *A
/// note is its thread, beside its element*; L57): Threads brings it with
/// the list over the page, and puts both away, as Escape does; a note or a
/// question picked to show, and a new note, bring it alone. Meanwhile the
/// margin takes its width from the page, never from the chat: the panel
/// keeps its width, the margin slides in from its end, and the page is
/// laid out at what the margin leaves it (L95).
///
/// Beside the margin (L95), the line between the page and the margin
/// takes a drag, which shares the width between them, and a double click,
/// which brings back the margin's width drawn, as the side panel's lines
/// do; the wheel, or a touchpad, over the margin scrolls the page once a
/// card's own scroll can't move; and the page's one scrollbar is the
/// app's, at the margin's end, the page's own hidden.
///
/// On the phone, the threads come up in a sheet over the page's lower half
/// instead, the page in sight above it, where a note's thread opens too, as
/// what's picked for it to show does, its element ringed above the sheet
/// with the light line to it (design page 9 v3, *Phone*; L55).
///
/// With Note on, a click on the page pins a note to what it clicks; with it
/// off, a click works the page, and Ctrl+click still notes, the element
/// under the pointer outlined while Ctrl is held alone: with another key,
/// it is a shortcut, and the outline goes. A new note is a focused card in
/// the margin, level with what it's on, which takes the ring; in the sheet,
/// what it's on is taken above the sheet once the sheet would cover it.
/// Sent, it leaves the page where it was, its card focused in the margin.
/// A new version reloads where you were, at your state and as far down,
/// once a note you're writing is sent or closed, and outlines what changed
/// since the version you saw, until Seen; the first you see outlines
/// nothing, and is seen as it shows.
///
/// On the phone it is the whole screen (design page 9 v3, *Phone*; L56):
/// the phone's app bar, with ←, its title over its version and its chat,
/// and Threads; the page laid out at the screen's own width, as the phone's
/// browser lays it out, the app's zoom aside; and its threads in the sheet,
/// as docked, which the keyboard pushes up. A question picked there opens
/// on its own screen, and one the page opens for takes the page to its
/// element, ringed, with the sheet up on the list. A long press notes, and
/// Back puts the sheet away first. It outlines what changed since the
/// version you saw as the desktop does, with Seen in its app bar until you
/// press it (L262). Should Android end its view's renderer, it opens again
/// from the server's copy where it stood (A93).
///
/// Back in a chat the window keeps, its page shows as you left it, its view
/// kept while you were away ([PageViews]; L192). Anywhere else a page that
/// opens down from its top, as Reopen hands it over or a new version came
/// meanwhile, shows the panel's well until it stands where you left it,
/// never its top first.
class PagePane extends ConsumerStatefulWidget {
  const PagePane({
    super.key,
    required this.page,
    required this.expanded,
    this.threads = false,
    required this.shows,
    required this.goes,
    this.spot,
    this.owner,
  });

  /// What its panel belongs to ([panelOwnerProvider]): its view is kept as
  /// a chat's while the chat is away (L192).
  final Object? owner;

  final PageId page;

  /// Whether Expand gave it the whole window, the page beside its column.
  final bool expanded;

  /// Whether, docked, its threads stand in the margin beside the page
  /// ([SidePanel.pageThreads]).
  final bool threads;

  /// What its column shows.
  final PageShows shows;

  /// How many times you picked where the page goes: each pick takes the
  /// page to what [shows] names again.
  final int goes;

  /// Where it opens, as the window Reopen replaced left it (A54): at its
  /// state, as far down, its list over it or not; null to open at what
  /// [shows] names.
  final PageSpot? spot;

  @override
  ConsumerState<PagePane> createState() => _PagePaneState();
}

class _PagePaneState extends ConsumerState<PagePane>
    with TickerProviderStateMixin, MarkdownEditor<PagePane> {
  /// The page's view's life (patches/c1): its version, its place, whether
  /// it has painted and what the window drew of it; kept as the last pane
  /// of it in its panel left it, or new ([PageViews]; L192). What its view
  /// tells, the pane hears through its host ([PageHost]), whichever view it is.
  late final AgentPageLife _life;
  late final PageHost _host;
  late final PageSpots _spots;

  /// Where its view comes from, kept or new, and goes (L192).
  late final PageViews _views;

  /// Whether it has its view: not while its panel is kept out of sight,
  /// which lends the view to its keeper for the chat's preview to show
  /// meanwhile, nor, back, until the preview lets it go (A283). Its view
  /// is built only while it has it, and it hears and tells its page only
  /// then; the rest of it stands as it was.
  final _holds = ValueNotifier(true);

  /// Whether its panel is kept out of sight, as [PageAway] tells it.
  ValueListenable<bool>? _awayOf;
  var _away = false;

  /// Whether, back, it waits for the preview to let its view go.
  var _waiting = false;

  /// Tells its view's place to draw what the window drew of the view as it
  /// left, as it starts to wait for it ([PageLife.still]).
  final _stills = ValueNotifier(0);

  /// What its view's place draws by: whether it has its view, and each
  /// wait for it.
  late final _place = Listenable.merge([_holds, _stills]);

  /// Whether its view's life moved while it didn't have it.
  var _movedAway = false;

  /// Whether it's there to hear and tell its page: mounted, with its view.
  bool get _here => mounted && _holds.value;

  /// The version it showed as it last built, to hear the first it shows
  /// and each it shows after.
  int? _lastShown;

  /// Whether it tells [_spots] where the page stands: once it shows, not
  /// while it warms out of sight (A65).
  var _told = false;

  /// Where it opens, as it was handed over ([PagePane.spot]).
  PageSpot? _handed;

  /// The [PagePane.goes] it went for last.
  int _wentFor = -1;

  /// The state of the page an option of the question it shows is drawn in,
  /// once a pick of the option took the page there (asks/p1 A), while the
  /// page stands there: the question's ring and line came in for a moment,
  /// then went, and stay gone (asks/p1 n3). Null while the question stands
  /// as a focused card, its element ringed as a focused note's is.
  String? _optionAt;

  /// Where the page goes next for an option picked, once its layer is put.
  String? _toOption;

  /// What ends the moment the ring and the line stand in [_optionAt]: they
  /// come in at motion.md's short time, hold [Motion.holdFor], then go out
  /// at its short time; null once it ended.
  Timer? _optionRings;

  /// Whether the question it shows has its ring and its line: as a focused
  /// card, or for a moment in an option's state.
  bool get _questionRings => _optionAt == null || _optionRings != null;

  /// How many moments the picks took the page to an option's state for:
  /// each new one brings the ring and the line in anew, from nothing,
  /// whatever stood there before.
  int _moments = 0;

  /// The layer it wants on the page, as it last built.
  PageLayer _wanted = const PageLayer();
  bool _putting = false;
  bool _syncing = false;

  /// What changed since the version you saw, once compared.
  PageChanges? _changes;

  /// The version it told the server you saw, and the latest entry it told
  /// you saw a reply up to, by its number; null while none is unseen.
  int? _sawVersion;
  int? _sawTo;

  /// The click a new note is on, kept as its card folds away given the
  /// window, and whether it is being written.
  PageNoteClick? _note;
  bool _composing = false;

  /// The box it's written in, its element's own (A704), kept as the click is.
  KeptBox? _box;

  /// The notes begun on the page.
  NotesOn get _notesOn => NotesOn.page(widget.page);

  /// Leaves [EscapeOrder], which it joins while the phone's sheet is up
  /// ([_orderEscape]); null while it isn't in it.
  VoidCallback? _leaveEscapes;

  /// Where the clicked element is now, in the page's window, and how big
  /// that window is, as the page tells as it scrolls. Only what stands by
  /// the element beside the page reads it, the margin's new note and its
  /// line, so that a scroll moves those and builds nothing else: on the
  /// phone, nothing, behind the new note's sheet (A420).
  final _element = ValueNotifier<({Rect? at, double scale})>((
    at: null,
    scale: 1,
  ));
  final _focus = FocusNode();

  /// Which of its notes and questions show at its state, each one's card in
  /// the margin, where its host has them ([PageHost.places]).
  Set<String> _showingNotes = const {};
  Set<String> _showingQuestions = const {};

  /// Where the margin last laid its cards out, by their keys, and the one
  /// the pointer rests on, null for none.
  final _cards = ValueNotifier<Map<String, Rect>>(const {});
  final _rested = ValueNotifier<String?>(null);

  /// Whether its sheet takes all the room the keyboard leaves, on a phone
  /// turned sideways, its bar out of sight meanwhile ([PageSheet.takesAll]).
  final _sheetTakesAll = ValueNotifier(false);

  /// How far in the margin stands beside the page as its threads come and
  /// go, docked and given the window (L95, A78): it slides in from the
  /// panel's end over the page's end, which gave it its width (motion.md,
  /// *The page's margin*).
  late final _marginIn = AnimationController(vsync: this);
  late final _marginInCurved = Motion.curved(_marginIn);
  bool _marginInSet = false;

  /// Whether the line from what the phone's sheet holds to its element stands,
  /// or fades out still ([PageThreadLine.onGone]).
  bool _sheetLine = false;

  /// How wide the margin is, one for every page (L95): as the window keeps
  /// it, set as a drag on the line between it and the page follows the
  /// pointer, and brought to the width kept as that changes, as a double
  /// click on the line brings back the width drawn.
  late final _marginWidth = AnimationController(
    vsync: this,
    value: ref.read(sideWidthsProvider).margin,
    upperBound: double.infinity,
  );

  /// Whether, on the phone, the sheet is up, with the page's questions and
  /// threads, or the one picked to show: once Threads brings it, or a note
  /// or a question is picked to show, or as it was handed over. Beside the
  /// margin, nothing lies over the page (A78).
  /// The page's room under its head, which lays out by its width alone.
  final _room = GlobalKey(debugLabel: "The page's room");

  /// How tall the page's room under its head was as it last laid out.
  double get _pageRoom => switch (_room.currentContext?.findRenderObject()) {
    final RenderBox room when room.hasSize => room.size.height,
    _ => 0,
  };

  late bool _listOpen =
      _sheeted && (_handed?.listOpen ?? widget.shows is! PageList);

  /// Whether the threads come up in the sheet, as on the phone (L55), with
  /// no room for the margin.
  bool get _sheeted =>
      !widget.expanded && FormFactor.of(context) == FormFactor.phone;

  /// Whether the margin stands beside the page, docked or given the
  /// window, while its threads do: from Threads, a thread or a question
  /// picked to show, or a new note, until Threads again or Escape (L57,
  /// A78); never in the sheet.
  bool get _margin => !_sheeted && widget.threads;

  @override
  void initState() {
    super.initState();
    // Handed over where it stood, it opens there, not at what it shows.
    _handed = widget.spot;
    if (_handed != null) _wentFor = widget.goes;
    _spots = ref.read(pageSpotsProvider);
    _views = ref.read(pageViewsProvider);
    final (life, left) = _views.take(widget.owner, widget.page);
    _life = life;
    // Once the margin is out, nothing beside the page follows where its notes
    // stand (A742).
    _marginIn.addStatusListener((status) {
      if (status.isDismissed && mounted) setState(() {});
    });
    _host = PageHost(
      life,
      hears: _hear,
      onPlaces: _placesMoved,
      here: () => _here,
      shows: () => OnShow.now(context),
    );
    if (left is _Left) {
      _takeUp(left);
    } else {
      _life.handOver(_handed);
    }
    _lastShown = _life.shown;
    _life.addListener(_lifeMoved);
    ref.listenManual(
      agentPageProvider(widget.page).select((page) => page?.markdown),
      (_, markdown) {
        if (markdown != null) _life.markdown = markdown;
      },
      fireImmediately: true,
    );
    // Your edit of a Markdown page is the life's, what it does this pane's
    // while it shows the page (A268).
    _life.editing.actions = this;
    ref.listenManual(boxesToldProvider, (_, told) {
      if (told > 0) _composeAgainSoon();
    }, fireImmediately: true);
    // Its card goes as another of your devices sends the note, and holds the
    // page's next version no longer.
    hearNewNoteSent(
      ref,
      widget.page,
      box: () => _composing ? _box : null,
      on: () => switch (_note) {
        final on? when _composing => (
          path: on.path,
          address: on.address,
          words: on.words,
        ),
        _ => null,
      },
      sent: _closeComposer,
    );
    ref.listenManual(pageViewProvider(widget.page), (last, next) {
      // Away, what comes waits until it's back.
      if (!_holds.value) return;
      if (next.value case final view?) {
        _loadIfNew(view);
        _forgetDeleted(last?.value, view);
        // A reply the page's row told of first is here now (S830).
        if (last != null) _see();
      }
    }, fireImmediately: true);
    // Its view takes Ctrl+Enter from the page while your notes wait on it,
    // for Send notes, read from the key itself (navigation.md, *Keys for
    // what's used most*; L355), and leaves it to the page otherwise.
    ref.listenManual(
      pageNotesToSendProvider(widget.page),
      (_, toSend) => _takeSendKey(toSend),
      fireImmediately: true,
    );
    // The margin's cards stand where the page's notes are from the frame that
    // brings them, with motion reduced too: what opens its threads has the page
    // asked at once, before that frame (A742). Heard from the panels
    // themselves: what's worked out of them ([sidePanelProvider]) tells in that
    // frame alone.
    ref.listenManual(
      sidePanelsProvider.select(
        (panels) => switch (panels[widget.owner]) {
          final panel? => panel.pageThreads && panel.agentPage == widget.page,
          null => false,
        },
      ),
      (_, threads) {
        if (threads && !_sheeted) _asksPlaces();
      },
    );
    // As the side panel's widths move (side_panel.dart's `_useWidth`).
    ref.listenManual(sideWidthsProvider.select((widths) => widths.margin), (
      _,
      margin,
    ) {
      if (_marginWidth.value == margin) return;
      unawaited(
        _marginWidth.animateTo(
          margin,
          duration: Motion.of(context).long,
          curve: Motion.curve,
        ),
      );
    });
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    // Where it stands is told for Reopen and the panel the chat area leaves
    // once it shows: as it opens, or once its warm chat does (A65).
    if (!_told && WarmScope.of(context) == null) {
      _told = true;
      _spots.tell(widget.page, _spotNow, here: _spotHere);
    }
    // Its view goes as its panel is kept out of sight, and comes back with
    // it (A283).
    final away = PageAway.of(context);
    if (!identical(away, _awayOf)) {
      _awayOf?.removeListener(_awayMoved);
      _awayOf = away..addListener(_awayMoved);
      _awayMoved();
    }
    // The layer follows the app's theme, as it changes.
    if (_holds.value) _host.colour(Palette.of(context));
    _marginIn.duration = Motion.of(context).medium;
    // It stands as it opens, and moves as it changes after.
    if (!_marginInSet) {
      _marginInSet = true;
      _marginIn.value = _margin ? 1 : 0;
    } else {
      _moveMargin();
    }
  }

  /// Brings the margin in beside the page as its threads come, or takes it
  /// out as they go, docked and given the window.
  void _moveMargin() {
    if (_margin) {
      if (_marginIn.status != AnimationStatus.forward &&
          !_marginIn.isCompleted) {
        unawaited(_marginIn.forward());
      }
    } else if (_marginIn.status != AnimationStatus.reverse &&
        !_marginIn.isDismissed) {
      unawaited(_marginIn.reverse());
    }
  }

  /// Has its view take Ctrl+Enter from the page while [toSend] of your
  /// notes wait on it, and leave it to the page otherwise.
  void _takeSendKey(int toSend) {
    if (!_holds.value) return;
    unawaited(
      quietly(_life.takeSendKey(toSend > 0), 'while taking Ctrl+Enter'),
    );
  }

  /// As its panel is kept out of sight under a project's view, or shows
  /// again (A210): it lends its view to its keeper, which the chat's
  /// preview shows meanwhile, with what it has of it besides, and takes it
  /// back, standing as it was all along, nothing in it built anew (A283).
  void _awayMoved() {
    final away = _awayOf?.value ?? false;
    if (away == _away) return;
    _away = away;
    if (!away) return _takeBack();
    _wait(false);
    // Back but waiting, it's lent still.
    if (!_holds.value) return;
    _holds.value = false;
    _views.away(widget.owner, widget.page, _life, _left());
  }

  /// Takes its view back from its keeper, once the preview let it go:
  /// where the preview left the page, if it showed it, and what came
  /// meanwhile.
  void _takeBack() {
    if (!mounted || _away || _holds.value) return;
    final back = _views.back(widget.owner, widget.page, _life);
    if (back == null) {
      // What the preview left of the view stands in its place until the
      // preview lets it go, the frame that takes the preview away
      // included (L195).
      _wait(true);
      _stills.value++;
      return;
    }
    _wait(false);
    if (back.left case final _Left left) _catchUp(left);
    _holds.value = true;
    // Your edit of a Markdown page is this pane's again, as it was before
    // the preview took it and let it go with the view (A268).
    _life.editing.actions = this;
    if (_movedAway) {
      _movedAway = false;
      _lifeMoved();
    }
    if (ref.read(pageViewProvider(widget.page)).value case final view?) {
      _loadIfNew(view);
    }
    _takeSendKey(ref.read(pageNotesToSendProvider(widget.page)));
    _host.colour(Palette.of(context));
    _scheduleSync();
  }

  /// Waits, or not, for the preview to let its view go.
  void _wait(bool waits) {
    if (waits == _waiting) return;
    _waiting = waits;
    waits
        ? _views.panes.addListener(_takeBack)
        : _views.panes.removeListener(_takeBack);
  }

  /// Takes up where the preview left the page, which showed it while its
  /// panel was away: moving only what moved there.
  void _catchUp(_Left left) {
    // Lent, its page told the preview what that follows, which is nothing where
    // its margin was put away: what follows here is asked for anew.
    if (_host.follows) {
      _host
        ..follow(on: false)
        ..follow(on: true);
    }
    _host.places.value = left.places;
    _host.scroll.value = left.scroll;
    _element.value = (at: _element.value.at, scale: left.scale);
    if (_host.waits ||
        !identical(left.showingNotes, _showingNotes) ||
        !identical(left.showingQuestions, _showingQuestions)) {
      setState(() {
        _showingNotes = left.showingNotes;
        _showingQuestions = left.showingQuestions;
      });
    }
  }

  @override
  void didUpdateWidget(PagePane oldWidget) {
    super.didUpdateWidget(oldWidget);
    // What's picked for it to show opens in the sheet; beside the page, the
    // margin shows it.
    if (widget.goes != oldWidget.goes) {
      _listOpen = _sheeted && widget.shows is! PageList;
    }
    // Opened again, or something else shown, the question stands as a
    // focused card.
    if (widget.goes != oldWidget.goes || widget.shows != oldWidget.shows) {
      _leaveOption();
    }
    if (widget.shows is! PageList) {
      _elsewhere = true;
    } else if (widget.goes != oldWidget.goes ||
        widget.shows != oldWidget.shows ||
        widget.threads != oldWidget.threads) {
      if (widget.goes != oldWidget.goes) _elsewhere = false;
      _composeAgainSoon();
    }
    _moveMargin();
  }

  /// Takes up the page as the pane before left it, its view kept: it shows
  /// that version, where it stood, with its layer, its colours and its
  /// places, nothing loading, nothing going anywhere; what the window drew
  /// of it then stands in its place until its view, built again, paints
  /// (L195).
  void _takeUp(_Left left) {
    _wentFor = widget.goes;
    _element.value = (at: _element.value.at, scale: left.scale);
    _host.places.value = left.places;
    _showingNotes = left.showingNotes;
    _showingQuestions = left.showingQuestions;
    _host.scroll.value = left.scroll;
    // Warm, out of sight, it tells it shows, as a page that loaded does
    // (A65), once the frame it builds in is done.
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      if (WarmScope.here(context) case final warm?) {
        ref.read(warmChatProvider.notifier).pageShows(warm);
      }
    });
  }

  /// What the pane has of the page besides its view as it goes, for the
  /// next pane of it to take up with its view, once it shows a version.
  _Left? _left() => switch (_life.shown) {
    _? => _Left(
      scale: _element.value.scale,
      places: _host.places.value,
      showingNotes: _showingNotes,
      showingQuestions: _showingQuestions,
      scroll: _host.scroll.value,
    ),
    null => null,
  };

  /// As its view's life moves: a version shown, or another view of it, as
  /// a newer version took the place of the one shown, or as a renderer
  /// that went left it a new one (A93). The first it shows, warm out of
  /// sight, tells it shows (A65); and each view takes the layer anew.
  void _lifeMoved() {
    if (!mounted) return;
    if (!_holds.value) {
      _movedAway = true;
      return;
    }
    final shown = _life.shown;
    if (shown != _lastShown) {
      final first = _lastShown == null;
      _lastShown = shown;
      if (shown == null) {
        _handed = _life.handed;
      } else if (first) {
        _composeAgainSoon();
        if (WarmScope.here(context) case final warm?) {
          ref.read(warmChatProvider.notifier).pageShows(warm);
        }
      }
    }
    setState(() {});
  }

  @override
  void dispose() {
    final left = _composing ? null : _left();
    _host.dispose();
    _leaveEscapes?.call();
    _spots.forget(widget.page, _spotNow);
    _life.removeListener(_lifeMoved);
    if (identical(_life.editing.actions, this)) _life.editing.actions = null;
    _awayOf?.removeListener(_awayMoved);
    _wait(false);
    // A note you were writing goes with it, and holds the page's next
    // version no longer, as the view may go on with another pane (A283).
    if (_composing) _life.hold(false);
    // Kept while its chat is away, or let go (L192); lent, the preview's,
    // if it shows it (A283).
    _views.release(_life, left, away: !_holds.value);
    _holds.dispose();
    _stills.dispose();
    _optionRings?.cancel();
    _focus.dispose();
    _element.dispose();
    _cards.dispose();
    _rested.dispose();
    _sheetTakesAll.dispose();
    _marginInCurved.dispose();
    _marginIn.dispose();
    _marginWidth.dispose();
    super.dispose();
  }

  /// Lets the note it shows go once you deleted it (S81), as [view], after
  /// [last], no longer holds it: in the margin none is focused, and in the
  /// sheet the list shows in its thread's place.
  void _forgetDeleted(AgentPageView? last, AgentPageView view) {
    if (widget.shows case PageNoteShows(:final note)
        when (last?.notes.any((each) => each.id == note) ?? false) &&
            !view.notes.any((each) => each.id == note)) {
      ref.read(sidePanelProvider.notifier).focusOnPage(const PageList());
    }
  }

  /// Has its view show [view] once it is a version the page doesn't show
  /// yet, but while you write a note, which it waits for: the first where
  /// the panel opened it for, a newer one beside the one shown, where you
  /// are ([AgentPageLife.want]). What the page's read kept from before, as
  /// it opens again, waits for what its read tells now while the view
  /// shows a version already, so that a version that came while you were
  /// away comes as one (L260; [PageViewFollow.told]); a view that shows none
  /// shows it at once.
  void _loadIfNew(AgentPageView view) {
    if (_composing && _life.shown != null) return;
    if (_life.shown != null &&
        !ref.read(pageViewProvider(widget.page).notifier).told) {
      return;
    }
    _life.want(view, at: _addressFor(widget.shows, view));
  }

  /// Where the page stands now, for Reopen to hand over: its state, as far
  /// down, and its list over it or not; until it loads, where it was handed
  /// over, or nothing.
  Future<PageSpot?> _spotNow() async {
    if (_life.shown == null) return _handed;
    await _life.starting;
    return PageSpot(
      address: _life.address,
      y: await _life.surface.scrollY(),
      listOpen: _listOpen,
    );
  }

  /// Where the page stands as the pane last heard it, at once, for the
  /// panel the chat area leaves to keep (A60): as [_spotNow], as far down
  /// as the page last told as it scrolled.
  PageSpot? _spotHere() {
    if (_life.shown == null) return _handed;
    return PageSpot(address: _life.address, y: _life.y, listOpen: _listOpen);
  }

  /// Where the page opens for [shows]: a note's state or a question's, else
  /// its own start.
  String _addressFor(PageShows shows, AgentPageView view) => switch (shows) {
    PageNoteShows(:final note) =>
      view.notes.where((each) => each.id == note).firstOrNull?.address ?? '',
    PageQuestionShows(:final question) => _decision(question)?.pageAt ?? '',
    PageList() => '',
  };

  Decision? _decision(DecisionId id) => ref
      .read(decisionsProvider)
      .value
      ?.where((each) => each.id == id)
      .firstOrNull;

  /// Whether it is the phone's whole screen.
  bool get _phone => FormFactor.of(context) == FormFactor.phone;

  void _hear(PageEvent event) {
    if (event is PageReady ||
        event is PageAt ||
        event is PagePlaces ||
        event is PageDepth) {
      _spots.moved();
    }
    final reading = ref.read(pageReadingProvider(widget.page).notifier);
    switch (event) {
      case PageReady(:final address, :final name) ||
          PageAt(:final address, :final name):
        reading
          ..named({address: name})
          ..standsAt(address);
        // The page left the option's state for another: its question
        // stands as a focused card again.
        if (_optionAt != null && _toOption == null && address != _optionAt) {
          setState(_leaveOption);
        }
      // A page its agent dropped takes no notes (S83).
      case PageNoteClick()
          when !(ref.read(agentPageProvider(widget.page))?.dropped ?? false):
        _compose(event);
      case PageNoteClick():
        break;
      // The window's keys, pressed in the page, do what they do anywhere in
      // its chat on the desktop, in a window narrowed to the phone's frame
      // too, as Ctrl+T asks for a new page (live.md, *A new page*;
      // navigation.md, *Doors, menus and keys*, rule 5).
      case PageKey(:final key):
        windowKey(ref, key);
      // A link of its own, or what it asks a window for, opens beside it,
      // among the sites of the chat its panel's are; the page stays where
      // you left it (live.md, *A link on a page*; A727).
      case PageLink(:final link):
        openPageLink(
          context,
          ref,
          link,
          from: sitesChatOf(
            ref.read(sidePanelProvider),
            widget.owner,
            pageChat: ref.read(agentPageProvider(widget.page))?.chat,
          ),
          at: _life.pointerUp,
          glances: !_phone,
        );
      case PageLacks(:final file):
        ref
            .read(menuToastProvider.notifier)
            .show("$file isn't part of this page");
      // Ctrl+Enter in its own view, read from the key itself, sends its
      // notes as its Send notes does (L355).
      case PageSendKey():
        sendNotesOf(ref, widget.page);
      // Where the element a new note is on stands now, as the page
      // scrolls: what stands by it follows it, and nothing else builds.
      case PageRect(:final rect, :final viewport):
        // You went to a thread or a question meanwhile: it waits again.
        if (!_onList) _comesBack = null;
        if (_comesBack case (:final on, :final box, :final byYou)?) {
          return _compose(
            on.standingAt(rect ?? Rect.zero, viewport),
            again: !byYou,
            into: box,
          );
        }
        _element.value = (
          at: rect ?? _element.value.at,
          scale: _host.scaleOf(viewport),
        );
      case PageFound(:final found):
        _placed(found);
      // Your edit of a Markdown page (A268).
      case PageSaveKey():
        save();
      // Its life shows why, in its view's place (L256), and tells of its
      // title, which its bar shows (L259), and of another file in its place
      // ([AgentPageLife.aside]; A727).
      case PageFailed() || PageTitled() || PageAside():
        break;
      // Its host keeps them ([_placesMoved]).
      case PagePlaces() || PageDepth():
        break;
      // Its life's, for the app's count.
      case PageDrew():
        break;
      // Files' alone (A731).
      case PageFileLink():
        break;
      // From what a screen reader hears of the page's rows (A761).
      case PageDoor(:final id):
        final question = ref
            .read(pageQuestionsProvider(widget.page))
            .where((each) => '${each.id.value}' == id)
            .firstOrNull;
        PageShowingScope.of(context, ref).showOnPage(
          question == null ? PageNoteShows(id) : PageQuestionShows(question.id),
        );
    }
  }

  /// Where the page's notes and questions stand moved, to [places]: the cards
  /// follow the page in layout alone, but for one that comes or goes, and as
  /// they come, once they [waited] for it.
  void _placesMoved(PagePlaces places, {required bool waited}) {
    Set<String> showing(Map<String, Rect?> places) => {
      for (final MapEntry(:key, :value) in places.entries)
        if (value != null) key,
    };
    final showingNotes = showing(places.notes);
    final showingQuestions = showing(places.questions);
    if (waited ||
        !setEquals(showingNotes, _showingNotes) ||
        !setEquals(showingQuestions, _showingQuestions)) {
      setState(() {
        _showingNotes = showingNotes;
        _showingQuestions = showingQuestions;
      });
    }
  }

  /// The phone's sheet's line has gone: the page tells no more where it goes,
  /// but where another came meanwhile. Told as it builds, it's heard after.
  void _sheetLineGone() => WidgetsBinding.instance.addPostFrameCallback((_) {
    if (mounted && _sheetLine) setState(() => _sheetLine = false);
  });

  /// Keeps where the layer found each note and question, as the list and
  /// the questions' order read them, and what each question's element is
  /// called.
  void _placed(LayerFound found) {
    DecisionId? idOf(String key) => switch (int.tryParse(key)) {
      final id? => DecisionId(id),
      null => null,
    };
    ref
        .read(pageReadingProvider(widget.page).notifier)
        .placed(
          notes: found.notes,
          questions: {
            for (final MapEntry(:key, :value) in found.questions.entries)
              ?idOf(key): value,
          },
          questionsOn: {
            for (final MapEntry(:key, :value) in found.questionsOn.entries)
              ?idOf(key): value,
          },
        );
  }

  /// Whether the phone's sheet is up: on a note being written, which it
  /// holds whenever one is, or on its list, a thread or a question.
  bool get _sheetUp => _sheeted && (_composing || _listOpen);

  /// Joins [EscapeOrder], as the last to, while the phone's sheet is up, or
  /// while its view shows another file in the page's place (A727), and leaves
  /// it as neither is: the page's other levels, the margin's, are the side
  /// panel's ([SidePanelNotifier.up]). A note being written beside the page
  /// takes Escape in its own box alone, while you write in it (navigation/p7,
  /// A): once you click away, or something covers it, Escape goes up a level,
  /// and the note keeps its words.
  void _orderEscape() {
    final takes = _sheetUp || _life.aside;
    if (takes == (_leaveEscapes != null)) return;
    if (takes) {
      _leaveEscapes = EscapeOrder.join(_escape);
    } else {
      _leaveEscapes!();
      _leaveEscapes = null;
    }
  }

  /// Escape, while the phone's sheet is up (navigation.md, *‹ goes up one
  /// level*; A79): the sheet goes back a level as Back does, a note being
  /// written in it the first of them, wherever the focus is; or while its view
  /// shows another file, which gives its place back to the page.
  bool _escape() {
    if (!mounted || !OnShow.now(context)) return false;
    if (!_sheetUp && !_life.aside) return false;
    _sheetBack();
    return true;
  }

  /// Back on the phone, and Escape (A78, A79): the note being written
  /// closes; a thread or a question in the sheet goes back to the sheet's
  /// list, and the list puts the sheet away, as a level of its own each; and
  /// with no sheet up, another file in the page's place gives it back.
  void _sheetBack() {
    if (!_sheetUp) return _life.comesBack();
    if (_composing) return _closeComposer();
    if (widget.shows is! PageList) {
      return ref.read(sidePanelProvider.notifier).focusOnPage(const PageList());
    }
    _putListAway();
  }

  /// Lets the focused card go, in the margin: none is focused, and the
  /// newest open note shows whole again. Whether one was.
  bool _unfocus() {
    if (!_margin || widget.shows is! PageNoteShows) return false;
    ref.read(sidePanelProvider.notifier).focusOnPage(const PageList());
    return true;
  }

  /// A click on the page lets the focused card go.
  void _pageDown(PointerDownEvent _) {
    if (!_composing) _unfocus();
  }

  /// Threads: stands the threads in the margin beside the page, docked
  /// widening the panel (L57), or puts them away (A78); on the phone,
  /// brings the sheet, or puts it away.
  void _toggleList() {
    if (!_sheeted) {
      if (widget.threads) return _putThreadsAway();
      ref.read(sidePanelProvider.notifier).openPageThreads();
    } else if (_listOpen) {
      _putListAway();
    } else {
      setState(() => _listOpen = true);
      ref.read(sidePanelsProvider.notifier).staysOn(widget.page);
      _spots.moved();
      _composeAgainSoon();
    }
  }

  /// Puts the margin away, docked giving the panel's width back: nothing
  /// stays focused, and the ring goes.
  void _putThreadsAway() =>
      ref.read(sidePanelProvider.notifier).closePageThreads();

  /// Puts the phone's sheet away: what it showed goes with it, and a note you'd
  /// begun still on its way into it stays on its row; nothing stays focused, and
  /// the ring goes.
  void _putListAway() {
    setState(() {
      _listOpen = false;
      _comesBack = null;
      _toBegun = null;
    });
    _spots.moved();
    if (widget.shows is! PageList) {
      ref.read(sidePanelProvider.notifier).focusOnPage(const PageList());
    }
  }

  /// Puts the phone's sheet away whatever it holds, as a swipe down of it or
  /// a tap on the page above it does (L97): a note being written in it, its
  /// thread or the list.
  void _putSheetAway() {
    _closeComposer();
    _putListAway();
  }

  void _toggleNoting() =>
      unawaited(quietly(_life.setNoting(!_life.noting), 'while turning Note'));

  // ---- The page as the app has it: its layer, where it goes, what's seen.

  void _scheduleSync() {
    if (_syncing) return;
    _syncing = true;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _syncing = false;
      unawaited(_sync());
    });
  }

  /// Asks the page where its notes and questions are, for what is to follow them
  /// from the next frame on, which that frame's build then keeps, or lets go.
  void _asksPlaces() {
    if (!_here || _host.follows) return;
    _host.follow(on: true);
    _wanted = _wanted.followed();
    unawaited(_sync());
  }

  Future<void> _sync() async {
    if (!_here) return;
    if (_life.shown == null) return _life.opensWith(_wanted);
    // On its way back to its own start, its page answers nothing: its life
    // tells once it's there.
    if (_life.starting != null || _putting) return;
    // One scrollbar beside the margin, the app's at its end (L95).
    final ownBar = !_margin;
    if (ownBar != _life.ownBar) {
      await quietly(
        _life.showOwnBar(ownBar),
        "while showing or hiding a page's scrollbar",
      );
      if (!_here) return;
    }
    final wanted = _wanted;
    if (wanted != _life.put) {
      _putting = true;
      try {
        final found = await _life.layer(wanted);
        if (!_here) return;
        _placed(found);
        await _readNames();
      } catch (error, stack) {
        reportError(error, stack, "while putting the app's layer on a page");
      } finally {
        _putting = false;
      }
      if (!_here) return;
      // What came meanwhile goes on now; where to go waits for the ring.
      return _sync();
    }
    // Where things stand on it, which says whether it goes at all, is on its
    // way: it's heard as the pane builds again ([_placesMoved]).
    if (_host.waits) return _see();
    if (widget.goes != _wentFor && _hereToGo(widget.shows)) {
      _wentFor = widget.goes;
      await quietly(_go(widget.shows), 'while taking a page to an element');
    } else if (_toOption case final address?) {
      _toOption = null;
      await quietly(_goToOption(address), 'while taking a page to an option');
    } else if (_toBegun case final key?) {
      _toBegun = null;
      await _goToBegun(key);
    }
    _see();
  }

  /// Whether what [shows] names is here for the page to go to: a note once
  /// its view holds it, or once the server's read since the page opened
  /// says whether it does, as the read kept from before lacks a note
  /// written since (S527; loading.md). Its view telling builds the pane
  /// again, which goes on then.
  bool _hereToGo(PageShows shows) => switch (shows) {
    PageNoteShows(:final note) =>
      ref.read(pageViewProvider(widget.page).notifier).told ||
          (ref
                  .read(pageViewProvider(widget.page))
                  .value
                  ?.notes
                  .any((each) => each.id == note) ??
              false),
    _ => true,
  };

  /// Reads the names of the states the page's notes and questions stand
  /// at, and where it is.
  Future<void> _readNames() async {
    final view = ref.read(pageViewProvider(widget.page)).value;
    final addresses = {
      _life.address,
      for (final note in view?.notes ?? const <PageNote>[]) note.address,
      for (final question in ref.read(pageQuestionsProvider(widget.page)))
        question.pageAt ?? '',
    }..remove('');
    if (addresses.isEmpty) return;
    final names = await _life.surface.names(addresses.toList());
    if (!_here) return;
    ref.read(pageReadingProvider(widget.page).notifier).named(names);
  }

  /// Takes the page to what [shows] names: its state, then its element in
  /// the window's middle, or, docked, a note's in the middle of the room
  /// above the sheet its thread comes up in, and on the phone a question's
  /// too, above the sheet its list comes up in.
  Future<void> _go(PageShows shows) async {
    switch (shows) {
      case PageNoteShows(:final note):
        final view = ref.read(pageViewProvider(widget.page)).value;
        final found = view?.notes.where((each) => each.id == note).firstOrNull;
        if (found == null) return;
        await _life.go(
          found.address,
          there: _standsAt(note, found.address),
          path: found.path,
          text: found.text,
          words: found.quoted,
          covered: _sheeted ? sheetShareIn(context, _pageRoom) : 0,
        );
      case PageQuestionShows(:final question):
        final decision = _decision(question);
        if (decision == null) return;
        final at = decision.pageAt ?? '';
        // On the phone, the sheet comes up on the list under it.
        await _life.go(
          at,
          // At a state it names, the page goes there, for the option drawn in
          // it to read On the page.
          there: at.isEmpty && _standsAt('${question.value}', at),
          path: decision.pageOn,
          covered: _phone ? sheetShareIn(context, _pageRoom) : 0,
        );
      case PageList():
        return;
    }
  }

  /// Whether what's on the page as [id], a note's number, a begun one's key or a
  /// question's decision's id, stands in the state at [address], as the page
  /// last told.
  bool _standsAt(String id, String address) =>
      _host.places.value?.states[id] == address;

  /// Takes the page to [address], the state an option picked is drawn in,
  /// its question's element in the window's middle, or, on the phone, in
  /// the middle of the room above the sheet the question is in (asks/p1 A).
  Future<void> _goToOption(String address) async {
    final on = switch (widget.shows) {
      PageQuestionShows(:final question) => _decision(question)?.pageOn,
      _ => null,
    };
    await _life.go(
      address,
      path: on,
      covered: _phone ? sheetShareIn(context, _pageRoom) : 0,
    );
  }

  /// As the options picked for [question] go from [was] to [now]: the one
  /// picked last, as it is picked or ticked, takes the page to the state
  /// it's drawn in, with the question's ring and line there for a moment
  /// (asks/p1 A and n3). One drawn nowhere, and one unpicked or unticked,
  /// leave the page where it is.
  void _picked(DecisionId question, List<String>? was, List<String> now) {
    final option = now
        .where((id) => !(was ?? const <String>[]).contains(id))
        .lastOrNull;
    if (option == null) return;
    final address = ref
        .read(decisionViewProvider(question))
        .value
        ?.options
        .where((each) => each.id == option)
        .firstOrNull
        ?.address;
    if (address == null || address.isEmpty) return;
    _optionRings?.cancel();
    _optionRings = Timer(Motion.of(context).short + Motion.holdFor, () {
      if (mounted) setState(() => _optionRings = null);
    });
    setState(() {
      _optionAt = address;
      _toOption = address;
      _moments++;
    });
  }

  /// The question it shows stands as a focused card, its ring and line on
  /// its element, as no option's state shows.
  void _leaveOption() {
    _optionRings?.cancel();
    _optionRings = null;
    _optionAt = null;
    _toOption = null;
  }

  /// Tells the server you saw what the page shows, while it's seen, on show
  /// with you in front ([OnShow.seenNow]; A450): the first version you see
  /// as it shows, one that changed nothing you can see as well, and a reply.
  void _see() {
    final page = ref.read(agentPageProvider(widget.page));
    final shown = _life.shown;
    if (!OnShow.seenNow(context) || page == null || shown == null) return;
    final unseen = page.seenVersion < shown;
    final alike = _changes != null && _changes!.count == 0;
    if (unseen && (page.seenVersion == 0 || alike) && _sawVersion != shown) {
      _sawVersion = shown;
      unawaited(_seeIn(version: shown));
    }
    final drawn = _drawnTo;
    if (!page.replyUnseen) {
      _sawTo = null;
    } else if (_sawTo != drawn) {
      _sawTo = drawn;
      unawaited(_seeIn());
    }
  }

  /// The number of the latest entry of its threads the page holds: what it
  /// says you saw goes no further, so that a reply on its way as it says so
  /// is one you haven't seen till it's here too (S830).
  int get _drawnTo =>
      ref.read(pageViewProvider(widget.page)).value?.lastEntry ?? 0;

  Future<void> _seeIn({int? version}) => quietly(
    ref
        .read(backendProvider)
        .seeAgentPage(widget.page, version: version, upTo: _drawnTo),
    'while marking a page seen',
  );

  // ---- The composer.

  /// The note you'd begun here, on its way back: the page goes to what it's
  /// on and tells where that stands, its card level with it from the start;
  /// [byYou] as you clicked its row (A704), which puts you in its box.
  ({PageNoteClick on, KeptBox box, bool byYou})? _comesBack;

  /// The key of that note while its page is still to tell where it stands, as
  /// on the phone, whose list follows none of them (A742).
  String? _toBegun;

  /// Whether it showed a thread or a question.
  late bool _elsewhere = widget.shows is! PageList;

  /// Whether you're on its threads' list: as it opens on none of them, and
  /// once you're back from one with the list still there.
  bool get _onList =>
      widget.shows is PageList &&
      (!_elsewhere || (_sheeted ? _listOpen : widget.threads));

  /// Opens the note you'd begun here again, on what it was on, as the page
  /// next shows its list, with what you wrote (A533); you stay where you type.
  /// Opened on a thread or a question, or on its way to the one a call is of
  /// ([SidePanels.goesOn]), the page shows that, and the note waits till you're
  /// back on the list (L692).
  Future<void> _composeAgain() async {
    if (!mounted || !_here || _life.shown == null) return;
    if (_comesBack != null) return;
    if (ref.read(sidePanelsProvider.notifier).goesOn(widget.page)) return;
    if (ref.read(agentPageProvider(widget.page))?.dropped ?? false) return;
    final begun = begunOpen(ref.read, _notesOn, taken: _composing || !_onList);
    if (begun != null) await _openBegun(begun, byYou: false);
  }

  /// Opens the box of the note [begun], where it was begun: the page goes to
  /// what it's on, unless that shows beside its row in the state it was begun
  /// in, and says where it stands, for its card to stand level with it.
  Future<void> _openBegun(BegunNote begun, {required bool byYou}) async {
    final on = PageNoteClick.ofKept(begun.on);
    if (on == null) return;
    final places = _host.places.value;
    if (places?.notes[begun.key] case final rect?
        when byYou && !_sheeted && _standsAt(begun.key, on.address)) {
      return _compose(on.standingAt(rect, places!.viewport), into: begun.box);
    }
    _comesBack = (on: on, box: begun.box, byYou: byYou);
    // Where the one you were in stands says nothing of this one.
    if (_composing) {
      unawaited(quietly(_life.anchor(null), 'while following a note'));
    }
    if (_host.follows && !_host.waits) {
      _toBegun = null;
      return _goToBegun(begun.key);
    }
    setState(() => _toBegun = begun.key);
  }

  /// Takes the page to the note you'd begun on its way back ([_comesBack]), by
  /// its [key], which says where it stands.
  Future<void> _goToBegun(String key) async {
    final back = _comesBack;
    if (back == null) return;
    final on = back.on;
    await quietly(
      _life.go(
        on.address,
        there: _standsAt(key, on.address),
        path: on.path,
        text: on.text,
        words: on.words,
        covered: _sheeted ? sheetShareIn(context, _pageRoom) : 0,
      ),
      'while taking a page to a note',
    );
    // Told where it stands ([PageRect]), its card opens.
    if (mounted && identical(_comesBack, back)) {
      await quietly(
        _life.anchor(on.path, text: on.text, words: on.words),
        'while following a note',
      );
    }
  }

  void _composeAgainSoon() => WidgetsBinding.instance
    ..addPostFrameCallback((_) => unawaited(_composeAgain()))
    ..ensureVisualUpdate();

  /// Opens a new note's card on what [click] is on, with what you'd begun
  /// there, or on what it takes in (A704), in the same state of the page, or
  /// the one in [into], and you in it but where it opens [again] by itself.
  /// The one you were in keeps its words on its row.
  void _compose(PageNoteClick click, {bool again = false, KeptBox? into}) {
    _comesBack = null;
    if (!again) ref.read(sidePanelsProvider.notifier).staysOn(widget.page);
    final box =
        into ??
        boxForNote(
          ref.read,
          _notesOn,
          id: [
            click.address,
            click.path,
            click.text,
            ?click.words?.toJson(),
          ].map(jsonEncode).join(' '),
          here: (note) =>
              PageNoteClick.ofKept(note.on)?.onSameAs(click) ?? false,
          takesIn: (note) =>
              click.takesIn.contains(note.key) &&
              PageNoteClick.ofKept(note.on)?.address == click.address,
        );
    if (_composing && _box != box) leaveNote(ref.read, _box!);
    ref.read(boxBesideProvider.notifier).noteOpens(box, click.toKept());
    setState(() {
      _note = click;
      _box = box;
      _composing = true;
      _element.value = (at: click.rect, scale: _host.scaleOf(click.viewport));
    });
    // The note is on the version you clicked in: a newer one waits beside
    // it until the note is sent or let go.
    _life.hold(true);
    if (!again) {
      unawaited(
        quietly(
          _life.anchor(click.path, text: click.text, words: click.words),
          'while following a note',
        ),
      );
    }
    // The threads stand beside the page for it (L57), the margin turning to
    // its cards from whatever it showed (navigation.md, *A note starts on
    // the page*; A78).
    if (!_sheeted) {
      final panel = ref.read(sidePanelProvider.notifier);
      if (widget.shows is PageQuestionShows) {
        panel.focusOnPage(const PageList());
      }
      panel.openPageThreads();
    }
    // In the sheet, an element it would cover is taken above it first, as a
    // picked thread's is, so you see what you note as you write (L55).
    if (_sheeted &&
        !again &&
        click.rect.bottom >
            click.viewport.height * (1 - sheetShareIn(context, _pageRoom))) {
      unawaited(
        quietly(
          _life.surface.go(
            null,
            path: click.path,
            text: click.text,
            words: click.words,
            covered: sheetShareIn(context, _pageRoom),
          ),
          'while taking a page to a note',
        ),
      );
    }
    if (again) return;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted && _composing) _focus.requestFocus();
    });
  }

  void _closeComposer() {
    if (!_composing) return;
    if (_box case final box?) leaveNote(ref.read, box);
    setState(() {
      _composing = false;
      // The sheet keeps the note as it goes; in the margin, its card folds
      // away first, or into its row (A704).
      if (_sheeted) _note = _box = null;
    });
    _life.hold(false);
    unawaited(quietly(_life.anchor(null), 'while following a note'));
    if (ref.read(pageViewProvider(widget.page)).value case final latest?) {
      _loadIfNew(latest);
    }
  }

  /// Whether a new note can go: written while its card is open on a click
  /// at a state the page shows.
  bool _canSend() => _composing && _note != null && _life.shown != null;

  /// Sends [words], the new note's, with the [images] they carry, which the
  /// box took out as it sent, and puts them back if this throws, saying why
  /// ([MessageBox]).
  Future<void> _send(
    String words,
    List<YourImage> images,
    List<MessageChip> chips,
  ) async {
    final click = _note;
    final box = _box;
    final shown = _life.shown;
    if (!_composing || click == null || box == null || shown == null) return;
    final kept = trimmedWithChips(words, chips);
    final page = widget.page;
    // The page's note, with a thread of its own, on a question's element
    // too: what you write on the question itself goes to its thread
    // (decisions.md, A note on any element starts its own thread). It's on
    // its way until the server takes it or refuses it, an answer lost on
    // the way sent again under its id (A338).
    final entry = await ref
        .read(goingProvider.notifier)
        .send(
          newNoteGoing(page, click),
          ToNewNote(
            page,
            version: shown,
            path: click.path,
            text: click.text,
            address: click.address,
            quoted: click.words,
          ),
          from: box,
          landed: (sendId, {made}) => pageEntrySent(page, sendId, made: made),
          words: kept.text,
          images: images,
          chips: kept.chips,
        );
    // Only your hand opens or closes a card: a note whose Send ends after
    // you closed its card, or opened another, stands as it is, and the
    // card you're in stays (A338).
    if (!mounted || !_composing || !identical(_note, click)) return;
    _sent(switch (entry.note) {
      final note? => PageNoteShows(note),
      null => null,
    });
  }

  /// Closes the composer on the note just sent, which went to [to], and
  /// leaves the page where it was (decisions.md, *A note is its thread*;
  /// L55, L57): what it went to is focused in the margin, where its card
  /// stays; in the sheet, the sheet goes with it, and nothing stays
  /// focused.
  void _sent(PageShows? to) {
    _closeComposer();
    if (_sheeted) {
      _putListAway();
    } else if (to != null) {
      ref.read(sidePanelProvider.notifier).focusOnPage(to);
    }
  }

  // ----

  // Your edit of a Markdown page (A268): of the version its view shows, and Save
  // writing the page's next version (S408's pages.save).

  @override
  AgentPageLife get editedLife => _life;

  @override
  bool get onPhone => _phone;

  @override
  MarkdownSend get sendOf {
    final page = widget.page;
    final backend = ref.read(backendProvider);
    return (sent) => backend.saveMarkdownPage(
      page,
      version: sent.version,
      changes: sent.pending,
    );
  }

  @override
  Widget build(BuildContext context) {
    final palette = Palette.of(context);
    final page = ref.watch(agentPageProvider(widget.page));
    // Dropped as it shows, it takes no more notes: Note turns off, and a
    // note being written goes (S83).
    ref.listen(
      agentPageProvider(widget.page).select((page) => page?.dropped ?? false),
      (_, dropped) {
        if (!dropped) return;
        if (_life.noting) _toggleNoting();
        if (_composing) _closeComposer();
      },
    );
    final view = ref.watch(pageViewProvider(widget.page)).value;
    // Until its view comes from its own read, it stands as still bars where
    // its lines will be, from its first frame (S527; chat-open/p2 A;
    // loading.md, *Motion*); once that read failed, why, with Try again,
    // over its chat's agent's still face (A132; loading.md).
    final viewReading = ref.watch(
      pageViewProvider(widget.page).select(readingOf),
    );
    final viewWait = switch (waitOf(
      viewReading,
      reading: _reading,
      failed: "Couldn't read the page",
      again: () => readPageViewAgain(ref, widget.page),
    )) {
      final ViewFailed failed => failed,
      _ => null,
    };
    final viewComing = !viewReading.hasValue && viewWait == null;
    final questions = ref.watch(pageQuestionsProvider(widget.page));
    final settled = ref.watch(pageSettledQuestionsProvider(widget.page));
    final reading = ref.watch(pageReadingProvider(widget.page));
    // Each option you pick of the question it shows takes the page to the
    // state it's drawn in (asks/p1 A).
    if (widget.shows case PageQuestionShows(:final question)) {
      ref.listen(
        decisionFieldProvider(question).select((field) => field.picked),
        (was, now) => _picked(question, was, now),
      );
    }
    final shown = _life.shown;
    final seen = page?.seenVersion ?? 0;
    final phone = _phone;
    if (_life.editing.opens != phone) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) _life.editing.opens = _phone;
      });
    }
    // What changed since the version you saw, outlined on the phone as on
    // the desktop until Seen, one seen version for both (L262).
    final file = view?.file;
    final canSee = shown != null && seen > 0 && seen < shown;
    final changes = canSee && file != null
        ? ref.watch(pageChangesProvider((widget.page, seen, shown, file))).value
        : null;
    final VoidCallback? onSeen = shown == null
        ? null
        : () => unawaited(_seeIn(version: shown));
    _changes = changes;
    final notes = view?.notes ?? const <PageNote>[];
    final expanded = widget.expanded;
    final margin = _margin;
    final click = _note;
    final box = _box;
    // What you've begun on the page (A704), those whose box isn't open as rows
    // where they're on it.
    final begun = ref.watch(begunNotesProvider(_notesOn));
    final begunElsewhere = (notes: _notesOn, whereOf: begunWhereOnPage);
    // Escape's place, as the phone's sheet comes up or goes (A79): what it
    // takes is as it builds.
    _orderEscape();
    // In the sheet, the thread or the question it holds draws its line.
    final sheetThread = !_sheeted || !_listOpen || _composing
        ? null
        : switch (widget.shows) {
            PageNoteShows(:final note) => '$_noteKey$note',
            PageQuestionShows(:final question) when _questionRings =>
              '$_questionKey${question.value}',
            PageQuestionShows() || PageList() => null,
          };
    // On a Linux that has the app draw no pages, its page went to your browser
    // (A485), but one the app draws itself.
    final byApp = _life.byApp;
    final elsewhere = !byApp && ref.watch(pagesRefusedProvider) != null;
    // The margin's cards and its line follow where the page's notes and
    // questions are, until it has slid out, the sheet's line until it has faded
    // out, and a note you'd begun as it opens from its list: with none, the page
    // tells none of it (A742).
    _host
      ..comes = viewWait == null && _life.failure == null && !elsewhere
      ..follow(
        on:
            _toBegun != null ||
            (_sheeted
                ? sheetThread != null || _sheetLine
                : margin || !_marginIn.isDismissed),
      );
    final sheetLine = _host.waits ? null : sheetThread;
    if (sheetLine != null) _sheetLine = true;
    _wanted = PageLayer(
      notes: [
        for (final note in notes)
          LayerNote(
            id: note.id,
            path: note.path,
            text: note.text,
            words: note.quoted,
            called: byApp && note.open
                ? threadLabelOf(
                    ref,
                    note,
                    noteTitleOf(note.text, note.path, note.quoted),
                  )
                : null,
          ),
        for (final note in begun)
          if (PageNoteClick.ofKept(note.on) case final on?)
            LayerNote(
              id: note.key,
              path: on.path,
              text: on.text,
              words: on.words,
            ),
      ],
      questions: [
        for (final question in questions)
          if (question.pageOn != null)
            LayerQuestion(
              id: '${question.id.value}',
              on: question.pageOn,
              called: byApp ? question.codeLabel : null,
            ),
        // Read for their places under Resolved (L135).
        for (final question in settled)
          if (question.pageOn != null)
            LayerQuestion(id: '${question.id.value}', on: question.pageOn),
      ],
      changes: changes?.outline ?? const [],
      // The element a new note is on takes the ring, as its card is focused
      // in the margin, or, on the phone, as it comes up in the sheet.
      ring: switch (widget.shows) {
        _ when _composing && click != null => (
          path: click.path,
          text: click.text,
        ),
        PageNoteShows(:final note) => switch (notes
            .where((each) => each.id == note)
            .firstOrNull) {
          final note? => (path: note.path, text: note.text),
          null => null,
        },
        // Until you pick, its element rings as a focused note's does; in
        // an option's state, for a moment from the pick, then not
        // (asks/p1 n3).
        PageQuestionShows(:final question) => switch (_decision(
          question,
        )?.pageOn) {
          final on? when _questionRings => (path: on, text: ''),
          _ => null,
        },
        PageList() => null,
      },
      ringMoment:
          !_composing && widget.shows is PageQuestionShows && _optionAt != null
          ? _moments
          : null,
      // A note on words, new or open, marks them in the ring's place
      // (docs.md, *A note on words*).
      ringWords: switch (widget.shows) {
        _ when _composing && click != null => click.words,
        PageNoteShows(:final note) =>
          notes.where((each) => each.id == note).firstOrNull?.quoted,
        _ => null,
      },
      // While the phone's sheet stands over the page's foot, room as tall
      // under its end, so that a go takes its last blocks above the sheet
      // too, as a Markdown file's in Files (A340; L435).
      under: _sheetUp ? sheetShareIn(context, _pageRoom) : 0,
      follows: _host.follows,
    );
    _scheduleSync();

    void showVersion() => unawaited(
      quietly(_life.surface.firstChange(), 'while showing a change'),
    );
    // Threads counts what waits on you: the page's questions and threads
    // (navigation.md, *One door per kind*; A78).
    final standing = ref.watch(pageStandingProvider(widget.page));
    final threads = standing.questions + standing.threads;
    // Its title goes back to the message that brought it, its newest card
    // in the chat it belongs to (navigation.md, *A thing's head carries its
    // links*).
    final shows = DecisionShows.of(context, ref);
    // A review no chat holds has no card to go back to (S567).
    final VoidCallback? toItsCard = switch (page) {
      AgentPage(:final chat?, :final id) => () => landOnCard(
        context,
        ref,
        chat,
        page: id,
        shows: shows,
      ),
      _ => null,
    };
    // The chat that holds it, which its bar names, and whose agent its
    // notes go to (navigation/p6 A: "the page says so").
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
    // Its bar names it by its own title once its view has read it, until
    // then by the title the server saved of it (L259).
    final title = _life.title.isEmpty ? null : _life.title;
    final pane = ColoredBox(
      color: palette.page,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          // On the desktop its bar is the panel's head ([PageHeadTitle],
          // [PageHeadButtons]; live.md, *Round 2: the head beside the
          // page*).
          // Out of sight while its sheet takes all the room the keyboard
          // leaves, or the page you type in does, kept as it was until it
          // comes back.
          if (phone)
            ListenableBuilder(
              listenable: Listenable.merge([
                _sheetTakesAll,
                _life.editing.takesAll,
              ]),
              builder: (context, bar) => Fold(
                keeps: true,
                child: _sheetTakesAll.value || _life.editing.takesAll.value
                    ? null
                    : bar,
              ),
              child: PagePhoneBar(
                page: page,
                editing: page != null && PageHeadMode.takes(page)
                    ? (
                        editing: _life.editing,
                        save: 'Save as v${page.latestVersion + 1}',
                        refusedOf: PageEditsBar.refusedBy(chatName),
                        without: (edits) =>
                            'the page reads as v${edits.version} has it',
                      )
                    : null,
                title: title == null ? null : [LineRun(title)],
                shown: shown,
                threads: threads,
                listOpen: _listOpen,
                onList: _toggleList,
                onTitle: toItsCard,
                onSeen: canSee ? onSeen : null,
              ),
            ),
          // Over the page, once its agent dropped it (S83).
          Fold(
            child: switch (page?.droppedAt) {
              final at? => _Dropped(at: at, view: view),
              null => null,
            },
          ),
          Expanded(
            child: ListenableBuilder(
              // As the margin slides in and out, and as its line moves.
              listenable: Listenable.merge([_marginIn, _marginWidth]),
              // By its width alone, so that the room the keyboard or the
              // system's bars take or give back lays it out again and
              // builds none of it, nor what its sheet holds (A178).
              builder: (context, _) => WidthBuilder(
                key: _room,
                builder: (context, width) {
                  // The page is laid out at the width it has once the panel
                  // rests, docked or given the window, from the start of the
                  // panel's motion, and shows as much of it as the room lets:
                  // it lays out once as the panel moves, not at each of its
                  // widths, and the motion uncovers it (L45). Docked, that is
                  // the panel's own width, as a drag on its line leaves it
                  // (L46). Beside the margin, the page takes the rest of it,
                  // the margin as wide as its line leaves it, down to the
                  // page's least, and the margin's own least in a panel too
                  // narrow for both (L95).
                  final widths = PanelWidths.of(context);
                  final whole = widths?.whole ?? width;
                  final docked = widths?.docked ?? width;
                  final rest = expanded ? whole : docked;
                  // What the pane has at rest, docked beside the panel's
                  // edge.
                  final held = PanelWidths.restOf(
                    context,
                    expanded: expanded,
                    width: width,
                  );
                  // The page is laid out beside the margin as it stands at
                  // rest; the margin itself, at each frame, as wide as its
                  // own or as leaves the page its least in the room it has
                  // now, so that it narrows with the panel as collapsing
                  // returns it and widens as Expand grows it (motion.md,
                  // *Side panel*).
                  final marginAtRest = SideWidths.marginWithin(
                    _marginWidth.value,
                    room: held,
                  );
                  final marginWidth = SideWidths.marginWithin(
                    _marginWidth.value,
                    room: width,
                  );
                  // The margin slides in from the panel's end as its threads
                  // come, and out as they go, docked and given the window
                  // alike (A78).
                  final grown = _sheeted ? 0.0 : _marginInCurved.value;
                  // The page keeps the width it gave the margin until the
                  // margin is out.
                  final besideMargin = !_sheeted && (margin || grown > 0);
                  final questionWhole = widget.shows is PageQuestionShows;
                  final pageWidth = besideMargin ? held - marginAtRest : rest;
                  _host.laid(pageWidth, whole: 1 / Zoom.factorOf(context));
                  final marginLeft = width - marginWidth * grown;
                  // The line between them, once the margin stands whole, on
                  // a desktop's window, as the side panel's lines are.
                  final marginLine =
                      margin &&
                      grown == 1 &&
                      (width - held).abs() < .5 &&
                      ref.watch(windowFrameProvider) != null;
                  // Where the element a new note is on stands in the
                  // page's room, the page's own pixels to the window's, as
                  // [_element] has it now.
                  Rect? elementNow() {
                    final (:at, :scale) = _element.value;
                    if (click == null || at == null) return null;
                    return Rect.fromLTWH(
                      at.left * scale,
                      at.top * scale,
                      at.width * scale,
                      at.height * scale,
                    );
                  }

                  // The page's view as its life has it (patches/c1): laid out
                  // at the screen's own width and drawn at its own pixels,
                  // as a browser shows it at 100%, under none of the app's
                  // zoom, the phone's (L56) and the desktop's (pages.md, *A
                  // page at 100%*; L189); what the window drew of it
                  // standing in its place until it paints (L195); a newer
                  // version loading beside it; and the panel's well while
                  // it goes down where you left it (L192).
                  // What it reads, else why its page couldn't open, over
                  // what its view shows of that, as a web view's own error
                  // page (L256); else its page on its way into its view, a
                  // wait like the others, which keeps the face its reading
                  // showed (L308; loading.md). [elsewhere], its place says
                  // so (A485).
                  final wait =
                      viewWait ??
                      pageFailedWait(
                        _life.failure,
                        page: page,
                        chatName: chatName,
                        again: _life.again,
                      ) ??
                      (_life.opening && !elsewhere
                          ? const ViewReading(_reading)
                          : null);
                  final pageView = ColoredBox(
                    color: palette.well,
                    child: Listener(
                      onPointerDown: _pageDown,
                      // Built only while it has its view; else what the
                      // window drew of it as it left stands in its place
                      // (L195; A283).
                      child: ListenableBuilder(
                        listenable: _place,
                        builder: (_, view) =>
                            _holds.value ? view! : _life.still(),
                        child: _life.view(
                          key: ObjectKey(_life),
                          over: [
                            Positioned.fill(
                              child: IgnorePointer(
                                child: _PageComes(coming: viewComing),
                              ),
                            ),
                            Positioned.fill(
                              child: IgnorePointer(
                                ignoring: wait == null,
                                child: WaitsFor(
                                  placed: true,
                                  wait: wait,
                                  frame: (face) => ColoredBox(
                                    color: palette.well,
                                    child: face,
                                  ),
                                  chat: page?.chat,
                                  builder: (_) => const SizedBox(),
                                ),
                              ),
                            ),
                            if (viewWait == null && !_life.byApp)
                              Positioned.fill(
                                child: PagesElsewhere(
                                  open: () => openPageElsewhere(
                                    ProviderScope.containerOf(
                                      context,
                                      listen: false,
                                    ),
                                    widget.page,
                                    asked: true,
                                  ),
                                  page: widget.page,
                                  ground: palette.well,
                                  chat: page?.chat,
                                ),
                              ),
                          ],
                        ),
                      ),
                    ),
                  );
                  // In the sheet, what it holds: a new note, as it's written,
                  // else the list, a note's thread or a question whole.
                  final list = PageThreadList(
                    key: const ValueKey(PageList()),
                    page: widget.page,
                    onBegun: (note) => unawaited(_openBegun(note, byYou: true)),
                  );
                  final Widget? sheet = !_sheeted
                      ? null
                      : switch (widget.shows) {
                          _ when _composing && click != null && box != null =>
                            NewNoteCard(
                              key: const ValueKey('note'),
                              draft: box,
                              elsewhere: begunElsewhere,
                              element: noteTitleOf(
                                click.text,
                                click.path,
                                click.words,
                              ),
                              onWords: click.words != null,
                              name: click.name ?? reading.nameOf(click.address),
                              page: widget.page,
                              going: newNoteGoing(widget.page, click),
                              agent: agent,
                              focus: _focus,
                              ready: _canSend,
                              onSend: _send,
                              onClose: _closeComposer,
                              boxed: false,
                            ),
                          _ when !_listOpen => null,
                          PageList() => list,
                          PageNoteShows(:final note) => SheetThread(
                            key: ValueKey(widget.shows),
                            page: widget.page,
                            note: note,
                            onShowVersion: showVersion,
                          ),
                          PageQuestionShows(:final question) => _SheetQuestion(
                            key: ValueKey(widget.shows),
                            page: widget.page,
                            id: question,
                          ),
                        };
                  return Stack(
                    fit: StackFit.expand,
                    // The phone's sheet runs under the system's bar (L128).
                    clipBehavior: Clip.none,
                    children: [
                      // The page, and a Markdown page's whole Markdown
                      // over it in Markdown (A268; design page 73's
                      // #doc-c), and the toast of a save at its foot
                      // (#doc-d).
                      Positioned(
                        left: 0,
                        top: 0,
                        bottom: 0,
                        width: math.max(0, marginLeft),
                        child: PageOrMarkdown(
                          editing: _life.editing,
                          page: ClipRect(
                            child: OverflowBox(
                              alignment: Alignment.topLeft,
                              minWidth: pageWidth,
                              maxWidth: pageWidth,
                              child: pageView,
                            ),
                          ),
                          markdown: (edits) => switch ((page, edits)) {
                            (final page?, final edits?) => PageMarkdown(
                              path: page.file,
                              edits: edits,
                              saving: _life.editing.saving,
                              onTyped: typedMarkdown,
                              onSave: save,
                            ),
                            _ => null,
                          },
                        ),
                      ),
                      Positioned(
                        left: 0,
                        bottom: 0,
                        width: math.max(0, marginLeft),
                        child: SavedToast(
                          saved: _life.editing.saved,
                          words: (version) => (
                            'Saved as v$version',
                            "· the chat's agent is told what changed",
                          ),
                        ),
                      ),
                      // On the phone, the sheet over the page's lower half
                      // (design page 9, *Its threads* and *A thread*; L55).
                      Positioned.fill(
                        child: PageSheet(
                          onClose: _putSheetAway,
                          closesOnBack: _composing
                              ? !_listOpen
                              : widget.shows is PageList,
                          takesAll: _sheetTakesAll,
                          line: (sheetAt, moving) => PageThreadLine(
                            card: sheetLine,
                            cards: _cards,
                            places: _host.places,
                            element: null,
                            marginLeft: marginLeft,
                            sheet: sheetAt,
                            sheetFirst: _sheetFirstLineIn(context),
                            moving: moving,
                            moment: _moments,
                            onGone: _sheetLineGone,
                          ),
                          child: switch (heldInSheet(sheet)) {
                            final held? => ReadSelection(child: held),
                            null => null,
                          },
                        ),
                      ),
                      if (besideMargin)
                        Positioned(
                          // With a question whole, its own scrollbar at the
                          // margin's end, the page's stands at the page's
                          // edge, by the line between them (L109).
                          left:
                              marginLeft -
                              PageMarginScroll.besidePage(questionWhole),
                          top: 0,
                          bottom: 0,
                          width:
                              marginWidth +
                              PageMarginScroll.besidePage(questionWhole),
                          child: PageBeside(
                            host: _host,
                            pageWidth: pageWidth,
                            marginLeft: marginLeft,
                            atPage: questionWhole,
                            child: ReadSelection(
                              // As the element a new note is on moves, its
                              // card follows it.
                              child: ValueListenableBuilder(
                                valueListenable: _element,
                                builder: (context, _, _) {
                                  final element = elementNow();
                                  return PageMargin(
                                    page: widget.page,
                                    shows: widget.shows,
                                    places: _host.places,
                                    waits: _host.waits,
                                    showingNotes: _showingNotes,
                                    showingQuestions: _showingQuestions,
                                    pageWidth: pageWidth,
                                    laidWidth: marginAtRest,
                                    cards: _cards,
                                    rested: _rested,
                                    onShowVersion: showVersion,
                                    onClose: _putThreadsAway,
                                    onLevel: (by) =>
                                        _host.level(by, Motion.of(context)),
                                    writing: box,
                                    onBegun: (note) => unawaited(
                                      _openBegun(note, byYou: true),
                                    ),
                                    composer:
                                        click == null ||
                                            box == null ||
                                            element == null
                                        ? null
                                        : (
                                            top: element.top,
                                            child: NewNoteInMargin(
                                              key: ValueKey(box),
                                              open: _composing,
                                              onGone: _composerGone,
                                              row:
                                                  begun
                                                      .where(
                                                        (each) =>
                                                            each.box == box,
                                                      )
                                                      .isEmpty
                                                  ? null
                                                  : BegunFold(
                                                      box: box,
                                                      where: begunWhereOnPage(
                                                        click.toKept(),
                                                      ),
                                                      onOpen: () {},
                                                    ),
                                              card: NewNoteCard(
                                                draft: box,
                                                elsewhere: begunElsewhere,
                                                element: noteTitleOf(
                                                  click.text,
                                                  click.path,
                                                  click.words,
                                                ),
                                                onWords: click.words != null,
                                                name:
                                                    click.name ??
                                                    reading.nameOf(
                                                      click.address,
                                                    ),
                                                page: widget.page,
                                                going: newNoteGoing(
                                                  widget.page,
                                                  click,
                                                ),
                                                agent: agent,
                                                focus: _focus,
                                                ready: _canSend,
                                                onSend: _send,
                                                onClose: _closeComposer,
                                              ),
                                            ),
                                          ),
                                  );
                                },
                              ),
                            ),
                          ),
                        ),
                      // Once its cards are at their elements.
                      if (besideMargin && !_host.waits)
                        Positioned.fill(
                          child: IgnorePointer(
                            // As the pointer rests on a card, and as the
                            // element a new note is on moves.
                            child: ListenableBuilder(
                              listenable: Listenable.merge([_rested, _element]),
                              builder: (context, _) {
                                final element = elementNow();
                                return PageThreadLine(
                                  card: margin
                                      ? _lineCard(element, _rested.value)
                                      : null,
                                  cards: _cards,
                                  places: _host.places,
                                  element: element,
                                  marginLeft: marginLeft,
                                  moment: _moments,
                                );
                              },
                            ),
                          ),
                        ),
                      // The line between the page and its margin (L95).
                      if (marginLine)
                        Positioned(
                          left: marginLeft - SideLine.reach,
                          top: 0,
                          bottom: 0,
                          width: 2 * SideLine.reach,
                          child: SideLine(
                            width: _marginWidth,
                            widensLeft: true,
                            within: (width) =>
                                SideWidths.marginWithin(width, room: held),
                            onLeft: ref
                                .read(sideWidthsProvider.notifier)
                                .leaveMargin,
                            onDrawn: () => ref
                                .read(sideWidthsProvider.notifier)
                                .leaveMargin(SideWidths.drawnMargin),
                          ),
                        ),
                    ],
                  );
                },
              ),
            ),
          ),
        ],
      ),
    );
    // An @ in its notes and their threads names its chat, then its team, first,
    // beside whichever chat it shows.
    // Ctrl is heard while it is on show alone ([OnShow]), and what it shows
    // is seen while it's seen, with you in front too: only this hears either
    // turn, never what the page holds.
    final scoped = OnShowHeard(
      onChanged: _onShowChanged,
      onSeen: (seen) {
        if (seen) _scheduleSync();
      },
      child: MentionsFor(
        chat: page?.chat,
        note: true,
        project: page?.project,
        child: PageImages(page: widget.page, child: pane),
      ),
    );
    if (!phone) return scoped;
    // On the phone, Back goes up the sheet's levels first ([_sheetBack]),
    // as it closes what's over a screen, then back to the page from another
    // file in its place, and the next Back leaves the page.
    return PopScope(
      canPop: !_listOpen && !_composing && !_life.aside,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) _sheetBack();
      },
      child: scoped,
    );
  }

  /// The page comes on show, or goes off it ([OnShow]): Ctrl let go as it
  /// hides stays let go, and what it shows is seen as it shows.
  void _onShowChanged(bool active) {
    active ? _scheduleSync() : _host.hides();
  }

  void _composerGone() {
    if (mounted && !_composing) setState(() => _note = _box = null);
  }

  /// The card the light line goes from, in the margin: the composer's
  /// while you write a note, else the card [rested] on, among the cards,
  /// as a focused one's does (L127), else the focused note's, or the
  /// question whole in the margin, each while its element shows (design
  /// page 14, v9's step 3).
  String? _lineCard(Rect? element, String? rested) {
    if (_composing) return element == null ? null : _composerKey;
    final restedShows = switch (rested) {
      _ when widget.shows is PageQuestionShows => false,
      final key? when key.startsWith(_noteKey) => _showingNotes.contains(
        key.substring(_noteKey.length),
      ),
      final key? when key.startsWith(_questionKey) =>
        _showingQuestions.contains(key.substring(_questionKey.length)),
      _ => false,
    };
    if (restedShows) return rested;
    return switch (widget.shows) {
      PageNoteShows(:final note) when _showingNotes.contains(note) =>
        '$_noteKey$note',
      PageQuestionShows(:final question)
          when _showingQuestions.contains('${question.value}') &&
              _questionRings =>
        '$_wholeKey${question.value}',
      _ => null,
    };
  }
}

/// The margin's keys for a note's card, as `n:n3`, a question's, as `q:9`,
/// and the composer's.
const _noteKey = 'n:';
const _questionKey = 'q:';
const _composerKey = 'composer';

/// The light line's key for a question whole in the margin, as `whole:9`.
const _wholeKey = 'whole:';

/// What a page's wait says while it reads its view and while its page
/// opens in it, one wait (L308).
const _reading = 'Reading the page';

/// A page's place in its pane while its view is on its way from its own
/// read (S527; chat-open/p2 A): still bars where its lines will be, on its
/// ground, from the first frame, as a card's stand till its record comes
/// (chat-open/p1 A, rule 2); fading out as its view comes, the page
/// loading in under them (loading.md, *Motion*).
class _PageComes extends StatelessWidget {
  const _PageComes({required this.coming});

  /// Whether its view is on its way.
  final bool coming;

  /// A bar's row, about a page's line with its room.
  static const _row = 30.0;

  /// The room around them, about a page's own.
  static const _room = EdgeInsets.fromLTRB(32, 28, 32, 0);

  @override
  Widget build(BuildContext context) => AnimatedSwitcher(
    duration: Motion.of(context).medium,
    switchInCurve: Motion.curve,
    switchOutCurve: Motion.reverseCurve,
    child: coming
        ? ColoredBox(
            key: const ValueKey('bars'),
            color: Palette.of(context).well,
            child: Padding(
              padding: _room,
              child: LayoutBuilder(
                builder: (context, room) => Align(
                  alignment: Alignment.topLeft,
                  child: StillBars(
                    count: math.max(1, (room.maxHeight / _row).floor()),
                    rowHeight: _row,
                  ),
                ),
              ),
            ),
          )
        : const SizedBox.expand(key: ValueKey('none')),
  );
}

/// Why [page] couldn't open, as its view's place says it
/// (L256; loading.md, *Out of reach*); null for [failure] none. One the
/// server doesn't have, which trying again can't change, says so, with no
/// button; any other says it couldn't open the page, by its title, in its
/// chat [chatName], as its list and its bar name them, and why, in the
/// server's own words when it gave some, else the web view's, the words
/// the button that tries [again].
ViewWait? pageFailedWait(
  Object? failure, {
  required AgentPage? page,
  required String? chatName,
  required VoidCallback again,
}) {
  if (failure == null) return null;
  final gone = switch (failure) {
    Refused(passes: false) => true,
    LoadFailed(status: 404) => true,
    _ => false,
  };
  if (gone) {
    return const ViewFailed(
      "This page can't be opened. Ask its agent to publish it again.",
    );
  }
  final name = page?.titleLabel ?? 'the page';
  return ViewFailed(
    chatName == null
        ? "Couldn't open $name"
        : "Couldn't open $name, in $chatName",
    why: whyOf(failure) ?? (failure is LoadFailed ? failure.reason : null),
    again: again,
  );
}

/// The colours of the app's layer on a page (page_script.dart), the app's
/// own in [palette], as CSS writes them ([cssColour], as the kit's): a
/// translucent one, as the lines are, keeps its alpha.
Map<String, String> pageLayerColors(Palette palette) {
  return {
    'accent': cssColour(palette.accent),
    'ink': cssColour(palette.ink),
    'ink2': cssColour(palette.ink2),
    'ink3': cssColour(palette.ink3),
    'surface': cssColour(palette.surface),
    'line2': cssColour(palette.line2),
    // The Note chip's and the marked words' (design page 73).
    'ink4': cssColour(palette.ink4),
    'accentSoft': cssColour(palette.accentSoft),
    'shadow2': cssShadow(palette.shadow2),
  };
}
