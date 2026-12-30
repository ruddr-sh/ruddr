import 'dart:async';

import 'package:flutter/widgets.dart';
import 'package:hooks_riverpod/hooks_riverpod.dart';

import '../backend/backend.dart';
import '../model/chat.dart';
import '../model/chat_model.dart';
import '../model/count_label.dart';
import '../model/decision.dart';
import '../model/thread.dart';
import '../theme/form_factor.dart';
import '../theme/motion.dart';
import '../theme/palette.dart';
import '../theme/sizes.dart';
import '../theme/text_size.dart';
import '../theme/tokens.dart';
import '../widgets/buttons.dart';
import '../widgets/fold.dart';
import '../widgets/found_words.dart';
import '../widgets/glide_size.dart';
import '../widgets/glyph.dart';
import '../widgets/said_aloud.dart' show SaidAloud;
import '../widgets/touch_target.dart';
import '../widgets/whole_pixels.dart';
import 'attention.dart';
import 'card_comes.dart';
import 'chat_models.dart';
import 'composer.dart' show MessageBox, composerNotSentProvider;
import 'decision_field.dart';
import 'decision_text.dart';
import 'message_text.dart';
import 'named_files.dart' show saidIn;
import 'decision_thread.dart';
import 'decision_view.dart';
import 'decisions_state.dart';
import 'info_run.dart';
import 'open_item.dart';
import 'pages_state.dart' show decisionCalled, topicCalled;
import 'thread_landing.dart';
import 'time.dart';

/// Whether decision [DecisionId] is a page's question, which gets no card in
/// its chat: the page's card stands for it (round 2 of design page 2, rnext
/// 4). False while the window hasn't read it.
final pageQuestionProvider = Provider.family<bool, DecisionId>(
  (ref, id) => ref.watch(
    decisionsProvider.select(
      (decisions) =>
          decisions.value?.where((each) => each.id == id).firstOrNull?.onPage ??
          false,
    ),
  ),
);

/// A decision's card in the chat whose agent opened it (app.css's `.card`;
/// the decisions page's From the card, Embeds, Not blocking and Settled;
/// quiet.md's check): its kind, its topic and code, and when it opened or
/// what its agent goes on with meanwhile; its question; a check's context;
/// its options, each with how many captures it has; and Open decision, or,
/// for a check, Done and Note. A click or a tap on its question opens it,
/// as Open decision does, a check's too. It is kept current from the decision, as its
/// patches come, and any height a patch gives or takes glides. Once its
/// decision settles, it stays a card where it stood, shrunk to its question
/// and a clear Settled with the option chosen ([settledWordsOf]), and a click
/// on it opens the decision (decisions.md, *The agent settles*): the rest
/// folds away as its foot cross-fades into what the settle says (motion.md,
/// *Cards*); once its agent withdraws it, it folds the same way, saying
/// Withdrawn (S83). Try it waits for a project's harness. On the phone, Open
/// decision opens the decision on its own screen over the chat
/// ([openDecisionHere]). Until the window has read the decision, it
/// stands as still bars while the decision is on its way, and fills in
/// place as it comes ([CardComes]); one that doesn't come draws nothing.
class DecisionCardView extends ConsumerWidget {
  const DecisionCardView({
    super.key,
    required this.card,
    required this.chat,
    required this.now,
    this.ringed = false,
  });

  final DecisionCard card;

  /// The chat whose thread holds it.
  final ChatId chat;

  final DateTime now;

  /// Whether it is ringed, as its decision's head went back to it
  /// ([CardRing]).
  final bool ringed;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final hours = Hours.of(context);
    final id = card.decision;
    final held = ref.watch(chatDecisionProvider((chat, id)));
    if (held == null) {
      return CardComes(coming: ref.watch(decisionComingProvider((chat, id))));
    }
    final ChatDecision(:decision, :view) = held;
    final palette = Palette.of(context);
    final check = decision.kind == DecisionKind.check;
    // Withdrawn, it folds as a settled one does (S83).
    final withdrawn = decision.state == DecisionState.withdrawn;
    final settled =
        decision.state == DecisionState.settled ||
        decision.state == DecisionState.built ||
        withdrawn;
    final captures = [for (final name in view.captures) ?Capture.of(name)];
    final meta = TextStyle(
      fontSize: FontSizes.xs,
      height: 1,
      color: palette.ink3,
    );

    void open() => openDecisionHere(context, ref, id);
    void note() {
      open();
      ref.read(decisionFieldProvider(id).notifier).askForKeys();
    }

    // Its one answer, Done or Approve, answers the check at once, with no
    // note: in the frame you press it, the card folds as answered and a
    // panel that shows the check passes on, as its own button does (design
    // page 2's round 2, p2; A425), taking no other press until the server
    // takes it or refuses it (L197). One the server refuses, as one settled
    // meanwhile, brings the card back as the check stands, saying why under
    // its foot.
    void done() {
      final panel = ref.read(sidePanelProvider.notifier);
      unawaited(
        ref
            .read(decisionFieldProvider(id).notifier)
            .done(
              decision,
              view,
              passes: (answer) {
                if (context.mounted) {
                  panel.passOn(decision, answer, leaves: false);
                }
              },
            )
            .then((answer) {
              if (answer != null && context.mounted) {
                panel.passOn(decision, answer);
              }
            }),
      );
    }

    final going = ref.watch(
      answersGoingProvider.select((going) => going.containsKey(id)),
    );
    final refusal = ref.watch(
      composerNotSentProvider.select((all) => all[decisionDraft(id)]),
    );

    // Whom it waits on, at its foot's start (design page 2's round 2): you,
    // or its agent with your answer or note; its foot cross-fades as that
    // changes.
    final waits = waitsWords(
      decision,
      ref.watch(agentNameProvider(decision.chat)),
      replied: repliedTo(decision, view) != null,
      late: ref.watch(answerLateProvider(id)),
    );
    final waitsPill = waits == null
        ? null
        : Align(
            alignment: Alignment.centerLeft,
            child: DecisionPill(
              words: waits,
              look: decision.onYou
                  ? DecisionStands.waits
                  : DecisionStands.answered,
            ),
          );
    final Widget foot = switch ((settled, check)) {
      (true, _) => Row(
        key: const ValueKey('settled'),
        children: [
          Flexible(
            child: DecisionPill(
              words: settledWordsOf(decision),
              // Nobody answered a withdrawn one.
              look: withdrawn ? DecisionStands.answered : DecisionStands.done,
            ),
          ),
        ],
      ),
      (false, true) => Row(
        key: ValueKey(('check', waits)),
        spacing: 8,
        children: [
          Expanded(child: waitsPill ?? const SizedBox.shrink()),
          // Your answer with its agent takes no other until it replies.
          if (decision.answered == null)
            Button(
              label: decision.checkAnswer.word,
              look: ButtonLook.primary,
              small: true,
              onPressed: going ? null : done,
            ),
          Button(label: 'Note', small: true, onPressed: note),
        ],
      ),
      (false, false) => Row(
        key: ValueKey(('open', waits)),
        spacing: 8,
        children: [
          Expanded(child: waitsPill ?? const SizedBox.shrink()),
          Button(
            label: 'Open decision',
            look: decision.onYou ? ButtonLook.primary : ButtonLook.plain,
            small: true,
            onPressed: open,
          ),
        ],
      ),
    };

    final topic =
        'topic: ${topicCalled(ref.watch, decision)} · '
        '${decision.codeLabel}'
        '${decision.kind == DecisionKind.several ? ' · several' : ''}';
    final head = Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 9),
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
            child: SaidAloud(
              words: !check && decision.onYou ? topic : null,
              asks: true,
              child: Text(
                topic,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: meta,
              ),
            ),
          ),
          const SizedBox(width: 8),
          Text(switch (decision) {
            Decision(state: DecisionState.notBlocking, :final goesOnWith?)
                when !check =>
              'Not blocking · goes on with $goesOnWith',
            _ => stampLabel(card.at, now, hours),
          }, style: meta),
        ],
      ),
    );
    final checkContext = check && view.context.isNotEmpty
        ? Padding(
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
                said: saidIn(decision.chat, at: decision.openedAt),
              ),
            ),
          )
        : null;
    final options = view.options.isNotEmpty
        ? Padding(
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
                    answer: switch (decision) {
                      Decision(onAgent: true, :final answered?) => answered.any(
                        (each) =>
                            each.id.toLowerCase() == option.id.toLowerCase(),
                      ),
                      _ => null,
                    },
                  ),
              ],
            ),
          )
        : null;

    // Settled, it opens its decision wherever it is clicked.
    final framed = MouseRegion(
      cursor: settled ? SystemMouseCursors.click : MouseCursor.defer,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: settled ? open : null,
        excludeFromSemantics: true,
        child: DecoratedBox(
          decoration: BoxDecoration(
            color: palette.surface,
            borderRadius: BorderRadius.circular(Radii.card),
          ),
          // Settled, all but its question and its foot fold away, as
          // its foot cross-fades into what the settle says, each drawn
          // whole while it stands; the height a patch gives or takes
          // glides.
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Fold(cutsOpen: false, child: settled ? null : head),
              // Its question, its title, opens it as Open decision does,
              // a check's too.
              GlideSize(
                alignment: Alignment.topLeft,
                child: TouchTarget.heard(
                  child: Semantics(
                    button: true,
                    onTap: open,
                    child: MouseRegion(
                      cursor: SystemMouseCursors.click,
                      child: GestureDetector(
                        behavior: HitTestBehavior.opaque,
                        excludeFromSemantics: true,
                        onTap: open,
                        child: Padding(
                          padding: const EdgeInsets.fromLTRB(12, 10, 12, 8),
                          child: FoundWords(
                            item: card.id,
                            child: MessageLine(
                              view.question,
                              style: TextStyle(
                                fontSize: 14,
                                fontWeight: FontWeight.w600,
                                height: 1.35,
                                color: palette.ink,
                              ),
                            ),
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
              ),
              Fold(
                cutsOpen: false,
                child: settled || checkContext == null
                    ? null
                    : GlideSize(
                        alignment: Alignment.topLeft,
                        child: checkContext,
                      ),
              ),
              Fold(
                cutsOpen: false,
                child: settled || options == null
                    ? null
                    : GlideSize(alignment: Alignment.topLeft, child: options),
              ),
              CardFoot(child: foot),
              // Why its Done didn't go, as its field's box says it, which
              // the card has none of: opening in as it comes and folding
              // away as you give again (L197).
              CardRefusal(
                words: switch (refusal) {
                  final why? when check && !settled => MessageBox.notSentWords(
                    why,
                  ),
                  _ => null,
                },
              ),
            ],
          ),
        ),
      ),
    );
    return CardComes(
      coming: false,
      // A page's question, as its record says once it comes, has no card:
      // its page's stands for it (round 2 of design page 2, rnext 4), and
      // the thread folds it away.
      leaves: decision.onPage,
      child: Align(
        alignment: Alignment.topLeft,
        child: ConstrainedBox(
          // As wide as the thread on the phone (app.css's `.phone .card`).
          constraints: BoxConstraints(maxWidth: Sizes.of(context).cardWidth),
          // Ringed while its decision's head went back to it.
          child: CardRing(on: ringed, child: framed),
        ),
      ),
    );
  }
}

/// A card's foot in the chat (app.css's `.card-f`), [child], which
/// cross-fades into another as its key changes: the one that comes takes
/// its height at once, gliding there, as the one that goes fades over it
/// (motion.md, *Cards*). A decision's card's, and a page's card's (round 2
/// of design page 2, rnext 4).
class CardFoot extends StatelessWidget {
  const CardFoot({
    super.key,
    this.padding = const EdgeInsets.fromLTRB(12, 8, 12, 10),
    required this.child,
  });

  final EdgeInsets padding;
  final Widget child;

  @override
  Widget build(BuildContext context) => CardSwap(
    child: Padding(key: child.key, padding: padding, child: child),
  );
}

/// Why what a card's foot asked didn't go, under the foot, [words], in
/// the server's reason: it opens in as the refusal comes, and folds away as
/// you ask again, none while [words] is null. A check's Done's (L197), and
/// a stop's Resume's (unbuilt/p1 (4)).
class CardRefusal extends StatelessWidget {
  const CardRefusal({super.key, required this.words});

  final String? words;

  @override
  Widget build(BuildContext context) {
    final palette = Palette.of(context);
    return Fold(
      child: switch (words) {
        final words? => Padding(
          padding: const EdgeInsets.fromLTRB(12, 0, 12, 10),
          child: SaidAloud(
            words: words,
            asks: true,
            child: Text(
              words,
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
    );
  }
}

/// One of the card's options (app.css's `.opt`): its letter or number on
/// the surface, its title, and how many captures it has.
class _CardOption extends StatelessWidget {
  const _CardOption({
    required this.option,
    required this.captures,
    this.answer,
  });

  final DecisionBlock option;
  final int captures;

  /// While your answer locks the decision's options (design page 2's round
  /// 2, `.opt.ch` and `.opt.dim`): whether it is your answer, ringed and
  /// ticked, or another, its title muted; null while none is locked.
  final bool? answer;

  @override
  Widget build(BuildContext context) {
    final palette = Palette.of(context);
    final tall = TextSize.box(context, 20);
    final small = TextStyle(fontSize: FontSizes.xs, color: palette.ink3);
    return Container(
      constraints: const BoxConstraints(minHeight: 32),
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 6),
      decoration: ControlDecoration(
        color: palette.page,
        border: answer ?? false
            ? PixelBorder.allOf(context, color: palette.line2)
            : null,
      ),
      child: Row(
        spacing: 8,
        children: [
          Container(
            width: tall,
            height: tall,
            alignment: Alignment.center,
            decoration: BoxDecoration(
              color: palette.surface,
              borderRadius: BorderRadius.circular(Radii.control(tall)),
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
            child: MessageLine(
              option.title ?? '',
              style: TextStyle(
                fontSize: FontSizes.m,
                height: 1.35,
                color: answer == false ? palette.ink3 : palette.ink,
              ),
            ),
          ),
          // The count folds away as the settle deletes its captures, and
          // gives way to your answer's tick as it locks the options.
          AnimatedSwitcher(
            duration: Motion.of(context).short,
            switchInCurve: Motion.curve,
            switchOutCurve: Motion.reverseCurve,
            child: answer ?? false
                ? Row(
                    key: const ValueKey('your answer'),
                    mainAxisSize: MainAxisSize.min,
                    spacing: 4,
                    children: [
                      Glyph(Glyphs.check, size: 14, color: palette.positive),
                      Text('your answer', style: small),
                    ],
                  )
                : Text(
                    captures == 0 ? '' : countLabel(captures, 'capture'),
                    key: ValueKey(captures),
                    style: small,
                  ),
          ),
        ],
      ),
    );
  }
}

/// A decision's line in its chat (the decisions page's thread state, How it
/// behaves 5): your note, with what it is pinned to and its words; your
/// answer, with what you picked; or a patch, with the version it made and
/// its block. Never a copy of the talk, which the decision's thread holds.
/// It names its decision by its topic and code, as `Shell P8`, since a chat
/// with two topics can have two P8s. That name opens the decision on a click
/// or a tap, as its card's Open decision does, and on the phone a tap
/// anywhere on it, but a patch's while it rests for its run.
/// It is a line of its run, as the agent's words after it are (the owner,
/// 2026-11-10: "a thread should not interrupt the folding of new events
/// until my next message on the chat itself").
class DecisionLineView extends ConsumerWidget {
  const DecisionLineView({
    super.key,
    required this.line,
    required this.chat,
    this.resting = false,
  });

  final DecisionLine line;

  /// The chat whose thread holds it.
  final ChatId chat;

  /// Whether it stands for its whole run, which it opens: a chevron takes
  /// its icon's place.
  final bool resting;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final id = line.decision;
    final held = ref.watch(chatDecisionProvider((chat, id)));
    final decision =
        held?.decision ??
        ref.watch(
          decisionsProvider.select(
            (decisions) =>
                decisions.value?.where((each) => each.id == id).firstOrNull,
          ),
        );
    final name = decision == null
        ? 'the decision'
        : decisionCalled(ref.watch, decision);
    final entry = line.entry;
    // Its name opens it, as its card's Open decision does. Resting, a
    // patch's line opens its run, while your note's and your answer's keep
    // their way to the decision, as their cards did before they folded into
    // the run (A139).
    final VoidCallback? open =
        decision == null || (resting && entry.kind == DecisionEntryKind.patch)
        ? null
        : () => openDecisionHere(context, ref, id);
    final InfoLineRow row;
    switch (entry.kind) {
      case DecisionEntryKind.note:
        final pin = entry.pin ?? 'q';
        final words = (entry.text ?? '').trim();
        row = InfoLineRow(
          glyph: resting ? Glyphs.chevronRight : Glyphs.message,
          what: 'Your note on $name${pin == 'q' ? '' : ' · ${pinLabel(pin)}'}',
          link: name,
          onLink: open,
          detail: words.isEmpty ? null : InfoDetail.quote(words),
        );
      case DecisionEntryKind.answer:
        row = InfoLineRow(
          glyph: resting ? Glyphs.chevronRight : Glyphs.check,
          what: 'You answered $name',
          link: name,
          onLink: open,
          detail: InfoDetail.plain(picked(decision, entry.options, held?.view)),
        );
      case DecisionEntryKind.patch:
        row = InfoLineRow(
          glyph: resting ? Glyphs.chevronRight : Glyphs.history,
          what: 'Patched $name',
          link: name,
          onLink: open,
          detail: InfoDetail.plain(
            'v${entry.version} · ${blockLabel(entry.block)}',
          ),
        );
      // An edit never comes into the chat: the note it edits comes once
      // it's sent, as edited (S136).
      case DecisionEntryKind.reply ||
          DecisionEntryKind.settle ||
          DecisionEntryKind.link ||
          DecisionEntryKind.delete ||
          DecisionEntryKind.send ||
          DecisionEntryKind.withdraw ||
          DecisionEntryKind.edit:
        return const SizedBox.shrink();
    }
    // On the phone its whole row opens the decision, as a thumb takes a
    // row, where its name alone is too small; resting, it opens its
    // run (A250).
    if (resting || open == null || FormFactor.of(context) != FormFactor.phone) {
      return row;
    }
    return InfoLineOpens(onOpen: open, child: row);
  }

  /// What an answer of [options] picked, as its line says it: one option
  /// with its title as [view] has it, several by their numbers, none, or a
  /// check's answer given, Done or Approved.
  static String picked(
    Decision? decision,
    List<String> options,
    DecisionView? view,
  ) {
    if (decision != null && decision.kind == DecisionKind.check) {
      return decision.checkAnswer.given;
    }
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
