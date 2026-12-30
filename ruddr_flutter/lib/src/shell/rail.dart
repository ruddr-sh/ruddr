import 'dart:math' as math;

import 'package:flutter/foundation.dart'
    show ValueListenable, precisionErrorTolerance;
import 'package:flutter/widgets.dart';
import 'package:flutter_hooks/flutter_hooks.dart';
import 'package:hooks_riverpod/hooks_riverpod.dart';

import '../app.dart';
import '../backend/backend.dart';
import '../theme/form_factor.dart';
import '../theme/motion.dart';
import '../theme/palette.dart';
import '../theme/sizes.dart';
import '../theme/tokens.dart';
import '../widgets/buttons.dart';
import '../widgets/chips.dart';
import '../widgets/fold.dart';
import '../widgets/glyph.dart';
import '../widgets/middle_cut.dart' show lineWidthIn;
import '../widgets/popover.dart';
import '../widgets/state_fade.dart';
import '../widgets/touch_target.dart';
import '../widgets/wheel_glide.dart';
import '../widgets/whole_pixels.dart';
import 'bring_in.dart';
import 'chat_filter.dart';
import 'chat_find.dart' show chatsFindProvider, projectsFindProvider;
import 'chat_draws.dart';
import 'chat_list.dart';
import 'chat_menu.dart';
import 'empty_states.dart';
import 'list_spots.dart' show chatsSpotProvider;
import 'on_its_way.dart';
import 'new_chat.dart';
import 'new_project.dart';
import 'pairing_state.dart';
import 'project_view.dart' show ViewPlus;
import 'project_numbers.dart' show openNumbersProvider;
import 'projects_rail.dart';
import 'rail_choices.dart';
import 'rail_find.dart';
import 'rail_state.dart';
import 'star_ask.dart' show StarFoot;
import 'startup.dart' show beforeFirstServerProvider;
import 'whats_new.dart';
import 'window_bar.dart';
import 'window_frame.dart';
import 'window_keys.dart' show Keys;

/// The rail: its header, with its two views, Chats and Projects, the list's
/// filter in Chats ([ChatFilter]) and + for the view's new thing, Bring in
/// before it in Chats ([RailPlus]; the bell comes with what backs it), those
/// two moving into a row of a desktop's window's bar over them, after its
/// mark and name; then the view it shows, around its one list of chats
/// ([_Views]).
class Rail extends ConsumerWidget {
  const Rail({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final palette = Palette.of(context);
    // A desktop's window has its bar in the rail's top row, which + ends.
    final bar = ref.watch(windowFrameProvider) != null;
    const plus = RailPlus();
    // As wide as the window's body gives it ([WindowBody]): as drawn, or
    // as a drag on its line left it.
    return RailKeys(
      child: Container(
        padding: const EdgeInsets.fromLTRB(8, 4, 8, 8),
        decoration: BoxDecoration(
          color: palette.surface,
          border: PixelBorder.of(
            context,
            right: BorderSide(color: palette.line),
          ),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            // The app's name is the door to Changes, and What's new opens from
            // it after a Reopen (design page 13): its ground reaches 6 px
            // before the mark. On a Mac it begins after macOS's own lights.
            if (bar)
              WindowDrag(
                child: SizedBox(
                  height: 40,
                  child: Padding(
                    padding: const EdgeInsets.only(left: 2),
                    child: Row(
                      children: [
                        const LightsRoom(),
                        const ChangesDoor(child: _Lockup()),
                        const Spacer(),
                        plus,
                      ],
                    ),
                  ),
                ),
              )
            else
              const ChangesDoor(),
            SizedBox(
              height: 40,
              child: RailFindHead(
                head: Padding(
                  padding: const EdgeInsets.only(left: 8),
                  child: Row(
                    children: [
                      const ViewLinks(),
                      const Spacer(),
                      const RailFindGlass(),
                      const ChatFilter(),
                      if (!bar) plus,
                    ],
                  ),
                ),
              ),
            ),
            const SizedBox(height: 2),
            const Expanded(child: _Views()),
          ],
        ),
      ),
    );
  }
}

/// + above the list, and in the phone's app bar over Home, a view's +
/// ([ViewPlus]), which makes the thing of the rail's view at a click,
/// opening no menu (navigation.md, *One + per page*): in Chats,
/// a new chat, where New chat starts one, its tip "New chat" with its key,
/// and Bring in's own button before it, [gap] apart, which opens Bring in
/// (agents.md, p1 A); in Projects, New project's sheet, growing from it
/// (A94), its tip "New project". As the view changes, + stays where it is
/// and Bring in folds away beside it, fading, or opens in there (motion.md,
/// *Rail views*).
class RailPlus extends ConsumerWidget {
  const RailPlus({super.key, this.gap = 2});

  /// How far apart Bring in and + stand: as the rail's head sets its
  /// buttons (app.css's `.rail-h`), or the phone's app bar its actions.
  final double gap;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final projects =
        ref.watch(railProvider.select((rail) => rail.view)) ==
        RailView.projects;
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Fold(
          axis: Axis.horizontal,
          fades: true,
          child: projects
              ? null
              : Padding(
                  padding: EdgeInsets.only(right: gap),
                  child: IconButtonGhost(
                    glyph: Glyphs.bringIn,
                    label: 'Bring in',
                    // At the size of + beside it ([ViewPlus]).
                    small: FormFactor.of(context) != FormFactor.phone,
                    onPressed: ref.read(bringInProvider.notifier).open,
                  ),
                ),
        ),
        Popover(
          sheetWidth: NewProjectSheet.width,
          onOpen: (open) {
            if (!open) ref.read(newProjectProvider.notifier).leave();
          },
          onGone: ref.read(newProjectProvider.notifier).gone,
          anchor: (context, toggle) => ViewPlus(
            label: projects ? 'New project' : 'New chat',
            keys: projects ? null : Keys.newChat,
            onPressed: projects
                ? () {
                    ref.read(newProjectProvider.notifier).open();
                    toggle();
                  }
                : ref.read(newChatProvider.notifier).open,
          ),
          panel: (context, close) => NewProjectSheet(close: close),
        ),
      ],
    );
  }
}

/// The app's mark, its dot live, and its name, as the lockup sets them: the
/// tile, then "ruddr" in Geist Medium, lowercase as the command is
/// (brand.md, *The lockup*).
class _Lockup extends StatelessWidget {
  const _Lockup();

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        const LiveMark(),
        const SizedBox(width: 4),
        Text(
          appName.toLowerCase(),
          maxLines: 1,
          style: TextStyle(
            fontSize: FontSizes.l,
            fontWeight: FontWeight.w500,
            color: Palette.of(context).ink,
          ),
        ),
      ],
    );
  }
}

/// The rail's two views, Chats and Projects (app.css's `.rh-v`), in the
/// rail's header, or in the phone's app bar (`.appbar .rh-v`), at the form
/// factor's size. Projects opens on the project's Overview, and on the
/// phone on its views and chats, each view opening as a screen over them
/// (the shell page's phone, note 1). While a swipe across the phone's Home
/// moves between Focus and Projects, their inks follow the finger
/// ([toProjects]). In less room than they take at the text's size, as the
/// phone's bar on a narrow phone with its largest text, they shrink as
/// one, both the same, to fit it: never under their size at 100 % where
/// that fits, and under it only on a phone too narrow for it, as one 320
/// wide (L513).
class ViewLinks extends ConsumerWidget {
  const ViewLinks({super.key, this.toProjects, this.spacing});

  static const _chats = 'Chats';
  static const _projects = 'Projects';

  /// Where a finger is between Chats and Projects, from 0 to 1; null
  /// while none is moving between them.
  final ValueListenable<double?>? toProjects;

  /// The room between the two links, when their head has less than usual.
  final double? spacing;

  /// The room the two labels take at the phone's requested text size.
  static double wordsWidth(BuildContext context) =>
      _wordsWidth(context, MediaQuery.textScalerOf(context));

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final toProjects = this.toProjects;
    final view = ref.watch(railProvider.select((rail) => rail.view));
    final views = ref.read(railProvider.notifier);
    final phone = FormFactor.of(context) == FormFactor.phone;
    final gap = spacing ?? Sizes.of(context).viewLinksGap;
    Widget row(double? at) => Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        RailViewLink(
          label: _chats,
          shown: view == RailView.chats,
          held: at == null ? null : 1 - at,
          onTap: views.showChats,
        ),
        SizedBox(width: gap),
        RailViewLink(
          label: _projects,
          shown: view == RailView.projects,
          held: at,
          onTap: () => views.showProjects(overview: !phone),
        ),
      ],
    );
    final links = toProjects == null
        ? row(null)
        : ValueListenableBuilder(
            valueListenable: toProjects,
            builder: (context, at, _) => row(at),
          );
    return LayoutBuilder(
      builder: (context, room) {
        if (!room.hasBoundedWidth) return links;
        final width = math.max(0.0, room.maxWidth - gap);
        final scaler = MediaQuery.textScalerOf(context);
        if (phone &&
            _wordsWidth(context, scaler) <= width + precisionErrorTolerance) {
          return links;
        }
        return MediaQuery.withClampedTextScaling(
          maxScaleFactor: phone
              ? _scaleThatFits(context, scaler, width)
              : width / _wordsWidth(context, TextScaler.noScaling),
          child: links,
        );
      },
    );
  }

  /// The two labels keep one size. Measure them at that size, since
  /// glyph advances can round differently as the text grows.
  static double _scaleThatFits(
    BuildContext context,
    TextScaler scaler,
    double width,
  ) {
    final fontSize = RailViewLink.styleOf(context).fontSize!;
    var low = 0.0;
    var high = scaler.scale(fontSize) / fontSize;
    while (high - low > .0001) {
      final middle = (low + high) / 2;
      if (_wordsWidth(context, scaler.clamp(maxScaleFactor: middle)) <= width) {
        low = middle;
      } else {
        high = middle;
      }
    }
    return low;
  }

  static double _wordsWidth(BuildContext context, TextScaler scaler) {
    var style = DefaultTextStyle.of(
      context,
    ).style.merge(RailViewLink.styleOf(context));
    if (MediaQuery.boldTextOf(context)) {
      style = style.merge(const TextStyle(fontWeight: FontWeight.bold));
    }
    final direction = Directionality.of(context);
    return lineWidthIn(_chats, style, scaler: scaler, direction: direction) +
        lineWidthIn(_projects, style, scaler: scaler, direction: direction);
  }
}

/// Chats' lenses under its head (needs-you/p2 E, n13 and n15; the page's
/// `.fbar`): All or Focus, side by side, filling the row, the chosen one
/// raised, with no count beside either (the owner, 2026-12-01: "No need
/// for the counter on the Focus tab label"). On the phone, at the thumb's
/// height, the raised one following a swipe across Home ([toFocus]).
class LensTabs extends ConsumerWidget {
  const LensTabs({super.key, this.toFocus, this.finding = false});

  /// How far a finger has moved the raised ground from All to Focus, from 0
  /// to 1; null while none does.
  final double? toFocus;

  /// Whether a Find looks in Chats, whose list is All's until it closes, the
  /// lens you had standing under it (L646): a lens you choose meanwhile
  /// closes it.
  final bool finding;

  /// Shows Chats through [lens], its Find closed.
  static void look(WidgetRef ref, ChatsLens lens) {
    ref.read(railFindProvider.notifier).leave();
    ref.read(chatsFindProvider.notifier).look('');
    ref.read(railChoicesProvider.notifier).look(lens);
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final sizes = Sizes.of(context);
    final lens = finding
        ? ChatsLens.all
        : ref.watch(railChoicesProvider.select((rail) => rail.lens));
    return Padding(
      padding: EdgeInsets.fromLTRB(
        sizes.divider.left,
        2,
        sizes.divider.right,
        6,
      ),
      child: Tabs<ChatsLens>(
        values: ChatsLens.values,
        chosen: lens,
        labelOf: (lens) => switch (lens) {
          ChatsLens.all => 'All',
          ChatsLens.focus => 'Focus',
        },
        onChosen: (lens) => look(ref, lens),
        fill: true,
        held: toFocus,
        height: Tabs.heightOn(context),
      ),
    );
  }
}

/// A scroll controller for the chats' list around the rail's views, which
/// opens where the list last stood ([chatsSpotProvider]), and, going to a
/// view, [view], or to a lens of it, [lens], starts the list at its top,
/// scrolling there as its rows move (motion.md, *Rail views*). While a Find
/// is [finding] in it, no place of it is kept, and it's back where it stood
/// as that closes.
ScrollController useViewsScroll(
  WidgetRef ref, {
  required RailView view,
  required ChatsLens lens,
  bool finding = false,
}) {
  final spot = ref.watch(chatsSpotProvider);
  final scroll = useWheelGlideController(spot: finding ? null : spot);
  final motion = Motion.of(useContext());
  useValueChanged<(RailView, ChatsLens), void>((view, lens), (_, _) {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!scroll.hasClients) return;
      if (motion.medium == Duration.zero || scroll.offset == 0) {
        return scroll.jumpTo(0);
      }
      scroll.animateTo(0, duration: motion.medium, curve: Motion.curve);
    });
  });
  return scroll;
}

/// One of the rail's views in its header (app.css's `.rh-v a`): its name,
/// in ink while it shows, muted otherwise and darker as it is hovered, its
/// colour changing as a small change of state does (motion.md), or
/// following a finger that moves toward it or away ([held]).
class RailViewLink extends HookWidget {
  const RailViewLink({
    super.key,
    required this.label,
    required this.shown,
    required this.onTap,
    this.held,
  });

  final String label;

  /// Whether the rail shows this view.
  final bool shown;

  /// How far a finger holds it shown, from 0 to 1; null while none does.
  final double? held;

  final VoidCallback onTap;

  /// How its words are set, but for their ink.
  static TextStyle styleOf(BuildContext context) => TextStyle(
    fontSize: Sizes.of(context).viewLink,
    fontWeight: FontWeight.w600,
  );

  @override
  Widget build(BuildContext context) {
    final palette = Palette.of(context);
    final hovered = useState(false);
    return TouchTarget(
      child: Semantics(
        button: true,
        selected: shown,
        label: label,
        onTap: onTap,
        excludeSemantics: true,
        child: MouseRegion(
          cursor: SystemMouseCursors.click,
          onEnter: (_) => hovered.value = true,
          onExit: (_) => hovered.value = false,
          child: GestureDetector(
            behavior: HitTestBehavior.opaque,
            onTap: onTap,
            child: StateFade(
              on: hovered.value,
              builder: (context, hover, _) => StateFade(
                on: shown,
                at: held,
                builder: (context, show, _) => Text(
                  label,
                  style: styleOf(context).copyWith(
                    color: Color.lerp(
                      Color.lerp(palette.ink3, palette.ink2, hover),
                      palette.ink,
                      show,
                    ),
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// The rail's views around its one list of chats (motion.md, *Rail views*).
/// Chats: its lenses, All or Focus ([LensTabs]), over every chat, what waits
/// on you riding on each chat's row (needs-you/p2 E), or Focus's parts,
/// with the archived at All's foot alone. Projects: the open project's
/// views, its chats, then every project at the foot. Both keep the same
/// [ChatList], whose chats change under it as the view or the lens does:
/// going to Projects, the project's chats glide to their places under its
/// views and the others fold away, and coming back they glide to their
/// places by activity as the others open in; going to Focus, the chats it
/// lists glide to their parts and the rest fold away. What stands around it
/// opens in, fading in, as the view comes, and folds away, fading out, as
/// it goes, so the list's top moves with it: the lenses from above, the
/// project's views and the projects at the foot in their places. Any way
/// the list scrolls back to its top. Until the chats are in, Ruddr's face,
/// once they've been on their way a while, and they fade in as it goes
/// (loading.md). Before a first start's server answers there's nothing to
/// read ([beforeFirstServerProvider]), so it's the list with no chats, which
/// the first ones open into (startup.md, *The first minutes*; L561). While
/// another app holds this one's pairing, nothing is read either, and what's
/// there isn't known: it stands blank until this app is paired (A537).
class _Views extends ConsumerWidget {
  const _Views();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final wait = waitOf(
      ref.watch(chatsProvider.select(readingOf)),
      reading: 'Reading your chats',
      failed: "Couldn't read your chats",
      again: () => ref.invalidate(chatsProvider),
    );
    final none = ref.watch(beforeFirstServerProvider);
    final blank = wait is ViewReading && ref.watch(readsNothingProvider);
    return WaitsFor(
      wait: blank || none && wait is ViewReading ? null : wait,
      builder: (context) =>
          blank ? const SizedBox.shrink() : const RailFound(under: _ViewsOf()),
    );
  }
}

/// [_Views] once the window has its chats.
class _ViewsOf extends HookConsumerWidget {
  const _ViewsOf();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final palette = Palette.of(context);
    final sizes = Sizes.of(context);
    final motion = Motion.of(context);
    final rail = ref.watch(railProvider);
    final projects = rail.view == RailView.projects;
    // The first list shows at once; only what changes after it moves. The
    // new chats you left with words in their boxes keep their rows among
    // the chats, which the list filters alike (A206). It reads them as
    // they're placed, and each row reads its own (A507).
    final chats = [
      ...ref.watch(placedChats).chats,
      ...ref.watch(draftRowsProvider),
    ];
    final project = ref.watch(openProjectProvider);
    ref.listen(openNumbersProvider, (_, _) {});
    final choices = ref.watch(railChoicesProvider);
    final scroll = useViewsScroll(ref, view: rail.view, lens: choices.lens);
    final listed = listedIn(
      chats,
      projects: projects,
      project: project,
      choices: choices,
      needing: ref.watch(neededThoughHiddenProvider),
      away: ref.watch(archivedProjectsProvider),
    );
    final focus = !projects && choices.lens == ChatsLens.focus;
    final divider = PixelLine(margin: sizes.divider, color: palette.line);
    const gap = SizedBox(height: 2);
    // The list, built here, once for each change of what it lists: the
    // layouts below place it, frame after frame as the views around it
    // fold, and never build it again (A181).
    final list = Stack(
      fit: StackFit.expand,
      children: [
        GlideScrollView.slivers(
          // Its line under the rail's head once a chat has gone under it,
          // where no line parts them, as the project's views do (polish.md,
          // *13*).
          bars: !projects || project == null ? BarsAt.head : BarsAt.none,
          controller: scroll,
          slivers: [
            ChatList(
              chats: listed,
              keeping: chats,
              project: projects ? project?.id : null,
              selecting: !projects || rail.page == null,
              grouped: !projects && choices.grouped,
              focus: focus,
              spot: ref.watch(chatsSpotProvider),
            ),
            // The list ends in the archived, its last row, which opens
            // them under it in the list's one scroll, as Home's does on
            // the phone (polish.md, *14*); in Projects, the open
            // project's (the owner, 2026-11-15, L143), folded again in
            // each; at All's foot alone, Focus having none (n20).
            SliverToBoxAdapter(
              child: Fold(
                fades: true,
                child: focus
                    ? null
                    : ArchivedChats(
                        chats: listed,
                        project: projects ? project?.id : null,
                      ),
              ),
            ),
          ],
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
    // What each view leaves out folds away kept, still and out of sight,
    // so that going between Chats and Projects builds none of it anew
    // (A181); but the project's views, which open anew with the numbers the
    // rail follows meanwhile ([openNumbersProvider]).
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Fold(
          slides: true,
          fades: true,
          keeps: true,
          child: projects ? null : const LensTabs(),
        ),
        Fold(
          fades: true,
          // Their counts rise over the views' top, as a door's does.
          cutsOpen: false,
          child: projects && project != null
              ? Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    ProjectViews(project: project, page: rail.page),
                    gap,
                    divider,
                    gap,
                  ],
                )
              : null,
        ),
        Expanded(
          child: LayoutBuilder(
            // Under the project's views, the projects take half the room
            // at most, scrolling when they need more.
            builder: (context, below) => Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Expanded(child: list),
                // The ask for a star, at Chats' foot alone (stars.md),
                // folding away with the view.
                StarFoot(shows: !projects),
                Fold(
                  fades: true,
                  keeps: true,
                  child: projects
                      ? Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            gap,
                            divider,
                            gap,
                            ConstrainedBox(
                              constraints: BoxConstraints(
                                maxHeight: below.maxHeight / 2,
                              ),
                              child: const GlideScrollView(
                                child: _ProjectsFoot(),
                              ),
                            ),
                          ],
                        )
                      : null,
                ),
              ],
            ),
          ),
        ),
      ],
    );
  }
}

/// The projects at the rail's foot, and while Projects' Find looks, those it
/// finds; Chats' lists over the views ([RailFound]). It reads Find by
/// itself, so that the layouts around it place it frame after frame, and
/// never build it (A181).
class _ProjectsFoot extends ConsumerWidget {
  const _ProjectsFoot();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final find = ref.watch(
      railFindProvider.select(
        (find) => find?.view == RailView.projects ? find : null,
      ),
    );
    return ProjectList(
      find: find == null ? '' : ref.watch(projectsFindProvider),
      picked: find?.project,
    );
  }
}
