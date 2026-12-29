import 'dart:math' as math;

import 'package:flutter/foundation.dart' show ValueListenable;
import 'package:flutter/gestures.dart' show DragStartBehavior;
import 'package:flutter/widgets.dart';
import 'package:flutter_hooks/flutter_hooks.dart';
import 'package:hooks_riverpod/hooks_riverpod.dart';

import '../backend/backend.dart';
import '../model/chat.dart';
import '../model/project.dart';
import '../shell/chat_draws.dart' show placedChats;
import '../shell/chat_filter.dart';
import '../shell/chat_find.dart';
import '../shell/chat_list.dart';
import '../shell/empty_states.dart';
import '../shell/feedback.dart' show FeedbackDoor;
import '../shell/find_field.dart';
import '../shell/list_spots.dart' show chatsSpotProvider;
import '../shell/on_its_way.dart';
import '../shell/pairing_state.dart' show readsNothingProvider;
import '../shell/out_of_reach.dart';
import '../shell/chat_menu.dart';
import '../shell/needs_you.dart' show chatWaitsProvider;
import '../shell/new_chat.dart' show draftRowsProvider;
import '../shell/project_numbers.dart' show openNumbersProvider;
import '../shell/projects_rail.dart';
import '../shell/rail.dart';
import '../shell/rail_choices.dart';
import '../shell/rail_state.dart';
import '../shell/team.dart' show listedChats;
import '../shell/time.dart';
import '../shell/whats_new.dart';
import '../theme/motion.dart';
import '../theme/palette.dart';
import '../theme/sizes.dart';
import '../widgets/fold.dart';
import '../widgets/popover.dart';
import '../widgets/swipe_away.dart';
import '../widgets/wheel_glide.dart';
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
/// as every list on the phone has it ([HomeFind]; L391), the list's filter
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
    final listed = ref.watch(chatsProvider.select(readingOf));
    final blank =
        !listed.hasValue && !listed.hasError && ref.watch(readsNothingProvider);
    final lost = ref.watch(serverReachProvider.select((reach) => reach.lost));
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
    final bar = PhoneAppBar(
      isHead: false,
      title: FindBesideTitle(
        title: ValueListenableBuilder(
          valueListenable: toProjects,
          builder: (context, at, _) => ViewLinks(toProjects: at),
        ),
        find: HomeFind(projects: projects),
        // Chats and Projects stand whole, Find beside them as its glass
        // until it's tapped (L397).
        keepsWidth: true,
      ),
      actions: const [
        Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            // The filter, in Chats, its sheet holding the projects' ticks
            // and Group by project (the shell page's phone, note 3), which
            // folds away with the room after it in Projects (L512).
            ChatFilter(small: false, gap: PhoneAppBar.gap),
            // Bring in, in Chats, and + for the view's new thing
            // (navigation.md, *One + per page*).
            RailPlus(gap: PhoneAppBar.gap),
          ],
        ),
      ],
    );
    // What's new, after an update, once, and from Machine's sheet: a sheet
    // over Home.
    final whatsNew = _WhatsNewOnce(asked: asked.value);
    final list = Expanded(
      child: _Swipes(
        toFocus: toFocus,
        toProjects: toProjects,
        child: WaitsFor(
          wait: blank
              ? null
              : waitOf(
                  listed,
                  reading: 'Reading your chats',
                  failed: "Couldn't read your chats",
                  again: () => ref.invalidate(chatsProvider),
                ),
          builder: (context) => blank
              ? const SizedBox.shrink()
              : _HomeList(
                  // The new chats you left with words in their boxes keep their
                  // rows among the chats, as on the desktop (A206).
                  drafts: ref.watch(draftRowsProvider),
                  projects: projects,
                  project: project,
                  choices: ref.watch(railChoicesProvider),
                  find: projects ? '' : ref.watch(homeChatsFindProvider),
                  toFocus: toFocus,
                ),
        ),
      ),
    );
    // At its foot, the machine in Chats, and in Projects every project,
    // where the machine was, fading in and out as the views change; under
    // them, while the server can't be reached, the foot that says so, as
    // the machine's does in Chats, and in the demo its band, with Leave,
    // in either view (stores-demo/p1 A).
    // The same foot each time, so that what changes Home, as a chat's
    // latest line, builds no part of it.
    final machineFoot = useMemoized(
      () => MachineFoot(onWhatsNew: () => asked.value++),
    );
    final machine = Fold(fades: true, child: projects ? null : machineFoot);
    final demo = ref.watch(leaveDemoProvider) != null;
    final lostFoot = Fold(
      fades: true,
      child: projects && (lost || demo) ? const MachineFoot() : null,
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
                    find: ref.watch(homeProjectsFindProvider),
                  )
                : null,
          ),
          lostFoot,
        ],
      ),
    );
  }
}

/// Every project at Home's foot in Projects, under your thumb, where the
/// machine is in Chats (app.css's `.phone .plist`), under a line: half of
/// Home at most, scrolling when they need more, as the rail's do.
class _ProjectsFoot extends StatelessWidget {
  const _ProjectsFoot({required this.most, required this.find});

  /// How tall it can be at most.
  final double most;

  /// What Projects' Find looks for, the projects whose names hold it alone
  /// showing (L391).
  final String find;

  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.only(top: 6, bottom: 8),
    decoration: BoxDecoration(
      border: PixelBorder.of(
        context,
        top: BorderSide(color: Palette.of(context).line),
      ),
    ),
    constraints: BoxConstraints(maxHeight: most),
    child: GlideScrollView(child: ProjectList(find: find)),
  );
}

/// What Home's Find looks for in Chats, and in Projects, each keeping its
/// own words as you go from one to the other (L391), as Pages and Threads
/// keep theirs, for as long as Home is, the phone's only root.
final homeChatsFindProvider = NotifierProvider<FindText, String>(FindText.new);
final homeProjectsFindProvider = NotifierProvider<FindText, String>(
  FindText.new,
);

/// Home's Find, in its app bar after Chats and Projects (navigation.md,
/// *Doors, menus and keys*, the phone: every list Find; L391): "Find",
/// whole at rest beside them, which already say what it finds: in Chats,
/// among the chats the list shows; in Projects, among the projects at its
/// foot; and how many show for it while it looks: in Chats, the rows its
/// list shows, those under Archived too (L642).
class HomeFind extends HookConsumerWidget {
  const HomeFind({super.key, required this.projects});

  /// Whether it finds in Projects.
  final bool projects;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final provider = projects
        ? homeProjectsFindProvider
        : homeChatsFindProvider;
    final find = ref.watch(provider);
    final looks = find.trim().isNotEmpty;
    final chats = looks && !projects ? _chatsShown(ref, find) : null;
    // In Focus, a chat you wrote in leaves its part in a while.
    final now = useTime(
      ref.watch(clockProvider),
      (now) => chats?.parts?.ends(now),
    );
    final int? found;
    if (!looks) {
      found = null;
    } else if (projects) {
      found = ref.watch(
        projectsProvider.select(
          (projects) => (projects.value ?? const <Project>[])
              .where((project) => findsIn(find, [project.name]))
              .length,
        ),
      );
    } else {
      found = switch (chats!) {
        (rows: _, parts: final parts?) =>
          parts.at(now).fold<int>(0, (rows, part) => rows + part.length),
        (:final rows, parts: null) => rows,
      };
    }
    // Each view's own field, with its own words.
    return FindField(
      key: ValueKey(projects),
      hint: 'Find',
      text: find,
      onChanged: ref.read(provider.notifier).look,
      found: found,
      maxWidth: double.infinity,
    );
  }

  /// How many rows Chats' list shows for [find], those under its Archived
  /// too; and in Focus, which shows no Archived, the parts it shows.
  static ({int rows, FocusParts? parts}) _chatsShown(
    WidgetRef ref,
    String find,
  ) {
    final choices = ref.watch(railChoicesProvider);
    final focus = choices.lens == ChatsLens.focus;
    final drafts = ref.watch(draftRowsProvider);
    final chats = chatsFound(
      ref,
      listedIn(
        [...ref.watch(drawnChats).chats, ...drafts],
        projects: false,
        project: null,
        choices: choices,
        needing: ref.watch(neededThoughHiddenProvider),
      ),
      find,
    );
    final (:listed, :parts) = rowsListed(
      ref,
      chats,
      waits: ref.watch(
        chatWaitsProvider.select((all) => ListedWaits.of(all, focus: focus)),
      ),
      focus: focus,
      isDraft: (chat) => drafts.any((draft) => draft.id == chat.id),
    );
    final archived = listedChats(chats).where((chat) => chat.archived);
    return (rows: listed.length + archived.length, parts: parts);
  }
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
    required this.drafts,
    required this.projects,
    required this.project,
    required this.choices,
    required this.find,
    required this.toFocus,
  });

  /// The rows of the new chats you left with words in their boxes.
  final List<Chat> drafts;

  /// Whether it shows Projects.
  final bool projects;

  /// The project open in Projects, while it shows Projects and one is.
  final Project? project;

  /// How the list shows in Chats.
  final RailChoices choices;

  /// What Find looks for in Chats, the chats it narrows the list to alone
  /// showing ([chatsFound]).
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
    // As they're placed, each row reading its own (A507); while Find looks,
    // as they draw, since it looks in what their rows say.
    final chats = [
      ...find.trim().isEmpty
          ? ref.watch(placedChats).chats
          : ref.watch(drawnChats).chats,
      ...drafts,
    ];
    final listed = chatsFound(
      ref,
      listedIn(
        chats,
        projects: projects,
        project: project,
        choices: choices,
        needing: ref.watch(neededThoughHiddenProvider),
      ),
      find,
    );
    final scroll = useViewsScroll(
      ref,
      view: projects ? RailView.projects : RailView.chats,
      lens: choices.lens,
    );
    final focus = !projects && choices.lens == ChatsLens.focus;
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
                          builder: (context, at, _) => LensTabs(toFocus: at),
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
                chats: listed,
                project: project?.id,
                grouped: !projects && choices.grouped,
                focus: focus,
                spot: ref.watch(chatsSpotProvider),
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
                          chats: listed,
                          project: projects ? project?.id : null,
                          finding: find.trim().isNotEmpty,
                          under: _fade,
                        ),
                ),
              ),
            ],
          ),
        ),
        AnimatedSwitcher(
          duration: motion.medium,
          switchInCurve: Motion.curve,
          switchOutCurve: Motion.reverseCurve,
          child: !projects && chats.isEmpty
              ? KeyedSubtree(
                  key: const ValueKey(EmptyStates),
                  child: EmptyStates.chats(context),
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
/// that, they settle back. A swipe from the screen's edge is the system's,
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
    // Projects, one view at most from where it started.
    final at = useRef(0.0);
    void hold(double? place) {
      toFocus.value = place?.clamp(0, 1);
      toProjects.value = place == null ? null : (place - 1).clamp(0, 1);
    }

    void follow(DragUpdateDetails details) {
      final start = from.value;
      final width = context.size?.width ?? 0;
      if (start == null || width <= 0) return;
      across.value -= (details.primaryDelta ?? 0) / width;
      at.value = (start + across.value).clamp(
        math.max(0, start - 1),
        math.min(2, start + 1),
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
      final to = (start + step.round()).clamp(0, 2);
      if (to != start) _show(ref, to);
      hold(null);
    }

    return GestureDetector(
      // Where the finger went down, which tells a swipe from the screen's
      // edge.
      dragStartBehavior: DragStartBehavior.down,
      onHorizontalDragStart: (details) {
        final start = _fromEdge(context, details.globalPosition)
            ? null
            : _viewOf(ref);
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

  /// The view Home shows: 0 for All, 1 for Focus, 2 for Projects.
  static int _viewOf(WidgetRef ref) {
    if (ref.read(railProvider).view == RailView.projects) return 2;
    return ref.read(railChoicesProvider).lens == ChatsLens.focus ? 1 : 0;
  }

  /// Shows [view], 0 for All, 1 for Focus, 2 for Projects, as a tap on its
  /// lens or its title does.
  static void _show(WidgetRef ref, int view) {
    final rail = ref.read(railProvider.notifier);
    final lens = ref.read(railChoicesProvider.notifier);
    switch (view) {
      case 0:
        lens.look(ChatsLens.all);
      case 1:
        rail.showChats();
        lens.look(ChatsLens.focus);
      case _:
        rail.showProjects(overview: false);
    }
  }
}
