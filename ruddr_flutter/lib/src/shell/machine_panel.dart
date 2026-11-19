import 'package:flutter/material.dart';
import 'package:hooks_riverpod/hooks_riverpod.dart';

import '../model/chat.dart';
import '../model/machine.dart';
import '../theme/palette.dart';
import '../theme/tokens.dart';
import '../widgets/buttons.dart';
import '../widgets/glyph.dart';
import '../widgets/popover.dart';
import '../widgets/wheel_glide.dart';
import '../widgets/whole_pixels.dart';
import '../widgets/tip.dart';
import 'machine_state.dart';
import 'time.dart';
import 'read_selection.dart';

/// The Machine panel (the shell page's machine state, its `.drawer`): This
/// PC, then Remaining, each figure in the same row's shape (shell.md,
/// *Systemic text*). This PC holds Windows' CPU, RAM as really used with
/// Windows' own figure under it, and how full C: is with WSL's disk under
/// it, once both of its figures are read (*Only the main disk*);
/// Remaining, each vendor's week, its models' own windows and its five
/// hours, each with when it resets. Only here is a figure coloured, by its
/// fixed levels (*Machine colours, in the panel only*); Windows' own figure
/// and WSL's disk's stay plain. A figure the server doesn't have reads –,
/// on an empty bar.
///
/// It floats over the end of the status bar whose figure opened it, 8 px in
/// from the window's edge there, [width] wide. In the phone's sheet it is
/// a sheet at the phone's size (phone.md, *Pause all leaves Home's foot*;
/// design page 21's machine; L129): its grab, Machine as its title, and
/// each figure's words under its bar, where the row has no room for them,
/// then its [foot].
class MachinePanel extends HookConsumerWidget {
  const MachinePanel({
    super.key,
    required this.onClose,
    this.left = false,
    this.foot,
  });

  /// What its ✕ does: it closes the panel.
  final VoidCallback onClose;

  /// What stands under its figures in the phone's sheet, as Pause all.
  final Widget? foot;

  /// Whether it floats over the bar's left end, as a vendor's figure opens
  /// it, rather than its right, as the machine's do.
  final bool left;

  /// Its width, as the page gives it. Its line goes around it, as the page's
  /// outline does.
  static const width = 500.0;

  /// How far it stands in from the window's edge.
  static const inset = 8.0;

  /// How thick its line is.
  static const _line = 1.0;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final palette = Palette.of(context);
    final machine = ref.watch(machineProvider).value ?? const Machine();
    final now = useTime(
      ref.watch(clockProvider),
      (now) => nextResetChange(machine, now),
    );
    final sheet = Popover.inSheet(context);
    final sections = [
      _Section(
        name: 'This PC',
        rows: [
          _Row(name: 'CPU', figure: cpuOf(machine)),
          _Row(name: 'RAM', figure: ramOf(machine), words: ramDetail(machine)),
          _Row(
            part: 'Windows',
            figure: windowsRamOf(machine),
            words: wslDetail(machine),
          ),
          _Row(
            name: 'Disk',
            part: 'C:',
            figure: diskOf(machine),
            words: diskDetail(machine),
          ),
          if (wslDiskDetail(machine) case final words?)
            _Row(part: 'WSL', figure: wslDiskOf(machine), words: words),
        ],
      ),
      _Section(
        name: 'Remaining',
        rows: [
          for (final vendor in vendors) ..._windowRows(machine, vendor, now),
        ],
      ),
    ];
    if (sheet) {
      return SheetPanel(
        width: width,
        padding: EdgeInsets.zero,
        child: ReadSelection(
          child: DefaultTextStyle.merge(
            style: TextStyle(fontSize: _Row.sheetWords, color: palette.ink),
            // Fading at its foot while more stands below (A96).
            child: SheetFade(
              child: GlideScrollView(
                controller: Popover.scrollOf(context),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    const SheetTitle(title: Text('Machine')),
                    ...sections,
                    if (foot case final foot?)
                      Padding(
                        padding: const EdgeInsets.only(top: 14),
                        child: foot,
                      ),
                  ],
                ),
              ),
            ),
          ),
        ),
      );
    }
    final panel = Container(
      width: width + 2 * _line,
      decoration: BoxDecoration(
        color: palette.surface,
        borderRadius: BorderRadius.circular(Radii.float),
        border: PixelBorder.allOf(context, color: palette.line, width: _line),
        boxShadow: Shadows.float(Theme.of(context).brightness),
      ),
      child: DefaultTextStyle.merge(
        style: TextStyle(fontSize: FontSizes.s, color: palette.ink),
        child: GlideScrollView(
          controller: Popover.scrollOf(context),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              _Head(onClose: onClose),
              Padding(
                padding: const EdgeInsets.fromLTRB(14, 10, 14, 14),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  spacing: 12,
                  children: sections,
                ),
              ),
            ],
          ),
        ),
      ),
    );
    return Padding(
      padding: left
          ? const EdgeInsets.only(left: inset)
          : const EdgeInsets.only(right: inset),
      child: ReadSelection(child: panel),
    );
  }

  /// [vendor]'s rows: its week, whether or not it was read, its models' own
  /// windows, then its five hours, each with when it resets; the vendor
  /// named on the first.
  static List<Widget> _windowRows(
    Machine machine,
    AgentKind vendor,
    DateTime now,
  ) {
    final windows = [
      ('week', weekOf(machine, vendor)),
      for (final model in modelsOf(machine, vendor)) (model.name!, model),
      if (fiveHoursOf(machine, vendor) case final hours?) ('5 h', hours),
    ];
    return [
      for (final (index, (part, window)) in windows.indexed)
        _Row(
          name: index == 0 ? vendor.label : '',
          part: part,
          figure: leftOf(window),
          words: switch (resetLabel(window?.resetsAt, now)) {
            final reset? => 'resets in $reset',
            null => null,
          },
        ),
    ];
  }
}

/// The panel's head (app.css's `.dr-h`): Machine, and ✕, over its line.
class _Head extends StatelessWidget {
  const _Head({required this.onClose});

  final VoidCallback onClose;

  @override
  Widget build(BuildContext context) {
    final palette = Palette.of(context);
    return Container(
      height: 42,
      padding: const EdgeInsets.only(left: 14, right: 8),
      decoration: BoxDecoration(
        border: PixelBorder.of(
          context,
          bottom: BorderSide(color: palette.line),
        ),
      ),
      child: Row(
        children: [
          const Text(
            'Machine',
            style: TextStyle(
              fontSize: FontSizes.m,
              fontWeight: FontWeight.w600,
            ),
          ),
          const Spacer(),
          Tip(
            tip: 'Close',
            child: IconButtonGhost(
              glyph: Glyphs.x,
              label: 'Close',
              onPressed: onClose,
            ),
          ),
        ],
      ),
    );
  }
}

/// A part of the panel (app.css's `.dr-s`): its name, then its rows; in the
/// phone's sheet with a sheet's room round its name (design page 21's
/// `.sh-lbl`).
class _Section extends StatelessWidget {
  const _Section({required this.name, required this.rows});

  final String name;
  final List<Widget> rows;

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      if (Popover.inSheet(context))
        Padding(
          padding: const EdgeInsets.only(top: 10, bottom: 8),
          child: Text(
            name,
            style: TextStyle(
              fontSize: 13,
              fontWeight: FontWeight.w500,
              height: 1.3,
              color: Palette.of(context).ink3,
            ),
          ),
        )
      else
        Padding(
          padding: const EdgeInsets.only(bottom: 4),
          child: Text(
            name.toUpperCase(),
            style: TextStyle(
              fontSize: FontSizes.xs,
              fontWeight: FontWeight.w600,
              height: 1.3,
              letterSpacing: .08 * FontSizes.xs,
              color: Palette.of(context).ink3,
            ),
          ),
        ),
      ...rows,
    ],
  );
}

/// One figure of the panel (app.css's `.lim`): what it is and of what, its
/// bar, its percent and its words, its bar and percent coloured by its
/// level. In the phone's sheet it is at the phone's size, its words under
/// its bar and percent (design page 21's `.plim`).
class _Row extends StatelessWidget {
  const _Row({
    this.name = '',
    this.part = '',
    required this.figure,
    this.words,
  });

  /// What it is, as CPU, on the first row of each.
  final String name;

  /// Of what, as C:, a vendor's week or a model.
  final String part;

  final Figure figure;

  /// What it holds, in GB, or when it resets.
  final String? words;

  /// How tall a row is.
  static const _height = 23.0;

  /// The room between its columns.
  static const _gap = 10.0;

  /// How wide its first two columns are.
  static const _name = 52.0;
  static const _part = 56.0;

  /// In the phone's sheet: a row's line, the room over and under it, its
  /// part's and its percent's width, and its words' sizes; its part as
  /// wide as the panel's, where Windows stands whole, which the page's 40
  /// cuts.
  static const _sheetHeight = 22.0;
  static const _sheetRoom = 4.0;
  static const _sheetPart = _part;
  static const _sheetFigure = 40.0;
  static const sheetWords = 14.0;
  static const _sheetSmall = 12.5;

  @override
  Widget build(BuildContext context) {
    final palette = Palette.of(context);
    final level = switch (figure.level) {
      Level.ok => palette.levelOk,
      Level.warn => palette.levelWarn,
      Level.bad => palette.levelBad,
      null => null,
    };
    final muted = TextStyle(color: palette.ink3);
    final stacked = Popover.inSheet(context);
    final bar = MachineBar(share: figure.shown, fill: level);
    final line = SizedBox(
      height: stacked ? _sheetHeight : _height,
      child: Row(
        spacing: _gap,
        children: [
          SizedBox(width: _name, child: _Words(name)),
          SizedBox(
            width: stacked ? _sheetPart : _part,
            child: _Words(
              part,
              style: stacked ? muted.copyWith(fontSize: 13) : muted,
            ),
          ),
          if (stacked)
            Expanded(child: bar)
          else
            SizedBox(width: 112, child: bar),
          SizedBox(
            width: stacked ? _sheetFigure : 36,
            child: Text(
              figure.label,
              textAlign: TextAlign.right,
              maxLines: 1,
              style: TextStyle(
                fontFamily: Fonts.mono,
                fontSize: stacked ? FontSizes.s : 11.5,
                fontWeight: FontWeight.w500,
                height: 1,
                fontFeatures: const [FontFeature.tabularFigures()],
                color: level ?? palette.ink,
              ),
            ),
          ),
          if (!stacked) Expanded(child: _Words(words ?? '', style: muted)),
        ],
      ),
    );
    if (!stacked) return line;
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: _sheetRoom),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          line,
          if (words case final words?)
            Padding(
              padding: const EdgeInsets.only(
                left: _name + _sheetPart + 2 * _gap,
              ),
              child: _Words(
                words,
                style: muted.copyWith(fontSize: _sheetSmall),
              ),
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

/// A figure's bar in the Machine panel (app.css's `.bar`): its [share]
/// filled in [fill], its level's colour, or plain, and empty while there is
/// none.
class MachineBar extends StatelessWidget {
  const MachineBar({super.key, required this.share, this.fill});

  /// The whole percent it fills, or null for none.
  final int? share;

  /// What it fills in; plain without one.
  final Color? fill;

  @override
  Widget build(BuildContext context) {
    final palette = Palette.of(context);
    final shape = BorderRadius.circular(3);
    return SizedBox(
      height: 6,
      child: Stack(
        fit: StackFit.expand,
        children: [
          DecoratedBox(
            decoration: BoxDecoration(
              color: palette.well,
              borderRadius: shape,
              border: PixelBorder.allOf(context, color: palette.line),
            ),
          ),
          if (share case final share? when share > 0)
            FractionallySizedBox(
              alignment: Alignment.centerLeft,
              widthFactor: share / 100,
              child: DecoratedBox(
                decoration: BoxDecoration(
                  color: fill ?? palette.ink3,
                  borderRadius: shape,
                ),
              ),
            ),
        ],
      ),
    );
  }
}
