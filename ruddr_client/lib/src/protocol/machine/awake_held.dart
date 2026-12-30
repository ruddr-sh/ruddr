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
import 'package:serverpod_client/serverpod_client.dart' as _isc;

/// What this computer's app says of its hold (S892; machine.awakeHeld), on
/// Windows, where the app is the one that keeps it awake: one at once, and
/// one at each change. Its stream's end lets go.
abstract class AwakeHeld
    implements _isc.SerializableModel, _isc.ProtocolSerialization {
  AwakeHeld._({
    required this.held,
    required this.onBattery,
  });

  factory AwakeHeld({
    required bool held,
    required bool onBattery,
  }) = _AwakeHeldImpl;

  factory AwakeHeld.fromJson(Map<String, dynamic> jsonSerialization) {
    return AwakeHeld(
      held: _isc.BoolJsonExtension.fromJson(jsonSerialization['held']),
      onBattery: _isc.BoolJsonExtension.fromJson(
        jsonSerialization['onBattery'],
      ),
    );
  }

  /// Whether it holds the computer awake now.
  bool held;

  /// Whether the computer runs on its battery, where nothing holds it.
  bool onBattery;

  /// Returns a shallow copy of this [AwakeHeld]
  /// with some or all fields replaced by the given arguments.
  @_isc.useResult
  AwakeHeld copyWith({
    bool? held,
    bool? onBattery,
  });
  @override
  Map<String, dynamic> toJson() {
    return {
      '__className__': 'AwakeHeld',
      'held': held,
      'onBattery': onBattery,
    };
  }

  @override
  Map<String, dynamic> toJsonForProtocol() {
    return {
      '__className__': 'AwakeHeld',
      'held': held,
      'onBattery': onBattery,
    };
  }

  @override
  String toString() {
    return _isc.SerializationManager.encode(this);
  }
}

class _AwakeHeldImpl extends AwakeHeld {
  _AwakeHeldImpl({
    required bool held,
    required bool onBattery,
  }) : super._(
         held: held,
         onBattery: onBattery,
       );

  /// Returns a shallow copy of this [AwakeHeld]
  /// with some or all fields replaced by the given arguments.
  @_isc.useResult
  @override
  AwakeHeld copyWith({
    bool? held,
    bool? onBattery,
  }) {
    return AwakeHeld(
      held: held ?? this.held,
      onBattery: onBattery ?? this.onBattery,
    );
  }
}
