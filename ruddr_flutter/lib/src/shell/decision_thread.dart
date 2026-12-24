import 'dart:async';

import 'package:flutter/services.dart' show LogicalKeyboardKey;
import 'package:flutter/widgets.dart';
import 'package:flutter_hooks/flutter_hooks.dart';
import 'package:hooks_riverpod/hooks_riverpod.dart';

import '../backend/backend.dart';
import '../model/chat.dart';
import '../model/decision.dart';
import '../model/page.dart';
import '../model/shortcuts.dart';
import '../model/thread.dart';
import '../theme/palette.dart';
import '../theme/tokens.dart';
import '../widgets/avatar.dart';
import '../widgets/beam.dart';
import '../widgets/buttons.dart';
import '../widgets/fold.dart';
import '../widgets/glide_column.dart';
import '../widgets/glyph.dart';
import '../widgets/pending_dim.dart';
import '../widgets/shown_fade.dart';
import '../widgets/unread_dot.dart';
import '../widgets/whole_pixels.dart';
import 'box_lists.dart' show BoxLists;
import 'composer.dart';
import 'composer_images.dart' show composerImagesProvider, keptImagesOf;
import 'decision_field.dart';
import 'info_run.dart';
import 'mentions.dart' show mentionMarksProvider;
import 'decisions_state.dart' show decisionDraft, decisionEntrySent;
import 'pages_state.dart';
import 'sent_once.dart' show Going, goingFrom, goingProvider, unshownGoing;
import 'team.dart';
import 'message_frame.dart';
import 'thread_view.dart' show MessageWords;
import 'time.dart';

/// A decision's thread (the decisions page's `.dthr`, *Thread and patch*):
/// its heading, with how much talk it holds, then, in its order, your notes,
/// each with what it is pinned to and, written on a page's question from its
/// page, the element you clicked, your answers, with what they picked, its
/// agent's replies under its chat's avatar and name, a line for each patch,
/// with the version it made, and one for the settle. Links show only under
/// Commits. With nothing yet, it says so, and, while you can [write], where a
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
    final now = useTime(ref.watch(clockProvider), (now) {
      DateTime? soonest;
      for (final (_, entry) in entries) {
        final next = stampLabelChanges(entry.at, now);
        if (next != null && (soonest == null || next.isBefore(soonest))) {
          soonest = next;
        }
      }
      return soonest;
    });
    final chat = ref.watch(
      chatsProvider.select(
        (chats) =>
            chats.value?.where((each) => each.id == decision.chat).firstOrNull,
      ),
    );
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
    final taken = {for (final entry in view.thread) ?entry.sendId};
    Widget entryOf(DecisionEntry entry, {Widget? box}) => _EntryOf(
      decision: decision,
      view: view,
      entry: entry,
      chat: chat,
      now: now,
      box: box,
    );

    Widget waitingOf(DecisionEntry entry) {
      final drawn = entryOf(entry);
      return switch (entry) {
        DecisionEntry(kind: DecisionEntryKind.note, :final id?) =>
          WaitingToSend(
            waits: waitsWithNotes(decision, page, entry),
            queued: queued(entry) ? queuedLabel(chat) : null,
            saysQueued: !sharing.contains(entry),
            // Under the words, past who wrote them ([ThreadTalk]).
            indent: 28,
            onDelete: () => unawaited(_deleteNote(ref, decision.id, id)),
            // Its words back in the box, under who wrote them (S136).
            edit: (
              draft: ('decision note edit', decision.id, id),
              words: entry.text ?? '',
              chips: const [],
              // As a page's note's edit does, since a note on the page's
              // question's element carries them (S191).
              images: () => keptImagesOf(
                ref.read(backendProvider),
                decision.chat,
                entry.images,
              ),
              // On its way until the decision's thread holds the edit it
              // made, an answer lost on the way sent again under its id
              // (A347).
              keep: (going, words, images, _) {
                final backend = ref.read(backendProvider);
                return ref
                    .read(goingProvider.notifier)
                    .send<DecisionEntry>(
                      going,
                      (sendId) => backend.editDecisionNote(
                        decision.id,
                        id,
                        words,
                        images: images,
                        sendId: sendId,
                      ),
                      landed: (sendId, {made}) =>
                          decisionEntrySent(decision.id, sendId, made: made),
                    );
              },
              shows: (box) => entryOf(entry, box: box),
              lists: null,
            ),
            child: drawn,
          ),
        // Your answer that waits with its page's notes, as a note that
        // waits shows, with Delete; another pick replaces it (S136).
        DecisionEntry(kind: DecisionEntryKind.answer, :final id?) =>
          WaitingToSend(
            waits: waitsWithNotes(decision, page, entry),
            indent: 28,
            onDelete: () => unawaited(_deleteNote(ref, decision.id, id)),
            child: drawn,
          ),
        _ => drawn,
      };
    }

    // Your notes on their way, but those whose note is in the thread.
    final goings = [
      for (final going in goingFrom(ref, decisionDraft(decision.id)))
        if (!taken.contains(going.sendId)) going,
    ];
    final column = GlideColumn(
      gap: 12,
      children: [
        KeyedSubtree(
          key: const ValueKey('heading'),
          child: Row(
            spacing: 8,
            children: [
              Text(
                'THREAD',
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
        // until the note each made takes its place (A338).
        for (final going in goings)
          KeyedSubtree(
            key: ValueKey(('sent', going.sendId)),
            child: WaitingToSend(
              waits: false,
              indent: 28,
              child: _EntryOf(
                decision: decision,
                view: view,
                entry: DecisionEntry(
                  kind: DecisionEntryKind.note,
                  at: going.at,
                  pin: going.pin,
                  text: going.words,
                ),
                going: going,
                chat: chat,
                now: now,
              ),
            ),
          ),
      ],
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

/// Deletes your [note], a note or an answer, on decision [id] as it waits
/// with its page's notes (S81, S136): one the server refuses, as one sent
/// meanwhile, is reported.
Future<void> _deleteNote(WidgetRef ref, DecisionId id, String note) async {
  try {
    await ref.read(backendProvider).deleteDecisionNote(id, note);
  } catch (error, stack) {
    FlutterError.reportError(
      FlutterErrorDetails(
        exception: error,
        stack: stack,
        library: 'ruddr',
        context: ErrorDescription('while deleting a note'),
      ),
    );
  }
}

/// One entry of the thread, as its kind draws it.
class _EntryOf extends StatelessWidget {
  const _EntryOf({
    required this.decision,
    required this.view,
    required this.entry,
    required this.chat,
    required this.now,
    this.box,
    this.going,
  });

  final Decision decision;
  final DecisionView view;
  final DecisionEntry entry;

  /// Your note on its way that [entry] stands for, until the note it made
  /// takes its place (A338); null for an entry the server made.
  final Going? going;

  /// The box a note's words are edited in, in their place (S136).
  final Widget? box;

  /// The decision's chat, whose agent replies.
  final Chat? chat;

  final DateTime now;

  /// [entry], your note or answer, as a message of yours, which the
  /// decision's chat keeps the images of.
  ({ChatId chat, YourMessage message}) yoursIn(DecisionEntry entry) => (
    chat: decision.chat,
    message:
        going?.message(entry.text ?? '') ??
        YourMessage(
          id: entry.id ?? '',
          at: entry.at,
          text: entry.text ?? '',
          images: entry.images,
        ),
  );

  @override
  Widget build(BuildContext context) {
    // What your note or answer saw, when a patch came since.
    final saw = switch (entry.version) {
      final version? when version < view.version => 'at v$version',
      _ => null,
    };
    return switch (entry.kind) {
      DecisionEntryKind.note => ThreadTalk(
        who: const YouDisc(),
        name: 'you',
        at: stampLabel(entry.at, now),
        // In the question's own thread, a note on the question needs no
        // mark; one on an option or a capture keeps its.
        chip: switch (entry.pin ?? 'q') {
          'q' => null,
          final pin => PinChip(label: pinnedLabel(pin), pinned: true),
        },
        saw: saw,
        // A page's question's note from its page says what you clicked
        // in the question's element, as a note's card does (A53).
        on: switch (entry.path) {
          final path? => CardOn(
            element: elementNameOf(entry.element ?? '', tagOfPath(path)),
          ),
          null => null,
        },
        box: box,
        yours: yoursIn(entry),
      ),
      DecisionEntryKind.answer => ThreadTalk(
        who: const YouDisc(),
        name: 'you',
        at: stampLabel(entry.at, now),
        chip: PinChip(label: answeredLabel(decision, entry.options)),
        saw: saw,
        yours: yoursIn(entry),
      ),
      DecisionEntryKind.reply => ThreadTalk(
        who: AgentDisc(chat: chat),
        name: switch (chat) {
          final chat? => chat.agentName,
          null => '',
        },
        at: stampLabel(entry.at, now),
        words: AgentMessage(
          id: entry.id ?? '',
          at: entry.at,
          text: entry.text ?? '',
        ),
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

/// The entries of [view]'s thread that call you, as an agent's message does
/// in a chat's ([callsYou]), by their keys: its agent's replies, one that
/// came in while you read above marking To the latest with its dot
/// ([FollowsFoot.calls]).
Set<Object> callsIn(DecisionView view) => {
  for (final entry in view.thread)
    if (entry.kind == DecisionEntryKind.reply) (entry.kind, entry.id, entry.at),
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

/// Your words or the agent's in a decision's thread (the decisions page's
/// `.tn`): who, 20 px, beside a line with their name, when, and what a note
/// is pinned to or an answer picked, then what a note is on in its page,
/// when it says, and then the words, drawn as the chat's are
/// ([MessageWords]; threads.md, *One core*; A187): yours in a bubble of
/// your colour, the images they carried under them, and the agent's on the
/// page. The chat's frame is around them ([MessageFrame]): their Copy shows
/// after that line as the pointer rests on them, or once a tap marks them
/// on the phone, a code block's own Copy with it.
class ThreadTalk extends StatelessWidget {
  const ThreadTalk({
    super.key,
    required this.who,
    required this.name,
    required this.at,
    this.chip,
    this.saw,
    this.on,
    this.words,
    this.box,
    this.yours,
    this.unread = false,
  });

  final Widget who;
  final String name;
  final String at;
  final Widget? chip;

  /// The version your words saw, when a patch came since.
  final String? saw;

  /// What your note is on in its page, over your words: a page's
  /// question's note from its page, as `On “Flags 2”`.
  final Widget? on;

  /// The agent's words, Markdown, as its message.
  final AgentMessage? words;

  /// What stands in the words' place while you edit them: the box they
  /// were written in (S136; [WaitingToSend]).
  final Widget? box;

  /// Your words, as a message of yours, with the images they carried,
  /// which [chat] keeps; null for the agent's [words].
  final ({ChatId chat, YourMessage message})? yours;

  /// Whether they are an agent's reply you hadn't read as they showed: a
  /// dot leads them (design page 9's `.rep p .new`).
  final bool unread;

  @override
  Widget build(BuildContext context) {
    final yours = this.yours;
    final words = switch (yours) {
      (:final message, chat: _) => message.text,
      null => this.words?.text ?? '',
    };
    final sending = yours?.message.sending;
    final shown =
        box == null &&
        (words.trim().isNotEmpty ||
            (sending?.images ?? yours?.message.images ?? const []).isNotEmpty);
    // Yours on their way are dimmed, as the chat draws a message of yours
    // on its way (A338).
    if (!shown) {
      return PendingDim(on: sending != null, child: _talk(context, null));
    }
    return PendingDim(
      on: sending != null,
      child: MessageFrame(
        text: words,
        child: Builder(
          builder: (context) =>
              FramedMessage(child: _talk(context, MessageFrame.of(context))),
        ),
      ),
    );
  }

  Widget _talk(BuildContext context, MessageFrameState? frame) {
    final palette = Palette.of(context);
    final meta = TextStyle(fontSize: FontSizes.xs, color: palette.ink3);
    final yours = this.yours;
    // Its Copy stands after the last of its line's items, where that line
    // ends, however a long name wraps it, never over what a note is pinned
    // to.
    List<Widget> lasts(List<Widget> items) => [
      for (final (index, item) in items.indexed)
        index == items.length - 1 && frame != null
            ? KeyedSubtree(key: frame.time, child: item)
            : item,
    ];
    final text = frame == null
        ? null
        : DefaultTextStyle.merge(
            style: TextStyle(
              fontSize: FontSizes.s,
              height: 1.5,
              color: palette.ink,
            ),
            child: switch ((yours, words)) {
              ((:final chat, :final message), _) => MessageWords(
                chat: chat,
                blocks: [message],
                onPage: false,
              ),
              (null, final words?) => UnreadLead(
                unread: unread,
                child: MessageWords(chat: null, blocks: [words], onPage: true),
              ),
              (null, null) => const SizedBox.shrink(),
            },
          );
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      spacing: 8,
      children: [
        SizedBox.square(dimension: 20, child: who),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            spacing: 3,
            children: [
              Wrap(
                spacing: 6,
                runSpacing: 4,
                crossAxisAlignment: WrapCrossAlignment.center,
                children: [
                  Text(
                    name,
                    style: meta.copyWith(
                      fontWeight: FontWeight.w500,
                      color: palette.ink2,
                    ),
                  ),
                  ...lasts([
                    Text(at, style: meta),
                    ?chip,
                    if (saw case final saw?) Text(saw, style: meta),
                  ]),
                ],
              ),
              ?on,
              if (box case final box?)
                box
              else if (text != null)
                KeyedSubtree(
                  key: frame?.marks,
                  child: yours != null
                      ? Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 10,
                            vertical: 6,
                          ),
                          decoration: BoxDecoration(
                            color: palette.me,
                            borderRadius: BorderRadius.circular(Radii.card),
                          ),
                          // As wide as your words are, as your messages'
                          // are.
                          child: IntrinsicWidth(child: text),
                        )
                      : text,
                ),
            ],
          ),
        ),
      ],
    );
  }
}

/// How words of yours that wait for Send notes are edited (S136): the
/// box's place among the drafts, [draft]; the words it starts with,
/// [words], with the chips its place keeps in them, [chips]; the images
/// they carried, read back to wait in the box with
/// them, [images], null where the box takes none;
/// how the edit is kept, with the images the box holds then, [keep], on
/// its way under `going`, the box's key in the one sender ([Goings.send])
/// until the thread shows it, the server's refusal coming as [Refused];
/// and what stands in the words' place while you edit them, given the
/// box, [shows].
typedef NoteEdit = ({
  Object draft,
  String words,
  List<MessageChip> chips,
  Future<List<YourImage>> Function()? images,
  Future<void> Function(
    Object going,
    String words,
    List<YourImage> images,
    List<MessageChip> chips,
  )
  keep,
  Widget Function(Widget box) shows,
  BoxLists? lists,
});

/// Your words in a thread, a page's note or write or a note on a decision,
/// or your answer to a page's question, on their way to its agent:
/// [child], dimmed as a message you queued is ([PendingDim]), over a line
/// [indent] in that says where they are. While they wait for their page's
/// Send notes (S81, S136; decisions.md, *A page's notes go together or at
/// once*), it says so, with Delete, and Edit beside it for words [edit]
/// takes, icons with their tips, shown on hover or once you click or tap
/// them (shell.md, *An item's actions are icons*). Edit puts the words back
/// in the box they were written in, in their place ([NoteEditBox]), with
/// the images they carried, each where its token stood, as Up brings back
/// a queued message's: Enter keeps the edit, with the images the box holds
/// then, and Escape leaves them as they were. Once they went, it
/// says [queued] until their agent is given them (L96), as a message the
/// agent hasn't taken says Queued, one line under the last of yours queued
/// one after another ([saysQueued]). Given, the dim lifts and the line
/// folds away; then it is [child] as it was.
class WaitingToSend extends HookConsumerWidget {
  const WaitingToSend({
    super.key,
    required this.waits,
    this.onDelete,
    required this.child,
    this.edit,
    this.queued,
    this.saysQueued = true,
    this.indent = 0,
  });

  /// How Edit takes them; none for what it doesn't, as your answer, which
  /// another pick replaces.
  final NoteEdit? edit;

  /// Whether they wait for their page's Send notes.
  final bool waits;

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

  /// How far in its line stands, under the words rather than who wrote
  /// them.
  final double indent;

  /// What its line says while they wait for Send notes.
  static const line = 'Waits for Send notes';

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
            onPressed: onDelete,
          );
    final edit = this.edit;
    // Edited only while they wait: once they went, they stand as sent.
    final edits = editing.value && waits && edit != null;
    final dims = !edits && (waits || queued != null);
    final said = waits ? line : (saysQueued ? queued : null);
    // The box empties as it closes, the images Edit read back into it
    // going with its words, as it opens again (S191).
    void empty(NoteEdit edit) {
      ref.read(composerImagesProvider.notifier).take(edit.draft, '');
      ref.read(composerDraftsProvider.notifier).write(edit.draft, '');
    }

    void leave() {
      if (edit != null) empty(edit);
      editing.value = false;
    }

    // What Enter kept from the box, on its way in the one sender under the
    // box's own key until the note shows it (A347).
    final going = edit == null ? null : unshownGoing(edit.draft);
    final onItsWay = going != null && goingFrom(ref, going).isNotEmpty;
    // Whether an edit kept from the box was taken: the box closes as the
    // note shows it, unless you wrote in it since, which stays to keep or
    // leave (A347).
    final taken = useState(false);
    useEffect(() {
      if (taken.value && !onItsWay) {
        WidgetsBinding.instance.addPostFrameCallback((_) {
          if (!context.mounted) return;
          taken.value = false;
          final draft = edit?.draft;
          if (draft != null &&
              (ref.read(composerDraftsProvider)[draft] ?? '').trim().isEmpty) {
            editing.value = false;
          }
        });
      }
      return null;
    }, [taken.value, onItsWay]);

    // Edit: the words in their box again, with the images they carried
    // once those are read back; none is lost, so one that can't be read
    // leaves them as they were. One read at a time: Edit again while it
    // reads, or once the box is open, does nothing, so what you write in
    // the box stays.
    Future<void> open(NoteEdit edit) async {
      if (opening.value || editing.value) return;
      opening.value = true;
      final List<YourImage> images;
      try {
        images = switch (edit.images) {
          final read? => await read(),
          null => const [],
        };
      } catch (error, stack) {
        FlutterError.reportError(
          FlutterErrorDetails(
            exception: error,
            stack: stack,
            library: 'ruddr',
            context: ErrorDescription("while reading back a note's images"),
          ),
        );
        return;
      } finally {
        opening.value = false;
      }
      if (!context.mounted) return;
      empty(edit);
      // The chips its place keeps with its words come back as the chips
      // they are (A175, round 1).
      ref
          .read(composerDraftsProvider.notifier)
          .restore(
            edit.draft,
            ref.read(mentionMarksProvider).markedWith(edit.words, edit.chips),
            images: images,
          );
      editing.value = true;
    }

    // Words that went while you edited them stand as sent: the box goes,
    // with what it held.
    useEffect(() {
      if (!waits && editing.value) {
        WidgetsBinding.instance.addPostFrameCallback((_) {
          if (context.mounted) leave();
        });
      }
      return null;
    }, [waits]);

    // On the phone, a tap on words the chat's frame draws marks them, with
    // their Copy, and shows Edit and Delete with it; one elsewhere puts
    // them away with the mark (A187).
    return NotificationListener<MessageMarked>(
      onNotification: (marked) {
        if (waits) tapped.value = marked.marked;
        return false;
      },
      child: MouseRegion(
        onEnter: (_) => hovered.value = true,
        onExit: (_) => hovered.value = false,
        child: GestureDetector(
          behavior: HitTestBehavior.translucent,
          onTap: waits ? () => tapped.value = !tapped.value : null,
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
                          takesImages: edit.images != null,
                          lists: edit.lists,
                          onKeep: (words, images, chips) async {
                            await edit.keep(going!, words, images, chips);
                            if (context.mounted) taken.value = true;
                          },
                          onLeave: leave,
                        ),
                      )
                    : child,
              ),
              Fold(
                child: said == null
                    ? null
                    : Padding(
                        padding: EdgeInsetsDirectional.only(
                          start: indent,
                          top: 2,
                        ),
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

/// Your words that wait for Send notes back in the box they were written
/// in, in their place (S136; decisions.md, *A note that waits can be
/// edited*): the one composer, its words [draft]'s, which hold the words
/// as Edit put them there, and the images it brought back with them where
/// it [takesImages], focused, its caret at their end, listing what [lists]
/// says (A175). Enter keeps them, with the images it holds then and the
/// chips you picked, through [onKeep], the server's refusal
/// saying why under it, the words staying; Escape, or leaving it with
/// nothing in it, leaves them as they were, [onLeave]. While an edit is on
/// its way, the box stays, though Send emptied it and, on the phone, took
/// the keyboard down with it.
class NoteEditBox extends HookWidget {
  const NoteEditBox({
    super.key,
    required this.draft,
    required this.onKeep,
    required this.onLeave,
    this.takesImages = false,
    this.lists,
  });

  final Object draft;
  final Future<void> Function(
    String words,
    List<YourImage> images,
    List<MessageChip> chips,
  )
  onKeep;
  final VoidCallback onLeave;

  /// Whether it takes images, as the box the words were written in does.
  final bool takesImages;

  /// What its `$`, `/` and `#` list, as the box the words were written in
  /// does.
  final BoxLists? lists;

  @override
  Widget build(BuildContext context) {
    final palette = Palette.of(context);
    final focus = useFocusNode();
    final refusal = useState<String?>(null);
    // Whether an edit is on its way: the box it went from stays for what
    // comes back.
    final keeping = useRef(false);
    useEffect(() {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (context.mounted) focus.requestFocus();
      });
      return null;
    }, const []);
    return CallbackShortcuts(
      bindings: {const SingleActivator(LogicalKeyboardKey.escape): onLeave},
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Consumer(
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
                lists: lists,
                onSend: (words, images, chips) async {
                  refusal.value = null;
                  keeping.value = true;
                  final kept = trimmedWithChips(words, chips);
                  try {
                    await onKeep(kept.text, images, kept.chips);
                  } finally {
                    keeping.value = false;
                  }
                },
                onNotSent: (reason) {
                  if (context.mounted) refusal.value = reason;
                },
              ),
            ),
          ),
          if (refusal.value case final reason?)
            Padding(
              padding: const EdgeInsets.only(top: 6),
              child: Text(
                'Not kept: $reason',
                style: TextStyle(
                  fontSize: FontSizes.xs,
                  height: 1.35,
                  color: palette.ink3,
                ),
              ),
            ),
        ],
      ),
    );
  }
}

/// What the line under your words on their way to [agent], its chat, says
/// once they went and it wasn't given them yet (L96): that they wait for it
/// to be back while it is paused or pausing or has no terminal, which never
/// resumes for them, else Queued, as a message it hasn't taken says.
String queuedLabel(Chat? agent) => switch (agent) {
  final agent? when awayFromNotes(agent) =>
    'Queued till ${teamNameOf(agent)} is back',
  _ => 'Queued',
};

/// Whether [agent], a chat's, takes none of your notes until it is back,
/// which never resumes for them: it is paused or pausing, or has no
/// terminal.
bool awayFromNotes(Chat agent) =>
    agent.paused || agent.pausing || agent.agentId == null;

/// What a note is on in its page, as its card there says it (page 9's
/// `.card .on`): `On “Mark all read”`, the element's words stronger, and
/// [rest] after it, when given, as `Coming back · 22:38`.
class CardOn extends StatelessWidget {
  const CardOn({super.key, required this.element, this.rest});

  final String element;

  /// The state, and the time, after it: a card's; a thread's note has its
  /// time on its own line.
  final String? rest;

  /// How wide it stands whole in [context]'s type, on [element] and its
  /// [rest].
  static double widthIn(
    BuildContext context, {
    required String element,
    String? rest,
  }) {
    final its = CardOn(element: element, rest: rest);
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
        text: '“$element”',
        style: TextStyle(
          fontWeight: FontWeight.w500,
          color: Palette.of(context).ink2,
        ),
      ),
      if (rest case final rest?) TextSpan(text: ' · $rest'),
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

/// You, as your words in the thread are led (the decisions page's `.you`).
class YouDisc extends StatelessWidget {
  const YouDisc({super.key});

  @override
  Widget build(BuildContext context) {
    final palette = Palette.of(context);
    return DecoratedBox(
      decoration: BoxDecoration(
        color: palette.hoverRaised,
        shape: BoxShape.circle,
      ),
      child: Center(child: Glyph(Glyphs.user, size: 11, color: palette.ink3)),
    );
  }
}

/// The decision's or the page's agent, as its replies are led: its chat's
/// avatar, or a plain disc while the window doesn't know the chat.
class AgentDisc extends StatelessWidget {
  const AgentDisc({super.key, required this.chat});

  final Chat? chat;

  @override
  Widget build(BuildContext context) {
    final palette = Palette.of(context);
    return switch (chat) {
      final chat? => Avatar(
        seed: chat.avatarSeed,
        colors: AvatarPalettes.of(chat.palette),
        size: 20,
        ring: palette.page,
      ),
      null => DecoratedBox(
        decoration: BoxDecoration(
          color: palette.hoverRaised,
          shape: BoxShape.circle,
        ),
      ),
    };
  }
}
