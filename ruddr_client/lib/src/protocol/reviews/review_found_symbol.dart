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
import '../reviews/review_place.dart' as _iramzwx9;

/// A symbol of the repository found by its name (S198; review.md, Round
/// 4, Go to), as its language's server finds it (`workspace/symbol`):
/// Ctrl K's.
abstract class ReviewFoundSymbol
    implements _isc.SerializableModel, _isc.ProtocolSerialization {
  ReviewFoundSymbol._({
    required this.name,
    required this.kind,
    this.container,
    required this.place,
  });

  factory ReviewFoundSymbol({
    required String name,
    required int kind,
    String? container,
    required _iramzwx9.ReviewPlace place,
  }) = _ReviewFoundSymbolImpl;

  factory ReviewFoundSymbol.fromJson(Map<String, dynamic> jsonSerialization) {
    return ReviewFoundSymbol(
      name: jsonSerialization['name'] as String,
      kind: jsonSerialization['kind'] as int,
      container: jsonSerialization['container'] as String?,
      place: _iiuo4gst.Protocol().deserialize<_iramzwx9.ReviewPlace>(
        jsonSerialization['place'],
      ),
    );
  }

  String name;

  /// Its kind, as [ReviewSymbol.kind].
  int kind;

  /// What holds it, as its server names it, as a method's class; none
  /// for one at its file's top.
  String? container;

  /// Where it's declared, as a definition's place, from where its server
  /// says its declaration starts: its doc comment's first line, for
  /// Dart's server, when it has one.
  _iramzwx9.ReviewPlace place;

  /// Returns a shallow copy of this [ReviewFoundSymbol]
  /// with some or all fields replaced by the given arguments.
  @_isc.useResult
  ReviewFoundSymbol copyWith({
    String? name,
    int? kind,
    String? container,
    _iramzwx9.ReviewPlace? place,
  });
  @override
  Map<String, dynamic> toJson() {
    return {
      '__className__': 'ReviewFoundSymbol',
      'name': name,
      'kind': kind,
      if (container != null) 'container': container,
      'place': place.toJson(),
    };
  }

  @override
  Map<String, dynamic> toJsonForProtocol() {
    return {
      '__className__': 'ReviewFoundSymbol',
      'name': name,
      'kind': kind,
      if (container != null) 'container': container,
      'place': place.toJsonForProtocol(),
    };
  }

  @override
  String toString() {
    return _isc.SerializationManager.encode(this);
  }
}

class _Undefined {}

class _ReviewFoundSymbolImpl extends ReviewFoundSymbol {
  _ReviewFoundSymbolImpl({
    required String name,
    required int kind,
    String? container,
    required _iramzwx9.ReviewPlace place,
  }) : super._(
         name: name,
         kind: kind,
         container: container,
         place: place,
       );

  /// Returns a shallow copy of this [ReviewFoundSymbol]
  /// with some or all fields replaced by the given arguments.
  @_isc.useResult
  @override
  ReviewFoundSymbol copyWith({
    String? name,
    int? kind,
    Object? container = _Undefined,
    _iramzwx9.ReviewPlace? place,
  }) {
    return ReviewFoundSymbol(
      name: name ?? this.name,
      kind: kind ?? this.kind,
      container: container is String? ? container : this.container,
      place: place ?? this.place.copyWith(),
    );
  }
}
