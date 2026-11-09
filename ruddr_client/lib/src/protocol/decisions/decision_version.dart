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
import '../decisions/decision_block.dart' as _ifc3xkzw;

/// One version of a decision, as the app shows it (decisions.get's
/// snapshot).
abstract class DecisionVersion
    implements _isc.SerializableModel, _isc.ProtocolSerialization {
  DecisionVersion._({
    required this.decisionId,
    required this.version,
    required this.blocks,
    required this.captures,
  });

  factory DecisionVersion({
    required int decisionId,
    required int version,
    required List<_ifc3xkzw.DecisionBlock> blocks,
    required List<String> captures,
  }) = _DecisionVersionImpl;

  factory DecisionVersion.fromJson(Map<String, dynamic> jsonSerialization) {
    return DecisionVersion(
      decisionId: jsonSerialization['decisionId'] as int,
      version: jsonSerialization['version'] as int,
      blocks: _iiuo4gst.Protocol().deserialize<List<_ifc3xkzw.DecisionBlock>>(
        jsonSerialization['blocks'],
      ),
      captures: _iiuo4gst.Protocol().deserialize<List<String>>(
        jsonSerialization['captures'],
      ),
    );
  }

  /// The decision's row (Decision.id).
  int decisionId;

  /// Its number: 1 as opened, one more each patch.
  int version;

  /// Its blocks in order: `q`, `ctx`, then the options.
  List<_ifc3xkzw.DecisionBlock> blocks;

  /// The decision's captures' file names, as
  /// `<option>.<state>.<width>.<theme>.png`, in name order.
  List<String> captures;

  /// Returns a shallow copy of this [DecisionVersion]
  /// with some or all fields replaced by the given arguments.
  @_isc.useResult
  DecisionVersion copyWith({
    int? decisionId,
    int? version,
    List<_ifc3xkzw.DecisionBlock>? blocks,
    List<String>? captures,
  });
  @override
  Map<String, dynamic> toJson() {
    return {
      '__className__': 'DecisionVersion',
      'decisionId': decisionId,
      'version': version,
      'blocks': blocks.toJson(valueToJson: (v) => v.toJson()),
      'captures': captures.toJson(),
    };
  }

  @override
  Map<String, dynamic> toJsonForProtocol() {
    return {
      '__className__': 'DecisionVersion',
      'decisionId': decisionId,
      'version': version,
      'blocks': blocks.toJson(valueToJson: (v) => v.toJsonForProtocol()),
      'captures': captures.toJson(),
    };
  }

  @override
  String toString() {
    return _isc.SerializationManager.encode(this);
  }
}

class _DecisionVersionImpl extends DecisionVersion {
  _DecisionVersionImpl({
    required int decisionId,
    required int version,
    required List<_ifc3xkzw.DecisionBlock> blocks,
    required List<String> captures,
  }) : super._(
         decisionId: decisionId,
         version: version,
         blocks: blocks,
         captures: captures,
       );

  /// Returns a shallow copy of this [DecisionVersion]
  /// with some or all fields replaced by the given arguments.
  @_isc.useResult
  @override
  DecisionVersion copyWith({
    int? decisionId,
    int? version,
    List<_ifc3xkzw.DecisionBlock>? blocks,
    List<String>? captures,
  }) {
    return DecisionVersion(
      decisionId: decisionId ?? this.decisionId,
      version: version ?? this.version,
      blocks: blocks ?? this.blocks.map((e0) => e0.copyWith()).toList(),
      captures: captures ?? this.captures.map((e0) => e0).toList(),
    );
  }
}
