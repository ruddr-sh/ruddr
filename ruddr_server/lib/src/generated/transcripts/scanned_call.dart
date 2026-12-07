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
import 'package:ruddr_server/src/generated/protocol.dart' as _i9eg9cwp;
import 'package:serverpod/serverpod.dart' as _is;

/// A Codex call that left something running (S354, S360;
/// KeptScan.calls): each command its outputs named, and its own script,
/// run on as a cell.
abstract class ScannedCall
    implements _is.SerializableModel, _is.ProtocolSerialization {
  ScannedCall._({
    required this.commands,
    required this.ranOn,
    this.scriptEndedAt,
  });

  factory ScannedCall({
    required List<int> commands,
    required bool ranOn,
    int? scriptEndedAt,
  }) = _ScannedCallImpl;

  factory ScannedCall.fromJson(Map<String, dynamic> jsonSerialization) {
    return ScannedCall(
      commands: _i9eg9cwp.Protocol().deserialize<List<int>>(
        jsonSerialization['commands'],
      ),
      ranOn: _is.BoolJsonExtension.fromJson(jsonSerialization['ranOn']),
      scriptEndedAt: jsonSerialization['scriptEndedAt'] as int?,
    );
  }

  /// The places in KeptScan.commands of the commands its outputs named,
  /// oldest first.
  List<int> commands;

  /// Whether its own script ran on as a cell past its output.
  bool ranOn;

  /// Where the line that said that script ended starts; none while it
  /// runs.
  int? scriptEndedAt;

  /// Returns a shallow copy of this [ScannedCall]
  /// with some or all fields replaced by the given arguments.
  @_is.useResult
  ScannedCall copyWith({
    List<int>? commands,
    bool? ranOn,
    int? scriptEndedAt,
  });
  @override
  Map<String, dynamic> toJson() {
    return {
      '__className__': 'ScannedCall',
      'commands': commands.toJson(),
      'ranOn': ranOn,
      if (scriptEndedAt != null) 'scriptEndedAt': scriptEndedAt,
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

class _ScannedCallImpl extends ScannedCall {
  _ScannedCallImpl({
    required List<int> commands,
    required bool ranOn,
    int? scriptEndedAt,
  }) : super._(
         commands: commands,
         ranOn: ranOn,
         scriptEndedAt: scriptEndedAt,
       );

  /// Returns a shallow copy of this [ScannedCall]
  /// with some or all fields replaced by the given arguments.
  @_is.useResult
  @override
  ScannedCall copyWith({
    List<int>? commands,
    bool? ranOn,
    Object? scriptEndedAt = _Undefined,
  }) {
    return ScannedCall(
      commands: commands ?? this.commands.map((e0) => e0).toList(),
      ranOn: ranOn ?? this.ranOn,
      scriptEndedAt: scriptEndedAt is int? ? scriptEndedAt : this.scriptEndedAt,
    );
  }
}
