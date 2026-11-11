import 'package:flutter/widgets.dart';
import 'package:hooks_riverpod/hooks_riverpod.dart';

import '../backend/backend.dart';
import '../model/chat.dart';
import '../model/page.dart';
import '../shell/chat_pages.dart';
import '../shell/decisions_state.dart';
import '../shell/page_pane.dart';
import '../shell/phone_decision.dart';
import '../theme/palette.dart';
import '../theme/tokens.dart';
import 'app_bar.dart';

// A page on the phone (design page 9 v3, *Phone*; L56): the chat's pages,
// from its app bar's ⋮, and a page full screen, from its card, one of its
// questions, or that list. What they show is the side panel's, as on the
// desktop: the window narrowing to the phone's width shows the page it
// held, and widening it docks it again.

/// The chat whose pages the phone lists, from its app bar's ⋮, or lists
/// under the page picked from them, as [panel] holds them: none for a web
/// page by its address, which the phone opens in a Chrome tab instead.
ChatId? pagesListedOn(SidePanel panel) =>
    panel.shows == PanelTab.artifacts && panel.webPage == null
    ? panel.pagesOf
    : null;

/// A chat's pages on the phone, over its chat: the app bar, with ← and
/// Pages over the chat's name, muted, then the desktop's list, the chat's
/// own and then its project's others; a pick opens the page full screen
/// over it, which ← brings back here.
class PagesScreen extends ConsumerWidget {
  const PagesScreen({super.key, required this.chat});

  final ChatId chat;

  /// The type size of the app bar's first line (`.ab-t b`).
  static const _titleSize = 16.0;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final palette = Palette.of(context);
    final name = ref.watch(
      chatsProvider.select(
        (chats) =>
            chats.value?.where((each) => each.id == chat).firstOrNull?.name,
      ),
    );
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        PhoneAppBar(
          onBack: () => Navigator.of(context).maybePop(),
          title: DefaultTextStyle.merge(
            maxLines: 1,
            softWrap: false,
            overflow: TextOverflow.ellipsis,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Pages',
                  style: TextStyle(
                    fontSize: _titleSize,
                    fontWeight: FontWeight.w600,
                    height: 1.25,
                    color: palette.ink,
                  ),
                ),
                if (name != null)
                  Text(
                    name,
                    style: TextStyle(
                      fontSize: FontSizes.s,
                      height: 1.25,
                      color: palette.ink3,
                    ),
                  ),
              ],
            ),
          ),
        ),
        Container(height: 1, color: palette.line),
        Expanded(child: ChatPagesList(chat: chat)),
      ],
    );
  }
}

/// Page [page] on the phone, full screen, as the side panel holds it:
/// what it shows, where it goes, and where it opens. It shows while no
/// decision is over it.
class PageScreen extends ConsumerWidget {
  const PageScreen({super.key, required this.page});

  final PageId page;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final panel = ref.watch(sidePanelProvider);
    final decision = ref.watch(phoneDecisionProvider);
    return PagePane(
      key: ValueKey(page),
      page: page,
      expanded: false,
      shows: panel.pageShows,
      goes: panel.pageGoes,
      active: decision == null,
      spot: panel.spot,
    );
  }
}
