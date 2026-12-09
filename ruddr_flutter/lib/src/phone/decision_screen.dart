import 'dart:async';
import 'dart:math' as math;
import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart' show Clipboard, ClipboardData;
import 'package:flutter_hooks/flutter_hooks.dart';
import 'package:hooks_riverpod/hooks_riverpod.dart';

import '../backend/backend.dart';
import '../model/chat.dart';
import '../model/decision.dart';
import '../shell/composer.dart';
import '../shell/decision_card.dart' show pageQuestionProvider;
import '../shell/decision_field.dart';
import '../shell/decision_seen.dart';
import '../shell/decision_text.dart';
import '../shell/decision_thread.dart';
import '../shell/decision_view.dart';
import '../shell/message_text.dart';
import '../shell/mentions.dart';
import '../shell/decisions_state.dart';
import '../shell/open_item.dart';
import '../shell/pages_state.dart' show answersWithNotes;
import '../shell/phone_decision.dart';
import '../shell/thread_landing.dart';
import '../shell/time.dart';
import '../theme/motion.dart';
import '../theme/palette.dart';
import '../theme/tokens.dart';
import '../widgets/buttons.dart';
import '../widgets/fold.dart';
import '../widgets/follows_foot.dart';
import '../widgets/glide_size.dart';
import '../widgets/glyph.dart';
import '../widgets/head_link.dart';
import '../widgets/popover.dart';
import '../widgets/over_keyboard.dart';
import '../widgets/state_fade.dart';
import '../widgets/wheel_glide.dart';
import 'app_bar.dart';
import '../widgets/unselected.dart';
import '../shell/read_selection.dart';
import '../shell/on_its_way.dart';

/// A decision on the phone, pushed over what opened it (the decisions
/// page's phone: The question, Option A, Option B, Answer and Answered;
/// decisions-app.md, A39's answers). Its app bar has ←, its code and topic,
/// and its chat and where it stands under them, muted. Open, it is pages
/// you swipe between, the question first and then each option, with dots
/// under them that say where you are, over a foot that changes with the
/// page: the field on the question's page, where a note goes to the
/// question, and on an option's, Choose, which raises the answer sheet,
/// or of several, a tick. Settled or built, it shows how it was settled,
/// its question and its thread, and the pages cross-fade into that as its
/// agent settles it. While it shows, a reply in it is seen, so that none
/// calls you as you read it, but not as it slides out; the versions you
/// saw stay as they were, since it marks no patch. Once the server takes
/// your answer, Answer's or a check's Done, it passes on to the next one
/// on you where you opened it, or with none, goes back to the screen it
/// came from ([_passOn]).
class DecisionScreen extends HookConsumerWidget {
  const DecisionScreen({super.key, required this.id});

  final DecisionId id;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final motion = Motion.of(context);
    final decision = ref.watch(
      decisionsProvider.select(
        (decisions) =>
            decisions.value?.where((each) => each.id == id).firstOrNull,
      ),
    );
    final read = ref.watch(decisionViewProvider(id));
    final view = read.value;
    // Once Back takes it off, it sees nothing as it slides out.
    final showing = ref.watch(phoneDecisionProvider) == id;
    useDecisionSeen(ref, id, versions: false, showing: showing);
    final chats = ref.watch(chatsProvider).value ?? const <Chat>[];
    final chat = chats.where((each) => each.id == decision?.chat).firstOrNull;
    final settled = _showsSettled(decision?.state);
    // An @ in its words and its thread names its chat, then its team, first.
    final screen = OverKeyboard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          // ← leaves from any page, as ‹ does; the system's Back goes up
          // a level, an option's page to the question's first ([_Pages];
          // navigation.md, *Escape goes up one level; ‹ leaves*).
          PhoneAppBar(
            onBack: () => Navigator.of(context).pop(),
            title: decision == null
                ? const SizedBox.shrink()
                : _Title(
                    decision: decision,
                    chat: chat == null ? null : listedChatOf(chat, chats).name,
                  ),
            actions: [?(decision == null ? null : _More(decision: decision))],
          ),
          // Until it's in, Ruddr's face once it has been on its way a while,
          // and it fades in as the face goes (loading.md).
          Expanded(
            child: BoxPlace(
              // The screen under its app bar is its box's place, half of
              // which the box grows to with the caret (polish.md, *4*).
              child: WaitsFor(
                wait: decision != null && view != null
                    ? null
                    : waitOf(
                            read,
                            reading: 'Reading the decision',
                            failed: "Couldn't read the decision",
                            again: () =>
                                ref.invalidate(decisionViewProvider(id)),
                          ) ??
                          const ViewReading('Reading the decision'),
                builder: (_) => ReadSelection(
                  chat: decision!.chat,
                  child: AnimatedSwitcher(
                    duration: motion.medium,
                    switchInCurve: Motion.curve,
                    switchOutCurve: Motion.reverseCurve,
                    layoutBuilder: (current, previous) => Stack(
                      fit: StackFit.expand,
                      children: [...previous, ?current],
                    ),
                    child: settled
                        ? _Answered(
                            key: const ValueKey('answered'),
                            decision: decision,
                            view: view!,
                          )
                        : _Pages(
                            key: const ValueKey('pages'),
                            decision: decision,
                            view: view!,
                          ),
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
    );
    return MentionsFor(chat: decision?.chat, note: true, child: screen);
  }
}

/// ⋮ at the end of a decision's app bar (design page 23, The phone;
/// navigation.md, *Doors, menus and keys*): its menu, as the phone's sheet,
/// holds History, which shows its history on a screen of its own over it,
/// and Copy its id, which copies its id as its project knows it, as
/// `shell/p8`, as the desktop's header's two do.
class _More extends ConsumerWidget {
  const _More({required this.decision});

  final Decision decision;

  @override
  Widget build(BuildContext context, WidgetRef ref) => Popover(
    toEnd: true,
    anchor: (context, toggle) => IconButtonGhost(
      glyph: Glyphs.more,
      label: 'More',
      small: false,
      onPressed: toggle,
    ),
    panel: (context, close) => MenuPanel(
      // Its code and topic over its items, as a chat's name titles its own.
      sheetTitle: SheetTitle(
        title: Text('${decision.codeLabel} · ${decision.topicLabel}'),
      ),
      children: [
        MenuItem(
          glyph: Glyphs.history,
          label: 'History',
          onTap: () {
            close();
            ref.read(phoneHistoryProvider.notifier).open(decision.id);
          },
        ),
        MenuItem(
          glyph: Glyphs.copy,
          label: 'Copy its id',
          onTap: () {
            close();
            unawaited(Clipboard.setData(ClipboardData(text: decision.path)));
          },
        ),
      ],
    ),
  );
}

/// Whether a decision in [state] shows how it was settled, with no pages.
/// Withdrawn, it shows as a settled one does (S83).
bool _showsSettled(DecisionState? state) => switch (state) {
  DecisionState.settled ||
  DecisionState.built ||
  DecisionState.withdrawn => true,
  _ => false,
};

/// Passes on from [answered]'s screen in [navigator], the one it shows in,
/// once the server took your answer [answer] to it (design page 2's round
/// 2, the phone's You answer): to the next one on you where you opened it,
/// Not blocking ones included, as the desktop's panel passes ([placeOf],
/// [nextOnYou]; navigation.md, *Your answer passes on where you opened
/// it*), which slides in over it with a line for what you answered; with
/// none left there, a lone one too, back to the screen it came from, with
/// the slide ← gives, as the desktop's panel goes back (the owner,
/// 2026-11-20; L180). A question of the page full screen beneath passes on
/// over its page, as the desktop's panel does (rpage): back to the page,
/// with the slide ← gives, which goes to its next question on you, or with
/// none left, to the sheet's list. It goes as the server takes the answer,
/// never waiting on its agent's reply, though the sheet
/// went down meanwhile, but not
/// once the screen no longer shows that decision, as after ←. The answer
/// sheet goes down first, so the screen is the one ← would close, and the
/// two go together: taken off the shell's pages with the sheet still over
/// it, the screen would leave at once, with no slide.
void _passOn(
  ProviderContainer container,
  NavigatorState navigator,
  Decision answered,
  String answer,
) {
  if (!navigator.mounted ||
      container.read(phoneDecisionProvider) != answered.id) {
    return;
  }
  final panel = container.read(sidePanelProvider.notifier);
  if (panel.onPageShown(answered.id)) {
    // From an option's page too, which Back would take to the question's.
    navigator.pop();
    panel.passOnPage(answered, answer);
    return;
  }
  final place = placeOf(container.read, answered);
  final from = passesFrom(container.read, answered);
  final next = nextOnYou(place, answered);
  if (next == null) {
    navigator.pop();
    return;
  }
  openOnPhoneWith(container.read, next.id);
  // Once it shows, as the line goes once another does.
  final pages = container.read(agentPagesProvider).value;
  container.read(passedOnProvider.notifier).state = PassedOn(
    answered: answered,
    answer: answer,
    to: next.id,
    from: from,
    left: leftOnYou(place, answered, pages),
    withNotes: answersWithNotes(pages ?? const [], answered),
  );
}

/// The app bar's words (`.ab-t`): the decision's code and topic, and under
/// them, muted, the chat that lists its agent's and where it stands, which
/// cross-fades as that changes (motion.md, a small change of state). One
/// waiting on you says where it comes of those waiting on you in its chat,
/// newest first (L280), a page's questions counted once; one you answered, whom
/// it waits on (design page 2's round 2, the phone's You answer).
class _Title extends ConsumerWidget {
  const _Title({required this.decision, required this.chat});

  final Decision decision;

  /// The name of the chat that lists its agent's, once the window has it.
  final String? chat;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final palette = Palette.of(context);
    final motion = Motion.of(context);
    final agent = ref.watch(agentNameProvider(decision.chat));
    final pages = ref.watch(agentPagesProvider).value;
    final (at, of) = ref.watch(
      decisionsProvider.select((decisions) {
        if (!decision.needsYou) return (0, 0);
        final waiting = waitingIn(
          decisions.value ?? const <Decision>[],
          decision.chat,
          pages,
        );
        return (waiting.indexOf(entryOf(decision, pages)) + 1, waiting.length);
      }),
    );
    final stands = switch (decision) {
      // Your answer waits with its page's notes (S136).
      Decision(answerWaits: true) => switch (answerOf(decision)) {
        final given? when decision.kind == DecisionKind.check =>
          '${given.toLowerCase()}, waits for Send notes',
        _ => 'answered, waits for Send notes',
      },
      Decision(onAgent: true) => switch (answerOf(decision)) {
        final given? when decision.kind == DecisionKind.check =>
          '${given.toLowerCase()}, waits on $agent',
        _? => 'answered, waits on $agent',
        null => 'waits on $agent',
      },
      Decision(state: DecisionState.waiting) when at > 0 =>
        '$at of $of waiting on you',
      Decision(state: DecisionState.waiting) => 'waits on you',
      Decision(state: DecisionState.notBlocking, :final goesOnWith?)
          when decision.kind != DecisionKind.check =>
        'goes on with $goesOnWith',
      Decision(state: DecisionState.notBlocking) => 'not blocking',
      Decision(state: DecisionState.settled) => 'settled',
      Decision(state: DecisionState.built) => 'built',
      Decision(state: DecisionState.withdrawn) => 'withdrawn',
    };
    final under = [?chat, stands].join(' · ');
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        // Its code and topic go back to where it was asked: its card in the
        // chat, or its page for a page's question (navigation.md, *A
        // thing's head carries its links*).
        HeadLink(
          label: 'Where it was asked',
          onPressed: () => ref.read(pageQuestionProvider(decision.id))
              ? openOnPhone(ref, decision.id)
              : landOnCard(
                  context,
                  ref,
                  decision.chat,
                  decision: decision.id,
                  shows: DecisionShows.ownScreen,
                ),
          child: Text(
            '${decision.codeLabel} · ${decision.topicLabel}',
            maxLines: 1,
            softWrap: false,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(
              fontSize: 16,
              fontWeight: FontWeight.w600,
              height: 1.25,
              color: palette.ink,
            ),
          ),
        ),
        AnimatedSwitcher(
          duration: motion.short,
          switchInCurve: Motion.curve,
          switchOutCurve: Motion.reverseCurve,
          layoutBuilder: (current, previous) => Stack(
            alignment: AlignmentDirectional.centerStart,
            children: [...previous, ?current],
          ),
          child: Text(
            under,
            key: ValueKey(under),
            maxLines: 1,
            softWrap: false,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(
              fontSize: FontSizes.s,
              height: 1.25,
              color: palette.ink3,
            ),
          ),
        ),
      ],
    );
  }
}

/// An open decision's pages (the decisions page's `.pd-track`): the
/// question's, then one for each option, which a swipe goes between,
/// following the finger, then settling on the page it leaves you nearest
/// (motion.md's phone row); a tap on an option on the question's page, or
/// on a dot, glides there. The dots under them say where you are, and the
/// foot under those changes with the page. On an option's page, the
/// system's Back glides to the question's, as its dot does, and on the
/// question's it leaves (navigation.md, *Escape goes up one level*); once
/// its agent settles it, as the pages fade out, Back leaves from any.
class _Pages extends HookConsumerWidget {
  const _Pages({super.key, required this.decision, required this.view});

  final Decision decision;
  final DecisionView view;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final motion = Motion.of(context);
    final options = view.options;
    final captures = watchCaptures(context, ref, decision.id, view);
    final controller = usePageController();
    final page = useState(0);
    useEffect(() {
      void moved() {
        final at = controller.page?.round() ?? 0;
        if (at != page.value) page.value = at;
      }

      controller.addListener(moved);
      return () => controller.removeListener(moved);
    }, [controller]);
    void go(int to) {
      if (!controller.hasClients) return;
      if (motion.medium == Duration.zero) {
        controller.jumpToPage(to);
      } else {
        unawaited(
          controller.animateToPage(
            to,
            duration: motion.medium,
            curve: Motion.curve,
          ),
        );
      }
    }

    // Asked to bring its thread's newest reply into sight (A236), it goes
    // to the question's page, whose foot its thread holds.
    ref.listen(
      footAsksProvider.select((asks) => asks[decisionThread(decision.id)]),
      (_, asked) {
        if (asked != null) go(0);
      },
    );
    final at = page.value.clamp(0, options.length);
    final settled = ref.watch(
      decisionsProvider.select(
        (decisions) => _showsSettled(
          decisions.value
              ?.where((each) => each.id == decision.id)
              .firstOrNull
              ?.state,
        ),
      ),
    );
    return PopScope(
      canPop: at == 0 || settled,
      onPopInvokedWithResult: (popped, _) {
        if (!popped) go(0);
      },
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Expanded(
            child: PageView(
              controller: controller,
              physics: _Settling(instant: motion.medium == Duration.zero),
              children: [
                _QuestionPage(
                  key: const ValueKey('q'),
                  decision: decision,
                  view: view,
                  onOption: (index) => go(index + 1),
                ),
                for (final option in options)
                  _OptionPage(
                    key: ValueKey(option.id),
                    decision: decision,
                    view: view,
                    option: option,
                    read: captures.read,
                    parts: captures.parts,
                    shown: captures.shown,
                    shape: captures.shape,
                  ),
              ],
            ),
          ),
          if (options.isNotEmpty) _Dots(options: options, at: at, onTap: go),
          _Foot(
            decision: decision,
            view: view,
            option: at == 0 ? null : options[at - 1],
          ),
        ],
      ),
    );
  }
}

/// The pages' physics: a swipe let go settles on its page on a spring that
/// comes to rest within motion.md's limit, and at once under reduced motion.
/// The platform's own under it keeps the first and the last pages from
/// going past the edge.
class _Settling extends ScrollPhysics {
  const _Settling({required this.instant, super.parent});

  final bool instant;

  @override
  _Settling applyTo(ScrollPhysics? ancestor) =>
      _Settling(instant: instant, parent: buildParent(ancestor));

  /// Critically damped: about 250 ms to rest across a page, or a few at
  /// once.
  @override
  SpringDescription get spring => instant
      ? const SpringDescription(mass: 1, stiffness: 1e6, damping: 2e3)
      : const SpringDescription(mass: 1, stiffness: 1100, damping: 66);
}

/// The question (`.pd-q`), on the question's page and over the settled
/// decision.
class _Question extends StatelessWidget {
  const _Question(this.question);

  final String question;

  @override
  Widget build(BuildContext context) => MessageLine(
    question,
    style: TextStyle(
      fontSize: 20,
      fontWeight: FontWeight.w600,
      height: 1.3,
      color: Palette.of(context).ink,
    ),
  );
}

/// The question's page (the decisions page's phone, The question): the
/// question, its context, its options in brief, the recommended one tagged,
/// each of which glides to its page, and the thread under them. Over them,
/// what you answered as the screen passed on to it, and while it waits on
/// its agent with your answer, that band; your answer's option then says
/// so, ticked, and the others are quiet, with no way to choose (design
/// page 2's round 2, the phone's You answer and Answered, opened again).
class _QuestionPage extends HookConsumerWidget {
  const _QuestionPage({
    super.key,
    required this.decision,
    required this.view,
    required this.onOption,
  });

  final Decision decision;
  final DecisionView view;

  /// Goes to the page of the option at an index.
  final ValueChanged<int> onOption;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final palette = Palette.of(context);
    final about = view.context;
    final answer = latestAnswer(view);
    final now = useTime(
      ref.watch(clockProvider),
      (now) => answer == null ? null : answeredWhenChanges(answer.at, now),
    );
    final passed = ref.watch(passedOnProvider);
    final agent = ref.watch(agentNameProvider(decision.chat));
    final ask = footAskOf(ref, decisionThread(decision.id));
    // At its foot, its thread's, which stands well clear of its box (L94),
    // it follows what comes in (L69), and goes there as you ask its newest
    // reply into sight (A236).
    return FollowsFoot(
      entries: view.thread.length,
      calls: callsIn(view),
      toFoot: ask.toFoot,
      onToFoot: ask.onToFoot,
      padding: const EdgeInsets.fromLTRB(16, 6, 16, 18),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        spacing: 12,
        children: [
          if (passed != null && passed.to == decision.id)
            _AnswerBand(
              '${passed.answered.codeLabel} answered with ${passed.answer}, '
              'and it waits '
              // With its page's notes, for Send notes (S136).
              '${passed.withNotes ? 'for Send notes' : 'on ${ref.watch(agentNameProvider(passed.answered.chat))}'}.',
            ),
          if (decision.locked)
            _AnswerBand(switch (decision.answered!) {
              _ when decision.kind == DecisionKind.check =>
                'You ${decision.checkAnswer.youGave}, so it waits on $agent '
                    'until it settles it or replies.',
              [] =>
                'You answered none. Its options are locked until $agent '
                    'replies.',
              final options =>
                'You answered ${answerOf(decision)} · '
                    '${[for (final option in options) option.title].join(', ')}. '
                    'Its options are locked until $agent replies.',
            }),
          _Question(view.question),
          if (about.isNotEmpty)
            DefaultTextStyle.merge(
              style: TextStyle(fontSize: 15, height: 1.5, color: palette.ink2),
              child: DecisionText(about, code: view.codeIn('ctx')),
            ),
          for (final (index, option) in view.options.indexed)
            _OptionBrief(
              option: option,
              captures: _capturesOf(view, option),
              yours:
                  answer != null &&
                      answer.options.any(
                        (each) => each.toLowerCase() == option.id.toLowerCase(),
                      )
                  ? 'Your answer, ${answeredWhen(answer.at, now)}'
                  : null,
              locked: decision.locked,
              onTap: () => onOption(index),
            ),
          DecisionThread(decision: decision, view: view, write: false),
        ],
      ),
    );
  }
}

/// A line over the question for your answer (round 2's `.dband.ans`): what
/// you answered as the screen passed on to this one, or your answer it
/// waits on its agent with.
class _AnswerBand extends StatelessWidget {
  const _AnswerBand(this.words);

  final String words;

  @override
  Widget build(BuildContext context) {
    final palette = Palette.of(context);
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
      decoration: ControlDecoration(color: palette.hoverRaised),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        spacing: 8,
        children: [
          Padding(
            padding: const EdgeInsets.only(top: 1),
            child: Glyph(Glyphs.check, size: 14, color: palette.ink3),
          ),
          Expanded(
            child: Text(
              words,
              style: TextStyle(
                fontSize: FontSizes.s,
                height: 1.35,
                color: palette.ink2,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// How many captures [option] has in [view].
int _capturesOf(DecisionView view, DecisionBlock option) => view.captures
    .where((name) => Capture.of(name)?.option == option.id.toLowerCase())
    .length;

/// An option in brief, on the question's page (`.pd-o`): its letter or
/// number, its title, and whether it is recommended and how many captures
/// it has, under it; a tap glides to its page. Your latest answer's says
/// so in place of its captures; while your answer locks the options, it
/// is ticked in place of the chevron, and the others' titles are quiet,
/// with none (design page 2's round 2, Answered, opened again).
class _OptionBrief extends StatelessWidget {
  const _OptionBrief({
    required this.option,
    required this.captures,
    required this.yours,
    required this.locked,
    required this.onTap,
  });

  final DecisionBlock option;
  final int captures;

  /// What it says when your latest answer is of it, as `Your answer, at
  /// 14:41`; null otherwise.
  final String? yours;

  final bool locked;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final palette = Palette.of(context);
    final yours = this.yours;
    final has = [
      if (option.recommended) 'Recommended',
      if (yours != null)
        yours
      else if (captures > 0)
        '$captures ${captures == 1 ? 'capture' : 'captures'}',
    ].join(' · ');
    return Semantics(
      button: true,
      child: MouseRegion(
        cursor: SystemMouseCursors.click,
        child: Unselected(
          joins: true,
          child: GestureDetector(
            behavior: HitTestBehavior.opaque,
            onTap: onTap,
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
              decoration: BoxDecoration(
                color: palette.surface,
                borderRadius: BorderRadius.circular(Radii.card),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                spacing: 3,
                children: [
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.baseline,
                    textBaseline: TextBaseline.alphabetic,
                    children: [
                      SizedBox(
                        width: 20,
                        child: Text(
                          option.id,
                          style: TextStyle(
                            fontFamily: Fonts.mono,
                            fontSize: 13,
                            fontWeight: FontWeight.w600,
                            height: 1.4,
                            color: palette.ink2,
                          ),
                        ),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: MessageLine(
                          option.title ?? '',
                          style: TextStyle(
                            fontSize: 15,
                            fontWeight: FontWeight.w600,
                            color: locked && yours == null
                                ? palette.ink3
                                : palette.ink,
                          ),
                        ),
                      ),
                      if (!locked || yours != null) ...[
                        const SizedBox(width: 10),
                        Glyph(
                          locked ? Glyphs.check : Glyphs.chevronRight,
                          size: 16,
                          color: palette.ink4,
                        ),
                      ],
                    ],
                  ),
                  if (has.isNotEmpty)
                    Padding(
                      padding: const EdgeInsets.only(left: 30),
                      child: Text(
                        has,
                        style: TextStyle(fontSize: 13.5, color: palette.ink3),
                      ),
                    ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// An option's page (the decisions page's phone, Option A and Option B):
/// its capture at the bar's choice, as large as fits, with the capture bar
/// under it, which switches every option's at once and stays as you left
/// it from page to page; then its letter or number and its title,
/// Recommended when it is, and its words. With no captures, it has no
/// capture or bar. Words too long for the page scroll under the capture,
/// which keeps at least [_OptionLayout.least] of its height.
class _OptionPage extends StatelessWidget {
  const _OptionPage({
    super.key,
    required this.decision,
    required this.view,
    required this.option,
    required this.read,
    required this.parts,
    required this.shown,
    required this.shape,
  });

  final Decision decision;
  final DecisionView view;
  final DecisionBlock option;

  /// The decision's captures, read, by name.
  final Map<String, Uint8List?> read;
  final CaptureParts parts;

  /// What the bar shows of the captures, null with none.
  final CaptureShown? shown;

  /// The shape of a capture the agent didn't make, or one not read yet.
  final Size shape;

  @override
  Widget build(BuildContext context) {
    final palette = Palette.of(context);
    final words = Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: 12,
      children: [
        Wrap(
          spacing: 10,
          runSpacing: 4,
          crossAxisAlignment: WrapCrossAlignment.center,
          children: [
            Text(
              option.id,
              style: TextStyle(
                fontFamily: Fonts.mono,
                fontSize: 14,
                fontWeight: FontWeight.w600,
                color: palette.ink2,
              ),
            ),
            MessageLine(
              option.title ?? '',
              style: TextStyle(
                fontSize: 17,
                fontWeight: FontWeight.w600,
                color: palette.ink,
              ),
            ),
            if (option.recommended) const Recommended(),
          ],
        ),
        if (option.text.isNotEmpty)
          DefaultTextStyle.merge(
            style: TextStyle(fontSize: 14.5, height: 1.45, color: palette.ink2),
            child: DecisionText(option.text, code: view.codeIn(option.id)),
          ),
      ],
    );
    const padding = EdgeInsets.fromLTRB(16, 6, 16, 10);
    final shown = this.shown;
    if (shown == null) {
      return GlideScrollView(
        bars: BarsAt.head,
        scrollbar: true,
        padding: padding,
        child: words,
      );
    }
    final capture = shown.nameOf(option.id);
    return Padding(
      padding: padding,
      child: CustomMultiChildLayout(
        delegate: _OptionLayout(),
        children: [
          LayoutId(
            id: _OptionPart.capture,
            child: CaptureWell(
              name: view.captures.contains(capture) ? capture : null,
              label:
                  '${option.id}, ${shown.state}, ${shown.width}, '
                  '${shown.theme}',
              bytes: read[capture],
              read: view.capturesReading,
              shape: shape,
              // A picture alone in the page, a box (look.md, *Corners*).
              radius: Radii.card,
            ),
          ),
          LayoutId(
            id: _OptionPart.bar,
            child: CaptureBar(id: decision.id, parts: parts, shown: shown),
          ),
          LayoutId(
            id: _OptionPart.words,
            child: GlideScrollView(
              bars: BarsAt.head,
              scrollbar: true,
              child: words,
            ),
          ),
        ],
      ),
    );
  }
}

/// An option's page's parts, as [_OptionLayout] lays them.
enum _OptionPart { capture, bar, words }

/// An option's page laid out as the page draws it (`.pd-cap`, `.pd-ot`,
/// `.pd-od`): the capture at the top, in its middle, as large as the room
/// the bar and the words leave it; the bar 8 under it, in its middle; the
/// words 12 under that. The words take what they need, leaving the capture
/// at least [least] tall, and scroll past that.
class _OptionLayout extends MultiChildLayoutDelegate {
  /// The capture's least height.
  static const least = 160.0;

  @override
  void performLayout(Size size) {
    final across = BoxConstraints(maxWidth: size.width);
    final bar = layoutChild(_OptionPart.bar, across);
    const gaps = 8.0 + 12.0;
    final words = layoutChild(
      _OptionPart.words,
      across.copyWith(
        maxHeight: math.max(0, size.height - bar.height - gaps - least),
      ),
    );
    final capture = layoutChild(
      _OptionPart.capture,
      across.copyWith(
        maxHeight: math.max(0, size.height - bar.height - gaps - words.height),
      ),
    );
    positionChild(
      _OptionPart.capture,
      Offset((size.width - capture.width) / 2, 0),
    );
    final barTop = capture.height + 8;
    positionChild(
      _OptionPart.bar,
      Offset((size.width - bar.width) / 2, barTop),
    );
    positionChild(_OptionPart.words, Offset(0, barTop + bar.height + 12));
  }

  @override
  bool shouldRelayout(_OptionLayout oldDelegate) => false;
}

/// The dots under the pages (`.pd-dots`): one for the question's page and
/// one for each option's, the one you're on darker, each a way to its
/// page.
class _Dots extends StatelessWidget {
  const _Dots({required this.options, required this.at, required this.onTap});

  final List<DecisionBlock> options;

  /// The page you're on.
  final int at;

  final ValueChanged<int> onTap;

  @override
  Widget build(BuildContext context) {
    final palette = Palette.of(context);
    return Row(
      mainAxisAlignment: MainAxisAlignment.center,
      children: [
        for (var page = 0; page <= options.length; page++)
          Semantics(
            button: true,
            selected: page == at,
            label: page == 0
                ? 'The question'
                : 'Option ${options[page - 1].id}',
            excludeSemantics: true,
            child: Unselected(
              child: GestureDetector(
                behavior: HitTestBehavior.opaque,
                onTap: () => onTap(page),
                // Each dot's 7 px, 7 apart, with the row's room above and
                // under it, as its own to tap.
                child: SizedBox(
                  width: 14,
                  height: 19,
                  child: Center(
                    child: Padding(
                      padding: const EdgeInsets.only(bottom: 4),
                      child: StateFade(
                        on: page == at,
                        builder: (context, t, _) => Container(
                          width: 7,
                          height: 7,
                          decoration: BoxDecoration(
                            shape: BoxShape.circle,
                            color: Color.lerp(palette.line2, palette.ink2, t),
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ),
      ],
    );
  }
}

/// The foot under the pages (`.pd-foot`): on the question's page, the
/// field, with Done under it for a check; on an option's, Choose, or of
/// several, its tick and, once one is ticked, Answer. It cross-fades as
/// the page changes, and its height glides to what comes (motion.md).
class _Foot extends StatelessWidget {
  const _Foot({required this.decision, required this.view, this.option});

  final Decision decision;
  final DecisionView view;

  /// The option whose page shows; null for the question's.
  final DecisionBlock? option;

  @override
  Widget build(BuildContext context) {
    final palette = Palette.of(context);
    final motion = Motion.of(context);
    // Your answer locks the options until its agent replies: each page's
    // foot is the field then, for a note (design page 2's round 2).
    final option = decision.locked ? null : this.option;
    final Widget content = switch (option) {
      null => _QuestionFoot(decision: decision, view: view),
      final option when decision.kind == DecisionKind.several => _TickFoot(
        decision: decision,
        view: view,
        option: option,
      ),
      final option => _Choose(decision: decision, view: view, option: option),
    };
    return Container(
      padding: const EdgeInsets.fromLTRB(12, 10, 12, 12),
      decoration: BoxDecoration(
        color: palette.page,
        border: Border(top: BorderSide(color: palette.line)),
      ),
      child: GlideSize(
        alignment: Alignment.topCenter,
        child: AnimatedSwitcher(
          duration: motion.short,
          switchInCurve: Motion.curve,
          switchOutCurve: Motion.reverseCurve,
          layoutBuilder: (current, previous) => Stack(
            alignment: Alignment.topCenter,
            children: [...previous, ?current],
          ),
          child: KeyedSubtree(key: ValueKey(option?.id ?? 'q'), child: content),
        ),
      ),
    );
  }
}

/// The question's page's foot: the decision's field, where what you write
/// goes as a note on the question, with Send (the decisions page's phone,
/// The question, How it behaves 3), and Done under it for a check; why the
/// last you gave didn't go under the field, as on the desktop.
class _QuestionFoot extends HookConsumerWidget {
  const _QuestionFoot({required this.decision, required this.view});

  final Decision decision;
  final DecisionView view;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final id = decision.id;
    final notifier = ref.read(decisionFieldProvider(id).notifier);
    final refusal = ref.watch(
      decisionFieldProvider(id).select((field) => field.refusal),
    );
    final focus = useFocusNode();
    useKeysWhenAsked(context, ref, id, focus);
    // Only your words go from here, as a note on the question: the phone
    // answers on the sheet, so what an answer that didn't go left picked
    // stays out of it, and Send with none sends nothing, where the
    // desktop's field would answer none. The keyboard goes as it does, as
    // the composer's Send puts it away (phone.md, *Send puts the keyboard
    // away*; L129, L174).
    void send() {
      final field = ref.read(decisionFieldProvider(id));
      if (field.words.trim().isEmpty) return;
      if (field.picked.isNotEmpty) notifier.pickJust(const []);
      if (field.pin != 'q') notifier.pinTo('q');
      focus.unfocus();
      unawaited(notifier.give(decision, view));
    }

    // A check's one answer, Done or Approve, answers it, and once the
    // server takes it the field lets the keys go, closing the keyboard
    // (L174), and the screen passes on;
    // one it refuses stays, with why under the field, and one while another
    // answer is on its way sends nothing.
    Future<void> done() async {
      final container = ProviderScope.containerOf(context, listen: false);
      final navigator = Navigator.of(context);
      final answer = await notifier.give(decision, view, done: true);
      if (answer == null) return;
      if (context.mounted) focus.unfocus();
      _passOn(container, navigator, decision, answer);
    }

    final agent = ref.watch(agentNameProvider(decision.chat));
    // Your answer on its way reads as taken, and takes no other tap until
    // the server takes it or refuses it (L197).
    final going = ref.watch(
      answersGoingProvider.select((going) => going.containsKey(id)),
    );

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: 8,
      children: [
        // The decision's message box (A70), its words kept in its field.
        MessageBox(
          draft: decisionDraft(id),
          words: DecisionBoxWords(id),
          look: BoxLook.phone,
          focus: focus,
          hint: decision.locked ? 'Add a note for $agent' : 'Write a note',
          onEnter: send,
        ),
        if (refusal != null) _NotSent(refusal),
        // Given, while it waits with its page's notes too (S136).
        if (decision.kind == DecisionKind.check &&
            !decision.locked &&
            !decision.answerWaits)
          Button(
            label: decision.checkAnswer.word,
            look: ButtonLook.primary,
            wide: true,
            onPressed: going ? null : () => unawaited(done()),
          ),
      ],
    );
  }
}

/// Why what you last gave didn't go, as the desktop's field says it.
class _NotSent extends StatelessWidget {
  const _NotSent(this.reason);

  final String reason;

  @override
  Widget build(BuildContext context) => Text(
    'Not sent: $reason',
    style: TextStyle(
      fontSize: FontSizes.xs,
      height: 1.35,
      color: Palette.of(context).ink3,
    ),
  );
}

/// An option's page's foot, of one choice: Choose, which raises the answer
/// sheet with the option as your answer (the decisions page's phone,
/// Option A, How it behaves 3).
class _Choose extends StatelessWidget {
  const _Choose({
    required this.decision,
    required this.view,
    required this.option,
  });

  final Decision decision;
  final DecisionView view;
  final DecisionBlock option;

  @override
  Widget build(BuildContext context) => Popover(
    anchor: (context, toggle) => Button(
      label: 'Choose ${option.id}',
      look: ButtonLook.primary,
      wide: true,
      onPressed: toggle,
    ),
    panel: (context, close) => AnswerSheet(
      decision: decision,
      view: view,
      options: [option],
      close: close,
    ),
  );
}

/// An option's page's foot, of several choices: its tick, and once any
/// option is ticked, Answer beside it, which raises the answer sheet with
/// what you ticked (the decisions page's phone, Answer, How it behaves 2).
/// Answer opens in and folds away across the foot (motion.md).
class _TickFoot extends ConsumerWidget {
  const _TickFoot({
    required this.decision,
    required this.view,
    required this.option,
  });

  final Decision decision;
  final DecisionView view;
  final DecisionBlock option;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final id = decision.id;
    // Your answer that waits for Send notes shows as the ticks until you
    // tick again, and Answer comes once you do (L218).
    final own = ref.watch(phoneTicksProvider(id));
    final ticks = own ?? decision.waitingPicks ?? const [];
    final ticked = ticks.contains(option.id);
    return LayoutBuilder(
      builder: (context, room) => Row(
        children: [
          Expanded(
            child: Button(
              label: ticked ? 'Ticked' : 'Tick ${option.id}',
              glyph: ticked ? Glyphs.check : null,
              wide: true,
              onPressed: () => ref
                  .read(phoneTicksProvider(id).notifier)
                  .tick(decision, option.id),
            ),
          ),
          Fold(
            axis: Axis.horizontal,
            child: own == null || own.isEmpty
                ? null
                : Padding(
                    padding: const EdgeInsets.only(left: 8),
                    child: SizedBox(
                      width: (room.maxWidth - 8) / 2,
                      child: Popover(
                        anchor: (context, toggle) => Button(
                          label: 'Answer',
                          look: ButtonLook.primary,
                          wide: true,
                          onPressed: toggle,
                        ),
                        panel: (context, close) => Consumer(
                          builder: (context, ref, _) {
                            final ticks =
                                ref.watch(phoneTicksProvider(id)) ?? const [];
                            return AnswerSheet(
                              decision: decision,
                              view: view,
                              options: [
                                for (final option in view.options)
                                  if (ticks.contains(option.id)) option,
                              ],
                              close: close,
                            );
                          },
                        ),
                      ),
                    ),
                  ),
          ),
        ],
      ),
    );
  }
}

/// The answer sheet (the decisions page's phone, Answer: `.psheet`): what
/// you picked, or ticked, the decision's field for a note with it, Answer,
/// which sends both, and Back to the options. It rises from the screen's
/// foot over the scrim and goes back down as it closes, on Back to the
/// options, a swipe down, a tap outside it or Back. Given less room than it
/// needs, as over the keyboard, what you picked and your note scroll, and
/// Answer and Back stay in sight under them. Answer closes it once the
/// server takes the answer, and the decision's screen passes on
/// ([_passOn]); one it refuses stays, with why under the field, as
/// on the desktop. What it answers goes into the decision's field
/// only as you answer, so that closed without an answer, it leaves nothing
/// picked there, and the question's page sends a note.
class AnswerSheet extends HookConsumerWidget {
  const AnswerSheet({
    super.key,
    required this.decision,
    required this.view,
    required this.options,
    required this.close,
  });

  final Decision decision;
  final DecisionView view;

  /// What it answers with, in the decision's order.
  final List<DecisionBlock> options;

  final VoidCallback close;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final palette = Palette.of(context);
    final id = decision.id;
    final refusal = ref.watch(
      decisionFieldProvider(id).select((field) => field.refusal),
    );
    final notifier = ref.read(decisionFieldProvider(id).notifier);
    final focus = useFocusNode();
    // Your answer on its way reads as taken, and takes no other tap until
    // the server takes it or refuses it (L197).
    final going = ref.watch(
      answersGoingProvider.select((going) => going.containsKey(id)),
    );
    Future<void> answer() async {
      if (ref.read(answersGoingProvider).containsKey(id)) return;
      // The field picks just what it answers, whatever an answer that
      // didn't go, or one that waits for Send notes, left picked.
      notifier.pickJust([for (final option in options) option.id]);
      // What it ticked is unticked once the answer goes, and the screen
      // passes on, though the sheet closed meanwhile.
      final container = ProviderScope.containerOf(context, listen: false);
      final navigator = Navigator.of(context);
      final answer = await notifier.give(decision, view);
      if (answer != null) {
        container.read(phoneTicksProvider(id).notifier).clear();
      }
      if (context.mounted && answer != null) close();
      if (answer != null) _passOn(container, navigator, decision, answer);
    }

    final gives = going ? null : () => unawaited(answer());
    final pick = TextStyle(
      fontSize: 16,
      fontWeight: FontWeight.w600,
      color: palette.ink,
    );
    return BoxPlace(
      // The sheet at its most is its box's place, half of which the
      // box grows to with the caret (polish.md, *4*).
      child: Container(
        padding: EdgeInsets.fromLTRB(
          16,
          18,
          16,
          16 + MediaQuery.paddingOf(context).bottom,
        ),
        decoration: BoxDecoration(
          color: palette.surface,
          borderRadius: const BorderRadius.vertical(
            top: Radius.circular(Radii.sheet),
          ),
          boxShadow: Shadows.float(Theme.of(context).brightness),
        ),
        // What you picked and your note scroll when the sheet has less room
        // than they need, as over the keyboard, and the refusal, Answer and
        // Back stay under them, in sight.
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          spacing: 12,
          children: [
            Flexible(
              child: SheetFade(
                child: GlideScrollView(
                  bars: BarsAt.foot,
                  controller: Popover.scrollOf(context),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    spacing: 12,
                    children: [
                      Text(
                        'YOUR ANSWER',
                        style: TextStyle(
                          fontSize: 13,
                          fontWeight: FontWeight.w600,
                          letterSpacing: .06 * 13,
                          color: palette.ink3,
                        ),
                      ),
                      for (final option in options)
                        Row(
                          spacing: 10,
                          children: [
                            Text(
                              option.id,
                              style: TextStyle(
                                fontFamily: Fonts.mono,
                                fontSize: 14,
                                fontWeight: FontWeight.w600,
                                color: palette.ink2,
                              ),
                            ),
                            Expanded(
                              child: MessageLine(
                                option.title ?? '',
                                style: pick,
                              ),
                            ),
                          ],
                        ),
                      MessageBox(
                        draft: decisionDraft(id),
                        words: DecisionBoxWords(id),
                        look: BoxLook.phone,
                        ground: palette.page,
                        send: BoxSend.none,
                        focus: focus,
                        hint: 'Write a note',
                        onEnter: gives,
                      ),
                    ],
                  ),
                ),
              ),
            ),
            if (refusal != null) _NotSent(refusal),
            Button(
              label: 'Answer',
              look: ButtonLook.primary,
              wide: true,
              onPressed: gives,
            ),
            Center(
              child: Button(
                label: 'Back to the options',
                look: ButtonLook.ghost,
                onPressed: close,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// A settled or built decision on the phone (the decisions page's phone,
/// Answered): how it was settled, its question, and its thread, where its
/// agent's reply comes under your answer.
class _Answered extends ConsumerWidget {
  const _Answered({super.key, required this.decision, required this.view});

  final Decision decision;
  final DecisionView view;

  // At its foot, its thread's, it follows what comes in (L69), and goes
  // there as you ask its newest reply into sight (A236).
  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final ask = footAskOf(ref, decisionThread(decision.id));
    return FollowsFoot(
      entries: view.thread.length,
      calls: callsIn(view),
      toFoot: ask.toFoot,
      onToFoot: ask.onToFoot,
      padding: const EdgeInsets.fromLTRB(16, 6, 16, 12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        spacing: 14,
        children: [
          _SettledBand(decision: decision, view: view),
          _Question(view.question),
          DecisionThread(decision: decision, view: view, write: false),
        ],
      ),
    );
  }
}

/// How a decision was settled (the decisions page's `.dband`, on the phone):
/// on which options, by their titles, a check's Done, and once built, by
/// how many commits; or that its agent withdrew it, with its reason under
/// it (S83).
class _SettledBand extends StatelessWidget {
  const _SettledBand({required this.decision, required this.view});

  final Decision decision;
  final DecisionView view;

  @override
  Widget build(BuildContext context) {
    final palette = Palette.of(context);
    final settle = view.settle;
    final chosen = [
      if (settle != null)
        for (final option in view.options)
          if (settle.options.any(
            (each) => each.toLowerCase() == option.id.toLowerCase(),
          ))
            option,
    ];
    final settled = switch ((decision.kind, settle)) {
      (DecisionKind.check, _) => decision.checkAnswer.given,
      (_, null) => 'Settled',
      _ when chosen.isEmpty => 'Settled on none',
      _ =>
        'Settled on ${[for (final option in chosen) option.id].join(', ')} · '
            '${[for (final option in chosen) option.title ?? ''].join(', ')}',
    };
    final commits = view.commits.length;
    final withdrawn = decision.state == DecisionState.withdrawn;
    final reason = withdrawnReasonOf(decision, view);
    final words = switch (decision.state) {
      DecisionState.built =>
        '$settled, built by $commits ${commits == 1 ? 'commit' : 'commits'}',
      DecisionState.withdrawn when reason == null => 'Withdrawn with its page',
      DecisionState.withdrawn => 'Withdrawn',
      _ => settled,
    };
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
      decoration: ControlDecoration(
        color: withdrawn ? palette.hoverRaised : palette.positiveSoft,
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        spacing: 8,
        children: [
          Padding(
            padding: const EdgeInsets.only(top: 1),
            child: withdrawn
                ? Glyph(Glyphs.close, size: 14, color: palette.ink3)
                : Glyph(Glyphs.check, size: 14, color: palette.positive),
          ),
          Expanded(
            child: DefaultTextStyle.merge(
              style: TextStyle(
                fontSize: FontSizes.s,
                height: 1.35,
                color: withdrawn ? palette.ink2 : palette.ink,
              ),
              child: reason == null
                  ? Text(words)
                  : Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      spacing: 2,
                      children: [Text(words), DecisionText(reason)],
                    ),
            ),
          ),
        ],
      ),
    );
  }
}
