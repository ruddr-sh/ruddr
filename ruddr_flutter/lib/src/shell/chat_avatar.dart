import 'package:flutter/widgets.dart';
import 'package:hooks_riverpod/hooks_riverpod.dart';

import '../model/chat.dart';
import '../widgets/avatar.dart';
import '../widgets/beam.dart';
import 'time.dart';

/// A chat's agent as its avatar shows it: in its project's colours, moving
/// while it works, quiet once it has worked 10 minutes with nothing new and
/// nothing running, and, with [dot], marked when it needs you or stopped.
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
    return Avatar(
      seed: chat.avatarSeed,
      colors: AvatarPalettes.of(chat.project),
      size: size,
      mark: switch (chat) {
        _ when !dot => null,
        Chat(state: AgentState.stopped) => AvatarMark.stop,
        Chat(approvals: [_, ...]) => AvatarMark.need,
        _ => null,
      },
      working: chat.state == AgentState.working,
      quiet: chat.quietAt(now),
      ring: ring,
    );
  }
}
