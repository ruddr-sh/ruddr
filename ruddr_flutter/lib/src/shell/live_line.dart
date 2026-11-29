import 'package:flutter/material.dart';
import 'package:hooks_riverpod/hooks_riverpod.dart';

import '../backend/backend.dart';
import '../model/chat.dart';
import '../model/thread.dart';
import '../theme/form_factor.dart';
import '../theme/palette.dart';
import '../theme/tokens.dart';
import '../widgets/buttons.dart';
import '../widgets/glyph.dart';
import '../widgets/line_box.dart';
import '../widgets/touch_target.dart';
import 'chat_avatar.dart';
import 'context_donut.dart';
import 'file_place.dart';
import 'info_run.dart';
import 'interrupted.dart';
import 'message_text.dart';
import 'on_its_way.dart' show underWay;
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
/// avatar moving, what it does, and how long it has been at it, at the
/// row's end whatever the words' length, drawn as a message's time. Its
/// words stand alone, with no glyph for their kind, the terminal's or any
/// other (L94). A call it runs is drawn as its run's line draws it but for
/// that glyph, a file's name then its folder, from the call the
/// thread has, or the words its card names it by until the thread has it,
/// timed from its start (*Its next step*); a thinking says Thinking; and
/// otherwise it says what hc says the agent does, or Working. hc's words or
/// the card's that name a file's path show it as the run draws a file, its
/// whole path its tip (*Thinking*, 6). While a pause or a compaction goes
/// on, it says what that is at over all of them ([underwayLabel]), a
/// compaction timed from its start. A click on it opens the run over it, or
/// folds it back (shell.md, *Information lines pass by*), and while the
/// agent works on a turn, a Stop just before its time presses the agent's
/// stop key (chat.md, *Thinking*, 5).
class LiveLine extends HookConsumerWidget {
  const LiveLine({
    super.key,
    required this.chat,
    this.thinking = false,
    this.call,
    this.command,
    this.commandSince,
    this.onTap,
    this.onStop,
  });

  final Chat chat;

  /// Whether what the agent does now is to think: the thread's latest step is
  /// a thinking.
  final bool thinking;

  /// The call the agent runs, once the thread has it.
  final ToolCall? call;

  /// The call the agent runs, as its card names it, and since when; null
  /// while it runs none.
  final String? command;
  final DateTime? commandSince;

  /// Opens the run over it, or folds it back; null while none is there.
  final VoidCallback? onTap;

  /// Presses the agent's stop key, which its Stop does.
  final VoidCallback? onStop;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final palette = Palette.of(context);
    final underway = chat.underway;
    final resting = underway == null && chat.state == AgentState.idle;
    // A usage limit's wait (S219, A165): its avatar at rest with the gray
    // dot, and no words: the list, the team and Interrupted say what it
    // waits for, and its thread's line says it once the server keeps one.
    final held = resting && chat.limitWait != null;
    // Its turn that ended short, while Ruddr resumes it and its agent
    // rests (S146): why, and when it tries again, untimed.
    final interruption = resting && !held ? chat.interrupted : null;
    // Its switch at a limit, through its restart (S204): where it goes on,
    // untimed, in place of the end and the resume its restart takes.
    final switching = chat.switchingTo;
    final thinking = underway == null && this.thinking;
    final command = thinking || underway != null ? null : this.command;
    final call = command == null ? null : this.call;
    final since = switch (underway) {
      _ when held || interruption != null || switching != null => null,
      Underway.pauseCompacting || Underway.compacting => chat.compactingSince,
      _ when command != null => commandSince,
      _ => chat.since,
    };
    final now = useTime(
      ref.watch(clockProvider),
      (now) => since == null
          ? interruptionWordsChange(interruption, now)
          : elapsedLabelChanges(since, now),
    );
    // Its Stop, while the agent is at work ([Chat.atWork]; A162): not while
    // a pause or a compaction is underway, nor for a command left in the
    // background once the turn ended, whatever hc says.
    final stop = onStop;
    final stops = stop != null && underway == null && chat.atWork;
    final style = TextStyle(fontSize: FontSizes.s, color: palette.ink2);
    // Its words end in one … while its face moves, as what's under way
    // does; a call's line, drawn as its run draws it, takes none
    // (polish.md, *3*).
    String said(String text) => chat.works ? underWay(text) : text;
    Widget words(String text) => Text(
      said(text),
      maxLines: 1,
      softWrap: false,
      overflow: TextOverflow.ellipsis,
      style: style,
    );
    // What its agent says it does, as its bubble reads it (A69), a chat
    // written by its number its chip (L248).
    Widget says(String text) => MessageLine(
      said(text),
      maxLines: 1,
      softWrap: false,
      overflow: TextOverflow.ellipsis,
      style: style,
      chips: true,
    );
    // Words that name a file's path show it as the run draws a file: the
    // verb, then the file's name and its folder, the whole path its tip on
    // the desktop (chat.md, *Thinking*, 6).
    Widget? file(String text) {
      if (pathWordsOf(text) case (:final verb, :final path)) {
        final (:name, :folder) = filePlaceOf(path, chatFolder: chat.folder);
        final line = InfoLineRow(
          what: verb,
          detail: InfoDetail.file(name, folder: folder),
        );
        return FormFactor.of(context) == FormFactor.phone
            ? line
            : PathTip(path: path, copies: false, child: line);
      }
      return null;
    }

    final line = LineBox(
      fontSize: FontSizes.s,
      child: Row(
        children: [
          ChatAvatar(
            chat: chat,
            size: 16,
            dot: false,
            held: held,
            ring: palette.page,
          ),
          const SizedBox(width: 8),
          // What it does takes the row, cut short as a run's line is, a
          // file's folder giving way first.
          Expanded(
            child: switch ((underway, thinking, call, command)) {
              _ when switching != null => says(switchingLabel(switching)),
              _ when held => const SizedBox.shrink(),
              _ when interruption != null => words(
                interruptionWords(
                  interruption,
                  ref.watch(agentProvider(chat.kind)),
                  now,
                ),
              ),
              (final step?, _, _, _) => words(
                underwayLabel(step, chat.context),
              ),
              (_, true, _, _) => words('Thinking'),
              (_, _, final call?, _) => InfoLine(
                item: call,
                chat: chat,
                live: true,
              ),
              (_, _, _, final command?) =>
                file(command) ??
                    InfoLineRow(what: '', detail: InfoDetail.plain(command)),
              _ => switch (chat.status) {
                final status? => file(status) ?? says(status),
                null => words('Working'),
              },
            },
          ),
          // Its height overflows the line's, which keeps its own.
          if (stops) ...[
            const SizedBox(width: 8),
            Tooltip(
              message: 'Stop',
              child: IconButtonGhost(
                glyph: Glyphs.stop,
                label: 'Stop',
                color: palette.ink3,
                onPressed: stop,
              ),
            ),
          ],
          // Its time, drawn as a message's over its bubble, keeps its
          // figures' width as it counts, and stands just after Stop, whose
          // own room sets it off (L94).
          if (since != null) ...[
            if (!stops) const SizedBox(width: 8),
            Text(
              elapsedLabel(since, now),
              maxLines: 1,
              style: stampStyle(
                context,
              ).copyWith(fontFeatures: const [FontFeature.tabularFigures()]),
            ),
          ],
        ],
      ),
    );
    final tap = onTap;
    if (tap == null) return line;
    return TouchTarget(
      child: MouseRegion(
        cursor: SystemMouseCursors.click,
        child: GestureDetector(
          behavior: HitTestBehavior.opaque,
          onTap: tap,
          child: line,
        ),
      ),
    );
  }
}
