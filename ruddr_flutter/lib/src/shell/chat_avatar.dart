import 'dart:ui' show ImageFilter;

import 'package:flutter/widgets.dart';
import 'package:hooks_riverpod/hooks_riverpod.dart';

import '../backend/backend.dart';
import '../model/chat.dart';
import '../model/project.dart' show ProjectPalette;
import '../theme/palette.dart';
import '../widgets/avatar.dart';
import '../widgets/beam.dart';
import '../widgets/cross_fade.dart';
import '../widgets/glyph.dart';
import '../widgets/shown_fade.dart';
import '../widgets/state_fade.dart';
import '../widgets/tip.dart';
import '../widgets/touch_target.dart';
import 'chat_draws.dart';
import 'news.dart';
import 'team.dart';
import 'time.dart';

/// The dot a list row carries for [chat], as [ChatAvatar] draws it and the
/// row's name is bold beside it: a stop in its team, once it reaches you,
/// for as long as its agent is stopped, then what came since you last saw
/// the chat that needs you, an Allow? among it ([newsIn]), which seeing
/// the chat clears whatever still waits (L158); then its agent's
/// interruption, while it goes on by itself ([interruptedMarks], L217);
/// null when none. A usage limit that holds it wears the gray dot over
/// news, the same dot every avatar of it wears (S219, A165; the limits
/// page's `#wait`, pin 2).
AvatarMark? rowMarkOf(WidgetRef ref, Chat chat) => _rowMark(
  chat,
  stopped: ref.watch(
    rowCallsProvider.select((calls) => calls.stopped.contains(chat.id)),
  ),
  news: ref.watch(chatNewsProvider(chat.id)),
);

/// [rowMarkOf], as [calls] mark the window's rows: for what reads the marks of
/// many of them, which watches those alone, once.
AvatarMark? rowMarkBy(RowCalls calls, Chat chat) => _rowMark(
  chat,
  stopped: calls.stopped.contains(chat.id),
  news: calls.news.contains(chat.id),
);

AvatarMark? _rowMark(Chat chat, {required bool stopped, required bool news}) {
  if (stopped || teamMarkOf(chat, const []) == AvatarMark.stop) {
    return AvatarMark.stop;
  }
  if (chat.heldByLimit) return AvatarMark.interrupted;
  if (news) return AvatarMark.need;
  return interruptedMarks(chat) ? AvatarMark.interrupted : null;
}

/// Whether [mark], a row's dot, calls you: a stop, or what needs you, beside
/// which its name is bold and for which its row leads the list
/// (chat-list/p1 A). The interrupted dot calls for no one, as Ruddr goes on
/// with its chat by itself (agents.md, *Its mark*; L217).
bool callsYou(AvatarMark? mark) => switch (mark) {
  AvatarMark.stop || AvatarMark.need => true,
  AvatarMark.interrupted || null => false,
};

/// What screen readers hear of what [chat]'s avatar shows in a row, its
/// [mark] first, then whether its agent works or is paused; null for one at
/// rest, which shows neither.
String? stateSaid(Chat chat, AvatarMark? mark) => switch (mark) {
  AvatarMark.need => 'Needs you',
  AvatarMark.stop => 'Stopped',
  AvatarMark.interrupted => 'Interrupted',
  null when chat.works => 'Working',
  null when chat.restsPaused => 'Paused',
  null => null,
};

/// A chat's agent as its avatar shows it: in its project's colours, moving
/// while its agent works ([Chat.works]): its own turn, as its machine tells
/// it, or a command it left running in the background, quiet once
/// it has worked 10 minutes with nothing new and nothing running, faded and
/// still while it is paused (the shell page, pauseone, note 2), but while
/// it goes on from a restart's pause by itself, its gray dot saying so
/// ([Chat.restsPaused]; startup/p2 A; design page 41, section 4), and, with
/// [dot], marked when it stopped, for as long as it is, or with news that
/// needs you, until you see the chat, whatever still waits there: an
/// Allow?, a decision waiting on you, an answer to a message of yours or a
/// thread's reply that came since you last saw it (round 2 of design page
/// 2, rlist 4 to 7; L158; [rowMarkOf], [newsIn]); a mere update marks
/// nothing. A coordinator's dot speaks for its team too: a member's stop
/// once it reaches you, as Needs you lists it, or a member's news since you
/// saw its chat or the coordinator's, marks it. Without [dot], with
/// [waits], a ring a pick of its model or effort waiting for its turn's
/// end, as its header's avatar has (picker.md). With [agentMark], its
/// agent's mark, bare at its foot on the left, facing the dot, while it's
/// true ([AgentFoot]). Another face drawn for it,
/// as a new chat's before its first message, cross-fades in over the one
/// before, wherever it shows (A177); another chat in its place comes at
/// once.
class ChatAvatar extends HookConsumerWidget {
  const ChatAvatar({
    super.key,
    required this.chat,
    this.size = 32,
    this.dot = true,
    this.waits = false,
    this.agentMark,
    this.ring,
    this.moving,
    this.quiet,
    this.bare = false,
  });

  final Chat chat;
  final double size;

  /// Whether its agent is quiet, for one whose [chat] can be behind in when its
  /// latest line came, as a list's row's is ([chatQuietProvider]); null reads
  /// it of [chat].
  final bool? quiet;

  /// Whether it moves as a working agent's does, whatever its agent does,
  /// as while its chat's history is on its way (L100); null moves it while
  /// its agent works.
  final bool? moving;

  /// Whether it carries the dot, as the rail's rows do.
  final bool dot;

  /// Whether, without [dot], it carries the ring of a pick that
  /// waits ([Chat.pickWaits]): what it runs on, or its role; it fades in
  /// and out with it.
  final bool waits;

  /// Whether it shows its agent's mark at its foot ([AgentFoot]), as a
  /// list's avatar does while Ctrl is held (small-r2/p3, 4); it fades in
  /// and out with it. Null where it never does, as everywhere but the list.
  final bool? agentMark;

  /// The ground it sits on (app.css's `--ring`).
  final Color? ring;

  /// As [Avatar.bare].
  final bool bare;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final now = useTime(
      ref.watch(clockProvider),
      (_) => quiet == null ? chat.quietFrom : null,
    );
    return ChatFace(
      chatFaceOf(chat),
      size: size,
      mark: dot ? rowMarkOf(ref, chat) : null,
      moving: moving,
      quiet: quiet ?? chat.quietAt(now),
      waits: waits,
      agentMark: agentMark,
      ring: ring,
      bare: bare,
    );
  }
}

/// What a chat's avatar draws of it, whatever its dot and the time
/// ([ChatFace]).
typedef ChatFaceDraws = ({
  ChatId chat,
  String seed,
  ProjectPalette palette,
  AgentKind kind,
  bool works,
  bool rests,
  bool pickWaits,
});

/// What [chat]'s avatar draws of it.
ChatFaceDraws chatFaceOf(Chat chat) => (
  chat: chat.id,
  seed: chat.avatarSeed,
  palette: chat.palette,
  kind: chat.kind,
  works: chat.works,
  rests: chat.restsPaused && !chat.works,
  pickWaits: chat.pickWaits,
);

/// Chat [chat]'s avatar with no dot, beside what names it or where what it
/// writes will come: handed the chat's id, it reads what it draws of it, so
/// that what holds it builds for none of the chat's news (A547). While the
/// window has no such chat, it's [orElse].
class FaceOf extends HookConsumerWidget {
  const FaceOf({
    super.key,
    required this.chat,
    required this.size,
    this.ring,
    this.moving,
    this.bare = false,
    this.orElse = const SizedBox.shrink(),
  });

  final ChatId chat;
  final double size;

  /// As [ChatAvatar]'s.
  final Color? ring;
  final bool? moving;

  /// As [Avatar.bare].
  final bool bare;
  final Widget orElse;

  @override
  Widget build(BuildContext context, WidgetRef ref) =>
      switch (useDrawn(ref, drawnOf(chat, chatFaceOf))) {
        final draws? => ChatFace(
          draws,
          size: size,
          quiet: ref.watch(chatQuietProvider(chat)),
          moving: moving,
          ring: ring,
          bare: bare,
        ),
        null => orElse,
      };
}

/// A chat's avatar as [ChatAvatar] says it, from [draws] alone, with the
/// [mark] and the [quiet] it has now.
class ChatFace extends ConsumerWidget {
  const ChatFace(
    this.draws, {
    super.key,
    required this.size,
    required this.quiet,
    this.mark,
    this.moving,
    this.waits = false,
    this.agentMark,
    this.ring,
    this.bare = false,
  });

  final ChatFaceDraws draws;
  final double size;
  final bool quiet;
  final AvatarMark? mark;

  /// As [ChatAvatar]'s.
  final bool? moving;
  final bool waits;
  final bool? agentMark;
  final Color? ring;

  /// As [Avatar.bare].
  final bool bare;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final avatar = KeyedSubtree(
      key: ValueKey(draws.chat),
      child: CrossFade(
        child: Avatar(
          key: ValueKey(draws.seed),
          seed: draws.seed,
          colors: AvatarPalettes.of(draws.palette),
          size: size,
          mark: mark,
          working: moving ?? draws.works,
          quiet: quiet,
          ring: ring,
          bare: bare,
          dim: draws.rests,
        ),
      ),
    );
    final agentMark = this.agentMark;
    if (!waits && agentMark == null) return avatar;
    final ground = ring ?? Palette.of(context).surface;
    return Stack(
      clipBehavior: Clip.none,
      children: [
        avatar,
        if (waits)
          // Over the corner, 3 px past it, where a dot would be: the ground
          // inside a 1.5 px ring, ringed by the ground (`.agring`).
          Positioned(
            right: -3,
            bottom: -3,
            width: 10,
            height: 10,
            child: ShownFade(
              shown: draws.pickWaits,
              child: PickRing(ground: ground),
            ),
          ),
        if (agentMark != null)
          // Over its other corner, 2 px past it, as the dot faces it
          // (design page 97's `.av .mk`).
          Positioned(
            left: -2,
            bottom: -2,
            width: AgentFoot.box,
            height: AgentFoot.box,
            child: ShownFade(
              shown: agentMark,
              rest: const SizedBox.shrink(),
              child: AgentFoot(
                mark: agentMarkOf(ref.watch(agentProvider(draws.kind))),
                ground: ground,
              ),
            ),
          ),
      ],
    );
  }
}

/// An agent's own [mark] at an avatar's foot (picker.md, *The list names it
/// on a hover, and with Ctrl*; design page 97 v4): bare, with no ground of
/// its own (n11: "Can we remove the icon background?"), in quiet ink, a
/// hairline of [ground], what the avatar sits on, around it keeping it
/// apart from the face (`.av .mk svg`'s drop shadows).
class AgentFoot extends StatelessWidget {
  const AgentFoot({super.key, required this.mark, required this.ground});

  final GlyphData mark;
  final Color ground;

  /// The square it stands centred in, over the avatar's corner.
  static const box = 12.0;

  /// How big the mark is drawn, and how far its hairline reaches past it.
  static const _size = 8.5;
  static const _hairline = .8;

  @override
  Widget build(BuildContext context) => Center(
    child: Stack(
      children: [
        ImageFiltered(
          imageFilter: ImageFilter.dilate(
            radiusX: _hairline,
            radiusY: _hairline,
          ),
          child: Glyph(mark, size: _size, color: ground),
        ),
        Glyph(mark, size: _size, color: Palette.of(context).ink2),
      ],
    ),
  );
}

/// The ring a pick waiting for its agent's turn's end shows (design page 12,
/// `.agring` on an avatar, `.mdlv.wait` in the team's strip): [ground]
/// inside a ring of ink [stroke] thick, itself ringed by [ground].
class PickRing extends StatelessWidget {
  const PickRing({super.key, required this.ground, this.stroke = 1.5});

  final Color ground;

  /// How thick its ring of ink is.
  final double stroke;

  @override
  Widget build(BuildContext context) => DecoratedBox(
    decoration: BoxDecoration(
      color: ground,
      shape: BoxShape.circle,
      border: Border.all(color: Palette.of(context).ink3, width: stroke),
      boxShadow: [BoxShadow(color: ground, spreadRadius: 1.5)],
    ),
  );
}

/// An avatar, [child], as a button: a click or a tap does [onTap], screen
/// readers name it [label], which is its tip, a long press showing it on
/// the phone, as every icon's (navigation.md, rule 1; A250), and while the
/// pointer rests on it [over] shows
/// over it, [outset] past its edge, from none to whole by `t` as a small
/// change of state does (motion.md). Its agent's, the door to its card,
/// wears a ring of the line (`.agw.open`); a new chat's, before its first
/// message, its face darkened under ↻ ([NewChatFace]; A177). On the phone
/// it takes a thumb's touch.
class AvatarButton extends StatefulWidget {
  const AvatarButton({
    super.key,
    required this.label,
    required this.onTap,
    required this.over,
    this.outset = 0,
    required this.child,
  });

  final String label;
  final VoidCallback onTap;
  final Widget Function(BuildContext context, double t) over;
  final double outset;
  final Widget child;

  @override
  State<AvatarButton> createState() => _AvatarButtonState();
}

class _AvatarButtonState extends State<AvatarButton> {
  var _hovered = false;

  @override
  Widget build(BuildContext context) {
    final outset = widget.outset;
    // Its tip inside its touch room, which a touch beside it reaches, as
    // its press is.
    return TouchTarget(
      child: Tip(
        tip: widget.label,
        onPhone: true,
        excludeFromSemantics: true,
        child: Semantics(
          button: true,
          label: widget.label,
          child: MouseRegion(
            cursor: SystemMouseCursors.click,
            onEnter: (_) => setState(() => _hovered = true),
            onExit: (_) => setState(() => _hovered = false),
            child: GestureDetector(
              behavior: HitTestBehavior.opaque,
              onTap: widget.onTap,
              child: Stack(
                clipBehavior: Clip.none,
                children: [
                  widget.child,
                  Positioned(
                    left: -outset,
                    top: -outset,
                    right: -outset,
                    bottom: -outset,
                    child: IgnorePointer(
                      child: StateFade(
                        on: _hovered,
                        builder: (context, t, _) => widget.over(context, t),
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
