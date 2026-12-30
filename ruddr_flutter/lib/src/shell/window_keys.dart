import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../model/chat.dart';
import '../model/page.dart' show AgentPage, PageId;
import '../model/project.dart' show ProjectId;
import '../theme/form_factor.dart';
import '../widgets/escape_order.dart';
import '../widgets/primary_key.dart';
import '../widgets/sign_key.dart';
import '../widgets/tip.dart' show keyName;
import '../backend/backend.dart' show chatsProvider;
import 'chat_doors.dart';
import 'chat_find_view.dart' show ChatFindField;
import 'chat_menu.dart' show chatActionsProvider, renameAskProvider;
import 'chat_threads.dart' show threadRenameAskProvider;
import 'chats_opened.dart';
import 'project_rename.dart' show projectRenameAskProvider;
import 'rail_find.dart' show findChatHere, findInRail;
import 'rail_state.dart' show ProjectPage, openPageProvider;
import 'decisions_state.dart';
import 'find_field.dart';
import 'issue_view.dart' show IssueOpened, issueOpenedProvider;
import 'keys_sheet.dart' show KeysDoor, keysAsksProvider;
import 'last_acted.dart' show ActedIn, actedInProvider;
import 'live_pages.dart';
import 'live_terminal.dart' show hasLiveTerminal;
import 'new_chat.dart';
import 'news.dart' show chatsOnScreenProvider;
import 'open_chat.dart' show openScreenProvider;
import 'page_acts.dart' show pageActionsProvider;
import 'phone_line.dart' show phoneFrameProvider, phoneTopProvider;
import 'page_pane.dart' show askAgentKeyProvider;
import 'page_web.dart';
import 'pages_state.dart'
    show agentPageProvider, issuePageProvider, pageNotesToSendProvider;
import 'quick_note.dart';
import 'theme_choice.dart';
import 'trail.dart' show PlaceKind;
import 'web_page_pane.dart';

// The window's keys (navigation.md, *Doors, menus and keys*, rule 5, and
// *Keys for what's used most*; doors/p1 A): each works wherever the focus is
// in the chat, the composer and a note's box included, and from inside a
// page's view, which hands it on ([SiteKey]); each is named where you'd look,
// by `keyName`. On the phone and a tablet, those that have a meaning on its
// screens work with a keyboard attached (A660; [KeyLine.onPhone]); its tips
// name none.

/// The app's keys, as each is pressed, and named by `keyName` in its
/// control's tip, beside its menu item, or where it acts. Each that takes
/// Ctrl takes the platform's primary key ([primaryKey]).
abstract final class Keys {
  /// New chat, as Chats' + makes one.
  static SingleActivator get newChat => primaryKey(LogicalKeyboardKey.keyN);

  /// The rail's Find once you clicked in it, what was said in the chat
  /// showing (A550), or the cursor in the Find of the list you last acted in
  /// ([FindKeys]; [findHere]).
  static SingleActivator get find => primaryKey(LogicalKeyboardKey.keyF);

  /// A chat by its name, from anywhere (small-r7/p2; L646): the rail's Find
  /// over your chats. A review's own while the keys are in it ([goTo]).
  static SingleActivator get findChat => primaryKey(LogicalKeyboardKey.keyK);

  /// The rename field of what's open: a thread open in the panel, else the
  /// project whose Overview shows, else the chat.
  static const rename = SingleActivator(LogicalKeyboardKey.f2);

  /// The chat's four doors, in their order (A156).
  static SingleActivator get pages => primaryKey(LogicalKeyboardKey.digit1);
  static SingleActivator get decisions => primaryKey(LogicalKeyboardKey.digit2);
  static SingleActivator get threads => primaryKey(LogicalKeyboardKey.digit3);
  static SingleActivator get code => primaryKey(LogicalKeyboardKey.digit4);

  /// A new page, from anywhere in the chat (A109).
  static SingleActivator get newPage => primaryKey(LogicalKeyboardKey.keyT);

  /// The note dialog, in every layout (design page 20).
  static SingleActivator get newNote =>
      primaryKey(LogicalKeyboardKey.keyN, shift: true);

  /// A live page's, while it shows in the panel (live.md, *Its head*): its
  /// address, closing it, loading it again, back and forward.
  static SingleActivator get address => primaryKey(LogicalKeyboardKey.keyL);
  static SingleActivator get close => primaryKey(LogicalKeyboardKey.keyW);
  static SingleActivator get reload => primaryKey(LogicalKeyboardKey.keyR);
  static const back = _WayKey(LogicalKeyboardKey.arrowLeft);
  static const forward = _WayKey(LogicalKeyboardKey.arrowRight);

  /// The composer's: staging, or with nothing written bringing the newest
  /// staged back (chat.md), and editing what you queued.
  static SingleActivator get stage => primaryKey(LogicalKeyboardKey.keyS);
  static const editQueued = SingleActivator(LogicalKeyboardKey.arrowUp);

  /// Sending now: Interrupt and send from the composer, Keep in the note
  /// dialog (chat.md).
  static SingleActivator get sendNow => primaryKey(LogicalKeyboardKey.enter);

  /// Send notes, on a page, a review or an issue whose notes wait for it,
  /// wherever the focus is in the window but in a box, whose own the key
  /// stays, as the composer's [sendNow], or in a page's own view, which keeps
  /// it: no page hands it on, as no page's script may send your notes
  /// (decisions.md, *Ctrl+Enter sends them*; A205).
  static SingleActivator get sendNotes => primaryKey(LogicalKeyboardKey.enter);

  /// Save, on a Markdown page you edit, in the page itself and in its whole
  /// Markdown, as its Save button does (A268; L529).
  static SingleActivator get save => primaryKey(LogicalKeyboardKey.keyS);

  /// Bold and italic, where you type in a Markdown page: what's selected, or
  /// what you type next (docs.md, *A mark works as you type it*; A757).
  static SingleActivator get bold => primaryKey(LogicalKeyboardKey.keyB);
  static SingleActivator get italic => primaryKey(LogicalKeyboardKey.keyI);

  /// The review's: marking a change and going to the next, and a name's
  /// definition (review.md; A102).
  static const markAndGo = SingleActivator(LogicalKeyboardKey.space);
  static const definition = SingleActivator(LogicalKeyboardKey.f12);

  /// The review's from its code (A155; review.md, *Round 4*: the pill's
  /// keys): the change left after the one you're on and the one before, as
  /// the pill's › and ‹ go, and a note on the cursor's lines.
  static const nextChange = SingleActivator(LogicalKeyboardKey.keyJ);
  static const previousChange = SingleActivator(LogicalKeyboardKey.keyK);
  static const note = SingleActivator(LogicalKeyboardKey.keyC);

  /// The review's Go to, wherever the keys are in it (A155): a symbol of
  /// its repository, a file or a thread by its name.
  static SingleActivator get goTo => primaryKey(LogicalKeyboardKey.keyK);

  /// Every key of the review's, from its code, as Go to lists them with ?
  /// first (A155): the character, whatever keys type it.
  static const everyKey = TypedKey('?');

  /// The code's Wrap, in the review and in Files, from the code, as VS
  /// Code's word wrap is (review-speed/p4 n3).
  static const wrap = SingleActivator(LogicalKeyboardKey.keyZ, alt: true);

  /// The agent's live terminal, from the chat (A124), as Terminal in its
  /// menu opens it, and back to the chat from it, its keys given back
  /// first while the terminal holds them (L366): Ctrl+` on every desktop,
  /// ⌘` being macOS's own for the app's next window, and the key left of 1
  /// on every keyboard (L636).
  static const terminal = BackquoteKey(control: true);

  /// Back through the chats opened in the window, the one you had open
  /// before, and held, each Tab one further back, the order still until Ctrl
  /// is let go; with Shift, the other way (A370; navigation.md, *Ctrl+Tab
  /// goes back to the chat you had open before*): Ctrl on every desktop,
  /// ⌘Tab being macOS's own for the apps.
  static const olderChat = SingleActivator(
    LogicalKeyboardKey.tab,
    control: true,
  );
  static const newerChat = SingleActivator(
    LogicalKeyboardKey.tab,
    control: true,
    shift: true,
  );

  /// The theme's next: Auto, Light, Dark, and Auto again, the window's foot
  /// saying which (navigation.md, *Ctrl+Shift+L turns the theme*), on the
  /// desktop alone.
  static SingleActivator get theme =>
      primaryKey(LogicalKeyboardKey.keyL, shift: true);

  /// A new terminal of yours in the chat the window shows, its door's panel
  /// opened to it with the keys in it (A257; terminal.md, *A chat's own
  /// terminals*), as New terminal in its menu: Ctrl+Shift+` on every
  /// desktop, as VS Code's.
  static const newTerminal = BackquoteKey(control: true, shift: true);

  /// Keys, the sheet of the keys that work in the window, wherever the focus is
  /// in it (navigation.md, *Ctrl+/ opens Keys*).
  static SingleActivator get showKeys =>
      SlashKey(control: !primaryIsCommand, meta: primaryIsCommand);

  /// Every key above, each once, on its line of Keys' sheet: what it does,
  /// in its tip's words, and where it works, in the sheet's order, on the
  /// desktop alone or on [KeyLine.both]. A key added above takes its line
  /// here, which the sheet, the phone's bindings and the review's Go to read
  /// (A394).
  static List<KeyLine> get lines => [
    KeyLine.both(KeysPlace.anywhere, 'New chat', [newChat]),
    KeyLine.both(KeysPlace.anywhere, 'Find in the list', [find]),
    KeyLine.both(KeysPlace.anywhere, 'Find a chat', [findChat]),
    KeyLine(KeysPlace.anywhere, 'Previous chat you had open', [olderChat]),
    KeyLine(KeysPlace.anywhere, 'Next chat you had open', [newerChat]),
    KeyLine(KeysPlace.anywhere, 'New note', [newNote]),
    KeyLine(KeysPlace.anywhere, 'Change the theme', [theme]),
    KeyLine.both(KeysPlace.anywhere, 'Show the keys', [showKeys]),
    KeyLine(KeysPlace.chat, 'Pages, Decisions, Threads, Code', [
      pages,
      decisions,
      threads,
      code,
    ]),
    KeyLine.both(KeysPlace.chat, ChatFindField.hint, [find]),
    KeyLine(KeysPlace.chat, 'Rename the chat', [rename]),
    KeyLine(KeysPlace.chat, 'Open its terminal', [terminal]),
    KeyLine(KeysPlace.chat, 'New terminal', [newTerminal]),
    KeyLine.both(KeysPlace.chat, 'Stage what you wrote', [stage]),
    KeyLine(KeysPlace.chat, 'Edit what you queued', [editQueued]),
    KeyLine(KeysPlace.chat, 'Interrupt and send', [sendNow]),
    KeyLine(KeysPlace.page, 'New page', [newPage]),
    KeyLine.both(KeysPlace.page, 'Go to the address', [address]),
    KeyLine.both(KeysPlace.page, 'Reload', [reload]),
    KeyLine.both(KeysPlace.page, 'Close', [close]),
    KeyLine(KeysPlace.page, 'Back', [back]),
    KeyLine.both(KeysPlace.page, 'Forward', [forward]),
    KeyLine.both(KeysPlace.page, 'Send the notes that wait', [sendNotes]),
    KeyLine.both(KeysPlace.page, 'Save what you wrote', [save]),
    KeyLine.both(KeysPlace.page, 'Bold', [bold]),
    KeyLine.both(KeysPlace.page, 'Italic', [italic]),
    KeyLine(KeysPlace.review, 'Next change', [nextChange]),
    KeyLine(KeysPlace.review, 'Previous change', [previousChange]),
    KeyLine(KeysPlace.review, 'Mark and go to the next', [markAndGo]),
    KeyLine(KeysPlace.review, "Add a note on the cursor's lines", [note]),
    KeyLine(KeysPlace.review, 'Go to a symbol, a file or a thread', [goTo]),
    KeyLine(KeysPlace.review, 'Show every key', [everyKey]),
    KeyLine(KeysPlace.review, 'Go to its definition', [definition]),
    KeyLine(KeysPlace.review, 'Wrap long lines', [wrap]),
  ];
}

/// Alt with an arrow, which goes back or forward ([Keys.back],
/// [Keys.forward]): on Apple's systems, while a box has the cursor, it's the
/// box's, where it goes a word, as every program has it there (the
/// coordinator on A660).
class _WayKey extends SingleActivator {
  const _WayKey(super.trigger) : super(alt: true);

  @override
  bool accepts(KeyEvent event, HardwareKeyboard state) =>
      super.accepts(event, state) && !(primaryIsCommand && boxHasCursor());
}

/// Where a key works, as Keys' sheet groups them under its heads
/// (navigation.md, *Ctrl+/ opens Keys*).
enum KeysPlace {
  anywhere('Anywhere'),
  chat('In a chat'),
  page('In a page'),
  review('In a review');

  const KeysPlace(this.head);

  /// Its group's head.
  final String head;
}

/// A line of Keys' sheet ([Keys.lines]): what its [keys] do, in their
/// tips' words, and where they work. Several keys on one line are a run,
/// as the chat's four doors are.
@immutable
class KeyLine {
  const KeyLine(this.place, this.words, this.keys) : onPhone = false;

  /// One whose keys work on the phone too, with a keyboard attached (A660).
  const KeyLine.both(this.place, this.words, this.keys) : onPhone = true;

  final KeysPlace place;
  final String words;
  final List<ShortcutActivator> keys;

  /// Whether they work on the phone: they have a meaning on its screens.
  final bool onPhone;

  /// Its keys as the app writes them ([keyName]): a key that types a
  /// character as that character, as ?; a run as its first and its last,
  /// Ctrl+1 to 4, or on a Mac each whole, ⌘1 to ⌘4 (design page 97).
  String get named {
    String one(ShortcutActivator key) => switch (key) {
      final SingleActivator key => keyName(key),
      final CharacterActivator key => key.character,
      _ => '',
    };
    if (keys.length == 1) return one(keys.single);
    final last = keys.last;
    final end = primaryIsCommand || last is! SingleActivator
        ? one(last)
        : last.trigger.keyLabel;
    return '${one(keys.first)} to $end';
  }
}

/// The lines of the keys that work in a window, [onPhone] or on the desktop,
/// in the phone's frame ([phoneFrame]) or its own: what Keys' sheet lists
/// there, and what the phone binds ([WindowKeys]; A660). In the phone's frame
/// Alt+Left goes back as its Back does; and on the phone, where Enter starts a
/// new line, Ctrl+Enter is Send's.
List<KeyLine> keyLinesIn({required bool onPhone, required bool phoneFrame}) => [
  for (final line in Keys.lines)
    if (!onPhone || line.onPhone) line,
  if (phoneFrame) KeyLine.both(KeysPlace.anywhere, 'Go back', [Keys.back]),
  if (onPhone) KeyLine.both(KeysPlace.chat, 'Send', [Keys.sendNow]),
];

/// Whether [key] works in this window: every one on the desktop, and on the
/// phone those with a line there ([keyLinesIn]).
bool keyWorks(WidgetRef ref, ShortcutActivator key) =>
    !ref.read(onPhoneProvider) ||
    keyLinesIn(onPhone: true, phoneFrame: true).any(
      (line) => line.keys.any(
        (each) =>
            each is SingleActivator &&
            key is SingleActivator &&
            each.trigger == key.trigger &&
            each.control == key.control &&
            each.meta == key.meta &&
            each.shift == key.shift &&
            each.alt == key.alt,
      ),
    );

/// The live page that shows in the panel, whose keys work wherever the
/// focus is in the window ([liveBindings]); null for none.
final livePageShownProvider = Provider<LivePage?>((ref) {
  final panel = ref.watch(sidePanelProvider);
  if (panel.webShown == null) return null;
  return ref.watch(
    livePagesProvider.select((pages) => pages.currentOf(panel.webFrom)),
  );
});

/// Does what [key] does in the window, pressed anywhere in it or handed on
/// from inside a page's view: Escape goes up a level ([EscapeOrder]); the
/// rest as [WindowKeys] binds them. A live page's head's own keys, which
/// only its view hands on, are its head's ([liveKey]). On the phone, those
/// alone that work there ([keyWorks]). In the phone's frame, what opens
/// something else closes each sheet and question that stood open first, as a
/// notification does, so that it doesn't open under them.
void windowKey(WidgetRef ref, SiteKey key) {
  if (_keyOf(key) case final pressed? when !keyWorks(ref, pressed)) return;
  if (_opensOther(key)) {
    ref.read(keysAsksProvider).close();
    ref.read(phoneFrameProvider).closeOver();
  }
  switch (key) {
    case SiteKey.escape:
      EscapeOrder.take();
    case SiteKey.newNote:
      ref.read(quickNoteAskProvider.notifier).ask();
    case SiteKey.newChat:
      ref.read(newChatProvider.notifier).open();
    case SiteKey.findChat:
      findChatHere(ref);
    case SiteKey.terminal:
      terminalKeyHere(ref);
    case SiteKey.newTerminal:
      newTerminalHere(ref);
    case SiteKey.rename:
      renameWhatsOpen(ref);
    case SiteKey.pages:
      openDoor(ref, PanelKind.pages);
    case SiteKey.decisions:
      openDoor(ref, PanelKind.decisions);
    case SiteKey.threads:
      openDoor(ref, PanelKind.threads);
    case SiteKey.codeDoor:
      openDoor(ref, PanelKind.code);
    case SiteKey.newPage:
      askNewPageHere(ref);
    case SiteKey.olderChat:
      ref.read(chatsOpenedProvider.notifier).step(1);
    case SiteKey.newerChat:
      ref.read(chatsOpenedProvider.notifier).step(-1);
    case SiteKey.ctrlDown:
      ref.read(chatsOpenedProvider.notifier).letGo();
    case SiteKey.theme:
      turnTheme(ref);
    case SiteKey.keys:
      ref.read(keysAsksProvider).ask();
    case SiteKey.address || SiteKey.close:
      if (ref.read(livePageShownProvider) case final page?) {
        liveKey(ref, page, key);
      }
  }
}

/// Whether [key] opens something else in the window, or goes to it, which
/// Keys' sheet closes for, rather than stand over it with the keys gone from
/// it (L699).
bool _opensOther(SiteKey key) => switch (key) {
  SiteKey.newChat ||
  SiteKey.findChat ||
  SiteKey.terminal ||
  SiteKey.newTerminal ||
  SiteKey.rename ||
  SiteKey.pages ||
  SiteKey.decisions ||
  SiteKey.threads ||
  SiteKey.codeDoor ||
  SiteKey.newPage ||
  SiteKey.olderChat ||
  SiteKey.newerChat => true,
  SiteKey.escape ||
  SiteKey.newNote ||
  SiteKey.ctrlDown ||
  SiteKey.theme ||
  SiteKey.keys ||
  SiteKey.address ||
  SiteKey.close => false,
};

/// The key each of [SiteKey]'s is, as pressed in the window; none for Escape,
/// which has no line of its own.
ShortcutActivator? _keyOf(SiteKey key) => switch (key) {
  SiteKey.escape => null,
  SiteKey.address => Keys.address,
  SiteKey.close => Keys.close,
  SiteKey.newPage => Keys.newPage,
  SiteKey.newNote => Keys.newNote,
  SiteKey.newChat => Keys.newChat,
  SiteKey.findChat => Keys.findChat,
  SiteKey.terminal => Keys.terminal,
  SiteKey.newTerminal => Keys.newTerminal,
  SiteKey.rename => Keys.rename,
  SiteKey.pages => Keys.pages,
  SiteKey.decisions => Keys.decisions,
  SiteKey.threads => Keys.threads,
  SiteKey.codeDoor => Keys.code,
  SiteKey.theme => Keys.theme,
  SiteKey.olderChat || SiteKey.ctrlDown => Keys.olderChat,
  SiteKey.newerChat => Keys.newerChat,
  SiteKey.keys => Keys.showKeys,
};

/// Goes back in the phone's frame, as its Back does (A660): up a level of what
/// takes Escape there ([EscapeOrder]), else from the screen that shows, and
/// nowhere from Home. Nothing in the desktop's frame.
void backHere(WidgetRef ref) {
  final frame = ref.read(phoneFrameProvider);
  if (frame.stands && !EscapeOrder.take()) frame.back();
}

/// Opens the rename field of what's open, as F2 does: the thread the panel
/// shows open, whole in its card or given the panel, else a new chat's
/// name (L178), else the project whose Overview the window shows (A111),
/// else the chat it shows, but a member, whose name is its team's (L232);
/// with none, nothing. F2 renames only what's in sight (navigation.md, rule
/// 5; A393): with the panel over the chat, given the window or in a window
/// too narrow for both, only the thread it shows, as the rest stands under
/// it.
void renameWhatsOpen(WidgetRef ref) {
  final panel = ref.read(sidePanelProvider);
  if (panel.threadsShown != null) {
    if (panel.threadShows case ThreadFocus(:final thread)) {
      ref.read(threadRenameAskProvider.notifier).ask(thread);
      return;
    }
  }
  if (ref.read(newChatProvider) case NewChat(started: null)) {
    ref.read(renameAskProvider.notifier).ask(NewChat.id);
    return;
  }
  if (ref.read(openPageProvider) case (final project, ProjectPage.overview)) {
    ref.read(projectRenameAskProvider.notifier).ask(project.id);
    return;
  }
  if (ref.read(panelOwnerProvider) case final ChatId chat) {
    // Its name stands in its head, over its thread, and under the panel as
    // its thread is, given the window or in a window too narrow for both.
    // Covered, it hears no ask until the cover goes (its ticker off pauses
    // what it watches), and its field would open by itself as the panel
    // closed. A new chat's head has no doors, and an Overview opens nothing
    // in its panel, so neither has one over it.
    if (!ref.read(chatsOnScreenProvider).contains(chat)) return;
    final member = ref
        .read(chatsProvider)
        .value
        ?.any((each) => each.id == chat && each.memberName != null);
    if (member ?? false) return;
    ref.read(renameAskProvider.notifier).ask(chat);
  }
}

/// Sends the notes that wait on the page, the review or the issue the window
/// shows, as its Send notes does (decisions.md, *Ctrl+Enter sends them*;
/// A205, A754): nothing while a box has the cursor, whose own the key is, nor
/// while the window shows none, or none of its notes waits. With an issue in
/// its list's place and something beside it in the panel, those of the one
/// you last acted in ([actedInProvider]), a review still on its way there
/// included, which has none yet; a panel over the issue goes first.
void sendNotesHere(WidgetRef ref) {
  if (boxHasCursor()) return;
  final panel = ref.read(sidePanelProvider);
  PageId? ofIssue((ProjectId, int)? issue) =>
      issue == null ? null : ref.read(issuePageProvider(issue))?.id;
  final beside =
      panel.pageShown ??
      panel.reviewPageShown ??
      ofIssue(switch (panel.issueShown) {
        final issue? => (issue.project, issue.number),
        null => null,
      });
  final covered =
      panel.fillsWindow || panel.open && ref.read(phoneFrameProvider).stands;
  final inArea = covered ? null : ofIssue(_issueInPlace(ref));
  final page = switch (ref.read(actedInProvider)) {
    ActedIn.chat => inArea ?? beside,
    _ when panel.reviewAsked != null => null,
    _ => beside ?? inArea,
  };
  if (page != null) sendNotesOf(ref, page);
}

/// The issue that stands in its list's place in the project's view the window
/// shows ([issueOpenedProvider]); null for none.
(ProjectId, int)? _issueInPlace(WidgetRef ref) =>
    switch (ref.read(panelOwnerProvider)) {
      (final ProjectId project, final ProjectPage view) => switch (ref.read(
        issueOpenedProvider(project),
      )) {
        IssueOpened(:final number, :final from) when from == view => (
          project,
          number,
        ),
        _ => null,
      },
      _ => null,
    };

/// Sends the notes that wait on [page], as its Send notes does: Ctrl+Enter's
/// in the window ([sendNotesHere]), and in the page's own view, as its view
/// read it from the key itself (navigation.md, *Keys for what's used most*;
/// L355). Nothing while none of its notes waits. On a review no chat holds,
/// it opens Ask an agent, which stands in Send notes' place there, whether
/// notes wait or not, as its button does ([askAgentKeyProvider]).
void sendNotesOf(WidgetRef ref, PageId page) {
  if (ref.read(agentPageProvider(page)) case AgentPage(
    chat: null,
    review: true,
  )) {
    ref.read(askAgentKeyProvider(page).notifier).ask();
    return;
  }
  if (ref.read(pageNotesToSendProvider(page)) == 0) return;
  ref.read(pageActionsProvider).sendNotes(page);
}

/// Whether a box has the cursor: the focus is in a field you write in.
bool boxHasCursor() =>
    FocusManager.instance.primaryFocus?.context
        ?.findAncestorWidgetOfExactType<EditableText>() !=
    null;

/// The line your caret is on, in the field that has it; null while you write
/// in none, or before it has a caret.
({RenderBox field, Rect line})? caretLine() {
  final field = FocusManager.instance.primaryFocus?.context
      ?.findAncestorStateOfType<EditableTextState>()
      ?.renderEditable;
  final selection = field?.selection;
  if (field == null || !field.hasSize || selection == null) return null;
  return selection.isValid
      ? (field: field, line: field.getLocalRectForCaret(selection.extent))
      : null;
}

/// Does what Ctrl+` does in the window ([Keys.terminal]): from the chat it
/// shows, opens its agent's live terminal, as Agent's terminal in its menu
/// does (A124); from that terminal's view, with the keys anywhere but in
/// the terminal, which gives them back itself, goes back to the chat, as
/// ‹ Chat does (L366). Nothing while the window shows no chat, or its
/// agent has no terminal.
void terminalKeyHere(WidgetRef ref) {
  if (ref.read(panelOwnerProvider) case final ChatId id) {
    if (ref.read(openScreenProvider) == id) {
      ref.read(openScreenProvider.notifier).close();
      return;
    }
    final chat = ref
        .read(chatsProvider)
        .value
        ?.where((each) => each.id == id)
        .firstOrNull;
    if (chat == null || !hasLiveTerminal(chat)) return;
    ref.read(chatActionsProvider).terminal(id);
  }
}

/// Does what Ctrl+Shift+` does in the window ([Keys.newTerminal]): starts
/// a terminal of yours in the chat it shows, as New terminal in its menu
/// does, its door's panel opened to it and its view taking the keys.
/// Nothing while the window shows no chat, or an archived one.
void newTerminalHere(WidgetRef ref) {
  if (ref.read(panelOwnerProvider) case final ChatId id) {
    final chat = ref
        .read(chatsProvider)
        .value
        ?.where((each) => each.id == id)
        .firstOrNull;
    if (chat == null || chat.archived) return;
    ref.read(chatActionsProvider).newTerminal(id);
  }
}

/// Goes through the door to [kind] in the chat the window shows, as a click
/// on it does, your place kept ([SidePanelNotifier.door]); nothing while
/// the chat has no such door yet, or the window shows no chat.
void openDoor(WidgetRef ref, PanelKind kind) {
  if (ref.read(panelOwnerProvider) case final ChatId chat) {
    if (ref.read(chatDoorProvider((chat, kind))) == null) return;
    ref.read(sidePanelProvider.notifier).door(chat, kind);
  }
}

/// Where Ctrl+F looks: in the side that has the window, else in the one you last
/// acted in.
ActedIn findsWithin(WidgetRef ref) {
  final panel = ref.read(sidePanelProvider);
  if (panel.whole) return ActedIn.panel;
  if (panel.fillsWindow) return ActedIn.lane;
  return switch (ref.read(actedInProvider)) {
    // Threads, which shares the panel now.
    ActedIn.lane when !panel.laneOpen => ActedIn.panel,
    final acted => acted,
  };
}

/// Does what Ctrl+F does in the window ([Keys.find]; A550; design page 129):
/// opens the rail's Find once you clicked in the rail ([findInRail]), or that of
/// a page or a subagent's run you last clicked in ([FindKeys.opened]; A756,
/// A766), else the Find of the chat
/// it shows, over what its panel held; but where you last
/// acted in the panel or in Threads' lane, or it has the window, and it shows a
/// list with a Find of its own, puts the cursor in that one, as in any other
/// list ([actedInProvider]; doors/p1 A).
void findHere(WidgetRef ref) {
  ref.read(keysAsksProvider).close();
  if (findInRail(ref) || FindKeys.opened()) return;
  final panel = ref.read(sidePanelProvider);
  final within = findsWithin(ref);
  if (ref.read(panelOwnerProvider) case final ChatId chat
      when ref.read(openScreenProvider) != chat &&
          (within == ActedIn.chat ||
              // The chat's Find in the panel, not Threads beside it.
              within == ActedIn.panel && panel.findShown == chat ||
              !FindKeys.showsIn(within)) &&
          (!ref.read(phoneFrameProvider).stands ||
              ref.read(phoneTopProvider).place.$1 == PlaceKind.chat)) {
    ref.read(phoneFrameProvider).closeOver();
    ref.read(sidePanelProvider.notifier).openFind(chat);
    return;
  }
  FindKeys.find(within: within);
}

/// The window's keys, wherever the focus is under [child]: a new chat, Find,
/// Rename, the three doors, a new page, the agent's live terminal, Send notes,
/// Ctrl+Tab, whose chats opened it keeps from the window's first frame
/// ([chatsOpenedProvider]), the theme's next and Keys' sheet ([Keys.showKeys];
/// A394), and a live page's while one shows in the panel ([liveBindings]); in
/// the phone's frame Alt+Left goes back ([backHere]); and on the phone and a
/// tablet, with a keyboard attached, those alone that work there ([keyWorks];
/// A660). Keys' sheet opens from here ([KeysDoor]), in either frame. What has
/// the focus takes a key first, and a field takes none of these as a character.
/// The focus a field gives up, as a click away from it does, stays under it, in
/// a scope of its own, for a key to be heard wherever you clicked. The note
/// dialog's key is its own, in every layout ([QuickNoteCorner]), and Escape's
/// order hears Escape ([EscapeKeys]).
class WindowKeys extends ConsumerWidget {
  const WindowKeys({super.key, required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final live = ref.watch(livePageShownProvider);
    // The chats opened, kept from the window's first frame for Ctrl+Tab.
    ref.watch(chatsOpenedProvider.notifier);
    final bindings = <ShortcutActivator, VoidCallback>{
      Keys.newChat: () => windowKey(ref, SiteKey.newChat),
      Keys.find: () => findHere(ref),
      Keys.findChat: () => windowKey(ref, SiteKey.findChat),
      Keys.rename: () => windowKey(ref, SiteKey.rename),
      Keys.pages: () => windowKey(ref, SiteKey.pages),
      Keys.decisions: () => windowKey(ref, SiteKey.decisions),
      Keys.threads: () => windowKey(ref, SiteKey.threads),
      Keys.code: () => windowKey(ref, SiteKey.codeDoor),
      Keys.newPage: () => windowKey(ref, SiteKey.newPage),
      Keys.terminal: () => windowKey(ref, SiteKey.terminal),
      Keys.newTerminal: () => windowKey(ref, SiteKey.newTerminal),
      Keys.sendNotes: () => sendNotesHere(ref),
      Keys.olderChat: () => windowKey(ref, SiteKey.olderChat),
      Keys.newerChat: () => windowKey(ref, SiteKey.newerChat),
      Keys.theme: () => windowKey(ref, SiteKey.theme),
      Keys.showKeys: () => windowKey(ref, SiteKey.keys),
      if (FormFactor.of(context) == FormFactor.phone)
        Keys.back: () => backHere(ref),
      // A web page's own go before: its Alt+Left goes back in it first.
      if (live != null) ...liveBindings(ref, live),
    };
    return CallbackShortcuts(
      bindings: {
        for (final MapEntry(key: key, value: does) in bindings.entries)
          if (keyWorks(ref, key)) key: does,
      },
      child: FocusScope(
        autofocus: true,
        // Keys' sheet opens over the window in either frame, a window
        // narrowed to the phone's too, whose status bar it doesn't hold.
        child: Stack(
          fit: StackFit.passthrough,
          children: [child, const KeysDoor()],
        ),
      ),
    );
  }
}
