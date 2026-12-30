import 'package:flutter/material.dart';
import 'package:hooks_riverpod/hooks_riverpod.dart';

import '../model/awake.dart';
import '../model/count_label.dart';
import '../model/machine.dart';
import '../theme/palette.dart';
import '../theme/text_size.dart';
import '../theme/tokens.dart';
import '../widgets/chips.dart' show HeaderChip;
import '../widgets/fold.dart';
import '../widgets/glide_size.dart';
import '../widgets/glyph.dart';
import '../widgets/popover.dart';
import '../widgets/room_to_come.dart';
import '../widgets/whole_pixels.dart';
import '../widgets/width_builder.dart';
import 'bar_panel.dart';
import 'machine_state.dart';
import 'out_of_reach.dart' show serverHereProvider;
import 'pc_press.dart';
import 'time.dart';

/// What Machine's foot says of whether something keeps the computer awake,
/// and what (machine.md, *Awake while your agents work*; stay-awake/p1 A),
/// with its sign: a sun while it's held, a moon while it sleeps as it's set,
/// and a battery while that's why. [system] is whose settings it sleeps by
/// ([systemKindOf]), and [here] whether the app runs on that computer.
///
/// On Windows it's Ruddr's app there that holds it: read elsewhere, one that
/// should be held and isn't says that the app is closed. Anywhere else, it
/// says how it sleeps, as Never does (the coordinator, on A668).
///
/// For its first minutes the server holds it with nothing counted yet, until
/// what it left at work is back (S892): it's awake, and says so.
({GlyphData sign, String words}) awakeSays(
  MachineAwake awake, {
  required String system,
  required bool here,
  required Hours hours,
}) {
  final sleeps = 'sleeps as $system is set';
  if (awake.pick == AwakePick.never) {
    return (sign: Glyphs.moon, words: 'It $sleeps');
  }
  if (awake.onBattery) {
    return (sign: Glyphs.battery, words: 'On battery, so it $sleeps');
  }
  if (awake.wanted && !awake.held) {
    return (
      sign: Glyphs.moon,
      words: system == 'Windows' && !here
          ? "Ruddr's app is closed, so it $sleeps"
          : 'It $sleeps',
    );
  }
  if (awake.pick == AwakePick.always) {
    return (sign: Glyphs.sun, words: 'Awake while Ruddr runs');
  }
  final holding = _holding(awake, hours);
  if (holding == null) {
    return awake.wanted
        ? (sign: Glyphs.sun, words: 'Awake while Ruddr starts')
        : (sign: Glyphs.moon, words: 'Nothing at work, so it $sleeps');
  }
  return (sign: Glyphs.sun, words: 'Awake for $holding');
}

/// The longest it says of the agents that hold it, their hours as [hours]
/// writes them, 10:58 PM or 22:58, whose room it keeps.
String _longestIn(Hours hours) => awakeSays(
  MachineAwake(
    working: 88,
    waiting: 88,
    resuming: 88,
    resumesAt: DateTime(2026, 1, 1, 22, 58),
  ),
  system: '',
  here: true,
  hours: hours,
).words;

/// The agents that hold it, as "3 agents at work, 1 that waits for you and 2
/// that resume at 03:00", the first of them named; null for none.
String? _holding(MachineAwake awake, Hours hours) {
  final resumes = switch (awake.resumesAt) {
    final at? => 'at ${hourLabel(at, hours)}',
    null => awake.resuming == 1 ? 'by itself' : 'by themselves',
  };
  final groups = [
    (awake.working, 'at work', 'at work'),
    (awake.waiting, 'that waits for you', 'that wait for you'),
    (awake.resuming, 'that resumes $resumes', 'that resume $resumes'),
  ];
  final said = <String>[];
  for (final (count, one, many) in groups) {
    if (count <= 0) continue;
    final of = said.isEmpty ? countLabel(count, 'agent') : '$count';
    said.add('$of ${count == 1 ? one : many}');
  }
  return switch (said) {
    [] => null,
    [final only] => only,
    [...final first, final last] => '${first.join(', ')} and $last',
  };
}

/// What [pick] reads closed, at the line's end.
String awakePickLabel(AwakePick pick) => switch (pick) {
  AwakePick.working => 'While agents work',
  AwakePick.always => 'Always',
  AwakePick.never => 'Never',
};

/// What [pick] reads in its menu, whole, by the [system] it sleeps as.
String awakePickWords(AwakePick pick, {required String system}) =>
    switch (pick) {
      AwakePick.working => 'While an agent works, or waits for you',
      AwakePick.always => 'Always, while Ruddr runs',
      AwakePick.never => 'Never, so it sleeps as $system is set',
    };

/// The menu's name, over its three.
const keepItAwake = 'Keep it awake';

/// The line at Machine's foot that says what keeps the computer awake, with
/// its pick at its end (design page 139's `.awr`; A668), under a rule, once
/// the server says: none from an older one, which leaves the panel as it
/// was, and it folds open as one that knows comes back in its place.
class AwakeFold extends ConsumerWidget {
  const AwakeFold({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final awake = ref.watch(machineAwakeProvider);
    final system = ref.watch(
      machineProvider.select(
        (machine) => systemKindOf(machine.value ?? const Machine()),
      ),
    );
    return Fold(
      child: awake == null ? null : AwakeLine(awake: awake, system: system),
    );
  }
}

/// The line itself, one piece on the desktop and in the phone's sheet, laid
/// out by its room: its words and its pick side by side, or its pick on a
/// line under them where they have too little. Its words take the lines they
/// need, never cut.
///
/// It keeps the room of the longest they get, where they come and go as the
/// agents do, so that a figure or a group that changes moves nothing around
/// it, on the narrowest phone with its text at its largest too.
class AwakeLine extends ConsumerWidget {
  const AwakeLine({super.key, required this.awake, required this.system});

  final MachineAwake awake;
  final String system;

  /// How many times its words' size it's wide at the least, to have its pick
  /// beside them. It goes by its room alone, so that no figure moves it.
  static const _besideAt = 24.0;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final palette = Palette.of(context);
    final sheet = Popover.inSheet(context);
    final size = sheet ? BarPanel.sheetWords : FontSizes.s;
    final glyph = sheet ? 16.0 : 14.0;
    final hours = Hours.of(context);
    final says = awakeSays(
      awake,
      system: system,
      here: ref.watch(serverHereProvider),
      hours: hours,
    );
    final style = TextStyle(fontSize: size, color: palette.ink2);
    Widget words({required bool keepsRoom}) => Row(
      spacing: 8,
      children: [
        Glyph(says.sign, size: glyph, color: palette.ink3),
        Expanded(
          child: Stack(
            alignment: AlignmentDirectional.centerStart,
            children: [
              if (keepsRoom)
                RoomToCome('', room: _longestIn(hours), style: style),
              Text(says.words, style: style),
            ],
          ),
        ),
      ],
    );
    final pick = _AwakePick(awake: awake, system: system);
    return Container(
      padding: sheet
          ? EdgeInsets.symmetric(vertical: BarPanel.gap(context))
          : const EdgeInsets.fromLTRB(14, 2.4, 9, 2.4),
      decoration: BoxDecoration(
        border: PixelBorder.of(context, top: BorderSide(color: palette.line)),
      ),
      child: GlideSize(
        alignment: Alignment.topCenter,
        child: WidthBuilder(
          builder: (context, width) =>
              width >= _besideAt * TextSize.line(context, size, height: 1)
              ? Row(
                  spacing: 8,
                  children: [
                    Expanded(child: words(keepsRoom: true)),
                    pick,
                  ],
                )
              : Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  spacing: 4,
                  children: [
                    words(keepsRoom: awake.pick == AwakePick.working),
                    // Its words in line with those over it, its ground
                    // reaching into the room before them.
                    Padding(
                      padding: EdgeInsets.only(
                        left: glyph + 8 - HeaderChip.bareInset,
                      ),
                      child: pick,
                    ),
                  ],
                ),
        ),
      ),
    );
  }
}

/// The line's pick: what stands, closed, and its menu's three, over the
/// line, which stands at the window's foot. It shows at once
/// ([MachinePicks.awake]); with the PC out of reach it stays, and the toast
/// says so ([PcPress]).
class _AwakePick extends StatelessWidget {
  const _AwakePick({required this.awake, required this.system});

  final MachineAwake awake;
  final String system;

  @override
  Widget build(BuildContext context) => Popover(
    toEnd: true,
    anchor: (context, toggle) => HeaderChip(
      label: awakePickLabel(awake.pick),
      name: keepItAwake,
      outlined: true,
      bare: true,
      onTap: toggle,
    ),
    panel: (context, close) => _AwakeMenu(system: system, close: close),
  );
}

/// The three to pick from, the one that stands ticked, whichever device
/// picked it, while the menu is open too.
class _AwakeMenu extends ConsumerWidget {
  const _AwakeMenu({required this.system, required this.close});

  final String system;
  final VoidCallback close;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final picked = ref.watch(machineAwakeProvider.select((now) => now?.pick));
    final picks = ref.watch(machinePicksProvider);
    final press = ref.watch(pcPressProvider);
    return MenuPanel(
      sheetTitle: const SheetTitle(title: Text(keepItAwake)),
      children: [
        if (!Popover.inSheet(context))
          Padding(
            padding: EdgeInsets.fromLTRB(
              MenuPanel.wordsInset(context),
              5,
              MenuPanel.wordsInset(context),
              6,
            ),
            child: Text(
              keepItAwake,
              style: TextStyle(
                fontSize: FontSizes.xs,
                color: Palette.of(context).ink3,
              ),
            ),
          ),
        for (final each in AwakePick.values)
          MenuItem(
            label: awakePickWords(each, system: system),
            chosen: each == picked,
            whole: true,
            onTap: () {
              if (each != picked && !press.reaches()) return;
              close();
              if (each != picked) picks.awake(each);
            },
          ),
      ],
    );
  }
}
