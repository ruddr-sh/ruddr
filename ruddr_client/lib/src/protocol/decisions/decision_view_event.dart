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
import '../decisions/decision_commit.dart' as _ilhdgqcx;
import '../decisions/decision_entry.dart' as _i4s7w8oo;
import '../decisions/decision_version.dart' as _irphz5lw;
import '../decisions/decision_view_event_kind.dart' as _ii0zlm2p;

/// One decision's stream's one envelope (SPEC §12.1; decisions.get): a
/// snapshot of the version asked for and the thread first, then each new
/// entry of the thread, each change to the captures and each commit
/// linked.
abstract class DecisionViewEvent
    implements _isc.SerializableModel, _isc.ProtocolSerialization {
  DecisionViewEvent._({
    required this.kind,
    this.version,
    this.thread,
    this.entry,
    this.captures,
    this.captureSizes,
    this.commits,
    this.seenVersion,
  });

  factory DecisionViewEvent({
    required _ii0zlm2p.DecisionViewEventKind kind,
    _irphz5lw.DecisionVersion? version,
    List<_i4s7w8oo.DecisionEntry>? thread,
    _i4s7w8oo.DecisionEntry? entry,
    List<String>? captures,
    List<_it39x5yo.CaptureSize>? captureSizes,
    List<_ilhdgqcx.DecisionCommit>? commits,
    int? seenVersion,
  }) = _DecisionViewEventImpl;

  factory DecisionViewEvent.fromJson(Map<String, dynamic> jsonSerialization) {
    return DecisionViewEvent(
      kind: _ii0zlm2p.DecisionViewEventKind.fromJson(
        (jsonSerialization['kind'] as String),
      ),
      version: jsonSerialization['version'] == null
          ? null
          : _iiuo4gst.Protocol().deserialize<_irphz5lw.DecisionVersion>(
              jsonSerialization['version'],
            ),
      thread: jsonSerialization['thread'] == null
          ? null
          : _iiuo4gst.Protocol().deserialize<List<_i4s7w8oo.DecisionEntry>>(
              jsonSerialization['thread'],
            ),
      entry: jsonSerialization['entry'] == null
          ? null
          : _iiuo4gst.Protocol().deserialize<_i4s7w8oo.DecisionEntry>(
              jsonSerialization['entry'],
            ),
      captures: jsonSerialization['captures'] == null
          ? null
          : _iiuo4gst.Protocol().deserialize<List<String>>(
              jsonSerialization['captures'],
            ),
      captureSizes: jsonSerialization['captureSizes'] == null
          ? null
          : _iiuo4gst.Protocol().deserialize<List<_it39x5yo.CaptureSize>>(
              jsonSerialization['captureSizes'],
            ),
      commits: jsonSerialization['commits'] == null
          ? null
          : _iiuo4gst.Protocol().deserialize<List<_ilhdgqcx.DecisionCommit>>(
              jsonSerialization['commits'],
            ),
      seenVersion: jsonSerialization['seenVersion'] as int?,
    );
  }

  _ii0zlm2p.DecisionViewEventKind kind;

  /// snapshot: the version, its blocks and the decision's captures' names.
  _irphz5lw.DecisionVersion? version;

  /// snapshot: the thread's entries, in order.
  List<_i4s7w8oo.DecisionEntry>? thread;

  /// entry: the thread's new entry.
  _i4s7w8oo.DecisionEntry? entry;

  /// captures: the decision's captures' names now, in name order.
  List<String>? captures;

  /// captures: how large each of them is now, as the snapshot's version has
  /// them.
  List<_it39x5yo.CaptureSize>? captureSizes;

  /// commits: the commits linked to the decision now, as the snapshot's
  /// version has them.
  List<_ilhdgqcx.DecisionCommit>? commits;

  /// snapshot: the newest version the app has shown you, its row's
  /// seenVersion then, 0 for none; null from a server that didn't keep it.
  int? seenVersion;

  /// Returns a shallow copy of this [DecisionViewEvent]
  /// with some or all fields replaced by the given arguments.
  @_isc.useResult
  DecisionViewEvent copyWith({
    _ii0zlm2p.DecisionViewEventKind? kind,
    _irphz5lw.DecisionVersion? version =
        const _UndefinedDecisionViewEvent$version(),
    List<_i4s7w8oo.DecisionEntry>? thread =
        const _isc.$UndefinedList<_i4s7w8oo.DecisionEntry>(),
    _i4s7w8oo.DecisionEntry? entry = const _UndefinedDecisionViewEvent$entry(),
    List<String>? captures = const _isc.$UndefinedList<String>(),
    List<_it39x5yo.CaptureSize>? captureSizes =
        const _isc.$UndefinedList<_it39x5yo.CaptureSize>(),
    List<_ilhdgqcx.DecisionCommit>? commits =
        const _isc.$UndefinedList<_ilhdgqcx.DecisionCommit>(),
    int? seenVersion,
  });
  @override
  Map<String, dynamic> toJson() {
    return {
      '__className__': 'DecisionViewEvent',
      'kind': kind.toJson(),
      if (version != null) 'version': version?.toJson(),
      if (thread != null)
        'thread': thread?.toJson(valueToJson: (v) => v.toJson()),
      if (entry != null) 'entry': entry?.toJson(),
      if (captures != null) 'captures': captures?.toJson(),
      if (captureSizes != null)
        'captureSizes': captureSizes?.toJson(valueToJson: (v) => v.toJson()),
      if (commits != null)
        'commits': commits?.toJson(valueToJson: (v) => v.toJson()),
      if (seenVersion != null) 'seenVersion': seenVersion,
    };
  }

  @override
  Map<String, dynamic> toJsonForProtocol() {
    return {
      '__className__': 'DecisionViewEvent',
      'kind': kind.toJson(),
      if (version != null) 'version': version?.toJsonForProtocol(),
      if (thread != null)
        'thread': thread?.toJson(valueToJson: (v) => v.toJsonForProtocol()),
      if (entry != null) 'entry': entry?.toJsonForProtocol(),
      if (captures != null) 'captures': captures?.toJson(),
      if (captureSizes != null)
        'captureSizes': captureSizes?.toJson(
          valueToJson: (v) => v.toJsonForProtocol(),
        ),
      if (commits != null)
        'commits': commits?.toJson(valueToJson: (v) => v.toJsonForProtocol()),
      if (seenVersion != null) 'seenVersion': seenVersion,
    };
  }

  @override
  String toString() {
    return _isc.SerializationManager.encode(this);
  }
}

class _Undefined {}

class _UndefinedDecisionViewEvent$version extends _isc.UndefinedSentinel
    implements _irphz5lw.DecisionVersion {
  const _UndefinedDecisionViewEvent$version();
}

class _UndefinedDecisionViewEvent$entry extends _isc.UndefinedSentinel
    implements _i4s7w8oo.DecisionEntry {
  const _UndefinedDecisionViewEvent$entry();
}

class _DecisionViewEventImpl extends DecisionViewEvent {
  _DecisionViewEventImpl({
    required _ii0zlm2p.DecisionViewEventKind kind,
    _irphz5lw.DecisionVersion? version,
    List<_i4s7w8oo.DecisionEntry>? thread,
    _i4s7w8oo.DecisionEntry? entry,
    List<String>? captures,
    List<_it39x5yo.CaptureSize>? captureSizes,
    List<_ilhdgqcx.DecisionCommit>? commits,
    int? seenVersion,
  }) : super._(
         kind: kind,
         version: version,
         thread: thread,
         entry: entry,
         captures: captures,
         captureSizes: captureSizes,
         commits: commits,
         seenVersion: seenVersion,
       );

  /// Returns a shallow copy of this [DecisionViewEvent]
  /// with some or all fields replaced by the given arguments.
  @_isc.useResult
  @override
  DecisionViewEvent copyWith({
    _ii0zlm2p.DecisionViewEventKind? kind,
    _irphz5lw.DecisionVersion? version =
        const _UndefinedDecisionViewEvent$version(),
    List<_i4s7w8oo.DecisionEntry>? thread =
        const _isc.$UndefinedList<_i4s7w8oo.DecisionEntry>(),
    _i4s7w8oo.DecisionEntry? entry = const _UndefinedDecisionViewEvent$entry(),
    List<String>? captures = const _isc.$UndefinedList<String>(),
    List<_it39x5yo.CaptureSize>? captureSizes =
        const _isc.$UndefinedList<_it39x5yo.CaptureSize>(),
    List<_ilhdgqcx.DecisionCommit>? commits =
        const _isc.$UndefinedList<_ilhdgqcx.DecisionCommit>(),
    Object? seenVersion = _Undefined,
  }) {
    return DecisionViewEvent(
      kind: kind ?? this.kind,
      version: version is _isc.UndefinedSentinel
          ? this.version?.copyWith()
          : version,
      thread: thread is _isc.UndefinedSentinel
          ? this.thread?.map((e0) => e0.copyWith()).toList()
          : thread,
      entry: entry is _isc.UndefinedSentinel ? this.entry?.copyWith() : entry,
      captures: captures is _isc.UndefinedSentinel
          ? this.captures?.map((e0) => e0).toList()
          : captures,
      captureSizes: captureSizes is _isc.UndefinedSentinel
          ? this.captureSizes?.map((e0) => e0.copyWith()).toList()
          : captureSizes,
      commits: commits is _isc.UndefinedSentinel
          ? this.commits?.map((e0) => e0.copyWith()).toList()
          : commits,
      seenVersion: seenVersion is int? ? seenVersion : this.seenVersion,
    );
  }
}
