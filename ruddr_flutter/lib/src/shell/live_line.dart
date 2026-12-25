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
import 'pause.dart' show pauseStopsAtStep, startingLabel;
import 'time.dart';

/// What the line says while an agent's pause or compaction is at [step], in
/// the Pause all sheet's words (the shell page, pausing; S50): the
/// compaction's size its [context]'s, when known. A server that stops it
/// [atStep] waits for its step's end, not its turn's (handbrake/p1 A).
String underwayLabel(
  Underway step,
  AgentContext? context, {
  bool atStep = false,
}) {
  final size = switch (context) {
    final context? => ' ${tokensLabel(context.tokens)}',
    null => '',
  };
  return switch (step) {
    Underway.turnEnding =>
      'Ending its ${atStep ? 'step' : 'turn'}, then pausing',
    Underway.pauseCompacting => 'Compacting$size, then pausing',
    Underway.pausing => 'Pausing',
    Underway.compacting => 'Compacting$size',
  };
}

/// What the line says from your Stop until the turn it's at ends (A519).
const stoppingLabel = 'Stopping';

/// What the agent does now, the thread's last line while it works, above
/// what you queued (chat.md, *Thinking*; the chat page's `.live`): its
/// avatar moving, what it does, and how long it has been at it, at the
/// row's end whatever the words' length, drawn as a message's time. Its
/// words stand alone, with no glyph for their kind, the terminal's or any
/// other (L94), and never a tool's name (live-line/p1 A). Within a turn,
/// one source names each step, and one count times them all, the turn's,
/// from when its agent went to work (chat.md, *Its next step*): the step
/// the server's one machine decides, its words, its call, a poll's command,
/// Thinking or Working, as its view's thread has it ([LiveStep]; S336);
/// from a server that sends none, the agent's own words for it, as hc has
/// them from the agent ([words]); with none, the call it
/// runs, or ran last, until its next step, its command or its file alone,
/// from the call the thread has, never from its card, so that a call has
/// one form; while its latest call polls a command it left running, which
/// is no step, that command as its card names it (S58, S321); and with
/// none, or a call that names nothing, Thinking while its latest step is a
/// thinking, else Working. Words that name a file's path show it as the
/// run draws a file, its whole path its tip (*Its next step*, 6). A
/// command it left running once its turn ended names itself, as its card
/// does, counted from its own start (A162). While a pause or a compaction
/// goes on, it says what that is at over all of them ([underwayLabel]), a
/// compaction timed from its start. While its agent starts, from 5 s on, it
/// says "Starting…", counted from its launch (A487). From your Stop until
/// the turn ends, it says "Stopping…" in the step's place, its time counting
/// on (A519). With none of these, its agent at rest, as when its place is
/// kept while you read further up, it says nothing and counts nothing, at its
/// height (A185). A click on it opens the run
/// over it, or folds it back (shell.md, *Information lines pass by*), and
/// while the agent works on a turn, a Stop just before its time presses
/// the agent's stop key (chat.md, *Thinking*, 5).
class LiveLine extends HookConsumerWidget {
  const LiveLine({
    super.key,
    required this.chat,
    this.thinking = false,
    this.call,
    this.waitsOn,
    this.waitsOnCode,
    this.words,
    this.left,
    this.leftCode,
    this.leftSince,
    this.stepping,
    this.starting,
    this.onTap,
    this.onStop,
  });

  final Chat chat;

  /// Whether it says the agent's step: as it did, while it folds away,
  /// though its agent rests now, so that it keeps what it said, words or
  /// none (A185); null for whether its [chat]'s agent works on a turn now
  /// ([Chat.atWork]).
  final bool? stepping;

  /// Whether it says that its agent starts: as it did, while it folds away,
  /// though its start is over now; null for whether it shows now
  /// ([Chat.starting]; A487).
  final bool? starting;

  /// Whether what the agent does now is to think: the thread's latest step is
  /// a thinking.
  final bool thinking;

  /// The agent's latest step, a call, once the thread has it: running, or
  /// ended until its next step; or the line drawn in place of its call of
  /// the agents' CLI, a [StateChange] or a [TeamCall] (quiet.md).
  final ThreadItem? call;

  /// The command the agent's poll waits on, as its card names it, while its
  /// latest call is a poll (S58, S321).
  final String? waitsOn;

  /// Whether [waitsOn] is code, as its call's adapter marks its words
  /// (S426), else words; null from a server before S426.
  final bool? waitsOnCode;

  /// The agent's own words for what it does now ([NowLine.words]).
  final String? words;

  /// The command the agent left running once its turn ended, as its card
  /// names it, whether its adapter marks it code (S426), else words, null
  /// from a server before S426, and since when, which counts from its own
  /// start; null within a turn.
  final String? left;
  final bool? leftCode;
  final DateTime? leftSince;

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
    // A command it left running once its turn ended (A162).
    final left = underway == null ? this.left : null;
    // Within its turn, its words name the step, as the agent says it does:
    // only while its turn is open now ([Chat.turnOpen]; A185, S379), never
    // at rest, nor while it waits on an Allow?, whose card says what it
    // asks.
    final stepping = this.stepping ?? chat.turnOpen;
    final starting = this.starting ?? chat.starting;
    final says = underway == null && left == null && stepping
        ? this.words
        : null;
    // The call it runs, while nothing else is under way.
    final call = underway == null ? this.call : null;
    // The command its poll waits on, within its turn, as its card names it.
    final waitsOn = underway == null && stepping ? this.waitsOn : null;
    final since = switch (underway) {
      _ when held || interruption != null || switching != null => null,
      Underway.pauseCompacting || Underway.compacting => chat.compactingSince,
      _ when starting => chat.startingSince,
      _ when left != null => leftSince,
      _ when !stepping => null,
      // One count for its turn, from when its agent went to work on it, as
      // its machine tells it (S404; chat.md, *Its next step*, 4): hc's word
      // never starts it over while the turn is open, as an idle report
      // before a paused turn's end. hc's own from a server before it.
      _ => chat.turnSince ?? chat.since,
    };
    final now = useTime(
      ref.watch(clockProvider),
      (now) => since == null
          ? interruptionWordsChange(interruption, now)
          : elapsedLabelChanges(since, now),
    );
    // Your Stop on its way to the turn it says (A519).
    final stopping = chat.stopping && stepping;
    // Its Stop, while the agent's turn is open ([Chat.turnOpen]; A162,
    // S379): not while a pause or a compaction is underway, nor for a
    // command left in the background once the turn ended, whatever hc says.
    final stop = onStop;
    final stops = stop != null && underway == null && chat.turnOpen;
    final style = TextStyle(fontSize: FontSizes.s, color: palette.ink2);
    // Its words end in one … while its face moves, as what's under way
    // does; a call's line, drawn as its run draws it, takes none
    // (polish.md, *3*).
    Widget words(String text) =>
        LiveWords.said(chat.works ? underWay(text) : text, style: style);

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
            child: switch ((underway, left)) {
              _ when switching != null => LiveWords.written(
                chat.works
                    ? underWay(switchingLabel(switching))
                    : switchingLabel(switching),
                style: style,
              ),
              _ when held => const SizedBox.shrink(),
              _ when interruption != null => words(
                interruptionWords(
                  interruption,
                  ref.watch(agentProvider(chat.kind)),
                  now,
                ),
              ),
              (final step?, _) => words(
                underwayLabel(
                  step,
                  chat.context,
                  atStep: pauseStopsAtStep(
                    ref,
                    project: chat.projectId,
                    archived: chat.archived,
                    inPauseAll: chat.inPauseAll,
                  ),
                ),
              ),
              // Your Stop, from the press until the turn ends (A519).
              _ when stopping => words(stoppingLabel),
              _ when starting => words(startingLabel),
              (_, final left?) => LiveWords.called(
                left,
                code: leftCode,
                chat: chat,
              ),
              // At rest, with nothing left running, underway, interrupted
              // or switching, as while you read further up its place is
              // kept until you're back at the foot (A185): no words and no
              // count, at its height.
              _ when !stepping && !LiveWords.names(call) =>
                const SizedBox.shrink(),
              _ => LiveWords(
                chat: chat,
                words: says,
                waitsOn: waitsOn,
                waitsOnCode: waitsOnCode,
                call: call,
                thinking: thinking,
                trails: chat.works,
                style: style,
              ),
            },
          ),
          // Its height overflows the line's, which keeps its own.
          if (stops) ...[
            const SizedBox(width: 8),
            IconButtonGhost(
              glyph: Glyphs.stop,
              label: 'Stop',
              firstClickOnly: true,
              color: palette.ink3,
              onPressed: stop,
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

/// What an agent does now, in words alone, on one line (chat.md, *Its next
/// step*): its own [words] for it, which name a file as its run does; else
/// the command its poll [waitsOn], as its card names it; else the [call] it
/// runs, or ran last, as its run draws it, when it names something; else
/// Thinking or Working. The live line's, and a row's on Pause all's sheet,
/// whose words end the row where the text around them does.
class LiveWords extends StatelessWidget {
  const LiveWords({
    super.key,
    required this.chat,
    this.words,
    this.waitsOn,
    this.waitsOnCode,
    this.call,
    this.thinking = false,
    this.trails = false,
    required this.style,
  });

  /// The words for [step], which the server decided for [chat]'s agent;
  /// Working while it tells none.
  LiveWords.of(
    LiveStep? step, {
    super.key,
    required this.chat,
    required this.style,
  }) : words = switch (step) {
         StepWords(:final text) => text,
         _ => null,
       },
       waitsOn = switch (step) {
         StepWaits(:final command) => command,
         _ => null,
       },
       waitsOnCode = switch (step) {
         StepWaits(:final code) => code,
         _ => null,
       },
       call = switch (step) {
         StepCall(:final item) => item,
         _ => null,
       },
       thinking = step is StepThinking,
       trails = false;

  final Chat chat;
  final String? words;
  final String? waitsOn;
  final bool? waitsOnCode;
  final ThreadItem? call;
  final bool thinking;

  /// Whether its words end in one …, as what's under way does while a face
  /// moves beside it (polish.md, *3*); a call's line takes none.
  final bool trails;

  /// The type of its words; a call's is its run's.
  final TextStyle style;

  /// Whether [call] names something: one with no summary, as a to-do list's
  /// read, leaves the step to Thinking or Working. A change to its state or
  /// a call of its team names itself as its run does.
  static bool names(ThreadItem? call) => switch (call) {
    ToolCall(:final summary?) => summary.trim().isNotEmpty,
    StateChange() || TeamCall() => true,
    _ => false,
  };

  /// The app's own words, [text], cut short at the line's end.
  static Widget said(String text, {required TextStyle style}) => Text(
    text,
    maxLines: 1,
    softWrap: false,
    overflow: TextOverflow.ellipsis,
    style: style,
  );

  /// What an agent says, [text], as its bubble reads it (A69), a chat
  /// written by its number its chip (L248).
  static Widget written(String text, {required TextStyle style}) => MessageLine(
    text,
    maxLines: 1,
    softWrap: false,
    overflow: TextOverflow.ellipsis,
    style: style,
    chips: true,
  );

  /// Words that name a file's path show it as the run draws a file: the
  /// verb, then the file's name and its folder, the whole path its tip on
  /// the desktop (chat.md, *Its next step*, 6); null for any others.
  static Widget? _file(BuildContext context, String text, Chat chat) {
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

  /// A command as its card names it, the one a poll waits on or the one
  /// left running once its turn ended, set whole as its run sets the
  /// call's words, by its adapter's mark, alone, with no … after it: code,
  /// a script's path too, or words in Geist, a description of it, a path
  /// it names too (S426). Unmarked, from a server before S426, it reads
  /// as it did before, its file or code (chat.md, *One machine decides
  /// it*, 3).
  static Widget called(
    String command, {
    required bool? code,
    required Chat chat,
  }) => switch (code) {
    final code? => InfoLineRow(
      what: '',
      detail: InfoDetail.called(command, code: code),
    ),
    null => Builder(
      builder: (context) =>
          _file(context, command, chat) ??
          InfoLineRow(what: '', detail: InfoDetail.code(command)),
    ),
  };

  @override
  Widget build(BuildContext context) {
    String ended(String text) => trails ? underWay(text) : text;
    return switch ((words, waitsOn, call)) {
      (final words?, _, _) =>
        _file(context, words, chat) ?? written(ended(words), style: style),
      (_, final waitsOn?, _) => called(waitsOn, code: waitsOnCode, chat: chat),
      (_, _, final call?) when names(call) => InfoLine(
        item: call,
        chat: chat,
        live: true,
      ),
      _ => said(ended(thinking ? 'Thinking' : 'Working'), style: style),
    };
  }
}
