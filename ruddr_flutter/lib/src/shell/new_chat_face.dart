import 'package:flutter/widgets.dart';
import 'package:hooks_riverpod/hooks_riverpod.dart';

import '../theme/form_factor.dart';
import '../theme/palette.dart';
import '../widgets/glyph.dart';
import '../widgets/tip.dart';
import 'chat_avatar.dart';
import 'new_chat.dart';

/// A new chat's avatar in its header (design page 40, the polish page's 6;
/// polish.md, *6*; A177): until its first message goes, the button that
/// draws it another face. On the desktop its face darkens under ↻ while
/// the pointer rests on it, its tip "Another face"; on the phone, with no
/// pointer to rest, a small ↻ sits on its corner. A click or a tap draws
/// another face from a new seed, in its project's colours still, cross-
/// fading in ([ChatAvatar]) as often as you like: its row in the list takes
/// it at once, and its first message starts its agent with it. Once that
/// message went, it's its face alone, its own for its agent's life.
class NewChatFace extends ConsumerWidget {
  const NewChatFace({super.key, required this.draft, required this.ring});

  final NewChat draft;

  /// The ground it sits on.
  final Color ring;

  /// What its tip says, and what screen readers name it.
  static const tip = 'Another face';

  /// The ↻ on its darkened face, white in both themes, as the page draws
  /// it (`.spin`).
  static const _onDark = Color(0xFFFFFFFF);

  /// What darkens its face under ↻: the light theme's ink at 55%, as the
  /// page draws it (`.spin`), in both themes, so that the dark theme's face
  /// darkens too rather than taking its near-white ink.
  static final _darkening = Palette.light.ink.withValues(alpha: .55);

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final face = ChatAvatar(chat: draft.chat, size: 24, dot: false, ring: ring);
    // Once its first message set its start off, its face is its own.
    if (draft.starting != null) return face;
    final palette = Palette.of(context);
    final phone = FormFactor.of(context) == FormFactor.phone;
    return Tip(
      tip: tip,
      excludeFromSemantics: true,
      child: AvatarButton(
        label: tip,
        onTap: ref.read(newChatProvider.notifier).anotherFace,
        // Its face darkened under ↻ (`.spin`), on the desktop.
        over: (context, t) => phone || t == 0
            ? const SizedBox.shrink()
            : Opacity(
                opacity: t,
                child: DecoratedBox(
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    color: _darkening,
                  ),
                  child: const Center(
                    child: Glyph(Glyphs.spin, size: 14, color: _onDark),
                  ),
                ),
              ),
        child: phone
            ? Stack(
                clipBehavior: Clip.none,
                children: [
                  face,
                  // On its corner, 5 px past it, ringed by the ground
                  // (`.spinb`).
                  Positioned(
                    right: -5,
                    bottom: -5,
                    width: 18,
                    height: 18,
                    child: DecoratedBox(
                      decoration: BoxDecoration(
                        shape: BoxShape.circle,
                        color: palette.ink,
                        boxShadow: [BoxShadow(color: ring, spreadRadius: 2)],
                      ),
                      child: Center(
                        child: Glyph(
                          Glyphs.spin,
                          size: 11,
                          color: palette.page,
                        ),
                      ),
                    ),
                  ),
                ],
              )
            : face,
      ),
    );
  }
}
