import 'dart:math' as math;

import 'package:flutter/widgets.dart';
import 'package:flutter_hooks/flutter_hooks.dart';
import 'package:hooks_riverpod/hooks_riverpod.dart';

import '../backend/backend.dart';
import '../model/chat.dart';
import '../model/page.dart';
import '../shell/chat_list.dart';
import '../shell/decisions_state.dart';
import '../shell/empty_states.dart';
import '../shell/needs_you.dart';
import '../shell/new_chat.dart';
import '../shell/whats_new.dart';
import '../theme/motion.dart';
import '../theme/palette.dart';
import '../widgets/buttons.dart';
import '../widgets/fold.dart';
import '../widgets/glyph.dart';
import '../widgets/popover.dart';
import 'app_bar.dart';
import 'machine_foot.dart';

/// Home, the phone's only root (shell.md, *Home is the phone's only root*):
/// its app bar, then Needs you and Not blocking, then every chat by
/// activity, at touch size,
/// scrolling under the app bar, and the machine at its foot. Its app bar
/// holds Chats and + for a new chat, as the desktop's rail does, then ⋮ with
/// What's new, the door to Changes (design page 13): Projects, the bell and
/// the filter come with what backs them. After an update, What's new rises
/// over it once.
class Home extends HookConsumerWidget {
  const Home({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final palette = Palette.of(context);
    // The first list shows at once; only what changes after it moves.
    final chats = ref.watch(chatsProvider).value;
    // How many times ⋮'s What's new was tapped, each opening its sheet.
    final asked = useState(0);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        PhoneAppBar(
          title: Text(
            'Chats',
            maxLines: 1,
            style: TextStyle(
              fontSize: PhoneAppBar.headingSize,
              fontWeight: FontWeight.w600,
              color: palette.ink,
            ),
          ),
          actions: [
            IconButtonGhost(
              glyph: Glyphs.plus,
              label: 'New chat',
              small: false,
              onPressed: ref.read(newChatProvider.notifier).open,
            ),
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
        ),
        // What's new, after an update, once, and from ⋮: a sheet over Home.
        _WhatsNewOnce(asked: asked.value),
        Expanded(
          child: chats == null
              ? const SizedBox.shrink()
              : _HomeList(
                  chats: chats,
                  decisions: ref.watch(listedDecisionsProvider),
                  pages: ref.watch(agentPagesProvider).value ?? const [],
                ),
        ),
        const MachineFoot(),
      ],
    );
  }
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
/// the empty state without any chat. A chat's row of decisions opens the
/// oldest on its own screen (decisions-app.md, A39's answers), or a page
/// full screen, at its first open question: a page counts once, as on the
/// desktop (round 2 of design page 2, mhome 1 and 3).
class _HomeList extends StatelessWidget {
  const _HomeList({
    required this.chats,
    required this.decisions,
    required this.pages,
  });

  final List<Chat> chats;

  /// The open decisions, with their questions.
  final List<ListedDecision> decisions;

  /// The pages agents put on their chats.
  final List<AgentPage> pages;

  /// How far the list fades out at its foot, which is also the room it leaves
  /// under its last row, so that the row can rest clear of the fade.
  static const _fade = 28.0;

  @override
  Widget build(BuildContext context) {
    final motion = Motion.of(context);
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
          // The page draws no scrollbar, for calm.
          child: ScrollConfiguration(
            behavior: ScrollConfiguration.of(
              context,
            ).copyWith(scrollbars: false),
            child: SingleChildScrollView(
              padding: const EdgeInsets.only(top: 4, bottom: _fade),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Fold(
                    child: switch ((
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
                  ChatList(chats: chats),
                ],
              ),
            ),
          ),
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
