import 'dart:math' as math;
import 'dart:ui' show lerpDouble;

import 'package:flutter/widgets.dart';
import 'package:flutter_hooks/flutter_hooks.dart';
import 'package:hooks_riverpod/hooks_riverpod.dart';

import '../backend/backend.dart';
import '../model/chat.dart';
import '../model/page.dart';
import '../shell/chat_pages.dart';
import '../shell/decisions_state.dart';
import '../shell/find_field.dart';
import '../shell/on_its_way.dart' show ViewReading, WaitsFor;
import '../shell/page_pane.dart';
import '../shell/pages_state.dart' show agentPageProvider;
import '../shell/phone_decision.dart';
import '../shell/project_decisions.dart';
import '../shell/review_pane.dart';
import '../shell/web_page_pane.dart' show NewPageAsked, NewPageButton;
import '../theme/motion.dart';
import '../theme/palette.dart';
import 'app_bar.dart';

// A page on the phone (design page 9 v3, *Phone*; L56): the chat's pages,
// from its app bar's Pages, and a page full screen, from its card, one of
// its questions, or that list; and the chat's decisions, from its app bar's
// Decisions (navigation.md, *The phone*). What they show is the side
// panel's, as on the desktop: the window narrowing to the phone's width
// shows the page it held, and widening it docks it again.

/// The chat whose pages the phone lists, from its app bar's Pages, or lists
/// under the page picked from them, as [panel] holds them: none while it
/// holds a web page by its address. A page or a live page opened anywhere
/// else stands over its chat's all the same ([pagesBackOf]; A79, A93).
ChatId? pagesListedOn(SidePanel panel) =>
    panel.shows == PanelKind.pages && panel.webPage == null
    ? panel.pagesOf
    : null;

/// The chat a new page is asked for in alone, as [panel] holds it, whose
/// screen the phone shows over the chat's pages or the chat
/// ([SidePanel.newPageOf]; [NewPageAsked.overPages]; A114).
ChatId? newPageOn(SidePanel panel) =>
    panel.shows == PanelKind.pages ? panel.newPageOf : null;

/// The chat whose decisions the phone lists, from its app bar's Decisions,
/// as [panel] holds them (navigation.md, *The phone*).
ChatId? decisionsListedOn(SidePanel panel) => panel.decisionsShown;

/// A chat's pages on the phone, over its chat ([ListScreen]): the desktop's
/// list, the chat's own and then its project's others, in the phone's own
/// style, which the style button in its bar turns (design page 15), Find
/// before it (L155), and + beside Find, which asks for a new page on a
/// screen of its own over it, as Ctrl+T does on the desktop (design page
/// 23, The phone); a pick opens the page full screen over it, which ←
/// brings back here.
class PagesScreen extends ConsumerWidget {
  const PagesScreen({super.key, required this.chat});

  final ChatId chat;

  @override
  Widget build(BuildContext context, WidgetRef ref) => ListScreen(
    title: PanelKind.pages.label,
    detail: _nameOf(ref, chat),
    find: PagesFind(chat: chat),
    actions: [
      NewPageButton(chat: chat),
      const PagesStyleButton(),
    ],
    child: ChatPagesList(chat: chat),
  );
}

/// A chat's decisions on the phone, over its chat ([ListScreen]): the
/// desktop's list (navigation.md, *The phone*), Find in its app bar, as the
/// phone's Pages has its ([ChatDecisionsFind]; navigation.md, *Doors,
/// menus and keys*, rule 4); a pick opens the decision on its own screen
/// over it, and a page's question its page, full screen.
class DecisionsScreen extends ConsumerWidget {
  const DecisionsScreen({super.key, required this.chat});

  final ChatId chat;

  @override
  Widget build(BuildContext context, WidgetRef ref) => ListScreen(
    title: PanelKind.decisions.label,
    detail: _nameOf(ref, chat),
    find: ChatDecisionsFind(chat: chat),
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
/// The app bar, with ← and [title] over [detail], what it is of, muted, its
/// [find] and [actions] at its end; then [child], the list, which ends at
/// the keyboard's top while it is up, as a chat's screen and a decision's
/// do, so that what you write there scrolls into sight.
class ListScreen extends HookWidget {
  const ListScreen({
    super.key,
    required this.title,
    required this.detail,
    this.leading,
    this.find,
    this.actions = const [],
    this.named,
    this.detailed,
    required this.child,
  });

  final String title;

  /// What stands in its title's place, in the title's type
  /// ([PhoneBarTitle.named]).
  final Widget Function(TextStyle style)? named;

  /// What stands in [detail]'s place, in its type
  /// ([PhoneBarTitle.detailed]).
  final Widget Function(TextStyle style)? detailed;

  /// What it is of, such as the chat's name; none while it isn't known.
  final String? detail;

  /// What stands before its title, as the Overview's dot (A94).
  final Widget? leading;

  /// Its Find, before [actions]: half the room the title has at the most,
  /// and all of it while it holds words or has the keyboard, the title going
  /// as it widens and coming back as it narrows (L155).
  final Widget? find;

  final List<Widget> actions;
  final Widget child;

  /// What stands between the title and [find].
  static const _gap = 8.0;

  @override
  Widget build(BuildContext context) {
    final palette = Palette.of(context);
    final motion = Motion.of(context);
    final written = useState(false);
    final focused = useState(false);
    final holds = useCallback((bool now) {
      if (context.mounted) written.value = now;
    }, const []);
    final keyboard = MediaQuery.viewInsetsOf(context).bottom > 0;
    final widens = written.value || (focused.value && keyboard);
    final words = PhoneBarTitle(
      title: this.title,
      detail: detail,
      named: named,
      detailed: detailed,
    );
    final title = switch (leading) {
      final leading? => Row(
        children: [
          leading,
          const SizedBox(width: 8),
          Expanded(child: words),
        ],
      ),
      null => words,
    };
    final find = this.find;
    return Padding(
      padding: EdgeInsets.only(bottom: MediaQuery.viewInsetsOf(context).bottom),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          PhoneAppBar(
            onBack: () => Navigator.of(context).maybePop(),
            title: switch (find) {
              null => title,
              final find => LayoutBuilder(
                builder: (context, room) {
                  final whole = room.maxWidth;
                  final resting = FindField.besideTitle(whole - _gap);
                  return TweenAnimationBuilder<double>(
                    tween: Tween(end: widens ? 1 : 0),
                    duration: motion.medium,
                    curve: Motion.curve,
                    builder: (context, t, find) {
                      final findWidth = lerpDouble(resting, whole, t)!;
                      final gap = _gap * (1 - t);
                      return Row(
                        children: [
                          SizedBox(
                            width: math.max(0, whole - findWidth - gap),
                            child: ClipRect(
                              child: Opacity(opacity: 1 - t, child: title),
                            ),
                          ),
                          SizedBox(width: gap),
                          SizedBox(width: findWidth, child: find),
                        ],
                      );
                    },
                    child: FindHolder(
                      holds: holds,
                      child: Focus(
                        canRequestFocus: false,
                        skipTraversal: true,
                        onFocusChange: (now) {
                          if (context.mounted) focused.value = now;
                        },
                        child: find,
                      ),
                    ),
                  );
                },
              ),
            },
            actions: actions,
          ),
          Container(height: 1, color: palette.line),
          Expanded(child: child),
        ],
      ),
    );
  }
}

/// A review the server is opening for [chat], on the phone, full screen,
/// as the side panel holds it ([SidePanel.reviewing]; A132): ←, the chat's
/// name, and its face where the review will stand, once it has been on
/// its way a while (loading.md). The review takes its place as it opens.
class ReviewOnItsWayScreen extends ConsumerWidget {
  const ReviewOnItsWayScreen({super.key, required this.chat});

  final ChatId chat;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final row = ref.watch(
      chatsProvider.select(
        (chats) => chats.value?.where((each) => each.id == chat).firstOrNull,
      ),
    );
    return ListScreen(
      title: row?.name ?? '',
      detail: null,
      child: WaitsFor(
        wait: const ViewReading('Reading the review'),
        chat: row,
        builder: (_) => const SizedBox(),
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
    // A review is a page of its chat on the phone too (A103), its list and
    // its code in its own pane, its threads in the page's sheet.
    if (ref.watch(
      agentPageProvider(page).select((row) => row?.review ?? false),
    )) {
      return ReviewPane(
        key: ValueKey(page),
        page: page,
        expanded: false,
        threads: panel.pageThreads,
        shows: panel.pageShows,
        goes: panel.pageGoes,
        active: decision == null,
      );
    }
    return PagePane(
      key: ValueKey(page),
      page: page,
      expanded: false,
      shows: panel.pageShows,
      goes: panel.pageGoes,
      active: decision == null,
      spot: panel.spot,
      owner: ref.watch(panelOwnerProvider),
    );
  }
}
