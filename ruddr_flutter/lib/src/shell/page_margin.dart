part of 'page_pane.dart';

// The page's margin beside it given the window and docked (L57, L95):
// its cards, level with their elements, and the page's one scrollbar.

/// How tall the margin's head is (design page 14's `.mh`), which a
/// review's code head matches.
const marginHead = 40.0;

/// What moves a page's margin's focus and shows what it holds, as a click
/// on a card or the margin's head asks: the side panel's, for the page it
/// shows ([SidePanelNotifier]), unless a [PageShowingScope] above the
/// margin gives another, as an issue opened in its list's place holds its
/// own (A429).
abstract interface class PageShowing {
  /// What it shows now.
  PageShows get shows;

  /// Focuses what [shows] names, the page staying where it is.
  void focusOnPage(PageShows shows);

  /// Shows what [shows] names, the page going to it.
  void showOnPage(PageShows shows);
}

/// Gives the margins, and the phone's sheets, under it their
/// [PageShowing].
class PageShowingScope extends InheritedWidget {
  const PageShowingScope({
    super.key,
    required this.showing,
    required super.child,
  });

  final PageShowing showing;

  /// The [PageShowing] of the margin at [context]: its scope's, else the
  /// side panel's.
  static PageShowing of(BuildContext context, WidgetRef ref) =>
      context.getInheritedWidgetOfExactType<PageShowingScope>()?.showing ??
      _PanelShowing(ProviderScope.containerOf(context, listen: false));

  @override
  bool updateShouldNotify(PageShowingScope oldWidget) =>
      oldWidget.showing != showing;
}

/// The side panel's [PageShowing], for the page it shows.
class _PanelShowing implements PageShowing {
  const _PanelShowing(this.container);

  final ProviderContainer container;

  SidePanelNotifier get _panel => container.read(sidePanelProvider.notifier);

  @override
  PageShows get shows => container.read(sidePanelProvider).shownBesidePage;

  @override
  void focusOnPage(PageShows shows) => _panel.focusOnPage(shows);

  @override
  void showOnPage(PageShows shows) => _panel.showOnPage(shows);
}

/// The page's margin beside it, docked or given the window, while its
/// threads stand there (design page 9's `.margin`; L47, L57; design page
/// 14, v9's step 3; A78): its head, and under it the cards of the page's
/// open questions and threads, or the question one of them opened, the one
/// cross-fading into the other, the head with them. A review's is the same
/// margin beside its code (A101), [places] telling where its notes' lines
/// stand. Over its cards, its filter (patches/c6, rule 10): Open, Resolved
/// and All, Open each time it opens; the thread open folds as you choose
/// one that doesn't show it. Opening a thread whose element shows has
/// [onLevel] scroll the page, in its pixels, to bring the element level
/// with the card (rule 6); with none, the page stays.
class PageMargin extends ConsumerStatefulWidget {
  const PageMargin({
    super.key,
    required this.page,
    required this.shows,
    required this.places,
    required this.showingNotes,
    required this.showingQuestions,
    required this.pageWidth,
    required this.laidWidth,
    required this.cards,
    required this.rested,
    required this.onShowVersion,
    required this.onClose,
    this.composer,
    this.onLevel,
  });

  final PageId page;
  final PageShows shows;
  final ValueListenable<PagePlaces?> places;
  final Set<String> showingNotes;
  final Set<String> showingQuestions;

  /// How wide the page is laid out, in the window's points.
  final double pageWidth;

  /// Where the cards were laid out last, by their keys, and the one the
  /// pointer rests on.
  final ValueNotifier<Map<String, Rect>> cards;
  final ValueNotifier<String?> rested;

  final VoidCallback onShowVersion;

  /// Puts the margin away, as its head's × does.
  final VoidCallback onClose;

  /// A new note's card, level with what you clicked, [top] down the page's
  /// room.
  final ({double top, Widget child})? composer;

  /// How wide its cards are laid out: as wide as it rests, while it
  /// narrows or widens with the panel (L95).
  final double laidWidth;

  /// Scrolls the page down by as many of its pixels, to level an element
  /// with its thread's card.
  final ValueChanged<double>? onLevel;

  @override
  ConsumerState<PageMargin> createState() => _PageMarginState();
}

class _PageMarginState extends ConsumerState<PageMargin> {
  /// Which of its cards it shows: Open each time it opens.
  var _filter = ThreadsFilter.open;

  /// Shows the cards [filter] shows: the thread open folds when it isn't
  /// one of them, as you chose what to see (rule 10). One that leaves the
  /// filter as it's open, resolved under Open, stays until it folds.
  void _choose(ThreadsFilter filter) {
    if (widget.shows case PageNoteShows(:final note)) {
      final notes = ref.read(pageViewProvider(widget.page)).value?.notes;
      final open = notes?.where((each) => each.id == note).firstOrNull?.open;
      if (open != null && !filter.shows(open: open)) {
        PageShowingScope.of(context, ref).focusOnPage(const PageList());
      }
    }
    setState(() => _filter = filter);
  }

  @override
  Widget build(BuildContext context) {
    final PageMargin(
      :page,
      :shows,
      :places,
      :showingNotes,
      :showingQuestions,
      :pageWidth,
      :cards,
      :rested,
      :onShowVersion,
      :onClose,
      :composer,
      :laidWidth,
    ) = widget;
    final palette = Palette.of(context);
    final motion = Motion.of(context);
    final waits = threadsWaitOf(ref, page);
    return Semantics(
      container: true,
      explicitChildNodes: true,
      label: "The page's margin",
      // Its line over what it holds, which the head and a question shown
      // whole would otherwise cover (L102).
      child: DecoratedBox(
        position: DecorationPosition.foreground,
        decoration: BoxDecoration(
          border: PixelBorder.of(
            context,
            left: BorderSide(color: palette.line),
          ),
        ),
        child: ColoredBox(
          color: palette.surface,
          // Laid out once at the width it rests at, as the page is (L45),
          // while the margin narrows or widens with the panel around it.
          child: ClipRect(
            child: OverflowBox(
              alignment: Alignment.topLeft,
              minWidth: laidWidth,
              maxWidth: laidWidth,
              child: BoxPlace(
                // The margin is its threads' boxes' place, half of which each
                // grows to with the caret (polish.md, *4*).
                child: Stack(
                  fit: StackFit.expand,
                  children: [
                    AnimatedSwitcher(
                      duration: motion.medium,
                      switchInCurve: Motion.curve,
                      switchOutCurve: Motion.reverseCurve,
                      layoutBuilder: (current, previous) => Stack(
                        fit: StackFit.expand,
                        children: [...previous, ?current],
                      ),
                      child: switch (shows) {
                        // Under the head, the decision's own header without its ‹.
                        PageQuestionShows(:final question) => Padding(
                          key: ValueKey(shows),
                          padding: const EdgeInsets.only(top: marginHead),
                          child: ColoredBox(
                            color: palette.page,
                            child: _PageQuestion(page: page, id: question),
                          ),
                        ),
                        // Under the head, its filter on a row of its own
                        // (look.md, *Tabs*), then, until the page's view
                        // comes, its agent's face where its cards will
                        // stand, once it has been on its way a while
                        // (loading.md, *No empty state before the view
                        // knows*).
                        _ => Stack(
                          key: const ValueKey(PageList),
                          fit: StackFit.expand,
                          children: [
                            WaitsFor(
                              wait: waits.wait,
                              chat: waits.chat,
                              frame: (face) => Padding(
                                padding: EdgeInsets.only(
                                  top:
                                      marginHead +
                                      ThreadsFilterTabs.heightOn(context),
                                ),
                                child: face,
                              ),
                              builder: (_) => _MarginCards(
                                page: page,
                                shows: shows,
                                places: places,
                                showingNotes: showingNotes,
                                showingQuestions: showingQuestions,
                                pageWidth: pageWidth,
                                cards: cards,
                                rested: rested,
                                onShowVersion: onShowVersion,
                                composer: composer,
                                filter: _filter,
                                onLevel: widget.onLevel,
                              ),
                            ),
                            Positioned(
                              left: 0,
                              top: marginHead,
                              right: 0,
                              child: ThreadsFilterTabs(
                                chosen: _filter,
                                onChosen: _choose,
                              ),
                            ),
                          ],
                        ),
                      },
                    ),
                    Positioned(
                      left: 0,
                      top: 0,
                      right: 0,
                      height: marginHead,
                      child: _MarginHead(
                        page: page,
                        shows: shows,
                        onClose: onClose,
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// The margin's head (design page 14's `.mh`), on the surface with its line
/// under it: over the cards, Threads and how many questions and threads
/// wait open, and ×, which puts the margin away, back to the page, its
/// filter on a row of its own under it ([ThreadsFilterTabs]); over a
/// question, ‹
/// Threads, back to the cards, which it is of the page's open questions in
/// page order, as `1 of 2`, ‹ and › to the one before and the one after,
/// round from the last to the first, and ×. The one cross-fades into the
/// other.
class _MarginHead extends ConsumerWidget {
  const _MarginHead({
    required this.page,
    required this.shows,
    required this.onClose,
  });

  final PageId page;
  final PageShows shows;
  final VoidCallback onClose;

  /// What its × says.
  static const _closes = 'Back to the page';

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final panel = PageShowingScope.of(context, ref);
    final questions = questionsInPageOrder(
      ref.watch(pageQuestionsProvider(page)),
      ref.watch(pageReadingProvider(page)),
    );
    if (shows case PageQuestionShows(:final question)) {
      final open = [for (final each in questions) each.id];
      final at = open.indexOf(question);
      void step(int by) =>
          panel.showOnPage(PageQuestionShows(open[(at + by) % open.length]));
      return MarginHead(
        count: null,
        closes: _closes,
        onClose: onClose,
        instead: [
          BackToThreads(onTap: () => panel.focusOnPage(const PageList())),
          const Spacer(),
          if (at >= 0) ...[
            Text(
              '${at + 1} of ${open.length}',
              style: MarginHead.styleOf(context),
            ),
            _StepButton(
              label: 'The question before',
              back: true,
              small: true,
              onTap: () => step(-1),
            ),
            _StepButton(
              label: 'The question after',
              small: true,
              onTap: () => step(1),
            ),
          ],
        ],
      );
    }
    // How many, once the page's view says.
    final notes = ref.watch(pageViewProvider(page)).value?.notes;
    return MarginHead(
      count: notes == null
          ? null
          : questions.length + notes.where((note) => note.open).length,
      closes: _closes,
      onClose: onClose,
    );
  }
}

/// How far down a page is, [y], and how tall, [height], in its own pixels,
/// in a window [viewport] big, as it last told (L95).
@immutable
class PageScroll {
  const PageScroll({this.y = 0, this.height = 0, this.viewport = Size.zero});

  final double y;
  final double height;
  final Size viewport;

  @override
  bool operator ==(Object other) =>
      other is PageScroll &&
      other.y == y &&
      other.height == height &&
      other.viewport == viewport;

  @override
  int get hashCode => Object.hash(y, height, viewport);
}

/// What a page's pane had of its page besides its view as it went, kept
/// with its view while its chat is away, for the next pane of it to take
/// up (L192): where the page last told its notes and questions are, for
/// its margin. Its version, its place and what it's dressed in are its
/// view's life's ([AgentPageLife]).
@immutable
class _Left {
  const _Left({
    required this.viewport,
    required this.places,
    required this.showingNotes,
    required this.showingQuestions,
    required this.scroll,
  });

  final Size viewport;
  final PagePlaces? places;
  final Set<String> showingNotes;
  final Set<String> showingQuestions;
  final PageScroll scroll;
}

/// The page's margin, [child], with the page's one scrollbar at its end
/// (L95), a page's and a Markdown file's in Files (A301): the app's own,
/// as the chat's thread draws it, as long as the page is tall and as far
/// down as [scroll] tells, which a drag on its thumb scrolls the page to
/// ([onScrollTo]), in the page's pixels, the page laid out [pageWidth]
/// wide in the window's points. The wheel over the margin turns the page's
/// own ([onWheel]; L371), and a touchpad's fingers scroll the page itself
/// ([onScrollDown]), once what is under the pointer can't scroll that way,
/// as a card's thread or a question's.
///
/// With [atPage], as a question whole in the margin has its own scrollbar
/// at the margin's end, the page's stands at the page's own edge instead,
/// by the line between them and clear of the line's reach, so that each
/// stands beside what it scrolls (L109): laid out [besidePage] wider, to
/// the margin's left.
///
/// Beside an issue's talk ([PageMarginScroll.besideTalk]; A429), which the
/// app draws and scrolls, its scrollbar with it, the wheel and a touchpad
/// over the margin scroll that alone.
class PageMarginScroll extends StatefulWidget {
  const PageMarginScroll({
    super.key,
    required this.scroll,
    required this.pageWidth,
    required this.atPage,
    required ValueChanged<double> this.onScrollTo,
    required this.onScrollDown,
    required this.onWheel,
    required this.child,
  });

  const PageMarginScroll.besideTalk({
    super.key,
    required this.onScrollDown,
    required this.onWheel,
    required this.child,
  }) : scroll = const AlwaysStoppedAnimation(PageScroll()),
       pageWidth = 0,
       atPage = false,
       onScrollTo = null;

  /// How much wider than the margin it is laid out, to its left, to stand
  /// the page's scrollbar at the page's edge.
  static double besidePage(bool atPage) =>
      atPage ? SideLine.reach + _PageMarginScrollState._reach : 0;

  final ValueListenable<PageScroll> scroll;
  final double pageWidth;
  final bool atPage;

  /// What a drag on its scrollbar's thumb does; none for no scrollbar.
  final ValueChanged<double>? onScrollTo;
  final void Function(double by, {required bool glides}) onScrollDown;

  /// A wheel's turn [by] the window's points down, as Flutter's embedder
  /// made it of a notch, [y] points down from its top, level with the
  /// page's own (L371).
  final void Function(double by, {required double y}) onWheel;
  final Widget child;

  @override
  State<PageMarginScroll> createState() => _PageMarginScrollState();
}

class _PageMarginScrollState extends State<PageMarginScroll> {
  late final _bar = _BarScroll(onWheel: _wheel);

  /// Whether the bar is being brought to where the page told it is, which
  /// scrolls the page nowhere.
  bool _following = false;

  /// How far down from its top the wheel turned last, as it heard it
  /// before what's under the pointer took it or left it (L371).
  double _wheelY = 0;

  /// The touchpad's gestures a card's thread took, by their pointers, which
  /// scroll that thread alone, never the page (patches/c6, rule 8).
  final _taken = <int>{};

  @override
  void initState() {
    super.initState();
    widget.scroll.addListener(_told);
    _bar.addListener(_moved);
  }

  @override
  void didUpdateWidget(PageMarginScroll oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.scroll != widget.scroll) {
      oldWidget.scroll.removeListener(_told);
      widget.scroll.addListener(_told);
    }
    if (oldWidget.pageWidth != widget.pageWidth) _followSoon();
  }

  @override
  void dispose() {
    widget.scroll.removeListener(_told);
    _bar.dispose();
    super.dispose();
  }

  /// The window's points a page's pixel.
  double get _scale {
    final width = widget.scroll.value.viewport.width;
    return width > 0 ? widget.pageWidth / width : 1;
  }

  void _told() {
    if (!mounted) return;
    setState(() {});
    _followSoon();
  }

  /// Brings the bar to where the page is, once it is laid out as tall.
  void _followSoon() =>
      WidgetsBinding.instance.addPostFrameCallback((_) => _follow());

  void _follow() {
    if (!mounted || !_bar.hasClients) return;
    final position = _bar.position;
    // Not while its thumb is held.
    if (position.isScrollingNotifier.value) return;
    final to = clampDouble(
      widget.scroll.value.y * _scale,
      position.minScrollExtent,
      position.maxScrollExtent,
    );
    if (to == position.pixels) return;
    _following = true;
    position.jumpTo(to);
    _following = false;
  }

  void _moved() {
    if (_following || !_bar.hasClients) return;
    widget.onScrollTo?.call(_bar.position.pixels / _scale);
  }

  /// A wheel's turn [by] the window's points down, as Flutter's embedder
  /// makes it of a notch, over the margin or its scrollbar: the page's own
  /// wheel turns, level with the pointer, so that the page moves as far
  /// and over the same time as under its own wheel (L371).
  void _wheel(double by) => widget.onWheel(by, y: _wheelY);

  void _signal(PointerSignalEvent event) {
    if (event is! PointerScrollEvent || event.scrollDelta.dy == 0) return;
    _wheelY = event.localPosition.dy;
    // After what is under the pointer, which hears it first, and takes it
    // while it can scroll that way.
    GestureBinding.instance.pointerSignalResolver.register(
      event,
      (event) => _wheel((event as PointerScrollEvent).scrollDelta.dy),
    );
  }

  /// A touchpad's fingers moving over the margin: the page follows them,
  /// as it does under them.
  void _pan(PointerPanZoomUpdateEvent event) {
    if (_taken.contains(event.pointer)) return;
    final moved = event.localPanDelta.dy;
    if (moved == 0) return;
    widget.onScrollDown(-moved / _scale, glides: false);
  }

  @override
  Widget build(BuildContext context) {
    final scroll = widget.scroll.value;
    final atPage = widget.atPage;
    return Listener(
      onPointerSignal: _signal,
      onPointerPanZoomUpdate: _pan,
      onPointerPanZoomEnd: (event) => _taken.remove(event.pointer),
      child: NotificationListener<TakenPan>(
        onNotification: (taken) {
          _taken.add(taken.pointer);
          return true;
        },
        child: Stack(
          fit: StackFit.expand,
          children: [
            Positioned(
              left: PageMarginScroll.besidePage(atPage),
              top: 0,
              right: 0,
              bottom: 0,
              child: widget.child,
            ),
            if (widget.onScrollTo != null)
              Positioned(
                left: atPage ? 0 : null,
                top: 0,
                right: atPage ? null : 0,
                bottom: 0,
                width: _reach,
                child: ScrollConfiguration(
                  // Its one bar is the one below, on every platform.
                  behavior: ScrollConfiguration.of(
                    context,
                  ).copyWith(scrollbars: false, overscroll: false),
                  child: QuietScrollbar(
                    controller: _bar,
                    follows: true,
                    child: SingleChildScrollView(
                      controller: _bar,
                      physics: const ClampingScrollPhysics(),
                      child: SizedBox(
                        width: _reach,
                        height: scroll.height * _scale,
                      ),
                    ),
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }

  /// How wide the bar's room is at the margin's end: the app's one
  /// scrollbar's band, which it widens in as you reach for it.
  static const _reach = QuietScrollbar.band;
}

/// The scrollbar's scroll beside the margin, whose wheel scrolls the page
/// ([onWheel]) rather than itself: the bar follows as the page tells
/// where it went.
class _BarScroll extends ScrollController {
  _BarScroll({required this.onWheel});

  final ValueChanged<double> onWheel;

  @override
  ScrollPosition createScrollPosition(
    ScrollPhysics physics,
    ScrollContext context,
    ScrollPosition? oldPosition,
  ) => _BarPosition(
    onWheel: onWheel,
    physics: physics,
    context: context,
    oldPosition: oldPosition,
    debugLabel: debugLabel,
  );
}

class _BarPosition extends ScrollPositionWithSingleContext {
  _BarPosition({
    required this.onWheel,
    required super.physics,
    required super.context,
    super.oldPosition,
    super.debugLabel,
  }) : super(keepScrollOffset: false);

  final ValueChanged<double> onWheel;

  @override
  void pointerScroll(double delta) => onWheel(delta);
}

/// The margin's cards (design page 9, *At rest*; design page 14, v9's step
/// 3 and v10's rule 3; A78): each of the page's open questions and threads,
/// a card level with its element where that shows at the page's state,
/// pushed down past the one above rather than over it, moving with the
/// page as it scrolls, and staying under the head while its element still
/// shows there; those whose element doesn't show at the page's state, or
/// is gone, at the margin's top under the head, saying their state, where
/// a click takes the page to them; and a new note's card, level with what
/// you clicked. The focused note's card shows whole, a resolved one's too;
/// every other folds to its line, and resting on one unfolds it where it
/// stands, under the pointer, by the margin's rule (threads/p9 B; A110), a
/// thread to its last reply and a question to its options or where it
/// stands, raised as it unfolds, until the pointer leaves it.
/// Resolved threads wait at the margin's foot, with the settled questions
/// (L135); a question's card that settles folds away where it stood. A
/// click on the margin around them lets the focused one go. With none, it
/// says how to pin a note.
class _MarginCards extends ConsumerStatefulWidget {
  const _MarginCards({
    required this.page,
    required this.shows,
    required this.places,
    required this.showingNotes,
    required this.showingQuestions,
    required this.pageWidth,
    required this.cards,
    required this.rested,
    required this.onShowVersion,
    required this.filter,
    this.composer,
    this.onLevel,
  });

  final PageId page;
  final PageShows shows;

  /// Which of its cards it shows.
  final ThreadsFilter filter;

  /// Scrolls the page down by as many of its pixels.
  final ValueChanged<double>? onLevel;

  final ValueListenable<PagePlaces?> places;
  final Set<String> showingNotes;
  final Set<String> showingQuestions;
  final double pageWidth;
  final ValueNotifier<Map<String, Rect>> cards;
  final ValueNotifier<String?> rested;
  final VoidCallback onShowVersion;
  final ({double top, Widget child})? composer;

  @override
  ConsumerState<_MarginCards> createState() => _MarginCardsState();
}

class _MarginCardsState extends ConsumerState<_MarginCards> {
  /// Each note deleted since its card showed (S81), or that left its
  /// filter, resolved under Open or opened again under Resolved: its card as
  /// it was, whole or not, folding away at the top it stood at.
  final _leaving = LeavingCards<({PageNote note, bool whole})>();

  /// Each question that left its filter since its card showed, as one that
  /// settles under Open (L135): its card as it was, folding away at the top
  /// it stood at.
  final _questionsLeaving = LeavingCards<Decision>();

  @override
  Widget build(BuildContext context) {
    final _MarginCards(
      :page,
      :shows,
      :places,
      :showingNotes,
      :showingQuestions,
      :pageWidth,
      :cards,
      :onShowVersion,
      :filter,
    ) = widget;
    final panel = PageShowingScope.of(context, ref);
    final view = ref.watch(pageViewProvider(page)).value;
    final reading = ref.watch(pageReadingProvider(page));
    final listed = {
      for (final listed in ref.watch(listedDecisionsProvider))
        listed.decision.id: listed.question,
    };
    final written = view?.notes ?? const <PageNote>[];
    final focused = switch (shows) {
      PageNoteShows(:final note) => note,
      _ => null,
    };
    final ordered = notesInPageOrder(written, reading);
    // Its filter's (patches/c6, rule 10), and the one focused as it left
    // them, resolved under Open, until it folds: a resolved thread's card
    // is a card as any other. Choosing a filter that doesn't show the one
    // focused folds it first ([_PageMarginState._choose]).
    final notes = [
      for (final note in ordered)
        if (note.id == focused || filter.shows(open: note.open)) note,
    ];
    final settled = filter.shows(open: false)
        ? ref.watch(pageSettledQuestionsProvider(page))
        : const <Decision>[];
    final questions = questionsInPageOrder([
      if (filter.shows(open: true)) ...ref.watch(pageQuestionsProvider(page)),
      ...settled,
    ], reading);
    // A question's card that leaves those it shows, settled under Open,
    // folds away where it stood, and one that comes, settled under
    // Resolved, opens in where it stands; as another filter is chosen,
    // they stand or go at once.
    final questionsLeaving = _questionsLeaving.now(
      {
        for (final question in questions)
          '$_questionKey${question.id.value}': question,
      },
      filter: filter,
      at: cards.value,
    );
    final cardedNotes = {for (final note in notes) note.id};
    final composer = widget.composer;
    final whole = composer == null && cardedNotes.contains(focused)
        ? focused
        : null;
    // A card whose note is gone from the thread, deleted, or from its
    // filter, folds away where it stood.
    final leaving = view == null
        ? _leaving.left
        : _leaving.now(
            {
              for (final note in notes)
                '$_noteKey${note.id}': (note: note, whole: note.id == whole),
            },
            filter: filter,
            at: cards.value,
          );
    // Those whose element doesn't show at the page's state, at the top.
    final pinned = {
      for (final question in questions)
        if (!showingQuestions.contains('${question.id.value}'))
          '$_questionKey${question.id.value}',
      for (final note in notes)
        if (!showingNotes.contains(note.id)) '$_noteKey${note.id}',
    };
    // A card's element where the page shows it, in the margin's points;
    // none for one not found.
    Rect? elementOf(String key) {
      final placed = places.value;
      final scale = placed != null && placed.viewport.width > 0
          ? pageWidth / placed.viewport.width
          : 1.0;
      final rect = key.startsWith(_questionKey)
          ? placed?.questions[key.substring(_questionKey.length)]
          : placed?.notes[key.substring(_noteKey.length)];
      if (rect == null) return null;
      return Rect.fromLTRB(
        rect.left * scale,
        rect.top * scale,
        rect.right * scale,
        rect.bottom * scale,
      );
    }

    // A question's card, as it shows among the others and as it folds away
    // once settled; a settled one's saying what settled it.
    Widget openQuestionCard(Decision question, {required bool unfolded}) =>
        switch (pageStandsOf(
          question,
          ref.watch(agentNameProvider(question.chat)),
          late: ref.watch(answerLateProvider(question.id)),
        )) {
          (:final stands, :final after) => _QuestionCard(
            question: question,
            text: listed[question.id] ?? questionTextOf(ref, question),
            stands: question.open ? stands : settledStandsOf(question),
            on: [
              onLineOf(
                reading.questionsOn[question.id],
                reading.nameOf(question.pageAt ?? ''),
              ),
              if (question.open) ?after else ?settledTitleOf(question),
            ].where((part) => part.isNotEmpty).join(' · '),
            unfolded: unfolded,
            onOpen: () => panel.showOnPage(PageQuestionShows(question.id)),
          ),
        };

    return MarginCards(
      // Under the head and the filter's row.
      top: marginHead + ThreadsFilterTabs.heightOn(context) + marginSide,
      headFoot: marginHead + ThreadsFilterTabs.heightOn(context),
      // In the page's pixels, as the page scrolls.
      onLevel: switch (widget.onLevel) {
        final onLevel? => (by) {
          final placed = places.value;
          final scale = placed != null && placed.viewport.width > 0
              ? pageWidth / placed.viewport.width
              : 1.0;
          onLevel(by / scale);
        },
        null => null,
      },
      elementOf: elementOf,
      levels: (places, pageWidth),
      relayout: places,
      pinned: pinned,
      composer: composer,
      rects: cards,
      resting: widget.rested,
      whole: whole == null ? null : '$_noteKey$whole',
      held: {
        for (final MapEntry(:key, :value) in leaving.entries) key: value.top,
        for (final MapEntry(:key, :value) in questionsLeaving.entries)
          key: value.top,
      },
      onTapAround: focused == null
          ? null
          : () => panel.focusOnPage(const PageList()),
      cards: [
        for (final question in questions)
          MarginCard(
            '$_questionKey${question.id.value}',
            // Wrapped as it folds away once settled, so that it folds from
            // there.
            (resting) => Grow(
              open: true,
              grows: _questionsLeaving.came.contains(
                '$_questionKey${question.id.value}',
              ),
              onGone: () {},
              child: openQuestionCard(question, unfolded: resting),
            ),
          ),
        for (final note in notes)
          if ('$_noteKey${note.id}' case final key)
            MarginCard(
              key,
              (resting) => Grow(
                open: true,
                grows: false,
                onGone: () {},
                child: NoteCard(
                  page: page,
                  note: note,
                  // Rested on, it shows as it does focused (L116), but for
                  // its field, which waits for a click into it (L127).
                  look: note.id == whole || resting
                      ? ThreadCardLook.whole
                      : ThreadCardLook.line,
                  answers: note.id == whole,
                  focused: composer == null && note.id == focused,
                  raised: resting,
                  on: pinned.contains(key)
                      ? switch (noteOnOf(ref, page, note)) {
                          (:final element, :final rest) => onLineOf(
                            element,
                            rest,
                          ),
                        }
                      : null,
                  // One whose element shows is focused where it stands, the
                  // page levelled with it (rule 6); one at the top takes the
                  // page to it.
                  onFocus: note.id == focused
                      ? () {}
                      : pinned.contains(key)
                      ? () => panel.showOnPage(PageNoteShows(note.id))
                      : () => panel.focusOnPage(PageNoteShows(note.id)),
                  // Folded by a click on it, it lets its focus go, as
                  // Escape does.
                  onFold: () {
                    if (note.id == focused) {
                      panel.focusOnPage(const PageList());
                    }
                  },
                  onShowVersion: onShowVersion,
                ),
              ),
            ),
        for (final MapEntry(:key, value: left) in questionsLeaving.entries)
          MarginCard(
            key,
            (_) => Grow(
              open: false,
              grows: false,
              onGone: () {
                if (mounted) setState(() => _questionsLeaving.gone(key));
              },
              child: openQuestionCard(left.card, unfolded: false),
            ),
            rests: false,
          ),
        for (final MapEntry(:key, value: left) in leaving.entries)
          MarginCard(
            key,
            // Wrapped as it was carded, so that it folds away from there.
            (_) => Grow(
              open: false,
              grows: false,
              onGone: () {
                if (mounted) setState(() => _leaving.gone(key));
              },
              // On its way out, none of its replies is read.
              child: OnShow(
                active: false,
                child: NoteCard(
                  page: page,
                  note: left.card.note,
                  look: left.card.whole
                      ? ThreadCardLook.whole
                      : ThreadCardLook.line,
                  focused: false,
                  onFocus: () {},
                  onShowVersion: onShowVersion,
                ),
              ),
            ),
            rests: false,
          ),
      ],
      empty: MarginEmpty(
        filter == ThreadsFilter.resolved
            ? noResolvedThreads
            : 'Turn Note on and click anything on the page to pin a note '
                  'to it, or ${primaryClickName()} it.',
        under: marginHead + ThreadsFilterTabs.heightOn(context),
      ),
    );
  }
}

/// A note's card in the margin (design page 9's `.card`): folded, the first
/// line of your note and its replies, or Waits while your words in it wait
/// for Send notes ([standsOf]), a dot before them while one is a reply you
/// haven't read, and what it's [on] at which state, when given, as a card
/// at the margin's top says it; whole, its thread: what it's on at which
/// state, your words, the agent's replies, a dot before each you hadn't
/// read as it came whole, each version that answered it, and a field to
/// answer while it [answers], as it shows rested on too, but for that field
/// (L116: one card, never a second layout; L127). Showing whole, its
/// replies are read, and a reply that comes in meanwhile grows it to hold
/// it, as your click opens it (L310). Focused, it stands out in its
/// ring; [raised] alone, as the pointer rests on it, its shadow rises over
/// the others, the cards beside it sliding aside as it opens (L113). A
/// click anywhere on it calls [onFocus], and anywhere on it focused, on the
/// desktop, folds it, calling [onFold], but on its field, a link or an icon
/// ([CardClicks]; rule 5); its head stays at its top as its thread
/// scrolls (L170). Folding and opening, it glides to its new height as what
/// it shows cross-fades.
///
/// It is the review's thread inline too, under its lines (review.md,
/// *Threads inline*; A151), in the room the code gives it, a click on its
/// head folding it, [onHead], never one inside it, where its box and its
/// bubbles take their own. There, every thread not resolved stands open
/// (review-threads/p1 A), as a chat's thread that waits on you does: your
/// note, the replies between folded under N more, whose click is
/// [onMore], the newest and its box; N more opens it whole.
class NoteCard extends HookConsumerWidget {
  const NoteCard({
    super.key,
    required this.page,
    required this.note,
    required this.look,
    required this.focused,
    required this.onFocus,
    required this.onShowVersion,
    this.onFold,
    this.onHead,
    this.onMore,
    this.raised = false,
    this.answers = true,
    this.readsWhenSeen = false,
    this.on,
  });

  final PageId page;
  final PageNote note;

  /// Folded to its line, open, its entries between its first and its last
  /// folded under N more, or whole.
  final ThreadCardLook look;

  /// Whether it reads its replies only once each you haven't read has
  /// shown in it, as a review's card does (review-threads/p1 A): never one
  /// folded under N more, below what its own scroll shows, or past the
  /// code's view, so that each keeps its dot until you've seen it there.
  final bool readsWhenSeen;

  /// What a click on N more does, open.
  final VoidCallback? onMore;

  /// Whether its thread shows its field, whole.
  final bool answers;

  final bool focused;
  final VoidCallback onFocus;
  final VoidCallback onShowVersion;

  /// What a click on it focused does besides folding it in its margin, as
  /// letting its focus go; with none, the click does nothing.
  final VoidCallback? onFold;

  /// What a click on its head does, whole; none for a head a click passes
  /// through to the card.
  final VoidCallback? onHead;

  final bool raised;
  final String? on;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final palette = Palette.of(context);
    final reading = ref.watch(pageReadingProvider(page));
    final faded = !note.open || reading.gone(note.id);
    final row = ref.watch(agentPageProvider(page));
    final replies = standsOf(note, row);
    final whole = look == ThreadCardLook.whole;
    final open = look == ThreadCardLook.open;
    final (:seen, :onSeen) = _useSeen();
    final unread = _useReplies(
      ref,
      page,
      note,
      shows: whole || open,
      seesAll: !readsWhenSeen || note.unreadReplies.every(seen.contains),
    );
    final small = TextStyle(fontSize: FontSizes.xs, color: palette.ink3);
    // The margin's one card, a chat's thread's too (threads.md, *One core*;
    // A187), folded in page 9's own look; in a review, its left side in its
    // kind's colour (review-r6/p3 A).
    return _withSuggested(
      ref,
      page,
      ReviewThread.ofNote(note),
      MarginThreadCard(
        label: threadLabelOf(ref, note, noteOnOf(ref, page, note).element),
        edge: (row?.review ?? false)
            ? kindColourOf(ReviewThread.ofNote(note).kind, palette)
            : null,
        look: look,
        focused: focused,
        raised: raised,
        onOpen: onFocus,
        onFold: onFold,
        line: Padding(
          padding: const EdgeInsets.fromLTRB(12, 8, 12, 8),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            spacing: 2,
            children: [
              Row(
                spacing: 10,
                children: [
                  Expanded(
                    child: MessageLine(
                      note.words,
                      maxLines: 1,
                      softWrap: false,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontSize: FontSizes.s,
                        height: 1.45,
                        color: faded ? palette.ink3 : palette.ink,
                      ),
                    ),
                  ),
                  ?ThreadReplies.of(replies, unread: note.unread, style: small),
                  // Your act on it past its wait (A425's answer 2).
                  if (ref.watch(pageThreadLateProvider((page, note.id))))
                    Text('On its way', style: small),
                ],
              ),
              if (on case final on?)
                Text(
                  on,
                  maxLines: 1,
                  softWrap: false,
                  overflow: TextOverflow.ellipsis,
                  style: small,
                ),
            ],
          ),
        ),
        body: _NoteBody(
          page: page,
          note: note,
          unread: unread,
          answers: answers,
          whole: whole,
          onHead: onHead,
          onMore: onMore,
          onSeen: readsWhenSeen ? onSeen : null,
          onShowVersion: onShowVersion,
        ),
      ),
    );
  }
}

/// A note's card whole (design page 9, *A thread focused*), as the one
/// card draws a thread ([ThreadCardBody]): its head, what it's on at which
/// state, and when, with Resolve while it is open ([_NoteHead]), which
/// stays at its top as its thread scrolls (L170), a click on it taking
/// [onHead] when given; its thread ([_usePageEntries]), opening at its foot
/// and following what comes in there (L69; L171), a dot before each reply
/// [unread] names; and its field while it [answers], which waits for a
/// click into the thread, then opens in under it (L127), but none on a
/// finding, whose thread is its reviewer's, read-only (S131).
class _NoteBody extends HookConsumerWidget {
  const _NoteBody({
    required this.page,
    required this.note,
    required this.unread,
    required this.answers,
    required this.onHead,
    required this.onShowVersion,
    this.whole = true,
    this.onMore,
    this.onSeen,
  });

  final PageId page;
  final PageNote note;
  final Set<String> unread;
  final bool answers;
  final VoidCallback? onHead;
  final VoidCallback onShowVersion;

  /// Whether it shows every entry, or, open, its first, then its newest
  /// reply and what came after it, those between folded under N more,
  /// whose click is [onMore], its lines as they were above them and its
  /// draft for GitHub under them.
  final bool whole;
  final VoidCallback? onMore;

  /// Told each reply you haven't read that shows in it ([_usePageEntries]).
  final ValueChanged<String>? onSeen;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final drafts = _holdsDraft(ref, page, note);
    final draft = drafts ? _draftIn(note) : null;
    // A closed review's drafts stand, and it drafts no more (S291).
    final drafting = drafts && !_closedReview(ref, page);
    // A chip of a chat's answers brings its newest reply into sight (A236).
    final ask = footAskOf(ref, noteThread(page, note.id));
    return ThreadCardBody(
      padding: ThreadCardBody.notePadding,
      toFoot: ask.toFoot,
      onToFoot: ask.onToFoot,
      head: _NoteHead(
        page: page,
        note: note,
        previews: answers && !note.finding,
      ),
      onHead: onHead,
      before: [?_quoteOf(ref, page, ReviewThread.ofNote(note))],
      entries: _usePageEntries(
        context,
        ref,
        page,
        note,
        unread: unread,
        onShowVersion: onShowVersion,
        drafts: drafting,
        onSeen: onSeen,
      ),
      newest: _newestReplyIn(note),
      after: [
        if (draft != null)
          _SeenIn(
            key: const ValueKey('draft'),
            reply: draft.id,
            unread: unread,
            onSeen: onSeen,
            child: _drawnDraftOf(page, note, draft),
          ),
      ],
      calls: _callsIn(note),
      whole: whole,
      onMore: onMore,
      // Open, it stands under a review's lines alone (review-threads/p1 A).
      openRoom: 1,
      box: answers && !note.finding
          ? _NoteField(
              page: page,
              box: noteBoxOf(page, note),
              note: note.id,
              open: note.open,
              drafts: drafting,
              draft: draft?.id,
            )
          : null,
    );
  }
}

/// Whether [page] is a review that closed (S291; review/p7 A): its drafts
/// for GitHub stand in its threads, and it drafts none more, as Post sends
/// none of it.
bool _closedReview(WidgetRef ref, PageId page) =>
    ref.watch(reviewClosedProvider(page)) != null;

/// Whether [note]'s thread, on [page], holds a draft for GitHub (S258;
/// A197): your note on a PR's review's lines, whose card has Draft comment
/// under its box, as GitHub's threads' cards do ([GitHubThreadCard]);
/// never one on the review itself. A closed review's note in one of
/// GitHub's threads, and your review's summary's, hold theirs too, as
/// their threads are all it keeps (S291; review/p7 A).
bool _holdsDraft(WidgetRef ref, PageId page, PageNote note) =>
    switch (reviewDraftKindOf(note.first)) {
      ReviewDraftKind.line => true,
      ReviewDraftKind.reply ||
      ReviewDraftKind.summary => _closedReview(ref, page),
      null => false,
    } &&
    (ref.watch(agentPageProvider(page))?.review ?? false) &&
    ref.watch(
      reviewShownProvider(
        page,
      ).select((review) => review.value?.ofPull ?? false),
    );

/// Whether [entry], in a note's thread, calls you, as an agent's message
/// does in a chat's ([callsYou]): its agent's reply, or a reviewer's
/// finding.
bool _callsYou(PageEntry entry) =>
    entry.kind == PageEntryKind.reply || entry.kind == PageEntryKind.finding;

/// The entries of [note]'s thread that call you ([_callsYou]), by the keys
/// its card draws them by ([FollowsFoot.calls]).
Set<Object> _callsIn(PageNote note) => {
  for (final entry in note.thread)
    if (_callsYou(entry)) (entry.kind, entry.id, entry.at),
};

/// A note's thread folded to one line inline, under the lines it's on, as
/// the review's are (review.md, *Threads inline*; round 4's `.th-fold`;
/// A151): its thread's icon, a check once resolved; the face of the agent
/// in it, its page's, a finding's reviewer's (S131), or the chat's whose
/// agent wrote its own note (S333); its note's words, then its latest
/// reply's, muted; and where it stands at its end, as its folded card says
/// it ([standsOf]), a dot before it while a reply, or the agent's own
/// note, is one you haven't read. Resolved, its note's words whole, muted,
/// never cut at half the line, and Resolved at its end (review-threads/p1
/// A; design page 62's `.tf.done.whole`). Its card's ground and line,
/// folded (n65). A click opens it, [onOpen].
class NoteFold extends ConsumerWidget {
  const NoteFold({
    super.key,
    required this.page,
    required this.note,
    required this.onOpen,
  });

  final PageId page;
  final PageNote note;
  final VoidCallback onOpen;

  /// How tall its line stands, within the room above and under it.
  static const height = 30.0;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final palette = Palette.of(context);
    final row = ref.watch(agentPageProvider(page));
    final reading = ref.watch(pageReadingProvider(page));
    final faded = !note.open || reading.gone(note.id);
    final chat = note.agents
        ? writerOf(ref, note.first)
        // As it draws ([DrawnChats]), so that the server telling you saw
        // it builds nothing (A280).
        : ref
              .watch(
                chatsProvider.select((chats) {
                  final all = chats.value ?? const <Chat>[];
                  final holder = all
                      .where((each) => each.id == row?.chat)
                      .firstOrNull;
                  // A finding's reviewer, by its name in the holder's team
                  // (S131).
                  if (note.first case PageEntry(
                    kind: PageEntryKind.finding,
                    :final by?,
                  )) {
                    final member = (holder?.members ?? const <Member>[])
                        .where((each) => each.name == by)
                        .firstOrNull;
                    return DrawnChats([
                      ?all.where((each) => each.id == member?.chat).firstOrNull,
                    ]);
                  }
                  return DrawnChats([?holder]);
                }),
              )
              .chats
              .firstOrNull;
    final latest = note.thread
        .where((entry) => entry.kind == PageEntryKind.reply)
        .lastOrNull
        ?.words;
    final small = TextStyle(fontSize: FontSizes.xs, color: palette.ink3);
    final words = MessageLine(
      note.words,
      maxLines: 1,
      softWrap: false,
      overflow: TextOverflow.ellipsis,
      style: TextStyle(
        fontSize: FontSizes.s,
        fontWeight: FontWeight.w600,
        color: faded ? palette.ink3 : palette.ink,
      ),
    );
    return Semantics(
      container: true,
      button: true,
      label: threadLabelOf(ref, note, noteOnOf(ref, page, note).element),
      onTap: onOpen,
      child: MouseRegion(
        cursor: SystemMouseCursors.click,
        child: GestureDetector(
          behavior: HitTestBehavior.opaque,
          onTap: onOpen,
          child: Padding(
            padding: const EdgeInsets.symmetric(
              vertical: (threadFoldHeight - height) / 2,
            ),
            child: Container(
              height: height,
              padding: const EdgeInsets.symmetric(horizontal: 10),
              decoration: BoxDecoration(
                color: palette.page,
                borderRadius: BorderRadius.circular(Radii.control(height)),
                border: PixelBorder.allOf(context, color: palette.line2),
              ),
              child: DefaultTextStyle.merge(
                maxLines: 1,
                softWrap: false,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(fontSize: FontSizes.s, color: palette.ink2),
                child: Row(
                  spacing: 8,
                  children: [
                    Glyph(
                      note.open ? Glyphs.thread : Glyphs.check,
                      size: 14,
                      color: palette.ink3,
                    ),
                    if (chat != null)
                      Avatar(
                        seed: chat.avatarSeed,
                        colors: AvatarPalettes.of(chat.palette),
                        size: 16,
                        ring: palette.page,
                      ),
                    if (note.open) ...[
                      Flexible(child: words),
                      Expanded(
                        child: switch (latest) {
                          final words? => MessageLine(
                            words,
                            maxLines: 1,
                            softWrap: false,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              fontSize: FontSizes.s,
                              color: palette.ink3,
                            ),
                          ),
                          null => const SizedBox.shrink(),
                        },
                      ),
                    ] else
                      Expanded(child: words),
                    ?ThreadReplies.of(
                      note.open ? standsOf(note, row) : resolvedLabel,
                      unread: note.unread,
                      style: small,
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// A note's head in its thread (design page 9, *A thread focused*), as a
/// thread's card's head stands ([CardHead]): what it's on at which state,
/// and when, with Resolve while it is open ([ResolveButton]), which
/// resolves it as you ([_resolveIn]) and takes its own click, never its
/// card's, shown only rested on, clicked or tapped (shell.md, *An item's
/// actions are icons*; L117).
class _NoteHead extends HookConsumerWidget {
  const _NoteHead({
    super.key,
    required this.page,
    required this.note,
    this.previews = false,
  });

  final PageId page;
  final PageNote note;

  /// Whether its thread's box stands under it, whose Preview it holds in a
  /// review (review.md, *Round 6*'s *A note's card*).
  final bool previews;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final at = note.first.at;
    final now = useTime(
      ref.watch(clockProvider),
      (now) => stampLabelChanges(at, now),
    );
    return CardHead(
      title: switch (noteOnOf(ref, page, note)) {
        (:final element, :final rest) => CardOn(
          element: element,
          rest: [
            if (rest.isNotEmpty) rest,
            // Your act on it past its wait, in its time's place (A425's
            // answer 2).
            if (ref.watch(pageThreadLateProvider((page, note.id))))
              'On its way'
            else
              stampLabel(at, now),
          ].join(' · '),
        ),
      },
      actions: [
        if (previews &&
            ref.watch(
              agentPageProvider(page).select((row) => row?.review ?? false),
            ))
          PreviewToggle(box: noteBoxOf(page, note)),
        if (note.open && !note.finding)
          ResolveButton(
            onResolve: () => unawaited(
              _resolveIn(
                ProviderScope.containerOf(context, listen: false),
                page,
                note.id,
                PageShowingScope.of(context, ref),
              ),
            ),
          ),
      ],
    );
  }
}

/// A note's thread on the phone's sheet (design page 9, *A thread*): its
/// head, what it's on at which state, and when, with Resolve while it is
/// open ([_NoteHead]), then its entries ([_usePageEntries]), a dot before
/// each reply [unread] names. What comes in opens in at its end, as in the
/// chat's thread (motion.md, *The thread*; L69).
class _CardThread extends HookConsumerWidget {
  const _CardThread({
    required this.page,
    required this.note,
    required this.unread,
    required this.onShowVersion,
    this.drafts = false,
  });

  final PageId page;
  final PageNote note;

  /// The replies a dot marks, as ones you hadn't read as it came whole.
  final Set<String> unread;

  final VoidCallback onShowVersion;

  /// Whether its thread holds a draft for GitHub (A197), which stands at
  /// its foot ([ThreadDraft]), as on its card in the margin ([_NoteBody]).
  final bool drafts;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final draft = drafts ? _draftIn(note) : null;
    // A closed review's drafts stand, and it drafts no more (S291).
    final drafting = drafts && !_closedReview(ref, page);
    return GlideColumn(
      gap: 8,
      children: [
        _NoteHead(
          key: const ValueKey('on'),
          page: page,
          note: note,
          previews: !note.finding,
        ),
        ?_quoteOf(ref, page, ReviewThread.ofNote(note)),
        ..._usePageEntries(
          context,
          ref,
          page,
          note,
          unread: unread,
          onShowVersion: onShowVersion,
          drafts: drafting,
        ),
        if (draft != null)
          _drawnDraftOf(page, note, draft, key: const ValueKey('draft')),
      ],
    );
  }
}

/// [note]'s draft for GitHub, [draft], as its thread draws it: your
/// comment on its lines, which Start a review drafted into your pending
/// review, Pending, as a reply Comment drafted in GitHub's thread is
/// (S516; [PendingReply]); a draft its agent was asked for, as the draft
/// it is ([ThreadDraft]).
Widget _drawnDraftOf(PageId page, PageNote note, PageEntry draft, {Key? key}) =>
    ReviewThread.ofNote(note).kind == ReviewBox.comment
    ? PendingReply(
        key: key,
        page: page,
        note: note,
        draft: draft,
        box: noteBoxOf(page, note),
      )
    : ThreadDraft(
        key: key,
        page: page,
        note: note,
        draft: draft,
        box: noteBoxOf(page, note),
      );

/// What [thread]'s card, on [page], quotes of its lines as they were
/// (S284; A196; A223), in a review alone: your note's outdated, its lines
/// changed or its file gone, or whose lines no file of the review holds,
/// as no line of the code is them now; GitHub's the same, as the server
/// read them ([reviewThreadQuoteOf]). None for one it doesn't quote. It
/// reads only whether the page is a review of its row, so that what else
/// changes in the row, as a reply on another thread, builds no card again.
_LinesAsTheyWere? _quoteOf(WidgetRef ref, PageId page, ReviewThread thread) {
  final review = ref.watch(
    agentPageProvider(page).select((row) => row?.review ?? false),
  );
  if (!review) return null;
  final quote = ref.watch(
    reviewShownProvider(
      page,
    ).select((review) => reviewThreadQuoteOf(thread, review.value)),
  );
  return switch (quote) {
    (:final first, :final text) => _LinesAsTheyWere(
      key: const ValueKey('as they were'),
      first: first,
      text: text,
      // Coloured by its file's grammar, as the code's lines are, its
      // file's colours at the commit it was written on being nowhere to
      // read (A306's answer 4).
      grammar: switch (reviewThreadWrittenOf(thread)?.file ??
          thread.github?.path) {
        final path? => grammarOf(path),
        null => null,
      },
    ),
    null => null,
  };
}

/// Whether [entry] stands among its thread's entries ([_usePageEntries]): a
/// PR's review's drafts for GitHub (S258) stand at the thread's foot, the
/// latest alone ([ThreadDraft]); your note with no words at all, as
/// Resolve begins one in GitHub's thread (S304), says nothing.
bool _drawnIn(PageEntry entry) => switch (entry.kind) {
  PageEntryKind.draft || PageEntryKind.discard => false,
  PageEntryKind.note || PageEntryKind.write =>
    (entry.words ?? '').trim().isNotEmpty ||
        entry.images.isNotEmpty ||
        entry.asksDraft,
  _ => true,
};

/// Where [note]'s newest reply stands among its thread's entries
/// ([_usePageEntries]): the latest its agent or its reviewer said in it,
/// a reply, its own note or a finding; null for none. A card standing
/// open shows it and what came after it, as your words since or that you
/// asked for a draft, under N more (review-threads/p1 A).
int? _newestReplyIn(PageNote note) {
  final at = [
    for (final entry in note.thread)
      if (_drawnIn(entry)) entry,
  ].lastIndexWhere(_saidToYou);
  return at < 0 ? null : at;
}

/// Whether [entry] is words said to you in a thread: its agent's reply or
/// own note (S333), or a reviewer's finding (S131).
bool _saidToYou(PageEntry entry) =>
    entry.kind == PageEntryKind.reply ||
    entry.kind == PageEntryKind.agentNote ||
    entry.kind == PageEntryKind.finding;

/// A note's thread's entries, [note]'s on [page], each by its own key, so
/// that a write deleted leaves alone: your note and what you wrote since,
/// each dimmed while it waits for Send notes, saying so, with Delete
/// ([WaitingToSend]; S81), then while it is Queued for its agent (L96);
/// its agent's replies, a reviewer's findings and its agent's own note
/// (S333), each with its face, its name and when, a dot before each reply
/// or own note [unread] names; and each version
/// that answered it, and what resolved it. Each message is drawn as the
/// chat's in a thread ([ThreadNote]; threads.md, *One core*; A187), with
/// its Copy and its words the chat's; what joins no thread stands as
/// nothing in its place, one widget for each entry. In a PR's review
/// (S258; A197), Draft comment with no words of yours says you asked for a
/// draft, and each post of a draft says it's on GitHub, a click opening
/// its page there; the draft itself stands at the thread's foot
/// ([ThreadDraft]), and a note with no words, as Resolve begins one in
/// GitHub's thread, stands as nothing. Where its thread holds a draft for
/// GitHub, [drafts], each of its agent's replies has Make it the draft
/// beside its Copy. Each [unread] names tells [onSeen] once it shows
/// ([_SeenIn]).
List<Widget> _usePageEntries(
  BuildContext context,
  WidgetRef ref,
  PageId page,
  PageNote note, {
  required Set<String> unread,
  required VoidCallback onShowVersion,
  bool drafts = false,
  ValueChanged<String>? onSeen,
}) {
  final panel = PageShowingScope.of(context, ref);
  final row = ref.watch(agentPageProvider(page));
  final entries = note.thread;
  final now = useTime(ref.watch(clockProvider), (now) {
    DateTime? soonest;
    for (final entry in entries) {
      final next = stampLabelChanges(entry.at, now);
      if (next != null && (soonest == null || next.isBefore(soonest))) {
        soonest = next;
      }
    }
    return soonest;
  });
  final chat = ref.watch(drawnChatOf(row?.chat)).chats.firstOrNull;
  final latest = row?.latestVersion;
  // A finding's reviewer, by its name in the team of the chat whose page
  // it is (S131), and its unit, by its lines' path.
  final reviewer = switch (note.first) {
    PageEntry(kind: PageEntryKind.finding, :final by?) =>
      ref
          .watch(
            chatsProvider.select((chats) {
              final members = chat?.members ?? const <Member>[];
              final member = members
                  .where((each) => each.name == by)
                  .firstOrNull;
              return DrawnChats([
                ?chats.value
                    ?.where((each) => each.id == member?.chat)
                    .firstOrNull,
              ]);
            }),
          )
          .chats
          .firstOrNull,
    _ => null,
  };
  // Its agent's own note's chat, whose agent wrote it (S333).
  final writer = writerOf(ref, note.first);
  final unit = !note.finding
      ? null
      : ref.watch(
          reviewShownProvider(page).select(
            (review) =>
                review.value?.unitOf(note.path.split('/').first)?.status,
          ),
        );
  bool queued(PageEntry entry) =>
      entry.yours && (row?.queued(entryNumberOf(entry.id)) ?? false);
  // Yours queued one after another share one line, under the last.
  final sharing = {
    for (var at = 0; at + 1 < entries.length; at++)
      if (queued(entries[at]) && queued(entries[at + 1])) entries[at],
  };
  final shown = [
    for (final entry in entries)
      if (_drawnIn(entry))
        KeyedSubtree(
          key: _entryKeyOf(entry),
          child: switch (entry.kind) {
            // Draft comment with no words of yours (A197).
            PageEntryKind.note || PageEntryKind.write
                when entry.asksDraft &&
                    (entry.words ?? '').trim().isEmpty &&
                    entry.images.isEmpty =>
              WaitingToSend(
                waits: row?.waits(entryNumberOf(entry.id)) ?? false,
                queued: queued(entry) ? queuedLabel(chat) : null,
                saysQueued: !sharing.contains(entry),
                onDelete: switch (entry.id) {
                  final id? =>
                    () => ref.read(pageActionsProvider).deleteNote(page, id),
                  null => null,
                },
                child: const InfoLineRow(
                  glyph: Glyphs.pullRequest,
                  what: 'You asked for a draft',
                ),
              ),
            // Waiting for Send notes, dimmed, saying so, with Delete
            // (S81).
            PageEntryKind.note || PageEntryKind.write => WaitingToSend(
              waits: row?.waits(entryNumberOf(entry.id)) ?? false,
              // Then Queued until its agent is given it (L96).
              queued: queued(entry) ? queuedLabel(chat) : null,
              saysQueued: !sharing.contains(entry),
              onDelete: switch (entry.id) {
                final id? =>
                  () => ref.read(pageActionsProvider).deleteNote(page, id),
                null => null,
              },
              // Its words back in the box, in their bubble's place, with
              // its images (S136).
              edit: switch (entry.id) {
                final id? => (
                  draft: ('page note edit', page, id),
                  words: entry.words ?? '',
                  chips: entry.chips,
                  images: switch (row?.chat) {
                    final chat? => () => keptImagesOf(
                      ref.read(backendProvider),
                      chat,
                      entry.images,
                    ),
                    // Never while it waits, which its row says.
                    null => null,
                  },
                  // On its way until the page's thread holds the edit it
                  // made, an answer lost on the way sent again under its
                  // id (A347).
                  keep: (going, words, images, chips) {
                    final backend = ref.read(backendProvider);
                    return ref
                        .read(goingProvider.notifier)
                        .send<PageEntry>(
                          going,
                          (sendId) => backend.editPageNote(
                            page,
                            id,
                            words,
                            images: images,
                            chips: chips,
                            sendId: sendId,
                          ),
                          landed: (sendId, {made}) =>
                              pageEntrySent(page, sendId, made: made),
                        );
                  },
                  shows: (box) => box,
                  // As its note's box lists, for the page's chat.
                  lists: listsForChat(ref, row?.chat),
                ),
                null => null,
              },
              // As a message of yours in a chat's thread is drawn, its
              // images under its words (S84; AGENTS.md, Code: one core),
              // read once its row names the chat that keeps them.
              child: ThreadNote(
                chat: row?.chat,
                bubble: Bubble([
                  YourMessage(
                    id: entry.id ?? '',
                    at: entry.at,
                    // The skills and files you picked in it as its
                    // agent gets them, which your words draw back as
                    // their chips (A175).
                    text: writtenFor(
                      entry.words ?? '',
                      entry.chips,
                      ref.watch(agentProvider(chat?.kind ?? AgentKind.unknown)),
                    ),
                    images: entry.images,
                  ),
                ]),
                face: chat,
                now: now,
              ),
            ),
            PageEntryKind.reply => ThreadNote(
              chat: row?.chat,
              bubble: Bubble([
                AgentMessage(
                  id: entry.id ?? '',
                  at: entry.at,
                  text: entry.words ?? '',
                ),
              ]),
              face: chat,
              now: now,
              unread: unread.contains(entry.id),
              // Its words as the thread's draft for GitHub, the agent still
              // their author (S304; A197).
              actions: [
                if (drafts)
                  if (entry.id != null)
                    MessageAction(
                      glyph: Glyphs.pullRequest,
                      label: makeDraftLabel,
                      onPressed: () => ref
                          .read(pageActionsProvider)
                          .makeDraft(page, note.id, entry),
                    ),
              ],
            ),
            // A finding resolves as its unit passes, or once a later
            // round came (S131).
            PageEntryKind.resolve => InfoLineRow(
              glyph: Glyphs.check,
              what: switch ((note.first, unit)) {
                (_, UnitStatus.passed) => 'Passed',
                (PageEntry(kind: PageEntryKind.finding, :final round?), _?) =>
                  'Fixed in round ${round + 1}',
                _ => 'Resolved',
              },
            ),
            // Its agent's own note (S333), as its reply is drawn, by the
            // chat whose agent wrote it, never yours to edit or delete.
            PageEntryKind.agentNote => ThreadNote(
              chat: row?.chat,
              bubble: Bubble([
                AgentMessage(
                  id: entry.id ?? '',
                  at: entry.at,
                  text: entry.words ?? '',
                ),
              ]),
              face: writer,
              // The agent's name over its words (threads.md, *The panel
              // is a page's margin*), the chat's that wrote it.
              name: writerNameOf(ref, entry),
              now: now,
              unread: unread.contains(entry.id),
            ),
            // A unit's reviewer's finding (S131): its name and round
            // over its words, its face its chat's in the team.
            PageEntryKind.finding => ThreadNote(
              chat: row?.chat,
              bubble: Bubble([
                AgentMessage(
                  id: entry.id ?? '',
                  at: entry.at,
                  text: entry.words ?? '',
                ),
              ]),
              face: reviewer,
              name: entry.by,
              detail: switch (entry.round) {
                final round? => 'round $round',
                null => null,
              },
              now: now,
            ),
            // Your reads join no thread, and its view's keeps no
            // delete, no send and no edit ([AgentPageView.gained]).
            // A drop, a coming back, a move, a review's commit or its
            // close is the page's, no note's.
            PageEntryKind.read ||
            PageEntryKind.delete ||
            PageEntryKind.send ||
            PageEntryKind.edit ||
            PageEntryKind.drop ||
            PageEntryKind.commit ||
            PageEntryKind.back ||
            PageEntryKind.move ||
            PageEntryKind.close ||
            PageEntryKind.draft ||
            PageEntryKind.discard => const SizedBox.shrink(),
            // Post review sent its draft (S258): it's on GitHub now, a click
            // opening its page there (A197).
            PageEntryKind.posted => InfoLineRow(
              glyph: Glyphs.pullRequest,
              what: _postedLabel,
              link: entry.url == null ? null : _postedLabel,
              onLink: switch (entry.url) {
                final url? => () => unawaited(
                  ref.read(launchLinkProvider)(
                    Uri.parse(url),
                    mode: LaunchMode.externalApplication,
                  ),
                ),
                null => null,
              },
            ),
            PageEntryKind.version => _VersionEntry(
              page: page,
              entry: entry,
              latest: entry.version == latest,
              onShow: () {
                final opened = _firstOpened(ref, row, entry);
                if (opened != null) {
                  panel.showOnPage(PageQuestionShows(opened));
                } else {
                  onShowVersion();
                }
              },
            ),
          },
        ),
  ];
  // Then your words on their way in it (A338).
  final going = _goingIn(
    ref,
    noteBoxOf(page, note),
    entries,
    chat: row?.chat,
    face: chat,
    now: now,
  );
  if (onSeen == null) return [...shown, ...going];
  final replies = [
    for (final entry in entries)
      if (_drawnIn(entry)) entry.id,
  ];
  return [
    for (final (at, each) in shown.indexed)
      _SeenIn(
        key: each.key,
        reply: replies[at],
        unread: unread,
        onSeen: onSeen,
        child: each,
      ),
    ...going,
  ];
}

/// The key a thread's card draws [entry] by: your words' by the id they
/// were sent with (S491), the one they were drawn by on their way, so that
/// they take its place there, holding still (A338; chat.md, *Your message
/// shows once*); any other's by itself.
Key _entryKeyOf(PageEntry entry) => switch (entry.sendId) {
  final sendId? => ValueKey(('sent', sendId)),
  null => ValueKey((entry.kind, entry.id, entry.at)),
};

/// Your words on their way from [box], a thread's box, that none of its
/// [entries] took the place of yet (A338): each drawn at the thread's
/// foot as the entry it will be, a message of yours in [chat]'s thread
/// ([ThreadNote]), on its way, dimmed as the chat draws one, with the
/// images it carries and no line under it, under the key that entry is
/// drawn by ([_entryKeyOf]), which takes its place there.
List<Widget> _goingIn(
  WidgetRef ref,
  Object box,
  List<PageEntry> entries, {
  required ChatId? chat,
  required Chat? face,
  required DateTime now,
}) {
  final taken = {for (final entry in entries) ?entry.sendId};
  final agent = ref.watch(agentProvider(face?.kind ?? AgentKind.unknown));
  return [
    for (final going in goingFrom(ref, box))
      if (!taken.contains(going.sendId))
        KeyedSubtree(
          key: ValueKey(('sent', going.sendId)),
          child: WaitingToSend(
            waits: false,
            child: ThreadNote(
              chat: chat,
              bubble: Bubble([
                going.message(writtenFor(going.words, going.chips, agent)),
              ]),
              face: face,
              now: now,
            ),
          ),
        ),
  ];
}

/// [child], an entry of a thread's card, telling [onSeen] it showed while
/// it is [reply], one of [unread], the replies you haven't read: once at
/// least half of it shows in every view that scrolls it, its card's own
/// and the review's code's (review-threads/p1 A), so that a reply keeps
/// its dot until you've seen it in its card. With no [onSeen], it is
/// [child] alone.
class _SeenIn extends StatelessWidget {
  const _SeenIn({
    super.key,
    required this.reply,
    required this.unread,
    required this.onSeen,
    required this.child,
  });

  final String? reply;
  final Set<String> unread;
  final ValueChanged<String>? onSeen;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    final onSeen = this.onSeen;
    final reply = this.reply;
    if (onSeen == null || reply == null) return child;
    return InView(
      reads: unread.contains(reply),
      everyView: true,
      onRead: (share) {
        if (share.half) onSeen(reply);
      },
      child: child,
    );
  }
}

/// What a draft Post review sent says in its thread (A197).
const _postedLabel = 'Posted on GitHub';

/// A new note's card in the margin, focused, level with what you clicked
/// (design page 9, *A new note*), or, not [boxed], the new note on the
/// sheet itself, on the phone, its field the one box (L55): what it's on
/// at which state, and the field, with Send, which says whom the note goes
/// to, as a locked decision's box does (navigation/p6 A), which takes the
/// images you paste or attach, as a chat's does, and says why the last
/// didn't go, when it didn't ([MessageBox]). Its note is the page's, on a
/// question's element too (decisions.md, A note on any element starts its
/// own thread). Enter sends on the desktop, as the decision's field does,
/// and Escape closes it. With no [page], it's the box of what [draft] keys,
/// as an issue's is (A432): its lists [chat]'s, and its words on their way
/// drawn in its place where it says which they are, [going], as a file's
/// does (A499). A note on a file's lines has a [title] at its head, and who
/// answers it, [answers], at its foot (A118).
class NewNoteCard extends StatelessWidget {
  const NewNoteCard({
    super.key,
    required this.page,
    this.draft,
    this.chat,
    required this.going,
    required this.agent,
    required this.element,
    required this.name,
    required this.focus,
    required this.ready,
    required this.onSend,
    this.onEnter,
    required this.onClose,
    this.boxed = true,
    this.onWords = false,
    this.hint,
    this.edge,
    this.actions = const [],
    this.choice,
    this.foot,
    this.footAtRest = true,
    this.preview,
    this.says,
    this.takesImages = true,
    this.typeIn,
    this.title,
    this.answers,
    this.files,
  });

  /// The field of its thread's title, over what it notes on; none for none.
  final Widget? title;

  /// Who answers it, at its foot; none for a page's, whose chat does.
  final Widget? answers;

  /// Whose files its box lists ([listsForChat]); the [chat]'s for none.
  final FilesFor? files;

  /// Whether its place takes images ([MessageBox.takesImages]): an issue's
  /// box, whose words go to GitHub alone (S516), takes none.
  final bool takesImages;

  /// An ask to put you in its field ([MessageBox.typeIn]), as an issue's
  /// reply's pencil makes.
  final Object? typeIn;

  /// What it says under its box, after why the last didn't go, as an
  /// issue's box says its agent changed the draft you edit (A432).
  final String? says;

  /// What its empty box says, where it goes; [agent]'s note's when null.
  final String? hint;

  /// Its left side's colour, its kind's, as a review's card wears it
  /// (review.md, *Round 6*'s *A note's card*; [CardGround.edge]).
  final Color? edge;

  /// What stands at its head's right, after what it notes on: a review's
  /// Preview.
  final List<Widget> actions;

  /// A PR's review's Note and Comment, after its [actions], or on a row of
  /// its own under the head where what it notes on couldn't be read whole
  /// beside them ([ChoiceHead]); none for the rest.
  final HeadChoice? choice;

  /// Its tools and buttons under its words, in its box, as a review's card
  /// has them ([MessageBox.foot]), where Enter gives what its [onSend]
  /// takes and no Send stands; none for Send's arrow.
  final Widget Function(BoxTools tools)? foot;

  /// Whether its [foot] stands while you're not in it
  /// ([MessageBox.footAtRest]), as in a card you opened to write; else its
  /// box is one line at rest, as at an issue's foot.
  final bool footAtRest;

  /// What stands in its words' place as Preview shows them
  /// ([MessageBox.preview]).
  final Widget? preview;

  /// The page it notes on, whose new note its box keeps; none for the box
  /// [draft] keys.
  final PageId? page;

  /// The key its words are kept by ([MessageBox.draft]): the [page]'s new
  /// note's unless given.
  final Object? draft;

  /// The chat whose lists its box lists, with no [page]: as the page's
  /// chat's are with one.
  final ChatId? chat;

  /// What its note's words on their way are known by, its own
  /// ([newNoteGoing]); none for the box of a [draft] with no [page].
  final Object? going;

  /// The name the agent of the chat that holds the page goes by
  /// ([agentNameProvider]), which its notes go to; null until the window
  /// has the page.
  final String? agent;

  /// What it notes on, as `On “…”` says it: the element clicked, the
  /// words you selected in it, or a review's file and lines (A101).
  final String element;

  /// Whether it notes on words you selected (docs.md, *A note on words*),
  /// its box asking for your note on them (design page 73's #words-c).
  final bool onWords;

  /// The name of the state it notes at; none for a review's lines.
  final String? name;

  final FocusNode focus;

  /// Whether what it holds can go now.
  final bool Function() ready;

  /// Sends the note's words, with the images they carry and the chips you
  /// picked in them, throwing what didn't go; null where something is asked
  /// first ([onEnter]), its words staying meanwhile.
  final Future<void> Function(
    String words,
    List<YourImage> images,
    List<MessageChip> chips,
  )?
  onSend;

  /// What Send and its keys do with no [onSend] ([MessageBox.onEnter]), as
  /// your first note on an issue asks who answers it.
  final VoidCallback? onEnter;

  final VoidCallback onClose;

  /// Whether it is a card, in the margin, rather than on the sheet.
  final bool boxed;

  @override
  Widget build(BuildContext context) {
    final palette = Palette.of(context);
    final note = Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: 8,
      children: [
        ?title,
        if (choice case final choice?)
          ChoiceHead(
            spacing: 6,
            title: CardOn(element: element, rest: name),
            titleWhole: CardOn.widthIn(context, element: element, rest: name),
            actions: actions,
            choice: choice,
          )
        else if (actions.isEmpty)
          CardOn(element: element, rest: name)
        else
          Row(
            spacing: 6,
            children: [
              Expanded(
                child: CardOn(element: element, rest: name),
              ),
              ...actions,
            ],
          ),
        // The one message box (A70), its words kept for the page, listing
        // for the page's chat's agent (shortcuts.md, *Whose lists*); once
        // they went, your note on its way in its place, as its thread's
        // first words will be, until the note they made takes its place
        // (A338), holding the box's focus, so that Escape still closes it.
        // Given less room than its lines and its buttons take, as in the code
        // of a small window, it shows as many lines as that holds (L617).
        Flexible(
          child: BoxInRoom(
            child: Consumer(
              builder: (context, ref, _) {
                final page = this.page;
                final chat = page == null
                    ? this.chat
                    : ref.watch(
                        agentPageProvider(page).select((row) => row?.chat),
                      );
                final going = switch (this.going) {
                  final known? => _goingIn(
                    ref,
                    known,
                    const [],
                    chat: chat,
                    face: ref.watch(drawnChatOf(chat)).chats.firstOrNull,
                    now: ref.watch(clockProvider).now(),
                  ).lastOrNull,
                  null => null,
                };
                if (going != null) return Focus(focusNode: focus, child: going);
                return MessageBox(
                  lists: listsForChat(ref, chat, files: files),
                  draft: draft ?? newNoteDraft(page!),
                  look: foot == null ? BoxLook.card : BoxLook.noteCard,
                  send: foot == null ? BoxSend.whileWritten : BoxSend.none,
                  growsUp: false,
                  focus: focus,
                  hint:
                      hint ??
                      switch (agent) {
                        _ when onWords => 'Your note on these words…',
                        final agent? => 'Write a note for $agent',
                        null => 'Write a note',
                      },
                  ready: ready,
                  onSend: onSend,
                  onEnter: onEnter,
                  foot: foot,
                  footAtRest: footAtRest,
                  preview: preview,
                  takesImages: takesImages,
                  chips: takesImages,
                  typeIn: typeIn,
                );
              },
            ),
          ),
        ),
        if (says case final says?)
          Text(
            says,
            maxLines: 2,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(
              fontSize: FontSizes.xs,
              height: 1.35,
              color: palette.ink3,
            ),
          ),
        ?answers,
      ],
    );
    return CallbackShortcuts(
      bindings: {const SingleActivator(LogicalKeyboardKey.escape): onClose},
      child: Semantics(
        container: true,
        label: 'A new note',
        child: boxed
            ? CardGround(
                focused: true,
                edge: edge,
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(12, 9, 12, 9),
                  child: note,
                ),
              )
            : KindEdge(
                edge: edge,
                child: Padding(
                  padding: ThreadCardBody.sheetPadding,
                  child: note,
                ),
              ),
      ),
    );
  }
}

/// A question's card in the margin (design page 9's `.card.q`): its code
/// and its question, where it stands, and what it's on at which state,
/// muted once settled, as a resolved thread's card is (L135); a click opens
/// it whole in the margin. [unfolded], as the pointer rests on
/// it, it opens down to its options, or where it stands once answered,
/// raised ([_questionMore]; design page 14's v10, rule 3), the cards below
/// gliding down as it opens (L113).
class _QuestionCard extends ConsumerWidget {
  const _QuestionCard({
    required this.question,
    required this.text,
    required this.stands,
    required this.on,
    required this.onOpen,
    this.unfolded = false,
  });

  final Decision question;
  final String text;

  /// Where it stands, beside its title ([pageStandsOf]).
  final String stands;
  final String on;
  final VoidCallback onOpen;
  final bool unfolded;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final palette = Palette.of(context);
    final small = TextStyle(fontSize: FontSizes.xs, color: palette.ink3);
    final more = _questionMore(
      question,
      ref.watch(decisionViewProvider(question.id)).value,
      ref.watch(agentNameProvider(question.chat)),
      palette,
    );
    final card = MouseRegion(
      cursor: SystemMouseCursors.click,
      child: Unselected(
        joins: true,
        child: GestureDetector(
          behavior: HitTestBehavior.opaque,
          onTap: onOpen,
          child: CardGround(
            focused: false,
            raised: unfolded && more != null,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Padding(
                  padding: const EdgeInsets.fromLTRB(12, 8, 12, 8),
                  child: DefaultTextStyle.merge(
                    maxLines: 1,
                    softWrap: false,
                    overflow: TextOverflow.ellipsis,
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      spacing: 2,
                      children: [
                        Row(
                          spacing: 10,
                          children: [
                            // Muted once it waits on its agent (round 2's
                            // `.ico.dim`), and once settled.
                            Glyph(
                              Glyphs.decide,
                              size: 13,
                              color:
                                  question.onAgent ||
                                      question.answerWaits ||
                                      !question.open
                                  ? palette.ink3
                                  : palette.accent,
                            ),
                            Expanded(
                              child: MessageLine(
                                text,
                                lead: '${question.codeLabel} · ',
                                style: TextStyle(
                                  fontSize: FontSizes.s,
                                  height: 1.45,
                                  fontWeight: FontWeight.w500,
                                  color: question.open
                                      ? palette.ink
                                      : palette.ink3,
                                ),
                              ),
                            ),
                            Text(stands, style: small),
                          ],
                        ),
                        Text(on, style: small),
                      ],
                    ),
                  ),
                ),
                Fold(child: unfolded ? more : null),
              ],
            ),
          ),
        ),
      ),
    );
    return Semantics(
      container: true,
      button: true,
      label: question.codeLabel,
      child: card,
    );
  }
}

/// What a page's [question] card unfolds to as you rest on it (design page
/// 14's v10, rule 3), with its version's [view]: while it waits on you,
/// its options, each by its letter and title, the recommended one's bold
/// with `recommended` after it; once you answered it, what you answered,
/// and that it waits on its agent, called [agent], to settle it; with a
/// note of yours alone, whom it waits on. Nothing for a check waiting on
/// you, whose answer its card says, nor while its view hasn't come.
Widget? _questionMore(
  Decision question,
  DecisionView? view,
  String agent,
  Palette palette,
) {
  final text = TextStyle(
    fontSize: FontSizes.s,
    height: 1.45,
    color: palette.ink,
  );
  final by = TextStyle(
    fontSize: FontSizes.xs,
    height: 1.35,
    color: palette.ink3,
  );
  const bold = TextStyle(fontWeight: FontWeight.w600);
  final List<Widget> lines;
  if (question.onAgent || question.answerWaits) {
    final answered = question.answered;
    lines = [
      if (answered != null && question.kind == DecisionKind.check)
        Text('You ${question.checkAnswer.youGave}.', style: text)
      else if (answered != null)
        Text.rich(
          TextSpan(
            style: text,
            children: [
              const TextSpan(text: 'You answered '),
              TextSpan(
                text: answered.isEmpty
                    ? 'none'
                    : [
                        for (final option in answered)
                          '${option.id} · ${option.title}',
                      ].join(', '),
                style: bold,
              ),
              const TextSpan(text: '.'),
            ],
          ),
        ),
      Text(
        question.answerWaits
            ? 'Waits for Send notes.'
            : answered == null
            ? 'Waits on $agent.'
            : 'Waits on $agent to settle it.',
        style: by,
      ),
    ];
  } else {
    final options = [
      for (final block in view?.blocks ?? const <DecisionBlock>[])
        if (block.title case final title?) (block, title),
    ];
    if (question.kind == DecisionKind.check || options.isEmpty) return null;
    lines = [
      for (final (option, title) in options)
        Text.rich(
          TextSpan(
            style: text,
            children: [
              // Its title as its bubble reads it (A69).
              TextSpan(
                style: option.recommended ? bold : null,
                children: [
                  TextSpan(text: '${option.id} · '),
                  ...messageLineSpans(
                    title,
                    palette: palette,
                    fontSize: FontSizes.s,
                    first: false,
                  ),
                ],
              ),
              if (option.recommended) const TextSpan(text: ' · recommended'),
            ],
          ),
        ),
    ];
  }
  return Padding(
    padding: const EdgeInsets.fromLTRB(12, 0, 12, 8),
    child: Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: 2,
      children: lines,
    ),
  );
}

/// A review's thread's lines as they were (S284; A196; A223), quoted at
/// its top once it's outdated, its lines changed since or its file gone:
/// your note's, or GitHub's thread's as the server read them at its commit
/// (S323). Every one of [text]'s lines, each with its number as it was
/// written, from [first], in the code's type and colours, its file's
/// [grammar]'s (review.md, *Round 5*: every line takes its colours from one
/// place), as a definition's peek draws its lines ([ReviewPeekLine]), on
/// the code's ground: read now when that can't stall the window, else
/// plain until read on a thread of its own, once ([CodeGrammar.readSoon]),
/// as a chat's code block reads its own.
class _LinesAsTheyWere extends StatefulWidget {
  const _LinesAsTheyWere({
    super.key,
    required this.first,
    required this.text,
    required this.grammar,
  });

  /// The number its first line had as it was written.
  final int first;

  /// Its lines' text, one a line.
  final String text;

  /// Its file's grammar, by its id ([grammarOf]); none for plain text.
  final String? grammar;

  @override
  State<_LinesAsTheyWere> createState() => _LinesAsTheyWereState();
}

class _LinesAsTheyWereState extends State<_LinesAsTheyWere> {
  /// Its text's tokens as read on the grammars' own thread, by the text and
  /// its grammar they were read for; none until they come.
  ({String text, String? grammar, CodeTokens tokens})? _readApart;

  /// The text and grammar a read on the grammars' own thread was asked for.
  (String, String?)? _asked;

  /// Its tokens: now when its text is short enough, or read already; else
  /// those read apart once they come, the read asked for once.
  CodeTokens _tokensOf(String text, String? grammar) {
    if (CodeGrammar.shared.readNow(text, grammar) case final now?) return now;
    if (_readApart case (
      :final text,
      :final grammar,
      :final tokens,
    ) when text == widget.text && grammar == widget.grammar) {
      return tokens;
    }
    if (_asked != (text, grammar)) {
      _asked = (text, grammar);
      unawaited(
        CodeGrammar.shared.readSoon(text, grammar).then((read) {
          if (!mounted) return;
          setState(
            () => _readApart = (text: text, grammar: grammar, tokens: read),
          );
        }),
      );
    }
    return const {};
  }

  @override
  Widget build(BuildContext context) {
    final palette = Palette.of(context);
    final text = widget.text;
    final tokens = _tokensOf(text, widget.grammar);
    return Container(
      padding: const EdgeInsets.symmetric(vertical: 4),
      decoration: BoxDecoration(
        color: palette.codeInks.ground,
        borderRadius: BorderRadius.circular(Radii.card),
        border: Border.all(color: palette.line),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          for (final (at, line) in text.split('\n').indexed)
            ReviewPeekLine(
              number: widget.first + at,
              text: line,
              tokens: tokens[at + 1] ?? const [],
              defined: false,
            ),
        ],
      ),
    );
  }
}
