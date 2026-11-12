import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_hooks/flutter_hooks.dart';
import 'package:hooks_riverpod/hooks_riverpod.dart';

import '../model/decision.dart';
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
import 'composer_text.dart';
import 'decisions_state.dart';

/// A decision's one field, at its foot (the decisions page's `.dbar`; From
/// the card's How it behaves 6, Several's 2): with an option picked its
/// button is Answer, and your words go with it; with words and no pick it is
/// Send, a note pinned to what its chip names; of several, with neither, it
/// is Answer none; and a check has Send and Done, which takes your words as
/// its note. On the desktop, Enter or Ctrl+Enter gives what the field holds
/// and Shift+Enter starts a new line, as the composer sends; on the phone,
/// Enter starts a new line (chat.md, *Enter sends on the desktop,
/// Shift+Enter writes*).
/// Under it, who waits for the decision, or why the last you gave didn't go
/// (decisions-app.md, A37's answers). What it holds is the decision's, kept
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
    final controller = useDecisionWords(ref, id);
    final focus = useFocusNode();
    useKeysWhenAsked(context, ref, id, focus);

    final check = decision.kind == DecisionKind.check;
    final agent = ref.watch(agentNameProvider(decision.chat));
    // Your answer locks its options until its agent replies; notes still go
    // (design page 2's round 2).
    final locked = decision.locked;
    final giving = givingOf(field, decision, view);
    // An answer the server takes passes the panel on to the next decision
    // waiting on you, while it still shows this one (design page 2's round
    // 2, p2).
    final panel = ref.read(sidePanelProvider.notifier);
    void give({bool done = false}) => unawaited(
      notifier.give(decision, view, done: done).then((answer) {
        if (answer != null && context.mounted) panel.passOn(decision, answer);
      }),
    );

    // Enter gives a note or an answer you picked, never an answer of none or
    // a check's Done, which take a click.
    final enterGives =
        giving != null && (giving.note || giving.options.isNotEmpty);
    final buttons = check
        ? [
            _FootButton(
              label: 'Send',
              look: locked ? ButtonLook.primary : ButtonLook.plain,
              onPressed: giving?.note ?? false ? give : null,
            ),
            if (!locked) ...[
              const SizedBox(width: 8),
              _FootButton(
                label: decision.checkAnswer.word,
                look: ButtonLook.primary,
                onPressed: () => give(done: true),
              ),
            ],
          ]
        : [
            _FootButton(
              label: switch (giving) {
                DecisionGiving(note: true) || null => 'Send',
                DecisionGiving(:final options) when options.isEmpty =>
                  'Answer none',
                DecisionGiving(:final options) =>
                  'Answer ${options.join(', ')}',
              },
              look: ButtonLook.primary,
              onPressed: giving == null ? null : give,
            ),
          ];

    final well = Container(
      constraints: const BoxConstraints(minHeight: 36),
      padding: const EdgeInsets.fromLTRB(8, 4, 4, 4),
      decoration: BoxDecoration(
        color: palette.well,
        borderRadius: BorderRadius.circular(10),
      ),
      // Each part stands on the field's last line, and on one line they
      // share its middle.
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.end,
        children: [
          // The chip folds away as an option is picked, and the field
          // glides into its place (motion.md).
          Fold(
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
          Expanded(
            child: Padding(
              padding: const EdgeInsets.only(bottom: 1),
              child: DecisionWords(
                controller: controller,
                focus: focus,
                hint: switch (decision.kind) {
                  // Round 2's: a note for its agent while your answer is
                  // with it, an answer or a note once it replied to yours,
                  // and a note with an answer you picked.
                  _ when locked => 'Add a note for $agent',
                  DecisionKind.one || DecisionKind.several
                      when repliedTo(decision, view) == 'answer' =>
                    'Answer $agent, or pick again',
                  DecisionKind.one || DecisionKind.several
                      when field.picked.isNotEmpty =>
                    'Add a note to your answer, or send it as it is',
                  DecisionKind.one =>
                    'Write a note, or pick an option to answer',
                  DecisionKind.several =>
                    'Write a note, or pick options to answer',
                  DecisionKind.check => 'Write a note',
                },
                onEnter: enterGives ? give : null,
              ),
            ),
          ),
          const SizedBox(width: 8),
          Padding(
            padding: const EdgeInsets.only(bottom: 2),
            child: Row(mainAxisSize: MainAxisSize.min, children: buttons),
          ),
        ],
      ),
    );
    final said = switch (field.refusal) {
      final reason? => 'Not sent: $reason',
      null when expanded => null,
      null => whoWaitsFor(decision, chat, agent: agent),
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
/// 2).
String whoWaitsFor(Decision decision, String chat, {String agent = ''}) =>
    switch (decision) {
      Decision(onAgent: true, answered: _?) => '$agent has your answer',
      Decision(onAgent: true) => '$agent has your note',
      Decision(state: DecisionState.waiting) => '$chat waits for it',
      Decision(state: DecisionState.notBlocking, :final goesOnWith?)
          when decision.kind != DecisionKind.check =>
        'Not blocking · $chat goes on with $goesOnWith',
      _ => 'Not blocking',
    };

/// The words of decision [id]'s one field, in a controller that writes what
/// you type into the field, as its own, and takes what comes back to it, as
/// words that didn't go ([decisionFieldProvider]).
TextEditingController useDecisionWords(WidgetRef ref, DecisionId id) {
  final notifier = ref.read(decisionFieldProvider(id).notifier);
  final controller = useComposerText(
    text: ref.read(decisionFieldProvider(id)).words,
  );
  useEffect(() {
    void wrote() => notifier.write(controller.text);
    controller.addListener(wrote);
    return () => controller.removeListener(wrote);
  }, [controller, notifier]);
  ref.listen(decisionFieldProvider(id).select((field) => field.words), (
    _,
    words,
  ) {
    if (words == controller.text) return;
    controller.value = TextEditingValue(
      text: words,
      selection: TextSelection.collapsed(offset: words.length),
    );
  });
  return controller;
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

/// What you write, on as many lines as it takes, up to six, then scrolling
/// (the decisions page's `.dinp`): styled as the composer styles it, at
/// [fontSize], the phone's larger (`.phone input.dinp`).
class DecisionWords extends StatelessWidget {
  const DecisionWords({
    super.key,
    required this.controller,
    required this.focus,
    required this.hint,
    required this.onEnter,
    this.fontSize = FontSizes.m,
  });

  final TextEditingController controller;
  final FocusNode focus;
  final String hint;

  /// What Enter does, and Ctrl+Enter, or null while they do nothing.
  final VoidCallback? onEnter;

  final double fontSize;

  @override
  Widget build(BuildContext context) {
    final palette = Palette.of(context);
    final enterGives = FormFactor.of(context) == FormFactor.desktop;
    return Focus(
      canRequestFocus: false,
      skipTraversal: true,
      onKeyEvent: (node, event) {
        final keys = HardwareKeyboard.instance;
        final enter =
            event.logicalKey == LogicalKeyboardKey.enter ||
            event.logicalKey == LogicalKeyboardKey.numpadEnter;
        // Shift+Enter goes on to the field, which starts a new line with it,
        // as Enter alone does on the phone, and so does an Enter that ends a
        // word being composed.
        if (event is KeyUpEvent ||
            !enter ||
            keys.isShiftPressed ||
            !(enterGives || keys.isControlPressed) ||
            controller.value.composing.isValid) {
          return KeyEventResult.ignored;
        }
        // With nothing it can give, it writes nothing either.
        onEnter?.call();
        return KeyEventResult.handled;
      },
      child: TouchTarget.only(
        // Material's field asks for a Material over it; the well is the
        // field's ground.
        child: Material(
          type: MaterialType.transparency,
          child: ComposerMarks(
            child: TextField(
              controller: controller,
              focusNode: focus,
              minLines: 1,
              maxLines: 6,
              keyboardType: TextInputType.multiline,
              textInputAction: TextInputAction.newline,
              cursorColor: palette.ink,
              cursorWidth: 1.5,
              // Material's field starts from its own type, so the window's
              // is set again in full.
              style: TextStyle(
                fontSize: fontSize,
                fontWeight: FontWeight.w400,
                letterSpacing: 0,
                height: Fonts.height,
                leadingDistribution: TextLeadingDistribution.even,
                color: palette.ink,
              ),
              decoration: InputDecoration(
                isCollapsed: true,
                contentPadding: const EdgeInsets.symmetric(
                  horizontal: 2,
                  vertical: 3,
                ),
                border: InputBorder.none,
                floatingLabelBehavior: FloatingLabelBehavior.never,
                hintText: hint,
                // A hint longer than its field is cut short on one line.
                hintMaxLines: 1,
                hintStyle: TextStyle(color: palette.ink3),
                hintFadeDuration: Duration.zero,
              ),
            ),
          ),
        ),
      ),
    );
  }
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
        borderRadius: BorderRadius.circular(4),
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
