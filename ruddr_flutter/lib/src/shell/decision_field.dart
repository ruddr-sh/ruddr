import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_hooks/flutter_hooks.dart';
import 'package:flutter_riverpod/misc.dart' show ProviderListenable;
import 'package:hooks_riverpod/hooks_riverpod.dart';

import '../backend/backend.dart';
import '../model/chat.dart';
import '../model/decision.dart';
import '../model/page.dart';
import '../theme/form_factor.dart';
import '../theme/motion.dart';
import '../theme/palette.dart';
import '../theme/tokens.dart';
import '../widgets/buttons.dart';
import '../widgets/fold.dart';
import '../widgets/glide_size.dart';
import '../widgets/glyph.dart';
import '../widgets/popover.dart';
import '../widgets/touch_target.dart';
import '../widgets/whole_pixels.dart';
import 'composer.dart';
import 'decision_thread.dart' show awayFromNotes;
import 'decisions_state.dart';
import 'pages_state.dart';

/// A decision's one field, at its foot (the decisions page's `.dbar`; From
/// the card's How it behaves 6, Several's 2): with an option picked its
/// button is Answer, and your words go with it; with words and no pick it is
/// Send, a note pinned to what its chip names; of several, with neither, it
/// is Answer none; and a check has Send and Done, which takes your words as
/// its note. An answer and Done are gold, as what waits on you, and a note's
/// Send ink, as what you do on your own time (L344). The field is the one message box ([MessageBox], A70), in a
/// decision's look: on the desktop, Enter or Ctrl+Enter gives what it holds
/// and Shift+Enter starts a new line, as the composer sends; on the phone,
/// Enter starts a new line (chat.md, *Enter sends on the desktop,
/// Shift+Enter writes*). Settled, built or withdrawn, it takes a note
/// alone, with Send, which reopens the decision (A383).
/// Under it, who waits for the decision, or why the last you gave didn't go
/// (decisions-app.md, A37's answers), nothing while it's closed, as its band
/// says why. What it holds is the decision's, kept
/// while the window runs ([decisionFieldProvider]).
class DecisionFoot extends HookConsumerWidget {
  const DecisionFoot({
    super.key,
    required this.decision,
    required this.view,
    required this.chat,
    required this.shown,
    this.expanded = false,
  });

  final Decision decision;
  final DecisionView view;

  /// The name of the chat that lists its agent's.
  final String chat;

  /// What the capture bar shows, whose captures a note can pin to: none
  /// without captures.
  final CaptureShown? shown;

  /// Whether the decision has the whole window, where the field keeps a
  /// reading width and nothing says who waits (the expanded state).
  final bool expanded;

  /// How wide the field is at most, expanded (`.dx .dbar .dfield`).
  static const _widest = 760.0;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final palette = Palette.of(context);
    final id = decision.id;
    final field = ref.watch(decisionFieldProvider(id));
    final notifier = ref.read(decisionFieldProvider(id).notifier);
    final focus = useFocusNode();
    useKeysWhenAsked(context, ref, id, focus);

    final check = decision.kind == DecisionKind.check;
    // Settled, built or withdrawn, it takes a note alone, which reopens it
    // (A383).
    final closed = !decision.open;
    final agent = ref.watch(agentNameProvider(decision.chat));
    // Your answer locks its options until its agent replies; notes still go
    // (design page 2's round 2).
    final locked = decision.locked;
    final giving = givingOf(field, decision, view);
    // Your answer on its way reads as taken, its button as it gave it, and
    // takes no other press until the server takes it or refuses it (L197).
    final going = ref.watch(answersGoingProvider.select((going) => going[id]));
    // An answer the server takes passes the panel on to the next one on
    // you where you opened it, while it still shows this one (design page
    // 2's round 2, p2; navigation.md, *Your answer passes on where you
    // opened it*). On the phone the field lets the keys go first, and the
    // keyboard closes: for an answer once the server takes it, and for a
    // note alone as it goes, as the composer's Send puts the keyboard away
    // (phone.md, *Send puts the keyboard away*; L129, L174). The desktop's
    // keys go where passing on puts them.
    final panel = ref.read(sidePanelProvider.notifier);
    final onPhone = ref.watch(onPhoneProvider);
    void give({bool done = false}) {
      if (onPhone && !done && (giving?.note ?? false)) focus.unfocus();
      unawaited(
        notifier.give(decision, view, done: done).then((answer) {
          if (answer == null || !context.mounted) return;
          if (onPhone) focus.unfocus();
          panel.passOn(decision, answer);
        }),
      );
    }

    // Enter gives a note or an answer you picked, never an answer of none or
    // a check's Done, which take a click.
    final enterGives =
        giving != null && (giving.note || giving.options.isNotEmpty);
    // A check's Done waits with its page's notes once given, Delete in its
    // thread taking it back (S136).
    final given = locked || decision.answerWaits || closed;
    // Gold answers what waits on you, an answer or a check's Done; a note
    // alone goes on your own time, in ink (shell.md, *What you do on your
    // own time is ink, as Send*).
    final sends = going ?? giving;
    final buttons = check
        ? [
            _FootButton(
              label: 'Send',
              look: given ? ButtonLook.ink : ButtonLook.plain,
              onPressed: giving?.note ?? false ? give : null,
            ),
            if (!given) ...[
              const SizedBox(width: 8),
              _FootButton(
                label: decision.checkAnswer.word,
                look: ButtonLook.primary,
                onPressed: going != null ? null : () => give(done: true),
              ),
            ],
          ]
        : [
            _FootButton(
              label: switch (sends) {
                DecisionGiving(note: true) || null => 'Send',
                DecisionGiving(:final options) when options.isEmpty =>
                  'Answer none',
                DecisionGiving(:final options) =>
                  'Answer ${options.join(', ')}',
              },
              look: switch (sends) {
                DecisionGiving(note: true) || null => ButtonLook.ink,
                DecisionGiving() => ButtonLook.primary,
              },
              onPressed: going != null || giving == null ? null : give,
            ),
          ];

    // The decision's message box (A70), its words kept in its field.
    final well = MessageBox(
      draft: decisionDraft(id),
      words: DecisionBoxWords(id),
      look: BoxLook.decision,
      send: BoxSend.none,
      focus: focus,
      hint: switch (decision.kind) {
        _ when closed => 'Write to reopen it',
        // Round 2's: a note for its agent while your answer is with it, an
        // answer or a note once it replied to yours, and a note with an
        // answer you picked.
        _ when locked => 'Add a note for $agent',
        DecisionKind.one || DecisionKind.several
            when repliedTo(decision, view) == 'answer' =>
          'Answer $agent, or pick again',
        // Your answer that waits for Send notes, its picks standing until
        // you pick again (L218), which the line under the field says
        // waits; a check's Done that waits takes only a note.
        DecisionKind.one || DecisionKind.several
            when decision.answerWaits && !field.repicked =>
          'Add a note to your answer, or pick again',
        DecisionKind.one || DecisionKind.several when field.picked.isNotEmpty =>
          'Add a note to your answer, or send it as it is',
        DecisionKind.one => 'Write a note, or pick an option to answer',
        DecisionKind.several => 'Write a note, or pick options to answer',
        DecisionKind.check => 'Write a note',
      },
      onEnter: enterGives ? give : null,
      // The chip folds away as an option is picked, and the field glides
      // into its place (motion.md).
      lead: Fold(
        axis: Axis.horizontal,
        child: check || field.picked.isEmpty
            ? Padding(
                padding: const EdgeInsets.only(right: 8, bottom: 4),
                child: _PinChip(
                  decision: decision,
                  view: view,
                  shown: shown,
                  pin: field.pin,
                ),
              )
            : null,
      ),
      trailing: Padding(
        padding: const EdgeInsets.only(bottom: 2),
        child: Row(mainAxisSize: MainAxisSize.min, children: buttons),
      ),
    );
    // The newest of yours Queued as its thread says it (L96).
    final page = decision.onPage
        ? pageOfQuestion(
            ref.watch(agentPagesProvider).value ?? const <AgentPage>[],
            decision,
          )
        : null;
    // Its chat as it's drawn, so that the foot builds nothing as it's only
    // seen (A280).
    final agentChat = ref.watch(drawnChatOf(decision.chat)).chats.firstOrNull;
    final said = switch (field.refusal) {
      final reason? => 'Not sent: $reason',
      // Closed, its band says why, and nothing waits for it.
      null when expanded || closed => null,
      null => whoWaitsFor(
        decision,
        chat,
        agent: agent,
        queued: newestQueued(decision, page, view)
            ? queuedFor(agentChat, agent)
            : null,
      ),
    };
    return Container(
      // Its line spans the decision's width, while the field keeps a reading
      // width, expanded.
      width: double.infinity,
      padding: expanded
          ? const EdgeInsets.fromLTRB(28, 10, 28, 12)
          : const EdgeInsets.fromLTRB(12, 10, 12, 12),
      decoration: BoxDecoration(
        color: palette.page,
        border: PixelBorder.of(context, top: BorderSide(color: palette.line)),
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          ConstrainedBox(
            constraints: BoxConstraints(
              maxWidth: expanded ? _widest : double.infinity,
            ),
            child: well,
          ),
          // What it says under the field cross-fades as it changes, and
          // opens in, expanded, as a refusal comes.
          Fold(
            child: switch (said) {
              final said? => Padding(
                padding: const EdgeInsets.only(top: 6),
                child: AnimatedSwitcher(
                  duration: Motion.of(context).short,
                  switchInCurve: Motion.curve,
                  switchOutCurve: Motion.reverseCurve,
                  layoutBuilder: (current, previous) => Stack(
                    alignment: AlignmentDirectional.centerStart,
                    children: [...previous, ?current],
                  ),
                  child: Text(
                    said,
                    key: ValueKey(said),
                    style: TextStyle(
                      fontSize: FontSizes.xs,
                      height: 1.35,
                      color: palette.ink3,
                    ),
                  ),
                ),
              ),
              null => null,
            },
          ),
        ],
      ),
    );
  }
}

/// Who waits for [decision], as its field's foot says it (the decisions
/// page's `.why`): the chat that lists its agent's, [chat], or, while it
/// goes on meanwhile, with what; while it waits on its agent, called
/// [agent], that it has your answer or your note (design page 2's round
/// 2), or that your answer waits for Send notes while it waits with its
/// page's notes (S136). While the newest of yours is on its way, [queued]
/// says so instead, as its thread does (L96; [queuedFor]).
String whoWaitsFor(
  Decision decision,
  String chat, {
  String agent = '',
  String? queued,
}) => switch (decision) {
  _ when queued != null => queued,
  Decision(answerWaits: true) => 'Your answer waits for Send notes',
  Decision(onAgent: true, answered: _?) => '$agent has your answer',
  Decision(onAgent: true) => '$agent has your note',
  Decision(state: DecisionState.waiting) => '$chat waits for it',
  Decision(state: DecisionState.notBlocking, :final goesOnWith?)
      when decision.kind != DecisionKind.check =>
    'Not blocking · $chat goes on with $goesOnWith',
  _ => 'Not blocking',
};

/// What the foot says while the newest of your notes and answers on a
/// decision is on its way to its agent, [agent], called [name], which
/// wasn't given it yet (L96): that it waits for it to be back while it is
/// away ([awayFromNotes]), else that it is Queued for it.
String queuedFor(Chat? agent, String name) => switch (agent) {
  final agent? when awayFromNotes(agent) => 'Queued till $name is back',
  _ => 'Queued for $name',
};

/// What decision [id]'s message box holds, kept in its field with what you
/// picked and pinned ([decisionFieldProvider]): what you type goes there,
/// and what comes back to it, as words that didn't go, comes into the box.
class DecisionBoxWords implements BoxWords {
  const DecisionBoxWords(this.id);

  final DecisionId id;

  @override
  String read(WidgetRef ref) => ref.read(decisionFieldProvider(id)).words;

  @override
  void write(WidgetRef ref, String text) =>
      ref.read(decisionFieldProvider(id).notifier).write(text);

  @override
  ProviderListenable<String> get kept =>
      decisionFieldProvider(id).select((field) => field.words);
}

/// Gives [focus] the keys when decision [id]'s field is asked for them, as a
/// check's card's Note asks: as what calls it shows, or later while it does.
void useKeysWhenAsked(
  BuildContext context,
  WidgetRef ref,
  DecisionId id,
  FocusNode focus,
) {
  final notifier = ref.read(decisionFieldProvider(id).notifier);
  useEffect(() {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (context.mounted && notifier.takeKeys()) focus.requestFocus();
    });
    return null;
  }, const []);
  ref.listen(decisionFieldProvider(id), (_, _) {
    if (notifier.takeKeys()) focus.requestFocus();
  });
}

/// The field's button: its words cross-fade as what it gives changes, and
/// its width glides to theirs (motion.md, a small change of state).
class _FootButton extends StatelessWidget {
  const _FootButton({
    required this.label,
    this.look = ButtonLook.plain,
    this.onPressed,
  });

  final String label;
  final ButtonLook look;
  final VoidCallback? onPressed;

  @override
  Widget build(BuildContext context) {
    final motion = Motion.of(context);
    return GlideSize(
      alignment: Alignment.centerRight,
      child: AnimatedSwitcher(
        duration: motion.short,
        switchInCurve: Motion.curve,
        switchOutCurve: Motion.reverseCurve,
        layoutBuilder: (current, previous) => Stack(
          alignment: AlignmentDirectional.centerEnd,
          children: [...previous, ?current],
        ),
        child: Button(
          key: ValueKey(label),
          label: label,
          look: look,
          small: true,
          onPressed: onPressed,
        ),
      ),
    );
  }
}

/// What a note goes on, as the field's chip and the thread name it: the
/// question, an option by its letter or number, or a capture by its name.
String pinLabel(String pin) => switch (pin) {
  'q' => 'question',
  _ when pin.endsWith('.png') => pin.substring(0, pin.length - 4),
  _ => pin,
};

/// The chip that says what the next note pins to (the decisions page's
/// `.pinchip`), which opens the menu of what it can pin to: the question,
/// each option, and the capture the bar shows of each.
class _PinChip extends ConsumerWidget {
  const _PinChip({
    required this.decision,
    required this.view,
    required this.shown,
    required this.pin,
  });

  final Decision decision;
  final DecisionView view;
  final CaptureShown? shown;
  final String pin;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final notifier = ref.read(decisionFieldProvider(decision.id).notifier);
    final shown = this.shown;
    final captures = [
      if (shown != null)
        for (final option in view.options)
          if (view.captures.contains(shown.nameOf(option.id)))
            shown.nameOf(option.id),
    ];
    return Popover(
      over: true,
      anchor: (context, toggle) =>
          _ChipFace(label: pinLabel(pin), onTap: toggle),
      panel: (context, close) {
        void choose(String chosen) {
          notifier.pinTo(chosen);
          close();
        }

        return MenuPanel(
          children: [
            MenuItem(
              label: 'The question',
              chosen: pin == 'q',
              onTap: () => choose('q'),
            ),
            for (final option in view.options)
              MenuItem(
                label: '${option.id} · ${option.title ?? ''}',
                chosen: pin == option.id,
                onTap: () => choose(option.id),
              ),
            if (captures.isNotEmpty) ...[
              const MenuDivider(),
              for (final capture in captures)
                MenuItem(
                  label: pinLabel(capture),
                  chosen: pin == capture,
                  onTap: () => choose(capture),
                ),
            ],
          ],
        );
      },
    );
  }
}

/// The chip's face: the pin and what it names, in the mono type on the
/// page's ground, outlined, which opens the menu.
class _ChipFace extends StatelessWidget {
  const _ChipFace({required this.label, required this.onTap});

  final String label;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => TouchTarget(
    child: Semantics(
      button: true,
      label: 'Pinned to $label',
      excludeSemantics: true,
      child: MouseRegion(
        cursor: SystemMouseCursors.click,
        child: GestureDetector(
          onTap: onTap,
          child: PinChip(label: label, pinned: true),
        ),
      ),
    ),
  );
}

/// A chip that names what a note is pinned to, or what an answer picked
/// (the decisions page's `.pinchip`): the pin before it when it is a note's.
class PinChip extends StatelessWidget {
  const PinChip({super.key, required this.label, this.pinned = false});

  final String label;

  /// Whether the pin leads it, as a note's does.
  final bool pinned;

  @override
  Widget build(BuildContext context) {
    final palette = Palette.of(context);
    return Container(
      height: 20,
      padding: const EdgeInsets.symmetric(horizontal: 6),
      decoration: BoxDecoration(
        color: palette.page,
        borderRadius: BorderRadius.circular(Radii.control(20)),
        border: PixelBorder.allOf(context, color: palette.line2),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        spacing: 4,
        children: [
          if (pinned) Glyph(Glyphs.pin, size: 10, color: palette.ink3),
          Text(
            label,
            maxLines: 1,
            style: TextStyle(
              fontFamily: Fonts.mono,
              fontSize: 10.5,
              fontWeight: FontWeight.w500,
              height: 1,
              color: palette.ink2,
            ),
          ),
        ],
      ),
    );
  }
}
