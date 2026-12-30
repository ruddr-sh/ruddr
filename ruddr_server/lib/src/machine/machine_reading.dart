import 'dart:math';

import '../generated/protocol.dart';
import 'machine_holders.dart';
import 'process_reads.dart';
import 'system_reader.dart' show SystemReader;

/// One of the machine's readings of the system it runs on, as the server
/// asks it (S726): its own figures and who holds what ([MachineHolders]),
/// worked out where the processes are read, so the loop takes them finished.
/// What it goes by is what the server knew as it asked.
final class MachineAsk implements ProcessAsk<MachineFigures> {
  const MachineAsk({
    required this.turn,
    required this.startsOver,
    required this.agents,
    required this.units,
    required this.lands,
    required this.languageServers,
    required this.reviews,
    required this.server,
    required this.hc,
    required this.inVm,
    required this.appName,
    required this.windows,
    this.countsWatchers = false,
  });

  /// Whether it counts the CPU since the last ([MachineHolders.next]).
  final bool turn;

  /// Whether no reading before it counts, as after a while with none: the
  /// CPU comes from the next turn on, as after a start.
  final bool startsOver;

  /// The agents' processes, by chat, and the unit each chat's has in hand.
  final Map<int, int> agents;
  final Map<int, String> units;

  /// What the server's processes run for, as [MachineKnown] has it.
  final Map<String, MachineLand> lands;
  final Map<int, String> languageServers;
  final Map<int, List<String>> reviews;

  /// The server's own process, and hc's core and holders.
  final int server;
  final Set<int> hc;

  /// Whether the system is WSL's, inside Windows, whose figures are
  /// [windows], null while its loop gave none; else the app's process is the
  /// one named [appName].
  final bool inVm;
  final String appName;
  final WindowsFigures? windows;

  /// Whether it counts the account's file watchers too
  /// ([MachineFigures.fileWatchers]), which looks at each file that each of its
  /// processes has open.
  final bool countsWatchers;

  @override
  MachineFigures answer(ProcessLook look) {
    if (startsOver) look.startOver();
    final reading = look.reading;
    final uses = switch ((reading?.memoryTotal, reading?.memoryAvailable)) {
      (final total?, final available?) => total - available,
      _ => null,
    };
    final held = switch ((windows, uses)) {
      (final windows?, final uses?) when inVm => max(0, windows.vm - uses),
      _ => null,
    };
    final used = inVm
        ? switch ((windows, held)) {
            (final windows?, final held?) => max(0, windows.inUse - held),
            _ => null,
          }
        : uses;
    final (:holders, :systemCpu) = look.holders.next(
      system: reading,
      turn: turn,
      agents: agents,
      server: server,
      hc: hc,
      inVm: inVm,
      appName: appName,
      known: MachineKnown(
        unitOf: (chatId) => units[chatId],
        lands: lands,
        languageServers: languageServers,
        reviews: reviews,
      ),
      windows: windows?.holders,
      machineCpus: windows?.cpus,
      machineCpu: windows?.cpu,
      used: used,
      held: held,
    );
    return MachineFigures(
      read: reading != null,
      memoryTotal: reading?.memoryTotal,
      uses: uses,
      used: used,
      holders: holders,
      systemCpu: systemCpu,
      fileWatchers: countsWatchers ? look.fileWatchers : null,
    );
  }
}

/// Windows' figures that a reading in WSL goes by, of one of its loop's
/// lines.
final class WindowsFigures {
  const WindowsFigures({
    required this.cpus,
    required this.cpu,
    required this.inUse,
    required this.vm,
    required this.holders,
  });

  /// Its CPUs, and how much of them is in use.
  final int? cpus;
  final double? cpu;

  /// Its RAM in use, and what WSL's VM holds of it, in bytes.
  final int inUse;
  final int vm;

  final WindowsHolders? holders;
}

/// What a [MachineAsk] is answered.
final class MachineFigures {
  const MachineFigures({
    required this.read,
    required this.memoryTotal,
    required this.uses,
    required this.used,
    required this.holders,
    required this.systemCpu,
    this.fileWatchers,
  });

  /// Whether the system could be read at all.
  final bool read;

  /// The system's RAM, and how much of it is in use there.
  final int? memoryTotal;
  final int? uses;

  /// The machine's RAM really used: the system's, or, in WSL, Windows' less
  /// what the VM holds beyond its own use.
  final int? used;

  /// Who holds what, and the system's own CPU share.
  final List<MachineHolder>? holders;
  final double? systemCpu;

  /// The account's file watchers (S972; [SystemReader.fileWatchers]), where the
  /// ask counts them.
  final ({int held, int most})? fileWatchers;
}
