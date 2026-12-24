part of 'page_pane.dart';

// An issue opened's threads (A429; github.md, *An issue, opened*; design
// page 106's `#issue`, its `select` and `talk`): your notes on its words,
// its page's threads in a page's margin, each level with its words, as a
// page's are (docs.md, *A note on words*). An issue's page is a page like
// any other (S591), its threads the pages' own.

/// What quotes words selected in an issue's post or comment, in the
/// selection's bar, menu and toolbar ([Quotable]).
const issueNoteLabel = 'Note on these words';

/// An issue's page's tools in its head (design page 106's `#issue` head):
/// the notes' switch, Send notes while notes wait to go together, Threads,
/// which counts what waits on you and opens the margin and puts it away
/// ([open]), and Note, which, [noting], notes the next paragraph you click
/// ([onNoting]); a page's own ([_PageButtons]), its words shown.
class IssuePageTools extends ConsumerWidget {
  const IssuePageTools({
    super.key,
    required this.page,
    required this.open,
    required this.onList,
    required this.noting,
    required this.onNoting,
  });

  /// The issue's page; null until it opens.
  final AgentPage? page;
  final bool open;
  final VoidCallback onList;
  final bool noting;
  final VoidCallback onNoting;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final page = this.page;
    final standing = page == null
        ? null
        : ref.watch(pageStandingProvider(page.id));
    return _PageButtons(
      page: page,
      expanded: true,
      canSee: false,
      onSeen: null,
      toSend: page == null ? 0 : ref.watch(pageNotesToSendProvider(page.id)),
      threads: (standing?.questions ?? 0) + (standing?.threads ?? 0),
      listOpen: open,
      onList: page == null ? null : onList,
      noting: noting,
      onNoting: page == null ? null : onNoting,
    );
  }
}

/// What an issue's talk is given to wrap each of its post's and comments'
/// words in ([IssueTalk.wordsOf]), and what it reads them by.
typedef IssueWordsOf = Widget Function(IssueComment said, Widget words);

/// An issue's talk, [talk], and its threads in the margin beside it while
/// it's [open] (design page 106's `talk`): each of your notes on its words
/// a page's thread, level with them, in the page's own margin
/// ([PageMargin]), the one you're in, [shows], whole with a line to them
/// ([PageThreadLine]), and the others folded. Select words in its post or
/// a comment and Note on these words opens a new note's card on them
/// ([Quotable]); Ctrl+click, or any click while [noting], opens one on the
/// paragraph clicked, and tells [onNoted]. A note goes to the chat that
/// holds the issue's [page]. The talk's column and the issue's box, [foot],
/// under it, as wide as it, stand in the middle of the view, the margin
/// beside both (`.io-c`; L612). The margin slides in from the end as it
/// opens and out as it closes, the talk laid out once at the width it
/// leaves; the column and the box glide with it, only as far as it needs,
/// so that the words you noted stay under your eyes, and back as it closes.
/// A drag on the line between them shares the room (motion.md, *The page's
/// margin*; L95).
class IssueThreads extends HookConsumerWidget {
  const IssueThreads({
    super.key,
    required this.project,
    required this.issue,
    required this.page,
    required this.open,
    required this.onClose,
    required this.shows,
    required this.onShows,
    required this.noting,
    required this.onNoted,
    required this.onFirstNote,
    required this.talk,
    required this.foot,
  });

  final ProjectId project;

  /// The issue; null while it's read, its [talk] saying so.
  final IssueGlance? issue;

  /// The issue's page; null until it opens.
  final AgentPage? page;

  /// How wide the talk stays at the least beside the margin: what its box's
  /// head takes, what it's on, the eye, and Note and Comment.
  static const talkLeast = 360.0;

  /// How wide the talk's column and the box stand at the most, and the room
  /// around the column, its sides the box's too (`.io-c`).
  static const column = conversationWidth;
  static const around = EdgeInsets.fromLTRB(28, 2, 28, 20);

  final bool open;
  final VoidCallback onClose;
  final PageShows shows;
  final ValueChanged<PageShows> onShows;
  final bool noting;
  final VoidCallback onNoted;

  /// Your first note, while no chat holds the page, which asks who
  /// answers, in Start's sheet, whose box is the note's own (S591's
  /// `noteTo`): its card stays, with its words, until a chat holds the
  /// page with the note.
  final ValueChanged<FirstNoteOn> onFirstNote;

  /// The talk, given what wraps each of its post's and comments' words.
  final Widget Function(IssueWordsOf wordsOf) talk;

  final Widget foot;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final palette = Palette.of(context);
    final motion = Motion.of(context);
    final page = this.page;
    final viewport = useMemoized(GlobalKey.new);
    final bodies = useMemoized(() => <String, GlobalKey>{});
    final places = useValueNotifier<PagePlaces?>(null);
    final cards = useValueNotifier<Map<String, Rect>>(const {});
    final rested = useValueNotifier<String?>(null);
    final element = useValueNotifier<Rect?>(null);
    final click = useState<PageNoteClick?>(null);
    final composing = useState(false);
    final focus = useFocusNode(debugLabel: "An issue's new note");
    final scroll = useRef<ScrollPosition?>(null);
    final notes =
        (page == null
                ? null
                : ref.watch(pageViewProvider(page.id)).value?.notes)
            ?.toList() ??
        const <PageNote>[];
    // Which time of a note's words it is among those the Markdown holds
    // ([_timeOf]), read once for each issue read, as a scroll asks at each
    // step.
    final times = useMemoized(() => <(String, QuotedWords), int?>{}, [issue]);
    int? timeOf(String path, QuotedWords words) => times.putIfAbsent((
      path,
      words,
    ), () => _timeOf(issue?.saidAt(path)?.body, words));

    // Where a note's words stand in the talk's room: their lines', else
    // their post's or comment's words' whole, where they're gone from it.
    Rect? rectOf(String path, QuotedWords? words) {
      final room = viewport.currentContext?.findRenderObject();
      final body = bodies[path]?.currentContext?.findRenderObject();
      if (room is! RenderBox || body is! RenderBox || !body.attached) {
        return null;
      }
      final found = words == null
          ? const <Rect>[]
          : RenderMarkedWords.wordsIn(body, words, time: timeOf(path, words));
      final within = found.isEmpty
          ? Offset.zero & body.size
          : found.reduce((all, each) => all.expandToInclude(each));
      return MatrixUtils.transformRect(body.getTransformTo(room), within);
    }

    void relay() {
      final room = viewport.currentContext?.findRenderObject();
      if (room is! RenderBox || !room.hasSize) return;
      places.value = PagePlaces(
        notes: {
          for (final note in notes)
            note.id: note.first.goneAt != null
                ? rectOf(note.first.path ?? '', null)
                : rectOf(note.first.path ?? '', _wordsOfNote(note.first)),
        },
        viewport: room.size,
      );
      if (click.value case final click?) {
        element.value = rectOf(click.path, click.words);
      }
    }

    // Once this frame has laid it out.
    void relaySoon() => WidgetsBinding.instance.addPostFrameCallback((_) {
      if (context.mounted) relay();
    });

    void compose(String path, QuotedWords drawn) {
      final said = issue?.saidAt(path);
      final words = _inMarkdownOf(
        said?.body,
        drawn,
        bodies[path]?.currentContext?.findRenderObject(),
      );
      final at = rectOf(path, words);
      final room = viewport.currentContext?.findRenderObject();
      click.value = PageNoteClick(
        path: path,
        tag: '',
        text: path,
        rect: at ?? Rect.zero,
        viewport: room is RenderBox && room.hasSize ? room.size : Size.zero,
        address: '',
        name: said?.login,
        words: words,
      );
      element.value = at;
      composing.value = true;
      if (!open) onShows(const PageList());
      focus.requestFocus();
    }

    void closeComposer() => composing.value = false;

    // The first note's card, which stays while Start's sheet asks who
    // answers it, until its words go to one: a chat that comes to hold the
    // issue by its own ask leaves the note here, still to send. Undone, its
    // words back in its box ([NoteToast.takeIssueBack]), its card opens on
    // them again, the margin with it.
    final firstNote = useRef<PageNoteClick?>(null);
    final wentFirst = useRef<PageNoteClick?>(null);
    final holder = page?.chat;
    void followFirst() {
      if (page == null) return;
      final holds = boxHolds(ref, newNoteDraft(page.id));
      if (firstNote.value case final asked? when holder != null && !holds) {
        firstNote.value = null;
        wentFirst.value = asked;
        if (identical(click.value, asked)) closeComposer();
      } else if (wentFirst.value case final went?
          when holder == null && holds && !composing.value) {
        wentFirst.value = null;
        click.value = went;
        composing.value = true;
        relaySoon();
        // In a margin put away since too; after this frame, as this may be
        // its build.
        if (!open) {
          WidgetsBinding.instance.addPostFrameCallback((_) {
            if (context.mounted) onShows(const PageList());
          });
        }
      }
    }

    useEffect(() {
      followFirst();
      return null;
    }, [holder]);
    if (page != null) {
      ref.listen(
        composerDraftsProvider.select((all) => all[newNoteDraft(page.id)]),
        (_, _) => followFirst(),
      );
    }

    // Escape goes up a level at a time, as a page's does (navigation.md,
    // *Escape goes up one level*): Note turned off, a thread to its cards,
    // the cards to the issue, which goes back after them.
    final escape = useRef<bool Function()>(() => false);
    escape.value = () {
      if (noting) {
        onNoted();
      } else if (!open) {
        return false;
      } else if (shows is! PageList) {
        onShows(const PageList());
      } else {
        onClose();
      }
      return true;
    };
    useEffect(() => EscapeOrder.join(() => escape.value()), const []);

    // With no chat on the issue, the note in its card asks who answers it.
    void askWho() {
      final on = click.value;
      if (!composing.value || on == null || page == null) return;
      final draft = newNoteDraft(page.id);
      if (!boxHolds(ref, draft)) return;
      firstNote.value = on;
      onFirstNote((
        draft: draft,
        path: on.path,
        quoted: on.words,
        drafts: false,
      ));
    }

    Future<void> send(
      String words,
      List<YourImage> images,
      List<MessageChip> chips,
    ) async {
      final on = click.value;
      if (!composing.value || on == null || page == null) return;
      // It goes as any note now, its card with it.
      firstNote.value = null;
      final kept = trimmedWithChips(words, chips);
      final entry = await ref
          .read(goingProvider.notifier)
          .send(
            newNoteGoing(page.id, on),
            (sendId) => ref
                .read(backendProvider)
                .noteOnPage(
                  page.id,
                  version: page.latestVersion,
                  path: on.path,
                  text: on.path,
                  address: '',
                  words: kept.text,
                  images: images,
                  chips: kept.chips,
                  quoted: on.words,
                  sendId: sendId,
                ),
            landed: (sendId, {made}) =>
                pageEntrySent(page.id, sendId, made: made),
            words: kept.text,
            images: images,
            chips: kept.chips,
          );
      // Only your hand opens or closes a card: one whose Send ends after
      // you closed it, or opened another, stands as it is (A338).
      if (!context.mounted || !identical(click.value, on)) return;
      closeComposer();
      if (entry.note case final note?) onShows(PageNoteShows(note));
    }

    // The words a thread stands on, marked while it's open: the new note's,
    // else the one you're in.
    final focused = switch (shows) {
      PageNoteShows(:final note) =>
        notes.where((each) => each.id == note).firstOrNull,
      _ => null,
    };
    final marked = composing.value
        ? (path: click.value?.path, words: click.value?.words)
        : (path: focused?.first.path, words: _wordsOfNote(focused?.first));

    Widget wordsOf(IssueComment said, Widget words) {
      final path = issue!.notePathOf(said);
      return _IssueWords(
        key: bodies.putIfAbsent(path, GlobalKey.new),
        marked: marked.path == path ? marked.words : null,
        time: switch (marked) {
          (path: final at, words: final words?) when at == path => timeOf(
            path,
            words,
          ),
          _ => null,
        },
        noting: noting,
        onScrollable: (position) => scroll.value = position,
        onNote: (words) {
          compose(path, words);
          if (noting) onNoted();
        },
        child: words,
      );
    }

    // Its words' places move as it scrolls, and as what it says grows.
    final talk = NotificationListener<ScrollMetricsNotification>(
      onNotification: (_) {
        relay();
        return false;
      },
      child: NotificationListener<ScrollNotification>(
        onNotification: (_) {
          relay();
          return false;
        },
        child: KeyedSubtree(
          key: viewport,
          child: ReadSelection(child: this.talk(wordsOf)),
        ),
      ),
    );
    final agent = switch (page?.chat) {
      final chat? => ref.watch(agentNameProvider(chat)),
      null => null,
    };
    // Built apart from the margin's motion, so that its frames, and those of
    // a drag on its line, lay the talk out and build none of it.
    return _MarginMoves(
      open: open,
      builder: (context, {required sliding, required kept}) => LayoutBuilder(
        builder: (context, room) {
          // As the notes or the issue move, and as its room does, such as the
          // window's, which builds this alone.
          relaySoon();
          // As a page's, but for the talk's own least, its box's.
          double within(double width) => SideWidths.marginWithin(
            width,
            room: room.maxWidth - (talkLeast - SideWidths.pageLeast),
          );
          final width = within(kept.value);
          // The talk keeps the width it gave the margin until the margin is
          // out, and its least in a room too narrow for both, the margin over
          // its end.
          final beside = open || sliding > 0;
          final marginLeft = room.maxWidth - (beside ? width : 0);
          final talkWidth = math.max(
            marginLeft,
            math.min(talkLeast, room.maxWidth),
          );
          // Where the column and the box start in the talk, in the middle of
          // the whole view or as far from it as the margin takes them; and
          // how far on they stand still, gliding there from the middle as it
          // slides in, and back as it slides out.
          final ratio = MediaQuery.devicePixelRatioOf(context);
          double startIn(double width) => SliverCentredColumn.startIn(
            width,
            padding: around,
            column: column,
            ratio: ratio,
            across: room.maxWidth,
          );
          final start = startIn(talkWidth);
          final glides = (startIn(room.maxWidth) - start) * (1 - sliding);
          final on = click.value;
          return PageShowingScope(
            showing: _IssueShowing(onShows),
            child: Stack(
              children: [
                Positioned(
                  left: glides,
                  top: 0,
                  bottom: 0,
                  width: talkWidth,
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Expanded(
                        child: ColumnAcross(width: room.maxWidth, child: talk),
                      ),
                      Padding(
                        padding: EdgeInsets.fromLTRB(
                          start,
                          8,
                          math.max(around.right, talkWidth - column - start),
                          16,
                        ),
                        child: foot,
                      ),
                    ],
                  ),
                ),
                if (page != null && sliding > 0)
                  Positioned(
                    top: 0,
                    bottom: 0,
                    width: width,
                    right: -width * (1 - sliding),
                    // The wheel over it scrolls the talk, once a card's own
                    // scroll can't move, as a page's margin's does (L95).
                    child: PageMarginScroll.besideTalk(
                      onScrollDown: (by, {required glides}) =>
                          scroll.value?.pointerScroll(by),
                      onWheel: (by, {required y}) =>
                          scroll.value?.pointerScroll(by),
                      child: ReadSelection(
                        child: PageMargin(
                          page: page.id,
                          shows: shows,
                          places: places,
                          showingNotes: {for (final note in notes) note.id},
                          showingQuestions: const {},
                          pageWidth: talkWidth,
                          laidWidth: width,
                          cards: cards,
                          rested: rested,
                          onShowVersion: () {},
                          onClose: onClose,
                          onLevel: (by) {
                            final position = scroll.value;
                            if (position == null) return;
                            final to = (position.pixels + by).clamp(
                              position.minScrollExtent,
                              position.maxScrollExtent,
                            );
                            if (motion.medium == Duration.zero) {
                              position.jumpTo(to);
                            } else {
                              unawaited(
                                position.animateTo(
                                  to,
                                  duration: motion.medium,
                                  curve: Motion.curve,
                                ),
                              );
                            }
                          },
                          composer: on == null || !open
                              ? null
                              : (
                                  top: element.value?.top ?? 0,
                                  child: Grow(
                                    open: composing.value,
                                    onGone: () {
                                      if (!composing.value) click.value = null;
                                    },
                                    child: NewNoteCard(
                                      element: noteTitleOf(
                                        on.text,
                                        on.path,
                                        on.words,
                                      ),
                                      onWords: on.words != null,
                                      name: on.name,
                                      page: page.id,
                                      going: newNoteGoing(page.id, on),
                                      agent: agent,
                                      focus: focus,
                                      ready: () => true,
                                      onSend: page.chat == null ? null : send,
                                      onEnter: askWho,
                                      onClose: closeComposer,
                                    ),
                                  ),
                                ),
                        ),
                      ),
                    ),
                  ),
                // In the talk's own room, which its words' places are in.
                if (open)
                  Positioned.fill(
                    left: glides,
                    child: IgnorePointer(
                      child: ListenableBuilder(
                        listenable: Listenable.merge([rested, element]),
                        builder: (context, _) => PageThreadLine(
                          card: composing.value
                              ? (element.value == null ? null : _composerKey)
                              : switch (shows) {
                                  PageNoteShows(:final note) =>
                                    '$_noteKey$note',
                                  _ => null,
                                },
                          cards: cards,
                          places: places,
                          element: element.value,
                          pageWidth: talkWidth,
                          marginLeft: marginLeft - glides,
                        ),
                      ),
                    ),
                  ),
                // Its line apart from the talk, as a page's margin's.
                if (sliding > 0)
                  Positioned(
                    top: 0,
                    bottom: 0,
                    right: width * sliding - 1,
                    width: 1,
                    child: ColoredBox(color: palette.line),
                  ),
                if (open &&
                    sliding == 1 &&
                    ref.watch(windowFrameProvider) != null)
                  Positioned(
                    left: marginLeft - SideLine.reach,
                    top: 0,
                    bottom: 0,
                    width: 2 * SideLine.reach,
                    child: SideLine(
                      width: kept,
                      widensLeft: true,
                      within: within,
                      onLeft: ref.read(sideWidthsProvider.notifier).leaveMargin,
                      onDrawn: () => ref
                          .read(sideWidthsProvider.notifier)
                          .leaveMargin(SideWidths.drawnMargin),
                    ),
                  ),
              ],
            ),
          );
        },
      ),
    );
  }
}

/// An issue's margin as it moves, for [builder] to lay out: how far it has
/// slid in, [sliding], from 0 to 1, as it opens and closes ([open]); and
/// its width, [kept], as every page's margin is kept, which a drag on the
/// line between it and the talk moves with the pointer, and which comes to
/// the width kept as that changes (L95). Each frame of either builds
/// [builder]'s part alone.
class _MarginMoves extends HookConsumerWidget {
  const _MarginMoves({required this.open, required this.builder});

  final bool open;
  final Widget Function(
    BuildContext context, {
    required double sliding,
    required AnimationController kept,
  })
  builder;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final motion = Motion.of(context);
    final grows = useAnimationController(
      duration: motion.medium,
      initialValue: open ? 1 : 0,
    );
    grows.duration = motion.medium;
    useEffect(() {
      if (open) {
        grows.forward();
      } else {
        grows.reverse();
      }
      return null;
    }, [open]);
    final grown = useMemoized(() => Motion.curved(grows), [grows]);
    useEffect(() => grown.dispose, [grown]);
    final sliding = useAnimation(grown);
    final kept = useAnimationController(
      initialValue: ref.read(sideWidthsProvider).margin,
      upperBound: double.infinity,
    );
    ref.listen(sideWidthsProvider.select((widths) => widths.margin), (_, to) {
      if (kept.value == to) return;
      unawaited(kept.animateTo(to, duration: motion.long, curve: Motion.curve));
    });
    useListenable(kept);
    return builder(context, sliding: sliding, kept: kept);
  }
}

/// The margin's focus in an issue opened, its own, not the side panel's
/// ([PageShowingScope]).
class _IssueShowing implements PageShowing {
  const _IssueShowing(this.onShows);

  final ValueChanged<PageShows> onShows;

  @override
  void focusOnPage(PageShows shows) => onShows(shows);

  @override
  void showOnPage(PageShows shows) => onShows(shows);

  @override
  bool operator ==(Object other) =>
      other is _IssueShowing && other.onShows == onShows;

  @override
  int get hashCode => onShows.hashCode;
}

/// The words a note of an issue's stands on, where the server found them
/// last ([PageEntry.movedTo]); none for a note on none, as the box's.
QuotedWords? _wordsOfNote(PageEntry? note) => switch (note?.quoted) {
  final words? => QuotedWords(
    text: words.text,
    start: note?.movedTo ?? words.start,
  ),
  null => null,
};

/// What of an issue's Markdown draws nothing of itself, as [DecisionText]
/// draws it: a fenced block's fences, around its `code`; a code span's
/// marks, around what it `held`; the stroke of a mark `escaped`; an image;
/// a link's brackets and its address, and the line that gives one; and the
/// marks of emphasis.
final _undrawn = RegExp(
  r'^ {0,3}(?<fence>`{3,}|~{3,})[^\n]*\n(?<code>[\s\S]*?)'
  r'(?:^ {0,3}\k<fence>[`~]*[ \t]*$|(?![\s\S]))'
  r'|(?<marks>`+)(?<held>[\s\S]*?[^`])\k<marks>(?!`)'
  r'|\\(?<escaped>[!-/:-@[-`{-~])'
  r'|!\[[^\]]*\]\([^)]*\)'
  r'|^ {0,3}\[[^\]\n]+\]:[^\n]*$'
  r'|\]\([^()\s]*(?:\([^()\s]*\)[^()\s]*)*(?:\s+"[^"]*")?\)'
  r'|(?<=\[[^\]\n]*)\]\[[^\]\n]*\]'
  r'|\[(?=[^\]]*\][(\[])'
  r'|\*+(?=\S)|(?<=\S)\*+|~~'
  r'|(?<![A-Za-z0-9])_+(?=\S)|(?<=\S)_+(?![A-Za-z0-9])',
  multiLine: true,
);

/// Where each time of [words] starts in [markdown], an issue's post's or
/// comment's, in their order, read as it's drawn, without what draws
/// nothing of itself ([withoutHtmlBlocks], [_undrawn]): the same times, one
/// for one, as in the words drawn from it, whose own places differ.
List<int> _startsIn(String markdown, String words) {
  markdown = withoutHtmlBlocks(markdown);
  final drawn = StringBuffer();
  final at = <int>[];
  void draw(int from, int to) {
    for (var i = from; i < to; i++) {
      drawn.writeCharCode(markdown.codeUnitAt(i));
      at.add(i);
    }
  }

  var from = 0;
  for (final mark in _undrawn.allMatches(markdown)) {
    draw(from, mark.start);
    // What it marks is drawn as it's written, up to its closing marks.
    final (skipped, held) = switch ((
      mark.namedGroup('code'),
      mark.namedGroup('held'),
      mark.namedGroup('escaped'),
    )) {
      (final code?, _, _) => (mark[0]!.indexOf('\n') + 1, code),
      (_, final held?, _) => (mark.namedGroup('marks')!.length, held),
      (_, _, final escaped?) => (1, escaped),
      _ => (0, ''),
    };
    draw(mark.start + skipped, mark.start + skipped + held.length);
    from = mark.end;
  }
  draw(from, markdown.length);
  final pattern = RegExp(
    [for (final part in words.trim().split(RegExp(r'\s+'))) RegExp.escape(part)]
        .join(r'\s+'),
  );
  return [
    for (final match in pattern.allMatches(drawn.toString()))
      if (match.end > match.start) at[match.start],
  ];
}

/// Which time of [words], as a note keeps them ([_inMarkdownOf]), they are
/// among those [markdown] holds, from 0, which is the time of them in what's
/// drawn from it; null where it holds none, their start then the drawn
/// words' own.
int? _timeOf(String? markdown, QuotedWords words) => markdown == null
    ? null
    : RenderMarkedWords.nearestOf(_startsIn(markdown, words.text), words.start);

/// [words], selected in what [drawn] draws of [markdown], as the server
/// keeps them (S591): where they start in the Markdown, at the same time of
/// them there as in what's drawn, so that you, your agent and the server
/// read one place, however often they're said; as drawn where the Markdown
/// doesn't hold them, as across two items of a list.
QuotedWords _inMarkdownOf(
  String? markdown,
  QuotedWords words,
  RenderObject? drawn,
) {
  if (markdown == null || drawn == null) return words;
  final time = RenderMarkedWords.timeIn(drawn, words);
  final starts = _startsIn(markdown, words.text);
  if (time == null || starts.isEmpty) return words;
  return QuotedWords(
    text: words.text,
    start: starts[math.min(time, starts.length - 1)],
  );
}

/// One of an issue's post's or comments' words, [child], for its threads
/// ([IssueThreads]): a selection in it quotable, Note on these words
/// opening a new note's card on it ([onNote]); its [marked] words marked,
/// a thread's open or a new note's, fading in and out as a small change of
/// state does; and a paragraph of it clicked with Ctrl, or [noting],
/// noted whole, by the main button alone, a link in it not opened, as a
/// page's Note has it ([_NotesClicks]).
class _IssueWords extends HookConsumerWidget {
  const _IssueWords({
    super.key,
    required this.marked,
    required this.time,
    required this.noting,
    required this.onScrollable,
    required this.onNote,
    required this.child,
  });

  final QuotedWords? marked;

  /// Which time of [marked] it marks, among those it says
  /// ([MarkedWords.time]).
  final int? time;
  final bool noting;
  final ValueChanged<ScrollPosition> onScrollable;
  final ValueChanged<QuotedWords> onNote;
  final Widget child;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final palette = Palette.of(context);
    final held = useMemoized(SelectionHeld.new);
    final quotables = ReadSelection.quotablesOf(context);
    final note = useRef(onNote);
    note.value = onNote;
    useEffect(() {
      final quotable = Quotable(
        held: held,
        label: issueNoteLabel,
        glyph: Glyphs.quote,
        onQuote: (words) => note.value(words),
      );
      quotables?.add(quotable);
      return () => quotables?.remove(quotable);
    }, [quotables, held]);
    if (Scrollable.maybeOf(context)?.position case final position?) {
      onScrollable(position);
    }
    final last = useRef<(QuotedWords, int?)?>(null);
    if (marked case final marked?) last.value = (marked, time);
    final said = useMemoized(GlobalKey.new);
    final down = useRef<Offset?>(null);
    return Listener(
      onPointerDown: (event) =>
          down.value = event.buttons == kPrimaryButton ? event.position : null,
      onPointerUp: (event) {
        final from = down.value;
        down.value = null;
        if (from == null ||
            (event.position - from).distance > kTouchSlop ||
            !(noting || primaryHeld())) {
          return;
        }
        final body = said.currentContext?.findRenderObject();
        if (body is! RenderBox) return;
        if (_paragraphAt(body, body.globalToLocal(event.position))
            case final words?) {
          onNote(words);
        }
      },
      child: _NotesClicks(
        notes: () => noting || primaryHeld(),
        child: SelectionLines(
          key: said,
          held: held,
          child: TweenAnimationBuilder<double>(
            tween: Tween(end: marked == null ? 0 : 1),
            duration: Motion.of(context).short,
            curve: Motion.curve,
            builder: (context, shown, child) => MarkedWords(
              words: last.value?.$1,
              time: last.value?.$2,
              ground: palette.accentSoft,
              line: palette.accent,
              shown: shown,
              child: child,
            ),
            child: child,
          ),
        ),
      ),
    );
  }
}

/// [child], whose links and pictures take no press while [notes] says a
/// click notes its paragraph instead: a press then goes to what's around
/// it, as the selection, and no further in.
class _NotesClicks extends SingleChildRenderObjectWidget {
  const _NotesClicks({required this.notes, required super.child});

  final bool Function() notes;

  @override
  RenderObject createRenderObject(BuildContext context) =>
      _RenderNotesClicks(notes);

  @override
  void updateRenderObject(
    BuildContext context,
    _RenderNotesClicks renderObject,
  ) => renderObject.notes = notes;
}

class _RenderNotesClicks extends RenderProxyBox {
  _RenderNotesClicks(this.notes);

  bool Function() notes;

  @override
  bool hitTestSelf(Offset position) => notes();

  @override
  bool hitTestChildren(BoxHitTestResult result, {required Offset position}) =>
      !notes() && super.hitTestChildren(result, position: position);
}

/// The paragraph of [body]'s words at [at], in its own place, as words a
/// note is on: its text, and where it starts in [body]'s selectable
/// paragraphs' own text, joined with nothing between, as a selection counts
/// it; none off its words.
QuotedWords? _paragraphAt(RenderBox body, Offset at) {
  final hit = BoxHitTestResult();
  if (!body.hitTest(hit, position: at)) return null;
  final target = hit.path
      .map((entry) => entry.target)
      .whereType<RenderParagraph>()
      .firstOrNull;
  if (target == null) return null;
  var start = 0;
  QuotedWords? found;
  void visit(RenderObject object) {
    if (found != null) return;
    if (object is RenderParagraph && object.registrar != null) {
      final plain = object.text
          .toPlainText(includeSemanticsLabels: false)
          .replaceAll(
            String.fromCharCode(PlaceholderSpan.placeholderCodeUnit),
            '',
          );
      if (identical(object, target)) {
        final text = plain.trim();
        if (text.isEmpty) return;
        found = QuotedWords(
          text: text,
          start: start + plain.length - plain.trimLeft().length,
        );
        return;
      }
      start += plain.length;
    }
    object.visitChildren(visit);
  }

  body.visitChildren(visit);
  return found;
}
