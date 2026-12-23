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
import '../pairing/paired_phone.dart' as _i0a17xh5;
import '../pairing/paired_phones_event_kind.dart' as _igunc25e;

/// The one envelope of `pairing.phones` (S574; SPEC §12.1), the stream Pair
/// a phone's panel holds while it's open on your desktop.
abstract class PairedPhonesEvent
    implements _isc.SerializableModel, _isc.ProtocolSerialization {
  PairedPhonesEvent._({
    required this.kind,
    this.phones,
  });

  factory PairedPhonesEvent({
    required _igunc25e.PairedPhonesEventKind kind,
    List<_i0a17xh5.PairedPhone>? phones,
  }) = _PairedPhonesEventImpl;

  factory PairedPhonesEvent.fromJson(Map<String, dynamic> jsonSerialization) {
    return PairedPhonesEvent(
      kind: _igunc25e.PairedPhonesEventKind.fromJson(
        (jsonSerialization['kind'] as String),
      ),
      phones: jsonSerialization['phones'] == null
          ? null
          : _iiuo4gst.Protocol().deserialize<List<_i0a17xh5.PairedPhone>>(
              jsonSerialization['phones'],
            ),
    );
  }

  _igunc25e.PairedPhonesEventKind kind;

  /// Every phone paired now, in the order they paired: with `phones`.
  List<_i0a17xh5.PairedPhone>? phones;

  /// Returns a shallow copy of this [PairedPhonesEvent]
  /// with some or all fields replaced by the given arguments.
  @_isc.useResult
  PairedPhonesEvent copyWith({
    _igunc25e.PairedPhonesEventKind? kind,
    List<_i0a17xh5.PairedPhone>? phones =
        const _isc.$UndefinedList<_i0a17xh5.PairedPhone>(),
  });
  @override
  Map<String, dynamic> toJson() {
    return {
      '__className__': 'PairedPhonesEvent',
      'kind': kind.toJson(),
      if (phones != null)
        'phones': phones?.toJson(valueToJson: (v) => v.toJson()),
    };
  }

  @override
  Map<String, dynamic> toJsonForProtocol() {
    return {
      '__className__': 'PairedPhonesEvent',
      'kind': kind.toJson(),
      if (phones != null)
        'phones': phones?.toJson(valueToJson: (v) => v.toJsonForProtocol()),
    };
  }

  @override
  String toString() {
    return _isc.SerializationManager.encode(this);
  }
}

class _PairedPhonesEventImpl extends PairedPhonesEvent {
  _PairedPhonesEventImpl({
    required _igunc25e.PairedPhonesEventKind kind,
    List<_i0a17xh5.PairedPhone>? phones,
  }) : super._(
         kind: kind,
         phones: phones,
       );

  /// Returns a shallow copy of this [PairedPhonesEvent]
  /// with some or all fields replaced by the given arguments.
  @_isc.useResult
  @override
  PairedPhonesEvent copyWith({
    _igunc25e.PairedPhonesEventKind? kind,
    List<_i0a17xh5.PairedPhone>? phones =
        const _isc.$UndefinedList<_i0a17xh5.PairedPhone>(),
  }) {
    return PairedPhonesEvent(
      kind: kind ?? this.kind,
      phones: phones is _isc.UndefinedSentinel
          ? this.phones?.map((e0) => e0.copyWith()).toList()
          : phones,
    );
  }
}
