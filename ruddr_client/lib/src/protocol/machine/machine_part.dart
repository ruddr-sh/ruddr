/* AUTOMATICALLY GENERATED CODE DO NOT MODIFY */
/*   To generate run: "serverpod generate"    */

// ignore_for_file: implementation_imports
// ignore_for_file: library_private_types_in_public_api
// ignore_for_file: non_constant_identifier_names
// ignore_for_file: public_member_api_docs
// ignore_for_file: type_literal_in_constant_pattern
// ignore_for_file: use_super_parameters
// ignore_for_file: invalid_use_of_internal_member

// ignore_for_file: no_leading_underscores_for_library_prefixes
import 'package:ruddr_client/src/protocol/protocol.dart' as _iiuo4gst;
import 'package:serverpod_client/serverpod_client.dart' as _isc;
import '../machine/machine_part_kind.dart' as _iz1qzkx0;

/// One part of a holder of the machine's memory and CPU, by kind (S163;
/// machine.md, A row opens in place to its parts): its figures, as its
/// holder's are, and what its fact names. Only a part with a process in
/// it is sent.
abstract class MachinePart
    implements _isc.SerializableModel, _isc.ProtocolSerialization {
  MachinePart._({
    required this.kind,
    this.memory,
    this.cpu,
    required this.processes,
    required this.commands,
    required this.units,
    required this.reviews,
    required this.folders,
  });

  factory MachinePart({
    required _iz1qzkx0.MachinePartKind kind,
    int? memory,
    double? cpu,
    required int processes,
    required List<String> commands,
    required List<String> units,
    required List<String> reviews,
    required List<String> folders,
  }) = _MachinePartImpl;

  factory MachinePart.fromJson(Map<String, dynamic> jsonSerialization) {
    return MachinePart(
      kind: _iz1qzkx0.MachinePartKind.fromJson(
        (jsonSerialization['kind'] as String),
      ),
      memory: jsonSerialization['memory'] as int?,
      cpu: (jsonSerialization['cpu'] as num?)?.toDouble(),
      processes: jsonSerialization['processes'] as int,
      commands: _iiuo4gst.Protocol().deserialize<List<String>>(
        jsonSerialization['commands'],
      ),
      units: _iiuo4gst.Protocol().deserialize<List<String>>(
        jsonSerialization['units'],
      ),
      reviews: _iiuo4gst.Protocol().deserialize<List<String>>(
        jsonSerialization['reviews'],
      ),
      folders: _iiuo4gst.Protocol().deserialize<List<String>>(
        jsonSerialization['folders'],
      ),
    );
  }

  _iz1qzkx0.MachinePartKind kind;

  /// What its processes hold in RAM, in bytes, shared pages left out, as
  /// its holder's.
  int? memory;

  /// Its busy time over the last reading, in percent of the whole
  /// machine, as its holder's.
  double? cpu;

  /// How many processes it has.
  int processes;

  /// What it runs, the most held first: each runner's command, as
  /// `flutter test` or `cargo test`, for tests, builds, language servers
  /// and land checks; each program's name, as `git` or `node`, for tools,
  /// the rest, the server and hc; none for an agent's own process.
  List<String> commands;

  /// The units it runs for, as `A131`: an agent's tests and builds while
  /// it has one in hand, and each land check's.
  List<String> units;

  /// The reviews its language servers serve, by their page's topic.
  List<String> reviews;

  /// The worktrees its language servers serve for Files, by their folder.
  List<String> folders;

  /// Returns a shallow copy of this [MachinePart]
  /// with some or all fields replaced by the given arguments.
  @_isc.useResult
  MachinePart copyWith({
    _iz1qzkx0.MachinePartKind? kind,
    int? memory,
    double? cpu,
    int? processes,
    List<String>? commands,
    List<String>? units,
    List<String>? reviews,
    List<String>? folders,
  });
  @override
  Map<String, dynamic> toJson() {
    return {
      '__className__': 'MachinePart',
      'kind': kind.toJson(),
      if (memory != null) 'memory': memory,
      if (cpu != null) 'cpu': cpu,
      'processes': processes,
      'commands': commands.toJson(),
      'units': units.toJson(),
      'reviews': reviews.toJson(),
      'folders': folders.toJson(),
    };
  }

  @override
  Map<String, dynamic> toJsonForProtocol() {
    return {
      '__className__': 'MachinePart',
      'kind': kind.toJson(),
      if (memory != null) 'memory': memory,
      if (cpu != null) 'cpu': cpu,
      'processes': processes,
      'commands': commands.toJson(),
      'units': units.toJson(),
      'reviews': reviews.toJson(),
      'folders': folders.toJson(),
    };
  }

  @override
  String toString() {
    return _isc.SerializationManager.encode(this);
  }
}

class _Undefined {}

class _MachinePartImpl extends MachinePart {
  _MachinePartImpl({
    required _iz1qzkx0.MachinePartKind kind,
    int? memory,
    double? cpu,
    required int processes,
    required List<String> commands,
    required List<String> units,
    required List<String> reviews,
    required List<String> folders,
  }) : super._(
         kind: kind,
         memory: memory,
         cpu: cpu,
         processes: processes,
         commands: commands,
         units: units,
         reviews: reviews,
         folders: folders,
       );

  /// Returns a shallow copy of this [MachinePart]
  /// with some or all fields replaced by the given arguments.
  @_isc.useResult
  @override
  MachinePart copyWith({
    _iz1qzkx0.MachinePartKind? kind,
    Object? memory = _Undefined,
    Object? cpu = _Undefined,
    int? processes,
    List<String>? commands,
    List<String>? units,
    List<String>? reviews,
    List<String>? folders,
  }) {
    return MachinePart(
      kind: kind ?? this.kind,
      memory: memory is int? ? memory : this.memory,
      cpu: cpu is double? ? cpu : this.cpu,
      processes: processes ?? this.processes,
      commands: commands ?? this.commands.map((e0) => e0).toList(),
      units: units ?? this.units.map((e0) => e0).toList(),
      reviews: reviews ?? this.reviews.map((e0) => e0).toList(),
      folders: folders ?? this.folders.map((e0) => e0).toList(),
    );
  }
}
