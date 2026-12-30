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
import '../github/pull_request_act.dart' as _ihtzq7n1;
import '../github/pull_request_reviewer.dart' as _i5agp4mu;
import '../github/pull_request_state.dart' as _iwe7j8j8;

/// How a pull request stands on GitHub, who's in its review, and what GitHub
/// lets you do to it (S1006; review.md, *A pull request's own actions stand
/// where each shows*): the same in its review ([ReviewEvent.standing]) and in
/// its project's list ([PullRequestRow.standing]).
abstract class PullRequestStanding
    implements _isc.SerializableModel, _isc.ProtocolSerialization {
  PullRequestStanding._({
    required this.state,
    required this.may,
    required this.reviewers,
    this.login,
  });

  factory PullRequestStanding({
    required _iwe7j8j8.PullRequestState state,
    required List<_ihtzq7n1.PullRequestAct> may,
    required List<_i5agp4mu.PullRequestReviewer> reviewers,
    String? login,
  }) = _PullRequestStandingImpl;

  factory PullRequestStanding.fromJson(Map<String, dynamic> jsonSerialization) {
    return PullRequestStanding(
      state: _iwe7j8j8.PullRequestState.fromJson(
        (jsonSerialization['state'] as String),
      ),
      may: _iiuo4gst.Protocol().deserialize<List<_ihtzq7n1.PullRequestAct>>(
        jsonSerialization['may'],
      ),
      reviewers: _iiuo4gst.Protocol()
          .deserialize<List<_i5agp4mu.PullRequestReviewer>>(
            jsonSerialization['reviewers'],
          ),
      login: jsonSerialization['login'] as String?,
    );
  }

  _iwe7j8j8.PullRequestState state;

  /// What GitHub lets you do to it as it stands: what isn't here isn't
  /// offered. An app passes by one it doesn't know.
  List<_ihtzq7n1.PullRequestAct> may;

  /// In the order each came into it, by an ask or a review.
  List<_i5agp4mu.PullRequestReviewer> reviewers;

  /// Your login on GitHub, as whom you do any of it; null while GitHub hadn't
  /// told it.
  String? login;

  /// Returns a shallow copy of this [PullRequestStanding]
  /// with some or all fields replaced by the given arguments.
  @_isc.useResult
  PullRequestStanding copyWith({
    _iwe7j8j8.PullRequestState? state,
    List<_ihtzq7n1.PullRequestAct>? may,
    List<_i5agp4mu.PullRequestReviewer>? reviewers,
    String? login,
  });
  @override
  Map<String, dynamic> toJson() {
    return {
      '__className__': 'PullRequestStanding',
      'state': state.toJson(),
      'may': may.toJson(valueToJson: (v) => v.toJson()),
      'reviewers': reviewers.toJson(valueToJson: (v) => v.toJson()),
      if (login != null) 'login': login,
    };
  }

  @override
  Map<String, dynamic> toJsonForProtocol() {
    return {
      '__className__': 'PullRequestStanding',
      'state': state.toJson(),
      'may': may.toJson(valueToJson: (v) => v.toJson()),
      'reviewers': reviewers.toJson(valueToJson: (v) => v.toJsonForProtocol()),
      if (login != null) 'login': login,
    };
  }

  @override
  String toString() {
    return _isc.SerializationManager.encode(this);
  }
}

class _Undefined {}

class _PullRequestStandingImpl extends PullRequestStanding {
  _PullRequestStandingImpl({
    required _iwe7j8j8.PullRequestState state,
    required List<_ihtzq7n1.PullRequestAct> may,
    required List<_i5agp4mu.PullRequestReviewer> reviewers,
    String? login,
  }) : super._(
         state: state,
         may: may,
         reviewers: reviewers,
         login: login,
       );

  /// Returns a shallow copy of this [PullRequestStanding]
  /// with some or all fields replaced by the given arguments.
  @_isc.useResult
  @override
  PullRequestStanding copyWith({
    _iwe7j8j8.PullRequestState? state,
    List<_ihtzq7n1.PullRequestAct>? may,
    List<_i5agp4mu.PullRequestReviewer>? reviewers,
    Object? login = _Undefined,
  }) {
    return PullRequestStanding(
      state: state ?? this.state,
      may: may ?? this.may.map((e0) => e0).toList(),
      reviewers:
          reviewers ?? this.reviewers.map((e0) => e0.copyWith()).toList(),
      login: login is String? ? login : this.login,
    );
  }
}
