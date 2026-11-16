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
import '../reviews/review_code.dart' as _iunitmmt;
import '../reviews/review_event_kind.dart' as _isi8meq7;
import '../reviews/review_state.dart' as _in6lh1ju;
import '../reviews/review_view.dart' as _ir7wrehd;

/// What `reviews.get` streams of a review (S115).
abstract class ReviewEvent
    implements _is.SerializableModel, _is.ProtocolSerialization {
  ReviewEvent._({
    required this.kind,
    this.view,
    this.state,
    this.code,
  });

  factory ReviewEvent({
    required _isi8meq7.ReviewEventKind kind,
    _ir7wrehd.ReviewView? view,
    _in6lh1ju.ReviewState? state,
    _iunitmmt.ReviewCode? code,
  }) = _ReviewEventImpl;

  factory ReviewEvent.fromJson(Map<String, dynamic> jsonSerialization) {
    return ReviewEvent(
      kind: _isi8meq7.ReviewEventKind.fromJson(
        (jsonSerialization['kind'] as String),
      ),
      view: jsonSerialization['view'] == null
          ? null
          : _i9eg9cwp.Protocol().deserialize<_ir7wrehd.ReviewView>(
              jsonSerialization['view'],
            ),
      state: jsonSerialization['state'] == null
          ? null
          : _i9eg9cwp.Protocol().deserialize<_in6lh1ju.ReviewState>(
              jsonSerialization['state'],
            ),
      code: jsonSerialization['code'] == null
          ? null
          : _i9eg9cwp.Protocol().deserialize<_iunitmmt.ReviewCode>(
              jsonSerialization['code'],
            ),
    );
  }

  _isi8meq7.ReviewEventKind kind;

  /// A snapshot's and a new head's.
  _ir7wrehd.ReviewView? view;

  /// A snapshot's, a new head's and a state's.
  _in6lh1ju.ReviewState? state;

  /// A file's code (S116).
  _iunitmmt.ReviewCode? code;

  /// Returns a shallow copy of this [ReviewEvent]
  /// with some or all fields replaced by the given arguments.
  @_is.useResult
  ReviewEvent copyWith({
    _isi8meq7.ReviewEventKind? kind,
    _ir7wrehd.ReviewView? view = const _UndefinedReviewEvent$view(),
    _in6lh1ju.ReviewState? state = const _UndefinedReviewEvent$state(),
    _iunitmmt.ReviewCode? code = const _UndefinedReviewEvent$code(),
  });
  @override
  Map<String, dynamic> toJson() {
    return {
      '__className__': 'ReviewEvent',
      'kind': kind.toJson(),
      if (view != null) 'view': view?.toJson(),
      if (state != null) 'state': state?.toJson(),
      if (code != null) 'code': code?.toJson(),
    };
  }

  @override
  Map<String, dynamic> toJsonForProtocol() {
    return {
      '__className__': 'ReviewEvent',
      'kind': kind.toJson(),
      if (view != null) 'view': view?.toJsonForProtocol(),
      if (state != null) 'state': state?.toJsonForProtocol(),
      if (code != null) 'code': code?.toJsonForProtocol(),
    };
  }

  @override
  String toString() {
    return _is.SerializationManager.encode(this);
  }
}

class _UndefinedReviewEvent$view extends _is.UndefinedSentinel
    implements _ir7wrehd.ReviewView {
  const _UndefinedReviewEvent$view();
}

class _UndefinedReviewEvent$state extends _is.UndefinedSentinel
    implements _in6lh1ju.ReviewState {
  const _UndefinedReviewEvent$state();
}

class _UndefinedReviewEvent$code extends _is.UndefinedSentinel
    implements _iunitmmt.ReviewCode {
  const _UndefinedReviewEvent$code();
}

class _ReviewEventImpl extends ReviewEvent {
  _ReviewEventImpl({
    required _isi8meq7.ReviewEventKind kind,
    _ir7wrehd.ReviewView? view,
    _in6lh1ju.ReviewState? state,
    _iunitmmt.ReviewCode? code,
  }) : super._(
         kind: kind,
         view: view,
         state: state,
         code: code,
       );

  /// Returns a shallow copy of this [ReviewEvent]
  /// with some or all fields replaced by the given arguments.
  @_is.useResult
  @override
  ReviewEvent copyWith({
    _isi8meq7.ReviewEventKind? kind,
    _ir7wrehd.ReviewView? view = const _UndefinedReviewEvent$view(),
    _in6lh1ju.ReviewState? state = const _UndefinedReviewEvent$state(),
    _iunitmmt.ReviewCode? code = const _UndefinedReviewEvent$code(),
  }) {
    return ReviewEvent(
      kind: kind ?? this.kind,
      view: view is _is.UndefinedSentinel ? this.view?.copyWith() : view,
      state: state is _is.UndefinedSentinel ? this.state?.copyWith() : state,
      code: code is _is.UndefinedSentinel ? this.code?.copyWith() : code,
    );
  }
}
