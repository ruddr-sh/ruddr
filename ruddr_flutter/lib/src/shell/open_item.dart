import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../model/chat.dart';
import '../model/decision.dart';
import '../model/page.dart';
import '../theme/form_factor.dart';
import 'decisions_state.dart';
import 'open_chat.dart';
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
/// in the chat's place; none on the phone, which draws no page.
final pageOverChatProvider = Provider.family<PageId?, DecisionShows>(
  (ref, shows) => switch (shows) {
    DecisionShows.ownScreen => null,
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
/// and so the page over it. A page's question opens its page, the question
/// beside it, on the desktop ([SidePanelNotifier.open]).
void openItem(
  WidgetRef ref,
  ChatId chat, {
  DecisionId? decision,
  required DecisionShows shows,
}) {
  if (shows == DecisionShows.ownScreen) {
    final screen = ref.read(phoneDecisionProvider.notifier);
    if (decision != null) return screen.open(decision);
    screen.close();
    ref.read(openChatIdProvider.notifier).open(chat, fromRail: true);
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
