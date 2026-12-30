part of 'page_pane.dart';

// The page's list of threads, as the margin and the phone's sheet show
// it, its rows and what each says of its note or question.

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

/// The chat whose agent's face leads [first], a thread's first words on a page
/// of chat [holder]'s: the one whose agent wrote its own note (S333); a
/// finding's reviewer, by its name in the holder's team (S131); else the
/// holder. Null for one the window doesn't list. It's told by its id alone,
/// so that none of these chats' news builds the thread (A547).
ChatId? noteChatOf(WidgetRef ref, ChatId? holder, PageEntry first) => ref.watch(
  chatsProvider.select((chats) {
    final all = chats.value ?? const <Chat>[];
    Chat? of(ChatId? id) => all.where((each) => each.id == id).firstOrNull;
    return switch (first) {
      PageEntry(kind: PageEntryKind.agentNote, :final byChat) => of(byChat)?.id,
      PageEntry(kind: PageEntryKind.finding, :final by?) => of(
        of(holder)?.members.where((each) => each.name == by).firstOrNull?.chat,
      )?.id,
      _ => of(holder)?.id,
    };
  }),
);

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
      element: note.quoted?.text ?? reviewLinesLabel(now ?? note.path),
      rest: changed ? changedSinceWords(note.address) : '',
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
/// sheet's room (design page 9, *Its threads*; A500): the margin's cards as
/// rows, under the margin's filter ([SheetThreadList]). Its questions stand
/// first, each with its code and its question, where it stands, and what
/// it's on at which state, a settled one with what settled it (L135); then
/// its threads in page order, each with its first line, where it stands and
/// what it's on, those whose element is gone last. Picking one shows it in
/// the sheet, a question whole (A78), and takes the page to it. With no
/// threads, it says how to pin one, or on an issue how to note its words
/// (A473). What you've begun on it stands among its threads, Begun, counted
/// nowhere (A704). A review's threads are its own list's ([ReviewList]).
class PageThreadList extends ConsumerWidget {
  const PageThreadList({super.key, required this.page, this.onBegun});

  final PageId page;

  /// Opens the box of a note you'd begun on it, as its row's click does.
  final ValueChanged<BegunNote>? onBegun;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final reading = ref.watch(pageReadingProvider(page));
    final notes = notesInPageOrder(
      ref.watch(pageViewProvider(page)).value?.notes ?? const [],
      reading,
    );
    final open = ref.watch(pageQuestionsProvider(page));
    // What you've begun on it, in page order too, before the threads done with.
    int placeOf(String key) => reading.notes[key] ?? _unplaced;
    final threads = withBegun(
      [
        for (final note in notes)
          (
            at: note.open && !reading.gone(note.id) ? placeOf(note.id) : null,
            row: (
              key: '$_noteKey${note.id}',
              open: note.open,
              begun: false,
              row: _NoteRow(page: page, note: note),
            ),
          ),
      ],
      [
        for (final each in ref.watch(begunNotesProvider(NotesOn.page(page))))
          (
            at: placeOf(each.key),
            row: (
              key: '$_noteKey${each.key}',
              open: true,
              begun: true,
              row: _BegunRow(note: each, onTap: () => onBegun?.call(each)),
            ),
          ),
      ],
    );
    final questions = questionsInPageOrder([
      ...open,
      ...ref.watch(pageSettledQuestionsProvider(page)),
    ], reading);
    final waits = threadsWaitOf(ref, page);
    final row = ref.watch(agentPageProvider(page));
    return SheetThreadList(
      page: row,
      toSend: ref.watch(pageNotesToSendProvider(page)),
      wait: waits.wait,
      chat: waits.chat,
      questions: [
        for (final question in questions)
          (
            key: '$_questionKey${question.id.value}',
            open: open.contains(question),
            begun: false,
            row: _QuestionRow(page: page, question: question),
          ),
      ],
      threads: threads,
      order: 'in page order',
      none: row?.kind == PageKind.issue ? noIssueThreads : noPageThreadsOnPhone,
    );
  }
}

/// Where what the page hasn't placed yet stands: after all it has.
const _unplaced = 0x7fffffff;

/// How a page takes a note with none there yet, as the phone's sheet says
/// it, a Markdown file drawn as its page too. On an iPhone, where a long
/// press selects words anywhere else, it says what selects them on a page,
/// to copy or to quote (A582).
String get noPageThreadsOnPhone => [
  'Long-press anything on the page to pin a note to it.',
  if (defaultTargetPlatform == TargetPlatform.iOS)
    'Double-tap a word to select it.',
].join(' ');

/// Your note's row in its page's list ([PageThreadList]).
class _NoteRow extends ConsumerWidget {
  const _NoteRow({required this.page, required this.note});

  final PageId page;
  final PageNote note;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final (:element, :rest) = noteOnOf(ref, page, note);
    return ThreadRow(
      order: ThreadOrder.wordsFirst,
      glyph: Glyphs.thread,
      text: note.lineText,
      end: ThreadEnd.of(threadSaysOf(ref, page, ReviewThread.ofNote(note))),
      on: onLineOf(element, rest),
      faded: !note.open || ref.watch(pageReadingProvider(page)).gone(note.id),
      onTap: () =>
          PageShowingScope.of(context, ref).showOnPage(PageNoteShows(note.id)),
    );
  }
}

/// What a note begun [on] a page, or an issue's words, is on, as the line over
/// another box and its row say it.
String begunWhereOnPage(Object on) => switch (PageNoteClick.ofKept(on)) {
  final on? => '“${noteTitleOf(on.text, on.path, on.words)}”',
  null => 'the page',
};

/// The row of a note you've begun, [note], in the phone's sheet's list
/// (A704): as a thread's, with the pen, its words and Begun.
class _BegunRow extends ConsumerWidget {
  const _BegunRow({required this.note, required this.onTap});

  final BegunNote note;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context, WidgetRef ref) => ThreadRow(
    order: ThreadOrder.wordsFirst,
    glyph: Glyphs.edit,
    text: begunLineOf(ref, note.box),
    end: const BegunEnd(),
    on: switch (PageNoteClick.ofKept(note.on)) {
      final on? => onLineOf(noteTitleOf(on.text, on.path, on.words), ''),
      null => '',
    },
    onTap: onTap,
  );
}

/// A question's row in its page's list ([PageThreadList]), which opens it
/// whole in the sheet, as Needs you opens it (A78).
class _QuestionRow extends ConsumerWidget {
  const _QuestionRow({required this.page, required this.question});

  final PageId page;
  final Decision question;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final (:text, :stands, :on, :yours) = questionSaysOf(ref, page, question);
    return ThreadRow(
      order: ThreadOrder.wordsFirst,
      glyph: Glyphs.decide,
      accent: yours,
      lead: '${question.codeLabel} · ',
      text: text,
      end: ThreadEnd.of((stands: stands, unread: false, late: false)),
      on: on,
      faded: !question.open,
      onTap: () => PageShowingScope.of(
        context,
        ref,
      ).showOnPage(PageQuestionShows(question.id)),
    );
  }
}

/// A page's [question] as its row and its card in the margin say it: its
/// question, where it stands, a settled one's by what settled it (L135),
/// what it's on at which state, then what it waits on, or its choice's
/// title, and whether it's [yours], waiting on you, its icon in the accent:
/// muted once it waits on its agent or on your Send, and once settled.
({String text, String stands, String on, bool yours}) questionSaysOf(
  WidgetRef ref,
  PageId page,
  Decision question,
) {
  final reading = ref.watch(pageReadingProvider(page));
  final (:stands, :after) = pageStandsOf(
    question,
    ref.watch(agentNameProvider(question.chat)),
    late: ref.watch(answerLateProvider(question.id)),
  );
  final listed = ref.watch(
    listedDecisionsProvider.select(
      (listed) => listed
          .where((each) => each.decision.id == question.id)
          .firstOrNull
          ?.question,
    ),
  );
  return (
    text: listed ?? questionTextOf(ref, question),
    stands: question.open ? stands : settledStandsOf(question),
    on: [
      onLineOf(
        reading.questionsOn[question.id],
        reading.nameOf(question.pageAt ?? ''),
      ),
      if (question.open) ?after else ?settledTitleOf(question),
    ].where((part) => part.isNotEmpty).join(' · '),
    yours: question.onYou,
  );
}

/// One of the phone's sheet's list's: what it's known by, whether it's
/// [open], whether it's a note you've [begun], which stands with those open
/// and is counted with none (A704), and its [row].
typedef SheetListed = ({String key, bool open, bool begun, Widget row});

/// The rows of a list's [threads], in their order, with those of the notes
/// you've [begun] among them (A704), each before the first further down than
/// where it is, [at]; and all before one that has no place there, done with.
List<SheetListed> withBegun(
  List<({int? at, SheetListed row})> threads,
  List<({int at, SheetListed row})> begun,
) {
  final left = [...begun]..sort((a, b) => a.at.compareTo(b.at));
  final rows = <SheetListed>[];
  void before(int? at) {
    while (left.isNotEmpty && (at == null || left.first.at < at)) {
      rows.add(left.removeAt(0).row);
    }
  }

  for (final (:at, :row) in threads) {
    before(at);
    rows.add(row);
  }
  before(null);
  return rows;
}

/// The list of threads in the phone's sheet, a page's and a file's alike
/// (design page 9, *Its threads*; A498, A500): Threads and how many wait
/// open, its [questions] with its [threads], as the margin's head counts
/// them; the margin's filter under it, Open, Resolved and All (patches/c6: a
/// filter, not a section), Open each time the sheet comes up; then what
/// that shows, its questions and its threads each under how many they are,
/// the threads' in their [order], or with none, how to start one, [none].
/// Its head and its filter stay as the rest scrolls, once it's taller than
/// the sheet, fading at its foot while more of it stands below, and it
/// hands the sheet a pull past its top (A96). Until its page's view comes,
/// [wait], the face of its agent, [chat]'s, stands in its rows' place
/// (loading.md, *No empty state before the view knows*).
class SheetThreadList extends HookWidget {
  const SheetThreadList({
    super.key,
    this.page,
    this.toSend = 0,
    this.wait,
    this.chat,
    this.questions = const [],
    required this.threads,
    required this.order,
    required this.none,
  });

  /// Its page, whose notes' switch stands in its head, with Send notes
  /// while [toSend] of them wait (S81); none for a file.
  final AgentPage? page;
  final int toSend;

  final ViewWait? wait;
  final ChatId? chat;

  final List<SheetListed> questions;
  final List<SheetListed> threads;

  /// The order its heading says its threads stand in, as `in page order`.
  final String order;
  final String none;

  @override
  Widget build(BuildContext context) {
    final own = useValueNotifier(ThreadsFilter.open);
    final filter = _InPageSheet.filterOf(context) ?? own;
    final chosen = useValueListenable(filter);
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _SheetTitleRow(
          page: page,
          count: wait != null
              ? null
              : [
                  ...questions,
                  ...threads,
                ].where((each) => each.open && !each.begun).length,
          toSend: toSend,
        ),
        ThreadsFilterTabs(
          chosen: chosen,
          onChosen: (to) => filter.value = to,
          side: onSheetSide,
        ),
        Flexible(
          child: WaitsFor(
            wait: wait,
            chat: chat,
            expand: false,
            builder: (_) => _SheetRows(
              filter: chosen,
              questions: questions,
              threads: threads,
              order: order,
              none: none,
            ),
          ),
        ),
      ],
    );
  }
}

/// What a [SheetThreadList] shows under its [filter], as every list's rows
/// move (motion.md, *Lists*): one that leaves it, resolved under Open, folds
/// away where it stood, its heading with its last question, one that comes
/// opens in, and one resolved under All glides to its place. As another
/// filter is chosen, its rows stand at once, as a margin's cards do.
class _SheetRows extends HookWidget {
  const _SheetRows({
    required this.filter,
    required this.questions,
    required this.threads,
    required this.order,
    required this.none,
  });

  final ThreadsFilter filter;
  final List<SheetListed> questions;
  final List<SheetListed> threads;
  final String order;
  final String none;

  @override
  Widget build(BuildContext context) {
    final own = useWheelGlideController();
    List<Widget> shownOf(List<SheetListed> listed) => [
      for (final each in listed)
        if (filter.shows(open: each.open))
          KeyedSubtree(key: ValueKey(each.key), child: each.row),
    ];
    final asked = shownOf(questions);
    final written = shownOf(threads);
    final count = threads
        .where((each) => filter.shows(open: each.open) && !each.begun)
        .length;
    return SheetFade(
      // Built as far as it shows, however many it holds, all of it in the
      // frame that asks: the sheet is as tall as its rows, so a layout after
      // that frame would lay the whole page out again.
      child: GlideScrollView.slivers(
        controller: _InPageSheet.scrollOf(context) ?? own,
        shrinkWrap: true,
        slivers: [
          GlideList(
            key: ValueKey(filter),
            fillsAtOnce: true,
            children: [
              if (asked.isNotEmpty)
                _Section(
                  key: const ValueKey('questions'),
                  label: 'Questions',
                  count: '${asked.length}',
                ),
              ...asked,
              _Section(
                key: const ValueKey('threads'),
                label: 'Threads',
                count: count == 0 ? '0' : '$count, $order',
              ),
              if (written.isEmpty)
                Padding(
                  key: const ValueKey('none'),
                  padding: const EdgeInsets.symmetric(
                    horizontal: onSheetSide,
                    vertical: 4,
                  ),
                  child: Text(
                    filter == ThreadsFilter.resolved ? noResolvedThreads : none,
                    style: TextStyle(
                      fontSize: FontSizes.xs,
                      height: 1.4,
                      color: Palette.of(context).ink3,
                    ),
                  ),
                ),
              ...written,
            ],
          ),
        ],
      ),
    );
  }
}

/// The keys of page [page]'s open threads ([ReviewThread.key]), in the
/// order its list has them, which ‹ and › on one in the sheet step through:
/// your notes in page order; a review's as its own list's Threads holds
/// them, those waiting on you, then those answered ([ThreadsPlaced]).
List<String> openThreadsOf(WidgetRef ref, PageId page) {
  if (ref.watch(agentPageProvider(page))?.review ?? false) {
    final standing = ref.watch(reviewScopedThreadsProvider(page)).standing;
    return [
      for (final group in [Standing.waiting, Standing.answered])
        for (final held in standing[group] ?? const <ReviewThreadHeld>[])
          held.thread.key,
    ];
  }
  final reading = ref.watch(pageReadingProvider(page));
  final notes = ref.watch(pageViewProvider(page)).value?.notes;
  return [
    for (final note in notesInPageOrder(notes ?? const [], reading))
      if (note.open) note.id,
  ];
}

/// What page [page]'s threads wait for before they can say how many there
/// are: its view, read with its notes ([pageViewProvider]), on its way or
/// failed; and its chat, whose agent's face stands in their place while
/// they wait (loading.md, *Whose face*).
({ViewWait? wait, ChatId? chat}) threadsWaitOf(WidgetRef ref, PageId page) {
  final holder = ref.watch(agentPageProvider(page).select((row) => row?.chat));
  return (
    wait: waitOf(
      ref.watch(pageViewProvider(page).select(readingOf)),
      reading: 'Reading the threads',
      failed: "Couldn't read the threads",
      again: () => readPageViewAgain(ref, page),
    ),
    chat: holder,
  );
}

/// A page's [question] as its row and card say it once it isn't listed
/// open: its `#` line, as the server or its view has it, else its topic and
/// code.
String questionTextOf(WidgetRef ref, Decision question) =>
    question.question.isNotEmpty
    ? question.question
    : ref.watch(decisionViewProvider(question.id)).value?.question ??
          topicCalled(ref.watch, question);

/// Where [note] stands, as a list's row and a folded card say it after its
/// first line, by its last word ([PageNote.lastWord]; A205's ruling):
/// as its card says it while it is words of yours that wait for Send notes on
/// [page], its row (S81; small/p1 A, n12), `Queued` until its agent is given
/// them (L96), else its replies, as any thread waiting on you says them
/// ([threadStandsLabel]).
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

/// Where a thread stands by its [last] word: yours while it waits to go on
/// [page] ([AgentPage.waitsToGo]), or went to its agent not yet given it; else
/// by [note]'s replies.
String _standsBy(PageEntry? last, PageNote note, AgentPage? page) =>
    threadStandsLabel(
      switch ((last, page)) {
        (final last?, final page?) when page.waitsToGo(last) =>
          page.unheldReview ? YourWords.waitsForAgent : YourWords.waits,
        (final last?, final page?) when page.queued(last) => YourWords.queued,
        _ => null,
      },
      replies: note.thread
          .where((entry) => entry.kind == PageEntryKind.reply)
          .length,
    );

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

/// Send notes, while some of your notes on review [page] wait to go, and
/// the notes' switch, first in its list's Threads on the phone (A500), as a
/// page's sheet has them in its head ([_SheetTitleRow]). A PR's review no
/// agent holds, [ofPull], has Ask an agent over the list's foot in Send
/// notes' place ([PhoneReviewFoot]).
class ReviewNotesHead extends ConsumerWidget {
  const ReviewNotesHead({super.key, required this.page, required this.ofPull});

  final AgentPage page;
  final bool ofPull;

  @override
  Widget build(BuildContext context, WidgetRef ref) => Row(
    mainAxisAlignment: MainAxisAlignment.end,
    children: [
      if (page.chat != null || !ofPull)
        _SendNotes(
          page: page,
          count: ref.watch(pageNotesToSendProvider(page.id)),
          shows: true,
          height: TextSize.box(context, 28, height: 1),
        ),
      _NotesSwitch(page: page, sheet: true),
    ],
  );
}

/// Where a thread stands, as every place that lists it or folds it says it:
/// its words, whether a reply in it is one you haven't read, and whether
/// your act on it is on its way past its wait (A425's answer 2).
typedef ThreadSays = ({String stands, bool unread, bool late});

/// Where [thread] on page [page] stands: your note there, or a review's
/// thread, GitHub's by its last word, [of] telling your comments
/// ([reviewThreadStandsOf]).
ThreadSays threadSaysOf(
  WidgetRef ref,
  PageId page,
  ReviewThread thread, {
  ReviewGitHub? of,
}) => (
  stands: reviewThreadStandsOf(thread, of, ref.watch(agentPageProvider(page))),
  unread: thread.note?.unread ?? false,
  late: switch (thread.github?.id ?? thread.note?.id) {
    final id? => ref.watch(pageThreadLateProvider((page, id))),
    null => false,
  },
);

/// Where a thread stands, at the end of its line ([ThreadSays]): its
/// replies ([ThreadReplies]), then On its way.
class ThreadEnd extends StatelessWidget {
  const ThreadEnd(this.says, {super.key});

  final ThreadSays says;

  /// It saying [says]; none for nothing to say.
  static ThreadEnd? of(ThreadSays says) =>
      says.stands.isEmpty && !says.unread && !says.late
      ? null
      : ThreadEnd(says);

  /// It at the end of a thread's folded line in a review's code, [open] or
  /// resolved: On its way in the place of the rest while your act on it is,
  /// and Resolved once it is (review-threads/p1 A), or what else [resolved]
  /// says.
  static ThreadEnd? folded(
    ThreadSays says, {
    required bool open,
    String resolved = resolvedLabel,
  }) => of((
    stands: says.late
        ? ''
        : open
        ? says.stands
        : resolved,
    unread: says.unread && !says.late,
    late: says.late,
  ));

  /// What it says of an act of yours past its wait.
  static const lateLabel = 'On its way';

  @override
  Widget build(BuildContext context) {
    final style = TextStyle(
      fontSize: FontSizes.xs,
      color: Palette.of(context).ink3,
    );
    return Row(
      mainAxisSize: MainAxisSize.min,
      spacing: 10,
      children: [
        ?ThreadReplies.of(says.stands, unread: says.unread, style: style),
        if (says.late) Text(lateLabel, style: style),
      ],
    );
  }
}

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
  useOpenThread(
    ref,
    id != null && shows ? pageNoteNamed(page.value, id) : null,
    shown: OnShow.shownIn(useContext()),
    drawn: seesAll,
    holds: () => true,
  );
  final toRead = shows && seesAll && (note?.unread ?? false);
  final reads = useSeen(listens: toRead) && toRead;
  // Up to the latest it has, and again as another comes: one on its way as
  // this goes stays unread (S830).
  final upTo = note == null
      ? 0
      : lastNumberOf([note.id, for (final entry in note.thread) entry.id]);
  useEffect(() {
    if (reads && id != null) unawaited(_readIn(ref, page, id, upTo: upTo));
    return null;
  }, [page, id, reads, upTo]);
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

/// Resolves your note [note] on [page] as you (L117), the same resolve its
/// agent's `ruddr note resolve` makes, an act of yours ([resolvingNote];
/// A425): in the frame you ask, its card folds into Resolved, and the
/// margin or the sheet that showed it, by its [showing], goes back to the
/// page's threads. One the server refuses stands open again, and is
/// reported; one whose answer is lost goes again under its send's id (A509),
/// saying On its way past its wait. Read through [container], as the card
/// that asked folds away meanwhile.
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
        () => container
            .read(keptSendsProvider)
            .send(ToPageNote(page, note, PageWords.resolve)),
        what: note,
      );
  if (showing.shows == PageNoteShows(note)) {
    showing.focusOnPage(const PageList());
  }
  return quietly(going, 'while resolving a note');
}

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
      onPressed: () => ref
          .read(pageActionsProvider)
          .turnNotes(page.id, turnedNotes(page.notes)),
    );
  }
}

/// Send notes, with how many of your notes on [page] wait to be sent,
/// [count] (S81): on the accent's gold, as what waits to go (small/p1 A;
/// A205), its words while it [shows] them, as given the window and on the
/// phone, else its icon and count. A rest on it lists what it sends, and names
/// its key ([ToSendRest]). It opens in place as the first note waits, what's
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
          child: ToSendRest(
            page: page,
            label: AskAgentSheet.title,
            anchor: (rest) => AskAgentButton(
              page: page.id,
              project: page.project,
              number: ref.watch(reviewPullNumberProvider(page.id)),
              openOn: asked,
              onOpen: rest.onCovered,
              button: (toggle) => _BarButton(
                glyph: Glyphs.agent,
                label: AskAgentSheet.title,
                shows: shows,
                count: count == 0 ? null : count,
                on: false,
                tipped: count == 0,
                onLongPress: rest.onLongPress,
                onPressed: toggle,
              ),
            ),
          ),
        ),
        _ when page.notes != PageNotes.together || count == 0 => null,
        _ => Padding(
          padding: EdgeInsetsDirectional.only(start: gap, end: after),
          child: ToSendRest(
            page: page,
            label: sendNotesLabel,
            keys: Keys.sendNotes,
            anchor: (rest) => _BarButton(
              height: height,
              glyph: Glyphs.send,
              label: sendNotesLabel,
              shows: shows,
              count: count,
              on: false,
              gold: true,
              tipped: false,
              onLongPress: rest.onLongPress,
              onPressed: () => ref.read(pageActionsProvider).sendNotes(page.id),
            ),
          ),
        ),
      },
    );
  }
}

/// Tells the server you read note [note]'s replies on [page], up to [upTo],
/// the number of the latest drawn: a call it doesn't take leaves the mark,
/// and is reported.
Future<void> _readIn(
  WidgetRef ref,
  PageId page,
  String note, {
  required int upTo,
}) async {
  try {
    await ref.read(backendProvider).readPageNote(page, note, upTo: upTo);
  } catch (error, stack) {
    reportError(error, stack, "while marking a note's replies read");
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
  const _Section({super.key, required this.label, required this.count});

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
