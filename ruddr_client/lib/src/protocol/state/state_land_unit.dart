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
import '../state/state_item_kind.dart' as _id0ql02t;

/// A unit of a land as its coordinator's state draws it (S367): its name,
/// as `S79`, its title and its kind, a feature or a fix.
abstract class StateLandUnit
    implements _isc.SerializableModel, _isc.ProtocolSerialization {
  StateLandUnit._({
    required this.name,
    required this.title,
    required this.kind,
  });

  factory StateLandUnit({
    required String name,
    required String title,
    required _id0ql02t.StateItemKind kind,
  }) = _StateLandUnitImpl;

  factory StateLandUnit.fromJson(Map<String, dynamic> jsonSerialization) {
    return StateLandUnit(
      name: jsonSerialization['name'] as String,
      title: jsonSerialization['title'] as String,
      kind: _id0ql02t.StateItemKind.fromJson(
        (jsonSerialization['kind'] as String),
      ),
    );
  }

  String name;

  String title;

  _id0ql02t.StateItemKind kind;

  /// Returns a shallow copy of this [StateLandUnit]
  /// with some or all fields replaced by the given arguments.
  @_isc.useResult
  StateLandUnit copyWith({
    String? name,
    String? title,
    _id0ql02t.StateItemKind? kind,
  });
  @override
  Map<String, dynamic> toJson() {
    return {
      '__className__': 'StateLandUnit',
      'name': name,
      'title': title,
      'kind': kind.toJson(),
    };
  }

  @override
  Map<String, dynamic> toJsonForProtocol() {
    return {
      '__className__': 'StateLandUnit',
      'name': name,
      'title': title,
      'kind': kind.toJson(),
    };
  }

  @override
  String toString() {
    return _isc.SerializationManager.encode(this);
  }
}

class _StateLandUnitImpl extends StateLandUnit {
  _StateLandUnitImpl({
    required String name,
    required String title,
    required _id0ql02t.StateItemKind kind,
  }) : super._(
         name: name,
         title: title,
         kind: kind,
       );

  /// Returns a shallow copy of this [StateLandUnit]
  /// with some or all fields replaced by the given arguments.
  @_isc.useResult
  @override
  StateLandUnit copyWith({
    String? name,
    String? title,
    _id0ql02t.StateItemKind? kind,
  }) {
    return StateLandUnit(
      name: name ?? this.name,
      title: title ?? this.title,
      kind: kind ?? this.kind,
    );
  }
}
