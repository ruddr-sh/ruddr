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
import '../agents/chat_shortcuts.dart' as _iaszjh09;
import '../agents/shortcuts_event_kind.dart' as _iyekithp;

/// What `agents.watchShortcuts` and `agents.watchShortcutsFor` stream of a
/// box's lists (S230; shortcuts.md; SPEC §12.1): the kept answer first,
/// when there is one, then the agent's own, asked anew, each its whole
/// lists.
abstract class ShortcutsEvent
    implements _isc.SerializableModel, _isc.ProtocolSerialization {
  ShortcutsEvent._({
    required this.kind,
    this.shortcuts,
  });

  factory ShortcutsEvent({
    required _iyekithp.ShortcutsEventKind kind,
    _iaszjh09.ChatShortcuts? shortcuts,
  }) = _ShortcutsEventImpl;

  factory ShortcutsEvent.fromJson(Map<String, dynamic> jsonSerialization) {
    return ShortcutsEvent(
      kind: _iyekithp.ShortcutsEventKind.fromJson(
        (jsonSerialization['kind'] as String),
      ),
      shortcuts: jsonSerialization['shortcuts'] == null
          ? null
          : _iiuo4gst.Protocol().deserialize<_iaszjh09.ChatShortcuts>(
              jsonSerialization['shortcuts'],
            ),
    );
  }

  _iyekithp.ShortcutsEventKind kind;

  /// A lists event's: the skills and commands the box lists, and the
  /// commands its agent's terminal keeps.
  _iaszjh09.ChatShortcuts? shortcuts;

  /// Returns a shallow copy of this [ShortcutsEvent]
  /// with some or all fields replaced by the given arguments.
  @_isc.useResult
  ShortcutsEvent copyWith({
    _iyekithp.ShortcutsEventKind? kind,
    _iaszjh09.ChatShortcuts? shortcuts =
        const _UndefinedShortcutsEvent$shortcuts(),
  });
  @override
  Map<String, dynamic> toJson() {
    return {
      '__className__': 'ShortcutsEvent',
      'kind': kind.toJson(),
      if (shortcuts != null) 'shortcuts': shortcuts?.toJson(),
    };
  }

  @override
  Map<String, dynamic> toJsonForProtocol() {
    return {
      '__className__': 'ShortcutsEvent',
      'kind': kind.toJson(),
      if (shortcuts != null) 'shortcuts': shortcuts?.toJsonForProtocol(),
    };
  }

  @override
  String toString() {
    return _isc.SerializationManager.encode(this);
  }
}

class _UndefinedShortcutsEvent$shortcuts extends _isc.UndefinedSentinel
    implements _iaszjh09.ChatShortcuts {
  const _UndefinedShortcutsEvent$shortcuts();
}

class _ShortcutsEventImpl extends ShortcutsEvent {
  _ShortcutsEventImpl({
    required _iyekithp.ShortcutsEventKind kind,
    _iaszjh09.ChatShortcuts? shortcuts,
  }) : super._(
         kind: kind,
         shortcuts: shortcuts,
       );

  /// Returns a shallow copy of this [ShortcutsEvent]
  /// with some or all fields replaced by the given arguments.
  @_isc.useResult
  @override
  ShortcutsEvent copyWith({
    _iyekithp.ShortcutsEventKind? kind,
    _iaszjh09.ChatShortcuts? shortcuts =
        const _UndefinedShortcutsEvent$shortcuts(),
  }) {
    return ShortcutsEvent(
      kind: kind ?? this.kind,
      shortcuts: shortcuts is _isc.UndefinedSentinel
          ? this.shortcuts?.copyWith()
          : shortcuts,
    );
  }
}
