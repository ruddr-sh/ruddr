import 'package:flutter/material.dart';
import 'package:flutter_hooks/flutter_hooks.dart';
import 'package:hooks_riverpod/hooks_riverpod.dart';

import '../backend/backend.dart';
import '../model/background_run.dart';
import '../model/chat.dart';
import '../model/chat_thread.dart' show ChatThreadId;
import '../model/project.dart' show ProjectId;
import '../model/thread.dart';
import '../theme/form_factor.dart';
import '../theme/palette.dart';
import '../theme/tokens.dart';
import '../widgets/as_it_stood.dart';
import '../widgets/avatar.dart' show AvatarMark;
import '../widgets/buttons.dart';
import '../widgets/fold.dart';
import '../widgets/glyph.dart';
import '../widgets/leaving.dart';
import '../widgets/line_box.dart';
import '../widgets/touch_target.dart';
import '../widgets/under_sheet.dart';
import 'chat_avatar.dart';
import 'chat_draws.dart';
import 'context_donut.dart';
import 'file_place.dart';
import 'in_background.dart'
    show
        BackgroundLines,
        FootPlaces,
        RunLine,
        ShowsStep,
        SubagentsShown,
        startedLabel;
import '../widgets/path_tip.dart';
import 'info_run.dart';
import 'interrupted.dart';
import 'message_text.dart';
import 'on_its_way.dart' show underWay;
import 'pause.dart' show pauseStopsAtStep, startingLabel;
import 'thread_state.dart';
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

/// What the live line draws of its chat, whatever its face ([ChatFace]) and
/// what its thread says of its step ([LiveSays]; A524).
typedef _LiveDraws = ({
  AgentKind kind,
  String? folder,
  // Whether it works on a turn now ([Chat.atWork]), and whether that turn is
  // open ([Chat.turnOpen]).
  bool atWork,
  bool turnOpen,
  // Whether your Stop is on its way to that turn (A519).
  bool stopping,
  LiveStep? step,
  // The subagent that step's call started, while it works.
  StartedSubagent? started,
  // From a server that sends no step (S336), what names it: its row's words
  // and command, and since when the calls count.
  ({String? status, String? command, bool? commandCode, DateTime? since})? row,
  // What a pause or a compaction is at: a compaction's size and since when it
  // counts, and what tells a pause that stops at its step from one that waits
  // for its turn's end ([pauseStopsAtStep]).
  ({
    Underway step,
    bool compacts,
    AgentContext? context,
    DateTime? since,
    ProjectId? project,
    bool archived,
    bool inPauseAll,
  })?
  underway,
  // Since when its agent starts, once its start shows (A487).
  ({DateTime? since})? starting,
  bool held,
  Interruption? interruption,
  String? switching,
  // From when it went to work on its turn.
  DateTime? since,
});

_LiveDraws _drawsOf(Chat chat) {
  final underway = chat.underway;
  final compacts =
      underway == Underway.pauseCompacting || underway == Underway.compacting;
  final resting = underway == null && chat.state == AgentState.idle;
  // A usage limit's wait (S219, A165): its avatar at rest with the gray
  // dot, and no words: the list, the team and Interrupted say what it
  // waits for, and its thread's line says it once the server keeps one.
  final held = resting && chat.limitWait != null;
  return (
    kind: chat.kind,
    folder: chat.folder,
    atWork: chat.atWork,
    turnOpen: chat.turnOpen,
    stopping: chat.stopping,
    step: chat.step,
    started: chat.startedByStep,
    row: chat.step != null
        ? null
        : (
            status: chat.status,
            command: chat.command,
            commandCode: chat.commandCode,
            since: chat.since,
          ),
    underway: switch (underway) {
      final step? => (
        step: step,
        compacts: compacts,
        context: compacts ? chat.context : null,
        since: chat.compactingSince,
        project: chat.projectId,
        archived: chat.archived,
        inPauseAll: chat.inPauseAll,
      ),
      null => null,
    },
    starting: chat.starting ? (since: chat.startingSince) : null,
    held: held,
    // Its turn that ended short, while Ruddr resumes it and its agent
    // rests (S146): why, and when it tries again, untimed.
    interruption: resting && !held ? chat.interrupted : null,
    // Its switch at a limit, through its restart (S204): where it goes on,
    // untimed, in place of the end and the resume its restart takes.
    switching: chat.switchingTo,
    // One count for its turn, from when its agent went to work on it, as
    // its machine tells it (S404; chat.md, *Its next step*, 4): hc's word
    // never starts it over while the turn is open, as an idle report
    // before a paused turn's end. hc's own from a server before it.
    since: chat.turnSince ?? chat.since,
  );
}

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
/// them from the agent ([LiveSays]); with none, the call it
/// runs, or ran last, until its next step, its command or its file alone,
/// from the call the thread has, never from its card, so that a call has
/// one form; while its latest call polls a command it left running, which
/// is no step, that command as its card names it (S58, S321); and with
/// none, or a call that names nothing, Thinking while its latest step is a
/// thinking, else Working. Words that name a file's path show it as the
/// run draws a file, its whole path its tip (*Its next step*, 6). While a pause
/// or a compaction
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
///
/// Under it stand the lines of what runs beside its turn, its subagents and the
/// commands it left running ([BackgroundLines]; A765). They stay once its turn
/// is over, with no line of its own over them, as its face means that it works
/// (held/p1 A): the line folds away as the last [step] ends.
///
/// It is handed its [chat]'s id alone, and reads what it draws of it and of
/// its thread, so that a step builds this line and nothing else of the
/// thread, which only places it ([NowLine]; A524).
class LiveLine extends HookConsumerWidget {
  const LiveLine({
    super.key,
    required this.chat,
    this.thread,
    this.stepping,
    this.step = true,
    this.runs = BackgroundRuns.none,
    this.steps = true,
    this.leaving = false,
    this.onTap,
    this.onStop,
  });

  final ChatId chat;

  /// The side thread whose view it is in, which says its own step alone
  /// (chat.md, *One machine decides it*, 6); null in its chat's.
  final ChatThreadId? thread;

  /// Whether it says the agent's step; null for whether its [chat]'s agent
  /// works on a turn now ([Chat.turnOpen]).
  final bool? stepping;

  /// Whether what the agent does now stands, as the thread kept it at its foot
  /// (A185): off while only what it left running does.
  final bool step;

  /// What runs beside its turn, whose lines stand, as the thread kept them.
  final BackgroundRuns runs;

  /// Whether its agent does something now that has a line there. While you read
  /// further up the places stand as they were, and what's new since takes the
  /// place of what ended, until you're back at the foot (chat.md, *Its next
  /// step*, 7).
  final bool steps;

  /// Whether it folds away: it keeps what it said, words or none (A185), but
  /// a call it named, which has joined its run or which the line opening in
  /// under a message you queued names now, while its avatar rests once the
  /// agent does.
  final bool leaving;

  /// Opens the run over it, or folds it back; null while none is there.
  final VoidCallback? onTap;

  /// Presses the agent's stop key, which its Stop does.
  final VoidCallback? onStop;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final told = useDrawn(
      ref,
      drawnOf(
        chat,
        (chat) =>
            (all: chat.inBackground, polled: chat.polled, folder: chat.folder),
      ),
    );
    final places = useMemoized(FootPlaces.new);
    // As they fold away, they stand as they stood.
    final shows = useAsItStood(
      leaving
          ? null
          : places.showing(
              step: step,
              kept: runs,
              steps: steps,
              all: told?.all ?? runs,
              polled: told?.polled,
            ),
      leaving: leaving,
    );
    final now = _Now(
      chat: chat,
      thread: thread,
      lines: thread == null ? shows?.lines ?? const {} : const {},
      stepping: stepping,
      leaving: leaving,
      onTap: onTap,
      onStop: onStop,
    );
    if (thread != null || shows == null) return now;
    final opens = told?.all.listed ?? false;
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        // Its Stop's ground may draw past it, as open it cuts nothing.
        Fold(
          cutsOpen: false,
          child: switch (shows.step) {
            null => null,
            ShowsStep() => now,
            // What's new since, in the place of its step, which ended.
            final taken => LineBox(
              fontSize: FontSizes.s,
              child: RunLine(
                chat: chat,
                shows: taken,
                folder: told?.folder,
                opens: opens,
              ),
            ),
          },
        ),
        BackgroundLines(
          chat: chat,
          shows: shows,
          folder: told?.folder,
          opens: opens,
          under: shows.step != null,
          now: now,
        ),
      ],
    );
  }
}

/// [LiveLine]'s line of what [chat]'s agent does now, and as its last step
/// ends, with something left running under it, as it said it while it folds
/// away.
class _Now extends HookConsumerWidget {
  const _Now({
    required this.chat,
    required this.thread,
    required this.lines,
    required this.stepping,
    required this.leaving,
    required this.onTap,
    required this.onStop,
  });

  final ChatId chat;
  final ChatThreadId? thread;

  /// The subagents that have a line under it, by their ids.
  final Set<String> lines;
  final bool? stepping;
  final bool leaving;
  final VoidCallback? onTap;
  final VoidCallback? onStop;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final leaving = this.leaving || Leaving.of(context);
    final palette = Palette.of(context);
    final hours = Hours.of(context);
    final told = useDrawn(ref, drawnOf(chat, _drawsOf));
    final stood = useRef(told);
    if (!leaving) stood.value = told;
    final draws = stood.value;
    final face = useDrawn(ref, drawnOf(chat, chatFaceOf));
    final said = useRef(LiveSays.nothing);
    if (draws == null || face == null) return const SizedBox.shrink();
    final underway = draws.underway;
    final held = draws.held;
    final interruption = draws.interruption;
    final switching = draws.switching;
    // Its step, while it works on a turn: the server's, or, from one that
    // sends none, as its thread tells of it, the row's words within it.
    if (!leaving) {
      said.value = switch (draws.row) {
        // A side thread's line says a step the server decides alone.
        _? when thread != null => LiveSays.nothing,
        final row when !draws.atWork || underway != null => LiveSays(
          words: row?.status,
        ),
        null => liveSaysOf(const [], step: draws.step, sideThread: thread),
        final row => ref.watch(
          threadProvider(chat).select(
            (thread) => liveSaysOf(
              thread.items,
              since: row.since,
              command: row.command,
              commandCode: row.commandCode,
              status: row.status,
            ),
          ),
        ),
      };
    }
    final says = leaving ? said.value.leaving : said.value;
    // Within its turn, its words name the step, as the agent says it does:
    // only while its turn is open now ([Chat.turnOpen]; A185, S379), never
    // at rest, nor while it waits on an Allow?, whose card says what it
    // asks.
    final stepping = this.stepping ?? (leaving ? draws.atWork : draws.turnOpen);
    // Its agent's start, which its chat's own line says, and never a side
    // thread's (A487).
    final starting = thread == null ? draws.starting : null;
    final own = underway == null && stepping ? says.words : null;
    // The call it runs, while nothing else is under way.
    final call = underway == null ? says.call : null;
    // The command its poll waits on, within its turn, as its card names it.
    final waitsOn = underway == null && stepping ? says.waitsOn : null;
    final since = switch (underway) {
      _ when held || interruption != null || switching != null => null,
      final underway? when underway.compacts => underway.since,
      _ when starting != null => starting.since,
      _ when !stepping => null,
      _ => draws.since,
    };
    final now = useTime(
      ref.watch(clockProvider),
      (now) => interruptionWordsChange(interruption, now),
    );
    // Your Stop on its way to the turn it says (A519).
    final stopping = draws.stopping && stepping;
    // Its Stop, while the agent's turn is open ([Chat.turnOpen]; A162,
    // S379): not while a pause or a compaction is underway, whatever hc says.
    final stop = leaving ? null : onStop;
    final stops = stop != null && underway == null && draws.turnOpen;
    final style = TextStyle(fontSize: FontSizes.s, color: palette.ink2);
    // Its words end in one … while its face moves, as what's under way
    // does; a call's line, drawn as its run draws it, takes none
    // (polish.md, *3*).
    Widget words(String text) =>
        LiveWords.said(face.works ? underWay(text) : text, style: style);

    final line = LineBox(
      fontSize: FontSizes.s,
      child: Row(
        children: [
          ChatFace(
            face,
            size: 16,
            quiet: ref.watch(chatQuietProvider(chat)),
            mark: held ? AvatarMark.interrupted : null,
            ring: palette.page,
          ),
          const SizedBox(width: 8),
          // What it does takes the row, cut short as a run's line is, a
          // file's folder giving way first. What stands before its step here,
          // [Chat.saysStep] says too.
          Expanded(
            child: switch (underway) {
              _ when switching != null => LiveWords.written(
                face.works
                    ? underWay(switchingLabel(switching))
                    : switchingLabel(switching),
                style: style,
              ),
              _ when held => const SizedBox.shrink(),
              _ when interruption != null => words(
                interruptionWords(
                  interruption,
                  ref.watch(agentProvider(draws.kind)),
                  now,
                  hours,
                ),
              ),
              final underway? => words(
                underwayLabel(
                  underway.step,
                  underway.context,
                  atStep: pauseStopsAtStep(
                    ref,
                    project: underway.project,
                    archived: underway.archived,
                    inPauseAll: underway.inPauseAll,
                  ),
                ),
              ),
              // Your Stop, from the press until the turn ends (A519).
              _ when stopping => words(stoppingLabel),
              _ when starting != null => words(startingLabel),
              // At rest, with nothing underway, interrupted or switching,
              // as while you read further up its place is
              // kept until you're back at the foot (A185): no words and no
              // count, at its height.
              _ when !stepping && !LiveWords.names(call) =>
                const SizedBox.shrink(),
              _ => LiveWords(
                chat: chat,
                folder: draws.folder,
                words: own,
                waitsOn: waitsOn,
                waitsOnCode: says.waitsOnCode,
                call: call,
                started: startedLabel(draws.started, lines: lines),
                thinking: says.thinking,
                trails: face.works,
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
            StillUnderSheet(child: Elapsed(since)),
          ],
        ],
      ),
    );
    final tap = leaving ? null : onTap;
    if (tap == null) return line;
    return TouchTarget(
      child: Semantics(
        button: true,
        child: MouseRegion(
          cursor: SystemMouseCursors.click,
          child: GestureDetector(
            behavior: HitTestBehavior.opaque,
            onTap: tap,
            child: line,
          ),
        ),
      ),
    );
  }
}

/// How long it has been [since] then, which counts on alone: each second
/// builds it and nothing else of its line (A623).
class Elapsed extends HookConsumerWidget {
  const Elapsed(this.since, {super.key, this.says});

  final DateTime since;

  /// What it says with that time, as a subagent's tokens before it; the time
  /// alone for null.
  final String Function(String time)? says;

  /// How it's drawn: as a message's time over its bubble, its figures one
  /// width, so that they stand as it counts.
  static TextStyle styleOf(BuildContext context) => stampStyle(
    context,
  ).copyWith(fontFeatures: const [FontFeature.tabularFigures()]);

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final now = useTime(
      ref.watch(clockProvider),
      (now) => elapsedLabelChanges(since, now),
    );
    return Text(
      says?.call(elapsedLabel(since, now)) ?? elapsedLabel(since, now),
      maxLines: 1,
      style: styleOf(context),
    );
  }
}

/// What an agent does now, in words alone, on one line (chat.md, *Its next
/// step*): its own [words] for it, which name a file as its run does; else
/// the command its poll [waitsOn], as its card names it; else the [call] it
/// runs, or ran last, as its run draws it, when it names something, or, of one
/// that [started] a subagent, how many work; else Thinking or Working. The live
/// line's, and a row's on Pause all's sheet, whose words end the row where the
/// text around them does.
class LiveWords extends StatelessWidget {
  const LiveWords({
    super.key,
    required this.chat,
    required this.folder,
    this.words,
    this.waitsOn,
    this.waitsOnCode,
    this.call,
    this.started,
    this.thinking = false,
    this.trails = false,
    required this.style,
  });

  /// The words for [step], which the server decided for [chat]'s agent;
  /// Working while it tells none.
  LiveWords.of(
    LiveStep? step, {
    super.key,
    this.started,
    required this.chat,
    required this.folder,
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

  final ChatId chat;

  /// The folder its agent works in, which a file's place is told from.
  final String? folder;
  final String? words;
  final String? waitsOn;
  final bool? waitsOnCode;
  final ThreadItem? call;

  /// What a [call] that started a subagent says in place of its own words
  /// ([startedLabel]); null where it says those, as any other does.
  final String? started;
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
  static Widget? _file(
    BuildContext context,
    String text,
    String? within, {
    String? after,
  }) {
    if (pathWordsOf(text) case (:final verb, :final path)) {
      final (:name, :folder) = filePlaceOf(path, chatFolder: within);
      final line = InfoLineRow(
        what: verb,
        detail: InfoDetail.file(name, folder: folder),
        after: after,
      );
      return FormFactor.of(context) == FormFactor.phone
          ? line
          : PathTip(path: path, does: null, child: line);
    }
    return null;
  }

  /// A command as its card names it, the one a poll waits on or the one
  /// left running once its turn ended, set whole as its run sets the
  /// call's words, by its adapter's mark, alone, with no … after it: code,
  /// a script's path too, or words in Geist, a description of it, a path
  /// it names too (S426). Unmarked, from a server before S426, it reads
  /// as it did before, its file or code (chat.md, *One machine decides
  /// it*, 3). What goes on from it, [after], stands right after its words.
  static Widget called(
    String command, {
    required bool? code,
    required String? folder,
    String? after,
  }) => switch (code) {
    final code? => InfoLineRow(
      what: '',
      detail: InfoDetail.called(command, code: code),
      after: after,
    ),
    null => Builder(
      builder: (context) =>
          _file(context, command, folder, after: after) ??
          InfoLineRow(what: '', detail: InfoDetail.code(command), after: after),
    ),
  };

  @override
  Widget build(BuildContext context) {
    String ended(String text) => trails ? underWay(text) : text;
    return switch ((words, waitsOn, call)) {
      (final words?, _, _) =>
        _file(context, words, folder) ?? written(ended(words), style: style),
      (_, final waitsOn?, _) => called(
        waitsOn,
        code: waitsOnCode,
        folder: folder,
      ),
      (_, _, _?) when started != null => said(started!, style: style),
      (_, _, final call?) when names(call) => InfoLine(
        item: call,
        chat: chat,
        live: true,
      ),
      _ => said(ended(thinking ? 'Thinking' : 'Working'), style: style),
    };
  }
}
