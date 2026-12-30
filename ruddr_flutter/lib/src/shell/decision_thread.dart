import 'dart:async';

import 'package:flutter/services.dart' show LogicalKeyboardKey;
import 'package:flutter/widgets.dart';
import 'package:flutter_hooks/flutter_hooks.dart';
import 'package:hooks_riverpod/hooks_riverpod.dart';

import '../backend/backend.dart';
import '../model/chat.dart';
import '../model/decision.dart';
import '../model/page.dart';
import '../model/picture.dart';
import '../model/shortcuts.dart';
import '../model/thread.dart';
import '../theme/palette.dart';
import '../theme/tokens.dart';
import '../widgets/buttons.dart';
import '../widgets/fold.dart';
import '../widgets/glide_column.dart';
import '../widgets/glyph.dart';
import '../widgets/key_stops.dart' show KeyList, TapShows;
import '../widgets/pending_dim.dart';
import '../widgets/reported.dart';
import '../widgets/rested_row.dart';
import '../widgets/shown_fade.dart';
import '../widgets/whole_pixels.dart';
import 'chat_draws.dart' show drawnOf;
import 'composer.dart';
import 'composer_images.dart' show keptImagesOf;
import 'decision_field.dart';
import 'draft_in_place.dart' show draftEditsProvider, editLeftIn;
import 'draft_sync.dart' show draftSyncProvider;
import 'info_run.dart';
import 'mentions.dart' show mentionMarksProvider;
import 'decisions_state.dart' show decisionDraft, decisionEditDraft;
import 'kept_boxes.dart';
import 'note_edits.dart' show WaitingOnDecision, noteEditsProvider;
import 'page_acts.dart' show pageActionsProvider, pressGoing;
import 'pages_state.dart';
import 'sent_once.dart' show Going, goingFrom, unshownGoing;
import 'team.dart';
import 'message_frame.dart';
import 'thread_view.dart' show ThreadNote;
import 'time.dart';

/// A decision's thread (the decisions page's `.dthr`, *Thread and patch*):
/// its heading, with how much talk it holds, then, in its order, your notes
/// and answers and its agent's replies, each drawn as in any other thread
/// ([ThreadNote]; threads.md, *One core*; small-r5/p2 A): yours plain, under
/// a line that says what they're on, or what they answered, and when, and
/// the agent's led by its face, a dot before each [unread] names; and a line
/// for each patch, with the version it made, and one for the settle. Links
/// show only under Commits. With nothing yet, it says so, and, while you can
/// [write], where a
/// note goes. A note of yours on its way is dimmed, saying where it is
/// ([WaitingToSend]): on a page's question, waiting for its page's Send
/// notes, when it can be deleted, then, as on any decision, Queued until
/// its agent is given it.
/// What arrives opens in at its end, and what's deleted folds away
/// (motion.md).
class DecisionThread extends HookConsumerWidget {
  const DecisionThread({
    super.key,
    required this.decision,
    required this.view,
    required this.write,
    this.unread = const {},
    this.ruled = true,
    this.from,
  });

  final Decision decision;
  final DecisionView view;

  /// The line it starts with, before its entries, counted with them: a
  /// page's question's note it came from (the decisions page's next version
  /// state). The server copies that note into the thread as its first
  /// note, n1 (S52's `--from`), which this line draws instead, so that the
  /// note counts once.
  final Widget? from;

  /// Whether the decision's field shows, where you write in it.
  final bool write;

  /// The replies you hadn't read as the decision came to show, by their
  /// ids ([DecisionView.repliesSinceYours]).
  final Set<String> unread;

  /// Whether a line sets it off from what's above it, as in the docked
  /// panel; the expanded decision's column stands apart by its own edge.
  final bool ruled;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final palette = Palette.of(context);
    final from = this.from;
    final copied = from == null
        ? null
        : view.thread
              .where(
                (entry) =>
                    entry.kind == DecisionEntryKind.note && entry.id == 'n1',
              )
              .firstOrNull;
    final entries = [
      for (final (index, entry) in view.thread.indexed)
        if (entry.kind != DecisionEntryKind.link && !identical(entry, copied))
          (index, entry),
    ];
    final now = useTime(
      ref.watch(clockProvider),
      (now) =>
          stampLabelsChange([for (final (_, entry) in entries) entry.at], now),
    );
    final away = ref.watch(drawnOf(decision.chat, awayNameOf));
    // The note it came from counts once, copied or not.
    final talk = view.talk + (from != null && copied == null ? 1 : 0);
    // A page's question's notes wait with its page's while they go
    // together (S81).
    final page = decision.onPage
        ? pageOfQuestion(
            ref.watch(agentPagesProvider).value ?? const <AgentPage>[],
            decision,
          )
        : null;
    // Notes queued one after another share one line, under the last.
    bool queued(DecisionEntry entry) =>
        decisionNoteQueued(decision, page, entry);
    final sharing = {
      for (var at = 0; at + 1 < entries.length; at++)
        if (queued(entries[at].$2) && queued(entries[at + 1].$2))
          entries[at].$2,
    };
    Widget entryOf(DecisionEntry entry, {Widget? box}) => _EntryOf(
      decision: decision,
      view: view,
      entry: entry,
      now: now,
      unread: unread.contains(entry.id),
      box: box,
    );

    final undecided =
        decision.onPage && page == null || pressGoing(ref, decision.id);
    Widget waitingOf(DecisionEntry entry) {
      final drawn = entryOf(entry);
      return switch (entry) {
        DecisionEntry(kind: DecisionEntryKind.note, :final id?) =>
          WaitingToSend(
            waits: waitsWithNotes(decision, page, entry),
            undecided: undecided,
            queued: queued(entry) ? queuedLabel(away) : null,
            saysQueued: !sharing.contains(entry),
            onDelete: () => ref
                .read(pageActionsProvider)
                .deleteDecisionNote(page?.id, decision.id, id),
            // Its words back in the box, under what they're on (S136).
            edit: (
              draft: decisionEditDraft(decision.id, id),
              note: id,
              into: decisionDraft(decision.id),
              words: entry.text ?? '',
              chips: entry.chips,
              // As a page's note's edit does, since a note on the page's
              // question's element carries them (S191).
              images: () => keptImagesOf(
                ref.read(backendProvider),
                InChat(decision.chat),
                entry.images,
              ),
              keep: (words, images, chips) => ref
                  .read(noteEditsProvider)
                  .keep(
                    WaitingOnDecision(decision.id, entry, chat: decision.chat),
                    words,
                    images,
                    chips,
                  ),
              shows: (box) => entryOf(entry, box: box),
            ),
            child: drawn,
          ),
        // Your answer that waits with its page's notes, as a note that
        // waits shows, with Delete; another pick replaces it (S136).
        DecisionEntry(kind: DecisionEntryKind.answer, :final id?) =>
          WaitingToSend(
            waits: waitsWithNotes(decision, page, entry),
            onDelete: () => ref
                .read(pageActionsProvider)
                .deleteDecisionNote(page?.id, decision.id, id),
            child: drawn,
          ),
        _ => drawn,
      };
    }

    final goings = notesGoing(ref, decision.id, view);
    final column = KeyList.whole(
      newest: true,
      child: GlideColumn(
        gap: 12,
        still: true,
        children: [
          KeyedSubtree(
            key: const ValueKey('heading'),
            child: Row(
              spacing: 8,
              children: [
                Text(
                  'Thread'.toUpperCase(),
                  semanticsLabel: 'Thread',
                  style: TextStyle(
                    fontSize: FontSizes.xs,
                    fontWeight: FontWeight.w600,
                    height: 1.3,
                    letterSpacing: .08 * FontSizes.xs,
                    color: palette.ink3,
                  ),
                ),
                if (talk > 0)
                  Text(
                    '· $talk',
                    style: TextStyle(
                      fontFamily: Fonts.mono,
                      fontSize: 11,
                      fontWeight: FontWeight.w500,
                      height: 1,
                      color: palette.ink3,
                    ),
                  ),
              ],
            ),
          ),
          if (from != null)
            KeyedSubtree(key: const ValueKey('from'), child: from),
          // A note on its way is the thread's first, where it will stand.
          if (entries.isEmpty && goings.isEmpty && from == null)
            Text(
              write
                  ? 'No notes yet. Pin one to an option, a capture or the '
                        'question.'
                  : 'No notes yet.',
              key: const ValueKey('none'),
              style: TextStyle(fontSize: FontSizes.s, color: palette.ink3),
            ),
          // Each by its own, so that one deleted leaves alone; yours by the
          // id they were sent with (S491), the one they were drawn by on
          // their way, so that they take its place there (A338).
          for (final (_, entry) in entries)
            KeyedSubtree(
              key: switch (entry.sendId) {
                final sendId? => ValueKey(('sent', sendId)),
                null => ValueKey(entry.id ?? (entry.kind, entry.at)),
              },
              child: waitingOf(entry),
            ),
          // Then your notes on their way, as the notes they will be, dimmed
          // as the chat draws a message of yours on its way, with no line,
          // until the note each made takes its place (A338); and an answer of
          // yours alike, so that one the decision closed under stands there
          // until the server takes it or refuses it (A568).
          for (final going in goings)
            KeyedSubtree(
              key: ValueKey(('sent', going.sendId)),
              child: WaitingToSend(
                waits: false,
                child: _EntryOf(
                  decision: decision,
                  view: view,
                  entry: DecisionEntry(
                    kind: going.options == null
                        ? DecisionEntryKind.note
                        : DecisionEntryKind.answer,
                    at: going.at,
                    pin: going.pin,
                    options: going.options ?? const [],
                    text: going.words,
                    chips: going.chips,
                  ),
                  going: going,
                  now: now,
                ),
              ),
            ),
        ],
      ),
    );
    if (!ruled) return column;
    return Container(
      padding: const EdgeInsets.only(top: 12),
      decoration: BoxDecoration(
        border: PixelBorder.of(context, top: BorderSide(color: palette.line)),
      ),
      child: column,
    );
  }
}

/// One entry of the thread, as its kind draws it.
class _EntryOf extends ConsumerWidget {
  const _EntryOf({
    required this.decision,
    required this.view,
    required this.entry,
    required this.now,
    this.unread = false,
    this.box,
    this.going,
  });

  final Decision decision;
  final DecisionView view;
  final DecisionEntry entry;

  /// Your note or answer on its way that [entry] stands for, until the entry
  /// it made takes its place (A338); null for an entry the server made.
  final Going? going;

  /// Whether it is a reply you hadn't read, which a dot leads.
  final bool unread;

  /// The box a note's words are edited in, in their place (S136).
  final Widget? box;

  final DateTime now;

  /// Your note or answer as a message of yours in a thread, [over] leading
  /// the line over its words; the version it saw follows, when a patch came
  /// since, then when. Its words are as its agent gets them, the skills and
  /// files you picked in its own form, which your words draw back as their
  /// chips (A175).
  Widget _yours(WidgetRef ref, {required List<Widget> over}) {
    final words = writtenFor(
      entry.text ?? '',
      entry.chips,
      ref.watch(
        agentProvider(
          ref.watch(drawnOf(decision.chat, (chat) => chat.kind)) ??
              AgentKind.unknown,
        ),
      ),
    );
    return ThreadNote(
      // The decision's chat keeps its images.
      chat: decision.chat,
      bubble: Bubble([
        going?.message(words) ??
            YourMessage(
              id: entry.id ?? '',
              at: entry.at,
              text: words,
              images: entry.images,
            ),
      ]),
      face: decision.chat,
      now: now,
      over: over,
      detail: switch (entry.version) {
        final version? when version < view.version => 'at v$version',
        _ => null,
      },
      box: box,
    );
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return switch (entry.kind) {
      DecisionEntryKind.note => _yours(
        ref,
        over: [
          // In the question's own thread, a note on the question needs no
          // mark; one on an option or a capture keeps its.
          if (entry.pin case final pin? when pin != 'q')
            PinChip(label: pinnedLabel(pin), pinned: true),
          // A page's question's note from its page says what you clicked in
          // the question's element, as a note's card does (A53).
          if (entry.path case final path?)
            CardOn(
              element: elementNameOf(entry.element ?? '', tagOfPath(path)),
            ),
        ],
      ),
      DecisionEntryKind.answer => _yours(
        ref,
        over: [PinChip(label: answeredLabel(decision, entry.options))],
      ),
      DecisionEntryKind.reply => ThreadNote(
        chat: decision.chat,
        bubble: Bubble([
          AgentMessage(
            id: entry.id ?? '',
            at: entry.at,
            text: entry.text ?? '',
          ),
        ]),
        face: decision.chat,
        now: now,
        unread: unread,
      ),
      DecisionEntryKind.patch => Padding(
        padding: const EdgeInsets.only(left: 2),
        child: InfoLineRow(
          glyph: Glyphs.history,
          what: 'v${entry.version}',
          detail: InfoDetail.plain('Patched ${blockLabel(entry.block)}'),
        ),
      ),
      DecisionEntryKind.settle => Padding(
        padding: const EdgeInsets.only(left: 2),
        child: InfoLineRow(
          glyph: Glyphs.check,
          what: settledLabel(decision, entry.options),
        ),
      ),
      // As the settle's line, with its agent's reason (S83); its page's
      // drop gives none.
      DecisionEntryKind.withdraw => Padding(
        padding: const EdgeInsets.only(left: 2),
        child: switch (entry.text?.trim()) {
          final reason? when reason.isNotEmpty => InfoLineRow(
            glyph: Glyphs.close,
            what: 'Withdrawn',
            detail: InfoDetail.quote(reason),
          ),
          _ => const InfoLineRow(
            glyph: Glyphs.close,
            what: 'Withdrawn with its page',
          ),
        },
      ),
      // A view's thread keeps no delete, no send and no edit
      // ([DecisionView.gained]).
      DecisionEntryKind.link ||
      DecisionEntryKind.delete ||
      DecisionEntryKind.send ||
      DecisionEntryKind.edit => const SizedBox.shrink(),
    };
  }
}

/// Your notes and answers on their way to decision [id], but those whose
/// entry [view]'s thread holds already.
List<Going> notesGoing(WidgetRef ref, DecisionId id, DecisionView view) {
  final taken = {for (final entry in view.thread) ?entry.sendId};
  return [
    for (final going in goingFrom(ref, decisionDraft(id)))
      if (!taken.contains(going.sendId)) going,
  ];
}

/// The entries of [view]'s thread that call you, as an agent's message does
/// in a chat's ([callsYou]), by their keys: its agent's replies, one that
/// came in while you read above marking To the latest with its dot
/// ([FollowsFoot.calls]).
Set<Object> callsIn(DecisionView view) => {
  for (final entry in view.thread)
    if (entry.kind == DecisionEntryKind.reply) (entry.kind, entry.id, entry.at),
};

/// Your notes and answers in [view]'s thread, and those on their way to it,
/// [goings], by the ids you sent them with, which they keep as the server takes
/// them ([FollowsFoot.said]).
Set<Object> yoursIn(DecisionView view, List<Going> goings) => {
  for (final entry in view.thread)
    if (entry.kind case DecisionEntryKind.note || DecisionEntryKind.answer)
      entry.sendId ?? (entry.kind, entry.id, entry.at),
  for (final going in goings) going.sendId,
};

/// What a note is pinned to, as its chip in the thread says it: `on A`,
/// `on the question`, or the capture's name.
String pinnedLabel(String pin) =>
    pin == 'q' ? 'on the question' : 'on ${pinLabel(pin)}';

/// What an answer of [options] picked, as its chip says it: `answered A`,
/// `answered 1, 2`, `answered none`, or a check's answer given, as `Done`
/// or `Approved`.
String answeredLabel(Decision decision, List<String> options) =>
    decision.kind == DecisionKind.check
    ? decision.checkAnswer.given
    : 'answered ${options.isEmpty ? 'none' : options.join(', ')}';

/// What a settle on [options] says: `Settled on A`, `Settled on none`, or a
/// check's answer given, as `Done` or `Approved`.
String settledLabel(Decision decision, List<String> options) =>
    decision.kind == DecisionKind.check
    ? decision.checkAnswer.given
    : 'Settled on ${options.isEmpty ? 'none' : options.join(', ')}';

/// A block as a patch's line names it: the question, the context, or an
/// option by its letter or number.
String blockLabel(String? block) => switch (block) {
  'q' => 'the question',
  'ctx' => 'the context',
  final block? => block,
  null => 'a block',
};

/// How words of yours that wait for Send notes are edited (S136): the
/// box's place among the drafts, [draft]; which note they are, [note], and its
/// thread's box, [into], where an edit you left goes as the note does (A702);
/// the words it starts with,
/// [words], with the chips its place keeps in them, [chips]; the images
/// they carried, read back to wait in the box with
/// them, [images], null where the box takes none;
/// how the edit is kept, with the images the box holds then, [keep]
/// ([NoteEdits.keep]), the server's refusal coming as [Refused];
/// and what stands in the words' place while you edit them, given the
/// box, [shows].
typedef NoteEdit = ({
  KeptBox draft,
  String note,
  KeptBox into,
  String words,
  List<MessageChip> chips,
  FutureOr<List<YourImage>> Function()? images,
  Future<void> Function(
    String words,
    List<YourImage> images,
    List<MessageChip> chips,
  )
  keep,
  Widget Function(Widget box) shows,
});

/// Your words in a thread, a page's note or write or a note on a decision,
/// or your answer to a page's question, on their way to its agent:
/// [child], dimmed as a message you queued is ([PendingDim]), over a line
/// that says where they are. While they wait for their page's
/// Send notes (S81, S136; decisions.md, *A page's notes go together or at
/// once*), it says so, with Delete, and Edit beside it for words [edit]
/// takes, icons with their tips, shown on hover or once you click or tap
/// them (shell.md, *An item's actions are icons*). Edit puts the words back
/// in the box they were written in, in their place ([NoteEditBox]), with
/// the images they carried, each where its token stood, as Up brings back
/// a queued message's: Enter keeps the edit, with the images the box holds
/// then, and Escape leaves them as they were, what you had changed waiting for
/// the next Edit, on any of your devices (A702; [DraftEdits]). Once they went, it
/// says [queued] until their agent is given them (L96), as a message the
/// agent hasn't taken says Queued, one line under the last of yours queued
/// one after another ([saysQueued]). Given, the dim lifts and the line
/// folds away; then it is [child] as it was.
class WaitingToSend extends HookConsumerWidget {
  const WaitingToSend({
    super.key,
    required this.waits,
    this.waitsLine = line,
    this.undecided = false,
    this.onDelete,
    required this.child,
    this.edit,
    this.queued,
    this.saysQueued = true,
  });

  /// How Edit takes them; none for what it doesn't, as your answer, which
  /// another pick replaces.
  final NoteEdit? edit;

  /// Whether they wait for their page's Send notes, or for Ask an agent on a
  /// review no agent holds.
  final bool waits;

  /// What the line says while they do: [line], or [askLine].
  final String waitsLine;

  /// Whether that they don't isn't the server's word yet: what you pressed
  /// there is on its way ([pressGoing]), and refused, they wait again; or their
  /// page's row is yet to come.
  final bool undecided;

  /// What the line says once they went and their agent wasn't given them
  /// yet ([queuedLabel]); null once it was.
  final String? queued;

  /// Whether its own line says [queued]: not when yours queued right after
  /// it says it for both, under the last of them, each still dimmed on its
  /// own.
  final bool saysQueued;

  /// Deletes them while they wait; none for words still on their way to
  /// the server, which stand as the chat's message on its way does until
  /// what they made takes their place (A338).
  final VoidCallback? onDelete;
  final Widget child;

  /// What its line says while they wait for Send notes.
  static const line = 'Waits for Send notes';

  /// What it says on a review no agent holds, whose Send notes is Ask an agent
  /// ([AgentPage.unheldReview]).
  static const askLine = 'Waits for Ask an agent';

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final palette = Palette.of(context);
    final hovered = useState(false);
    final tapped = useState(false);
    final editing = useState(false);
    // Whether Edit is reading the words' images back.
    final opening = useRef(false);
    final onDelete = this.onDelete;
    final delete = onDelete == null
        ? null
        : IconButtonGhost(
            glyph: Glyphs.trash,
            label: 'Delete',
            firstClickOnly: true,
            onPressed: onDelete,
          );
    final edit = this.edit;
    // Edited only while they wait: once they went, they stand as sent.
    final edits = editing.value && waits && edit != null;
    final dims = !edits && (waits || queued != null);
    final said = waits ? waitsLine : (saysQueued ? queued : null);
    final kept = ref.read(draftEditsProvider.notifier);
    // An edit you left waits in its box, which nothing opens but Edit.
    final left = edit != null && ref.watch(editLeftIn(edit.draft));
    // The box closes, and empties of what you changed nothing of, the images
    // Edit read back into it going with its words (S191).
    void leave() {
      if (edit != null) {
        kept.leave(edit.draft, edit.words, draft: edit.note);
      }
      editing.value = false;
    }

    // Left on another of your devices, it's left here too.
    useEffect(() {
      if (left && editing.value) {
        WidgetsBinding.instance.addPostFrameCallback((_) {
          if (context.mounted) editing.value = false;
        });
      }
      return null;
    }, [left]);

    // What went from the box, by its Enter or as its notes went, on its way in
    // the one sender under the box's own key until the note shows it (A347):
    // the box closes then, unless you wrote in it since, or it came back,
    // which stays to keep or leave.
    final onItsWay =
        edit != null && goingFrom(ref, unshownGoing(edit.draft)).isNotEmpty;
    final sends = ref.watch(
      boxSendsProvider.select((all) => all[edit?.draft] ?? 0),
    );
    useEffect(() {
      if (sends > 0 && !onItsWay) {
        WidgetsBinding.instance.addPostFrameCallback((_) {
          if (!context.mounted || edit == null) return;
          if (!ref.read(draftSyncProvider).holds(edit.draft).holds) {
            editing.value = false;
          }
        });
      }
      return null;
    }, [sends, onItsWay]);

    // Whether its box opened again by itself.
    final again = useRef(false);

    // Edit: what you had left of an edit, else the words in their box again,
    // with the images they carried once those are read back; none is lost, so one that can't be read
    // leaves them as they were. One read at a time: Edit again while it
    // reads, or once the box is open, does nothing, so what you write in
    // the box stays.
    Future<void> open(NoteEdit edit) async {
      if (opening.value || editing.value) return;
      var images = const <YourImage>[];
      if (edit.images case final read? when !kept.left(edit.draft)) {
        opening.value = true;
        try {
          images = await read();
        } catch (error, stack) {
          reportError(error, stack, "while reading back a note's images");
          return;
        } finally {
          opening.value = false;
        }
        if (!context.mounted) return;
      }
      // The chips its place keeps with its words come back as the chips
      // they are (A175, round 1).
      ref.read(mentionMarksProvider).picked(edit.chips);
      kept.edit(edit.draft, edit.note, edit.words, images: images);
      again.value = false;
      editing.value = true;
    }

    // Enter keeps the edit, which goes on as one while it's on its way: refused,
    // it's back in its box, still that edit.
    Future<void> keep(
      NoteEdit edit,
      String words,
      List<YourImage> images,
      List<MessageChip> chips,
    ) async {
      final going = edit.keep(words, images, chips);
      final begun = kept.saved(edit.draft);
      try {
        await going;
      } catch (_) {
        kept.again(edit.draft, begun);
        rethrow;
      }
    }

    // What you'd begun in it opens again on them, while they wait (A533), but
    // for an edit you left.
    useBegun(ref, waits ? edit?.draft : null, () {
      if (editing.value || edit == null || kept.left(edit.draft)) return;
      again.value = true;
      editing.value = true;
    });

    // Words that went while you edited them stand as sent, as you'd edited
    // them ([NoteEdits.keepOpen]), and their box goes. Refused, they wait
    // again, and it opens on them ([useBegun]).
    final waiting = useRef(waits)..value = waits;
    useEffect(() {
      if (!waits && editing.value) {
        WidgetsBinding.instance.addPostFrameCallback((_) {
          if (context.mounted && !waiting.value) editing.value = false;
        });
      }
      return null;
    }, [waits]);

    // Once the server took them, there is no next Edit: what their box still
    // holds, as an edit you had left, goes to their thread's box (A702).
    final went = !waits && !undecided;
    final gone = useRef(went)..value = went;
    final holding =
        edit != null &&
        ref.watch(
          composerDraftsProvider.select(
            (all) => all[edit.draft]?.isNotEmpty ?? false,
          ),
        );
    useEffect(() {
      if (went && holding) {
        WidgetsBinding.instance.addPostFrameCallback((_) {
          if (!context.mounted || !gone.value) return;
          kept.gone(edit.draft, edit.into, went: edit.words);
        });
      }
      return null;
    }, [went, holding]);

    // On the phone, a tap on words the chat's frame draws marks them, with
    // their Copy, and shows Edit and Delete with it; one elsewhere puts
    // them away with the mark (A187).
    return NotificationListener<MessageMarked>(
      onNotification: (marked) {
        if (waits) tapped.value = marked.marked;
        return false;
      },
      child: RestedRow(
        isRow: !edits,
        onRest: (rests) => hovered.value = rests,
        child: _TapShown(
          onTap: waits && !edits ? () => tapped.value = !tapped.value : null,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              PendingDim(
                on: dims,
                child: edits
                    ? edit.shows(
                        NoteEditBox(
                          draft: edit.draft,
                          takesKeys: !again.value,
                          takesImages: edit.images != null,
                          onKeep: (words, images, chips) =>
                              keep(edit, words, images, chips),
                          onLeave: leave,
                        ),
                      )
                    : child,
              ),
              Fold(
                child: said == null
                    ? null
                    : Padding(
                        padding: const EdgeInsets.only(top: 2),
                        child: Row(
                          spacing: 6,
                          children: [
                            Flexible(
                              child: Text(
                                said,
                                maxLines: 1,
                                softWrap: false,
                                overflow: TextOverflow.ellipsis,
                                style: TextStyle(
                                  fontSize: FontSizes.xs,
                                  color: palette.ink3,
                                ),
                              ),
                            ),
                            if (waits)
                              ShownFade(
                                shown:
                                    !edits && (hovered.value || tapped.value),
                                // Built while they show (A318): hidden, they
                                // are what screen readers find alone.
                                rest: Row(
                                  mainAxisSize: MainAxisSize.min,
                                  spacing: 2,
                                  children: [
                                    if (edit != null)
                                      IconButtonAtRest(
                                        label: 'Edit',
                                        onPressed: () => unawaited(open(edit)),
                                      ),
                                    IconButtonAtRest(
                                      label: 'Delete',
                                      onPressed: onDelete,
                                    ),
                                  ],
                                ),
                                child: Row(
                                  mainAxisSize: MainAxisSize.min,
                                  spacing: 2,
                                  children: [
                                    if (edit != null)
                                      IconButtonGhost(
                                        glyph: Glyphs.rename,
                                        label: 'Edit',
                                        onPressed: () => unawaited(open(edit)),
                                      ),
                                    ?delete,
                                  ],
                                ),
                              ),
                          ],
                        ),
                      ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// [child], whose buttons a tap on it shows, [onTap], which the keyboard shows
/// by being on it ([TapShows]).
class _TapShown extends StatelessWidget {
  const _TapShown({required this.onTap, required this.child});

  final VoidCallback? onTap;
  final Widget child;

  @override
  Widget build(BuildContext context) => TapShows(
    onTap: onTap,
    child: GestureDetector(
      behavior: HitTestBehavior.translucent,
      onTap: onTap,
      excludeFromSemantics: true,
      child: child,
    ),
  );
}

/// Your words that wait for Send notes back in the box they were written
/// in, in their place (S136; decisions.md, *A note that waits can be
/// edited*): the one composer, its words [draft]'s, which hold the words
/// as Edit put them there, and the images it brought back with them where
/// it [takesImages], focused, its caret at their end, listing what [lists]
/// says (A175). Enter keeps them, with the images it holds then and the
/// chips you picked, through [onKeep], the server's refusal
/// saying why under it, the words staying; Escape, or leaving it with
/// nothing in it, leaves them as they were, [onLeave], which keeps what you
/// changed. While an edit is on
/// its way, the box stays, though Send emptied it and, on the phone, took
/// the keyboard down with it.
class NoteEditBox extends HookWidget {
  const NoteEditBox({
    super.key,
    required this.draft,
    required this.onKeep,
    required this.onLeave,
    this.takesKeys = true,
    this.takesImages = false,
  });

  final KeptBox draft;

  /// Whether it takes the keys as it opens; not one that opens again by
  /// itself on what you'd begun, where you stay where you type (A533).
  final bool takesKeys;
  final Future<void> Function(
    String words,
    List<YourImage> images,
    List<MessageChip> chips,
  )
  onKeep;
  final VoidCallback onLeave;

  /// Whether it takes images, as the box the words were written in does.
  final bool takesImages;

  @override
  Widget build(BuildContext context) {
    final focus = useFocusNode();
    // Whether an edit is on its way: the box it went from stays for what
    // comes back.
    final keeping = useRef(false);
    useEffect(() {
      if (!takesKeys) return null;
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (context.mounted) focus.requestFocus();
      });
      return null;
    }, const []);
    return CallbackShortcuts(
      bindings: {const SingleActivator(LogicalKeyboardKey.escape): onLeave},
      child: Consumer(
        builder: (context, ref, _) => Focus(
          skipTraversal: true,
          canRequestFocus: false,
          onFocusChange: (focused) {
            if (!focused &&
                !keeping.value &&
                (ref.read(composerDraftsProvider)[draft] ?? '')
                    .trim()
                    .isEmpty) {
              onLeave();
            }
          },
          child: MessageBox(
            draft: draft,
            look: BoxLook.card,
            takesImages: takesImages,
            send: BoxSend.whileWritten,
            growsUp: false,
            focus: focus,
            hint: 'Your note',
            notSentLabel: 'Not saved',
            onSend: (words, images, chips) async {
              keeping.value = true;
              final kept = trimmedWithChips(words, chips);
              try {
                await onKeep(kept.text, images, kept.chips);
              } finally {
                keeping.value = false;
              }
            },
          ),
        ),
      ),
    );
  }
}

/// What the line under your words on their way to an agent says once they
/// went and it wasn't given them yet (L96): that they wait for it to be back
/// while it's [away], by its name ([awayNameOf]), else Queued, as a message
/// it hasn't taken says.
String queuedLabel(String? away) => switch (away) {
  final name? => 'Queued until $name is back',
  null => 'Queued',
};

/// The name of [agent], a chat's, in its team, while it takes none of your
/// notes until it is back ([awayFromNotes]); null while it takes them.
String? awayNameOf(Chat agent) =>
    awayFromNotes(agent) ? teamNameOf(agent) : null;

/// Whether [agent], a chat's, takes none of your notes until it is back,
/// which they never bring about: it is archived, and Reopen brings it back.
/// Any other wakes for them, whatever ended its process (S462).
bool awayFromNotes(Chat agent) => agent.archived;

/// What a note is on in its page, as its card there says it (page 9's
/// `.card .on`): `On “Mark all read”`, the element's words stronger, and
/// [rest] after it, when given, as `Coming back · 22:38`.
class CardOn extends StatelessWidget {
  const CardOn({
    super.key,
    required this.element,
    this.rest,
    this.quoted = true,
  });

  final String element;

  /// Whether [element] is what it's on as it reads, in quotes, and [rest]
  /// where that stands; else both are one line's words, as `On lines 42–45,
  /// the ones GitHub shows` (A723).
  final bool quoted;

  /// The state, and the time, after it: a card's; a decision's thread's
  /// note has them after it on its line ([ThreadNote.over]).
  final String? rest;

  /// How wide it stands whole in [context]'s type, on [element] and its
  /// [rest].
  static double widthIn(
    BuildContext context, {
    required String element,
    String? rest,
    bool quoted = true,
  }) {
    final its = CardOn(element: element, rest: rest, quoted: quoted);
    final painter = TextPainter(
      text: TextSpan(
        style: DefaultTextStyle.of(context).style.merge(_styleIn(context)),
        children: [its._wordsIn(context)],
      ),
      maxLines: 1,
      textDirection: Directionality.of(context),
      textScaler: MediaQuery.textScalerOf(context),
    )..layout();
    final width = painter.width;
    painter.dispose();
    return width;
  }

  static TextStyle _styleIn(BuildContext context) => TextStyle(
    fontSize: FontSizes.xs,
    height: 1.35,
    color: Palette.of(context).ink3,
  );

  TextSpan _wordsIn(BuildContext context) => TextSpan(
    children: [
      const TextSpan(text: 'On '),
      TextSpan(
        text: quoted ? '“$element”' : element,
        style: TextStyle(
          fontWeight: FontWeight.w500,
          color: Palette.of(context).ink2,
        ),
      ),
      if (rest case final rest?)
        TextSpan(text: quoted ? ' · $rest' : ', $rest'),
    ],
  );

  @override
  Widget build(BuildContext context) => Text.rich(
    _wordsIn(context),
    maxLines: 1,
    softWrap: false,
    overflow: TextOverflow.ellipsis,
    style: _styleIn(context),
  );
}
