import 'package:flutter/widgets.dart';
import 'package:hooks_riverpod/hooks_riverpod.dart';

import '../theme/form_factor.dart';
import '../theme/palette.dart';
import '../widgets/glyph.dart';
import '../widgets/tip.dart';
import 'chat_avatar.dart';
import 'new_chat.dart';

/// A new chat's avatar in its header, until its first message goes: the
/// button that draws it another face, and only that (polish.md, *6*; the
/// owner, 2026-12-07: "Clicking on the avatar on a new chat should only be
/// the change of the avatar, with the entire avatar overlayed by the change
/// button"; design page 70, section 1; A262). Its card stands in its chat
/// area instead ([NewChatCard]). On the desktop the whole avatar dims under
/// ↻ while the pointer rests on it, its tip "Another face"; on the phone,
/// with no pointer to rest, its face shows whole, ↻ a small badge at its
/// corner always, in its ground's ring (the owner, 2026-12-16: "it is
/// impossible to see the generated avatar"; L432). A click or a tap draws
/// another face from a new seed, in its project's colours still,
/// cross-fading in ([ChatAvatar]) as often as you like: its row in the list
/// takes it at once, and its first message starts its agent with it. Once
/// that message went, it's its face alone, its own for its agent's life.
class NewChatFace extends ConsumerWidget {
  const NewChatFace({super.key, required this.draft, required this.ring});

  final NewChat draft;

  /// The ground it sits on.
  final Color ring;

  /// What its tip says, and what screen readers name it.
  static const tip = 'Another face';

  /// The ↻ on its dimmed face, white in both themes, as the page draws it
  /// (`.nspin`).
  static const _onDim = Color(0xFFFFFFFF);

  /// What dims its face under ↻: the light theme's ink at 55%, as the page
  /// draws it (`.nspin`), in both themes, so that the dark theme's face dims
  /// too rather than taking its near-white ink.
  static final _dim = Palette.light.ink.withValues(alpha: .55);

  /// The phone's badge: how wide it is, and how far past the face's corner
  /// it stands, as a pick's ring stands where a dot would be ([PickRing]).
  static const _badge = 12.0;
  static const _past = 3.0;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final face = ChatAvatar(chat: draft.chat, size: 24, dot: false, ring: ring);
    // Once its first message set its start off, its face is its own.
    if (draft.starting != null) return face;
    final phone = FormFactor.of(context) == FormFactor.phone;
    final button = AvatarButton(
      label: tip,
      onTap: ref.read(newChatProvider.notifier).anotherFace,
      // On the phone, ↻ a badge at its corner, the face whole; on the
      // desktop, its whole face dimmed under ↻ (`.nspin`) as the pointer
      // rests on it.
      over: (context, t) {
        if (phone) {
          return Stack(
            clipBehavior: Clip.none,
            children: [
              Positioned(
                right: -_past,
                bottom: -_past,
                width: _badge,
                height: _badge,
                child: DecoratedBox(
                  decoration: BoxDecoration(
                    color: ring,
                    shape: BoxShape.circle,
                    boxShadow: [BoxShadow(color: ring, spreadRadius: 1.5)],
                  ),
                  child: Center(
                    child: Glyph(
                      Glyphs.spin,
                      size: _badge - 2,
                      color: Palette.of(context).ink2,
                    ),
                  ),
                ),
              ),
            ],
          );
        }
        if (t == 0) return const SizedBox.shrink();
        return Opacity(
          opacity: t,
          child: DecoratedBox(
            decoration: BoxDecoration(shape: BoxShape.circle, color: _dim),
            child: const Center(
              child: Glyph(Glyphs.spin, size: 14, color: _onDim),
            ),
          ),
        );
      },
      child: face,
    );
    // Its tip as the pointer rests, as the platform has it, not the layout:
    // a desktop window narrowed to the phone's still rests on it (A186).
    return Tip(tip: tip, excludeFromSemantics: true, child: button);
  }
}
