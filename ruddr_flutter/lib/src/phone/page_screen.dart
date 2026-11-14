import 'package:flutter/widgets.dart';
import 'package:hooks_riverpod/hooks_riverpod.dart';

import '../backend/backend.dart';
import '../model/chat.dart';
import '../model/page.dart';
import '../shell/chat_pages.dart';
import '../shell/decisions_state.dart';
import '../shell/page_pane.dart';
import '../shell/phone_decision.dart';
import '../shell/project_decisions.dart';
import '../theme/palette.dart';
import '../theme/tokens.dart';
import 'app_bar.dart';

// A page on the phone (design page 9 v3, *Phone*; L56): the chat's pages,
// from its app bar's Pages, and a page full screen, from its card, one of
// its questions, or that list; and the chat's decisions, from its app bar's
// Decisions (navigation.md, *The phone*). What they show is the side
// panel's, as on the desktop: the window narrowing to the phone's width
// shows the page it held, and widening it docks it again.

/// The chat whose pages the phone lists, from its app bar's Pages, or lists
/// under the page picked from them, as [panel] holds them: none for a web
/// page by its address, which the phone opens in a Chrome tab instead. A
/// page opened anywhere else stands over its chat's all the same
/// ([pagesBackOf]; A79).
ChatId? pagesListedOn(SidePanel panel) =>
    panel.shows == PanelKind.pages && panel.webPage == null
    ? panel.pagesOf
    : null;

/// The chat whose decisions the phone lists, from its app bar's Decisions,
/// as [panel] holds them (navigation.md, *The phone*).
ChatId? decisionsListedOn(SidePanel panel) => panel.decisionsShown;

/// A chat's pages on the phone, over its chat ([ListScreen]): the desktop's
/// list, the chat's own and then its project's others, in the phone's own
/// style, which the style button in its bar turns (design page 15); a pick
/// opens the page full screen over it, which ← brings back here.
class PagesScreen extends ConsumerWidget {
  const PagesScreen({super.key, required this.chat});

  final ChatId chat;

  @override
  Widget build(BuildContext context, WidgetRef ref) => ListScreen(
    title: PanelKind.pages.label,
    detail: _nameOf(ref, chat),
    actions: const [PagesStyleButton()],
    child: ChatPagesList(chat: chat),
  );
}

/// A chat's decisions on the phone, over its chat ([ListScreen]): the
/// desktop's list (navigation.md, *The phone*); a pick opens the decision
/// on its own screen over it, and a page's question its page, full screen.
class DecisionsScreen extends ConsumerWidget {
  const DecisionsScreen({super.key, required this.chat});

  final ChatId chat;

  @override
  Widget build(BuildContext context, WidgetRef ref) => ListScreen(
    title: PanelKind.decisions.label,
    detail: _nameOf(ref, chat),
    child: ChatDecisions(chat: chat),
  );
}

/// [chat]'s name, as the list of chats has it; null while it lists none.
String? _nameOf(WidgetRef ref, ChatId chat) => ref.watch(
  chatsProvider.select(
    (chats) => chats.value?.where((each) => each.id == chat).firstOrNull?.name,
  ),
);

/// A list on the phone, over what opened it: one of a chat's, behind its
/// door in the chat's app bar, or one of a project's views, from Projects.
/// The app bar, with ← and [title] over [detail], what it is of, muted, and
/// [actions] at its end; then [child], the list, which ends at the
/// keyboard's top while it is up, as a chat's screen and a decision's do,
/// so that what you write there scrolls into sight.
class ListScreen extends StatelessWidget {
  const ListScreen({
    super.key,
    required this.title,
    required this.detail,
    this.actions = const [],
    required this.child,
  });

  final String title;

  /// What it is of, such as the chat's name; none while it isn't known.
  final String? detail;

  final List<Widget> actions;
  final Widget child;

  /// The type size of the app bar's first line (`.ab-t b`).
  static const _titleSize = 16.0;

  @override
  Widget build(BuildContext context) {
    final palette = Palette.of(context);
    final detail = this.detail;
    return Padding(
      padding: EdgeInsets.only(bottom: MediaQuery.viewInsetsOf(context).bottom),
      child: Column(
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
                    title,
                    style: TextStyle(
                      fontSize: _titleSize,
                      fontWeight: FontWeight.w600,
                      height: 1.25,
                      color: palette.ink,
                    ),
                  ),
                  if (detail != null)
                    Text(
                      detail,
                      style: TextStyle(
                        fontSize: FontSizes.s,
                        height: 1.25,
                        color: palette.ink3,
                      ),
                    ),
                ],
              ),
            ),
            actions: actions,
          ),
          Container(height: 1, color: palette.line),
          Expanded(child: child),
        ],
      ),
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
