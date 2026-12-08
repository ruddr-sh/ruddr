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
import '../terminals/chat_terminal.dart' as _i36c31m1;
import '../terminals/terminals_event_kind.dart' as _itmx3kgp;

/// What `terminals.watch` streams of a chat's terminals, and
/// `terminals.watchProject` of a project's (S378; SPEC §12.1): all of
/// them as hc reports them first, then all of them again each time that
/// changes.
abstract class TerminalsEvent
    implements _isc.SerializableModel, _isc.ProtocolSerialization {
  TerminalsEvent._({
    required this.kind,
    this.terminals,
  });

  factory TerminalsEvent({
    required _itmx3kgp.TerminalsEventKind kind,
    List<_i36c31m1.ChatTerminal>? terminals,
  }) = _TerminalsEventImpl;

  factory TerminalsEvent.fromJson(Map<String, dynamic> jsonSerialization) {
    return TerminalsEvent(
      kind: _itmx3kgp.TerminalsEventKind.fromJson(
        (jsonSerialization['kind'] as String),
      ),
      terminals: jsonSerialization['terminals'] == null
          ? null
          : _iiuo4gst.Protocol().deserialize<List<_i36c31m1.ChatTerminal>>(
              jsonSerialization['terminals'],
            ),
    );
  }

  _itmx3kgp.TerminalsEventKind kind;

  /// A snapshot's and a change's: the terminals, by chat, each chat's
  /// oldest first. A chat with none has none listed.
  List<_i36c31m1.ChatTerminal>? terminals;

  /// Returns a shallow copy of this [TerminalsEvent]
  /// with some or all fields replaced by the given arguments.
  @_isc.useResult
  TerminalsEvent copyWith({
    _itmx3kgp.TerminalsEventKind? kind,
    List<_i36c31m1.ChatTerminal>? terminals =
        const _isc.$UndefinedList<_i36c31m1.ChatTerminal>(),
  });
  @override
  Map<String, dynamic> toJson() {
    return {
      '__className__': 'TerminalsEvent',
      'kind': kind.toJson(),
      if (terminals != null)
        'terminals': terminals?.toJson(valueToJson: (v) => v.toJson()),
    };
  }

  @override
  Map<String, dynamic> toJsonForProtocol() {
    return {
      '__className__': 'TerminalsEvent',
      'kind': kind.toJson(),
      if (terminals != null)
        'terminals': terminals?.toJson(
          valueToJson: (v) => v.toJsonForProtocol(),
        ),
    };
  }

  @override
  String toString() {
    return _isc.SerializationManager.encode(this);
  }
}

class _TerminalsEventImpl extends TerminalsEvent {
  _TerminalsEventImpl({
    required _itmx3kgp.TerminalsEventKind kind,
    List<_i36c31m1.ChatTerminal>? terminals,
  }) : super._(
         kind: kind,
         terminals: terminals,
       );

  /// Returns a shallow copy of this [TerminalsEvent]
  /// with some or all fields replaced by the given arguments.
  @_isc.useResult
  @override
  TerminalsEvent copyWith({
    _itmx3kgp.TerminalsEventKind? kind,
    List<_i36c31m1.ChatTerminal>? terminals =
        const _isc.$UndefinedList<_i36c31m1.ChatTerminal>(),
  }) {
    return TerminalsEvent(
      kind: kind ?? this.kind,
      terminals: terminals is _isc.UndefinedSentinel
          ? this.terminals?.map((e0) => e0.copyWith()).toList()
          : terminals,
    );
  }
}
