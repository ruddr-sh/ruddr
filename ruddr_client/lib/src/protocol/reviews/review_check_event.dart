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
import '../reviews/review_check.dart' as _iyaudzhf;
import '../reviews/review_check_event_kind.dart' as _i1g2b7yv;
import '../reviews/review_check_lines.dart' as _i3pcanea;

/// What `reviews.watchCheck` streams of a check (S970).
abstract class ReviewCheckEvent
    implements _isc.SerializableModel, _isc.ProtocolSerialization {
  ReviewCheckEvent._({
    required this.kind,
    this.check,
    this.lines,
  });

  factory ReviewCheckEvent({
    required _i1g2b7yv.ReviewCheckEventKind kind,
    _iyaudzhf.ReviewCheck? check,
    _i3pcanea.ReviewCheckLines? lines,
  }) = _ReviewCheckEventImpl;

  factory ReviewCheckEvent.fromJson(Map<String, dynamic> jsonSerialization) {
    return ReviewCheckEvent(
      kind: _i1g2b7yv.ReviewCheckEventKind.fromJson(
        (jsonSerialization['kind'] as String),
      ),
      check: jsonSerialization['check'] == null
          ? null
          : _iiuo4gst.Protocol().deserialize<_iyaudzhf.ReviewCheck>(
              jsonSerialization['check'],
            ),
      lines: jsonSerialization['lines'] == null
          ? null
          : _iiuo4gst.Protocol().deserialize<_i3pcanea.ReviewCheckLines>(
              jsonSerialization['lines'],
            ),
    );
  }

  _i1g2b7yv.ReviewCheckEventKind kind;

  /// A `check`'s.
  _iyaudzhf.ReviewCheck? check;

  /// A `check`'s, of one that failed or was cancelled, once, as its log is
  /// first told: the last lines of the step it ended at, else its log's, 200
  /// and 100 KB of them at most.
  _i3pcanea.ReviewCheckLines? lines;

  /// Returns a shallow copy of this [ReviewCheckEvent]
  /// with some or all fields replaced by the given arguments.
  @_isc.useResult
  ReviewCheckEvent copyWith({
    _i1g2b7yv.ReviewCheckEventKind? kind,
    _iyaudzhf.ReviewCheck? check = const _UndefinedReviewCheckEvent$check(),
    _i3pcanea.ReviewCheckLines? lines =
        const _UndefinedReviewCheckEvent$lines(),
  });
  @override
  Map<String, dynamic> toJson() {
    return {
      '__className__': 'ReviewCheckEvent',
      'kind': kind.toJson(),
      if (check != null) 'check': check?.toJson(),
      if (lines != null) 'lines': lines?.toJson(),
    };
  }

  @override
  Map<String, dynamic> toJsonForProtocol() {
    return {
      '__className__': 'ReviewCheckEvent',
      'kind': kind.toJson(),
      if (check != null) 'check': check?.toJsonForProtocol(),
      if (lines != null) 'lines': lines?.toJsonForProtocol(),
    };
  }

  @override
  String toString() {
    return _isc.SerializationManager.encode(this);
  }
}

class _UndefinedReviewCheckEvent$check extends _isc.UndefinedSentinel
    implements _iyaudzhf.ReviewCheck {
  const _UndefinedReviewCheckEvent$check();
}

class _UndefinedReviewCheckEvent$lines extends _isc.UndefinedSentinel
    implements _i3pcanea.ReviewCheckLines {
  const _UndefinedReviewCheckEvent$lines();
}

class _ReviewCheckEventImpl extends ReviewCheckEvent {
  _ReviewCheckEventImpl({
    required _i1g2b7yv.ReviewCheckEventKind kind,
    _iyaudzhf.ReviewCheck? check,
    _i3pcanea.ReviewCheckLines? lines,
  }) : super._(
         kind: kind,
         check: check,
         lines: lines,
       );

  /// Returns a shallow copy of this [ReviewCheckEvent]
  /// with some or all fields replaced by the given arguments.
  @_isc.useResult
  @override
  ReviewCheckEvent copyWith({
    _i1g2b7yv.ReviewCheckEventKind? kind,
    _iyaudzhf.ReviewCheck? check = const _UndefinedReviewCheckEvent$check(),
    _i3pcanea.ReviewCheckLines? lines =
        const _UndefinedReviewCheckEvent$lines(),
  }) {
    return ReviewCheckEvent(
      kind: kind ?? this.kind,
      check: check is _isc.UndefinedSentinel ? this.check?.copyWith() : check,
      lines: lines is _isc.UndefinedSentinel ? this.lines?.copyWith() : lines,
    );
  }
}
