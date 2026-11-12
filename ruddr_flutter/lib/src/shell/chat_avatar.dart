import 'package:flutter/widgets.dart';
import 'package:hooks_riverpod/hooks_riverpod.dart';

import '../backend/backend.dart';
import '../model/chat.dart';
import '../widgets/avatar.dart';
import '../widgets/beam.dart';
import 'news.dart';
import 'team.dart';
import 'time.dart';

/// The dot a list row carries for [chat], as [ChatAvatar] draws it and the
/// row's name is bold beside it: a stop or an Allow? in its team, once it
/// reaches you, then news that needs you ([newsIn]); null when none.
AvatarMark? rowMarkOf(WidgetRef ref, Chat chat) =>
    (chat.members.isEmpty
        ? teamMarkOf(chat, const [])
        : ref.watch(
            chatsProvider.select(
              (chats) =>
                  teamMarkOf(chat, membersOf(chat, chats.value ?? const [])),
            ),
          )) ??
    (ref.watch(chatNewsProvider(chat.id)) ? AvatarMark.need : null);

/// A chat's agent as its avatar shows it: in its project's colours, moving
/// while it works or runs a command it left in the background, quiet once
/// it has worked 10 minutes with nothing new and nothing running, faded and
/// still while it is paused (the shell page, pauseone, note 2), and, with
/// [dot], marked when it needs you or stopped: an Allow? or a stop, and
/// news that needs you, a decision waiting on you or an answer to a message
/// of yours, until you see the chat (round 2 of design page 2, rlist 4 to
/// 7; [newsIn]); a mere update marks nothing. A coordinator's dot speaks
/// for its team too: a member's stop or Allow? once it reaches you, as
/// Needs you lists it, or a member's news, marks it. Without [dot], [need]
/// marks it, as a row of Needs you whose count its agent changed.
class ChatAvatar extends HookConsumerWidget {
  const ChatAvatar({
    super.key,
    required this.chat,
    this.size = 32,
    this.dot = true,
    this.need = false,
    this.ring,
  });

  final Chat chat;
  final double size;

  /// Whether it carries the dot, as the rail's rows do.
  final bool dot;

  /// Whether, without [dot], it carries the dot of what needs you.
  final bool need;

  /// The ground it sits on (app.css's `--ring`).
  final Color? ring;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final now = useTime(ref.watch(clockProvider), (_) => chat.quietFrom);
    final mark = !dot ? (need ? AvatarMark.need : null) : rowMarkOf(ref, chat);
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
