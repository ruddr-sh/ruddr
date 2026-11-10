import 'package:flutter/material.dart';
import 'package:flutter_hooks/flutter_hooks.dart';
import 'package:hooks_riverpod/hooks_riverpod.dart';

import '../model/chat.dart';
import '../model/machine.dart';
import '../theme/palette.dart';
import '../theme/tokens.dart';
import '../widgets/glyph.dart';
import '../widgets/popover.dart';
import '../widgets/state_fade.dart';
import '../widgets/touch_target.dart';
import '../widgets/whole_pixels.dart';
import 'machine_panel.dart';
import 'machine_state.dart';
import 'time.dart';

/// The status bar (shell.md, *The status bar*; the shell page's
/// `.statusbar`): the window's last row, under the rail, the chat and the
/// side panel, and plain, for calm (*Machine colours, in the panel only*).
/// Split: on its left, each vendor as Orca shows it, behind its own mark,
/// its week left and the time to its reset, then each model's own window
/// after a dot; at its right end CPU, RAM and Disk as icons with how much
/// of each is in use, before Pause all, once that comes. A figure the
/// server doesn't have reads –. A new reading changes the figures where
/// they are, with no motion (motion.md, *Nothing else moves*), and a figure
/// opens the Machine panel over its own end of the bar, above it.
///
/// A window too narrow for all of it cuts off its end.
class StatusBar extends HookConsumerWidget {
  const StatusBar({super.key});

  /// How tall it is, with its line over it.
  static const height = 28.0;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final palette = Palette.of(context);
    final machine = ref.watch(machineProvider).value ?? const Machine();
    final now = useTime(
      ref.watch(clockProvider),
      (now) => nextResetChange(machine, now),
    );
    // Each end opens the panel over itself: its control spans the bar's
    // height, from the window's edge, so the panel stands where the
    // drawing's does.
    final vendorsEnd = Popover(
      over: true,
      overLeft: true,
      anchor: (context, toggle) => Padding(
        padding: const EdgeInsets.only(left: 10),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          spacing: 12,
          children: [
            for (final vendor in vendors)
              _VendorItem(
                vendor: vendor,
                machine: machine,
                now: now,
                onTap: toggle,
              ),
          ],
        ),
      ),
      panel: (context, close) => MachinePanel(onClose: close, left: true),
    );
    final machineEnd = Popover(
      over: true,
      anchor: (context, toggle) => Padding(
        padding: const EdgeInsets.only(right: 6),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          spacing: 12,
          children: [
            _MachineItem(
              glyph: Glyphs.cpu,
              figure: cpuOf(machine),
              tip: cpuTip(machine),
              onTap: toggle,
            ),
            _MachineItem(
              glyph: Glyphs.ram,
              figure: ramOf(machine),
              tip: ramTip(machine),
              onTap: toggle,
            ),
            _MachineItem(
              glyph: Glyphs.disk,
              figure: diskOf(machine),
              tip: diskTip(machine),
              onTap: toggle,
            ),
          ],
        ),
      ),
      panel: (context, close) => MachinePanel(onClose: close),
    );
    // Its line is drawn over it, taking no room, so that each end's control
    // starts at the bar's top.
    return Container(
      height: height,
      color: palette.surface,
      foregroundDecoration: BoxDecoration(
        border: PixelBorder.of(context, top: BorderSide(color: palette.line)),
      ),
      child: ClipRect(
        child: LayoutBuilder(
          builder: (context, constraints) => OverflowBox(
            alignment: Alignment.centerLeft,
            minWidth: constraints.maxWidth,
            maxWidth: double.infinity,
            child: Row(
              mainAxisSize: MainAxisSize.min,
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              spacing: 12,
              children: [vendorsEnd, machineEnd],
            ),
          ),
        ),
      ),
    );
  }
}

/// [vendor]'s mark (the shell page's `#i-claude` and `#i-codex`).
GlyphData markOf(AgentKind vendor) => switch (vendor) {
  AgentKind.claude => Glyphs.claude,
  AgentKind.codex => Glyphs.codex,
};

/// One of the machine's figures in the bar: its icon, how much is in use,
/// and its mini bar of it.
class _MachineItem extends StatelessWidget {
  const _MachineItem({
    required this.glyph,
    required this.figure,
    required this.tip,
    required this.onTap,
  });

  final GlyphData glyph;
  final Figure figure;
  final String tip;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => _Item(
    tip: tip,
    onTap: onTap,
    children: [
      Glyph(glyph, size: _Item.glyph, color: Palette.of(context).ink2),
      _Figure(figure.label),
      MiniBar(share: figure.shown),
    ],
  );
}

/// A vendor's remaining in the bar, as Orca shows it: its mark, a mini bar
/// of its week left, that share and the time to its reset, then each
/// model's own window after a dot, its share and its name.
class _VendorItem extends StatelessWidget {
  const _VendorItem({
    required this.vendor,
    required this.machine,
    required this.now,
    required this.onTap,
  });

  final AgentKind vendor;
  final Machine machine;
  final DateTime now;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final week = weekOf(machine, vendor);
    final left = leftOf(week);
    return _Item(
      tip: vendorTip(machine, vendor, now),
      onTap: onTap,
      children: [
        Glyph(
          markOf(vendor),
          size: _Item.glyph,
          color: Palette.of(context).ink2,
        ),
        MiniBar(share: left.shown),
        _Figure(left.label),
        if (resetLabel(week?.resetsAt, now) case final reset?)
          _Figure(reset, muted: true),
        for (final model in modelsOf(machine, vendor)) ...[
          const _Figure('·', muted: true),
          _Figure(leftOf(model).label),
          _Figure(model.name!, muted: true),
        ],
      ],
    );
  }
}

/// What a figure of the bar is drawn on (app.css's `.sb-it`): on no ground
/// until hovered, its tip saying what it reads, and a click on it opening
/// the Machine panel.
class _Item extends HookWidget {
  const _Item({required this.tip, required this.onTap, required this.children});

  final String tip;
  final VoidCallback onTap;
  final List<Widget> children;

  /// How large its icon or mark is.
  static const glyph = 13.0;

  @override
  Widget build(BuildContext context) {
    final palette = Palette.of(context);
    final hovered = useState(false);
    return TouchTarget(
      child: Semantics(
        button: true,
        label: tip,
        onTap: onTap,
        excludeSemantics: true,
        child: Tooltip(
          message: tip,
          excludeFromSemantics: true,
          child: MouseRegion(
            cursor: SystemMouseCursors.click,
            onEnter: (_) => hovered.value = true,
            onExit: (_) => hovered.value = false,
            child: GestureDetector(
              behavior: HitTestBehavior.opaque,
              onTap: onTap,
              child: StateFade(
                on: hovered.value,
                builder: (context, t, content) => Container(
                  height: 22,
                  padding: const EdgeInsets.symmetric(horizontal: 4),
                  decoration: BoxDecoration(
                    color: palette.hoverRaised.withValues(
                      alpha: palette.hoverRaised.a * t,
                    ),
                    borderRadius: BorderRadius.circular(4),
                  ),
                  child: content,
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  spacing: 6,
                  children: children,
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// A figure's words in the bar (app.css's `.sb-v`), or, [muted], a reset's
/// time and a model's name beside it (`.sb-t`).
class _Figure extends StatelessWidget {
  const _Figure(this.text, {this.muted = false});

  final String text;
  final bool muted;

  @override
  Widget build(BuildContext context) {
    final palette = Palette.of(context);
    return Text(
      text,
      style: TextStyle(
        fontFamily: Fonts.mono,
        fontSize: 11.5,
        fontWeight: muted ? FontWeight.w400 : FontWeight.w500,
        height: 1,
        fontFeatures: const [FontFeature.tabularFigures()],
        color: muted ? palette.ink3 : palette.ink,
      ),
    );
  }
}

/// A figure's mini bar in the status bar (app.css's `.mini`): its [share]
/// filled, plain, and empty while there is none.
class MiniBar extends StatelessWidget {
  const MiniBar({super.key, required this.share});

  /// The whole percent it fills, or null for none.
  final int? share;

  @override
  Widget build(BuildContext context) {
    final palette = Palette.of(context);
    final shape = BorderRadius.circular(2);
    return SizedBox(
      width: 24,
      height: 3,
      child: DecoratedBox(
        decoration: BoxDecoration(color: palette.line2, borderRadius: shape),
        child: switch (share) {
          final share? when share > 0 => FractionallySizedBox(
            alignment: Alignment.centerLeft,
            widthFactor: share / 100,
            child: DecoratedBox(
              decoration: BoxDecoration(
                color: palette.ink3,
                borderRadius: shape,
              ),
            ),
          ),
          _ => null,
        },
      ),
    );
  }
}
