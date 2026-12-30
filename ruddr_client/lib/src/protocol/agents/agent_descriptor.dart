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
import '../agents/agent_can.dart' as _ivup3avb;
import '../agents/agent_kind.dart' as _i36msw6e;

/// An agent Ruddr runs, as the server's registry describes it (S180;
/// other-agents.md, The contract): the app draws each agent from this,
/// never from a switch on its kind (`agents.descriptors`).
abstract class AgentDescriptor
    implements _isc.SerializableModel, _isc.ProtocolSerialization {
  AgentDescriptor._({
    required this.kind,
    required this.name,
    required this.program,
    required this.mark,
    required this.can,
    required this.compactsWhenIdle,
    this.skillMark,
    this.commandMark,
    this.fileMark,
    this.goalsOn,
    this.here,
    this.signedIn,
  });

  factory AgentDescriptor({
    required _i36msw6e.AgentKind kind,
    required String name,
    required String program,
    required String mark,
    required List<_ivup3avb.AgentCan> can,
    required bool compactsWhenIdle,
    String? skillMark,
    String? commandMark,
    String? fileMark,
    List<String>? goalsOn,
    bool? here,
    bool? signedIn,
  }) = _AgentDescriptorImpl;

  factory AgentDescriptor.fromJson(Map<String, dynamic> jsonSerialization) {
    return AgentDescriptor(
      kind: _i36msw6e.AgentKind.fromJson((jsonSerialization['kind'] as String)),
      name: jsonSerialization['name'] as String,
      program: jsonSerialization['program'] as String,
      mark: jsonSerialization['mark'] as String,
      can: _iiuo4gst.Protocol().deserialize<List<_ivup3avb.AgentCan>>(
        jsonSerialization['can'],
      ),
      compactsWhenIdle: _isc.BoolJsonExtension.fromJson(
        jsonSerialization['compactsWhenIdle'],
      ),
      skillMark: jsonSerialization['skillMark'] as String?,
      commandMark: jsonSerialization['commandMark'] as String?,
      fileMark: jsonSerialization['fileMark'] as String?,
      goalsOn: jsonSerialization['goalsOn'] == null
          ? null
          : _iiuo4gst.Protocol().deserialize<List<String>>(
              jsonSerialization['goalsOn'],
            ),
      here: jsonSerialization['here'] == null
          ? null
          : _isc.BoolJsonExtension.fromJson(jsonSerialization['here']),
      signedIn: jsonSerialization['signedIn'] == null
          ? null
          : _isc.BoolJsonExtension.fromJson(jsonSerialization['signedIn']),
    );
  }

  _i36msw6e.AgentKind kind;

  /// Its name, as the app shows it: Claude, Codex.
  String name;

  /// Its program's name, as a version line names it and Pause all's
  /// "On an older version" heads its group: Claude Code, Codex (L238).
  String program;

  /// Its own mark, an SVG on a 24-unit grid (p2 n2).
  String mark;

  /// What it can do of what an agent may lack ([AgentCan]); what it
  /// lacks isn't listed.
  List<_ivup3avb.AgentCan> can;

  /// Whether the idle rule compacts it unless its chat says otherwise
  /// (SPEC §22, compaction-path/p3 A): on for Claude, off for Codex
  /// (L238).
  bool compactsWhenIdle;

  /// The form a skill, a command and a file take in a message for it
  /// (S230; shortcuts.md, What the agent gets, p3 A), each the mark it
  /// writes before the name or the path, so a bubble draws the chips back
  /// from the agent's words: Claude's `/`, `/` and `@`; Codex's `$`,
  /// `/` and none; Antigravity's `/`, `/` and none. Null for none: a file
  /// goes as its path alone, and an agent that lists nothing
  /// ([AgentCan.lists]) has no skill's or command's.
  String? skillMark;

  String? commandMark;

  String? fileMark;

  /// The names of its accounts whose chats' `/goal` sets a goal (S534), Main
  /// among them, for an agent whose goal an account's models may take: Codex's,
  /// whose [can] holds goals as its Main does. Null for any other agent, whose
  /// [can] holds on each, and from a server before S534.
  List<String>? goalsOn;

  /// Whether its own program is on this machine, as Ruddr would run it
  /// (A652): every list of agents to run on holds those alone. Null from a
  /// server before A652, for one that may be.
  bool? here;

  /// Whether its own login is in, as last read (S580; Machine.signedOut):
  /// what nobody chose runs on the first in the registry's order that's here
  /// and signed in, else the first that's here (A652). Null while it isn't
  /// read, for one that isn't here, and from a server before A652.
  bool? signedIn;

  /// Returns a shallow copy of this [AgentDescriptor]
  /// with some or all fields replaced by the given arguments.
  @_isc.useResult
  AgentDescriptor copyWith({
    _i36msw6e.AgentKind? kind,
    String? name,
    String? program,
    String? mark,
    List<_ivup3avb.AgentCan>? can,
    bool? compactsWhenIdle,
    String? skillMark,
    String? commandMark,
    String? fileMark,
    List<String>? goalsOn = const _isc.$UndefinedList<String>(),
    bool? here,
    bool? signedIn,
  });
  @override
  Map<String, dynamic> toJson() {
    return {
      '__className__': 'AgentDescriptor',
      'kind': kind.toJson(),
      'name': name,
      'program': program,
      'mark': mark,
      'can': can.toJson(valueToJson: (v) => v.toJson()),
      'compactsWhenIdle': compactsWhenIdle,
      if (skillMark != null) 'skillMark': skillMark,
      if (commandMark != null) 'commandMark': commandMark,
      if (fileMark != null) 'fileMark': fileMark,
      if (goalsOn != null) 'goalsOn': goalsOn?.toJson(),
      if (here != null) 'here': here,
      if (signedIn != null) 'signedIn': signedIn,
    };
  }

  @override
  Map<String, dynamic> toJsonForProtocol() {
    return {
      '__className__': 'AgentDescriptor',
      'kind': kind.toJson(),
      'name': name,
      'program': program,
      'mark': mark,
      'can': can.toJson(valueToJson: (v) => v.toJson()),
      'compactsWhenIdle': compactsWhenIdle,
      if (skillMark != null) 'skillMark': skillMark,
      if (commandMark != null) 'commandMark': commandMark,
      if (fileMark != null) 'fileMark': fileMark,
      if (goalsOn != null) 'goalsOn': goalsOn?.toJson(),
      if (here != null) 'here': here,
      if (signedIn != null) 'signedIn': signedIn,
    };
  }

  @override
  String toString() {
    return _isc.SerializationManager.encode(this);
  }
}

class _Undefined {}

class _AgentDescriptorImpl extends AgentDescriptor {
  _AgentDescriptorImpl({
    required _i36msw6e.AgentKind kind,
    required String name,
    required String program,
    required String mark,
    required List<_ivup3avb.AgentCan> can,
    required bool compactsWhenIdle,
    String? skillMark,
    String? commandMark,
    String? fileMark,
    List<String>? goalsOn,
    bool? here,
    bool? signedIn,
  }) : super._(
         kind: kind,
         name: name,
         program: program,
         mark: mark,
         can: can,
         compactsWhenIdle: compactsWhenIdle,
         skillMark: skillMark,
         commandMark: commandMark,
         fileMark: fileMark,
         goalsOn: goalsOn,
         here: here,
         signedIn: signedIn,
       );

  /// Returns a shallow copy of this [AgentDescriptor]
  /// with some or all fields replaced by the given arguments.
  @_isc.useResult
  @override
  AgentDescriptor copyWith({
    _i36msw6e.AgentKind? kind,
    String? name,
    String? program,
    String? mark,
    List<_ivup3avb.AgentCan>? can,
    bool? compactsWhenIdle,
    Object? skillMark = _Undefined,
    Object? commandMark = _Undefined,
    Object? fileMark = _Undefined,
    List<String>? goalsOn = const _isc.$UndefinedList<String>(),
    Object? here = _Undefined,
    Object? signedIn = _Undefined,
  }) {
    return AgentDescriptor(
      kind: kind ?? this.kind,
      name: name ?? this.name,
      program: program ?? this.program,
      mark: mark ?? this.mark,
      can: can ?? this.can.map((e0) => e0).toList(),
      compactsWhenIdle: compactsWhenIdle ?? this.compactsWhenIdle,
      skillMark: skillMark is String? ? skillMark : this.skillMark,
      commandMark: commandMark is String? ? commandMark : this.commandMark,
      fileMark: fileMark is String? ? fileMark : this.fileMark,
      goalsOn: goalsOn is _isc.UndefinedSentinel
          ? this.goalsOn?.map((e0) => e0).toList()
          : goalsOn,
      here: here is bool? ? here : this.here,
      signedIn: signedIn is bool? ? signedIn : this.signedIn,
    );
  }
}
