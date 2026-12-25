part of 'page_pane.dart';

// The page's list of threads, as the margin and the phone's sheet show
// it, its rows and what each says of its note or question.

/// Note, as a review's bar on the phone asks for its box at the top of the
/// sheet's threads (A159): each [ask] takes the list there as the box
/// opens in ([PageThreadList.asks]), and the box takes [focus] once the
/// list has landed, so that its field's own reveal, as it takes the focus,
/// never takes the list elsewhere.
class NoteAsks extends ChangeNotifier {
  NoteAsks(this.focus);

  final FocusNode focus;

  void ask() => notifyListeners();
}

/// What the element at [path] is called, as a note on it says it: as
/// [elementNameOf] says it, from its [text] and the tag its path ends on.
String elementTitleOf(String text, String path) =>
    elementNameOf(text, tagOfPath(path));

/// What a note is on, as its card's `On “…”` quotes it: the [words] you
/// selected in its element (docs.md, *A note on words*), else the element
/// at [path], as [elementTitleOf] says it from its [text].
String noteTitleOf(String text, String path, QuotedWords? words) =>
    words?.text ?? elementTitleOf(text, path);

/// What [note]'s thread is called for a screen reader, on [element]: your
/// note on it, or, a unit's reviewer's finding (S131), the reviewer's, or,
/// its agent's own note (S333), the agent's, by its name ([writerNameOf]).
String threadLabelOf(WidgetRef ref, PageNote note, String element) =>
    switch (note.first) {
      PageEntry(kind: PageEntryKind.finding, :final by) =>
        "${by ?? 'Its reviewer'}'s finding on $element",
      PageEntry(kind: PageEntryKind.agentNote) =>
        "${writerNameOf(ref, note.first) ?? 'Its agent'}'s note on $element",
      _ => 'Your note on $element',
    };

/// The chat whose agent wrote [entry], its own note (S333), as the window
/// lists it: the one whose face it keeps; null for any other entry, or a
/// chat the window doesn't list.
Chat? writerOf(WidgetRef ref, PageEntry entry) => switch (entry) {
  PageEntry(kind: PageEntryKind.agentNote, :final byChat?) =>
    ref.watch(drawnChatOf(byChat)).chats.firstOrNull,
  _ => null,
};

/// What the agent that wrote [entry], its own note (S333), is named by, as
/// its replies under it are and as everywhere ([Chat.agentName]; L454): the
/// name over its words (threads.md, *The panel is a page's margin*); null
/// for any other entry, or a chat the window doesn't list. It reads the name
/// alone, so that the chat's other changes, as its latest message, build
/// nothing again.
String? writerNameOf(WidgetRef ref, PageEntry entry) => switch (entry) {
  PageEntry(kind: PageEntryKind.agentNote, :final byChat?) => ref.watch(
    chatsProvider.select(
      (chats) => chats.value
          ?.where((each) => each.id == byChat)
          .firstOrNull
          ?.agentName,
    ),
  ),
  _ => null,
};

/// What [note] on page [page] is on, as its card's `On “…”` says it, and
/// what follows it: its element and its state, or Gone once the page lost
/// it; a review's note its file and lines where they stand now, carried
/// there from an older commit (S284), then `changed since` its commit once
/// a later head changed them, its lines as written, else nothing (A101;
/// round 2's note state); an issue's note its words and who wrote them, or
/// Gone once their comment lost them, and the issue alone for a note on it
/// whole (A429; design page 106's `talk`).
({String element, String rest}) noteOnOf(
  WidgetRef ref,
  PageId page,
  PageNote note,
) {
  if (ref.watch(agentPageProvider(page))?.review ?? false) {
    final (:changed, :now) = ref.watch(
      reviewShownProvider(page).select(
        (review) => (
          changed: review.value?.state.changedSince(note.id) ?? false,
          now: review.value?.state.places[note.id]?.path,
        ),
      ),
    );
    return (
      element: reviewLinesLabel(now ?? note.path),
      rest: changed ? 'changed since ${shortSha(note.address)}' : '',
    );
  }
  if (ref.watch(agentPageProvider(page)) case AgentPage(
    :final project,
    issue: final number?,
  )) {
    if (note.path == issueNotePath) {
      return (element: IssueBox.onLabel, rest: '');
    }
    final login = ref.watch(
      issueReadProvider((
        project,
        number,
      )).select((issue) => issue.value?.saidAt(note.path)?.login),
    );
    return (
      element: noteTitleOf(note.text, note.path, note.quoted),
      rest: note.first.goneAt != null ? 'Gone' : login ?? '',
    );
  }
  final reading = ref.watch(pageReadingProvider(page));
  return (
    element: noteTitleOf(note.text, note.path, note.quoted),
    rest: reading.gone(note.id) ? 'Gone' : reading.nameOf(note.address),
  );
}

/// What's on the page, in the phone's sheet, as tall as it is up to the
/// sheet's room (design page 9, *Its threads*): its open questions first,
/// each with its code and its question, where it stands, and what it's on
/// at which state; then its threads in page order, each with its first
/// line, its replies, a dot before them while one is a reply you haven't
/// read, and what it's on at which state, those whose element is gone
/// last; then Resolved, folded to how many, which a tap opens: its settled
/// questions, each with what settled it, then its resolved threads (L135).
/// A question that settles folds away from the questions, and opens in
/// under Resolved while that is open. Picking one shows it in the sheet, a
/// question whole (A78), and takes the page to it. With no threads, it says
/// how to pin one, or on an issue how to note its words (A473). A review's
/// threads stand in their groups instead, Waiting on you, then Answered, as
/// its list's Threads has them ([noteStandingOf]), and the box of a note on
/// the review itself, [newNote], stands at their top while it's written
/// (A159).
class PageThreadList extends HookConsumerWidget {
  const PageThreadList({
    super.key,
    required this.page,
    this.newNote,
    this.asks,
  });

  final PageId page;

  /// The box of a new note on a review itself, at the top of its threads.
  final Widget? newNote;

  /// Note's asks for [newNote]: each takes the list to its top, from
  /// wherever it stands, as the box opens in there, and the box takes the
  /// focus once the list is there.
  final NoteAsks? asks;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final panel = PageShowingScope.of(context, ref);
    final reading = ref.watch(pageReadingProvider(page));
    final own = useWheelGlideController();
    final scroll = _InPageSheet.scrollOf(context) ?? own;
    // Note's box opens in at the top as you ask for it, while the list goes
    // there from wherever it stood, as a landing does ([jumpThenGlide]),
    // from the ask itself, so that the first frame draws them both on their
    // way; under reduced motion, both there. The box takes the focus once
    // the list is there.
    final noting = newNote != null;
    final stillNoting = useRef(noting)..value = noting;
    final landing = useRef(false);
    useEffect(() {
      final asks = this.asks;
      if (asks == null) return null;
      void toTop() {
        if (!scroll.hasClients) return;
        final position = scroll.position;
        final top = position.minScrollExtent;
        if (position.pixels <= top) return;
        landing.value = true;
        jumpThenGlide(position, top, Motion.of(context).medium).then((_) {
          landing.value = false;
          if (context.mounted && stillNoting.value) asks.focus.requestFocus();
        });
      }

      asks.addListener(toTop);
      return () => asks.removeListener(toTop);
    }, [asks, scroll]);
    useEffect(() {
      if (noting && !landing.value) {
        WidgetsBinding.instance.addPostFrameCallback((_) {
          if (context.mounted && stillNoting.value) asks?.focus.requestFocus();
        });
      }
      return null;
    }, [noting]);
    final listed = {
      for (final listed in ref.watch(listedDecisionsProvider))
        listed.decision.id: listed.question,
    };
    final questions = questionsInPageOrder(
      ref.watch(pageQuestionsProvider(page)),
      reading,
    );
    final settled = questionsInPageOrder(
      ref.watch(pageSettledQuestionsProvider(page)),
      reading,
    );
    final leaving = useLeavingQuestions(questions);
    final fresh = useFreshQuestions(settled);
    final row = ref.watch(agentPageProvider(page));
    final review = row?.review ?? false
        ? ref.watch(reviewScopedProvider(page)).value
        : null;
    // Its threads as ‹ and › step through them, a PR's review's on GitHub
    // among them (A197).
    final (:open, :resolved, :resolvedOnGitHub) = sheetThreadsOf(ref, page);
    Widget rowOf(PageNote note) => SheetRow(
      key: ValueKey(note.id),
      glyph: Glyphs.thread,
      text: note.words,
      stands: standsOf(note, row),
      unread: note.unread,
      late: ref.watch(pageThreadLateProvider((page, note.id))),
      // What it's on as its card says it: a review's note its file and
      // lines (A103).
      on: switch (noteOnOf(ref, page, note)) {
        (:final element, :final rest) => onLineOf(element, rest),
      },
      faded: !note.open || reading.gone(note.id),
      onTap: () => panel.showOnPage(PageNoteShows(note.id)),
    );
    // GitHub's thread on a PR's lines: its first comment, its author's
    // before it, and its file and lines (A197).
    Widget gitHubRowOf(ReviewThread thread) => SheetRow(
      key: ValueKey(thread.key),
      glyph: Glyphs.pullRequest,
      text: switch (thread.github?.comments.firstOrNull) {
        final first? => '${first.who}: ${first.body}',
        null => '',
      },
      stands: reviewThreadStandsOf(thread, review?.github, row),
      unread: thread.note?.unread ?? false,
      on: '${thread.github!.path.split('/').last} ${gitHubLinesLabel(thread)}',
      faded: !reviewThreadOpen(thread),
      onTap: () => panel.showOnPage(PageNoteShows(thread.key)),
    );
    Widget questionRowOf(Decision question) => switch (pageStandsOf(
      question,
      ref.watch(agentNameProvider(question.chat)),
      late: ref.watch(answerLateProvider(question.id)),
    )) {
      (:final stands, :final after) => SheetRow(
        key: ValueKey(question.id),
        glyph: Glyphs.decide,
        accent: question.open,
        lead: '${question.codeLabel} · ',
        text: listed[question.id] ?? questionTextOf(ref, question),
        stands: question.open ? stands : settledStandsOf(question),
        on: [
          onLineOf(
            reading.questionsOn[question.id],
            reading.nameOf(question.pageAt ?? ''),
          ),
          if (question.open) ?after else ?settledTitleOf(question),
        ].where((part) => part.isNotEmpty).join(' · '),
        faded: !question.open,
        // Whole in the sheet, as Needs you opens it (A78).
        onTap: () => panel.showOnPage(PageQuestionShows(question.id)),
      ),
    };
    final waits = threadsWaitOf(ref, page);
    return SheetThreadList(
      controller: scroll,
      page: row,
      toSend: ref.watch(pageNotesToSendProvider(page)),
      wait: waits.wait,
      chat: waits.chat,
      count: open.length,
      first: [
        if (questions.isNotEmpty || leaving.leaving.isNotEmpty) ...[
          // The heading folds away with its last question (motion.md,
          // Lists).
          Grow(
            key: const ValueKey('questions'),
            open: questions.isNotEmpty,
            grows: false,
            onGone: () {},
            child: _Section(label: 'Questions', count: '${questions.length}'),
          ),
          for (final question in questions)
            Grow(
              key: ValueKey(question.id),
              open: true,
              grows: false,
              onGone: () {},
              child: questionRowOf(question),
            ),
          // A question that settled, as it was, folding away (L135).
          for (final MapEntry(key: id, value: question)
              in leaving.leaving.entries)
            Grow(
              key: ValueKey(id),
              open: false,
              grows: false,
              onGone: () => leaving.gone(id),
              child: questionRowOf(question),
            ),
        ],
      ],
      order: 'in page order',
      // Note's box opens in, and folds away, as what's below glides
      // (motion.md).
      lead: row?.review ?? false ? Fold(cutsOpen: false, child: newNote) : null,
      none: noting
          ? null
          : row?.kind == PageKind.issue
          ? noIssueThreads
          : 'Long-press anything on the page to pin a note to it.',
      open: [
        if (row?.review ?? false) ...[
          for (final group in [Standing.waiting, Standing.answered])
            if ([
                  for (final each in open)
                    if (each.group == group)
                      switch (each) {
                        (thread: final thread?, note: _, group: _) =>
                          gitHubRowOf(thread),
                        (thread: null, :final note, group: _) => rowOf(note!),
                      },
                ]
                case final held when held.isNotEmpty) ...[
              _Section(label: group.label, count: '${held.length}'),
              ...held,
            ],
        ] else
          for (final each in open) rowOf(each.note!),
      ],
      resolved: settled.length + resolved.length + resolvedOnGitHub.length,
      // Its questions above its threads, as the open list has them (L135).
      resolvedRows: () => [
        for (final question in settled)
          Grow(
            key: ValueKey(question.id),
            open: true,
            grows: fresh.contains(question.id),
            onGone: () {},
            child: questionRowOf(question),
          ),
        for (final note in resolved) rowOf(note),
        for (final thread in resolvedOnGitHub) gitHubRowOf(thread),
      ],
    );
  }
}

/// The list of threads in the phone's sheet, a page's and a file's alike
/// (design page 9, *Its threads*; A498): Threads and how many are open,
/// [count], at its head; [first], what stands over its threads, as a page's
/// questions; Threads again over them with how many and in what [order], or
/// [lead] in that heading's place; the [open] ones, or with none, how to
/// start one, [none]; then Resolved, folded to how many, which a tap opens
/// on [resolvedRows]. It scrolls once it's taller than the sheet, fading at
/// its foot while more of it stands below, and hands the sheet a pull past
/// its top (A96).
///
/// Until its threads are read, they can't say how many there are, or that
/// there are none: [wait], the face of their agent, [chat]'s, or Ruddr's
/// for a file's, stands in their place under their title once it has been on
/// its way a while, or why they couldn't be read, and they fade in as it goes
/// (loading.md, *No empty state before the view knows*).
class SheetThreadList extends HookWidget {
  const SheetThreadList({
    super.key,
    required this.count,
    required this.order,
    required this.open,
    required this.none,
    required this.resolved,
    required this.resolvedRows,
    this.page,
    this.toSend = 0,
    this.wait,
    this.chat,
    this.first = const [],
    this.lead,
    this.controller,
  });

  final int count;

  /// Its page, whose notes' switch stands in its head, with Send notes
  /// while [toSend] of them wait (S81); none for a file.
  final AgentPage? page;
  final int toSend;

  final ViewWait? wait;
  final Chat? chat;
  final List<Widget> first;

  /// The order its heading says they stand in, as `in page order`.
  final String order;
  final Widget? lead;
  final List<Widget> open;
  final String? none;

  /// How many are resolved, and their rows, built once Resolved is open.
  final int resolved;
  final List<Widget> Function() resolvedRows;

  /// Its scroll: the sheet's own for none.
  final ScrollController? controller;

  @override
  Widget build(BuildContext context) {
    final resolvedOpen = useState(false);
    final own = useWheelGlideController();
    Widget titleOf(int? count) =>
        _SheetTitleRow(page: page, count: count, toSend: toSend);
    return WaitsFor(
      wait: wait,
      chat: chat,
      expand: false,
      frame: (face) => Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          titleOf(null),
          Flexible(child: face),
        ],
      ),
      builder: (_) => SheetFade(
        child: GlideScrollView.slivers(
          controller: controller ?? _InPageSheet.scrollOf(context) ?? own,
          shrinkWrap: true,
          slivers: [
            SliverList.list(children: [titleOf(count), ...first]),
            // In a sliver of its own, always built, what leads its threads
            // opens in and folds away wherever the list stands, and its
            // height moves none of the rows the list built under it.
            SliverToBoxAdapter(
              child:
                  lead ??
                  _Section(
                    label: 'Threads',
                    count: count == 0 ? '0' : '$count, $order',
                  ),
            ),
            SliverList.list(
              children: [
                if (none case final none? when count == 0)
                  Padding(
                    padding: const EdgeInsets.symmetric(
                      horizontal: onSheetSide,
                      vertical: 4,
                    ),
                    child: Text(
                      none,
                      style: TextStyle(
                        fontSize: FontSizes.xs,
                        height: 1.4,
                        color: Palette.of(context).ink3,
                      ),
                    ),
                  ),
                ...open,
                if (resolved > 0) ...[
                  ResolvedRow(
                    count: resolved,
                    open: resolvedOpen.value,
                    onTap: () => resolvedOpen.value = !resolvedOpen.value,
                  ),
                  Fold(
                    child: resolvedOpen.value
                        ? Column(
                            crossAxisAlignment: CrossAxisAlignment.stretch,
                            children: resolvedRows(),
                          )
                        : null,
                  ),
                ],
              ],
            ),
          ],
        ),
      ),
    );
  }
}

/// One of a page's open threads as its sheet's list shows it: your [note],
/// or GitHub's [thread] on a PR's lines with your note in it (A197); in a
/// review, under where it stands, [group].
typedef SheetListed = ({Standing? group, PageNote? note, ReviewThread? thread});

/// [page]'s threads as its sheet's list holds them (A197): your notes in
/// page order, but those in a GitHub thread a PR's review read, which
/// stand with it, and the review's threads on GitHub. Its [open] ones in
/// the order the list shows them, which ‹ and › step through: in a review,
/// those waiting on you, then those answered, your notes first in each,
/// then GitHub's; elsewhere in page order. Then its [resolved] notes and
/// GitHub's threads it resolved, [resolvedOnGitHub]. A team's review
/// narrowed to a unit holds that unit's alone (A297).
({
  List<SheetListed> open,
  List<PageNote> resolved,
  List<ReviewThread> resolvedOnGitHub,
})
sheetThreadsOf(WidgetRef ref, PageId page) {
  final reading = ref.watch(pageReadingProvider(page));
  final view = ref.watch(pageViewProvider(page)).value;
  final row = ref.watch(agentPageProvider(page));
  // A team's review narrowed to a unit holds its threads alone (A297).
  final review = row?.review ?? false
      ? ref.watch(reviewScopedProvider(page)).value
      : null;
  final gitHub = [
    for (final thread in reviewThreadsOf(review, view?.notes ?? const []))
      if (thread.github != null) thread,
  ];
  // Your notes, but those in a GitHub thread the review read, which stand
  // with it.
  final inGitHub = {for (final thread in gitHub) thread.note?.id};
  final notes = [
    for (final note in notesInPageOrder(view?.notes ?? const [], reading))
      if (!inGitHub.contains(note.id) &&
          (review?.holdsNoteOn(note.path) ?? true))
        note,
  ];
  final List<SheetListed> open = row?.review ?? false
      ? [
          for (final group in [Standing.waiting, Standing.answered]) ...[
            for (final note in notes)
              if (note.open && noteStandingOf(note) == group)
                (group: group, note: note, thread: null),
            for (final thread in gitHub)
              if (reviewThreadOpen(thread) &&
                  reviewThreadStandingOf(thread, review?.github) == group)
                (group: group, note: thread.note, thread: thread),
          ],
        ]
      : [
          for (final note in notes)
            if (note.open) (group: null, note: note, thread: null),
        ];
  return (
    open: open,
    resolved: [
      for (final note in notes)
        if (!note.open) note,
    ],
    resolvedOnGitHub: [
      for (final thread in gitHub)
        if (!reviewThreadOpen(thread)) thread,
    ],
  );
}

/// The key a thread [listed] in the sheet's list opens by: GitHub's
/// thread's ([ReviewThread.key]), else your note's number.
String sheetKeyOf(SheetListed listed) => listed.thread?.key ?? listed.note!.id;

/// What page [page]'s threads wait for before they can say how many there
/// are: its view, read with its notes ([pageViewProvider]), on its way or
/// failed; and its chat, whose agent's face stands in their place while
/// they wait (loading.md, *Whose face*).
({ViewWait? wait, Chat? chat}) threadsWaitOf(WidgetRef ref, PageId page) {
  final holder = ref.watch(agentPageProvider(page).select((row) => row?.chat));
  return (
    wait: waitOf(
      ref.watch(pageViewProvider(page).select(readingOf)),
      reading: 'Reading the threads',
      failed: "Couldn't read the threads",
      again: () => readPageViewAgain(ref, page),
    ),
    chat: ref.watch(drawnChatOf(holder)).chats.firstOrNull,
  );
}

/// The open [questions] that left them since the last build, each as it
/// was, by its id (L135): its row or card folds away where it stood, and
/// whoever shows it takes it out as its fold ends.
({Map<DecisionId, Decision> leaving, void Function(DecisionId) gone})
useLeavingQuestions(List<Decision> questions) {
  final was = useRef(questions);
  final leaving = useRef(<DecisionId, Decision>{});
  final gone = useState(0);
  final open = {for (final question in questions) question.id};
  for (final question in was.value) {
    if (!open.contains(question.id)) {
      leaving.value.putIfAbsent(question.id, () => question);
    }
  }
  leaving.value.removeWhere((id, _) => open.contains(id));
  was.value = questions;
  return (
    leaving: {...leaving.value},
    gone: (id) {
      leaving.value.remove(id);
      gone.value++;
    },
  );
}

/// The ids of the settled [questions] that weren't among them at the last
/// build (L135), which open in where they show, as one that settles while
/// Resolved is open does; none at the first build, where they all stand.
Set<DecisionId> useFreshQuestions(List<Decision> questions) {
  final known = useRef<Set<DecisionId>?>(null);
  final ids = {for (final question in questions) question.id};
  final fresh = switch (known.value) {
    null => const <DecisionId>{},
    final known => ids.difference(known),
  };
  known.value = ids;
  return fresh;
}

/// A page's [question] as its row and card say it once it isn't listed
/// open: its `#` line, as the server or its view has it, else its topic and
/// code.
String questionTextOf(WidgetRef ref, Decision question) =>
    question.question.isNotEmpty
    ? question.question
    : ref.watch(decisionViewProvider(question.id)).value?.question ??
          question.topicLabel;

/// Where [note] stands, as a list's row and a folded card say it after its
/// first line, by its last word ([PageNote.lastWord]; A205's ruling):
/// `Not sent` while it is words of yours that wait for Send notes on
/// [page], its row (S81; small/p1 A, n12), `Queued` until its agent is
/// given them (L96), else its replies ([repliesOf]), as any thread waiting
/// on you says them.
String standsOf(PageNote note, AgentPage? page) =>
    _standsBy(note.lastWord, note, page);

/// Where [thread] stands, as Threads' row, the review's list and its fold
/// say it: a note's as [standsOf] says it; GitHub's by its last word of its
/// comments and its note's entries together ([lastWordIn]; A205's ruling),
/// [of] telling your comments, so that a comment after your waiting write
/// stands it as the comment does.
String reviewThreadStandsOf(
  ReviewThread thread,
  ReviewGitHub? of,
  AgentPage? page,
) => switch (thread) {
  ReviewThread(github: null, :final note?) => standsOf(note, page),
  ReviewThread(:final note?) => _standsBy(
    lastWordIn(thread, of)?.entry,
    note,
    page,
  ),
  _ => '',
};

/// `Not sent` or `Queued` while [last], a thread's last word, is words of
/// yours that wait for Send notes on [page], or went to its agent not yet
/// given them; else [note]'s replies.
String _standsBy(PageEntry? last, PageNote note, AgentPage? page) =>
    switch ((last, page)) {
      (final last?, final page?)
          when last.yours && page.waits(entryNumberOf(last.id)) =>
        'Not sent',
      (final last?, final page?)
          when last.yours && page.queued(entryNumberOf(last.id)) =>
        'Queued',
      _ => repliesOf(note),
    };

/// The head of the page's list in its sheet, on the phone, its title row
/// (design page 21, A page's threads; L128): Threads at a sheet's title's
/// size with how many are open, [count], and at its end, for an agent's
/// [page], Send notes with its words while your notes wait on it, [toSend]
/// of them (S81), then the notes' switch, its tip on a long press.
class _SheetTitleRow extends StatelessWidget {
  const _SheetTitleRow({
    required this.page,
    required this.count,
    required this.toSend,
  });

  final AgentPage? page;

  /// How many threads are open: null until the page's view says.
  final int? count;
  final int toSend;

  @override
  Widget build(BuildContext context) {
    final page = this.page;
    final words = WholeLine(
      child: Text.rich(
        TextSpan(
          children: [
            const TextSpan(text: 'Threads'),
            if (count != null)
              TextSpan(
                text: '  $count',
                style: TextStyle(
                  fontSize: SheetSizes.words,
                  fontWeight: FontWeight.w500,
                  color: Palette.of(context).ink3,
                ),
              ),
          ],
        ),
      ),
    );
    final send = page == null
        ? null
        : _SendNotes(
            page: page,
            count: toSend,
            shows: true,
            height: TextSize.box(context, 28, height: 1),
          );
    // Send notes stands under Threads where the phone's text, larger, holds
    // the two no more on a line (A497).
    final stacks = send != null && TextSize.larger(context);
    // Its words where the rows' stand.
    final title = SheetTitle(
      title: stacks
          ? OverflowBar(
              spacing: 10,
              alignment: MainAxisAlignment.spaceBetween,
              children: [words, send],
            )
          : words,
      trailing: [
        if (page != null) ...[
          if (!stacks) ?send,
          _NotesSwitch(page: page, sheet: true),
        ],
      ],
    );
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: onSheetSide),
      child: title,
    );
  }
}

/// How many replies [note]'s agent wrote in it, as a list's row and a
/// folded card say it: none for none.
String repliesOf(PageNote note) {
  final replies = note.thread
      .where((entry) => entry.kind == PageEntryKind.reply)
      .length;
  return switch (replies) {
    0 => '',
    1 => '1 reply',
    _ => '$replies replies',
  };
}

/// What a resolved thread's line in a review's code says at its end, where
/// an open one's says how many replies it has (review-threads/p1 A; design
/// page 62's `.tf .rs`).
const resolvedLabel = 'Resolved';

/// [replies], how many a thread has, as its row and its folded card say
/// it, a review's row in Threads too, led by a dot while one is a reply you
/// haven't read (design page 9's `.c .new`): the dot alone for a thread
/// with none to count, its agent's own note it opened that you haven't
/// read (S333).
class ThreadReplies extends StatelessWidget {
  const ThreadReplies(
    this.replies, {
    super.key,
    required this.unread,
    required this.style,
  });

  /// It saying [replies], led by its dot while [unread], in [style]; none
  /// while it would say nothing, with no reply to count and none unread.
  static ThreadReplies? of(
    String replies, {
    required bool unread,
    required TextStyle style,
  }) => replies.isEmpty && !unread
      ? null
      : ThreadReplies(replies, unread: unread, style: style);

  final String replies;
  final bool unread;
  final TextStyle style;

  @override
  Widget build(BuildContext context) {
    final text = Text(replies, style: style);
    if (!unread) return text;
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        const UnreadDot(),
        if (replies.isNotEmpty) ...[const SizedBox(width: UnreadDot.gap), text],
      ],
    );
  }
}

/// Reads [note]'s replies while what calls it [shows] them whole and one
/// is a reply you haven't read, one that comes meanwhile too, as long as
/// the pane is seen, on show with you in front (design page 9, *At rest*,
/// How it behaves 2; L51; A450): their dot goes on every device. It hears
/// the pane come to be seen or stop being ([useSeen]) only while there's
/// something to read, so that a card with nothing to read, read before or
/// since, builds nothing as it turns (A280). Returns the replies it marks
/// as ones you hadn't read: each that was while it showed them whole,
/// until it no longer does. A review's card (review-threads/p1 A) reads
/// them only once it [seesAll], each you haven't read having shown in it
/// ([_useSeen]), so that each keeps its dot until you've seen it there.
Set<String> _useReplies(
  WidgetRef ref,
  PageId page,
  PageNote? note, {
  required bool shows,
  bool seesAll = true,
}) {
  // The one rule a chat's thread's card marks its replies by (A187).
  final marked = useUnreadMarks(
    shows: shows && note != null,
    unread: note?.unreadReplies ?? const [],
    sinceYours: note?.repliesSinceYours ?? const [],
  );
  final id = note?.id;
  final toRead = shows && seesAll && (note?.unread ?? false);
  final reads = useSeen(listens: toRead) && toRead;
  useEffect(() {
    if (reads && id != null) unawaited(_readIn(ref, page, id));
    return null;
  }, [page, id, reads]);
  return marked;
}

/// The replies you haven't read that a review's card has shown, [seen],
/// as each entry tells [onSeen] once it shows in every view that scrolls
/// it ([_SeenIn]; review-threads/p1 A).
({Set<String> seen, ValueChanged<String> onSeen}) _useSeen() {
  final seen = useState(const <String>{});
  return (
    seen: seen.value,
    onSeen: (reply) {
      if (!seen.value.contains(reply)) seen.value = {...seen.value, reply};
    },
  );
}

/// Deletes your note or write [note] on [page] as it waits for Send notes
/// (S81): one the server refuses, as one sent meanwhile, is reported.
Future<void> _deleteIn(WidgetRef ref, PageId page, String? note) async {
  if (note == null) return;
  await _reported(
    ref.read(backendProvider).deletePageNote(page, note),
    'while deleting a note',
  );
}

/// Resolves your note [note] on [page] as you (L117), the same resolve its
/// agent's `ruddr note resolve` makes, an act of yours ([resolvingNote];
/// A425): in the frame you ask, its card folds into Resolved, and the
/// margin or the sheet that showed it, by its [showing], goes back to the
/// page's threads. One the server refuses stands open again, and is
/// reported. Read through [container], as the card that asked folds away
/// meanwhile.
Future<void> _resolveIn(
  ProviderContainer container,
  PageId page,
  String note,
  PageShowing showing,
) {
  final going = container
      .read(actsProvider.notifier)
      .act(
        [resolvingNote(page, note, at: container.read(clockProvider).now())],
        () => container.read(backendProvider).resolvePageNote(page, note),
        what: note,
      );
  if (showing.shows == PageNoteShows(note)) {
    showing.focusOnPage(const PageList());
  }
  return _reported(going, 'while resolving a note');
}

/// Turns [page]'s notes the other way, as its switch does (S81): to at
/// once, what waits goes.
Future<void> _turnNotes(WidgetRef ref, AgentPage page) => _reported(
  ref
      .read(backendProvider)
      .setPageNotes(
        page.id,
        page.notes == PageNotes.together
            ? PageNotes.atOnce
            : PageNotes.together,
      ),
  "while turning a page's notes",
);

/// Ctrl+Enter's ask for Ask an agent on a review no chat holds, by its
/// page, where Send notes' place holds Ask an agent (S567): each ask one
/// more, which opens its sheet under that button, else under ⋯ where the
/// bar folded it ([_PageButtons]). The key and the button do one thing.
final askAgentKeyProvider = NotifierProvider.family<AskAgentKey, int, PageId>(
  AskAgentKey.new,
);

class AskAgentKey extends Notifier<int> {
  AskAgentKey(this.page);

  final PageId page;

  @override
  int build() => 0;

  /// Ctrl+Enter asked for Ask an agent's sheet.
  void ask() => state++;
}

/// Send notes on [page] (S81), as its button, its item and its key do
/// ([Keys.sendNotes]; A205).
Future<void> sendNotesOn(WidgetRef ref, PageId page) => _reported(
  ref.read(backendProvider).sendPageNotes(page),
  "while sending a page's notes",
);

/// Waits for [future], reporting what it throws, as [doing].
Future<void> _reported(Future<void> future, String doing) async {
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

/// The notes' switch in a page's bar, docked and given the window, and at
/// the head of its sheet's list on the phone (S81; decisions.md, *A page's
/// notes go together or at once*): an icon with its tip, as an item's
/// actions are (shell.md), which shows the page's way with your notes,
/// Together's layers or At once's bolt, the one crossing into the other as
/// it turns; a click turns it.
class _NotesSwitch extends ConsumerWidget {
  const _NotesSwitch({required this.page, this.sheet = false});

  final AgentPage page;

  /// Whether it ends the phone's sheet's title row, at the sheet's sizes: as
  /// tall as the row, its icon a sheet's (L128).
  final bool sheet;

  /// Its tips, Together's and At once's.
  static const together = 'Notes go together, until Send notes';
  static const atOnce = 'Notes go at once';

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final goesTogether = page.notes == PageNotes.together;
    return _BarButton(
      glyph: goesTogether ? Glyphs.together : Glyphs.faster,
      label: goesTogether ? together : atOnce,
      shows: false,
      on: false,
      toggled: goesTogether,
      ghost: true,
      height: sheet ? 40 : 28,
      glyphSize: sheet ? SheetSizes.glyph : 14,
      onPressed: () => unawaited(_turnNotes(ref, page)),
    );
  }
}

/// Send notes, with how many of your notes on [page] wait to be sent,
/// [count] (S81): on the accent's gold, as what waits to go (small/p1 A;
/// A205), its words while it [shows] them, as given the window and on the
/// phone, else its icon and count, with its tip, which names its key
/// ([Keys.sendNotes]). It opens in place as the first note waits, what's
/// beside it giving way, and folds away once they're sent or the notes go
/// at once (motion.md, *The rule*); [gap] stands between it and what it
/// follows, and goes with it.
class _SendNotes extends ConsumerWidget {
  const _SendNotes({
    required this.page,
    required this.count,
    required this.shows,
    this.gap = 0,
    this.after = 0,
    this.height = 28,
    this.asked,
  });

  final AgentPage? page;
  final int count;
  final bool shows;
  final double gap;

  /// What stands between it and what follows it, and goes with it, as the
  /// phone's bar has it before Threads (L608).
  final double after;

  /// How tall it is, as the phone's bar's buttons are.
  final double height;

  /// What opens Ask an agent's sheet when it changes, where it stands in
  /// Send notes' place: Ctrl+Enter's ask ([askAgentKeyProvider]).
  final Object? asked;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final page = this.page;
    return Fold(
      axis: Axis.horizontal,
      fades: true,
      child: switch (page) {
        null => null,
        // With no agent in a PR's review, its Send notes is Ask an agent
        // (github.md, *The row's hover holds Ask an agent*; S567): it gives
        // the review, your notes with it, to the chat you pick. An issue's
        // has Start in its head instead (A429).
        AgentPage(chat: null, kind: PageKind.review) => Padding(
          padding: EdgeInsetsDirectional.only(start: gap),
          child: AskAgentButton(
            page: page.id,
            project: page.project,
            number: pullNumberOf(
              ref.watch(
                reviewShownProvider(
                  page.id,
                ).select((review) => review.value?.url),
              ),
            ),
            openOn: asked,
            button: (toggle) => _BarButton(
              glyph: Glyphs.agent,
              label: AskAgentSheet.title,
              shows: shows,
              count: count == 0 ? null : count,
              on: false,
              onPressed: toggle,
            ),
          ),
        ),
        _ when page.notes != PageNotes.together || count == 0 => null,
        _ => Padding(
          padding: EdgeInsetsDirectional.only(start: gap, end: after),
          child: _BarButton(
            height: height,
            glyph: Glyphs.send,
            label: 'Send notes',
            shows: shows,
            count: count,
            on: false,
            gold: true,
            keys: Keys.sendNotes,
            onPressed: () => unawaited(sendNotesOn(ref, page.id)),
          ),
        ),
      },
    );
  }
}

/// Tells the server you read note [note]'s replies on [page]: a call it
/// doesn't take leaves the mark, and is reported.
Future<void> _readIn(WidgetRef ref, PageId page, String note) async {
  try {
    await ref.read(backendProvider).readPageNote(page, note);
  } catch (error, stack) {
    FlutterError.reportError(
      FlutterErrorDetails(
        exception: error,
        stack: stack,
        library: 'ruddr',
        context: ErrorDescription("while marking a note's replies read"),
      ),
    );
  }
}

/// What a thread or a question is on, at [state], as its row and its card
/// say it: `On “Mark all read” · Coming back`, or its state alone for an
/// element with no name, and its element alone with no state, as a
/// review's note's lines (A101).
String onLineOf(String? element, String state) => switch (element) {
  final element? when element.isNotEmpty && state.isEmpty => 'On “$element”',
  final element? when element.isNotEmpty => 'On “$element” · $state',
  _ => state,
};

/// A part's heading in the list (design page 9's `.dl-h`), with how many
/// it holds.
class _Section extends StatelessWidget {
  const _Section({required this.label, required this.count});

  final String label;
  final String count;

  @override
  Widget build(BuildContext context) {
    final palette = Palette.of(context);
    final style = TextStyle(
      fontSize: FontSizes.xs,
      height: 1.3,
      color: palette.ink3,
    );
    return Padding(
      padding: const EdgeInsets.fromLTRB(8, 12, 8, 4),
      child: Row(
        spacing: 6,
        children: [
          Text(
            label.toUpperCase(),
            style: style.copyWith(
              fontWeight: FontWeight.w600,
              letterSpacing: .08 * FontSizes.xs,
            ),
          ),
          Text(count, style: style),
        ],
      ),
    );
  }
}

/// A row of the list (design page 9's `.dl-r`): its icon, its words and
/// where it stands, a thread's led by a dot while a reply in it is one you
/// haven't read, and under them what it's on at which state. Its words are
/// the first line of [text], a note's or a question's, as its bubble reads
/// it (A69), after [lead].
class SheetRow extends HookWidget {
  const SheetRow({
    super.key,
    required this.glyph,
    required this.text,
    required this.stands,
    required this.on,
    required this.onTap,
    this.lead = '',
    this.unread = false,
    this.late = false,
    this.accent = false,
    this.faded = false,
  });

  final GlyphData glyph;
  final String text;
  final String lead;
  final String stands;
  final String on;
  final VoidCallback onTap;

  /// Whether a reply in its thread is one you haven't read.
  final bool unread;

  /// Whether your act on it is on its way past its wait, which it says as
  /// its card in the margin does (A425's answer 2).
  final bool late;

  /// Whether its icon is in the accent, as a question's.
  final bool accent;

  /// Whether it is done with, resolved or gone: its words muted.
  final bool faded;

  @override
  Widget build(BuildContext context) {
    final palette = Palette.of(context);
    final hovered = useState(false);
    final small = TextStyle(fontSize: FontSizes.xs, color: palette.ink3);
    return TouchTarget(
      child: MouseRegion(
        cursor: SystemMouseCursors.click,
        onEnter: (_) => hovered.value = true,
        onExit: (_) => hovered.value = false,
        child: Unselected(
          joins: true,
          child: GestureDetector(
            behavior: HitTestBehavior.opaque,
            onTap: onTap,
            child: StateFade(
              on: hovered.value,
              builder: (context, t, row) => Container(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 7),
                decoration: ControlDecoration(
                  color: palette.hover.withValues(alpha: palette.hover.a * t),
                ),
                child: row,
              ),
              child: DefaultTextStyle.merge(
                maxLines: 1,
                softWrap: false,
                overflow: TextOverflow.ellipsis,
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    SizedBox(
                      width: 16,
                      height: 18,
                      child: Center(
                        child: Glyph(
                          glyph,
                          size: 13,
                          color: accent ? palette.accent : palette.ink3,
                        ),
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        spacing: 1,
                        children: [
                          Row(
                            spacing: 10,
                            children: [
                              Expanded(
                                child: MessageLine(
                                  text,
                                  lead: lead,
                                  first: true,
                                  style: TextStyle(
                                    fontSize: FontSizes.s,
                                    height: 1.45,
                                    color: faded ? palette.ink3 : palette.ink,
                                  ),
                                ),
                              ),
                              ?ThreadReplies.of(
                                stands,
                                unread: unread,
                                style: small,
                              ),
                              if (late) Text('On its way', style: small),
                            ],
                          ),
                          Text(on, style: small),
                        ],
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

/// The first question [entry]'s version opened on [page], when the window
/// has it.
DecisionId? _firstOpened(WidgetRef ref, AgentPage? page, PageEntry entry) {
  if (page == null || entry.opened.isEmpty) return null;
  final code = entry.opened.first.toLowerCase();
  return ref
      .read(decisionsProvider)
      .value
      ?.where(
        (each) =>
            each.project == page.project &&
            each.topic == page.topic &&
            each.code.toLowerCase() == code,
      )
      .firstOrNull
      ?.id;
}
