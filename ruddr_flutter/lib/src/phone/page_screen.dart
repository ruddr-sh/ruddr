import 'dart:math' as math;
import 'dart:ui' show lerpDouble;

import 'package:flutter/widgets.dart';
import 'package:flutter_hooks/flutter_hooks.dart';
import 'package:hooks_riverpod/hooks_riverpod.dart';

import '../backend/backend.dart';
import '../model/chat.dart';
import '../model/page.dart';
import '../model/pull_standing.dart' show PullOfProject;
import '../shell/chat_draws.dart' show drawnOf;
import '../shell/chat_pages.dart';
import '../shell/decisions_state.dart';
import '../shell/find_field.dart';
import '../shell/on_its_way.dart' show ViewReading, WaitsFor;
import '../shell/on_show.dart';
import '../shell/page_pane.dart';
import '../shell/pages_state.dart' show pageWaitOf;
import '../shell/phone_line.dart';
import '../shell/project_decisions.dart';
import '../shell/pull_actions.dart' show PullUnderTitle, pullChipOf;
import '../shell/review_pane.dart' show PullOpening, pullAskedOf;
import '../shell/web_page_pane.dart' show NewPageButton;
import '../theme/motion.dart';
import '../widgets/buttons.dart' show IconButtonGhost;
import '../widgets/glyph.dart' show Glyphs;
import '../widgets/over_keyboard.dart';
import '../widgets/whole_line.dart';
import 'app_bar.dart';
import 'phone_page.dart' show PhoneRoute;
import '../shell/box_first.dart';
import '../widgets/fold.dart';

// A page on the phone (design page 9 v3, *Phone*; L56): the chat's pages,
// from its app bar's Pages, and a page full screen, from its card, one of
// its questions, or that list; and the chat's decisions, from its app bar's
// Decisions (navigation.md, *The phone*). What they show is the side
// panel's, as on the desktop: the window narrowing to the phone's width
// shows the page it held, and widening it docks it again.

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
    this.findAsGlass = false,
    this.actions = const [],
    this.named,
    this.detailed,
    this.stays = false,
    required this.child,
  });

  final String title;

  /// Whether ← goes back a step in it, as from a thread to its list
  /// ([PhoneAppBar.stays]).
  final bool stays;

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
  /// opens it, whatever room they have, as Issues', whose detail names a
  /// repository (design page 120; [FindBesideTitle.keepsWidth]).
  final bool findAsGlass;

  final List<Widget> actions;
  final Widget child;

  @override
  Widget build(BuildContext context) {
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
    // Whether a box in it takes all the room the keyboard leaves.
    final givesAll = useValueNotifier(false);
    final boxHasAll = useValueListenable(givesAll);
    // The keyboard's steps lay it out again and build none of it (A178).
    return OverKeyboard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          // Out of sight, as it stood, meanwhile (phone.md; A418).
          Fold(
            slides: true,
            keeps: true,
            child: boxHasAll
                ? null
                : Column(
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      PhoneAppBar(
                        onBack: () => PhoneRoute.of(context).back(),
                        stays: stays,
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
                      const ScreenHeadRule(),
                    ],
                  ),
          ),
          Expanded(
            child: BoxFirst(givesAll: givesAll, child: child),
          ),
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
/// leaves. Any other title gives way to Find's half, and has the glass too
/// where that half is too little to read what Find looks for, as on a narrow
/// phone with its text large (A649; [FindField.readsBesideTitle]).
class FindBesideTitle extends HookWidget {
  const FindBesideTitle({
    super.key,
    required this.title,
    required this.find,
    this.keepsWidth = false,
    this.spacing = PhoneAppBar.gap,
  });

  final Widget title;
  final Widget find;

  /// Whether [title] keeps its own width at rest, Find standing beside it
  /// as its glass until it's tapped, whatever room they have.
  final bool keepsWidth;

  /// What stands between the title and [find].
  final double spacing;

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
        final whole = room.maxWidth;
        final asGlass =
            keepsWidth || !FindField.readsBesideTitle(context, whole - spacing);
        // Whether the keyboard is up reads here, where it widens Find, so
        // that its steps build the title's row alone.
        final keyboard = MediaQuery.viewInsetsOf(context).bottom > 0;
        if (asGlass && focused.value) {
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
            (asGlass ? focused.value : focused.value && keyboard);
        final resting = asGlass
            ? glassSide
            : FindField.besideTitle(whole - spacing);
        return TweenAnimationBuilder<double>(
          tween: Tween(end: widens ? 1 : 0),
          duration: motion.medium,
          curve: Motion.curve,
          builder: (context, t, find) {
            // The title at rest, as wide as it is, or as Find's half leaves
            // it; going, it narrows from its end as it fades.
            final title = ClipRect(
              clipBehavior: t == 0 ? Clip.none : Clip.hardEdge,
              child: Align(
                alignment: AlignmentDirectional.centerStart,
                widthFactor: 1 - t,
                child: Opacity(
                  opacity: 1 - t,
                  child: HeadTitleGap(
                    gap: t == 0 ? spacing : 0,
                    child: this.title,
                  ),
                ),
              ),
            );
            // Find stands as its glass while it rests beside a title that
            // keeps its width, the field kept out of sight under it, with
            // its words and its nodes.
            final glass = asGlass && !widens && t == 0;
            return Row(
              children: [
                ConstrainedBox(
                  constraints: BoxConstraints(
                    maxWidth: math.max(0, whole - resting - spacing),
                  ),
                  child: title,
                ),
                SizedBox(width: spacing * (1 - t)),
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
            opens: asGlass,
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
  const ReviewOnItsWayScreen({super.key, required this.chat, this.asked});

  final ChatId? chat;

  /// The opening it waits on, whose pull request's row says what stands at
  /// once ([PullOpening]; A662).
  final ReviewAsked? asked;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    if (pullAskedOf(ref, asked) case final pull?) {
      final project = asked!.project!;
      final name = ref.watch(
        projectsProvider.select(
          (projects) => projects.value
              ?.where((each) => each.id == project)
              .firstOrNull
              ?.name,
        ),
      );
      final state = pullChipOf(
        context,
        ref,
        PullOfProject(project, pull.number),
        number: pull.number,
      );
      return ListScreen(
        title: pull.title,
        detail: name,
        detailed: state == null
            ? null
            : (style) => PullUnderTitle(
                what: name == null
                    ? null
                    : WholeLine(child: Text(name, style: style)),
                state: state,
              ),
        child: PullOpening(asked: asked!, pull: pull),
      );
    }
    return ListScreen(
      title: ref.watch(drawnOf(chat, (chat) => chat.name)) ?? '',
      detail: null,
      child: WaitsFor(
        wait: const ViewReading('Reading the review'),
        chat: chat,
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
    final panel = ref.panelHere((panel) => panel);
    // Not known yet for a page: nothing of a file is drawn (A751), its chat's
    // face in its place, as a review's on its way ([ReviewOnItsWayScreen]).
    if (pageWaitOf(ref, page) case final wait?) {
      final chat = switch (ref.ownerHere()) {
        final ChatId chat => chat,
        _ => null,
      };
      return ListScreen(
        title: ref.watch(drawnOf(chat, (chat) => chat.name)) ?? '',
        detail: null,
        child: WaitsFor(
          wait: wait,
          chat: chat,
          placed: true,
          builder: (_) => const SizedBox(),
        ),
      );
    }
    // A review is Code's, on its own screen ([ReviewScreen], A156). On show
    // while nothing stands over it (A280).
    return OnShow(
      active: PanelHere.showsIn(context),
      child: PagePane(
        key: ValueKey(page),
        page: page,
        expanded: false,
        shows: panel.pageShows,
        goes: panel.pageGoes,
        spot: panel.spot,
        owner: ref.ownerHere(),
      ),
    );
  }
}
