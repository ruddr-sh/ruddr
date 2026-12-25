import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_hooks/flutter_hooks.dart';
import 'package:flutter_riverpod/misc.dart' show ProviderListenable;
import 'package:hooks_riverpod/hooks_riverpod.dart';

import '../backend/acts.dart' show Acts;
import '../backend/backend.dart';
import '../model/chat.dart';
import '../model/decision.dart';
import '../model/page.dart';
import '../theme/form_factor.dart';
import '../theme/motion.dart';
import '../theme/palette.dart';
import '../theme/text_size.dart';
import '../theme/tokens.dart';
import '../widgets/buttons.dart';
import '../widgets/control.dart';
import '../widgets/cross_fade.dart';
import '../widgets/fold.dart';
import '../widgets/glide_size.dart';
import '../widgets/glyph.dart';
import '../widgets/pointer_gate.dart';
import '../widgets/popover.dart';
import '../widgets/view_swap.dart';
import '../widgets/whole_pixels.dart';
import 'composer.dart';
import 'decision_thread.dart' show awayFromNotes;
import 'decisions_state.dart';
import 'out_of_reach.dart' show serverReachProvider;
import 'pages_state.dart';
import 'sent_once.dart' show goingFrom;
import 'time.dart';

/// Where an answer passes on from where it stood as you gave it, with what
/// it answered: in the frame you give it, [leaves] false, it passes on only
/// to one left to pass to, and says whether it did (A425); once the server
/// takes it, where it didn't, it passes on, or leaves where none is left.
typedef PassOn = bool Function(String answer, {required bool leaves});

/// A decision's one foot, wherever it is answered: the side panel, beside a
/// page, the whole window, a page's sheet and the phone's own screens
/// (design page 108, A418, A424; decisions.md, *A decision has one foot, the
/// same everywhere*). Its box is the one message box ([MessageBox], A70):
/// the clip, the pin, your words, and ↑, which sends them as a note, in ink,
/// as what you do on your own time (L344), and is off with none. Under it,
/// in gold, as what waits on you, stands what answers: a check's Done or
/// Approve, Answer with what you picked, or, of several with nothing
/// picked, Answer none; each takes your words with it, so with an option
/// picked the ↑ gives way.
///
/// What its frame changes is one rule. On the desktop, what answers is as
/// wide as its words, at the end of the line that says who waits for the
/// decision, and the pin says what a note goes on. On the phone it is as
/// wide as the box, whose head says who waits, and a note goes on the
/// question; a desktop window made as narrow is the phone's frame too.
///
/// On the desktop, Enter or Ctrl+Enter gives the note, or the answer once
/// you picked one, never an answer of none nor a check's, which take a
/// click, and Shift+Enter starts a new line; on the phone, Enter starts one
/// (chat.md, *Enter sends on the desktop, Shift+Enter writes*). While your
/// answer locks its options, and settled, built or withdrawn, it is the box
/// alone, for a note, which reopens a closed one (A383). Your answer on its
/// way reads as taken, and takes no other press until the server takes it
/// or refuses it (L197); why the last you gave didn't go stands under the
/// box. What it holds is the decision's, kept while the window runs
/// ([decisionFieldProvider]).
class DecisionFoot extends HookConsumerWidget {
  const DecisionFoot({
    super.key,
    required this.decision,
    required this.view,
    required this.whenGiven,
    this.answer,
    this.chat,
    this.shown,
    this.expanded = false,
  });

  final Decision decision;
  final DecisionView view;

  /// What of its options answers under the box ([listAnswerOf], or an
  /// option's own on the phone's screen of it): none for a check, whose
  /// Done or Approve the foot has itself. None shows while your answer locks
  /// its options, nor settled, built or withdrawn.
  final FootAnswer? answer;

  /// Asked as an answer goes, for where it passes on: where it stands as
  /// it goes is where it passes on from ([PassOn]).
  final PassOn Function() whenGiven;

  /// The name of the chat that lists its agent's, which waits for it, as the
  /// line under the box says on the desktop; null where its head says it.
  final String? chat;

  /// What the capture bar shows, whose captures a note can pin to: none
  /// without captures.
  final CaptureShown? shown;

  /// Whether the decision has the whole window, where the foot keeps a
  /// reading width, against its sides.
  final bool expanded;

  /// How wide the foot is at most, expanded (`.dx .dbar .dfield`).
  static const _widest = 760.0;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final palette = Palette.of(context);
    final id = decision.id;
    final phone = FormFactor.of(context) == FormFactor.phone;
    final onPhone = ref.watch(onPhoneProvider);
    final notifier = ref.read(decisionFieldProvider(id).notifier);
    final (:pin, :repicked, :worded) = ref.watch(
      decisionFieldProvider(id).select(
        (field) => (
          pin: field.pin,
          repicked: field.repicked,
          worded: field.words.trim().isNotEmpty,
        ),
      ),
    );
    final focus = useFocusNode();
    useKeysWhenAsked(context, ref, id, focus);
    final agent = ref.watch(agentNameProvider(decision.chat));
    final going = ref.watch(
      answersGoingProvider.select((going) => going.containsKey(id)),
    );
    // Your answer locks the options until its agent replies: the foot is
    // the box then, for a note (design page 2's round 2); and a closed
    // one's is, a note reopening it (A383). While it's on its way, though
    // the decision reads answered from the frame you give it (A425), what
    // answered stands as it gave it, taking no press, until the server
    // takes it or refuses it (L197).
    final closed = !decision.open;
    final answer = (decision.locked && !going) || closed
        ? null
        : this.answer ?? _checkAnswerOf(decision, going: going);
    // Its words go with the answer you picked, and as a note until then;
    // while your answer is on its way, they go as a note after it, the
    // answer standing as it gave it (A426).
    final picked = !going && (answer?.picked ?? false);

    // ↑: your words, as a note on what the pin says: what an answer that
    // didn't go left picked stays out of it, and on the phone, which has no
    // pin, it goes on the question. The phone's keyboard goes as it does, as
    // the composer's Send puts it away (phone.md, *Send puts the keyboard
    // away*; L129, L174).
    void send() {
      final field = ref.read(decisionFieldProvider(id));
      if (field.words.trim().isEmpty) return;
      if (field.picked.isNotEmpty) notifier.pickJust(const []);
      if (phone && field.pin != 'q') notifier.pinTo('q');
      if (onPhone) focus.unfocus();
      unawaited(notifier.give(decision, view));
    }

    // What answers: the foot passes on as [whenGiven] says, in the frame
    // you give it, as it stands answered then, or with none to pass to,
    // once the server takes it (A425), so that a refusal is said where you
    // are; one while another answer is on its way sends nothing. The
    // phone's box lets the keys go as it passes on, closing the keyboard
    // (L174), and stays up where it waits for the server, so that one it
    // refuses finds it as it was.
    Future<void> give(List<String> options) async {
      if (ref.read(answersGoingProvider).containsKey(id)) return;
      final given = whenGiven();
      // The field picks just what it answers, whatever an answer that
      // didn't go, or one that waits for Send notes, left picked.
      if (options.isNotEmpty) notifier.pickJust(options);
      var passed = false;
      final answer = await notifier.give(
        decision,
        view,
        done: options.isEmpty,
        passes: (answer) {
          if (!context.mounted) return;
          passed = given(answer, leaves: false);
          if (passed && onPhone) focus.unfocus();
        },
      );
      if (answer == null || passed) return;
      if (onPhone && context.mounted) focus.unfocus();
      given(answer, leaves: true);
    }

    final onAnswer = switch (answer?.options) {
      final options? when !going => () => unawaited(give(options)),
      _ => null,
    };

    // The decision's message box (A70), its words kept in its field. Given
    // less room than its lines and what's under it take, as over the
    // keyboard on a phone turned sideways, it takes what they leave (L122).
    Widget boxIn(double width) => BoxInRoom(
      child: MessageBox(
        draft: decisionDraft(id),
        words: DecisionBoxWords(id),
        look: phone ? BoxLook.phone : BoxLook.decision,
        focus: focus,
        send: picked ? BoxSend.none : BoxSend.always,
        hint: switch (decision.kind) {
          _ when closed => 'Write to reopen it',
          _ when decision.locked || going => 'Add a note for $agent',
          _ when picked => 'Add a note to your answer',
          // The phone's box has no room for more.
          _ when phone => 'Write a note',
          DecisionKind.one || DecisionKind.several
              when repliedTo(decision, view) == 'answer' =>
            'Answer $agent, or pick again',
          // Your answer that waits for Send notes, its picks standing until
          // you pick again (L218), which the line under the box says waits;
          // a check's Done that waits takes only a note.
          DecisionKind.one || DecisionKind.several
              when decision.answerWaits && !repicked =>
            'Add a note to your answer, or pick again',
          DecisionKind.one => 'Write a note, or pick an option to answer',
          DecisionKind.several => 'Write a note, or pick options to answer',
          DecisionKind.check => 'Write a note',
        },
        onEnter: picked
            ? onAnswer
            : worded
            ? send
            : null,
        lead: phone
            ? null
            : Padding(
                padding: const EdgeInsets.only(right: 4, bottom: 1),
                child: _Pin(
                  decision: decision,
                  view: view,
                  shown: shown,
                  pin: pin,
                  off: picked,
                  widest: width * .25,
                ),
              ),
      ),
    );

    // Your answer on its way, as its pill says it, or your note, past the
    // same wait or while the server can't be reached (L607).
    final notes = goingFrom(ref, decisionDraft(id));
    final noteLateAt = notes.firstOrNull?.at.add(Acts.wait);
    final now = useTime(
      ref.watch(clockProvider),
      (now) =>
          noteLateAt != null && noteLateAt.isAfter(now) ? noteLateAt : null,
    );
    final lost = ref.watch(serverReachProvider.select((reach) => reach.lost));
    final late =
        ref.watch(answerLateProvider(id)) ||
        (noteLateAt != null && (lost || !noteLateAt.isAfter(now)));

    // On the desktop, who waits, at the start of the line that holds what
    // answers.
    final said = switch (chat) {
      // Closed, its band says why, and nothing waits for it.
      final chat? when !phone && !closed => _whoWaits(
        ref,
        chat,
        agent,
        late: late,
      ),
      _ => null,
    };
    return Container(
      // Its line spans the decision's width, while the foot keeps a reading
      // width, expanded.
      width: double.infinity,
      padding: expanded
          ? const EdgeInsets.fromLTRB(28, 10, 28, 12)
          : const EdgeInsets.fromLTRB(12, 10, 12, 12),
      decoration: BoxDecoration(
        color: palette.page,
        border: PixelBorder.of(context, top: BorderSide(color: palette.line)),
      ),
      child: Align(
        alignment: AlignmentDirectional.topStart,
        heightFactor: 1,
        child: ConstrainedBox(
          constraints: BoxConstraints(
            maxWidth: expanded ? _widest : double.infinity,
          ),
          // Where its place bounds it, as a page's sheet does, the box takes
          // what what's under it leaves of that room; elsewhere, as on the
          // decision's own screen, it grows to its own most lines.
          child: LayoutBuilder(
            builder: (context, room) {
              final box = boxIn(room.maxWidth);
              final atEnd = phone || (answer == null && said == null)
                  ? null
                  : _AnswersAtEnd(
                      width: room.maxWidth,
                      said: said,
                      answer: answer,
                      onPressed: onAnswer,
                    );
              return Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  if (room.hasBoundedHeight) Flexible(child: box) else box,
                  if (phone)
                    _AnswersWide(answer: answer, onPressed: onAnswer)
                  else
                    // As it folds away, what answers takes no tap.
                    TapsWhileShown(
                      shown: atEnd != null,
                      child: Fold(child: atEnd),
                    ),
                ],
              );
            },
          ),
        ),
      ),
    );
  }

  /// Who waits for it, as the line under the box says it ([whoWaitsFor]).
  String _whoWaits(
    WidgetRef ref,
    String chat,
    String agent, {
    required bool late,
  }) {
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
    return whoWaitsFor(
      decision,
      chat,
      agent: agent,
      queued: newestQueued(decision, page, view)
          ? queuedFor(agentChat, agent)
          : null,
      late: late,
    );
  }
}

/// What answers under a decision's box ([DecisionFoot.answer]): the button
/// [label], which answers with [options], none of them for a check or for an
/// answer of none, or can't yet while they're null, as of several on an
/// option's own screen with none ticked. Your words go with it; with an
/// option [picked], they go with it alone, and the box's ↑ gives way to it.
/// [beside] stands at its start, as an option's tick of several on the
/// phone's screen of it. [key] tells one from the next, as they cross-fade.
@immutable
class FootAnswer {
  const FootAnswer({
    required this.key,
    required this.options,
    required this.label,
    this.picked = true,
    this.beside,
  });

  /// Answer with [options], which its label names wherever it stands, as
  /// `Answer B` or `Answer A, C` (decisions.md, *A decision has one foot,
  /// the same everywhere*): `Answer` alone while there's none to name. [key]
  /// is its label unless given.
  factory FootAnswer.of(List<String>? options, {Object? key, Widget? beside}) {
    final label = ['Answer', ?options?.join(', ')].join(' ');
    return FootAnswer(
      key: key ?? label,
      options: options,
      label: label,
      beside: beside,
    );
  }

  final Object key;
  final List<String>? options;
  final String label;
  final bool picked;
  final Widget? beside;
}

/// A check's one answer, Done or Approve, once it can be given: none while
/// it waits with its page's notes, given already (S136), but while it's on
/// its way there, [going], when it stands as it gave it, taking no press,
/// as every foot's answer does (L197; A426); nor for a decision with
/// options.
FootAnswer? _checkAnswerOf(Decision decision, {required bool going}) =>
    decision.kind != DecisionKind.check || (decision.answerWaits && !going)
    ? null
    : FootAnswer(
        key: 'check',
        options: const [],
        label: decision.checkAnswer.word,
        picked: false,
      );

/// What answers under [decision]'s box where its options stand as a list,
/// picked there, as in the side panel, beside a page and in its sheet
/// (design page 108): Answer with what you [picked], in the decision's
/// order, as `Answer B` or `Answer A, C`, or with what your answer on its
/// way, [going], gave; of several with nothing picked, Answer none. None
/// of one with nothing picked, nor under your answer that waits for Send
/// notes, whose picks show until you pick again ([repicked], L218), unless
/// another of none is on its way in its place (L197).
FootAnswer? listAnswerOf(
  Decision decision,
  DecisionView view, {
  required List<String> picked,
  required bool repicked,
  DecisionGiving? going,
}) {
  if (decision.kind == DecisionKind.check) return null;
  final given = switch (going) {
    DecisionGiving(note: false, :final options) => options,
    _ => null,
  };
  final options =
      given ??
      [
        for (final option in view.options)
          if (picked.contains(option.id)) option.id,
      ];
  if (options.isNotEmpty) return FootAnswer.of(options);
  return decision.kind == DecisionKind.several &&
          (given != null || repicked || !decision.answerWaits)
      ? const FootAnswer(
          key: 'none',
          options: [],
          label: 'Answer none',
          picked: false,
        )
      : null;
}

/// The room between a decision's box and what stands under it.
const _underBox = 8.0;

/// What answers, on the phone: [answer], as wide as the box, with what
/// stands beside it sharing the row, or nothing. Another cross-fades in its
/// place, the foot's height gliding to it (motion.md).
class _AnswersWide extends StatelessWidget {
  const _AnswersWide({required this.answer, required this.onPressed});

  final FootAnswer? answer;
  final VoidCallback? onPressed;

  @override
  Widget build(BuildContext context) => SwapInPlace(
    child: switch (answer) {
      FootAnswer(:final key, :final label, :final beside) => Padding(
        key: ValueKey(key),
        padding: const EdgeInsets.only(top: _underBox),
        child: Row(
          spacing: 8,
          children: [
            if (beside != null) Expanded(child: beside),
            Expanded(
              child: Button(
                label: label,
                firstClickOnly: true,
                look: ButtonLook.primary,
                wide: true,
                onPressed: onPressed,
              ),
            ),
          ],
        ),
      ),
      null => const SizedBox(key: ValueKey(null), width: double.infinity),
    },
  );
}

/// The line under the box on the desktop: who waits for the decision, [said],
/// and at its end, as wide as its words, what answers, [answer]. Each
/// cross-fades as it changes, the button's width gliding to its next words
/// (motion.md), and the line keeps a button's height without one, so that a
/// pick moves nothing over it.
class _AnswersAtEnd extends StatelessWidget {
  const _AnswersAtEnd({
    required this.width,
    required this.said,
    required this.answer,
    required this.onPressed,
  });

  /// How wide the line is.
  final double width;

  final String? said;
  final FootAnswer? answer;
  final VoidCallback? onPressed;

  @override
  Widget build(BuildContext context) {
    final said = this.said;
    return Padding(
      padding: const EdgeInsets.only(top: _underBox),
      child: ConstrainedBox(
        constraints: const BoxConstraints(minHeight: Button.height),
        child: Row(
          spacing: 12,
          children: [
            Expanded(
              child: CrossFade(
                alignment: Alignment.centerLeft,
                child: said == null
                    ? const SizedBox.shrink(key: ValueKey(null))
                    : UnderBox(said, key: ValueKey(said)),
              ),
            ),
            // Many options leave who waits a third of the line.
            ConstrainedBox(
              constraints: BoxConstraints(maxWidth: width * 2 / 3),
              child: SwapInPlace(
                axis: Axis.horizontal,
                child: switch (answer) {
                  final answer? => Button(
                    key: ValueKey(answer.key),
                    label: answer.label,
                    firstClickOnly: true,
                    look: ButtonLook.primary,
                    cuts: true,
                    onPressed: onPressed,
                  ),
                  // As tall as the button, which stays in its line as it
                  // goes.
                  null => const SizedBox(
                    key: ValueKey(null),
                    height: Button.height,
                  ),
                },
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// What a decision's foot says under its box, [words]: who waits for it.
class UnderBox extends StatelessWidget {
  const UnderBox(this.words, {super.key});

  final String words;

  @override
  Widget build(BuildContext context) => Text(
    words,
    style: TextStyle(
      fontSize: FontSizes.xs,
      height: 1.35,
      color: Palette.of(context).ink3,
    ),
  );
}

/// Who waits for [decision], as its field's foot says it (the decisions
/// page's `.why`): the chat that lists its agent's, [chat], or, while it
/// goes on meanwhile, with what; while it waits on its agent, called
/// [agent], that it has your answer or your note (design page 2's round
/// 2), or that your answer waits for Send notes while it waits with its
/// page's notes (S136). While yours is on its way, [late], as its pill says
/// it, nobody has it yet, and it says so (L607). While the newest of yours
/// is Queued for its agent, [queued] says so instead, as its thread does
/// (L96; [queuedFor]).
String whoWaitsFor(
  Decision decision,
  String chat, {
  String agent = '',
  String? queued,
  bool late = false,
}) => switch (decision) {
  _ when late => 'On its way',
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

/// What a note goes on, as the field's chip and the thread name it: the
/// question, an option by its letter or number, or a capture by its name.
String pinLabel(String pin) => switch (pin) {
  'q' => 'question',
  _ when pin.endsWith('.png') => pin.substring(0, pin.length - 4),
  _ => pin,
};

/// The pin, which says what the next note goes on (design page 108): an
/// icon while that's the question, as its tip says, and with its name once
/// it's an option, as `B`, or a picture. A click opens the menu of what a
/// note can go on: the question, each option, and the picture the bar
/// shows of each. With an option picked, your words go with your answer
/// instead: it stands in its place as the icon, [off], and names what it
/// named again as you unpick.
class _Pin extends ConsumerWidget {
  const _Pin({
    required this.decision,
    required this.view,
    required this.shown,
    required this.pin,
    required this.off,
    required this.widest,
  });

  final Decision decision;
  final DecisionView view;
  final CaptureShown? shown;
  final String pin;
  final bool off;

  /// How wide what it names is at the most, past which it ends in …, its tip
  /// naming it whole: a picture's name leaves your words their room.
  final double widest;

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
      anchor: (context, toggle) => _PinFace(
        name: off || pin == 'q' ? null : pinLabel(pin),
        tip: off
            ? 'Your words go with your answer'
            : pin == 'q'
            ? 'Pinned to the question'
            : 'Pinned to ${pinLabel(pin)}',
        widest: widest,
        onTap: off ? null : toggle,
      ),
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

/// The pin's face: the icon alone, as the clip beside it, or, naming what a
/// note goes on, [name], on the page's ground, outlined, in the mono type,
/// which opens after the icon as its ground comes in (motion.md, a small
/// change of state).
class _PinFace extends StatelessWidget {
  const _PinFace({
    required this.name,
    required this.tip,
    required this.widest,
    required this.onTap,
  });

  final String? name;
  final String tip;
  final double widest;
  final VoidCallback? onTap;

  static final _side = IconButtonGhost.sideOf(small: true);

  @override
  Widget build(BuildContext context) {
    final palette = Palette.of(context);
    final name = this.name;
    return Control(
      onTap: onTap,
      says: ControlSays.label,
      label: tip,
      tip: tip,
      tipOnPhone: true,
      words: ControlWords.apart,
      on: name != null,
      builder: (context, look, _) => AnimatedOpacity(
        // As an icon with nothing to do.
        opacity: onTap == null ? .45 : 1,
        duration: Motion.of(context).short,
        curve: Motion.curve,
        child: Container(
          height: _side,
          decoration: BoxDecoration(
            color: Color.lerp(
              palette.hoverRaised.withValues(
                alpha: palette.hoverRaised.a * look.hover,
              ),
              Color.lerp(palette.page, palette.hoverRaised, look.hover),
              look.on,
            ),
            borderRadius: BorderRadius.circular(Radii.control(_side)),
            border: PixelBorder.allOf(
              context,
              color: palette.line2.withValues(alpha: palette.line2.a * look.on),
            ),
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              // Within the outline, which takes its room at rest too, so that
              // the icon stands still as it comes in.
              SizedBox(
                width: _side - 2,
                child: Center(
                  child: Glyph(Glyphs.pin, size: 14, color: palette.ink2),
                ),
              ),
              GlideSize(
                child: name == null
                    ? const SizedBox()
                    : Padding(
                        padding: const EdgeInsets.only(right: 6),
                        child: ConstrainedBox(
                          constraints: BoxConstraints(maxWidth: widest),
                          child: Text(
                            name,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              fontFamily: Fonts.mono,
                              fontSize: 11.5,
                              fontWeight: FontWeight.w600,
                              height: 1,
                              color: palette.ink,
                            ),
                          ),
                        ),
                      ),
              ),
            ],
          ),
        ),
      ),
    );
  }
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
    final tall = TextSize.box(context, 20);
    return Container(
      height: tall,
      padding: const EdgeInsets.symmetric(horizontal: 6),
      decoration: BoxDecoration(
        color: palette.page,
        borderRadius: BorderRadius.circular(Radii.control(tall)),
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
