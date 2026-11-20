import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../model/chat.dart';
import '../theme/form_factor.dart';
import '../widgets/escape_order.dart';
import 'chat_doors.dart';
import 'chat_menu.dart' show renameAskProvider;
import 'chat_threads.dart' show threadRenameAskProvider;
import 'project_rename.dart' show projectRenameAskProvider;
import 'rail_state.dart' show ProjectPage, openPageProvider;
import 'decisions_state.dart';
import 'find_field.dart';
import 'live_pages.dart';
import 'new_chat.dart';
import 'page_web.dart';
import 'quick_note.dart';
import 'web_page_pane.dart';

// The window's keys on the desktop (navigation.md, *Doors, menus and keys*,
// rule 5, and *Keys for what's used most*; doors/p1 A): each works wherever
// the focus is in the chat, the composer and a note's box included, and from
// inside a page's view, which hands it on ([SiteKey]); each is named where
// you'd look, by `keyName`.

/// The app's keys on the desktop, as each is pressed, and named by
/// `keyName` in its control's tip, beside its menu item, or where it acts.
abstract final class Keys {
  /// New chat, as the rail's + offers it.
  static const newChat = SingleActivator(
    LogicalKeyboardKey.keyN,
    control: true,
  );

  /// The cursor in the Find of the list showing ([FindKeys]).
  static const find = SingleActivator(LogicalKeyboardKey.keyF, control: true);

  /// The rename field of what's open: a thread open in the panel, else the
  /// project whose Overview shows, else the chat.
  static const rename = SingleActivator(LogicalKeyboardKey.f2);

  /// The chat's three doors, in their order.
  static const pages = SingleActivator(
    LogicalKeyboardKey.digit1,
    control: true,
  );
  static const decisions = SingleActivator(
    LogicalKeyboardKey.digit2,
    control: true,
  );
  static const threads = SingleActivator(
    LogicalKeyboardKey.digit3,
    control: true,
  );

  /// A new page, from anywhere in the chat (A109).
  static const newPage = SingleActivator(
    LogicalKeyboardKey.keyT,
    control: true,
  );

  /// The note dialog, in every layout (design page 20).
  static const newNote = SingleActivator(
    LogicalKeyboardKey.keyN,
    control: true,
    shift: true,
  );

  /// A live page's, while it shows in the panel (live.md, *Its head*): its
  /// address, closing it, loading it again, back and forward.
  static const address = SingleActivator(
    LogicalKeyboardKey.keyL,
    control: true,
  );
  static const close = SingleActivator(LogicalKeyboardKey.keyW, control: true);
  static const reload = SingleActivator(LogicalKeyboardKey.keyR, control: true);
  static const back = SingleActivator(LogicalKeyboardKey.arrowLeft, alt: true);
  static const forward = SingleActivator(
    LogicalKeyboardKey.arrowRight,
    alt: true,
  );

  /// The composer's: staging, or with nothing written bringing the newest
  /// staged back (chat.md), and editing what you queued.
  static const stage = SingleActivator(LogicalKeyboardKey.keyS, control: true);
  static const editQueued = SingleActivator(LogicalKeyboardKey.arrowUp);

  /// Sending now: Interrupt and send from the composer, Keep in the note
  /// dialog (chat.md).
  static const sendNow = SingleActivator(
    LogicalKeyboardKey.enter,
    control: true,
  );

  /// The review's: marking a change and going to the next, and a name's
  /// definition (review.md; A102).
  static const markAndGo = SingleActivator(LogicalKeyboardKey.space);
  static const definition = SingleActivator(LogicalKeyboardKey.f12);
}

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
/// only its view hands on, are its head's ([liveKey]).
void windowKey(WidgetRef ref, SiteKey key) {
  switch (key) {
    case SiteKey.escape:
      EscapeOrder.take();
    case SiteKey.newNote:
      ref.read(quickNoteAskProvider.notifier).ask();
    case SiteKey.newChat:
      ref.read(newChatProvider.notifier).open();
    case SiteKey.rename:
      renameWhatsOpen(ref);
    case SiteKey.pages:
      openDoor(ref, PanelKind.pages);
    case SiteKey.decisions:
      openDoor(ref, PanelKind.decisions);
    case SiteKey.threads:
      openDoor(ref, PanelKind.threads);
    case SiteKey.newPage:
      askNewPageHere(ref);
    case SiteKey.address || SiteKey.close:
      if (ref.read(livePageShownProvider) case final page?) {
        liveKey(ref, page, key);
      }
  }
}

/// Opens the rename field of what's open, as F2 does: the thread the panel
/// shows open, whole in its card or given the panel, else a new chat's
/// name (L178), else the project whose Overview the window shows (A111),
/// else the chat it shows; with none, nothing.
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
    ref.read(renameAskProvider.notifier).ask(chat);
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

/// Whether the window's keys work where [context] is ([WindowKeys]): on the
/// desktop in either frame, a window narrowed to the phone's included, and
/// on an Android screen as big as a desktop's window; not in the phone's
/// own frame, which names no key.
bool windowKeysWork(BuildContext context, WidgetRef ref) =>
    !ref.read(onPhoneProvider) || FormFactor.of(context) == FormFactor.desktop;

/// The window's keys on the desktop, wherever the focus is under [child]:
/// a new chat, Find, Rename, the three doors and a new page, and a live
/// page's while one shows in the panel ([liveBindings]). What has the focus
/// takes a key first, and a field takes none of these as a character. The
/// focus a field gives up, as a click away from it does, stays under it, in
/// a scope of its own, for a key to be heard wherever you clicked. The note
/// dialog's key is its own, in every layout ([QuickNoteCorner]), and
/// Escape's order hears Escape ([EscapeKeys]).
class WindowKeys extends ConsumerWidget {
  const WindowKeys({super.key, required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final live = ref.watch(livePageShownProvider);
    return CallbackShortcuts(
      bindings: {
        Keys.newChat: () => windowKey(ref, SiteKey.newChat),
        Keys.find: FindKeys.find,
        Keys.rename: () => windowKey(ref, SiteKey.rename),
        Keys.pages: () => windowKey(ref, SiteKey.pages),
        Keys.decisions: () => windowKey(ref, SiteKey.decisions),
        Keys.threads: () => windowKey(ref, SiteKey.threads),
        Keys.newPage: () => windowKey(ref, SiteKey.newPage),
        if (live != null) ...liveBindings(ref, live),
      },
      child: FocusScope(autofocus: true, child: child),
    );
  }
}
