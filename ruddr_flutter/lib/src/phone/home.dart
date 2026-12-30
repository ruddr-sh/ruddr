import 'dart:math' as math;

import 'package:flutter/foundation.dart' show ValueListenable;
import 'package:flutter/gestures.dart' show DragStartBehavior;
import 'package:flutter/widgets.dart';
import 'package:flutter_hooks/flutter_hooks.dart';
import 'package:hooks_riverpod/hooks_riverpod.dart';

import '../backend/backend.dart';
import '../model/pairing.dart';
import '../model/project.dart';
import '../shell/chat_draws.dart' show placedChats;
import '../shell/chat_filter.dart';
import '../shell/chat_find.dart';
import '../shell/chat_list.dart';
import '../shell/disk_trouble.dart' show phoneDiskTroubleProvider;
import '../shell/empty_states.dart';
import '../shell/feedback.dart' show FeedbackDoor;
import '../shell/found_words.dart' show FoundWords;
import '../shell/list_spots.dart' show chatsSpotProvider;
import '../shell/messages_find_state.dart' show messagesWaitOf;
import '../shell/on_its_way.dart';
import '../shell/pairing_state.dart';
import '../shell/out_of_reach.dart' show phoneUnreachedProvider;
import '../shell/chat_menu.dart';
import '../shell/new_chat.dart' show draftRowsProvider;
import '../shell/file_watchers.dart' show phoneFileWatchersProvider;
import '../shell/notifications_off.dart' show phoneCalledWhileOffProvider;
import '../shell/project_numbers.dart' show openNumbersProvider;
import '../shell/projects_rail.dart';
import '../shell/rail.dart';
import '../shell/rail_choices.dart';
import '../shell/rail_find.dart' show FoundKeys, homeFoundProvider;
import '../shell/rail_state.dart';
import '../shell/whats_new.dart';
import '../theme/motion.dart';
import '../theme/palette.dart';
import '../theme/sizes.dart';
import '../widgets/buttons.dart';
import '../widgets/fold.dart';
import '../widgets/popover.dart';
import '../widgets/scrolled_in.dart';
import '../widgets/swipe_away.dart';
import '../widgets/touch_target.dart' show minTouch;
import '../widgets/wheel_glide.dart';
import '../widgets/width_builder.dart';
import '../widgets/whole_pixels.dart';
import '../widgets/zoom.dart';
import 'app_bar.dart';
import 'machine_foot.dart';
import 'page_screen.dart' show FindBesideTitle;
import 'pair_with_pc.dart' show leaveDemoProvider;

/// Home, the phone's only root (shell.md, *Home is the phone's only root*): its
/// app bar, then the rail's view, at touch size, scrolling under the app bar:
/// in Chats, its lenses, All or Focus, over every chat by activity, what waits
/// on you riding on each chat's row, or Focus's parts (needs-you/p2 E), with
/// the machine at its foot; in Projects, the open project's views, each opening
/// as a screen, then its chats, with every project at its foot, under your
/// thumb (the shell page's phone, notes 1 to 3). Going from one to the other
/// moves as the rail's views do (motion.md, *Rail views*), and a swipe
/// across the list moves to the next view, All ⇆ Focus ⇆ Projects
/// ([_Swipes]). Its app bar holds Chats and Projects, then the view's Find,
/// as every list on the phone has it ([ListFind]; L391), the list's filter
/// ([ChatFilter]), and Bring in and + ([RailPlus]): a new chat in Chats,
/// New project's sheet in Projects, as the desktop's rail has them
/// (small/p2 A: its ⋮ went; navigation.md, *One + per page*). After an
/// update, What's new rises over it once; any other time it opens from
/// Machine's sheet, beside Ruddr's version.
class Home extends HookConsumerWidget {
  const Home({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    // The first list shows at once; only what changes after it moves.
    // Until it's in, Ruddr's face once it has been on its way a while
    // (loading.md).
    final told = ref.watch(serverToldProvider(KeptList.chats));
    final listed = ref.watch(
      chatsProvider.select((chats) => readingOfList(chats, told: told)),
    );
    final blank =
        !listed.hasValue && !listed.hasError && ref.watch(readsNothingProvider);
    final locked = ref.watch(appPairingProvider) == AppPairing.locked;
    final unreached = ref.watch(phoneUnreachedProvider);
    final diskTroubled = ref.watch(
      phoneDiskTroubleProvider.select((trouble) => trouble != null),
    );
    final calledWhileOff = ref.watch(phoneCalledWhileOffProvider);
    final shortOfWatchers = ref.watch(
      phoneFileWatchersProvider.select((watchers) => watchers != null),
    );
    final projects =
        ref.watch(railProvider.select((rail) => rail.view)) ==
        RailView.projects;
    final project = projects ? ref.watch(openProjectProvider) : null;
    ref.listen(openNumbersProvider, (_, _) {});
    // How many times Machine's sheet's What's new was tapped, each opening
    // its sheet.
    final asked = useState(0);
    // Where a swipe across the list holds the lens's raised ground, from
    // All to Focus, and the head's titles, from Chats to Projects, each from
    // 0 to 1; null while none does. Each tells only of its own change, so a
    // swipe between two views rebuilds what moves between them alone.
    final toFocus = useValueNotifier<double?>(null);
    final toProjects = useValueNotifier<double?>(null);
    final bar = _HomeBar(projects: projects, toProjects: toProjects);
    // What's new, after an update, once, and from Machine's sheet: a sheet
    // over Home.
    final whatsNew = _WhatsNewOnce(asked: asked.value);
    final list = Expanded(
      child: _Swipes(
        toFocus: toFocus,
        toProjects: toProjects,
        child: WaitsFor(
          wait: blank && locked
              ? const ViewNone(lockedWords, where: lockedDetail)
              : blank
              ? null
              : waitOf(
                  listed,
                  reading: 'Reading your chats',
                  failed: "Couldn't read your chats",
                  again: () => ref.invalidate(chatsProvider),
                ),
          builder: (context) {
            if (blank) return const SizedBox.shrink();
            final find = projects ? '' : ref.watch(chatsFindProvider);
            return FoundWords(
              find: find,
              child: ScrolledIn(
                view: ScrolledView.home,
                child: _HomeList(
                  projects: projects,
                  project: project,
                  choices: ref.watch(railChoicesProvider),
                  find: find,
                  toFocus: toFocus,
                ),
              ),
            );
          },
        ),
      ),
    );
    // At its foot, the machine in Chats, and in Projects every project,
    // where the machine was, fading in and out as the views change; under
    // them, while the server can't be reached or its disk keeps nothing or
    // soon won't (A536), its Linux is nearly out of file watchers (S972), or
    // once something called you with the phone's
    // notifications off (A599), the foot that says so, as the machine's does
    // in Chats, and in the demo its band, with Leave, in either view
    // (stores-demo/p1 A).
    // The same foot each time, so that what changes Home, as a chat's
    // latest line, builds no part of it.
    final machineFoot = useMemoized(
      () => MachineFoot(onWhatsNew: () => asked.value++),
    );
    final machine = Fold(fades: true, child: projects ? null : machineFoot);
    final demo = ref.watch(leaveDemoProvider) != null;
    final lostFoot = Fold(
      fades: true,
      child:
          projects &&
              (unreached ||
                  diskTroubled ||
                  shortOfWatchers ||
                  calledWhileOff ||
                  demo)
          ? const MachineFoot(figures: false)
          : null,
    );
    // Only the projects' foot reads the room's height; the rest is built
    // apart from it, so that the room the keyboard or the system's bars
    // take or give back builds the foot alone (A178).
    return LayoutBuilder(
      builder: (context, room) => Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          bar,
          whatsNew,
          // Send feedback's form, from Machine's sheet or the demo's band,
          // a sheet over Home that takes no room of its own (A403).
          const FeedbackDoor(),
          list,
          machine,
          Fold(
            fades: true,
            child: projects
                ? _ProjectsFoot(
                    most: room.maxHeight / 2,
                    find: ref.watch(projectsFindProvider),
                  )
                : null,
          ),
          lostFoot,
        ],
      ),
    );
  }
}

class _HomeBar extends StatelessWidget {
  const _HomeBar({required this.projects, required this.toProjects});

  final bool projects;
  final ValueListenable<double?> toProjects;

  @override
  Widget build(BuildContext context) => WidthBuilder(
    builder: (context, width) {
      final linkGap = Sizes.of(context).viewLinksGap;
      // Find and + always stand. Filter and Bring in stand in Chats.
      final buttons = projects ? 2 : 4;
      final buttonWidth = IconButtonGhost.sideOf(small: false);
      // Find reaches to the left of its painted face. Leave that room after
      // Projects and keep at least a word space between the two labels.
      final findGap = (minTouch - buttonWidth) / 2;
      const leastLinkGap = PhoneAppBar.gap;
      final roomForGaps =
          width -
          PhoneAppBar.insetWithoutBack.horizontal -
          buttons * buttonWidth -
          ViewLinks.wordsWidth(context) -
          findGap -
          leastLinkGap;
      final flexibleLinkGap = linkGap - leastLinkGap;
      final space =
          (roomForGaps / (flexibleLinkGap + (buttons - 1) * PhoneAppBar.gap))
              .clamp(0.0, 1.0);
      final gap = PhoneAppBar.gap * space;
      return PhoneAppBar(
        isHead: false,
        spacing: gap,
        title: FindBesideTitle(
          spacing: findGap,
          title: ViewLinks(
            toProjects: toProjects,
            spacing: leastLinkGap + flexibleLinkGap * space,
          ),
          find: _HomeFind(projects: projects),
          // Both links stand whole, Find beside them as its glass until it
          // is tapped (L397). Their gaps give way before their words (A596).
          keepsWidth: true,
        ),
        actions: [
          Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              // The filter and Bring in fold away with their gaps in Projects.
              ChatFilter(small: false, gap: gap),
              RailPlus(gap: gap),
            ],
          ),
        ],
      );
    },
  );
}

/// Home's Find, over your chats or, in [projects], your projects ([ListFind];
/// L391), whose ↑, ↓ and Enter, of a keyboard attached to the phone, go to one
/// found and open it, as the rail's do ([FoundKeys]; A660). None shows as
/// picked until an arrow goes to it.
class _HomeFind extends ConsumerWidget {
  const _HomeFind({required this.projects});

  final bool projects;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final picked = ref.watch(homeFoundProvider);
    final found = ref.read(homeFoundProvider.notifier);
    return FoundKeys(
      projects: projects,
      row: picked.row,
      project: picked.project,
      firstReady: false,
      onPick: found.pick,
      // What opens over it has no cursor of its own to take the keys.
      onOpens: () => FocusManager.instance.primaryFocus?.unfocus(),
      child: ListFind(projects: projects, onLook: found.pick),
    );
  }
}

/// Every project at Home's foot in Projects, under your thumb, where the
/// machine is in Chats (app.css's `.phone .plist`), under a line: half of
/// Home at most, scrolling when they need more, as the rail's do.
class _ProjectsFoot extends ConsumerWidget {
  const _ProjectsFoot({required this.most, required this.find});

  /// How tall it can be at most.
  final double most;

  /// What Projects' Find looks for, the projects whose names hold it alone
  /// showing (L391).
  final String find;

  @override
  Widget build(BuildContext context, WidgetRef ref) => Container(
    padding: const EdgeInsets.only(top: 6, bottom: 8),
    decoration: BoxDecoration(
      border: PixelBorder.of(
        context,
        top: BorderSide(color: Palette.of(context).line),
      ),
    ),
    constraints: BoxConstraints(maxHeight: most),
    child: GlideScrollView(
      child: ProjectList(
        find: find,
        picked: ref.watch(homeFoundProvider.select((found) => found.project)),
      ),
    ),
  );
}

/// What's new after an update, once, with what the server's first answer
/// brings (design page 13's phone), and each time [asked] changes, as
/// Machine's sheet's What's new is tapped, on the latest changes: the
/// phone's sheet rising
/// over Home, which takes no room of its own. All changes grows it to the
/// screen's top, as Changes.
class _WhatsNewOnce extends HookConsumerWidget {
  const _WhatsNewOnce({required this.asked});

  final int asked;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final opens = useWhatsNew(ref);
    return Popover(
      openAtStart: opens.atStart,
      openOn: (opens.on, asked),
      onOpen: (opened) {
        if (context.mounted) whatsNewOpened(ref, opened);
      },
      anchor: (context, toggle) => const SizedBox.shrink(),
      panel: (context, close) => WhatsNewSheet(all: false, onClose: close),
    );
  }
}

/// Chats' lenses over every chat, in one list that scrolls under the app
/// bar and fades out at its foot (app.css's `.ph-list`), or the empty state
/// without any chat; in Projects, the open project's views over its chats.
/// What waits on you rides on each chat's row, and Focus gathers it, as on
/// the desktop (needs-you/p2 E): a row opens its chat on its thread, its
/// doors under its head saying what waits (needs-you/p4 A). The list of chats stays as the
/// view or the lens changes, as the rail's does (motion.md, *Rail views*):
/// going to Projects, the project's chats glide to their places under its
/// views as the others fold away, its views fade in and the lenses fold up,
/// fading, and coming back, the reverse; the list scrolls back to its top.
/// The archived wait at All's foot alone.
class _HomeList extends HookConsumerWidget {
  const _HomeList({
    required this.projects,
    required this.project,
    required this.choices,
    required this.find,
    required this.toFocus,
  });

  /// Whether it shows Projects.
  final bool projects;

  /// The project open in Projects, while it shows Projects and one is.
  final Project? project;

  /// How the list shows in Chats.
  final RailChoices choices;

  /// What Find looks for in Chats, the chats it finds alone showing, as All
  /// shows them ([chatsListed]).
  final String find;

  /// Where a swipe across it holds the lens's raised ground, from All to
  /// Focus ([_Swipes]).
  final ValueListenable<double?> toFocus;

  /// How far the list fades out at its foot, which is also the room it leaves
  /// under its last row, so that the row can rest clear of the fade.
  static const _fade = 28.0;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final motion = Motion.of(context);
    final palette = Palette.of(context);
    final project = this.project;
    final (:chats, :focus) = projects
        ? (
            chats: listedIn(
              [
                ...ref.watch(placedChats).chats,
                // The new chats you left with words in their boxes keep their
                // rows among the chats, as on the desktop (A206).
                ...ref.watch(draftRowsProvider),
              ],
              projects: true,
              project: project,
              choices: choices,
              needing: const {},
              away: const {},
            ),
            focus: false,
          )
        : chatsListed(ref, find);
    final looks = find.trim().isNotEmpty;
    // The one ↑ and ↓ went to in Find, of a chat's row or its message's.
    final picked = looks
        ? ref.watch(homeFoundProvider.select((found) => found.row))
        : null;
    final row = picked == null || picked.message ? null : picked.chat;
    // Whether Find still looks in the messages, or couldn't, with no row
    // found so far, which the list's middle says.
    final none = looks && allFound(ref, find).isEmpty;
    final wait = none ? messagesWaitOf(ref) : null;
    final scroll = useViewsScroll(
      ref,
      view: projects ? RailView.projects : RailView.chats,
      lens: choices.lens,
      finding: looks,
    );
    return Stack(
      fit: StackFit.expand,
      children: [
        ShaderMask(
          blendMode: BlendMode.dstIn,
          shaderCallback: (bounds) => LinearGradient(
            begin: Alignment.bottomCenter,
            end: Alignment.topCenter,
            colors: const [Color(0x00000000), Color(0xFF000000)],
            stops: [0, math.min(1, _fade / bounds.height)],
          ).createShader(bounds),
          child: GlideScrollView.slivers(
            bars: BarsAt.head,
            controller: scroll,
            padding: const EdgeInsets.only(top: 4, bottom: _fade),
            slivers: [
              SliverToBoxAdapter(
                child: Fold(
                  slides: true,
                  fades: true,
                  child: projects
                      ? null
                      : ValueListenableBuilder(
                          valueListenable: toFocus,
                          builder: (context, at, _) =>
                              LensTabs(toFocus: at, finding: looks),
                        ),
                ),
              ),
              // The project's views open as screens over Home, so none
              // is selected here.
              SliverToBoxAdapter(
                child: Fold(
                  fades: true,
                  child: project == null
                      ? null
                      : Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            ProjectViews(project: project, page: null),
                            PixelLine(
                              margin: Sizes.of(context).divider,
                              color: palette.line,
                            ),
                          ],
                        ),
                ),
              ),
              ChatList(
                chats: chats,
                project: project?.id,
                grouped: !projects && choices.grouped,
                focus: focus,
                finding: looks,
                picked: row,
                spot: looks ? null : ref.watch(chatsSpotProvider),
              ),
              // The list ends in the archived, as the rail's does (A89a's
              // answers); in Projects, the open project's (the owner,
              // 2026-11-15, L143), folded again in each; at All's foot
              // alone (needs-you/p2 E, n20).
              SliverToBoxAdapter(
                child: Fold(
                  fades: true,
                  child: focus
                      ? null
                      : ArchivedChats(
                          chats: chats,
                          project: projects ? project?.id : null,
                          finding: looks,
                          picked: row,
                          under: _fade,
                        ),
                ),
              ),
              FoundInMessages(
                find: find,
                picked: picked != null && picked.message ? picked.chat : null,
              ),
            ],
          ),
        ),
        AnimatedSwitcher(
          duration: motion.medium,
          switchInCurve: Motion.curve,
          switchOutCurve: Motion.reverseCurve,
          child: wait != null
              ? WaitsFor(
                  key: const ValueKey('looks'),
                  wait: wait,
                  builder: (_) => const SizedBox.shrink(),
                )
              : !projects && (looks ? none : chats.isEmpty)
              ? KeyedSubtree(
                  key: ValueKey(looks),
                  child: looks
                      ? const ChatFindEmpty()
                      : EmptyStates.chats(context),
                )
              : const SizedBox.shrink(),
        ),
      ],
    );
  }
}

/// A swipe across Home's list moves to the next view, All ⇆ Focus ⇆
/// Projects (phone.md, *A swipe across Home's list moves to the next
/// view*): the lens's raised ground and the head's titles follow the finger,
/// as [toFocus] and [toProjects] tell them, and let go past half the list's width, or flung
/// its way, the next view shows as a tap on its lens or its title shows it,
/// the one list moving as it does then (motion.md, *Rail views*); short of
/// that, they settle back. While Chats' Find looks, its list is All's
/// whatever the lens ([chatsListed]), so Focus is no view between: the next
/// is Projects, and back from it, what was found. A swipe from the screen's edge is the system's,
/// as Android's back is; a scroll and a long press on a row are the list's.
class _Swipes extends HookConsumerWidget {
  const _Swipes({
    required this.toFocus,
    required this.toProjects,
    required this.child,
  });

  /// Where the swipe holds the lens's raised ground, from 0 at All to 1 at
  /// Focus, and the head's titles, from 0 at Chats to 1 at Projects; null
  /// while none does.
  final ValueNotifier<double?> toFocus;
  final ValueNotifier<double?> toProjects;

  final Widget child;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    // The view the swipe started on; null while none, or for one the
    // system takes.
    final from = useRef<int?>(null);
    // How far across the list it has gone, in its widths, toward the next
    // view.
    final across = useRef(0.0);
    // Where it holds the views, from 0 at All, 1 at Focus, to 2 at
    // Projects, one view at most from where it started; without Focus, 1 at
    // Projects.
    final at = useRef(0.0);
    final looks = ref.watch(
      chatsFindProvider.select((find) => find.trim().isNotEmpty),
    );
    final last = looks ? 1 : 2;
    void hold(double? place) {
      toFocus.value = looks ? null : place?.clamp(0, 1);
      toProjects.value = place == null
          ? null
          : (place - (last - 1)).clamp(0, 1);
    }

    void follow(DragUpdateDetails details) {
      final start = from.value;
      final width = context.size?.width ?? 0;
      if (start == null || width <= 0) return;
      across.value -= (details.primaryDelta ?? 0) / width;
      at.value = (start + across.value).clamp(
        math.max(0, start - 1),
        math.min(last.toDouble(), start + 1),
      );
      hold(at.value);
    }

    void let(DragEndDetails details) {
      final start = from.value;
      from.value = null;
      if (start == null) return;
      // Toward the next view, the finger going left, as SwipeAway decides
      // a row's.
      final step = SwipeAway.sideOf(
        at: at.value - start,
        velocity: -(details.primaryVelocity ?? 0),
      );
      final to = (start + step.round()).clamp(0, last);
      if (to != start) _show(ref, to, last: last);
      hold(null);
    }

    return GestureDetector(
      // Where the finger went down, which tells a swipe from the screen's
      // edge.
      dragStartBehavior: DragStartBehavior.down,
      onHorizontalDragStart: (details) {
        final start = _fromEdge(context, details.globalPosition)
            ? null
            : _viewOf(ref, last: last);
        from.value = start;
        across.value = 0;
        at.value = start?.toDouble() ?? 0;
      },
      onHorizontalDragUpdate: follow,
      onHorizontalDragEnd: let,
      onHorizontalDragCancel: () {
        from.value = null;
        hold(null);
      },
      child: child,
    );
  }

  /// Whether [at], in the window, is in the screen's edges the system's own
  /// gestures take, as Android's back.
  static bool _fromEdge(BuildContext context, Offset at) {
    final zoom = Zoom.factorOf(context);
    final edges = MediaQuery.systemGestureInsetsOf(context) * zoom;
    final width = MediaQuery.sizeOf(context).width * zoom;
    return at.dx < edges.left || at.dx > width - edges.right;
  }

  /// The view Home shows: 0 for All, or what Find found, [last] for
  /// Projects, and between them, 1 for Focus.
  static int _viewOf(WidgetRef ref, {required int last}) {
    if (ref.read(railProvider).view == RailView.projects) return last;
    return last == 2 && ref.read(railChoicesProvider).lens == ChatsLens.focus
        ? 1
        : 0;
  }

  /// Shows [view], as [_viewOf] counts them, as a tap on its lens or its
  /// title does.
  static void _show(WidgetRef ref, int view, {required int last}) {
    final rail = ref.read(railProvider.notifier);
    if (view == last) return rail.showProjects(overview: false);
    rail.showChats();
    if (last == 2) {
      LensTabs.look(ref, view == 0 ? ChatsLens.all : ChatsLens.focus);
    }
  }
}
