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
import '../reviews/review_check_log.dart' as _ixt1gkm5;
import '../reviews/review_check_on_base.dart' as _iwsj0v0h;
import '../reviews/review_check_step.dart' as _iy7i9lms;

/// One check of a PR, opened (S970; design page 149, *A pull request's
/// checks, with their logs*): what's in it, beside its row's name, state,
/// times and page ([ReviewChecksRow]).
abstract class ReviewCheck
    implements _isc.SerializableModel, _isc.ProtocolSerialization {
  ReviewCheck._({
    required this.id,
    this.commit,
    required this.steps,
    required this.log,
    this.summary,
    this.onBase,
  });

  factory ReviewCheck({
    required String id,
    String? commit,
    required List<_iy7i9lms.ReviewCheckStep> steps,
    required _ixt1gkm5.ReviewCheckLog log,
    String? summary,
    _iwsj0v0h.ReviewCheckOnBase? onBase,
  }) = _ReviewCheckImpl;

  factory ReviewCheck.fromJson(Map<String, dynamic> jsonSerialization) {
    return ReviewCheck(
      id: jsonSerialization['id'] as String,
      commit: jsonSerialization['commit'] as String?,
      steps: _iiuo4gst.Protocol().deserialize<List<_iy7i9lms.ReviewCheckStep>>(
        jsonSerialization['steps'],
      ),
      log: _iiuo4gst.Protocol().deserialize<_ixt1gkm5.ReviewCheckLog>(
        jsonSerialization['log'],
      ),
      summary: jsonSerialization['summary'] as String?,
      onBase: jsonSerialization['onBase'] == null
          ? null
          : _iwsj0v0h.ReviewCheckOnBase.fromJson(
              (jsonSerialization['onBase'] as String),
            ),
    );
  }

  /// Its row's ([ReviewChecksRow.id]).
  String id;

  /// The commit it ran on, which the paths in its log are of, whatever was
  /// pushed since; null for a commit status of a commit before the PR's last.
  String? commit;

  /// A job of Actions' steps, in their order: as they go, while it runs.
  /// None for another app's check, nor once GitHub deleted them.
  List<_iy7i9lms.ReviewCheckStep> steps;

  _ixt1gkm5.ReviewCheckLog log;

  /// What another app wrote of it, as Markdown; null where it wrote nothing,
  /// and for a job of Actions.
  String? summary;

  /// For one that failed: how the check of its name stands on the branch the
  /// PR goes into, at the newest commit there whose checks all ended. Null
  /// until that's read, where two checks have its name, as two workflows' jobs
  /// may, and for any other.
  _iwsj0v0h.ReviewCheckOnBase? onBase;

  /// Returns a shallow copy of this [ReviewCheck]
  /// with some or all fields replaced by the given arguments.
  @_isc.useResult
  ReviewCheck copyWith({
    String? id,
    String? commit,
    List<_iy7i9lms.ReviewCheckStep>? steps,
    _ixt1gkm5.ReviewCheckLog? log,
    String? summary,
    _iwsj0v0h.ReviewCheckOnBase? onBase,
  });
  @override
  Map<String, dynamic> toJson() {
    return {
      '__className__': 'ReviewCheck',
      'id': id,
      if (commit != null) 'commit': commit,
      'steps': steps.toJson(valueToJson: (v) => v.toJson()),
      'log': log.toJson(),
      if (summary != null) 'summary': summary,
      if (onBase != null) 'onBase': onBase?.toJson(),
    };
  }

  @override
  Map<String, dynamic> toJsonForProtocol() {
    return {
      '__className__': 'ReviewCheck',
      'id': id,
      if (commit != null) 'commit': commit,
      'steps': steps.toJson(valueToJson: (v) => v.toJsonForProtocol()),
      'log': log.toJsonForProtocol(),
      if (summary != null) 'summary': summary,
      if (onBase != null) 'onBase': onBase?.toJson(),
    };
  }

  @override
  String toString() {
    return _isc.SerializationManager.encode(this);
  }
}

class _Undefined {}

class _ReviewCheckImpl extends ReviewCheck {
  _ReviewCheckImpl({
    required String id,
    String? commit,
    required List<_iy7i9lms.ReviewCheckStep> steps,
    required _ixt1gkm5.ReviewCheckLog log,
    String? summary,
    _iwsj0v0h.ReviewCheckOnBase? onBase,
  }) : super._(
         id: id,
         commit: commit,
         steps: steps,
         log: log,
         summary: summary,
         onBase: onBase,
       );

  /// Returns a shallow copy of this [ReviewCheck]
  /// with some or all fields replaced by the given arguments.
  @_isc.useResult
  @override
  ReviewCheck copyWith({
    String? id,
    Object? commit = _Undefined,
    List<_iy7i9lms.ReviewCheckStep>? steps,
    _ixt1gkm5.ReviewCheckLog? log,
    Object? summary = _Undefined,
    Object? onBase = _Undefined,
  }) {
    return ReviewCheck(
      id: id ?? this.id,
      commit: commit is String? ? commit : this.commit,
      steps: steps ?? this.steps.map((e0) => e0.copyWith()).toList(),
      log: log ?? this.log.copyWith(),
      summary: summary is String? ? summary : this.summary,
      onBase: onBase is _iwsj0v0h.ReviewCheckOnBase? ? onBase : this.onBase,
    );
  }
}
