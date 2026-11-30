import 'dart:math' as math;

import 'package:flutter/widgets.dart';
import 'package:flutter_hooks/flutter_hooks.dart';
import 'package:hooks_riverpod/hooks_riverpod.dart';

import '../backend/backend.dart';
import '../model/chat.dart';
import '../model/page.dart';
import '../model/project.dart';
import '../shell/chat_filter.dart';
import '../shell/chat_list.dart';
import '../shell/decisions_state.dart';
import '../shell/empty_states.dart';
import '../shell/needs_you.dart';
import '../shell/on_its_way.dart';
import '../shell/out_of_reach.dart';
import '../shell/chat_menu.dart';
import '../shell/projects_rail.dart';
import '../shell/rail.dart';
import '../shell/rail_choices.dart';
import '../shell/rail_state.dart';
import '../shell/whats_new.dart';
import '../theme/motion.dart';
import '../theme/palette.dart';
import '../theme/sizes.dart';
import '../widgets/buttons.dart';
import '../widgets/fold.dart';
import '../widgets/glyph.dart';
import '../widgets/popover.dart';
import '../widgets/wheel_glide.dart';
import '../widgets/whole_pixels.dart';
import 'app_bar.dart';
import 'machine_foot.dart';

/// Home, the phone's only root (shell.md, *Home is the phone's only root*):
/// its app bar, then the rail's view, at touch size, scrolling under the
/// app bar: in Chats, Needs you and Not blocking, then every chat by
/// activity, with the machine at its foot; in Projects, the open project's
/// views, each opening as a screen, then its chats, with every project at
/// its foot, under your thumb (the shell page's phone, notes 1 to 3). Going
/// from one to the other moves as the rail's views do (motion.md, *Rail
/// views*). Its app bar holds Chats and Projects, the list's filter
/// ([ChatFilter]) and + for a new chat, in the open project in Projects, as
/// the desktop's rail does, then ⋮ with What's new, the door to Changes
/// (design page 13): the bell comes with what backs it. After an update,
/// What's new rises over it once.
class Home extends HookConsumerWidget {
  const Home({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    // The first list shows at once; only what changes after it moves.
    // Until it's in, Ruddr's face once it has been on its way a while
    // (loading.md).
    final listed = ref.watch(chatsProvider);
    final chats = listed.value;
    final lost = ref.watch(serverReachProvider.select((reach) => reach.lost));
    final projects =
        ref.watch(railProvider.select((rail) => rail.view)) ==
        RailView.projects;
    final project = projects ? ref.watch(openProjectProvider) : null;
    // How many times ⋮'s What's new was tapped, each opening its sheet.
    final asked = useState(0);
    final bar = PhoneAppBar(
      title: const ViewLinks(),
      actions: [
        // The filter, its sheet holding the projects' ticks and Group by
        // project (the shell page's phone, note 3).
        const ChatFilter(small: false),
        // +, its sheet holding New chat and Bring in… (design page 17's
        // phone).
        const PlusMenu(small: false),
        // ⋮, with What's new, the door to Changes (design page 13).
        Popover(
          anchor: (context, toggle) => IconButtonGhost(
            glyph: Glyphs.more,
            label: 'More',
            small: false,
            onPressed: toggle,
          ),
          panel: (context, close) => MenuPanel(
            children: [
              MenuItem(
                label: 'What\'s new',
                onTap: () {
                  close();
                  asked.value++;
                },
              ),
            ],
          ),
        ),
      ],
    );
    // What's new, after an update, once, and from ⋮: a sheet over Home.
    final whatsNew = _WhatsNewOnce(asked: asked.value);
    final list = Expanded(
      child: WaitsFor(
        wait: waitOf(
          listed,
          reading: 'Reading your chats',
          failed: "Couldn't read your chats",
          again: () => ref.invalidate(chatsProvider),
        ),
        builder: (context) => _HomeList(
          chats: chats!,
          decisions: ref.watch(listedDecisionsProvider),
          pages: ref.watch(agentPagesProvider).value ?? const [],
          projects: projects,
          project: project,
          choices: ref.watch(railChoicesProvider),
        ),
      ),
    );
    // At its foot, the machine in Chats, and in Projects every project,
    // where the machine was, fading in and out as the views change; under
    // them, while the server can't be reached, the foot that says so, as
    // the machine's does in Chats.
    final machine = Fold(
      fades: true,
      child: projects ? null : const MachineFoot(),
    );
    final lostFoot = Fold(
      fades: true,
      child: projects && lost ? const MachineFoot() : null,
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
          list,
          machine,
          Fold(
            fades: true,
            child: projects ? _ProjectsFoot(most: room.maxHeight / 2) : null,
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
  const _ProjectsFoot({required this.most});

  /// How tall it can be at most.
  final double most;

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
    child: const GlideScrollView(child: ProjectList()),
  );
}

/// What's new after an update, once, with what the server's first answer
/// brings (design page 13's phone), and each time [asked] changes, as ⋮'s
/// What's new is tapped, on the latest changes: the phone's sheet rising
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

/// Needs you and Not blocking over every chat, in one list that scrolls
/// under the app bar and fades out at its foot (app.css's `.ph-list`), or
/// the empty state without any chat; in Projects, the open project's views
/// over its chats. A chat's row of decisions opens the oldest on its own
/// screen (decisions-app.md, A39's answers), or a page full screen, at its
/// first open question: a page counts once, as on the desktop (round 2 of
/// design page 2, mhome 1 and 3). The list of chats stays as the view
/// changes, as the rail's does (motion.md, *Rail views*): going to
/// Projects, the project's chats glide to their places under its views as
/// the others fold away, its views fade in and Needs you folds up, fading,
/// and coming back, the reverse; the list scrolls back to its top.
class _HomeList extends HookWidget {
  const _HomeList({
    required this.chats,
    required this.decisions,
    required this.pages,
    required this.projects,
    required this.project,
    required this.choices,
  });

  final List<Chat> chats;

  /// The open decisions, with their questions.
  final List<ListedDecision> decisions;

  /// The pages agents put on their chats.
  final List<AgentPage> pages;

  /// Whether it shows Projects.
  final bool projects;

  /// The project open in Projects, while it shows Projects and one is.
  final Project? project;

  /// How the list shows in Chats.
  final RailChoices choices;

  /// How far the list fades out at its foot, which is also the room it leaves
  /// under its last row, so that the row can rest clear of the fade.
  static const _fade = 28.0;

  @override
  Widget build(BuildContext context) {
    final motion = Motion.of(context);
    final palette = Palette.of(context);
    final project = this.project;
    final listed = listedIn(
      chats,
      projects: projects,
      project: project,
      choices: choices,
    );
    final scroll = useViewsScroll(
      projects ? RailView.projects : RailView.chats,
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
          child: GlideScrollView(
            bars: BarsAt.head,
            controller: scroll,
            padding: const EdgeInsets.only(top: 4, bottom: _fade),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Fold(
                  slides: true,
                  fades: true,
                  child: projects
                      ? null
                      : switch ((
                          needsOf(chats, decisions, pages),
                          notBlockingOf(chats, decisions, pages),
                        )) {
                          ([], []) => EmptyStates.needsYou(context),
                          (final needs, final notBlocking) => NeedsYou(
                            needs: needs,
                            notBlocking: notBlocking,
                          ),
                        },
                ),
                // The project's views open as screens over Home, so none
                // is selected here.
                Fold(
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
                ChatList(
                  chats: listed,
                  project: project?.id,
                  grouped: !projects && choices.grouped,
                ),
                // The list ends in the archived, as the rail's does (A89a's
                // answers); in Projects, the open project's (the owner,
                // 2026-11-15, L143), folded again in each.
                ArchivedChats(
                  chats: listed,
                  project: projects ? project?.id : null,
                ),
              ],
            ),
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
