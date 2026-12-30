import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_hooks/flutter_hooks.dart';
import 'package:hooks_riverpod/hooks_riverpod.dart';

import '../backend/backend.dart';
import '../model/agents.dart';
import '../model/chat.dart';
import '../model/count_label.dart';
import '../model/machine.dart';
import '../model/project.dart';
import '../theme/motion.dart';
import '../theme/palette.dart';
import '../theme/text_size.dart';
import '../theme/tokens.dart';
import '../widgets/beam.dart' show AvatarPalettes;
import '../widgets/buttons.dart';
import '../widgets/chips.dart' show Tabs;
import '../widgets/fold.dart';
import '../widgets/glide_column.dart';
import '../widgets/glide_size.dart';
import '../widgets/glyph.dart';
import '../widgets/head_link.dart';
import '../widgets/popover.dart';
import '../widgets/shown_fade.dart';
import '../widgets/state_fade.dart';
import '../widgets/touch_target.dart';
import '../widgets/wheel_glide.dart';
import '../widgets/view_swap.dart';
import '../widgets/whole_line.dart';
import 'awake_line.dart';
import 'bar_panel.dart';
import 'chat_area.dart' show viewRise;
import 'chat_avatar.dart';
import 'disk_trouble.dart';
import 'machine_state.dart';
import 'notifications_off.dart';
import 'project_view.dart' show homeShortened;
import 'stacked_bar.dart';
import 'time.dart';
import 'on_its_way.dart';
import 'out_of_reach.dart' show serverReachProvider;
import 'pc_press.dart';

/// The Machine panel (design page 24, `#d-cpu` to `#d-macdisk`, and the
/// phone's `#p-pmem` and `#p-pdisk`; machine.md, *Machine*): the machine's
/// name and system, then three tiles, CPU, Memory and Disk, each with its
/// share, coloured at its levels, one fact and its bar, and under them where
/// the picked one goes. Once Windows' figures stopped, a line over the
/// tiles says why, and starts them again (S270). While this device's
/// notifications are off, a line over them says so, with Open Settings
/// (A599).
///
/// It floats over the status bar's right end, as the machine's figures open
/// it ([BarPanel]). In the phone's sheet it is a sheet at the phone's size,
/// its rows' facts under their names, then its [foot], Pause all.
class MachinePanel extends HookConsumerWidget {
  const MachinePanel({
    super.key,
    required this.onClose,
    this.trailing,
    this.foot,
  });

  /// What its ✕ does: it closes the panel.
  final VoidCallback onClose;

  /// What stands beside its name in the phone's sheet, as Unpair….
  final Widget? trailing;

  /// What stands under its figures in the phone's sheet, as Pause all.
  final Widget? foot;

  /// Its width, as the page gives it.
  static const width = 520.0;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final hours = Hours.of(context);
    final machine = ref.watch(machineProvider).value ?? const Machine();
    final watched = ref.watch(diskProvider).value;
    final disk = watched?.reading;
    final tile = ref.watch(machineTileProvider);
    final trouble = machine.diskTrouble;
    final now = useTime(ref.watch(clockProvider), (now) {
      // What a trouble's line says of its since, at midnight.
      if (disk == null) {
        return trouble == null ? null : diskTroubleChanges(trouble, now);
      }
      // "measured just now" for its reading's first minute, then its age,
      // counted from its own time; a worktree's "used today" at midnight,
      // as the wall clock's minutes come.
      final measured = waitLabelChanges(disk.at, now);
      final minute = archivedLabelChanges(now);
      return measured.isBefore(minute) ? measured : minute;
    });
    final sheet = Popover.inSheet(context);
    // Disk picked while Machine shows, its last reading over ten minutes
    // old, is measured again, as the disk's watch measures it as Machine
    // opens; the server takes one under way as this.
    final shown = useRef<MachineTile?>(null);
    useEffect(() {
      final was = shown.value;
      shown.value = tile;
      final at = disk?.at;
      if (was != null &&
          tile == MachineTile.disk &&
          at != null &&
          ref.read(clockProvider).now().difference(at) > diskStale) {
        ref.read(backendProvider).measureDisk().ignore();
      }
      return null;
    }, [tile]);
    final tiles = _Tiles(
      machine: machine,
      disk: disk,
      picked: tile,
      onPick: ref.read(machineTileProvider.notifier).pick,
    );
    // Once Windows' figures stopped, a line over the tiles says so and why,
    // ↻ at its end starting them again; it folds open as they stop, and
    // away as they come again (S270; platform.md, *Windows with WSL*;
    // motion.md).
    final stopped = machine.windowsStopped;
    // On the phone, whose tiles have their figures alone, so does what's
    // wrong with the disk (A536; loading.md, *A disk that takes no
    // writes*), which its tile says on the desktop.
    final told = sheet ? trouble : null;
    Widget says(Widget line) => Padding(
      padding: EdgeInsets.only(bottom: BarPanel.gap(context)),
      child: line,
    );
    final top = Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Fold(
          child: told == null
              ? null
              : says(
                  _Says(
                    what: diskTroubleWords(told),
                    why: diskTroubleDetail(told, now, hours),
                  ),
                ),
        ),
        // Off on this device: said while they are, and folding away as you
        // come back with them on (A599).
        Fold(
          child: !ref.watch(notificationsOffProvider.select((now) => now.off))
              ? null
              : says(
                  _Says(
                    what: notificationsOffWords,
                    trailing: _OpenSettings(
                      onPressed: () => unawaited(
                        ref.read(notificationsOffProvider.notifier).open(),
                      ),
                    ),
                  ),
                ),
        ),
        Fold(
          child: stopped == null
              ? null
              : says(
                  _Says(
                    what: windowsStopped,
                    why: stopped,
                    drop: 4,
                    trailing: IconButtonGhost(
                      glyph: Glyphs.reload,
                      label: 'Try again',
                      onPressed: () {
                        if (!ref.read(pcPressProvider).reaches()) return;
                        ref.read(backendProvider).startLoop().ignore();
                      },
                    ),
                  ),
                ),
        ),
        tiles,
      ],
    );
    // Keyed by its tile: a picked tile swaps it at once, a project it
    // opened closing with it (motion.md, *Nothing else moves*), and the
    // panel's height glides to the new one's, its foot staying where it
    // stands (L200). What changes within a tile's own, a project opening
    // or ‹ back, a row as a reading comes, glides as its own motion says.
    final detail = GlideSize(
      alignment: Alignment.topCenter,
      glidesOn: tile,
      child: _Detail(
        key: ValueKey(tile),
        tile: tile,
        machine: machine,
        disk: disk,
        measuring: watched?.measuring ?? false,
        now: now,
      ),
    );
    return BarPanel(
      title: ref.watch(machineCalledProvider),
      system: machineSystem(machine),
      width: width,
      trailing: trailing,
      onClose: onClose,
      // What keeps the computer awake stands under it all: over nothing else
      // on the desktop, and on the phone over Pause all (A668; design page
      // 139).
      foot: const AwakeFold(),
      // Its head, the tiles, and the detail's head and bar stand still;
      // only the picked tile's rows scroll under them, once they're taller
      // than the room left (the owner, machine-r2 n25; L211). The phone's
      // sheet scrolls whole.
      children: sheet
          ? [
              top,
              detail,
              if (foot case final foot?)
                Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [const AwakeFold(), foot],
                ),
            ]
          : [top, Flexible(child: detail)],
    );
  }
}

/// Open Settings at the end of Machine's line that this device's
/// notifications are off (A599), as Unpair… stands in its head.
class _OpenSettings extends StatelessWidget {
  const _OpenSettings({required this.onPressed});

  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) => TouchTarget(
    // The link in it is a screen reader's by itself.
    apart: false,
    child: HeadLink(
      label: openSettingsWords,
      onPressed: onPressed,
      child: Text(
        openSettingsWords,
        style: TextStyle(
          fontSize: _Says.size(context),
          fontWeight: FontWeight.w500,
          color: Palette.of(context).ink,
        ),
      ),
    ),
  );
}

/// A line of Machine's over its tiles: [what] is wrong, then [why], muted,
/// where there's more to say, wrapping as it needs, and [trailing] at its
/// end, as ↻, Start again, once Windows' figures stopped (S270; platform.md,
/// *Windows with WSL*).
class _Says extends StatelessWidget {
  const _Says({required this.what, this.why, this.trailing, this.drop = 0});

  final String what;
  final String? why;
  final Widget? trailing;

  /// How far down its words start, so that their first line stands level
  /// with a [trailing] taller than it, as ↻; none for words, as Open
  /// Settings.
  final double drop;

  /// The size of its words.
  static double size(BuildContext context) =>
      Popover.inSheet(context) ? 12.5 : FontSizes.xs;

  @override
  Widget build(BuildContext context) {
    final palette = Palette.of(context);
    final why = this.why;
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      spacing: 8,
      children: [
        Expanded(
          child: Padding(
            padding: EdgeInsets.only(top: drop),
            child: Text.rich(
              TextSpan(
                children: [
                  TextSpan(
                    text: what,
                    style: TextStyle(
                      fontWeight: FontWeight.w500,
                      color: palette.ink2,
                    ),
                  ),
                  if (why != null)
                    TextSpan(
                      text: ' · $why',
                      style: TextStyle(color: palette.ink3),
                    ),
                ],
              ),
              style: TextStyle(fontSize: size(context)),
            ),
          ),
        ),
        ?trailing,
      ],
    );
  }
}

/// Machine's three tiles (design page 24's `.tiles`), as the app's
/// segmented control: CPU, Memory and Disk, each its icon and name, its
/// share coloured at its levels, its fact and its bar. The picked one shows
/// below where it goes.
class _Tiles extends StatelessWidget {
  const _Tiles({
    required this.machine,
    required this.disk,
    required this.picked,
    required this.onPick,
  });

  final Machine machine;
  final DiskReading? disk;
  final MachineTile picked;
  final ValueChanged<MachineTile> onPick;

  @override
  Widget build(BuildContext context) {
    final palette = Palette.of(context);
    final sheet = Popover.inSheet(context);
    return Tabs<MachineTile>(
      values: MachineTile.values,
      chosen: picked,
      labelOf: (tile) => _nameOf(tile),
      onChosen: onPick,
      tileOf: (tile) {
        final figure = switch (tile) {
          MachineTile.cpu => cpuOf(machine),
          MachineTile.memory => ramOf(machine),
          MachineTile.disk => diskOf(machine),
        };
        final parts = switch (tile) {
          MachineTile.cpu => cpuParts(machine),
          MachineTile.memory => memoryParts(machine),
          MachineTile.disk => diskParts(machine, disk),
        };
        // The phone's tiles, a third of its width, keep their share alone
        // (design page 24's `#p-pmem`), and beside Disk's its drive's name
        // where the machine has two (design page 140's `#phone-pa`).
        final fact = switch (tile) {
          MachineTile.disk when sheet => diskNamed(machine),
          _ => sheet ? null : tileFact(machine, tile),
        };
        final trouble = tileTrouble(machine, tile);
        final name = Text(
          _nameOf(tile),
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: TextStyle(
            fontSize: sheet ? 13 : FontSizes.s,
            fontWeight: FontWeight.w500,
            color: palette.ink2,
          ),
        );
        return Padding(
          padding: sheet
              ? const EdgeInsets.fromLTRB(10, 9, 10, 10)
              : const EdgeInsets.fromLTRB(11, 9, 11, 11),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            spacing: sheet ? 7 : 8,
            children: [
              Row(
                spacing: 6,
                children: [
                  Glyph(_glyphOf(tile), size: 14, color: palette.ink3),
                  // Whole in a third of the phone's width, a little smaller
                  // than its larger text where it must.
                  Flexible(
                    child: TextSize.larger(context)
                        ? FittedBox(fit: BoxFit.scaleDown, child: name)
                        : name,
                  ),
                ],
              ),
              Row(
                crossAxisAlignment: CrossAxisAlignment.baseline,
                textBaseline: TextBaseline.alphabetic,
                spacing: 7,
                children: [
                  Text(
                    figure.label,
                    style: TextStyle(
                      fontFamily: Fonts.mono,
                      fontSize: sheet ? 17 : 18,
                      fontWeight: FontWeight.w600,
                      height: 1,
                      letterSpacing: -.02 * 18,
                      fontFeatures: const [FontFeature.tabularFigures()],
                      // A disk that keeps nothing is red however little
                      // of it is used (A536).
                      color:
                          levelColour(
                            palette,
                            trouble == Level.bad ? trouble : figure.level,
                          ) ??
                          palette.ink,
                    ),
                  ),
                  if (fact != null)
                    Flexible(
                      child: Text(
                        fact,
                        maxLines: 1,
                        softWrap: false,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          fontSize: FontSizes.xs,
                          color: levelColour(palette, trouble) ?? palette.ink3,
                        ),
                      ),
                    ),
                ],
              ),
              StackedBar(
                parts: parts,
                separator: tile == picked ? palette.page : palette.well,
              ),
            ],
          ),
        );
      },
    );
  }

  static String _nameOf(MachineTile tile) => switch (tile) {
    MachineTile.cpu => 'CPU',
    MachineTile.memory => 'Memory',
    MachineTile.disk => 'Disk',
  };

  static GlyphData _glyphOf(MachineTile tile) => switch (tile) {
    MachineTile.cpu => Glyphs.cpu,
    MachineTile.memory => Glyphs.ram,
    MachineTile.disk => Glyphs.disk,
  };
}

/// What one of a list's rows marks it with: an agent's face, a part's
/// colour, a project's, the circle of "N more", or none for a worktree.
sealed class _Mark {
  const _Mark();
}

class _Face extends _Mark {
  const _Face(this.chat);

  final Chat chat;
}

class _Dot extends _Mark {
  const _Dot(this.group);

  final MachineGroup group;
}

class _ProjectDot extends _Mark {
  const _ProjectDot(this.colour);

  final Color colour;
}

class _More extends _Mark {
  const _More();
}

class _NoMark extends _Mark {
  const _NoMark();
}

/// One row of where the picked tile goes: its mark, its name and, for a
/// worktree, its branch, its figure, by which its bar fills against the
/// list's largest, and its fact. [under] are the rows it opens to, as
/// "N more"'s rest, a project's worktrees, or an agent's, the server's or
/// a worktree's parts; [project] is the project it opens in place.
@immutable
class _Line {
  const _Line({
    required this.mark,
    required this.name,
    required this.value,
    required this.figure,
    this.fact = '',
    this.branch,
    this.under = const [],
    this.gathers = false,
    this.project,
    this.group = MachineGroup.work,
    Object? id,
  }) : id = id ?? name;

  /// What it stands for, which knows its row as it comes, goes and opens:
  /// an agent's chat, a project, "N more" by its place, else its name.
  final Object id;

  final _Mark mark;
  final String name;
  final String? branch;
  final double? value;
  final String figure;
  final String fact;
  final List<_Line> under;

  /// Whether its rows stand in its place once it opens, as "N more"'s, each
  /// with its own figure, so that it drops its own (machine.md, *An opened
  /// "N more" or "Other" row*); else they're its parts, under it.
  final bool gathers;

  final ProjectId? project;

  /// The colour of its bar.
  final MachineGroup group;
}

/// One group of a list (design page 24's `.wg`): its colour, its title, its
/// total and its rows.
@immutable
class _Group {
  const _Group(this.group, this.title, this.total, this.lines);

  final MachineGroup group;
  final String title;
  final String total;
  final List<_Line> lines;
}

/// What knows "N more"'s row, whatever its count.
const _moreId = #more;

/// [sorted], each known by [idOf], in the [order] its rows first showed
/// in while their tile shows: each keeps its place as the figures change
/// in place (machine.md, *Calm*), and one that comes stands after them in
/// [sorted]'s order. [order] takes the order shown now.
List<T> _keptOrder<T>(
  List<T> sorted,
  Object Function(T) idOf,
  ObjectRef<List<Object>?> order,
) {
  final kept = order.value;
  final ordered = kept == null
      ? sorted
      : [
          for (final id in kept) ...sorted.where((each) => idOf(each) == id),
          for (final each in sorted)
            if (!kept.contains(idOf(each))) each,
        ];
  order.value = [for (final each in ordered) idOf(each)];
  return ordered;
}

/// What the picked tile shows below the tiles (design page 24's `.det`):
/// its title, its big bar, and where it goes, by group; on Disk a project
/// opened in place, with ‹ back to the list.
class _Detail extends HookConsumerWidget {
  const _Detail({
    super.key,
    required this.tile,
    required this.machine,
    required this.disk,
    required this.measuring,
    required this.now,
  });

  final MachineTile tile;
  final Machine machine;
  final DiskReading? disk;

  /// Whether the server measures the disk now, whatever started it: ↻
  /// turns until its reading comes, and a click meanwhile asks nothing
  /// (page 66's `#disk`).
  final bool measuring;
  final DateTime now;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final disk = this.disk;
    // Each tile watches only what it names: CPU and Memory their agents'
    // chats, Disk its projects.
    final chats = tile == MachineTile.disk
        ? const <Chat>[]
        : ref.watch(chatsProvider).value ?? const <Chat>[];
    final projects = tile == MachineTile.disk
        ? ref.watch(projectsProvider).value ?? const <Project>[]
        : const <Project>[];
    final sheet = Popover.inSheet(context);
    final opened = useState<ProjectId?>(null);
    // The order its rows first showed in, which they keep while it shows.
    final order = useRef<List<Object>?>(null);
    final measure = tile == MachineTile.disk
        ? (
            measuring: measuring,
            // One the server refuses leaves the reading as it was; a click
            // while one runs asks nothing more.
            onMeasure: () {
              if (measuring || !ref.read(pcPressProvider).reaches()) return;
              ref.read(backendProvider).measureDisk().ignore();
            },
          )
        : null;
    // Live only while the PC is reached: with it out of reach, the figures
    // are from before (loading.md, *Out of reach*; A570).
    final reached = !ref.watch(
      serverReachProvider.select((reach) => reach.lost),
    );
    final when = switch (tile) {
      MachineTile.cpu || MachineTile.memory => 'live',
      MachineTile.disk => switch (disk) {
        final disk? => measuredLabel(disk.at, now),
        null => null,
      },
    };
    final held = switch ((opened.value, disk)) {
      (final id?, final disk?) when tile == MachineTile.disk =>
        disk.projects.where((each) => each.project == id).firstOrNull,
      _ => null,
    };
    // A project opens as another view in the list's place, rising from
    // below, and ‹ brings the list back from above (motion.md).
    if (held != null) {
      return ViewSwap(
        rise: viewRise,
        expand: false,
        child: _ProjectDetail(
          key: ValueKey(held.project),
          held: held,
          project: projects
              .where((each) => each.id == held.project)
              .firstOrNull,
          when: when,
          now: now,
          onMeasure: measure,
          onBack: () => opened.value = null,
        ),
      );
    }
    final groups = switch (tile) {
      MachineTile.cpu || MachineTile.memory => _holderGroups(
        tile,
        chats,
        described: ref.watch(agentsProvider).value ?? Agents.none,
        merged: sheet || tile == MachineTile.cpu,
        sheet: sheet,
        shown: sheet ? 2 : 4,
        order: order,
      ),
      MachineTile.disk => _diskGroups(
        projects,
        shown: sheet ? 3 : null,
        order: order,
      ),
    };
    final parts = switch (tile) {
      MachineTile.cpu => cpuParts(machine),
      MachineTile.memory => memoryParts(machine),
      MachineTile.disk => diskParts(machine, disk),
    };
    final vm = machine.vm;
    final vmSays = switch ((tile, vm)) {
      (MachineTile.memory, final vm?) =>
        '$vm holds ${switch (machine.wslHolds) {
          final holds? => wholeSizeLabel(holds),
          null => '–',
        }}',
      (MachineTile.disk, final vm?) => switch (machine.wslDiskHolds) {
        final holds? => "$vm's disk holds ${wholeSizeLabel(holds)}",
        // Over a drive's own bar, what stands there is said all the same.
        null when machine.windowsDrive != null => "$vm's disk",
        null => "$vm's disk holds –",
      },
      _ => null,
    };
    return ViewSwap(
      rise: -viewRise,
      expand: false,
      child: Column(
        key: const ValueKey(_List),
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        spacing: 8,
        children: [
          _DetailHead(
            title: switch (tile) {
              MachineTile.cpu => "Where it's busy",
              MachineTile.memory => "Where it's held",
              MachineTile.disk => "Where it's kept",
            },
            when: when,
            whenShows: tile == MachineTile.disk || reached,
            onMeasure: measure,
          ),
          if (tile == MachineTile.disk && machine.windowsDrive != null)
            _Drives(machine: machine, disk: disk, vmSays: vmSays)
          else
            MachineBigBar(
              parts: parts,
              vmSays: vmSays,
              vmShare: vmShareOf(machine, tile),
              saysSize: sheet ? 12 : FontSizes.xs,
            ),
          // Disk's rows, until its first reading is in, Ruddr's face once
          // it has been on its way a while (loading.md).
          _Rows(
            child: WaitsFor(
              wait: tile == MachineTile.disk && disk == null
                  ? waitOf(
                      // Heard with no reading yet, as while the first
                      // measure runs, it is still on its way, unless the
                      // watch failed since.
                      switch (ref.watch(diskProvider)) {
                        AsyncValue(
                          isLoading: false,
                          :final error?,
                          :final stackTrace?,
                        ) =>
                          AsyncError(error, stackTrace),
                        AsyncValue(hasValue: true) => const AsyncLoading(),
                        final watched => watched,
                      },
                      reading: 'Measuring the disk',
                      failed: "Couldn't measure the disk",
                      again: () => ref.invalidate(diskProvider),
                    )
                  : null,
              expand: false,
              builder: (_) => _List(
                groups: groups,
                onOpen: (project) => opened.value = project,
              ),
            ),
          ),
        ],
      ),
    );
  }

  /// Where CPU or Memory goes: the agents, each by its face, the largest
  /// first as the tile opens, in the [order] they then keep, [shown] of
  /// them and the rest under "N more"; Ruddr's app, its pages and its
  /// server with hc, the app and its pages together where [merged]; the
  /// rest of the machine; and on Memory the VM's cache, held but unused.
  /// An agent's program is named as [described] name it (A147).
  List<_Group> _holderGroups(
    MachineTile tile,
    List<Chat> chats, {
    required Agents described,
    required bool merged,
    required bool sheet,
    required int shown,
    required ObjectRef<List<Object>?> order,
  }) {
    final cpu = tile == MachineTile.cpu;
    final holders = machine.holders ?? const <MachineHolder>[];
    double? valueOf(MachineHolder holder) =>
        cpu ? holder.cpu : holder.memory?.toDouble();
    String figureOf(double? value) =>
        cpu ? busyLabel(value) : sizeLabel(value?.round());
    String processes(Iterable<MachineHolder> holders) =>
        switch (sumOf([for (final holder in holders) holder.processes])) {
          final count? => countLabel(count, 'process', 'processes'),
          null => '',
        };
    _Line lineOf(
      Iterable<MachineHolder> holders, {
      required _Mark mark,
      required String name,
      required String fact,
      required MachineGroup group,
      List<_Line> under = const [],
      bool gathers = false,
      Object? id,
    }) {
      final value = _sumOfValues([for (final h in holders) valueOf(h)]);
      return _Line(
        id: id,
        mark: mark,
        name: name,
        value: value,
        figure: figureOf(value),
        fact: fact,
        under: under,
        gathers: gathers,
        group: group,
      );
    }

    // A holder's parts, in the server's order, each with its share of the
    // holder's figure (machine.md, *A row opens in place to its parts*).
    List<_Line> partsOf(MachineHolder holder, {Chat? chat}) => [
      for (final part in holder.parts)
        _Line(
          id: part.kind,
          mark: const _NoMark(),
          name: _partName(part.kind),
          value: cpu ? part.cpu : part.memory?.toDouble(),
          figure: figureOf(cpu ? part.cpu : part.memory?.toDouble()),
          fact: _partFact(part, chat: chat, agents: described),
          group: holder.group,
        ),
    ];

    final agents = _keptOrder(
      [
        for (final holder in holders)
          if (holder.kind == HolderKind.agent) holder,
      ]..sort((a, b) => (valueOf(b) ?? -1).compareTo(valueOf(a) ?? -1)),
      (agent) => agent.chat!.value,
      order,
    );
    List<_Line> agentLines(Iterable<MachineHolder> agents) => [
      for (final agent in agents)
        switch (chats.where((chat) => chat.id == agent.chat).firstOrNull) {
          final chat? => lineOf(
            [agent],
            id: agent.chat,
            mark: _Face(chat),
            name: chat.name,
            fact: processes([agent]),
            group: MachineGroup.work,
            under: partsOf(agent, chat: chat),
          ),
          null => lineOf(
            [agent],
            id: agent.chat,
            mark: const _Dot(MachineGroup.work),
            name: 'An agent',
            fact: processes([agent]),
            group: MachineGroup.work,
            under: partsOf(agent),
          ),
        },
    ];
    final rest = agents.skip(shown).toList();
    final ofKind = <HolderKind, List<MachineHolder>>{
      for (final kind in HolderKind.values)
        kind: [
          for (final holder in holders)
            if (holder.kind == kind) holder,
        ],
    };
    final app = ofKind[HolderKind.app]!;
    final pages = ofKind[HolderKind.pages]!;
    String side(Iterable<MachineHolder> holders) =>
        sideOf(machine, inVm: holders.firstOrNull?.inVm ?? false);
    String webViews(List<MachineHolder> pages) =>
        switch (sumOf([for (final page in pages) page.processes])) {
          final count? => countLabel(count, 'web view'),
          null => '',
        };
    final ruddr = [
      if (merged && (app.isNotEmpty || pages.isNotEmpty))
        lineOf(
          [...app, ...pages],
          mark: const _Dot(MachineGroup.ruddr),
          name: 'The app and its pages',
          fact: [
            side([...app, ...pages]),
            if (sheet && pages.isNotEmpty) webViews(pages),
          ].where((part) => part.isNotEmpty).join(' · '),
          group: MachineGroup.ruddr,
        )
      else ...[
        if (app.isNotEmpty)
          lineOf(
            app,
            mark: const _Dot(MachineGroup.ruddr),
            name: 'The app',
            fact: side(app),
            group: MachineGroup.ruddr,
          ),
        if (pages.isNotEmpty)
          lineOf(
            pages,
            mark: const _Dot(MachineGroup.ruddr),
            name: 'Its pages',
            fact: webViews(pages),
            group: MachineGroup.ruddr,
          ),
      ],
      for (final server in ofKind[HolderKind.server]!)
        lineOf(
          [server],
          mark: const _Dot(MachineGroup.ruddr),
          name: 'Server and hc',
          fact: side([server]),
          group: MachineGroup.ruddr,
          under: partsOf(server),
        ),
    ];
    final vm = machine.vm;
    final other = [
      for (final holder in ofKind[HolderKind.other]!)
        lineOf(
          [holder],
          mark: const _Dot(MachineGroup.other),
          name: switch ((holder.inVm, vm)) {
            (true, final vm?) => 'Other in $vm',
            (false, _?) => '${side([holder])} apps',
            _ => 'Other apps',
          },
          fact: side([holder]),
          group: MachineGroup.other,
        ),
    ];
    final held = [
      if (!cpu)
        for (final cache in ofKind[HolderKind.cache]!)
          lineOf(
            [cache],
            mark: const _Dot(MachineGroup.held),
            name: "${vm ?? 'The system'}'s cache",
            fact: 'held by ${vm ?? 'the system'}',
            group: MachineGroup.held,
          ),
    ];
    final work = [
      ...agentLines(agents.take(shown)),
      if (rest.isNotEmpty)
        lineOf(
          rest,
          id: _moreId,
          mark: const _More(),
          name: '${rest.length} more',
          fact: processes(rest),
          group: MachineGroup.work,
          under: agentLines(rest),
          gathers: true,
        ),
    ];
    return [
      for (final (group, title, lines) in [
        (MachineGroup.work, 'Agents', work),
        (MachineGroup.ruddr, 'Ruddr', ruddr),
        (MachineGroup.other, 'Other', other),
        (MachineGroup.held, 'Held, unused', held),
      ])
        if (lines.isNotEmpty)
          _Group(
            group,
            title,
            figureOf(_sumOfValues([for (final line in lines) line.value])),
            lines,
          ),
    ];
  }

  /// Where Disk goes: each project, the largest first as the tile opens,
  /// in the [order] they then keep, [shown] of them on the phone and the
  /// rest under "N more", each opening in place; Ruddr's data; the rest;
  /// and the free space the VM's disk holds.
  List<_Group> _diskGroups(
    List<Project> projects, {
    required int? shown,
    required ObjectRef<List<Object>?> order,
  }) {
    final disk = this.disk;
    if (disk == null) return const [];
    _Line line(
      int? size, {
      required _Mark mark,
      required String name,
      String fact = '',
      MachineGroup group = MachineGroup.work,
      ProjectId? project,
      List<_Line> under = const [],
      bool gathers = false,
      Object? id,
    }) => _Line(
      id: id,
      mark: mark,
      name: name,
      value: size?.toDouble(),
      figure: sizeLabel(size),
      fact: fact,
      group: group,
      project: project,
      under: under,
      gathers: gathers,
    );
    final held = _keptOrder(
      [...disk.projects]
        ..sort((a, b) => (b.total ?? -1).compareTo(a.total ?? -1)),
      (project) => project.project.value,
      order,
    );
    Project? projectOf(ProjectDisk held) =>
        projects.where((each) => each.id == held.project).firstOrNull;
    List<_Line> projectLines(Iterable<ProjectDisk> held) => [
      for (final each in held)
        line(
          each.total,
          mark: _ProjectDot(switch (projectOf(each)) {
            final project? => AvatarPalettes.dotOf(project.palette),
            null => AvatarPalettes.dotOf(ProjectPalette.teal),
          }),
          id: each.project.value,
          name: projectOf(each)?.name ?? 'A project',
          fact: switch (each.worktrees.length) {
            0 => '',
            final count => countLabel(count, 'worktree'),
          },
          project: each.project,
        ),
    ];
    final rest = shown == null ? const <ProjectDisk>[] : held.skip(shown);
    final vm = machine.vm;
    final work = [
      ...projectLines(shown == null ? held : held.take(shown)),
      if (rest.isNotEmpty)
        line(
          sumOf([for (final each in rest) each.total]),
          id: _moreId,
          mark: const _More(),
          name: '${rest.length} more',
          fact: [
            for (final each in rest) projectOf(each)?.name ?? 'A project',
          ].join(', '),
          under: projectLines(rest),
          gathers: true,
        ),
    ];
    final mainDisk = mainDiskOf(machine) ?? '';
    // Windows' own drive, where WSL's disk stands on another (design page
    // 140): each row then names its drive, and what else lies on the one your
    // work is on has a row of its own, while there is any.
    final windows = machine.windowsDrive;
    final besideVm = besideVmOf(machine, disk);
    final other = [
      if (vm != null) ...[
        line(
          windows == null ? besideVm : windows.used,
          mark: const _Dot(MachineGroup.other),
          name: sideOf(machine, inVm: false),
          fact: windows == null ? mainDisk : windows.name ?? '',
          group: MachineGroup.other,
        ),
        line(
          disk.vmOther,
          mark: const _Dot(MachineGroup.other),
          name: 'Other in $vm',
          fact: windows == null ? vm : mainDisk,
          group: MachineGroup.other,
        ),
        if (windows != null && besideVm != null && besideVm > 0)
          line(
            besideVm,
            mark: const _Dot(MachineGroup.other),
            name: 'Other on $mainDisk',
            group: MachineGroup.other,
          ),
      ] else
        line(
          disk.other,
          mark: const _Dot(MachineGroup.other),
          name: 'Other',
          fact: sideOf(machine, inVm: false),
          group: MachineGroup.other,
        ),
    ];
    return [
      if (work.isNotEmpty)
        _Group(
          MachineGroup.work,
          'Projects',
          sizeLabel(sumOf([for (final each in held) each.total])),
          work,
        ),
      _Group(MachineGroup.ruddr, 'Ruddr', sizeLabel(disk.ruddr), [
        line(
          disk.ruddr,
          mark: const _Dot(MachineGroup.ruddr),
          name: 'Its data',
          fact: 'chats, pages, images',
          group: MachineGroup.ruddr,
        ),
      ]),
      _Group(
        MachineGroup.other,
        'Other',
        sizeLabel(
          vm != null
              ? sumOf([windows?.used, besideVm, disk.vmOther])
              : disk.other,
        ),
        other,
      ),
      if (vm != null)
        _Group(MachineGroup.held, 'Held, free', sizeLabel(disk.vmFree), [
          line(
            disk.vmFree,
            mark: const _Dot(MachineGroup.held),
            name: "Free in $vm's disk",
            fact: "until it's compacted",
            group: MachineGroup.held,
          ),
        ]),
    ];
  }
}

/// The machine's two drives, where WSL's disk stands on one and Windows on
/// another (design page 140's `#disk-a` and `#phone-pa`): each its bar, the one
/// your work is on first, and over it its name, what stands on it, how full it
/// is, at its level, and what's free. One that isn't read has its name and what
/// stands on it alone.
class _Drives extends StatelessWidget {
  const _Drives({
    required this.machine,
    required this.disk,
    required this.vmSays,
  });

  final Machine machine;
  final DiskReading? disk;

  /// What stands on the drive your work is on: WSL's disk, and what it holds
  /// of it once that's known.
  final String? vmSays;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(bottom: 4),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: 11,
      children: [
        for (final drive in drivesOf(machine))
          DriveBar(
            drive: drive,
            holds: drive == machine.windowsDrive
                ? sideOf(machine, inVm: false)
                : vmSays ?? '',
            parts: driveParts(machine, drive, disk),
            sheet: Popover.inSheet(context),
          ),
      ],
    ),
  );
}

/// A holder's part's name (design page 24's round 2, `#d-agent` and
/// `#d-server`).
String _partName(MachinePartKind kind) => switch (kind) {
  MachinePartKind.agent => 'Main agent process',
  MachinePartKind.tests => 'Tests',
  MachinePartKind.builds => 'Builds',
  MachinePartKind.languageServers => 'Language servers',
  MachinePartKind.tools => 'Agent tools',
  MachinePartKind.landChecks => 'Land checks',
  MachinePartKind.server => 'Main process',
  MachinePartKind.hc => 'Herdr-core (hc)',
  MachinePartKind.other => 'Other processes',
};

/// What a holder's [part] says beside its figure (machine.md, *An agent's
/// parts*, *Server and hc's parts*): an agent's own process, its program
/// by the name [agents] give it and model, as `Claude, Opus`, from its
/// [chat]; a run's units and command, as `A131 · flutter test`; language
/// servers' reviews, as `S147's review`, else their folders; else what it
/// runs.
String _partFact(MachinePart part, {Chat? chat, Agents agents = Agents.none}) =>
    switch (part.kind) {
      MachinePartKind.agent => switch (chat) {
        final chat? => [
          agents.of(chat.kind).name,
          ?chat.runsOn?.model,
        ].join(', '),
        null => '',
      },
      MachinePartKind.tests ||
      MachinePartKind.builds ||
      MachinePartKind.landChecks => [
        if (part.units.isNotEmpty) part.units.join(', '),
        if (part.commands.isNotEmpty) _listed(part.commands),
      ].join(' · '),
      MachinePartKind.languageServers when part.reviews.isNotEmpty =>
        '${_listed([for (final review in part.reviews) "$review's"])} '
            '${nounOf(part.reviews.length, 'review')}',
      MachinePartKind.languageServers when part.folders.isNotEmpty => _listed([
        for (final folder in part.folders) folder.split('/').last,
      ]),
      _ => _listed(part.commands),
    };

/// A worktree's part's name (design page 24's round 2, `#d-wt`).
String _diskPartName(DiskPartKind kind) => switch (kind) {
  DiskPartKind.scratch => 'Scratch',
  DiskPartKind.buildOutputs => 'Build outputs',
  DiskPartKind.toolCaches => 'Tool caches',
  DiskPartKind.source => 'Source',
  DiskPartKind.untracked => 'Untracked',
  DiskPartKind.otherIgnored => 'Other ignored files',
  DiskPartKind.gitHistory => 'Git history',
};

/// What a worktree's [part] says beside its figure (machine.md, *A
/// worktree's parts*): the folders found, as `.dart_tool`, the scratch's
/// with how many folders it holds, as `.fidelity, 104 folders`; the
/// source what it is, files git tracks.
String _diskPartFact(DiskPart part) => switch (part) {
  DiskPart(kind: DiskPartKind.source) => 'tracked by git',
  DiskPart(kind: DiskPartKind.scratch, :final count) when count > 0 => [
    if (part.names.isNotEmpty) _listed(part.names),
    countLabel(count, 'folder'),
  ].join(', '),
  DiskPart(:final names) when names.isNotEmpty => _listed(names),
  DiskPart(:final count) when count > 0 => countLabel(count, 'file'),
  _ => '',
};

/// [names] as a fact lists them: the first two, then how many more, as
/// `git, dart and 15 more`.
String _listed(List<String> names) => switch (names) {
  [] => '',
  [final one] => one,
  [final one, final two] => '$one and $two',
  [final one, final two, ...final rest] => '$one, $two and ${rest.length} more',
};

/// [parts] as the rows a worktree or a project's folder opens to, in the
/// server's order, each with its share of the row's figure.
List<_Line> _diskPartLines(List<DiskPart>? parts) => [
  for (final part in parts ?? const <DiskPart>[])
    _Line(
      id: part.kind,
      mark: const _NoMark(),
      name: _diskPartName(part.kind),
      value: part.size.toDouble(),
      figure: sizeLabel(part.size),
      fact: _diskPartFact(part),
    ),
];

/// The sum of [values] read, or null when none was.
double? _sumOfValues(Iterable<double?> values) {
  double? sum;
  for (final value in values) {
    if (value != null) sum = (sum ?? 0) + value;
  }
  return sum;
}

/// A project opened in place on Disk (design page 24's `#d-proj`): ‹, its
/// colour, its name and all it holds, then its folder, its worktrees, which
/// open by their row to each one with its branch, Ruddr's lands and
/// reviews, its agents' scratchpads, and their sessions, by their names
/// in the registry's order (A147).
class _ProjectDetail extends ConsumerWidget {
  const _ProjectDetail({
    super.key,
    required this.held,
    required this.project,
    required this.when,
    required this.now,
    required this.onMeasure,
    required this.onBack,
  });

  final ProjectDisk held;
  final Project? project;
  final String? when;

  /// What a worktree's last use is told against.
  final DateTime now;
  final _Measure? onMeasure;
  final VoidCallback onBack;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final agents = ref.watch(agentsProvider).value ?? Agents.none;
    _Line line(
      int? size,
      String name,
      String fact, {
      List<_Line> under = const [],
    }) => _Line(
      mark: const _Dot(MachineGroup.work),
      name: name,
      value: size?.toDouble(),
      figure: sizeLabel(size),
      fact: fact,
      under: under,
    );
    final worktrees = [...held.worktrees]
      ..sort((a, b) => (b.size ?? -1).compareTo(a.size ?? -1));
    final lines = [
      line(held.folder, 'Its folder', switch (project) {
        final project? => homeShortened(project.folder),
        null => '',
      }, under: _diskPartLines(held.folderParts)),
      if (worktrees.isNotEmpty)
        line(
          held.worktreesSize,
          'Worktrees',
          countLabel(worktrees.length, 'worktree'),
          under: [
            for (final worktree in worktrees)
              _Line(
                id: worktree.path,
                mark: const _NoMark(),
                name: worktree.path.split('/').last,
                branch: worktree.branch ?? 'detached',
                value: worktree.size?.toDouble(),
                figure: sizeLabel(worktree.size),
                fact: switch (worktree.usedAt) {
                  final at? => usedLabel(at, now),
                  null => '',
                },
                under: _diskPartLines(worktree.parts),
              ),
          ],
        ),
      line(
        held.checkouts,
        'Lands and reviews',
        countLabel(held.checkoutCount, 'checkout'),
      ),
      line(
        held.scratchpads,
        'Scratchpads',
        countLabel(held.scratchpadFolders, 'folder'),
      ),
      line(held.sessions, 'Sessions', agents.namesOf(agents.kinds)),
    ];
    final sheet = Popover.inSheet(context);
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: 8,
      children: [
        _DetailHead(
          back: onBack,
          project: (
            colour: AvatarPalettes.dotOf(
              project?.palette ?? ProjectPalette.teal,
            ),
            total: sizeLabel(held.total),
          ),
          title: project?.name ?? 'A project',
          when: when,
          onMeasure: onMeasure,
        ),
        _Rows(
          child: _List(
            groups: [_Group(MachineGroup.work, '', '', lines)],
            headless: true,
            subdued: !sheet,
          ),
        ),
      ],
    );
  }
}

/// A detail's rows, under its head and bar: on the window's panel they
/// scroll in the room those leave, once they're taller, with no scrollbar,
/// as the wheel and a drag glide everywhere (the owner, machine-r2 n25;
/// L211), a line under the bar once a row has gone under it (polish.md,
/// *13*), and what a row draws past the list's sides, its ground and a
/// working face's ring, whole ([_LineRow.past]). In the phone's sheet, which
/// scrolls whole and hands a pull down past its top to the sheet, they
/// stand in it as they are.
class _Rows extends StatelessWidget {
  const _Rows({required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) => Popover.inSheet(context)
      ? child
      : Flexible(
          child: GlideScrollView(
            bars: BarsAt.head,
            past: _LineRow.past,
            child: child,
          ),
        );
}

/// Disk's ↻: whether a measure runs, which it turns for, and what a click
/// does.
typedef _Measure = ({bool measuring, VoidCallback onMeasure});

/// A detail's title row (design page 24's `.dh`): its title, when it was
/// read, and on Disk ↻, which measures now, turning while a measure runs
/// (page 66's `#disk`); a project's has ‹ before its colour, its name and
/// all it holds.
class _DetailHead extends StatelessWidget {
  const _DetailHead({
    required this.title,
    required this.when,
    this.whenShows = true,
    required this.onMeasure,
    this.back,
    this.project,
  });

  final String title;
  final String? when;

  /// Whether [when] shows: it fades out and back in, its room kept, so that
  /// nothing beside it moves.
  final bool whenShows;
  final _Measure? onMeasure;
  final VoidCallback? back;
  final ({Color colour, String total})? project;

  @override
  Widget build(BuildContext context) {
    final palette = Palette.of(context);
    final tall = TextSize.box(context, 24, fontSize: FontSizes.l);
    final sheet = Popover.inSheet(context);
    final read = when == null
        ? null
        : ShownFade(
            shown: whenShows,
            child: Text(
              when!,
              style: TextStyle(
                fontSize: sheet ? 12.5 : FontSizes.xs,
                color: palette.ink3,
              ),
            ),
          );
    // When it was read stands under its title where the phone's text is
    // larger, which leaves it no room beside.
    final under = sheet && TextSize.larger(context);
    final row = SizedBox(
      height: tall,
      child: Row(
        spacing: 8,
        children: [
          if (back case final back?)
            Transform.translate(
              offset: const Offset(-6, 0),
              child: PanelBack(onPressed: back),
            ),
          if (project case (:final colour, total: _))
            _ProjectSquare(colour: colour, size: sheet ? 11 : 10),
          // Its title and a project's total take the row's room, as they
          // need it, before what's at its end.
          Flexible(
            fit: FlexFit.tight,
            child: Row(
              spacing: 8,
              children: [
                Flexible(
                  child: Text(
                    title,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontSize: project != null
                          ? (sheet ? 15 : FontSizes.m)
                          : (sheet ? 14 : FontSizes.s),
                      fontWeight: FontWeight.w600,
                      color: palette.ink,
                    ),
                  ),
                ),
                if (project case (:final total, colour: _))
                  Text(
                    total,
                    style: TextStyle(
                      fontFamily: Fonts.mono,
                      fontSize: sheet ? 12.5 : 11.5,
                      fontWeight: FontWeight.w500,
                      fontFeatures: const [FontFeature.tabularFigures()],
                      color: palette.ink2,
                    ),
                  ),
              ],
            ),
          ),
          if (!under) ?read,
          if (onMeasure case (:final measuring, :final onMeasure))
            IconButtonGhost(
              glyph: Glyphs.reload,
              label: 'Measure now',
              turning: measuring,
              onPressed: onMeasure,
            ),
        ],
      ),
    );
    return read != null && under
        ? Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [row, read],
          )
        : row;
  }
}

/// Where the picked tile goes (design page 24's `.wl`): each group's
/// colour, title and total, then its rows; a row that opens shows its rows
/// under it, folding open downward from it (motion.md, *Lists*), and one
/// row is open at a time among those beside it: opening another closes it,
/// with what it opened (machine.md, *A row opens in place to its parts*).
/// Each row's bar fills against the list's largest figure.
class _List extends HookWidget {
  const _List({
    required this.groups,
    this.onOpen,
    this.headless = false,
    this.subdued = false,
  });

  final List<_Group> groups;

  /// What a project's row does: it opens the project in place.
  final ValueChanged<ProjectId>? onOpen;

  /// Whether its one group goes untitled, as a project's.
  final bool headless;

  /// Whether the rows under another row draw their bars fainter, as a
  /// project's worktrees.
  final bool subdued;

  @override
  Widget build(BuildContext context) {
    // The rows open, each known by its id rather than by where it stands,
    // so that one the ranking moves, as an agent between the four and "N
    // more", stays open wherever it goes until you close it (L362).
    final open = useState<Set<Object>>(const {});
    Iterable<double?> valuesOf(_Line line) sync* {
      yield line.value;
      for (final under in line.under) {
        yield* valuesOf(under);
      }
    }

    final largest =
        [
          for (final group in groups)
            for (final line in group.lines) ...valuesOf(line),
        ].whereType<double>().fold(
          0.0,
          (most, value) => value > most ? value : most,
        );
    bool isOpen(_Line line) => open.value.contains(line.id);
    // [line] and every row under it, as their ids.
    Iterable<Object> idsIn(_Line line) sync* {
      yield line.id;
      for (final under in line.under) {
        yield* idsIn(under);
      }
    }

    // A click closes [line] with what it opened, or opens it, closing the
    // rows [beside] it with what they opened: one open at a time there.
    VoidCallback? tapOf(_Line line, List<_Line> beside) => switch (line) {
      _Line(:final project?) when onOpen != null => () => onOpen!(project),
      _Line(under: [_, ...]) => () {
        final closed = isOpen(line)
            ? idsIn(line).toSet()
            : {
                for (final other in beside)
                  if (other.id != line.id) ...idsIn(other),
              };
        open.value = {
          ...open.value.difference(closed),
          if (!isOpen(line)) line.id,
        };
      },
      _ => null,
    };
    // [line]'s row among those [beside] it, set in [depth] steps, and what
    // it opens to: "N more"'s rows stand where it does, its parts a step in.
    List<Widget> rowsOf(
      _Line line, {
      required Object key,
      required List<_Line> beside,
      required int depth,
    }) {
      final opened = isOpen(line);
      return [
        _LineRow(
          key: ValueKey(('line', key)),
          line: line,
          largest: largest,
          open: opened,
          onTap: tapOf(line, beside),
          depth: depth,
          subdued: subdued,
        ),
        if (line.under.isNotEmpty)
          Fold(
            key: ValueKey(('under', key)),
            // Open, its rows draw past the list's sides as those over it do
            // ([_LineRow.past]).
            cutsOpen: false,
            child: opened
                // Its rows come and go in place too.
                ? GlideColumn(
                    children: [
                      for (final under in line.under)
                        ...rowsOf(
                          under,
                          key: under.id,
                          beside: line.under,
                          depth: line.gathers ? depth : depth + 1,
                        ),
                    ],
                  )
                : null,
          ),
      ];
    }

    // Built once it has rows, so that those it opens with show at once;
    // after them, a row that comes opens in place as those below glide
    // down, and one that goes folds away as they glide up (motion.md).
    if (groups.isEmpty) return const SizedBox.shrink();
    final lines = [for (final group in groups) ...group.lines];
    return GlideColumn(
      children: [
        for (final (index, group) in groups.indexed) ...[
          if (!headless)
            _GroupHead(
              key: ValueKey(('group', group.group)),
              group: group,
              first: index == 0,
            ),
          for (final line in group.lines)
            ...rowsOf(
              line,
              key: (group.group, line.id),
              beside: lines,
              depth: 0,
            ),
        ],
      ],
    );
  }
}

/// A group's head (design page 24's `.wg`): its colour, its title and its
/// total, under the figures' column.
class _GroupHead extends StatelessWidget {
  const _GroupHead({super.key, required this.group, required this.first});

  final _Group group;
  final bool first;

  @override
  Widget build(BuildContext context) {
    final palette = Palette.of(context);
    final sheet = Popover.inSheet(context);
    final title = Text(
      group.title.toUpperCase(),
      maxLines: 1,
      overflow: TextOverflow.ellipsis,
      style: TextStyle(
        fontSize: sheet ? 11.5 : FontSizes.xs,
        fontWeight: FontWeight.w600,
        letterSpacing: .06 * (sheet ? 11.5 : FontSizes.xs),
        color: palette.ink3,
      ),
    );
    final total = Text(
      group.total,
      textAlign: TextAlign.right,
      style: TextStyle(
        fontFamily: Fonts.mono,
        fontSize: sheet ? 12 : 11,
        fontWeight: FontWeight.w500,
        fontFeatures: const [FontFeature.tabularFigures()],
        color: palette.ink3,
      ),
    );
    return Padding(
      padding: EdgeInsets.only(top: first ? 0 : 4),
      child: SizedBox(
        height: TextSize.box(context, sheet ? 28 : 26),
        child: Row(
          spacing: _LineRow.gap,
          children: [
            SizedBox(
              width: sheet ? _LineRow.sheetMark : _LineRow.mark,
              child: Center(child: GroupMark(group: group.group)),
            ),
            Expanded(child: title),
            if (sheet)
              total
            else ...[
              const SizedBox(width: _LineRow.bar),
              SizedBox(width: _LineRow.figure, child: total),
              const SizedBox(width: _LineRow.fact),
              const SizedBox(width: _LineRow.chevron),
            ],
          ],
        ),
      ),
    );
  }
}

/// One row of a list (design page 24's `.wr`, and the phone's `.pr`): its
/// mark, its name, its bar, its figure and its fact, and a chevron where it
/// opens, turned while open; "N more" open, its rows standing in its place,
/// keeps its mark and name alone. On the phone, its fact goes under its
/// name and its bar is left out.
class _LineRow extends HookWidget {
  const _LineRow({
    super.key,
    required this.line,
    required this.largest,
    this.open = false,
    this.onTap,
    this.depth = 0,
    this.subdued = false,
  });

  final _Line line;
  final double largest;
  final bool open;
  final VoidCallback? onTap;

  /// How many steps it's set in under the list's own rows: a worktree or
  /// a part one, a worktree's part two (design page 24's round 2, `.sub`
  /// and `.sub2`).
  final int depth;

  /// Whether its bar draws fainter.
  final bool subdued;

  /// The page's columns: the mark's, the bar's, the figure's, the fact's
  /// and the chevron's, and the room between them.
  static const mark = 18.0;
  static const bar = 84.0;
  static const figure = 62.0;
  static const fact = 112.0;
  static const chevron = 12.0;
  static const gap = 10.0;

  /// How far past its ends its ground reaches (page 24's `.wr`), which a
  /// working face's ring at its start keeps within ([Avatar.reach]).
  static const past = 6.0;

  /// On the phone, its mark's column.
  static const sheetMark = 22.0;

  @override
  Widget build(BuildContext context) {
    final palette = Palette.of(context);
    final sheet = Popover.inSheet(context);
    final hovered = useState(false);
    final sub = depth > 0;
    final ink = switch (depth) {
      0 => palette.ink,
      1 => palette.ink2,
      _ => palette.ink3,
    };
    final setIn = switch (depth) {
      0 => 0.0,
      1 => 12.0,
      _ => 26.0,
    };
    // Its rows stand in its place, each with its own figure.
    final gone = open && line.gathers;
    final markWidget = _markOf(context, line.mark, sheet: sheet);
    final name = WholeLine(
      child: Text.rich(
        TextSpan(
          text: line.name,
          children: [
            if (line.branch case final branch?)
              TextSpan(
                text: '  $branch',
                style: TextStyle(
                  fontSize: sheet ? 12.5 : FontSizes.xs,
                  color: palette.ink3,
                ),
              ),
          ],
        ),
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
        style: TextStyle(color: ink),
      ),
    );
    final figureText = Text(
      gone ? '' : line.figure,
      textAlign: TextAlign.right,
      maxLines: 1,
      style: TextStyle(
        fontFamily: Fonts.mono,
        fontSize: sheet ? 12.5 : (sub ? 11 : 11.5),
        fontWeight: FontWeight.w500,
        fontFeatures: const [FontFeature.tabularFigures()],
        color: ink,
      ),
    );
    final fact = gone ? '' : line.fact;
    final turn = SizedBox(
      width: chevron,
      child: onTap == null
          ? null
          : AnimatedRotation(
              turns: open ? .25 : 0,
              duration: Motion.of(context).short,
              curve: Motion.curve,
              child: Glyph(Glyphs.chevronRight, size: 12, color: palette.ink4),
            ),
    );
    final Widget row;
    if (sheet) {
      row = ConstrainedBox(
        constraints: const BoxConstraints(minHeight: 40),
        child: Row(
          spacing: gap,
          children: [
            SizedBox(
              width: sheetMark,
              child: Center(child: markWidget),
            ),
            Expanded(
              child: Padding(
                padding: EdgeInsets.only(left: setIn),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    DefaultTextStyle.merge(
                      style: const TextStyle(height: 1.3),
                      child: name,
                    ),
                    if (fact.isNotEmpty)
                      Text(
                        fact,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          fontSize: 12.5,
                          height: 1.3,
                          color: palette.ink3,
                        ),
                      ),
                  ],
                ),
              ),
            ),
            figureText,
            turn,
          ],
        ),
      );
    } else {
      final share = largest > 0 ? (line.value ?? 0) / largest : 0.0;
      row = SizedBox(
        height: sub ? 24 : 26,
        child: Row(
          spacing: gap,
          children: [
            SizedBox(
              width: mark,
              child: Center(child: markWidget),
            ),
            Expanded(
              child: Padding(
                padding: EdgeInsets.only(left: setIn),
                child: name,
              ),
            ),
            SizedBox(
              width: bar,
              child: gone
                  ? null
                  : Opacity(
                      opacity: sub && subdued ? .7 : 1,
                      child: StackedBar(
                        parts: [if (share > 0) BarPart(line.group, share)],
                        height: 4,
                      ),
                    ),
            ),
            SizedBox(width: figure, child: figureText),
            SizedBox(
              width: _LineRow.fact,
              child: Text(
                fact,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(color: palette.ink3),
              ),
            ),
            turn,
          ],
        ),
      );
    }
    final lit = open || hovered.value;
    final control = MouseRegion(
      cursor: onTap == null ? MouseCursor.defer : SystemMouseCursors.click,
      onEnter: (_) => hovered.value = true,
      onExit: (_) => hovered.value = false,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: onTap,
        excludeFromSemantics: true,
        child: Stack(
          clipBehavior: Clip.none,
          children: [
            // The page's row reaches past the list on each side.
            if (!sheet)
              Positioned(
                left: -past,
                right: -past,
                top: 0,
                bottom: 0,
                // Its ground fades in as a hover's does (app.css).
                child: StateFade(
                  on: lit,
                  builder: (context, t, _) => DecoratedBox(
                    decoration: ControlDecoration(
                      color: palette.hoverRaised.withValues(
                        alpha: palette.hoverRaised.a * t,
                      ),
                    ),
                  ),
                ),
              ),
            row,
          ],
        ),
      ),
    );
    return onTap == null
        ? control
        : TouchTarget.heard(
            child: Semantics(button: true, onTap: onTap, child: control),
          );
  }

  static Widget? _markOf(
    BuildContext context,
    _Mark mark, {
    required bool sheet,
  }) {
    final palette = Palette.of(context);
    return switch (mark) {
      _Face(:final chat) => ChatAvatar(
        chat: chat,
        size: sheet ? 22 : 18,
        dot: false,
      ),
      _Dot(:final group) => GroupMark(group: group, size: sheet ? 9 : 8),
      _ProjectDot(:final colour) => _ProjectSquare(
        colour: colour,
        size: sheet ? 11 : 10,
      ),
      _More() => Container(
        width: sheet ? 22 : 18,
        height: sheet ? 22 : 18,
        alignment: Alignment.center,
        decoration: BoxDecoration(
          shape: BoxShape.circle,
          border: Border.all(color: palette.line2),
        ),
        child: Glyph(Glyphs.plus, size: 10, color: palette.ink3),
      ),
      _NoMark() => null,
    };
  }
}

/// A project's colour, as a small rounded square (design page 24's
/// `.pjm`).
class _ProjectSquare extends StatelessWidget {
  const _ProjectSquare({required this.colour, required this.size});

  final Color colour;
  final double size;

  @override
  Widget build(BuildContext context) => Container(
    width: size,
    height: size,
    decoration: BoxDecoration(
      color: colour,
      borderRadius: BorderRadius.circular(Radii.projectMark),
    ),
  );
}
