part of 'page_pane.dart';

// A PR's review's threads with GitHub (A197; S258; review.md, *A GitHub
// thread*): GitHub's threads on its lines, GitHub on their head and on each
// comment that's on GitHub, what you and the agent say in one standing
// under its comments, here only; and the drafts for GitHub that Draft
// comment asks for, in GitHub's threads and on your notes' lines, each
// yours to edit or discard until Post review sends it.

/// What a thread's box is asked from elsewhere in its card, by the key its
/// words are kept by ([replyDraft]): to take you in, as Ask about it and
/// Edit ask, each ask anew; and the draft of its thread's what it sends
/// is your edit of (A197).
final threadBoxesProvider =
    NotifierProvider<ThreadBoxes, Map<Object, ThreadBoxAsk>>(ThreadBoxes.new);

/// What [threadBoxesProvider] asks of one box.
@immutable
class ThreadBoxAsk {
  const ThreadBoxAsk({required this.typeIn, this.edits});

  /// The ask that takes you into the box ([MessageBox.typeIn]).
  final Object typeIn;

  /// The draft its Send keeps your edit of, by its entry's id, as `n5`,
  /// while that draft stands in its thread; none while it sends to its
  /// agent. A draft that came or went since isn't the one you edit.
  final String? edits;
}

class ThreadBoxes extends Notifier<Map<Object, ThreadBoxAsk>> {
  @override
  Map<Object, ThreadBoxAsk> build() => const {};

  /// Ask about it (review.md, *A GitHub thread*): quotes [words], [who]'s
  /// comment on GitHub, into the box known by [key], after what it holds,
  /// and takes you into it.
  void quote(Object key, String who, String words) {
    final had = (ref.read(composerDraftsProvider)[key] ?? '').trimRight();
    final quoted = quotedOf(who, words);
    ref
        .read(composerDraftsProvider.notifier)
        .write(key, had.isEmpty ? quoted : '$had\n\n$quoted');
    state = {
      ...state,
      key: ThreadBoxAsk(typeIn: Object(), edits: state[key]?.edits),
    };
  }

  /// Edit on [draft], its thread's: puts its words in the box known by
  /// [key], in place of what it held, and takes you into it, its Send
  /// keeping them as your edit ([Backend.editDraft]) while [draft] stands.
  void edit(Object key, PageEntry draft) {
    ref.read(composerDraftsProvider.notifier).write(key, draft.words ?? '');
    state = {...state, key: ThreadBoxAsk(typeIn: Object(), edits: draft.id)};
  }

  /// The box known by [key] edits [draft] again, as its words come back
  /// to it: your edit of it the server didn't take.
  void editsAgain(Object key, String draft) {
    final ask = state[key];
    if (ask == null) return;
    state = {...state, key: ThreadBoxAsk(typeIn: ask.typeIn, edits: draft)};
  }

  /// The box known by [key] no longer edits its thread's draft: its words
  /// went, you emptied it, or you discarded the draft.
  void doneEditing(Object key) {
    final ask = state[key];
    if (ask == null || ask.edits == null) return;
    state = {...state, key: ThreadBoxAsk(typeIn: ask.typeIn)};
  }
}

/// [words], [who]'s, quoted as Markdown, with whose they are, and a line
/// after it to write under it.
String quotedOf(String who, String words) =>
    '${['> @$who:', for (final line in words.trim().split('\n')) '> $line'.trimRight()].join('\n')}\n\n';

/// The key the box of [thread]'s card keeps its words by, on [page]: its
/// key's ([ReviewThread.key]), GitHub's thread's even before your note in
/// it begins, so that what you wrote stays as it does.
Object threadBoxOf(PageId page, ReviewThread thread) =>
    replyDraft(page, thread.key);

/// The key the box of your note [note]'s card keeps its words by, on
/// [page]: its thread's ([threadBoxOf]), GitHub's when it's in one of
/// GitHub's threads, whether or not the review has read that thread yet,
/// so that what you write in it stays as GitHub's part of the review comes
/// or goes.
Object noteBoxOf(PageId page, PageNote note) =>
    threadBoxOf(page, ReviewThread.ofNote(note));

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
    final chat = ref.watch(drawnChatOf(row?.chat)).chats.firstOrNull;
    final people = <String, ReviewGitHubComment>{
      for (final comment in github.comments) comment.who.toLowerCase(): comment,
    }.values.take(3);
    final answered =
        note?.thread.any((entry) => entry.kind == PageEntryKind.reply) ?? false;
    final first = github.comments.firstOrNull;
    // Where it stands by its last word, GitHub's comments and its note's
    // entries together, the review telling your comments (A205's ruling).
    final of = ref.watch(reviewShownProvider(page)).value?.github;
    final stands = !open
        ? resolvedLabel
        : reviewThreadStandsOf(thread, of, row);
    final small = TextStyle(fontSize: FontSizes.xs, color: palette.ink3);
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
                        if (answered && chat != null)
                          Avatar(
                            seed: chat.avatarSeed,
                            colors: AvatarPalettes.of(chat.palette),
                            size: 16,
                            ring: palette.page,
                          ),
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
                      ?ThreadReplies.of(
                        stands,
                        unread: note?.unread ?? false,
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

/// GitHub's thread [thread] whole (round 4's `.th-card` with `.th-h`;
/// A197), inline under its lines, in its file's pile or alone in the
/// code's place, the one card a note's is ([MarginThreadCard],
/// [ThreadCardBody]): its head, GitHub's mark, its lines and GitHub's tag,
/// with Resolve while it's open, which resolves it here alone, a click on
/// it taking [onHead] when given ([_GitHubHead]); its lines as they were,
/// once outdated or alone ([_quoteOf]); its comments on GitHub
/// ([_gitHubCommentsOf]); what you and the agent said in it, here only,
/// under them ([_hereOnlyOf]); the draft for GitHub standing in it
/// ([ThreadDraft]); and its box, Draft comment under it ([_NoteField]).
/// Showing, its agent's replies are read, as long as the pane is on show
/// ([OnShow]), once each you haven't read has shown in it
/// ([NoteCard.readsWhenSeen]).
/// Not resolved, it stands open (review-threads/p1 A), as your note's does
/// ([NoteCard]): its lines as they were, its first comment, then its
/// newest reply and what came after it, those between folded under N more,
/// whose click is [onMore], its draft, and its box. [focused] while you're in it, a click on it,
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
    this.onOpen,
    this.onHead,
    this.onMore,
  });

  final PageId page;
  final ReviewThread thread;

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
    final quote = _quoteOf(ref, page, thread);
    final draft = _draftIn(note);
    final whole = look != ThreadCardLook.open;
    final (:seen, :onSeen) = _useSeen();
    final unread = _useReplies(
      ref,
      page,
      note,
      shows: true,
      seesAll: note == null || note.unreadReplies.every(seen.contains),
    );
    final ask = note == null ? null : footAskOf(ref, noteThread(page, note.id));
    return MarginThreadCard(
      label: gitHubThreadLabelOf(thread),
      look: look,
      focused: focused,
      raised: raised,
      onOpen: onOpen ?? () {},
      line: const SizedBox.shrink(),
      body: ThreadCardBody(
        padding: ThreadCardBody.notePadding,
        // A chip of a chat's answers brings its newest reply into sight
        // (A236).
        toFoot: ask?.toFoot,
        onToFoot: ask?.onToFoot,
        head: _GitHubHead(page: page, thread: thread),
        onHead: onHead,
        whole: whole,
        onMore: onMore,
        // Open, it stands under a review's lines alone (review-threads/p1 A).
        openRoom: 1,
        before: [?quote],
        entries: [
          ..._gitHubCommentsOf(ref, page, thread),
          ..._hereOnlyOf(
            context,
            ref,
            page,
            thread,
            unread: unread,
            onSeen: onSeen,
          ),
        ],
        // Its newest reply: its agent's here, else GitHub's last comment.
        newest: switch (note == null ? null : _newestReplyIn(note)) {
          final here? => thread.github!.comments.length + here,
          null => thread.github!.comments.length - 1,
        },
        after: [
          if (draft case final draft?)
            _SeenIn(
              key: const ValueKey('draft'),
              reply: draft.id,
              unread: unread,
              onSeen: onSeen,
              child: ThreadDraft(
                page: page,
                note: note!,
                draft: draft,
                box: threadBoxOf(page, thread),
              ),
            ),
        ],
        calls: {
          for (final comment in thread.github!.comments) ('github', comment.id),
          if (note != null) ..._callsIn(note),
        },
        box: _NoteField(
          page: page,
          box: threadBoxOf(page, thread),
          note: note?.id,
          github: thread.github!.id,
          open: reviewThreadOpen(thread),
          drafts: true,
          draft: _draftIn(note)?.id,
        ),
      ),
    );
  }
}

/// GitHub's thread's head in its card (round 4's `.th-h`): GitHub's mark,
/// its lines and GitHub's tag, with Resolve while it's open, which resolves
/// it here and leaves GitHub's thread as it is ([Backend.resolveHere]),
/// taking its own click, shown only rested on, clicked or tapped, as a
/// note's Resolve ([ResolveButton]).
class _GitHubHead extends ConsumerWidget {
  const _GitHubHead({super.key, required this.page, required this.thread});

  final PageId page;
  final ReviewThread thread;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final palette = Palette.of(context);
    return CardHead(
      lead: Glyph(Glyphs.pullRequest, size: 14, color: palette.ink3),
      title: Row(
        mainAxisSize: MainAxisSize.min,
        spacing: 8,
        children: [
          Flexible(
            child: Text(
              gitHubLinesLabel(thread),
              maxLines: 1,
              softWrap: false,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                fontSize: FontSizes.s,
                fontWeight: FontWeight.w600,
                color: palette.ink,
              ),
            ),
          ),
          const GitHubTag(),
        ],
      ),
      actions: [
        if (reviewThreadOpen(thread))
          ResolveButton(
            onResolve: () => unawaited(
              _resolveHereIn(
                ProviderScope.containerOf(context, listen: false),
                page,
                thread,
              ),
            ),
          ),
      ],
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

/// On GitHub, after a comment's author and when (round 4's `.gh-on`).
class _OnGitHub extends StatelessWidget {
  const _OnGitHub();

  @override
  Widget build(BuildContext context) {
    final palette = Palette.of(context);
    return Row(
      mainAxisSize: MainAxisSize.min,
      spacing: 3,
      children: [
        Glyph(Glyphs.pullRequest, size: 11, color: palette.ink3),
        Text('on GitHub', style: TextStyle(fontSize: 11, color: palette.ink3)),
      ],
    );
  }
}

/// [thread]'s comments on GitHub, oldest first, each as an agent's words
/// in a thread are drawn ([ThreadNote]), with its author's face on GitHub
/// and their login, You for yours, when, and on GitHub; rested on, Ask
/// about it, which quotes it into the card's box, and Copy (review.md, *A
/// GitHub thread*).
List<Widget> _gitHubCommentsOf(
  WidgetRef ref,
  PageId page,
  ReviewThread thread,
) {
  final github = thread.github!;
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
        key: ValueKey(('github', comment.id)),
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
          mark: const _OnGitHub(),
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
  final agent = chat == null ? null : ref.watch(agentNameProvider(chat));
  final note = thread.note;
  final entries = note == null
      ? _goingIn(
          ref,
          threadBoxOf(page, thread),
          const [],
          chat: chat,
          face: ref.watch(drawnChatOf(chat)).chats.firstOrNull,
          now: ref.watch(clockProvider).now(),
        )
      : _usePageEntries(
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
      child: Text(
        'Here only, you and ${agent ?? 'its agent'}',
        style: TextStyle(fontSize: 11, color: Palette.of(context).ink3),
      ),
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

/// A draft for GitHub, [draft] of [note]'s thread, edited in place where
/// it stands outside its thread, as Your review's summary is on its card
/// (round 4's `.cnv-rv`; L360): its thread's own box ([_NoteField]), the
/// draft's words in it once its pencil asked ([ThreadBoxes.edit]), whose
/// Send keeps them as your edit, the one path a thread's Draft takes.
/// Escape, as emptying it does, leaves the draft as it was.
class DraftInPlace extends ConsumerWidget {
  const DraftInPlace({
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
    final box = noteBoxOf(page, note);
    return Focus(
      canRequestFocus: false,
      skipTraversal: true,
      onKeyEvent: (_, event) {
        if (event is! KeyDownEvent ||
            event.logicalKey != LogicalKeyboardKey.escape) {
          return KeyEventResult.ignored;
        }
        ref.read(threadBoxesProvider.notifier).doneEditing(box);
        ref.read(composerDraftsProvider.notifier).write(box, '');
        return KeyEventResult.handled;
      },
      child: _NoteField(
        page: page,
        box: box,
        note: note.id,
        open: true,
        draft: draft.id,
      ),
    );
  }
}

/// The draft for GitHub standing in [note]'s thread (round 4's
/// `.th-draft`; review.md, *A GitHub thread*: "which stands in the thread,
/// Draft, yours to edit or discard"): Draft, then whose it is, your reply
/// in GitHub's thread or your comment on your note's lines, drafted by its
/// agent or as you edited it; Edit, which puts its words in the card's
/// box, [box], whose Send keeps them as your edit; Discard, its trash,
/// which keeps it from GitHub; and its words.
class ThreadDraft extends ConsumerWidget {
  const ThreadDraft({
    super.key,
    required this.page,
    required this.note,
    required this.draft,
    required this.box,
  });

  final PageId page;
  final PageNote note;
  final PageEntry draft;
  final Object box;

  /// What it says of whose [draft] is, in [note]'s thread, by [agent].
  static String whoseOf(PageNote note, PageEntry draft, String? agent) {
    final what = switch (reviewDraftKindOf(note.first)) {
      ReviewDraftKind.line => 'your comment',
      ReviewDraftKind.summary => 'your summary',
      _ => 'your reply',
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
    return Semantics(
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
                  OwnClick(
                    child: IconButtonGhost(
                      glyph: Glyphs.edit,
                      label: 'Edit',
                      onPressed: () => ref
                          .read(threadBoxesProvider.notifier)
                          .edit(box, draft),
                    ),
                  ),
                  OwnClick(
                    child: IconButtonGhost(
                      glyph: Glyphs.trash,
                      label: 'Discard',
                      onPressed: () {
                        // Its box no longer edits it.
                        ref.read(threadBoxesProvider.notifier).doneEditing(box);
                        unawaited(
                          _reported(
                            ref
                                .read(backendProvider)
                                .discardDraft(page, note.id),
                            'while discarding a draft',
                          ),
                        );
                      },
                    ),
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
              child: MessageText(words, onPage: true),
            ),
          ],
        ),
      ),
    );
  }
}

/// Draft comment, under a thread's box (round 2's `.acts .chip2`): your
/// words in the box go with it, asking the agent for your words on GitHub,
/// and it reads Drafted, on its ground, once a draft stands, [drafted].
class DraftCommentChip extends StatelessWidget {
  const DraftCommentChip({
    super.key,
    required this.drafted,
    required this.onAsk,
  });

  final bool drafted;
  final VoidCallback onAsk;

  /// What it says, before a draft stands and after.
  static const label = 'Draft comment';
  static const draftedLabel = 'Drafted';

  @override
  Widget build(BuildContext context) {
    final palette = Palette.of(context);
    return Align(
      alignment: Alignment.centerLeft,
      child: OwnClick(
        child: Semantics(
          button: true,
          label: drafted ? draftedLabel : label,
          excludeSemantics: true,
          child: MouseRegion(
            cursor: SystemMouseCursors.click,
            child: GestureDetector(
              behavior: HitTestBehavior.opaque,
              onTap: onAsk,
              child: Container(
                height: 26,
                padding: const EdgeInsets.symmetric(horizontal: 9),
                decoration: BoxDecoration(
                  color: drafted ? palette.hoverRaised : null,
                  borderRadius: BorderRadius.circular(Radii.round),
                  border: drafted
                      ? null
                      : PixelBorder.allOf(context, color: palette.line2),
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  spacing: 5,
                  children: [
                    Glyph(
                      Glyphs.pullRequest,
                      size: 12,
                      color: drafted ? palette.ink : palette.ink2,
                    ),
                    Text(
                      drafted ? draftedLabel : label,
                      style: TextStyle(
                        fontSize: FontSizes.xs,
                        fontWeight: FontWeight.w500,
                        color: drafted ? palette.ink : palette.ink2,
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

/// GitHub's thread [thread] on the phone's sheet (round 2's pthread;
/// review.md, *The phone*): its head with Resolve, its lines as they
/// were, its comments, what's here only and its draft, as its card holds
/// them, then its box, the one
/// on the sheet, with Draft comment under it. What comes in opens in at
/// its end, as in the chat's thread; showing, its replies are read, while
/// the pane is on show ([OnShow]).
class SheetGitHubThread extends HookConsumerWidget {
  const SheetGitHubThread({
    super.key,
    required this.page,
    required this.thread,
  });

  final PageId page;
  final ReviewThread thread;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final panel = ref.read(sidePanelProvider.notifier);
    final note = thread.note;
    final unread = _useReplies(ref, page, note, shows: true);
    final ask = note == null ? null : footAskOf(ref, noteThread(page, note.id));
    final open = reviewThreadOpen(thread);
    // The open threads as the list has them, which ‹ and › step through,
    // your notes among them, as a note's sheet does ([SheetThread]).
    final listed = sheetThreadsOf(ref, page).open;
    final at = listed.indexWhere((each) => each.thread?.key == thread.key);
    final entries = [
      _GitHubHead(key: const ValueKey('on'), page: page, thread: thread),
      ?_quoteOf(ref, page, thread),
      ..._gitHubCommentsOf(ref, page, thread),
      ..._hereOnlyOf(context, ref, page, thread, unread: unread),
      if (_draftIn(note) case final draft?)
        ThreadDraft(
          key: const ValueKey('draft'),
          page: page,
          note: note!,
          draft: draft,
          box: threadBoxOf(page, thread),
        ),
    ];
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _SheetNav(
          onBack: () => panel.showOnPage(const PageList()),
          at: at < 0 ? null : (at, listed.length),
          resolved: open ? null : 'Resolved',
          onStep: (by) => panel.showOnPage(
            PageNoteShows(sheetKeyOf(listed[(at + by) % listed.length])),
          ),
        ),
        const SizedBox(height: _sheetGap),
        Flexible(
          child: FollowsFoot(
            entries: entries.length,
            // A chip of a chat's answers brings its newest reply into sight
            // (A236).
            toFoot: ask?.toFoot,
            onToFoot: ask?.onToFoot,
            calls: {
              for (final comment in thread.github!.comments)
                ('github', comment.id),
              if (note != null) ..._callsIn(note),
            },
            padding: const EdgeInsets.fromLTRB(
              _onSheetSide,
              _onSheetTop,
              _onSheetSide,
              0,
            ),
            child: Semantics(
              container: true,
              label: gitHubThreadLabelOf(thread),
              child: GlideColumn(gap: _entriesGap, children: entries),
            ),
          ),
        ),
        const SizedBox(height: 8),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: _onSheetSide),
          child: _NoteField(
            page: page,
            box: threadBoxOf(page, thread),
            note: note?.id,
            github: thread.github!.id,
            open: open,
            drafts: true,
            draft: _draftIn(note)?.id,
          ),
        ),
      ],
    );
  }
}

/// Resolves GitHub's thread [thread] on [page] here (S304; review.md, *A
/// GitHub thread*: "Resolve resolves it here and leaves GitHub's thread as
/// it is"): your note in it, begun with no words when there's none yet.
/// Once the server takes it, the margin or the sheet that showed it goes
/// back to the page's threads, as a note's Resolve does ([_resolveIn]).
/// One the server refuses is reported. Read through [container], as the
/// card that asked folds away meanwhile.
Future<void> _resolveHereIn(
  ProviderContainer container,
  PageId page,
  ReviewThread thread,
) => _reported(
  container.read(backendProvider).resolveHere(page, thread.github!.id).then((
    _,
  ) {
    final shown = container.read(sidePanelProvider).shownBesidePage;
    if (shown == PageNoteShows(thread.key) ||
        (thread.note != null && shown == PageNoteShows(thread.note!.id))) {
      container.read(sidePanelProvider.notifier).focusOnPage(const PageList());
    }
  }),
  'while resolving a thread',
);
