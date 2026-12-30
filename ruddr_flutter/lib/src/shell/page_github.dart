part of 'page_pane.dart';

// A PR's review's threads with GitHub (A197; S258; review.md, *A GitHub
// thread*): GitHub's threads on its lines, GitHub on their head and on each
// comment that's on GitHub, what you and the agent say in one standing
// under its comments, here only; and the drafts for GitHub that Draft
// comment asks for, in GitHub's threads and on your notes' lines, each
// yours to edit or discard until Post review sends it. A GitHub thread's
// box writes to either, by its switch (gh-reply/p1 A; page 88): Note to
// the agent, Comment your reply on GitHub, which stands Pending under the
// comment it answers.

/// Where the boxes of PR review [page]'s GitHub threads write (S492;
/// gh-reply/p1 A; page 88, rule 4), one choice for each of them: the
/// review's as the server tells it, a card's hold on what comes not
/// holding it ([reviewSentProvider]), Note until it does. Your click turns
/// it at once ([ReviewBoxChoice.choose]); a choice the server tells after,
/// as another device's, takes its place. While a click of yours is on its
/// way, what the server tells waits: the server telling an earlier click
/// of yours never undoes a later one. Once the last is answered, the switch
/// takes the server's choice as it last told it, if it told one meanwhile,
/// as another device's chosen after your click.
final reviewBoxProvider = NotifierProvider.autoDispose
    .family<ReviewBoxChoice, ReviewBox, PageId>(ReviewBoxChoice.new);

class ReviewBoxChoice extends Notifier<ReviewBox> {
  ReviewBoxChoice(this.page);

  final PageId page;

  /// Your clicks so far, and how many of them the server hasn't answered.
  var _chosen = 0;
  var _pending = 0;

  /// Whether the server told a choice while a click of yours was on its
  /// way, or refused your last click: the switch takes its choice once
  /// none is.
  var _toldMeanwhile = false;

  @override
  ReviewBox build() {
    ref.listen(
      reviewSentProvider(page).select((sent) => sent.value?.state.box),
      (_, box) {
        if (box == null) return;
        if (_pending > 0) {
          _toldMeanwhile = true;
        } else {
          state = box;
        }
      },
    );
    return _told;
  }

  /// The review's choice as the server last told it.
  ReviewBox get _told =>
      ref.read(reviewSentProvider(page)).value?.state.box ?? ReviewBox.note;

  /// Turns it to [box] at once, and keeps that as the review's choice on
  /// the server ([Backend.setReviewBox]). One the server refuses turns it
  /// back to the review's once none of yours is on its way, and is
  /// reported, unless you clicked again since.
  Future<void> choose(ReviewBox box) async {
    if (box == state) return;
    state = box;
    final click = ++_chosen;
    _pending++;
    try {
      await ref.read(backendProvider).setReviewBox(page, box);
    } catch (error, stack) {
      if (click == _chosen) _toldMeanwhile = true;
      FlutterError.reportError(
        FlutterErrorDetails(
          exception: error,
          stack: stack,
          library: 'ruddr',
          context: ErrorDescription(
            "while choosing where a review's box writes",
          ),
        ),
      );
    } finally {
      if (--_pending == 0 && _toldMeanwhile) {
        _toldMeanwhile = false;
        if (ref.mounted) state = _told;
      }
    }
  }
}

/// What a thread's box is asked from elsewhere in its card, by the key its
/// words are kept by ([replyDraft]): to take you in, as Ask about it asks,
/// each ask anew ([MessageBox.typeIn]).
final threadBoxesProvider = NotifierProvider<ThreadBoxes, Map<Object, KeysAsk>>(
  ThreadBoxes.new,
);

class ThreadBoxes extends Notifier<Map<Object, KeysAsk>> {
  @override
  Map<Object, KeysAsk> build() => const {};

  /// Ask about it (review.md, *A GitHub thread*): quotes [words], [who]'s
  /// comment on GitHub, into the box known by [key], after what it holds,
  /// and takes you into it.
  void quote(Object key, String who, String words) {
    final had = (ref.read(composerDraftsProvider)[key] ?? '').trimRight();
    final quoted = quotedOf(who, words);
    ref
        .read(composerDraftsProvider.notifier)
        .write(key, had.isEmpty ? quoted : '$had\n\n$quoted');
    state = {...state, key: KeysAsk()};
  }
}

/// [words], [who]'s, quoted as Markdown, with whose they are, and a line
/// after it to write under it.
String quotedOf(String who, String words) =>
    '${['> @$who:', for (final line in words.trim().split('\n')) '> $line'.trimRight()].join('\n')}\n\n';

/// The key the box of [thread]'s card keeps its words by, on [page]: its
/// key's ([ReviewThread.key]), GitHub's thread's even before your note in
/// it begins, so that what you wrote stays as it does.
KeptBox threadBoxOf(PageId page, ReviewThread thread) =>
    replyDraft(page, thread.key);

/// The key the box of your note [note]'s card keeps its words by, on
/// [page]: its thread's ([threadBoxOf]), GitHub's when it's in one of
/// GitHub's threads, whether or not the review has read that thread yet,
/// so that what you write in it stays as GitHub's part of the review comes
/// or goes.
KeptBox noteBoxOf(PageId page, PageNote note) =>
    threadBoxOf(page, ReviewThread.ofNote(note));

/// Brings into [note]'s thread's box, on [page], what you'd begun there while
/// it went by GitHub's thread that its comment made, as a single comment's did
/// before A724: what's kept under that name, on this device and the server, is
/// the box's own. The first of your devices to show it moves it, and the
/// others are told ([DraftSync.moves]).
void _useBoxAsNamed(WidgetRef ref, PageId page, PageNote? note) {
  final made = note == null || note.first.github != null
      ? null
      : gitHubThreadOf(note);
  final before = made == null ? null : replyDraft(page, gitHubThreadKey(made));
  final writes = ref.watch(
    composerDraftsProvider.select(
      (all) => before != null && (all[before] ?? '').isNotEmpty,
    ),
  );
  // A picture alone, which no words of the box place, is begun too.
  final shows = ref.watch(
    composerImagesProvider.select(
      (all) => before != null && (all[before]?.any((it) => it.loose) ?? false),
    ),
  );
  final begun = writes || shows;
  final context = useContext();
  useEffect(() {
    if (!begun) return null;
    // After the frame, as no box changes while what shows it is built.
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!context.mounted) return;
      ref.read(draftSyncProvider).moves(before, noteBoxOf(page, note!));
    });
    return null;
  }, [begun, before]);
}

/// What [thread]'s lines are called on its head and its folded line
/// (round 4's `.th-h`): `Lines 193–198`, or `Line 12`, where GitHub places
/// them now, else as written, outdated, or The file.
String gitHubLinesLabel(ReviewThread thread) {
  final github = thread.github;
  final lines = switch (github) {
    final github? when !github.outdated && github.line != null => (
      first: github.startLine ?? github.line!,
      last: github.line!,
    ),
    _ => switch (reviewThreadWrittenOf(thread)) {
      (:final first, :final last, file: _, side: _) => (
        first: first,
        last: last,
      ),
      null => null,
    },
  };
  final named = switch (lines) {
    null => 'The file',
    (:final first, :final last) when first == last => 'Line $first',
    (:final first, :final last) => 'Lines $first–$last',
  };
  return github?.outdated ?? false ? '$named · outdated' : named;
}

/// What [thread], one of GitHub's, is called for a screen reader.
String gitHubThreadLabelOf(ReviewThread thread) =>
    "GitHub's thread on ${gitHubLinesLabel(thread)} of "
    '${thread.github?.path.split('/').last ?? 'its file'}';

/// The draft for GitHub standing in [note]'s thread (S258), the latest
/// after its last discard or post ([reviewDraftsOf]); none for none.
PageEntry? _draftIn(PageNote? note) =>
    note == null ? null : reviewDraftsOf(note.thread)[note.id];

/// GitHub's thread [thread] folded to one line inline, under its lines or
/// in its file's pile (round 4's `.th-fold.gh`; A197): GitHub's mark, a
/// check once resolved; the faces of its people on GitHub, then its
/// agent's once it answered here; its lines; its first comment, its
/// author's before it, muted; and Draft while a draft for GitHub stands in
/// it, else where your words in it stand ([standsOf]), a dot before them
/// while a reply is one you haven't read. Its card's ground and line,
/// folded, as a note's ([NoteFold]). A click opens it, [onOpen].
/// folded, as a note's ([NoteFold]). A click opens it, [onOpen].
class GitHubThreadFold extends ConsumerWidget {
  const GitHubThreadFold({
    super.key,
    required this.page,
    required this.thread,
    required this.onOpen,
  });

  final PageId page;
  final ReviewThread thread;
  final VoidCallback onOpen;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final palette = Palette.of(context);
    final github = thread.github!;
    final note = thread.note;
    final row = ref.watch(agentPageProvider(page));
    final open = reviewThreadOpen(thread);
    // Whether the window has its chat, whose face reads the rest.
    final listed = ref.watch(drawnOf(row?.chat, (_) => true)) ?? false;
    final people = <String, ReviewGitHubComment>{
      for (final comment in github.comments) comment.who.toLowerCase(): comment,
    }.values.take(3);
    final answered =
        note?.thread.any((entry) => entry.kind == PageEntryKind.reply) ?? false;
    final first = github.comments.firstOrNull;
    // Where it stands by its last word, GitHub's comments and its note's
    // entries together, the review telling your comments (A205's ruling).
    final of = ref.watch(reviewShownProvider(page)).value?.github;
    final says = threadSaysOf(ref, page, thread, of: of);
    return Semantics(
      container: true,
      button: true,
      label: gitHubThreadLabelOf(thread),
      onTap: onOpen,
      child: MouseRegion(
        cursor: SystemMouseCursors.click,
        child: GestureDetector(
          behavior: HitTestBehavior.opaque,
          onTap: onOpen,
          child: Padding(
            padding: const EdgeInsets.symmetric(
              vertical: (threadFoldHeight - NoteFold.height) / 2,
            ),
            child: Container(
              height: NoteFold.height,
              padding: const EdgeInsets.symmetric(horizontal: 10),
              decoration: BoxDecoration(
                color: palette.page,
                borderRadius: BorderRadius.circular(
                  Radii.control(NoteFold.height),
                ),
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
                      open ? Glyphs.pullRequest : Glyphs.check,
                      size: 14,
                      color: palette.ink3,
                    ),
                    Row(
                      mainAxisSize: MainAxisSize.min,
                      spacing: 2,
                      children: [
                        for (final comment in people)
                          GitHubFace(
                            login: comment.who,
                            url: comment.avatarUrl,
                            size: 16,
                          ),
                        if (answered && listed) NoteFace(chat: row?.chat),
                      ],
                    ),
                    Text(
                      gitHubLinesLabel(thread),
                      style: TextStyle(
                        fontWeight: FontWeight.w600,
                        color: open ? palette.ink : palette.ink3,
                      ),
                    ),
                    Expanded(
                      child: switch (first) {
                        final first? => Text.rich(
                          TextSpan(
                            children: [
                              TextSpan(text: '${first.who}: '),
                              ...messageLineSpans(
                                first.body,
                                palette: palette,
                                fontSize: FontSizes.s,
                              ),
                            ],
                          ),
                          style: TextStyle(color: palette.ink3),
                        ),
                        null => const SizedBox.shrink(),
                      },
                    ),
                    if (reviewThreadDrafted(thread, of))
                      const DraftChip()
                    else
                      ?ThreadEnd.folded(says, open: open),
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

/// GitHub's thread [thread] whole (round 4's `.th-card` with `.th-h`;
/// A197), inline under its lines, in its file's pile or alone in the
/// code's place, the one card a note's is ([MarginThreadCard],
/// [ThreadCardBody]): its head, GitHub's mark, its lines and GitHub's tag,
/// with Resolve while it's open, which resolves it here alone, a click on
/// it taking [onHead] when given ([_GitHubHead]); its lines as they were,
/// once outdated or alone ([_quoteOf]); its comments on GitHub
/// ([_gitHubCommentsOf]); your reply in your review, the draft for GitHub
/// standing in it, under them, Pending ([PendingReply]; gh-reply/p1 A);
/// what you and the agent said in it, here only, under that
/// ([_hereOnlyOf]); and its box, with its switch, Draft comment and where
/// its words go under it ([_NoteField]).
/// Showing, its agent's replies are read, as long as the pane is on show
/// ([OnShow]), once each you haven't read has shown in it
/// ([NoteCard.readsWhenSeen]).
/// Not resolved, it stands open (review-threads/p1 A), as your note's does
/// ([NoteCard]): its lines as they were, its first comment, then its
/// newest reply and what came after it, those between folded under N more,
/// whose click is [onMore], and its box. [focused] while you're in it, a click on it,
/// [onOpen], putting you in it; [raised] as it stands, its shadow risen
/// ([MarginThreadCard]).
class GitHubThreadCard extends HookConsumerWidget {
  const GitHubThreadCard({
    super.key,
    required this.page,
    required this.thread,
    this.look = ThreadCardLook.whole,
    this.focused = true,
    this.raised = false,
    this.boxed = true,
    this.onOpen,
    this.onHead,
    this.onMore,
  });

  final PageId page;
  final ReviewThread thread;

  /// Whether it stands in a card's box, or whole on the phone's sheet
  /// itself ([SheetThread]), where its agent's replies are read as it
  /// shows, as a note's are there.
  final bool boxed;

  /// Open or whole.
  final ThreadCardLook look;

  final bool focused;
  final bool raised;
  final VoidCallback? onOpen;
  final VoidCallback? onHead;
  final VoidCallback? onMore;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final note = thread.note;
    _useBoxAsNamed(ref, page, note);
    final quote = _quoteOf(ref, page, thread);
    final draft = _draftIn(note);
    final editing = useNoteDraftEdit(
      ref,
      page,
      note,
      into: threadBoxOf(page, thread),
    );
    final whole = look != ThreadCardLook.open;
    final (drawn: comments, :posted) = _gitHubsOf(ref, page, thread);
    final (:seen, :onSeen) = _useSeen();
    final unread = _useReplies(
      ref,
      page,
      note,
      shows: true,
      seesAll:
          !boxed || note == null || note.unreadReplies.every(seen.contains),
    );
    final ask = note == null ? null : footAskOf(ref, noteThread(page, note.id));
    return _withSuggested(
      ref,
      page,
      thread,
      MarginThreadCard(
        label: gitHubThreadLabelOf(thread),
        // In GitHub's blue, as a comment's lines are (review-r6/p3 A).
        edge: Palette.of(context).github,
        look: look,
        focused: focused,
        raised: raised,
        boxed: boxed,
        onOpen: onOpen ?? () {},
        line: const SizedBox.shrink(),
        body: ThreadCardBody(
          padding: boxed
              ? ThreadCardBody.notePadding
              : ThreadCardBody.sheetPadding,
          // A chip of a chat's answers brings its newest reply into sight
          // (A236).
          toFoot: ask?.toFoot,
          onToFoot: ask?.onToFoot,
          head: _GitHubHead(
            page: page,
            thread: thread,
            box: editing ?? threadBoxOf(page, thread),
          ),
          onHead: onHead,
          whole: whole,
          onMore: onMore,
          // Open, it stands under a review's lines alone (review-threads/p1 A).
          openRoom: 1,
          news: note == null ? const {} : _newsIn(note, draft: draft),
          before: [?quote],
          entries: [
            ...comments,
            if (draft case final draft?)
              _SeenIn(
                key: const ValueKey('draft'),
                reply: draft.id,
                unread: unread,
                onSeen: onSeen,
                child: PendingReply(page: page, note: note!, draft: draft),
              ),
            ..._hereOnlyOf(
              context,
              ref,
              page,
              thread,
              unread: unread,
              onSeen: onSeen,
            ),
          ],
          // Its newest reply: its agent's here, else GitHub's last comment,
          // your reply in your review standing after it.
          newest: switch (note == null ? null : _newestReplyIn(note)) {
            final here? => comments.length + (draft == null ? 0 : 1) + here,
            null => comments.length - 1,
          },
          // Your reply in your review stays in sight under GitHub's comments,
          // and as the comment it is once posted, where it stood.
          stays: {?posted, if (draft != null) comments.length},
          // A comment of yours that came from here is no news as GitHub's.
          calls: {
            for (final comment in thread.github!.comments)
              if (!_postsIn(note).containsKey(comment.id))
                ('github', comment.id),
            if (note != null) ..._callsIn(note),
          },
          sends: sendsFrom(ref, threadBoxOf(page, thread)),
          box: editing != null
              ? const _BoxAway()
              : _NoteField(
                  page: page,
                  box: threadBoxOf(page, thread),
                  note: note?.id,
                  github: thread.github!.id,
                  open: reviewThreadOpen(thread),
                  drafts: true,
                  draft: _draftIn(note)?.id,
                ),
        ),
      ),
    );
  }
}

/// GitHub's thread's head in its card (round 4's `.th-h`): GitHub's mark,
/// its lines and GitHub's tag, with Resolve while it's open, which resolves
/// it here and leaves GitHub's thread as it is ([Backend.resolveHere]),
/// taking its own click, shown only rested on, clicked or tapped, as a
/// note's Resolve ([ResolveButton]). Short of room beside its actions, as
/// in the side panel, GitHub's tag gives way first, its mark saying it
/// already, then On its way, which its mark's tip says instead; its lines
/// stay whole, and where they can't beside Note and Comment, those take a
/// row of their own ([ChoiceHead]; L551).
class _GitHubHead extends ConsumerWidget {
  const _GitHubHead({
    required this.page,
    required this.thread,
    required this.box,
  });

  final PageId page;
  final ReviewThread thread;

  /// The box its Preview shows the words of: its thread's, or its draft's
  /// while you edit that.
  final KeptBox box;

  /// Its mark's size, and the room between its words.
  static const _mark = 14.0;
  static const _gap = 8.0;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final palette = Palette.of(context);
    final late = ref.watch(pageThreadLateProvider((page, thread.github!.id)));
    final mark = Glyph(Glyphs.pullRequest, size: _mark, color: palette.ink3);
    final label = gitHubLinesLabel(thread);
    final labelled = TextStyle(
      fontSize: FontSizes.s,
      fontWeight: FontWeight.w600,
      color: palette.ink,
    );
    final lines = Text(
      label,
      maxLines: 1,
      softWrap: false,
      overflow: TextOverflow.ellipsis,
      style: labelled,
    );
    final onItsWay = Text(
      ThreadEnd.lateLabel,
      style: TextStyle(fontSize: FontSizes.xs, color: palette.ink3),
    );
    Widget row(List<Widget> children) =>
        Row(mainAxisSize: MainAxisSize.min, spacing: _gap, children: children);
    final least = row([
      if (late)
        Tip(tip: ThreadEnd.lateLabel, onPhoneTap: true, child: mark)
      else
        mark,
      Flexible(child: lines),
    ]);
    return CardHead.choosing(
      titleWhole: _mark + _gap + lineWidthOf(context, label, style: labelled),
      title: WholeOrElse(
        between: false,
        whole: row([mark, lines, const GitHubTag(), if (late) onItsWay]),
        instead: late
            ? WholeOrElse(
                between: false,
                whole: row([mark, lines, onItsWay]),
                instead: least,
              )
            : least,
      ),
      // Its box's Preview, and Note and Comment, which say where its words
      // go (gh-reply/p1 A; review-r6/p3 A).
      actions: [PreviewToggle(box: box)],
      choice: BoxSwitch.choiceIn(context, page),
      last: reviewThreadOpen(thread)
          ? ResolveButton(
              onResolve: () => unawaited(
                _resolveHereIn(
                  ProviderScope.containerOf(context, listen: false),
                  page,
                  thread,
                ),
              ),
            )
          : null,
    );
  }
}

/// GitHub, on a GitHub thread's head (round 4's `.gh-tag`).
class GitHubTag extends StatelessWidget {
  const GitHubTag({super.key});

  @override
  Widget build(BuildContext context) {
    final palette = Palette.of(context);
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
      decoration: ControlDecoration(color: palette.hoverRaised),
      child: Text(
        'GitHub',
        style: TextStyle(
          fontSize: 10.5,
          fontWeight: FontWeight.w500,
          height: 1.2,
          color: palette.ink2,
        ),
      ),
    );
  }
}

/// On GitHub, after a comment's author and when (round 4's `.gh-on`): a click
/// on it opens the comment there, at [url]; or, for one of yours that's
/// [gone], deleted on GitHub, where nothing is left to open (A724).
class OnGitHubMark extends ConsumerWidget {
  const OnGitHubMark({super.key, this.url, this.gone = false});

  final String? url;
  final bool gone;

  /// What it says, and where its click goes, for screen readers.
  static const label = 'on GitHub';
  static const goneLabel = 'deleted on GitHub';
  static const opens = 'Open on GitHub';

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final palette = Palette.of(context);
    final url = this.url;
    final mark = Row(
      mainAxisSize: MainAxisSize.min,
      spacing: 3,
      children: [
        Glyph(Glyphs.pullRequest, size: 11, color: palette.ink3),
        Text(
          gone ? goneLabel : label,
          style: TextStyle(fontSize: 11, color: palette.ink3),
        ),
      ],
    );
    if (gone || url == null) return mark;
    return OwnClick(
      child: HeadLink(
        label: opens,
        onPressed: () => unawaited(
          ref.read(launchLinkProvider)(
            Uri.parse(url),
            mode: LaunchMode.externalApplication,
          ),
        ),
        child: mark,
      ),
    );
  }
}

/// A comment of yours that Post review sent from its note's thread (S258), as
/// [posted] tells of it, on [page], where its draft stood from the press on
/// (A724): its [words], drawn as GitHub's own comments are ([ThreadNote]), by
/// You, with your face on GitHub, when, and on GitHub; dimmed while it's on
/// its way, as your words are; and, once you deleted it there, saying so, its
/// words staying. Rested on, Ask about it quotes it into the card's [box].
class PostedComment extends HookConsumerWidget {
  const PostedComment({
    super.key,
    required this.page,
    required this.posted,
    required this.words,
    required this.url,
    required this.box,
  });

  final PageId page;
  final PageEntry posted;
  final String words;

  /// Where it opens on GitHub; none before GitHub's comment is known.
  final String? url;
  final KeptBox box;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final chat = ref.watch(agentPageProvider(page).select((row) => row?.chat));
    final (:login, :face) = ref.watch(
      reviewShownProvider(page).select((review) {
        final github = review.value?.github;
        return (login: github?.login, face: github?.yourFace);
      }),
    );
    final now = useTime(
      ref.watch(clockProvider),
      (now) => stampLabelChanges(posted.at, now),
    );
    final going = noteOnItsWay(posted);
    return PendingDim(
      on: going,
      child: ThreadNote(
        chat: chat,
        bubble: Bubble([
          AgentMessage(id: 'posted:${posted.sent}', at: posted.at, text: words),
        ]),
        face: null,
        avatar: switch (login) {
          final login? => GitHubFace(login: login, url: face, size: 16),
          null => const YouDisc(),
        },
        name: 'You',
        mark: going
            ? null
            : OnGitHubMark(url: url, gone: posted.goneAt != null),
        now: now,
        actions: [
          MessageAction(
            glyph: Glyphs.quote,
            label: 'Ask about it',
            onPressed: () => ref
                .read(threadBoxesProvider.notifier)
                .quote(box, login ?? 'you', words),
          ),
        ],
      ),
    );
  }
}

/// Your comments that Post review sent from [note]'s thread, by what each is
/// on GitHub ([PageEntry.github]).
Map<int, PageEntry> _postsIn(PageNote? note) => {
  for (final entry in note?.thread ?? const <PageEntry>[])
    if (entry.kind == PageEntryKind.posted) ?entry.github: entry,
};

/// [posted], your comment that Post review sent from [note]'s thread, on
/// [page], as its card draws it, Ask about it quoting into the card's [box].
Widget _postedOf(
  PageId page,
  PageNote note,
  PageEntry posted, {
  required KeptBox box,
}) => KeyedSubtree(
  key: _entryKeyOf(posted),
  child: PostedComment(
    page: page,
    posted: posted,
    words: postedWordsOf(posted, note.thread) ?? '',
    url: _postedLinkOf(note, posted),
    box: box,
  ),
);

/// What GitHub's [thread] holds in its card, over what's here only: its
/// comments ([_gitHubCommentsOf]), and each of yours that Post review sent
/// there which GitHub's part of the review doesn't hold ([PostedComment];
/// A724), one deleted there where it stood, and one on its way or not read
/// yet last, as GitHub will have it. With where the last of yours that went
/// from here stands among them; null for none.
({List<Widget> drawn, int? posted}) _gitHubsOf(
  WidgetRef ref,
  PageId page,
  ReviewThread thread,
) {
  final note = thread.note;
  final comments = thread.github!.comments;
  final widgets = _gitHubCommentsOf(ref, page, thread);
  final posts = _postsIn(note);
  final held = {for (final comment in comments) comment.id};
  final apart = [
    for (final entry in note?.thread ?? const <PageEntry>[])
      if (entry.kind == PageEntryKind.posted && !held.contains(entry.github))
        entry,
  ];
  Widget drawnOf(PageEntry entry) =>
      _postedOf(page, note!, entry, box: threadBoxOf(page, thread));
  final drawn = <Widget>[];
  int? posted;
  void add(Widget widget, {required bool yours}) {
    if (yours) posted = drawn.length;
    drawn.add(widget);
  }

  final gone = [
    for (final entry in apart)
      if (entry.goneAt != null) entry,
  ];
  for (final (at, comment) in comments.indexed) {
    while (gone.isNotEmpty && gone.first.at.isBefore(comment.at)) {
      add(drawnOf(gone.removeAt(0)), yours: true);
    }
    add(widgets[at], yours: posts.containsKey(comment.id));
  }
  for (final entry in gone) {
    add(drawnOf(entry), yours: true);
  }
  for (final entry in apart) {
    if (entry.goneAt == null) add(drawnOf(entry), yours: true);
  }
  return (drawn: drawn, posted: posted);
}

/// [thread]'s comments on GitHub, oldest first, each as an agent's words
/// in a thread are drawn ([ThreadNote]), with its author's face on GitHub
/// and their login, You for yours, when, and on GitHub, which opens it there;
/// rested on, Ask about it, which quotes it into the card's box, and Copy
/// (review.md, *A GitHub thread*). One that Post review sent from here goes
/// by its draft, as it did before GitHub's came ([_postedKeyOf]).
List<Widget> _gitHubCommentsOf(
  WidgetRef ref,
  PageId page,
  ReviewThread thread,
) {
  final github = thread.github!;
  final posts = _postsIn(thread.note);
  final chat = ref.watch(agentPageProvider(page).select((row) => row?.chat));
  final of = ref.watch(
    reviewShownProvider(page).select((review) => review.value?.github),
  );
  final now = useTime(ref.watch(clockProvider), (now) {
    DateTime? soonest;
    for (final comment in github.comments) {
      final next = stampLabelChanges(comment.at, now);
      if (next != null && (soonest == null || next.isBefore(soonest))) {
        soonest = next;
      }
    }
    return soonest;
  });
  final boxes = ref.read(threadBoxesProvider.notifier);
  final box = threadBoxOf(page, thread);
  return [
    for (final comment in github.comments)
      KeyedSubtree(
        key: switch (posts[comment.id]?.sent) {
          final sent? => _postedKeyOf(sent),
          null => ValueKey(('github', comment.id)),
        },
        child: ThreadNote(
          chat: chat,
          bubble: Bubble([
            AgentMessage(
              id: 'github:${comment.id}',
              at: comment.at,
              text: comment.body,
            ),
          ]),
          face: null,
          avatar: GitHubFace(
            login: comment.who,
            url: comment.avatarUrl,
            size: 16,
          ),
          name: of?.isYou(comment.who) ?? false ? 'You' : comment.who,
          mark: OnGitHubMark(url: comment.url),
          now: now,
          actions: [
            MessageAction(
              glyph: Glyphs.quote,
              label: 'Ask about it',
              onPressed: () => boxes.quote(box, comment.who, comment.body),
            ),
          ],
        ),
      ),
  ];
}

/// How far apart a thread's card's entries stand ([ThreadCardBody]), which
/// the line of what's here only runs across.
const _entriesGap = 8.0;

/// What you and the agent said in GitHub's [thread], its note's entries,
/// under its comments (round 4's `.th-sub`): each entry as a note's thread
/// draws it ([_usePageEntries]), inset on one line at their left, the first
/// headed by what says it's here only; each you haven't read tells
/// [onSeen] once it shows. Before your note in it begins, your first words
/// there while they're on their way (A338).
List<Widget> _hereOnlyOf(
  BuildContext context,
  WidgetRef ref,
  PageId page,
  ReviewThread thread, {
  required Set<String> unread,
  ValueChanged<String>? onSeen,
}) {
  final chat = ref.watch(agentPageProvider(page).select((row) => row?.chat));
  final note = thread.note;
  final entries = note == null
      ? _goingIn(
          ref,
          threadBoxOf(page, thread),
          const [],
          chat: chat,
          now: ref.watch(clockProvider).now(),
        )
      : _usePageEntries(
          context,
          ref,
          page,
          note,
          unread: unread,
          onShowVersion: () {},
          drafts: true,
          onSeen: onSeen,
        );
  if (entries.isEmpty) return const [];
  final saysHereOnly = _HereOnly(
    joins: false,
    child: Padding(
      padding: const EdgeInsets.only(top: 6),
      child: _HereOnlyLine(page: page),
    ),
  );
  // What says it's here only heads the first, one message with it, so
  // that N more counts messages alone (review-threads/p1 A).
  return [
    for (final (at, entry) in entries.indexed)
      KeyedSubtree(
        key: entry.key,
        child: at > 0
            ? _HereOnly(child: entry)
            : Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                spacing: _entriesGap,
                children: [
                  saysHereOnly,
                  _HereOnly(child: entry),
                ],
              ),
      ),
  ];
}

/// What says that the words under it are here only, yours and [page]'s
/// agent's, and never on GitHub: over them in GitHub's thread, and in your
/// note's once a draft for GitHub stands first in it, with a line after it
/// there, [ruled] (page 141's `.cap`; L736).
class _HereOnlyLine extends ConsumerWidget {
  const _HereOnlyLine({super.key, required this.page, this.ruled = false});

  final PageId page;
  final bool ruled;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final chat = ref.watch(agentPageProvider(page).select((row) => row?.chat));
    final agent = chat == null ? null : ref.watch(agentNameProvider(chat));
    final palette = Palette.of(context);
    final says = Text(
      'Here only, you and ${agent ?? 'its agent'}',
      style: TextStyle(fontSize: 11, color: palette.ink3),
    );
    if (!ruled) return says;
    return WidthBuilder(
      builder: (context, width) => Row(
        children: [
          // Its words first, the line in what they leave.
          ConstrainedBox(
            constraints: BoxConstraints(maxWidth: width),
            child: says,
          ),
          Expanded(
            child: PixelLine(
              color: palette.line,
              margin: const EdgeInsets.only(left: 10),
            ),
          ),
        ],
      ),
    );
  }
}

/// One part of what's here only in GitHub's thread (round 4's `.th-sub`):
/// inset, on a line at its left that [joins] the one above it across the
/// room between them.
class _HereOnly extends StatelessWidget {
  const _HereOnly({required this.child, this.joins = true});

  final Widget child;
  final bool joins;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(left: 11),
    child: Stack(
      clipBehavior: Clip.none,
      children: [
        Positioned(
          left: 0,
          top: joins ? -_entriesGap : 0,
          bottom: 0,
          width: 2,
          child: ColoredBox(color: Palette.of(context).line2),
        ),
        Padding(padding: const EdgeInsets.only(left: 12), child: child),
      ],
    ),
  );
}

/// Sends [words], yours for GitHub, [to] the page's [note] or GitHub's
/// [thread] from [box]: on their way until the page's thread holds the draft
/// they made, an answer lost on the way sent again under its id, which the
/// server takes once, one from another device since standing (A347). They
/// stand as the thread's draft from the press (A517), but to a server that
/// may take them twice, whose lost answer brings them back to the box.
Future<PageEntry> _draftsForGitHub(
  WidgetRef ref,
  KeptBox box,
  ToPage to, {
  String? note,
  ({int id, String path})? thread,
  required String words,
}) {
  final sendId = newSendId();
  final goings = ref.read(goingProvider.notifier);
  Future<PageEntry> send() => goings.send(
    unshownGoing(box),
    to,
    from: box,
    words: words,
    sendId: sendId,
    landed: (sendId, {made}) => pageEntrySent(to.page, sendId, made: made),
  );
  if (!ref.read(sendsAgainProvider)) return send();
  return ref
      .read(actsProvider.notifier)
      .act(
        [
          draftingIn(
            to.page,
            note: note,
            thread: thread,
            words: words,
            at: ref.read(clockProvider).now(),
            sendId: sendId,
          ),
        ],
        send,
        what: goingNoteId(sendId),
      );
}

/// The box the draft for GitHub in [note]'s thread is edited in, on [page]:
/// the draft's own, apart from its thread's ([noteBoxOf]).
KeptBox pageDraftBox(PageId page, PageNote note) =>
    PlaceBox(DraftPlace.page(page, 'draft:${note.id}'));

/// Edit on [draft], in [box] ([DraftEdits.edit]).
void _editDraft(WidgetRef ref, KeptBox box, PageEntry draft) => ref
    .read(draftEditsProvider.notifier)
    .edit(box, draft.id ?? '', draft.words ?? '');

/// The box of the draft for GitHub in [note]'s thread, while you edit it
/// ([useDraftEdit]), its thread's own, [into], taking what you changed once
/// the draft goes; null while none is edited.
KeptBox? useNoteDraftEdit(
  WidgetRef ref,
  PageId page,
  PageNote? note, {
  required KeptBox into,
}) {
  final box = note == null ? null : pageDraftBox(page, note);
  final editing = useDraftEdit(
    ref,
    box: box,
    draft: _draftIn(note)?.id,
    into: into,
  );
  return editing ? box : null;
}

/// What stands in a thread's box's place while you edit its draft (L727): of
/// the room the box has at rest, what the draft's Cancel and Save leave, so
/// that nothing moves as they take its place.
class _BoxAway extends StatelessWidget {
  const _BoxAway();

  @override
  Widget build(BuildContext context) {
    final line = TextSize.line(context, BoxLook.card.fontSize);
    // The box at rest holds a line whole, up to the pixel it ends on.
    final rests =
        BoxLook.card.holdingALine(context) + line.ceil() - line.floor();
    return SizedBox(height: math.max(0, rests - DraftInPlace.footHeight));
  }
}

/// [draft] of [note]'s thread, on [page], edited where it stands
/// ([DraftInPlace]): Save keeps your words as your edit of it
/// ([Backend.editDraft]).
class PageDraftInPlace extends ConsumerWidget {
  const PageDraftInPlace({
    super.key,
    required this.page,
    required this.note,
    required this.draft,
  });

  final PageId page;
  final PageNote note;
  final PageEntry draft;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final box = pageDraftBox(page, note);
    final (:project, :chat) = ref.watch(
      agentPageProvider(
        page,
      ).select((row) => (project: row?.project, chat: row?.chat)),
    );
    return DraftInPlace(
      box: box,
      draft: draft.id ?? '',
      stood: draft.words ?? '',
      by: draft.byYou ? null : chat,
      project: project,
      suggestion: switch (SuggestedLines.of(context)?.text) {
        final lines? => suggestionOf(lines),
        null => null,
      },
      onSave: (words) => _draftsForGitHub(
        ref,
        box,
        ToPageNote(page, note.id, PageWords.editDraft),
        note: note.id,
        words: words,
      ),
    );
  }
}

/// Edit and the trash at the end of a draft's head, which give way to
/// Cancel and Save at its foot while it's [editing], their room kept, so
/// that nothing moves.
class _DraftActs extends StatelessWidget {
  const _DraftActs({required this.editing, required this.children});

  final bool editing;
  final List<Widget> children;

  @override
  Widget build(BuildContext context) => ShownFade(
    shown: !editing,
    child: Row(
      mainAxisSize: MainAxisSize.min,
      spacing: 2,
      children: [for (final child in children) OwnClick(child: child)],
    ),
  );
}

/// The draft for GitHub standing in [note]'s thread (round 4's
/// `.th-draft`; review.md, *A GitHub thread*: "which stands in the thread,
/// Draft, yours to edit or discard"): Draft, then what it is for GitHub,
/// your reply in its thread or your comment on your note's lines, drafted by
/// its agent or as you edited it (page 141); Edit, which edits it where it stands
/// ([DraftInPlace]; L727); Discard, its trash,
/// which keeps it from GitHub; and its words. One on its way is dimmed,
/// as your words are, neither to edit nor to discard while the server has
/// no note it's in (A517).
class ThreadDraft extends ConsumerWidget {
  const ThreadDraft({
    super.key,
    required this.page,
    required this.note,
    required this.draft,
  });

  final PageId page;
  final PageNote note;
  final PageEntry draft;

  /// What it says of whose [draft] is, in [note]'s thread, by [agent].
  static String whoseOf(PageNote note, PageEntry draft, String? agent) {
    final what = switch (reviewDraftKindOf(note.first, note.thread)) {
      ReviewDraftKind.line => 'your comment for GitHub',
      ReviewDraftKind.summary => 'your summary for GitHub',
      _ => 'your reply for GitHub',
    };
    return draft.byYou
        ? '$what, as you edited it'
        : '$what, drafted by ${agent ?? 'its agent'}';
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final palette = Palette.of(context);
    final chat = ref.watch(agentPageProvider(page).select((row) => row?.chat));
    final agent = chat == null ? null : ref.watch(agentNameProvider(chat));
    final words = draft.words ?? '';
    // Whether the server has the note it's in.
    final held = !noteOnItsWay(note.first);
    final box = pageDraftBox(page, note);
    final editing = ref.watch(draftEditedIn(box)) != null;
    return PendingDim(
      on: noteOnItsWay(draft),
      child: Semantics(
        container: true,
        label: 'Draft',
        child: Container(
          padding: const EdgeInsets.fromLTRB(10, 8, 10, 10),
          decoration: BoxDecoration(
            color: Color.alphaBlend(
              palette.accent.withValues(alpha: .07),
              palette.page,
            ),
            borderRadius: BorderRadius.circular(Radii.card),
            border: Border.all(color: palette.accent.withValues(alpha: .70)),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            spacing: 6,
            children: [
              Unselected(
                child: Row(
                  spacing: 8,
                  children: [
                    const DraftChip(),
                    Expanded(
                      child: Text(
                        whoseOf(note, draft, agent),
                        maxLines: 1,
                        softWrap: false,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(fontSize: 11, color: palette.ink3),
                      ),
                    ),
                    _DraftActs(
                      editing: editing,
                      children: [
                        IconButtonGhost(
                          glyph: Glyphs.edit,
                          label: 'Edit',
                          onPressed: !held
                              ? null
                              : () => _editDraft(ref, box, draft),
                        ),
                        IconButtonGhost(
                          glyph: Glyphs.trash,
                          label: 'Delete',
                          firstClickOnly: true,
                          onPressed: !held
                              ? null
                              : () => ref
                                    .read(pageActionsProvider)
                                    .discardDraft(page, draft),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
              DefaultTextStyle.merge(
                style: TextStyle(
                  fontSize: FontSizes.m,
                  height: 1.45,
                  color: palette.ink,
                ),
                child: editing
                    ? PageDraftInPlace(page: page, note: note, draft: draft)
                    : MessageText(words, onPage: true),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Draft comment, in a note's card's foot (page 93's `.kb`; review.md,
/// *Round 6*'s *A note's card*): your words in the box go with it, asking
/// the agent for your words on GitHub, and it reads Drafted once a draft
/// stands, [drafted].
class DraftCommentChip extends StatelessWidget {
  const DraftCommentChip({
    super.key,
    required this.drafted,
    required this.onAsk,
    this.asks = label,
  });

  final bool drafted;
  final VoidCallback? onAsk;

  /// What it says before a draft stands: [label], or an issue's box's
  /// [replyLabel] (A429).
  final String asks;

  /// What it says, before a draft stands and after.
  static const label = 'Draft comment';
  static const replyLabel = 'Draft reply';
  static const draftedLabel = 'Drafted';

  @override
  Widget build(BuildContext context) => Button(
    label: drafted ? draftedLabel : asks,
    small: true,
    onPressed: onAsk,
  );
}

/// Your reply in your review, in GitHub's thread [note] is in, under the
/// comment it answers, where GitHub will show it (page 88's
/// `#card-pending`; gh-reply/p1 A): the thread's one draft for GitHub
/// (S258), [draft], drawn as its comments are ([ThreadNote]), whoever
/// wrote it: You, with your face on GitHub, else the app's ([YouDisc]),
/// or drafted by its agent, with its face, while the agent's words stand
/// (A197); when it was written, and Pending. Edit edits it where it stands
/// ([DraftInPlace]; L727); Delete discards it. Post review sends it with the rest of your review. One on its way is
/// as [ThreadDraft] has it.
class PendingReply extends HookConsumerWidget {
  const PendingReply({
    super.key,
    required this.page,
    required this.note,
    required this.draft,
  });

  final PageId page;
  final PageNote note;
  final PageEntry draft;

  /// Who it says wrote [draft]: You, or its agent, [agent], while its
  /// words stand.
  static String whoseOf(PageEntry draft, String? agent) =>
      draft.byYou ? 'You' : 'drafted by ${agent ?? 'its agent'}';

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final chat = ref.watch(agentPageProvider(page).select((row) => row?.chat));
    final agent = chat == null ? null : ref.watch(agentNameProvider(chat));
    final login = ref.watch(
      reviewShownProvider(page).select((review) => review.value?.github?.login),
    );
    final now = useTime(
      ref.watch(clockProvider),
      (now) => stampLabelChanges(draft.at, now),
    );
    // Whether the server has the note it's in.
    final held = !noteOnItsWay(note.first);
    final box = pageDraftBox(page, note);
    final editing = ref.watch(draftEditedIn(box)) != null;
    return PendingDim(
      on: noteOnItsWay(draft),
      child: PendingReplyNote(
        id: 'draft:${draft.id}',
        at: draft.at,
        words: draft.words ?? '',
        chat: chat,
        avatar: !draft.byYou
            ? null
            : switch (login) {
                final login? => GitHubFace(login: login, size: 16),
                null => const YouDisc(),
              },
        name: whoseOf(draft, agent),
        now: now,
        box: editing
            ? PageDraftInPlace(page: page, note: note, draft: draft)
            : null,
        onEdit: !held ? null : () => _editDraft(ref, box, draft),
        onDelete: !held
            ? null
            : () => ref.read(pageActionsProvider).discardDraft(page, draft),
      ),
    );
  }
}

/// A reply of yours waiting for Post, drawn as its thread's comments are
/// ([ThreadNote]; page 88's `#card-pending`; gh-reply/p1 A): its [words]
/// at [at], by [name], [avatar] leading them in [chat]'s agent's place, Pending
/// after the name, and Edit and Delete at its line's end, [onEdit] and
/// [onDelete]: a GitHub thread's in your review ([PendingReply]). An
/// issue's waits on the card your review waits on (`IssueReplyCard`).
class PendingReplyNote extends StatelessWidget {
  const PendingReplyNote({
    super.key,
    required this.id,
    required this.at,
    required this.words,
    this.chat,
    this.avatar,
    required this.name,
    required this.now,
    this.box,
    required this.onEdit,
    required this.onDelete,
  });

  final String id;
  final DateTime at;
  final String words;
  final ChatId? chat;
  final Widget? avatar;
  final String name;
  final DateTime now;

  /// The box its words are edited in, in their place; none while they show.
  final Widget? box;

  /// None while the server has no note it's in.
  final VoidCallback? onEdit;
  final VoidCallback? onDelete;

  @override
  Widget build(BuildContext context) => ThreadNote(
    chat: chat,
    bubble: Bubble([AgentMessage(id: id, at: at, text: words)]),
    face: chat,
    avatar: avatar,
    name: name,
    mark: const DraftChip.pending(),
    box: box,
    end: Unselected(
      child: _DraftActs(
        editing: box != null,
        children: [
          IconButtonGhost(glyph: Glyphs.edit, label: 'Edit', onPressed: onEdit),
          IconButtonGhost(
            glyph: Glyphs.trash,
            label: 'Delete',
            firstClickOnly: true,
            onPressed: onDelete,
          ),
        ],
      ),
    ),
    now: now,
  );
}

/// The switch at the end of a GitHub thread's box, before Send (page 88's
/// `.gsw`; gh-reply/p1 A): Note, then Comment with GitHub's
/// mark, as [Tabs] are, where the review's boxes write raised
/// ([reviewBoxProvider]), a click choosing it for each of them. Their tips
/// say where each goes. No key turns it. A closed review shows no GitHub
/// thread, so none of it stands there (S291). An issue's box keeps its own
/// choice, [chosen], which a click tells [onChosen] (A429).
class BoxSwitch extends ConsumerWidget {
  const BoxSwitch({
    super.key,
    required this.page,
    this.agent,
    this.chosen,
    this.onChosen,
  });

  /// The review whose choice it is, whose agent its Note's tip names; none
  /// for an issue's box, given its [agent]'s name and its choice.
  final PageId? page;
  final String? agent;
  final ReviewBox? chosen;
  final ValueChanged<ReviewBox>? onChosen;

  /// What each says.
  static const noteLabel = 'Note';
  static const commentLabel = 'Comment';

  /// How tall each is (page 93's `.rh .tabs > span`).
  static const _height = 22.0;

  /// It on [page], as a card's head lays it out ([ChoiceHead]), as wide as
  /// its tabs stand in [context]'s type.
  static HeadChoice choiceIn(BuildContext context, PageId page) {
    final tabs = _tabs(context, ReviewBox.note, onChosen: (_) {});
    return (
      tabs: BoxSwitch(page: page),
      whole: tabs.wholeWidthIn(context),
      least: tabs.leastWidthIn(context),
    );
  }

  /// Its tabs, [chosen] raised, a click on one [onChosen], Note's tip
  /// naming [agent].
  static Tabs<ReviewBox> _tabs(
    BuildContext context,
    ReviewBox chosen, {
    String? agent,
    required ValueChanged<ReviewBox> onChosen,
  }) {
    final palette = Palette.of(context);
    return Tabs<ReviewBox>(
      values: ReviewBox.values,
      chosen: chosen,
      height: _height,
      labelOf: (box) => switch (box) {
        ReviewBox.note => noteLabel,
        ReviewBox.comment => commentLabel,
      },
      // Each in its kind's colour (review-r6/p3 A).
      dotOf: (box) => kindColourOf(box, palette),
      tipOf: (box) => switch (box) {
        ReviewBox.note => 'A note for ${agent ?? 'its agent'}, here only',
        ReviewBox.comment => 'Your reply on GitHub',
      },
      onChosen: onChosen,
    );
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final page = this.page;
    final chat = page == null
        ? null
        : ref.watch(agentPageProvider(page).select((row) => row?.chat));
    return OwnClick(
      child: _tabs(
        context,
        chosen ?? ref.watch(reviewBoxProvider(page!)),
        agent: chat == null ? agent : ref.watch(agentNameProvider(chat)),
        onChosen:
            onChosen ??
            (box) => unawaited(
              ref.read(reviewBoxProvider(page!).notifier).choose(box),
            ),
      ),
    );
  }
}

/// The boxes you see as their words will be drawn, Preview pressed on
/// their card's head (review.md, *Round 6*'s *A note's card*), by the key
/// their words are kept by: each its own while the app runs, until Preview
/// is pressed again or their words go.
final boxPreviewsProvider = NotifierProvider<BoxPreviews, Set<Object>>(
  BoxPreviews.new,
);

class BoxPreviews extends Notifier<Set<Object>> {
  @override
  Set<Object> build() => const {};

  /// Preview on the box known by [box], or off.
  void toggle(Object box) => state = state.contains(box)
      ? {...state}.difference({box})
      : {...state, box};

  /// The box known by [box] shows its words to write again, as they went.
  void done(Object box) {
    if (state.contains(box)) state = {...state}.difference({box});
  }
}

/// Preview, on a card's head (page 93's `.rh .ib`; review.md, *A note's
/// card*): an icon toggle, pressed while the box known by [box] shows its
/// words as the thread will draw them; its tip says what a click does.
class PreviewToggle extends ConsumerWidget {
  const PreviewToggle({super.key, required this.box});

  final KeptBox box;

  /// What it says, to write and back.
  static const label = 'Preview';
  static const backLabel = 'Back to writing';

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final on = ref.watch(
      boxPreviewsProvider.select((all) => all.contains(box)),
    );
    return OwnClick(
      child: IconButtonGhost(
        glyph: Glyphs.eye,
        label: on ? backLabel : label,
        pressed: on,
        onPressed: () => ref.read(boxPreviewsProvider.notifier).toggle(box),
      ),
    );
  }
}

/// A box's words as its thread will draw them, Preview's (review.md,
/// *Round 6*'s *A note's card*): the thread's own text ([MessageText]), a
/// suggestion as the change it makes to the lines its card tells
/// ([SuggestedLines]), and words for GitHub as it gets them
/// ([WordsForGitHub]); what it says with none written.
class BoxPreview extends ConsumerWidget {
  const BoxPreview({super.key, required this.box});

  final KeptBox box;

  /// What it says with nothing written.
  static const nothing = 'Nothing to preview';

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final palette = Palette.of(context);
    final words = (ref.watch(composerDraftsProvider)[box] ?? '').trim();
    if (words.isEmpty) {
      return Text(nothing, style: TextStyle(color: palette.ink4));
    }
    return switch (WordsForGitHub.drawn(context, ref, words)) {
      final drawn? => MessageText(drawn),
      null => const SizedBox.shrink(),
    };
  }
}

/// [child], a review's [thread]'s card or sheet on [page], told the lines
/// a suggestion in it would change ([suggestedLinesOf]), which its
/// messages draw a suggestion against and its box's suggestion puts in;
/// as it is outside a review.
Widget _withSuggested(
  WidgetRef ref,
  PageId page,
  ReviewThread thread,
  Widget child,
) {
  final review = ref.watch(
    agentPageProvider(page).select((row) => row?.review ?? false),
  );
  if (!review) return child;
  final lines = ref.watch(
    reviewShownProvider(
      page,
    ).select((review) => suggestedLinesOf(thread, review.value)),
  );
  return SuggestedLines(
    text: lines?.text,
    grammar: lines?.grammar,
    child: child,
  );
}

/// A note's card's foot, under its box's words (review.md, *Round 6*'s *A
/// note's card*; page 93's `.rt`): the clip where it takes [pictures], the
/// suggestion where its lines take one, [suggestion], then its [buttons],
/// at its end, on as many rows as the card's width needs, the last button
/// last, as on the phone's sheet. Over them, a box whose words go to GitHub
/// says when they name a folder on your computer ([NamesYourFolder]).
class CardFoot extends StatelessWidget {
  const CardFoot({
    super.key,
    required this.tools,
    this.pictures = true,
    this.suggestion,
    required this.buttons,
  });

  final BoxTools tools;
  final bool pictures;

  /// The block its suggestion puts in, its lines' ([suggestionOf]); none
  /// where its lines take none.
  final ({String block, int caret})? suggestion;
  final List<Widget> buttons;

  /// What its tools say.
  static const picturesLabel = 'Add images or files';
  static const suggestionLabel = 'Suggest a change to these lines';

  /// What a review's box's last button says, a thread's as a new card's:
  /// on Note, whose words go to its agent and never to GitHub (L729), and
  /// on Comment, while no review waits and once one does (S516).
  static const addNoteLabel = 'Add note';
  static const startLabel = 'Start a review';
  static const addLabel = 'Add review comment';

  @override
  Widget build(BuildContext context) => Column(
    mainAxisSize: MainAxisSize.min,
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      Consumer(
        builder: (context, ref, _) => NamesYourFolder(
          words: WordsForGitHub.of(context) == null
              ? ''
              : ref.watch(tools.words.kept),
          gap: 8,
          size: FontSizes.xs,
        ),
      ),
      Row(
        spacing: 4,
        children: [
          if (pictures)
            AttachButton(
              label: picturesLabel,
              onPressed: tools.pick,
              refused: tools.refused,
            ),
          if (suggestion case (:final block, :final caret))
            IconButtonGhost(
              glyph: Glyphs.suggest,
              label: suggestionLabel,
              onPressed: () => tools.insert(block, caretAt: caret),
            ),
          Expanded(
            child: Wrap(
              alignment: WrapAlignment.end,
              crossAxisAlignment: WrapCrossAlignment.center,
              spacing: 4,
              runSpacing: 4,
              children: buttons,
            ),
          ),
        ],
      ),
    ],
  );
}

/// Resolves GitHub's thread [thread] on [page] here (S304; review.md, *A
/// GitHub thread*: "Resolve resolves it here and leaves GitHub's thread as
/// it is"): your note in it, begun with no words when there's none yet, an
/// act of yours ([resolvingHere]; A425). In the frame you ask, it stands
/// resolved, and the margin or the sheet that showed it goes back to the
/// page's threads, as a note's Resolve does ([_resolveIn]). One the server
/// refuses stands open again, and is reported; one whose answer is lost
/// goes again under its send's id, as a note's does (A509), since nothing
/// of it reaches GitHub. Read through [container], as the card that asked
/// folds away meanwhile.
Future<void> _resolveHereIn(
  ProviderContainer container,
  PageId page,
  ReviewThread thread,
) {
  final github = thread.github!;
  final going = container
      .read(actsProvider.notifier)
      .act(
        [
          resolvingHere(
            page,
            github.id,
            path: github.notePath,
            at: container.read(clockProvider).now(),
          ),
        ],
        () => container
            .read(keptSendsProvider)
            .send(
              ToGitHubThread(
                page,
                github.id,
                OnGitHub.resolve,
                path: github.notePath,
              ),
            ),
        what: github.id,
      );
  final shown = container.read(sidePanelProvider).shownBesidePage;
  if (shown == PageNoteShows(thread.key) ||
      (thread.note != null && shown == PageNoteShows(thread.note!.id))) {
    container.read(sidePanelProvider.notifier).focusOnPage(const PageList());
  }
  return _reported(going, 'while resolving a thread');
}

/// [page]'s view as your Resolve here of GitHub's thread [github], on the
/// lines [path] says, makes it [at], as the server will (S304): your note in
/// it resolved, begun with no words, on its lines, where there's none yet.
/// The server's view brings it once your note in it stands resolved.
Touch<AgentPageView> resolvingHere(
  PageId page,
  int github, {
  required String path,
  required DateTime at,
}) {
  PageNote? yoursIn(AgentPageView view) => notesInGitHub(view.notes)[github];
  return Touch(
    pageViewActs,
    page,
    makes: (held) {
      final standing = yoursIn(held);
      if (standing != null) {
        return resolvingNote(page, standing.id, at: at).over(held);
      }
      final begun = 'going:github:$github';
      return held
          .gained(
            PageEntry(
              kind: PageEntryKind.note,
              at: at,
              id: begun,
              note: begun,
              words: '',
              path: path,
              github: github,
            ),
          )
          .gained(
            PageEntry(
              kind: PageEntryKind.resolve,
              at: at,
              note: begun,
              upTo: 0,
              byYou: true,
            ),
          );
    },
    shows: (held) => !(yoursIn(held)?.open ?? true),
  );
}
