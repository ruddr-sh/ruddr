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
import '../calls/call_event_kind.dart' as _iaebgj8n;
import '../calls/call_view.dart' as _iwu2v61o;

/// The calls' stream's one envelope (SPEC §12.1; calls.watch): each call
/// made while the app watches, with no snapshot, after one that says what
/// this server hears of them (S834).
abstract class CallEvent
    implements _isc.SerializableModel, _isc.ProtocolSerialization {
  CallEvent._({
    required this.kind,
    this.call,
    this.tellsGone,
    this.gone,
  });

  factory CallEvent({
    required _iaebgj8n.CallEventKind kind,
    _iwu2v61o.CallView? call,
    bool? tellsGone,
    List<int>? gone,
  }) = _CallEventImpl;

  factory CallEvent.fromJson(Map<String, dynamic> jsonSerialization) {
    return CallEvent(
      kind: _iaebgj8n.CallEventKind.fromJson(
        (jsonSerialization['kind'] as String),
      ),
      call: jsonSerialization['call'] == null
          ? null
          : _iiuo4gst.Protocol().deserialize<_iwu2v61o.CallView>(
              jsonSerialization['call'],
            ),
      tellsGone: jsonSerialization['tellsGone'] == null
          ? null
          : _isc.BoolJsonExtension.fromJson(jsonSerialization['tellsGone']),
      gone: jsonSerialization['gone'] == null
          ? null
          : _iiuo4gst.Protocol().deserialize<List<int>>(
              jsonSerialization['gone'],
            ),
    );
  }

  _iaebgj8n.CallEventKind kind;

  _iwu2v61o.CallView? call;

  /// On the first of a stream (A643): this server tells which of the calls
  /// the app asks about ([AppPlace.asks]) have gone. Null from one before it.
  bool? tellsGone;

  /// Of the calls the app asks about, those that have gone, by their ids
  /// (A643): what each is about waits for you no more, or its chat was
  /// deleted. One this server doesn't know is never among them.
  List<int>? gone;

  /// Returns a shallow copy of this [CallEvent]
  /// with some or all fields replaced by the given arguments.
  @_isc.useResult
  CallEvent copyWith({
    _iaebgj8n.CallEventKind? kind,
    _iwu2v61o.CallView? call = const _UndefinedCallEvent$call(),
    bool? tellsGone,
    List<int>? gone = const _isc.$UndefinedList<int>(),
  });
  @override
  Map<String, dynamic> toJson() {
    return {
      '__className__': 'CallEvent',
      'kind': kind.toJson(),
      if (call != null) 'call': call?.toJson(),
      if (tellsGone != null) 'tellsGone': tellsGone,
      if (gone != null) 'gone': gone?.toJson(),
    };
  }

  @override
  Map<String, dynamic> toJsonForProtocol() {
    return {
      '__className__': 'CallEvent',
      'kind': kind.toJson(),
      if (call != null) 'call': call?.toJsonForProtocol(),
      if (tellsGone != null) 'tellsGone': tellsGone,
      if (gone != null) 'gone': gone?.toJson(),
    };
  }

  @override
  String toString() {
    return _isc.SerializationManager.encode(this);
  }
}

class _Undefined {}

class _UndefinedCallEvent$call extends _isc.UndefinedSentinel
    implements _iwu2v61o.CallView {
  const _UndefinedCallEvent$call();
}

class _CallEventImpl extends CallEvent {
  _CallEventImpl({
    required _iaebgj8n.CallEventKind kind,
    _iwu2v61o.CallView? call,
    bool? tellsGone,
    List<int>? gone,
  }) : super._(
         kind: kind,
         call: call,
         tellsGone: tellsGone,
         gone: gone,
       );

  /// Returns a shallow copy of this [CallEvent]
  /// with some or all fields replaced by the given arguments.
  @_isc.useResult
  @override
  CallEvent copyWith({
    _iaebgj8n.CallEventKind? kind,
    _iwu2v61o.CallView? call = const _UndefinedCallEvent$call(),
    Object? tellsGone = _Undefined,
    List<int>? gone = const _isc.$UndefinedList<int>(),
  }) {
    return CallEvent(
      kind: kind ?? this.kind,
      call: call is _isc.UndefinedSentinel ? this.call?.copyWith() : call,
      tellsGone: tellsGone is bool? ? tellsGone : this.tellsGone,
      gone: gone is _isc.UndefinedSentinel
          ? this.gone?.map((e0) => e0).toList()
          : gone,
    );
  }
}
