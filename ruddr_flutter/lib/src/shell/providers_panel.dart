import 'dart:async';
import 'dart:math' as math;
import 'dart:ui' show BoxWidthStyle;

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_hooks/flutter_hooks.dart';
import 'package:hooks_riverpod/hooks_riverpod.dart';

import '../backend/acts.dart';
import '../backend/backend.dart';
import '../model/agents.dart';
import '../model/chat.dart' show AgentKind;
import '../model/count_label.dart';
import '../model/live_terminal.dart' show SignInTerminal;
import '../model/machine.dart';
import '../theme/form_factor.dart';
import '../theme/motion.dart';
import '../theme/palette.dart';
import '../theme/text_size.dart';
import '../theme/tokens.dart';
import '../widgets/ask_once.dart';
import '../widgets/buttons.dart';
import '../widgets/chips.dart';
import '../widgets/glide_column.dart';
import '../widgets/glide_size.dart';
import '../widgets/glyph.dart';
import '../widgets/labeled_field.dart';
import '../widgets/middle_cut.dart' show lineWidthOf;
import '../widgets/own_menu.dart';
import '../widgets/popover.dart';
import '../widgets/row_ground.dart';
import '../widgets/share_bar.dart';
import '../widgets/shown_fade.dart';
import '../widgets/state_fade.dart';
import '../widgets/tip.dart';
import '../widgets/view_swap.dart';
import '../widgets/wheel_glide.dart';
import '../widgets/whole_line.dart';
import '../widgets/whole_pixels.dart';
import '../widgets/width_builder.dart';
import 'bar_windows.dart';
import 'bar_panel.dart';
import 'chat_area.dart' show viewRise;
import 'chat_terminals.dart' show PhoneYourTerminal, YourTerminalView;
import 'live_terminal.dart' show liveTerminalProvider;
import 'machine_state.dart';
import 'on_its_way.dart' show whyOf;
import 'pc_press.dart';
import 'time.dart';

/// The Providers panel (design page 24, `#d-prov` and `#d-pace`, and the
/// phone's `#p-pprov`; machine.md, *Providers*; design page 28's `#usage`,
/// other-agents.md, *Usage, read alike*): each agent, in the registry's
/// order, under its mark, its name and when the server last read it, then
/// one row for each of its windows, whatever the agent, and for one whose
/// account holds resets, as Codex's, those, with Reset now. Each agent's
/// account is read again as it opens (S145), what it reads changing the
/// panel in place.
///
/// It floats over the status bar's left end, as a vendor's figure opens it
/// ([BarPanel]), with that agent alone, or with every agent from
/// Shift+click ([agents]); in the phone's sheet each window's words stand
/// under its bar.
class ProvidersPanel extends HookConsumerWidget {
  const ProvidersPanel({super.key, this.agents, required this.onClose});

  /// The agents it shows, in the bar's order: the one whose figure opened
  /// it, or those folded behind Providers' button; null for every one, as
  /// Shift+click on a figure and the phone's foot open it (providers-split/p1
  /// A).
  final List<AgentKind>? agents;

  /// What its ✕ does: it closes the panel.
  final VoidCallback onClose;

  /// Its width, as design page 28 gives it (`.mp.l`).
  static const width = 452.0;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    useEffect(() {
      ref.read(backendProvider).readProviders().ignore();
      return null;
    }, const []);
    final only = agents;
    // What it shows: another figure's click swaps it, its rows at once, and
    // the panel's height glides to theirs, its foot staying on the bar, as
    // a tile swaps Machine's detail (L200; providers-split/p1 A).
    final Object shows = only == null
        ? #every
        : only.map((kind) => kind.name).join(' ');
    // The agents whose combined row is opened per subscription, and the
    // one whose Add a subscription stands in the panel's place
    // (subscriptions.md, *Providers*), for as long as it shows the same
    // agents: another figure's click, or Shift+click, swaps the form for
    // their rows (providers-split/p1 A).
    final opened = useState(const <AgentKind>{});
    final adding = useValueNotifier<_Adding?>(null, [shows]);
    final addingTo = useValueListenable(adding);
    // Whether its views swap at once, the rows that come whole in the
    // form's place from their first frame and the form gone with it, as
    // another figure's rows swap in place (providers-split/p1 A): since
    // another figure's click; until Add a subscription, its ‹ or its
    // Done swaps them again, as another view fading in (motion.md).
    final shownLast = useRef(shows);
    final atOnce = useRef(false);
    if (shownLast.value != shows) {
      shownLast.value = shows;
      atOnce.value = true;
    }
    void addTo(_Adding? to) {
      atOnce.value = false;
      adding.value = to;
    }

    // Its vendors read the machine themselves, those it shows alone, and
    // stand as the same while it shows the same agents with the same rows
    // opened, so that what builds the panel again, as the status bar does
    // at each of the machine's readings, leaves them as they stand.
    final vendors = useMemoized(
      () => GlideSize(
        key: const ValueKey(_Vendors),
        alignment: Alignment.topCenter,
        glidesOn: shows,
        child: _Vendors(
          key: ValueKey(shows),
          only: only,
          opened: opened.value,
          onOpen: (kind) => opened.value = {
            ...opened.value.where((each) => each != kind),
            if (!opened.value.contains(kind)) kind,
          },
          onAdd: addTo,
        ),
      ),
      [shows, opened.value],
    );
    final view = ViewSwap(
      rise: addingTo != null ? viewRise : -viewRise,
      expand: false,
      atOnce: atOnce.value,
      child: addingTo != null
          ? AddSubscription(
              key: const ValueKey(AddSubscription),
              vendor: addingTo.vendor,
              again: addingTo.again,
              onDone: () => addTo(null),
            )
          : vendors,
    );
    return BarPanel(
      title: addingTo == null
          ? 'Providers'
          : 'Add a ${addingTo.vendor.name} subscription',
      width: width,
      left: true,
      onBack: addingTo != null ? () => addTo(null) : null,
      onClose: onClose,
      // Add a subscription comes as another view, rising from below, and
      // its ‹ brings Providers back from above (motion.md); another
      // figure's rows come in its place at once.
      // In a low window, a view taller than the room left scrolls in it: the
      // agents whole, and Add a subscription's fields over its buttons (A649).
      // The phone's sheet scrolls whole.
      children: [if (Popover.inSheet(context)) view else Flexible(child: view)],
    );
  }
}

/// What Add a subscription adds in Providers: [vendor]'s, and with [again],
/// the one it refused the token of, whose name and plan it starts from
/// (S779).
typedef _Adding = ({AgentDescriptor vendor, RefusedSubscription? again});

/// Providers' agents ([agentsShown]), or of them those it shows ([only]),
/// each [BarPanel.gap] under the one before, as the machine's reading has
/// them: drawn again only as what they draw changes, or as their words
/// change with the time.
class _Vendors extends HookConsumerWidget {
  const _Vendors({
    super.key,
    required this.only,
    required this.opened,
    required this.onOpen,
    required this.onAdd,
  });

  /// The agents it shows, or null for every one.
  final List<AgentKind>? only;

  /// The agents whose combined row is opened per subscription.
  final Set<AgentKind> opened;

  /// What a click on an agent's combined head does: it opens it, or closes
  /// it again.
  final ValueChanged<AgentKind> onOpen;

  /// What an agent's Add a subscription does, and a refused one's Add again.
  final ValueChanged<_Adding> onAdd;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final only = this.only;
    // Of the agents it shows alone, it reads those alone, so that another
    // agent's reading, or its clock, leaves them as they stand
    // (providers-split/p1 A).
    final machine = ref
        .watch(
          machineProvider.select(
            (reading) => VendorsReading(reading.value, only: only),
          ),
        )
        .machine;
    final now = useTime(
      ref.watch(clockProvider),
      (now) => _nextChange(machine, now),
    );
    final agents = ref.watch(agentsProvider).value ?? Agents.none;
    final shown = [
      for (final vendor in agentsShown(machine, agents))
        if (only == null || only.contains(vendor)) vendor,
    ];
    final agentsDown = Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: BarPanel.gap(context),
      children: [
        for (final (index, vendor) in shown.indexed)
          _Vendor(
            key: ValueKey(vendor),
            vendor: agents.of(vendor),
            machine: machine,
            now: now,
            first: index == 0,
            opened: opened.contains(vendor),
            onOpen: () => onOpen(vendor),
            onAdd: ([again]) =>
                onAdd((vendor: agents.of(vendor), again: again)),
          ),
      ],
    );
    return Popover.inSheet(context)
        ? agentsDown
        : GlideScrollView(bars: BarsAt.foot, child: agentsDown);
  }

  /// When what the panel says next changes after [now] on its own: a
  /// window's reset counting down, or the return of a subscription out of
  /// its week, which the combined week counts as its reset, its pace mark
  /// with it; a vendor's or a subscription's "read N min ago"; the time
  /// until the first of an agent's resets expires, as the phone counts it
  /// down; or a token's end coming within the week.
  static DateTime? _nextChange(Machine machine, DateTime now) {
    DateTime? next = barResetChange(machine, now);
    void take(DateTime at) {
      if (next == null || at.isBefore(next!)) next = at;
    }

    for (final reading in machine.providers) {
      // A "read N min ago" counts the minutes from its own reading.
      if (reading.readAt case final read?) take(waitLabelChanges(read, now));
      // The phone's "6d 3h" counts down to when the first reset expires,
      // as a bar's reset does.
      if (resetLabelChanges(reading.firstResetExpires, now) case final at?) {
        take(at);
      }
    }
    for (final subscription in machine.subscriptions) {
      if (subscription.tokenEnds case final ends?) {
        for (final at in [
          ends.subtract(tokenShown),
          ends.subtract(tokenAnnounced),
          ends,
        ]) {
          if (at.isAfter(now)) take(at);
        }
      }
      if (subscription.readAt case final read?) {
        final shows = read.add(readShown);
        take(now.isBefore(shows) ? shows : waitLabelChanges(read, now));
      }
      // How Ruddr's last look at it ended stands for its minute (L660).
      for (final ended in [?subscription.broughtAt, ?subscription.lookedAt]) {
        if (_justLooked(ended, now)) take(ended.add(lookShown));
      }
    }
    return next;
  }
}

/// How long before its token ends Providers says when (subscriptions.md,
/// *Providers*): its last 30 days; and from when it says it in the
/// warning's ink: its last week.
const tokenShown = Duration(days: 30);
const tokenAnnounced = Duration(days: 7);

/// How old a subscription's reading is as its head starts saying when it
/// was read (subscriptions.md, *Providers*): 10 minutes, its first words
/// "read 10 min ago".
const readShown = Duration(minutes: 10);

/// How long a subscription's head says how Ruddr's look at it ended, "read
/// just now" or that it brought no figures (subscriptions.md, *Each
/// subscription's windows*; L660).
const lookShown = Duration(minutes: 1);

/// Whether a look of Ruddr's that [ended] is still said at [now].
bool _justLooked(DateTime? ended, DateTime now) =>
    ended != null && now.difference(ended) < lookShown;

/// An agent in Providers (design page 24's `.pv`; design page 28's
/// `#usage`): its head, with its mark, its name and when it was read, and
/// for an agent that takes subscriptions, + to add one (the providers
/// page's `#plus`; design page 83, S411), Claude's by its token, Grok's
/// signed in; then one row for each of its windows, each with its eye,
/// combined across its subscriptions on plans, as Claude's and Grok's by
/// their tiers (S411), each that stands apart under them with its own
/// ([standsApart]), or each subscription's apart while none combines
/// (S383); and for one whose account holds resets, as Codex's, those once
/// its account was read; past a line under the agent before it. Its rows
/// come and go in place (motion.md).
class _Vendor extends HookConsumerWidget {
  const _Vendor({
    super.key,
    required this.vendor,
    required this.machine,
    required this.now,
    required this.first,
    required this.opened,
    required this.onOpen,
    required this.onAdd,
  });

  /// The agent, as the registry describes it.
  final AgentDescriptor vendor;
  final Machine machine;
  final DateTime now;

  /// Whether its combined row is opened per subscription, what a click on
  /// its head does, and what Add a subscription does, and Add again on one
  /// it refused the token of.
  final bool opened;
  final VoidCallback onOpen;
  final void Function([RefusedSubscription? again]) onAdd;

  /// Whether it is the panel's first, with no line over it.
  final bool first;

  /// How tall its head is.
  static const _head = 28.0;

  /// The room between its line and the agent's head under it.
  static const _overHead = 12.0;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final palette = Palette.of(context);
    final sheet = Popover.inSheet(context);
    final kind = vendor.kind;
    final resetting = vendor.can.contains(AgentCan.resets);
    final bar = barReadingOf(machine, vendor);
    // Not reported, it has no row, its resets' neither (A198).
    final unreported = notReported(machine, vendor, read: bar);
    final provider = resetting && !unreported
        ? providerOf(machine, kind)
        : null;
    final resets = provider?.resetsLeft;
    // Tokens are added by pasting one, and each is on a plan you set; login
    // files are signed in, each on the plan its tier names (S411).
    final tokens = vendor.can.contains(AgentCan.subscriptions);
    final logins = vendor.can.contains(AgentCan.loginSubscriptions);
    final combined = combines(machine, vendor);
    final eachApart = apart(machine, vendor);
    final subscriptions = machine.subscriptionsOf(kind);
    final read = readLabel(machine, vendor, now, read: bar);
    // While its read failed, its head's tip says why, whether or not a
    // window was read since, on the phone too, where a long press shows it
    // (A198).
    final why = readFailureOf(machine, kind);
    final count = subscriptions.length;
    // Its windows move by your Reset now, where its account holds resets;
    // any other reading came on its own (A135's ruling).
    final cause = useShareCause(
      [
        for (final window in machine.remaining)
          if (window.vendor == kind) window,
      ],
      ref.watch(
        resetNowProvider(kind).select((reset) => resetting ? reset.asked : 0),
      ),
      same: listEquals,
    );
    // Each window's eye puts its figure on the status bar or takes it off
    // (other-agents.md, *Usage, read alike*); the phone's foot shows each
    // agent's leading window alone, so its sheet has none.
    final hidden = ref.watch(barWindowsHiddenProvider);
    ({bool shown, VoidCallback onToggle})? eyeOf(String name) {
      if (sheet) return null;
      final window = bar.windows.where((each) => each.name == name).firstOrNull;
      if (window == null) return null;
      return (
        shown: !keptOff(hidden, kind, window),
        onToggle: () =>
            ref.read(barWindowsHiddenProvider.notifier).toggle(kind, window),
      );
    }

    final readWords = WholeLine(
      child: Text(
        combined || eachApart ? '$count subscriptions · $read' : read,
        textAlign: TextAlign.right,
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
        style: TextStyle(
          fontSize: sheet ? FontSizes.s : FontSizes.xs,
          color: palette.ink3,
        ),
      ),
    );
    final head = Row(
      spacing: 8,
      children: [
        Glyph(agentMarkOf(vendor), size: 16, color: palette.ink2),
        Text(
          vendor.name,
          style: TextStyle(
            fontSize: sheet ? FontSizes.l : FontSizes.m,
            fontWeight: FontWeight.w600,
          ),
        ),
        Expanded(
          child: why == null
              ? readWords
              : Align(
                  alignment: Alignment.centerRight,
                  child: Tip(tip: why, onPhone: true, child: readWords),
                ),
        ),
        // Add a subscription, its words in its tip (the providers page's
        // `#plus`), as every icon button's label is (L270).
        if (tokens || logins)
          IconButtonGhost(
            glyph: Glyphs.plus,
            label: 'Add a subscription',
            onPressed: () => onAdd(),
          ),
        if (combined)
          AnimatedRotation(
            turns: opened ? .5 : 0,
            duration: Motion.of(context).short,
            curve: Motion.curve,
            child: IconButtonGhost(
              glyph: Glyphs.chevronDown,
              label: opened ? 'Combine' : 'Each subscription',
              pressed: opened,
              onPressed: onOpen,
            ),
          ),
      ],
    );
    final column = Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        SizedBox(
          height: TextSize.box(context, _head, fontSize: FontSizes.l),
          // A click anywhere on the combined row's head opens it per
          // subscription, and closes it again.
          child: combined
              ? MouseRegion(
                  cursor: SystemMouseCursors.click,
                  child: GestureDetector(
                    behavior: HitTestBehavior.opaque,
                    onTap: onOpen,
                    excludeFromSemantics: true,
                    child: head,
                  ),
                )
              : head,
        ),
        GlideColumn(
          children: [
            if ((combined && opened) || eachApart)
              for (final (index, subscription) in subscriptions.indexed)
                _SubscriptionBlock(
                  key: ValueKey(('subscription', subscription.name)),
                  subscription: subscription,
                  vendor: vendor,
                  // Apart, the one new chats start on holds the eyes, as
                  // its windows are those the status bar shows (S383).
                  eyeOf: eachApart && subscription.startsNew ? eyeOf : null,
                  now: now,
                  first: index == 0,
                )
            else if (combined) ...[
              for (final window in combinedOf(machine, vendor))
                _Window(
                  key: ValueKey(('combined', window.name)),
                  name: window.name,
                  window: null,
                  combined: window,
                  eye: eyeOf(window.name),
                  now: now,
                  cause: cause,
                ),
              _Runs(
                key: const ValueKey(_Runs),
                subscriptions: combining(machine, vendor),
                now: now,
              ),
              // Each that stands apart, its tier naming no plan, under
              // the names its row combines (S411).
              for (final subscription in subscriptions)
                if (standsApart(vendor, subscription))
                  _SubscriptionBlock(
                    key: ValueKey(('subscription', subscription.name)),
                    subscription: subscription,
                    vendor: vendor,
                    now: now,
                    first: false,
                  ),
            ] else
              for (final (name, window) in windowsOf(machine, kind))
                _Window(
                  key: ValueKey(name),
                  name: name,
                  window: window,
                  // Claude's, its one subscription out, keep no pace.
                  out: ownOut(machine, vendor),
                  eye: eyeOf(name),
                  now: now,
                  cause: cause,
                ),
            // Each it refused the token of after it was added, in its
            // place, whether its row is opened or not (S779).
            for (final each
                in providerOf(machine, kind)?.refused ??
                    const <RefusedSubscription>[])
              _SubscriptionBlock(
                key: ValueKey(('refused', each.id)),
                subscription: Subscription(
                  vendor: kind,
                  name: each.name,
                  id: each.id,
                ),
                vendor: vendor,
                now: now,
                first: false,
                onAgain: () => onAdd(each),
              ),
            if (resets != null)
              _Resets(
                key: const ValueKey(#resets),
                vendor: vendor,
                left: resets,
                firstExpires: provider?.firstResetExpires,
                now: now,
                // Reset now would spend one for nothing while every window
                // reads all left (n6).
                nothingUsed: nothingUsed(machine, kind),
              ),
          ],
        ),
      ],
    );
    if (first) return column;
    return Container(
      padding: const EdgeInsets.only(top: _overHead),
      decoration: BoxDecoration(
        border: PixelBorder.of(context, top: BorderSide(color: palette.line)),
      ),
      child: column,
    );
  }
}

/// One of an agent's windows (design page 24's `.wn`; design page 28's
/// `#usage`): its name, its bar with its pace mark, what's left, its bar
/// and figure coloured by its level, and when it resets; a window not read
/// yet reads – on an empty bar. A combined one says when it next resets,
/// and resting on those words names each one's reset (design page 66). Its
/// eye stands after its words (`.eye`): it shows as the pointer rests on
/// the row, which takes its ground (`.wn.hv`), each fading in as a change
/// of state does (motion.md), and stays, crossed, on a window kept off the
/// status bar. In the phone's sheet it is one line at the phone's size, its
/// name, its bar, what's left and when it resets, as "1d 12h", nothing
/// under its bar (page 66's `#phone-one`; panels/p2 A), and a tap on it
/// says what resting on its mark and its words says on the desktop, its
/// ground under it while it does (`#phone-tap`).
class _Window extends HookWidget {
  const _Window({
    super.key,
    required this.name,
    required this.window,
    required this.now,
    required this.cause,
    this.combined,
    this.out = false,
    this.muted = false,
    this.eye,
  });

  /// Its eye, muted after its words: open while its figure [shown] on the
  /// status bar, crossed while it's kept off, a click on it turning it
  /// ([onToggle]); none in a combined row's subscriptions opened, nor in
  /// an agent's apart but the one whose windows the status bar shows
  /// (S383), and none in the phone's sheet.
  final ({bool shown, VoidCallback onToggle})? eye;

  /// Which window, by its name ([windowNameOf]), as 5 h, Week or Fable ·
  /// week.
  final String name;

  /// The window across Claude's subscriptions, its bar their rooms one
  /// after the other and its figure what's left in all, with one pace mark
  /// for the whole bar (L385), in place of [window].
  final CombinedWindow? combined;

  /// Whether its subscription is out, as one that says "none until …":
  /// no pace mark ([paceOf]).
  final bool out;

  /// Whether its name and words are muted, as an opened subscription's out
  /// of its week.
  final bool muted;

  /// What moved its reading, which its bar moves by.
  final ShareCause cause;

  final UsageWindow? window;
  final DateTime now;

  /// How tall a row is, the room between its columns, and their widths, as
  /// design page 28 sets them: its name's, its figure's, its words' and its
  /// eye's; and how far its ground reaches past its ends as the pointer
  /// rests on it.
  static const _height = 28.0;
  static const _gap = 10.0;
  static const _name = 96.0;
  static const _figure = 64.0;
  static const _words = 108.0;
  static const _eye = 22.0;
  static const _groundOut = 6.0;

  /// In the phone's sheet: its line's height and the room over and under
  /// it, its name's and its figure's widths and its reset's least, and how far its
  /// ground reaches past its ends while a tap's tip shows (page 66's
  /// `.pw.one` and `.ps .tap`). Its name is as wide as the desktop's, for a
  /// window's name and its length.
  static const _sheetLine = 24.0;
  static const _sheetRoom = 3.0;
  static const _sheetName = _name;
  static const _sheetFigure = 76.0;
  static const _sheetReset = 52.0;
  static const _sheetGroundOut = 8.0;

  @override
  Widget build(BuildContext context) {
    final palette = Palette.of(context);
    final hours = Hours.of(context);
    final sheet = Popover.inSheet(context);
    final hovered = useState(false);
    final window = this.window;
    final combined = this.combined;
    final figure = combined?.left ?? leftOf(window);
    final level = levelColour(palette, figure.level);
    final muted = TextStyle(color: palette.ink3);
    final paceSays = switch ((combined, window)) {
      (final combined?, _) => combined.paceTipAt(now, hours),
      (null, final window?) => paceTip(window, now, hours, out: out),
      (null, null) => null,
    };
    final resetsSay = combined?.resetsTipAt(now, hours);
    final bar = MachineBar(
      share: figure.shown,
      parts: combined?.rooms,
      cause: cause,
      fill: level,
      pace: switch ((combined, window)) {
        (final combined?, _) => combined.paceAt(now),
        (null, final window?) => paceOf(window, now, out: out),
        (null, null) => null,
      },
      // In the phone's sheet, a tap on the row says it.
      paceTip: sheet ? null : paceSays,
    );
    final left = Text(
      figure.shown == null ? figure.label : '${figure.label} left',
      textAlign: TextAlign.right,
      maxLines: 1,
      softWrap: false,
      style: TextStyle(
        fontFamily: Fonts.mono,
        fontSize: sheet ? FontSizes.s : 11.5,
        fontWeight: FontWeight.w500,
        height: 1,
        fontFeatures: const [FontFeature.tabularFigures()],
        color: level ?? palette.ink,
      ),
    );
    final named = _Words(
      name,
      style: TextStyle(color: this.muted ? palette.ink3 : palette.ink2),
    );
    // A combined one's, the soonest of the resets it combines.
    final resets = switch (combined) {
      final combined? => resetsWords(combined.resetAfter(now), now),
      null => resetsWords(window?.resetsAt, now),
    };
    if (!sheet) {
      final eye = this.eye;
      final words = _Words(resets ?? '', style: muted);
      final row = SizedBox(
        height: _height,
        child: Row(
          spacing: _gap,
          children: [
            SizedBox(width: _name, child: named),
            Expanded(child: bar),
            SizedBox(width: _figure, child: left),
            SizedBox(
              width: _words,
              child: switch (resetsSay) {
                // Over its words, as the pace mark's stands over its bar
                // (page 66's `.tw`).
                final says? => Tip(tip: says, above: true, child: words),
                null => words,
              },
            ),
            SizedBox(
              width: _eye,
              child: switch (eye) {
                // Shown as the pointer rests on the row; kept off, it
                // stays, crossed. A screen reader finds it and clicks it
                // either way; the pointer can reach it only over its row,
                // where it shows.
                final eye? => StateFade(
                  on: hovered.value || !eye.shown,
                  builder: (context, t, child) => Opacity(
                    opacity: t,
                    alwaysIncludeSemantics: true,
                    child: child,
                  ),
                  child: _Eye(shown: eye.shown, onToggle: eye.onToggle),
                ),
                null => null,
              },
            ),
          ],
        ),
      );
      if (eye == null) return row;
      return MouseRegion(
        onEnter: (_) => hovered.value = true,
        onExit: (_) => hovered.value = false,
        child: RowGround(on: hovered.value, out: _groundOut, child: row),
      );
    }
    // When it resets, short, as the status bar says it: a combined one's,
    // the soonest of those it combines.
    final reset = resetLabel(
      combined?.resetAfter(now) ?? window?.resetsAt,
      now,
    );
    final resetsAt = Text(
      reset ?? '',
      textAlign: TextAlign.right,
      maxLines: 1,
      softWrap: false,
      style: muted.copyWith(fontFeatures: const [FontFeature.tabularFigures()]),
    );
    final row = Padding(
      padding: const EdgeInsets.symmetric(vertical: _sheetRoom),
      // With the phone's text larger, its bar and when it resets stand under
      // its name and its figure, which leave them no room beside (A496).
      child: TextSize.larger(context)
          ? Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Row(
                  spacing: _gap,
                  children: [
                    Expanded(child: named),
                    left,
                  ],
                ),
                Row(
                  spacing: _gap,
                  children: [
                    Expanded(child: bar),
                    resetsAt,
                  ],
                ),
              ],
            )
          : SizedBox(
              height: _sheetLine,
              child: Row(
                spacing: _gap,
                children: [
                  SizedBox(width: _sheetName, child: named),
                  Expanded(child: bar),
                  SizedBox(width: _sheetFigure, child: left),
                  // As wide as a later year's day needs, as "Jan 15, 2027".
                  ConstrainedBox(
                    constraints: const BoxConstraints(minWidth: _sheetReset),
                    child: resetsAt,
                  ),
                ],
              ),
            ),
    );
    // Its pace, then a combined one's resets, as resting on its mark and
    // on its words says them on the desktop.
    final says = [?paceSays, ?resetsSay].join('\n');
    if (says.isEmpty) return row;
    return TapTip(
      tip: says,
      builder: (context, shown) =>
          RowGround(on: shown, out: _sheetGroundOut, child: row),
    );
  }
}

/// A window's eye (the providers page's `.eye`; design page 28's), muted:
/// open while its figure shows on the status bar, crossed while it's kept
/// off, its label, and so its tip (L270), saying what a click does.
class _Eye extends StatelessWidget {
  const _Eye({required this.shown, required this.onToggle});

  final bool shown;
  final VoidCallback onToggle;

  @override
  Widget build(BuildContext context) => IconButtonGhost(
    glyph: shown ? Glyphs.eye : Glyphs.eyeOff,
    label: shown ? 'Hide from the status bar' : 'Show on the status bar',
    color: Palette.of(context).ink3,
    onPressed: onToggle,
  );
}

/// A row's words, on one line, ending in … where they don't fit.
class _Words extends StatelessWidget {
  const _Words(this.text, {this.style});

  final String text;
  final TextStyle? style;

  @override
  Widget build(BuildContext context) =>
      Text(text, maxLines: 1, overflow: TextOverflow.ellipsis, style: style);
}

/// Under Claude's combined bars (design page 32's `.runs`): how many chats
/// run on each subscription with room, then when each out of its week
/// comes back, as "Main · none until Mon 09:00", and which has a token
/// Claude hasn't confirmed yet (S779). In the phone's sheet it
/// stands a little further from the last bar than the bars stand apart
/// (design page 66's n2).
class _Runs extends StatelessWidget {
  const _Runs({super.key, required this.subscriptions, required this.now});

  /// Its agent's subscriptions, Main first.
  final List<Subscription> subscriptions;
  final DateTime now;

  /// How tall its line is, and the room over it in the phone's sheet.
  static const _height = 26.0;
  static const _sheetOver = 6.0;

  @override
  Widget build(BuildContext context) {
    final palette = Palette.of(context);
    final hours = Hours.of(context);
    final sheet = Popover.inSheet(context);
    final over = sheet ? _sheetOver : 0.0;
    // As tall as its lines with the phone's text larger, which stand one
    // subscription each (A497).
    final grows = TextSize.larger(context);
    return Container(
      height: grows ? null : _height + over,
      constraints: grows ? BoxConstraints(minHeight: _height + over) : null,
      padding: EdgeInsets.only(top: over),
      child: Align(
        alignment: Alignment.centerLeft,
        child: Wrap(
          spacing: 18,
          children: [
            for (final each in [
              ...subscriptions.where((each) => each.outUntil == null),
              ...subscriptions.where((each) => each.outUntil != null),
            ])
              Text.rich(
                TextSpan(
                  children: [
                    TextSpan(
                      text: each.name,
                      style: TextStyle(
                        fontWeight: FontWeight.w600,
                        color: palette.ink2,
                      ),
                    ),
                    TextSpan(
                      text: switch ((each.outUntil, each.chats)) {
                        (final out?, _) =>
                          ' · none until ${tryLabel(out, now, hours)}',
                        (null, 0) => ' · no chats',
                        (null, final chats) =>
                          ' · ${countLabel(chats, 'chat')}',
                      },
                    ),
                    if (each.unconfirmedSince != null)
                      const TextSpan(text: ' · $_unconfirmed'),
                  ],
                ),
                style: TextStyle(
                  fontSize: sheet ? FontSizes.s : FontSizes.xs,
                  color: palette.ink3,
                ),
              ),
          ],
        ),
      ),
    );
  }
}

/// What a subscription says while its agent hasn't confirmed its token
/// (S779).
const _unconfirmed = 'token not confirmed yet';

/// [child], with the tip of a look of Ruddr's at a subscription that
/// brought none of [vendor]'s figures, as it ended at [looked] (S663): none
/// without one.
class _LookedTip extends StatelessWidget {
  const _LookedTip({
    required this.looked,
    required this.vendor,
    required this.now,
    required this.child,
  });

  final DateTime? looked;
  final String vendor;
  final DateTime now;
  final Widget child;

  @override
  Widget build(BuildContext context) => switch (looked) {
    // A tap shows it on the phone, where a long press on the head asks
    // Remove.
    final at? => Tip(
      tip: lookedTip(vendor, at, now, Hours.of(context)),
      onPhoneTap: true,
      child: child,
    ),
    null => child,
  };
}

/// What the tip of a subscription's "nothing new" and "read N min ago"
/// says once Ruddr's look at [at] brought none of [vendor]'s figures (S663):
/// "Ruddr looked at 16:43, and Claude gave no figures."
String lookedTip(String vendor, DateTime at, DateTime now, Hours hours) =>
    'Checked at ${sinceTimeLabel(at, now, hours)}. $vendor reported no usage.';

/// One of an agent's subscriptions as its combined row opens (the providers
/// page's `#open`), or as each of an agent's stands apart, as Grok's not
/// read yet (S383) or on a tier no plan names (S411), apart from the one
/// before by space alone (p2 A): its head, with its name and, on plans,
/// its plan, a token's a chip that changes it and Main's as its login names
/// it, a login file's its tier as read (design page 83), with "not
/// combined" where no plan's name names it; its token's end within its
/// last 30 days, in the warning's ink in its last week, when it was read
/// once that's over 10 minutes ago, and how Ruddr's look at it goes and
/// ended, for a minute (L660); how many chats run on it, or until
/// when none can, while it has no room (p3 A); and, but for Main, Remove,
/// shown as the pointer rests on it ([_Remove]). Then its own windows,
/// muted while it has no room, each with its eye where it's given one
/// ([eyeOf]). One whose token its agent hasn't confirmed says so (S779);
/// and one whose token it refused after all, given its [onAgain], says
/// that alone, with Add again beside Remove.
class _SubscriptionBlock extends HookWidget {
  const _SubscriptionBlock({
    super.key,
    required this.subscription,
    required this.vendor,
    required this.now,
    required this.first,
    this.eyeOf,
    this.onAgain,
  });

  final Subscription subscription;

  /// What Add again does, for one its agent refused the token of after it
  /// was added (S779), which nothing runs on; null for one that's kept.
  final VoidCallback? onAgain;

  /// Its agent, whose subscriptions are tokens on plans
  /// ([AgentCan.subscriptions]), which its head names, or login files on
  /// tiers ([AgentCan.loginSubscriptions]), which it names as read.
  final AgentDescriptor vendor;

  /// The eye of each of its windows, by its name, as its agent's row gives
  /// it: the subscription's whose windows the status bar shows, of an
  /// agent whose subscriptions stand apart (S383); none in a combined row
  /// opened, whose eyes are on its row closed.
  final ({bool shown, VoidCallback onToggle})? Function(String name)? eyeOf;
  final DateTime now;

  /// Whether it is the first, with no room over it.
  final bool first;

  /// How tall its head is, and the room between two subscriptions.
  static const _head = 24.0;
  static const _apart = 12.0;

  /// The room between what stands on its head.
  static const _spacing = 8.0;

  /// How much of a row's ground its own takes (design page 83's `.gs.hv`).
  static const _groundShare = .45;

  @override
  Widget build(BuildContext context) {
    final palette = Palette.of(context);
    final hours = Hours.of(context);
    final sheet = Popover.inSheet(context);
    final small = sheet ? FontSizes.s : FontSizes.xs;
    final subscription = this.subscription;
    final onAgain = this.onAgain;
    final refused = onAgain != null;
    final plans = vendor.can.contains(AgentCan.subscriptions);
    final tiers = vendor.can.contains(AgentCan.loginSubscriptions);
    final out = subscription.outUntil;
    final ends = subscription.tokenEnds;
    final readAt = subscription.readAt;
    final looking = subscription.lookingSince != null;
    // Remove shows as the pointer rests on it, and a long press on its
    // head asks it on the phone (design page 83's `#remove`).
    final resting = useState(false);
    final asked = useState(0);
    // Its icon and its ground stay while its question is open, the pointer
    // gone to it.
    final asking = useState(false);
    // A refused one's actions stay on the phone, which has no pointer to
    // rest: its row is there for them alone.
    final rested = resting.value || asking.value;
    final lit = rested || (sheet && refused);
    // Ruddr's look at it with no message comes first, as it runs (S663),
    // then how it ended (L660), for where the rest finds no room: one that
    // brought no figures leaves the last ones' age as it was.
    final justRead = !looking && _justLooked(subscription.broughtAt, now);
    final says = <TextSpan?>[
      if (refused)
        TextSpan(
          text: "${vendor.name} didn't accept this token",
          style: TextStyle(color: palette.levelBad),
        ),
      if (looking)
        const TextSpan(text: 'reading…')
      else if (justRead)
        const TextSpan(text: 'read just now')
      else if (_justLooked(subscription.lookedAt, now))
        const TextSpan(text: 'no new figures'),
      if (subscription.unconfirmedSince != null)
        const TextSpan(text: _unconfirmed),
      if (ends != null)
        switch (ends) {
          _ when !ends.isAfter(now) => TextSpan(
            text: 'ended',
            style: TextStyle(color: palette.levelBad),
          ),
          _ when ends.difference(now) <= tokenAnnounced => TextSpan(
            text: 'ends ${tryLabel(ends, now, hours)}',
            style: TextStyle(color: palette.levelWarn),
          ),
          _ when ends.difference(now) <= tokenShown => TextSpan(
            text: 'ends ${tryLabel(ends, now, hours)}',
          ),
          _ => null,
        },
      if (!looking &&
          !justRead &&
          readAt != null &&
          now.difference(readAt) >= readShown)
        TextSpan(text: 'read ${spanLabel(now.difference(readAt))} ago'),
    ].nonNulls.toList();
    // Where it says that its token isn't confirmed yet, but for one its
    // agent refused, which says that first.
    final confirmedAt = says.indexWhere((span) => span.text == _unconfirmed);
    final unconfirmed = !refused && confirmedAt >= 0;
    // A look that brought no figures leaves their age as it was, and its
    // tip says when it looked (S663).
    final looked = looking ? null : subscription.lookedAt;
    final plan = subscription.plan;
    final id = subscription.id;
    final tier = subscription.tier;
    // Its name gives way before what stands after it, as an account's
    // long email does on the phone: it ends in an ellipsis.
    final name = Flexible(
      child: Text(
        subscription.name,
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
        style: const TextStyle(
          fontSize: FontSizes.s,
          fontWeight: FontWeight.w600,
        ),
      ),
    );
    final quiet = TextStyle(fontSize: small, color: palette.ink3);
    // A token's plan, which it can't say, is yours to set; Main's is its
    // login's.
    final chip = plans && !subscription.login && id != null && !refused
        ? _PlanChip(
            id: id,
            vendor: vendor.kind,
            plan: plan,
            name: subscription.name,
          )
        : null;
    final beside = [
      if (chip == null) ...[
        if (plans && plan != null) Text(plan.label, style: quiet),
        // A login file's tier, as read, never asked (grok-subs/p2 A); one no
        // plan's name names stands apart, and says so.
        if (tiers && tier != null) ...[
          Text(tier, style: quiet),
          if (subscription.weighedBy == null)
            Tip(
              tip:
                  "${vendor.name} doesn't publish the limits of $tier, so it's "
                  'counted apart',
              onPhone: true,
              child: Text('counted apart', style: quiet),
            ),
        ],
      ],
    ];
    final said = says.isEmpty
        ? null
        : _LookedTip(
            looked: looked,
            vendor: vendor.name,
            now: now,
            child: Text.rich(
              TextSpan(
                children: [
                  for (final (index, span) in says.indexed) ...[
                    if (index > 0) const TextSpan(text: ' · '),
                    span,
                  ],
                ],
              ),
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: quiet,
            ),
          );
    // What stands after its name takes a line under it where the phone's
    // text is larger, which leaves the two too little on one (A496), and so
    // does what its token waits for on the phone: why its agent refused it,
    // beside its two actions, or that it isn't confirmed yet.
    final tokenSays = refused || subscription.unconfirmedSince != null;
    final under =
        (TextSize.larger(context) || (sheet && tokenSays)) &&
        (chip != null || beside.isNotEmpty || said != null);
    // The chip's ground reaches into the room before it, so that its words
    // stand where Main's do (page 66's `.pc.gh`).
    final named = Row(
      mainAxisSize: MainAxisSize.min,
      spacing: _spacing - HeaderChip.bareInset,
      children: [name, ?chip],
    );
    final head = Row(
      spacing: _spacing,
      children: [
        Expanded(
          child: under
              ? Row(children: [name])
              : said != null && beside.isEmpty
              // Its name, with its chip, takes what the first of what's said
              // after it leaves, and half at the least; what's said takes
              // all that the name leaves (L660). While its token isn't
              // confirmed, what's said keeps its room up to that, which
              // stands until its agent answers (S779), and the name a
              // quarter at the least.
              ? WidthBuilder(
                  builder: (context, width) {
                    final room = math.max(0.0, width - _spacing);
                    final whole = says.take(unconfirmed ? confirmedAt + 1 : 1);
                    final kept = lineWidthOf(
                      context,
                      [
                        whole.map((span) => span.text).join(' · '),
                        if (whole.length < says.length) '…',
                      ].join(),
                      style: quiet,
                    ).ceilToDouble();
                    return Row(
                      spacing: _spacing,
                      children: [
                        ConstrainedBox(
                          constraints: BoxConstraints(
                            maxWidth: math.max(
                              room / (unconfirmed ? 4 : 2),
                              room - kept,
                            ),
                          ),
                          child: named,
                        ),
                        Flexible(child: said),
                      ],
                    );
                  },
                )
              : Row(
                  spacing: _spacing,
                  children: [
                    if (chip != null) Flexible(child: named) else name,
                    ...beside,
                    if (said != null) Flexible(child: said),
                  ],
                ),
        ),
        if (onAgain == null)
          Text(
            switch ((out, subscription.chats)) {
              (final out?, _) => 'none until ${tryLabel(out, now, hours)}',
              (null, 0) => 'no chats',
              (null, final chats) => countLabel(chats, 'chat'),
            },
            style: TextStyle(
              fontSize: small,
              color: out == null ? palette.ink2 : palette.ink3,
            ),
          )
        else
          _HeadAction(
            glyph: Glyphs.plus,
            label: 'Add ${subscription.name} again',
            shown: lit,
            onPressed: onAgain,
          ),
        if (id != null)
          _Remove(
            id: id,
            subscription: subscription,
            vendor: vendor,
            refused: refused,
            shown: lit,
            asked: asked.value,
            onAsk: (open) => asking.value = open,
          ),
      ],
    );
    return MouseRegion(
      onEnter: (_) => resting.value = true,
      onExit: (_) => resting.value = false,
      // On its ground while the pointer rests on one that has a Remove, or
      // its question is open (design page 83's `.gs.hv`), a share of a
      // row's, with a row's corner (S411).
      child: Padding(
        padding: EdgeInsets.only(top: first ? 0 : _apart),
        child: RowGround(
          on: id != null && rested,
          out: _Window._groundOut,
          share: _groundShare,
          corner: Radii.control(_Window._height),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              SizedBox(
                height: TextSize.box(context, _head),
                child: id == null
                    ? head
                    : GestureDetector(
                        behavior: HitTestBehavior.translucent,
                        onLongPress: sheet ? () => asked.value++ : null,
                        child: head,
                      ),
              ),
              if (under)
                Wrap(
                  spacing: 8,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  children: [?chip, ...beside, ?said],
                ),
              for (final (name, window) in windowsOfSubscription(subscription))
                _Window(
                  name: name,
                  window: window,
                  now: now,
                  cause: ShareCause.itsOwn,
                  out: out != null,
                  muted: out != null,
                  eye: eyeOf?.call(name),
                ),
            ],
          ),
        ),
      ),
    );
  }
}

/// An action on a subscription's head (design page 83's `#remove`): its
/// icon, shown while [shown], the pointer resting on its subscription, its
/// tip its [label].
class _HeadAction extends StatelessWidget {
  const _HeadAction({
    required this.glyph,
    required this.label,
    required this.shown,
    required this.onPressed,
  });

  final GlyphData glyph;
  final String label;
  final bool shown;
  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) => ShownFade(
    shown: shown,
    rest: IconButtonAtRest(label: label, onPressed: onPressed),
    child: IconButtonGhost(glyph: glyph, label: label, onPressed: onPressed),
  );
}

/// Remove on a subscription's head (design page 83's `#remove`;
/// subscriptions.md, *Grok's subscriptions*): its icon, shown while [shown],
/// the pointer resting on its subscription, its tip naming it; and its
/// question ([AskOnce]), asked once as the icon's click opens it, in place
/// on the desktop, or as [asked] changes, a long press on its head on the
/// phone, at the screen's centre (unpair/p1 B): "Remove Second?", what
/// goes, a login file's signed out first by its agent, a token just
/// forgotten, and where its chats start next, while any runs on it; or, of
/// one [refused], that its token went already; Cancel, and Remove on the
/// negative, which removes it on the server.
class _Remove extends ConsumerWidget {
  const _Remove({
    required this.id,
    required this.subscription,
    required this.vendor,
    required this.refused,
    required this.shown,
    required this.asked,
    required this.onAsk,
  });

  final int id;
  final Subscription subscription;
  final AgentDescriptor vendor;

  /// Whether its agent refused its token, which Ruddr forgot then (S779).
  final bool refused;

  /// Whether its icon shows, the pointer resting on its subscription.
  final bool shown;

  /// How many times a long press on its head asked it.
  final int asked;

  /// Told as its question opens, and as it closes.
  final ValueChanged<bool> onAsk;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final label = 'Remove ${subscription.name}';
    final chats = subscription.chats;
    // A login file's agent signs it out; a token just goes.
    final goes = refused
        ? 'Ruddr removed this token, as ${vendor.name} refused it.'
        : vendor.can.contains(AgentCan.loginSubscriptions)
        ? '${vendor.name} signs it out, and Ruddr forgets its login.'
        : 'Ruddr forgets its token.';
    final next = switch (chats) {
      0 => null,
      1 => 'Its chat starts on Main from its next start.',
      _ => 'Its $chats chats start on Main from their next start.',
    };
    // Its question stands though the subscription goes from under it.
    final press = ref.watch(pcPressProvider);
    return AskOnce(
      title: '$label?',
      words: [goes, ?next].join(' '),
      yes: 'Remove',
      onYes: () {
        if (press.why case final why?) return why;
        unawaited(
          press.goes(
            (backend) => backend.removeSubscription(id),
            'while removing a subscription',
            of: subscription.name,
          ),
        );
        return null;
      },
      openOn: asked,
      onOpen: onAsk,
      anchor: (context, ask) => _HeadAction(
        glyph: Glyphs.trash,
        label: label,
        shown: shown,
        onPressed: ask,
      ),
    );
  }
}

/// Sets the plans you pick on the tokens' rows (subscriptions.md,
/// *Providers*), each an act of yours ([subscriptionActs]; A426): its
/// chip, and all that weighs the subscription by its plan, read it from the
/// frame you pick it, until the server answered it and its next reading
/// tells it, or tells another plan since, as another device's. Picks go to
/// the server in turn, so that the last one is the plan it keeps, however
/// its answers come; one it refuses goes back, the toast saying why.
final planPicksProvider = Provider<PlanPicks>(PlanPicks.new);

class PlanPicks {
  PlanPicks(this._ref);

  final Ref _ref;

  /// The last pick of each subscription sent in turn, which the next one
  /// waits for, by its id.
  final _turns = <int, Future<void>>{};

  /// Sets the plan of subscription [id], [name], to [plan]
  /// ([Backend.setSubscriptionPlan]).
  void pick(int id, SubscriptionPlan plan, {required String name}) {
    final before = _turns[id] ?? Future<void>.value();
    late final Future<void> turn;
    turn = _turns[id] = _ref
        .read(actsProvider.notifier)
        .act([
          Touch<Subscription>(
            subscriptionActs,
            id,
            makes: (held) => held.withPlan(plan),
            shows: (held) => held.plan == plan,
            reads: (held) => held.plan,
          ),
        ], () => before.then((_) => _send(id, plan)))
        .then(
          (_) {},
          onError: (Object error, StackTrace stack) {
            if (!_ref.mounted) return;
            _ref
                .read(pcPressProvider)
                .failed(
                  error,
                  stack,
                  "while setting a subscription's plan",
                  of: name,
                );
          },
        )
        .whenComplete(() {
          if (identical(_turns[id], turn)) _turns.remove(id);
        });
  }

  Future<void> _send(int id, SubscriptionPlan plan) =>
      _ref.read(backendProvider).setSubscriptionPlan(id, plan);
}

/// A token's plan on its subscription's head (subscriptions.md,
/// *Providers*): a chip with no border, its words and its chevron, its
/// ground showing as the pointer rests on it (design page 66), "No plan
/// yet" while it has none, which opens Pro, Max and Ultra, its plan
/// checked; a pick sets it on the server,
/// which tells the machine's next reading. Your pick shows at once, and
/// the menu checks it, from the frame you pick it ([planPicksProvider]).
class _PlanChip extends ConsumerWidget {
  const _PlanChip({
    required this.id,
    required this.vendor,
    required this.plan,
    required this.name,
  });

  /// The subscription's id in the server's store, and its name, as the
  /// phone's sheet titles the menu.
  final int id;
  final String name;

  /// Its agent, whose plans the menu lists.
  final AgentKind vendor;

  /// Its plan, as the machine's reading says it.
  final SubscriptionPlan? plan;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final shown = plan;
    // Its menu stands though the subscription goes from under it.
    final picks = ref.watch(planPicksProvider);
    final press = ref.watch(pcPressProvider);
    return Popover(
      anchor: (context, toggle) => HeaderChip(
        label: shown?.label ?? 'No plan yet',
        outlined: true,
        bare: true,
        small: !Popover.inSheet(context),
        onTap: toggle,
      ),
      panel: (context, close) => MenuPanel(
        width: _width,
        sheetTitle: Text("$name's plan"),
        children: [
          for (final each in SubscriptionPlan.of(vendor))
            MenuItem(
              label: each.label,
              chosen: each == shown,
              onTap: () {
                if (each != shown && !press.reaches()) return;
                close();
                if (each != shown) picks.pick(id, each, name: name);
              },
            ),
        ],
      ),
    );
  }

  /// How wide its menu is.
  static const _width = 160.0;
}

/// Add a subscription of [vendor]'s, in Providers' place, as its
/// subscriptions are added: a token's by pasting it ([_AddToken]), as
/// Claude's; a login file's by signing in in its terminal ([_SignIn]), as
/// Grok's (S411) and Codex's (A449).
class AddSubscription extends StatelessWidget {
  const AddSubscription({
    super.key,
    required this.vendor,
    required this.onDone,
    this.again,
  });

  /// The agent whose subscription it adds.
  final AgentDescriptor vendor;

  /// The one its agent refused the token of, which it adds again (S779).
  final RefusedSubscription? again;

  /// What Cancel does, and what follows once the subscription is added:
  /// Providers comes back.
  final VoidCallback onDone;

  @override
  Widget build(BuildContext context) =>
      vendor.can.contains(AgentCan.loginSubscriptions)
      ? _SignIn(vendor: vendor, onDone: onDone)
      : _AddToken(vendor: vendor, again: again, onDone: onDone);
}

/// How many sign-ins Add opened, each its terminal's of its own
/// ([SignInTerminal.attempt]).
var _signIns = 0;

/// Add a subscription signed in by its agent's own login (design page 83's
/// `#grok`; subscriptions.md, *Grok's subscriptions*, *Codex's
/// subscriptions*), in Providers' place: its steps, as its sign-in goes,
/// page 83's code state, its link and code to open wherever you are
/// (grok-subs/p1 A), as Codex's (A449), or with how to sign in picked
/// first where its sign-in asks it ([AgentCan.signInMenu]), as Grok's
/// (S411's probe of 2.0.21); the sign-in's terminal, which the server runs
/// as its agent's login under a new login file and you type in, as a
/// terminal of yours (its words as its agent prints them); what Ruddr
/// keeps of it; and Cancel, its one button. Nothing is asked (p2 A): the
/// server names it by its account.
///
/// - **Kept:** once the server kept it, Providers comes back with it.
/// - **Not kept,** as a sign-in that didn't finish, or an account kept
///   already: its terminal stays, ended, and why stands under it, as a
///   token refused says it; Cancel goes back, and + starts again.
/// - **Cancel,** or ‹, ends the sign-in as its terminal goes: nothing is
///   kept.
class _SignIn extends HookConsumerWidget {
  const _SignIn({required this.vendor, required this.onDone});

  final AgentDescriptor vendor;
  final VoidCallback onDone;

  /// How tall its terminal is: room for Grok's menu, or its link over
  /// several lines, with its wait under it; Codex's link, its code and
  /// its warning whole, its welcome scrolled above them (A449).
  static const _terminal = 224.0;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final palette = Palette.of(context);
    final sheet = Popover.inSheet(context);
    final small = sheet ? FontSizes.s : FontSizes.xs;
    final terminal = useMemoized(
      () => SignInTerminal(vendor.kind, attempt: _signIns++),
    );
    final (over, refusal) = ref.watch(
      liveTerminalProvider(
        terminal,
      ).select((screen) => (screen.over, screen.refusal)),
    );
    // Kept: Providers comes back with it, after the frame that read it.
    useEffect(() {
      if (!over || refusal != null) return null;
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (context.mounted) onDone();
      });
      return null;
    }, [over, refusal]);
    final name = vendor.name;
    final why = switch (refusal) {
      final refusal? => ["Couldn't add it", ?whyOf(refusal)].join(' · '),
      null => null,
    };
    return _AddForm(
      foot: FootButtons(
        children: [
          Button(
            label: 'Cancel',
            look: ButtonLook.ghost,
            tall: sheet,
            onPressed: onDone,
          ),
        ],
      ),
      children: [
        _Steps(
          vendor.can.contains(AgentCan.signInMenu)
              ? [
                  'Pick how to sign in below, then open the link $name '
                      'prints, here or on your phone.',
                  'Sign in with the other account.',
                  "Ruddr adds it once you're signed in.",
                ]
              : [
                  'Open the link $name prints below, here or on your phone.',
                  'Enter its code, and sign in with the other account.',
                  "Ruddr adds it once you're signed in.",
                ],
        ),
        Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          spacing: 6,
          children: [
            SizedBox(
              height: _terminal,
              child: ClipRRect(
                borderRadius: BorderRadius.circular(Radii.card),
                child: sheet
                    ? PhoneYourTerminal(terminal: terminal)
                    : YourTerminalView(terminal: terminal),
              ),
            ),
            if (why != null)
              Text(
                why,
                style: TextStyle(fontSize: small, color: palette.levelBad),
              ),
          ],
        ),
        Text(
          'Ruddr keeps its login in a folder of its own and gives it only to '
          "the chats it starts on this subscription. $name's settings and "
          'sessions stay one for all.',
          style: TextStyle(fontSize: small, height: 1.5, color: palette.ink3),
        ),
      ],
    );
  }
}

/// Add a subscription's form: its [children], then its buttons, [foot].
///
/// On the desktop, where the panel has no room for all of it, as in a low
/// window, its children scroll over its buttons, which stay in sight, a line
/// between them while more stands below (A649). The phone's sheet scrolls
/// whole.
class _AddForm extends StatelessWidget {
  const _AddForm({required this.foot, required this.children});

  final Widget foot;
  final List<Widget> children;

  /// The room between its parts.
  static const _gap = 14.0;

  @override
  Widget build(BuildContext context) {
    final fields = Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: _gap,
      children: children,
    );
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: _gap,
      children: [
        if (Popover.inSheet(context))
          fields
        else
          Flexible(
            child: GlideScrollView(bars: BarsAt.foot, child: fields),
          ),
        foot,
      ],
    );
  }
}

/// Add's numbered steps (design page 32's `#p-add`, page 83's `.ga-steps`):
/// each its number in a round ground, then its words.
class _Steps extends StatelessWidget {
  const _Steps(this.steps);

  /// Each step's words, as spans, in order.
  final List<Object> steps;

  @override
  Widget build(BuildContext context) {
    final palette = Palette.of(context);
    final tall = TextSize.box(context, 20);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: 8,
      children: [
        for (final (index, words) in steps.indexed)
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            spacing: 8,
            children: [
              Container(
                width: tall,
                height: tall,
                alignment: Alignment.center,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: palette.hoverRaised,
                ),
                child: Text(
                  '${index + 1}',
                  style: const TextStyle(fontSize: 11),
                ),
              ),
              Expanded(
                child: Text.rich(switch (words) {
                  final List<InlineSpan> spans => TextSpan(children: spans),
                  _ => TextSpan(text: '$words'),
                }, style: const TextStyle(height: 1.45)),
              ),
            ],
          ),
      ],
    );
  }
}

/// Add a Claude subscription (design page 32's `#p-add`, and the providers
/// page's `#open` at its +; subscriptions.md, *Providers*), in Providers'
/// place: its steps, to run `claude setup-token` in a terminal of yours,
/// sign in with the other account and paste the token it prints; its name,
/// and its token, masked; its plan, Pro, Max or Ultra, none picked at
/// first, since Add guesses nothing (n9), with why it's asked under it; and
/// Add, on the ink as what you do on your own time is (shell.md), beside
/// Cancel, which takes all three. One it refused the token of, added
/// [again], comes with its name and its plan (S779).
///
/// Add sends them to the server, which has Claude check the token, "Asking
/// Claude…" in its words' place meanwhile:
///
/// - **Added:** Providers comes back with it.
/// - **Refused:** why stands under the token, Add standing to try again.
/// - **Added, not confirmed** (S779), Claude not answering in time: that
///   stands there, with Done alone, until Claude answers after all: its yes
///   brings Providers back; its no says that it refused the token, with Add
///   again.
class _AddToken extends HookConsumerWidget {
  const _AddToken({required this.vendor, required this.onDone, this.again});

  /// The agent whose token it adds, whose plans it offers.
  final AgentDescriptor vendor;

  /// The one it refused the token of, whose name and plan it starts from.
  final RefusedSubscription? again;

  /// What Cancel does, and Add once the subscription is added: Providers
  /// comes back.
  final VoidCallback onDone;

  /// How tall a field is, and the room between its label and it.
  static const _field = 32.0;

  /// What [machine]'s reading says became of [vendor]'s subscription [id],
  /// kept unconfirmed: whether it's confirmed, or what refused it; neither
  /// while it still waits.
  static ({bool confirmed, RefusedSubscription? refused}) _becameOf(
    Machine? machine,
    AgentKind vendor,
    int? id,
  ) => machine == null || id == null
      ? (confirmed: false, refused: null)
      : (
          confirmed: machine
              .subscriptionsOf(vendor)
              .any((each) => each.id == id && each.unconfirmedSince == null),
          refused: providerOf(
            machine,
            vendor,
          )?.refused.where((each) => each.id == id).firstOrNull,
        );

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final palette = Palette.of(context);
    final sheet = Popover.inSheet(context);
    final small = sheet ? FontSizes.s : FontSizes.xs;
    final name = useTextEditingController(text: again?.name);
    final token = useTextEditingController();
    useListenable(name);
    useListenable(token);
    final plan = useState<SubscriptionPlan?>(again?.plan);
    final adding = useState(false);
    final failure = useState<Object?>(null);
    // The one it added unconfirmed, by its id, and what became of it since
    // (S779).
    final added = useState<int?>(null);
    final (:confirmed, :refused) = ref.watch(
      machineProvider.select(
        (reading) => _becameOf(reading.value, vendor.kind, added.value),
      ),
    );
    final unconfirmed = added.value != null && refused == null;
    // Confirmed: Providers comes back with it, after the frame that read it.
    useEffect(() {
      if (!confirmed) return null;
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (context.mounted) onDone();
      });
      return null;
    }, [confirmed]);
    final still = adding.value || unconfirmed;
    final ready =
        name.text.trim().isNotEmpty &&
        token.text.trim().isNotEmpty &&
        plan.value != null &&
        !still;
    Future<void> add() async {
      if (!ready) return;
      adding.value = true;
      failure.value = null;
      added.value = null;
      try {
        final kept = await ref
            .read(backendProvider)
            .addSubscription(
              name: name.text.trim(),
              token: token.text.trim(),
              plan: plan.value!,
            );
        if (!context.mounted) return;
        if (kept?.unconfirmedSince == null) return onDone();
        added.value = kept!.id;
        adding.value = false;
      } on Object catch (error) {
        if (!context.mounted) return;
        failure.value = error;
        adding.value = false;
      }
    }

    final code = TextStyle(
      fontFamily: Fonts.mono,
      fontSize: 11.5,
      color: palette.ink,
    );
    Widget field(String label, Widget input, {GlyphData? glyph}) => Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: 5,
      children: [
        ExcludeSemantics(
          child: Text(
            label,
            style: TextStyle(fontSize: small, color: palette.ink3),
          ),
        ),
        Container(
          height: _field,
          padding: const EdgeInsets.symmetric(horizontal: 10),
          decoration: BoxDecoration(
            color: palette.page,
            borderRadius: BorderRadius.circular(Radii.control(_field)),
            border: Border.all(color: palette.line2),
          ),
          child: Row(
            spacing: 8,
            children: [
              if (glyph != null) Glyph(glyph, size: 14, color: palette.ink3),
              Expanded(
                child: LabeledField(
                  label: label,
                  child: Material(
                    type: MaterialType.transparency,
                    child: input,
                  ),
                ),
              ),
            ],
          ),
        ),
      ],
    );
    InputDecoration hint(String? text) => InputDecoration(
      isCollapsed: true,
      contentPadding: EdgeInsets.zero,
      border: InputBorder.none,
      hintText: text,
      hintStyle: TextStyle(fontSize: FontSizes.s, color: palette.ink3),
      hintFadeDuration: Duration.zero,
    );
    final why = switch ((failure.value, refused)) {
      (final failure?, _) => ["Couldn't add it", ?whyOf(failure)].join(' · '),
      // It was added, then refused: "Couldn't add it" would say otherwise.
      (null, final refused?) => [
        "${vendor.name} didn't accept the token",
        if (refused.status case final status?) '($status)',
      ].join(' '),
      (null, null) => null,
    };
    return _AddForm(
      foot: FootButtons(
        children: [
          if (unconfirmed)
            Button(
              label: 'Done',
              look: ButtonLook.ink,
              tall: sheet,
              onPressed: onDone,
            )
          else ...[
            Button(
              label: 'Cancel',
              look: ButtonLook.ghost,
              tall: sheet,
              onPressed: onDone,
            ),
            Button(
              label: adding.value
                  ? 'Asking ${vendor.name}…'
                  : refused != null
                  ? 'Add again'
                  : 'Add',
              look: ButtonLook.ink,
              tall: sheet,
              onPressed: ready ? () => unawaited(add()) : null,
            ),
          ],
        ],
      ),
      children: [
        _Steps([
          <InlineSpan>[
            const TextSpan(text: 'In a terminal of yours, run '),
            TextSpan(text: 'claude setup-token', style: code),
            const TextSpan(text: '.'),
          ],
          'Sign in with the other account in the browser it opens.',
          'Paste the token it prints here. It lasts a year.',
        ]),
        field(
          'Its name',
          TextField(
            controller: name,
            readOnly: still,
            selectionWidthStyle: BoxWidthStyle.tight,
            contextMenuBuilder: fieldMenu,
            autofocus: again == null,
            maxLines: 1,
            cursorColor: palette.ink,
            style: TextStyle(
              fontSize: FontSizes.s,
              letterSpacing: 0,
              height: 1.2,
              color: palette.ink,
            ),
            decoration: hint('Second'),
          ),
        ),
        Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          spacing: 6,
          children: [
            field(
              'Its token',
              glyph: Glyphs.key,
              TextField(
                controller: token,
                readOnly: still,
                autofocus: again != null,
                selectionWidthStyle: BoxWidthStyle.tight,
                contextMenuBuilder: fieldMenu,
                obscureText: true,
                maxLines: 1,
                onSubmitted: (_) => unawaited(add()),
                cursorColor: palette.ink,
                style: TextStyle(
                  fontFamily: Fonts.mono,
                  fontSize: 12,
                  letterSpacing: 0,
                  height: 1.2,
                  color: palette.ink2,
                ),
                decoration: hint('sk-ant-oat01-…'),
              ),
            ),
            if (unconfirmed)
              Text(
                "Added. ${vendor.name} hasn't confirmed its token yet.",
                style: TextStyle(fontSize: small, color: palette.ink2),
              )
            else if (why != null)
              Text(
                why,
                style: TextStyle(fontSize: small, color: palette.levelBad),
              ),
          ],
        ),
        Text(
          'Ruddr keeps it in its store and gives it only to the agents it '
          'starts on this subscription. Your setup stays one: settings, '
          'skills and sessions are the same on both.',
          style: TextStyle(fontSize: small, height: 1.5, color: palette.ink3),
        ),
        // Its plan, which a token can't say (the providers page's `.sz`),
        // and why it's asked, in the owner's words (n9).
        Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          spacing: 5,
          children: [
            Text(
              'Its plan',
              style: TextStyle(fontSize: small, color: palette.ink3),
            ),
            Align(
              alignment: Alignment.centerLeft,
              child: Tabs<SubscriptionPlan?>(
                values: SubscriptionPlan.of(vendor.kind),
                chosen: plan.value,
                labelOf: (each) => each!.label,
                onChosen: (each) {
                  if (!still) plan.value = each;
                },
                height: sheet ? SheetSizes.tabs : 24,
              ),
            ),
            Text(
              'The plan information is used to calculate the combined weekly '
              'limits. It does not alter the functioning of the app and can '
              'be updated on its row at any time.',
              style: TextStyle(
                fontSize: small,
                height: 1.5,
                color: palette.ink3,
              ),
            ),
          ],
        ),
      ],
    );
  }
}

/// A window's bar (design page 24's `.pbar`): its [share] filled in
/// [fill], its level's colour, or plain, and empty while there is none;
/// with its pace mark at [pace], the share of its window's time still to
/// run, or a combined bar's ([CombinedWindow.paceAt]), standing over and
/// under it, resting on which says [paceTip] (machine/p5 A). A fill that
/// stops short of its mark is going faster than its window.
class MachineBar extends StatelessWidget {
  const MachineBar({
    super.key,
    required this.share,
    this.parts,
    this.cause = ShareCause.itsOwn,
    this.fill,
    this.pace,
    this.paceTip,
  });

  /// Its fill's parts, one after the other from the left, each a share of
  /// its length from 0 to 1, in place of [share]: Claude's subscriptions'
  /// rooms in its combined row (subscriptions.md, p2 A).
  final List<double>? parts;

  /// What moved its reading: your own action glides its fill in, and a
  /// reading of its own stands at once (A135's ruling).
  final ShareCause cause;

  /// The whole percent it fills, or null for none.
  final int? share;

  /// What it fills in; plain without one.
  final Color? fill;

  /// Where its pace mark stands, 0 to 1 of its length; none for no mark.
  final double? pace;

  /// What resting on its pace mark says.
  final String? paceTip;

  /// How tall the bar is, and its pace mark, which stands as far over it
  /// as under it.
  static const _height = 6.0;
  static const _mark = 14.0;

  /// How wide the pace mark is, and the room around it where the pointer
  /// rests on it.
  static const _markWidth = 2.0;
  static const _markRoom = 12.0;

  @override
  Widget build(BuildContext context) {
    final palette = Palette.of(context);
    final parts = this.parts;
    final track = ShareBar(
      share: switch ((parts, share)) {
        (final parts?, _) => parts.fold<double>(0, (sum, part) => sum + part),
        (null, final share?) => share / 100,
        (null, null) => null,
      },
      splits: [
        if (parts != null)
          for (var end = 1; end < parts.length; end++)
            parts.take(end).fold<double>(0, (sum, part) => sum + part),
      ],
      cause: cause,
      fill: fill,
      height: _height,
    );
    final pace = this.pace;
    final mark = Center(
      child: SizedBox(
        width: _markWidth,
        height: _mark,
        child: DecoratedBox(
          decoration: BoxDecoration(
            color: palette.ink,
            borderRadius: BorderRadius.circular(_markWidth / 2),
          ),
        ),
      ),
    );
    return SizedBox(
      height: _mark,
      child: LayoutBuilder(
        builder: (context, room) => Stack(
          clipBehavior: Clip.none,
          alignment: Alignment.center,
          children: [
            // Its track stands in one place whether its mark does or not,
            // so that a fill gliding in goes on as a reset takes the mark.
            Positioned(left: 0, right: 0, child: track),
            if (pace != null)
              Positioned(
                left: pace * room.maxWidth - _markRoom / 2,
                top: 0,
                bottom: 0,
                width: _markRoom,
                child: switch (paceTip) {
                  final tip? => Tip(tip: tip, above: true, child: mark),
                  null => mark,
                },
              ),
          ],
        ),
      ),
    );
  }
}

/// Reset now's tip while every window reads 100% left (n6).
const _nothingToReset = 'Nothing to reset';

/// An agent's resets, as Codex's (design page 24's `.rs`; machine/p4 A),
/// for one whose account holds them ([AgentCan.resets]): how many its
/// account holds, and when the first of them expires, muted after the
/// count, on the phone as the time until it, a tap on the row saying its
/// date as the rows' tips do ([TapTip]; page 66's `#desk` and `#phone-one`,
/// n3); one that never expires, or an account that gives the count alone,
/// reads the count alone. Reset now asks first in the app's own confirm
/// ([ResetSheet]), on the phone at the screen's centre ([AskOnce]; L538),
/// then has the agent reset its windows. The row says it
/// resets while it does, and the new count once Codex's account is read
/// again; or that it couldn't and why, Reset now staying. With none left,
/// the button goes, and the row reads the count, whatever failed before.
/// While every window reads 100% left, Reset now fades, its tip saying
/// there's nothing to reset (the providers page's `#codex`, n6). Ruddr
/// never spends a reset on its own. Where Reset now
/// stands outlives the panel ([resetNowProvider]): opened again while a
/// reset is under way, the row still says it resets.
class _Resets extends ConsumerWidget {
  const _Resets({
    super.key,
    required this.vendor,
    required this.left,
    required this.firstExpires,
    required this.now,
    required this.nothingUsed,
  });

  /// The agent whose account holds them.
  final AgentDescriptor vendor;

  /// How many resets the account holds.
  final int left;

  /// When the first of them expires, told against [now]; null when none
  /// does, or the account didn't say.
  final DateTime? firstExpires;
  final DateTime now;

  /// Whether every window reads 100% left, a reset spending one for
  /// nothing: Reset now fades, its tip saying why (n6).
  final bool nothingUsed;

  /// How tall the row is, on the desktop and in the phone's sheet.
  static const _height = 34.0;
  static const _sheetHeight = 44.0;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final palette = Palette.of(context);
    final hours = Hours.of(context);
    final sheet = Popover.inSheet(context);
    final (:underWay, :failure, asked: _) = ref.watch(
      resetNowProvider(vendor.kind),
    );
    // What the row says, and in the phone's sheet what a tap on it says:
    // the date the first expires, its row saying the time until it (n3).
    final (Widget words, String? says) = switch ((underWay, failure)) {
      (true, _) => (const _Words('Resetting…'), null),
      // Why the last one failed, while Reset now stands beside it to try
      // again. With none left, the count says so, as when another device
      // used the last one and the server refused this one.
      (false, final failure?) when left > 0 => (
        _Words(["Couldn't reset", ?whyOf(failure)].join(' · ')),
        null,
      ),
      _ => switch (firstExpires) {
        final at? when sheet => switch (resetLabel(at, now)) {
          final until? => (
            _Expiring(count: '$left available', expires: until),
            'The first expires ${tryLabel(at, now, hours)}',
          ),
          null => (_Words('$left available'), null),
        },
        final at? => (
          _Expiring(
            count: '$left available',
            expires: 'first expires ${tryLabel(at, now, hours)}',
          ),
          null,
        ),
        null => (_Words('$left available'), null),
      },
    };
    // What it asks stands though its row goes from under it.
    final resets = ref.watch(resetNowProvider(vendor.kind).notifier);
    final press = ref.watch(pcPressProvider);
    void reset() => unawaited(resets.reset());
    Widget resetNow(VoidCallback ask) {
      final button = Button(
        label: 'Reset now',
        small: !sheet,
        onPressed: underWay || nothingUsed ? null : ask,
      );
      return nothingUsed && !underWay
          ? Tip(tip: _nothingToReset, child: button)
          : button;
    }

    // On the phone, it asks at the screen's centre, as everything
    // that can't be undone does there (phone.md, *Unpair*; L538).
    final Widget? asks = left <= 0
        ? null
        : FormFactor.of(context) == FormFactor.phone
        ? AskOnce(
            title: ResetSheet.titleOf(vendor),
            words: ResetSheet.wordsOf(vendor, left),
            yes: 'Reset now',
            look: ButtonLook.ink,
            off: nothingUsed ? _nothingToReset : null,
            onYes: () {
              if (press.why case final why?) return why;
              reset();
              return null;
            },
            anchor: (context, ask) => resetNow(ask),
          )
        : Popover(
            sheetWidth: ResetSheet.width,
            anchor: (context, toggle) => resetNow(toggle),
            panel: (context, close) => ResetSheet(
              vendor: vendor,
              left: left,
              close: close,
              onReset: reset,
            ),
          );
    final named = _Words('Resets', style: TextStyle(color: palette.ink2));
    // With the phone's text larger, what asks stands under the count, which
    // it leaves no room beside (A496).
    final row = sheet && TextSize.larger(context)
        ? Padding(
            padding: const EdgeInsets.symmetric(vertical: _Window._sheetRoom),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.end,
              spacing: _Window._sheetRoom,
              children: [
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  spacing: _Window._gap,
                  children: [
                    named,
                    Flexible(child: words),
                  ],
                ),
                ?asks,
              ],
            ),
          )
        : SizedBox(
            height: sheet ? _sheetHeight : _height,
            child: Row(
              spacing: _Window._gap,
              children: [
                SizedBox(
                  width: sheet ? _Window._sheetName : _Window._name,
                  child: named,
                ),
                Expanded(child: words),
                ?asks,
              ],
            ),
          );
    if (says == null) return row;
    return TapTip(
      tip: says,
      builder: (context, shown) =>
          RowGround(on: shown, out: _Window._sheetGroundOut, child: row),
    );
  }
}

/// A count of resets and when the first expires (page 66), muted after
/// the count on one line: "first expires Thu 18:00" on the desktop, and in
/// the phone's sheet the time until it, as a bar's reset reads it
/// ([resetLabel]), "6d 3h" (panels n3). The count alone once that time
/// has come.
class _Expiring extends StatelessWidget {
  const _Expiring({required this.count, required this.expires});

  final String count;
  final String? expires;

  @override
  Widget build(BuildContext context) {
    final palette = Palette.of(context);
    return Text.rich(
      TextSpan(
        text: count,
        children: [
          if (expires case final expires?)
            TextSpan(
              text: ' · $expires',
              style: TextStyle(color: palette.ink3),
            ),
        ],
      ),
      maxLines: 1,
      overflow: TextOverflow.ellipsis,
    );
  }
}

/// Reset now's confirm (machine/p4 A), the app's own, as Delete's is: that
/// it uses one of the [left] resets the agent's account holds, or the last
/// of them, and that its windows start over now, by its name, as Codex's;
/// Cancel, and Reset now, which closes it and resets ([onReset]), or with the
/// PC out of reach stays and says so ([PcPress]). Reset now
/// fades as the row's does, its tip saying there's nothing to reset, once a
/// reading shows every one of its windows 100% left while it's open (n6).
class ResetSheet extends HookConsumerWidget {
  const ResetSheet({
    super.key,
    required this.vendor,
    required this.left,
    required this.close,
    required this.onReset,
  });

  /// The agent whose account holds them.
  final AgentDescriptor vendor;
  final int left;
  final VoidCallback close;
  final VoidCallback onReset;

  /// How wide it is over the window, as Delete's is.
  static const width = 520.0;

  /// What it asks, by [vendor]'s name, as Codex's: here, and at the phone's
  /// centre.
  static String titleOf(AgentDescriptor vendor) =>
      "Reset ${vendor.name}'s limits?";

  /// That it uses one of the [left] resets [vendor]'s account holds, or the
  /// last of them, and that its windows start over now.
  static String wordsOf(AgentDescriptor vendor, int left) {
    final uses = left == 1
        ? 'This uses the last reset your account holds.'
        : 'This uses one of the $left resets your account holds.';
    return "$uses ${vendor.name}'s limits start again from now.";
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final palette = Palette.of(context);
    final phone = Popover.inSheet(context);
    // It floats apart from the row, which it never rebuilds with: it reads
    // the machine itself.
    final nothing = ref.watch(
      machineProvider.select(
        (reading) => switch (reading.value) {
          final machine? => nothingUsed(machine, vendor.kind),
          null => false,
        },
      ),
    );
    final unreached = useState<String?>(null);
    final words = TextStyle(
      fontSize: FontSizes.s,
      height: 1.5,
      color: palette.ink3,
    );
    final reset = Button(
      label: 'Reset now',
      look: ButtonLook.ink,
      firstClickOnly: true,
      tall: phone,
      onPressed: nothing
          ? null
          : () {
              unreached.value = ref.read(pcPressProvider).why;
              if (unreached.value != null) return;
              close();
              onReset();
            },
    );
    return SheetPanel(
      width: width,
      padding: const EdgeInsets.fromLTRB(18, 16, 18, 16),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        spacing: 12,
        children: [
          SheetHead(glyph: Glyphs.reload, title: titleOf(vendor)),
          Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(wordsOf(vendor, left), style: words),
              AskedWhy(unreached.value, style: words),
            ],
          ),
          Padding(
            padding: const EdgeInsets.only(top: 4),
            child: FootButtons(
              children: [
                Button(
                  label: 'Cancel',
                  look: ButtonLook.ghost,
                  tall: phone,
                  onPressed: close,
                ),
                if (nothing) Tip(tip: _nothingToReset, child: reset) else reset,
              ],
            ),
          ),
        ],
      ),
    );
  }
}
