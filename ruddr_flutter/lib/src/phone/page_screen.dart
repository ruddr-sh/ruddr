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
import '../shell/on_show.dart';
import '../shell/page_pane.dart';
import '../shell/phone_decision.dart';
import '../shell/project_decisions.dart';
import '../shell/web_page_pane.dart' show NewPageAsked, NewPageButton;
import '../theme/motion.dart';
import '../theme/palette.dart';
import '../widgets/buttons.dart' show IconButtonGhost;
import '../widgets/glyph.dart' show Glyphs;
import '../widgets/over_keyboard.dart';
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
class ListScreen extends StatelessWidget {
  const ListScreen({
    super.key,
    required this.title,
    required this.detail,
    this.leading,
    this.find,
    this.findAsGlass = false,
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

  /// Whether its [find] stands as its glass beside its title until a tap
  /// opens it, as Issues', whose detail names a repository (design page
  /// 120; [FindBesideTitle.keepsWidth]).
  final bool findAsGlass;

  final List<Widget> actions;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    final palette = Palette.of(context);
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
    // The keyboard's steps lay it out again and build none of it (A178).
    return OverKeyboard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          PhoneAppBar(
            onBack: () => Navigator.of(context).maybePop(),
            title: switch (find) {
              null => title,
              final find => FindBesideTitle(
                title: title,
                find: find,
                keepsWidth: findAsGlass,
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

/// A phone app bar's [title] with its list's [find] after it, a list's
/// screen's ([ListScreen]) and Home's: Find half the room they share at the
/// most, and all of it while it holds words or has the keyboard, the title
/// going as it widens and coming back as it narrows (L155; L391). A title
/// that [keepsWidth], as Home's Chats and Projects, which can't end in …,
/// stands whole at rest, Find beside it as its glass alone, a head too
/// short for the field (L397; doors/p2 A, pin 4), in the room the glass
/// leaves it, which it shrinks to fit where it must (L513). A tap on the glass opens
/// the field across the bar, with the focus and the keyboard; empty, it
/// gives way to its glass again as the keyboard goes down or the focus
/// leaves. Any other title gives way to Find's half.
class FindBesideTitle extends HookWidget {
  const FindBesideTitle({
    super.key,
    required this.title,
    required this.find,
    this.keepsWidth = false,
  });

  final Widget title;
  final Widget find;

  /// Whether [title] keeps its own width at rest, Find standing beside it
  /// as its glass until it's tapped.
  final bool keepsWidth;

  /// What stands between the title and [find].
  static const _gap = 8.0;

  /// The glass Find stands as beside a title that [keepsWidth]: the bar's
  /// icon button, as its filter is.
  static const glassSide = 28.0;

  @override
  Widget build(BuildContext context) {
    final motion = Motion.of(context);
    final written = useState(false);
    final focused = useState(false);
    // The field's own nodes are under it, the words' among them.
    final field = useFocusNode(
      debugLabel: 'Find beside a title',
      canRequestFocus: false,
      skipTraversal: true,
    );
    // Whether the keyboard came up since Find took the focus, so that its
    // going down leaves an empty Find beside a title that keeps its width.
    final keyboardCame = useRef(false);
    final holds = useCallback((bool now) {
      if (context.mounted) written.value = now;
    }, const []);
    return LayoutBuilder(
      builder: (context, room) {
        // Whether the keyboard is up reads here, where it widens Find, so
        // that its steps build the title's row alone.
        final keyboard = MediaQuery.viewInsetsOf(context).bottom > 0;
        if (keepsWidth && focused.value) {
          if (keyboard) {
            keyboardCame.value = true;
          } else if (keyboardCame.value) {
            keyboardCame.value = false;
            if (!written.value) {
              WidgetsBinding.instance.addPostFrameCallback(
                (_) => field.unfocus(),
              );
            }
          }
        }
        final widens =
            written.value ||
            (keepsWidth ? focused.value : focused.value && keyboard);
        final whole = room.maxWidth;
        final resting = keepsWidth
            ? glassSide
            : FindField.besideTitle(whole - _gap);
        return TweenAnimationBuilder<double>(
          tween: Tween(end: widens ? 1 : 0),
          duration: motion.medium,
          curve: Motion.curve,
          builder: (context, t, find) {
            // The title at rest, as wide as it is, or as Find's half leaves
            // it; going, it narrows from its end as it fades.
            final title = ClipRect(
              child: Align(
                alignment: AlignmentDirectional.centerStart,
                widthFactor: 1 - t,
                child: Opacity(opacity: 1 - t, child: this.title),
              ),
            );
            // Find stands as its glass while it rests beside a title that
            // keeps its width, the field kept out of sight under it, with
            // its words and its nodes.
            final glass = keepsWidth && !widens && t == 0;
            return Row(
              children: [
                ConstrainedBox(
                  constraints: BoxConstraints(
                    maxWidth: math.max(0, whole - resting - _gap),
                  ),
                  child: title,
                ),
                SizedBox(width: _gap * (1 - t)),
                // Find at its end, as wide as it is, or as the title leaves.
                Expanded(
                  child: Align(
                    alignment: AlignmentDirectional.centerEnd,
                    child: SizedBox(
                      width: lerpDouble(resting, whole, t),
                      child: Stack(
                        alignment: AlignmentDirectional.centerEnd,
                        children: [
                          Offstage(offstage: glass, child: find),
                          if (glass)
                            IconButtonGhost(
                              glyph: Glyphs.search,
                              label: 'Find',
                              small: false,
                              onPressed: () => field
                                  .traversalDescendants
                                  .firstOrNull
                                  ?.requestFocus(),
                            ),
                        ],
                      ),
                    ),
                  ),
                ),
              ],
            );
          },
          child: FindHolder(
            holds: holds,
            child: Focus(
              focusNode: field,
              onFocusChange: (now) {
                keyboardCame.value = false;
                if (context.mounted) focused.value = now;
              },
              child: find,
            ),
          ),
        );
      },
    );
  }
}

/// A review the server is opening for [chat], on the phone, full screen,
/// as the side panel holds it ([SidePanel.reviewAsked]; A132): ←, the
/// chat's name, and its face where the review will stand, once it has been
/// on its way a while (loading.md). A PR's, from its row, which no chat
/// holds, has neither (A472). The review takes its place as it opens.
class ReviewOnItsWayScreen extends ConsumerWidget {
  const ReviewOnItsWayScreen({super.key, required this.chat});

  final ChatId? chat;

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
    // A review is Code's, on its own screen ([ReviewScreen], A156). On show
    // while no decision stands over it: only what reads that builds as one
    // comes or goes (A280).
    return Consumer(
      builder: (context, ref, pane) => OnShow(
        active: ref.watch(phoneDecisionProvider) == null,
        child: pane!,
      ),
      child: PagePane(
        key: ValueKey(page),
        page: page,
        expanded: false,
        shows: panel.pageShows,
        goes: panel.pageGoes,
        spot: panel.spot,
        owner: ref.watch(panelOwnerProvider),
      ),
    );
  }
}
