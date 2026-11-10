import 'dart:async';

import 'package:flutter/widgets.dart';
import 'package:hooks_riverpod/hooks_riverpod.dart';

import '../backend/backend.dart';
import '../model/decision.dart';
import '../model/thread.dart';
import '../theme/form_factor.dart';
import '../theme/motion.dart';
import '../theme/palette.dart';
import '../theme/sizes.dart';
import '../theme/tokens.dart';
import '../widgets/buttons.dart';
import '../widgets/glide_size.dart';
import '../widgets/glyph.dart';
import '../widgets/whole_pixels.dart';
import 'attention.dart';
import 'decision_field.dart';
import 'decision_text.dart';
import 'decision_thread.dart';
import 'decision_view.dart';
import 'decisions_state.dart';
import 'info_run.dart';
import 'phone_decision.dart';
import 'time.dart';

/// Opens decision [id] from its chat, as its card's Open decision does: on
/// its own screen over the chat on the phone (decisions-app.md, A39's
/// answers), and in the side panel on the desktop.
void openDecisionFromChat(BuildContext context, WidgetRef ref, DecisionId id) =>
    FormFactor.of(context) == FormFactor.phone
    ? ref.read(phoneDecisionProvider.notifier).open(id)
    : ref.read(sidePanelProvider.notifier).open(id);

/// A decision's card in the chat whose agent opened it (app.css's `.card`;
/// the decisions page's From the card, Embeds, Not blocking and Settled;
/// quiet.md's check): its kind, its topic and code, and when it opened or
/// what its agent goes on with meanwhile; its question; a check's context;
/// its options, each with how many captures it has; and Open decision, or,
/// for a check, Done and Note. It is kept current from the decision, as its
/// patches and its settle come, and any height it gains or loses glides
/// (motion.md, *Cards*): settled, its foot says on what as it folds away into
/// its line ([SettledCardLine]). Try it waits for a project's harness. On the
/// phone, Open decision opens the decision on its own screen over the chat
/// ([openDecisionFromChat]). Until the window has read the decision, it draws
/// nothing.
class DecisionCardView extends ConsumerWidget {
  const DecisionCardView({super.key, required this.card, required this.now});

  final DecisionCard card;
  final DateTime now;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final id = card.decision;
    final decision = ref.watch(
      decisionsProvider.select(
        (decisions) =>
            decisions.value?.where((each) => each.id == id).firstOrNull,
      ),
    );
    final view = ref.watch(decisionViewProvider(id)).value;
    if (decision == null || view == null) return const SizedBox.shrink();
    final palette = Palette.of(context);
    final motion = Motion.of(context);
    final check = decision.kind == DecisionKind.check;
    final settled =
        decision.state == DecisionState.settled ||
        decision.state == DecisionState.built;
    final captures = [for (final name in view.captures) ?Capture.of(name)];
    final meta = TextStyle(
      fontSize: FontSizes.xs,
      height: 1,
      color: palette.ink3,
    );

    void open() => openDecisionFromChat(context, ref, id);
    void note() {
      open();
      ref.read(decisionFieldProvider(id).notifier).askForKeys();
    }

    // Done answers the check at once, with no note: one the server refuses,
    // as one settled meanwhile, leaves the card as the check stands.
    void done() => unawaited(
      ref
          .read(backendProvider)
          .answerDecision(id, version: view.version, options: const [])
          .then<void>(
            (_) {},
            onError: (Object error, StackTrace stack) {
              if (error is Refused) return;
              FlutterError.reportError(
                FlutterErrorDetails(
                  exception: error,
                  stack: stack,
                  library: 'ruddr',
                  context: ErrorDescription('while answering a check'),
                ),
              );
            },
          ),
    );

    final Widget foot = switch ((settled, check)) {
      (true, _) => Row(
        key: const ValueKey('settled'),
        children: [
          DecisionPill(
            words: check
                ? 'Done'
                : '${decision.state == DecisionState.built ? 'Built' : 'Settled'}'
                      '${switch (view.settle) {
                        final settle? => ' on ${settle.options.isEmpty ? 'none' : settle.options.join(', ')}',
                        null => '',
                      }}',
            look: DecisionStands.done,
          ),
          const Spacer(),
          Button(label: 'Open decision', small: true, onPressed: open),
        ],
      ),
      (false, true) => Row(
        key: const ValueKey('check'),
        spacing: 8,
        children: [
          Button(
            label: 'Done',
            look: ButtonLook.primary,
            small: true,
            onPressed: done,
          ),
          Button(label: 'Note', small: true, onPressed: note),
        ],
      ),
      (false, false) => Row(
        key: const ValueKey('open'),
        children: [
          Button(
            label: 'Open decision',
            look: ButtonLook.primary,
            small: true,
            onPressed: open,
          ),
        ],
      ),
    };

    return Align(
      alignment: Alignment.topLeft,
      child: ConstrainedBox(
        // As wide as the thread on the phone (app.css's `.phone .card`).
        constraints: BoxConstraints(maxWidth: Sizes.of(context).cardWidth),
        child: DecoratedBox(
          decoration: BoxDecoration(
            color: palette.surface,
            borderRadius: BorderRadius.circular(Radii.float),
          ),
          child: GlideSize(
            alignment: Alignment.topLeft,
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
                      KindTag(
                        label: check ? 'Check' : 'Decision',
                        dot: check ? palette.kind1 : palette.kind2,
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: Text(
                          'topic: ${decision.topicLabel} · '
                          '${decision.codeLabel}'
                          '${decision.kind == DecisionKind.several ? ' · several' : ''}',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: meta,
                        ),
                      ),
                      const SizedBox(width: 8),
                      Text(switch (decision) {
                        Decision(
                          state: DecisionState.notBlocking,
                          :final goesOnWith?,
                        )
                            when !check =>
                          'Not blocking · goes on with $goesOnWith',
                        _ => stampLabel(card.at, now),
                      }, style: meta),
                    ],
                  ),
                ),
                Padding(
                  padding: const EdgeInsets.fromLTRB(12, 10, 12, 8),
                  child: Text(
                    view.question,
                    style: TextStyle(
                      fontSize: 14,
                      fontWeight: FontWeight.w600,
                      height: 1.35,
                      color: palette.ink,
                    ),
                  ),
                ),
                if (check && view.context.isNotEmpty)
                  Padding(
                    padding: const EdgeInsets.fromLTRB(12, 0, 12, 4),
                    child: DefaultTextStyle.merge(
                      style: TextStyle(
                        fontSize: FontSizes.s,
                        height: 1.45,
                        color: palette.ink3,
                      ),
                      child: DecisionText(
                        view.context,
                        code: view.codeIn('ctx'),
                      ),
                    ),
                  ),
                if (view.options.isNotEmpty)
                  Padding(
                    padding: const EdgeInsets.fromLTRB(12, 0, 12, 4),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      spacing: 4,
                      children: [
                        for (final option in view.options)
                          _CardOption(
                            option: option,
                            captures: captures
                                .where(
                                  (capture) =>
                                      capture.option == option.id.toLowerCase(),
                                )
                                .length,
                          ),
                      ],
                    ),
                  ),
                // Its foot cross-fades into what the settle says.
                AnimatedSwitcher(
                  duration: motion.medium,
                  switchInCurve: Motion.curve,
                  switchOutCurve: Motion.reverseCurve,
                  layoutBuilder: (current, previous) => Stack(
                    alignment: Alignment.topLeft,
                    children: [...previous, ?current],
                  ),
                  child: Padding(
                    key: foot.key,
                    padding: const EdgeInsets.fromLTRB(12, 8, 12, 10),
                    child: foot,
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// One of the card's options (app.css's `.opt`): its letter or number on
/// the surface, its title, and how many captures it has.
class _CardOption extends StatelessWidget {
  const _CardOption({required this.option, required this.captures});

  final DecisionBlock option;
  final int captures;

  @override
  Widget build(BuildContext context) {
    final palette = Palette.of(context);
    return Container(
      constraints: const BoxConstraints(minHeight: 32),
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 6),
      decoration: BoxDecoration(
        color: palette.page,
        borderRadius: BorderRadius.circular(Radii.control),
      ),
      child: Row(
        spacing: 8,
        children: [
          Container(
            width: 20,
            height: 20,
            alignment: Alignment.center,
            decoration: BoxDecoration(
              color: palette.surface,
              borderRadius: BorderRadius.circular(4),
            ),
            child: Text(
              option.id,
              style: TextStyle(
                fontFamily: Fonts.mono,
                fontSize: 11,
                fontWeight: FontWeight.w600,
                height: 1,
                color: palette.ink2,
              ),
            ),
          ),
          Expanded(
            child: Text(
              option.title ?? '',
              style: TextStyle(
                fontSize: FontSizes.m,
                height: 1.35,
                color: palette.ink,
              ),
            ),
          ),
          // The count folds away as the settle deletes its captures.
          AnimatedSwitcher(
            duration: Motion.of(context).short,
            switchInCurve: Motion.curve,
            switchOutCurve: Motion.reverseCurve,
            child: Text(
              captures == 0
                  ? ''
                  : '$captures ${captures == 1 ? 'capture' : 'captures'}',
              key: ValueKey(captures),
              style: TextStyle(fontSize: FontSizes.xs, color: palette.ink3),
            ),
          ),
        ],
      ),
    );
  }
}

/// A settled decision's line in its chat, where its card stood (decisions.md,
/// *The agent settles, on your answer*; the decisions page's settled state,
/// 4): Settled and its code, then the option chosen, as `A · Docked, with
/// Expand`, several by their numbers, or none; Built once a commit of it is
/// on main; and a check's Done, with its question. It is a line of its run,
/// which opens the decision as the card's Open decision did ([InfoLine]).
class SettledCardLine extends ConsumerWidget {
  const SettledCardLine({super.key, required this.line, this.resting = false});

  final SettledCard line;

  /// Whether it stands for its whole run, which it opens: a chevron takes
  /// its icon's place.
  final bool resting;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final id = line.card.decision;
    final decision = ref.watch(
      decisionsProvider.select(
        (decisions) =>
            decisions.value?.where((each) => each.id == id).firstOrNull,
      ),
    );
    if (decision == null) return const SizedBox.shrink();
    final glyph = resting ? Glyphs.chevronRight : Glyphs.decide;
    if (decision.kind == DecisionKind.check) {
      final question = decision.question;
      return InfoLineRow(
        glyph: glyph,
        what: 'Done',
        detail: question.isEmpty ? null : InfoDetail.plain(question),
      );
    }
    return InfoLineRow(
      glyph: glyph,
      what:
          '${decision.state == DecisionState.built ? 'Built' : 'Settled'} '
          '${decision.codeLabel}',
      detail: switch (decision.chosen) {
        null => null,
        [] => InfoDetail.plain('none'),
        [final option] => InfoDetail.plain('${option.id} · ${option.title}'),
        final options => InfoDetail.plain(
          [for (final option in options) option.id].join(', '),
        ),
      },
    );
  }
}

/// A decision's line in its chat (the decisions page's thread state, How it
/// behaves 5): your note, with what it is pinned to and its words; your
/// answer, with what you picked; or a patch, with the version it made and
/// its block. Never a copy of the talk, which the decision's thread holds.
/// It is a line of its run, as the agent's words after it are (the owner,
/// 2026-11-10: "a thread should not interrupt the folding of new events
/// until my next message on the chat itself").
class DecisionLineView extends ConsumerWidget {
  const DecisionLineView({super.key, required this.line, this.resting = false});

  final DecisionLine line;

  /// Whether it stands for its whole run, which it opens: a chevron takes
  /// its icon's place.
  final bool resting;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final id = line.decision;
    final decision = ref.watch(
      decisionsProvider.select(
        (decisions) =>
            decisions.value?.where((each) => each.id == id).firstOrNull,
      ),
    );
    final code = decision?.codeLabel ?? 'the decision';
    final entry = line.entry;
    switch (entry.kind) {
      case DecisionEntryKind.note:
        final pin = entry.pin ?? 'q';
        final words = (entry.text ?? '').trim().split('\n').first;
        return InfoLineRow(
          glyph: resting ? Glyphs.chevronRight : Glyphs.message,
          what: 'Your note on $code${pin == 'q' ? '' : ' · ${pinLabel(pin)}'}',
          detail: words.isEmpty ? null : InfoDetail.quote(words),
        );
      case DecisionEntryKind.answer:
        return InfoLineRow(
          glyph: resting ? Glyphs.chevronRight : Glyphs.check,
          what: 'You answered $code',
          detail: InfoDetail.plain(
            _picked(
              decision,
              entry.options,
              ref.watch(decisionViewProvider(id)).value,
            ),
          ),
        );
      case DecisionEntryKind.patch:
        return InfoLineRow(
          glyph: resting ? Glyphs.chevronRight : Glyphs.history,
          what: 'Patched $code',
          detail: InfoDetail.plain(
            'v${entry.version} · ${blockLabel(entry.block)}',
          ),
        );
      case DecisionEntryKind.reply ||
          DecisionEntryKind.settle ||
          DecisionEntryKind.link:
        return const SizedBox.shrink();
    }
  }

  /// What an answer of [options] picked, as its line says it: one option
  /// with its title as [view] has it, several by their numbers, none, or a
  /// check's Done.
  static String _picked(
    Decision? decision,
    List<String> options,
    DecisionView? view,
  ) {
    if (decision?.kind == DecisionKind.check) return 'Done';
    if (options.isEmpty) return 'none';
    if (options case [final option]) {
      final title = view?.options
          .where((block) => block.id == option)
          .firstOrNull
          ?.title;
      return title == null ? option : '$option · $title';
    }
    return options.join(', ');
  }
}
