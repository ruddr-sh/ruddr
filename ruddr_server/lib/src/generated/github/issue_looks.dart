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
import 'package:serverpod/serverpod.dart' as _is;

/// Your last look at each tab of a project's Issues view, the owner's,
/// shared by all their devices: the latest [IssueRow.othersAt] you were
/// shown there. A row whose `othersAt` is later is new to you in that tab.
/// Kept with the copy, per repository: two projects on one repository show
/// the same New. The first watch of a repository sets each to the latest
/// it holds, so no list starts with every issue new.
abstract class IssueLooks
    implements _is.SerializableModel, _is.ProtocolSerialization {
  IssueLooks._({
    this.yours,
    this.collaborators,
    this.community,
  });

  factory IssueLooks({
    DateTime? yours,
    DateTime? collaborators,
    DateTime? community,
  }) = _IssueLooksImpl;

  factory IssueLooks.fromJson(Map<String, dynamic> jsonSerialization) {
    return IssueLooks(
      yours: jsonSerialization['yours'] == null
          ? null
          : _is.DateTimeJsonExtension.fromJson(jsonSerialization['yours']),
      collaborators: jsonSerialization['collaborators'] == null
          ? null
          : _is.DateTimeJsonExtension.fromJson(
              jsonSerialization['collaborators'],
            ),
      community: jsonSerialization['community'] == null
          ? null
          : _is.DateTimeJsonExtension.fromJson(jsonSerialization['community']),
    );
  }

  DateTime? yours;

  DateTime? collaborators;

  DateTime? community;

  /// Returns a shallow copy of this [IssueLooks]
  /// with some or all fields replaced by the given arguments.
  @_is.useResult
  IssueLooks copyWith({
    DateTime? yours = const _is.$UndefinedDateTime(),
    DateTime? collaborators = const _is.$UndefinedDateTime(),
    DateTime? community = const _is.$UndefinedDateTime(),
  });
  @override
  Map<String, dynamic> toJson() {
    return {
      '__className__': 'IssueLooks',
      if (yours != null) 'yours': yours?.toJson(),
      if (collaborators != null) 'collaborators': collaborators?.toJson(),
      if (community != null) 'community': community?.toJson(),
    };
  }

  @override
  Map<String, dynamic> toJsonForProtocol() {
    return {
      '__className__': 'IssueLooks',
      if (yours != null) 'yours': yours?.toJson(),
      if (collaborators != null) 'collaborators': collaborators?.toJson(),
      if (community != null) 'community': community?.toJson(),
    };
  }

  @override
  String toString() {
    return _is.SerializationManager.encode(this);
  }
}

class _IssueLooksImpl extends IssueLooks {
  _IssueLooksImpl({
    DateTime? yours,
    DateTime? collaborators,
    DateTime? community,
  }) : super._(
         yours: yours,
         collaborators: collaborators,
         community: community,
       );

  /// Returns a shallow copy of this [IssueLooks]
  /// with some or all fields replaced by the given arguments.
  @_is.useResult
  @override
  IssueLooks copyWith({
    DateTime? yours = const _is.$UndefinedDateTime(),
    DateTime? collaborators = const _is.$UndefinedDateTime(),
    DateTime? community = const _is.$UndefinedDateTime(),
  }) {
    return IssueLooks(
      yours: yours is _is.UndefinedSentinel ? this.yours : yours,
      collaborators: collaborators is _is.UndefinedSentinel
          ? this.collaborators
          : collaborators,
      community: community is _is.UndefinedSentinel
          ? this.community
          : community,
    );
  }
}
