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

/// A project whose folder is gone from where it was (S837), as you moved,
/// renamed or deleted it by hand.
abstract class ProjectGone
    implements _isc.SerializableModel, _isc.ProtocolSerialization {
  ProjectGone._({
    this.foundAt,
    required this.leavesLink,
  });

  factory ProjectGone({
    String? foundAt,
    required bool leavesLink,
  }) = _ProjectGoneImpl;

  factory ProjectGone.fromJson(Map<String, dynamic> jsonSerialization) {
    return ProjectGone(
      foundAt: jsonSerialization['foundAt'] as String?,
      leavesLink: _isc.BoolJsonExtension.fromJson(
        jsonSerialization['leavesLink'],
      ),
    );
  }

  /// Where the same repository stands now, among the folders New project
  /// offers; null for none found.
  String? foundAt;

  /// Whether a link to its new folder stays at its old place, as a rename
  /// leaves one: false where something new stands there.
  bool leavesLink;

  /// Returns a shallow copy of this [ProjectGone]
  /// with some or all fields replaced by the given arguments.
  @_isc.useResult
  ProjectGone copyWith({
    String? foundAt,
    bool? leavesLink,
  });
  @override
  Map<String, dynamic> toJson() {
    return {
      '__className__': 'ProjectGone',
      if (foundAt != null) 'foundAt': foundAt,
      'leavesLink': leavesLink,
    };
  }

  @override
  Map<String, dynamic> toJsonForProtocol() {
    return {
      '__className__': 'ProjectGone',
      if (foundAt != null) 'foundAt': foundAt,
      'leavesLink': leavesLink,
    };
  }

  @override
  String toString() {
    return _isc.SerializationManager.encode(this);
  }
}

class _Undefined {}

class _ProjectGoneImpl extends ProjectGone {
  _ProjectGoneImpl({
    String? foundAt,
    required bool leavesLink,
  }) : super._(
         foundAt: foundAt,
         leavesLink: leavesLink,
       );

  /// Returns a shallow copy of this [ProjectGone]
  /// with some or all fields replaced by the given arguments.
  @_isc.useResult
  @override
  ProjectGone copyWith({
    Object? foundAt = _Undefined,
    bool? leavesLink,
  }) {
    return ProjectGone(
      foundAt: foundAt is String? ? foundAt : this.foundAt,
      leavesLink: leavesLink ?? this.leavesLink,
    );
  }
}
