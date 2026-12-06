import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:hooks_riverpod/hooks_riverpod.dart';

import '../theme/form_factor.dart';
import '../theme/palette.dart';
import '../widgets/glyph.dart';
import '../widgets/state_fade.dart';
import '../widgets/tip.dart';
import '../widgets/touch_target.dart';
import '../widgets/unselected.dart';
import 'agent_card.dart';
import 'chat_avatar.dart';
import 'new_chat.dart';
import 'role_menu.dart' show teamsToStartProvider;

/// A new chat's avatar in its header, until its first message goes: the
/// door to its card, as a running chat's is (picker.md, *It lives with the
/// agent*; A140), and on its corner the small button that draws it another
/// face (polish.md, *6*; A177; the coordinator's ruling on A140: the owner's
/// "a small recycle button"). On the desktop ↻ shows while the pointer rests
/// on the avatar, its tip "Another face"; on the phone, with no pointer to
/// rest, it sits there always. A click or a tap on ↻ draws another face from
/// a new seed, in its project's colours still, cross-fading in
/// ([ChatAvatar]) as often as you like: its row in the list takes it at
/// once, and its first message starts its agent with it. Once that message
/// went, it's its face alone, its own for its agent's life.
class NewChatFace extends ConsumerStatefulWidget {
  const NewChatFace({super.key, required this.draft, required this.ring});

  final NewChat draft;

  /// The ground it sits on.
  final Color ring;

  /// What ↻'s tip says, and what screen readers name it.
  static const tip = 'Another face';

  /// How wide ↻ is, and how far past the avatar's corner it stands
  /// (`.spinb`).
  static const corner = 18.0;
  static const past = 5.0;

  @override
  ConsumerState<NewChatFace> createState() => _NewChatFaceState();
}

class _NewChatFaceState extends ConsumerState<NewChatFace> {
  /// Whether the pointer rests on the avatar, or on ↻.
  var _onFace = false;
  var _onCorner = false;

  @override
  Widget build(BuildContext context) {
    final draft = widget.draft;
    final ring = widget.ring;
    final face = ChatAvatar(chat: draft.chat, size: 24, dot: false, ring: ring);
    // Once its first message set its start off, its face is its own.
    if (draft.starting != null) return face;
    final palette = Palette.of(context);
    final phone = FormFactor.of(context) == FormFactor.phone;
    final tip = newChatTip(ref, draft);
    // The team templates its card's Role offers on the desktop, in a
    // project, read while its avatar shows, so that the card opens with
    // them whole, as a running chat's roles are (L215): kept, not drawn.
    if (draft.project case final project? when !phone) {
      ref.listen(teamsToStartProvider(project.id), (_, _) {});
    }
    return _CornerStack(
      children: [
        MouseRegion(
          onEnter: (_) => setState(() => _onFace = true),
          onExit: (_) => setState(() => _onFace = false),
          child: CardDoor(
            label: tip,
            tipped: (child) =>
                phone ? child : Tooltip(message: tip, child: child),
            openOn: ref.watch(
              agentCardAsksProvider.select((asks) => asks[NewChat.id]),
            ),
            card: (context) => const NewChatCard(),
            child: face,
          ),
        ),
        Positioned(
          right: -NewChatFace.past,
          bottom: -NewChatFace.past,
          width: NewChatFace.corner,
          height: NewChatFace.corner,
          child: StateFade(
            on: phone || _onFace || _onCorner,
            builder: (context, t, corner) => IgnorePointer(
              ignoring: t == 0,
              child: Opacity(opacity: t, child: corner),
            ),
            // It takes the pointer on its circle alone, so that a touch on
            // the face beside it, as at its middle, opens the card: a touch
            // on a control stays with it (TouchTargets).
            child: ClipOval(
              clipBehavior: Clip.none,
              child: MouseRegion(
                cursor: SystemMouseCursors.click,
                onEnter: (_) => setState(() => _onCorner = true),
                onExit: (_) => setState(() => _onCorner = false),
                child: Tip(
                  tip: NewChatFace.tip,
                  excludeFromSemantics: true,
                  child: TouchTarget(
                    child: Semantics(
                      button: true,
                      label: NewChatFace.tip,
                      child: Unselected(
                        child: GestureDetector(
                          behavior: HitTestBehavior.opaque,
                          onTap: ref.read(newChatProvider.notifier).anotherFace,
                          // Ringed by the ground (`.spinb`).
                          child: DecoratedBox(
                            decoration: BoxDecoration(
                              shape: BoxShape.circle,
                              color: palette.ink,
                              boxShadow: [
                                BoxShadow(color: ring, spreadRadius: 2),
                              ],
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
                      ),
                    ),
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

/// A stack whose children past its edges take the pointer there too, as ↻
/// on a new chat's avatar's corner: a stack takes none outside its own
/// size.
class _CornerStack extends Stack {
  const _CornerStack({super.children}) : super(clipBehavior: Clip.none);

  @override
  RenderStack createRenderObject(BuildContext context) => _RenderCornerStack(
    alignment: alignment,
    textDirection: textDirection ?? Directionality.maybeOf(context),
    fit: fit,
    clipBehavior: clipBehavior,
  );
}

class _RenderCornerStack extends RenderStack {
  _RenderCornerStack({
    super.alignment,
    super.textDirection,
    super.fit,
    super.clipBehavior,
  });

  @override
  bool hitTest(BoxHitTestResult result, {required Offset position}) {
    if (hitTestChildren(result, position: position)) {
      result.add(BoxHitTestEntry(this, position));
      return true;
    }
    return false;
  }
}
