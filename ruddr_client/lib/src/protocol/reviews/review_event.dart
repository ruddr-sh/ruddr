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
import '../github/pull_request_issue.dart' as _im3ldyap;
import '../github/pull_request_standing.dart' as _iu80udo2;
import '../reviews/review_checks.dart' as _i8hn4phy;
import '../reviews/review_checks_move.dart' as _iwqjnxhr;
import '../reviews/review_code.dart' as _iunitmmt;
import '../reviews/review_coming.dart' as _ievfj597;
import '../reviews/review_event_kind.dart' as _isi8meq7;
import '../reviews/review_github.dart' as _i297h423;
import '../reviews/review_state.dart' as _in6lh1ju;
import '../reviews/review_state_move.dart' as _in19jhtl;
import '../reviews/review_view.dart' as _ir7wrehd;
import '../reviews/review_view_move.dart' as _iy1glb7i;

/// What `reviews.get` streams of a review (S115).
abstract class ReviewEvent
    implements _isc.SerializableModel, _isc.ProtocolSerialization {
  ReviewEvent._({
    required this.kind,
    this.view,
    this.state,
    this.move,
    this.viewMove,
    this.code,
    this.github,
    this.checks,
    this.checksMove,
    this.coming,
    this.closes,
    this.closesElsewhere,
    this.standing,
  });

  factory ReviewEvent({
    required _isi8meq7.ReviewEventKind kind,
    _ir7wrehd.ReviewView? view,
    _in6lh1ju.ReviewState? state,
    _in19jhtl.ReviewStateMove? move,
    _iy1glb7i.ReviewViewMove? viewMove,
    _iunitmmt.ReviewCode? code,
    _i297h423.ReviewGitHub? github,
    _i8hn4phy.ReviewChecks? checks,
    _iwqjnxhr.ReviewChecksMove? checksMove,
    _ievfj597.ReviewComing? coming,
    List<_im3ldyap.PullRequestIssue>? closes,
    List<_im3ldyap.PullRequestIssue>? closesElsewhere,
    _iu80udo2.PullRequestStanding? standing,
  }) = _ReviewEventImpl;

  factory ReviewEvent.fromJson(Map<String, dynamic> jsonSerialization) {
    return ReviewEvent(
      kind: _isi8meq7.ReviewEventKind.fromJson(
        (jsonSerialization['kind'] as String),
      ),
      view: jsonSerialization['view'] == null
          ? null
          : _iiuo4gst.Protocol().deserialize<_ir7wrehd.ReviewView>(
              jsonSerialization['view'],
            ),
      state: jsonSerialization['state'] == null
          ? null
          : _iiuo4gst.Protocol().deserialize<_in6lh1ju.ReviewState>(
              jsonSerialization['state'],
            ),
      move: jsonSerialization['move'] == null
          ? null
          : _iiuo4gst.Protocol().deserialize<_in19jhtl.ReviewStateMove>(
              jsonSerialization['move'],
            ),
      viewMove: jsonSerialization['viewMove'] == null
          ? null
          : _iiuo4gst.Protocol().deserialize<_iy1glb7i.ReviewViewMove>(
              jsonSerialization['viewMove'],
            ),
      code: jsonSerialization['code'] == null
          ? null
          : _iiuo4gst.Protocol().deserialize<_iunitmmt.ReviewCode>(
              jsonSerialization['code'],
            ),
      github: jsonSerialization['github'] == null
          ? null
          : _iiuo4gst.Protocol().deserialize<_i297h423.ReviewGitHub>(
              jsonSerialization['github'],
            ),
      checks: jsonSerialization['checks'] == null
          ? null
          : _iiuo4gst.Protocol().deserialize<_i8hn4phy.ReviewChecks>(
              jsonSerialization['checks'],
            ),
      checksMove: jsonSerialization['checksMove'] == null
          ? null
          : _iiuo4gst.Protocol().deserialize<_iwqjnxhr.ReviewChecksMove>(
              jsonSerialization['checksMove'],
            ),
      coming: jsonSerialization['coming'] == null
          ? null
          : _iiuo4gst.Protocol().deserialize<_ievfj597.ReviewComing>(
              jsonSerialization['coming'],
            ),
      closes: jsonSerialization['closes'] == null
          ? null
          : _iiuo4gst.Protocol().deserialize<List<_im3ldyap.PullRequestIssue>>(
              jsonSerialization['closes'],
            ),
      closesElsewhere: jsonSerialization['closesElsewhere'] == null
          ? null
          : _iiuo4gst.Protocol().deserialize<List<_im3ldyap.PullRequestIssue>>(
              jsonSerialization['closesElsewhere'],
            ),
      standing: jsonSerialization['standing'] == null
          ? null
          : _iiuo4gst.Protocol().deserialize<_iu80udo2.PullRequestStanding>(
              jsonSerialization['standing'],
            ),
    );
  }

  _isi8meq7.ReviewEventKind kind;

  /// A snapshot's and a new head's.
  _ir7wrehd.ReviewView? view;

  /// A snapshot's, a new head's and a state's.
  _in6lh1ju.ReviewState? state;

  /// A move's (S626): what moved of its state since the one told before;
  /// a moved head's (S665), over its view's new rows.
  _in19jhtl.ReviewStateMove? move;

  /// A moved head's (S665): what moved of its view since the one told
  /// before.
  _iy1glb7i.ReviewViewMove? viewMove;

  /// A file's code (S116).
  _iunitmmt.ReviewCode? code;

  /// A PR's own parts (S258): a snapshot's, as last read, and a GitHub
  /// event's, read again.
  _i297h423.ReviewGitHub? github;

  /// A PR's checks (S698): a snapshot's, as last read, null before a read,
  /// and a `checks` event's, whole.
  _i8hn4phy.ReviewChecks? checks;

  /// What moved of them: a `checksMoved` event's (S698).
  _iwqjnxhr.ReviewChecksMove? checksMove;

  /// How far its code came: a `coming` event's (S875).
  _ievfj597.ReviewComing? coming;

  /// The issues a PR closes (S980), as GitHub lists them and as its row in
  /// Pull requests has them ([PullRequestRow.closes]): a snapshot's, as last
  /// known, and a `closes` event's, whole. One not read yet isn't in it, and
  /// comes as it is. Null reads as none: before they're known, for a review of
  /// no PR, for a closed one, and from a server before S980.
  List<_im3ldyap.PullRequestIssue>? closes;

  /// Those of another repository that it closes (S1027), each with its
  /// `repository`, as [closes] has its own: apart from them, as an app before
  /// S1027 opens each of those in the review's project.
  List<_im3ldyap.PullRequestIssue>? closesElsewhere;

  /// How its PR stands on GitHub (S1006): a snapshot's, as last known, a
  /// closed review's among them, and a `standing` event's, whole. Null before
  /// it's read, for a review of no PR, and from a server before S1006.
  _iu80udo2.PullRequestStanding? standing;

  /// Returns a shallow copy of this [ReviewEvent]
  /// with some or all fields replaced by the given arguments.
  @_isc.useResult
  ReviewEvent copyWith({
    _isi8meq7.ReviewEventKind? kind,
    _ir7wrehd.ReviewView? view = const _UndefinedReviewEvent$view(),
    _in6lh1ju.ReviewState? state = const _UndefinedReviewEvent$state(),
    _in19jhtl.ReviewStateMove? move = const _UndefinedReviewEvent$move(),
    _iy1glb7i.ReviewViewMove? viewMove = const _UndefinedReviewEvent$viewMove(),
    _iunitmmt.ReviewCode? code = const _UndefinedReviewEvent$code(),
    _i297h423.ReviewGitHub? github = const _UndefinedReviewEvent$github(),
    _i8hn4phy.ReviewChecks? checks = const _UndefinedReviewEvent$checks(),
    _iwqjnxhr.ReviewChecksMove? checksMove =
        const _UndefinedReviewEvent$checksMove(),
    _ievfj597.ReviewComing? coming = const _UndefinedReviewEvent$coming(),
    List<_im3ldyap.PullRequestIssue>? closes =
        const _isc.$UndefinedList<_im3ldyap.PullRequestIssue>(),
    List<_im3ldyap.PullRequestIssue>? closesElsewhere =
        const _isc.$UndefinedList<_im3ldyap.PullRequestIssue>(),
    _iu80udo2.PullRequestStanding? standing =
        const _UndefinedReviewEvent$standing(),
  });
  @override
  Map<String, dynamic> toJson() {
    return {
      '__className__': 'ReviewEvent',
      'kind': kind.toJson(),
      if (view != null) 'view': view?.toJson(),
      if (state != null) 'state': state?.toJson(),
      if (move != null) 'move': move?.toJson(),
      if (viewMove != null) 'viewMove': viewMove?.toJson(),
      if (code != null) 'code': code?.toJson(),
      if (github != null) 'github': github?.toJson(),
      if (checks != null) 'checks': checks?.toJson(),
      if (checksMove != null) 'checksMove': checksMove?.toJson(),
      if (coming != null) 'coming': coming?.toJson(),
      if (closes != null)
        'closes': closes?.toJson(valueToJson: (v) => v.toJson()),
      if (closesElsewhere != null)
        'closesElsewhere': closesElsewhere?.toJson(
          valueToJson: (v) => v.toJson(),
        ),
      if (standing != null) 'standing': standing?.toJson(),
    };
  }

  @override
  Map<String, dynamic> toJsonForProtocol() {
    return {
      '__className__': 'ReviewEvent',
      'kind': kind.toJson(),
      if (view != null) 'view': view?.toJsonForProtocol(),
      if (state != null) 'state': state?.toJsonForProtocol(),
      if (move != null) 'move': move?.toJsonForProtocol(),
      if (viewMove != null) 'viewMove': viewMove?.toJsonForProtocol(),
      if (code != null) 'code': code?.toJsonForProtocol(),
      if (github != null) 'github': github?.toJsonForProtocol(),
      if (checks != null) 'checks': checks?.toJsonForProtocol(),
      if (checksMove != null) 'checksMove': checksMove?.toJsonForProtocol(),
      if (coming != null) 'coming': coming?.toJsonForProtocol(),
      if (closes != null)
        'closes': closes?.toJson(valueToJson: (v) => v.toJsonForProtocol()),
      if (closesElsewhere != null)
        'closesElsewhere': closesElsewhere?.toJson(
          valueToJson: (v) => v.toJsonForProtocol(),
        ),
      if (standing != null) 'standing': standing?.toJsonForProtocol(),
    };
  }

  @override
  String toString() {
    return _isc.SerializationManager.encode(this);
  }
}

class _UndefinedReviewEvent$view extends _isc.UndefinedSentinel
    implements _ir7wrehd.ReviewView {
  const _UndefinedReviewEvent$view();
}

class _UndefinedReviewEvent$state extends _isc.UndefinedSentinel
    implements _in6lh1ju.ReviewState {
  const _UndefinedReviewEvent$state();
}

class _UndefinedReviewEvent$move extends _isc.UndefinedSentinel
    implements _in19jhtl.ReviewStateMove {
  const _UndefinedReviewEvent$move();
}

class _UndefinedReviewEvent$viewMove extends _isc.UndefinedSentinel
    implements _iy1glb7i.ReviewViewMove {
  const _UndefinedReviewEvent$viewMove();
}

class _UndefinedReviewEvent$code extends _isc.UndefinedSentinel
    implements _iunitmmt.ReviewCode {
  const _UndefinedReviewEvent$code();
}

class _UndefinedReviewEvent$github extends _isc.UndefinedSentinel
    implements _i297h423.ReviewGitHub {
  const _UndefinedReviewEvent$github();
}

class _UndefinedReviewEvent$checks extends _isc.UndefinedSentinel
    implements _i8hn4phy.ReviewChecks {
  const _UndefinedReviewEvent$checks();
}

class _UndefinedReviewEvent$checksMove extends _isc.UndefinedSentinel
    implements _iwqjnxhr.ReviewChecksMove {
  const _UndefinedReviewEvent$checksMove();
}

class _UndefinedReviewEvent$coming extends _isc.UndefinedSentinel
    implements _ievfj597.ReviewComing {
  const _UndefinedReviewEvent$coming();
}

class _UndefinedReviewEvent$standing extends _isc.UndefinedSentinel
    implements _iu80udo2.PullRequestStanding {
  const _UndefinedReviewEvent$standing();
}

class _ReviewEventImpl extends ReviewEvent {
  _ReviewEventImpl({
    required _isi8meq7.ReviewEventKind kind,
    _ir7wrehd.ReviewView? view,
    _in6lh1ju.ReviewState? state,
    _in19jhtl.ReviewStateMove? move,
    _iy1glb7i.ReviewViewMove? viewMove,
    _iunitmmt.ReviewCode? code,
    _i297h423.ReviewGitHub? github,
    _i8hn4phy.ReviewChecks? checks,
    _iwqjnxhr.ReviewChecksMove? checksMove,
    _ievfj597.ReviewComing? coming,
    List<_im3ldyap.PullRequestIssue>? closes,
    List<_im3ldyap.PullRequestIssue>? closesElsewhere,
    _iu80udo2.PullRequestStanding? standing,
  }) : super._(
         kind: kind,
         view: view,
         state: state,
         move: move,
         viewMove: viewMove,
         code: code,
         github: github,
         checks: checks,
         checksMove: checksMove,
         coming: coming,
         closes: closes,
         closesElsewhere: closesElsewhere,
         standing: standing,
       );

  /// Returns a shallow copy of this [ReviewEvent]
  /// with some or all fields replaced by the given arguments.
  @_isc.useResult
  @override
  ReviewEvent copyWith({
    _isi8meq7.ReviewEventKind? kind,
    _ir7wrehd.ReviewView? view = const _UndefinedReviewEvent$view(),
    _in6lh1ju.ReviewState? state = const _UndefinedReviewEvent$state(),
    _in19jhtl.ReviewStateMove? move = const _UndefinedReviewEvent$move(),
    _iy1glb7i.ReviewViewMove? viewMove = const _UndefinedReviewEvent$viewMove(),
    _iunitmmt.ReviewCode? code = const _UndefinedReviewEvent$code(),
    _i297h423.ReviewGitHub? github = const _UndefinedReviewEvent$github(),
    _i8hn4phy.ReviewChecks? checks = const _UndefinedReviewEvent$checks(),
    _iwqjnxhr.ReviewChecksMove? checksMove =
        const _UndefinedReviewEvent$checksMove(),
    _ievfj597.ReviewComing? coming = const _UndefinedReviewEvent$coming(),
    List<_im3ldyap.PullRequestIssue>? closes =
        const _isc.$UndefinedList<_im3ldyap.PullRequestIssue>(),
    List<_im3ldyap.PullRequestIssue>? closesElsewhere =
        const _isc.$UndefinedList<_im3ldyap.PullRequestIssue>(),
    _iu80udo2.PullRequestStanding? standing =
        const _UndefinedReviewEvent$standing(),
  }) {
    return ReviewEvent(
      kind: kind ?? this.kind,
      view: view is _isc.UndefinedSentinel ? this.view?.copyWith() : view,
      state: state is _isc.UndefinedSentinel ? this.state?.copyWith() : state,
      move: move is _isc.UndefinedSentinel ? this.move?.copyWith() : move,
      viewMove: viewMove is _isc.UndefinedSentinel
          ? this.viewMove?.copyWith()
          : viewMove,
      code: code is _isc.UndefinedSentinel ? this.code?.copyWith() : code,
      github: github is _isc.UndefinedSentinel
          ? this.github?.copyWith()
          : github,
      checks: checks is _isc.UndefinedSentinel
          ? this.checks?.copyWith()
          : checks,
      checksMove: checksMove is _isc.UndefinedSentinel
          ? this.checksMove?.copyWith()
          : checksMove,
      coming: coming is _isc.UndefinedSentinel
          ? this.coming?.copyWith()
          : coming,
      closes: closes is _isc.UndefinedSentinel
          ? this.closes?.map((e0) => e0.copyWith()).toList()
          : closes,
      closesElsewhere: closesElsewhere is _isc.UndefinedSentinel
          ? this.closesElsewhere?.map((e0) => e0.copyWith()).toList()
          : closesElsewhere,
      standing: standing is _isc.UndefinedSentinel
          ? this.standing?.copyWith()
          : standing,
    );
  }
}
