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
import 'package:serverpod/serverpod.dart' as _is;

/// A script whose output a Codex call's is (S354, S360; KeptScan.pending
/// and KeptScan.cells): its command's own call's, or a poll's of it.
abstract class ScannedScript
    implements _is.SerializableModel, _is.ProtocolSerialization {
  ScannedScript._({
    required this.command,
    required this.polls,
    this.cell,
  });

  factory ScannedScript({
    required int command,
    required bool polls,
    String? cell,
  }) = _ScannedScriptImpl;

  factory ScannedScript.fromJson(Map<String, dynamic> jsonSerialization) {
    return ScannedScript(
      command: jsonSerialization['command'] as int,
      polls: _is.BoolJsonExtension.fromJson(jsonSerialization['polls']),
      cell: jsonSerialization['cell'] as String?,
    );
  }

  /// The place in KeptScan.commands of the command it's of.
  int command;

  /// Whether it polls that command, a poll's; else that command's call's.
  bool polls;

  /// The cell a wait waits on, a pending wait's; none for any other.
  String? cell;

  /// Returns a shallow copy of this [ScannedScript]
  /// with some or all fields replaced by the given arguments.
  @_is.useResult
  ScannedScript copyWith({
    int? command,
    bool? polls,
    String? cell,
  });
  @override
  Map<String, dynamic> toJson() {
    return {
      '__className__': 'ScannedScript',
      'command': command,
      'polls': polls,
      if (cell != null) 'cell': cell,
    };
  }

  @override
  Map<String, dynamic> toJsonForProtocol() {
    return {};
  }

  @override
  String toString() {
    return _is.SerializationManager.encode(this);
  }
}

class _Undefined {}

class _ScannedScriptImpl extends ScannedScript {
  _ScannedScriptImpl({
    required int command,
    required bool polls,
    String? cell,
  }) : super._(
         command: command,
         polls: polls,
         cell: cell,
       );

  /// Returns a shallow copy of this [ScannedScript]
  /// with some or all fields replaced by the given arguments.
  @_is.useResult
  @override
  ScannedScript copyWith({
    int? command,
    bool? polls,
    Object? cell = _Undefined,
  }) {
    return ScannedScript(
      command: command ?? this.command,
      polls: polls ?? this.polls,
      cell: cell is String? ? cell : this.cell,
    );
  }
}
