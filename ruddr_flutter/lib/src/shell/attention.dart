import 'dart:async';

import 'package:flutter/material.dart';
import 'package:hooks_riverpod/hooks_riverpod.dart';

import '../backend/acts.dart';
import '../backend/backend.dart';
import '../model/agents.dart';
import '../model/chat.dart';
import '../model/thread.dart';
import '../theme/palette.dart';
import '../theme/sizes.dart';
import '../theme/text_size.dart';
import '../theme/tokens.dart';
import '../widgets/avatar.dart';
import '../widgets/beam.dart';
import '../widgets/buttons.dart';
import '../widgets/fold.dart';
import '../widgets/glyph.dart';
import '../widgets/whole_pixels.dart';
import 'agent_card.dart' show agentCardAsksProvider;
import 'card_comes.dart' show CardSwap;
import 'chat_draws.dart';
import 'decision_card.dart' show CardRefusal;
import 'info_run.dart';
import 'interrupted.dart';
import 'chat_menu.dart' show chatActionsProvider;
import 'live_terminal.dart' show hasLiveTerminal;
import 'message_text.dart';
import 'named_files.dart' show saidIn;
import 'open_chat.dart';
import 'screen_view.dart';
import 'time.dart';

/// Why [agent] stopped, as its card, its chat's row and Needs you say it
/// (the shell page, failed), by its descriptor's name (A147); an
/// interruption Ruddr gave up on after its 6 hours, in its
/// [interruption]'s words (S146; [waitsForYouWords]); and a start that told
/// nothing, after its [startLimit], the server's own (S677), 20 s from a
/// server before it.
String stopReason(
  AgentStop stop,
  AgentDescriptor agent, {
  Interruption? interruption,
  Duration? startLimit,
}) => switch (stop) {
  AgentStop.ownDialog => "Blocked at ${agent.name}'s own dialog",
  AgentStop.error => 'Stopped on an error',
  AgentStop.exited => 'Its program exited',
  AgentStop.noStatus =>
    "It wasn't ready within ${limitLabel(startLimit ?? _olderStartLimit)}",
  AgentStop.interrupted => switch (interruption) {
    final interruption? => waitsForYouWords(interruption, agent),
    null => 'Interrupted for 6 hours',
  },
};

/// How long a server before S677 gave a start, which its rows don't say.
const _olderStartLimit = Duration(seconds: 20);

/// Why [chat]'s agent, [agent], stopped, as [stopReason] says it, with its
/// interruption and how long its start was given.
String stopReasonOf(Chat chat, AgentDescriptor agent) => stopReason(
  chat.stop ?? AgentStop.error,
  agent,
  interruption: chat.interruption,
  startLimit: chat.startLimit,
);

/// An option of a dialog on an agent's screen: its number, after the
/// cursor (❯) when it is on it.
final _option = RegExp(r'^\s*(?:❯\s*)?\d+\.\s');

/// The option under the cursor (❯). A cursor on any other line, as on
/// Claude's input, marks none.
final _chosen = RegExp(r'^\s*❯\s*\d+\.\s');

/// What of [screen] the card of Claude's own dialog shows, as the page's
/// failed state draws it: the dialog's question, then its options, each on
/// one line, cut short with … where it goes on. A screen with no option under
/// the cursor (❯) shows its last lines.
String dialogOf(String screen) {
  final lines = screen.split('\n');
  final cursor = lines.lastIndexWhere(_chosen.hasMatch);
  if (cursor < 0) return tailOf(screen);
  final question = lines
      .sublist(0, cursor)
      .lastIndexWhere((line) => line.trimRight().endsWith('?'));
  final shown = [if (question >= 0) lines[question].trimRight()];
  final asked = shown.length;
  var index = question >= 0 ? question + 1 : cursor;
  while (index < cursor && lines[index].trim().isEmpty) {
    index++;
  }
  for (; index < lines.length; index++) {
    final line = lines[index];
    if (_option.hasMatch(line)) {
      shown.add(line.trimRight());
    } else if (line.trim().isEmpty || shown.length == asked) {
      break;
    } else if (!shown.last.endsWith(' …')) {
      // A line that goes on the option above it.
      shown.last = '${shown.last} …';
    }
  }
  return shown.join('\n');
}

/// The last [count] lines of [screen], as a stop's card shows them: Open
/// screen shows the rest.
String tailOf(String screen, {int count = 12}) {
  final lines = screen.trimRight().split('\n');
  return lines.skip(lines.length > count ? lines.length - count : 0).join('\n');
}

/// What an Allow?'s or a stop's card draws of its chat: its agent, which it
/// names; whose member it is, whose face leads why it reaches you, and
/// whether it does ([Chat.reachesYou]); and whether its agent has a terminal
/// to watch.
typedef _AskDraws = ({
  ChatId id,
  AgentKind kind,
  ChatId? coordinator,
  bool reachesYou,
  bool terminal,
});

_AskDraws _askDrawsOf(Chat chat, ThreadItem item) => (
  id: chat.id,
  kind: chat.kind,
  coordinator: chat.coordinator,
  reachesYou: chat.reachesYou(switch (item) {
    Asked(:final approval) => approval.forward,
    Stopped(:final forward) => forward,
    _ => null,
  }),
  terminal: hasLiveTerminal(chat),
);

/// An Allow? or a stop in the thread: its card while it lasts. A stop's
/// folds into its information line once it went, the server's under the card's
/// id ([Stopped.kept]; S747), which names the agent that stopped, whatever its
/// chat runs since; an Allow?'s folds away as
/// its [ApprovalLine] opens in its place (motion.md, *Cards*). Its agent's
/// own dialog keeps its line above its card while it waits, as the page's
/// failed state draws it, and both go as the dialog's own line comes; each
/// names its agent as its descriptor does (A147). One whose hook asks after
/// all is the same Allow?, still waiting (S657): its card turns into the
/// hook's where it stands ([CardSwap]).
///
/// It is handed its [chat]'s id, and reads what its card draws of it
/// ([_AskDraws]; A524).
class AttentionPiece extends HookConsumerWidget {
  const AttentionPiece({
    super.key,
    required this.item,
    required this.chat,
    required this.now,
  });

  /// An [Asked], an [ApprovalLine] or a [Stopped].
  final ThreadItem item;

  final ChatId chat;
  final DateTime now;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final chat = useDrawn(
      ref,
      drawnOf(this.chat, (chat) => _askDrawsOf(chat, item)),
    );
    if (chat == null) return const SizedBox.shrink();
    final agent = ref.watch(
      agentProvider(switch (item) {
        Stopped(:final agent?) => agent,
        _ => chat.kind,
      }),
    );
    return switch (item) {
      Asked(:final approval) => CardSwap(
        glidesOn: approval.kind,
        child: KeyedSubtree(
          key: ValueKey(approval.kind),
          child: switch (approval.kind) {
            ApprovalKind.dialog => Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                // The hook's Allow? before it says on its own line that it
                // had no answer.
                InfoLineRow(
                  glyph: Glyphs.alert,
                  warn: true,
                  what: '${agent.name} showed its own dialog',
                  when: stampLabel(approval.requestedAt, now),
                ),
                Padding(
                  padding: const EdgeInsets.only(top: 12),
                  child: _ScreenCard(
                    title: stopReason(AgentStop.ownDialog, agent),
                    screen: switch (approval.screen) {
                      final screen? => dialogOf(screen),
                      null => null,
                    },
                    chat: chat,
                    approval: approval,
                    forward: approval.forward,
                    at: approval.requestedAt,
                    now: now,
                  ),
                ),
              ],
            ),
            ApprovalKind.hook => _AskCard(
              chat: chat,
              approval: approval,
              now: now,
            ),
          },
        ),
      ),
      // What became of it: an Allowed reads plain, with a check, for calm;
      // Denied and No answer warn, as lines about what needed you.
      ApprovalLine(:final approval, :final end) => InfoLineRow(
        glyph: end == ApprovalEnd.allowed ? Glyphs.check : Glyphs.alert,
        warn: end != ApprovalEnd.allowed,
        what: end.label,
        detail: InfoDetail.code(approval.summary),
        when: stampLabel(approval.requestedAt, now),
      ),
      Stopped(
        :final id,
        :final stop,
        :final screen,
        :final forward,
        :final went,
        :final at,
        :final interruption,
        :final startLimit,
      ) =>
        _CardOrLine(
          card: went
              ? null
              : _ScreenCard(
                  title: stopReason(
                    stop,
                    agent,
                    interruption: interruption,
                    startLimit: startLimit,
                  ),
                  screen: switch (screen) {
                    final screen? => tailOf(screen),
                    null => null,
                  },
                  chat: chat,
                  forward: forward,
                  resumes:
                      stop == AgentStop.interrupted &&
                      interruption?.cause != InterruptionCause.notInPlan,
                  // A model its plan leaves out, which a resume would only
                  // meet again, has Pick another model in Resume's place
                  // (A348).
                  picksModel:
                      stop == AgentStop.interrupted &&
                      interruption?.cause == InterruptionCause.notInPlan,
                  // An error's, an exit's and no status's come back on
                  // their session (unbuilt/p1 (4)).
                  resumesStop: switch (stop) {
                    AgentStop.error ||
                    AgentStop.exited ||
                    AgentStop.noStatus => id,
                    AgentStop.ownDialog || AgentStop.interrupted => null,
                  },
                  at: at,
                  now: now,
                ),
          line: went
              ? InfoLineRow(
                  glyph: Glyphs.alert,
                  warn: true,
                  what: stopReason(
                    stop,
                    agent,
                    interruption: interruption,
                    startLimit: startLimit,
                  ),
                  when: stampLabel(at, now),
                )
              : null,
        ),
      _ => const SizedBox.shrink(),
    };
  }
}

/// A card that folds into its line once it went, as the line opens.
class _CardOrLine extends StatelessWidget {
  const _CardOrLine({required this.card, required this.line});

  final Widget? card;
  final Widget? line;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Fold(child: card),
        Fold(child: line),
      ],
    );
  }
}

/// A kind of card, in capitals after its dot (app.css's `.kind`), as an
/// Allow?'s or a decision's card names it.
class KindTag extends StatelessWidget {
  const KindTag({super.key, required this.label, required this.dot});

  final String label;
  final Color dot;

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Container(
          width: 7,
          height: 7,
          decoration: BoxDecoration(color: dot, shape: BoxShape.circle),
        ),
        const SizedBox(width: 5),
        Text(
          label.toUpperCase(),
          semanticsLabel: label,
          style: TextStyle(
            fontSize: 10.5,
            fontWeight: FontWeight.w600,
            height: 1,
            letterSpacing: .06 * 10.5,
            color: Palette.of(context).ink2,
          ),
        ),
      ],
    );
  }
}

/// An Allow? the agent's hook waits on (app.css's `.card`): its kind and
/// tool, what it asks to run, why a member's reaches you once forwarded, and
/// Allow and Deny.
class _AskCard extends StatelessWidget {
  const _AskCard({
    required this.chat,
    required this.approval,
    required this.now,
  });

  final _AskDraws chat;
  final Approval approval;
  final DateTime now;

  @override
  Widget build(BuildContext context) {
    final palette = Palette.of(context);
    return Align(
      alignment: Alignment.topLeft,
      child: ConstrainedBox(
        // As wide as the thread on the phone (app.css's `.phone .card`).
        constraints: BoxConstraints(maxWidth: Sizes.of(context).cardWidth),
        child: DecoratedBox(
          decoration: BoxDecoration(
            color: palette.surface,
            borderRadius: BorderRadius.circular(Radii.card),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 12,
                  vertical: 9,
                ),
                decoration: BoxDecoration(
                  border: PixelBorder.of(
                    context,
                    bottom: BorderSide(color: palette.line),
                  ),
                ),
                child: Row(
                  children: [
                    Semantics(
                      container: true,
                      liveRegion: true,
                      child: KindTag(label: 'Allow?', dot: palette.kind3),
                    ),
                    if (approval.tool case final tool?) ...[
                      const SizedBox(width: 8),
                      Text(
                        tool,
                        style: TextStyle(
                          fontSize: FontSizes.xs,
                          height: 1,
                          color: palette.ink3,
                        ),
                      ),
                    ],
                  ],
                ),
              ),
              Padding(
                padding: const EdgeInsets.fromLTRB(12, 10, 12, 8),
                child: Text(
                  approval.summary,
                  style: TextStyle(
                    fontFamily: Fonts.mono,
                    fontSize: 13,
                    fontWeight: FontWeight.w500,
                    height: 1.35,
                    color: palette.ink,
                  ),
                ),
              ),
              Fold(
                child: switch (approval.forward) {
                  final note? => _Forward(
                    chat: chat,
                    note: note,
                    padding: const EdgeInsets.fromLTRB(12, 0, 12, 0),
                  ),
                  null => null,
                },
              ),
              _CardFoot(
                chat: chat,
                approval: approval,
                at: approval.requestedAt,
                now: now,
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// A card for what the agent's screen shows, edged in red (app.css's
/// `.attn`): Claude's own dialog, with Allow and Deny, or a stop, with why a
/// member's reaches you once forwarded. Open screen shows the rest, while
/// its agent has a live terminal.
class _ScreenCard extends StatelessWidget {
  const _ScreenCard({
    required this.title,
    required this.screen,
    required this.chat,
    required this.at,
    required this.now,
    this.approval,
    this.forward,
    this.resumes = false,
    this.picksModel = false,
    this.resumesStop,
  });

  final String title;
  final String? screen;
  final _AskDraws chat;

  /// The dialog's Allow?, which Allow and Deny answer.
  final Approval? approval;

  /// Why a member's dialog or stop reaches you, once it does.
  final String? forward;

  /// Whether it offers Resume: an interruption Ruddr gave up on (S146).
  final bool resumes;

  /// Whether it offers Pick another model: an interruption whose model its
  /// plan leaves out (A348).
  final bool picksModel;

  /// The stop whose agent Resume brings back on its session, by its card
  /// ([Stopped.id]): an error's, an exit's or no status's (unbuilt/p1
  /// (4)); null for any other.
  final String? resumesStop;

  final DateTime at;
  final DateTime now;

  @override
  Widget build(BuildContext context) {
    final palette = Palette.of(context);
    final screen = this.screen;
    final resumesStop = this.resumesStop;
    return Align(
      alignment: Alignment.topLeft,
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 600),
        child: Container(
          decoration: BoxDecoration(
            color: palette.surface,
            borderRadius: BorderRadius.circular(Radii.card),
            border: PixelBorder.allOf(context, color: palette.negative),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 12,
                  vertical: 9,
                ),
                decoration: BoxDecoration(
                  color: palette.negativeSoft,
                  // Inside the card's 1 px edge.
                  borderRadius: BorderRadius.vertical(
                    top: Radius.circular(Radii.inside(Radii.card, 1)),
                  ),
                ),
                child: Row(
                  children: [
                    Glyph(Glyphs.alert, size: 14, color: palette.negative),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        title,
                        // Whole on as many lines as it takes, where the
                        // phone's text is larger.
                        maxLines: TextSize.larger(context) ? null : 1,
                        overflow: TextSize.larger(context)
                            ? TextOverflow.clip
                            : TextOverflow.ellipsis,
                        style: TextStyle(
                          fontSize: FontSizes.s,
                          fontWeight: FontWeight.w600,
                          height: 1.35,
                          color: palette.negative,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
              if (screen != null && screen.trim().isNotEmpty)
                Container(
                  margin: const EdgeInsets.fromLTRB(12, 10, 12, 0),
                  padding: const EdgeInsets.symmetric(
                    horizontal: 12,
                    vertical: 10,
                  ),
                  clipBehavior: Clip.hardEdge,
                  decoration: BoxDecoration(
                    color: palette.screenBg,
                    // A picture of the screen inside the card, 12 in from
                    // its side: the card's corner less that (look.md).
                    borderRadius: BorderRadius.circular(
                      Radii.inside(Radii.card, 12),
                    ),
                  ),
                  // Lines never wrap, so the agent's layout holds.
                  child: Text.rich(
                    screenSpan(screen.trimRight(), palette),
                    softWrap: false,
                    overflow: TextOverflow.clip,
                    style: TextStyle(
                      fontFamily: Fonts.mono,
                      fontSize: 11.5,
                      height: 1.45,
                      color: palette.screenInk,
                    ),
                  ),
                ),
              Fold(
                child: switch (forward) {
                  final note? => _Forward(
                    chat: chat,
                    note: note,
                    padding: const EdgeInsets.fromLTRB(12, 10, 12, 0),
                  ),
                  null => null,
                },
              ),
              _CardFoot(
                chat: chat,
                approval: approval,
                at: at,
                now: now,
                // Only while the agent has a terminal to watch, as Terminal
                // in its menu and Ctrl+` ask: one a restart's pause or its
                // program's exit took is gone, and the server refuses it
                // (shell.md, *Only what the app can do*).
                screen: chat.terminal,
                resumes: resumes,
                picksModel: picksModel,
                resumesStop: resumesStop,
              ),
              if (resumesStop != null) _NotResumed(stop: resumesStop),
            ],
          ),
        ),
      ),
    );
  }
}

/// A card's foot (app.css's `.card-f`): Allow and Deny for an Allow?, Open
/// screen for what the screen shows, and when it came, and where it waits:
/// in Needs you, or, for a member's not forwarded yet, with its coordinator
/// (shell.md, *Needs you is what blocks*).
class _CardFoot extends ConsumerWidget {
  const _CardFoot({
    required this.chat,
    required this.approval,
    required this.at,
    required this.now,
    this.resumes = false,
    this.picksModel = false,
    this.screen = false,
    this.resumesStop,
  });

  final _AskDraws chat;
  final Approval? approval;
  final DateTime at;
  final DateTime now;

  /// Whether it offers Resume: an interruption Ruddr gave up on (S146).
  final bool resumes;

  /// Whether it offers Pick another model: an interruption whose model its
  /// plan leaves out (A348).
  final bool picksModel;

  /// Whether it offers Open screen.
  final bool screen;

  /// The stop whose agent its Resume brings back on its session
  /// ([_ScreenCard.resumesStop]).
  final String? resumesStop;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final palette = Palette.of(context);
    final approval = this.approval;
    final actions = ref.read(chatActionsProvider);
    // An answer goes once: from the frame you press it, the Allow? leaves
    // its chat ([answeringAllow]; A426), and its card with it.
    final answerable = approval != null;
    final resumesStop = this.resumesStop;
    // Its Resume on its way, or taken, until its card goes ([resumingStop];
    // A426).
    final resuming =
        resumesStop != null &&
        ref.watch(
          actsProvider.select(
            (acts) => acts.any((act) => act.what == (stop: resumesStop)),
          ),
        );
    // A member's waits on its coordinator until the coordinator forwards it.
    final waits = chat.reachesYou ? 'in Needs you' : 'with its coordinator';
    final larger = TextSize.larger(context);
    final stamp = Text(
      '${stampLabel(at, now)} · $waits',
      maxLines: 1,
      softWrap: false,
      overflow: TextOverflow.ellipsis,
      textAlign: TextAlign.right,
      style: TextStyle(fontSize: 11, height: 1, color: palette.ink3),
    );
    return Padding(
      padding: const EdgeInsets.fromLTRB(12, 8, 12, 10),
      // Its buttons on as many lines as they need, as with the phone's
      // largest text (A496).
      child: LayoutBuilder(
        builder: (context, room) => Row(
          children: [
            ConstrainedBox(
              constraints: BoxConstraints(maxWidth: room.maxWidth),
              child: Wrap(
                spacing: 8,
                runSpacing: 8,
                crossAxisAlignment: WrapCrossAlignment.center,
                children: [
                  if (approval != null) ...[
                    Button(
                      label: 'Allow',
                      firstClickOnly: true,
                      look: ButtonLook.primary,
                      small: true,
                      onPressed: answerable
                          ? () => actions.answer(chat.id, approval, allow: true)
                          : null,
                    ),
                    Button(
                      label: 'Deny',
                      firstClickOnly: true,
                      small: true,
                      onPressed: answerable
                          ? () =>
                                actions.answer(chat.id, approval, allow: false)
                          : null,
                    ),
                  ],
                  // Resume brings an error's, an exit's or no status's agent
                  // back on its session (unbuilt/p1 (4)), once: the card takes
                  // no other press until it goes as the agent runs, or the
                  // server refuses.
                  if (resumesStop case final stop?)
                    Button(
                      label: 'Resume',
                      firstClickOnly: true,
                      look: ButtonLook.primary,
                      small: true,
                      onPressed: resuming
                          ? null
                          : () => actions.resumeStop(chat.id, stop),
                    ),
                  // Resume tries its agent again now, its 6 hours counted
                  // again (S146; agents.md, *Auto resume*).
                  if (resumes)
                    Button(
                      label: 'Resume',
                      firstClickOnly: true,
                      look: ButtonLook.primary,
                      small: true,
                      onPressed: () => unawaited(
                        ref
                            .read(backendProvider)
                            .resumeInterrupted(chat.id)
                            .catchError(
                              (Object error, StackTrace stack) => _report(
                                error,
                                stack,
                                'while resuming an interrupted agent',
                              ),
                            ),
                      ),
                    ),
                  // Pick another model opens its agent's card, as /model in
                  // its box does, whose Model row picks it, and Ruddr resumes
                  // it on the one you pick (S506, A348): its sheet on the
                  // phone.
                  if (picksModel)
                    Button(
                      label: 'Pick another model',
                      look: ButtonLook.primary,
                      small: true,
                      onPressed: () =>
                          ref.read(agentCardAsksProvider.notifier).ask(chat.id),
                    ),
                  if (screen)
                    Button(
                      label: 'Open its terminal',
                      glyph: Glyphs.terminal,
                      look: ButtonLook.ghost,
                      small: true,
                      onPressed: () =>
                          ref.read(openScreenProvider.notifier).open(chat.id),
                    ),
                  // After them where the phone's text is larger.
                  if (larger) stamp,
                ],
              ),
            ),
            // When it came and where it waits, at the end, its own end cut
            // short where the buttons leave it too little room, as beside
            // Pick another model on the phone (A348).
            if (!larger)
              Expanded(
                child: Padding(
                  padding: const EdgeInsets.only(left: 8),
                  child: stamp,
                ),
              ),
          ],
        ),
      ),
    );
  }
}

/// Why the latest Resume of each stop's card ([Stopped.id]; unbuilt/p1 (4))
/// didn't go, in the server's words, as you asked for it on this device:
/// its card says it under its foot until you press Resume again. A later
/// stop has a card of its own. The Resume itself is an act of yours
/// ([ChatActions.resumeStop]; A426).
final stopRefusalsProvider =
    NotifierProvider<StopRefusals, Map<String, String>>(StopRefusals.new);

class StopRefusals extends Notifier<Map<String, String>> {
  @override
  Map<String, String> build() => const {};

  /// Says that [stop]'s Resume didn't go, for [reason].
  void say(String stop, String reason) => state = {...state, stop: reason};

  /// Lets go of why [stop]'s last Resume didn't go, as you press it again.
  void clear(String stop) {
    if (!state.containsKey(stop)) return;
    state = {
      for (final MapEntry(:key, :value) in state.entries)
        if (key != stop) key: value,
    };
  }
}

/// Why a stop's Resume didn't go, under its card's foot, in the server's
/// words, as a check's Done says it ([CardRefusal]): it folds away as you
/// press Resume again.
class _NotResumed extends ConsumerWidget {
  const _NotResumed({required this.stop});

  /// The stop's card ([Stopped.id]).
  final String stop;

  @override
  Widget build(BuildContext context, WidgetRef ref) => CardRefusal(
    words: switch (ref.watch(
      stopRefusalsProvider.select((refused) => refused[stop]),
    )) {
      final reason? => 'Not resumed · $reason',
      null => null,
    },
  );
}

/// Why a member's Allow? or stop reaches you, on its card in the member's
/// own chat: its coordinator's note, or the server's reason, in full, led by
/// the coordinator's face, as its messages' lines lead (shell.md, *Needs you
/// is what blocks*).
class _Forward extends ConsumerWidget {
  const _Forward({
    required this.chat,
    required this.note,
    required this.padding,
  });

  /// The member's chat.
  final _AskDraws chat;

  final String note;
  final EdgeInsets padding;

  /// Its words' size and line height: the card's, as what it asks to run.
  static const _size = 13.0;
  static const _height = 1.4;

  /// The coordinator's face, as a message's line has it.
  static const _face = 14.0;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final palette = Palette.of(context);
    final face = ref.watch(
      chatsProvider.select(
        (chats) => switch (chats.value
            ?.where((each) => each.id == chat.coordinator)
            .firstOrNull) {
          final coordinator? => (coordinator.avatarSeed, coordinator.palette),
          null => null,
        },
      ),
    );
    return Padding(
      padding: padding,
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          if (face case (final seed, final colours)) ...[
            Padding(
              // On its first line's middle.
              padding: const EdgeInsets.only(
                top: (_size * _height - _face) / 2,
              ),
              child: Avatar(
                seed: seed,
                colors: AvatarPalettes.of(colours),
                size: _face,
                ring: palette.surface,
              ),
            ),
            const SizedBox(width: 8),
          ],
          // As its bubble reads it (A69).
          Expanded(
            child: DefaultTextStyle.merge(
              style: TextStyle(
                fontSize: _size,
                height: _height,
                color: palette.ink2,
              ),
              child: MessageText(
                note,
                onPage: true,
                said: saidIn(chat.coordinator ?? chat.id),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// Reports [error], met [doing], as the app reports a call that failed.
void _report(Object error, StackTrace stack, String doing) =>
    FlutterError.reportError(
      FlutterErrorDetails(
        exception: error,
        stack: stack,
        library: 'ruddr',
        context: ErrorDescription(doing),
      ),
    );
