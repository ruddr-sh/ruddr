import 'package:flutter/widgets.dart';
import 'package:hooks_riverpod/hooks_riverpod.dart';

import '../backend/backend.dart';
import '../model/chat.dart';
import '../model/decision.dart';
import '../widgets/avatar.dart';
import '../widgets/beam.dart';
import 'team.dart';
import 'time.dart';

/// A chat's agent as its avatar shows it: in its project's colours, moving
/// while it works or runs a command it left in the background, quiet once
/// it has worked 10 minutes with nothing new and nothing running, faded and
/// still while it is paused (the shell page, pauseone, note 2), and, with
/// [dot], marked when it needs you or stopped: an Allow? or a decision its
/// agent waits for marks it as needing you. A coordinator's dot speaks for
/// its team too: a member's stop or Allow? once it reaches you, as Needs you
/// lists it, or a decision a member waits for, marks it.
class ChatAvatar extends HookConsumerWidget {
  const ChatAvatar({
    super.key,
    required this.chat,
    this.size = 32,
    this.dot = true,
    this.ring,
  });

  final Chat chat;
  final double size;

  /// Whether it carries the dot, as the rail's rows do.
  final bool dot;

  /// The ground it sits on (app.css's `--ring`).
  final Color? ring;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final now = useTime(ref.watch(clockProvider), (_) => chat.quietFrom);
    final team = {chat.id, for (final member in chat.members) member.chat};
    final mark = !dot
        ? null
        : (chat.members.isEmpty
                  ? teamMarkOf(chat, const [])
                  : ref.watch(
                      chatsProvider.select(
                        (chats) => teamMarkOf(
                          chat,
                          membersOf(chat, chats.value ?? const []),
                        ),
                      ),
                    )) ??
              (ref.watch(
                    decisionsProvider.select(
                      (decisions) => waitsIn(team, decisions.value),
                    ),
                  )
                  ? AvatarMark.need
                  : null);
    return Avatar(
      seed: chat.avatarSeed,
      colors: AvatarPalettes.of(chat.palette),
      size: size,
      mark: mark,
      working: chat.atWork && !chat.paused,
      quiet: chat.quietAt(now),
      ring: ring,
      dim: chat.paused,
    );
  }
}
