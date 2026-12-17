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

/// A model an agent lists (L274; other-agents.md, *Models from the
/// agent*): its name, as a chat's card shows it, and the efforts it takes,
/// in its agent's order, none for a model that takes none, as Claude's
/// Haiku 4.5.
abstract class ListedAgentModel
    implements _isc.SerializableModel, _isc.ProtocolSerialization {
  ListedAgentModel._({
    this.id,
    required this.name,
    required this.efforts,
  });

  factory ListedAgentModel({
    String? id,
    required String name,
    required List<String> efforts,
  }) = _ListedAgentModelImpl;

  factory ListedAgentModel.fromJson(Map<String, dynamic> jsonSerialization) {
    return ListedAgentModel(
      id: jsonSerialization['id'] as String?,
      name: jsonSerialization['name'] as String,
      efforts: _iiuo4gst.Protocol().deserialize<List<String>>(
        jsonSerialization['efforts'],
      ),
    );
  }

  String name;

  List<String> efforts;

  /// Its id, as its agent lists it, which a pick of it carries (L428).
  /// Null from a server before L428, whose app picks it by [name].
  String? id;

  /// Returns a shallow copy of this [ListedAgentModel]
  /// with some or all fields replaced by the given arguments.
  @_isc.useResult
  ListedAgentModel copyWith({
    String? id,
    String? name,
    List<String>? efforts,
  });
  @override
  Map<String, dynamic> toJson() {
    return {
      '__className__': 'ListedAgentModel',
      if (id != null) 'id': id,
      'name': name,
      'efforts': efforts.toJson(),
    };
  }

  @override
  Map<String, dynamic> toJsonForProtocol() {
    return {
      '__className__': 'ListedAgentModel',
      if (id != null) 'id': id,
      'name': name,
      'efforts': efforts.toJson(),
    };
  }

  @override
  String toString() {
    return _isc.SerializationManager.encode(this);
  }
}

class _Undefined {}

class _ListedAgentModelImpl extends ListedAgentModel {
  _ListedAgentModelImpl({
    String? id,
    required String name,
    required List<String> efforts,
  }) : super._(
         id: id,
         name: name,
         efforts: efforts,
       );

  /// Returns a shallow copy of this [ListedAgentModel]
  /// with some or all fields replaced by the given arguments.
  @_isc.useResult
  @override
  ListedAgentModel copyWith({
    Object? id = _Undefined,
    String? name,
    List<String>? efforts,
  }) {
    return ListedAgentModel(
      id: id is String? ? id : this.id,
      name: name ?? this.name,
      efforts: efforts ?? this.efforts.map((e0) => e0).toList(),
    );
  }
}
