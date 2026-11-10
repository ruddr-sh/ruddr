import 'package:flutter/widgets.dart';
import 'package:flutter_hooks/flutter_hooks.dart';
import 'package:hooks_riverpod/hooks_riverpod.dart';

import '../app.dart';
import '../backend/backend.dart';
import '../model/chat.dart';
import '../model/page.dart';
import '../theme/motion.dart';
import '../theme/palette.dart';
import '../theme/tokens.dart';
import '../widgets/buttons.dart';
import '../widgets/fold.dart';
import '../widgets/glyph.dart';
import '../widgets/state_fade.dart';
import '../widgets/touch_target.dart';
import '../widgets/whole_pixels.dart';
import 'chat_list.dart';
import 'decisions_state.dart';
import 'empty_states.dart';
import 'needs_you.dart';
import 'new_chat.dart';
import 'projects_rail.dart';
import 'rail_state.dart';
import 'window_bar.dart';
import 'window_frame.dart';

/// The rail: its header, with its two views, Chats and Projects, and + for a
/// new chat (the bell and the filter come with what backs them), which a
/// desktop's window moves into a row of its bar over them, after its mark
/// and name; then the view it shows. Chats holds Needs you, then every chat; Projects, one
/// project's views, its chats and every project at its foot. The view that
/// comes fades in, from below going to Projects and from above coming back
/// (motion.md, *Rail views*).
class Rail extends HookConsumerWidget {
  const Rail({super.key});

  /// How far a view that comes rises or comes down, as a share of its
  /// height.
  static const _rise = .02;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final palette = Palette.of(context);
    final view = ref.watch(railProvider.select((rail) => rail.view));
    // Where the view shown came from, as it came: up from below, going to
    // Projects, down from above, coming back to Chats.
    final last = useRef(view);
    final rise = useRef(0.0);
    if (view != last.value) {
      rise.value = view == RailView.projects ? _rise : -_rise;
      last.value = view;
    }
    final views = ref.read(railProvider.notifier);
    final Widget shown = switch (view) {
      RailView.chats => const _ChatsView(key: ValueKey(RailView.chats)),
      RailView.projects => const ProjectsView(key: ValueKey(RailView.projects)),
    };
    // A desktop's window has its bar in the rail's top row, which + ends.
    final bar = ref.watch(windowFrameProvider) != null;
    final newChat = IconButtonGhost(
      glyph: Glyphs.plus,
      label: 'New chat',
      onPressed: ref.read(newChatProvider.notifier).open,
    );
    return Container(
      // Ending on a whole pixel of the screen, so that the chat starts on
      // one under the desktop's zoom.
      width: onWholePixels(272, MediaQuery.devicePixelRatioOf(context)),
      padding: const EdgeInsets.fromLTRB(8, 4, 8, 8),
      decoration: BoxDecoration(
        color: palette.surface,
        border: PixelBorder.of(context, right: BorderSide(color: palette.line)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (bar)
            WindowDrag(
              child: SizedBox(
                height: 40,
                child: Padding(
                  padding: const EdgeInsets.only(left: 8),
                  child: Row(
                    children: [const _Lockup(), const Spacer(), newChat],
                  ),
                ),
              ),
            ),
          SizedBox(
            height: 40,
            child: Padding(
              padding: const EdgeInsets.only(left: 8),
              child: Row(
                children: [
                  RailViewLink(
                    label: 'Chats',
                    shown: view == RailView.chats,
                    onTap: views.showChats,
                  ),
                  const SizedBox(width: 14),
                  RailViewLink(
                    label: 'Projects',
                    shown: view == RailView.projects,
                    onTap: views.showProjects,
                  ),
                  if (!bar) ...[const Spacer(), newChat],
                ],
              ),
            ),
          ),
          const SizedBox(height: 2),
          Expanded(
            child: AnimatedSwitcher(
              duration: Motion.of(context).medium,
              switchInCurve: Motion.curve,
              switchOutCurve: Motion.reverseCurve,
              layoutBuilder: (current, previous) => Stack(
                fit: StackFit.expand,
                children: [...previous, ?current],
              ),
              // The view that comes moves; the one that goes only fades.
              transitionBuilder: (child, animation) => FadeTransition(
                opacity: animation,
                child: SlideTransition(
                  position: Tween(
                    begin: Offset(0, child.key == shown.key ? rise.value : 0),
                    end: Offset.zero,
                  ).animate(animation),
                  child: child,
                ),
              ),
              child: shown,
            ),
          ),
        ],
      ),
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
                    fontSize: FontSizes.m,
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

/// Chats: Needs you and Not blocking, then every chat.
class _ChatsView extends ConsumerWidget {
  const _ChatsView({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    // The first list shows at once; only what changes after it moves.
    final chats = ref.watch(chatsProvider).value;
    if (chats == null) return const SizedBox.shrink();
    final decisions = ref.watch(listedDecisionsProvider);
    // A page's questions are one row, the page's (decisions.md, *Questions
    // as decisions on the page*).
    final pages = ref.watch(agentPagesProvider).value ?? const <AgentPage>[];
    final needs = needsOf(chats, decisions, pages);
    final notBlocking = notBlockingOf(chats, decisions, pages);
    return LayoutBuilder(
      builder: (context, rail) => Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          // Needs you takes half the rail at most, and the chats keep the
          // rest.
          ConstrainedBox(
            constraints: BoxConstraints(maxHeight: (rail.maxHeight + 42) / 2),
            child: Fold(
              child: needs.isEmpty && notBlocking.isEmpty
                  ? EmptyStates.needsYou(context)
                  : NeedsYou(needs: needs, notBlocking: notBlocking),
            ),
          ),
          Expanded(child: _Chats(chats: chats)),
        ],
      ),
    );
  }
}

/// Every chat, scrolling under Needs you, or the empty state without any.
class _Chats extends StatelessWidget {
  const _Chats({required this.chats});

  final List<Chat> chats;

  @override
  Widget build(BuildContext context) {
    final motion = Motion.of(context);
    return Stack(
      fit: StackFit.expand,
      children: [
        // The page draws no scrollbar, for calm.
        ScrollConfiguration(
          behavior: ScrollConfiguration.of(context).copyWith(scrollbars: false),
          child: SingleChildScrollView(child: ChatList(chats: chats)),
        ),
        AnimatedSwitcher(
          duration: motion.medium,
          switchInCurve: Motion.curve,
          switchOutCurve: Motion.reverseCurve,
          child: chats.isEmpty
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
