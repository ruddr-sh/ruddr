import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter_hooks/flutter_hooks.dart';
import 'package:hooks_riverpod/hooks_riverpod.dart';

import '../backend/backend.dart';
import '../model/box_draft.dart';
import '../model/page.dart' show PageId;
import '../model/project.dart' show ProjectId;
import '../model/pull_request.dart' show sameLogin;
import '../model/pull_standing.dart';
import '../model/review_github.dart' show ReviewTalkState;
import '../theme/form_factor.dart';
import '../theme/motion.dart';
import '../theme/palette.dart';
import '../theme/text_size.dart';
import '../theme/tokens.dart';
import '../widgets/buttons.dart';
import '../widgets/control.dart';
import '../widgets/floating.dart' show RouteTitle;
import '../widgets/fold.dart';
import '../widgets/github_face.dart';
import '../widgets/glide_size.dart';
import '../widgets/glyph.dart';
import '../widgets/middle_cut.dart' show lineWidthOf;
import '../widgets/none_found.dart';
import '../widgets/popover.dart';
import '../widgets/reported.dart';
import '../widgets/touch_target.dart';
import '../widgets/wheel_glide.dart' show GlideScrollView;
import '../widgets/whole_pixels.dart' show PixelBorder;
import '../widgets/width_builder.dart';
import 'ask_agent.dart' show AskRowMenu;
import 'composer.dart';
import 'decision_view.dart' show ChoiceMark;
import 'draft_sync.dart';
import 'find_field.dart';
import 'github_words.dart';
import 'kept_boxes.dart';
import 'on_its_way.dart';
import 'page_acts.dart';
import 'pages_state.dart' show agentPageProvider;
import 'project_prs.dart' show projectPullRequestsProvider;
import 'review_post.dart' show postedAsLabel;
import 'review_state.dart' show reviewShownProvider;
import 'review_steps.dart' show reviewEarlyProvider, reviewPullKeptProvider;
import 'time.dart';

// What you do to a pull request on GitHub, where each shows (A787; review.md,
// *A pull request's own actions stand where each shows*; design page 156): its
// state, a chip whose click changes it; Close, which asks first; and its
// reviewers, whom Ask for a review adds to. One piece each, for the review's
// bar and its Conversation, the phone's, and a row of the project's list. All
// of it goes by your click alone, as you, and only what GitHub lets you do is
// offered ([PullStanding.may]).

/// How the pull request [PullPlace] says stands on GitHub: a review's, from
/// before its files are in, as its row had it until then; or its row's in its
/// project's list. Null before the server read it, and from one that doesn't
/// say.
final pullStandingProvider = Provider.autoDispose
    .family<PullStanding?, PullPlace>(
      (ref, on) => switch (on) {
        PullOfReview(:final page) =>
          ref.watch(
                reviewShownProvider(
                  page,
                ).select((read) => read.value?.pullStanding),
              ) ??
              ref.watch(
                reviewEarlyProvider(page).select((of) => of?.pullStanding),
              ) ??
              ref.watch(
                reviewPullKeptProvider(
                  page,
                ).select((kept) => kept?.pull.standing),
              ),
        PullOfProject(:final project, :final number) => ref.watch(
          projectPullRequestsProvider(project).select(
            (read) => read.value?.rows
                .where((row) => row.number == number)
                .firstOrNull
                ?.standing,
          ),
        ),
      },
    );

/// Whose review of the pull request `$1` you can ask for, by the words `$2`:
/// whom GitHub suggests for none. GitHub is asked as its card opens and as you
/// type.
final pullPeopleProvider = FutureProvider.autoDispose
    .family<List<PullPerson>, (PullPlace, String)>(
      (ref, of) => ref.watch(backendProvider).pullPeople(of.$1, of.$2),
      retry: (_, _) => null,
    );

// ---- Its state.

/// How a state's chip is drawn: its glyph, its ink and its ground, in GitHub's
/// own colours (page 156's `.stc`).
typedef GitHubStateLook = ({GlyphData glyph, Color ink, Color ground});

/// How a pull request's [state] is drawn.
GitHubStateLook pullLookOf(PullState state, Palette palette) {
  Color over(Color colour, double share) =>
      Color.lerp(palette.page, colour, share)!;
  return switch (state) {
    PullState.open => (
      glyph: Glyphs.pullRequest,
      ink: palette.positive,
      ground: over(palette.positive, .15),
    ),
    PullState.draft => (
      glyph: Glyphs.pullDraft,
      ink: palette.ink2,
      ground: palette.hoverRaised,
    ),
    PullState.merged => (
      glyph: Glyphs.pullMerged,
      ink: palette.merged,
      ground: over(palette.merged, .16),
    ),
    PullState.closed => (
      glyph: Glyphs.pullClosed,
      ink: palette.negative,
      ground: palette.negativeSoft,
    ),
  };
}

/// How an issue's state is drawn, [open] or closed, by the glyph every issue has.
GitHubStateLook issueLookOf(Palette palette, {required bool open}) => (
  glyph: Glyphs.issue,
  ink: open ? palette.positive : palette.ink2,
  ground: open
      ? Color.lerp(palette.page, palette.positive, .15)!
      : palette.hoverRaised,
);

/// How large a pull request's state is drawn where it stands: its [height], its
/// [side], its [glyph], and its words' size, [type].
enum PullMarkSize {
  /// After its title at the head of its review, or of its screen.
  inHead(height: 22, side: 7, glyph: 13, type: 12),

  /// After the title of its review's card in the chat, and of its row in Work
  /// (page 158's `.rct .stc`).
  onCard(height: 19, side: 6, glyph: 11.5, type: 11.5),

  /// On its row's line in *Pull requests*, no taller than its words.
  inRow(height: 17, side: 7, glyph: 11, type: FontSizes.xs);

  const PullMarkSize({
    required this.height,
    required this.side,
    required this.glyph,
    required this.type,
  });

  final double height;
  final double side;
  final double glyph;
  final double type;
}

/// A pull request's [state], as its chip is drawn wherever it stands (page
/// 156's `.stc`): its glyph and its word in GitHub's own colours, and ⌄ where a
/// click on it [opens] what can be done.
class PullStateMark extends StatelessWidget {
  const PullStateMark(
    this.state, {
    super.key,
    this.opens = false,
    this.lit = 0,
    this.size = PullMarkSize.inHead,
  });

  final PullState state;
  final bool opens;
  final PullMarkSize size;

  /// How far its hover's ground has come in over its own.
  final double lit;

  /// How wide [state]'s stands under [context] at the head of its review,
  /// whole.
  static double widthOf(
    BuildContext context,
    PullState state, {
    required bool opens,
  }) {
    const size = PullMarkSize.inHead;
    return (2 * size.side +
            size.glyph +
            _StateChip.gap +
            lineWidthOf(context, state.label, style: _StateChip.wordsAt(size)) +
            (opens ? _StateChip.gap + _StateChip.chevron : 0))
        .ceilToDouble();
  }

  @override
  Widget build(BuildContext context) => _StateChip(
    look: pullLookOf(state, Palette.of(context)),
    label: state.label,
    size: size,
    lit: lit,
    opens: opens,
  );
}

/// The chip of a pull request's state, or an issue's: its [look]'s glyph and its
/// [label] on its ground, as [PullStateMark] says of [lit] and [opens].
class _StateChip extends StatelessWidget {
  const _StateChip({
    required this.look,
    required this.label,
    required this.size,
    this.lit = 0,
    this.opens = false,
  });

  final GitHubStateLook look;
  final String label;
  final PullMarkSize size;
  final double lit;
  final bool opens;

  static const gap = 5.0;
  static const chevron = 10.0;

  static TextStyle wordsAt(PullMarkSize size) =>
      TextStyle(fontSize: size.type, fontWeight: FontWeight.w500, height: 1);

  @override
  Widget build(BuildContext context) {
    final palette = Palette.of(context);
    final (:glyph, :ink, :ground) = look;
    return Container(
      height: TextSize.box(context, size.height),
      padding: EdgeInsets.symmetric(horizontal: size.side),
      decoration: ControlDecoration(
        color: Color.alphaBlend(
          palette.hover.withValues(alpha: palette.hover.a * lit),
          ground,
        ),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        spacing: gap,
        children: [
          Glyph(glyph, size: size.glyph, color: ink),
          Text(
            label,
            maxLines: 1,
            softWrap: false,
            style: wordsAt(size).copyWith(color: ink),
          ),
          if (opens)
            Glyph(
              Glyphs.chevronDown,
              size: chevron,
              color: ink.withValues(alpha: ink.a * .8),
            ),
        ],
      ),
    );
  }
}

/// How a state is read aloud, by its [label].
String _saidOf(String label) => 'Its state on GitHub: $label';

/// What a pull request's state, or an issue's, is drawn as, [child], by its [key]:
/// as the key changes, one crosses into the next, its room gliding with it (motion.md,
/// *The rule*).
class _StateCrosses extends StatelessWidget {
  const _StateCrosses({required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) => GlideSize(
    child: AnimatedSwitcher(
      duration: Motion.of(context).medium,
      switchInCurve: Motion.curve,
      switchOutCurve: Motion.reverseCurve,
      child: child,
    ),
  );
}

/// A pull request's [state] where it's said alone, with nothing to do to it
/// there: its mark ([PullStateMark]), which crosses into the next as it changes.
class PullStateSaid extends StatelessWidget {
  const PullStateSaid(this.state, {super.key, this.size = PullMarkSize.inHead});

  final PullState state;
  final PullMarkSize size;

  @override
  Widget build(BuildContext context) => _StateCrosses(
    child: Semantics(
      key: ValueKey(state),
      label: _saidOf(state.label),
      excludeSemantics: true,
      child: PullStateMark(state, size: size),
    ),
  );
}

/// Whether an issue is [open] or closed, as its row in Work says it at its title's
/// end (design page 161), as [PullStateSaid] says a pull request's.
class IssueStateSaid extends StatelessWidget {
  const IssueStateSaid({super.key, required this.open});

  final bool open;

  @override
  Widget build(BuildContext context) {
    final label = open ? 'Open' : 'Closed';
    return _StateCrosses(
      child: Semantics(
        key: ValueKey(open),
        label: _saidOf(label),
        excludeSemantics: true,
        child: _StateChip(
          look: issueLookOf(Palette.of(context), open: open),
          label: label,
          size: PullMarkSize.onCard,
        ),
      ),
    );
  }
}

/// The state of pull request [number], which [on] says, as its chip after its
/// title ([PullStateMark]): a click offers what GitHub lets you do to it as it
/// stands ([pullMoves]), under it on the desktop, in a sheet on the phone, and
/// Close… its card in the menu's place ([PullCloseCard]). One you can do
/// nothing to says its state alone. As it changes, one state crosses into the
/// next, its room gliding with it (motion.md, *The rule*). Nothing before its
/// state is read.
class PullStateChip extends HookConsumerWidget {
  const PullStateChip({super.key, required this.on, required this.number});

  final PullPlace on;
  final int number;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final (:state, :moves) = ref.watch(
      pullStandingProvider(on).select(
        (standing) => (state: standing?.state, moves: standing?.moves ?? false),
      ),
    );
    final open = useState(false);
    final closes = useState(0);
    if (state == null) return const SizedBox.shrink();
    if (!moves) return PullStateSaid(state);
    return Stack(
      alignment: AlignmentDirectional.bottomStart,
      clipBehavior: Clip.none,
      children: [
        Popover(
          onOpen: (opened) => open.value = opened,
          anchor: (context, toggle) => TouchTarget(
            child: _StateCrosses(
              child: Control(
                key: ValueKey(state),
                says: ControlSays.label,
                label: _saidOf(state.label),
                expanded: open.value,
                on: open.value,
                onTap: toggle,
                builder: (context, look, _) =>
                    PullStateMark(state, opens: true, lit: look.lit),
              ),
            ),
          ),
          panel: (context, close) => _PullStateMenu(
            on: on,
            number: number,
            close: close,
            onClose: () => closes.value++,
          ),
        ),
        AskedFor(
          asked: closes.value,
          builder: (context, asked) =>
              PullCloseCard.asked(on: on, number: number, openOn: asked),
        ),
      ],
    );
  }
}

/// A pull request's [state] as what names it lays it out, after its title: its
/// [chip], and how wide that stands, whole.
typedef PullChip = ({PullState state, Widget chip, double width});

/// The state of the pull request [on] says, as [ref] watches it, for what names
/// it; null for one of no [number], and before its state is read.
PullChip? pullChipOf(
  BuildContext context,
  WidgetRef ref,
  PullPlace on, {
  required int? number,
}) {
  final (:state, :moves) = ref.watch(
    pullStandingProvider(on).select(
      (standing) => (state: standing?.state, moves: standing?.moves ?? false),
    ),
  );
  if (number == null || state == null) return null;
  return (
    state: state,
    chip: PullStateChip(on: on, number: number),
    width: PullStateMark.widthOf(context, state, opens: moves),
  );
}

/// What stands under a pull request's title in its screen's head on the phone
/// (page 156's *On the phone*): [what] it's of, as its project, cut before its
/// [state], which stands right after it, whole.
class PullUnderTitle extends StatelessWidget {
  const PullUnderTitle({super.key, required this.what, required this.state});

  final Widget? what;
  final PullChip state;

  static const _gap = 8.0;

  @override
  Widget build(BuildContext context) => Row(
    mainAxisSize: MainAxisSize.min,
    spacing: _gap,
    children: [
      if (what case final what?) Flexible(child: what),
      state.chip,
    ],
  );
}

/// What a click on the chip offers (page 156's `.mnu`).
class _PullStateMenu extends ConsumerWidget {
  const _PullStateMenu({
    required this.on,
    required this.number,
    required this.close,
    required this.onClose,
  });

  final PullPlace on;
  final int number;
  final VoidCallback close;
  final VoidCallback onClose;

  /// How wide it is on the desktop.
  static const _width = 252.0;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final standing = ref.watch(pullStandingProvider(on));
    final (:moves, :shuts) = pullMoves(
      ref,
      standing,
      on: on,
      number: number,
      then: (does) => () {
        close();
        does();
      },
      onClose: onClose,
    );
    return MenuPanel(
      width: _width,
      sheetTitle: SheetTitle(title: Text('#$number')),
      children: menuGroups([moves, shuts]),
    );
  }
}

/// The items that change how pull request [number], which [on] says, stands on
/// GitHub, only what it lets you do as it stands ([PullStanding.may]): what
/// turns it, saying what GitHub does with it before you click, and Close…,
/// which asks first ([onClose]). [then] closes the menu they're in before each
/// does what it does.
({List<Widget> moves, List<Widget> shuts}) pullMoves(
  WidgetRef ref,
  PullStanding? standing, {
  required PullPlace on,
  required int number,
  required VoidCallback Function(VoidCallback does) then,
  required VoidCallback onClose,
}) {
  final may = standing?.may ?? const <PullAct>{};
  final acts = ref.read(pageActionsProvider);
  Widget move(
    PullAct act, {
    required GlyphData glyph,
    required String label,
    required String does,
  }) => MenuItem(
    glyph: glyph,
    label: label,
    detail: does,
    onTap: then(() => acts.movePull(on, act, number: number, pressed: label)),
  );
  return (
    moves: [
      if (may.contains(PullAct.ready))
        move(
          PullAct.ready,
          glyph: Glyphs.pullRequest,
          label: 'Ready for review',
          does: 'GitHub asks its code owners too',
        ),
      if (may.contains(PullAct.draft))
        move(
          PullAct.draft,
          glyph: Glyphs.pullDraft,
          label: 'Back to a draft',
          does: "It can't be merged until it's ready",
        ),
      if (may.contains(PullAct.reopen))
        move(
          PullAct.reopen,
          glyph: Glyphs.pullRequest,
          label: 'Open again',
          does: "It's back on its reviewers' lists",
        ),
    ],
    shuts: [
      if (may.contains(PullAct.close))
        MenuItem(
          glyph: Glyphs.pullClosed,
          label: 'Close…',
          negative: true,
          onTap: then(onClose),
        ),
    ],
  );
}

/// The menu of a pull request's row in its project's list, on a right-click or
/// from its ⋯ on the desktop, a long press on the phone, as [openOn] changes:
/// what the row holds already ([AskRowMenu]), then what you do to it on GitHub
/// ([pullMoves]), Ask for a review, and Close… last, each of the two opening
/// its card as the menu goes. The pull request is [on]'s, [number]; none of its
/// own where the server doesn't say how it stands.
class PullRowMenu extends HookWidget {
  const PullRowMenu({
    super.key,
    required this.on,
    required this.number,
    required this.title,
    required this.under,
    required this.openOn,
    required this.items,
    required this.onGitHub,
    required this.ask,
    this.onOpen,
  });

  final PullPlace on;
  final int number;
  final String title;
  final TextSpan? under;
  final Object openOn;
  final List<({GlyphData glyph, String label, VoidCallback onTap})> items;
  final VoidCallback? onGitHub;
  final Widget Function(Object openOn)? ask;

  /// Tells as the menu opens and closes.
  final ValueChanged<bool>? onOpen;

  @override
  Widget build(BuildContext context) {
    final closes = useState(0);
    final asks = useState(0);
    return Stack(
      clipBehavior: Clip.none,
      children: [
        AskRowMenu(
          openOn: openOn,
          onOpen: onOpen,
          title: title,
          under: under,
          items: items,
          onGitHub: onGitHub,
          ask: ask,
          more: (context, ref, then) {
            final standing = ref.watch(pullStandingProvider(on));
            final (:moves, :shuts) = pullMoves(
              ref,
              standing,
              on: on,
              number: number,
              then: then,
              onClose: () => closes.value++,
            );
            return [
              ...moves,
              if (standing?.may.contains(PullAct.ask) ?? false)
                MenuItem(
                  glyph: Glyphs.askReview,
                  label: PullReviewers.askLabel,
                  onTap: then(() => asks.value++),
                ),
              if (shuts.isNotEmpty) const MenuDivider(),
              ...shuts,
            ];
          },
        ),
        AskedFor(
          asked: closes.value,
          builder: (context, asked) =>
              PullCloseCard.asked(on: on, number: number, openOn: asked),
        ),
        AskedFor(
          asked: asks.value,
          builder: (context, asked) => PullAskCard.asked(on: on, openOn: asked),
        ),
      ],
    );
  }
}

// ---- Its cards: Close, and Ask for a review.

/// How a card of a pull request's stands (page 156's `.qct`): on the page's
/// ground in the light theme and the surface's in the dark, and in the phone's
/// sheet; its [title], none for one its first line names; what it holds; and at
/// its foot, why GitHub refused it, [why], in its words, over who it goes as or
/// what comes of it, [says], and its [buttons].
class _PullCard extends StatelessWidget {
  const _PullCard({
    required this.width,
    required this.glyph,
    required this.title,
    this.titled = true,
    required this.body,
    this.why,
    this.over,
    this.says,
    this.buttons = const [],
  });

  final double width;
  final GlyphData glyph;
  final String title;

  /// Whether its [title] stands on the desktop too.
  final bool titled;
  final Widget body;
  final String? why;

  /// What stands over its foot, as what its words name.
  final Widget? over;
  final String? says;
  final List<Widget> buttons;

  @override
  Widget build(BuildContext context) {
    final palette = Palette.of(context);
    final phone = Popover.inSheet(context);
    final small = TextStyle(
      fontSize: phone ? FontSizes.m : 12.5,
      height: 1.45,
      color: palette.ink3,
    );
    final says = this.says;
    return SheetPanel(
      width: width,
      padding: const EdgeInsets.fromLTRB(14, 13, 14, 12),
      onPage: Theme.of(context).brightness == Brightness.light,
      line: palette.line2,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (phone) ...[
            SheetHead(glyph: glyph, title: title),
            const SizedBox(height: 12),
          ] else if (titled)
            RouteTitle(
              child: Text(
                title,
                style: TextStyle(
                  fontSize: 13.5,
                  fontWeight: FontWeight.w600,
                  height: 20 / 13.5,
                  color: palette.ink,
                ),
              ),
            ),
          Flexible(child: body),
          Fold(
            fades: true,
            child: switch (why) {
              final why? => Padding(
                padding: const EdgeInsets.only(top: 10),
                child: Text(
                  why,
                  style: TextStyle(
                    fontSize: phone ? FontSizes.m : FontSizes.s,
                    color: palette.negative,
                  ),
                ),
              ),
              null => null,
            },
          ),
          if (says != null || buttons.isNotEmpty) ...[
            const SizedBox(height: 11),
            ?over,
            Row(
              spacing: 8,
              children: [
                Expanded(
                  child: Text(
                    says ?? '',
                    maxLines: TextSize.larger(context) ? 3 : 1,
                    overflow: TextOverflow.ellipsis,
                    style: small,
                  ),
                ),
                ...buttons,
              ],
            ),
          ],
        ],
      ),
    );
  }
}

/// What a card's button sends to GitHub: whether it's on its way, long enough
/// to say so ([late]), why the last was refused or lost, in GitHub's words or
/// the server's, and what sends it, one at a time.
typedef _Goes = ({
  bool going,
  bool late,
  String? why,
  void Function(Future<void> Function() send) go,
});

/// [_Goes] for a card that [close]s once GitHub took what it sent: refused, or
/// lost on its way, it stays as you left it.
_Goes _useGoes(BuildContext context, VoidCallback close, String doing) {
  final going = useState(false);
  final why = useState<String?>(null);
  final late = useOnItsWay(going.value ? true : null) != null;
  Future<void> go(Future<void> Function() send) async {
    if (going.value) return;
    going.value = true;
    why.value = null;
    try {
      await send();
    } on Object catch (error, stack) {
      if (error is! Refused) reportError(error, stack, doing);
      if (!context.mounted) return;
      going.value = false;
      why.value = switch (error) {
        Refused(:final reason) => reason,
        _ => whyOf(error) ?? "The server didn't answer",
      };
      return;
    }
    if (context.mounted) close();
  }

  return (
    going: going.value,
    late: late,
    why: why.value,
    go: (send) => unawaited(go(send)),
  );
}

/// The project of the pull request [on] says, whose repository its words go
/// to; null while it isn't known.
ProjectId? _projectOf(WidgetRef ref, PullPlace on) => switch (on) {
  PullOfReview(:final page) => ref.watch(
    agentPageProvider(page).select((row) => row?.project),
  ),
  PullOfProject(:final project) => project,
};

/// The key the word a pull request closes with is kept by, among the message
/// boxes' words.
KeptBox pullCloseBox(PullPlace on) => PlaceBox(switch (on) {
  PullOfReview(:final page) => DraftPlace.page(page, 'close'),
  PullOfProject(:final project, :final number) => DraftPlace.project(
    project,
    'close:$number',
  ),
});

/// Close's card for pull request [number], which [on] says (page 156's
/// `close`): what closing it does, room for a word, which goes first, as your
/// comment, who it goes as, and Cancel and Close. It closes once GitHub took
/// both; where GitHub refuses either, the card stays with your word, which is
/// kept until it goes, and says why in GitHub's words.
class PullCloseCard extends HookConsumerWidget {
  const PullCloseCard({
    super.key,
    required this.on,
    required this.number,
    required this.close,
  });

  final PullPlace on;
  final int number;
  final VoidCallback close;

  /// The card, opening from where it stands, which takes no room, as [openOn]
  /// changes.
  static Widget asked({
    required PullPlace on,
    required int number,
    required Object openOn,
  }) => Popover(
    openOn: openOn,
    dialog: true,
    anchor: (context, toggle) => const SizedBox.shrink(),
    panel: (context, close) =>
        PullCloseCard(on: on, number: number, close: close),
  );

  /// How wide it is on the desktop.
  static const width = 336.0;

  /// What closing one does.
  static const does =
      "It leaves its reviewers' lists. You can open it again, until its branch "
      'is deleted.';

  static const hint = 'A word as it closes…';

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final palette = Palette.of(context);
    final phone = Popover.inSheet(context);
    final login = ref.watch(
      pullStandingProvider(on).select((standing) => standing?.login),
    );
    final project = _projectOf(ref, on);
    final box = pullCloseBox(on);
    final words = DraftWords(box);
    final word = ref.watch(words.kept);
    final (:going, :late, :why, :go) = _useGoes(
      context,
      close,
      'while closing a pull request',
    );
    void send() => go(() async {
      final word = words.read(ref);
      final sync = ref.read(draftSyncProvider);
      await ref
          .read(backendProvider)
          .movePull(
            on,
            PullAct.close,
            word: word.trim().isEmpty ? null : word.trim(),
          );
      sync.empties(box, word);
    });
    return _PullCard(
      width: width,
      glyph: Glyphs.pullClosed,
      title: 'Close #$number?',
      why: why,
      body: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Padding(
            padding: const EdgeInsets.only(top: 2, bottom: 10),
            child: Text(
              does,
              style: TextStyle(
                fontSize: phone ? FontSizes.m : 12.5,
                height: 19 / 12.5,
                color: palette.ink2,
              ),
            ),
          ),
          Flexible(
            child: WordsForGitHub(
              project: project,
              // As tall as its words, whatever room the card has.
              child: BoxInRoom(
                child: MessageBox(
                  draft: box,
                  words: words,
                  hint: hint,
                  label: 'A word as it closes',
                  look: BoxLook.quickNote.fromOneLine.upTo(4),
                  takesImages: false,
                  clip: false,
                  chips: false,
                  send: BoxSend.none,
                  enterSends: false,
                  onEnter: going ? null : send,
                  ground: palette.page,
                ),
              ),
            ),
          ),
        ],
      ),
      over: NamesYourFolder(words: word, gap: 10),
      says: login == null ? null : postedAsLabel(login),
      buttons: [
        Button(label: 'Cancel', small: !phone, tall: phone, onPressed: close),
        Button(
          label: late ? 'Closing…' : 'Close',
          look: ButtonLook.negative,
          small: !phone,
          tall: phone,
          firstClickOnly: true,
          onPressed: going ? null : send,
        ),
      ],
    );
  }
}

// ---- Its reviewers.

/// What [reviewer] last did in a pull request's review, and when, as its tip
/// and its row in Ask for a review's card say it: "Asked on Dec 29" while it
/// hasn't answered, else "Commented on Dec 29".
String reviewerSaysLabel(PullReviewer reviewer, DateTime now, Hours hours) {
  final (what, at) = reviewer.asked
      ? ('Asked', reviewer.askedAt)
      : (
          switch (reviewer.said) {
            ReviewTalkState.approved => 'Approved',
            ReviewTalkState.changesRequested => 'Asked for changes',
            ReviewTalkState.commented => 'Commented',
            ReviewTalkState.dismissed => 'Dismissed',
            null => 'Reviewed',
          },
          reviewer.saidAt,
        );
  return at == null ? what : whenLabelOf(what, at, now, hours);
}

/// A reviewer's face and, at its corner, what it last said (page 156's
/// `.rwr`): a dot for a comment, ✓ for an approval, ✕ for changes asked for, or
/// a ring while it hasn't answered.
class ReviewerFace extends StatelessWidget {
  const ReviewerFace(this.reviewer, {super.key, this.size = 22});

  final PullReviewer reviewer;
  final double size;

  /// Its mark's size, its edge, which its ground cuts from the face, and how
  /// far past the face's corner it stands.
  static const _mark = 12.0;
  static const _edge = 1.5;
  static const _past = Offset(4, 3);

  /// The ring's size and how thick it is.
  static const _ring = 9.2;
  static const _ringThick = 1.6;

  @override
  Widget build(BuildContext context) {
    final palette = Palette.of(context);
    final (GlyphData? glyph, Color colour) = switch (reviewer.said) {
      ReviewTalkState.approved => (Glyphs.check, palette.positive),
      ReviewTalkState.changesRequested => (Glyphs.x, palette.negative),
      _ => (null, palette.ink3),
    };
    return Stack(
      clipBehavior: Clip.none,
      children: [
        GitHubFace(login: reviewer.name, url: reviewer.avatarUrl, size: size),
        PositionedDirectional(
          end: -_past.dx,
          bottom: -_past.dy,
          child: Container(
            width: _mark,
            height: _mark,
            alignment: Alignment.center,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              color: reviewer.asked ? palette.page : colour,
              border: reviewer.asked
                  ? null
                  : Border.all(color: palette.page, width: _edge),
            ),
            child: reviewer.asked
                ? Container(
                    width: _ring,
                    height: _ring,
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      border: Border.all(
                        color: palette.ink3,
                        width: _ringThick,
                      ),
                    ),
                  )
                : glyph == null
                ? null
                : Glyph(glyph, size: 8, color: palette.page),
          ),
        ),
      ],
    );
  }
}

/// A pull request's reviewers and Ask for a review, at its Conversation's
/// head's end (page 156's `.rws`), and on the phone on a line of their own,
/// named, under it (`.phw`): each face with what it last said
/// ([ReviewerFace]), its tip its login and when; then the button, whose card
/// ([PullAskCard]) opens under it on the desktop, in a sheet on the phone, as a
/// click on any face opens it too. Short of room, the button's words give way
/// to its glyph first, then the last faces to how many more there are. The
/// button stands only where GitHub lets you ask, and nothing does before it's
/// read, or with nobody asked and none to ask.
class PullReviewers extends HookConsumerWidget {
  const PullReviewers({super.key, required this.page});

  final PageId page;

  static const askLabel = 'Ask for a review';

  /// What the phone's line is named.
  static const lineLabel = 'Reviewers';

  /// The room between two of them, which a face's mark reaches into.
  static const _gap = 7.0;
  static const _phoneGap = 10.0;

  static const _face = 22.0;
  static const _phoneFace = 26.0;

  /// How tall the phone's line stands, and the room at its sides.
  static const _lineHeight = 46.0;
  static const _lineSide = 14.0;

  /// Whether anything of it stands in review [page].
  static bool standsIn(WidgetRef ref, PageId page) => ref.watch(
    pullStandingProvider(PullOfReview(page)).select(
      (standing) =>
          standing != null &&
          (standing.reviewers.isNotEmpty || standing.may.contains(PullAct.ask)),
    ),
  );

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final on = PullOfReview(page);
    final standing = ref.watch(pullStandingProvider(on));
    final opens = useMemoized(PopoverAsks.new);
    final now = useTime(
      ref.watch(clockProvider),
      (now) => stampLabelsChange([
        for (final reviewer in standing?.reviewers ?? const <PullReviewer>[])
          ?(reviewer.asked ? reviewer.askedAt : reviewer.saidAt),
      ], now),
    );
    if (standing == null) return const SizedBox.shrink();
    final phone = FormFactor.of(context) == FormFactor.phone;
    final palette = Palette.of(context);
    final asks = standing.may.contains(PullAct.ask);
    final reviewers = standing.reviewers;
    if (reviewers.isEmpty && !asks) return const SizedBox.shrink();
    final hours = Hours.of(context);
    final face = phone ? _phoneFace : _face;
    final gap = phone ? _phoneGap : _gap;
    final buttonWidth = Button.widthOf(
      context,
      askLabel,
      small: true,
      glyph: Glyphs.askReview,
    );
    Widget faced(Widget child, {required String label}) => TouchTarget(
      child: Control(
        says: ControlSays.label,
        label: label,
        tip: label,
        onTap: opens.ask,
        builder: (context, look, child) => child!,
        child: child,
      ),
    );

    // The faces and the button in [room].
    List<Widget> row(double room) {
      double facesOf(int count) => count * (face + gap);
      final whole = asks && room >= facesOf(reviewers.length) + buttonWidth;
      final button = !asks
          ? 0.0
          : whole
          ? buttonWidth
          : IconButtonGhost.sideOf(small: !phone);
      // As many as fit, how many more in the last one's place.
      final most = math.max(0, ((room - button) / (face + gap)).floor());
      final shown = reviewers.length <= most
          ? reviewers.length
          : math.max(0, most - 1);
      final more = reviewers.length - shown;
      return [
        for (final reviewer in reviewers.take(shown))
          faced(
            ReviewerFace(reviewer, size: face),
            label:
                '${reviewer.name} · ${reviewerSaysLabel(reviewer, now, hours)}',
          ),
        if (more > 0 && most > 0)
          faced(
            Container(
              width: face,
              height: face,
              alignment: Alignment.center,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: palette.hoverRaised,
              ),
              child: Text(
                '+$more',
                textScaler: TextScaler.noScaling,
                style: TextStyle(
                  fontSize: face * .4,
                  fontWeight: FontWeight.w600,
                  height: 1,
                  color: palette.ink2,
                ),
              ),
            ),
            label: '$more more in its review',
          ),
        if (phone) const Spacer(),
        if (asks)
          whole
              ? Button(
                  label: askLabel,
                  glyph: Glyphs.askReview,
                  small: true,
                  onPressed: opens.ask,
                )
              : IconButtonGhost(
                  glyph: Glyphs.askReview,
                  label: askLabel,
                  small: !phone,
                  onPressed: opens.ask,
                ),
      ];
    }

    Widget anchor(BuildContext context) {
      if (!phone) {
        return WidthBuilder(
          builder: (context, room) => Row(
            mainAxisSize: MainAxisSize.min,
            spacing: gap,
            children: row(room),
          ),
        );
      }
      final style = TextStyle(fontSize: FontSizes.m, color: palette.ink2);
      return Container(
        constraints: BoxConstraints(
          minHeight: TextSize.box(context, _lineHeight),
        ),
        padding: const EdgeInsets.symmetric(horizontal: _lineSide),
        decoration: BoxDecoration(
          border: PixelBorder.of(
            context,
            bottom: BorderSide(color: palette.line),
          ),
        ),
        child: WidthBuilder(
          builder: (context, room) => Row(
            spacing: gap,
            children: [
              Text(lineLabel, maxLines: 1, softWrap: false, style: style),
              ...row(
                room - lineWidthOf(context, lineLabel, style: style) - 2 * gap,
              ),
            ],
          ),
        ),
      );
    }

    return Popover(
      asks: opens,
      toEnd: true,
      needs: PullAskCard.tall,
      anchor: (context, toggle) => anchor(context),
      panel: (context, close) => PullAskCard(on: on, close: close),
    );
  }
}

/// Ask for a review's card for the pull request [on] says (page 156's `ask`):
/// Find, by a login, a name or a team's; whom GitHub suggests, and why, their
/// room kept until it says so ([_PeopleRoom]); who's already in it, with what
/// each last said, whom you ask again, or whose ask ✕ takes back at once; and
/// Ask, with how many you ticked, whom GitHub tells at once. It closes once
/// GitHub took it; refused, it stays with your picks and says why in GitHub's
/// words. Where GitHub doesn't let you ask, it lists who's in it alone.
class PullAskCard extends HookConsumerWidget {
  const PullAskCard({super.key, required this.on, required this.close});

  final PullPlace on;
  final VoidCallback close;

  /// The card, opening from where it stands, which takes no room, as [openOn]
  /// changes.
  static Widget asked({required PullPlace on, required Object openOn}) =>
      Popover(
        openOn: openOn,
        needs: tall,
        anchor: (context, toggle) => const SizedBox.shrink(),
        panel: (context, close) => PullAskCard(on: on, close: close),
      );

  /// How wide it is on the desktop, and the room it takes its side by.
  static const width = 304.0;
  static const tall = 380.0;

  static const findHint = 'Find a person or a team';
  static const suggests = 'GitHub suggests';
  static const inIt = 'Already in it';
  static const tells = 'GitHub tells them at once';
  static const changed = 'Changed these files before';
  static const commented = 'Commented on these files before';

  /// How long your words rest before GitHub is asked for whom they find.
  static const _rests = Duration(milliseconds: 250);

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final phone = Popover.inSheet(context);
    final palette = Palette.of(context);
    final standing = ref.watch(pullStandingProvider(on));
    final asks = standing?.may.contains(PullAct.ask) ?? false;
    final reviewers = standing?.reviewers ?? const <PullReviewer>[];
    final find = useState('');
    final typed = find.value.trim();
    final rested = useDebounced(typed, _rests) ?? '';
    // Emptied, it's back on whom GitHub suggests at once.
    final words = typed.isEmpty ? '' : rested;
    final picked = useState(const <PullPerson>[]);
    bool isPicked(String name, {required bool team}) => picked.value.any(
      (each) => each.team == team && sameLogin(each.name, name),
    );
    void pick(PullPerson person) =>
        picked.value = isPicked(person.name, team: person.team)
        ? [
            for (final each in picked.value)
              if (each.team != person.team ||
                  !sameLogin(each.name, person.name))
                each,
          ]
        : [...picked.value, person];
    bool isIn(PullPerson person) =>
        reviewers.any((each) => each.isCalled(person.name, team: person.team));
    final read = asks ? ref.watch(pullPeopleProvider((on, words))) : null;
    // Those before stand until the next come, and go where GitHub couldn't be
    // asked: they aren't whom your words found.
    final last = useRef<List<PullPerson>?>(null);
    switch (read) {
      case AsyncData(:final value):
        last.value = value;
      case AsyncError():
        last.value = null;
      case _:
    }
    final come = [
      for (final person in last.value ?? const <PullPerson>[])
        if (!isIn(person)) person,
    ];
    // No more of whom GitHub suggests than the room kept for them.
    final listed = words.isEmpty ? come.take(_PeopleRoom.rows) : come;
    final found = [
      // Whom your words found, once those are gone.
      if (words.isEmpty)
        for (final person in picked.value)
          if (!isIn(person) &&
              !listed.any(
                (each) =>
                    each.team == person.team &&
                    sameLogin(each.name, person.name),
              ))
            person,
      ...listed,
    ];
    final lower = typed.toLowerCase();
    final already = [
      for (final reviewer in reviewers)
        if (lower.isEmpty ||
            reviewer.name.toLowerCase().contains(lower) ||
            (words == typed &&
                (last.value ?? const []).any(
                  (each) => reviewer.isCalled(each.name, team: each.team),
                )))
          reviewer,
    ];
    // Those you ticked who were asked meanwhile, here or on GitHub, are asked
    // no more.
    final goes = [
      for (final person in picked.value)
        if (!reviewers.any(
          (each) => each.asked && each.isCalled(person.name, team: person.team),
        ))
          person,
    ];
    final (:going, :late, :why, :go) = _useGoes(
      context,
      close,
      'while asking for a review',
    );
    void send() => go(
      () => ref
          .read(backendProvider)
          .askForReview(
            on,
            people: [
              for (final person in goes)
                if (!person.team) person.name,
            ],
            teams: [
              for (final person in goes)
                if (person.team) person.name,
            ],
          ),
    );
    final now = ref.watch(clockProvider).now();
    final hours = Hours.of(context);
    Widget head(String words) => Padding(
      padding: const EdgeInsets.fromLTRB(2, 9, 2, 3),
      child: Text(
        words,
        style: TextStyle(
          fontSize: 11.5,
          height: 16 / 11.5,
          color: palette.ink3,
        ),
      ),
    );
    Widget row(PullPerson person, String? detail) => _PersonRow(
      key: ValueKey((person.name, person.team)),
      name: person.name,
      avatarUrl: person.avatarUrl,
      detail: detail,
      picked: isPicked(person.name, team: person.team),
      onPick: () => pick(person),
    );
    final wait = read == null || last.value != null
        ? null
        : waitOf(
            read,
            reading: words.isEmpty
                ? 'Reading whom GitHub suggests'
                : 'Looking for "$words" on GitHub',
            failed: words.isEmpty
                ? "Couldn't read whom GitHub suggests"
                : 'Couldn\'t look for "$words" on GitHub',
            again: () => ref.invalidate(pullPeopleProvider((on, words))),
          );
    return _PullCard(
      width: width,
      glyph: Glyphs.askReview,
      title: asks ? PullReviewers.askLabel : inIt,
      titled: !asks,
      why: why,
      body: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (asks)
            FindField(
              hint: findHint,
              text: find.value,
              maxWidth: double.infinity,
              onChanged: (text) => find.value = text,
            ),
          Flexible(
            child: GlideScrollView(
              controller: Popover.scrollOf(context),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  if (asks) ...[
                    if (words.isEmpty)
                      head(suggests)
                    else
                      const SizedBox(height: 9),
                    _PeopleRoom(
                      child: WaitsFor(
                        wait: wait,
                        expand: false,
                        builder: (_) => Column(
                          mainAxisSize: MainAxisSize.min,
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            for (final person in found)
                              row(
                                person,
                                _whyOf(person, suggested: words.isEmpty),
                              ),
                            if (found.isEmpty &&
                                (already.isEmpty || words.isEmpty))
                              NoneFound(
                                words.isEmpty ? 'Nobody' : 'Nobody by "$words"',
                                padding: const EdgeInsets.fromLTRB(2, 2, 2, 6),
                              ),
                          ],
                        ),
                      ),
                    ),
                  ],
                  if (already.isNotEmpty) ...[
                    if (asks) head(inIt),
                    for (final reviewer in already)
                      _reviewerRow(
                        ref,
                        reviewer,
                        says: reviewerSaysLabel(reviewer, now, hours),
                        asks: asks,
                        picked: isPicked(reviewer.name, team: reviewer.team),
                        onPick: () => pick(
                          PullPerson(
                            name: reviewer.name,
                            team: reviewer.team,
                            avatarUrl: reviewer.avatarUrl,
                          ),
                        ),
                      ),
                  ],
                ],
              ),
            ),
          ),
        ],
      ),
      says: asks ? tells : null,
      buttons: [
        if (asks)
          Button(
            label: late
                ? 'Asking…'
                : goes.isEmpty
                ? 'Ask'
                : 'Ask ${goes.length}',
            look: ButtonLook.ink,
            small: !phone,
            tall: phone,
            firstClickOnly: true,
            onPressed: goes.isEmpty || going ? null : send,
          ),
      ],
    );
  }

  /// Why [person] is listed: what GitHub suggests it for, else what it's
  /// called.
  static String? _whyOf(PullPerson person, {required bool suggested}) =>
      switch (person) {
        PullPerson(changedFiles: true) when suggested => changed,
        PullPerson(commented: true) when suggested => commented,
        PullPerson(team: true, :final called) => switch (called) {
          final called? when !sameLogin(called, person.name) =>
            '$called, a team',
          _ => 'A team',
        },
        _ => person.called,
      };

  /// [reviewer]'s row: ✕ takes back an ask it hasn't answered; one who
  /// answered is ticked to ask again.
  Widget _reviewerRow(
    WidgetRef ref,
    PullReviewer reviewer, {
    required String says,
    required bool asks,
    required bool picked,
    required VoidCallback onPick,
  }) => _PersonRow(
    key: ValueKey((reviewer.name, reviewer.team)),
    name: reviewer.name,
    avatarUrl: reviewer.avatarUrl,
    detail: asks && !reviewer.asked ? '$says · ask again' : says,
    picked: picked,
    onPick: asks && !reviewer.asked ? onPick : null,
    onTakeBack: asks && reviewer.asked
        ? () => ref.read(pageActionsProvider).takeAskBack(on, reviewer)
        : null,
  );
}

/// Whom GitHub suggests, or your words find, as [child] lists them, in the room
/// of [rows] of them at the least: GitHub takes a second or two to say whom,
/// and who's in the review already, under them, stays where it is as they come.
class _PeopleRoom extends StatelessWidget {
  const _PeopleRoom({required this.child});

  final Widget child;

  /// How many of them it keeps the room of.
  static const rows = 2;

  @override
  Widget build(BuildContext context) => Stack(
    fit: StackFit.passthrough,
    children: [
      ExcludeSemantics(
        child: Visibility(
          visible: false,
          maintainState: true,
          maintainAnimation: true,
          maintainSize: true,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              for (var row = 0; row < rows; row++)
                const _PersonRow(
                  name: '-',
                  avatarUrl: null,
                  detail: '-',
                  picked: false,
                ),
            ],
          ),
        ),
      ),
      child,
    ],
  );
}

/// Someone in Ask for a review's card (page 156's `.prs`): its face, its login
/// or its team's slug over [detail], and its tick, which a click anywhere on it
/// turns, or ✕, which takes its ask back; neither for one you can't ask.
class _PersonRow extends HookWidget {
  const _PersonRow({
    super.key,
    required this.name,
    required this.avatarUrl,
    required this.detail,
    required this.picked,
    this.onPick,
    this.onTakeBack,
  });

  final String name;
  final String? avatarUrl;
  final String? detail;
  final bool picked;
  final VoidCallback? onPick;
  final VoidCallback? onTakeBack;

  static const _face = 22.0;
  static const _tick = 15.0;

  /// The room its end keeps, whichever stands there.
  static const _end = 16.0;

  @override
  Widget build(BuildContext context) {
    final palette = Palette.of(context);
    final phone = Popover.inSheet(context);
    final onPick = this.onPick;
    final onTakeBack = this.onTakeBack;
    final detail = this.detail;
    final row = Padding(
      padding: EdgeInsets.symmetric(horizontal: 4, vertical: phone ? 8 : 5),
      child: Row(
        spacing: 9,
        children: [
          GitHubFace(login: name, url: avatarUrl, size: _face),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  name,
                  maxLines: 1,
                  softWrap: false,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: phone ? SheetSizes.words : FontSizes.m,
                    height: 18 / 13,
                    color: palette.ink,
                  ),
                ),
                if (detail != null)
                  Text(
                    detail,
                    maxLines: 1,
                    softWrap: false,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontSize: phone ? SheetTitle.underSize : 11.5,
                      height: 15 / 11.5,
                      color: palette.ink3,
                    ),
                  ),
              ],
            ),
          ),
          if (onPick != null)
            SizedBox(
              width: _end,
              child: Center(
                child: SizedBox.square(
                  dimension: _tick,
                  child: ChoiceMark(
                    several: true,
                    picked: picked,
                    color: palette.ink,
                    check: palette.page,
                  ),
                ),
              ),
            )
          else if (onTakeBack != null)
            IconButtonGhost(
              glyph: Glyphs.x,
              label: "Take back $name's ask",
              firstClickOnly: true,
              onPressed: onTakeBack,
            ),
        ],
      ),
    );
    if (onPick == null) return row;
    return Semantics(
      checked: picked,
      label: [name, ?detail].join(', '),
      excludeSemantics: true,
      onTap: onPick,
      child: Control(
        says: ControlSays.words,
        onTap: onPick,
        builder: (context, look, child) => DecoratedBox(
          decoration: ControlDecoration(
            color: palette.hover.withValues(
              alpha: palette.hover.a * look.hover,
            ),
          ),
          child: child,
        ),
        child: row,
      ),
    );
  }
}
