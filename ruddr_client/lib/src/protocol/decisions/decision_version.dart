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
import '../decisions/capture_size.dart' as _it39x5yo;
import '../decisions/decision_block.dart' as _ifc3xkzw;
import '../decisions/decision_code.dart' as _inzt7pq9;
import '../decisions/decision_commit.dart' as _ilhdgqcx;
import '../decisions/said_day.dart' as _ij6t9r5y;

/// One version of a decision, as the app shows it (decisions.get's
/// snapshot).
abstract class DecisionVersion
    implements _isc.SerializableModel, _isc.ProtocolSerialization {
  DecisionVersion._({
    required this.decisionId,
    required this.version,
    required this.blocks,
    this.day,
    required this.captures,
    this.captureSizes,
    this.code,
    this.commits,
  });

  factory DecisionVersion({
    required int decisionId,
    required int version,
    required List<_ifc3xkzw.DecisionBlock> blocks,
    _ij6t9r5y.SaidDay? day,
    required List<String> captures,
    List<_it39x5yo.CaptureSize>? captureSizes,
    List<_inzt7pq9.DecisionCode>? code,
    List<_ilhdgqcx.DecisionCommit>? commits,
  }) = _DecisionVersionImpl;

  factory DecisionVersion.fromJson(Map<String, dynamic> jsonSerialization) {
    return DecisionVersion(
      decisionId: jsonSerialization['decisionId'] as int,
      version: jsonSerialization['version'] as int,
      blocks: _iiuo4gst.Protocol().deserialize<List<_ifc3xkzw.DecisionBlock>>(
        jsonSerialization['blocks'],
      ),
      day: jsonSerialization['day'] == null
          ? null
          : _iiuo4gst.Protocol().deserialize<_ij6t9r5y.SaidDay>(
              jsonSerialization['day'],
            ),
      captures: _iiuo4gst.Protocol().deserialize<List<String>>(
        jsonSerialization['captures'],
      ),
      captureSizes: jsonSerialization['captureSizes'] == null
          ? null
          : _iiuo4gst.Protocol().deserialize<List<_it39x5yo.CaptureSize>>(
              jsonSerialization['captureSizes'],
            ),
      code: jsonSerialization['code'] == null
          ? null
          : _iiuo4gst.Protocol().deserialize<List<_inzt7pq9.DecisionCode>>(
              jsonSerialization['code'],
            ),
      commits: jsonSerialization['commits'] == null
          ? null
          : _iiuo4gst.Protocol().deserialize<List<_ilhdgqcx.DecisionCommit>>(
              jsonSerialization['commits'],
            ),
    );
  }

  /// The decision's row (Decision.id).
  int decisionId;

  /// Its number: 1 as opened, one more each patch.
  int version;

  /// Its blocks in order: `q`, `ctx`, then the options.
  List<_ifc3xkzw.DecisionBlock> blocks;

  /// The day its blocks name, as its row has it (Decision.day; S846).
  _ij6t9r5y.SaidDay? day;

  /// The decision's captures' file names, as
  /// `<option>.<state>.<width>.<theme>.png`, in name order.
  List<String> captures;

  /// How large each of them is, in their order, so that the app has each
  /// one's place before its picture comes (A654); one whose header can't be
  /// read isn't among them. Null from a server that didn't tell them yet.
  List<_it39x5yo.CaptureSize>? captureSizes;

  /// The lines of its code references the server read, in its blocks'
  /// order, each block's in its order; null for a version written before
  /// the server kept them.
  List<_inzt7pq9.DecisionCode>? code;

  /// The commits linked to the decision, each once, the newest last, by
  /// their places in the history of their repository's main (L611); before
  /// them those not on it, in the order they were linked. Null from a
  /// server that didn't carry them yet.
  List<_ilhdgqcx.DecisionCommit>? commits;

  /// Returns a shallow copy of this [DecisionVersion]
  /// with some or all fields replaced by the given arguments.
  @_isc.useResult
  DecisionVersion copyWith({
    int? decisionId,
    int? version,
    List<_ifc3xkzw.DecisionBlock>? blocks,
    _ij6t9r5y.SaidDay? day = const _UndefinedDecisionVersion$day(),
    List<String>? captures,
    List<_it39x5yo.CaptureSize>? captureSizes =
        const _isc.$UndefinedList<_it39x5yo.CaptureSize>(),
    List<_inzt7pq9.DecisionCode>? code =
        const _isc.$UndefinedList<_inzt7pq9.DecisionCode>(),
    List<_ilhdgqcx.DecisionCommit>? commits =
        const _isc.$UndefinedList<_ilhdgqcx.DecisionCommit>(),
  });
  @override
  Map<String, dynamic> toJson() {
    return {
      '__className__': 'DecisionVersion',
      'decisionId': decisionId,
      'version': version,
      'blocks': blocks.toJson(valueToJson: (v) => v.toJson()),
      if (day != null) 'day': day?.toJson(),
      'captures': captures.toJson(),
      if (captureSizes != null)
        'captureSizes': captureSizes?.toJson(valueToJson: (v) => v.toJson()),
      if (code != null) 'code': code?.toJson(valueToJson: (v) => v.toJson()),
      if (commits != null)
        'commits': commits?.toJson(valueToJson: (v) => v.toJson()),
    };
  }

  @override
  Map<String, dynamic> toJsonForProtocol() {
    return {
      '__className__': 'DecisionVersion',
      'decisionId': decisionId,
      'version': version,
      'blocks': blocks.toJson(valueToJson: (v) => v.toJsonForProtocol()),
      if (day != null) 'day': day?.toJsonForProtocol(),
      'captures': captures.toJson(),
      if (captureSizes != null)
        'captureSizes': captureSizes?.toJson(
          valueToJson: (v) => v.toJsonForProtocol(),
        ),
      if (code != null)
        'code': code?.toJson(valueToJson: (v) => v.toJsonForProtocol()),
      if (commits != null)
        'commits': commits?.toJson(valueToJson: (v) => v.toJsonForProtocol()),
    };
  }

  @override
  String toString() {
    return _isc.SerializationManager.encode(this);
  }
}

class _UndefinedDecisionVersion$day extends _isc.UndefinedSentinel
    implements _ij6t9r5y.SaidDay {
  const _UndefinedDecisionVersion$day();
}

class _DecisionVersionImpl extends DecisionVersion {
  _DecisionVersionImpl({
    required int decisionId,
    required int version,
    required List<_ifc3xkzw.DecisionBlock> blocks,
    _ij6t9r5y.SaidDay? day,
    required List<String> captures,
    List<_it39x5yo.CaptureSize>? captureSizes,
    List<_inzt7pq9.DecisionCode>? code,
    List<_ilhdgqcx.DecisionCommit>? commits,
  }) : super._(
         decisionId: decisionId,
         version: version,
         blocks: blocks,
         day: day,
         captures: captures,
         captureSizes: captureSizes,
         code: code,
         commits: commits,
       );

  /// Returns a shallow copy of this [DecisionVersion]
  /// with some or all fields replaced by the given arguments.
  @_isc.useResult
  @override
  DecisionVersion copyWith({
    int? decisionId,
    int? version,
    List<_ifc3xkzw.DecisionBlock>? blocks,
    _ij6t9r5y.SaidDay? day = const _UndefinedDecisionVersion$day(),
    List<String>? captures,
    List<_it39x5yo.CaptureSize>? captureSizes =
        const _isc.$UndefinedList<_it39x5yo.CaptureSize>(),
    List<_inzt7pq9.DecisionCode>? code =
        const _isc.$UndefinedList<_inzt7pq9.DecisionCode>(),
    List<_ilhdgqcx.DecisionCommit>? commits =
        const _isc.$UndefinedList<_ilhdgqcx.DecisionCommit>(),
  }) {
    return DecisionVersion(
      decisionId: decisionId ?? this.decisionId,
      version: version ?? this.version,
      blocks: blocks ?? this.blocks.map((e0) => e0.copyWith()).toList(),
      day: day is _isc.UndefinedSentinel ? this.day?.copyWith() : day,
      captures: captures ?? this.captures.map((e0) => e0).toList(),
      captureSizes: captureSizes is _isc.UndefinedSentinel
          ? this.captureSizes?.map((e0) => e0.copyWith()).toList()
          : captureSizes,
      code: code is _isc.UndefinedSentinel
          ? this.code?.map((e0) => e0.copyWith()).toList()
          : code,
      commits: commits is _isc.UndefinedSentinel
          ? this.commits?.map((e0) => e0.copyWith()).toList()
          : commits,
    );
  }
}
