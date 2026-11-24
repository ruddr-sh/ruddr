import 'dart:math';

import '../generated/protocol.dart';
import 'ecosystems.dart';
import 'system_reader.dart';

/// One of Windows' processes, as the machine's loop read it (S143).
final class WindowsProcess {
  const WindowsProcess({
    required this.pid,
    required this.memory,
    required this.ticks,
  });

  final int pid;

  /// Its private working set, in bytes: what it alone holds in RAM.
  final int memory;

  /// Its busy time since it started, in 100 ns.
  final int ticks;
}

/// The app's processes and its pages' web views on Windows, as one of the
/// loop's lines read them (S143).
final class WindowsHolders {
  const WindowsHolders({
    required this.at,
    required this.app,
    required this.views,
  });

  /// When, in milliseconds of Windows' own steady clock.
  final int at;

  /// `ruddr.exe`'s processes.
  final List<WindowsProcess> app;

  /// The WebView2 processes the app's pages run in.
  final List<WindowsProcess> views;
}

/// One of a land's runs, as Machine names it (S163): the units it lands,
/// and its command as the land runs it, its checks' or its after-land
/// script's, which names what it runs where the runners' table names none
/// of its processes.
typedef MachineLand = ({List<String> units, String command});

/// What the server knows of what its processes and its agents run for
/// (S163), as each reading takes it.
final class MachineKnown {
  const MachineKnown({
    this.unitOf = _none,
    this.lands = const {},
    this.languageServers = const {},
    this.reviews = const {},
  });

  /// The unit the member in a chat has in hand, by name; null for none.
  final String? Function(int chatId) unitOf;

  /// Each open land's runs, by the lock its runner holds while its check
  /// or its after-land script runs, which the runner's command names
  /// (S164): the runner's detached, so what it runs is found by it.
  final Map<String, MachineLand> lands;

  /// The language servers running, by their pid: the folder each serves.
  final Map<int, String> languageServers;

  /// The reviews' language servers among them, by their pid: the topics of
  /// the pages of the reviews each serves.
  final Map<int, List<String>> reviews;

  static String? _none(int chatId) => null;
}

/// Who holds the machine's memory and CPU (S143; machine.md, Where it's
/// busy and where it's held), worked out from each reading of the system
/// and, where WSL runs inside Windows, of Windows' loop.
///
/// - **Work:** each agent, by its chat: its terminal's process and every
///   process under it, so its tests and tools count with it, and whatever
///   they leave to it.
/// - **Ruddr:** the app and its pages' web views (Windows' on WSL, the app
///   by its name on a machine of its own), and the server with hc's core
///   and holders, though not what hc runs for anyone else.
/// - **Other:** what's left of the memory in use and of the busy time:
///   Windows' apps and the rest of WSL apart, where WSL runs inside Windows.
/// - **Held:** WSL's cache, what its VM holds beyond its own use.
///
/// A holder's CPU over a turn is what each of its processes was busy since
/// the last turn, a process by its pid and its start, so one that ends or
/// leaves takes nothing from the others: its own busy time, and that of the
/// children it waited for, so what a test runs and ends between two
/// readings still counts with its agent. A process new since the last turn
/// counts whole, and one that ended counts no more where the parent that
/// waited for it, still running in the same holder, counts it already. hc's
/// core and holders count their own alone, since what they wait for are
/// the terminals' programs. Windows' processes count from their second
/// line, as the loop reads only the app's and its pages'.
///
/// An agent and the server hold parts, by kind (S163; machine.md, An
/// agent's parts, Server and hc's parts), each with its share of their
/// memory, CPU and processes:
///
/// - **An agent's:** its terminal's process, its own; then each process
///   under it by what the nearest of itself and its parents runs, as the
///   runners' table finds it ([Ecosystems.runners]): tests, builds or a
///   language server, with all they run, else a tool of its own, else the
///   rest. Each of its parts names the unit it has in hand.
/// - **The server's:** its own process, hc's core and holders, each of a
///   land's runs with all under it, by the units it lands and the runners'
///   command, else the land's own, though its
///   runner, detached, runs under no process of the server's, the language
///   servers, each by the reviews it serves, else, as Files', by the folder
///   it serves, and the rest.
///
/// A part's CPU is its processes' as its holder's is, what an ended one's
/// parent owes counted back from the parent's part.
final class MachineHolders {
  /// Each process at the last turn, by its pid and start: its holder, its
  /// busy time as counted, and its parent; the pids' ids; the system's own
  /// busy and whole time then; and the CPU each holder had over that turn.
  Map<String, _Seen>? _seen;
  Map<int, String> _idOf = {};
  int? _busyBefore;
  int? _totalBefore;
  Map<String, double> _linuxShares = {};
  Map<String, double> _partShares = {};
  double? _busyShare;
  double? _systemCpu;

  /// Each of Windows' processes' busy time at its loop's last line, by
  /// pid and holder, when that line was read, and the CPU each holder had
  /// since the line before.
  Map<String, Map<int, int>> _windowsBefore = {};
  int? _windowsAt;
  Map<String, double> _windowsShares = {};

  /// The holders now, from [system]'s reading, and the system's own CPU
  /// share of its own CPUs, as a machine of its own shows it.
  ///
  /// [agents] are the agents' processes, by chat; [server] the server's
  /// own; [hc] hc's core and holders. [inVm]: the system is WSL's, inside
  /// Windows, whose app and pages are [windows] (null where its loop gives
  /// none); else the app is the process named [appName]. A [turn] counts
  /// the CPU since the last turn; any other reading keeps that turn's.
  /// On WSL, [machineCpus] is Windows' CPUs, [machineCpu] its CPU in use,
  /// [used] its RAM really used and [held] WSL's cache, each null where
  /// unread; a machine of its own has its own from [system]. What the
  /// server's processes and its agents run for is [known] (S163).
  ({List<MachineHolder>? holders, double? systemCpu}) next({
    required SystemReading? system,
    required bool turn,
    required Map<int, int> agents,
    required int server,
    required Set<int> hc,
    required bool inVm,
    MachineKnown known = const MachineKnown(),
    WindowsHolders? windows,
    String appName = 'ruddr',
    int? machineCpus,
    double? machineCpu,
    int? used,
    int? held,
  }) {
    if (system == null) return (holders: null, systemCpu: null);
    // A system whose processes can't be listed still has its own figures.
    final listed = system.processes != null;
    final processes = system.processes ?? const <int, ProcessSample>{};
    final systemUsed = switch ((system.memoryTotal, system.memoryAvailable)) {
      (final total?, final available?) => total - available,
      _ => null,
    };

    // Each land's runner, by its pid: the process whose command names the
    // lock of one of the lands, with what the land runs.
    final landRunners = <int, MachineLand>{
      if (known.lands.isNotEmpty)
        for (final sample in processes.values)
          for (final word in sample.command)
            if (known.lands.containsKey(word)) sample.pid: known.lands[word]!,
    };

    // Each process's holder: the nearest of itself and its parents that
    // is an agent's, a land's runner, the server's or hc's, else the app's
    // when one of them is the app, else none; with the pid it was found at,
    // the server's for a land's.
    ({String key, int root})? holderOf(int pid) {
      var at = pid;
      var app = false;
      for (var depth = 0; depth < 256; depth++) {
        if (agents[at] case final chat?) return (key: 'agent $chat', root: at);
        if (landRunners.containsKey(at)) return (key: 'server', root: server);
        if (at == server) return (key: 'server', root: at);
        if (hc.contains(at)) {
          return at == pid ? (key: 'server', root: server) : null;
        }
        final sample = processes[at];
        if (sample == null) break;
        if (!inVm && sample.name == appName) app = true;
        at = sample.parent;
        if (at == 0) break;
      }
      return app ? (key: 'app', root: 0) : null;
    }

    final runs = <int, Run?>{};
    Run? runOf(int pid) => runs.putIfAbsent(
      pid,
      () => Ecosystems.runOf(processes[pid]?.command ?? const []),
    );
    String nameOf(int pid) {
      final sample = processes[pid];
      return Ecosystems.programOf(sample?.command ?? const []).program ??
          sample?.name ??
          '$pid';
    }

    final memory = <String, int>{};
    final count = <String, int>{};
    final parts = <String, _PartSum>{};
    final seen = <String, _Seen>{};
    final idOf = <int, String>{};
    for (final sample in processes.values) {
      final holder = holderOf(sample.pid);
      final key = holder?.key;
      final part = holder == null
          ? null
          : _partOf(
              sample.pid,
              holder: key!,
              root: holder.root,
              server: server,
              hc: hc,
              known: known,
              landRunners: landRunners,
              processes: processes,
              runOf: runOf,
              nameOf: nameOf,
            );
      final id = '${sample.pid} ${sample.start}';
      idOf[sample.pid] = id;
      final ofHc = hc.contains(sample.pid);
      seen[id] = (
        holder: key,
        part: part?.kind,
        counted: sample.ticks + (ofHc ? 0 : sample.childTicks),
        children: ofHc ? 0 : sample.childTicks,
        parent: sample.parent,
      );
      if (key == null) continue;
      memory[key] = (memory[key] ?? 0) + sample.memory;
      count[key] = (count[key] ?? 0) + 1;
      if (part != null) {
        parts
            .putIfAbsent(_partKey(key, part.kind), _PartSum.new)
            .add(part, sample.memory);
      }
    }

    final cpus = inVm ? machineCpus : system.cpus;
    if (turn) {
      final (busy, total) = (system.busy, system.total);
      final (busyBefore, totalBefore) = (_busyBefore, _totalBefore);
      final span = busy == null || total == null || totalBefore == null
          ? null
          : total - totalBefore;
      double? share(int delta) =>
          span == null || span <= 0 || cpus == null || system.cpus == null
          ? null
          : _tenth(max(0, delta) * system.cpus! / (span * cpus) * 100);
      // The processes' last turn, null where they weren't listed then.
      final last = _seen;
      final busied = <String, int>{
        for (final key in [...memory.keys, 'app', 'server']) key: 0,
      };
      final partBusied = <String, int>{for (final key in parts.keys) key: 0};
      for (final MapEntry(key: id, value: now) in seen.entries) {
        final holder = now.holder;
        if (holder == null) continue;
        final before = last?[id];
        final grew = before == null
            ? now.counted
            : max(0, now.counted - before.counted);
        busied[holder] = busied[holder]! + grew;
        if (now.part case final part?) {
          final key = _partKey(holder, part);
          partBusied[key] = partBusied[key]! + grew;
        }
      }
      // An ended process its parent waited for is in that parent's
      // children's time now: the nearest of its parents still running, in
      // its holder, owes back what was counted of it, at most what its
      // children's time grew by.
      final owed = <String, int>{};
      for (final MapEntry(key: id, value: ended)
          in (last ?? const <String, _Seen>{}).entries) {
        if (ended.holder == null || seen.containsKey(id)) continue;
        var parent = ended.parent;
        for (var depth = 0; depth < 256; depth++) {
          final parentId = _idOf[parent];
          if (parentId == null) break;
          final running = seen[parentId];
          if (running != null) {
            if (running.holder == ended.holder) {
              owed[parentId] = (owed[parentId] ?? 0) + ended.counted;
            }
            break;
          }
          final gone = last?[parentId];
          if (gone == null) break;
          parent = gone.parent;
        }
      }
      for (final MapEntry(key: id, value: owing) in owed.entries) {
        final running = seen[id]!;
        final grew = running.children - (last?[id]?.children ?? 0);
        final back = min(owing, max(0, grew));
        busied[running.holder!] = busied[running.holder!]! - back;
        if (running.part case final part?) {
          final key = _partKey(running.holder!, part);
          partBusied[key] = partBusied[key]! - back;
        }
      }
      _linuxShares = last == null
          ? {}
          : {
              for (final MapEntry(:key, :value) in busied.entries)
                key: ?share(value),
            };
      _partShares = last == null
          ? {}
          : {
              for (final MapEntry(:key, :value) in partBusied.entries)
                key: ?share(value),
            };
      _busyShare = busy == null || busyBefore == null
          ? null
          : share(busy - busyBefore);
      _systemCpu = span == null || span <= 0 || busyBefore == null
          ? null
          : _tenth(max(0, busy! - busyBefore) / span * 100);
      _seen = listed ? seen : null;
      _idOf = idOf;
      _busyBefore = busy;
      _totalBefore = total;
    }

    final windowsMemory = <String, int>{};
    final windowsCount = <String, int>{};
    if (windows != null) {
      final windowsTicks = <String, Map<int, int>>{};
      for (final (key, list) in [
        ('app', windows.app),
        ('pages', windows.views),
      ]) {
        windowsMemory[key] = list.fold(
          0,
          (sum, process) => sum + process.memory,
        );
        windowsCount[key] = list.length;
        windowsTicks[key] = {
          for (final process in list) process.pid: process.ticks,
        };
      }
      final before = _windowsAt;
      if (before != windows.at) {
        final span = before == null ? null : windows.at - before;
        _windowsShares = {
          for (final MapEntry(:key, value: ticks) in windowsTicks.entries)
            if ((span, machineCpus) case (
              final span?,
              final cpus?,
            ) when span > 0)
              key: _tenth(
                ticks.entries.fold<int>(0, (sum, process) {
                      final then = _windowsBefore[key]?[process.key];
                      return then == null
                          ? sum
                          : sum + max(0, process.value - then);
                    }) /
                    (span * 10000 * cpus) *
                    100,
              ),
        };
        _windowsBefore = windowsTicks;
        _windowsAt = windows.at;
      }
    } else {
      _windowsShares = {};
      _windowsBefore = {};
      _windowsAt = null;
    }

    final chats = {for (final key in memory.keys) ?_chatOf(key)}.toList()
      ..sort();
    List<MachinePart> partsOf(String key, List<MachinePartKind> order) => [
      for (final kind in order)
        if (parts[_partKey(key, kind)] case final sum?)
          MachinePart(
            kind: kind,
            memory: sum.memory,
            cpu: _partShares[_partKey(key, kind)],
            processes: sum.count,
            commands: sum.commands,
            units: [...sum.units],
            reviews: [...sum.reviews],
            folders: [...sum.folders],
          ),
    ];
    MachineHolder ofLinux(MachineHolderKind kind, String key, {int? chatId}) =>
        MachineHolder(
          group: kind == MachineHolderKind.agent
              ? MachineGroup.work
              : MachineGroup.ruddr,
          kind: kind,
          inVm: inVm,
          chatId: chatId,
          memory: memory[key] ?? 0,
          cpu: _linuxShares[key],
          processes: count[key] ?? 0,
          parts: switch (kind) {
            MachineHolderKind.agent => partsOf(key, _agentParts),
            MachineHolderKind.server => partsOf(key, _serverParts),
            _ => null,
          },
        );
    final agentHolders = [
      for (final chat in chats)
        ofLinux(MachineHolderKind.agent, 'agent $chat', chatId: chat),
    ];
    final serverHolder = ofLinux(MachineHolderKind.server, 'server');
    final linuxMemory = [
      for (final holder in [...agentHolders, serverHolder]) holder.memory!,
    ].fold(0, (sum, bytes) => sum + bytes);
    final linuxCpu = _sum([
      for (final holder in [...agentHolders, serverHolder]) holder.cpu,
    ]);

    if (!inVm) {
      final app = ofLinux(MachineHolderKind.app, 'app');
      final rest = _less(systemUsed, [linuxMemory, app.memory]);
      return (
        holders: !listed
            ? null
            : [
                ...agentHolders,
                app,
                serverHolder,
                MachineHolder(
                  group: MachineGroup.other,
                  kind: MachineHolderKind.other,
                  inVm: false,
                  memory: rest,
                  cpu: _lessShare(_systemCpu, [linuxCpu, app.cpu]),
                ),
              ],
        systemCpu: _systemCpu,
      );
    }

    MachineHolder ofWindows(MachineHolderKind kind, String key) =>
        MachineHolder(
          group: MachineGroup.ruddr,
          kind: kind,
          inVm: false,
          memory: windowsMemory[key],
          cpu: _windowsShares[key],
          processes: windowsCount[key],
        );
    final app = ofWindows(MachineHolderKind.app, 'app');
    final pages = ofWindows(MachineHolderKind.pages, 'pages');
    return (
      holders: !listed
          ? null
          : [
              ...agentHolders,
              app,
              pages,
              serverHolder,
              MachineHolder(
                group: MachineGroup.other,
                kind: MachineHolderKind.other,
                inVm: false,
                memory: _less(used, [systemUsed, app.memory, pages.memory]),
                cpu: _lessShare(machineCpu, [app.cpu, pages.cpu, _busyShare]),
              ),
              MachineHolder(
                group: MachineGroup.other,
                kind: MachineHolderKind.other,
                inVm: true,
                memory: _less(systemUsed, [linuxMemory]),
                cpu: _lessShare(_busyShare, [linuxCpu]),
              ),
              MachineHolder(
                group: MachineGroup.held,
                kind: MachineHolderKind.cache,
                inVm: true,
                memory: held,
              ),
            ],
      systemCpu: _systemCpu,
    );
  }

  static int? _chatOf(String key) =>
      key.startsWith('agent ') ? int.parse(key.substring(6)) : null;

  /// An agent's parts, in their order.
  static const _agentParts = [
    MachinePartKind.agent,
    MachinePartKind.tests,
    MachinePartKind.builds,
    MachinePartKind.languageServers,
    MachinePartKind.tools,
    MachinePartKind.other,
  ];

  /// The server's parts, in their order.
  static const _serverParts = [
    MachinePartKind.server,
    MachinePartKind.hc,
    MachinePartKind.landChecks,
    MachinePartKind.languageServers,
    MachinePartKind.other,
  ];

  static String _partKey(String holder, MachinePartKind kind) =>
      '$holder\n${kind.name}';

  /// The part [pid] is of, in [holder], found at [root]: an agent's or the
  /// server's, as [MachineHolders] says; none of any other holder.
  static _Part? _partOf(
    int pid, {
    required String holder,
    required int root,
    required int server,
    required Set<int> hc,
    required MachineKnown known,
    required Map<int, MachineLand> landRunners,
    required Map<int, ProcessSample> processes,
    required Run? Function(int pid) runOf,
    required String Function(int pid) nameOf,
  }) {
    bool runner(Run? run) => switch (run?.kind) {
      MachinePartKind.tests ||
      MachinePartKind.builds ||
      MachinePartKind.languageServers => true,
      _ => false,
    };
    // Each of [pid] and its parents up to [root], [pid] first.
    Iterable<int> upTo(int root) sync* {
      var at = pid;
      for (var depth = 0; depth < 256 && at != root && at != 0; depth++) {
        yield at;
        at = processes[at]?.parent ?? 0;
      }
    }

    if (_chatOf(holder) case final chat?) {
      final unit = known.unitOf(chat);
      if (pid == root) return _Part(MachinePartKind.agent, unit: unit);
      for (final at in upTo(root)) {
        final run = runOf(at);
        if (runner(run)) {
          return _Part(run!.kind, command: run.command, unit: unit);
        }
      }
      final own = runOf(pid);
      return own?.kind == MachinePartKind.tools
          ? _Part(MachinePartKind.tools, command: own!.command, unit: unit)
          : _Part(MachinePartKind.other, command: nameOf(pid), unit: unit);
    }
    if (holder != 'server') return null;
    if (pid == server) {
      return _Part(MachinePartKind.server, command: nameOf(pid));
    }
    if (hc.contains(pid)) {
      return _Part(MachinePartKind.hc, command: nameOf(pid));
    }
    Run? nearest;
    for (final at in upTo(server)) {
      final run = runOf(at);
      if (nearest == null && runner(run)) nearest = run;
      if (landRunners[at] case final land?) {
        return _Part(
          MachinePartKind.landChecks,
          command: nearest?.kind == MachinePartKind.languageServers
              ? null
              : nearest?.command,
          fallback: land.command,
          units: land.units,
        );
      }
      if (known.languageServers[at] case final folder?) {
        final reviews = known.reviews[at] ?? const [];
        return _Part(
          MachinePartKind.languageServers,
          command: runOf(at)?.command ?? nameOf(at),
          reviews: reviews,
          folder: reviews.isEmpty ? folder : null,
        );
      }
    }
    return _Part(MachinePartKind.other, command: nameOf(pid));
  }

  /// [whole] less each of [parts], at least 0; null where any is null.
  static int? _less(int? whole, List<int?> parts) {
    if (whole == null || parts.contains(null)) return null;
    return max(0, parts.fold(whole, (left, part) => left - part!));
  }

  static double? _lessShare(double? whole, List<double?> parts) {
    if (whole == null || parts.contains(null)) return null;
    return _tenth(max(0, parts.fold(whole, (left, part) => left - part!)));
  }

  static double? _sum(List<double?> shares) =>
      shares.contains(null) ? null : shares.fold(0.0, (sum, s) => sum! + s!);

  static double _tenth(double share) => (share * 10).round() / 10;
}

/// A process as a turn saw it: its holder's key, null for none, and its
/// part's kind; its busy time as counted, and of that its waited-for
/// children's; and its parent's pid. hc's count no children's.
typedef _Seen = ({
  String? holder,
  MachinePartKind? part,
  int counted,
  int children,
  int parent,
});

/// The part a process is of (S163): its kind, and what its fact names of
/// it, each null for none: its command, else, a land's, the land's own
/// where the part has no command at all; the unit or units it runs for;
/// and the reviews its language server serves, else the folder.
final class _Part {
  const _Part(
    this.kind, {
    this.command,
    this.fallback,
    this.unit,
    this.units,
    this.reviews,
    this.folder,
  });

  final MachinePartKind kind;
  final String? command;
  final String? fallback;
  final String? unit;
  final List<String>? units;
  final List<String>? reviews;
  final String? folder;
}

/// A part's processes, summed as a reading takes them: what they hold,
/// how many they are, what each command holds of it, and what they run
/// for, as first found.
final class _PartSum {
  var memory = 0;
  var count = 0;
  final _commands = <String, int>{};
  final _fallbacks = <String>{};
  final units = <String>{};
  final reviews = <String>{};
  final folders = <String>{};

  void add(_Part part, int bytes) {
    memory += bytes;
    count++;
    if (part.command case final command?) {
      _commands[command] = (_commands[command] ?? 0) + bytes;
    } else if (part.fallback case final fallback?) {
      _fallbacks.add(fallback);
    }
    if (part.unit case final unit?) units.add(unit);
    units.addAll(part.units ?? const []);
    reviews.addAll(part.reviews ?? const []);
    if (part.folder case final folder?) folders.add(folder);
  }

  /// Its commands, the most held first, the first found first among
  /// those that hold alike; else the lands' own.
  List<String> get commands {
    if (_commands.isEmpty) return [..._fallbacks];
    final order = [..._commands.keys];
    return order..sort((a, b) => _commands[b]!.compareTo(_commands[a]!));
  }
}
