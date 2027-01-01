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
import '../reviews/work_waits.dart' as _i1bp5t7n;
import '../units/unit_status.dart' as _ix36hgqv;

/// A unit of a team that hangs from the team's row in a project's work (S1027;
/// review.md, *A team's units hang from its row*): one with something to read.
abstract class WorkUnit
    implements _isc.SerializableModel, _isc.ProtocolSerialization {
  WorkUnit._({
    required this.name,
    required this.title,
    this.memberChatId,
    required this.status,
    this.checks,
    this.runningChecks,
    this.waits,
  });

  factory WorkUnit({
    required String name,
    required String title,
    int? memberChatId,
    required _ix36hgqv.UnitStatus status,
    int? checks,
    int? runningChecks,
    _i1bp5t7n.WorkWaits? waits,
  }) = _WorkUnitImpl;

  factory WorkUnit.fromJson(Map<String, dynamic> jsonSerialization) {
    return WorkUnit(
      name: jsonSerialization['name'] as String,
      title: jsonSerialization['title'] as String,
      memberChatId: jsonSerialization['memberChatId'] as int?,
      status: _ix36hgqv.UnitStatus.fromJson(
        (jsonSerialization['status'] as String),
      ),
      checks: jsonSerialization['checks'] as int?,
      runningChecks: jsonSerialization['runningChecks'] as int?,
      waits: jsonSerialization['waits'] == null
          ? null
          : _i1bp5t7n.WorkWaits.fromJson(
              (jsonSerialization['waits'] as String),
            ),
    );
  }

  /// Its name, as `S131`, and its title.
  String name;

  String title;

  /// The member who builds it; null for one whose chat is gone.
  int? memberChatId;

  /// Where it stands.
  _ix36hgqv.UnitStatus status;

  /// While its checks run on GitHub, how many there are, and how many of them
  /// still run; both null once they ended, and for a check on your computer,
  /// which has no count.
  int? checks;

  int? runningChecks;

  /// Why it waits on you; null for one that doesn't.
  _i1bp5t7n.WorkWaits? waits;

  /// Returns a shallow copy of this [WorkUnit]
  /// with some or all fields replaced by the given arguments.
  @_isc.useResult
  WorkUnit copyWith({
    String? name,
    String? title,
    int? memberChatId,
    _ix36hgqv.UnitStatus? status,
    int? checks,
    int? runningChecks,
    _i1bp5t7n.WorkWaits? waits,
  });
  @override
  Map<String, dynamic> toJson() {
    return {
      '__className__': 'WorkUnit',
      'name': name,
      'title': title,
      if (memberChatId != null) 'memberChatId': memberChatId,
      'status': status.toJson(),
      if (checks != null) 'checks': checks,
      if (runningChecks != null) 'runningChecks': runningChecks,
      if (waits != null) 'waits': waits?.toJson(),
    };
  }

  @override
  Map<String, dynamic> toJsonForProtocol() {
    return {
      '__className__': 'WorkUnit',
      'name': name,
      'title': title,
      if (memberChatId != null) 'memberChatId': memberChatId,
      'status': status.toJson(),
      if (checks != null) 'checks': checks,
      if (runningChecks != null) 'runningChecks': runningChecks,
      if (waits != null) 'waits': waits?.toJson(),
    };
  }

  @override
  String toString() {
    return _isc.SerializationManager.encode(this);
  }
}

class _Undefined {}

class _WorkUnitImpl extends WorkUnit {
  _WorkUnitImpl({
    required String name,
    required String title,
    int? memberChatId,
    required _ix36hgqv.UnitStatus status,
    int? checks,
    int? runningChecks,
    _i1bp5t7n.WorkWaits? waits,
  }) : super._(
         name: name,
         title: title,
         memberChatId: memberChatId,
         status: status,
         checks: checks,
         runningChecks: runningChecks,
         waits: waits,
       );

  /// Returns a shallow copy of this [WorkUnit]
  /// with some or all fields replaced by the given arguments.
  @_isc.useResult
  @override
  WorkUnit copyWith({
    String? name,
    String? title,
    Object? memberChatId = _Undefined,
    _ix36hgqv.UnitStatus? status,
    Object? checks = _Undefined,
    Object? runningChecks = _Undefined,
    Object? waits = _Undefined,
  }) {
    return WorkUnit(
      name: name ?? this.name,
      title: title ?? this.title,
      memberChatId: memberChatId is int? ? memberChatId : this.memberChatId,
      status: status ?? this.status,
      checks: checks is int? ? checks : this.checks,
      runningChecks: runningChecks is int? ? runningChecks : this.runningChecks,
      waits: waits is _i1bp5t7n.WorkWaits? ? waits : this.waits,
    );
  }
}
