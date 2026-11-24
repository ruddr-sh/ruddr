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
import '../machine/machine_group.dart' as _iy5ukpuk;
import '../machine/machine_holder_kind.dart' as _icsys690;
import '../machine/machine_part.dart' as _i1flv6sw;

/// Something that holds the machine's memory and CPU (S143; machine.md,
/// Where it's busy and where it's held): an agent, with everything it
/// started; Ruddr's app, its pages' web views, or its server with hc; the
/// rest of the system; or WSL's cache. A figure the server couldn't read
/// is null.
abstract class MachineHolder
    implements _isc.SerializableModel, _isc.ProtocolSerialization {
  MachineHolder._({
    required this.group,
    required this.kind,
    required this.inVm,
    this.chatId,
    this.memory,
    this.cpu,
    this.processes,
    this.parts,
  });

  factory MachineHolder({
    required _iy5ukpuk.MachineGroup group,
    required _icsys690.MachineHolderKind kind,
    required bool inVm,
    int? chatId,
    int? memory,
    double? cpu,
    int? processes,
    List<_i1flv6sw.MachinePart>? parts,
  }) = _MachineHolderImpl;

  factory MachineHolder.fromJson(Map<String, dynamic> jsonSerialization) {
    return MachineHolder(
      group: _iy5ukpuk.MachineGroup.fromJson(
        (jsonSerialization['group'] as String),
      ),
      kind: _icsys690.MachineHolderKind.fromJson(
        (jsonSerialization['kind'] as String),
      ),
      inVm: _isc.BoolJsonExtension.fromJson(jsonSerialization['inVm']),
      chatId: jsonSerialization['chatId'] as int?,
      memory: jsonSerialization['memory'] as int?,
      cpu: (jsonSerialization['cpu'] as num?)?.toDouble(),
      processes: jsonSerialization['processes'] as int?,
      parts: jsonSerialization['parts'] == null
          ? null
          : _iiuo4gst.Protocol().deserialize<List<_i1flv6sw.MachinePart>>(
              jsonSerialization['parts'],
            ),
    );
  }

  /// Its colour on the bar: your work, Ruddr, other, or held but unused.
  _iy5ukpuk.MachineGroup group;

  /// What it is.
  _icsys690.MachineHolderKind kind;

  /// Whether it's inside the VM, under the bracket of what WSL holds;
  /// false on a machine with no VM.
  bool inVm;

  /// The agent's chat, for an agent.
  int? chatId;

  /// What its processes hold in RAM, in bytes, shared pages left out:
  /// their resident anonymous memory in WSL or Linux, their private
  /// working set on Windows; for the rest and the cache, what's left.
  int? memory;

  /// Its busy time over the last reading, in percent of the whole
  /// machine, as the machine's CPU is.
  double? cpu;

  /// How many processes it has: an agent's, with all it started, the
  /// app's, its pages' web views, or the server's with hc's; null for
  /// the rest and the cache.
  int? processes;

  /// Its parts, by kind, each with its share of its figures (S163): an
  /// agent's own process, then its tests, builds, language servers, tools
  /// and the rest; the server's own process, hc, its land checks, its
  /// language servers and the rest. Null for the app, its pages, the rest
  /// of the system and the cache, which have none.
  List<_i1flv6sw.MachinePart>? parts;

  /// Returns a shallow copy of this [MachineHolder]
  /// with some or all fields replaced by the given arguments.
  @_isc.useResult
  MachineHolder copyWith({
    _iy5ukpuk.MachineGroup? group,
    _icsys690.MachineHolderKind? kind,
    bool? inVm,
    int? chatId,
    int? memory,
    double? cpu,
    int? processes,
    List<_i1flv6sw.MachinePart>? parts =
        const _isc.$UndefinedList<_i1flv6sw.MachinePart>(),
  });
  @override
  Map<String, dynamic> toJson() {
    return {
      '__className__': 'MachineHolder',
      'group': group.toJson(),
      'kind': kind.toJson(),
      'inVm': inVm,
      if (chatId != null) 'chatId': chatId,
      if (memory != null) 'memory': memory,
      if (cpu != null) 'cpu': cpu,
      if (processes != null) 'processes': processes,
      if (parts != null) 'parts': parts?.toJson(valueToJson: (v) => v.toJson()),
    };
  }

  @override
  Map<String, dynamic> toJsonForProtocol() {
    return {
      '__className__': 'MachineHolder',
      'group': group.toJson(),
      'kind': kind.toJson(),
      'inVm': inVm,
      if (chatId != null) 'chatId': chatId,
      if (memory != null) 'memory': memory,
      if (cpu != null) 'cpu': cpu,
      if (processes != null) 'processes': processes,
      if (parts != null)
        'parts': parts?.toJson(valueToJson: (v) => v.toJsonForProtocol()),
    };
  }

  @override
  String toString() {
    return _isc.SerializationManager.encode(this);
  }
}

class _Undefined {}

class _MachineHolderImpl extends MachineHolder {
  _MachineHolderImpl({
    required _iy5ukpuk.MachineGroup group,
    required _icsys690.MachineHolderKind kind,
    required bool inVm,
    int? chatId,
    int? memory,
    double? cpu,
    int? processes,
    List<_i1flv6sw.MachinePart>? parts,
  }) : super._(
         group: group,
         kind: kind,
         inVm: inVm,
         chatId: chatId,
         memory: memory,
         cpu: cpu,
         processes: processes,
         parts: parts,
       );

  /// Returns a shallow copy of this [MachineHolder]
  /// with some or all fields replaced by the given arguments.
  @_isc.useResult
  @override
  MachineHolder copyWith({
    _iy5ukpuk.MachineGroup? group,
    _icsys690.MachineHolderKind? kind,
    bool? inVm,
    Object? chatId = _Undefined,
    Object? memory = _Undefined,
    Object? cpu = _Undefined,
    Object? processes = _Undefined,
    List<_i1flv6sw.MachinePart>? parts =
        const _isc.$UndefinedList<_i1flv6sw.MachinePart>(),
  }) {
    return MachineHolder(
      group: group ?? this.group,
      kind: kind ?? this.kind,
      inVm: inVm ?? this.inVm,
      chatId: chatId is int? ? chatId : this.chatId,
      memory: memory is int? ? memory : this.memory,
      cpu: cpu is double? ? cpu : this.cpu,
      processes: processes is int? ? processes : this.processes,
      parts: parts is _isc.UndefinedSentinel
          ? this.parts?.map((e0) => e0.copyWith()).toList()
          : parts,
    );
  }
}
