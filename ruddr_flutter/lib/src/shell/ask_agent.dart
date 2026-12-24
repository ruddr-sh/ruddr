import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_hooks/flutter_hooks.dart';
import 'package:hooks_riverpod/hooks_riverpod.dart';
import 'package:flutter_riverpod/misc.dart' show ProviderListenable;

import '../backend/backend.dart';
import '../model/chat.dart';
import '../model/page.dart';
import '../model/project.dart';
import '../model/role.dart';
import '../theme/palette.dart';
import '../theme/tokens.dart';
import '../widgets/buttons.dart';
import '../widgets/escape_order.dart';
import '../widgets/fold.dart';
import '../widgets/glyph.dart';
import '../widgets/popover.dart';
import '../widgets/wheel_glide.dart';
import 'agent_card.dart';
import 'composer.dart';
import 'mentions.dart';
import 'new_chat.dart';
import 'notes_state.dart';
import 'on_its_way.dart' show OnItsWayLine, ViewFailed;
import 'pages_state.dart';
import '../model/review.dart' show notesGoLine;
import 'review_state.dart';
import 'send_note.dart';
import 'time.dart';

// Ask an agent (github.md, *Pull requests, Collaborators*; design page 98
// v8; A392): a PR's review, yours alone until an agent joins, given to one
// of the project's chats or to a new reviewer, from its row in the lane or
// from its head, and you stay where you were.

/// What Ask an agent's box starts from for the review of PR [number]
/// (github.md, *The box holds the ask*).
String reviewAskOf(int? number) =>
    'Review${number == null ? '' : ' #$number'}: read its change, then '
    'leave your notes on its lines.';

/// The role New reviewer starts in (github.md, *New reviewer opens its
/// picker in place*).
const reviewerRole = 'reviewer';

/// New reviewer's draft in Ask an agent's sheet for review [page] (A392):
/// a new chat's, in the review's project and its folder, in the reviewer's
/// role, on the agent, the model and the effort its file names until you
/// pick others, which its card picks on as a new chat's does
/// ([NewChatPicks]). It goes with the sheet.
final reviewerDraftProvider = NotifierProvider.autoDispose
    .family<ReviewerDraft, NewChat?, PageId>(ReviewerDraft.new);

class ReviewerDraft extends Notifier<NewChat?> with NewChatPicks {
  ReviewerDraft(this.page);

  final PageId page;

  /// The roles' reading its picks wait for ([start]), as a new chat's
  /// launch waits for its own.
  Future<void> _rolesRead = Future.value();

  @override
  NewChat? build() {
    // Once the review's row and its project are both known, whichever
    // comes last: a row's sheet can open on the review before the list of
    // pages holds it.
    final known = ref.watch(
      agentPageProvider(page).select((row) => row?.project),
    );
    final listed = ref.watch(
      projectsProvider.select(
        (projects) => projects.value?.any((each) => each.id == known) ?? false,
      ),
    );
    if (known == null || !listed) return null;
    final project = ref
        .read(projectsProvider)
        .value!
        .firstWhere((each) => each.id == known);
    _rolesRead = _readRoles(project);
    return NewChat(
      key: (#reviewer, page.value),
      seed: ref.read(seedProvider)(),
      project: project,
      folder: project.folder,
      at: ref.read(clockProvider).now(),
      role: reviewerRole,
      roleChosen: true,
    );
  }

  /// Start reviewer: a new chat named after the PR, in its project, on
  /// the card's picks, [ask] its first message as the server makes it, the
  /// review going to it (S567). Pressed while the roles are read, it starts
  /// once they are, on what the reviewer's role names. The chat it
  /// started.
  Future<ChatId?> start(String ask) async {
    if (state == null) return null;
    // On the role's agent, model and effort, once its roles are read.
    await _rolesRead;
    if (!ref.mounted) return null;
    final draft = state;
    if (draft == null) return null;
    final kind = await launchAgentOf(ref, draft.kind);
    return ref
        .read(backendProvider)
        .startReviewer(
          page,
          kind: kind,
          ask: ask,
          seed: draft.seed,
          role: draft.role,
          // What you picked alone: the server takes the rest from the
          // role's file, else the agent's own, as a new chat's start does.
          model: draft.pickedModel,
          effort: draft.pickedEffort,
        );
  }

  /// Gives it the roles it can take in its project, as the server has
  /// them, the reviewer's bringing its agent, model and effort; without
  /// them its Role offers what a new chat's does then (A345).
  Future<void> _readRoles(Project project) async {
    final List<Role> roles;
    try {
      roles = await ref.read(backendProvider).roles(project: project.id);
    } catch (_) {
      final draft = state;
      if (ref.mounted && draft != null) {
        state = draft.copyWith(rolesUnread: true);
      }
      return;
    }
    if (!ref.mounted) return;
    if (state case final draft?) {
      state = draft.withRoles(roles, ref.read(agentsProvider).value);
    }
  }
}

/// What Ask an agent's box holds for review [key].$1, of PR [key].$2: what
/// you wrote there, else the ask kept with the review ([ReviewState.ask]),
/// once its reading comes, else what it starts from ([reviewAskOf]).
final reviewAskProvider = NotifierProvider.autoDispose
    .family<ReviewAsk, String, (PageId, int?)>(ReviewAsk.new);

class ReviewAsk extends Notifier<String> {
  ReviewAsk(this.key);

  final (PageId, int?) key;

  /// What you wrote in the box; null until you write.
  String? _written;

  @override
  String build() =>
      _written ??
      ref.watch(
        reviewShownProvider(key.$1).select((review) => review.value?.state.ask),
      ) ??
      reviewAskOf(key.$2);

  /// You wrote [text] in the box.
  void write(String text) {
    _written = text;
    state = text;
  }
}

/// Where Ask an agent's box keeps what you write ([MessageBox.words]):
/// [reviewAskProvider]'s.
@immutable
class ReviewAskWords implements BoxWords {
  const ReviewAskWords(this.key);

  final (PageId, int?) key;

  @override
  String read(WidgetRef ref) => ref.read(reviewAskProvider(key));

  @override
  void write(WidgetRef ref, String text) =>
      ref.read(reviewAskProvider(key).notifier).write(text);

  @override
  ProviderListenable<String> get kept => reviewAskProvider(key);

  @override
  bool operator ==(Object other) => other is ReviewAskWords && other.key == key;

  @override
  int get hashCode => key.hashCode;
}

/// What Ask an agent's box for review [page] is known by, as a message box's
/// place is ([MessageBox.draft]), which says why an ask didn't go
/// ([SaysWhyNotSent]).
Object askDraftOf(PageId page) => (#reviewAsk, page);

/// Ask an agent's sheet for review [page], of PR [number], under the button
/// that opened it, on its row in the lane or in its head (github.md, *Ask
/// an agent opens the sheet a note's Send to an agent opens*): Send to an
/// agent's sheet ([SendNoteSheet]), its box above its rows, the ask, which
/// starts from [reviewAskOf] and stays with the review ([ReviewState.ask]),
/// [notesGoLine] under it while your notes go with it; then New reviewer,
/// then the project's chats ([ChatsToSendTo]).
///
/// New reviewer opens its picker in place, a new chat's card under its
/// name with no border of its own ([NewChatCard], [ReviewerDraft]), its ⌃
/// folding it back; the project's chats step aside while it's open (n37).
/// Escape folds it first, then closes the sheet; Enter in the box starts
/// the reviewer while it's open, as Start reviewer does.
///
/// A click on a chat gives it the review, and Start reviewer starts a new
/// chat on the card's picks: either way the sheet closes and you stay
/// where you were, the toast naming where it went, with Undo
/// ([NoteToast.reviewSent]). A review a chat holds offers that chat alone,
/// with no New reviewer, as the server gives it no other (S567's
/// `openPull`).
///
/// Until the review's reading comes, which tells the ask it keeps, the
/// sheet says it opens the review, and once that failed, why
/// ([_AskOpening]): no ask stands in its box, nor goes, before the one
/// you kept is known.
class AskAgentSheet extends ConsumerWidget {
  const AskAgentSheet({
    super.key,
    required this.page,
    required this.number,
    required this.close,
  });

  final PageId page;
  final int? number;
  final VoidCallback close;

  /// Its head, and the label of what opens it.
  static const title = 'Ask an agent';

  /// How wide it is over the window, as Send to an agent's.
  static const width = SendNoteSheet.width;

  @override
  Widget build(BuildContext context, WidgetRef ref) =>
      switch (ref.watch(reviewShownProvider(page))) {
        AsyncValue(hasValue: true) => _AskSheetBody(
          page: page,
          number: number,
          close: close,
        ),
        final reading => _AskOpening(
          number: number,
          reading: reading,
          again: () => ref.invalidate(reviewProvider(page)),
        ),
      };
}

/// Ask an agent's sheet once its review's reading came ([AskAgentSheet]).
class _AskSheetBody extends HookConsumerWidget {
  const _AskSheetBody({
    required this.page,
    required this.number,
    required this.close,
  });

  final PageId page;
  final int? number;
  final VoidCallback close;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final palette = Palette.of(context);
    final askKey = (page, number);
    final draftKey = askDraftOf(page);
    final reviewerOpen = useState(false);
    // A give or a start on its way: the sheet takes no other until the
    // server answers it, as the server would take a second.
    final asking = useState(false);
    final focus = useFocusNode();
    // Your notes that go with it: those no agent was given.
    final notes = ref.watch(pageNotesToSendProvider(page));
    // What you wrote there stays with the review as the sheet goes, unless
    // it's what the review already keeps.
    final written = useRef(ref.read(reviewAskProvider(askKey)));
    ref.listen(reviewAskProvider(askKey), (_, now) => written.value = now);
    final keptNow = useRef<String?>(null);
    keptNow.value = ref.watch(
      reviewShownProvider(page).select((review) => review.value?.state.ask),
    );
    final backend = ref.read(backendProvider);
    useEffect(
      () => () {
        final ask = written.value;
        if (ask != (keptNow.value ?? reviewAskOf(number))) {
          unawaited(backend.setReviewAsk(page, ask).catchError((_) {}));
        }
      },
      const [],
    );
    final row = ref.watch(agentPageProvider(page));
    final draft = ref.watch(reviewerDraftProvider(page));
    final inset = SendNoteSheet.insetIn(context);
    final sheet = Popover.inSheet(context);

    // Gives the review as [send] does, the one ask on its way: once the
    // server takes it, the sheet closes and the toast names where it went,
    // with Undo ([NoteToast.reviewSent]), read from the window's stores as
    // you click, so that the sheet gone meanwhile, as the review's head
    // gives way to Send notes once the server tells it given, takes
    // nothing from it. One the server refuses says why under the box, the
    // sheet open; one that goes elsewhere is reported too.
    Future<void> ask(Future<String?> Function(String ask) send) async {
      if (asking.value) return;
      asking.value = true;
      final toasts = ref.read(noteToastProvider.notifier);
      final notSent = ref.read(composerNotSentProvider.notifier);
      final project = row?.project;
      final words = ref.read(reviewAskProvider(askKey));
      notSent.sent(draftKey);
      final String? to;
      try {
        to = await send(words);
      } catch (error, stack) {
        if (context.mounted) asking.value = false;
        notSent.say(draftKey, switch (error) {
          Refused(:final reason) => reason,
          _ => "the server didn't take it",
        });
        if (error is! Refused) {
          FlutterError.reportError(
            FlutterErrorDetails(
              exception: error,
              stack: stack,
              library: 'ruddr',
              context: ErrorDescription('while asking an agent'),
            ),
          );
        }
        return;
      }
      if (context.mounted) {
        asking.value = false;
        if (to != null) close();
      }
      if (to == null || project == null) return;
      toasts.reviewSent(project, page, sentTo: to, line: words);
    }

    void giveTo(Chat chat) => unawaited(
      ask((words) async {
        await backend.giveReview(page, chat.id, words);
        return chat.name;
      }),
    );

    void start() => unawaited(
      ask((words) async {
        final started = await ref
            .read(reviewerDraftProvider(page).notifier)
            .start(words);
        return started == null ? null : row?.title ?? reviewAskOf(number);
      }),
    );

    final reviewerHead = MentionRow(
      key: const ValueKey(#newReviewer),
      corner: SheetPanel.rowCorner(context, padding: SendNoteSheet.padding),
      found: (
        row: Mentionable(
          chat: (draft ?? _placeholder).chat,
          mention: Mention(NewChat.id, 'New reviewer'),
          about: '',
          // The agent it starts on, folded; ⌃ open, which folds it.
          stands: reviewerOpen.value
              ? ''
              : ref.watch(agentProvider(draft?.kind ?? AgentKind.claude)).name,
          team: false,
        ),
        inName: TextRange.empty,
        inAbout: TextRange.empty,
      ),
      face: const _NewFace(),
      // ⌃ while its card is open; folded, ⌄ on the phone, whose sheet rests
      // on no row and says so that it opens in place (design page 116).
      trailing: reviewerOpen.value
          ? Transform.rotate(
              angle: 3.14159265358979,
              child: Glyph(Glyphs.chevronDown, size: 14, color: palette.ink3),
            )
          : sheet
          ? Glyph(Glyphs.chevronDown, size: 14, color: palette.ink3)
          : null,
      selected: !reviewerOpen.value && !sheet,
      onRest: () {},
      onTap: () => reviewerOpen.value = !reviewerOpen.value,
    );
    // Escape folds New reviewer's card first, as the last in the order to
    // take it, then closes the sheet, wherever the focus is.
    useEffect(() {
      if (!reviewerOpen.value) return null;
      return EscapeOrder.join(() {
        reviewerOpen.value = false;
        return true;
      });
    }, [reviewerOpen.value]);
    return SheetPanel(
      width: AskAgentSheet.width,
      padding: SendNoteSheet.padding,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        spacing: 8,
        children: [
          Padding(
            padding: inset,
            child: const SheetHead(
              glyph: Glyphs.agent,
              title: AskAgentSheet.title,
            ),
          ),
          // The one message box (A70), the ask its words, with no Send of
          // its own: a chat or Start reviewer takes it, and Enter while
          // New reviewer's card is open, as Start reviewer does. Under its
          // words while your notes go with it, [notesGoLine], muted, as the
          // server writes it after them; and under the box, why the last
          // ask didn't go.
          Padding(
            padding: inset,
            child: SaysWhyNotSent(
              draft: draftKey,
              box: (notSent) => Semantics(
                label: AskAgentSheet.title,
                child: MessageBox(
                  draft: draftKey,
                  words: ReviewAskWords(askKey),
                  hint: '',
                  look: BoxLook.quickNote.upTo(6),
                  takesImages: false,
                  clip: false,
                  chips: false,
                  send: BoxSend.none,
                  enterSends: reviewerOpen.value,
                  onEnter: reviewerOpen.value && !asking.value ? start : null,
                  onNotSent: notSent,
                  ground: palette.page,
                  focus: focus,
                  // Not in the phone's sheet, whose keyboard would cover
                  // the chats under it (design page 116).
                  autofocus: !sheet,
                  footAtRest: true,
                  foot: notes > 0
                      ? (_) => Padding(
                          padding: const EdgeInsets.only(top: 4),
                          child: Text(
                            notesGoLine,
                            style: TextStyle(
                              fontSize: FontSizes.s,
                              height: 1.45,
                              color: palette.ink3,
                            ),
                          ),
                        )
                      : null,
                ),
              ),
            ),
          ),
          // A review a chat holds goes to that chat alone (S567).
          if (row?.chat == null) reviewerHead,
          // Under its row, what scrolls when the sheet has less room than
          // it takes, as on the phone over the keyboard (A472).
          Flexible(
            child: GlideScrollView(
              bars: BarsAt.head,
              controller: Popover.scrollOf(context),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                spacing: 8,
                children: [
                  Fold(
                    child: reviewerOpen.value && row?.chat == null
                        ? NewChatCard(
                            draftOf: reviewerDraftProvider(page),
                            picksOf: reviewerDraftProvider(page).notifier,
                            teams: false,
                            whenCounts: false,
                            outlined: false,
                            action: Button(
                              label: 'Start reviewer',
                              small: true,
                              look: ButtonLook.primary,
                              onPressed: asking.value ? null : start,
                            ),
                          )
                        : null,
                  ),
                  // The project's chats, under their line, step aside while
                  // New reviewer's card is open, whose foot's own line is
                  // its last (n35), and come back as it folds (n37).
                  Fold(
                    child: reviewerOpen.value || row == null
                        ? null
                        : Column(
                            mainAxisSize: MainAxisSize.min,
                            crossAxisAlignment: CrossAxisAlignment.stretch,
                            spacing: 8,
                            children: [
                              Divider(
                                height: 1,
                                thickness: 1,
                                color: palette.line,
                              ),
                              ChatsToSendTo(
                                project: row.project,
                                only: row.chat,
                                onChat: giveTo,
                              ),
                            ],
                          ),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// The review a PR's row opens, as Ask an agent on the row reads it before
/// its sheet opens: project [key].$1's of PR [key].$2, the one it has or
/// one no chat holds ([Backend.openPull]; S567).
final pullReviewProvider = FutureProvider.autoDispose
    .family<AgentPage, (ProjectId, int)>(
      (ref, key) => ref.read(backendProvider).openPull(key.$1, key.$2),
      retry: (_, _) => null,
    );

/// Ask an agent, on a PR's row in its lane or in its review's head where
/// Send notes stands while no agent holds it (github.md, *The row's hover
/// holds Ask an agent*): opens its sheet under it ([AskAgentSheet]), its
/// end on the button's, on review [page] once it's known, else on the one
/// its row opens, read as it opens ([pullReviewProvider]), its head over
/// what it reads meanwhile, or why it couldn't. [onOpen] is told as the
/// sheet opens and closes.
class AskAgentButton extends ConsumerWidget {
  const AskAgentButton({
    super.key,
    this.page,
    required this.project,
    required this.number,
    this.onOpen,
    this.openOn,
    this.button,
  });

  /// What opens its sheet, given what toggles it: a ghost [Button] unless
  /// given, as the review's bar gives its own, which folds to its icon as
  /// Send notes does.
  final Widget Function(VoidCallback toggle)? button;

  /// The ask that opens its sheet as it's built, as the review's bar's ⋯
  /// asks once the button folded there, and a row's menu on the phone
  /// (A472; [Popover.openOn]).
  final Object? openOn;

  final PageId? page;
  final ProjectId project;
  final int? number;
  final ValueChanged<bool>? onOpen;

  @override
  Widget build(BuildContext context, WidgetRef ref) => Popover(
    // Under its button, at the end of the row or the head it stands at.
    toEnd: true,
    onOpen: onOpen,
    openOn: openOn,
    anchor: (context, toggle) =>
        button?.call(toggle) ??
        Button(
          label: AskAgentSheet.title,
          glyph: Glyphs.agent,
          small: true,
          look: ButtonLook.ghost,
          onPressed: toggle,
        ),
    panel: (context, close) => switch ((page, number)) {
      (final page?, _) => AskAgentSheet(
        page: page,
        number: number,
        close: close,
      ),
      (null, final number?) => Consumer(
        builder: (context, ref, _) =>
            switch (ref.watch(pullReviewProvider((project, number)))) {
              AsyncData(:final value) => AskAgentSheet(
                page: value.id,
                number: number,
                close: close,
              ),
              final reading => _AskOpening(
                number: number,
                reading: reading,
                again: () =>
                    ref.invalidate(pullReviewProvider((project, number))),
              ),
            },
      ),
      (null, null) => const SizedBox.shrink(),
    },
  );
}

/// Ask an agent's sheet while its review opens: under its head, what it
/// reads, PR [number]'s review, and once [reading] failed, why, the line
/// reading it again by [again] (loading.md).
class _AskOpening extends StatelessWidget {
  const _AskOpening({
    required this.number,
    required this.reading,
    required this.again,
  });

  final int? number;
  final AsyncValue<Object?> reading;
  final VoidCallback again;

  @override
  Widget build(BuildContext context) {
    final review = number == null ? 'the review' : "#$number's review";
    return SheetPanel(
      width: AskAgentSheet.width,
      padding: SendNoteSheet.padding,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        spacing: 8,
        children: [
          Padding(
            padding: SendNoteSheet.insetIn(context),
            child: const SheetHead(
              glyph: Glyphs.agent,
              title: AskAgentSheet.title,
            ),
          ),
          Padding(
            padding: SendNoteSheet.insetIn(context).copyWith(bottom: 8),
            child: switch (reading) {
              AsyncValue(:final error?, isLoading: false) =>
                OnItsWayLine.failed(
                  ViewFailed.of("Couldn't open $review", error, again: again),
                ),
              _ => OnItsWayLine(what: 'Opening $review'),
            },
          ),
        ],
      ),
    );
  }
}

/// New reviewer's face (page 98's `.av.nr`): + in a ring of the line, in
/// an avatar's place.
class _NewFace extends StatelessWidget {
  const _NewFace();

  @override
  Widget build(BuildContext context) {
    final palette = Palette.of(context);
    return Container(
      width: MentionRow.faceSize,
      height: MentionRow.faceSize,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        color: palette.page,
        border: Border.all(color: palette.line2),
      ),
      alignment: Alignment.center,
      child: Glyph(Glyphs.plus, size: 11, color: palette.ink2),
    );
  }
}

/// The draft New reviewer's row names while its own is on its way: a new
/// chat in the review's project, which its row never starts.
final _placeholder = NewChat(
  key: #reviewer,
  seed: '',
  folder: '',
  at: DateTime(0),
);
