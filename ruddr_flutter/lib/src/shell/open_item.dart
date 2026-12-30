import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../model/call.dart';
import '../model/chat.dart';
import '../model/chat_thread.dart';
import '../model/decision.dart';
import '../model/page.dart';
import '../theme/form_factor.dart';
import 'bring_in.dart' show bringInProvider;
import 'decisions_state.dart';
import 'new_chat.dart' show newChatProvider;
import 'open_chat.dart';
import 'phone_line.dart';
import 'rail_state.dart' show railProvider;
import 'roles_view.dart' show rolesViewProvider;
import 'side_panel.dart';
import 'trail.dart';
import 'web_page_pane.dart' show liveNewPageProvider;

/// Where a window shows a decision you open: on the phone, on its own
/// screen (A39's answers); on a desktop's, in the side panel, beside the
/// chat in a window that holds the rail, the panel and the chat's least
/// ([WindowBody.besideIn]), and in the chat's place, the rail kept, in a
/// narrower one (decisions-app.md, A36's answer 4).
enum DecisionShows {
  ownScreen,
  besideChat,
  inChatsPlace;

  /// Where [context]'s window shows a decision you open, at the rail's and
  /// the panel's widths, which [ref] watches.
  static DecisionShows of(BuildContext context, WidgetRef ref) =>
      switch (FormFactor.of(context)) {
        FormFactor.phone => ownScreen,
        FormFactor.desktop =>
          WindowBody.besideIn(context, ref.watch(sideWidthsProvider))
              ? besideChat
              : inChatsPlace,
      };
}

/// The decision over the chat, in a window that shows decisions as [shows]
/// says: on the phone, the one on its own screen; on a desktop's, the side
/// panel's while its tab shows, expanded over the window, or docked in the
/// chat's place.
final decisionOverChatProvider = Provider.family<DecisionId?, DecisionShows>(
  (ref, shows) => switch (shows) {
    DecisionShows.ownScreen => ref.watch(sidePanelProvider).decisionShown,
    DecisionShows.inChatsPlace => ref.watch(sidePanelProvider).decisionShown,
    DecisionShows.besideChat => switch (ref.watch(sidePanelProvider)) {
      SidePanel(expanded: true, :final decisionShown) => decisionShown,
      _ => null,
    },
  },
);

/// The page over the chat, in a window that shows decisions as [shows]
/// says: the side panel's while its tab shows, given the window, or docked
/// in the chat's place; on the phone, the one on its own screen (L56).
final pageOverChatProvider = Provider.family<PageId?, DecisionShows>(
  (ref, shows) => switch (shows) {
    DecisionShows.ownScreen => ref.watch(sidePanelProvider).pageShown,
    DecisionShows.inChatsPlace => ref.watch(sidePanelProvider).pageShown,
    DecisionShows.besideChat => switch (ref.watch(sidePanelProvider)) {
      SidePanel(expanded: true, :final pageShown) => pageShown,
      _ => null,
    },
  },
);

/// Whether an issue stands over the chat, as [pageOverChatProvider] says of
/// a page (A752): on the phone its screen goes with the line's others
/// ([openItem]).
final issueOverChatProvider = Provider.family<bool, DecisionShows>(
  (ref, shows) => ref.watch(
    sidePanelProvider.select(
      (panel) =>
          panel.issueShown != null &&
          (panel.expanded || shows == DecisionShows.inChatsPlace),
    ),
  ),
);

/// Opens what a Needs you row or a call names, in a window that shows
/// decisions as [shows] says: [chat], where its card answers it, and its
/// [decision] when it has one, in the side panel (decisions-app.md, A36's
/// answer 8); on the phone, the decision itself, on its own screen (A39's
/// answers). As the rail's rows do, it puts you in the chat's composer on
/// the desktop.
///
/// Whatever it names shows (calls.md, A42's corrections): a chat's item
/// closes the decision over the chat, on its own screen on the phone, and
/// in the side panel on the desktop, expanded or docked in the chat's place,
/// and so the page or the issue over it, its panel's (A60). A page's question
/// opens its page, the question beside it, on the desktop
/// ([SidePanelNotifier.open]), and on the phone the page full screen
/// ([openOnPhone]), each in [chat]'s panel. An answer in its side [thread]
/// opens that thread beside it, on the phone over it (S834). One [called]
/// stands for its page's other questions too, and opens the page at the first
/// that waits for you (S874).
void openItem(
  WidgetRef ref,
  ChatId chat, {
  DecisionId? decision,
  ChatThreadId? thread,
  bool called = false,
  required DecisionShows shows,
}) {
  if (shows == DecisionShows.ownScreen) {
    // The line starts afresh (navigation.md, *One history holds where you
    // came from*): the chat over Home, whatever stood over it closed, then
    // its decision over the chat.
    ref.read(phoneLineProvider.notifier).afresh(() => _onItsThread(ref, chat));
    final panel = ref.read(sidePanelProvider.notifier);
    if (decision != null) panel.open(decision, called: called);
    if (thread != null) panel.openThread(chat, thread);
    return;
  }
  ref.read(openChatIdProvider.notifier).open(chat, fromRail: true);
  final panel = ref.read(sidePanelProvider.notifier);
  if (decision != null) {
    panel.open(decision, called: called);
  } else if (ref.read(decisionOverChatProvider(shows)) != null ||
      ref.read(pageOverChatProvider(shows)) != null ||
      ref.read(issueOverChatProvider(shows))) {
    panel.close();
  }
  if (thread != null) panel.openThread(chat, thread);
}

/// Opens what a call of [item] is about, as [openItem] does; one of no
/// chat, your PC's disk's (A536), opens Home, whose foot says what's wrong,
/// on the phone, the one place it's called. On the phone, each sheet and
/// question that stood open closes first, on Home and any screen, so that
/// none is there again as you go back, and so do Scan and Type it, which
/// would stand over what opens (A586); a sheet you open something from
/// yourself stays, for you to go back to.
void openCall(WidgetRef ref, CallItem item, {required DecisionShows shows}) {
  ref.read(phoneFrameProvider).closeOver();
  switch (item.chat) {
    case final chat?:
      openItem(
        ref,
        chat,
        decision: item.decision,
        thread: item.thread,
        called: true,
        shows: shows,
      );
    case null:
      openHome(ref);
  }
}

/// Leaves every place over Home: a decision, a new page, a new chat, a
/// chat, a project's view, Bring in, Roles and teams, and Home's panel. A
/// chat's panel stays as it was left, for the chat to open on (A54).
void openHome(WidgetRef ref) {
  ref.read(liveNewPageProvider.notifier).close();
  ref.read(newChatProvider.notifier).leave();
  ref.read(openChatIdProvider.notifier).close();
  ref.read(railProvider.notifier).leavePage();
  ref.read(bringInProvider.notifier).leave();
  ref.read(rolesViewProvider.notifier).leave();
  ref.read(sidePanelProvider.notifier).close();
  ref.read(phoneLineProvider.notifier).forget();
}

/// Opens [chat] on the phone on its thread, what its panel held closed.
void _onItsThread(WidgetRef ref, ChatId chat) {
  ref.read(openChatIdProvider.notifier).open(chat, fromRail: true);
  ref.read(sidePanelProvider.notifier).close();
}

/// Opens [chat] on its thread on the phone, over the screen that shows, which
/// Back goes back to, as a title that leads there does ([landOnCard]).
void openThreadOver(WidgetRef ref, ChatId chat) =>
    ref.read(phoneLineProvider.notifier).opening(() => _onItsThread(ref, chat));

/// Opens decision [id] from where [context] stands ([PlaceHere]), as its
/// card's Open decision or its row does: in the side panel, which on the
/// phone is a screen of its own over that place (decisions-app.md, A39's
/// answers), going back there either way ([trailProvider], [PhoneLine]); or
/// [from] another place, as the band of one your answer passed on from opens
/// it where that one was. A page's question opens its page (L56).
/// [atThread], it brings its thread's newest reply into sight, wherever it
/// shows already, as a chip of the chat's answers does (A236;
/// [SidePanelNotifier.open]).
void openDecisionHere(
  BuildContext context,
  WidgetRef ref,
  DecisionId id, {
  Place? from,
  bool atThread = false,
}) => ref
    .read(sidePanelProvider.notifier)
    .open(id, from: from ?? PlaceHere.of(context, ref), atThread: atThread);
