import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart' show Clipboard, ClipboardData;
import 'package:flutter_hooks/flutter_hooks.dart';
import 'package:hooks_riverpod/hooks_riverpod.dart';

import '../backend/backend.dart';
import '../model/chat.dart';
import '../model/decision.dart';
import '../shell/box_first.dart';
import '../shell/decision_seen.dart';
import '../shell/decision_view.dart';
import '../shell/mentions.dart';
import '../shell/decisions_state.dart';
import '../shell/keys_place.dart' show keysPlaceProvider;
import '../shell/phone_line.dart';
import '../theme/motion.dart';
import '../theme/palette.dart';
import '../theme/text_size.dart';
import '../theme/tokens.dart';
import '../widgets/buttons.dart';
import '../widgets/fold.dart';
import '../widgets/glyph.dart';
import '../widgets/head_link.dart';
import '../widgets/least_height.dart';
import '../widgets/middle_cut.dart' show lineWidthOf;
import '../widgets/popover.dart';
import '../widgets/over_keyboard.dart';
import '../widgets/state_fade.dart';
import '../widgets/touch_target.dart';
import '../widgets/width_builder.dart';
import '../widgets/whole_line.dart';
import 'app_bar.dart';
import 'phone_page.dart' show PhoneRoute;
import '../widgets/unselected.dart';
import '../shell/read_selection.dart';

/// A decision on the phone, pushed over what opened it (the decisions
/// page's phone; decisions-app.md, A39's answers): the one view of it
/// ([DecisionPane]), in the phone's frame (A434). Its app bar has ←, its
/// code and topic, and its chat and where it stands under them, muted; under
/// it, the view's pages, which you swipe between ([_Pages]). While it shows,
/// its replies and its version are seen, so that none calls you as you read
/// it, but not as it slides out; what a patch changed since you last looked
/// stays marked until you leave, as in the panel. Once the server takes your
/// answer, it passes on to the next one on you where you opened it, or with
/// none, goes back to the screen it came from ([_passOn]).
class DecisionScreen extends HookConsumerWidget {
  const DecisionScreen({super.key, required this.id});

  final DecisionId id;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final decision = ref.watch(
      decisionsProvider.select(
        (decisions) =>
            decisions.value?.where((each) => each.id == id).firstOrNull,
      ),
    );
    // The newest version you had seen as it opened, once the window knows,
    // kept while it shows.
    final seenAtOpen = useRef<int?>(null);
    seenAtOpen.value ??= decision?.seenVersion;
    // Once Back takes it off, it sees nothing as it slides out.
    final showing = PanelHere.showsIn(context);
    final drawn = useDrawnAlone(ref, id);
    useDecisionSeen(ref, id, showing: showing && drawn);
    // The name of the chat that lists its agent's, read alone, so that no
    // other news of it builds the decision (A547).
    final listedAs = ref.watch(
      chatsProvider.select((chats) {
        final all = chats.value ?? const <Chat>[];
        final chat = all.where((each) => each.id == decision?.chat).firstOrNull;
        return chat == null ? null : listedChatOf(chat, all).name;
      }),
    );
    // Whether its box takes all the room the keyboard leaves.
    final givesAll = useValueNotifier(false);
    final boxHasAll = useValueListenable(givesAll);
    // An @ in its words and its thread names its chat, then its team, first.
    final screen = OverKeyboard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          // Out of sight, as it stood, while its box takes all the room the
          // keyboard leaves (phone.md; A418).
          Fold(
            slides: true,
            keeps: true,
            child: boxHasAll
                ? null
                : _DecisionBar(decision: decision, chat: listedAs),
          ),
          Expanded(
            child: BoxFirst(
              givesAll: givesAll,
              child: ReadSelection(
                chat: decision?.chat,
                child: DecisionPane(
                  id: id,
                  bar: false,
                  seenAtOpen: seenAtOpen.value,
                  pager: _Pages.new,
                  whenGiven: (decision) {
                    final container = ProviderScope.containerOf(
                      context,
                      listen: false,
                    );
                    final navigator = Navigator.of(context);
                    final screen = ModalRoute.of(context);
                    return (answer, {required leaves}) => _passOn(
                      container,
                      navigator,
                      screen,
                      decision,
                      answer,
                      leaves: leaves,
                    );
                  },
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

class _DecisionBar extends ConsumerWidget {
  const _DecisionBar({required this.decision, required this.chat});

  final Decision? decision;
  final String? chat;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    // ← leaves from any page. The system's Back goes from an option to
    // the question first (navigation.md, *Escape goes up one level; ‹ leaves*).
    void back() => PhoneRoute.of(context).leave();
    final decision = this.decision;
    if (decision == null) {
      return PhoneAppBar(onBack: back, title: const ScreenHeadLines.unnamed());
    }
    final head = DecisionHead.of(
      context,
      ref,
      decision,
      view: ref.watch(
        decisionViewProvider(decision.id).select((view) => view.value),
      ),
    );
    return WidthBuilder(
      builder: (context, width) {
        // Built in stays beside the version when the topic can give way.
        // At the cap, let the gaps close up to keep the code and Built in.
        final atCap =
            head.builtIn != null &&
            TextSize.times(context, FontSizes.xs) >= TextSize.most;
        var folded = false;
        var spacing = PhoneAppBar.gap;
        var titleSpacing = DecisionHeadMarks.gap;
        if (atCap) {
          final betweenButtons =
              width -
              PhoneAppBar.insetWithBack.horizontal -
              2 * IconButtonGhost.sideOf(small: false);
          final spare =
              betweenButtons -
              _Title.shortestNameWidth(context, head) -
              DecisionHeadMarks.widthWithoutGap(context, head) -
              DecisionHeadMarks.gap;
          // Keep a space between the version and Built in, and another
          // between the topic and the marks while both stay in the head.
          const leastTitleGap = DecisionHeadMarks.gap / 2;
          folded = spare < leastTitleGap;
          if (!folded) {
            titleSpacing = (spare / 2).clamp(
              leastTitleGap,
              DecisionHeadMarks.gap,
            );
            spacing = math.min(PhoneAppBar.gap, spare - titleSpacing);
          }
        }
        return PhoneAppBar(
          onBack: back,
          spacing: spacing,
          title: _Title(
            decision: decision,
            chat: chat,
            head: head,
            builtInMore: folded,
            keepMarksWhole: atCap && !folded,
            spacing: titleSpacing,
          ),
          actions: [_More(decision: decision, folded: folded ? head : null)],
        );
      },
    );
  }
}

/// ⋮ at the end of a decision's app bar (design page 23, The phone;
/// navigation.md, *Doors, menus and keys*): its menu, as the phone's sheet,
/// holds History, which shows its history on a screen of its own over it,
/// and Copy its id, which copies its id as its project knows it, as
/// `shell/p8`, as the desktop's header's two do.
class _More extends StatelessWidget {
  const _More({required this.decision, this.folded});

  final Decision decision;
  final DecisionHead? folded;

  @override
  Widget build(BuildContext context) => Popover(
    toEnd: true,
    anchor: (context, toggle) => IconButtonGhost(
      glyph: Glyphs.more,
      label: 'More',
      small: false,
      onPressed: toggle,
    ),
    // Its own reads, as it stands though the decision goes ([Popover]).
    panel: (context, close) => Consumer(
      builder: (context, ref, _) => MenuPanel(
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
              ref.read(sidePanelProvider.notifier).history();
            },
          ),
          if (folded?.builtIn case final built?)
            MenuItem(
              glyph: Glyphs.commit,
              label: built,
              onTap: () {
                close();
                folded?.onBuiltIn?.call();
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
    ),
  );
}

/// Passes on from [answered]'s screen in [navigator], the one it shows in,
/// as you give it [answer], or once the server took it where it [leaves],
/// as the desktop's panel passes ([SidePanelNotifier.passOn]): the next one
/// slides in over it, with a line for what you answered; with none left, a
/// lone one too, it goes back to the screen it came from, with the slide ←
/// gives (the owner, 2026-11-20; L180). It goes from an option's page too,
/// but not once the screen no longer shows that decision, as after ←. What
/// stands over [screen], the screen's route, as its More's menu, closes
/// first, so that its slide shows. Whether it passed on (A425).
bool _passOn(
  ProviderContainer container,
  NavigatorState navigator,
  Route<Object?>? screen,
  Decision answered,
  String answer, {
  bool leaves = true,
}) {
  final passes =
      navigator.mounted &&
      container
          .read(sidePanelProvider.notifier)
          .passOn(answered, answer, leaves: leaves);
  if (passes && screen != null && screen.isActive && !screen.isCurrent) {
    navigator.popUntil((route) => route == screen);
  }
  return passes;
}

/// The app bar's words (`.ab-t`), the decision's head as the phone lays it
/// out ([DecisionHead]; A503): its code and topic, its version and what built
/// it; and under them, muted, the chat that lists its agent's and where it
/// stands, which cross-fades as that changes (motion.md, a small change of
/// state). One waiting on you says where it comes of those waiting on you in
/// its chat, newest first (L280), a page's questions counted once; one you
/// answered, whom it waits on (design page 2's round 2, the phone's You
/// answer), alone where that names the chat (L605).
class _Title extends ConsumerWidget {
  const _Title({
    required this.decision,
    required this.chat,
    required this.head,
    required this.builtInMore,
    required this.keepMarksWhole,
    required this.spacing,
  });

  final Decision decision;

  /// The name of the chat that lists its agent's, once the window has it.
  final String? chat;
  final DecisionHead head;
  final bool builtInMore;
  final bool keepMarksWhole;
  final double spacing;

  /// How much of the first line its version and what built it take at most.
  static const _marksShare = .7;

  static String _nameOf(DecisionHead head) => '${head.code} · ${head.topic}';

  static TextStyle _nameStyle(BuildContext context) => TextStyle(
    fontSize: 16,
    fontWeight: FontWeight.w600,
    height: 1.25,
    color: Palette.of(context).ink,
  );

  static double shortestNameWidth(BuildContext context, DecisionHead head) {
    final style = _nameStyle(context);
    final measuringStyle = MediaQuery.boldTextOf(context)
        ? style.copyWith(fontWeight: FontWeight.bold)
        : style;
    return math.min(
      lineWidthOf(context, _nameOf(head), style: measuringStyle),
      lineWidthOf(context, '${head.code} · …', style: measuringStyle),
    );
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final palette = Palette.of(context);
    final motion = Motion.of(context);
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
    // As the panel's pill says it, in the line it stands in: after its
    // chat, or whole where it waits on that chat's own agent, so the line
    // says its name once (L605); a member's names its coordinator's chat too.
    final under = switch (head.stands?.$1) {
      _ when at > 0 => [?chat, '$at of $of waiting on you'].join(' · '),
      final words? when words.endsWith(' on $chat') => words,
      final words? => [
        ?chat,
        words[0].toLowerCase() + words.substring(1).replaceAll(' · ', ', '),
      ].join(' · '),
      null => chat ?? '',
    };
    final named = Text(
      _nameOf(head),
      maxLines: 1,
      softWrap: false,
      overflow: TextOverflow.ellipsis,
      style: _nameStyle(context),
    );
    return ScreenHeadLines(
      useGap: TextSize.larger(context),
      // Its topic is cut first, as in the panel's head (L95); then, with the
      // phone's text larger, what built it, so that its code stands whole.
      title: LayoutBuilder(
        builder: (context, room) => Row(
          crossAxisAlignment: CrossAxisAlignment.baseline,
          textBaseline: TextBaseline.alphabetic,
          spacing: spacing,
          children: [
            Flexible(
              child: switch (head.onAsked) {
                // A control of touch as its version is, whose touch would
                // reach over its end otherwise.
                final asked? => TouchTarget(
                  child: HeadLink(
                    label: 'Where it was asked',
                    title: '${head.code} · ${head.topic}',
                    headingLevel: 1,
                    onPressed: asked,
                    child: named,
                  ),
                ),
                null => ScreenHeading(child: named),
              },
            ),
            ConstrainedBox(
              constraints: BoxConstraints(
                maxWidth: keepMarksWhole
                    ? math.max(0, room.maxWidth - spacing)
                    : room.maxWidth * _marksShare,
              ),
              child: DecisionHeadMarks(head, showBuiltIn: !builtInMore),
            ),
          ],
        ),
      ),
      under: AnimatedSwitcher(
        duration: motion.short,
        switchInCurve: Motion.curve,
        switchOutCurve: Motion.reverseCurve,
        layoutBuilder: (current, previous) => Stack(
          alignment: AlignmentDirectional.centerStart,
          children: [...previous, ?current],
        ),
        child: WholeLine(
          key: ValueKey(under),
          child: Text(
            under,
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
      ),
    );
  }
}

/// A decision's [pages] (the decisions page's `.pd-track`): the question's,
/// then one for each option, which a swipe goes between, following the
/// finger, then settling on the page it leaves you nearest (motion.md's
/// phone row); a tap on an option on the question's page, or on a dot,
/// glides there. The dots under them say where you are, and the foot under
/// those changes with the page. On an option's page, the system's Back
/// glides to the question's, as its dot does, and on the question's it
/// leaves (navigation.md, *Escape goes up one level*). They stay as its
/// agent closes it and as it reopens, the page you read where it was (A434).
/// They open on the question's, but on the first option you'd picked as the
/// window narrows while you write in the box: its page answers with it, your
/// words over it (A553).
class _Pages extends HookConsumerWidget {
  const _Pages(this.pages);

  final DecisionPages pages;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final motion = Motion.of(context);
    final options = pages.options;
    final controller = usePageController(
      initialPage: useMemoized(
        () =>
            ref
                .read(keysPlaceProvider)
                .waitsFor(decisionDraft(pages.decision.id))
            ? options.indexWhere((each) => pages.picked.contains(each.id)) + 1
            : 0,
      ),
    );
    final page = useState(controller.initialPage);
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

    // Asked to bring its thread's newest reply (A236) or its commits (A503)
    // into sight, it goes to the question's page, which holds them.
    final id = pages.decision.id;
    ref.listen(
      footAsksProvider.select(
        (asks) => (asks[decisionThread(id)], asks[decisionCommits(id)]),
      ),
      (_, asked) {
        if (asked != (null, null)) go(0);
      },
    );
    final at = page.value.clamp(0, options.length);
    final track = Expanded(
      // Over a keyboard that leaves its foot no more, as with the phone's
      // largest text, its dots go out of sight (A497).
      child: LeastHeight(
        least: options.isEmpty ? 0 : _Dots.height,
        alignment: Alignment.topCenter,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Expanded(
              child: PageView(
                controller: controller,
                physics: _Settling(instant: motion.medium == Duration.zero),
                children: [
                  for (var at = 0; at <= options.length; at++)
                    pages.page(at, go),
                ],
              ),
            ),
            if (options.isNotEmpty) _Dots(options: options, at: at, onTap: go),
          ],
        ),
      ),
    );
    final foot = pages.foot(at);
    return PopScope(
      canPop: at == 0,
      onPopInvokedWithResult: (popped, _) {
        if (!popped) go(0);
      },
      // Its foot takes no more than the keyboard leaves: its box shows the
      // lines that room holds and scrolls the rest (L647); with the phone's
      // text larger, the foot scrolls there, its buttons in reach (A497).
      child: LayoutBuilder(
        builder: (context, room) => Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            track,
            ConstrainedBox(
              constraints: BoxConstraints(maxHeight: room.maxHeight),
              child: TextSize.larger(context)
                  ? SingleChildScrollView(reverse: true, child: foot)
                  : foot,
            ),
          ],
        ),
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

/// The dots under the pages (`.pd-dots`): one for the question's page and
/// one for each option's, the one you're on darker, each a way to its
/// page.
class _Dots extends StatelessWidget {
  const _Dots({required this.options, required this.at, required this.onTap});

  final List<DecisionBlock> options;

  /// The page you're on.
  final int at;

  final ValueChanged<int> onTap;

  /// How tall they stand, with their room to tap.
  static const height = 19.0;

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
            onTap: () => onTap(page),
            excludeSemantics: true,
            child: Unselected(
              child: GestureDetector(
                behavior: HitTestBehavior.opaque,
                onTap: () => onTap(page),
                // Each dot's 7 px, 7 apart, with the row's room above and
                // under it, as its own to tap.
                child: SizedBox(
                  width: 14,
                  height: height,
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
