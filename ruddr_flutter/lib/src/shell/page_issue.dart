part of 'page_pane.dart';

// An issue opened's threads (A429; github.md, *An issue, opened*; design
// page 106's `#issue`, its `select` and `talk`): your notes on its words,
// its page's threads in a page's margin, each level with its words, as a
// page's are (docs.md, *A note on words*). An issue's page is a page like
// any other (S591), its threads the pages' own.

/// What an issue's threads say in the phone's sheet while there are none
/// (A473).
const noIssueThreads = 'Hold a word to note it, or tap + and then a paragraph.';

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
///
/// On the phone (github.md, *Issues on the phone*; design page 120), over
/// the talk and its [foot], they come up in the pages' sheet ([PageSheet]):
/// their list, the one you're in, or a new note, its words marked and
/// brought above the sheet, room under the talk's end while it's up. Back
/// and Escape go up its levels: a new note closes, a thread goes back to
/// the list, and the list puts the sheet away.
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
    this.opensOn,
    required this.noting,
    required this.onNoted,
    required this.onFirstNote,
    required this.talk,
    this.goTo,
    required this.foot,
    this.takesAll,
    this.escapes = true,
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

  /// The note the issue was opened on, and by what: each time, the talk goes to
  /// its words (A751); null for none.
  final ({String note, Object by})? opensOn;
  final bool noting;
  final VoidCallback onNoted;

  /// Your first note, while no chat holds the page, which asks who
  /// answers, in Start's sheet, whose box is the note's own (S591's
  /// `noteTo`): its card stays, with its words, until a chat holds the
  /// page with the note.
  final ValueChanged<FirstNoteOn> onFirstNote;

  /// The talk, given what wraps each of its post's and comments' words,
  /// and, on the phone, the room its end leaves for the sheet over it.
  final Widget Function(IssueWordsOf wordsOf, Widget? under) talk;

  /// Takes the talk to one of what it says, which a thread's words are gone to
  /// by where it doesn't stand near what shows: on the phone, and as the issue
  /// opens on a note.
  final Future<void> Function(IssueComment said)? goTo;

  /// What stands under the talk: the issue's box, or the phone's foot.
  final Widget foot;

  /// Where the phone's sheet says whether it takes all the room the keyboard
  /// leaves ([PageSheet.takesAll]).
  final ValueNotifier<bool>? takesAll;

  /// Whether Escape goes up its levels here; in the side panel, that's the
  /// panel's to do ([SidePanelNotifier.up]), but for Note, which it turns off
  /// here.
  final bool escapes;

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
    // The box the new note is written in, its words' own (A704), and those
    // you've begun here.
    final box = useState<KeptBox?>(null);
    final notesOn = page == null ? null : NotesOn.page(page.id);
    final begun = notesOn == null
        ? const <BegunNote>[]
        : ref.watch(begunNotesProvider(notesOn));
    final focus = useFocusNode(debugLabel: "An issue's new note");
    final scroll = useRef<ScrollPosition?>(null);
    final phone = FormFactor.of(context) == FormFactor.phone;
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
          for (final note in begun)
            if (PageNoteClick.ofKept(note.on) case final on?)
              note.key: rectOf(on.path, on.words),
        },
        viewport: room.size,
      );
      if (click.value case final click?) {
        element.value = rectOf(click.path, click.words);
      }
    }

    // Moves the talk [by], within its ends.
    Future<void> scrollBy(double by) async {
      final position = scroll.value;
      if (position == null) return;
      final to = (position.pixels + by).clamp(
        position.minScrollExtent,
        position.maxScrollExtent,
      );
      if (motion.medium == Duration.zero) return position.jumpTo(to);
      await position.animateTo(
        to,
        duration: motion.medium,
        curve: Motion.curve,
      );
    }

    // Opened on a note, the talk goes to its words once both are known: a
    // comment far from your place isn't laid out, and its card would stand with
    // those at the margin's top, out of sight where they pile (A751). The
    // phone's sheet brings them itself. The landing is its thread's: it ends as
    // Threads closes, as the thread is folded or left for another, and at your
    // first scroll.
    final opensOn = phone ? null : this.opensOn;
    final landsFor = useRef<Object?>(null);
    final lands = useRef(false);
    final gliding = useRef(false);
    if (landsFor.value != opensOn?.by) {
      landsFor.value = opensOn?.by;
      lands.value = opensOn != null;
    }
    final inOpened =
        opensOn != null && open && shows == PageNoteShows(opensOn.note);
    if (!inOpened) lands.value = false;
    useEffect(() {
      if (inOpened || !gliding.value) return null;
      WidgetsBinding.instance.addPostFrameCallback((_) {
        final position = scroll.value;
        if (!context.mounted || !gliding.value || position == null) return;
        gliding.value = false;
        position.jumpTo(position.pixels);
      });
      return null;
    }, [inOpened]);
    final sought = lands.value
        ? notes.where((each) => each.id == opensOn!.note).firstOrNull?.first
        : null;
    final saysIt = sought == null ? null : issue?.saidAt(sought.path ?? '');
    Future<void> goToNoted(PageEntry note, IssueComment said) async {
      final path = note.path!;
      final by = landsFor.value;
      bool goesOn() => context.mounted && lands.value && landsFor.value == by;
      gliding.value = true;
      if (rectOf(path, null) == null) await goTo?.call(said);
      if (!goesOn()) return;
      final room = viewport.currentContext?.findRenderObject();
      final at = rectOf(path, _wordsOfNote(note));
      if (at != null &&
          room is RenderBox &&
          (at.top < 0 || at.bottom > room.size.height)) {
        await scrollBy(at.top - _aboveNoted);
      }
      if (!goesOn()) return;
      lands.value = false;
      gliding.value = false;
    }

    useEffect(() {
      if (sought == null || saysIt == null) return null;
      // Once this frame has laid the talk out.
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (context.mounted && lands.value) {
          unawaited(goToNoted(sought, saysIt));
        }
      });
      return null;
    }, [opensOn, saysIt != null]);
    bool youScroll(UserScrollNotification scrolls) {
      if (scrolls.direction != ScrollDirection.idle) {
        lands.value = false;
        gliding.value = false;
      }
      return false;
    }

    // Once this frame has laid it out.
    void relaySoon() => WidgetsBinding.instance.addPostFrameCallback((_) {
      if (context.mounted) relay();
    });

    // Opens the new note's card [on] its words, in the box [into], which
    // keeps what it's on beside what you write (A533). The one you were in
    // keeps its own on its row.
    void opens(PageNoteClick on, KeptBox into) {
      final was = box.value;
      if (composing.value && was != null && was != into) {
        leaveNote(ref.read, was);
      }
      click.value = on;
      box.value = into;
      composing.value = true;
      ref.read(boxBesideProvider.notifier).noteOpens(into, on.toKept());
    }

    void compose(String path, QuotedWords drawn) {
      if (notesOn == null) return;
      final said = issue?.saidAt(path);
      final body = bodies[path]?.currentContext?.findRenderObject();
      final words = _inMarkdownOf(said?.body, drawn, body);
      final at = rectOf(path, words);
      final room = viewport.currentContext?.findRenderObject();
      final on = PageNoteClick(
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
      opens(
        on,
        boxForNote(
          ref.read,
          notesOn,
          id: jsonEncode([path, words.toJson()]),
          here: (note) => PageNoteClick.ofKept(note.on)?.onSameAs(on) ?? false,
          // By where they stand in the words as they are now: an edit may
          // have moved them, or written others there.
          takesIn: (note) => switch (PageNoteClick.ofKept(note.on)) {
            PageNoteClick(path: final there, words: final begun?)
                when there == path && body != null =>
              RenderMarkedWords.takeIn(
                body,
                drawn,
                begun,
                time: timeOf(path, begun),
              ),
            _ => false,
          },
        ),
      );
      // The phone's sheet comes up on the note itself, its list not under
      // it, as a page's does.
      if (!open && !phone) onShows(const PageList());
      focus.requestFocus();
    }

    void closeComposer() {
      if (!composing.value) return;
      composing.value = false;
      if (box.value case final box?) leaveNote(ref.read, box);
    }

    // Opens the one you'd begun, [note], as its row's click does, or, [byYou]
    // not, by itself.
    void openBegun(BegunNote note, {bool byYou = true}) {
      final on = PageNoteClick.ofKept(note.on);
      if (on == null) return;
      opens(on, note.box);
      element.value = rectOf(on.path, on.words);
      relaySoon();
      if (!open && !phone) onShows(const PageList());
      if (byYou) focus.requestFocus();
    }

    // The note you'd begun opens again on its words, as the issue next opens
    // on its list, or goes back to it (A533, L692); you stay where you type.
    final elsewhere = useRef(false);
    if (shows is! PageList) elsewhere.value = true;
    final listed = shows is PageList && (open || !elsewhere.value);
    useBegun(ref, issue == null || !listed ? null : notesOn, () {
      if (notesOn == null) return;
      if (begunOpen(ref.read, notesOn, taken: composing.value)
          case final note?) {
        openBegun(note, byYou: false);
      }
    });

    // Its card goes as another of your devices sends it.
    final sentElsewhere = useRef(closeComposer)..value = closeComposer;
    useEffect(
      () => page == null
          ? null
          : hearNewNoteSent(
              ref,
              page.id,
              box: () => composing.value ? box.value : null,
              on: () => switch (click.value) {
                final on? when composing.value => (
                  path: on.path,
                  address: '',
                  words: on.words,
                ),
                _ => null,
              },
              sent: () => sentElsewhere.value(),
            ),
      [page?.id],
    );

    // The first note's card, which stays while Start's sheet asks who
    // answers it, until its words go to one: a chat that comes to hold the
    // issue by its own ask leaves the note here, still to send. Undone, its
    // words back in its box ([NoteToast.takeIssueBack]), its card opens on
    // them again, the margin with it.
    final firstNote = useRef<({PageNoteClick on, KeptBox box})?>(null);
    final wentFirst = useRef<({PageNoteClick on, KeptBox box})?>(null);
    final holder = page?.chat;
    // Its box keeps whether it's open after this frame, as this may be its
    // build.
    void soon(VoidCallback keeps) =>
        WidgetsBinding.instance.addPostFrameCallback((_) {
          if (context.mounted) keeps();
        });
    void followFirst() {
      if (page == null) return;
      final first = firstNote.value ?? wentFirst.value;
      if (first == null) return;
      final holds = boxHolds(ref, first.box);
      if (firstNote.value case final asked? when holder != null && !holds) {
        firstNote.value = null;
        wentFirst.value = asked;
        if (identical(click.value, asked.on)) {
          composing.value = false;
          soon(() => leaveNote(ref.read, asked.box));
        }
      } else if (wentFirst.value case (:final on, box: final went)?
          when holder == null && holds && !composing.value) {
        wentFirst.value = null;
        click.value = on;
        box.value = went;
        composing.value = true;
        soon(
          () =>
              ref.read(boxBesideProvider.notifier).noteOpens(went, on.toKept()),
        );
        relaySoon();
        // In a margin put away since too; after this frame, as this may be
        // its build. The phone's sheet comes up on the note itself.
        if (!open && !phone) {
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
        composerDraftsProvider.select(
          (all) => all[(firstNote.value ?? wentFirst.value)?.box],
        ),
        (_, _) => followFirst(),
      );
    }

    // Escape goes up a level at a time, as a page's does (navigation.md,
    // *Escape goes up one level*): Note turned off, a thread to its cards,
    // the cards to the issue, which goes back after them.
    final escape = useRef<bool Function()>(() => false);
    escape.value = () {
      if (!PhoneRoute.showsIn(context) || !OnShow.now(context)) return false;
      if (noting) {
        onNoted();
      } else if (!open || !escapes) {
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
      final on = click.value, draft = box.value;
      if (!composing.value || on == null || draft == null) return;
      if (!boxHolds(ref, draft)) return;
      firstNote.value = (on: on, box: draft);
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
      final on = click.value, from = box.value;
      if (!composing.value || on == null || page == null || from == null) {
        return;
      }
      // It goes as any note now, its card with it.
      firstNote.value = null;
      final kept = trimmedWithChips(words, chips);
      final entry = await ref
          .read(goingProvider.notifier)
          .send(
            newNoteGoing(page.id, on),
            ToNewNote(
              page.id,
              version: page.latestVersion,
              path: on.path,
              text: on.path,
              address: '',
              quoted: on.words,
            ),
            from: from,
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
    Widget talkOver(Widget? under) =>
        NotificationListener<ScrollMetricsNotification>(
          onNotification: (_) {
            relay();
            return false;
          },
          child: NotificationListener<ScrollNotification>(
            onNotification: (_) {
              relay();
              return false;
            },
            child: NotificationListener<UserScrollNotification>(
              onNotification: youScroll,
              child: KeyedSubtree(
                key: viewport,
                child: ReadSelection(child: this.talk(wordsOf, under)),
              ),
            ),
          ),
        );
    final agent = switch (page?.chat) {
      final chat? => ref.watch(agentNameProvider(chat)),
      null => null,
    };
    // A new note's box on [on], in a card in the margin, or on the phone's
    // sheet itself.
    Widget newNote(PageNoteClick on, KeptBox box, {required bool boxed}) =>
        NewNoteCard(
          key: boxed ? null : const ValueKey('note'),
          boxed: boxed,
          draft: box,
          elsewhere: (notes: notesOn!, whereOf: begunWhereOnPage),
          element: noteTitleOf(on.text, on.path, on.words),
          onWords: on.words != null,
          name: on.name,
          page: page!.id,
          going: newNoteGoing(page.id, on),
          agent: agent,
          focus: focus,
          ready: () => true,
          onSend: page.chat == null ? null : send,
          onEnter: askWho,
          onClose: closeComposer,
        );
    if (phone) {
      return PageShowingScope(
        showing: _IssueShowing(onShows, shows),
        child: _IssueSheet(
          talk: talkOver,
          foot: foot,
          takesAll: takesAll,
          at: marked.path == null ? null : marked,
          bring: (sheet) async {
            final path = marked.path;
            final said = path == null ? null : issue?.saidAt(path);
            if (path == null || said == null) return;
            if (rectOf(path, null) == null) {
              await goTo?.call(said);
            }
            final position = scroll.value;
            final at = rectOf(path, marked.words);
            if (!context.mounted || position == null || at == null) return;
            await sheet.bring(position, at);
          },
          onBack: () {
            if (composing.value) return closeComposer();
            if (shows is! PageList) return onShows(const PageList());
            onClose();
          },
          closesOnBack: !composing.value && shows is PageList,
          onClose: () {
            closeComposer();
            onClose();
          },
          child: switch (shows) {
            _ when page == null => null,
            _
                when composing.value &&
                    click.value != null &&
                    box.value != null =>
              newNote(click.value!, box.value!, boxed: false),
            _ when !open => null,
            PageNoteShows(:final note) => SheetThread(
              key: ValueKey(shows),
              page: page.id,
              note: note,
              onShowVersion: () {},
            ),
            PageList() || PageQuestionShows() => PageThreadList(
              key: const ValueKey(PageList()),
              page: page.id,
              onBegun: openBegun,
            ),
          },
        ),
      );
    }
    final talk = talkOver(null);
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
          final on = click.value, writing = box.value;
          return PageShowingScope(
            showing: _IssueShowing(onShows, shows),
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
                    // The talk is what scrolls round its cards, as a page is
                    // round its margin's (L95; A694).
                    child: AtPanesEnd(
                      child: ScrollMark(
                        taker: () => switch (scroll.value?.context) {
                          final ScrollableState talk when talk.mounted =>
                            ScrollTaker.view(talk),
                          _ => null,
                        },
                        child: ReadSelection(
                          child: PageMargin(
                            page: page.id,
                            shows: shows,
                            places: places,
                            showingNotes: {
                              for (final note in notes) note.id,
                              for (final note in begun) note.key,
                            },
                            showingQuestions: const {},
                            pageWidth: talkWidth,
                            laidWidth: width,
                            cards: cards,
                            rested: rested,
                            onShowVersion: () {},
                            onClose: onClose,
                            onLevel: scrollBy,
                            writing: writing,
                            onBegun: openBegun,
                            composer: on == null || writing == null || !open
                                ? null
                                : (
                                    top: element.value?.top ?? 0,
                                    child: NewNoteInMargin(
                                      key: ValueKey(writing),
                                      open: composing.value,
                                      onGone: () {
                                        if (composing.value) return;
                                        click.value = null;
                                        box.value = null;
                                      },
                                      row:
                                          begun.every(
                                            (each) => each.box != writing,
                                          )
                                          ? null
                                          : BegunFold(
                                              box: writing,
                                              where: begunWhereOnPage(
                                                on.toKept(),
                                              ),
                                              onOpen: () {},
                                            ),
                                      card: newNote(on, writing, boxed: true),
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
                    child: AtPanesEnd(child: ColoredBox(color: palette.line)),
                  ),
                if (open &&
                    sliding == 1 &&
                    ref.watch(windowFrameProvider) != null)
                  Positioned(
                    left: marginLeft - SideLine.reach,
                    top: 0,
                    bottom: 0,
                    width: 2 * SideLine.reach,
                    child: AtPanesEnd(
                      child: SideLine(
                        width: kept,
                        widensLeft: true,
                        within: within,
                        onLeft: ref
                            .read(sideWidthsProvider.notifier)
                            .leaveMargin,
                        onDrawn: () => ref
                            .read(sideWidthsProvider.notifier)
                            .leaveMargin(SideWidths.drawnMargin),
                      ),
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

/// The room over a thread's words as the talk goes to them.
const _aboveNoted = 12.0;

/// An issue's threads in the pages' sheet on the phone ([IssueThreads]),
/// [child] what it holds, over its [talk] and its [foot]: up while [child]
/// is there, with room under the talk's end as tall as the sheet, so that
/// its last words come above it too, growing and going as the sheet does.
/// As what it shows moves to other words, [at], it [bring]s them above the
/// sheet.
class _IssueSheet extends StatefulWidget {
  const _IssueSheet({
    required this.talk,
    required this.foot,
    required this.takesAll,
    required this.at,
    required this.bring,
    required this.onBack,
    required this.closesOnBack,
    required this.onClose,
    required this.child,
  });

  final Widget Function(Widget under) talk;
  final Widget foot;
  final ValueNotifier<bool>? takesAll;

  /// Its words, and what they're in; none for none.
  final Object? at;
  final Future<void> Function(_IssueSheetState sheet) bring;

  /// Goes up a level, the last of them putting it away where [closesOnBack],
  /// and puts it away whole.
  final VoidCallback onBack;
  final bool closesOnBack;
  final VoidCallback onClose;
  final Widget? child;

  @override
  State<_IssueSheet> createState() => _IssueSheetState();
}

class _IssueSheetState extends State<_IssueSheet>
    with SingleTickerProviderStateMixin {
  /// How far the room under the talk's end has grown, as the sheet rises.
  late final _grows = AnimationController(vsync: this);
  late final _grown = Motion.curved(_grows);

  /// How tall the sheet's room is.
  var _room = 0.0;

  /// Leaves [EscapeOrder], which it joins while the sheet is up.
  VoidCallback? _leaveEscapes;

  bool get _up => widget.child != null;

  /// What its words stand by: what it goes to as it changes.
  Object? _placeOf(_IssueSheet sheet) => sheet.child == null || sheet.at == null
      ? null
      : (sheet.at, sheet.child!.key);

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _grows.duration = Motion.of(context).medium;
  }

  @override
  void didUpdateWidget(_IssueSheet oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (_up != (oldWidget.child != null)) {
      if (_up) {
        unawaited(_grows.forward());
        _leaveEscapes = EscapeOrder.join(() {
          if (!PhoneRoute.showsIn(context)) return false;
          widget.onBack();
          return true;
        });
      } else {
        unawaited(_grows.reverse());
        _leaveEscapes?.call();
        _leaveEscapes = null;
      }
    }
    final place = _placeOf(widget);
    if (place != null && place != _placeOf(oldWidget)) {
      // Once this frame laid out what it marks.
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) unawaited(widget.bring(this));
      });
    }
  }

  @override
  void dispose() {
    _leaveEscapes?.call();
    _grown.dispose();
    _grows.dispose();
    super.dispose();
  }

  /// How tall the sheet stands at its most at rest.
  double get _sheetHeight => _room * sheetShareIn(context, _room);

  /// Takes the words [at], in the talk's view, scrolled at [position], to
  /// the middle of the room above the sheet, or their first line to its top
  /// where they're taller; not at all where they show whole there already.
  Future<void> bring(ScrollPosition position, Rect at) async {
    final shows = _room - _sheetHeight;
    if (at.top >= 0 && at.bottom <= shows) return;
    final to =
        position.pixels +
        (at.height > shows - 2 * _aboveNoted
            ? at.top - _aboveNoted
            : at.center.dy - shows / 2);
    // Words near its end wait for the room the sheet leaves them.
    if (to > position.maxScrollExtent) {
      await _grows.forward().orCancel.catchError((_) {});
      await WidgetsBinding.instance.endOfFrame;
      if (!mounted) return;
    }
    final within = to.clamp(position.minScrollExtent, position.maxScrollExtent);
    final glide = Motion.of(context).medium;
    if (glide == Duration.zero) return position.jumpTo(within);
    await position.animateTo(within, duration: glide, curve: Motion.curve);
  }

  @override
  Widget build(BuildContext context) => PopScope(
    canPop: !_up,
    onPopInvokedWithResult: (didPop, _) {
      if (!didPop) widget.onBack();
    },
    child: LayoutBuilder(
      builder: (context, room) {
        _room = room.maxHeight;
        return Stack(
          fit: StackFit.expand,
          // The sheet runs under the system's bar, as a page's.
          clipBehavior: Clip.none,
          children: [
            Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Expanded(
                  child: widget.talk(
                    AnimatedBuilder(
                      animation: _grown,
                      builder: (context, _) =>
                          SizedBox(height: _sheetHeight * _grown.value),
                    ),
                  ),
                ),
                widget.foot,
              ],
            ),
            Positioned.fill(
              child: PageSheet(
                onClose: widget.onClose,
                closesOnBack: widget.closesOnBack,
                takesAll: widget.takesAll,
                line: (_, _) => const SizedBox.shrink(),
                child: switch (heldInSheet(widget.child)) {
                  final held? => ReadSelection(child: held),
                  null => null,
                },
              ),
            ),
          ],
        );
      },
    ),
  );
}

/// The margin's focus in an issue opened, its own, not the side panel's
/// ([PageShowingScope]), and what the phone's sheet shows of it.
class _IssueShowing implements PageShowing {
  const _IssueShowing(this.onShows, this.shows);

  final ValueChanged<PageShows> onShows;

  @override
  final PageShows shows;

  @override
  void focusOnPage(PageShows shows) => onShows(shows);

  @override
  void showOnPage(PageShows shows) => onShows(shows);

  @override
  bool operator ==(Object other) =>
      other is _IssueShowing &&
      other.onShows == onShows &&
      other.shows == shows;

  @override
  int get hashCode => Object.hash(onShows, shows);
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
/// a link's brackets and its address, and the line that gives one; the marks of
/// emphasis; and a comment, or a `tag` of GitHub's (L772), where it is one
/// ([isGitHubTag]).
///
/// An image's, a link's and a comment's opening, `image`, `open` and `comment`,
/// are matched as they start, whatever follows them: [_startsIn] sees whether what
/// closes them does, once for all those before it. Each other part starts at a character
/// of its own, and takes a run of its marks whole, so that a long run of
/// letters or of one mark is read once, never once from each of its
/// characters.
final _undrawn = RegExp(
  r'^ {0,3}(?<fence>`{3,}(?!`)|~{3,}(?!~))[^\n]*\n(?<code>[\s\S]*?)'
  r'(?:^ {0,3}\k<fence>[`~]*[ \t]*$|(?![\s\S]))'
  r'|(?<!`)(?<marks>`+)(?!`)(?<held>[\s\S]*?[^`])\k<marks>(?!`)'
  r'|\\(?<escaped>[!-/:-@[-`{-~])'
  '|(?<tag>$tagPattern)'
  '|(?<comment><!--)'
  r'|(?<image>!\[)'
  r'|^ {0,3}\[[^\]\n]+\]:[^\n]*$'
  r'|\]\([^()\s]*(?:\([^()\s]*\)[^()\s]*)*(?:\s+"[^"]*")?\)'
  r'|\](?<=\[[^\]\n]*\])\[[^\]\n]*\]'
  r'|(?<open>\[)'
  r'|\*+(?=\S)|(?<=\S)\*+|~~'
  r'|(?<![A-Za-z0-9])_+(?=\S)|(?<=\S)_+(?![A-Za-z0-9])',
  multiLine: true,
);

/// A line with no words, from the end of the one before it; and the tag a block of
/// them starts with.
final _blankLine = RegExp(r'\n[ \t]*(?=\n)');
final _opensBlock = RegExp(r'(?:[ \t]*\n)* {0,3}</?([A-Za-z][A-Za-z0-9]*)');

/// Whether what stands [at] in [markdown] starts its line, but for the room a
/// block may have before it.
bool _startsLine(String markdown, int at) {
  var from = at;
  while (from > 0 && at - from < 4 && markdown.codeUnitAt(from - 1) == 0x20) {
    from--;
  }
  return at - from < 4 && (from == 0 || markdown.codeUnitAt(from - 1) == 0x0A);
}

/// Where each time of [words] starts in [markdown], an issue's post's or
/// comment's, in their order, read as it's drawn, without what draws
/// nothing of itself ([withAlertsNamed], [_undrawn]): the same times, one
/// for one, as in the words drawn from it, whose own places differ.
List<int> _startsIn(String markdown, String words) {
  markdown = withAlertsNamed(markdown);
  final drawn = StringBuffer();
  final at = <int>[];
  void draw(int from, int to) {
    for (var i = from; i < to; i++) {
      drawn.writeCharCode(markdown.codeUnitAt(i));
      at.add(i);
    }
  }

  // The next [mark] from [at] on, looked for once for all that come before
  // it: what asks for one goes on through the words, never back.
  int Function(int at) nextOf(Pattern mark) {
    var next = -1;
    return (at) {
      if (next < at) {
        next = markdown.indexOf(mark, at);
        if (next < 0) next = markdown.length;
      }
      return next;
    };
  }

  final closing = nextOf(']');
  final ending = nextOf(')');
  // Where the image or the link's words opened at [mark] end as what draws
  // nothing: an image past its address, a link past its bracket alone; null
  // where nothing closes it as one, its marks then drawn.
  int? openedTo(RegExpMatch mark) {
    final after = closing(mark.end) + 1;
    final isImage = mark.namedGroup('image') != null;
    if (after >= markdown.length ||
        !(isImage ? '(' : '([').contains(markdown[after])) {
      return null;
    }
    if (!isImage) return mark.end;
    final end = ending(after + 1);
    return end < markdown.length ? end + 1 : null;
  }

  final closed = nextOf('-->');
  final blank = nextOf(_blankLine);
  // Where the paragraph or the block of tags around what's looked at starts.
  var block = 0;
  // Where the comment opened at [at] ends, null where nothing closes it and its
  // words are drawn, as the parser reads one: among a paragraph's words it closes
  // in that paragraph; in a block of tags it runs to the block's end at the most;
  // and one that starts a line is a block of its own, through any blank line.
  int? commentTo(int at) {
    while (blank(block) < at) {
      block = markdown.indexOf('\n', blank(block) + 1) + 1;
    }
    final inTags = switch (_opensBlock.matchAsPrefix(markdown, block)) {
      final tag? => breaksWords(tag[1]!),
      null => false,
    };
    final alone = !inTags && _startsLine(markdown, at);
    final ends = alone ? markdown.length : blank(at);
    final end = closed(at + 4);
    if (end < ends) return end + 3;
    return alone || inTags ? ends : null;
  }

  RegExpMatch? markFrom(int at) =>
      _undrawn.allMatches(markdown, at).firstOrNull;
  var from = 0;
  var look = 0;
  for (var mark = markFrom(0); mark != null; mark = markFrom(look)) {
    if (mark.namedGroup('image') != null || mark.namedGroup('open') != null) {
      if (openedTo(mark) case final end?) {
        draw(from, mark.start);
        from = look = end;
      } else {
        look = mark.start + 1;
      }
      continue;
    }
    if (mark.namedGroup('comment') != null) {
      if (commentTo(mark.start) case final end?) {
        draw(from, mark.start);
        from = look = end;
      } else {
        look = mark.end;
      }
      continue;
    }
    if (mark.namedGroup('tag') case final written?) {
      final name = tagNameIn(written);
      if (!isGitHubTag(name)) {
        look = mark.start + 1;
        continue;
      }
      draw(from, mark.start);
      // One that ends a line parts the words on either side of it.
      if (breaksWords(name)) {
        drawn.write(' ');
        at.add(mark.start);
      }
      from = look = mark.end;
      continue;
    }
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
    from = look = mark.end;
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
    : QuotedWords.nearestOf(_startsIn(markdown, words.text), words.start);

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
    final held = useMemoized(SelectionHeld.new);
    final quotables = ReadSelection.quotablesOf(context);
    final note = useRef(onNote);
    note.value = onNote;
    useEffect(() {
      final quotable = Quotable(
        held: held,
        label: noteWordsLabel,
        onPhone: noteWordsOnPhoneLabel,
        glyph: Glyphs.quote,
        onQuote: (words) => note.value(words),
      );
      quotables?.add(quotable);
      return () => quotables?.remove(quotable);
    }, [quotables, held]);
    if (Scrollable.maybeOf(context)?.position case final position?) {
      onScrollable(position);
    }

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
          child: WordsMarked(words: marked, time: time, child: child),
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
