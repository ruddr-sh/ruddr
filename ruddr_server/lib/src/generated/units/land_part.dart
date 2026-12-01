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
import 'package:ruddr_server/src/generated/protocol.dart' as _i9eg9cwp;
import 'package:serverpod/serverpod.dart' as _is;

/// A part of a project, as the team's settings declare it (S227): the
/// paths that are its, its check, which a land runs once any patch it
/// lands touches one of them, its after-step, which runs once that
/// land landed, and the parts it reads (S280).
abstract class LandPart
    implements _is.SerializableModel, _is.ProtocolSerialization {
  LandPart._({
    required this.name,
    required this.paths,
    this.check,
    this.after,
    this.reads,
  });

  factory LandPart({
    required String name,
    required List<String> paths,
    String? check,
    String? after,
    List<String>? reads,
  }) = _LandPartImpl;

  factory LandPart.fromJson(Map<String, dynamic> jsonSerialization) {
    return LandPart(
      name: jsonSerialization['name'] as String,
      paths: _i9eg9cwp.Protocol().deserialize<List<String>>(
        jsonSerialization['paths'],
      ),
      check: jsonSerialization['check'] as String?,
      after: jsonSerialization['after'] as String?,
      reads: jsonSerialization['reads'] == null
          ? null
          : _i9eg9cwp.Protocol().deserialize<List<String>>(
              jsonSerialization['reads'],
            ),
    );
  }

  String name;

  List<String> paths;

  String? check;

  String? after;

  /// The parts it reads, by their names (S280): a commit touching one of
  /// them that lands while a land of this part checks makes that land
  /// check this part again; null for none, or on a land from before S280.
  List<String>? reads;

  /// Returns a shallow copy of this [LandPart]
  /// with some or all fields replaced by the given arguments.
  @_is.useResult
  LandPart copyWith({
    String? name,
    List<String>? paths,
    String? check,
    String? after,
    List<String>? reads = const _is.$UndefinedList<String>(),
  });
  @override
  Map<String, dynamic> toJson() {
    return {
      '__className__': 'LandPart',
      'name': name,
      'paths': paths.toJson(),
      if (check != null) 'check': check,
      if (after != null) 'after': after,
      if (reads != null) 'reads': reads?.toJson(),
    };
  }

  @override
  Map<String, dynamic> toJsonForProtocol() {
    return {};
  }

  @override
  String toString() {
    return _is.SerializationManager.encode(this);
  }
}

class _Undefined {}

class _LandPartImpl extends LandPart {
  _LandPartImpl({
    required String name,
    required List<String> paths,
    String? check,
    String? after,
    List<String>? reads,
  }) : super._(
         name: name,
         paths: paths,
         check: check,
         after: after,
         reads: reads,
       );

  /// Returns a shallow copy of this [LandPart]
  /// with some or all fields replaced by the given arguments.
  @_is.useResult
  @override
  LandPart copyWith({
    String? name,
    List<String>? paths,
    Object? check = _Undefined,
    Object? after = _Undefined,
    List<String>? reads = const _is.$UndefinedList<String>(),
  }) {
    return LandPart(
      name: name ?? this.name,
      paths: paths ?? this.paths.map((e0) => e0).toList(),
      check: check is String? ? check : this.check,
      after: after is String? ? after : this.after,
      reads: reads is _is.UndefinedSentinel
          ? this.reads?.map((e0) => e0).toList()
          : reads,
    );
  }
}
