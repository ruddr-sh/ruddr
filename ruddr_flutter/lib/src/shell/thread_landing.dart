import 'package:flutter/widgets.dart';
import 'package:hooks_riverpod/hooks_riverpod.dart';

import '../model/chat.dart';
import '../model/decision.dart';
import '../model/page.dart';
import '../model/thread.dart';
import '../theme/motion.dart';
import '../theme/palette.dart';
import '../theme/tokens.dart';
import 'decisions_state.dart';
import 'open_chat.dart';
import 'open_item.dart';

/// Where a chat's thread goes back to, from a thing's head
/// (navigation.md, *A thing's head carries its links*; design page 14,
/// rule 8): the card of [decision], where it was asked, or the newest card
/// of [page], the message that brought it. The thread lands on it and
/// rings it, reading older pages until it comes.
@immutable
final class ThreadLanding {
  const ThreadLanding._({
    required this.chat,
    required this.decision,
    required this.page,
    required this.beside,
    required this.serial,
  });

  final ChatId chat;
  final DecisionId? decision;
  final PageId? page;

  /// Whether it holds while the side panel beside the chat shows what it
  /// came from; else, as on the phone, where nothing stands beside the
  /// chat, while its chat stays open.
  final bool beside;

  /// Each landing's own, so that going back again lands again.
  final int serial;

  /// Whether [item] is the card it lands on.
  bool lands(ThreadItem item) => switch (item) {
    DecisionCard(:final decision) => decision == this.decision,
    PageCard(:final page) => page == this.page,
    _ => false,
  };

  /// Whether [panel] still shows what it came from.
  bool heldBy(SidePanel panel) => decision != null
      ? panel.decisionShown == decision
      : panel.pageShown == page;
}

/// The landing the open chat's thread makes, its card ringed, or null for
/// none. It ends once the panel shows something else or closes, or another
/// chat opens.
final threadLandingProvider =
    NotifierProvider<ThreadLandingNotifier, ThreadLanding?>(
      ThreadLandingNotifier.new,
    );

class ThreadLandingNotifier extends Notifier<ThreadLanding?> {
  var _serial = 0;

  @override
  ThreadLanding? build() {
    ref.listen(openChatIdProvider, (_, chat) {
      if (state != null && state?.chat != chat) state = null;
    });
    ref.listen(sidePanelProvider, (_, panel) {
      final landing = state;
      if (landing != null && landing.beside && !landing.heldBy(panel)) {
        state = null;
      }
    });
    return null;
  }

  void _land(
    ChatId chat, {
    DecisionId? decision,
    PageId? page,
    required bool beside,
  }) => state = ThreadLanding._(
    chat: chat,
    decision: decision,
    page: page,
    beside: beside,
    serial: ++_serial,
  );
}

/// Goes back in [chat]'s thread to the card of [decision], or the newest of
/// [page]'s, which rings (navigation.md, *A thing's head carries its
/// links*), in a window that shows decisions as [shows] says. Beside the
/// chat, the panel keeps what it showed, docked so that the chat shows:
/// another chat's opens, it in that chat's panel, coming along with the chat
/// you clicked for. In the chat's place, or
/// on the phone, the chat comes over what stood over it.
void landOnCard(
  BuildContext context,
  WidgetRef ref,
  ChatId chat, {
  DecisionId? decision,
  PageId? page,
  required DecisionShows shows,
}) {
  final beside = shows == DecisionShows.besideChat;
  if (shows == DecisionShows.ownScreen) {
    openThreadOver(ref, chat);
  } else if (!beside) {
    openItem(ref, chat, shows: shows);
  } else {
    final panel = ref.read(sidePanelProvider.notifier);
    final was = ref.read(sidePanelProvider);
    final owner = ref.read(panelOwnerProvider);
    if (owner is! ChatId || owner != chat) {
      ref.read(openChatIdProvider.notifier).open(chat);
      if (decision != null) panel.bring(decision);
      if (page != null) panel.bringPage(page, shows: was.pageShows);
    }
    final now = ref.read(sidePanelProvider);
    if (now.fillsWindow) panel.collapse();
  }
  ref
      .read(threadLandingProvider.notifier)
      ._land(chat, decision: decision, page: page, beside: beside);
}

/// A card in the thread, ringed while [on] (design page 14's `.cring`): an
/// outline just outside it, which fades in and out (motion.md, *The
/// thread*).
class CardRing extends StatelessWidget {
  const CardRing({super.key, required this.on, required this.child});

  final bool on;
  final Widget child;

  /// What the ring itself is known by, apart from the card it rings.
  static const ring = ValueKey('card ring');

  /// How far outside the card it stands, and its corners, the card's and
  /// that (`.cring`; look.md, *Corners*).
  static const _out = 5.0;
  static final _corners = Radii.around(Radii.card, _out);

  @override
  Widget build(BuildContext context) {
    final palette = Palette.of(context);
    return Stack(
      clipBehavior: Clip.none,
      children: [
        child,
        Positioned(
          key: ring,
          left: -_out,
          top: -_out,
          right: -_out,
          bottom: -_out,
          child: IgnorePointer(
            child: AnimatedOpacity(
              opacity: on ? 1 : 0,
              duration: Motion.of(context).short,
              curve: Motion.curve,
              child: DecoratedBox(
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(_corners),
                  border: Border.all(
                    color: palette.ink3,
                    width: 1.5,
                    strokeAlign: BorderSide.strokeAlignOutside,
                  ),
                ),
              ),
            ),
          ),
        ),
      ],
    );
  }
}
