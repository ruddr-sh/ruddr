import 'dart:async';
import 'dart:convert';
import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter_hooks/flutter_hooks.dart';
import 'package:hooks_riverpod/hooks_riverpod.dart';
import 'package:flutter_riverpod/misc.dart'
    show KeepAliveLink, ProviderListenable;
import 'package:ruddr_client/asks.dart' as asks;
import 'package:ruddr_client/message_words.dart' show startedNameOf;

import '../backend/backend.dart';
import '../model/agents.dart' show agentOn;
import '../model/box_draft.dart';
import '../model/chat.dart';
import '../model/page.dart';
import '../model/project.dart';
import '../model/quoted_words.dart' show QuotedWords;
import '../model/role.dart';
import '../model/shortcuts.dart' show MessageChip, trimmedWithChips;
import '../theme/palette.dart';
import '../theme/text_size.dart';
import '../theme/tokens.dart';
import '../widgets/buttons.dart';
import '../widgets/escape_order.dart';
import '../widgets/fold.dart';
import '../widgets/glyph.dart';
import '../widgets/popover.dart';
import '../widgets/reported.dart';
import '../widgets/tip.dart';
import '../widgets/zoom.dart' show inShortWindow;
import '../widgets/wheel_glide.dart';
import 'agent_card.dart';
import 'chat_avatar.dart' show ChatAvatar;
import 'box_first.dart';
import 'box_lists.dart';
import 'composer.dart';
import 'composer_images.dart' show composerImagesProvider;
import 'draft_sync.dart' show BoxSends, draftPause, draftSyncProvider;
import 'image_marks.dart' show MarkedImage, sentForm;
import 'issue_glance.dart' show issueBoxSideProvider;
import 'mentions.dart';
import 'menu_toast.dart' show menuToastProvider;
import 'new_chat.dart';
import 'notes_state.dart';
import 'on_its_way.dart' show OnItsWayLine, ViewFailed;
import 'page_acts.dart' show pageActionsProvider;
import 'page_pane.dart' show boxPreviewsProvider;
import 'pages_state.dart';
import '../model/review.dart' show notesGoLine;
import 'kept_boxes.dart';
import 'review_state.dart';
import 'send_note.dart';
import 'sent_once.dart' show PostsOnce, postsOnceProvider, sendOnce;
import 'time.dart';

// Ask an agent (github.md, *Pull requests, Collaborators*; design page 98
// v8; A392): a PR's review, yours alone until an agent joins, given to one
// of the project's chats or to a new one, from its row in the lane or from
// its head, and you stay where you were.

/// What Ask an agent's box starts from for the review of PR [number]
/// (github.md, *The box holds the ask*).
String reviewAskOf(int? number) => asks.reviewAsk(number);

/// What an ask is about when it isn't the PR's change whole, as one of its
/// checks (A488): [id], which names it, and the [words] its box starts from.
/// What you write in its box is its own: the ask the review keeps
/// ([ReviewState.ask]) stays as it was.
@immutable
class AskAbout {
  const AskAbout({required this.id, required this.words, this.check});

  final Object id;
  final String words;

  /// The check it's about, by its row's id: the server names the place its log is
  /// kept at after the ask (S970). Null for what is none.
  final String? check;

  /// By what it's about alone, so that a box open on it stays as it is while
  /// what it would start from moves, as a check that ends does.
  @override
  bool operator ==(Object other) => other is AskAbout && other.id == id;

  @override
  int get hashCode => id.hashCode;
}

/// Which of Ask an agent's boxes one is: review [page]'s, of PR [number],
/// for its change whole, or [about] a part of it.
typedef AskKey = ({PageId page, int? number, AskAbout? about});

/// A new chat's draft in an ask's sheet (A392; A400): in the project the
/// ask is of, once that's known ([projectOf]), and its folder, and begun as
/// New chat begins (github.md, *It starts with No role*; A806), its card
/// picking its role, its agent, its model and its effort as a new chat's does
/// ([NewChatPicks]). It goes with the sheet. Its [start] starts the chat the
/// ask goes to ([launched]).
abstract class AskDraft extends Notifier<NewChat?> with NewChatPicks {
  /// What its new chat's draft is known by.
  Object get draftKey;

  /// The project it starts in, watched, once known; null until.
  ProjectId? projectOf();

  /// Starts its chat on [kind], from [draft]'s picks, [ask] the message it
  /// makes its first, as the server makes it.
  ///
  /// Under [sendId], the app's id for it, it starts once (S591): a try
  /// again under it answers as the first did and starts nothing. It goes
  /// from its box by [sends], which empties it.
  Future<void> launched(
    AgentKind kind,
    String ask,
    NewChat draft, {
    required BoxSends sends,
    required String sendId,
  });

  /// The picks among [chips] that the agent it starts, on [kind] from
  /// [draft]'s picks, takes ([GivenPicks.takenBy]).
  FutureOr<List<MessageChip>> _taken(
    List<MessageChip> chips,
    AgentKind kind,
    NewChat draft,
  ) => ref
      .read(givenPicksProvider)
      .takenBy(
        NewChatListsFor(
          kind,
          draft.folder,
          role: draft.role,
          project: draft.project?.id,
        ),
        chips,
      );

  /// What you picked in [words], an ask's, as its box keeps them.
  List<MessageChip> _pickedIn(String words) =>
      ref.read(mentionMarksProvider).chipsIn(words);

  /// The roles' reading its picks wait for ([start]), as a new chat's
  /// launch waits for its own.
  Future<void> _rolesRead = Future.value();

  @override
  NewChat? build() {
    // Once its project is known and listed, whichever comes last: a row's
    // sheet can open on a review before the list of pages holds it.
    final known = projectOf();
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
    unawaited(ref.read(agentLooksProvider)());
    return NewChat(
      key: draftKey,
      seed: ref.read(seedProvider)(),
      project: project,
      folder: project.folder,
      at: ref.read(clockProvider).now(),
    );
  }

  /// Its Start, in the sheet whose box is known by [box]: a new chat in its
  /// project, on the card's picks, [ask] its first message as the server
  /// makes it. Pressed while the roles are read, it starts once they are,
  /// on what a role you picked names, and once the server has [first]. Whether it
  /// started one. Its answer lost, the same ask on the same picks starts none
  /// again ([PostsOnce.press]; S591).
  Future<bool> start(
    String ask, {
    required KeptBox box,
    Future<void>? first,
  }) async {
    if (state == null) return false;
    final posts = ref.read(postsOnceProvider);
    // On its role's agent, model and effort, once its roles are read.
    await _rolesRead;
    if (!ref.mounted) return false;
    final draft = state;
    if (draft == null) return false;
    final kind = await launchAgentOf(ref, draft.kind);
    final stands = draft.on(ref.read(agentsProvider).value);
    await posts.press(
      box,
      what: jsonEncode({
        'starts': kind.name,
        'role': ?stands.role,
        'model': ?stands.pickedModel,
        'effort': ?stands.pickedEffort,
      }),
      words: ask,
      first: first,
      go: (sends, sendId) =>
          launched(kind, ask, stands, sends: sends, sendId: sendId),
    );
    return true;
  }

  /// Gives it the roles it can take in its project, as the server has
  /// them, one you picked bringing its agent, model and effort; without them its
  /// Role offers what a new chat's does then (A345).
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

/// New chat's draft in Ask an agent's sheet for a review (A392), in the
/// review's project ([AskDraft]).
final reviewChatDraftProvider = NotifierProvider.autoDispose
    .family<ReviewChatDraft, NewChat?, AskKey>(ReviewChatDraft.new);

class ReviewChatDraft extends AskDraft {
  ReviewChatDraft(this.key);

  final AskKey key;

  @override
  Object get draftKey => (#reviewChat, key.page.value);

  @override
  ProjectId? projectOf() =>
      ref.watch(agentPageProvider(key.page).select((row) => row?.project));

  /// Its Start: a new chat named after the PR, the review going to it
  /// (S567). One about a check leaves the review the ask it had (A488).
  @override
  Future<void> launched(
    AgentKind kind,
    String ask,
    NewChat draft, {
    required BoxSends sends,
    required String sendId,
  }) {
    final backend = ref.read(backendProvider);
    final effort = draft.effortNamed(listsNow(ref, kind));
    final picks = _taken(_pickedIn(ask), kind, draft);
    // Your notes go with it, as you've just edited them.
    final edits = ref.read(pageActionsProvider).keepEdits(key.page);
    return sends((box) async {
      if (edits != null) await edits;
      await backend.startReviewer(
        key.page,
        kind: kind,
        ask: ask,
        chips: await picks,
        seed: draft.seed,
        role: draft.role,
        // As a new chat's start names them ([NewChat.effortNamed]).
        model: draft.pickedModel,
        effort: effort,
        keepAsk: key.about == null,
        check: key.about?.check,
        sendId: sendId,
        box: box,
      );
    });
  }
}

/// What Ask an agent's box holds for a review: what you wrote there, else the
/// ask kept with the review ([ReviewState.ask]), once its reading comes, else
/// what it starts from ([reviewAskOf]). One [AskKey.about] a check holds what
/// you wrote there until it goes, else the check's own words. What you wrote
/// is its box's ([askDraftOf]), kept as every box's is (A533).
final reviewAskProvider = NotifierProvider.autoDispose
    .family<ReviewAsk, String, AskKey>(ReviewAsk.new);

class ReviewAsk extends Notifier<String> {
  ReviewAsk(this.key);

  final AskKey key;

  KeptBox get _box => askDraftOf(key.page, key.about);

  @override
  String build() =>
      ref.watch(composerDraftsProvider.select((all) => all[_box])) ??
      _from(ref.watch(_kept));

  /// The ask the review keeps, if any.
  ProviderListenable<String?> get _kept =>
      reviewShownProvider(key.page).select((review) => review.value?.state.ask);

  /// What its box starts from, the review keeping [kept].
  String _from(String? kept) =>
      key.about?.words ?? kept ?? reviewAskOf(key.number);

  /// You wrote [text] in the box.
  void write(String text) => ref
      .read(composerDraftsProvider.notifier)
      .write(_box, text, from: _from(ref.read(_kept)));
}

/// Where Ask an agent's box keeps what you write ([MessageBox.words]):
/// [reviewAskProvider]'s.
@immutable
class ReviewAskWords implements BoxWords {
  const ReviewAskWords(this.key);

  final AskKey key;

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

/// What stands in the place of the line after your notes once you emptied it,
/// and where the server refuses the one you left (A675).
const notesLineHint = 'What to do with your notes';

/// The line that goes after your notes on page [PageId], a review's or an
/// issue's, as they go with an ask (A675; github.md, *The box holds the ask*):
/// what you left there, empty where none goes, else the server's own
/// ([notesGoLine]). Null while the page isn't known, and on a server that
/// takes none of yours. The page keeps it, for every device: what you write
/// goes to it once you pause, its sheet closed by then or not, and again until
/// the server answers.
final notesLineProvider = NotifierProvider.autoDispose
    .family<NotesLine, String?, PageId>(NotesLine.new);

class NotesLine extends Notifier<String?> {
  NotesLine(this.page);

  final PageId page;

  /// The line as the page's row has it.
  ProviderListenable<String?> get _kept =>
      agentPageProvider(page).select((row) => row?.notesLine);

  /// What you wrote that the server hasn't answered it has: it stands here
  /// whatever the row says meanwhile. Null for none.
  String? _wrote;

  /// Whether the row told what you wrote: what it tells after is newer.
  bool _told = false;

  /// The last call that keeps it, which the next one waits for, so that what
  /// you wrote last is what stands.
  Future<void>? _last;

  /// The pause in what you write, and what holds this until the page has it.
  Timer? _pause;
  KeepAliveLink? _held;

  @override
  String? build() {
    ref.onDispose(() => _pause?.cancel());
    ref.listen(_kept, (_, line) {
      if (_wrote == null) {
        state = line;
      } else if (line == _wrote) {
        _told = true;
      }
    });
    return ref.read(_kept);
  }

  /// You wrote [text] there.
  void write(String text) {
    if (text == state) return;
    state = _wrote = text;
    _held ??= ref.keepAlive();
    _pause?.cancel();
    _pause = Timer(draftPause, () => unawaited(_goes()));
  }

  /// Has the page keep what you wrote, for what goes with it to go after: null
  /// for nothing it doesn't have. It fails where the server refuses it, or
  /// doesn't answer, what you wrote still here.
  Future<void>? goesFirst() => _wrote == null ? null : (_keeps()..ignore());

  /// What you wrote goes until the server answers ([sendOnce]). One it refuses
  /// stays in its field, the toast saying why.
  Future<void> _goes() async {
    try {
      await sendOnce(ref.read(backendProvider).reach, _keeps);
    } on Refused catch (error) {
      if (!ref.mounted) return;
      ref
          .read(menuToastProvider.notifier)
          .show(notesLineHint, line: error.reason);
      _letsGo();
    }
  }

  /// Gives the server what you wrote, as it stands once the call before this
  /// one ended, so that none that goes again takes an older line back.
  Future<void> _keeps() {
    final before = _last;
    return _last = () async {
      await before?.then((_) {}, onError: (_) {});
      final line = _wrote;
      if (line == null || !ref.mounted) return;
      _told = ref.read(_kept) == line;
      await ref.read(backendProvider).setNotesLine(page, line);
      if (!ref.mounted || _wrote != line) return;
      _wrote = null;
      _pause?.cancel();
      // Changed on another device since, it's that one's.
      if (_told) state = ref.read(_kept);
      _letsGo();
    }();
  }

  void _letsGo() {
    _held?.close();
    _held = null;
  }
}

/// Where the line after your notes on [page] keeps what you write
/// ([MessageBox.words]): [notesLineProvider]'s.
@immutable
class NotesLineWords implements BoxWords {
  const NotesLineWords(this.page);

  final PageId page;

  @override
  String read(WidgetRef ref) => ref.read(notesLineProvider(page)) ?? '';

  @override
  void write(WidgetRef ref, String text) =>
      ref.read(notesLineProvider(page).notifier).write(text);

  @override
  ProviderListenable<String> get kept =>
      notesLineProvider(page).select((line) => line ?? '');

  @override
  bool operator ==(Object other) =>
      other is NotesLineWords && other.page == page;

  @override
  int get hashCode => page.hashCode;
}

/// What Ask an agent's box for review [page] is known by, as a message box's
/// place is ([MessageBox.draft]), which says why an ask didn't go; one
/// [about] a check is known apart.
KeptBox askDraftOf(PageId page, [AskAbout? about]) => PlaceBox(
  DraftPlace.page(page, switch (about) {
    final about? => 'ask:${about.id}',
    null => 'ask',
  }),
);

/// An ask's sheet, under the button that opened it (github.md, *Ask an
/// agent opens the sheet a note's Send to an agent opens*; *Start opens
/// the PRs' own sheet*): Send to an agent's sheet ([SendNoteSheet]), its
/// head, [title] by [glyph], its box above its rows, the ask its words
/// ([words]), the line after your notes under them while some go
/// ([notesOn]); then its New chat, then the project's chats
/// ([ChatsToSendTo]). Ask an agent's for a PR's review (A392) and Start's for
/// an issue (A400) are this one.
///
/// Its New chat has no role until you pick one, which its row and its Start
/// then name, "New reviewer" and "Start reviewer" (A806).
///
/// Its New chat opens its picker in place, a new chat's card under its name
/// with no border of its own ([NewChatCard], [draftOf]), its ⌃ folding it
/// back; the project's chats step aside while it's open (n37). Escape folds
/// it first, then closes the sheet; Enter in the box starts the chat while
/// it's open, as its Start does.
///
/// A click on a chat gives it the ask ([give]), and its Start starts a new
/// chat on the card's picks ([AskDraft.start]): either way, the one
/// ask on its way, the sheet closes and you stay where you were, [sent]
/// naming where it went, as its toast does. One the server refuses says why
/// under the box, the sheet open; one that goes elsewhere is reported too.
/// With [only], it offers that chat alone, with no New chat.
///
/// From a row near the window's foot, with less room under its button than
/// it takes with its card open, it stands over the button, where there's
/// more ([Popover.needs], [needs]).
class AskSheet extends HookConsumerWidget {
  const AskSheet({
    super.key,
    required this.title,
    required this.glyph,
    required this.draftKey,
    required this.words,
    required this.notesOn,
    required this.draftOf,
    required this.project,
    this.only,
    required this.started,
    required this.give,
    required this.sent,
    required this.close,
  });

  final String title;
  final GlyphData glyph;

  /// What its box is known by, which says why an ask didn't go.
  final KeptBox draftKey;

  /// Where its box keeps its words.
  final BoxWords words;

  /// The page whose notes of yours go with the ask; null while none do. The
  /// line that goes after them is a field of its own under the ask
  /// ([notesLineProvider]; A675), or stands there, muted, where the server
  /// takes none of yours.
  final PageId? notesOn;

  /// Its New chat's draft.
  final NotifierProvider<AskDraft, NewChat?> draftOf;

  /// The project whose chats it lists; null until it's known.
  final ProjectId? project;

  /// The one chat it offers, with no New chat, as a review a chat holds
  /// goes to that chat alone (S567); any of [project]'s when null.
  final ChatId? only;

  /// The name its New chat goes by once started, as its toast says it.
  final String started;

  /// Gives the ask, [words], to [chat], under its [sendId], the same for a
  /// try again of the same words to that chat once its answer was lost
  /// ([PostsOnce.press]; S591), from its box by [sends], which empties it.
  final Future<void> Function(
    Chat chat,
    String words, {
    required BoxSends sends,
    required String sendId,
  })
  give;

  /// Tells where the ask went, the chat named [to], with [words].
  final void Function(String to, String words) sent;

  final VoidCallback close;

  /// What its box says once you emptied it of the ask it began with.
  static const emptyHint = 'What should it do?';

  /// How wide it is over the window, as Send to an agent's.
  static const width = SendNoteSheet.width;

  /// As tall as it stands with its New chat's card open, by which it takes
  /// its side of the button ([Popover.needs]).
  static const needs = 410.0;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final palette = Palette.of(context);
    final newOpen = useState(false);
    // An ask on its way: the sheet takes no other until the server answers
    // it, as the server would take a second.
    final asking = useState(false);
    final focus = useFocusNode();
    final lineFocus = useFocusNode();
    final notesOn = this.notesOn;
    final line = notesOn == null ? null : ref.watch(notesLineProvider(notesOn));
    final draft = ref.watch(draftOf);
    // What its New chat's row and its Start call it: by the role that stands
    // picked, or a chat with none.
    final called = draft?.role ?? 'chat';
    final agents = ref.watch(agentsProvider).value;
    // For the agent that gets the ask: its New chat's while its card is
    // open, as a new chat's box lists them, else the one chat's it offers;
    // `$` waits for one of the chats under the box where any can take it.
    final lists = switch ((newOpen.value, draft)) {
      (true, final draft?) => BoxLists(
        agent: switch (agentOn(draft.kind, agents)) {
          final kind? => NewChatListsFor(
            kind,
            draft.folder,
            role: draft.role,
            project: draft.project?.id,
          ),
          null => null,
        },
        files: switch (draft.project?.id) {
          final project? => (
            project: project,
            chat: null,
            folder: draft.folder,
          ),
          null => null,
        },
      ),
      _ => listsForChat(ref, only, project: project, answersBelow: true),
    };
    final inset = SendNoteSheet.insetIn(context);
    final sheet = Popover.inSheet(context);
    // You write in it as it opens, wherever the keys were, as in the note
    // whose answer it asks for, which has them back once it closes; an
    // autofocus takes them from no field. Not in the phone's sheet, whose
    // keyboard would cover the chats under it (design page 116).
    useEffect(() {
      if (sheet) return null;
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (context.mounted) focus.requestFocus();
      });
      return null;
    }, const []);

    // Gives the ask as [send] does, the one ask on its way: once the server
    // takes it, the sheet closes and [sent] names where it went, read from
    // the window's stores as you click, so that the sheet gone meanwhile,
    // as a review's head gives way to Send notes once the server tells it
    // given, takes nothing from it.
    Future<void> ask(Future<String?> Function(String ask) send) async {
      if (asking.value) return;
      asking.value = true;
      final notSent = ref.read(composerNotSentProvider.notifier);
      final said = words.read(ref);
      notSent.sent(draftKey);
      final String? to;
      try {
        to = await send(said);
      } catch (error, stack) {
        if (context.mounted) asking.value = false;
        notSent.say(draftKey, whyNotSent(error));
        if (error is! Refused) {
          reportError(error, stack, 'while asking an agent');
        }
        return;
      }
      if (context.mounted) {
        asking.value = false;
        if (to != null) close();
      }
      if (to != null) sent(to, said);
    }

    final posts = ref.read(postsOnceProvider);

    // The line after your notes, as you've just changed it: the page has it
    // before they go with the ask.
    Future<void>? lineFirst() => notesOn == null
        ? null
        : ref.read(notesLineProvider(notesOn).notifier).goesFirst();

    void giveTo(Chat chat) => unawaited(
      ask((words) async {
        await posts.press(
          draftKey,
          what: jsonEncode({'to': chat.id.value}),
          words: words,
          first: lineFirst(),
          go: (sends, sendId) =>
              give(chat, words, sends: sends, sendId: sendId),
        );
        return chat.name;
      }),
    );

    void start() => unawaited(
      ask(
        (words) async =>
            await ref
                .read(draftOf.notifier)
                .start(words, box: draftKey, first: lineFirst())
            ? started
            : null,
      ),
    );

    final newHead = MentionRow(
      key: const ValueKey(#newChat),
      corner: SheetPanel.rowCorner(context, padding: SendNoteSheet.padding),
      found: (
        row: Mentionable(
          chat: (draft ?? _placeholder).chat,
          mention: Mention(NewChat.id, 'New $called'),
          about: '',
          // The agent it starts on, folded; ⌃ open, which folds it.
          stands: newOpen.value
              ? ''
              : switch (agentOn(draft?.kind, agents)) {
                  final kind? => ref.watch(agentProvider(kind)).name,
                  null => '',
                },
          team: false,
        ),
        inName: TextRange.empty,
        inAbout: TextRange.empty,
      ),
      face: const _NewFace(),
      // ⌃ while its card is open; folded, ⌄ on the phone, whose sheet rests
      // on no row and says so that it opens in place (design page 116).
      trailing: newOpen.value
          ? Transform.rotate(
              angle: 3.14159265358979,
              child: Glyph(Glyphs.chevronDown, size: 14, color: palette.ink3),
            )
          : sheet
          ? Glyph(Glyphs.chevronDown, size: 14, color: palette.ink3)
          : null,
      selected: !newOpen.value && !sheet,
      onRest: () {},
      onTap: () => newOpen.value = !newOpen.value,
    );
    // Escape folds its New chat's card first, as the last in the order to
    // take it, then closes the sheet, wherever the focus is.
    useEffect(() {
      if (!newOpen.value) return null;
      return EscapeOrder.join(() {
        newOpen.value = false;
        return true;
      });
    }, [newOpen.value]);
    return BoxSheet(
      width: width,
      padding: SendNoteSheet.padding,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          OverBox(
            gap: 8,
            child: Padding(
              padding: inset,
              child: SheetHead(glyph: glyph, title: title),
            ),
          ),
          // What's under its head: its box takes the lines that its rows
          // leave, New chat's and one more of what scrolls under it, and
          // scrolls the rest (L647).
          Flexible(
            child: LayoutBuilder(
              builder: (context, room) {
                // New chat's row stands over what scrolls, but in a window as
                // short as a phone's turned sideways, where it goes with it.
                final stays = only == null && !inShortWindow(context);
                final row = 8 + SheetSizes.rowIn(context);
                return Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    // The one message box (A70), the ask its words, with no
                    // Send of its own: a chat or its Start takes it, and Enter
                    // while its New chat's card is open, as its Start does.
                    // Under its words, the line after your notes, as the
                    // server writes it after them; and under the box, why the
                    // last ask didn't go.
                    ConstrainedBox(
                      constraints: BoxConstraints(maxHeight: room.maxHeight),
                      child: Padding(
                        padding: inset,
                        child: Semantics(
                          label: title,
                          child: BoxInRoom(
                            leaves: stays ? row * 2 : row,
                            child: MessageBox(
                              draft: draftKey,
                              words: words,
                              // Emptied, it asks for one (L732); its title
                              // names it to a screen reader.
                              hint: emptyHint,
                              label: '',
                              // As tall at most as six lines at 100 %, so that
                              // the rest of the sheet keeps its room over the
                              // keyboard (A497).
                              look: BoxLook.quickNote.upTo(
                                math.max(
                                  2,
                                  6 ~/ TextSize.times(context, FontSizes.m),
                                ),
                              ),
                              takesImages: false,
                              clip: false,
                              chips: false,
                              send: BoxSend.none,
                              enterSends: newOpen.value,
                              onEnter: newOpen.value && !asking.value
                                  ? start
                                  : null,
                              ground: palette.page,
                              focus: focus,
                              below: line == null ? null : lineFocus,
                              lists: lists,
                              footAtRest: true,
                              footGone: notesOn == null,
                              foot: (_) => Padding(
                                padding: const EdgeInsets.only(top: 4),
                                child: line == null
                                    ? Text(
                                        notesGoLine,
                                        style: TextStyle(
                                          fontSize: FontSizes.s,
                                          height: 1.45,
                                          color: palette.ink3,
                                        ),
                                      )
                                    // In a place of its own, so that the
                                    // room's lines are the ask's to take.
                                    : BoxPlace(
                                        child: MessageBox(
                                          draft: OwnWordsBox((
                                            #notesLine,
                                            notesOn,
                                          )),
                                          words: NotesLineWords(notesOn!),
                                          hint: notesLineHint,
                                          // Dim as it comes, in your ink once
                                          // it's yours.
                                          look: line == notesGoLine
                                              ? BoxLook.underAsk.dimmed
                                              : BoxLook.underAsk,
                                          takesImages: false,
                                          clip: false,
                                          chips: false,
                                          send: BoxSend.none,
                                          enterSends: newOpen.value,
                                          onEnter:
                                              newOpen.value && !asking.value
                                              ? start
                                              : null,
                                          ground: palette.page.withValues(
                                            alpha: 0,
                                          ),
                                          growsUp: false,
                                          focus: lineFocus,
                                          above: focus,
                                          lists: BoxLists.none,
                                        ),
                                      ),
                              ),
                            ),
                          ),
                        ),
                      ),
                    ),
                    if (stays)
                      Padding(
                        padding: const EdgeInsets.symmetric(vertical: 8),
                        child: newHead,
                      ),
                    // Under its row, what scrolls when the sheet has less room
                    // than it takes, as on the phone over the keyboard (A472).
                    Flexible(
                      child: GlideScrollView(
                        bars: BarsAt.head,
                        controller: Popover.scrollOf(context),
                        // Its room under the box is its own, and goes where the
                        // box is short of it (L686).
                        child: Padding(
                          padding: EdgeInsets.only(
                            top: stays || BoxHasAll.of(context) ? 0 : 8,
                          ),
                          child: Column(
                            mainAxisSize: MainAxisSize.min,
                            crossAxisAlignment: CrossAxisAlignment.stretch,
                            spacing: 8,
                            children: [
                              if (only == null && !stays) newHead,
                              Fold(
                                child: newOpen.value && only == null
                                    ? NewChatCard(
                                        draftOf: draftOf,
                                        picksOf: draftOf.notifier,
                                        teams: false,
                                        whenCounts: false,
                                        outlined: false,
                                        action: _StartChat(
                                          label: 'Start $called',
                                          onPressed: asking.value
                                              ? null
                                              : start,
                                        ),
                                      )
                                    : null,
                              ),
                              // The project's chats, under their line, step aside
                              // while its New chat's card is open, whose foot's
                              // own line is its last (n35), and come back as it
                              // folds (n37).
                              Fold(
                                child: newOpen.value || project == null
                                    ? null
                                    : Column(
                                        mainAxisSize: MainAxisSize.min,
                                        crossAxisAlignment:
                                            CrossAxisAlignment.stretch,
                                        spacing: 8,
                                        children: [
                                          Divider(
                                            height: 1,
                                            thickness: 1,
                                            color: palette.line,
                                          ),
                                          ChatsToSendTo(
                                            project: project!,
                                            only: only,
                                            onChat: giveTo,
                                          ),
                                        ],
                                      ),
                              ),
                            ],
                          ),
                        ),
                      ),
                    ),
                  ],
                );
              },
            ),
          ),
        ],
      ),
    );
  }
}

/// Ask an agent's sheet for review [page], of PR [number] ([AskSheet]): its
/// ask starts from [reviewAskOf] and stays with the review
/// ([ReviewState.ask]), and so does the line under it, there while your notes
/// go with it ([notesLineProvider]); New chat starts one named after the PR; a
/// chat's click gives it the review, and the toast names where it went, with
/// Undo ([NoteToast.reviewSent]). A review a chat holds offers that chat alone,
/// with no New chat, as the server gives it no other (S567's
/// `openPull`), and its toast has no Undo: the review was that chat's before
/// you asked.
///
/// One [about] a check starts from its words, and leaves the review's own ask
/// as it was (A488).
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
    this.about,
    required this.close,
  });

  final PageId page;
  final int? number;
  final AskAbout? about;
  final VoidCallback close;

  /// Its head, and the label of what opens it.
  static const title = 'Ask an agent';

  /// How wide it is over the window, as Send to an agent's.
  static const width = AskSheet.width;

  @override
  Widget build(BuildContext context, WidgetRef ref) =>
      switch (ref.watch(reviewShownProvider(page))) {
        AsyncValue(hasValue: true) => _AskSheetBody(
          page: page,
          number: number,
          about: about,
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
    required this.about,
    required this.close,
  });

  final PageId page;
  final int? number;
  final AskAbout? about;
  final VoidCallback close;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final askKey = (page: page, number: number, about: about);
    // The review's own ask, which it keeps, or a check's, which it doesn't.
    final keeps = about == null;
    // Your notes that go with it: those no agent was given.
    final notes = ref.watch(pageNotesToSendProvider(page));
    // What you wrote there stays with the review as the sheet goes, unless
    // it's what the review already keeps, or about a check.
    final written = useRef(ref.read(reviewAskProvider(askKey)));
    ref.listen(reviewAskProvider(askKey), (_, now) => written.value = now);
    final keptNow = useRef<String?>(null);
    keptNow.value = ref.watch(
      reviewShownProvider(page).select((review) => review.value?.state.ask),
    );
    final backend = ref.read(backendProvider);
    final drafts = ref.read(composerDraftsProvider.notifier);
    final sync = ref.read(draftSyncProvider);
    final given = ref.read(givenPicksProvider);
    final marks = ref.read(mentionMarksProvider);
    final acts = ref.read(pageActionsProvider);
    final posts = ref.read(postsOnceProvider);
    final box = askDraftOf(page, about);
    useEffect(
      () => () {
        final ask = written.value;
        if (keeps && ask != (keptNow.value ?? reviewAskOf(number))) {
          unawaited(
            // The review keeps it now, and its box starts from it next, but
            // for one that nothing answered, which stays there (A646).
            backend.setReviewAsk(page, ask).then((_) {
              if (!posts.waitsIn(box, ask)) sync.empties(box, ask);
            }, onError: (_) {}),
          );
        }
      },
      const [],
    );
    final row = ref.watch(agentPageProvider(page));
    // Read as you click, as the sheet may be gone once the server answers.
    final toasts = ref.read(noteToastProvider.notifier);
    // Undo gives the review back to you, which one a chat held before you
    // asked never was.
    final undoes = row?.chat == null;
    return AskSheet(
      title: AskAgentSheet.title,
      glyph: Glyphs.agent,
      draftKey: box,
      words: ReviewAskWords(askKey),
      notesOn: notes > 0 ? page : null,
      draftOf: reviewChatDraftProvider(askKey),
      project: row?.project,
      only: row?.chat,
      started: switch (row?.title) {
        final title? => startedNameOf(title),
        null => reviewAskOf(number),
      },
      give: (chat, words, {required sends, required sendId}) {
        final picks = given.takenIn(chat.id, marks.chipsIn(words));
        // Your notes go with it, as you've just edited them.
        final edits = acts.keepEdits(page);
        return sends((box) async {
          if (edits != null) await edits;
          await backend.giveReview(
            page,
            chat.id,
            words,
            chips: await picks,
            keepAsk: keeps,
            check: about?.check,
            sendId: sendId,
            box: box,
          );
        });
      },
      sent: (to, words) {
        drafts.went(box, words);
        if (row?.project case final project?) {
          toasts.reviewSent(
            project,
            page,
            sentTo: to,
            line: words,
            undoes: undoes,
          );
        }
      },
      close: close,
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
    this.about,
    this.onOpen,
    this.openOn,
    this.button,
  });

  /// What its ask is about, for one on a check of [page]'s (A488).
  final AskAbout? about;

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
    // Under its button, at the end of the row or the head it stands at, or
    // over it from a low row.
    toEnd: true,
    needs: AskSheet.needs,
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
        about: about,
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

/// A row's menu on the phone, which a long press on it opens in a sheet as
/// [openOn] changes, [title] over what stands [under] it: what the desktop's
/// row shows on a hover, Ask an agent, then its own [items], then GitHub's
/// door (github.md, *Pull requests on the phone*; design page 116), on a PR's
/// row in its lane and on a check's in its review; and on an issue's
/// (*Issues on the phone*; design page 120), whose [asks] is Start, or, once
/// a chat [works] on it, that one in its place. What it asks opens its own
/// sheet as this one goes.
class AskRowMenu extends HookWidget {
  const AskRowMenu({
    super.key,
    required this.title,
    this.under,
    required this.openOn,
    this.onOpen,
    this.items = const [],
    this.onGitHub,
    this.asks = (glyph: Glyphs.agent, label: AskAgentSheet.title),
    this.ask,
    this.works,
    this.more,
  });

  final String title;
  final TextSpan? under;
  final Object openOn;
  final ValueChanged<bool>? onOpen;
  final List<({GlyphData glyph, String label, VoidCallback onTap})> items;
  final VoidCallback? onGitHub;

  /// What gives the row to an agent, and its sheet, given what it opens on;
  /// none for null.
  final ({GlyphData glyph, String label}) asks;
  final Widget Function(Object openOn)? ask;

  /// The chat that works on what the row says, by its face and name, and
  /// what opens it.
  final ({Chat chat, VoidCallback onOpen})? works;

  /// What else its row holds, after all of it, as the panel that shows them
  /// reads it ([context], [ref]): a pull request's own actions on GitHub
  /// (A787). Each item closes the menu before it does what it does, by `then`.
  final List<Widget> Function(
    BuildContext context,
    WidgetRef ref,
    VoidCallback Function(VoidCallback does) then,
  )?
  more;

  @override
  Widget build(BuildContext context) {
    final asked = useState(0);
    final ask = this.ask;
    return Stack(
      clipBehavior: Clip.none,
      children: [
        Popover(
          openOn: openOn,
          onOpen: onOpen,
          anchor: (context, toggle) => const SizedBox.shrink(),
          panel: (context, close) {
            VoidCallback then(VoidCallback does) => () {
              close();
              does();
            };
            Widget panel(List<Widget> more) => MenuPanel(
              sheetTitle: SheetTitle(title: Text(title), under: under),
              children: [
                if (works case (:final chat, :final onOpen))
                  MenuItem(
                    lead: (size) =>
                        ChatAvatar(chat: chat, size: size, dot: false),
                    label: chat.name,
                    onTap: then(onOpen),
                  ),
                if (ask != null)
                  MenuItem(
                    glyph: asks.glyph,
                    label: asks.label,
                    onTap: then(() => asked.value++),
                  ),
                for (final (:glyph, :label, :onTap) in items)
                  MenuItem(glyph: glyph, label: label, onTap: then(onTap)),
                if (onGitHub case final open?)
                  MenuItem(
                    glyph: Glyphs.external,
                    label: 'Open on GitHub',
                    onTap: then(open),
                  ),
                ...more,
              ],
            );
            return switch (more) {
              final more? => Consumer(
                builder: (context, ref, _) => panel(more(context, ref, then)),
              ),
              null => panel(const []),
            };
          },
        ),
        // Its sheet, built once it's chosen (A318).
        if (ask != null)
          AskedFor(asked: asked.value, builder: (context, asked) => ask(asked)),
      ],
    );
  }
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

/// New chat's face (page 98's `.av.nr`): + in a ring of the line, in an
/// avatar's place.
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

/// An ask's sheet's Start, [label] naming the role it starts in: one longer
/// than its card's foot leaves it ends in …, and stands whole in its tip.
class _StartChat extends StatelessWidget {
  const _StartChat({required this.label, required this.onPressed});

  final String label;
  final VoidCallback? onPressed;

  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, room) {
      final button = Button(
        label: label,
        small: true,
        look: ButtonLook.primary,
        cuts: true,
        onPressed: onPressed,
      );
      return Button.widthOf(context, label, small: true) <= room.maxWidth
          ? button
          : Tip(tip: label, onPhone: true, child: button);
    },
  );
}

/// The draft an ask's New chat's row names while its own is on its way: a
/// new chat in the ask's project, which its row never starts.
final _placeholder = NewChat(
  key: #askDraft,
  seed: '',
  folder: '',
  at: DateTime(0),
);

// ---- Start, on an issue's row (A400; github.md, *Start opens the PRs' own
// sheet*; design page 106, The list's `start`): Ask an agent's sheet, with an
// ask of its own.

/// What Start's box starts from for issue [number] (github.md, *Start
/// opens the PRs' own sheet*).
String issueAskOf(int number) => asks.issueAsk(number);

/// What Start's box for project [key].$1's issue [key].$2 is known by.
KeptBox issueAskDraft((ProjectId, int) key) =>
    PlaceBox(DraftPlace.project(key.$1, 'start:${key.$2}'));

/// What Start's box holds for project [key].$1's issue [key].$2: what you
/// wrote there ([issueAskDraft]), else what it starts from ([issueAskOf]). One
/// kept with the words it started from before is none you wrote
/// ([asks.issueAsks]).
final issueAskProvider =
    NotifierProvider.family<IssueAsk, String, (ProjectId, int)>(IssueAsk.new);

class IssueAsk extends Notifier<String> {
  IssueAsk(this.key);

  final (ProjectId, int) key;

  @override
  String build() {
    final kept = ref.watch(
      composerDraftsProvider.select((all) => all[issueAskDraft(key)]),
    );
    return kept == null || asks.issueAsks(key.$2).contains(kept)
        ? issueAskOf(key.$2)
        : kept;
  }

  /// You wrote [text] in the box.
  void write(String text) => ref
      .read(composerDraftsProvider.notifier)
      .write(issueAskDraft(key), text, from: issueAskOf(key.$2));
}

/// Where Start's box keeps what you write ([MessageBox.words]):
/// [issueAskProvider]'s.
@immutable
class IssueAskWords implements BoxWords {
  const IssueAskWords(this.key);

  final (ProjectId, int) key;

  @override
  String read(WidgetRef ref) => ref.read(issueAskProvider(key));

  @override
  void write(WidgetRef ref, String text) =>
      ref.read(issueAskProvider(key).notifier).write(text);

  @override
  ProviderListenable<String> get kept => issueAskProvider(key);

  @override
  bool operator ==(Object other) => other is IssueAskWords && other.key == key;

  @override
  int get hashCode => key.hashCode;
}

/// New chat's draft in Start's sheet for project [key].$1's issue [key].$2
/// ([AskDraft]).
final issueChatDraftProvider = NotifierProvider.autoDispose
    .family<IssueChatDraft, NewChat?, (ProjectId, int)>(IssueChatDraft.new);

class IssueChatDraft extends AskDraft {
  IssueChatDraft(this.key);

  final (ProjectId, int) key;

  @override
  Object get draftKey => (#issueChat, key.$1.value, key.$2);

  @override
  ProjectId? projectOf() => key.$1;

  /// Its Start: a new chat named after the issue, the issue linked to it
  /// (S579).
  @override
  Future<void> launched(
    AgentKind kind,
    String ask,
    NewChat draft, {
    required BoxSends sends,
    required String sendId,
  }) {
    final backend = ref.read(backendProvider);
    final effort = draft.effortNamed(listsNow(ref, kind));
    final picks = _taken(_pickedIn(ask), kind, draft);
    return sends(
      (box) async => backend.startIssueCoordinator(
        key.$1,
        key.$2,
        box: box,
        kind: kind,
        ask: ask,
        chips: await picks,
        seed: draft.seed,
        role: draft.role,
        model: draft.pickedModel,
        effort: effort,
        sendId: sendId,
      ),
    );
  }
}

/// Your first note on an issue while no chat holds it (A429; S591's
/// `noteTo`), as Start's sheet asks who answers it: the box its words stand
/// in, [draft] ([MessageBox.draft]), which keeps them until the note goes
/// and which the sheet's box writes in too; the [path] and the words it's
/// on; and whether it asks for your reply on GitHub ([drafts]).
typedef FirstNoteOn = ({
  KeptBox draft,
  String path,
  QuotedWords? quoted,
  bool drafts,
});

/// [first] as it goes, with [words], its box's as they stand, those of
/// [images] they hold ([sentForm]) and what you picked in them ([marks]),
/// which the agent you choose may not take ([GivenPicks]).
IssueFirstNote _firstNoteOf(
  FirstNoteOn first,
  String words,
  Map<Object?, List<MarkedImage>> images,
  MentionMarks marks,
) {
  final sent = sentForm(words, images[first.draft] ?? const []);
  final kept = trimmedWithChips(sent.text, marks.chipsIn(sent.text));
  return (
    path: first.path,
    words: kept.text,
    quoted: first.quoted,
    images: sent.images,
    chips: kept.chips,
    drafts: first.drafts,
  );
}

/// [note] with [chips] in place of its own, those its agent takes.
IssueFirstNote _with(IssueFirstNote note, List<MessageChip> chips) => (
  path: note.path,
  words: note.words,
  quoted: note.quoted,
  images: note.images,
  chips: chips,
  drafts: note.drafts,
);

/// New chat's draft in Start's sheet as it asks who answers your first note,
/// [key].$3, on project [key].$1's issue [key].$2 ([AskDraft]; A429): the chat
/// starts on the issue's own ask with the note in it, the note kept with it in
/// one step (S591).
final firstNoteDraftProvider = NotifierProvider.autoDispose
    .family<FirstNoteDraft, NewChat?, (ProjectId, int, FirstNoteOn)>(
      FirstNoteDraft.new,
    );

class FirstNoteDraft extends AskDraft {
  FirstNoteDraft(this.key);

  final (ProjectId, int, FirstNoteOn) key;

  @override
  Object get draftKey => (#firstNote, key.$1.value, key.$2);

  @override
  ProjectId? projectOf() => key.$1;

  /// [ask] is the note's words, as the box holds them.
  @override
  Future<void> launched(
    AgentKind kind,
    String ask,
    NewChat draft, {
    required BoxSends sends,
    required String sendId,
  }) {
    final backend = ref.read(backendProvider);
    final issueAsk = ref.read(issueAskProvider((key.$1, key.$2)));
    final picks = _taken(_pickedIn(issueAsk), kind, draft);
    final note = _firstNoteOf(
      key.$3,
      ask,
      ref.read(composerImagesProvider),
      ref.read(mentionMarksProvider),
    );
    final notePicks = _taken(note.chips, kind, draft);
    return sends(
      (box) async => backend.startIssueCoordinator(
        key.$1,
        key.$2,
        box: box,
        kind: kind,
        ask: issueAsk,
        chips: await picks,
        seed: draft.seed,
        role: draft.role,
        model: draft.pickedModel,
        effort: draft.pickedEffort,
        sendId: sendId,
        note: _with(note, await notePicks),
      ),
    );
  }
}

/// The page of project [key].$1's issue [key].$2, made as Start's sheet asks who
/// answers your first note on one never opened, as its glance does: the line
/// after the note is kept on it ([Backend.openIssue]; A675).
final _firstNotePageProvider = FutureProvider.autoDispose
    .family<AgentPage, (ProjectId, int)>(
      (ref, key) => ref.read(backendProvider).openIssue(key.$1, key.$2),
      retry: (_, _) => null,
    );

/// Start's sheet for project [project]'s issue [number], titled [title]
/// ([AskSheet]): its ask starts from [issueAskOf], yours to change, and the
/// line after your notes that go with it stands under it, kept with the
/// issue ([notesLineProvider]); New chat starts one named after the issue; a
/// chat's click gives it the issue; and the toast names where it went, with Undo
/// ([NoteToast.issueSent]). Nothing is written on GitHub. With [first], it
/// asks who answers your first note on the issue (A429): its box is the
/// note's own, a chat's click gives it the issue with the note
/// ([Backend.noteToIssue]), and New chat starts on the issue's ask with the
/// note in it ([FirstNoteDraft]). Closed with none chosen, the
/// note's words stand where you wrote them, as you last had them; once it
/// goes, they leave there.
class StartIssueSheet extends ConsumerWidget {
  const StartIssueSheet({
    super.key,
    required this.project,
    required this.number,
    required this.title,
    required this.close,
    this.first,
  });

  final ProjectId project;
  final int number;
  final String title;
  final VoidCallback close;
  final FirstNoteOn? first;

  /// Its head, and the label of what opens it.
  static const head = 'Start';

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final key = (project, number);
    final backend = ref.read(backendProvider);
    // Read as you click, as the sheet may be gone once the server answers.
    final toasts = ref.read(noteToastProvider.notifier);
    final first = this.first;
    final drafts = ref.read(composerDraftsProvider.notifier);
    final images = ref.read(composerImagesProvider.notifier);
    final previews = ref.read(boxPreviewsProvider.notifier);
    final given = ref.read(givenPicksProvider);
    final marks = ref.read(mentionMarksProvider);
    final side = first == null
        ? null
        : ref.read(issueBoxSideProvider(first.draft).notifier);
    // Your notes that go with it: your first, else those no agent was given,
    // as an Undo leaves them. Their page isn't opened for an ask with none.
    final page = ref.watch(issuePageProvider(key));
    if (page == null && first != null) ref.watch(_firstNotePageProvider(key));
    final takesLine = page?.notesLine != null;
    final notesGo =
        takesLine &&
        (first != null || ref.watch(pageNotesToGiveProvider(page!.id)) > 0);
    return AskSheet(
      title: head,
      glyph: Glyphs.start,
      draftKey: first == null ? issueAskDraft(key) : first.draft,
      words: first == null ? IssueAskWords(key) : DraftWords(first.draft),
      notesOn: notesGo ? page!.id : null,
      draftOf: first == null
          ? issueChatDraftProvider(key)
          : firstNoteDraftProvider((project, number, first)),
      project: project,
      started: startedNameOf(title),
      give: (chat, words, {required sends, required sendId}) {
        if (first == null) {
          final picks = given.takenIn(chat.id, marks.chipsIn(words));
          return sends(
            (box) async => backend.giveIssue(
              project,
              number,
              chat.id,
              words,
              chips: await picks,
              sendId: sendId,
              box: box,
            ),
          );
        }
        final note = _firstNoteOf(
          first,
          words,
          ref.read(composerImagesProvider),
          marks,
        );
        final picks = given.takenIn(chat.id, note.chips);
        return sends(
          (box) async => backend.noteToIssue(
            box: box,
            project,
            number,
            chat.id,
            path: note.path,
            words: note.words,
            quoted: note.quoted,
            images: note.images,
            chips: await picks,
            drafts: note.drafts,
            sendId: sendId,
          ),
        );
      },
      sent: (to, words) {
        FirstNoteSent? went;
        if (first != null) {
          final sent = images.take(first.draft, words);
          went = (box: first.draft, words: sent.text, images: sent.images);
          if (drafts.went(first.draft, words)) {
            previews.done(first.draft);
            side?.reset();
          }
        } else {
          drafts.went(issueAskDraft(key), words);
        }
        toasts.issueSent(project, number, sentTo: to, line: words, first: went);
      },
      close: close,
    );
  }
}

/// Start, on an issue's row where its work will stand (github.md, *A row's
/// hover holds Start*): opens its sheet under it ([StartIssueSheet]), its
/// end on the button's. [onOpen] is told as the sheet opens and closes.
class StartIssueButton extends StatelessWidget {
  const StartIssueButton({
    super.key,
    required this.project,
    required this.number,
    required this.title,
    this.onOpen,
    this.openOn,
    this.first,
    this.onGone,
    this.button,
  });

  /// What opens its sheet, given what toggles it: a ghost [Button] unless
  /// given, as the phone's issue's foot gives its own, and its row's menu
  /// none (A473).
  final Widget Function(VoidCallback toggle)? button;

  final ProjectId project;
  final int number;
  final String title;
  final ValueChanged<bool>? onOpen;

  /// The ask that opens its sheet as it's built, or as it changes, as your
  /// first note on the issue asks who answers it ([Popover.openOn]).
  final Object? openOn;

  /// Your first note, which its sheet asks who answers
  /// ([StartIssueSheet.first]); none for the issue's own ask.
  final FirstNoteOn? first;

  /// Told once its sheet has closed whole ([Popover.onGone]).
  final VoidCallback? onGone;

  @override
  Widget build(BuildContext context) => Popover(
    toEnd: true,
    needs: AskSheet.needs,
    onOpen: onOpen,
    onGone: onGone,
    openOn: openOn,
    anchor: (context, toggle) =>
        button?.call(toggle) ??
        Button(
          label: StartIssueSheet.head,
          glyph: Glyphs.start,
          small: true,
          look: ButtonLook.edged,
          onPressed: toggle,
        ),
    panel: (context, close) => StartIssueSheet(
      project: project,
      number: number,
      title: title,
      close: close,
      first: first,
    ),
  );
}
