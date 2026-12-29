import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_hooks/flutter_hooks.dart';
import 'package:hooks_riverpod/hooks_riverpod.dart';

import '../backend/backend.dart';
import '../model/chat.dart';
import '../model/project.dart' show ProjectId;
import '../model/thread.dart';
import '../theme/motion.dart';
import '../theme/palette.dart';
import '../theme/text_size.dart';
import '../theme/tokens.dart';
import '../widgets/as_it_stood.dart';
import '../widgets/among_words.dart';
import '../widgets/ask_once.dart';
import '../widgets/buttons.dart';
import '../widgets/cut_line.dart';
import '../widgets/glyph.dart';
import '../widgets/line_box.dart';
import '../widgets/tip.dart';
import 'chat_acts.dart' show pausedWith;
import 'chat_draws.dart';
import 'chat_menu.dart' show chatActionsProvider;
import 'pause_all.dart' show stopsAtStepProvider;
import 'project_rename.dart' show projectRenamingProvider;
import 'queue_link.dart';
import 'team.dart';
import 'thread_state.dart';
import 'time.dart';

// Pausing one agent (SPEC §21; the shell page's pauseone state): Pause and
// Resume in its chat's header, the lines a pause leaves, the step that says
// since when, and a message that waits for its agent to be up.

/// Whether [at] and [now] fall on one day, where the clock is.
bool _sameDay(DateTime at, DateTime now) {
  final day = at.toLocal();
  final today = now.toLocal();
  return day.year == today.year &&
      day.month == today.month &&
      day.day == today.day;
}

/// What [pause]'s line says (the shell page, pauseone): Paused or Resumed
/// and when, at its time today, then yesterday, then on its date.
String pauseLabel(Pause pause, DateTime now) =>
    whenLabelOf(pause.resumed ? 'Resumed' : 'Paused', pause.at, now);

/// What a chat whose agent is starting says it does, once its start shows
/// ([Chat.starting]; A487), in its live line, its row, its team's strip and
/// the Overview: "Starting…", its … as what's under way ends ([underWay]).
const startingLabel = 'Starting';

/// What the line where an agent started fresh says (design page 17, Started
/// fresh): `Started fresh at 01:14 · a new session`, in its own chat alone,
/// `Starting fresh…` while your Start fresh is on its way (A426);
/// its coordinator's shows the call that started it (S178; the owner's n6 on
/// page 27).
String freshLabel(Pause fresh, DateTime now) => fresh.starting
    ? 'Starting fresh…'
    : '${whenLabelOf('Started fresh', fresh.at, now)} · a new session';

/// [what] and when it was, at [at], as a pause's line says it: at its time
/// today, then yesterday, then on its date, as `Paused at 18:42`; Pause
/// all's bar says when it paused so too.
String whenLabelOf(String what, DateTime at, DateTime now) {
  final when = stampLabel(at, now);
  if (_sameDay(at, now)) return '$what at $when';
  return '$what ${when == 'Yesterday' ? 'yesterday' : 'on $when'}';
}

/// What [pause]'s line says after its words: after a restart's, what
/// stopped it (S233; design page 41, section 4): `Paused at 14:33 · WSL
/// restarted`.
String? pauseDetail(Pause pause) => switch (pause.why) {
  final why? => '· $why',
  null => null,
};

/// What a message waiting for [agent]'s chat says before Cancel (the shell
/// page, pauseone, note 3): what of yours the agent waits for, your Allow? or
/// your answer to a question of its own, which the message goes in after
/// (S755), one that pauses once you gave it too; that it goes in once the
/// agent resumes, while Pause all holds it and nothing brings it back yet;
/// that the agent resumes for it while it is otherwise pausing or paused,
/// which it is until a terminal joins as it resumes; Queued while it starts,
/// with no terminal or no word from hc yet, as a new chat's first message
/// waits; and that it waits to go in once the agent is up, behind others, or
/// once another agent has the chat, which moves to it: nothing resumes
/// (A525).
String heldLabel(Chat? agent) => switch (agent) {
  Chat(paused: false, approvals: [_, ...]) => 'Waits for your Allow?',
  Chat(paused: false, stop: AgentStop.ownDialog) => 'Waits for your answer',
  Chat(inPauseAll: true, resuming: false) =>
    'Sent once ${teamNameOf(agent)} resumes',
  Chat(handsOver: true) => 'Waiting to be sent',
  Chat(paused: true) || Chat(pausing: true) =>
    "Resuming ${teamNameOf(agent)}. This is sent once it's ready.",
  // At rest with no process, it resumes for it as a paused one does.
  Chat(asleep: true) =>
    "Resuming ${teamNameOf(agent)}. This is sent once it's ready.",
  null || Chat(agentId: null) || Chat(word: null) => 'Queued',
  _ => 'Waiting to be sent',
};

/// What Pause offers for a chat, as its header's Pause and its menu show it.
enum PauseOffer {
  /// A live agent: at rest, at work, or at its own dialog, whose turn the
  /// pause waits out; or one at rest with no process ([Chat.asleep]).
  pause,

  /// A paused one.
  resume,

  /// One whose pause, or resume, you asked for or the row says goes on.
  pausing,
  resuming,

  /// Nothing to pause, or one Pause all holds, whose composer's line brings
  /// it back alone (the shell page, paused, note 3).
  none,
}

/// What Pause offers for [chat], as its row says it, with what you asked of
/// it on its way ([pausing], [resuming]; A426): what you asked shows from
/// the frame you ask, until the server took it and the row says so; then
/// the row says what goes on, as another device's asking does.
PauseOffer pauseOfferOf(Chat chat) => switch (chat) {
  Chat(inPauseAll: true) => PauseOffer.none,
  Chat(resuming: true) => PauseOffer.resuming,
  Chat(pausing: true) => PauseOffer.pausing,
  Chat(paused: true) => PauseOffer.resume,
  Chat(asleep: true) ||
  Chat(agentId: _?, state: AgentState.idle || AgentState.working) ||
  Chat(agentId: _?, stop: AgentStop.ownDialog) => PauseOffer.pause,
  _ => PauseOffer.none,
};

/// Whether the pause a chat's agent is at stops it at its step (handbrake/p1
/// A), as yours and Pause all's do on a server that stops agents so
/// ([stopsAtStepProvider]). Its [project]'s rename and its own archive wait
/// for its turn's end (SPEC §21, *One agent*, 1).
bool pauseStopsAtStep(
  WidgetRef ref, {
  required ProjectId? project,
  required bool archived,
  bool inPauseAll = false,
}) {
  final renames =
      project != null && ref.watch(projectRenamingProvider(project)) != null;
  return ref.watch(stopsAtStepProvider) &&
      (inPauseAll || !archived && !renames);
}

/// Pause in a chat's header, right after its name, which becomes Resume in
/// its place once its agent paused (the shell page, pauseone, note 1; L68):
/// once its turn ends, or its step ([pauseStopsAtStep]), it
/// compacts when over 150k, its terminal ends and its session stays, a
/// coordinator's members first. Pressed, it shows off until the server
/// answers, and then while its row says pausing, from any device's asking;
/// and Resume shows off alike, while its row says resuming. Every live
/// agent has it, one at its own dialog too, whose turn the pause waits out;
/// a chat with no live agent to pause has none, nor one Pause all holds,
/// whose composer's line resumes it ([PausedWithAll]). Its tip says what it
/// does; the change cross-fades in place.
class PauseButton extends HookConsumerWidget {
  const PauseButton({super.key, required this.chat, this.gap = 0});

  final ChatId chat;

  /// The room before it, which goes with it when there is none.
  final double gap;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final pauses = ref.read(chatActionsProvider);
    // What it offers of its chat, by the name its head has ([headOf]), and
    // whether it leads a team, which pauses with it.
    final (:offer, :leads, :project, :archived) =
        useDrawn(
          ref,
          drawnOf(
            chat,
            (chat) => (
              offer: pauseOfferOf(chat),
              leads: chat.members.isNotEmpty,
              project: chat.projectId,
              archived: chat.archived,
            ),
          ),
        ) ??
        (offer: PauseOffer.none, leads: false, project: null, archived: false);
    final name = useDrawn(ref, headOf(chat).select((head) => head?.name)) ?? '';
    final atStep = pauseStopsAtStep(ref, project: project, archived: archived);
    final pausing = (
      Glyphs.pause,
      'Pausing $name',
      'Pausing $name once its ${atStep ? 'step' : 'turn'} ends',
      null,
    );
    final resuming = (Glyphs.resume, 'Resuming $name', 'Resuming $name', null);
    final (glyph, label, tip, onPressed) = switch (offer) {
      PauseOffer.none => (null, '', '', null),
      PauseOffer.resuming => resuming,
      PauseOffer.pausing => pausing,
      PauseOffer.resume => (
        Glyphs.resume,
        'Resume $name',
        'Resume $name',
        () => pauses.resume(chat),
      ),
      PauseOffer.pause => (
        Glyphs.pause,
        'Pause $name',
        !leads
            ? 'Pause $name: its terminal ends, its session stays'
            : 'Pause $name and its members: '
                  'their terminals end, their sessions stay',
        () => pauses.pause(chat),
      ),
    };
    final Widget? button = switch (glyph) {
      // Pause asks first, by the button, while what it stops works
      // ([PauseAsk]; small-r4/p2 A).
      final glyph? when offer == PauseOffer.pause => PauseAsk(
        chat: chat,
        toEnd: false,
        anchor: (context, pause, asking) => IconButtonGhost(
          glyph: glyph,
          label: label,
          tip: tip,
          pressed: asking,
          onPressed: pause,
        ),
      ),
      final glyph? => IconButtonGhost(
        glyph: glyph,
        label: label,
        tip: tip,
        onPressed: onPressed,
      ),
      null => null,
    };
    return AnimatedSwitcher(
      duration: Motion.of(context).short,
      switchInCurve: Motion.curve,
      switchOutCurve: Motion.reverseCurve,
      child: switch (button) {
        final button? => Padding(
          key: ValueKey(label),
          padding: EdgeInsetsDirectional.only(start: gap),
          child: button,
        ),
        null => const SizedBox.shrink(),
      },
    );
  }
}

/// What [chat]'s Pause asks before it stops anything (shell.md, *One chat's
/// Pause asks first*; small-r4/p2 A), as [chats] list it and the members
/// it takes ([pausedWith]): its title by its name as its head has it
/// ([teamNameOf]), "and its team" for a coordinator that takes members;
/// how many of them work, as their rows say ([Chat.works]), a command one
/// left running too, and that each finishes its current step, then stops
/// with what still runs in its terminal (handbrake/p1 A), or, on a server
/// that doesn't stop it [atStep], once its turn ends; and that their
/// sessions stay. Once none works, as one that came to rest while it asks,
/// it says so. [works] says whether any does: with none, nothing is
/// interrupted, and it pauses at once ([pauseOrAsk]).
({String title, String words, String more, bool works}) pauseAskOf(
  Chat chat,
  List<Chat> chats, {
  required bool atStep,
}) {
  final coordinator = switch (chat.coordinator) {
    final id? => chats.where((each) => each.id == id).firstOrNull,
    null => null,
  };
  final name = teamNameOf(chat, coordinator);
  final members = pausedWith(chat.id, chats);
  final working = [chat, ...members].where((each) => each.works).length;
  final stops = atStep
      ? 'finishes its current step, then stops with what still runs in its '
            'terminal.'
      : 'stops once its turn ends, with what still runs in its terminal.';
  if (members.isEmpty) {
    return (
      title: 'Pause $name?',
      words: working > 0 ? "It's at work. It $stops" : "It's at rest now.",
      more: 'Its session is saved, and it resumes from there.',
      works: working > 0,
    );
  }
  final all = members.length + 1;
  return (
    title: 'Pause $name and its team?',
    words: switch (working) {
      0 => 'None of its $all agents is at work now.',
      1 => '1 of its $all agents is at work. It $stops',
      _ => '$working of its $all agents are at work. Each $stops',
    },
    more: 'Their sessions are saved, and they resume from there.',
    works: working > 0,
  );
}

/// [chat]'s Pause, as its head's, its menu's Pause… and the phone's ask it:
/// [ask] while anything it stops works ([pauseAskOf]), else at once, as
/// nothing is interrupted (shell.md, *One chat's Pause asks first*).
void pauseOrAsk(WidgetRef ref, ChatId chat, VoidCallback ask) {
  final chats = ref.read(chatsProvider).value ?? const <Chat>[];
  final row = chats.where((each) => each.id == chat).firstOrNull;
  if (row == null) return;
  if (pauseAskOf(row, chats, atStep: true).works) return ask();
  ref.read(chatActionsProvider).pause(chat);
}

/// [chat]'s Pause asking first ([AskOnce]; small-r4/p2 A, design page 118's
/// `#menu-pause` and `#phone-pause`): what [pauseAskOf] says, its words
/// following the rows while it asks, Cancel, and Pause in ink, which pauses
/// it unless it no longer offers a pause. Resume asks nothing. On the
/// desktop it asks by what asked, its start on [anchor]'s unless [toEnd];
/// on the phone at the screen's centre. [anchor] is given what pauses
/// ([pauseOrAsk]) and whether it asks, as the head's Pause stands on
/// meanwhile; [openOn] asks it as it changes, as the menu's Pause… does.
/// It goes once the chat is gone, as it stood.
class PauseAsk extends HookConsumerWidget {
  const PauseAsk({
    super.key,
    required this.chat,
    this.anchor,
    this.openOn,
    this.onOpen,
    this.toEnd = true,
  });

  final ChatId chat;
  final Widget Function(BuildContext context, VoidCallback pause, bool asking)?
  anchor;
  final Object? openOn;
  final ValueChanged<bool>? onOpen;
  final bool toEnd;

  /// How wide it is in place, as drawn.
  static const width = 330.0;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final atStep = ref.watch(stopsAtStepProvider);
    final now = ref.watch(
      chatsProvider.select((chats) {
        final all = chats.value ?? const <Chat>[];
        return switch (all.where((each) => each.id == chat).firstOrNull) {
          final row? => pauseAskOf(row, all, atStep: atStep),
          null => null,
        };
      }),
    );
    final asks = useAsItStood(now, leaving: now == null);
    final asking = useState(false);
    if (asks == null) return const SizedBox.shrink();
    final anchor = now == null ? null : this.anchor;
    return AskOnce(
      title: asks.title,
      words: asks.words,
      more: asks.more,
      yes: 'Pause',
      look: ButtonLook.ink,
      toEnd: toEnd,
      widthInPlace: width,
      openOn: openOn,
      closeOn: now == null,
      onOpen: (open) {
        asking.value = open;
        onOpen?.call(open);
      },
      onYes: () {
        // Paused meanwhile, as from another device, it asks nothing more.
        final row = ref
            .read(chatsProvider)
            .value
            ?.where((each) => each.id == chat)
            .firstOrNull;
        if (row != null && pauseOfferOf(row) == PauseOffer.pause) {
          ref.read(chatActionsProvider).pause(chat);
        }
        return null;
      },
      anchor: (context, ask) => anchor == null
          ? const SizedBox.shrink()
          : anchor(context, () => pauseOrAsk(ref, chat, ask), asking.value),
    );
  }
}

/// What a message the server keeps until an agent is up says under it, in
/// place of Queued and Interrupt and send (the shell page, pauseone, note
/// 3): [heldLabel] of the agent it waits for, its chat's or the paused
/// member an @ in it named, then Cancel, which takes it back before it goes
/// in: once the server says so, it folds away at once, since no message of
/// its comes to take its place. A refused Cancel leaves it, and is reported.
class HeldLine extends ConsumerWidget {
  const HeldLine({super.key, required this.chat, required this.message});

  /// The chat whose thread it is in.
  final ChatId chat;

  final YourMessage message;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final waitsFor = message.heldFor ?? chat;
    final agent = ref.watch(
      chatsProvider.select(
        (chats) =>
            chats.value?.where((each) => each.id == waitsFor).firstOrNull,
      ),
    );

    void cancel() {
      final thread = ref.read(threadProvider(chat).notifier);
      unawaited(
        ref
            .read(backendProvider)
            .cancel(chat, message.id)
            .then(
              (_) => thread.takenBack(message.id),
              onError: (Object error, StackTrace stack) =>
                  FlutterError.reportError(
                    FlutterErrorDetails(
                      exception: error,
                      stack: stack,
                      library: 'ruddr',
                      context: ErrorDescription('while taking back a message'),
                    ),
                  ),
            ),
      );
    }

    return WaitLine(
      label: heldLabel(agent),
      acts: [(label: 'Cancel', onTap: cancel)],
    );
  }
}

/// What you can do about a message of yours from the line under it
/// ([WaitLine]): what it says, and what a click on it does.
typedef WaitAct = ({String label, VoidCallback onTap});

/// The line under a message of yours that isn't in yet, at its right edge:
/// [label], how it stands, what it waits for as [heldLabel] says it, that
/// it's on its way, or that it wasn't sent, with why; then what you can do
/// about it, [acts], as Cancel, or Send again and Edit, each a [QueueLink].
/// None under a new chat's first message until the server holds it (L602),
/// nor in an archived chat. Under a message on its way, held or not sent
/// alike, in the chat and in its threads, on every device (S766).
class WaitLine extends StatelessWidget {
  const WaitLine({
    super.key,
    required this.label,
    this.cuts = false,
    this.acts = const [],
  });

  /// How the message stands.
  final String label;

  /// Whether [label] gives way where it and [acts] are too long for one
  /// line, cut with …, as why a message wasn't sent is, which its tip says
  /// whole; else the line wraps.
  final bool cuts;

  final List<WaitAct> acts;

  @override
  Widget build(BuildContext context) {
    final who = TextStyle(
      fontSize: FontSizes.xs,
      color: Palette.of(context).ink3,
    );
    // Each act after a dot of its own.
    final links = [
      for (final act in acts) ...[
        const TextSpan(text: ' · '),
        AmongWords(
          alignment: PlaceholderAlignment.baseline,
          baseline: TextBaseline.alphabetic,
          child: QueueLink(
            label: act.label,
            style: who,
            firstClickOnly: true,
            onTap: act.onTap,
          ),
        ),
      ],
    ];
    final said = [for (final act in acts) ' · ${act.label}'].join();
    final line = Text.rich(
      TextSpan(text: label, children: links),
      style: who,
      textAlign: TextAlign.end,
    );
    return Padding(
      padding: const EdgeInsets.fromLTRB(4, 3, 4, 0),
      // One line is as tall as the page's; a name too long for it wraps
      // it, as the page's `.who` wraps, each line as tall as text makes it,
      // so that Cancel takes its tap on whichever line it ends.
      child: LayoutBuilder(
        builder: (context, constraints) {
          final room =
              constraints.maxWidth -
              acts.length *
                  QueueLink.room *
                  TextSize.times(context, FontSizes.xs);
          final whole = _fitsOneLine(context, '$label$said', who, room);
          if (!whole && !(cuts && _fitsOneLine(context, '…$said', who, room))) {
            return Align(
              alignment: AlignmentDirectional.centerEnd,
              child: line,
            );
          }
          return LineBox(
            fontSize: FontSizes.xs,
            alignment: AlignmentDirectional.centerEnd,
            child: whole
                ? line
                : Row(
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: CrossAxisAlignment.baseline,
                    textBaseline: TextBaseline.alphabetic,
                    children: [
                      Flexible(
                        child: Tip(
                          tip: label,
                          onPhoneTap: true,
                          child: CutLine(label, style: who),
                        ),
                      ),
                      Text.rich(TextSpan(children: links), style: who),
                    ],
                  ),
          );
        },
      ),
    );
  }

  /// Whether [text] in [style] fits on one line [width] wide, with a pixel
  /// to spare, which the words' own layout can take.
  static bool _fitsOneLine(
    BuildContext context,
    String text,
    TextStyle style,
    double width,
  ) {
    final painter = TextPainter(
      text: TextSpan(
        text: text,
        style: DefaultTextStyle.of(context).style.merge(style),
      ),
      textDirection: Directionality.of(context),
      textScaler: MediaQuery.textScalerOf(context),
      maxLines: 1,
    )..layout();
    final fits = painter.width + 1 <= width;
    painter.dispose();
    return fits;
  }
}
