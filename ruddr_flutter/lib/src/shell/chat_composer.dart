import 'dart:math' as math;

import 'package:flutter/widgets.dart';
import 'package:flutter_hooks/flutter_hooks.dart';
import 'package:hooks_riverpod/hooks_riverpod.dart';

import '../backend/backend.dart';
import '../model/agents.dart' show AgentCan, agentOn;
import '../model/chat.dart';
import '../model/goals.dart' show GoalLine;
import '../model/shortcuts.dart';
import 'agent_card.dart' show agentCardAsksProvider;
import 'box_lists.dart';
import 'chat_draws.dart';
import 'chat_menu.dart' show chatActionsProvider;
import 'chat_models.dart';
import '../model/thread.dart';
import '../theme/motion.dart';
import '../widgets/keys_ask.dart';
import 'composer.dart';
import 'context_donut.dart';
import 'goal_box.dart';
import 'goal_strip.dart';
import 'machine_state.dart' show machineProvider;
import 'new_chat.dart';
import 'pause_all.dart';
import 'staged.dart';
import 'staged_tab.dart';
import 'thread_state.dart';

/// What a chat's composer draws of it: its name, in its hint; the agent its
/// next message goes to, its own or another that waits to take it over
/// (A458), whether it [moves] there, and the account that one runs on, by its
/// name, none for another with none picked (S534); whether its stop key goes
/// to an open turn; and whether the line of Pause all and its context's donut
/// stand.
typedef _BoxDraws = ({
  String name,
  AgentKind kind,
  bool moves,
  String? account,
  bool stops,
  bool paused,
  bool context,
});

_BoxDraws _boxDrawsOf(Chat chat) => (
  name: chat.name,
  kind: chat.nextAgent?.kind ?? chat.kind,
  moves: chat.nextAgent != null,
  account: switch (chat.nextAgent) {
    final next? => next.subscription,
    null => chat.subscription,
  },
  // Only to an agent whose turn is open, as its Stop does ([Chat.turnOpen];
  // A162), and never cutting the turn end a pause waits on.
  stops: chat.turnOpen && !chat.pausing && !chat.paused,
  paused: chat.inPauseAll && chat.paused,
  context: chat.context != null,
);

/// A chat's composer, wherever the chat is written to (AGENTS.md: one way a
/// message is written): under its thread, and on its agent's screen, whose
/// box stands for the terminal's own prompt (terminal.md, *The message box
/// and the keys*). What you send goes through the chat's one send path, as
/// its draft, its images, its queue and what it stages are the chat's in
/// each place.
///
/// It is handed its [chat]'s id, and builds as what it draws of it changed
/// ([_BoxDraws]; A524): its context's donut and the line of Pause all read
/// their own.
class ChatComposer extends HookConsumerWidget {
  const ChatComposer({
    super.key,
    required this.known,
    required this.chat,
    this.draft,
    this.typeIn,
    this.onSent,
    this.floats = false,
  });

  /// What the chat is known by, which a new chat's chat keeps, and with it
  /// what its composer holds.
  final Object? known;

  final ChatId chat;

  /// The new chat it is, until its agent starts.
  final NewChat? draft;

  /// An ask to put you in its field ([Composer.typeIn]).
  final KeysAsk? typeIn;

  /// What its place does as a message goes from it, once it's on its way,
  /// as the agent's screen's box slides back down.
  final VoidCallback? onSent;

  /// Whether it floats over what's under it ([MessageBox.floats]).
  final bool floats;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final draft = this.draft;
    final row = useDrawn(ref, drawnOf(chat, _boxDrawsOf));
    // What you send shows in the thread at once, on its way (chat.md,
    // *Your message shows as you send it*); a new chat's first message
    // starts its agent, and shows once the server has it. Its images go
    // with it, and the chips you picked in it (A175).
    // A goal or a loop the ◎ set shows on its way as the message its agent
    // writes back, under its line, its command's lead left out (A368).
    Future<void> send(
      String text,
      List<YourImage> images,
      List<MessageChip> chips, {
      GoalLine? goal,
      int lead = 0,
    }) => draft == null
        ? ref
              .read(threadProvider(chat).notifier)
              .send(text, images: images, chips: chips, goal: goal, lead: lead)
        : ref
              .read(newChatProvider.notifier)
              .send(draft.key, text, images: images, chips: chips);
    // Its `$`, `/` and `#` list for its agent, a new chat's as its Agent
    // row stands (shortcuts.md, *Whose lists*), and /model and /effort open
    // its agent's card; a new chat's stands open already in its chat area,
    // so they empty its box and do nothing more (A262).
    final cards = ref.read(agentCardAsksProvider.notifier);
    // Its agent, the one its next message goes to, as its lists are, or the
    // one its new chat starts, as its Agent row stands, none until the
    // registry is read where you chose none. Its ◎ offers what that agent
    // has, and what it sends goes as that agent keeps it.
    final kind = draft == null
        ? row?.kind
        : agentOn(draft.kind, ref.watch(agentsProvider).value);
    // On the account it runs on, or will start on, as whether its agent sets a
    // goal may go by that account (S534).
    final starts = kind == null || (draft == null && !(row?.moves ?? false))
        ? null
        : ref.watch(
            machineProvider.select(
              (machine) => machine.value?.newChatsOn(kind)?.name,
            ),
          );
    final can = kind == null
        ? const <AgentCan>{}
        : ref.watch(agentProvider(kind)).canOn(row?.account ?? starts);
    // Its goal and its loop, as each stands, on its box's head (goals.md,
    // *It stands on the box's head*): a new chat has neither.
    final (goal, loop) = draft == null
        ? ref.watch(
            chatModelProvider(
              chat,
            ).select((model) => (model?.goal, model?.loop)),
          )
        : (null, null);
    final strips = goal == null && loop == null
        ? null
        : GoalStrips(chat: chat, goal: goal, loop: loop);
    final paused = draft == null && (row?.paused ?? false)
        ? PausedWithAll(chat: chat)
        : null;
    final lists = switch (draft) {
      null => listsForChat(
        ref,
        chat,
        commands: true,
        openCard: () => cards.ask(chat),
      ),
      NewChat(:final folder) => BoxLists(
        agent: switch (kind) {
          final kind? => NewChatListsFor(
            kind,
            folder,
            role: draft.role,
            project: draft.project?.id,
          ),
          null => null,
        },
        commands: true,
        files: switch (draft.project?.id) {
          final project? => (project: project, chat: null, folder: folder),
          null => null,
        },
        openCard: () {},
      ),
    };
    return Composer(
      draft: known,
      hint: draft == null
          ? 'Message ${row?.name ?? ''}…'
          : 'What should this chat work on?',
      autofocus: draft != null,
      typeIn: typeIn,
      floats: floats,
      lists: lists,
      // What its ◎ set goes as its agent's own `/goal` or `/loop`, and the
      // box sends a message again (goals.md, *The box's ◎ sets one*): a
      // new chat's as its first message, which starts its agent, as the
      // agent it starts on keeps it ([aimOf]).
      onSend: (text, images, chips) {
        final aim = aimOf(ref.read(boxAimsProvider)[known], can);
        ref.read(boxAimsProvider.notifier).clear(known);
        final aimed = aimedWords(aim, text, chips);
        final sending = send(
          aimed.text,
          images,
          aimed.chips,
          goal: aimed.goal,
          lead: aimed.lead,
        );
        onSent?.call();
        return sending;
      },
      // A new chat's row reads when you last wrote in its box (A206).
      onEdited: draft == null
          ? null
          : () => ref.read(newChatProvider.notifier).edited(draft.key),
      interrupt: draft == null && (row?.stops ?? false)
          ? () async => ref.read(chatActionsProvider).stopTurn(chat)
          : null,
      queued: () => ref
          .read(threadProvider(chat))
          .items
          .any((item) => item is YourMessage && item.queued && !item.held),
      // Up takes back what you queued in it (shell.md, *Up takes the queue
      // back*), with its images; what waits from the chat's threads waits on.
      pullsFrom: draft == null ? (chat: chat, thread: null) : null,
      // What you wrote stages on the chat's list, and comes back from it
      // (chat.md, *Stage a message, send another, bring it back*): a new
      // chat's, kept on this device alone until its agent starts, stages
      // nothing.
      stage: draft == null
          ? () => ref.read(stagedProvider.notifier).stage(chat)
          : null,
      bringBack: draft == null
          ? () => ref.read(stagedProvider.notifier).bringBack(chat)
          : null,
      // Its agent's context, once the server knows it (SPEC §22).
      beside: draft == null && (row?.context ?? false)
          ? _Donut(chat: chat)
          : null,
      // Its goal's and its loop's strips stand on its head (design page 96,
      // rules 3 and 8); paused by Pause all, it says so under them, and
      // brings this chat back alone (the shell page, paused).
      over: switch ((strips, paused)) {
        (null, null) => null,
        (final strips?, null) => strips,
        (null, final paused?) => paused,
        (final strips?, final paused?) => Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          spacing: 6,
          children: [strips, paused],
        ),
      },
      // Its ◎, which sets a goal or a loop, and its chip, beside the clip
      // (design page 96, rules 1 and 2): a new chat's too, for the agent
      // its first message starts.
      tools: kind == null ? null : GoalTools(box: known, can: can),
    );
  }
}

/// [chat]'s context beside its composer's Send, as it fills ([ContextDonut]),
/// which builds alone (A524), and only as what it draws changes
/// ([DrawnContext]).
class _Donut extends HookConsumerWidget {
  const _Donut({required this.chat});

  final ChatId chat;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final pixels = Donut.pixelsIn(context);
    return switch (useDrawn(
      ref,
      drawnOf(
        chat,
        (chat) => switch (chat.context) {
          final agentContext? => DrawnContext(agentContext, pixels: pixels),
          null => null,
        },
      ),
    )) {
      DrawnContext(:final agentContext) => ContextDonut(
        chat: chat,
        agentContext: agentContext,
      ),
      null => const SizedBox.shrink(),
    };
  }
}

/// The parts [ComposerUnder] lays out: what the composer writes to, above
/// it, the chat's thread or its agent's terminal; the composer, with what
/// stands with it at the foot; what stands over the composer, taking its
/// room from what's above, as where its agent answered you does; and
/// what's staged on its top edge.
enum ComposerPart { above, composer, over, staged }

/// The composer on its place's foot, as tall as it needs up to all the
/// room, what stands over it on its top, what's above in what they leave,
/// and what's staged standing on the composer's top edge, over the foot of
/// what's above.
class ComposerUnder extends MultiChildLayoutDelegate {
  @override
  void performLayout(Size size) {
    final composer = layoutChild(
      ComposerPart.composer,
      BoxConstraints(
        minWidth: size.width,
        maxWidth: size.width,
        maxHeight: size.height,
      ),
    );
    final room = math.max(0.0, size.height - composer.height);
    final over = hasChild(ComposerPart.over)
        ? layoutChild(
            ComposerPart.over,
            BoxConstraints(
              minWidth: size.width,
              maxWidth: size.width,
              maxHeight: room,
            ),
          )
        : Size.zero;
    final above = math.max(0.0, room - over.height);
    layoutChild(
      ComposerPart.above,
      BoxConstraints.tight(Size(size.width, above)),
    );
    if (hasChild(ComposerPart.over)) {
      positionChild(ComposerPart.over, Offset(0, above));
    }
    positionChild(ComposerPart.composer, Offset(0, room));
    if (hasChild(ComposerPart.staged)) {
      final staged = layoutChild(
        ComposerPart.staged,
        BoxConstraints(
          minWidth: size.width,
          maxWidth: size.width,
          maxHeight: room,
        ),
      );
      positionChild(
        ComposerPart.staged,
        Offset(0, room - staged.height + StagedTab.under),
      );
    }
  }

  @override
  bool shouldRelayout(ComposerUnder oldDelegate) => false;
}

/// The room [StagedOver] stands what's staged in [chat] in, above the box:
/// the tab's height while something is staged, opening as the tab rises
/// with the first and folding as it sinks with the last, from where it
/// stands, on the tab's time and curve (motion.md). What holds the box
/// keeps it that much more room as it moves, as the phone's screen does
/// over a keyboard, so that what stands above it glides. None while the tab
/// doesn't stand there ([stands]).
double useStagedRoom(
  BuildContext context,
  WidgetRef ref,
  ChatId chat, {
  bool stands = true,
}) {
  final staged = ref.watch(
    stagedProvider.select((all) => all[chat]?.isNotEmpty ?? false),
  );
  final end = staged && stands ? StagedTab.heightOf(context) : 0.0;
  final duration = Motion.of(context).medium;
  final moving = useAnimationController(duration: duration);
  moving.duration = duration;
  final room = useMemoized(() => Tween(begin: end, end: end));
  double now() => room.transform(Motion.curve.transform(moving.value));
  useEffect(() {
    if (room.end != end) {
      room
        ..begin = now()
        ..end = end;
      moving.forward(from: 0);
    }
    return null;
  }, [end]);
  useListenable(moving);
  return now();
}

/// The chat's box, [child], with what's staged in [chat] waiting in its tab
/// on the box's top edge ([StagedTab]; chat.md, *Stage a message, send
/// another, bring it back*), where [ComposerUnder] can't stand it over
/// what's above, as over the agent's terminal: in [room] of its own above
/// the box ([useStagedRoom]). Given too little for both, the room gives
/// way, and the box keeps its least ([Composer.least]).
class StagedOver extends StatelessWidget {
  const StagedOver({
    super.key,
    required this.chat,
    required this.room,
    required this.child,
  });

  final ChatId chat;
  final double room;
  final Widget child;

  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, given) {
      final roomy = math.max(
        0.0,
        math.min(room, given.maxHeight - Composer.least(context)),
      );
      return Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        // The box at the foot, and the room above it; the tab draws over
        // the box's top edge.
        verticalDirection: VerticalDirection.up,
        children: [
          Flexible(child: child),
          ClipRect(
            clipper: const _ReachingUnder(),
            child: SizedBox(
              height: roomy,
              child: OverflowBox(
                alignment: Alignment.bottomCenter,
                minHeight: 0,
                maxHeight: double.infinity,
                child: Transform.translate(
                  offset: const Offset(0, StagedTab.under),
                  child: StagedTab(chat: chat),
                ),
              ),
            ),
          ),
        ],
      );
    },
  );
}

/// The tab's room, and how far the tab reaches under its foot, into the
/// box's top edge: what it draws past them, as while its room gives way,
/// goes out of sight.
class _ReachingUnder extends CustomClipper<Rect> {
  const _ReachingUnder();

  @override
  Rect getClip(Size size) =>
      Rect.fromLTRB(0, 0, size.width, size.height + StagedTab.under);

  @override
  Rect getApproximateClipRect(Size size) => getClip(size);

  @override
  bool shouldReclip(_ReachingUnder oldClipper) => false;
}
