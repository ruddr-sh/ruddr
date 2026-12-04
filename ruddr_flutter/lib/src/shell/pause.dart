import 'dart:async';

import 'package:flutter/material.dart';
import 'package:hooks_riverpod/hooks_riverpod.dart';

import '../backend/backend.dart';
import '../model/chat.dart';
import '../model/thread.dart';
import '../theme/motion.dart';
import '../theme/palette.dart';
import '../theme/tokens.dart';
import '../widgets/buttons.dart';
import '../widgets/glyph.dart';
import '../widgets/line_box.dart';
import 'kept_asks.dart';
import 'menu_toast.dart';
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

/// What [pause]'s line says (the shell page, pauseone): in its own chat,
/// Paused or Resumed and when, at its time today, then yesterday, then on
/// its date; in its coordinator's, Paused or Resumed and the member.
String pauseLabel(Pause pause, DateTime now) {
  final what = pause.resumed ? 'Resumed' : 'Paused';
  if (pause.member case final member?) return '$what $member';
  return whenLabelOf(what, pause.at, now);
}

/// What the line where an agent started fresh says (design page 17, Started
/// fresh): `Started fresh at 01:14 · a new session`, in its own chat alone;
/// its coordinator's shows the call that started it (S178; the owner's n6 on
/// page 27).
String freshLabel(Pause fresh, DateTime now) =>
    '${whenLabelOf('Started fresh', fresh.at, now)} · a new session';

/// [what] and when it was, at [at], as a pause's line says it: at its time
/// today, then yesterday, then on its date, as `Paused at 18:42`; Pause
/// all's bar says when it paused so too.
String whenLabelOf(String what, DateTime at, DateTime now) {
  final when = stampLabel(at, now);
  if (_sameDay(at, now)) return '$what at $when';
  return '$what ${when == 'Yesterday' ? 'yesterday' : 'on $when'}';
}

/// What [pause]'s line says after a member's, in its coordinator's chat:
/// when, as a message's time says it. Its own chat's says when in its
/// words, and after a restart's what stopped it (S233; design page 41,
/// section 4): `Paused at 14:33 · WSL restarted`.
String? pauseDetail(Pause pause, DateTime now) => switch (pause) {
  Pause(member: null, why: null) => null,
  Pause(member: null, :final why?) => '· $why',
  _ => stampLabel(pause.at, now),
};

/// What a message waiting for [agent]'s chat says before Cancel (the shell
/// page, pauseone, note 3): that the agent resumes for it while it is
/// pausing or paused, which it is until a terminal joins as it resumes;
/// Queued while it starts, with no terminal or no word from hc yet, as a
/// new chat's first message waits; and that it waits to go in once the
/// agent is up, behind others.
String heldLabel(Chat? agent) => switch (agent) {
  Chat(paused: true) || Chat(pausing: true) =>
    "Resuming ${teamNameOf(agent)}; this goes in once it's up",
  null || Chat(agentId: null) || Chat(word: null) => 'Queued',
  _ => 'Waiting to go in',
};

/// Whether you asked each chat's agent to pause, true, or to resume, false,
/// until the server answers: from then on its row says the rest, pausing
/// from the request until paused, and resuming from Resume's mark until a
/// terminal joins (SPEC §21). An answer can come before the row that says
/// so, which then shows a moment late; a pause that can't finish leaves the
/// row as it was, and Pause shows again. A refusal is reported, and says why
/// in the menu's toast, in the server's words (L320).
final keptPausesProvider = NotifierProvider<KeptPauses, Map<ChatId, bool>>(
  KeptPauses.new,
);

class KeptPauses extends KeptAsks<ChatId, bool> {
  /// Pauses [chat]'s agent once its turn ends (SPEC §21).
  void pause(ChatId chat) => ask(
    chat,
    true,
    () => ref.read(backendProvider).pause(chat),
    doing: _doing,
  );

  /// Resumes [chat]'s paused agent with its session.
  void resume(ChatId chat) => ask(
    chat,
    false,
    () => ref.read(backendProvider).resume(chat),
    doing: _doing,
  );

  static const _doing = "while pausing or resuming a chat's agent";

  @override
  void refused(ChatId key, Refused refusal) =>
      ref.read(menuToastProvider.notifier).showRefused(key, refusal);
}

/// What Pause offers for a chat, as its header's Pause and its menu show it.
enum PauseOffer {
  /// A live agent: at rest, at work, or at its own dialog, whose turn the
  /// pause waits out.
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

/// What Pause offers for [chat], with what you [asked] of it on this device
/// ([keptPausesProvider]): what you asked shows until the server took it and
/// the row says so; then the row says what goes on, as another device's
/// asking does.
PauseOffer pauseOfferOf(Chat chat, bool? asked) => switch (chat) {
  Chat(inPauseAll: true) => PauseOffer.none,
  _ when asked == false => PauseOffer.resuming,
  _ when asked == true => PauseOffer.pausing,
  Chat(resuming: true) => PauseOffer.resuming,
  Chat(pausing: true) => PauseOffer.pausing,
  Chat(paused: true) => PauseOffer.resume,
  Chat(agentId: _?, state: AgentState.idle || AgentState.working) ||
  Chat(agentId: _?, stop: AgentStop.ownDialog) => PauseOffer.pause,
  _ => PauseOffer.none,
};

/// Pause in a chat's header, right after its name, which becomes Resume in
/// its place once its agent paused (the shell page, pauseone, note 1; L68):
/// once its turn ends, it
/// compacts when over 150k, its terminal ends and its session stays, a
/// coordinator's members first. Pressed, it shows off until the server
/// answers, and then while its row says pausing, from any device's asking;
/// and Resume shows off alike, while its row says resuming. Every live
/// agent has it, one at its own dialog too, whose turn the pause waits out;
/// a chat with no live agent to pause has none, nor one Pause all holds,
/// whose composer's line resumes it ([PausedWithAll]). Its tip says what it
/// does; the change cross-fades in place.
class PauseButton extends ConsumerWidget {
  const PauseButton({
    super.key,
    required this.chat,
    this.coordinator,
    this.gap = 0,
  });

  final Chat chat;

  /// Its coordinator, when it is a member, whose team names it.
  final Chat? coordinator;

  /// The room before it, which goes with it when there is none.
  final double gap;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final asked = ref.watch(keptPausesProvider.select((kept) => kept[chat.id]));
    final pauses = ref.read(keptPausesProvider.notifier);
    final name = teamNameOf(chat, coordinator);
    final pausing = (
      Glyphs.pause,
      'Pausing $name',
      'Pausing $name once its turn ends',
      null,
    );
    final resuming = (Glyphs.resume, 'Resuming $name', 'Resuming $name', null);
    final (glyph, label, tip, onPressed) = switch (pauseOfferOf(chat, asked)) {
      PauseOffer.none => (null, '', '', null),
      PauseOffer.resuming => resuming,
      PauseOffer.pausing => pausing,
      PauseOffer.resume => (
        Glyphs.resume,
        'Resume $name',
        'Resume $name',
        () => pauses.resume(chat.id),
      ),
      PauseOffer.pause => (
        Glyphs.pause,
        'Pause $name',
        chat.members.isEmpty
            ? 'Pause $name: its terminal ends, its session stays'
            : 'Pause $name and its members: '
                  'their terminals end, their sessions stay',
        () => pauses.pause(chat.id),
      ),
    };
    final Widget? button = switch (glyph) {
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
    final palette = Palette.of(context);
    final waitsFor = message.heldFor ?? chat;
    final agent = ref.watch(
      chatsProvider.select(
        (chats) =>
            chats.value?.where((each) => each.id == waitsFor).firstOrNull,
      ),
    );
    final who = TextStyle(fontSize: FontSizes.xs, color: palette.ink3);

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

    final label = '${heldLabel(agent)} · ';
    final line = Text.rich(
      TextSpan(
        text: label,
        children: [
          WidgetSpan(
            alignment: PlaceholderAlignment.baseline,
            baseline: TextBaseline.alphabetic,
            child: QueueLink(label: 'Cancel', style: who, onTap: cancel),
          ),
        ],
      ),
      style: who,
      textAlign: TextAlign.end,
    );
    return Padding(
      padding: const EdgeInsets.fromLTRB(4, 3, 4, 0),
      // One line is as tall as the page's; a name too long for it wraps
      // it, as the page's `.who` wraps, each line as tall as text makes it,
      // so that Cancel takes its tap on whichever line it ends.
      child: LayoutBuilder(
        builder: (context, constraints) =>
            _fitsOneLine(
              context,
              '${label}Cancel',
              who,
              constraints.maxWidth - QueueLink.room,
            )
            ? LineBox(
                fontSize: FontSizes.xs,
                alignment: AlignmentDirectional.centerEnd,
                child: line,
              )
            : Align(alignment: AlignmentDirectional.centerEnd, child: line),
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
