import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../backend/acts.dart';
import '../backend/backend.dart'
    show
        KeptList,
        Refused,
        backendProvider,
        chatActs,
        chatDecisionActs,
        chatsProvider,
        serverToldProvider;
import '../model/box_draft.dart' show DraftPlace, DraftPlaceKind;
import '../model/chat.dart' show ChatId;
import '../model/decision.dart' show DecisionEntry;
import '../model/page.dart' show PageEntry, PageEntryKind, PageId;
import '../model/pull_request.dart' show issueNotePath;
import '../model/review.dart' show ReviewBox, reviewDraftsOf;
import '../model/state.dart' show StateEntry;
import '../widgets/reported.dart';
import 'begun_notes.dart' show NotesOn;
import 'box_lists.dart' show givenPicksProvider;
import 'changes_state.dart' show changesProvider;
import 'chat_threads.dart' show threadGoesOn;
import 'composer.dart' show composerDraftsProvider, composerNotSentProvider;
import 'composer_images.dart' show composerImagesProvider;
import 'decisions_state.dart';
import 'draft_sync.dart' show draftSyncProvider;
import 'image_marks.dart' show sentForm;
import 'issue_glance.dart' show IssueReplyBox, issueBoxSideProvider;
import 'kept_boxes.dart';
import 'kept_sends.dart';
import 'machine_state.dart' show machineCalledProvider;
import 'mentions.dart' show mentionMarksProvider;
import 'new_chat.dart' show newChatDraftsProvider;
import 'note_boxes.dart' show noteSyncProvider;
import 'note_on.dart' show NoteOn;
import 'page_pane.dart' show goingNoteBox, replyDraft, resolvingHere;
import 'pages_state.dart';
import 'review_code.dart' show CodeLines;
import 'review_conversation.dart' show summaryAsk;
import 'send_to.dart';
import 'sent_once.dart';
import 'staged.dart' show stagedProvider;
import 'state_strip.dart' show stateEntrySent;
import 'thread_acts.dart' show resolving;
import 'thread_state.dart';
import 'time.dart' show clockProvider;

/// Sends what waited for the server as the window last closed on (A515,
/// A517; chat.md, *Your message shows as you send it*), in the order you
/// sent it, once this app is paired and its server said what it runs, as the
/// app's root listens to it. Each stands on its way again where it stood, and
/// comes back to its box, saying why, when the server refuses it or it's
/// older than a day. What GitHub would get at once never goes by itself: its
/// words come back to their box, saying that they weren't posted. Nor does
/// anything to a server that may take one twice ([sendsAgainProvider]), or a
/// message that stood Not sent (A592): that message stands so again, one the
/// server never got stands so too, and what else you wrote is back in its
/// box, saying why.
final sendsGoOnProvider = Provider<void>((ref) {
  final pairing = ref.watch(pairingNameProvider);
  final said = ref.watch(
    changesProvider.select((known) => known.serverBuildNumber != null),
  );
  if (pairing == null || !said) return;
  final keeps = ref.read(keptSendsProvider);
  // A provider changes no other while it's built.
  scheduleMicrotask(() {
    if (!ref.mounted) return;
    for (final kept in keeps.left(pairing)) {
      unawaited(_goesOn(ref, kept));
    }
    // One you delete stands until the server says it's deleted, as it may
    // refuse.
    ref.listen(chatsProvider, (_, chats) {
      // One made since the phone kept its chats isn't among them (A619).
      if (!ref.read(serverToldProvider(KeptList.chats))) return;
      if (chats.value case final listed?) {
        final there = {for (final chat in listed) chat.id};
        final acts = ref.read(actsProvider.notifier);
        keeps.keepsIn(
          (chat) => there.contains(chat) || acts.tells(chatActs, chat),
        );
      }
    }, fireImmediately: true);
  });
});

/// Sends [kept] where it was going, as it went there first.
Future<void> _goesOn(Ref ref, KeptSend kept) async {
  final keeps = ref.read(keptSendsProvider);
  final goings = ref.read(goingProvider.notifier);
  final acts = ref.read(actsProvider.notifier);
  final box = _boxOf(ref, kept);
  // What it stands under on its way, where nothing else says.
  final from = box ?? kept.sendId;
  // Your words on a page, on their way under [at].
  Future<Object?> onPage(Object at, ToPage to) => goings.goOn<PageEntry>(
    at,
    kept,
    to,
    from: box,
    landed: (sendId, {made}) => pageEntrySent(to.page, sendId, made: made),
    waited: true,
  );
  // On a decision of [chat]'s, whose agent takes what it lists now of what
  // you picked in them; an edit's went by what its box's Send took.
  Future<Object?> onDecision(
    Object at,
    ToDecision to, {
    ChatId? chat,
    String? pin,
    void Function()? waits,
  }) => goings.goOn<DecisionEntry>(
    at,
    kept,
    to,
    from: box,
    landed: (sendId, {made}) => decisionEntrySent(to.id, sendId, made: made),
    pin: pin,
    picks: chat == null
        ? null
        : ref.read(givenPicksProvider).takenIn(chat, kept.chips),
    waits: waits,
    waited: true,
  );
  Future<Object?> alone(SendCall<Object?> to) =>
      keeps.go(kept, to, from: box, waited: true);
  try {
    final Future<Object?> going = switch (kept.to) {
      final ToChat to => (switch (to.thread) {
        null => ref.read(threadProvider(to.chat).notifier),
        final thread => ref.read(
          chatThreadItemsProvider((to.chat, thread)).notifier,
        ),
      }).goOn(kept, to),
      final ToAnswer to => acts.actThatWaits(
        [
          answering(to.id, to.options, withNotes: to.withNotes),
          answering(
            to.id,
            to.options,
            withNotes: to.withNotes,
            on: chatDecisionActs,
          ),
        ],
        (waits) =>
            onDecision(decisionDraft(to.id), to, chat: to.chat, waits: waits),
        what: DecisionGiving.answer([
          for (final option in to.options) option.id,
        ], kept.words),
      ),
      final ToDecisionNote to => onDecision(
        decisionDraft(to.id),
        to,
        chat: to.chat,
        pin: to.pin,
      ),
      // As its new words.
      final ToDecisionEdit to => acts.act(
        [editingOnDecision(to.id, to.note, kept)],
        what: kept.sendId,
        () => onDecision(unshownGoing(from), to),
      ),
      // Never by itself: your next press sends it under the id it had, so
      // that GitHub gets it once however far it went.
      ToNewNote(goesByItself: false, :final page) => switch (await _singleAt(
        ref,
        page,
        kept.sendId,
      )) {
        _Single.done => Future.sync(() => keeps.letGo(kept.sendId)),
        final stands => throw Refused(
          stands == _Single.unconfirmed ? postUnconfirmed : notPosted,
        ),
      },
      ToPageNote(does: PageWords.reply) && final to => acts.act(
        [writingIn(to.page, to.note)],
        what: to.note,
        () => onPage(from, to),
      ),
      // On its page as a new note, its words under it as they go.
      final ToNewNote to => acts.act(
        [notingOn(kept, to)],
        what: goingNoteId(kept.sendId),
        () => onPage(goingNoteBox(to.page, goingNote(kept, to)), to),
      ),
      // As the draft at its thread's foot.
      ToPageNote(does: PageWords.editDraft || PageWords.comment) && final to =>
        acts.act(
          [
            draftingIn(
              to.page,
              note: to.note,
              joins: to.does == PageWords.comment,
              words: kept.words,
              at: kept.at,
              sendId: kept.sendId,
            ),
          ],
          what: goingNoteId(kept.sendId),
          () => onPage(unshownGoing(from), to),
        ),
      ToGitHubThread(does: OnGitHub.comment) && final to => acts.act(
        [
          draftingIn(
            to.page,
            thread: (id: to.thread, path: to.path),
            words: kept.words,
            at: kept.at,
            sendId: kept.sendId,
          ),
        ],
        what: goingNoteId(kept.sendId),
        () => onPage(unshownGoing(from), to),
      ),
      ToGitHubThread(does: OnGitHub.resolve) && final to => acts.act(
        [resolvingHere(to.page, to.thread, path: to.path, at: kept.at)],
        what: to.thread,
        () => alone(to),
      ),
      ToPageNote(does: PageWords.resolve) && final to => acts.act(
        [resolvingNote(to.page, to.note, at: kept.at)],
        what: to.note,
        () => alone(to),
      ),
      final ToReviewSummary to => acts.act(
        const [],
        () => alone(to),
        what: summaryAsk(to.page),
      ),
      ToPageNote(does: PageWords.askDraft) && final to => onPage(from, to),
      final ToGitHubThread to => onPage(from, to),
      final ToPageNote to => acts.act(
        [editingOnPage(to.page, to.note, kept)],
        what: to.note,
        () => onPage(unshownGoing(from), to),
      ),
      final ToNewThread to => threadGoesOn(
        ref.container,
        kept,
        to,
        to.chat,
        written: box,
        title: to.title,
        fromItem: to.from,
        fromAt: to.fromAt,
        quoted: to.quoted,
      ),
      final ToThreadResolve to => acts.act([
        resolving(to.thread, at: kept.at, sendId: kept.sendId),
      ], () => alone(to)),
      final ToStateBlock to => goings.goOn<StateEntry>(
        from,
        kept,
        to,
        from: box,
        landed: (sendId, {made}) =>
            stateEntrySent(to.chat, to.block, sendId, made: made),
        waited: true,
      ),
      final ToStage to => Future.sync(
        () => ref.read(stagedProvider.notifier).goOn(kept, to),
      ),
      final ToNewChat to =>
        ref.read(newChatDraftsProvider.notifier).goOn(kept, to),
      final ToStartingChat to =>
        ref.read(newChatDraftsProvider.notifier).goAfter(kept, to),
      ToFileLines(drawnIn: final chat?) && final to => threadGoesOn(
        ref.container,
        kept,
        to,
        chat,
        written: box,
        title: to.topic ?? '',
        lines: (
          folder: to.worktree,
          path: to.path,
          first: to.first,
          last: to.last,
        ),
      ),
      final ToFileLines to => alone(to),
      final ToIssue to => _issueNoteGoes(ref, kept, to, from),
      final ToIssueReply to => throw Refused(
        closedFirst(ref.read(machineCalledProvider), to),
      ),
      // Back in its box, for your next press: with others written there since,
      // those stand alone, and one of no words has none to give back, so its
      // id alone waits for the same press (A646).
      final ToPress to => Future.sync(() {
        final old =
            ref.read(clockProvider).now().difference(kept.at) > KeptSend.lasts;
        final held = _goesFrom(ref, box);
        if (kept.words.isEmpty && !old) return;
        if (kept.words.isEmpty || held.isNotEmpty && held != kept.words) {
          return keeps.letGo(kept.sendId);
        }
        throw Refused(
          old
              ? KeptSend.tooOld
              : closedFirst(
                  ref.read(machineCalledProvider),
                  to,
                  firstNote: _notesIssue(box),
                ),
        );
      }),
      // Its note's Post as an issue says it, as it next opens, and your Post
      // sends it under the id it had (A640).
      ToNewIssue() => Future.sync(() => keeps.keepNotSent(kept)),
      final ToNote to => Future.sync(
        () => ref.read(noteSyncProvider.notifier).goOn(kept, to),
      ),
    };
    await going;
  } on Refused catch (refused) {
    if (!ref.mounted) return;
    _back(ref, kept, box, refused.reason);
    if ((box, kept.to) case (
      final KeptBox box,
      (ToNewNote(goesByItself: false) || ToPress()) && final to,
    )) {
      ref.read(postsOnceProvider).wentAs(box, to, kept.words, kept.sendId);
      if (to is ToNewNote && refused.reason == postUnconfirmed) {
        _settlesOncePosted(ref, box, to.page, kept);
      }
    }
  } catch (error, stack) {
    reportError(error, stack, 'while sending what waited for the server');
  }
}

/// Whether [box] is one you write a note on an issue in, on the whole of it or
/// on words of it: what you pressed there is your first note, which its Start
/// gave a chat.
bool _notesIssue(Object? box) => switch (box) {
  IssueReplyBox() => true,
  KeptBox(place: DraftPlace(kind: DraftPlaceKind.page, :final id)) =>
    NotesOn.page(PageId(id)).has(box),
  _ => false,
};

/// Why what GitHub would have got at once is back in its box after a
/// restart: the server hadn't got it, or GitHub hadn't answered yet.
const notPosted = "It wasn't posted before Ruddr closed.";
const postUnconfirmed =
    'Ruddr closed before GitHub answered. Check GitHub before you send it again.';

/// Your note [kept] on the whole of [to]'s issue goes on: on its page, as a
/// new note there; else, sent from a glance that didn't know the page, its
/// words stand in the issue's [box] until it goes.
Future<PageEntry> _issueNoteGoes(
  Ref ref,
  KeptSend kept,
  ToIssue to,
  Object box,
) async {
  final goings = ref.read(goingProvider.notifier);
  if (to.on case final page?) {
    final note = ToNewNote(
      page,
      version: to.version,
      path: issueNotePath,
      text: issueNotePath,
      address: '',
      via: to.asksDraft ? NewNoteVia.draft : NewNoteVia.note,
    );
    return ref
        .read(actsProvider.notifier)
        .act(
          [notingOn(kept, note)],
          what: goingNoteId(kept.sendId),
          () => goings.goOn<PageEntry>(
            replyDraft(page, goingNoteId(kept.sendId)),
            kept,
            to,
            from: box,
            landed: (sendId, {made}) => pageEntrySent(page, sendId, made: made),
            waited: true,
          ),
        );
  }
  final going = goings.goOn<PageEntry>(
    unshownGoing(box),
    kept,
    to,
    from: box,
    landed: (_, {made}) => pageEntryAnsweredBy(made),
    waited: true,
  );
  String held() => ref.read(composerDraftsProvider)[box] ?? '';
  final drafts = ref.read(composerDraftsProvider.notifier);
  if (held().trim().isEmpty) drafts.take(box, kept.words);
  final made = await going;
  if (ref.mounted && held() == kept.words) drafts.take(box, '');
  return made;
}

/// How far a single comment got before Ruddr closed: not to the server, or
/// not as far as it can tell; to it, whose draft of it still waits to hear
/// from GitHub, or was refused there; or to its end, posted, or let go of
/// since.
enum _Single { notTaken, unconfirmed, done }

/// The single comment [kept], back in its [box] while GitHub hadn't answered yet,
/// is settled as [page] says that it's posted: GitHub's answer goes to the send
/// that Ruddr closed on, and the server empties the box of that one's draft
/// alone, never of the words that came back to it since (S832). What it said of
/// them goes, but not what a send since says; and they go, unless you wrote on
/// or took them to other lines. It's heard while either stands, and until its
/// draft on the page is discarded.
void _settlesOncePosted(Ref ref, KeptBox box, PageId page, KeptSend kept) {
  final on = _notedOn(ref, box);
  bool stands() {
    final now = _notedOn(ref, box);
    return ref.read(composerDraftsProvider)[box] == kept.words &&
        (now == null || now == on);
  }

  bool warns() => ref.read(composerNotSentProvider)[box] == postUnconfirmed;
  late final ProviderSubscription<_Draft> draft;
  final heard = <ProviderSubscription<Object?>>[];
  var over = false;
  void look() {
    if (over) return;
    final now = draft.read();
    if (now == _Draft.waits && (stands() || warns())) return;
    over = true;
    for (final each in heard) {
      each.close();
    }
    if (now != _Draft.posted) return;
    final goes = stands();
    if (goes || warns()) ref.read(composerNotSentProvider.notifier).sent(box);
    if (!goes) return;
    ref.read(postsOnceProvider).took(box, kept.sendId);
    ref.read(draftSyncProvider).empties(box, kept.words);
  }

  draft = ref.listen(
    pageViewProvider(
      page,
    ).select((view) => _draftIn(view.value?.thread ?? const [], kept.sendId)),
    (_, _) => look(),
  );
  heard.addAll([
    draft,
    ref.listen(composerDraftsProvider.select((all) => all[box]), (_, _) {
      look();
    }),
    ref.listen(composerNotSentProvider.select((all) => all[box]), (_, _) {
      look();
    }),
  ]);
  look();
}

/// What the note in [box] is on, by its lines and their commit, whatever it
/// noted of their text since; null for one put away.
({CodeLines lines, String? at})? _notedOn(Ref ref, KeptBox box) =>
    switch (NoteOn.ofKept(
      ref.read(boxBesideProvider.notifier).of(box, noteOn),
    )) {
      NoteOn(:final lines, :final at) => (lines: lines, at: at),
      null => null,
    };

/// What became of a single comment's draft on its page: it waits for GitHub, or
/// for the page to say; GitHub has it; or it's discarded, or another took its
/// place.
enum _Draft { waits, posted, gone }

/// What [thread] says of the draft of the single comment [sendId].
_Draft _draftIn(List<PageEntry> thread, String sendId) {
  final draft = thread
      .where(
        (entry) => entry.sendId == sendId && entry.kind == PageEntryKind.draft,
      )
      .lastOrNull;
  if (draft == null) return _Draft.waits;
  final posted = thread.any(
    (entry) =>
        entry.kind == PageEntryKind.posted &&
        entry.note == draft.note &&
        (entry.sent ?? draft.id) == draft.id,
  );
  if (posted) return _Draft.posted;
  return reviewDraftsOf(thread)[draft.note]?.id == draft.id
      ? _Draft.waits
      : _Draft.gone;
}

/// How far the single comment [sendId] on [page] got, as the server tells
/// the page now: it drafts your words there before GitHub gets them, and
/// says there once they're posted (S516).
Future<_Single> _singleAt(Ref ref, PageId page, String sendId) async {
  final backend = ref.read(backendProvider);
  final told = Completer<_Single>();
  void tell(_Single stands) {
    if (!told.isCompleted) told.complete(stands);
  }

  void lost() {
    if (backend.reach.value.lost) tell(_Single.notTaken);
  }

  backend.reach.addListener(lost);
  lost();
  final view = backend
      .watchAgentPage(page)
      .listen(
        (view) {
          final taken = view.thread
              .where((entry) => entry.sendId == sendId)
              .lastOrNull;
          tell(switch (taken) {
            null => _Single.notTaken,
            PageEntry(:final note, :final id)
                when reviewDraftsOf(view.thread)[note]?.id == id =>
              _Single.unconfirmed,
            _ => _Single.done,
          });
        },
        onError: (Object _) => tell(_Single.notTaken),
        onDone: () => tell(_Single.notTaken),
      );
  try {
    return await told.future;
  } finally {
    backend.reach.removeListener(lost);
    unawaited(view.cancel());
  }
}

/// The box [kept] was written in, by what it's known by; null for one
/// written in none.
Object? _boxOf(Ref ref, KeptSend kept) => switch (kept.box) {
  final box? => ref.read(draftSyncProvider).keyAt(box),
  null => null,
};

/// What would go from [box] as it stands, as its send's words went
/// ([sentForm]).
String _goesFrom(Ref ref, Object? box) => sentForm(
  ref.read(composerDraftsProvider)[box] ?? '',
  ref.read(composerImagesProvider)[box] ?? const [],
).text;

/// [kept] comes back to its [box], saying [why], with what the box kept
/// beside its words, as an answer's picks or what a new note is on, unless
/// you wrote there since: its words are the box's own again, which this
/// device or the server keeps until you send or clear them (A533). A check's
/// Done or Approve has none: its card, which takes it again, says why. Nor
/// has a Resolve: its thread stands open, which says that it didn't go.
void _back(Ref ref, KeptSend kept, Object? box, String why) {
  ref.read(keptSendsProvider).letGo(kept.sendId);
  final drafts = ref.read(composerDraftsProvider.notifier);
  if ((box, kept.to) case (null, ToAnswer(:final id))) {
    return drafts.notSent(decisionDraft(id), why);
  }
  // A chat's own and a new one's gave theirs back.
  if (box == null || kept.to is ToChat || kept.to is ToNewChat) return;
  if (!ref.read(draftSyncProvider).holds(box).holds) {
    ref.read(boxBesideProvider.notifier).take(box, kept.beside);
    ref.read(boxTitlesProvider.notifier).take(box, switch (kept.to) {
      ToNewThread(:final title) => title,
      ToFileLines(:final topic?) => topic,
      _ => '',
    });
  }
  ref.read(mentionMarksProvider).picked(kept.chips);
  // Words for your agent, never up for Post; and your reply, on its own side.
  final side = switch (kept.to) {
    ToIssue() => ReviewBox.note,
    ToNewNote() || ToPress() when box is IssueReplyBox => ReviewBox.note,
    ToIssueReply() => ReviewBox.comment,
    _ => null,
  };
  if (side != null) {
    ref.read(issueBoxSideProvider(box).notifier).choose(side);
  }
  // A sheet's box, which stood with them as they went, may hold them still.
  if (kept.to is! ToPress || _goesFrom(ref, box) != kept.words) {
    drafts.restore(box, kept.words, images: kept.images, at: kept.at);
  }
  drafts.notSent(box, why);
  ref.read(boxesToldProvider.notifier).back();
}
