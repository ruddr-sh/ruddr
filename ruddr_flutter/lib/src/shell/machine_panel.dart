import 'package:flutter/material.dart';
import 'package:flutter_hooks/flutter_hooks.dart';
import 'package:hooks_riverpod/hooks_riverpod.dart';

import '../backend/backend.dart';
import '../model/chat.dart';
import '../model/machine.dart';
import '../model/project.dart';
import '../theme/motion.dart';
import '../theme/palette.dart';
import '../theme/tokens.dart';
import '../widgets/beam.dart' show AvatarPalettes;
import '../widgets/buttons.dart';
import '../widgets/chips.dart' show Tabs;
import '../widgets/fold.dart';
import '../widgets/glide_column.dart';
import '../widgets/glide_size.dart';
import '../widgets/glyph.dart';
import '../widgets/popover.dart';
import '../widgets/selection_lines.dart';
import '../widgets/state_fade.dart';
import '../widgets/wheel_glide.dart';
import '../widgets/whole_pixels.dart';
import '../widgets/tip.dart';
import '../widgets/view_swap.dart';
import 'chat_area.dart' show viewRise;
import 'chat_avatar.dart';
import 'machine_state.dart';
import 'project_view.dart' show homeShortened;
import 'read_selection.dart';
import 'stacked_bar.dart';
import 'time.dart';
import 'on_its_way.dart';

/// The Machine panel (design page 24, `#d-cpu` to `#d-macdisk`, and the
/// phone's `#p-pmem` and `#p-pdisk`; machine.md, *Machine*): the machine's
/// name and system, then three tiles, CPU, Memory and Disk, each with its
/// share, coloured at its levels, one fact and its bar, and under them where
/// the picked one goes. Until A125 lifts it into Providers, today's
/// Remaining stands at its foot (the coordinator's answer on A126, 1).
///
/// It floats over the end of the status bar whose figure opened it, 8 px in
/// from the window's edge there, [width] wide. In the phone's sheet it is
/// a sheet at the phone's size, its rows' facts under their names, then its
/// [foot], Pause all.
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
  static const width = 520.0;

  /// How far it stands in from the window's edge.
  static const inset = 8.0;

  /// How thick its line is.
  static const _line = 1.0;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final palette = Palette.of(context);
    final machine = ref.watch(machineProvider).value ?? const Machine();
    final disk = ref.watch(diskProvider).value;
    final tile = ref.watch(machineTileProvider);
    final now = useTime(
      ref.watch(clockProvider),
      (now) => _nextChange(machine, disk, now),
    );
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
        now: now,
      ),
    );
    final remaining = _Section(
      name: 'Remaining',
      rows: [
        for (final vendor in vendors) ..._windowRows(machine, vendor, now),
      ],
    );
    final system = machineSystem(machine);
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
                  spacing: 10,
                  children: [
                    SheetTitle(
                      title: Text.rich(
                        TextSpan(
                          text: machineName(machine),
                          children: [
                            if (system case final system?)
                              TextSpan(
                                text: '  $system',
                                style: TextStyle(
                                  fontSize: 13,
                                  fontWeight: FontWeight.w400,
                                  color: palette.ink3,
                                ),
                              ),
                          ],
                        ),
                      ),
                    ),
                    tiles,
                    detail,
                    remaining,
                    ?foot,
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
        // Its head, the tiles, the detail's head and bar, and Remaining
        // stand still; only the picked tile's rows scroll between them,
        // once they're taller than the room left (the owner, machine-r2
        // n25; L211).
        child: SelectionLines(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              _Head(
                name: machineName(machine),
                system: system,
                onClose: onClose,
              ),
              Flexible(
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(14, 12, 14, 14),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    spacing: 14,
                    children: [
                      tiles,
                      Flexible(child: detail),
                      remaining,
                    ],
                  ),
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

  /// When what the panel says next changes after [now] on its own: a
  /// window's reset counting down, or the disk's "measured N min ago".
  static DateTime? _nextChange(
    Machine machine,
    DiskReading? disk,
    DateTime now,
  ) {
    final reset = nextResetChange(machine, now);
    if (disk == null) return reset;
    final minute = archivedLabelChanges(now);
    return reset == null || minute.isBefore(reset) ? minute : reset;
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
          key: ValueKey((vendor, part)),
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

/// The panel's head (design page 24's `.mp-h`): the machine's name and its
/// system, and ✕, over its line.
class _Head extends StatelessWidget {
  const _Head({required this.name, this.system, required this.onClose});

  final String name;
  final String? system;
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
        spacing: 8,
        children: [
          Text(
            name,
            style: const TextStyle(
              fontSize: FontSizes.m,
              fontWeight: FontWeight.w600,
            ),
          ),
          // The system's name takes the room up to ✕, so ✕ stands at the
          // end: a loose Flexible beside a Spacer kept half of it (L208).
          if (system case final system?)
            Expanded(
              child: Text(
                system,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(color: palette.ink3),
              ),
            )
          else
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
        final fact = tileFact(machine, tile);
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
                  Flexible(
                    child: Text(
                      _nameOf(tile),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontSize: sheet ? 13 : FontSizes.s,
                        fontWeight: FontWeight.w500,
                        color: palette.ink2,
                      ),
                    ),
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
                      color: _levelColour(palette, figure.level) ?? palette.ink,
                    ),
                  ),
                  // The phone's tiles, a third of its width, keep their
                  // share alone (design page 24's `#p-pmem`).
                  if (fact != null && !sheet)
                    Flexible(
                      child: Text(
                        fact,
                        maxLines: 1,
                        softWrap: false,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          fontSize: FontSizes.xs,
                          color: palette.ink3,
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

/// A level's colour, or none for a figure drawn plain.
Color? _levelColour(Palette palette, Level? level) => switch (level) {
  Level.ok => palette.levelOk,
  Level.warn => palette.levelWarn,
  Level.bad => palette.levelBad,
  null => null,
};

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
/// "N more"'s rest or a project's worktrees; [project] is the project it
/// opens in place.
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
    required this.now,
  });

  final MachineTile tile;
  final Machine machine;
  final DiskReading? disk;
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
        // One the server refuses leaves the reading as it was.
        ? () => ref.read(backendProvider).measureDisk().ignore()
        : null;
    final when = switch (tile) {
      MachineTile.cpu || MachineTile.memory => 'live',
      MachineTile.disk => switch (disk) {
        final disk? => 'measured ${spanLabel(now.difference(disk.at))} ago',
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
          onMeasure: measure,
          onBack: () => opened.value = null,
        ),
      );
    }
    final groups = switch (tile) {
      MachineTile.cpu || MachineTile.memory => _holderGroups(
        tile,
        chats,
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
          final holds? => '${gigabytes(holds)} GB',
          null => '–',
        }}',
      (MachineTile.disk, final vm?) =>
        "$vm's disk holds ${switch (machine.wslDiskHolds) {
          final holds? => '${gigabytes(holds)} GB',
          null => '–',
        }}",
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
            onMeasure: measure,
          ),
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
                      ref.watch(diskProvider),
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
  List<_Group> _holderGroups(
    MachineTile tile,
    List<Chat> chats, {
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
        group: group,
      );
    }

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
            name: chat.shownName,
            fact: processes([agent]),
            group: MachineGroup.work,
          ),
          null => lineOf(
            [agent],
            id: agent.chat,
            mark: const _Dot(MachineGroup.work),
            name: 'An agent',
            fact: processes([agent]),
            group: MachineGroup.work,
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
        ),
    ];
    final other = [
      if (vm != null) ...[
        line(
          disk.hostOther,
          mark: const _Dot(MachineGroup.other),
          name: sideOf(machine, inVm: false),
          fact: 'C:',
          group: MachineGroup.other,
        ),
        line(
          disk.vmOther,
          mark: const _Dot(MachineGroup.other),
          name: 'Other in $vm',
          fact: vm,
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
          vm != null ? sumOf([disk.hostOther, disk.vmOther]) : disk.other,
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
/// reviews, its agents' scratchpads, and their sessions.
class _ProjectDetail extends StatelessWidget {
  const _ProjectDetail({
    super.key,
    required this.held,
    required this.project,
    required this.when,
    required this.onMeasure,
    required this.onBack,
  });

  final ProjectDisk held;
  final Project? project;
  final String? when;
  final VoidCallback? onMeasure;
  final VoidCallback onBack;

  @override
  Widget build(BuildContext context) {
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
      }),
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
      line(held.sessions, 'Sessions', 'Claude and Codex'),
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
/// L211). In the phone's sheet, which scrolls whole and hands a pull down
/// past its top to the sheet, they stand in it as they are.
class _Rows extends StatelessWidget {
  const _Rows({required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) => Popover.inSheet(context)
      ? child
      : Flexible(child: GlideScrollView(scrollbar: false, child: child));
}

/// A detail's title row (design page 24's `.dh`): its title, when it was
/// read, and on Disk ↻, which measures now; a project's has ‹ before its
/// colour, its name and all it holds.
class _DetailHead extends StatelessWidget {
  const _DetailHead({
    required this.title,
    required this.when,
    required this.onMeasure,
    this.back,
    this.project,
  });

  final String title;
  final String? when;
  final VoidCallback? onMeasure;
  final VoidCallback? back;
  final ({Color colour, String total})? project;

  @override
  Widget build(BuildContext context) {
    final palette = Palette.of(context);
    final sheet = Popover.inSheet(context);
    return SizedBox(
      height: 24,
      child: Row(
        spacing: 8,
        children: [
          if (back case final back?)
            Transform.translate(
              offset: const Offset(-6, 0),
              child: Tip(
                tip: 'Back',
                child: IconButtonGhost(
                  glyph: Glyphs.back,
                  label: 'Back',
                  color: palette.ink2,
                  onPressed: back,
                ),
              ),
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
          if (when case final read?)
            Text(
              read,
              style: TextStyle(
                fontSize: sheet ? 12.5 : FontSizes.xs,
                color: palette.ink3,
              ),
            ),
          if (onMeasure case final measure?)
            Tip(
              tip: 'Measure now',
              child: IconButtonGhost(
                glyph: Glyphs.reload,
                label: 'Measure now',
                onPressed: measure,
              ),
            ),
        ],
      ),
    );
  }
}

/// Where the picked tile goes (design page 24's `.wl`): each group's
/// colour, title and total, then its rows; a row that opens shows its rows
/// under it, folding open downward from it (motion.md, *Lists*). Each
/// row's bar fills against the list's largest figure.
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
    final open = useState<Set<Object>>(const {});
    final largest =
        [
          for (final group in groups)
            for (final line in group.lines) ...[
              line.value,
              for (final under in line.under) under.value,
            ],
        ].whereType<double>().fold(
          0.0,
          (most, value) => value > most ? value : most,
        );
    VoidCallback? tapOf(_Line line) => switch (line) {
      _Line(:final project?) when onOpen != null => () => onOpen!(project),
      _Line(under: [_, ...]) => () {
        final ids = {...open.value};
        if (!ids.remove(line.id)) ids.add(line.id);
        open.value = ids;
      },
      _ => null,
    };
    // Built once it has rows, so that those it opens with show at once;
    // after them, a row that comes opens in place as those below glide
    // down, and one that goes folds away as they glide up (motion.md).
    if (groups.isEmpty) return const SizedBox.shrink();
    return GlideColumn(
      children: [
        for (final (index, group) in groups.indexed) ...[
          if (!headless)
            _GroupHead(
              key: ValueKey(('group', group.group)),
              group: group,
              first: index == 0,
            ),
          for (final line in group.lines) ...[
            _LineRow(
              key: ValueKey(('line', group.group, line.id)),
              line: line,
              largest: largest,
              open: open.value.contains(line.id),
              onTap: tapOf(line),
            ),
            if (line.under.isNotEmpty)
              Fold(
                key: ValueKey(('under', group.group, line.id)),
                child: open.value.contains(line.id)
                    // Its rows come and go in place too.
                    ? GlideColumn(
                        children: [
                          for (final under in line.under)
                            _LineRow(
                              key: ValueKey(under.id),
                              line: under,
                              largest: largest,
                              onTap: tapOf(under),
                              sub: under.mark is _NoMark,
                              subdued: subdued,
                            ),
                        ],
                      )
                    : null,
              ),
          ],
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
        height: sheet ? 28 : 26,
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
/// opens, turned while open. On the phone, its fact goes under its name
/// and its bar is left out.
class _LineRow extends HookWidget {
  const _LineRow({
    super.key,
    required this.line,
    required this.largest,
    this.open = false,
    this.onTap,
    this.sub = false,
    this.subdued = false,
  });

  final _Line line;
  final double largest;
  final bool open;
  final VoidCallback? onTap;

  /// Whether it's a row under another, as a worktree, set in under it.
  final bool sub;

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

  /// On the phone, its mark's column.
  static const sheetMark = 22.0;

  @override
  Widget build(BuildContext context) {
    final palette = Palette.of(context);
    final sheet = Popover.inSheet(context);
    final hovered = useState(false);
    final markWidget = _markOf(context, line.mark, sheet: sheet);
    final name = Text.rich(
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
      style: TextStyle(color: sub ? palette.ink2 : palette.ink),
    );
    final figureText = Text(
      line.figure,
      textAlign: TextAlign.right,
      maxLines: 1,
      style: TextStyle(
        fontFamily: Fonts.mono,
        fontSize: sheet ? 12.5 : (sub ? 11 : 11.5),
        fontWeight: FontWeight.w500,
        fontFeatures: const [FontFeature.tabularFigures()],
        color: sub ? palette.ink2 : palette.ink,
      ),
    );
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
                padding: EdgeInsets.only(left: sub ? 12 : 0),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    DefaultTextStyle.merge(
                      style: const TextStyle(height: 1.3),
                      child: name,
                    ),
                    if (line.fact.isNotEmpty)
                      Text(
                        line.fact,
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
                padding: EdgeInsets.only(left: sub ? 12 : 0),
                child: name,
              ),
            ),
            SizedBox(
              width: bar,
              child: Opacity(
                opacity: sub && subdued ? .7 : 1,
                child: StackedBar(
                  parts: [if (share > 0) BarPart(line.group, share)],
                  height: 4,
                ),
              ),
            ),
            SizedBox(width: figure, child: figureText),
            SizedBox(
              width: fact,
              child: Text(
                line.fact,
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
    return MouseRegion(
      cursor: onTap == null ? MouseCursor.defer : SystemMouseCursors.click,
      onEnter: (_) => hovered.value = true,
      onExit: (_) => hovered.value = false,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: onTap,
        child: Stack(
          clipBehavior: Clip.none,
          children: [
            // The page's row reaches 6 px past the list on each side.
            if (!sheet)
              Positioned(
                left: -6,
                right: -6,
                top: 0,
                bottom: 0,
                // Its ground fades in as a hover's does (app.css).
                child: StateFade(
                  on: lit,
                  builder: (context, t, _) => DecoratedBox(
                    decoration: BoxDecoration(
                      color: palette.hoverRaised.withValues(
                        alpha: palette.hoverRaised.a * t,
                      ),
                      borderRadius: BorderRadius.circular(Radii.control),
                    ),
                  ),
                ),
              ),
            row,
          ],
        ),
      ),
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
      borderRadius: BorderRadius.circular(3),
    ),
  );
}

/// A part of the panel (app.css's `.dr-s`): its name, then its rows, each
/// keyed, which come and go in place (motion.md); in the phone's sheet with
/// a sheet's room round its name (design page 21's `.sh-lbl`).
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
      GlideColumn(children: rows),
    ],
  );
}

/// One of Remaining's windows (app.css's `.lim`): what it is and of what,
/// its bar, its percent and its words, its bar and percent coloured by its
/// level. In the phone's sheet it is at the phone's size, its words under
/// its bar and percent (design page 21's `.plim`).
class _Row extends StatelessWidget {
  const _Row({
    super.key,
    this.name = '',
    this.part = '',
    required this.figure,
    this.words,
  });

  /// Its vendor, on the vendor's first row.
  final String name;

  /// Which window, as week, a model or 5 h.
  final String part;

  final Figure figure;

  /// When it resets.
  final String? words;

  /// How tall a row is.
  static const _height = 23.0;

  /// The room between its columns.
  static const _gap = 10.0;

  /// How wide its first two columns are.
  static const _name = 52.0;
  static const _part = 56.0;

  /// In the phone's sheet: a row's line, the room over and under it, its
  /// part's and its percent's width, and its words' sizes.
  static const _sheetHeight = 22.0;
  static const _sheetRoom = 4.0;
  static const _sheetPart = _part;
  static const _sheetFigure = 40.0;
  static const sheetWords = 14.0;
  static const _sheetSmall = 12.5;

  @override
  Widget build(BuildContext context) {
    final palette = Palette.of(context);
    final level = _levelColour(palette, figure.level);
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

/// A window's bar in Remaining (app.css's `.bar`): its [share] filled in
/// [fill], its level's colour, or plain, and empty while there is none.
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
