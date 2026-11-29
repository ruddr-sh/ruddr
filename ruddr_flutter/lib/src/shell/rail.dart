import 'package:flutter/widgets.dart';
import 'package:flutter_hooks/flutter_hooks.dart';
import 'package:hooks_riverpod/hooks_riverpod.dart';

import '../app.dart';
import '../backend/backend.dart';
import '../model/page.dart';
import '../theme/form_factor.dart';
import '../theme/motion.dart';
import '../theme/palette.dart';
import '../theme/sizes.dart';
import '../theme/tokens.dart';
import '../widgets/buttons.dart';
import '../widgets/fold.dart';
import '../widgets/glyph.dart';
import '../widgets/popover.dart';
import '../widgets/state_fade.dart';
import '../widgets/touch_target.dart';
import '../widgets/wheel_glide.dart';
import '../widgets/whole_pixels.dart';
import '../widgets/tip.dart';
import 'bring_in.dart';
import 'chat_filter.dart';
import 'chat_list.dart';
import 'chat_menu.dart';
import 'decisions_state.dart';
import 'empty_states.dart';
import 'needs_you.dart';
import 'on_its_way.dart';
import 'new_chat.dart';
import 'new_project.dart';
import 'new_team.dart';
import 'projects_rail.dart';
import 'quick_note.dart'
    show QuickNoteSheet, quickNoteAskProvider, quickNoteProvider;
import 'rail_choices.dart';
import 'rail_state.dart';
import 'roles_view.dart';
import 'whats_new.dart';
import 'window_bar.dart';
import 'window_frame.dart';
import 'window_keys.dart' show Keys;

/// The rail: its header, with its two views, Chats and Projects, the list's
/// filter ([ChatFilter]) and + for a new chat (the bell comes with what
/// backs it), + moving into a row of a desktop's window's bar over them,
/// after its mark and name; then the view it shows, around its one list of
/// chats ([_Views]).
class Rail extends ConsumerWidget {
  const Rail({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final palette = Palette.of(context);
    // A desktop's window has its bar in the rail's top row, which + ends.
    final bar = ref.watch(windowFrameProvider) != null;
    const newChat = PlusMenu();
    // As wide as the window's body gives it ([WindowBody]): as drawn, or
    // as a drag on its line left it.
    return Container(
      padding: const EdgeInsets.fromLTRB(8, 4, 8, 8),
      decoration: BoxDecoration(
        color: palette.surface,
        border: PixelBorder.of(context, right: BorderSide(color: palette.line)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          // The app's name is the door to Changes, and What's new opens from
          // it after a Reopen (design page 13): its ground reaches 6 px
          // before the mark.
          if (bar)
            WindowDrag(
              child: SizedBox(
                height: 40,
                child: Padding(
                  padding: const EdgeInsets.only(left: 2),
                  child: Row(
                    children: [
                      const ChangesDoor(child: _Lockup()),
                      const Spacer(),
                      newChat,
                    ],
                  ),
                ),
              ),
            )
          else
            const ChangesDoor(),
          SizedBox(
            height: 40,
            child: Padding(
              padding: const EdgeInsets.only(left: 8),
              child: Row(
                children: [
                  const ViewLinks(),
                  const Spacer(),
                  const ChatFilter(),
                  if (!bar) newChat,
                ],
              ),
            ),
          ),
          const SizedBox(height: 2),
          const Expanded(child: _Views()),
        ],
      ),
    );
  }
}

/// + above the list, and in the phone's app bar over Home, at the form
/// factor's size unless [small] (design page 17, +): its menu of what you
/// can start, in plain words, each with what it does under it: New chat,
/// New team…, whose sheet grows from it, Bring in…, New note…, the note
/// dialog (design page 23), New project…, whose sheet grows from it too
/// (A94), and Roles and teams, in the chat area's place (A90), each with
/// its key where it has one. On the phone, its sheet, with New chat, Bring
/// in…, New note…, whose sheet holds the note dialog ([QuickNoteSheet];
/// design page 23, The phone), and New project…; New team… and Roles and
/// teams come with their phone screens.
class PlusMenu extends HookConsumerWidget {
  const PlusMenu({super.key, this.small = true});

  /// Whether it is the small icon button, as above the rail's list.
  final bool small;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final phone = FormFactor.of(context) == FormFactor.phone;
    final teaming = useState(0);
    final projecting = useState(0);
    final noting = useState(0);
    // On the phone itself the note dialog is its sheet's; a desktop window
    // as narrow keeps its corner (A112).
    final sheetNote = phone && ref.watch(onPhoneProvider);
    final plus = Popover(
      anchor: (context, toggle) => Tip(
        tip: 'New',
        keys: Keys.newChat,
        child: IconButtonGhost(
          glyph: Glyphs.plus,
          label: 'New',
          small: small,
          onPressed: toggle,
        ),
      ),
      panel: (context, close) => MenuPanel(
        width: 300,
        children: [
          MenuItem(
            glyph: Glyphs.plus,
            label: 'New chat',
            detail: 'A new session with or without a role',
            keys: Keys.newChat,
            onTap: () {
              close();
              ref.read(newChatProvider.notifier).open();
            },
          ),
          if (!phone)
            MenuItem(
              glyph: Glyphs.team,
              label: 'New team…',
              detail: 'One coordinator agent and its members',
              onTap: () {
                close();
                ref.read(newTeamProvider.notifier).open();
                teaming.value++;
              },
            ),
          MenuItem(
            glyph: Glyphs.bringIn,
            label: 'Bring in…',
            detail: 'Import agents you run somewhere else',
            onTap: () {
              close();
              ref.read(bringInProvider.notifier).open();
            },
          ),
          // The note dialog, as Ctrl+Shift+N opens it (design page 23,
          // Menus), and on the phone in its sheet (The phone).
          MenuItem(
            glyph: Glyphs.rename,
            label: 'New note…',
            detail: "Write a note into a project's Notes",
            keys: Keys.newNote,
            onTap: () {
              close();
              if (sheetNote) {
                ref.read(quickNoteProvider.notifier).open();
                noting.value++;
              } else {
                ref.read(quickNoteAskProvider.notifier).ask();
              }
            },
          ),
          const MenuDivider(),
          MenuItem(
            glyph: Glyphs.folder,
            label: 'New project…',
            detail: 'Add a folder from where to manage agents',
            onTap: () {
              close();
              ref.read(newProjectProvider.notifier).open();
              projecting.value++;
            },
          ),
          if (!phone)
            MenuItem(
              glyph: Glyphs.role,
              label: 'Roles and teams',
              detail: 'Templates for building new agents',
              onTap: () {
                close();
                ref.read(rolesViewProvider.notifier).open();
              },
            ),
        ],
      ),
    );
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        plus,
        if (!phone) NewTeamPopover(asked: teaming.value),
        NewProjectPopover(asked: projecting.value),
        if (sheetNote) QuickNoteSheet(asked: noting.value),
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
/// (the shell page's phone, note 1).
class ViewLinks extends ConsumerWidget {
  const ViewLinks({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final view = ref.watch(railProvider.select((rail) => rail.view));
    final views = ref.read(railProvider.notifier);
    final phone = FormFactor.of(context) == FormFactor.phone;
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        RailViewLink(
          label: 'Chats',
          shown: view == RailView.chats,
          onTap: views.showChats,
        ),
        SizedBox(width: Sizes.of(context).viewLinksGap),
        RailViewLink(
          label: 'Projects',
          shown: view == RailView.projects,
          onTap: () => views.showProjects(overview: !phone),
        ),
      ],
    );
  }
}

/// A scroll controller for a list around the rail's views, which, going to
/// a view, starts the list at its top, scrolling there as its rows move
/// (motion.md, *Rail views*).
ScrollController useViewsScroll(RailView view) {
  final scroll = useWheelGlideController();
  final motion = Motion.of(useContext());
  useValueChanged<RailView, void>(view, (_, _) {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!scroll.hasClients || scroll.offset == 0) return;
      if (motion.medium == Duration.zero) return scroll.jumpTo(0);
      scroll.animateTo(0, duration: motion.medium, curve: Motion.curve);
    });
  });
  return scroll;
}

/// One of the rail's views in its header (app.css's `.rh-v a`): its name,
/// in ink while it shows, muted otherwise and darker as it is hovered, its
/// colour changing as a small change of state does (motion.md).
class RailViewLink extends HookWidget {
  const RailViewLink({
    super.key,
    required this.label,
    required this.shown,
    required this.onTap,
  });

  final String label;

  /// Whether the rail shows this view.
  final bool shown;

  final VoidCallback onTap;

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
                builder: (context, show, _) => Text(
                  label,
                  style: TextStyle(
                    fontSize: Sizes.of(context).viewLink,
                    fontWeight: FontWeight.w600,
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
/// Chats: Needs you and Not blocking, then every chat. Projects: the open
/// project's views, its chats, then every project at the foot. Both keep the
/// same [ChatList], whose chats change under it as the view does: going to
/// Projects, the project's chats glide to their places under its views and
/// the others fold away, and coming back they glide to their places by
/// activity as the others open in. What stands around it opens in, fading
/// in, as the view comes, and folds away, fading out, as it goes, so the
/// list's top moves with it: Needs you from above, the project's views and
/// the projects at the foot in their places. Either way the list scrolls
/// back to its top. Until the chats are in, Ruddr's face, once they've
/// been on their way a while, and they fade in as it goes (loading.md).
class _Views extends ConsumerWidget {
  const _Views();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final listed = ref.watch(chatsProvider);
    return WaitsFor(
      wait: waitOf(
        listed,
        reading: 'Reading your chats',
        failed: "Couldn't read your chats",
        again: () => ref.invalidate(chatsProvider),
      ),
      builder: (context) => const _ViewsOf(),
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
    final scroll = useViewsScroll(rail.view);
    // The first list shows at once; only what changes after it moves.
    final chats = ref.watch(chatsProvider).value ?? const [];
    final project = ref.watch(openProjectProvider);
    final choices = ref.watch(railChoicesProvider);
    final listed = listedIn(
      chats,
      projects: projects,
      project: project,
      choices: choices,
    );
    final decisions = ref.watch(listedDecisionsProvider);
    // A page's questions are one row, the page's (decisions.md, *Questions
    // as decisions on the page*).
    final pages = ref.watch(agentPagesProvider).value ?? const <AgentPage>[];
    final needs = needsOf(chats, decisions, pages);
    final notBlocking = notBlockingOf(chats, decisions, pages);
    final divider = PixelLine(margin: sizes.divider, color: palette.line);
    const gap = SizedBox(height: 2);
    return LayoutBuilder(
      builder: (context, room) => Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          // Needs you takes half the rail at most, and the chats keep the
          // rest.
          ConstrainedBox(
            constraints: BoxConstraints(maxHeight: (room.maxHeight + 42) / 2),
            child: Fold(
              slides: true,
              fades: true,
              child: projects
                  ? null
                  : Fold(
                      child: needs.isEmpty && notBlocking.isEmpty
                          ? EmptyStates.needsYou(context)
                          : NeedsYou(needs: needs, notBlocking: notBlocking),
                    ),
            ),
          ),
          Fold(
            fades: true,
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
                  Expanded(
                    child: Stack(
                      fit: StackFit.expand,
                      children: [
                        GlideScrollView(
                          // Its line under the rail's head once a chat has
                          // gone under it, where no line parts them, as
                          // Needs you's foot or the project's views do
                          // (polish.md, *13*).
                          bars:
                              (projects
                                  ? project == null
                                  : needs.isEmpty && notBlocking.isEmpty)
                              ? BarsAt.head
                              : BarsAt.none,
                          controller: scroll,
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.stretch,
                            children: [
                              ChatList(
                                chats: listed,
                                project: projects ? project?.id : null,
                                selecting: !projects || rail.page == null,
                                grouped: !projects && choices.grouped,
                              ),
                              // The list ends in the archived, its last
                              // row, which opens them under it in the
                              // list's one scroll, as Home's does on the
                              // phone (polish.md, *14*); in Projects, the
                              // open project's (the owner, 2026-11-15,
                              // L143), folded again in each.
                              ArchivedChats(
                                chats: listed,
                                project: projects ? project?.id : null,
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
                    ),
                  ),
                  Fold(
                    fades: true,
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
                                  child: ProjectList(),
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
      ),
    );
  }
}
