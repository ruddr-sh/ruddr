import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_hooks/flutter_hooks.dart';
import 'package:hooks_riverpod/hooks_riverpod.dart';

import '../backend/backend.dart';
import '../model/chat.dart';
import '../model/machine.dart';
import '../theme/motion.dart';
import '../theme/palette.dart';
import '../theme/tokens.dart';
import '../widgets/buttons.dart';
import '../widgets/glide_column.dart';
import '../widgets/glyph.dart';
import '../widgets/popover.dart';
import '../widgets/share_bar.dart';
import '../widgets/tip.dart';
import '../widgets/view_swap.dart';
import '../widgets/whole_pixels.dart';
import 'bar_panel.dart';
import 'chat_area.dart' show viewRise;
import 'machine_state.dart';
import 'on_its_way.dart' show whyOf;
import 'status_bar.dart' show markOf;
import 'time.dart';

/// The Providers panel (design page 24, `#d-prov` and `#d-pace`, and the
/// phone's `#p-pprov`; machine.md, *Providers*): each vendor, Claude then
/// Codex, under its mark, its name and when the server last read it, then
/// each of its windows as it reports them, and for Codex the resets its
/// account holds, with Reset now. Each vendor's account is read again as it
/// opens (S145), what it reads changing the panel in place.
///
/// It floats over the status bar's left end, as a vendor's figure opens it
/// ([BarPanel]); in the phone's sheet each window's words stand under its
/// bar.
class ProvidersPanel extends HookConsumerWidget {
  const ProvidersPanel({super.key, required this.onClose});

  /// What its ✕ does: it closes the panel.
  final VoidCallback onClose;

  /// Its width, as the page gives it.
  static const width = 432.0;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    useEffect(() {
      ref.read(backendProvider).readProviders().ignore();
      return null;
    }, const []);
    // Claude's combined row opened per subscription, and Add a
    // subscription in the panel's place (subscriptions.md, *Providers*).
    final opened = useState(false);
    final adding = useState(false);
    return BarPanel(
      title: adding.value ? 'Add a Claude subscription' : 'Providers',
      width: width,
      left: true,
      onBack: adding.value ? () => adding.value = false : null,
      onClose: onClose,
      // Add a subscription comes as another view, rising from below, and
      // its ‹ brings Providers back from above (motion.md).
      children: [
        ViewSwap(
          rise: adding.value ? viewRise : -viewRise,
          expand: false,
          child: adding.value
              ? AddSubscription(
                  key: const ValueKey(AddSubscription),
                  onDone: () => adding.value = false,
                )
              // Its vendors read the machine themselves, so that what
              // builds the panel again, as the status bar does at each of
              // the machine's readings, leaves them as they stand.
              : _Vendors(
                  key: const ValueKey(_Vendors),
                  opened: opened.value,
                  onOpen: () => opened.value = !opened.value,
                  onAdd: () => adding.value = true,
                ),
        ),
      ],
    );
  }
}

/// Providers' vendors, Claude then Codex, each [BarPanel.gap] under the one
/// before, as the machine's reading has them: drawn again only as what they
/// draw changes ([_Read]), or as their words change with the time.
class _Vendors extends HookConsumerWidget {
  const _Vendors({
    super.key,
    required this.opened,
    required this.onOpen,
    required this.onAdd,
  });

  /// Whether Claude's combined row is opened per subscription.
  final bool opened;

  /// What a click on its head does: it opens it, or closes it again.
  final VoidCallback onOpen;

  /// What Add a subscription does.
  final VoidCallback onAdd;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final machine = ref
        .watch(machineProvider.select((reading) => _Read(reading.value)))
        .machine;
    final now = useTime(
      ref.watch(clockProvider),
      (now) => _nextChange(machine, now),
    );
    // Codex's windows move by your Reset now; any other reading came on its
    // own (A135's ruling).
    final codexCause = useShareCause(
      [
        for (final window in machine.remaining)
          if (window.vendor == AgentKind.codex) window,
      ],
      ref.watch(codexResetProvider.select((reset) => reset.asked)),
      same: listEquals,
    );
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: BarPanel.gap(context),
      children: [
        for (final (index, vendor) in vendors.indexed)
          _Vendor(
            vendor: vendor,
            machine: machine,
            now: now,
            first: index == 0,
            cause: vendor == AgentKind.codex ? codexCause : ShareCause.itsOwn,
            opened: opened,
            onOpen: onOpen,
            onAdd: onAdd,
          ),
      ],
    );
  }

  /// When what the panel says next changes after [now] on its own: a
  /// window's reset counting down, its pace mark with it, a vendor's or a
  /// subscription's "read N min ago", or a token's end coming within the
  /// week.
  static DateTime? _nextChange(Machine machine, DateTime now) {
    DateTime? next = nextResetChange(machine, now);
    void take(DateTime at) {
      if (next == null || at.isBefore(next!)) next = at;
    }

    for (final subscription in machine.subscriptions) {
      final windows = Machine(remaining: subscription.windows);
      if (nextResetChange(windows, now) case final reset?) take(reset);
      if (subscription.tokenEnds case final ends?) {
        final announced = ends.subtract(tokenAnnounced);
        if (announced.isAfter(now)) take(announced);
      }
    }
    if (machine.providers.any((reading) => reading.readAt != null) ||
        machine.subscriptions.any((each) => each.readAt != null)) {
      take(archivedLabelChanges(now));
    }
    return next;
  }
}

/// How long before its token ends Providers says it does (subscriptions.md,
/// *Providers*): a week.
const tokenAnnounced = Duration(days: 7);

/// What Providers draws of the machine's reading: each vendor's windows,
/// and what the server last heard of it. Two are equal when they hold the
/// same, so that a reading that changes only the machine's own figures, its
/// CPU, its memory or what holds them, leaves the panel as it stands.
@immutable
class _Read {
  _Read(Machine? machine)
    : remaining = machine?.remaining ?? const [],
      providers = machine?.providers ?? const [],
      subscriptions = machine?.subscriptions ?? const [];

  final List<UsageWindow> remaining;
  final List<ProviderReading> providers;
  final List<Subscription> subscriptions;

  /// A machine that holds them alone, as the rows read it.
  Machine get machine => Machine(
    remaining: remaining,
    providers: providers,
    subscriptions: subscriptions,
  );

  @override
  bool operator ==(Object other) =>
      other is _Read &&
      listEquals(other.remaining, remaining) &&
      listEquals(other.providers, providers) &&
      listEquals(other.subscriptions, subscriptions);

  @override
  int get hashCode => Object.hash(
    Object.hashAll(remaining),
    Object.hashAll(providers),
    Object.hashAll(subscriptions),
  );
}

/// A vendor in Providers (design page 24's `.pv`): its head, with its mark,
/// its name and when it was read, then its windows, and for Codex its
/// resets once its account was read; past a line under the vendor before
/// it. Its rows come and go in place (motion.md).
class _Vendor extends ConsumerWidget {
  const _Vendor({
    required this.vendor,
    required this.machine,
    required this.now,
    required this.first,
    required this.cause,
    required this.opened,
    required this.onOpen,
    required this.onAdd,
  });

  final AgentKind vendor;
  final Machine machine;
  final DateTime now;

  /// Whether Claude's combined row is opened per subscription, what a
  /// click on its head does, and what Add a subscription does.
  final bool opened;
  final VoidCallback onOpen;
  final VoidCallback onAdd;

  /// What moved its windows' reading: your Reset now, or a reading of its
  /// own.
  final ShareCause cause;

  /// Whether it is the panel's first, with no line over it.
  final bool first;

  /// How tall its head is.
  static const _head = 28.0;

  /// The room between its line and the vendor's head under it.
  static const _overHead = 12.0;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final palette = Palette.of(context);
    final sheet = Popover.inSheet(context);
    final resets = vendor == AgentKind.codex
        ? providerOf(machine, vendor)?.resetsLeft
        : null;
    final claude = vendor == AgentKind.claude;
    final combined = claude && combinesClaude(machine);
    final read = readLabel(machine, vendor, now);
    final count = machine.subscriptions.length;
    final head = Row(
      spacing: 8,
      children: [
        Glyph(markOf(vendor), size: 16, color: palette.ink2),
        Text(
          ref.watch(agentProvider(vendor)).name,
          style: TextStyle(
            fontSize: sheet ? FontSizes.l : FontSizes.m,
            fontWeight: FontWeight.w600,
          ),
        ),
        Expanded(
          child: Text(
            combined ? '$count subscriptions · $read' : read,
            textAlign: TextAlign.right,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(
              fontSize: sheet ? FontSizes.s : FontSizes.xs,
              color: palette.ink3,
            ),
          ),
        ),
        if (combined)
          AnimatedRotation(
            turns: opened ? .5 : 0,
            duration: Motion.of(context).short,
            curve: Motion.curve,
            child: IconButtonGhost(
              glyph: Glyphs.chevronDown,
              label: opened ? 'Combine' : 'Each subscription',
              onPressed: onOpen,
            ),
          ),
      ],
    );
    final column = Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        SizedBox(
          height: _head,
          // A click anywhere on the combined row's head opens it per
          // subscription, and closes it again.
          child: combined
              ? MouseRegion(
                  cursor: SystemMouseCursors.click,
                  child: GestureDetector(
                    behavior: HitTestBehavior.opaque,
                    onTap: onOpen,
                    child: head,
                  ),
                )
              : head,
        ),
        GlideColumn(
          children: [
            if (combined && opened)
              for (final (index, subscription) in machine.subscriptions.indexed)
                _SubscriptionBlock(
                  key: ValueKey(('subscription', subscription.name)),
                  subscription: subscription,
                  now: now,
                  first: index == 0,
                )
            else if (combined) ...[
              for (final window in combinedOf(machine))
                _Window(
                  key: ValueKey(('combined', window.name)),
                  name: window.name,
                  window: null,
                  combined: window,
                  fact: switch (firstBackOf(machine)) {
                    final back? when window.name == 'Week' =>
                      '${back.name} back ${tryLabel(back.outUntil!, now)}',
                    _ => 'in all',
                  },
                  now: now,
                  cause: cause,
                ),
              _Runs(key: const ValueKey(_Runs), machine: machine, now: now),
            ] else
              for (final (name, window) in windowsOf(machine, vendor))
                _Window(
                  key: ValueKey(name),
                  name: name,
                  window: window,
                  now: now,
                  cause: cause,
                ),
            if (resets != null)
              _Resets(key: const ValueKey(#resets), left: resets),
            if (claude && (opened || !combined))
              Padding(
                key: const ValueKey(#add),
                padding: const EdgeInsets.only(top: 4),
                child: Align(
                  alignment: Alignment.centerLeft,
                  child: Button(
                    label: 'Add a subscription',
                    glyph: Glyphs.plus,
                    look: ButtonLook.ghost,
                    small: !sheet,
                    onPressed: onAdd,
                  ),
                ),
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

/// One of a vendor's windows (design page 24's `.wn`): its name, its bar
/// with its pace mark, what's left, its bar and figure coloured by its
/// level, and when it resets; a window not read yet reads – on an empty
/// bar. In the phone's sheet it is at the phone's size, its words under its
/// bar, with when it runs out at this pace where it would before its reset
/// (`.pwn`).
class _Window extends StatelessWidget {
  const _Window({
    super.key,
    required this.name,
    required this.window,
    required this.now,
    required this.cause,
    this.combined,
    this.fact,
    this.muted = false,
  });

  /// Which window, as 5 h, Week or a model's own.
  final String name;

  /// The window across Claude's subscriptions, its bar their rooms one
  /// after the other and its figure what's left in all, with the pace mark
  /// of the subscription new chats start on alone (L225), in place of
  /// [window].
  final CombinedWindow? combined;

  /// What its words say in place of when it resets, as the combined row's
  /// "in all".
  final String? fact;

  /// Whether its name and words are muted, as a subscription's out of its
  /// week.
  final bool muted;

  /// What moved its reading, which its bar moves by.
  final ShareCause cause;

  final UsageWindow? window;
  final DateTime now;

  /// How tall a row is, the room between its columns, and their widths: its
  /// name's, its figure's and its words'.
  static const _height = 28.0;
  static const _gap = 10.0;
  static const _name = 40.0;
  static const _figure = 64.0;
  static const _words = 128.0;

  /// In the phone's sheet: its line's height and the room over and under
  /// it, its name's and its figure's widths, and its words' size.
  static const _sheetLine = 24.0;
  static const _sheetRoom = 3.0;
  static const _sheetName = 46.0;
  static const _sheetFigure = 76.0;
  static const _sheetSmall = 12.5;

  @override
  Widget build(BuildContext context) {
    final palette = Palette.of(context);
    final sheet = Popover.inSheet(context);
    final window = this.window;
    final combined = this.combined;
    final figure = combined?.left ?? leftOf(window);
    final level = levelColour(palette, figure.level);
    final muted = TextStyle(color: palette.ink3);
    final bar = MachineBar(
      share: figure.shown,
      parts: combined?.rooms,
      cause: cause,
      fill: level,
      pace: switch ((combined, window)) {
        (final combined?, _) => combined.paceAt(now),
        (null, final window?) => paceOf(window, now),
        (null, null) => null,
      },
      paceTip: switch ((combined, window)) {
        (final combined?, _) => combined.paceTipAt(now),
        (null, final window?) => paceTip(window, now),
        (null, null) => null,
      },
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
    final resets =
        fact ??
        switch (resetLabel(window?.resetsAt, now)) {
          final reset? => 'resets in $reset',
          null => null,
        };
    if (!sheet) {
      return SizedBox(
        height: _height,
        child: Row(
          spacing: _gap,
          children: [
            SizedBox(width: _name, child: named),
            Expanded(child: bar),
            SizedBox(width: _figure, child: left),
            SizedBox(
              width: _words,
              child: _Words(resets ?? '', style: muted),
            ),
          ],
        ),
      );
    }
    final words = [
      ?resets,
      if (combined != null)
        ?combined.paceLineAt(now)
      else if (window != null)
        ?paceLine(window, now),
    ].join(' · ');
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: _sheetRoom),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          SizedBox(
            height: _sheetLine,
            child: Row(
              spacing: _gap,
              children: [
                SizedBox(width: _sheetName, child: named),
                Expanded(child: bar),
                SizedBox(width: _sheetFigure, child: left),
              ],
            ),
          ),
          if (words.isNotEmpty)
            Padding(
              padding: const EdgeInsets.only(left: _sheetName + _gap),
              child: Text(words, style: muted.copyWith(fontSize: _sheetSmall)),
            ),
        ],
      ),
    );
  }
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
/// comes back, as "Main · none until Mon 09:00".
class _Runs extends StatelessWidget {
  const _Runs({super.key, required this.machine, required this.now});

  final Machine machine;
  final DateTime now;

  /// How tall its line is.
  static const _height = 26.0;

  @override
  Widget build(BuildContext context) {
    final palette = Palette.of(context);
    final sheet = Popover.inSheet(context);
    final subscriptions = machine.subscriptions;
    return SizedBox(
      height: _height,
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
                          ' · none until ${tryLabel(out, now)}',
                        (null, 0) => ' · no chats',
                        (null, final chats) =>
                          ' · ${countLabel(chats, 'chat')}',
                      },
                    ),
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

/// One of Claude's subscriptions as its combined row opens (design page
/// 32's `.sbk`): its name, what it is, Main your login or a token until its
/// end, said a week ahead, and when its chats' lines were read; how many
/// chats run on it, or when it comes back once out of its week; then its own
/// windows, muted while it's out.
class _SubscriptionBlock extends StatelessWidget {
  const _SubscriptionBlock({
    super.key,
    required this.subscription,
    required this.now,
    required this.first,
  });

  final Subscription subscription;
  final DateTime now;

  /// Whether it is the first, with no room over it.
  final bool first;

  /// How tall its head is, and the room between two subscriptions.
  static const _head = 24.0;
  static const _apart = 6.0;

  @override
  Widget build(BuildContext context) {
    final palette = Palette.of(context);
    final sheet = Popover.inSheet(context);
    final small = sheet ? FontSizes.s : FontSizes.xs;
    final subscription = this.subscription;
    final out = subscription.outUntil;
    final ends = subscription.tokenEnds;
    final what = <InlineSpan>[
      if (subscription.login)
        const TextSpan(text: 'your login')
      else ...[
        const TextSpan(text: 'a token'),
        if (ends != null) const TextSpan(text: ' · '),
        if (ends != null)
          switch (ends) {
            _ when !ends.isAfter(now) => TextSpan(
              text: 'ended',
              style: TextStyle(color: palette.levelBad),
            ),
            _ when ends.difference(now) <= tokenAnnounced => TextSpan(
              text: 'ends ${tryLabel(ends, now)}',
              style: TextStyle(color: palette.levelWarn),
            ),
            _ => TextSpan(text: 'until ${monthLabel(ends)}'),
          },
        TextSpan(
          text: switch (subscription.readAt) {
            final at? =>
              ' · from its chats, ${spanLabel(now.difference(at))} ago',
            null => ' · no chat on it yet',
          },
        ),
      ],
    ];
    return Padding(
      padding: EdgeInsets.only(top: first ? 0 : _apart),
      child: Container(
        padding: const EdgeInsets.fromLTRB(10, 6, 10, 4),
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(Radii.control),
          border: PixelBorder.allOf(context, color: palette.line),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            SizedBox(
              height: _head,
              child: Row(
                spacing: 8,
                children: [
                  Text(
                    subscription.name,
                    style: const TextStyle(
                      fontSize: FontSizes.s,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                  Expanded(
                    child: Text.rich(
                      TextSpan(children: what),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(fontSize: small, color: palette.ink3),
                    ),
                  ),
                  Text(
                    switch ((out, subscription.chats)) {
                      (final out?, _) => 'no chat until ${tryLabel(out, now)}',
                      (null, 0) => 'no chat on it',
                      (null, final chats) =>
                        '${countLabel(chats, 'chat')} on it',
                    },
                    style: TextStyle(
                      fontSize: small,
                      color: out == null ? palette.ink2 : palette.ink3,
                    ),
                  ),
                ],
              ),
            ),
            for (final (name, window) in windowsOfSubscription(subscription))
              _Window(
                name: name,
                window: window,
                now: now,
                cause: ShareCause.itsOwn,
                muted: out != null,
              ),
          ],
        ),
      ),
    );
  }
}

/// Add a subscription (design page 32's `#p-add`; subscriptions.md,
/// *Providers*), in Providers' place: its steps, to run
/// `claude setup-token` in a terminal of yours, sign in as the other
/// account and paste the token it prints; its name, and its token, masked;
/// and Add, on the ink as what you do on your own time is (shell.md),
/// beside Cancel. Add sends both to the server, which checks the token
/// once: once it's added, Providers comes back with it, and one refused
/// says why under the token, Add standing to try again.
class AddSubscription extends HookConsumerWidget {
  const AddSubscription({super.key, required this.onDone});

  /// What Cancel does, and Add once the subscription is added: Providers
  /// comes back.
  final VoidCallback onDone;

  /// How tall a field is, and the room between its label and it.
  static const _field = 32.0;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final palette = Palette.of(context);
    final sheet = Popover.inSheet(context);
    final small = sheet ? FontSizes.s : FontSizes.xs;
    final name = useTextEditingController();
    final token = useTextEditingController();
    useListenable(name);
    useListenable(token);
    final adding = useState(false);
    final failure = useState<Object?>(null);
    final ready =
        name.text.trim().isNotEmpty &&
        token.text.trim().isNotEmpty &&
        !adding.value;
    Future<void> add() async {
      if (!ready) return;
      adding.value = true;
      failure.value = null;
      try {
        await ref
            .read(backendProvider)
            .addSubscription(name: name.text.trim(), token: token.text.trim());
        if (context.mounted) onDone();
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
    Widget step(int number, List<InlineSpan> words) => Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      spacing: 8,
      children: [
        Container(
          width: 20,
          height: 20,
          alignment: Alignment.center,
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            color: palette.hoverRaised,
          ),
          child: Text('$number', style: const TextStyle(fontSize: 11)),
        ),
        Expanded(
          child: Text.rich(
            TextSpan(children: words),
            style: const TextStyle(height: 1.45),
          ),
        ),
      ],
    );
    Widget field(String label, Widget input, {GlyphData? glyph}) => Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: 5,
      children: [
        Text(
          label,
          style: TextStyle(fontSize: small, color: palette.ink3),
        ),
        Container(
          height: _field,
          padding: const EdgeInsets.symmetric(horizontal: 10),
          decoration: BoxDecoration(
            color: palette.page,
            borderRadius: BorderRadius.circular(Radii.control),
            border: Border.all(color: palette.line2),
          ),
          child: Row(
            spacing: 8,
            children: [
              if (glyph != null) Glyph(glyph, size: 14, color: palette.ink3),
              Expanded(
                child: Material(type: MaterialType.transparency, child: input),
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
    final why = switch (failure.value) {
      final failure? => ["Couldn't add it", ?whyOf(failure)].join(' · '),
      null => null,
    };
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: 14,
      children: [
        Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          spacing: 8,
          children: [
            step(1, [
              const TextSpan(text: 'In a terminal of yours, run '),
              TextSpan(text: 'claude setup-token', style: code),
              const TextSpan(text: '.'),
            ]),
            step(2, const [
              TextSpan(text: 'Sign in as the other account in the browser '),
              TextSpan(text: 'it opens.'),
            ]),
            step(3, const [
              TextSpan(
                text: 'Paste the token it prints here. It lasts a year.',
              ),
            ]),
          ],
        ),
        field(
          'Its name',
          TextField(
            controller: name,
            autofocus: true,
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
            if (why != null)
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
        Row(
          mainAxisAlignment: MainAxisAlignment.end,
          spacing: 8,
          children: [
            Button(
              label: 'Cancel',
              look: ButtonLook.ghost,
              tall: sheet,
              onPressed: onDone,
            ),
            Button(
              label: 'Add',
              look: ButtonLook.ink,
              tall: sheet,
              onPressed: ready ? () => unawaited(add()) : null,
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
/// run, standing over and under it, resting on which says [paceTip]
/// (machine/p5 A). A fill that stops short of its mark is going faster than
/// its window.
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

/// Codex's resets (design page 24's `.rs`; machine/p4 A): how many its
/// account holds, and Reset now, which asks first in the app's own confirm
/// ([ResetSheet]), then has Codex reset its windows. The row says it
/// resets while it does, and the new count once Codex's account is read
/// again; or that it couldn't and why, Reset now staying. With none left,
/// the button goes, and the row reads the count, whatever failed before.
/// Ruddr never spends a reset on its own. Where Reset now
/// stands outlives the panel ([codexResetProvider]): opened again while a
/// reset is under way, the row still says it resets.
class _Resets extends ConsumerWidget {
  const _Resets({super.key, required this.left});

  /// How many resets the account holds.
  final int left;

  /// How tall the row is, on the desktop and in the phone's sheet.
  static const _height = 34.0;
  static const _sheetHeight = 44.0;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final palette = Palette.of(context);
    final sheet = Popover.inSheet(context);
    final (:underWay, :failure, asked: _) = ref.watch(codexResetProvider);
    return SizedBox(
      height: sheet ? _sheetHeight : _height,
      child: Row(
        spacing: _Window._gap,
        children: [
          SizedBox(
            width: sheet ? _Window._sheetName : _Window._name,
            child: _Words('Resets', style: TextStyle(color: palette.ink2)),
          ),
          Expanded(
            child: _Words(switch ((underWay, failure)) {
              (true, _) => 'Resetting…',
              // Why the last one failed, while Reset now stands beside it
              // to try again. With none left, the count says so, as when
              // another device used the last one and the server refused
              // this one.
              (false, final failure?) when left > 0 => [
                "Couldn't reset",
                ?whyOf(failure),
              ].join(' · '),
              _ => '$left available',
            }),
          ),
          if (left > 0)
            Popover(
              sheetWidth: ResetSheet.width,
              anchor: (context, toggle) => Button(
                label: 'Reset now',
                small: !sheet,
                onPressed: underWay ? null : toggle,
              ),
              panel: (context, close) => ResetSheet(
                left: left,
                close: close,
                onReset: () =>
                    unawaited(ref.read(codexResetProvider.notifier).reset()),
              ),
            ),
        ],
      ),
    );
  }
}

/// Reset now's confirm (machine/p4 A), the app's own, as Delete's is: that
/// it uses one of the [left] resets Codex's account holds, or the last of
/// them, and that Codex's windows start over now; Cancel, and Reset now,
/// which closes it and resets ([onReset]).
class ResetSheet extends StatelessWidget {
  const ResetSheet({
    super.key,
    required this.left,
    required this.close,
    required this.onReset,
  });

  final int left;
  final VoidCallback close;
  final VoidCallback onReset;

  /// How wide it is over the window, as Delete's is.
  static const width = 520.0;

  @override
  Widget build(BuildContext context) {
    final palette = Palette.of(context);
    final phone = Popover.inSheet(context);
    final uses = left == 1
        ? 'This uses the last reset your account holds.'
        : 'This uses one of the $left resets your account holds.';
    return SheetPanel(
      width: width,
      padding: const EdgeInsets.fromLTRB(18, 16, 18, 16),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        spacing: 12,
        children: [
          const SheetHead(
            glyph: Glyphs.reload,
            title: "Reset Codex's windows?",
          ),
          Text(
            "$uses Codex's windows start over now.",
            style: TextStyle(
              fontSize: FontSizes.s,
              height: 1.5,
              color: palette.ink3,
            ),
          ),
          Padding(
            padding: const EdgeInsets.only(top: 4),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.end,
              spacing: 8,
              children: [
                Button(
                  label: 'Cancel',
                  look: ButtonLook.ghost,
                  tall: phone,
                  onPressed: close,
                ),
                Button(
                  label: 'Reset now',
                  look: ButtonLook.ink,
                  tall: phone,
                  onPressed: () {
                    close();
                    onReset();
                  },
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
