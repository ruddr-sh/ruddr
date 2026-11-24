import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_hooks/flutter_hooks.dart';
import 'package:hooks_riverpod/hooks_riverpod.dart';

import '../backend/backend.dart';
import '../model/chat.dart';
import '../model/machine.dart';
import '../theme/palette.dart';
import '../theme/tokens.dart';
import '../widgets/buttons.dart';
import '../widgets/glide_column.dart';
import '../widgets/glyph.dart';
import '../widgets/popover.dart';
import '../widgets/share_bar.dart';
import '../widgets/tip.dart';
import '../widgets/whole_pixels.dart';
import 'bar_panel.dart';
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
    return BarPanel(
      title: 'Providers',
      width: width,
      left: true,
      onClose: onClose,
      // Its vendors read the machine themselves, so that what builds the
      // panel again, as the status bar does at each of the machine's
      // readings, leaves them as they stand.
      children: const [_Vendors()],
    );
  }
}

/// Providers' vendors, Claude then Codex, each [BarPanel.gap] under the one
/// before, as the machine's reading has them: drawn again only as what they
/// draw changes ([_Read]), or as their words change with the time.
class _Vendors extends HookConsumerWidget {
  const _Vendors();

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
          ),
      ],
    );
  }

  /// When what the panel says next changes after [now] on its own: a
  /// window's reset counting down, its pace mark with it, or a vendor's
  /// "read N min ago".
  static DateTime? _nextChange(Machine machine, DateTime now) {
    final reset = nextResetChange(machine, now);
    if (machine.providers.every((reading) => reading.readAt == null)) {
      return reset;
    }
    final minute = archivedLabelChanges(now);
    return reset == null || minute.isBefore(reset) ? minute : reset;
  }
}

/// What Providers draws of the machine's reading: each vendor's windows,
/// and what the server last heard of it. Two are equal when they hold the
/// same, so that a reading that changes only the machine's own figures, its
/// CPU, its memory or what holds them, leaves the panel as it stands.
@immutable
class _Read {
  _Read(Machine? machine)
    : remaining = machine?.remaining ?? const [],
      providers = machine?.providers ?? const [];

  final List<UsageWindow> remaining;
  final List<ProviderReading> providers;

  /// A machine that holds them alone, as the rows read it.
  Machine get machine => Machine(remaining: remaining, providers: providers);

  @override
  bool operator ==(Object other) =>
      other is _Read &&
      listEquals(other.remaining, remaining) &&
      listEquals(other.providers, providers);

  @override
  int get hashCode =>
      Object.hash(Object.hashAll(remaining), Object.hashAll(providers));
}

/// A vendor in Providers (design page 24's `.pv`): its head, with its mark,
/// its name and when it was read, then its windows, and for Codex its
/// resets once its account was read; past a line under the vendor before
/// it. Its rows come and go in place (motion.md).
class _Vendor extends StatelessWidget {
  const _Vendor({
    required this.vendor,
    required this.machine,
    required this.now,
    required this.first,
    required this.cause,
  });

  final AgentKind vendor;
  final Machine machine;
  final DateTime now;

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
  Widget build(BuildContext context) {
    final palette = Palette.of(context);
    final sheet = Popover.inSheet(context);
    final resets = vendor == AgentKind.codex
        ? providerOf(machine, vendor)?.resetsLeft
        : null;
    final column = Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        SizedBox(
          height: _head,
          child: Row(
            spacing: 8,
            children: [
              Glyph(markOf(vendor), size: 16, color: palette.ink2),
              Text(
                vendor.label,
                style: TextStyle(
                  fontSize: sheet ? FontSizes.l : FontSizes.m,
                  fontWeight: FontWeight.w600,
                ),
              ),
              Expanded(
                child: Text(
                  readLabel(machine, vendor, now),
                  textAlign: TextAlign.right,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: sheet ? FontSizes.s : FontSizes.xs,
                    color: palette.ink3,
                  ),
                ),
              ),
            ],
          ),
        ),
        GlideColumn(
          children: [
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
  });

  /// Which window, as 5 h, Week or a model's own.
  final String name;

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
    final figure = leftOf(window);
    final level = levelColour(palette, figure.level);
    final muted = TextStyle(color: palette.ink3);
    final bar = MachineBar(
      share: figure.shown,
      cause: cause,
      fill: level,
      pace: window == null ? null : paceOf(window, now),
      paceTip: window == null ? null : paceTip(window, now),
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
    final named = _Words(name, style: TextStyle(color: palette.ink2));
    final resets = switch (resetLabel(window?.resetsAt, now)) {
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
      if (window != null) ?paceLine(window, now),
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
    this.cause = ShareCause.itsOwn,
    this.fill,
    this.pace,
    this.paceTip,
  });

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
    final track = ShareBar(
      share: switch (share) {
        final share? => share / 100,
        null => null,
      },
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
                  look: ButtonLook.primary,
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
