import 'package:flutter/widgets.dart';
import 'package:hooks_riverpod/hooks_riverpod.dart';

import '../model/chat.dart';
import '../theme/palette.dart';
import '../theme/tokens.dart';
import '../widgets/glyph.dart';
import '../widgets/line_box.dart';
import 'chat_avatar.dart';
import 'context_donut.dart';
import 'time.dart';

/// What the line says while an agent's pause or compaction is at [step], in
/// the Pause all sheet's words (the shell page, pausing; S50): the
/// compaction's size its [context]'s, when known.
String underwayLabel(Underway step, AgentContext? context) {
  final size = switch (context) {
    final context? => ' ${tokensLabel(context.tokens)}',
    null => '',
  };
  return switch (step) {
    Underway.turnEnding => 'Ending its turn, then pausing',
    Underway.pauseCompacting => 'Compacting$size, then pausing',
    Underway.pausing => 'Pausing',
    Underway.compacting => 'Compacting$size',
  };
}

/// What the agent does now, the thread's last line while it works, above
/// what you queued (chat.md, *Thinking*; the chat page's `.live`): its
/// avatar moving, what it does, and how long it has been at it. A call it
/// runs leads with the terminal's glyph and is named as its card names it,
/// timed from its start (*Its next step*); a thinking says Thinking; and
/// otherwise it says what hc says the agent does, or Working. While a pause
/// or a compaction goes on, it says what that is at over all of them
/// ([underwayLabel]), a compaction timed from its start.
class LiveLine extends HookConsumerWidget {
  const LiveLine({
    super.key,
    required this.chat,
    this.thinking = false,
    this.command,
    this.commandSince,
  });

  final Chat chat;

  /// Whether what the agent does now is to think: the thread's latest step is
  /// a thinking.
  final bool thinking;

  /// The call the agent runs, as the thread tells it, and since when; null
  /// while it runs none.
  final String? command;
  final DateTime? commandSince;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final palette = Palette.of(context);
    final underway = chat.underway;
    final thinking = underway == null && this.thinking;
    final command = thinking || underway != null ? null : this.command;
    final since = switch (underway) {
      Underway.pauseCompacting || Underway.compacting => chat.compactingSince,
      _ when command != null => commandSince,
      _ => chat.since,
    };
    final now = useTime(
      ref.watch(clockProvider),
      (now) => since == null ? null : elapsedLabelChanges(since, now),
    );
    return LineBox(
      fontSize: FontSizes.s,
      child: Row(
        children: [
          ChatAvatar(chat: chat, size: 16, dot: false, ring: palette.page),
          const SizedBox(width: 8),
          if (command != null) ...[
            Glyph(Glyphs.terminal, size: 14, color: palette.ink3),
            const SizedBox(width: 8),
          ],
          Flexible(
            child: Text(
              switch ((underway, thinking, command)) {
                (final step?, _, _) => underwayLabel(step, chat.context),
                (_, true, _) => 'Thinking',
                (_, _, final command?) => command,
                _ => chat.status ?? 'Working',
              },
              maxLines: 1,
              softWrap: false,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(fontSize: FontSizes.s, color: palette.ink2),
            ),
          ),
          if (since != null) ...[
            const SizedBox(width: 8),
            Text(
              elapsedLabel(since, now),
              maxLines: 1,
              style: TextStyle(
                fontSize: FontSizes.s,
                color: palette.ink3,
                fontFeatures: const [FontFeature.tabularFigures()],
              ),
            ),
          ],
        ],
      ),
    );
  }
}
