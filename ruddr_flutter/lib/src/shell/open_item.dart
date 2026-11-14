import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/misc.dart' show ProviderListenable;

import '../backend/backend.dart';
import '../model/chat.dart';
import '../model/decision.dart';
import '../model/page.dart';
import '../theme/form_factor.dart';
import 'decisions_state.dart';
import 'open_chat.dart';
import 'pages_state.dart';
import 'phone_decision.dart';
import 'side_panel.dart';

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
    DecisionShows.ownScreen => ref.watch(phoneDecisionProvider),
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
/// and so the page over it, its panel's (A60). A page's question opens its
/// page, the question beside it, on the desktop ([SidePanelNotifier.open]),
/// and on the phone the page full screen ([openOnPhone]), each in [chat]'s
/// panel.
void openItem(
  WidgetRef ref,
  ChatId chat, {
  DecisionId? decision,
  required DecisionShows shows,
}) {
  if (shows == DecisionShows.ownScreen) {
    final screen = ref.read(phoneDecisionProvider.notifier);
    if (decision != null) return openOnPhone(ref, decision, chat: chat);
    screen.close();
    ref.read(openChatIdProvider.notifier).open(chat, fromRail: true);
    // So does a page over it, or the chat's pages or decisions.
    if (ref.read(pageOverChatProvider(shows)) != null ||
        ref.read(sidePanelProvider).pagesShown != null ||
        ref.read(sidePanelProvider).decisionsShown != null) {
      ref.read(sidePanelProvider.notifier).close();
    }
    return;
  }
  ref.read(openChatIdProvider.notifier).open(chat, fromRail: true);
  final panel = ref.read(sidePanelProvider.notifier);
  if (decision != null) {
    panel.open(decision);
  } else if (ref.read(decisionOverChatProvider(shows)) != null ||
      ref.read(pageOverChatProvider(shows)) != null) {
    panel.close();
  }
}

/// Opens decision [id] on the phone, on its own screen (A39's answers), over
/// the open chat's decisions and the chat, which Back goes up to (A79), a
/// page it opened over going under Pages; a
/// page's question opens its page full screen instead, at the question's
/// element, ringed, with its threads up in the sheet (L56), whose row
/// opens the question on its own screen. The page is the side panel's of
/// the chat it shows over: [chat], opened under it, as a Needs you row or
/// a call names it, as the desktop opens it in [chat]'s panel (A60), or
/// else the chat open; so is the list under a decision.
void openOnPhone(WidgetRef ref, DecisionId id, {ChatId? chat}) =>
    openOnPhoneWith(ref.read, id, chat: chat);

/// [openOnPhone], reading with [read], as a container's once what asked for
/// it has gone, as a sheet that closed.
void openOnPhoneWith(
  T Function<T>(ProviderListenable<T> provider) read,
  DecisionId id, {
  ChatId? chat,
}) {
  final screen = read(phoneDecisionProvider.notifier);
  final decision = read(
    decisionsProvider,
  ).value?.where((each) => each.id == id).firstOrNull;
  final pages = read(agentPagesProvider).value;
  if (decision != null &&
      pages != null &&
      pageOfQuestion(pages, decision) != null) {
    screen.close();
    if (chat != null) {
      read(openChatIdProvider.notifier).open(chat, fromRail: true);
    }
    read(sidePanelProvider.notifier).open(id);
    return;
  }
  // Back goes up to the chat's decisions and then to the chat, however it
  // opened (navigation.md, *‹ goes up one level*; A79): the chat a Needs
  // you row or a call names opens under it, and the list of the chat open
  // under the decision, unless the list it was picked from is there; over
  // a page, in the page's place, which Pages keeps.
  if (chat != null) {
    read(openChatIdProvider.notifier).open(chat, fromRail: true);
  }
  final panel = read(sidePanelProvider);
  if (read(panelOwnerProvider) case final ChatId open
      when panel.decisionsShown == null) {
    if (decisionsBackOf(panel, open) case final list?) {
      read(sidePanelProvider.notifier).listDecisions(list);
    }
  }
  screen.open(id);
}
