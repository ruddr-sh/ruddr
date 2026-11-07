import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../model/chat.dart';
import '../theme/motion.dart';
import '../theme/palette.dart';
import '../theme/tokens.dart';
import 'chat_avatar.dart';
import 'empty_states.dart';
import 'open_chat.dart';
import 'thread_view.dart';

/// The chat area: the open chat, which fades in as it opens, or the empty
/// state while none is open.
class ChatArea extends ConsumerWidget {
  const ChatArea({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final chat = ref.watch(openChatProvider);
    return AnimatedSwitcher(
      duration: Motion.of(context).medium,
      switchInCurve: Motion.curve,
      switchOutCurve: Motion.reverseCurve,
      layoutBuilder: (current, previous) =>
          Stack(fit: StackFit.expand, children: [...previous, ?current]),
      child: chat == null
          ? KeyedSubtree(
              key: const ValueKey<ChatId?>(null),
              child: EmptyStates.chat(context),
            )
          : _ChatView(key: ValueKey(chat.id), chat: chat),
    );
  }
}

/// An open chat: its header over its thread.
class _ChatView extends StatelessWidget {
  const _ChatView({super.key, required this.chat});

  final Chat chat;

  @override
  Widget build(BuildContext context) {
    final palette = Palette.of(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Container(
          height: 49,
          padding: const EdgeInsets.symmetric(horizontal: 20),
          decoration: BoxDecoration(
            color: palette.page,
            border: Border(bottom: BorderSide(color: palette.line)),
          ),
          child: Row(
            children: [
              ChatAvatar(chat: chat, size: 24, dot: false, ring: palette.page),
              const SizedBox(width: 10),
              // The name takes the room it needs and the project the rest, so
              // a long project is cut short before the name is.
              Expanded(
                child: LayoutBuilder(
                  builder: (context, constraints) => Row(
                    crossAxisAlignment: CrossAxisAlignment.baseline,
                    textBaseline: TextBaseline.alphabetic,
                    children: [
                      ConstrainedBox(
                        constraints: BoxConstraints(
                          maxWidth: constraints.maxWidth,
                        ),
                        child: Text(
                          chat.name,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                            fontSize: FontSizes.l,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ),
                      Flexible(
                        child: Padding(
                          padding: const EdgeInsets.only(left: 8),
                          child: Text(
                            chat.project,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              fontSize: FontSizes.s,
                              color: palette.ink3,
                            ),
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ],
          ),
        ),
        Expanded(child: ThreadView(chat: chat)),
      ],
    );
  }
}
