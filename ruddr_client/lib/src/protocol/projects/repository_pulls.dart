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

/// How many PRs a repository has open (S673), as the door shows each of
/// its two.
abstract class RepositoryPulls
    implements _isc.SerializableModel, _isc.ProtocolSerialization {
  RepositoryPulls._({
    required this.repository,
    this.open,
  });

  factory RepositoryPulls({
    required String repository,
    int? open,
  }) = _RepositoryPullsImpl;

  factory RepositoryPulls.fromJson(Map<String, dynamic> jsonSerialization) {
    return RepositoryPulls(
      repository: jsonSerialization['repository'] as String,
      open: jsonSerialization['open'] as int?,
    );
  }

  /// The repository, as `owner/name`.
  String repository;

  /// How many PRs it has open; null when GitHub can't say now.
  int? open;

  /// Returns a shallow copy of this [RepositoryPulls]
  /// with some or all fields replaced by the given arguments.
  @_isc.useResult
  RepositoryPulls copyWith({
    String? repository,
    int? open,
  });
  @override
  Map<String, dynamic> toJson() {
    return {
      '__className__': 'RepositoryPulls',
      'repository': repository,
      if (open != null) 'open': open,
    };
  }

  @override
  Map<String, dynamic> toJsonForProtocol() {
    return {
      '__className__': 'RepositoryPulls',
      'repository': repository,
      if (open != null) 'open': open,
    };
  }

  @override
  String toString() {
    return _isc.SerializationManager.encode(this);
  }
}

class _Undefined {}

class _RepositoryPullsImpl extends RepositoryPulls {
  _RepositoryPullsImpl({
    required String repository,
    int? open,
  }) : super._(
         repository: repository,
         open: open,
       );

  /// Returns a shallow copy of this [RepositoryPulls]
  /// with some or all fields replaced by the given arguments.
  @_isc.useResult
  @override
  RepositoryPulls copyWith({
    String? repository,
    Object? open = _Undefined,
  }) {
    return RepositoryPulls(
      repository: repository ?? this.repository,
      open: open is int? ? open : this.open,
    );
  }
}
