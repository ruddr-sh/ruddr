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
import '../units/land_part.dart' as _i2ra9aj0;

/// Where a land runs, as its call saw the team's settings (S164; S134):
/// the folder it's made from and whose after-land script runs there, the
/// branch it lands on, what it pushes, its check's guard, its after-land
/// script, and the team that lands on a branch of its own in its own
/// worktree, which must be on that branch still once the checks ran.
abstract class LandPlace
    implements _is.SerializableModel, _is.ProtocolSerialization {
  LandPlace._({
    this.project,
    required this.folder,
    required this.branch,
    this.repository,
    required this.push,
    this.guard,
    this.after,
    this.check,
    this.teamCheck,
    this.parts,
    this.team,
    this.named,
  });

  factory LandPlace({
    String? project,
    required String folder,
    required String branch,
    String? repository,
    required List<String> push,
    String? guard,
    String? after,
    String? check,
    bool? teamCheck,
    List<_i2ra9aj0.LandPart>? parts,
    String? team,
    String? named,
  }) = _LandPlaceImpl;

  factory LandPlace.fromJson(Map<String, dynamic> jsonSerialization) {
    return LandPlace(
      project: jsonSerialization['project'] as String?,
      folder: jsonSerialization['folder'] as String,
      branch: jsonSerialization['branch'] as String,
      repository: jsonSerialization['repository'] as String?,
      push: _i9eg9cwp.Protocol().deserialize<List<String>>(
        jsonSerialization['push'],
      ),
      guard: jsonSerialization['guard'] as String?,
      after: jsonSerialization['after'] as String?,
      check: jsonSerialization['check'] as String?,
      teamCheck: jsonSerialization['teamCheck'] == null
          ? null
          : _is.BoolJsonExtension.fromJson(jsonSerialization['teamCheck']),
      parts: jsonSerialization['parts'] == null
          ? null
          : _i9eg9cwp.Protocol().deserialize<List<_i2ra9aj0.LandPart>>(
              jsonSerialization['parts'],
            ),
      team: jsonSerialization['team'] as String?,
      named: jsonSerialization['named'] as String?,
    );
  }

  /// Its project's name; null for none.
  String? project;

  String folder;

  String branch;

  /// The repository it lands in, by its main folder, as [folder]'s
  /// (ReviewWorktrees.repositoryOf; S571): a branch is its repository and
  /// its name together, as a team's in another repository has a main of
  /// its own. Null for a land from before it, whose project stands for
  /// its repository, and for a folder in none.
  String? repository;

  /// The branches it's pushed as; none for no push.
  List<String> push;

  String? guard;

  String? after;

  /// Its project's check, or its team's, run before its parts' (S227).
  String? check;

  /// Whether [check] is its team's own, as its `teams:` line names one
  /// in place of its project's (S582): its whole check, which a checker
  /// takes whatever its patches touch. Null, as false, for its project's,
  /// and for a land from before it.
  bool? teamCheck;

  /// Its project's parts, in the order their checks run (S227); a team on
  /// a branch of its own runs none's after-step.
  List<_i2ra9aj0.LandPart>? parts;

  /// The team's name and its worktree's, as the settings' `teams:` name
  /// them; null for a team on its project's own.
  String? team;

  String? named;

  /// Returns a shallow copy of this [LandPlace]
  /// with some or all fields replaced by the given arguments.
  @_is.useResult
  LandPlace copyWith({
    String? project,
    String? folder,
    String? branch,
    String? repository,
    List<String>? push,
    String? guard,
    String? after,
    String? check,
    bool? teamCheck,
    List<_i2ra9aj0.LandPart>? parts =
        const _is.$UndefinedList<_i2ra9aj0.LandPart>(),
    String? team,
    String? named,
  });
  @override
  Map<String, dynamic> toJson() {
    return {
      '__className__': 'LandPlace',
      if (project != null) 'project': project,
      'folder': folder,
      'branch': branch,
      if (repository != null) 'repository': repository,
      'push': push.toJson(),
      if (guard != null) 'guard': guard,
      if (after != null) 'after': after,
      if (check != null) 'check': check,
      if (teamCheck != null) 'teamCheck': teamCheck,
      if (parts != null) 'parts': parts?.toJson(valueToJson: (v) => v.toJson()),
      if (team != null) 'team': team,
      if (named != null) 'named': named,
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

class _LandPlaceImpl extends LandPlace {
  _LandPlaceImpl({
    String? project,
    required String folder,
    required String branch,
    String? repository,
    required List<String> push,
    String? guard,
    String? after,
    String? check,
    bool? teamCheck,
    List<_i2ra9aj0.LandPart>? parts,
    String? team,
    String? named,
  }) : super._(
         project: project,
         folder: folder,
         branch: branch,
         repository: repository,
         push: push,
         guard: guard,
         after: after,
         check: check,
         teamCheck: teamCheck,
         parts: parts,
         team: team,
         named: named,
       );

  /// Returns a shallow copy of this [LandPlace]
  /// with some or all fields replaced by the given arguments.
  @_is.useResult
  @override
  LandPlace copyWith({
    Object? project = _Undefined,
    String? folder,
    String? branch,
    Object? repository = _Undefined,
    List<String>? push,
    Object? guard = _Undefined,
    Object? after = _Undefined,
    Object? check = _Undefined,
    Object? teamCheck = _Undefined,
    List<_i2ra9aj0.LandPart>? parts =
        const _is.$UndefinedList<_i2ra9aj0.LandPart>(),
    Object? team = _Undefined,
    Object? named = _Undefined,
  }) {
    return LandPlace(
      project: project is String? ? project : this.project,
      folder: folder ?? this.folder,
      branch: branch ?? this.branch,
      repository: repository is String? ? repository : this.repository,
      push: push ?? this.push.map((e0) => e0).toList(),
      guard: guard is String? ? guard : this.guard,
      after: after is String? ? after : this.after,
      check: check is String? ? check : this.check,
      teamCheck: teamCheck is bool? ? teamCheck : this.teamCheck,
      parts: parts is _is.UndefinedSentinel
          ? this.parts?.map((e0) => e0.copyWith()).toList()
          : parts,
      team: team is String? ? team : this.team,
      named: named is String? ? named : this.named,
    );
  }
}
