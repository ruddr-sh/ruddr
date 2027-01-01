part of 'page_pane.dart';

// A PR's review's threads with GitHub (A197; S258; review.md, *A GitHub
// thread*): each stands as two cards (A786; thread-apart/p1 A; page 154).
// GitHub's holds its comments and what goes there: the draft for GitHub that
// Draft comment asks for, or that you write, yours to edit or discard until
// Post review sends it. Under it, your talk with the agent, here only. Each
// card's box writes where it stands.

/// Where a new box on PR review [page]'s lines writes, as its switch has it
/// (S492; review-r6/p3 A), one choice for each of them: your last, the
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
      reportError(error, stack, "while choosing where a review's box writes");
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
    takesYou(key);
  }

  /// Takes you into the box known by [key], as it comes with its card.
  void takesYou(Object key) => state = {...state, key: KeysAsk()};
}

/// The cards of review [page]'s threads you opened with nothing in them yet, by
/// their boxes: your talk's by Ask, and GitHub's by Comment (A786). One stands
/// while you're in its thread, and is gone as you leave it
/// ([CardsOpened.leaves]), but where you wrote in it.
final cardsOpenedProvider =
    NotifierProvider.family<CardsOpened, Set<KeptBox>, PageId>(CardsOpened.new);

class CardsOpened extends Notifier<Set<KeptBox>> {
  CardsOpened(this.page);

  final PageId page;

  @override
  Set<KeptBox> build() => const {};

  /// Opens the card whose box is [box].
  void open(KeptBox box) {
    if (!state.contains(box)) state = {...state, box};
  }

  /// You left [thread], or Ruddr closes on it.
  void leaves(ReviewThread thread) {
    if (!ref.mounted) return;
    final its = {threadBoxOf(page, thread), gitHubBoxOf(page, thread)};
    if (state.any(its.contains)) state = state.difference(its);
  }
}

/// Your talks with the agent you folded to their heads, by what their cards are
/// known by ([talkCardOf]), each with the last the agent had said in it then:
/// one opens again as the agent says something new, or by your click, and is
/// kept while the app runs, as what you opened of a thread is
/// ([openedLinesProvider]).
final talkFoldsProvider = NotifierProvider<TalkFolds, Map<Object, String?>>(
  TalkFolds.new,
);

class TalkFolds extends Notifier<Map<Object, String?>> {
  @override
  Map<Object, String?> build() => const {};

  void fold(Object talk, String? said) => state = {...state, talk: said};

  void open(Object talk) {
    if (state.containsKey(talk)) state = {...state}..remove(talk);
  }
}

/// [words], [who]'s, quoted as Markdown, with whose they are, and a line
/// after it to write under it.
String quotedOf(String who, String words) =>
    '${['> @$who:', for (final line in words.trim().split('\n')) '> $line'.trimRight()].join('\n')}\n\n';

/// The key the box of [thread]'s talk with the agent keeps its words by, on
/// [page], by the thread's own ([ReviewThread.key]), GitHub's thread's even
/// before your note in it begins, so that what you wrote stays as it does. One
/// that can stand on GitHub has two boxes, this and GitHub's ([gitHubBoxOf]).
KeptBox threadBoxOf(PageId page, ReviewThread thread) => thread.onGitHub
    ? _threadBox(page, 'talk', thread)
    : replyDraft(page, thread.key);

/// The key the box of [thread]'s card of GitHub's keeps its words by, on [page].
KeptBox gitHubBoxOf(PageId page, ReviewThread thread) =>
    _threadBox(page, 'github', thread);

KeptBox _threadBox(PageId page, String of, ReviewThread thread) =>
    PlaceBox(DraftPlace.page(page, '$of:${thread.key}'));

/// The key the box of your note [note]'s card keeps its words by, on
/// [page]: its thread's ([threadBoxOf]), GitHub's when it's in one of
/// GitHub's threads, whether or not the review has read that thread yet,
/// so that what you write in it stays as GitHub's part of the review comes
/// or goes.
KeptBox noteBoxOf(PageId page, PageNote note) =>
    threadBoxOf(page, ReviewThread.ofNote(note));

/// The keys the one box of [thread], on [page], went by before it had two
/// (A786), and by GitHub's thread that its comment made, as a single comment's
/// did before A724; none for a thread with one box still.
List<KeptBox> _boxesBefore(PageId page, ReviewThread thread) => !thread.onGitHub
    ? const []
    : [
        replyDraft(page, thread.key),
        if (thread.note case final note? when note.first.github == null)
          if (gitHubThreadOf(note) case final made?)
            replyDraft(page, gitHubThreadKey(made)),
      ];

/// The key of the box of the thread that [first], a new note of yours on its way
/// again after a restart ([goingNote]), begins on [page] ([noteBoxOf]).
KeptBox goingNoteBox(PageId page, PageEntry first) => noteBoxOf(
  page,
  PageNote(
    id: first.id!,
    first: first,
    thread: [first],
    standing: Standing.waiting,
  ),
);

/// Brings what you'd begun in [thread]'s one box, on [page], as it was before
/// (A786), to your talk with the agent. That box kept by its thread what you wrote,
/// and whom it was for by the review alone, as you chose last in any thread of it:
/// words of yours never come to stand in GitHub's box by a guess, one press from
/// everyone who reads it, where GitHub's in your talk are yours to copy over. What's
/// kept under a name from before, on this device and the server, is that box's own.
/// The first of your devices to show it moves it, and the others are told
/// ([DraftSync.moves]).
void _useBoxesAsNamed(WidgetRef ref, PageId page, ReviewThread thread) {
  final into = threadBoxOf(page, thread);
  final begun = [
    for (final box in _boxesBefore(page, thread))
      if (_watchesHeld(ref, box)) box,
  ];
  final context = useContext();
  useEffect(() {
    if (begun.isEmpty) return null;
    // After the frame, as no box changes while what shows it is built.
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!context.mounted) return;
      for (final box in begun) {
        ref.read(draftSyncProvider).moves(box, into);
      }
    });
    return null;
  }, [into, begun.length]);
}

/// Whether the box known by [box] holds words of yours, or a picture alone,
/// which no words of it place; what watches it builds as that turns.
bool _watchesHeld(WidgetRef ref, KeptBox box) {
  final writes = ref.watch(
    composerDraftsProvider.select((all) => (all[box] ?? '').trim().isNotEmpty),
  );
  final shows = ref.watch(
    composerImagesProvider.select(
      (all) => all[box]?.any((it) => it.loose) ?? false,
    ),
  );
  return writes || shows;
}

/// What [thread]'s lines are called on its head and its folded line
/// (round 4's `.th-h`): `Lines 193–198`, or `Line 12`, where GitHub places
/// them now, or [now], where your note's stand while GitHub has none of it;
/// else as written, outdated, or The file.
String gitHubLinesLabel(ReviewThread thread, {CodeLines? now}) {
  final github = thread.github;
  final lines = switch (github) {
    final github? when !github.outdated && github.line != null => (
      first: github.startLine ?? github.line!,
      last: github.line!,
    ),
    null when now != null => (first: now.first, last: now.last),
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
    (:final first, :final last) => linesNamed(first, last),
  };
  return github?.outdated ?? false ? '$named · outdated' : named;
}

/// Who resolved [thread] on GitHub, [of] telling you from everyone else:
/// "Resolved by you on GitHub".
String resolvedOnGitHubLabel(ReviewGitHubThread thread, ReviewGitHub? of) =>
    switch (thread.resolvedBy) {
      final who? =>
        'Resolved by ${of?.isYou(who) ?? false ? 'you' : who} on GitHub',
      null => resolvedOnGitHub,
    };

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
/// folded, as a note's ([NoteFold]). One resolved on GitHub says that alone, by
/// whom, and how much was said in it (page 156's `.oc.res`). A click opens it,
/// [onOpen].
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
    final drafted = reviewThreadDrafted(thread, of);
    if (github.resolved && !drafted) {
      return ThreadFoldLine(
        label: gitHubThreadLabelOf(thread),
        onOpen: onOpen,
        children: [
          Glyph(Glyphs.check, size: 14, color: palette.ink2),
          Text(
            gitHubLinesLabel(thread),
            style: TextStyle(fontWeight: FontWeight.w600, color: palette.ink),
          ),
          const GitHubTag(),
          Expanded(
            child: Text(
              [
                resolvedOnGitHubLabel(github, of),
                if (github.comments.isNotEmpty)
                  countLabel(github.comments.length, 'comment'),
              ].join(' · '),
              style: TextStyle(color: palette.ink3),
            ),
          ),
          Glyph(Glyphs.chevronRight, size: 14, color: palette.ink3),
        ],
      );
    }
    return ThreadFoldLine(
      label: gitHubThreadLabelOf(thread),
      onOpen: onOpen,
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
              GitHubFace(login: comment.who, url: comment.avatarUrl, size: 16),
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
                    onGitHub: true,
                  ),
                ],
              ),
              style: TextStyle(color: palette.ink3),
            ),
            null => const SizedBox.shrink(),
          },
        ),
        if (drafted)
          const DraftChip()
        else
          ?ThreadEnd.folded(says, open: open, resolved: resolvedHereLabel),
        if (!open) ?GitHubThreadTick.of(context, page, thread),
      ],
    );
  }
}

/// A thread of a PR's review that is on GitHub, or can stand there
/// ([standsSo]), as its two cards (A786; review.md, *GitHub's thread and your
/// talk stand as two cards*; page 154): GitHub's over your talk's with the agent,
/// set in and joined to it, so that what everybody reads there is never taken for
/// what only you two say. Each opens or folds away in place as it comes or goes
/// (motion.md):
/// - GitHub's ([GitHubThreadCard]) while GitHub has or gets something of it: a
///   comment, one of yours that went from here, or your draft; or opened by
///   Comment on your talk's head.
/// - Your talk's ([NoteCard.talk]) while something is said in it; or opened by
///   Ask on GitHub's head, or by Ask about it on a comment, which quotes that into
///   its box.
///
/// One you opened so, with nothing written in it, goes as you leave the thread
/// ([cardsOpenedProvider]). It's one thread still: one Resolve, at the first
/// card's head; [focused] while you're in it, both cards in their ring, a click
/// on either, [onOpen], putting you in it, and one on the first card's head taking
/// [onHead]. Its agent's replies are read once each has shown, as long as the pane
/// is on show ([NoteCard.readsWhenSeen]). In a card's box each, [boxed], or whole
/// on the phone's sheet, one under the other ([_CardsOnSheet]).
class ReviewThreadCards extends HookConsumerWidget {
  const ReviewThreadCards({
    super.key,
    required this.page,
    required this.thread,
    this.focused = true,
    this.raised = false,
    this.boxed = true,
    this.onOpen,
    this.onHead,
  });

  final PageId page;
  final ReviewThread thread;
  final bool boxed;
  final bool focused;
  final bool raised;
  final VoidCallback? onOpen;
  final VoidCallback? onHead;

  /// Whether [thread] stands as these: GitHub's, or your note that can go there,
  /// in the review of a PR, [ofPull].
  static bool standsSo(
    ReviewThread thread, {
    required bool Function() ofPull,
  }) => thread.github != null || thread.onGitHub && ofPull();

  /// How far your talk's card is set in under GitHub's, and stands from it; and
  /// from it on the sheet, where it isn't set in (page 154's `.oc.talk`).
  static const _setIn = 24.0;
  static const _under = 9.0;
  static const _onSheet = 14.0;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final note = thread.note;
    _useBoxesAsNamed(ref, page, thread);
    final talkBox = threadBoxOf(page, thread);
    final gitHubBox = gitHubBoxOf(page, thread);
    final talkCard = talkCardOf(page, thread);
    final opened = focused
        ? ref.watch(cardsOpenedProvider(page))
        : const <KeptBox>{};
    final inTalk = _watchesHeld(ref, talkBox);
    final forGitHub = _watchesHeld(ref, gitHubBox);
    final closed = _closedReview(ref, page);
    final (:seen, :onSeen) = _useSeen();
    final unread = _useReplies(
      ref,
      page,
      note,
      shows: true,
      seesAll:
          !boxed || note == null || note.unreadReplies.every(seen.contains),
    );
    final (:toFoot, :onToFoot) = note == null
        ? (toFoot: null, onToFoot: null)
        : footAskOf(ref, noteThread(page, note.id));
    final folds = ref.watch(
      talkFoldsProvider.select(
        (folds) => folds.containsKey(talkCard) ? (said: folds[talkCard]) : null,
      ),
    );
    final outside =
        thread.github == null &&
        note != null &&
        ref.watch(
          reviewShownProvider(
            page,
          ).select((review) => offGitHub(note, review.value)),
        );
    // One that stands by what you're writing in it stays though you empty its
    // box, until you leave the thread.
    useEffect(() {
      if (!focused || !inTalk && !forGitHub) return null;
      scheduleMicrotask(() {
        if (!context.mounted) return;
        final cards = ref.read(cardsOpenedProvider(page).notifier);
        if (inTalk) cards.open(talkBox);
        if (forGitHub) cards.open(gitHubBox);
      });
      return null;
    }, [focused, inTalk, forGitHub]);
    // Each box goes on as it stands, your cursor in it, as its card moves into
    // the sheet's one scroll ([_CardsOnSheet]).
    final gitHubField = useMemoized(GlobalKey.new);
    final talkField = useMemoized(GlobalKey.new);
    final chat = ref.watch(agentPageProvider(page).select((row) => row?.chat));
    final said = note == null
        ? _goingIn(
            ref,
            talkBox,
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
            drafts: !closed,
            onSeen: boxed ? onSeen : null,
          );
    final draft = _draftIn(note);
    final talks = note == null || note.thread.any(_talksIn)
        ? said.isNotEmpty
        : said.any((entry) => entry.note != null);
    final asked = talks || inTalk || opened.contains(talkBox);
    final onGitHub =
        thread.github != null ||
        draft != null ||
        forGitHub ||
        opened.contains(gitHubBox) ||
        (note?.thread.any((entry) => entry.kind == PageEntryKind.posted) ??
            false) ||
        // A comment of yours whose draft went, with nothing said beside it.
        !asked && thread.kind == ReviewBox.comment;
    final talking = asked || !onGitHub;
    // Folded, until the agent says something new or a chip goes to its answer.
    final folded =
        onGitHub &&
        folds != null &&
        toFoot == null &&
        folds.said == _lastSaid(note);
    void opens(KeptBox box) {
      ref.read(cardsOpenedProvider(page).notifier).open(box);
      ref.read(threadBoxesProvider.notifier).takesYou(box);
    }

    void asksAbout(String who, String words) {
      ref.read(talkFoldsProvider.notifier).open(talkCard);
      ref.read(cardsOpenedProvider(page).notifier).open(talkBox);
      ref.read(threadBoxesProvider.notifier).quote(talkBox, who, words);
    }

    final comments = _gitHubsOf(ref, page, thread, onAskAbout: asksAbout);
    final code = CardInCode.maybeOf(context);
    Widget inRow(int part, Widget card, {bool folds = false}) =>
        code?.forPart(part, folds: folds, child: card) ?? card;
    final gitHub = !onGitHub
        ? null
        : inRow(
            0,
            GitHubThreadCard(
              page: page,
              thread: thread,
              field: gitHubField,
              comments: comments,
              draft: draft,
              unread: unread,
              onSeen: boxed ? onSeen : null,
              // What resolved it, with nothing said here to stand under.
              under: talking ? const [] : said,
              writes: !closed,
              begun: forGitHub,
              toFoot: talking ? null : toFoot,
              onToFoot: onToFoot,
              focused: focused,
              raised: raised,
              boxed: boxed,
              onOpen: onOpen,
              onHead: onHead,
              onAsk: talking ? null : () => opens(talkBox),
            ),
          );
    final talk = !talking
        ? null
        : inRow(
            1,
            folds: onGitHub,
            NoteCard.talk(
              page: page,
              thread: thread,
              field: talkField,
              said: said,
              unread: unread,
              toFoot: toFoot,
              onToFoot: onToFoot,
              draft: draft,
              drafts: !closed,
              outside: outside,
              under: onGitHub,
              folded: folded,
              focused: focused,
              raised: raised,
              boxed: boxed,
              onFocus: onOpen ?? () {},
              onHead: !onGitHub
                  ? onHead
                  : folded
                  ? () => ref.read(talkFoldsProvider.notifier).open(talkCard)
                  : () => ref
                        .read(talkFoldsProvider.notifier)
                        .fold(talkCard, _lastSaid(note)),
              onComment: onGitHub || closed ? null : () => opens(gitHubBox),
            ),
          );
    final motion = Motion.of(context);
    Widget cards({required Widget? gitHub, required Widget? talk}) => Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Fold(fades: true, cutsOpen: false, child: gitHub),
        Fold(
          fades: true,
          cutsOpen: false,
          child: talk == null
              ? null
              : AnimatedPadding(
                  duration: motion.medium,
                  curve: Motion.curve,
                  padding: switch (gitHub) {
                    null => EdgeInsets.zero,
                    _ when boxed => const EdgeInsets.only(
                      left: _setIn,
                      top: _under,
                    ),
                    _ => const EdgeInsets.only(top: _onSheet),
                  },
                  child: !boxed
                      ? talk
                      : Stack(
                          clipBehavior: Clip.none,
                          children: [
                            Positioned(
                              left: _Joined.left,
                              top: _Joined.top,
                              child: ShownFade(
                                shown: gitHub != null,
                                child: const _Joined(),
                              ),
                            ),
                            talk,
                          ],
                        ),
                ),
        ),
      ],
    );
    return _withSuggested(
      ref,
      page,
      thread,
      boxed
          ? cards(gitHub: gitHub, talk: talk)
          : _CardsOnSheet(
              gitHub: gitHub,
              talk: talk,
              scroll: ({required gitHub, required talk}) => FollowsFoot(
                // What comes in either card, by that card's own rule, and the
                // card itself with what it holds: the second opening over the
                // one you write in leaves its box at the foot, where it stood.
                entries:
                    (gitHub == null
                        ? 0
                        : 1 + comments.length + (draft == null ? 0 : 1)) +
                    (talk == null ? 0 : 1 + said.length),
                calls: {
                  ..._gitHubCallsIn(thread),
                  if (note != null) ..._callsIn(note),
                },
                said: {..._gitHubYoursIn(comments, draft), ...yoursAmong(said)},
                sends: sendsFrom(ref, talkBox),
                opensAtFoot: true,
                toFoot: toFoot,
                onToFoot: onToFoot,
                child: cards(gitHub: gitHub, talk: talk),
              ),
            ),
    );
  }

  /// Whether [entry] is said in your talk, rather than of the thread, as what
  /// resolved it is.
  static bool _talksIn(PageEntry entry) =>
      _drawnIn(entry) && entry.kind != PageEntryKind.resolve;

  /// The last its agent said in [note]'s thread, by its id; null for nothing.
  static String? _lastSaid(PageNote? note) => note?.thread
      .where(
        (entry) =>
            entry.kind == PageEntryKind.reply ||
            entry.kind == PageEntryKind.agentNote,
      )
      .lastOrNull
      ?.id;
}

/// A thread's cards on the phone's sheet ([ReviewThreadCards]): one alone as a
/// thread stands there, its head and its box in sight as its words scroll; and
/// [gitHub]'s and your [talk]'s one under the other in one [scroll], each with its
/// box at its own foot, kept whole in sight over the keyboard while you write in
/// it ([CardCarried]). The second opens in place in that scroll, which they keep
/// from then on.
class _CardsOnSheet extends HookWidget {
  const _CardsOnSheet({
    required this.gitHub,
    required this.talk,
    required this.scroll,
  });

  final Widget? gitHub;
  final Widget? talk;
  final Widget Function({required Widget? gitHub, required Widget? talk})
  scroll;

  @override
  Widget build(BuildContext context) {
    final both = gitHub != null && talk != null;
    final one = useRef<({bool gitHub, bool talk})?>(null);
    final carries = useState(both);
    // The one that stood goes into the scroll as it is, and the other opens
    // there from the next frame on.
    final comes = both && !carries.value;
    useEffect(() {
      if (!comes) return null;
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (context.mounted) carries.value = true;
      });
      return null;
    }, [comes]);
    if (!comes) one.value = (gitHub: gitHub != null, talk: talk != null);
    if (!both && !carries.value) return (gitHub ?? talk)!;
    return LayoutBuilder(
      builder: (context, room) {
        Widget? carried(Widget? card, {required bool stood}) =>
            card == null || comes && !stood
            ? null
            : CardCarried(view: room.maxHeight, child: card);
        return scroll(
          gitHub: carried(gitHub, stood: one.value!.gitHub),
          talk: carried(talk, stood: one.value!.talk),
        );
      },
    );
  }
}

/// What joins your talk's card to GitHub's over it (page 154's
/// `.oc.talk::before`): a line down from that one's foot, round a card's corner,
/// to this one's side.
class _Joined extends StatelessWidget {
  const _Joined();

  static const left = -16.0;
  static const top = -10.0;
  static const _size = Size(13, 27);

  @override
  Widget build(BuildContext context) => IgnorePointer(
    child: CustomPaint(
      size: _size,
      painter: _JoinedPainter(Palette.of(context).line2),
    ),
  );
}

class _JoinedPainter extends CustomPainter {
  const _JoinedPainter(this.colour);

  final Color colour;

  static const _width = 1.5;
  static const _corner = Radius.circular(Radii.card);

  @override
  void paint(Canvas canvas, Size size) {
    const half = _width / 2;
    canvas.drawPath(
      Path()
        ..moveTo(half, 0)
        ..lineTo(half, size.height - _corner.y)
        ..arcToPoint(
          Offset(_corner.x, size.height - half),
          radius: _corner - const Radius.circular(half),
          clockwise: false,
        )
        ..lineTo(size.width, size.height - half),
      Paint()
        ..color = colour
        ..style = PaintingStyle.stroke
        ..strokeWidth = _width,
    );
  }

  @override
  bool shouldRepaint(_JoinedPainter old) => old.colour != colour;
}

/// GitHub's card of [thread] (round 4's `.th-card` with `.th-h`; A197; page
/// 154's `.oc.gh`), the one card a note's is ([MarginThreadCard],
/// [ThreadCardBody]), in GitHub's blue: its head, GitHub's mark, its lines and
/// GitHub's tag ([_GitHubHead]); its lines as they were, once outdated or alone
/// ([_quoteOf]); what's on GitHub ([_gitHubsOf]), each earlier comment a line; and
/// at its foot its box, which writes your reply into your review ([_NoteField]),
/// or, in the box's place, your reply as it waits for Post review, whoever wrote
/// it ([PendingReply]), which Edit turns into the box. The box stands under that
/// one while it holds words you had [begun] there.
///
/// A note of yours that has nothing on GitHub yet has it too, once it's begun:
/// your comment on the note's lines.
class GitHubThreadCard extends HookConsumerWidget {
  const GitHubThreadCard({
    super.key,
    required this.page,
    required this.thread,
    this.field,
    required this.comments,
    required this.draft,
    required this.unread,
    this.onSeen,
    this.under = const [],
    this.toFoot,
    this.onToFoot,
    this.writes = true,
    this.begun = false,
    this.focused = true,
    this.raised = false,
    this.boxed = true,
    this.onOpen,
    this.onHead,
    this.onAsk,
  });

  final PageId page;
  final ReviewThread thread;

  /// Its box's own key.
  final Key? field;

  /// What's on GitHub in its thread, as it's drawn ([_gitHubsOf]).
  final List<CardEntry> comments;

  /// Your reply, or your comment, that waits for Post review; null for none.
  final PageEntry? draft;

  /// The entries of its thread you haven't read, and what's told of each once
  /// it has shown ([_SeenIn]).
  final Set<String> unread;
  final ValueChanged<String>? onSeen;

  /// What stands at its thread's end that your talk's card would, as what
  /// resolved it; and an ask that brings its newest into sight
  /// ([ThreadCardBody.toFoot]).
  final List<CardEntry> under;
  final int? toFoot;
  final ValueChanged<int>? onToFoot;

  /// Whether it has a box: none in a closed review, which posts nothing.
  final bool writes;
  final bool begun;

  /// Whether it stands in a card's box, or whole on the phone's sheet
  /// itself ([SheetThread]).
  final bool boxed;

  final bool focused;
  final bool raised;
  final VoidCallback? onOpen;
  final VoidCallback? onHead;

  /// What Ask at its head does, while your talk's card doesn't stand.
  final VoidCallback? onAsk;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final note = thread.note;
    final draft = this.draft;
    final into = gitHubBoxOf(page, thread);
    final editing = useNoteDraftEdit(ref, page, note, into: into);
    final box = writes && editing == null && (draft == null || begun);
    return MarginThreadCard(
      label: gitHubThreadLabelOf(thread),
      // In GitHub's blue, as a comment's lines are (review-r6/p3 A).
      edge: Palette.of(context).github,
      look: ThreadCardLook.whole,
      focused: focused,
      raised: raised,
      boxed: boxed,
      onOpen: onOpen ?? () {},
      line: const SizedBox.shrink(),
      body: ThreadCardBody(
        padding: boxed
            ? ThreadCardBody.notePadding
            : ThreadCardBody.sheetPadding,
        head: _GitHubHead(
          page: page,
          thread: thread,
          box: editing ?? (box ? into : null),
          onAsk: onAsk,
        ),
        onHead: onHead,
        toFoot: toFoot,
        onToFoot: onToFoot,
        thread: gitHubCardOf(page, thread),
        inIt: focused,
        news: {
          if (draft != null && unread.contains(draft.id))
            const ValueKey('draft'),
        },
        before: [?_quoteOf(ref, page, thread)],
        entries: [
          ...comments,
          ...under,
          if (draft != null)
            CardEntry(
              _SeenIn(
                key: const ValueKey('draft'),
                reply: draft.id,
                unread: unread,
                onSeen: onSeen,
                child: PendingReply(page: page, note: note!, draft: draft),
              ),
              stands: true,
            ),
        ],
        said: _gitHubYoursIn(comments, draft),
        calls: _gitHubCallsIn(thread),
        sends: sendsFrom(ref, into),
        box: !box
            ? (begun && editing != null ? const _BoxAway() : null)
            : _NoteField.onGitHub(
                key: field,
                page: page,
                box: into,
                note: note?.id,
                github: thread.github?.id,
                replies: comments.isNotEmpty,
                under: draft,
              ),
      ),
    );
  }
}

/// Yours in GitHub's card, by the keys it draws them by ([FollowsFoot.said]):
/// those of its [comments], and the reply that waits for Post, its [draft],
/// whoever wrote it.
Set<Object> _gitHubYoursIn(List<CardEntry> comments, PageEntry? draft) => {
  ...yoursAmong(comments),
  if (draft != null) (draft.kind, draft.id),
};

/// Those of GitHub's comments in [thread] that call you, by the keys its card
/// draws them by ([FollowsFoot.calls]): but a comment of yours that came from
/// here, which is no news as GitHub's.
Set<Object> _gitHubCallsIn(ReviewThread thread) {
  final posts = _postsIn(thread.note);
  return {
    for (final comment
        in thread.github?.comments ?? const <ReviewGitHubComment>[])
      if (!posts.containsKey(comment.id)) ('github', comment.id),
  };
}

/// GitHub's card's head (round 4's `.th-h`; page 154's `.oh.g`): GitHub's mark,
/// its lines and GitHub's tag; Ask, which opens your talk with the agent under it,
/// while that doesn't stand; Preview of its [box]; and ✓ while its thread is
/// open, which resolves it on GitHub, or here alone where GitHub doesn't let
/// you ([gitHubThreadResolve]), taking its own click, as a note's Resolve
/// ([ResolveButton]); on one resolved on GitHub, what opens it there again.
/// Short of room beside its actions, as in the side panel, GitHub's tag gives
/// way first, its mark saying it already, then On its way, or Resolved here,
/// which its mark's tip says instead; its lines stay whole, and where they can't
/// beside Ask, that takes a row of its own ([ChoiceHead]; L551).
class _GitHubHead extends ConsumerWidget {
  const _GitHubHead({
    required this.page,
    required this.thread,
    required this.box,
    required this.onAsk,
  });

  final PageId page;
  final ReviewThread thread;

  /// The box its Preview shows the words of: its own, or its draft's while you
  /// edit that; null while neither stands.
  final KeptBox? box;
  final VoidCallback? onAsk;

  /// Its mark's size, and the room between its words.
  static const _mark = 14.0;
  static const _gap = 8.0;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final palette = Palette.of(context);
    final github = thread.github;
    final note = thread.note;
    final late = ref.watch(
      pageThreadLateProvider((page, github?.id ?? note!.id)),
    );
    final mark = Glyph(Glyphs.pullRequest, size: _mark, color: palette.ink3);
    final label = gitHubLinesLabel(
      thread,
      now: github != null
          ? null
          : ref.watch(
              reviewShownProvider(
                page,
              ).select((review) => reviewThreadLinesOf(thread, review.value)),
            ),
    );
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
    // How it stands, but for resolved on GitHub, which opens it again there.
    final stands = late
        ? ThreadEnd.lateLabel
        : github != null && !github.resolved && !reviewThreadOpen(thread)
        ? resolvedHereLabel
        : null;
    final said = stands == null
        ? null
        : Text(
            stands,
            style: TextStyle(fontSize: FontSizes.xs, color: palette.ink3),
          );
    Widget row(List<Widget> children) =>
        Row(mainAxisSize: MainAxisSize.min, spacing: _gap, children: children);
    final least = row([
      if (stands != null)
        Tip(tip: stands, onPhoneTap: true, child: mark)
      else
        mark,
      Flexible(child: lines),
    ]);
    final title = WholeOrElse(
      between: false,
      whole: row([mark, lines, const GitHubTag(), ?said]),
      instead: said == null
          ? least
          : WholeOrElse(
              between: false,
              whole: row([mark, lines, said]),
              instead: least,
            ),
    );
    final box = this.box;
    final onAsk = this.onAsk;
    return CardHead.beside(
      title: title,
      titleWhole: _mark + _gap + lineWidthOf(context, label, style: labelled),
      choice: onAsk == null
          ? null
          : OpensCard.askIn(context, ref, page, onPressed: onAsk),
      after: [
        if (box != null) PreviewToggle(box: box),
        ?switch (github) {
          // Your comment on its way there, of which GitHub has nothing yet.
          null when reviewThreadOpen(thread) => ResolveButton(
            onResolve: () => unawaited(
              _resolveIn(
                ProviderScope.containerOf(context, listen: false),
                page,
                note!.id,
                PageShowingScope.of(context, ref),
              ),
            ),
          ),
          null => null,
          ReviewGitHubThread(resolved: true, :final canMove, :final id) =>
            canMove
                ? IconButtonGhost(
                    glyph: Glyphs.bringBack,
                    label: openOnGitHubLabel,
                    onPressed: () =>
                        ref.read(pageActionsProvider).openOnGitHub(page, id),
                  )
                : null,
          _ => switch (gitHubThreadResolve(
            ProviderScope.containerOf(context, listen: false),
            page,
            thread,
          )) {
            (:final label, :final onResolve) => ResolveButton(
              label: label,
              onResolve: onResolve,
            ),
            null => null,
          },
        },
      ],
    );
  }
}

/// Your talk with the agent's card's head, under GitHub's (page 154's `.oh.t`):
/// "Your talk" and Here only, its agent's face and name on its own words alone
/// (L770), with Preview of its [box] while that shows; or, [folded], its one
/// line: the agent's face, You and its name, how much was [said], and when the
/// last came. One gives way to the other as the card folds under it. At its end
/// stands what says that a click on the head folds it, or opens it again, itself
/// a button. Short of room, its tag gives way first, then its name is cut.
class _TalkHead extends HookConsumerWidget {
  const _TalkHead({
    required this.page,
    required this.said,
    required this.box,
    required this.folded,
    required this.onFold,
  });

  final PageId page;
  final List<CardEntry> said;
  final KeptBox? box;
  final bool folded;
  final VoidCallback onFold;

  /// What its arrow says it does.
  static const foldLabel = 'Fold';
  static const openLabel = 'Open';

  /// What it's called, open.
  static const openName = 'Your talk';

  static const _gap = 8.0;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final palette = Palette.of(context);
    final chat = ref.watch(agentPageProvider(page).select((row) => row?.chat));
    final agent = chat == null ? null : ref.watch(agentNameProvider(chat));
    final notes = [for (final entry in said) ?entry.note];
    final last = notes.lastOrNull?.bubble.blocks.last.at;
    final now = useTime(
      ref.watch(clockProvider),
      (now) => last == null ? null : stampLabelChanges(last, now),
    );
    Widget named(String name) => Text(
      name,
      maxLines: 1,
      softWrap: false,
      overflow: TextOverflow.ellipsis,
      style: TextStyle(
        fontSize: FontSizes.s,
        fontWeight: FontWeight.w600,
        color: palette.ink,
      ),
    );
    // Heard the same in both, as it's one talk.
    Widget heard(Widget title) => Semantics(
      label: talkHeard(agent),
      excludeSemantics: true,
      child: title,
    );
    final box = this.box;
    final head = folded
        ? CardHead(
            lead: chat == null ? null : NoteFace(chat: chat),
            title: heard(named(talkWith(agent))),
            stands: last == null
                ? null
                : Text(
                    '${countLabel(notes.length, 'note')} · '
                    '${stampLabel(last, now, Hours.of(context))}',
                    style: TextStyle(
                      fontSize: FontSizes.xs,
                      color: palette.ink3,
                    ),
                  ),
          )
        : CardHead(
            title: heard(
              WholeOrElse(
                between: false,
                whole: Row(
                  mainAxisSize: MainAxisSize.min,
                  spacing: _gap,
                  children: [named(openName), const HereOnlyTag()],
                ),
                instead: named(openName),
              ),
            ),
            actions: [if (box != null) PreviewToggle(box: box)],
          );
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      spacing: _gap,
      children: [
        // Over the fold's own time, taller with the phone's text as it folds.
        Expanded(
          child: CardShift(
            glidesOn: folded,
            child: KeyedSubtree(key: ValueKey(folded), child: head),
          ),
        ),
        SizedBox(
          height: CardHead.heightIn(context),
          child: Center(
            child: AnimatedRotation(
              turns: folded ? 0 : .25,
              duration: Motion.of(context).medium,
              curve: Motion.curve,
              child: IconButtonGhost(
                glyph: Glyphs.chevronRight,
                label: folded ? openLabel : foldLabel,
                onPressed: onFold,
              ),
            ),
          ),
        ),
      ],
    );
  }
}

/// What your talk with [agent] is called: its name, or its agent's with none
/// there yet; and as a screen reader hears it, open or folded.
String talkWith(String? agent) => 'You and ${agent ?? 'its agent'}';
String talkHeard(String? agent) =>
    'Your talk with ${agent ?? 'its agent'}, here only';

/// A button at a thread's card's head that opens the other card beside it (page
/// 154's `.hb`), a dot in that one's colour before its words: Ask, which opens
/// your talk with the agent under GitHub's, and Comment, which opens GitHub's over
/// your talk's.
class OpensCard extends StatelessWidget {
  const OpensCard({
    super.key,
    required this.label,
    required this.kind,
    this.why,
    required this.onPressed,
  });

  final String label;

  /// Whose colour it wears: the card's it opens.
  final ReviewBox kind;

  /// Why it does nothing now, its tip, faded: GitHub takes a comment on none of
  /// the note's lines (A723). Null while it opens the card.
  final String? why;
  final VoidCallback onPressed;

  /// What each says.
  static String askLabel(String? agent) => 'Ask ${agent ?? 'its agent'}';
  static const commentLabel = 'Comment';

  static const _dot = 6.0;
  static const _gap = 6.0;

  /// Ask on [page], as a card's head lays it out.
  static HeadChoice askIn(
    BuildContext context,
    WidgetRef ref,
    PageId page, {
    required VoidCallback onPressed,
  }) {
    final chat = ref.watch(agentPageProvider(page).select((row) => row?.chat));
    final agent = chat == null ? null : ref.watch(agentNameProvider(chat));
    return OpensCard(
      label: askLabel(agent),
      kind: ReviewBox.note,
      onPressed: onPressed,
    )._in(context);
  }

  /// Comment, as a card's head lays it out.
  static HeadChoice commentIn(
    BuildContext context, {
    required bool outside,
    required VoidCallback onPressed,
  }) => OpensCard(
    label: commentLabel,
    kind: ReviewBox.comment,
    why: outside ? nearAChange : null,
    onPressed: onPressed,
  )._in(context);

  HeadChoice _in(BuildContext context) {
    final whole = Button.widthOf(context, label, small: true) + _dot + _gap;
    return (tabs: this, whole: whole, least: whole);
  }

  @override
  Widget build(BuildContext context) {
    final button = Button(
      label: label,
      face: KindDot(colour: kindColourOf(kind, Palette.of(context))),
      small: true,
      onPressed: why == null ? onPressed : null,
    );
    return OwnClick(
      child: switch (why) {
        final why? => Tip(tip: why, onPhoneTap: true, child: button),
        null => button,
      },
    );
  }
}

/// A kind's dot, before a word of its (page 154's `.hb i` and `.tag i`).
class KindDot extends StatelessWidget {
  const KindDot({super.key, required this.colour});

  final Color colour;

  static const size = 6.0;

  @override
  Widget build(BuildContext context) => SizedBox.square(
    dimension: size,
    child: DecoratedBox(
      decoration: BoxDecoration(shape: BoxShape.circle, color: colour),
    ),
  );
}

/// What a thread's card says of where it is, at its head after its name (page
/// 154's `.tag`): [label], after a dot in [colour].
class _CardTag extends StatelessWidget {
  const _CardTag({required this.label, required this.colour});

  final String label;
  final Color colour;

  @override
  Widget build(BuildContext context) {
    final palette = Palette.of(context);
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
      decoration: ControlDecoration(color: palette.hoverRaised),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        spacing: 5,
        children: [
          KindDot(colour: colour),
          Text(
            label,
            style: TextStyle(
              fontSize: FontSizes.xs,
              fontWeight: FontWeight.w500,
              height: 1.2,
              color: palette.ink2,
            ),
          ),
        ],
      ),
    );
  }
}

/// GitHub, on GitHub's card's head (round 4's `.gh-tag`).
class GitHubTag extends StatelessWidget {
  const GitHubTag({super.key});

  @override
  Widget build(BuildContext context) =>
      _CardTag(label: 'GitHub', colour: Palette.of(context).github);
}

/// Here only, on your talk's card's head: none of it is on GitHub.
class HereOnlyTag extends StatelessWidget {
  const HereOnlyTag({super.key});

  static const label = 'Here only';

  @override
  Widget build(BuildContext context) =>
      _CardTag(label: label, colour: Palette.of(context).kind3);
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
  static const opens = GitHubDoor.label;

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
        onPressed: () => openOutside(ref, Uri.parse(url)),
        child: mark,
      ),
    );
  }
}

/// Open on GitHub, among a comment's actions there: it opens it, at [url].
MessageAction _opensOnGitHub(WidgetRef ref, String url) => MessageAction(
  glyph: Glyphs.external,
  label: GitHubDoor.label,
  also: GitHubDoor.glancesIn(ref.context),
  iconAlone: true,
  onPressed: () => openOutside(ref, Uri.parse(url)),
);

/// Ask about it, among a comment's actions: your talk with the agent quotes it.
MessageAction _asksAbout(VoidCallback onPressed) => MessageAction(
  glyph: Glyphs.quote,
  label: 'Ask about it',
  onPressed: onPressed,
);

/// A comment of yours that Post review sent from its note's thread (S258), as
/// [posted] tells of it, on [page], where its draft stood from the press on
/// (A724): its [words], drawn as GitHub's own comments are ([ThreadNote]), by
/// You, with your face on GitHub, and when; dimmed while it's on its way, as your
/// words are; and, once you deleted it there, saying so, its words staying. It
/// says that it's on GitHub where its card isn't GitHub's, [among] a note's own
/// words. Rested on, Ask about it, [onAskAbout], and Open on GitHub.
class PostedComment extends HookConsumerWidget {
  const PostedComment({
    super.key,
    required this.page,
    required this.posted,
    required this.words,
    required this.url,
    this.among = false,
    required this.onAskAbout,
  });

  final PageId page;
  final PageEntry posted;
  final String words;

  /// Where it opens on GitHub; none before GitHub's comment is known.
  final String? url;
  final bool among;
  final void Function(String who, String words) onAskAbout;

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
    final gone = posted.goneAt != null;
    final url = this.url;
    return PendingDim(
      on: going,
      child: _asOnGitHub(
        ref,
        page,
        _foldsAsOnGitHub(
          page,
          posted.github,
          ThreadNote(
            chat: chat,
            bubble: Bubble([
              AgentMessage(
                id: 'posted:${posted.sent}',
                at: posted.at,
                text: words,
              ),
            ]),
            face: null,
            avatar: switch (login) {
              final login? => GitHubFace(login: login, url: face, size: 16),
              null => const SizedBox.shrink(),
            },
            name: 'You',
            mark: going || !among && !gone
                ? null
                : OnGitHubMark(url: url, gone: gone),
            now: now,
            actions: [
              _asksAbout(() => onAskAbout(login ?? 'you', words)),
              if (!going && !gone && !among && url != null)
                _opensOnGitHub(ref, url),
            ],
          ),
        ),
      ),
    );
  }
}

/// [child], words of review [page]'s written here for GitHub, drawn as they will
/// stand there ([SaidOnGitHub]; L772).
Widget _asOnGitHub(WidgetRef ref, PageId page, Widget child) => SaidOnGitHub(
  repository: ref.watch(
    reviewShownProvider(page).select((review) => review.value?.repository),
  ),
  child: child,
);

/// [child], a comment's words, whose folds stand as you left them in GitHub's own
/// once it's known there, by its [id].
Widget _foldsAsOnGitHub(PageId page, int? id, Widget child) => id == null
    ? child
    : FoldsOf(comment: FoldsOf.onLines(page, id), child: child);

/// Your comments that Post review sent from [note]'s thread, by what each is
/// on GitHub ([PageEntry.github]).
Map<int, PageEntry> _postsIn(PageNote? note) => {
  for (final entry in note?.thread ?? const <PageEntry>[])
    if (entry.kind == PageEntryKind.posted) ?entry.github: entry,
};

/// [posted], your comment that Post review sent from [note]'s thread, on
/// [page], as its card draws it, [among] a note's own words or in GitHub's card,
/// Ask about it doing [onAskAbout].
Widget _postedOf(
  PageId page,
  PageNote note,
  PageEntry posted, {
  bool among = false,
  required void Function(String who, String words) onAskAbout,
}) => KeyedSubtree(
  key: _entryKeyOf(posted),
  child: PostedComment(
    page: page,
    posted: posted,
    words: postedWordsOf(posted, note.thread) ?? '',
    url: _postedLinkOf(note, posted),
    among: among,
    onAskAbout: onAskAbout,
  ),
);

/// What GitHub's card of [thread] holds, but for what waits for Post: its
/// comments ([_gitHubCommentsOf]), and each of yours that Post review sent
/// there which GitHub's part of the review doesn't hold ([PostedComment];
/// A724), one deleted there where it stood, and one on its way or not read
/// yet last, as GitHub will have it. The last of yours that went from here
/// stands in sight, where its draft did. Ask about it on one does [onAskAbout].
List<CardEntry> _gitHubsOf(
  WidgetRef ref,
  PageId page,
  ReviewThread thread, {
  required void Function(String who, String words) onAskAbout,
}) {
  final note = thread.note;
  final comments = thread.github?.comments ?? const <ReviewGitHubComment>[];
  final posts = _postsIn(note);
  final onGitHub = _gitHubCommentsOf(
    ref,
    page,
    comments,
    posts: posts,
    onAskAbout: onAskAbout,
  );
  final held = {for (final comment in comments) comment.id};
  final apart = [
    for (final entry in note?.thread ?? const <PageEntry>[])
      if (entry.kind == PageEntryKind.posted && !held.contains(entry.github))
        entry,
  ];
  CardEntry drawnOf(PageEntry entry) => CardEntry(
    _postedOf(page, note!, entry, onAskAbout: onAskAbout),
    asks: true,
  );
  final drawn = <CardEntry>[];
  int? posted;
  void add(CardEntry entry, {required bool yours}) {
    if (yours) posted = drawn.length;
    drawn.add(entry);
  }

  final gone = [
    for (final entry in apart)
      if (entry.goneAt != null) entry,
  ];
  for (final (at, comment) in comments.indexed) {
    while (gone.isNotEmpty && gone.first.at.isBefore(comment.at)) {
      add(drawnOf(gone.removeAt(0)), yours: true);
    }
    add(onGitHub[at], yours: posts.containsKey(comment.id));
  }
  for (final entry in gone) {
    add(drawnOf(entry), yours: true);
  }
  for (final entry in apart) {
    if (entry.goneAt == null) add(drawnOf(entry), yours: true);
  }
  if (posted case final at?) drawn[at] = drawn[at].inSight();
  return drawn;
}

/// GitHub's [comments] in a thread, oldest first, each as an agent's words in a
/// thread are drawn ([ThreadNote]), with its author's face on GitHub and their
/// login, You for yours, and when; rested on, Ask about it, which does
/// [onAskAbout], Open on GitHub, which opens it there, and Copy (review.md, *A
/// GitHub thread*). One that Post review sent from here, by [posts], goes by its
/// draft, as it did before GitHub's came ([_postedKeyOf]). Each that's new to you
/// stands whole ([gitHubNewsProvider]).
List<CardEntry> _gitHubCommentsOf(
  WidgetRef ref,
  PageId page,
  List<ReviewGitHubComment> comments, {
  required Map<int, PageEntry> posts,
  required void Function(String who, String words) onAskAbout,
}) {
  final chat = ref.watch(agentPageProvider(page).select((row) => row?.chat));
  final of = ref.watch(
    reviewShownProvider(page).select((review) => review.value?.github),
  );
  final repository = ref.watch(
    reviewShownProvider(page).select((review) => review.value?.repository),
  );
  final now = useTime(
    ref.watch(clockProvider),
    (now) =>
        stampLabelsChange([for (final comment in comments) comment.at], now),
  );
  CardEntry entry(
    int id,
    ThreadNote note, {
    required bool yours,
    required String? url,
  }) => CardEntry(
    KeyedSubtree(
      key: switch (posts[id]?.sent) {
        final sent? => _postedKeyOf(sent),
        null => ValueKey(('github', id)),
      },
      child: note,
    ),
    note: note,
    // As a line too, folded or open.
    around: (drawn) => SaidOnGitHub(
      repository: repository,
      at: InGitHubWords.at(url),
      child: FoldsOf(comment: FoldsOf.onLines(page, id), child: drawn),
    ),
    // Yours there asks too, and anyone's after it answers.
    asks: yours,
    // New to you, it never stands as a line (A763); each hears of itself
    // alone, so that one new in another thread builds nothing here.
    stands: ref.watch(
      gitHubNewsProvider(page).select((news) => news.contains(id)),
    ),
  );
  return [
    for (final comment in comments)
      entry(
        comment.id,
        yours: of?.isYou(comment.who) ?? false,
        url: comment.url,
        ThreadNote(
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
          name: commentWho(comment.who, yours: of?.isYou(comment.who) ?? false),
          now: now,
          actions: [
            _asksAbout(() => onAskAbout(comment.who, comment.body)),
            if (comment.url case final url?) _opensOnGitHub(ref, url),
          ],
        ),
      ),
  ];
}

/// What the cards of [thread], on [page], are known by, GitHub's and your talk's
/// ([ThreadCardBody.thread]), by the thread's own key, which no part of the review
/// that comes later changes.
Object gitHubCardOf(PageId page, ReviewThread thread) =>
    ('github', page, thread.key);
Object talkCardOf(PageId page, ReviewThread thread) =>
    ('talk', page, thread.key);

/// What says that the words under it are here only, yours and [page]'s agent's,
/// and never on GitHub, a line after it: in your review's summary's thread, over
/// them, once its draft for GitHub stands first in it (page 141's `.cap`; L736).
class _HereOnlyLine extends ConsumerWidget {
  const _HereOnlyLine({super.key, required this.page});

  final PageId page;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final chat = ref.watch(agentPageProvider(page).select((row) => row?.chat));
    final agent = chat == null ? null : ref.watch(agentNameProvider(chat));
    final palette = Palette.of(context);
    final says = Text(
      'Here only, you and ${agent ?? 'its agent'}',
      style: TextStyle(fontSize: 11, color: palette.ink3),
    );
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

/// Sends [words], yours for GitHub, [to] the page's [note], in place of its draft
/// or, where they [joins] it, under it, or to GitHub's [thread] from [box]: on
/// their way until the page's thread holds the draft they made, an answer lost on
/// the way sent again under its id, which the server takes once, one from another
/// device since standing (A347). They stand as the thread's draft from the press
/// (A517), but to a server that may take them twice, whose lost answer brings them
/// back to the box.
Future<PageEntry> _draftsForGitHub(
  WidgetRef ref,
  KeptBox box,
  ToPage to, {
  String? note,
  bool joins = false,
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
            joins: joins,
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
  final draft = _draftIn(note);
  final editing = useDraftEdit(
    ref,
    box: box,
    // One you just made of an answer has no id until the server gives it one.
    draft: draft == null ? null : draft.id ?? '',
    reads: draft?.words,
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

/// The draft of your review's summary, in [note]'s thread (round 4's
/// `.th-draft`; review.md, *A GitHub thread*: "which stands in the thread,
/// Draft, yours to edit or discard"): Draft, then what it is, drafted by its agent
/// or as you edited it (page 141); Edit, which edits it where it stands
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

  /// What it says of whose [draft] is, by [agent].
  static String whoseOf(PageEntry draft, String? agent) => draft.byYou
      ? 'your summary for GitHub, as you edited it'
      : 'your summary for GitHub, drafted by ${agent ?? 'its agent'}';

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final chat = ref.watch(agentPageProvider(page).select((row) => row?.chat));
    final agent = chat == null ? null : ref.watch(agentNameProvider(chat));
    final box = pageDraftBox(page, note);
    final editing = ref.watch(draftEditedIn(box)) != null;
    return PendingDim(
      on: noteOnItsWay(draft),
      child: WaitsCard.inThread(
        whose: Text(whoseOf(draft, agent)),
        held: !noteOnItsWay(note.first),
        editing: editing,
        onEdit: () => _editDraft(ref, box, draft),
        onDelete: () => _deleteDraft(ref, page, note, draft),
        body: _asOnGitHub(
          ref,
          page,
          editing
              ? PageDraftInPlace(page: page, note: note, draft: draft)
              : MessageText(draft.words ?? '', onPage: true),
        ),
      ),
    );
  }
}

/// Deletes [draft], in [note]'s thread on [page] ([PageActions.discardDraft];
/// A670).
void _deleteDraft(WidgetRef ref, PageId page, PageNote note, PageEntry draft) =>
    ref
        .read(pageActionsProvider)
        .discardDraft(
          page,
          draft,
          said:
              (reviewDraftKindOf(note.first, note.thread) ??
                      ReviewDraftKind.reply)
                  .deletedLabel,
        );

/// Draft comment, in a note's card's foot (page 93's `.kb`; review.md,
/// *Round 6*'s *A note's card*): your words in the box go with it, asking
/// the agent for your words on GitHub. Once a draft stands, [drafted], it
/// reads Draft again, as it asks for another (page 141; L735).
class DraftCommentChip extends StatelessWidget {
  const DraftCommentChip({
    super.key,
    required this.drafted,
    required this.onAsk,
    this.asks = label,
    this.outside = false,
  });

  final bool drafted;
  final VoidCallback? onAsk;

  /// Whether GitHub takes a comment on none of its lines: it's faded then,
  /// and its tip says why (A723).
  final bool outside;

  /// What it says before a draft stands: [label], or an issue's box's
  /// [replyLabel] (A429).
  final String asks;

  /// What it says, before a draft stands and after.
  static const label = 'Draft comment';
  static const replyLabel = 'Draft reply';
  static const againLabel = 'Draft again';

  @override
  Widget build(BuildContext context) {
    final button = Button(
      label: drafted ? againLabel : asks,
      small: true,
      onPressed: outside ? null : onAsk,
    );
    return outside
        ? Tip(tip: nearAChange, onPhoneTap: true, child: button)
        : button;
  }
}

/// Your reply in your review, in GitHub's card of the thread [note] is in, under
/// the comment it answers, where GitHub will show it, or your comment on its
/// lines, in the place of that card's box (page 154's `.oc.gh .cm.pend`;
/// thread-apart/p1 A): the thread's one draft for GitHub (S258), [draft], drawn as
/// its comments are ([ThreadNote]), whoever wrote it: You, with your face on
/// GitHub, none while no login is known, or drafted by its agent, with its face,
/// while the agent's words stand (A197); when it was written, and Pending. Edit
/// turns it into the box, with all it holds ([DraftInPlace]; L727); Delete
/// discards it. Post review sends it with the rest of your review. One on its way
/// is dimmed, as your words are, neither to edit nor to delete while the server
/// has no note it's in (A517).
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
      child: _asOnGitHub(
        ref,
        page,
        PendingReplyNote(
          id: 'draft:${draft.id}',
          at: draft.at,
          words: draft.words ?? '',
          chat: chat,
          avatar: !draft.byYou
              ? null
              : switch (login) {
                  final login? => GitHubFace(login: login, size: 16),
                  null => const SizedBox.shrink(),
                },
          name: whoseOf(draft, agent),
          now: now,
          box: editing
              ? PageDraftInPlace(page: page, note: note, draft: draft)
              : null,
          onEdit: !held ? null : () => _editDraft(ref, box, draft),
          onDelete: !held ? null : () => _deleteDraft(ref, page, note, draft),
        ),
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

/// The switch on the head of a new box on a PR's review's lines (page 93's
/// `.rh .tabs`; review-r6/p3 A), where nothing says yet where its words go: Note,
/// then Comment, as [Tabs] are, your last choice raised ([reviewBoxProvider]), a
/// click choosing it for the next one too. Their tips say where each goes. No key
/// turns it. A thread has none: each of its cards' boxes writes where it stands
/// ([ReviewThreadCards]). An issue's box keeps its own choice, [chosen], which a
/// click tells [onChosen] (A429).
class BoxSwitch extends ConsumerWidget {
  const BoxSwitch({
    super.key,
    required this.page,
    this.agent,
    this.chosen,
    this.onChosen,
    this.outside = false,
  });

  /// The review whose choice it is, whose agent its Note's tip names; none
  /// for an issue's box, given its [agent]'s name and its choice.
  final PageId? page;
  final String? agent;
  final ReviewBox? chosen;
  final ValueChanged<ReviewBox>? onChosen;

  /// Whether GitHub takes a comment on none of the box's lines: Note is
  /// chosen then, the review's choice kept for its next box, and Comment
  /// faded beside it, its tip saying why (A723).
  final bool outside;

  /// What each says.
  static const noteLabel = 'Note';
  static const commentLabel = 'Comment';

  /// How tall each is (page 93's `.rh .tabs > span`).
  static const _height = 22.0;

  /// It on [page], as a card's head lays it out ([ChoiceHead]), as wide as
  /// its tabs stand in [context]'s type.
  static HeadChoice choiceIn(
    BuildContext context,
    PageId page, {
    bool outside = false,
  }) {
    final tabs = _tabs(context, ReviewBox.note, onChosen: (_) {});
    return (
      tabs: BoxSwitch(page: page, outside: outside),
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
    bool outside = false,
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
        ReviewBox.comment => outside ? nearAChange : 'Your reply on GitHub',
      },
      takes: (box) => !outside || box == ReviewBox.note,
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
        outside
            ? ReviewBox.note
            : chosen ?? ref.watch(reviewBoxProvider(page!)),
        outside: outside,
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
/// ([WordsForGitHub]) and as it will draw them ([SaidOnGitHub]; L772), where a
/// note for your agent keeps its tags; what it says with none written.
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
    final drawn = WordsForGitHub.drawn(context, ref, words);
    if (drawn == null) return const SizedBox.shrink();
    final project = WordsForGitHub.of(context);
    if (project == null) return MessageText(drawn);
    return SaidOnGitHub(
      repository:
          WordsForGitHub.repositoryOf(context) ??
          SaidOnGitHub.of(context) ??
          ref.watch(projectGitHubProvider(project)),
      child: MessageText(drawn),
    );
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
/// last, as on the phone's sheet. Where its last button posts at once, who your
/// words go [as] stands at its start (A804), cut short before a button takes
/// another row. Over them, a box whose words go to GitHub
/// says when they name a folder on your computer ([NamesYourFolder]).
class CardFoot extends StatelessWidget {
  const CardFoot({
    super.key,
    required this.tools,
    this.pictures = true,
    this.suggestion,
    this.onSuggested,
    this.as,
    required this.buttons,
  });

  final BoxTools tools;
  final bool pictures;

  /// The block its suggestion puts in, its lines' ([suggestionOf]); none
  /// where its lines take none.
  final ({String block, int caret})? suggestion;

  /// Told once its button put the suggestion in.
  final VoidCallback? onSuggested;
  final Widget? as;
  final List<Widget> buttons;

  /// The room between who your words go as and the buttons, and the least it's
  /// cut down to: the buttons take another row then.
  static const _asGap = 12.0;
  static const _asLeast = 56.0;

  /// What its tools say.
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
            AttachButton(onPressed: tools.pick, refused: tools.refused),
          if (suggestion case (:final block, :final caret))
            IconButtonGhost(
              glyph: Glyphs.suggest,
              label: suggestionLabel,
              onPressed: () {
                tools.insert(block, caretAt: caret);
                onSuggested?.call();
              },
            ),
          Expanded(
            child: switch (as) {
              null => _buttons,
              final who => WidthBuilder(
                builder: (context, width) => Row(
                  spacing: _asGap,
                  children: [
                    Expanded(child: who),
                    ConstrainedBox(
                      constraints: BoxConstraints(
                        maxWidth: math.max(0, width - _asGap - _asLeast),
                      ),
                      child: _buttons,
                    ),
                  ],
                ),
              ),
            },
          ),
        ],
      ),
    ],
  );

  Widget get _buttons => Wrap(
    alignment: WrapAlignment.end,
    crossAxisAlignment: WrapCrossAlignment.center,
    spacing: 4,
    runSpacing: 4,
    children: buttons,
  );
}

/// ✓ on GitHub's thread [thread] of review [page], wherever it stands (A787;
/// page 156's rule 5): what its tip says, and what a press does. It resolves it
/// on GitHub, and your talk in it with it, where GitHub lets you
/// ([PageActions.resolveOnGitHub]); else here alone ([_resolveHereIn]). One you
/// had resolved here alone keeps it where GitHub lets you, for the one there,
/// and your talk stays as it is. The margin or the sheet that showed it goes
/// back to the page's threads. Read through [container], as the card that asked
/// folds away meanwhile. Null for one resolved on GitHub, or here alone where
/// GitHub doesn't let you.
({String label, VoidCallback onResolve})? gitHubThreadResolve(
  ProviderContainer container,
  PageId page,
  ReviewThread thread,
) {
  final github = thread.github!;
  if (github.resolved) return null;
  final open = reviewThreadOpen(thread);
  if (!github.canMove) {
    return open
        ? (
            label: resolveHereLabel,
            onResolve: () => unawaited(_resolveHereIn(container, page, thread)),
          )
        : null;
  }
  return (
    label: open ? resolveOnGitHubLabel : resolveOnGitHubTooLabel,
    onResolve: () {
      container
          .read(pageActionsProvider)
          .resolveOnGitHub(page, github.id, onGitHubAlone: !open);
      _backToThreads(container, thread);
    },
  );
}

/// ✓ at the end of GitHub's thread's line, folded in the code or in
/// Conversation (page 156's `.tkb`; [gitHubThreadResolve]), on the raised
/// ground, taking its own click.
class GitHubThreadTick extends StatelessWidget {
  const GitHubThreadTick._({required this.label, required this.onResolve});

  /// [thread]'s in review [page]; null for one it isn't offered on.
  static GitHubThreadTick? of(
    BuildContext context,
    PageId page,
    ReviewThread thread,
  ) => switch (gitHubThreadResolve(
    ProviderScope.containerOf(context, listen: false),
    page,
    thread,
  )) {
    (:final label, :final onResolve) => GitHubThreadTick._(
      label: label,
      onResolve: onResolve,
    ),
    null => null,
  };

  final String label;
  final VoidCallback onResolve;

  @override
  Widget build(BuildContext context) => OwnClick(
    child: DecoratedBox(
      decoration: ControlDecoration(color: Palette.of(context).hoverRaised),
      child: IconButtonGhost(
        glyph: Glyphs.check,
        label: label,
        onPressed: onResolve,
      ),
    ),
  );
}

/// The margin or the sheet that shows [thread], which you resolved, goes back
/// to the page's threads.
void _backToThreads(ProviderContainer container, ReviewThread thread) {
  final shown = container.read(sidePanelProvider).shownBesidePage;
  if (shown == PageNoteShows(thread.key) ||
      (thread.note != null && shown == PageNoteShows(thread.note!.id))) {
    container.read(sidePanelProvider.notifier).focusOnPage(const PageList());
  }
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
  _backToThreads(container, thread);
  return quietly(going, 'while resolving a thread');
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
